#!/bin/sh
# Compila o app do Omarchy e o instala em ~/.local/bin/joystick-ai.
set -eu
DIR="$(cd "$(dirname "$0")" && pwd)"
"$DIR/swift.sh" build -c release --product joystick-ai --static-swift-stdlib
install -Dm755 "${XDG_CACHE_HOME:-$HOME/.cache}/joystick-ai/build/release/joystick-ai" "$HOME/.local/bin/joystick-ai"
echo "instalado em ~/.local/bin/joystick-ai"
