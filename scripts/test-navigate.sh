#!/bin/bash
# Sorting, choosing, quitting and arriving in the real window, with invented apps.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
mkdir -p work/native/home work/native/logs
TEST=Navigate scripts/build.sh
export HOME="$PWD/work/native/home" CFFIXED_USER_HOME="$PWD/work/native/home"
work/native/meter/Navigate.app/Contents/MacOS/Pipsqueaks --measure navigate | tee work/native/logs/navigate.txt
grep -q '^PASS' work/native/logs/navigate.txt
