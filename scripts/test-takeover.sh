#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
root="$PWD/work/native/takeover"
mkdir -p "$root/Old.app/Contents/MacOS"
trap 'forget "$root/Old.app" "$root/New.app" work/native/meter/Takeover.app' EXIT
for name in old exit new reopen;do rm -f "$root/$name.txt";done
swiftc Tests/LegacyFixture.swift -o "$root/Old.app/Contents/MacOS/Attic"
cp App/Info.plist "$root/Old.app/Contents/"
info="$root/Old.app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string com.leolty.Quitsy.Takeover "$info"
plutil -replace CFBundleName -string 'The Attic' "$info"
plutil -replace CFBundleDisplayName -string 'The Attic' "$info"
plutil -replace CFBundleShortVersionString -string '0.2.0' "$info"
plutil -replace CFBundleExecutable -string Attic "$info"
codesign --force --sign - "$root/Old.app"
TEST=Takeover scripts/build.sh
rm -rf "$root/New.app";ditto work/native/meter/Takeover.app "$root/New.app"
open -g "$root/Old.app"
appears(){ for _ in {1..150};do [[ -s "$root/$1.txt" ]] && return;sleep 0.1;done;echo "no $1";return 1; }
appears old
open "$root/New.app"
appears new
for name in old exit new reopen;do
 if [[ -e "$root/$name.txt" ]];then echo "$name $(cat "$root/$name.txt")";fi
done
test -f "$root/exit.txt" && grep -q true "$root/new.txt"
