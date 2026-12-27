#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p work/tmp work/module-cache
export TMPDIR="$PWD/work/tmp" CLANG_MODULE_CACHE_PATH="$PWD/work/module-cache" SWIFT_MODULECACHE_PATH="$PWD/work/module-cache"
swiftc Sources/Visits.swift Tests/VisitsTests.swift -o work/visits
work/visits
scripts/build.sh
"build/The Attic.app/Contents/MacOS/Attic" --verify
