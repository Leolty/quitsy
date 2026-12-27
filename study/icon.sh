#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p Art work/Attic.iconset
node study/icon.cjs
for size in 16 32 128 256 512; do
 sips -z "$size" "$size" work/icon.png --out "work/Attic.iconset/icon_${size}x${size}.png" >/dev/null
 sips -z "$((size*2))" "$((size*2))" work/icon.png --out "work/Attic.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns work/Attic.iconset -o Art/Attic.icns
