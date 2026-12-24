#!/bin/bash
# Tools/evaluate.sh RUN photos... — runs the app's pipeline on this Mac; results in Evaluation/results/renders/RUN
set -e
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode-26.6.app/Contents/Developer}"
run=$1; shift
(cd Packages/WearstillVision && swift build -c release 2>&1 | grep -E 'error|Build') 
Packages/WearstillVision/.build/release/wearstill-eval Models "Evaluation/results/renders/$run" "$@" 2>/dev/null
