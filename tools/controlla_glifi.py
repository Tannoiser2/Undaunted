#!/usr/bin/env python3
"""Controlla che ogni carattere usato nei testi del gioco esista nei font (niente quadratini).

Uso: python3 tools/controlla_glifi.py
Legge le stringhe di scripts/*.gd e delle pagine web (gioco e telefono) e le confronta con i font
usati (Saira Stencil per i titoli, Cutive per i racconti, Saira Condensed per i testi). Esce con errore se manca qualcosa.
"""
import glob, os, re, sys
from fontTools.ttLib import TTFont

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
testi = []
for f in glob.glob(R + '/scripts/*.gd'):
    src = open(f, encoding='utf-8').read()
    src = '\n'.join(l for l in src.splitlines() if not l.strip().startswith('#'))
    testi += re.findall(r'"((?:[^"\\]|\\.)*)"', src)
for f in [R + '/web/shell.html', R + '/web/telefono.html', R + '/web/js/telefono.js']:
    src = open(f, encoding='utf-8').read()
    src = re.sub(r'(?<![:\'"])//[^\n]*', '', src)
    testi += re.findall(r">([^<>{}]+)<", src)
    testi += re.findall(r"'((?:[^'\\\n]|\\.)*)'", src)
    testi += re.findall(r'`([^`]*)`', src)
import json
def _tutte(v):
    if isinstance(v, str): testi.append(v)
    elif isinstance(v, list): [_tutte(x) for x in v]
    elif isinstance(v, dict): [_tutte(x) for x in v.values()]
for f in [R + '/dati/callisto.json']:
    _tutte(json.load(open(f, encoding='utf-8')))
caratteri = set(''.join(testi)) - set('\n\t\r^\\')
errori = 0
for font in sorted(glob.glob(R + '/assets/font/*.ttf')):
    cmap = TTFont(font).getBestCmap()
    manca = sorted(ch for ch in caratteri if ord(ch) not in cmap and ord(ch) > 31)
    nome = os.path.basename(font)
    if manca:
        print(f'{nome}: mancano {"".join(manca)!r} ' + ' '.join(f'U+{ord(c):04X}' for c in manca))
        errori += 1
    else:
        print(f'{nome}: tutti i {len(caratteri)} caratteri ci sono')
sys.exit(1 if errori else 0)
