#!/bin/bash
# Builds build/Pipsqueaks.app.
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
out=${OUT:-build};app="$out/Pipsqueaks.app";id=com.leolty.TheAttic
flags=(-O -enforce-exclusivity=unchecked);archs=("$(uname -m)")
if [[ -n "${TEST:-}" ]];then app="work/native/meter/$TEST.app";id="com.leolty.Pipsqueaks.$TEST";flags+=(-DPIP_TEST)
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
lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/Pipsqueaks"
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
echo "Built $app $(cat VERSION) ($(lipo -archs "$app/Contents/MacOS/Pipsqueaks"))"
[[ "${1:-}" == --dist && -z "${TEST:-}" ]] || exit 0

rm -f "$out"/Pipsqueaks.{dmg,zip}
ditto -c -k --keepParent --norsrc "$app" "$out/Pipsqueaks.zip"
if command -v dmgbuild >/dev/null && [[ "$out" == build ]];then dmgbuild -s App/dmg.py Pipsqueaks "$out/Pipsqueaks.dmg" >/dev/null
else
  echo "Without dmgbuild the disk image has no background."
  stage="$(mktemp -d)";ditto "$app" "$stage/Pipsqueaks.app";ln -s /Applications "$stage/Applications"
  hdiutil create -quiet -volname Pipsqueaks -srcfolder "$stage" -format UDZO "$out/Pipsqueaks.dmg";rm -rf "$stage"
fi
(cd "$out" && shasum -a 256 Pipsqueaks.dmg Pipsqueaks.zip | tee SHA256SUMS)
