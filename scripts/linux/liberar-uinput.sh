#!/bin/sh
# Instala a regra do udev que libera o /dev/uinput; pede a senha uma vez, numa janela.
set -eu
REGRA="$(cd "$(dirname "$0")/../.." && pwd)/Resources/linux/70-joystick-ai.rules"
exec pkexec sh -c 'install -m 644 "$1" /etc/udev/rules.d/70-joystick-ai.rules &&
    echo uinput > /etc/modules-load.d/joystick-ai.conf && modprobe uinput &&
    udevadm control --reload && udevadm trigger --action=add /sys/devices/virtual/misc/uinput && udevadm settle' sh "$REGRA"
