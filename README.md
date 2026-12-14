# pastey

<img width="1500" height="1380" alt="image" src="https://github.com/user-attachments/assets/9514c063-47be-4e7d-b199-7cb53408ea0b" />
<img width="600" height="604" alt="image" src="https://github.com/user-attachments/assets/e377e352-a56a-4c8a-9e02-e36d5711487b" />
<img width="1500" height="1261" alt="image" src="https://github.com/user-attachments/assets/4dbbbc63-966f-43fa-9716-6210896941a3" />


Clipboard history for macOS. Press ⇧⌘V to bring it up.

## Install

```sh
git clone https://github.com/brandiburnell/clipboard.git
cd clipboard
make install
```

Needs the Xcode Command Line Tools (`xcode-select --install`). Grant Accessibility when prompted so Pastey can paste for you. It starts at login after that.

To update, `git pull && make install`.

## Usage

| Key | |
|---|---|
| ⇧⌘V | Open / close (change it under Change Shortcut… in the menu bar) |
| ← → or type | Pick a clip |
| Return | Paste into the previous app |
| ⌘C | Copy without pasting |
| ⌘⌫ | Delete |

## Development

`make run` builds and launches from `build/` without installing.

Builds are ad-hoc signed, so macOS asks for Accessibility again after each rebuild. To avoid that, create a self-signed code-signing certificate named `Pastey Dev` in Keychain Access (Certificate Assistant → Create a Certificate). The Makefile uses it automatically.

History lives in `~/Library/Application Support/Pastey`.
