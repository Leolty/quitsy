#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
ATTIC_STAGING=1 scripts/build.sh
mkdir -p build
archive="build/The-Attic-0.2.0-$(uname -m).zip"
ditto -c -k --keepParent --norsrc "work/staged/The Attic.app" "$archive"
unzip -tq "$archive"
shasum -a 256 "$archive"
