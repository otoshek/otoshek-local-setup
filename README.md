# otoshek-local-setup

A Claude Code skill that gets your Otoshek app running on your own computer, so you can start building your idea.

## What you need

- **A Mac, a Windows 11 PC, or a computer with Ubuntu** (22.04, 24.04 or 26.04).
- **Your app, deployed with Otoshek**, and the GitHub account you used to deploy it. All versions work: Django 5.2 or 6.1,
  with React pages or Django pages.
- **Your credentials.** They are on your Otoshek dashboard: **Local Dev Setup** in your project shows them. You copy them when Claude
  asks for them.
- **Claude Code**, in the Claude desktop app or in a terminal. If you use **ChatGPT**, see [With ChatGPT](#with-chatgpt).

You don't need to install anything else. The skill installs what is missing.

## 1. Create a folder for your app

In the Claude app, open the **Code** tab, click the folder menu below the message box, and choose **Open a folder**. On a Mac, click
the **house icon** with your name on the left, then **New Folder**. Don't use Documents or Desktop: your Mac would ask for more permissions later.
Give the folder the same name as your app on GitHub, for example `invoice-tracker`. Open it, and click **Trust workspace** when Claude asks.

The folder must be **empty**. Your app will be placed directly in it, so you can keep working in the same place afterwards.

## 2. Install the skill

You only do this once. Paste this into the chat:

```
Install this skill for me: https://github.com/otoshek/otoshek-local-setup
```

You don't need Git. If your Mac offers to install developer tools, click **Cancel**.

## 3. Run it

1. Copy this command and paste it into the same chat. Don't send it yet.

   ```
   /otoshek-local-setup https://github.com/YOUR_USERNAME/YOUR_REPO
   ```

2. On [otoshek.com](https://otoshek.com), sign in and click **Dashboard** in the sidebar. In your project, click **Local Dev Setup**, then
   **Copy** next to **Repository URL**.
3. Go back to the chat, select the example address and paste yours over it. Then send.

Claude skips what you already have and installs what is missing. It asks for your help at the start, only when needed:

| When | Mac | Windows | Ubuntu |
|---|---|---|---|
| Tools are missing | Click **▷** on the command Claude shows, then **Type in terminal**, and type your password | Click **Yes** when Windows asks for permission | The same as on a Mac |
| GitHub isn't connected | Copy the one-time code Claude shows, and paste it on github.com | The same | The same |
| Credentials | Paste them into the file Claude opens, never in the chat | The same | The same |
| The local certificate | Type your password again when your Mac asks for it in a separate window | Click **Yes** when Windows asks to install a certificate | Nothing. If Firefox is open, close it and open it again. |

Type your password only in the terminal or in your Mac's own windows, never in the chat. If you don't see the **▷** button, copy the command into
the Terminal app.

After that, Claude works by itself: it sets up the database, loads your Stripe products, starts the app and checks that it works.

## 4. Open your app

Double-click **Start YOUR_REPO** in your project folder. A small window opens, and your app opens in your browser. The first start can take a
minute. Keep the small window open while you work, and click **Stop the app** when you're done.

You can move or copy the shortcut anywhere, for example to your Desktop. Leave the project folder itself where it is.

To work on your idea, describe what you want to change in Claude Code, in the same folder. The app picks up the changes by itself. If you
don't see one, refresh the page. Your changes stay on your computer until you push them to GitHub. Pushing updates your live app.

VS Code is installed too, for when you want to look at the code. **F5** starts the app there. Use either VS Code or the shortcut, not both
at the same time.

## With ChatGPT

The same two messages work in the ChatGPT desktop app:

1. Choose **Codex** at the top left. Click **Choose project** above the message box, then **New project**.
2. Click **Add**. On a Mac, click the **house icon** with your name, then **New Folder**. Name the folder like your app on GitHub and open it.
3. Click **Create project**, then **Trust folder**.
4. Paste the message from step 2 above. When the skill is installed, follow step 3.

ChatGPT has no **▷** button. When it shows a command that needs your password, copy the command, open the **Terminal** app, paste it and press
Enter. Type your password there, never in the chat.

## What was tested

Apps with Django pages and with React pages:

- **macOS**, with Django 5.2 and 6.1. With Django 6.1 and Django pages also on an empty Mac, in the Claude app.
  In the ChatGPT app, only the installation and the start, up to the password step.
- **Ubuntu** 26.04 with Django 6.1. An earlier version of the skill was also tested on 22.04 and 24.04.
- **Windows**, with Django 6.1, on Windows Server 2025, not yet on Windows 11

Other Linux systems are not supported by the setup script. Each app also includes a manual guide in
`docs/LOCAL_SETUP_MANUAL.md`.

## Update the skill

Paste this into the chat:

```
Update this skill for me: https://github.com/otoshek/otoshek-local-setup
```

## If you use Claude Code in a terminal

There, you can install the skill as a plugin instead of step 2:

```
/plugin marketplace add https://raw.githubusercontent.com/otoshek/otoshek-local-setup/main/.claude-plugin/marketplace.json
/plugin install otoshek-local-setup@otoshek-local-setup
```

And update it with:

```
/plugin marketplace update otoshek-local-setup
/plugin update otoshek-local-setup@otoshek-local-setup
```
