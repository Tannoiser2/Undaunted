#!/usr/bin/env python3
"""Legge tools/callisto/edifici.txt (edifici e oggetti ricalcati sulle tavole di Callisto) e scrive dati/callisto3d.json
per la vista 3D: {"c01": {"o": [[tipo, x0, y0, x1, y1, angolo], ...], "interni": "*" | "y>740" | [nomi]}, ...}"""
import json, os
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = {}
cur = None
for l in open(R + '/tools/callisto/edifici.txt'):
    l = l.split('#')[0].strip()
    if not l:
        continue
    if l.endswith(':') and ' ' not in l:
        cur = out.setdefault(l[:-1], {'o': [], 'interni': []})
        continue
    if l.startswith('interni:'):
        v = l.split(':', 1)[1].strip()
        cur['interni'] = v if (v == '*' or v.startswith('y>')) else v.split()
        continue
    p = l.split()
    cur['o'].append([p[0]] + [int(x) for x in p[1:5]] + [int(p[5]) if len(p) > 5 else 0])
json.dump(out, open(R + '/dati/callisto3d.json', 'w'), separators=(',', ':'))
print({k: len(v['o']) for k, v in out.items()})
