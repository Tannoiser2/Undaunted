#!/usr/bin/env python3
"""Riquadri delle azioni sulle carte di Stalingrad (per toccarle nel gioco): stessa impaginazione di
tools/grafica_stalingrad.py, letta sulle carte già fatte. Scrive dati/stalingrad_celle.json {designazione: [[x, y, w, h], ...]}."""
import json, os, sys
import numpy as np
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
sys.argv = [sys.argv[0], '.', '.']
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prepara_grafica as PG
PG.COL_F['de'] = (55, 135, 128); PG.COL_F['su'] = (171, 40, 44)
D = json.load(open(R + '/dati/stalingrad.json'))
LAYOUT = {'Rifleman': ['muovi', 'attacca', 'controlla'], 'Scout': ['esplora', 'attacca', 'ricognizione', 'nascondi'], 'Machine Gunner': ['muovi', 'attacca', 'sopprimi'],
          'Squad Leader': ['rinforza', 'ispira']}
out = {}
for k, t in D['tipi'].items():
    if not t['az'] or t.get('morale') or t['titolo'] in ('Fog of War', 'Command Post'):
        continue
    for des in t['des']:
        p = R + '/assets/carte/st_%s.webp' % des
        a = np.array(Image.open(p).convert('RGB').resize((455, 631)))
        az = list(t['az']); n = len(az) + (1 if t.get('via') else 0)
        tre = n >= 5
        fs = PG.fascia(a, t['f'], 409 if tre else 458); y1 = round(np.mean([f[1] for f in fs]))
        r1, r2, r3 = y1 + 40, y1 + 92, y1 + 144
        cmd = t['cmd']; tit0 = t['titolo']
        if t['classe'] == 'R' or (tit0 == 'Squad Leader' and len(az) == 1):
            base = LAYOUT[tit0]; nb = len(base)
            if tit0 == 'Squad Leader': slot = [(130, 330, r1), (130, 330, r2)]
            elif nb == 3: slot = [(28, 222, r1), (234, 428, r1), (118, 338, r2)]
            else: slot = [(28, 222, r1), (234, 428, r1), (28, 222, r2), (234, 428, r2)]
            pos = [slot[base.index(z['a'])] if z['a'] in base else (0, 0, 0) for z in az]
        elif tit0 in ('Antitank Gun', 'Platoon Guide') or (cmd and n <= 2): pos = [(130, 330, r1), (130, 330, r2), (130, 330, r3)]
        elif tit0 in ('Bomber', 'Artillery', 'Night Witches'): pos = [(130, 330, r1), (130, 330, r2 + 4)]
        elif cmd and n == 3: pos = [(140, 320, r1), (52, 236, r2), (246, 428, r2)]
        elif cmd: pos = [(130, 330, y1 + 49)]
        elif n <= 3: pos = [(28, 222, r1), (234, 428, r1), (118, 338, r2)]
        elif n == 4: pos = [(28, 222, r1), (234, 428, r1), (28, 222, r2), (234, 428, r2)]
        else: pos = [(28, 222, r1), (234, 428, r1), (28, 222, r2), (234, 428, r2), (118, 338, r3)]
        out[des] = [[x0, yc - 25, x1 - x0, 50] for (x0, x1, yc) in pos[:len(az)]]
json.dump(out, open(R + '/dati/stalingrad_celle.json', 'w'), separators=(',', ':'))
print(len(out), 'carte')
