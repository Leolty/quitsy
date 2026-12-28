#!/bin/bash
# Everything that can be checked without a window.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/environment.sh
mkdir -p work/native/data
one(){ swiftc "Sources/$1.swift" "Tests/$1Tests.swift" -o "work/native/$1" && "work/native/$1"; }
# The app without its entry point, for the suites that need all of it.
all=();for file in Sources/*.swift;do [[ $file == */main.swift ]] || all+=("$file");done
many(){ swiftc -j 4 "${all[@]}" "Tests/$1.swift" -o "work/native/$1" && "work/native/$1"; }
jobs=()
for type in Usage Visits;do one "$type" & jobs+=($!);done
for type in Wall Kin Continuity Errands;do many "${type}Tests" & jobs+=($!);done
result=0
for job in "${jobs[@]}";do wait "$job" || result=1;done
exit "$result"
