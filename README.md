# Undaunted

- Vista 3D (`scripts/mappa3d.gd`, `paesaggio3d.gd`, `effetti3d.gd`): piante di edifici e alberi in `tools/terreno3d.py`; soldati e trame da Ambush.
- BOT del solitario (`scripts/bot.gd`, `dati/bot.json`), prova con `tests/bot.gd`.

Versione digitale in Godot, tutta in italiano, di **Undaunted** (David Thompson e Trevor Benjamin, Osprey Games):
*Normandia*, *Nord Africa*, le missioni di *Rinforzi*, *Undaunted 2200: Callisto* (fantascienza: Breakers contro LFA) e la campagna di *Undaunted: Stalingrad*.

Si gioca nel browser: <https://tannoiser2.github.io/Undaunted/>

## Che cosa c'è

- 39 missioni: 12 in Normandia, 12 in Nord Africa, 4 di Rinforzi e 11 varianti «+» con le unità di Rinforzi
- Stalingrad 1942: la campagna completa di 15 partite (36 scenari e il finale): stati e briefing dei due libri, città che si trasforma (edifici danneggiati, fortificazioni), perdite permanenti con le riserve, veterani, Morale basso, squadre integrate, rotta e Rotta Totale, carri, mine, sorveglianza, fumo, gallerie, punti missione; nella vista 3D ogni tessera alza gli edifici disegnati (interi sulla A, sventrati sulla B, macerie sulla C, ricalcati in `tools/stalingrad/edifici.txt`) (motore `scripts/motore_st.gd`, campagna `scripts/campagna_st.gd`, IA `scripts/ia_stalingrad.gd`)
- Callisto 2200: 8 missioni sulle tavole originali a spazi irregolari, con dadi d8/d10/d12, mech, squadre, strutture, porte, ponti e interferenza (IA dedicata in `scripts/ia_callisto.gd`); vista 3D sulla tavola: edifici, moduli, cupole, serbatoi e macchinari ricalcati in `tools/callisto/edifici.txt` (`tools/edifici_callisto.py` -> `dati/callisto3d.json`) col disegno della tavola sui tetti, paratie e varchi nelle stazioni, soldati corazzati, mech e mezzi dei Breakers, strutture, civili e porte stagne
- contro il computer (Recluta, Veterano, Esperto), in due sullo stesso schermo, online, oppure con la TV come tavolo e i telefoni come mano (QR code)
- campagna, tutorial in due lezioni guidate, regolamento completo, consigli, diario, replay finale
- forze equilibrate a scelta, tarate con partite automatiche (`dati/equilibrio.json`, `tests/equilibra.gd`)
- salvataggio sul dispositivo e su Firebase

## Struttura

- `scripts/motore.gd` regole; `scripts/ia.gd` avversario; `scripts/main.gd` interfaccia; `scripts/mappa.gd` mappa; `scripts/guida.gd` tutorial e regolamento
- `web/` pagina del gioco, pagina dei telefoni (`telefono.html`) e collegamento a Firebase
- `dati/dati.json` missioni, carte e pedine (generato da `tools/costruisci_dati.py`); `dati/callisto.json` per Callisto (`tools/costruisci_callisto.py`, spazi delle tavole in `tools/callisto/`, grafica da `tools/grafica_callisto.py`); `dati/stalingrad.json` per Stalingrad (`tools/costruisci_stalingrad.py` dalle trascrizioni in `tools/stalingrad/`, grafica italiana da `tools/grafica_stalingrad.py`, riquadri delle carte da `tools/celle_stalingrad.py`)
- `tools/prepara_grafica.py` carte italiane con la grafica originale; `tools/controlla_glifi.py` controllo dei font
- `tests/sim.gd` partite automatiche: `godot --headless --path . -s tests/sim.gd -- 4 1 1 N01,A001`; `tests/callisto.gd` partite a caso sulle missioni di Callisto; `tests/st_campagna.gd` una campagna di Stalingrad intera a caso, `tests/st_ia.gd` IA contro IA (SCEN=121)

## Pubblicazione

`tools/costruisci_web.sh` crea `build/web`. Su GitHub la pubblicazione parte a mano (Actions) o con un commit che contiene `[pubblica]`.

I diritti del gioco e delle illustrazioni sono degli autori e di Osprey Games. Progetto amatoriale senza scopo di lucro.
