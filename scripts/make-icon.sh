#!/bin/sh
# Usage: make-icon.sh <image.png> <out.icns>. Pads a non-square image so it isn't stretched.
set -eu
src=$1 out=$2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sips -s format png -Z 1024 "$src" --out "$tmp/base.png" >/dev/null
sips --padToHeightWidth 1024 1024 "$tmp/base.png" >/dev/null
mkdir "$tmp/AppIcon.iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$tmp/base.png" --out "$tmp/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$tmp/base.png" --out "$tmp/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$tmp/AppIcon.iconset" -o "$out"
