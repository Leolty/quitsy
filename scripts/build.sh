#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work/tmp work/module-cache
export TMPDIR="$PWD/work/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/module-cache" SWIFT_MODULECACHE_PATH="$PWD/work/module-cache"
app="build/The Attic.app"
flags="-O"
if [[ ${ATTIC_STAGING:-0} == 1 ]]; then app="work/staged/The Attic.app"; fi
if [[ ${ATTIC_TEST:-0} == 1 ]]; then
  app="work/Test Attic.app"
  flags="-DATTIC_TEST"
fi
dst="$app/Contents"
mkdir -p "$dst/MacOS" "$dst/Resources/Assets"
cp Assets/{index.html,live.js,pip.js,room.js,style.css,ui.js,tools.js} "$dst/Resources/Assets/"
# Package the local fibre cache inline. This keeps the WebKit canvas origin-clean.
{
  printf 'window.atticFibres={'
  for material in Assets/Coats/*.png; do
    printf '"%s":"data:image/png;base64,' "$(basename "$material" .png)"
    base64 -i "$material" | tr -d '\n'
    printf '",'
  done
  printf '};\n'
  cat Assets/pip.js
} > "$dst/Resources/Assets/pip.js"
cp Info.plist "$dst/"
if [[ -f Art/Attic.icns ]]; then cp Art/Attic.icns "$dst/Resources/"; fi
swiftc $flags -swift-version 5 -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$dst/MacOS/Attic"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $PWD/$app"
