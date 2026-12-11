# clipboard

<img width="1500" height="1380" alt="image" src="https://github.com/user-attachments/assets/9514c063-47be-4e7d-b199-7cb53408ea0b" />

A bottom-of-screen clipboard history manager for macOS.

Press ⇧⌘V to open your history, ←/→ or type to pick a clip, Return to paste it into the app you were in, ⌘C to just copy it, ⌘⌫ to delete it.

## Install

You need access to this GitHub repository. Ask Brandi.

### With a browser

1. Download `Clipboard.zip` from the [latest release](https://github.com/brandiburnell/clipboard/releases/latest), open it, and drag Clipboard into Applications.
2. Open Clipboard. macOS says it can't verify the app, because it isn't notarized by Apple. Close the warning, then go to System Settings → Privacy & Security, scroll down, and click **Open Anyway**. (On macOS 14 you can instead right-click the app → Open.)
3. macOS asks for Accessibility access when Clipboard first opens. Turn Clipboard on in System Settings → Privacy & Security → Accessibility. Clipboard needs it to press ⌘V for you.

### With Terminal

Needs the [GitHub CLI](https://cli.github.com) signed in (`brew install gh`, then `gh auth login`):

```sh
gh api repos/brandiburnell/clipboard/contents/scripts/install.sh -H "Accept: application/vnd.github.raw" | sh
```

It installs into Applications, skips the Open Anyway step, and starts the app.

### Updating

Run the Terminal command again, or repeat the browser steps. Each release is a new build, so macOS asks for Accessibility again. If pasting stops working after an update, remove Clipboard from the Accessibility list with the − button and turn it back on.

### Good to know

- History is kept in `~/Library/Application Support/Clipboard`, unencrypted. Copies that password managers mark as concealed are never saved.
- "Open at Login" and "Clear History" are in the menu bar icon's menu.

## Build from source

1. Install Apple's Command Line Tools if you don't have them (`xcode-select -p` prints a path if you do). This opens an installer; it takes a few minutes:

   ```sh
   xcode-select --install
   ```

2. Clone the repo and install:

   ```sh
   git clone git@github.com:brandiburnell/clipboard.git
   cd clipboard
   make install
   ```

   `make install` builds Clipboard, puts it in /Applications and opens it. The first launch from there turns on Open at Login. To update later, `git pull` and run `make install` again.

3. Turn Clipboard on when macOS asks for Accessibility access. It needs it to paste into other apps.

Without the certificate below, every build is a new app to macOS, so it asks for Accessibility again after each `make install`.

While working on the code, `make run` builds and opens the app from `build/` instead, without installing it.

## App icon

Put a PNG at `Resources/AppIcon.png`, ideally square and at least 1024×1024; a non-square image is padded, not stretched. `make install` turns it into the app icon, and the README shows it at the top. Without it the app uses the generic icon.

## Code-signing certificate (one time)

macOS (TCC) ties the Accessibility grant to the app's code signature. Without a certificate, `make` signs ad-hoc, which produces a new signature every build, so the grant is lost each time. A stable self-signed identity keeps it.

1. Open Keychain Access → Certificate Assistant → Create a Certificate…
2. Name: `Clipboard Dev`, Identity Type: Self-Signed Root, Certificate Type: Code Signing.
3. Create it, then `make install`.

If the grant gets stuck, remove Clipboard from System Settings → Privacy & Security → Accessibility and re-add it.
