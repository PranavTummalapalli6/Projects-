#!/bin/sh
# Runs the official Rive CLI on this Intel Mac through Docker (see docs/RIVE_SETUP.md).
# The macOS CLI ships for Apple Silicon only; the Linux x86_64 build runs natively in Docker here,
# rendering with Mesa (software EGL), so --verify, --test and --screenshot work headless.
# Usage: Scripts/BuildAnimations/rive.sh <rive args...>   (paths relative to the repo root)
# Local runs need no Rive account and cost nothing. --publish needs `rive login` (see RIVE_SETUP.md).
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RIVE_VERSION="${RIVE_VERSION:-1.14.1}"
BIN="$HOME/.rive-linux/$RIVE_VERSION"
[ -x "$BIN/rive" ] || { echo "Rive CLI $RIVE_VERSION not found in $BIN (see docs/RIVE_SETUP.md)" >&2; exit 1; }
mkdir -p "$HOME/.rive-linux/home"
docker image inspect bodh-rive-cli >/dev/null 2>&1 || \
  docker build --platform linux/amd64 -t bodh-rive-cli -f "$ROOT/Animations/Tooling/Dockerfile.rive" "$ROOT/Animations/Tooling" >&2
TTY=""; [ -t 0 ] && [ "${RIVE_INTERACTIVE:-0}" = 1 ] && TTY="-it"
# stdin is closed unless RIVE_INTERACTIVE=1 (needed only for `rive login`), so first-run
# prompts can never hang a script.
if [ -n "$TTY" ]; then
  exec docker run --rm $TTY -v "$BIN:/opt/rive:ro" -v "$ROOT:/work" -v "$HOME/.rive-linux/home:/root" -w /work bodh-rive-cli "$@"
fi
exec docker run --rm -v "$BIN:/opt/rive:ro" -v "$ROOT:/work" -v "$HOME/.rive-linux/home:/root" -w /work bodh-rive-cli "$@" </dev/null
