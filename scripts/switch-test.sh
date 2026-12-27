#!/bin/bash
# Optional. Opens two throwaway fixtures, which time out on their own.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work/tmp work/module-cache
export TMPDIR="$PWD/work/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/module-cache" SWIFT_MODULECACHE_PATH="$PWD/work/module-cache"
swiftc Tests/Fixture.swift -o work/Fixture
for name in Alpha Beta; do
  app="work/$name.app/Contents"
  mkdir -p "$app/MacOS"
  cp work/Fixture "$app/MacOS/$name"
  cat > "$app/Info.plist" <<EOF
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$name</string>
<key>CFBundleIdentifier</key><string>com.leolty.AtticFixture$name</string>
<key>CFBundleName</key><string>Attic Test $name</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
EOF
  codesign --force --sign - "work/$name.app"
done
ATTIC_TEST=1 scripts/build.sh
for name in Alpha Beta; do
  "work/$name.app/Contents/MacOS/$name" &
  sleep 1.3
done
"work/Test Attic.app/Contents/MacOS/Attic" --verify --switch-test
