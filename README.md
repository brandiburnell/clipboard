# clipboard

<img width="1500" height="1380" alt="image" src="https://github.com/user-attachments/assets/9514c063-47be-4e7d-b199-7cb53408ea0b" />

A bottom-of-screen clipboard history manager for macOS.

Press ⇧⌘V to open your history, ←/→ or type to pick a clip, Return to paste it into the app you were in, ⌘C to just copy it, ⌘⌫ to delete it.

## Install

```sh
git clone git@github.com:brandiburnell/clipboard.git
cd clipboard
make install
```

If macOS offers to install the command line developer tools, accept and run the commands again. When Clipboard opens, turn it on in the Accessibility prompt so it can paste for you. It starts at login from then on.

To update: `git pull`, then `make install`. Without the certificate below, macOS asks for Accessibility again after each install.

While working on the code, `make run` builds and opens the app from `build/` without installing it.

History is kept unencrypted in `~/Library/Application Support/Clipboard`. Copies that password managers mark as concealed are never saved.

## App icon

Put a PNG at `Resources/AppIcon.png`, ideally square and at least 1024×1024; a non-square image is padded, not stretched. `make install` turns it into the app icon, and the README shows it at the top. Without it the app uses the generic icon.

## Code-signing certificate (one time)

macOS (TCC) ties the Accessibility grant to the app's code signature. Without a certificate, `make` signs ad-hoc, which produces a new signature every build, so the grant is lost each time. A stable self-signed identity keeps it.

1. Open Keychain Access → Certificate Assistant → Create a Certificate…
2. Name: `Clipboard Dev`, Identity Type: Self-Signed Root, Certificate Type: Code Signing.
3. Create it, then `make install`.

If the grant gets stuck, remove Clipboard from System Settings → Privacy & Security → Accessibility and re-add it.
