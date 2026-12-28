#!/usr/bin/env python3
"""Grafica di Undaunted: Stalingrad dal modulo TTS: carte con i testi in italiano, tessere della città, pedine, segnalini.

Uso: python3 tools/grafica_stalingrad.py <cartella di lavoro> [carte tessere pedine segnalini]
La cartella di lavoro contiene ridotte/ (png del modulo ridotti, fogli delle carte CARTE_*), Images/ (jpg del modulo),
fogli.json, tiles72.json, altre2.json, png_sq.json (vedi tools/stalingrad/PIANO.md).
"""
import json, os, sys, re
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
W = sys.argv[1]
sys.argv = [sys.argv[0], '.', '.'] + sys.argv[2:]
sys.path.insert(0, R + '/tools')
import prepara_grafica as PG
PG.COL_F['de'] = (55, 135, 128)
PG.COL_F['su'] = (171, 40, 44)
D = json.load(open(R + '/dati/stalingrad.json'))
AZ = dict(PG.AZ, infiltra='Appostati', assalto='Assalto', riposiziona='Riposiziona', perlustra='Perlustra', sostegno='Sostegno',
    forza='Forza', pronti='Pronti', contraerea='Contraerea', fumo='Fumo', vigila='Vigila', fiamme='Lanciafiamme', bomba='Bomba',
    dirigi='Dirigi', demolisci='Demolisci')
TITOLI = {'Rifleman': 'FUCILIERE', 'Scout': 'ESPLORATORE', 'Machine Gunner': 'MITRAGLIERE', 'Engineer': 'GENIERE', 'Sniper': 'CECCHINO',
    'Sharpshooter': 'TIRATORE SCELTO', 'Romanian': 'ROMENO', 'Partisan': 'PARTIGIANO', 'Antitank Gun': 'CANNONE ANTICARRO',
    'Platoon Sergeant': 'SERGENTE DI PLOTONE', 'Squad Leader': 'CAPOSQUADRA', 'Platoon Guide': 'GUIDA DI PLOTONE',
    'Tank Commander': 'CAPOCARRO', 'Bomber': 'BOMBARDIERI', 'Artillery': 'ARTIGLIERIA', 'Night Witches': 'STREGHE DELLA NOTTE',
    'AAA Gun': 'CONTRAEREA', 'Low Morale': 'MORALE BASSO', 'Fog of War': 'NEBBIA DI GUERRA', 'Panzer III': 'PANZER III',
    'Panzer IV': 'PANZER IV', 'StuG': 'STUG', 'T34': 'T-34', 'T34-76 mod': 'T-34/76 MOD.', 'KV-1': 'KV-1', 'Command Post': ''}
fogli = json.load(open(W + '/fogli.json'))
_f = {}
def foglio(k):
    if k not in _f:
        _f[k] = Image.open(W + '/ridotte/' + fogli[k]).convert('RGB')
    return _f[k]
MAZZO = {('S', 'S'): 42, ('S', 'R'): 43, ('S', 'U'): 44, ('S', 'L'): 45, ('G', 'L'): 46, ('G', 'R'): 48, ('G', 'S'): 49, ('G', 'U'): 50}
def cid(des):
    """CardID TTS: posizione nell'ordine per designazione del suo mazzo (nei mazzi L/U/R la carta 0 è l'elenco)"""
    f, c = des[0], des[2]
    tutte = sorted(x for t in D['tipi'].values() for x in t['des'] if x[0] == f and x[2] == c)   # G-U-079 manca ma il suo numero resta vuoto
    i = tutte.index(des) + (0 if c == 'S' else 1)
    return MAZZO[(f, c)] * 100 + i

