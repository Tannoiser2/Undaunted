# Undaunted

- Vista 3D (`scripts/mappa3d.gd`, `paesaggio3d.gd`, `effetti3d.gd`): piante di edifici e alberi in `tools/terreno3d.py`; soldati e trame da Ambush.
- BOT del solitario (`scripts/bot.gd`, `dati/bot.json`), prova con `tests/bot.gd`.

Versione digitale in Godot, tutta in italiano, di **Undaunted** (David Thompson e Trevor Benjamin, Osprey Games):
*Normandia*, *Nord Africa* e le missioni di *Rinforzi*.

Si gioca nel browser: <https://tannoiser2.github.io/Undaunted/>

## Che cosa c'è

- 39 missioni: 12 in Normandia, 12 in Nord Africa, 4 di Rinforzi e 11 varianti «+» con le unità di Rinforzi
- contro il computer (Recluta, Veterano, Esperto), in due sullo stesso schermo, online, oppure con la TV come tavolo e i telefoni come mano (QR code)
- campagna, tutorial in due lezioni guidate, regolamento completo, consigli, diario, replay finale
- forze equilibrate a scelta, tarate con partite automatiche (`dati/equilibrio.json`, `tests/equilibra.gd`)
- salvataggio sul dispositivo e su Firebase

## Struttura

- `scripts/motore.gd` regole; `scripts/ia.gd` avversario; `scripts/main.gd` interfaccia; `scripts/mappa.gd` mappa; `scripts/guida.gd` tutorial e regolamento
- `web/` pagina del gioco, pagina dei telefoni (`telefono.html`) e collegamento a Firebase
- `dati/dati.json` missioni, carte e pedine (generato da `tools/costruisci_dati.py`)
- `tools/prepara_grafica.py` carte italiane con la grafica originale; `tools/controlla_glifi.py` controllo dei font
- `tests/sim.gd` partite automatiche: `godot --headless --path . -s tests/sim.gd -- 4 1 1 N01,A001`

## Pubblicazione

`tools/costruisci_web.sh` crea `build/web`. Su GitHub la pubblicazione parte a mano (Actions) o con un commit che contiene `[pubblica]`.

I diritti del gioco e delle illustrazioni sono degli autori e di Osprey Games. Progetto amatoriale senza scopo di lucro.
