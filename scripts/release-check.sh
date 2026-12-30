#!/bin/bash
# Starts renamed copies of a finished build with data of their own: opened by
# hand twice (Startup), at login (Login), and left closed for a minute (Closed).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
base="$PWD/work/native/startup"
mkdir -p "$base" work/native/logs
trap 'forget "$base"/*/{One,Two}.app' EXIT
swiftc -parse-as-library Tests/ReleaseCheck.swift -o "$base/inspect"
check_release(){
  local test=$1 name copy
  # Always the same name: macOS keeps every one it has seen in its Menu Bar settings.
  local token="${TOKEN:-Copy}"
  local root="$base/$test"
  mkdir -p "$root"
  if [[ -e "$root/home" ]];then mv "$root/home" "$root/previous-$(uuidgen)";fi
  for name in One Two;do
    if [[ "$name" == Two && "$test" != Startup ]];then continue;fi
    copy="$root/$name.app"
    rm -rf "$copy"
    ditto "${OUT:-build}/Quitsy.app" "$copy"
    plutil -replace CFBundleIdentifier -string "com.leolty.Quitsy.ReleaseCheck.$test.$token" "$copy/Contents/Info.plist"
    plutil -replace CFBundleName -string "Study$test$name" "$copy/Contents/Info.plist"
    plutil -replace CFBundleDisplayName -string "Study$test$name" "$copy/Contents/Info.plist"
    codesign --force --sign - "$copy"
    codesign --verify --strict "$copy"
  done
  "$base/inspect" "$test" "$token" >"work/native/logs/$test.log" 2>&1
  grep -q '^PASS' "work/native/logs/$test.log"
}
tasks=()
for test in "${@:-Startup}";do
  check_release "$test" &
  tasks+=($!)
done
result=0
for pid in "${tasks[@]}";do wait "$pid" || result=1;done
exit "$result"
