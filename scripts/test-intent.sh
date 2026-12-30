#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
source scripts/environment.sh
mkdir -p work/native/home
trap 'forget_settings com.leolty.Quitsy.IntentTests' EXIT
files=()
for file in Sources/*.swift;do [[ $file == */main.swift ]] || files+=("$file");done
swiftc -j 5 -DQUITSY_TEST "${files[@]}" Tests/IntentTests.swift -o work/native/intent
HOME="$PWD/work/native/home" CFFIXED_USER_HOME="$PWD/work/native/home" work/native/intent