def ritaglio(des):
    if des == 'G-U-079':
        des = 'G-U-050'      # manca nel modulo: stessa carta (Panzer III con Assalto)
    n = cid(des); fg = foglio(str(n // 100)); w, h = fg.width / 10, fg.height / 7; i = n % 100
    return fg.crop((round(i % 10 * w), round(i // 10 * h), round(i % 10 * w + w), round(i // 10 * h + h))).resize((455, 631), Image.LANCZOS)

def paragrafo(a, box, testo, alto=19, col=(30, 28, 26)):
    """sostituisce il testo dentro un riquadro chiaro con l'italiano (a capo automatico)"""
    x0, y0, x1, y1 = box
    g = a[y0:y1, x0:x1].astype(int); M = np.zeros(a.shape[:2], np.uint8); M[y0:y1, x0:x1] = g.max(axis=2) < 150
    a = PG.pulisci(a, x0, y0, x1, y1, M, 5)
    im = Image.fromarray(a); d = ImageDraw.Draw(im); f = ImageFont.truetype(PG.FA, alto)
    righe = []; r = ''
    for w in testo.split():
        if f.getlength((r + ' ' + w).strip()) > x1 - x0 - 10:
            righe.append(r); r = w
        else:
            r = (r + ' ' + w).strip()
    righe.append(r)
    hh = alto * 1.18; y = (y0 + y1) / 2 - hh * len(righe) / 2
    for q in righe:
        d.text(((x0 + x1) / 2, y + hh / 2), q, font=f, fill=col, anchor='mm'); y += hh
    return np.array(im)

def cella(a, x0, x1, yc, testo, mezza=27, alto=21):
    """come prepara_grafica.cella, ma l'inchiostro è misurato rispetto al fondo della casella (anche quelle evidenziate)"""
    y0, y1 = int(yc - mezza), int(yc + mezza); g = a[y0:y1, x0:x1].astype(int)
    lum = g.max(axis=2)
    fondo = np.percentile(lum, 70)
    ink = (lum < min(150, fondo - 60)).astype(np.uint8)
    cyan = ((g[:, :, 2] - g[:, :, 1] > 12) & (g[:, :, 2] - g[:, :, 0] > 60)).astype(np.uint8)   # mirino azzurro della gittata
    ink |= cyan
    # bolli neri dei valori: dischi pieni, restano dopo un'apertura che cancella lettere e bordi sottili
    scuro = (lum < min(150, fondo - 60)).astype(np.uint8)
    from scipy import ndimage
    dischi = cv2.morphologyEx(ndimage.binary_fill_holes(scuro).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, lab, st, cen = cv2.connectedComponentsWithStats(dischi)
    bol = [i for i in range(1, n) if 18 <= st[i, 3] <= 42 and 18 <= st[i, 2] <= 90 and st[i, 4] > 250]
    # niente bordi delle caselle evidenziate
    ink[:3, :] = 0; ink[-3:, :] = 0; ink[:, :3] = 0; ink[:, -3:] = 0
    n2, lab2, st2, _ = cv2.connectedComponentsWithStats(ink)
    for i in range(1, n2):
        if st2[i, 3] > 44 or st2[i, 2] > 150:
            ink[lab2 == i] = 0
    xs = np.where(ink.any(axis=0))[0]
    if len(xs) == 0: return a, False
    cx = (xs[0] + xs[-1]) / 2; pezzo = None; base = None
    if bol:
        bx = max(0, min(st[i, 0] for i in bol) - 3); ye = [max(0, st[i, 1] - 2) for i in bol]; yb = [st[i, 1] + st[i, 3] + 2 for i in bol]
        fila = ink[min(ye):max(yb), :].any(axis=0); fila[:bx] = False
        xe = np.where(fila)[0]; xs = np.array([xs[0], xe[-1] if len(xe) else xs[-1]])
        pezzo = a[max(0, y0 + min(ye) - 3):y0 + max(yb) + 3, x0 + bx:x0 + min(xs[-1] + 4, x1 - x0)].copy(); py = max(0, y0 + min(ye) - 3); base = (min(ye) + max(yb)) / 2 + alto / 2
        xt = bx
    else:
        xt = x1 - x0
    # pulisce solo il testo a sinistra dei bolli (o tutto se non ce ne sono)
    M = np.zeros(a.shape[:2], np.uint8)
    sub = (lum < fondo - 35) | (cyan > 0)
    M[y0:y1, x0:x1] = cv2.dilate(sub.astype(np.uint8), np.ones((3, 3), np.uint8))
    a = PG.pulisci(a, x0, y0, x1, y1, M, 3)
    if base is None: base = mezza + alto / 2
    pw = pezzo.shape[1] + 7 if pezzo is not None else 0
    s, bl = PG.scritta(testo, PG.FA, alto, x1 - x0 - 6 - pw, (22, 20, 20), .66, .55)
    tot = s.width + pw; X = min(max(cx - tot / 2, 3), x1 - x0 - tot - 2) + x0
    im = Image.fromarray(a); im.paste(s, (round(X), round(y0 + base - bl)), s); a = np.array(im)
    if pezzo is not None:
        px = round(X + s.width + 7); z = a[py:py + pezzo.shape[0], px:px + pezzo.shape[1]]
        z[:] = pezzo[:, :z.shape[1]]
    return a, True

AREA_CP = {407: 'PIAZZA 9 GENNAIO', 607: 'ANSA SETTENTRIONALE', 301: 'ANSA MERIDIONALE', 103: 'Q.G. TEDESCO', 603: 'Q.G. SOVIETICO', 405: 'AREA DI RACCOLTA'}
LAYOUT = {'Rifleman': ['muovi', 'attacca', 'controlla'], 'Scout': ['esplora', 'attacca', 'ricognizione', 'nascondi'],
    'Machine Gunner': ['muovi', 'attacca', 'sopprimi'], 'Squad Leader': ['rinforza', 'ispira']}

def carta_st(des, t):
    im = ritaglio(des); a = np.array(im); h, w = a.shape[:2]
    if t['titolo'] == 'Command Post':
        im2 = Image.fromarray(a); d = ImageDraw.Draw(im2)
        a = PG.titolo(a, 48, 178, 24, w - 24, AREA_CP[t['cp'][0]], 30)
        a = paragrafo(a, (20, int(h * 0.80), w - 40, int(h * 0.925)), 'Posto di comando: %d.  Zona dei carri: %d.' % tuple(t['cp']), 19)
        return a
    if t.get('morale'):
        fs = PG.fascia(a, t['f'], 412); y0 = round(np.mean([f[0] for f in fs])); y1 = round(np.mean([f[1] for f in fs]))
        a = PG.titolo(a, y0, y1, 12, w - 12, 'MORALE BASSO', 29)
        return paragrafo(a, (98, y1 + 22, w - 98, h - 34), 'Se ce l\'hai in mano devi offrirla per l\'iniziativa. Non si gioca e non si mette al riparo.', 19)
    tre = len(t['az']) + (1 if t.get('via') else 0) >= 5
    fs = PG.fascia(a, t['f'], 409 if tre else 458); y0 = round(np.mean([f[0] for f in fs])); y1 = round(np.mean([f[1] for f in fs]))
    tit = TITOLI.get(t['titolo'], t['titolo'].upper())
    if tit:
        a = PG.titolo(a, y0, y1, 100 if (t['sq'] or t['titolo'] in ('Panzer III', 'Panzer IV', 'StuG', 'T34', 'T34-76 mod', 'KV-1')) else 12, w - 30, tit, 29)
    az = list(t['az'])
    if t.get('via'):
        az.append({'a': '_via'})
    n = len(az); r1, r2, r3 = y1 + 40, y1 + 92, y1 + 144
    cmd = t['cmd']
    if t.get('morale'):
        return a
    if t['titolo'] == 'Fog of War':
        return a
    if t['titolo'] == 'Command Post':
        a = paragrafo(a, (30, int(h * 0.62), w - 60, int(h * 0.72)), 'Posto di comando: %d    Zona carri: %d' % tuple(t['cp']), 20)
        return a
    tit0 = t['titolo']
    if t['classe'] == 'R' or (tit0 == 'Squad Leader' and len(az) == 1):
        # riserve e feriti: le caselle sono quelle della carta normale (le azioni barrate restano barrate)
        base = LAYOUT[tit0]
        nb = len(base)
        if tit0 == 'Squad Leader':
            slot = [(130, 330, r1), (130, 330, r2)]
        elif nb == 3:
            slot = [(28, 222, r1), (234, 428, r1), (118, 338, r2)]
        else:
            slot = [(28, 222, r1), (234, 428, r1), (28, 222, r2), (234, 428, r2)]
        pos = []; az2 = []
        for z in az:
            if z['a'] in base:
                pos.append(slot[base.index(z['a'])]); az2.append(z)
        az = az2
    elif tit0 in ('Antitank Gun', 'Platoon Guide') or (cmd and n <= 2):
        pos = [(130, 330, r1), (130, 330, r2), (130, 330, r3)]
    elif tit0 in ('Bomber', 'Artillery', 'Night Witches'):
        pos = [(130, 330, r1), (130, 330, r2 + 4)]
    elif cmd and n == 3:
        pos = [(140, 320, r1), (52, 236, r2), (246, 428, r2)]
    elif cmd:
        pos = [(130, 330, y1 + 49)]
    elif n <= 3:
        pos = [(28, 222, r1), (234, 428, r1), (118, 338, r2)]
    elif n == 4:
        pos = [(28, 222, r1), (234, 428, r1), (28, 222, r2), (234, 428, r2)]
    else:
        pos = [(28, 222, r1), (234, 428, r1), (28, 222, r2), (234, 428, r2), (118, 338, r3)]
    err = []
    for (x0, x1, yc), z in zip(pos, az):
        if z['a'] == '_via':
            a = paragrafo(a, (x0 + 4, int(yc - 32), x1 - 4, int(yc + 32)), 'Via a fine partita', 19)
            continue
        nome = AZ[z['a']]
        if z['a'] == 'sopprimi' and z.get('area'):
            nome = 'Soppress. area'
        a, ok = cella(a, x0, x1, yc, nome)
        if not ok: err.append(z['a'])
    if err: print('  senza testo', des, err)
    return a

def carte():
    fatti = 0
    for t in D['tipi'].values():
        for des, k in zip(t['des'], t['carte']):
            p = f'{R}/assets/carte/{k}.webp'
            a = carta_st(des, t)
            PG.salva(PG.angoli(a, 24), p); fatti += 1
    # dorsi
    for f, n in (('de', 'G'), ('su', 'S')):
        pass
    print(fatti, 'carte')

def tessere():
    T72 = json.load(open(W + '/tiles72.json')); A2 = json.load(open(W + '/altre2.json')); PS = json.load(open(W + '/png_sq.json'))
    for cod, d in D['tessere'].items():
        k = d['img']; i = int(k[1:])
        if k[0] == 'f': p = W + '/Images/' + T72[i][2]
        elif k[0] == 'b': p = W + '/Images/' + A2['big'][i]
        else: p = W + '/ridotte/' + PS[i]
        PG.salva(Image.open(p).convert('RGB').resize((560, 560), Image.LANCZOS), f'{R}/assets/tessere/st{cod}.webp', 86)
    print(len(D['tessere']), 'tessere')

if __name__ == '__main__':
    q = sys.argv[3:] or ['carte', 'tessere']
    for n in q: print(n); globals()[n]()
