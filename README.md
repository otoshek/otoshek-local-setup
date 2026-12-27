# otoshek-local-setup

A Claude Code skill that gets your Otoshek app running on your own computer, so you can start building your idea.

## What you need

- **A Mac, a Windows 11 PC, or a computer with Ubuntu** (22.04, 24.04 or 26.04).
- **Your app, deployed with Otoshek**, and the GitHub account you used to deploy it. All versions work: Django 5.2 or 6.1,
  with React pages or Django pages.
- **Your credentials.** On your Otoshek deployment page, click **View Local Dev Setup** and copy the `.env.development`
  block into a file on your computer.
- **Claude Code**, in the Claude desktop app or in a terminal.

You don't need to install anything else. The skill installs what is missing.

## 1. Create a folder for your app

Create a new **empty** folder and give it the same name as your app on GitHub, for example `invoice-tracker`. Open this folder in
Claude Code. Your app will be placed directly in it, so you can keep working in the same place afterwards.

## 2. Install the skill

You only do this once. Type these two lines in Claude Code, one after the other:

```
/plugin marketplace add https://raw.githubusercontent.com/otoshek/otoshek-local-setup/main/.claude-plugin/marketplace.json
```

```
/plugin install otoshek-local-setup@otoshek-local-setup
```

In the Claude desktop app, you can also click **+** next to the message box and open **Plugins**. Then start a new session in the same
folder.

## 3. Run it

```
/otoshek-local-setup https://github.com/YOUR_USERNAME/YOUR_REPO
```

You'll find this address on your Otoshek deployment page, under **View Local Dev Setup**.

Claude skips what you already have and installs what is missing. It asks for your help at the start, only when needed:

| When | Mac | Windows | Ubuntu |
|---|---|---|---|
| Tools are missing | Click **Run** on the command Claude shows and type your password | Click **Yes** when Windows asks for permission | Click **Run** on the command Claude shows and type your password |
| GitHub isn't connected | Enter a one-time code on github.com | The same | The same |
| Credentials | Paste them into the file Claude opens, never in the chat | The same | The same |
| The local certificate | Nothing more | Click **Yes** when Windows asks to install a certificate | Nothing. If Firefox is open, close it and open it again. |

If you don't see a **Run** button, copy the command into the Terminal app.

After that, Claude works by itself: it sets up the database, loads your Stripe products, starts the app and checks that it works.

## 4. Open your app

Double-click **Start YOUR_REPO** in your project folder. A small window opens, and your app opens in your browser. The first start can take a
minute. Keep the small window open while you work, and click **Stop the app** when you're done.

You can move or copy the shortcut anywhere, for example to your Desktop. Leave the project folder itself where it is.

To work on your idea, describe what you want to change in Claude Code, in the same folder. The app picks up the changes by itself. If you
don't see one, refresh the page. Your changes stay on your computer until you push them to GitHub. Pushing updates your live app.

VS Code is installed too, for when you want to look at the code. **F5** starts the app there. Use either VS Code or the shortcut, not both
at the same time.

## What was tested

Apps with Django pages and with React pages:

- **macOS**, with Django 5.2 and 6.1, on a Mac that already had Homebrew
- **Ubuntu** 26.04 with Django 6.1. An earlier version of the skill was also tested on 22.04 and 24.04.
- **Windows**, with Django 6.1, on Windows Server 2025, not yet on Windows 11

Other Linux systems are not supported by the setup script. Each app also includes a manual guide in
`docs/LOCAL_SETUP_MANUAL.md`.

## Update the skill

```
/plugin marketplace update otoshek-local-setup
/plugin update otoshek-local-setup@otoshek-local-setup
```
