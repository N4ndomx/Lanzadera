#!/usr/bin/env bash
# Genera lanzadera-<versión>.plasmoid: compila las traducciones y comprime package/.
# Lo usan instalar.sh y el workflow de GitHub Actions.
set -euo pipefail
cd "$(dirname "$0")"

ID=$(python3 -c 'import json;print(json.load(open("package/metadata.json"))["KPlugin"]["Id"])')
VERSION=$(python3 -c 'import json;print(json.load(open("package/metadata.json"))["KPlugin"]["Version"])')
OUT="lanzadera-$VERSION.plasmoid"

python3 translate/compilar.py "$ID"

# Un .plasmoid es un zip con el contenido de package/ (metadata.json en la raíz).
rm -f lanzadera*.plasmoid
(cd package && zip -qr "../$OUT" .)
echo "Paquete creado: $(pwd)/$OUT"
