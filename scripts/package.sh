#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh
archive="build/The-Attic-$(uname -m).zip"
ditto -c -k --keepParent --norsrc "build/The Attic.app" "$archive"
unzip -tq "$archive"
shasum -a 256 "$archive"
