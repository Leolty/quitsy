#!/bin/bash
# Builds build/Quitsy.app.
#
#   scripts/build.sh          for this Mac
#   scripts/build.sh --dist   for every Mac, with the disk image and the zip of a release
#
# OUT names another folder than build. The app is signed ad hoc unless
# SIGN_IDENTITY names a certificate. --dist arranges the disk image with
# dmgbuild (pip install dmgbuild) and makes a plain one without it.
#
# TEST=Name makes a test build instead, work/native/meter/Name.app, with an
# identity of its own. It can run the scenes in Sources/Scenes.swift, and it
# can't quit any real app.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
out=${OUT:-build};app="$out/Quitsy.app";id=com.leolty.Quitsy
flags=(-O -enforce-exclusivity=unchecked);archs=("$(uname -m)")
if [[ -n "${TEST:-}" ]];then app="work/native/meter/$TEST.app";id="com.leolty.Quitsy.$TEST";flags+=(-DQUITSY_TEST)
elif [[ "${1:-}" == --dist ]];then archs=(arm64 x86_64);fi

objects="work/native/release/${TEST:-app}";mkdir -p "$objects"
jobs=();binaries=()
for arch in "${archs[@]}";do
  swiftc "${flags[@]}" -swift-version 5 -target "$arch-apple-macosx14.0" Sources/*.swift -o "$objects/$arch" & jobs+=($!)
  binaries+=("$objects/$arch")
done
for job in "${jobs[@]}";do wait "$job";done

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Wall"
lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/Quitsy"
cp App/AppIcon.icns LICENSE "$app/Contents/Resources/"
cp App/Wall/*.webp "$app/Contents/Resources/Wall/"
cp App/Info.plist "$app/Contents/Info.plist"
set_(){ plutil -replace "$1" -string "$2" "$app/Contents/Info.plist"; }
set_ CFBundleIdentifier "$id"
set_ CFBundleShortVersionString "$(cat VERSION)"
set_ CFBundleVersion "$(git rev-list --count HEAD 2>/dev/null || echo 1)"
if [[ -n "${SIGN_IDENTITY:-}" ]];then codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$app"
else codesign --force --sign - "$app";fi
codesign --verify --strict "$app"
echo "Built $app $(cat VERSION) ($(lipo -archs "$app/Contents/MacOS/Quitsy"))"
[[ "${1:-}" == --dist && -z "${TEST:-}" ]] || exit 0

rm -f "$out"/Quitsy.{dmg,zip}
ditto -c -k --keepParent --norsrc "$app" "$out/Quitsy.zip"
if command -v dmgbuild >/dev/null && [[ "$out" == build ]];then dmgbuild -s App/dmg.py Quitsy "$out/Quitsy.dmg" >/dev/null
else
  echo "Without dmgbuild the disk image has no background."
  stage="$(mktemp -d)";ditto "$app" "$stage/Quitsy.app";ln -s /Applications "$stage/Applications"
  hdiutil create -quiet -volname Quitsy -srcfolder "$stage" -format UDZO "$out/Quitsy.dmg";rm -rf "$stage"
fi
(cd "$out" && shasum -a 256 Quitsy.dmg Quitsy.zip | tee SHA256SUMS)
