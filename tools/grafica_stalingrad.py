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

PIC = json.load(open(W + '/altre2.json'))['small']
def img_small(i):
    x = PIC[i]; return Image.open(W + '/Images/' + x if os.path.exists(W + '/Images/' + x) else W + '/ridotte/' + x).convert('RGB')
NOMI_P = dict(fu='FUCILIERI', es='ESPLORATORI', mi='MITRAGLIERI', gn='GENIERI', cec='CECCHINI', tir='TIRATORI', rom='ROMENI', par='PARTIGIANI', acc='ANTICARRO')
PED = dict(de_gnac=4, de_miac=6, de_fuac=8, de_esac=10, de_gna=12, de_mia=14, de_fua=16, de_esa=18, de_gnbc=20, de_mibc=22, de_fubc=24, de_esbc=26,
  de_gnb=28, de_mib=30, de_fub=32, de_esb=34, de_gnc=36, de_mic=38, de_fuc=40, de_esc=42, de_rom=44, de_tir=46, de_cec=48,
  de_p3s=50, de_p4s=51, de_p3t=52, de_p4t=53, de_sgt=54,
  su_miac=0, su_fuac=2, su_esac=55, su_gna=57, su_mia=59, su_acc=61, su_fua=63, su_esa=65, su_mibc=67, su_fubc=69, su_esbc=71, su_gnb=73, su_mib=75, su_fub=77,
  su_esb=79, su_mic=81, su_fuc=83, su_esc=85, su_par=87, su_tir=89, su_cec=91, su_kvt=93, su_t34t=94, su_t76t=95)
def tondo(im, n=344):
    im = im.resize((n, n), Image.LANCZOS).convert('RGBA'); m = Image.new('L', (n * 4, n * 4)); ImageDraw.Draw(m).ellipse((10, 10, n * 4 - 10, n * 4 - 10), fill=255)
    im.putalpha(m.resize((n, n), Image.LANCZOS)); return im
def traduci_pedina(im, k):
    a = np.array(im.resize((344, 344), Image.LANCZOS)); f = k[:2]; tipo = re.sub(r'[abc]+$', '', k[3:]) if k[3:5] in ('fu', 'es', 'mi', 'gn') else k[3:]
    if tipo not in NOMI_P: return Image.fromarray(a)
    y0, y1, x0, x1 = 168, 224, 16, 328; z = a[y0:y1, x0:x1].astype(int)
    if f == 'de':   # lettere chiare sulla fascia verde (anche a righe)
        M = (z.min(axis=2) > (178 if tipo == 'tir' else 200)).astype(np.uint8); col = (250, 248, 238)
    else:           # lettere rosse su bianco (anche a righe rosate)
        M = ((z[:, :, 0] - z[:, :, 2] > (55 if tipo == 'tir' else 90)) & (z[:, :, 1] < (150 if tipo == 'tir' else 110))).astype(np.uint8); col = (196, 34, 40)
    M = cv2.morphologyEx(M, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    rows = np.where(M.sum(axis=1) > 3)[0]
    if len(rows) == 0: return Image.fromarray(a)
    ry0, ry1 = rows.min(), rows.max() + 1; G = np.zeros((344, 344), np.uint8); G[y0:y1, x0:x1] = M
    a = PG.pulisci(a, x0, y0 + ry0 - 3, x1, y0 + ry1 + 3, G, 9 if tipo == 'tir' else 5)
    s, bl = PG.scritta(NOMI_P[tipo], PG.FT, (ry1 - ry0) * .95, 258, col, .9); o = Image.fromarray(a)
    o.paste(s, (172 - s.width // 2, round(y0 + ry1 - bl)), s); return o
def pedine():
    for k, i in PED.items():
        PG.salva(tondo(traduci_pedina(img_small(i), k)), f'{R}/assets/pedine/st_{k}.webp', 90)
        if i not in (50, 51, 52, 53, 54, 93, 94, 95):
            PG.salva(tondo(traduci_pedina(img_small(i + 1), k)), f'{R}/assets/pedine/st_{k}_s.webp', 88)
    print(len(PED), 'pedine')
RESTO = json.load(open('/tmp/resto.json')) if os.path.exists('/tmp/resto.json') else []
def segnalini():
    S = R + '/assets/segnalini/'
    def r(i): return Image.open(W + '/' + RESTO[i]).convert('RGB')
    def tondo2(im, n=200): return tondo(im, n)
    for n, i in dict(st_de_ctl=38, st_de_esp=37, st_su_ctl=43, st_su_esp=42, st_de_fumoA=34, st_de_fumoB=36, st_de_fumo2=35, st_su_fumoA=40, st_su_fumoB=41, st_su_fumo2=39).items():
        PG.salva(tondo2(r(i)), S + n + '.webp', 90)
    def ritaglia(im, n):   # sagome non rotonde su fondo nero o grigio: maschera dal colore del fondo
        a = np.array(im); bg = a[2, 2].astype(int); m = (np.abs(a.astype(int) - bg).sum(axis=2) > 40).astype(np.uint8) * 255
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)); c = max(cv2.findContours(m, 0, 2)[0], key=cv2.contourArea)
        M = np.zeros_like(m); cv2.drawContours(M, [c], -1, 255, -1); M = cv2.GaussianBlur(cv2.erode(M, np.ones((3, 3), np.uint8)), (3, 3), 0)
        o = im.convert('RGBA'); o.putalpha(Image.fromarray(M)); x, y, w, h = cv2.boundingRect(c); o = o.crop((x, y, x + w, y + h)); o.thumbnail((n, n), Image.LANCZOS); return o
    for n, i in dict(st_vig_deA=9, st_vig_deB=10, st_vig_suA=4, st_vig_suB=27, st_tunnel=22, st_mp1=20, st_mp0=21).items():
        PG.salva(ritaglia(r(i), 220), S + n + '.webp', 90)
    for n, i in dict(st_mina_de_A=11, st_mina_de_Ax=12, st_mina_de_B=13, st_mina_de_Bx=14, st_mina_de_C=8, st_mina_de_Cx=7, st_mina_de_=6, st_mina_de_x=5,
                     st_mina_su_A=23, st_mina_su_Ax=24, st_mina_su_B=25, st_mina_su_Bx=26).items():
        PG.salva(ritaglia(r(i), 220), S + n + '.webp', 90)
    for n, i in dict(st_ob1=16, st_ob2=18, st_ob3=19, st_fuga=17).items():
        PG.salva(PG.angoli(np.array(r(i).resize((220, 220), Image.LANCZOS)), 18), S + n + '.webp', 90)
    for n, i in dict(st_de_band=0, st_su_band=1, st_de_vit=2, st_su_vit=3).items():
        PG.salva(tondo2(r(i)) if n.endswith('vit') else r(i).resize((240, 160), Image.LANCZOS), S + n + '.webp', 90)
    for f, i in (('de', 32), ('su', 33)):
        PG.salva(PG.angoli(np.array(r(i).resize((455, 631), Image.LANCZOS)), 24), f'{R}/assets/carte/st_dorso_{f}.webp')
    print('segnalini')

if __name__ == '__main__':
    q = sys.argv[3:] or ['carte', 'tessere']
    for n in q: print(n); globals()[n]()
