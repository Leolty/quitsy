#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
mkdir -p work/native/home work/native/fixtures
trap 'forget work/native/meter/Study.app work/native/fixtures/{Alpha,Beta,Gamma,Delta}.app' EXIT
swiftc Tests/QuitFixture.swift -o work/native/fixtures/QuitFixture
for name in Alpha Beta Gamma Delta;do
  dst="work/native/fixtures/$name.app/Contents"
  mkdir -p "$dst/MacOS"
  cp work/native/fixtures/QuitFixture "$dst/MacOS/$name"
  cat > "$dst/Info.plist" <<INFO
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$name</string>
<key>CFBundleIdentifier</key><string>com.leolty.AtticFixture$name</string>
<key>CFBundleName</key><string>$name</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
INFO
  codesign --force --sign - "work/native/fixtures/$name.app"
done
TEST=Study scripts/build.sh
export HOME="$PWD/work/native/home" CFFIXED_USER_HOME="$PWD/work/native/home"
work/native/meter/Study.app/Contents/MacOS/Quitsy --fixtures
