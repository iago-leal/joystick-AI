#!/bin/sh
# Roda o Swift oficial num contêiner, já que o Arch não o empacota. Ex.: scripts/linux/swift.sh test
set -eu
cd "$(dirname "$0")/../.."
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/joystick-ai/build"
mkdir -p "$CACHE"
ACAO="$1"; shift
exec podman run --rm -v "$PWD:/src:ro" -v "$CACHE:/build" -w /src docker.io/library/swift:6.2 \
    swift "$ACAO" --scratch-path /build "$@"
