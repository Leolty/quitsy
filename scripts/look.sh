#!/bin/bash
# Plays scenes from Sources/Scenes.swift in a test build, side by side, and
# prints what they measured. Pictures land in work/measure.
#
#   scripts/look.sh look          every light, every question, 40 apps
#   scripts/look.sh idle real     memory, CPU and energy
#   scripts/look.sh film-quit     records the window, see scripts/pictures.sh
#   KEEP=1 scripts/look.sh …      keeps the test build and uses it next time
set -u
cd "$(dirname "$0")/.."
source scripts/environment.sh
mkdir -p work/native/home work/measure
[[ -n "${KEEP:-}" ]] || trap 'forget work/native/meter/Look.app' EXIT
[[ -n "${KEEP:-}" && -d work/native/meter/Look.app ]] || TEST=Look scripts/build.sh >/dev/null || exit 1
export HOME="$PWD/work/native/home" CFFIXED_USER_HOME="$PWD/work/native/home"
jobs=()
for scene in "$@";do
  work/native/meter/Look.app/Contents/MacOS/Quitsy --measure "$scene" >"work/measure/$scene.log" 2>&1 & jobs+=($!)
done
(sleep 100;kill "${jobs[@]}") >/dev/null 2>&1 & guard=$!;disown $guard
result=0
for job in "${jobs[@]}";do wait "$job" || result=1;done
pkill -P $guard;kill $guard 2>/dev/null
for scene in "$@";do echo "== $scene";cat "work/measure/$scene.log";done
exit $result
