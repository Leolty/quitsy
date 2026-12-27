#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work/tmp work/module-cache
export TMPDIR="$PWD/work/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/module-cache" SWIFT_MODULECACHE_PATH="$PWD/work/module-cache"
app="build/The Attic.app"
flags="-O"
if [[ ${ATTIC_TEST:-0} == 1 ]]; then
  app="work/Test Attic.app"
  flags="-DATTIC_TEST"
fi
dst="$app/Contents"
mkdir -p "$dst/MacOS" "$dst/Resources/Assets"
cp Assets/{index.html,live.js,pip.js,room.js,style.css,ui.js,tools.js} "$dst/Resources/Assets/"
cp Info.plist "$dst/"
if [[ -f Art/Attic.icns ]]; then cp Art/Attic.icns "$dst/Resources/"; fi
swiftc $flags -swift-version 5 -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$dst/MacOS/Attic"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $PWD/$app"
