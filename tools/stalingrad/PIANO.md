# Undaunted: Stalingrad — piano di lavoro

Materiale (sul Mac, cartella connessa /Volumes/SABRENT 4 TB NVMe/LUDOTECA/Undaunted, sottocartella `_estratti/`):
- `_estratti/stalingrad/Mods/PDF`: regolamento (32 pp, testo in /home/claude/src/testi/stalingrad_regole.txt),
  libro scenari tedesco (b1, 47 foto), sovietico (b2, 47 foto), libro mappe (b3, 39 scansioni).
  Pagine renderizzate in /home/claude/src/st/pag/bN-PP.jpg (130 dpi), OCR in /home/claude/src/st/ocr/bN-PP.txt
- Immagini TTS: /home/claude/src/st/Images (jpg) e /home/claude/src/st/ridotte (png ridotti a 1400px; CARTE_* = fogli carte 10x7 a 4096px)
- carte_tts.json / fogli.json / ordine_carte.json in /home/claude/src/st

Trascrizioni (in questo repo, tools/stalingrad/):
- `tessere.txt`: 129 tessere (codice, copertura, E bcop difesa imp nome, F fortificazione). Prefisso immagine:
  fN = tiles72.json[N][2] in Images; bN = altre2.json['big'][N] in Images; pN = png_sq.json[N] in ridotte.
- `carte.txt`: tutte le carte (designazione|ini|titolo|squadra|azioni). CardID TTS = mazzo*100 + posizione nell'ordine
  per designazione (mazzi: 42 S-S, 43 S-R, 44 S-U, 45 S-L, 46 G-L, 48 G-R, 49 G-S, 50 G-U; in R/U/L la posizione 0 è la carta elenco).
  G-U-079 manca nel modulo TTS (5053): usare un'immagine simile.
- `mappe.txt` (da fare): impianto di ogni scenario dal libro mappe.
- `scenari.txt` (da fare): schede scenario (#011…) e briefing per stato (1a…, END-A…) dai due libri.

Regole nuove da implementare: rotta (pedine non tolte, segnalino rotta, spostamento del nemico), Rotta Totale (tutti i
Fucilieri in rotta), Ritirata, punti missione, edifici danneggiabili (A->B->C città trasformata permanente), fortificazioni
(copertura F per chi controlla), copertura edificio (attaccante su altra tessera), tunnel, mine sui bordi (AP/AT), overwatch,
fumo, veicoli (difesa corazzata, imp), azioni: Guide, Stalk, Force, Assault, Reposition, Explore, Support, Ready, Antiair,
Bomb (tessera, anche proprie), Area Suppress, Grenade, Flame, Demo, Antitank, Smoke, Mine, Overwatch, Inspire (non potenziate).
Campagna: stato (1a…), pool disponibile/rimossi per fazione, città attuale (72 tessere), aree controllate, fase campagna
(vittoria, perdite permanenti con tabella 0/1-4/5-9/10+ -> 0/1/2/3, riserve, 2 potenziamenti), Morale basso, squadre integrate.

Stato (29/12): trascritti tessere.txt, carte.txt, mappe.txt (tutti gli scenari + #151 città intera; mancano le mappe
"entry 500" dei due libri per l'aggiramento di #091/#092: tedesca a b1-32 (pag. 33), sovietica in b2-32), scenari.txt (G e S),
stati.txt (tabella stati->briefing), briefing.txt (istruzioni di campagna). OCR dei briefing in testi/briefing_*_ocr.json.
Prossimo: tools/costruisci_stalingrad.py -> dati/stalingrad.json; grafica carte/tessere/pedine; motore.
