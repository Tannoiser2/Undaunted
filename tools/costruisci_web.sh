#!/bin/bash
# Esporta il gioco (Godot web) in build/web con la pagina, i ponti JavaScript, la pagina dei telefoni, le immagini e i font.
# Uso: tools/costruisci_web.sh [comando godot]
set -e
cd "$(dirname "$0")/.."
GODOT=${1:-godot}
rm -rf build/web
mkdir -p build/web/img build/web/font
touch build/.gdignore
$GODOT --headless --path . --import >/dev/null 2>&1 || true
$GODOT --headless --path . --export-release "Web" build/web/index.html
test -f build/web/index.pck
cp -r web/js web/css web/telefono.html build/web/
cp assets/font/*.ttf build/web/font/
# immagini per la pagina d'avvio e per i telefoni
for d in carte pedine tessere segnalini tavole; do mkdir -p build/web/img/$d; cp assets/$d/*.webp build/web/img/$d/; done
cp ludoteca/copertina.webp build/web/img/
cp dati/dati.json build/web/dati.json
cp dati/callisto.json build/web/callisto.json
cp dati/stalingrad.json build/web/stalingrad.json
# numero di versione (data e ora) per non far usare al browser i file vecchi
V=$(date -u +%Y%m%d%H%M)
sed -i "s/__VERSIONE__/$V/g" build/web/index.html
sed -i -E "s#(from '\./[a-z_]+\.js)'#\\1?v=$V'#g" build/web/js/*.js
sed -i "s#js/telefono.js#js/telefono.js?v=$V#; s#css/telefono.css#css/telefono.css?v=$V#" build/web/telefono.html
touch build/web/.nojekyll
echo "Pronto in build/web"
