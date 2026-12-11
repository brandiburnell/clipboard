#!/bin/sh
# Installs or updates Clipboard from the latest GitHub Release.
set -eu

REPO=brandiburnell/clipboard
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The repo is private, so an unauthenticated download only works if it is made public.
if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    gh release download --repo "$REPO" --pattern Clipboard.zip --dir "$tmp"
elif ! curl -fsSL -o "$tmp/Clipboard.zip" "https://github.com/$REPO/releases/latest/download/Clipboard.zip"; then
    echo "Could not download Clipboard. Install the GitHub CLI (brew install gh), run 'gh auth login'," >&2
    echo "make sure you can see github.com/$REPO, then run this again." >&2
    exit 1
fi

dest=/Applications
[ -w "$dest" ] || { dest="$HOME/Applications"; mkdir -p "$dest"; }
app="$dest/Clipboard.app"

pkill -x Clipboard 2>/dev/null || true
while pgrep -x Clipboard >/dev/null; do sleep 0.1; done

if [ -d "$app" ]; then
    rm -rf "$app"
    # Each release has a new ad-hoc signature, which leaves the old Accessibility grant stale.
    tccutil reset Accessibility dev.brandi.clipboard >/dev/null 2>&1 || true
fi

ditto -x -k "$tmp/Clipboard.zip" "$dest"
xattr -dr com.apple.quarantine "$app" 2>/dev/null || true
open "$app"
echo "Installed Clipboard in $dest. Press Shift-Command-V to open it."
