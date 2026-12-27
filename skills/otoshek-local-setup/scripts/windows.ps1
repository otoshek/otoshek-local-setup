# Sets up an Otoshek app directly on Windows. Usage:
#   windows.ps1 install                          tools; the user clicks Yes once
#   windows.ps1 access <GitHub address>          can this computer read the repository?
#   windows.ps1 login                            GitHub sign-in with a one-time code; waits for the user
#   windows.ps1 folder <GitHub address> <open folder>    can the app go into this folder?
#   windows.ps1 clone <GitHub address> <open folder>     puts the app directly into it
#   windows.ps1 <step> <project folder>          detect, credentials, check, certificates, database, configure,
#                                                packages, content, stripe, verify, shortcut
# Every step can be run again. Works in Windows PowerShell 5.1, which every Windows computer has.
param([Parameter(Mandatory)][string]$Step, [string]$Project, [string]$Folder)
$ErrorActionPreference = 'Continue'
$env:PYTHONUTF8 = '1'
$Certs = Join-Path $env:USERPROFILE 'certs'
$Cert = Join-Path $Certs 'localhost+2.pem'
$Key = Join-Path $Certs 'localhost+2-key.pem'

function Stop-Setup($message) { Write-Output "STOPPED: $message"; exit 1 }
function Update-Path {
  # Programs installed a moment ago are not yet in this window's PATH.
  $env:Path = (@([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'), $env:Path) | Where-Object { $_ }) -join ';'
}
function Test-Command($name) { [bool](Get-Command $name -CommandType Application -ErrorAction SilentlyContinue) }
function Get-Python {
  foreach ($p in "$env:ProgramFiles\Python313\python.exe", "$env:LOCALAPPDATA\Programs\Python\Python313\python.exe") { if (Test-Path $p) { return $p } }
  if (Test-Command 'py.exe') { $p = & py.exe -3.13 -c 'import sys; print(sys.executable)' 2>$null; if ($LASTEXITCODE -eq 0) { return $p } }
}
function Test-Node {
  if (-not (Test-Command 'node.exe')) { return $false }
  $v = [version]((& node.exe --version).TrimStart('v'))
  ($v.Major -eq 20 -and $v.Minor -ge 19) -or ($v.Major -eq 22 -and $v.Minor -ge 12) -or $v.Major -gt 22
}
function Get-Postgres {
  # The newest installed version that Django 6.1 accepts
  Get-ChildItem 'HKLM:\SOFTWARE\PostgreSQL\Installations' -ErrorAction SilentlyContinue | ForEach-Object {
    $i = Get-ItemProperty $_.PSPath
    $s = Get-ItemProperty "HKLM:\SOFTWARE\PostgreSQL\Services\$($i.'Service ID')" -ErrorAction SilentlyContinue
    [pscustomobject]@{ Major = [int]($i.Version -split '\.')[0]; Bin = Join-Path $i.'Base Directory' 'bin'; Service = $i.'Service ID'; Port = $s.Port }
  } | Where-Object { $_.Major -ge 15 -and $_.Port } | Sort-Object Major | Select-Object -Last 1
}
function Invoke-Sql($pg, $user, $password, $sql, $database = 'postgres') {
  $env:PGPASSWORD = $password
  & "$($pg.Bin)\psql.exe" -h localhost -p $pg.Port -U $user -d $database -w -v ON_ERROR_STOP=1 -tAqc $sql 2>$null
  $env:PGPASSWORD = $null
}
function Test-Login($pg) { $pg -and ((Invoke-Sql $pg 'otoshek' 'otoshek' 'SELECT 1') -eq '1') }
function Get-Missing {
  Update-Path
  $m = @()
  if (-not (Test-Command 'git.exe')) { $m += 'Git.Git' }
  if (-not (Test-Command 'gh.exe')) { $m += 'GitHub.cli' }
  if (-not (Get-Python)) { $m += 'Python.Python.3.13' }
  if (-not (Test-Node)) { $m += 'OpenJS.NodeJS.LTS' }
  if (-not (Test-Command 'mkcert.exe')) { $m += 'FiloSottile.mkcert' }
  if (-not (Test-Command 'code.cmd')) { $m += 'Microsoft.VisualStudioCode' }
  if (-not (Get-Postgres)) { $m += 'PostgreSQL.PostgreSQL.17' }
  $m
}
function Test-Port($port) { [bool](Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) }

# ---------------------------------------------------------------- installs, before there is a project
if ($Step -eq 'install') {
  $missing = @(Get-Missing)
  if (-not $missing -and (Test-Login (Get-Postgres))) { Write-Output 'Everything is already installed.' }
  else {
    Update-Path
    if ($missing -and -not (Test-Command 'winget.exe')) { Stop-Setup 'winget is missing. Ask the user to update "App Installer" in the Microsoft Store, then try again.' }
    Write-Output "Installing: $(($missing + 'PostgreSQL user') -join ', ')"
    try {
      # WaitForExit waits for this window only. -Wait would also wait for programs that the installers leave running.
      (Start-Process powershell.exe -Verb RunAs -PassThru -ErrorAction Stop -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" install-as-admin").WaitForExit()
    } catch { Stop-Setup 'The user did not click Yes in the Windows permission window.' }
    $missing = @(Get-Missing)
    if ($missing) { Stop-Setup "Not installed: $($missing -join ', '). Details: $env:ProgramData\otoshek-install.log" }
    if (-not (Test-Login (Get-Postgres))) { Stop-Setup "PostgreSQL is installed, but its user 'otoshek' is missing. Details: $env:ProgramData\otoshek-install.log" }
  }
  & code.cmd --install-extension ms-python.python --install-extension ms-python.debugpy 2>&1 | ForEach-Object { "$_" } | Select-String 'installed|failed' | ForEach-Object { $_.Line }
  Write-Output "$(& (Get-Python) --version), Node $(& node.exe --version), PostgreSQL $((Get-Postgres).Major) on port $((Get-Postgres).Port)"
  Write-Output 'install ok'
  exit 0
}
if ($Step -eq 'install-as-admin') {
  $Host.UI.RawUI.WindowTitle = 'Otoshek setup'
  Start-Transcript "$env:ProgramData\otoshek-install.log" -Force | Out-Null
  Write-Host "`n  Installing the tools for your app. This takes 5 to 10 minutes.`n  Keep this window open. It closes by itself.`n" -ForegroundColor Cyan
  foreach ($id in @(Get-Missing)) {
    Write-Host "==> $id" -ForegroundColor Cyan
    $a = @('install', '--id', $id, '-e', '--source', 'winget', '--silent', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')
    if ($id -like 'PostgreSQL*') {
      $port = 5432; while (Test-Port $port) { $port++ }
      $a += @('--override', "--mode unattended --unattendedmodeui none --superpassword postgres --serverport $port --disable-components stackbuilder,pgAdmin")
    } else { $a += @('--scope', 'machine') }
    & winget.exe @a
    if ($LASTEXITCODE -ne 0) { Write-Host "$id ended with code $LASTEXITCODE" -ForegroundColor Yellow }
  }
  $pg = Get-Postgres
  if ($pg -and -not (Test-Login $pg)) {
    # A separate user for local Otoshek databases, so that existing users and passwords stay as they are.
    Start-Service $pg.Service -ErrorAction SilentlyContinue
    $create = "CREATE ROLE otoshek LOGIN CREATEDB PASSWORD 'otoshek'"
    for ($i = 0; $i -lt 15 -and -not (Test-Port $pg.Port); $i++) { Start-Sleep 1 }
    Invoke-Sql $pg 'postgres' 'postgres' $create
    for ($try = 0; $try -lt 3 -and -not (Test-Login $pg); $try++) {
      Write-Host "`n  PostgreSQL was already on this computer. Type the password you chose when you installed it." -ForegroundColor Cyan
      $s = Read-Host '  Password' -AsSecureString
      Invoke-Sql $pg 'postgres' ([Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))) $create
    }
  }
  Stop-Transcript | Out-Null
  exit 0
}

# ---------------------------------------------------------------- the open folder and GitHub
function Get-RepoName($url) { (("$url".TrimEnd('/') -split '[/:]')[-1] -replace '\.git$', '').ToLower() }
function Test-Folder {
  # 'empty', 'there' (this app is already in it) or the reason why the folder can't be used. Needs no Git: it runs before the installs.
  if (-not $Folder -or -not (Test-Path $Folder)) { return "folder not found: '$Folder'" }
  $config = Join-Path $Folder '.git\config'
  $origin = if (Test-Path $config) { [regex]::Match([IO.File]::ReadAllText($config), '(?m)^\s*url = (\S+)').Groups[1].Value }
  if ($origin -and (Get-RepoName $origin) -ne (Get-RepoName $Project)) { return "this folder contains another project: $origin" }
  if ($origin -and (Test-Path (Join-Path $Folder 'manage.py'))) { return 'there' }
  $others = @(Get-ChildItem -Force $Folder | Where-Object { $_.Name -notin '.git', '.claude', '.codex', '.agents', 'desktop.ini', '.env.development' } | Select-Object -First 5 -ExpandProperty Name)
  if ($others) { return "this folder is not empty: $($others -join ', ')" }
  'empty'
}
if ($Step -in 'folder', 'clone') {
  $state = Test-Folder
  if ($state -notin 'empty', 'there') { Stop-Setup $state }
  if ($Step -eq 'folder') { Write-Output $(if ($state -eq 'there') { 'the app is already in this folder' } else { "folder ok: $Folder" }); exit 0 }
}
if ($Step -in 'access', 'login', 'clone') {
  Update-Path
  $env:GIT_TERMINAL_PROMPT = '0'; $env:GCM_INTERACTIVE = 'never'  # fail instead of opening a sign-in window
  $url = $Project
  if ($Step -eq 'login') {
    Start-Process 'https://github.com/login/device'
    & cmd.exe /c 'gh.exe auth login --hostname github.com --git-protocol https --web --scopes workflow < NUL 2>&1'
    if ($LASTEXITCODE -ne 0) { Stop-Setup 'GitHub sign-in did not finish. Run the login step again.' }
    & gh.exe auth setup-git --hostname github.com
    Write-Output "signed in as $(& gh.exe api user -q .login)"
    exit 0
  }
  & git.exe ls-remote $url HEAD 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Output 'NO ACCESS'; exit 1 }
  if ($Step -eq 'access') { Write-Output 'access ok'; exit 0 }
  if ($state -eq 'empty') {
    # "git clone" refuses a folder that already has a .claude folder in it, so this does the same in separate steps.
    Set-Location $Folder
    & git.exe init -q
    & git.exe remote remove origin 2>&1 | Out-Null
    & git.exe remote add origin $url
    & git.exe fetch -q origin 2>&1 | ForEach-Object { "$_" }
    & git.exe remote set-head origin -a 2>&1 | Out-Null
    $branch = & git.exe symbolic-ref --short refs/remotes/origin/HEAD
    if (-not $branch) { Stop-Setup 'the download failed' }
    & git.exe checkout -q -B ($branch -replace '^origin/', '') -t $branch 2>&1 | ForEach-Object { "$_" }
  }
  if (-not (Test-Path (Join-Path $Folder 'manage.py'))) { Stop-Setup "'$Folder' is not an Otoshek app" }
  if (-not (& git.exe -C $Folder config user.email) -and (& gh.exe auth token 2>$null)) {
    $u = & gh.exe api user | ConvertFrom-Json
    & git.exe -C $Folder config user.name $(if ($u.name) { $u.name } else { $u.login })
    & git.exe -C $Folder config user.email "$($u.id)+$($u.login)@users.noreply.github.com"
  }
  Write-Output "project folder: $Folder"
  exit 0
}

# ---------------------------------------------------------------- steps inside the project
if (-not $Project -or -not (Test-Path (Join-Path $Project 'manage.py'))) { Stop-Setup "manage.py not found in '$Project'" }
Set-Location $Project
Update-Path
$StateFile = Join-Path $Project '.git\otoshek-setup.json'
$Python = Join-Path $Project '.venv\Scripts\python.exe'
$State = @{}
if (Test-Path $StateFile) { (Get-Content $StateFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $State[$_.Name] = $_.Value } }
function Save-State { [IO.File]::WriteAllText($StateFile, ($State | ConvertTo-Json)) }
if ($Step -ne 'detect' -and -not $State.PKG) { Stop-Setup 'Run the detect step first.' }
$env:PKG = $State.PKG; $env:DJANGO_SETTINGS_MODULE = "$($State.PKG).settings"
$EnvFile = Join-Path $Project '.env.development'

switch ($Step) {
  'detect' {
    $pkg = [regex]::Match([IO.File]::ReadAllText("$Project\manage.py"), "['""]([A-Za-z0-9_]+)\.settings['""]").Groups[1].Value
    if (-not $pkg) { Stop-Setup 'No Django settings found in manage.py' }
    $settings = [IO.File]::ReadAllText("$Project\$pkg\settings.py")
    $url = [regex]::Match($settings, "(?m)^FRONTEND_URL *= *['""]([^'""]+)").Groups[1].Value
    if (-not $url) { $url = 'https://localhost:5173' }
    $State.PKG = $pkg; $State.APP_URL = $url; Save-State
    Write-Output "project package: $pkg"; Write-Output "open the app at: $url"
    Select-String -Path requirements.txt -Pattern '^django==' | ForEach-Object { $_.Line }
    Write-Output "pages: $(if ($settings -match 'django_vite') { 'Django' } else { 'React' })"
  }
  'credentials' {
    & git.exe check-ignore -q .env.development
    if ($LASTEXITCODE -ne 0) { [IO.File]::AppendAllText("$Project\.gitignore", "`n.env.development`n") }
    if (-not (Test-Path $EnvFile)) { [IO.File]::WriteAllText($EnvFile, "# Paste your Otoshek credentials below this line, then save (Ctrl+S)`r`n") }
    Start-Process notepad.exe "`"$EnvFile`""
    Write-Output 'opened in Notepad'
  }
  'check' {
    # Prints names only, never values
    $text = [IO.File]::ReadAllText($EnvFile)
    $names = 'GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET DEFAULT_FROM_EMAIL MAILJET_API_URL MJ_APIKEY_PUBLIC MJ_APIKEY_PRIVATE STRIPE_SECRET_KEY'.Split(' ')
    foreach ($t in 'STARTER', 'STANDARD', 'PREMIUM') { foreach ($p in 'MONTHLY', 'YEARLY') { $names += "STRIPE_${t}_${p}_PRICE_ID" } }
    foreach ($n in $names) {
      $v = [regex]::Matches($text, "(?m)^$n=[""']?([^""'\r\n]*)") | Select-Object -Last 1
      $v = if ($v) { $v.Groups[1].Value.Trim() } else { '' }
      Write-Output "$(if ($v -match '^(|loading\.\.\.|not-configured|error-fetching|your-.*)$') { 'MISSING' } else { 'ok     ' }) $n"
    }
    if ($text -match "(?m)^STRIPE_SECRET_KEY=[""']?sk_live_") { Write-Output 'STOP: this is a live Stripe key' }
    [IO.File]::WriteAllText($EnvFile, [regex]::Replace($text, '(?m)^FRONTEND_URL=[^\r\n]*', "FRONTEND_URL=""$($State.APP_URL)"""))
  }
  'certificates' {
    & mkcert.exe -install 2>&1 | Out-Null
    New-Item -ItemType Directory -Force $Certs | Out-Null
    $valid = (Test-Path $Cert) -and (Test-Path $Key) -and ([Security.Cryptography.X509Certificates.X509Certificate2]::new($Cert).NotAfter -gt (Get-Date).AddDays(7))
    if (-not $valid) { & mkcert.exe -cert-file $Cert -key-file $Key localhost 127.0.0.1 ::1 2>&1 | Out-Null }
    $chain = New-Object Security.Cryptography.X509Certificates.X509Chain
    $chain.ChainPolicy.RevocationMode = 'NoCheck'
    Write-Output $(if ((Test-Path $Cert) -and $chain.Build([Security.Cryptography.X509Certificates.X509Certificate2]::new($Cert))) { 'TRUSTED' } else { 'NOT TRUSTED' })
  }
  'database' {
    if ($State.DB_NAME) { Write-Output "already set: $($State.DB_NAME)"; break }
    $pg = Get-Postgres
    if (-not (Test-Login $pg)) { Stop-Setup 'PostgreSQL does not answer. Run the install step again.' }
    $base = "local_$($State.PKG)"; $db = $base; $i = 1
    while ((Invoke-Sql $pg 'otoshek' 'otoshek' "SELECT 1 FROM pg_database WHERE datname='$db'") -eq '1') { $i++; $db = "${base}_$i" }
    Invoke-Sql $pg 'otoshek' 'otoshek' "CREATE DATABASE ""$db"" ENCODING 'UTF8' TEMPLATE template0".Replace('"', '\"')
    if ($LASTEXITCODE -ne 0) { Stop-Setup "Could not create the database $db" }
    $State.DB_NAME = $db; $State.PG_PORT = "$($pg.Port)"; Save-State
    Write-Output "database: $db on port $($pg.Port)"
  }
  'configure' {
    $env:DB_NAME = $State.DB_NAME; $env:PG_PORT = $State.PG_PORT; $env:DB_USER = 'otoshek'; $env:DB_PASSWORD = 'otoshek'
    $env:CERT_FILE = $Cert; $env:KEY_FILE = $Key
    & (Get-Python) (Join-Path $PSScriptRoot 'configure.py'); $code = $LASTEXITCODE
    & git.exe --no-pager diff --stat
    exit $code
  }
  'packages' {
    if (-not (Test-Path $Python)) { & (Get-Python) -m venv .venv }
    & $Python -m pip install --disable-pip-version-check -r requirements.txt 2>&1 | ForEach-Object { "$_" } | Set-Content .git\otoshek-pip.log
    $code = $LASTEXITCODE; Write-Output "python packages: exit $code"
    if ($code) { Select-String -Path .git\otoshek-pip.log -Pattern '^error|Error:' | Select-Object -First 5 | ForEach-Object { $_.Line }; exit $code }
    Push-Location frontend
    & npm.cmd $(if (Test-Path package-lock.json) { 'ci' } else { 'install' }) 2>&1 | ForEach-Object { "$_" } | Set-Content ..\.git\otoshek-npm.log
    $code = $LASTEXITCODE; Pop-Location; Write-Output "website packages: exit $code"
    if ($code) { Get-Content .git\otoshek-npm.log -Tail 8; exit $code }
  }
  'content' {
    & $Python manage.py migrate 2>&1 | ForEach-Object { "$_" } | Set-Content .git\otoshek-migrate.log
    $code = $LASTEXITCODE; Get-Content .git\otoshek-migrate.log -Tail $(if ($code) { 12 } else { 2 }); if ($code) { exit $code }
    & $Python (Join-Path $PSScriptRoot 'seed.py') admin 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 1
  }
  'stripe' {
    & $Python (Join-Path $PSScriptRoot 'seed.py') stripe 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 25
    exit $LASTEXITCODE
  }
  { $_ -in 'verify', 'shortcut' } {
    $env:APP_URL = $State.APP_URL; $env:PG_PORT = $State.PG_PORT; $env:CERT_FILE = $Cert; $env:KEY_FILE = $Key
    $maker = Join-Path $PSScriptRoot 'shortcut.py'
    if ($Step -eq 'shortcut') { & $Python $maker; exit $LASTEXITCODE }
    & $Python $maker --files
    if ($LASTEXITCODE -eq 0) { & $Python .git\otoshek\run_app.py --check }
    exit $LASTEXITCODE
  }
  default { Stop-Setup "Unknown step: $Step" }
}
