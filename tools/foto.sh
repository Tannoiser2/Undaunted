#!/bin/bash
# Fotografa una schermata: tools/foto.sh uscita.png prova=menu [altri parametri]   (LARG e ALT cambiano la finestra)
cd "$(dirname "$0")/.."
O=$1; shift
timeout 90 xvfb-run -a -s "-screen 0 2400x1700x24" godot --path . --rendering-driver opengl3 --resolution ${LARG:-1600}x${ALT:-1000} -- foto=$O "$@" 2>&1 | grep -vE "godot-cpu-note|^$|Godot Engine|OpenGL|WARNING: .*(V-Sync|libpulse)|ALSA|at: |audio" | head -${RIGHE:-15}
