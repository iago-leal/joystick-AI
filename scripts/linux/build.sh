#!/bin/sh
# Compila o app do Omarchy e o instala em ~/.local/bin, com a janela do editor e a entrada no menu de aplicativos.
set -eu
DIR="$(cd "$(dirname "$0")" && pwd)"
"$DIR/swift.sh" build -c release --product joystick-ai --static-swift-stdlib
install -Dm755 "${XDG_CACHE_HOME:-$HOME/.cache}/joystick-ai/build/release/joystick-ai" "$HOME/.local/bin/joystick-ai"
RECURSOS="$(cd "$DIR/../.." && pwd)/Resources"
DADOS="$HOME/.local/share"
EDITOR_WEB="$DADOS/joystick-ai/editor"
install -Dm755 "$RECURSOS/linux/joystick-ai-editor" "$HOME/.local/bin/joystick-ai-editor"
install -d "$EDITOR_WEB/figure" "$DADOS/applications"
install -m644 "$RECURSOS"/linux/editor/* "$EDITOR_WEB/"
install -m644 "$RECURSOS"/ControllerFigure/* "$EDITOR_WEB/figure/"
sed "s|@EDITOR@|$HOME/.local/bin/joystick-ai-editor|" "$RECURSOS/linux/joystick-ai.desktop" > "$DADOS/applications/joystick-ai.desktop"
echo "instalado em ~/.local/bin/joystick-ai; o editor aparece no menu como Joystick AI"
