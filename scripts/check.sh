#!/bin/bash
# Everything, for a Mac with a screen: scripts/test.sh, and three suites that
# use the real window. They open and quit only their own small fixtures.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
mkdir -p work/native/logs
suites=(model intent quit takeover navigate);jobs=()
for suite in "${suites[@]}";do
  script="scripts/test-$suite.sh";[[ $suite == model ]] && script=scripts/test.sh
  bash "$script" >"work/native/logs/$suite.log" 2>&1 & jobs+=($!)
done
result=0
for i in "${!suites[@]}";do
  if wait "${jobs[$i]}";then echo "PASS ${suites[$i]}";else echo "FAIL ${suites[$i]}";result=1;fi
  grep -v "replacing existing" "work/native/logs/${suites[$i]}.log" || true
done
exit "$result"
