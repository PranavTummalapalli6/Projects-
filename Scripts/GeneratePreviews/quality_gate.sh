#!/bin/sh
# Renders the visual quality-gate frames for one Rive reveal with the official CLI (headless, no login):
# progress 0/25/50/75/100, the reveal moment, the final state, Reduce Motion final, and tilt.
# Usage: Scripts/GeneratePreviews/quality_gate.sh royal_elephant [label]
set -eu
NAME="$1"; LABEL="${2:-current}"
cd "$(dirname "$0")/../.."
SRC="Animations/RiveSource/$NAME"; OUT="Animations/Previews/${NAME}_$LABEL"
mkdir -p "$OUT"
R=Scripts/BuildAnimations/rive.sh
shot() { f="$1"; shift; "$R" "$SRC" "$@" --screenshot="$OUT/$f" 2>&1 | grep -E "error|wrote|no property|mid-run" || true; }
for p in 0 25 50 75 100; do shot "progress_$(printf %03d $p).png" --data=interactionProgress=$p --advance=500ms; done
shot reveal_moment.png --data=interactionProgress=100 --advance=300ms --data=revealRequested=true --advance=550ms
shot final.png --data=interactionProgress=100 --advance=300ms --data=revealRequested=true --advance=3s
shot reduced_motion_final.png --data=reducedMotion=true --advance=100ms --data=revealRequested=true --advance=300ms
shot tilt_right.png --data=tiltX=1 --advance=300ms
python3 "Scripts/GeneratePreviews/contact_sheet.py" "$OUT"
