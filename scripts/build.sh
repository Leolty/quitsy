#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work/tmp work/module-cache
export TMPDIR="$PWD/work/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/module-cache" SWIFT_MODULECACHE_PATH="$PWD/work/module-cache"
dst="build/The Attic.app/Contents"
mkdir -p "$dst/MacOS" "$dst/Resources/Assets"
cp Assets/{index.html,live.js,pip.js,room.js,style.css,ui.js} "$dst/Resources/Assets/"
cp Info.plist "$dst/"
if [[ -f Art/Attic.icns ]]; then cp Art/Attic.icns "$dst/Resources/"; fi
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx14.0" Sources/*.swift -o "$dst/MacOS/Attic"
codesign --force --sign - "build/The Attic.app"
codesign --verify --strict "build/The Attic.app"
echo "Built $PWD/build/The Attic.app"
