# clipboard

A bottom-of-screen clipboard history manager for macOS.

## Build & run

```sh
make run
```

Requires the Xcode Command Line Tools. On first launch macOS asks for Accessibility permission, which Clipboard needs to paste into other apps.

## Code-signing certificate (one time)

macOS (TCC) ties the Accessibility grant to the app's code signature. Without a certificate, `make` signs ad-hoc, which produces a new signature every build, so the grant is lost each time. A stable self-signed identity keeps it.

1. Open Keychain Access → Certificate Assistant → Create a Certificate…
2. Name: `Clipboard Dev`, Identity Type: Self-Signed Root, Certificate Type: Code Signing.
3. Create it, then `make run`.

If the grant gets stuck, remove Clipboard from System Settings → Privacy & Security → Accessibility and re-add it.
