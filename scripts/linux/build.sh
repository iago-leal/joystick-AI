#!/bin/sh
# Compila o app do Omarchy e o instala em ~/.local/bin, com a janela do editor e a entrada no menu de aplicativos.
set -eu
# Substituído por https://github.com/iago-leal/omarchy-joystick-ai; instalar daqui sobrescreveria o app de lá.
if [ "${1:-}" != "--mesmo-assim" ]; then
    echo "este instalador foi substituído pelo repositório omarchy-joystick-ai; para usá-lo: $0 --mesmo-assim" >&2
    exit 1
fi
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
install -Dm644 "$RECURSOS/linux/joystick-ai.service" "$DADOS/systemd/user/joystick-ai.service"
systemctl --user daemon-reload
BARRA="$HOME/.config/omarchy/plugins/iagoleal.joystick-ai"
install -d "$BARRA/i18n"
install -m644 "$RECURSOS"/linux/barra/*.qml "$RECURSOS"/linux/barra/manifest.json "$BARRA/"
install -m644 "$RECURSOS"/linux/barra/i18n/* "$BARRA/i18n/"
# A IA altera os atalhos por aqui; o Claude abre o servidor junto com a conversa e o fecha no fim.
if command -v claude >/dev/null && ! claude mcp get joystick-ai >/dev/null 2>&1; then
    claude mcp add --scope user joystick-ai -- "$HOME/.local/bin/joystick-ai" mcp
fi
echo "ícone na barra (só na primeira vez): omarchy bar put iagoleal.joystick-ai --section right"
echo "instalado em ~/.local/bin/joystick-ai; o editor aparece no menu como Joystick AI"
