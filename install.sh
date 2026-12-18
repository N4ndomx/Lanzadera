#!/usr/bin/env bash
# Instala (o actualiza) Lanzadera para el usuario actual y empaqueta el .plasmoid.
set -euo pipefail
cd "$(dirname "$0")"

./build.sh

ID=$(python3 -c 'import json;print(json.load(open("package/metadata.json"))["KPlugin"]["Id"])')

if kpackagetool6 -t Plasma/Applet -l | grep -qx "$ID"; then
    kpackagetool6 -t Plasma/Applet -u package
else
    kpackagetool6 -t Plasma/Applet -i package
fi

echo "Si Plasma ya tenía el widget cargado, reinicia el escritorio con:"
echo "  systemctl --user restart plasma-plasmashell"
