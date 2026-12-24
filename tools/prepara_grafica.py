#!/usr/bin/env python3
"""Ricava dal materiale dei moduli TTS la grafica del gioco e traduce in italiano i testi stampati.

Uso: python3 tools/prepara_grafica.py <cartella modulo Normandy> <cartella modulo North Africa>
Le carte restano quelle originali: si cancella solo il testo inglese (ricostruendo la carta sotto) e si scrive
l'italiano nello stesso punto; numeri, simboli, disegni e nomi dei soldati non vengono toccati.
"""
import glob, json, os, re, sys
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont
Image.MAX_IMAGE_PIXELS = None
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
NO, AF = sys.argv[1], sys.argv[2]
D = json.load(open(R + '/dati/dati.json'))
FT = R + '/assets/font/SairaStencilOne-Regular.ttf'; FA = R + '/assets/font/Cutive-Regular.ttf'
AZ = dict(muovi='Muovi', attacca='Attacca', controlla='Controlla', esplora='Esplora', ricognizione='Ricognizione', nascondi='Nascondi',
  sopprimi='Sopprimi', rinforza='Rinforza', ispira='Ispira', comanda='Comanda', dirigi='Dirigi', infiltra='Infiltra', punta='Punta',
  bombarda='Bombarda', ripara='Ripara', anticarro='Anticarro', demolisci='Demolisci', mitraglia='Mitraglia', sorveglia='Sorveglia',
  naviga='Naviga', guida='Guida', mina='Mina', granata='Granata', bomba='Bomba', aereo='Aerei')

def trova(base, fine):
    l = [p for p in glob.glob(base + '/Mods/Images/*') if os.path.splitext(p)[0].endswith(fine)]
    assert len(l) == 1, (fine, l); return l[0]
def apri(base, fine): return Image.open(trova(base, fine))

def scritta(testo, font, alto, largo_max, colore, stretto=1.0, spesso=0):
    """testo come immagine RGBA: altezza delle maiuscole data, compresso in orizzontale se non ci sta"""
    k = 4; spesso = int(spesso * k); f = ImageFont.truetype(font, 200); h = f.getbbox('H'); f = ImageFont.truetype(font, int(200 * alto * k / (h[3] - h[1])))
    H = f.getbbox('H'); b = f.getbbox(testo, stroke_width=spesso)
    im = Image.new('L', (b[2] - b[0] + 8, b[3] - b[1] + 8)); ImageDraw.Draw(im).text((4 - b[0], 4 - b[1]), testo, font=f, fill=255, stroke_width=spesso)
    w = min(im.width / k * stretto, largo_max); m = im.resize((max(1, round(w)), round(im.height / k)), Image.LANCZOS)
    o = Image.new('RGBA', m.size, tuple(colore) + (0,)); o.putalpha(m)
    return o, (H[3] - b[1] + 4) / k     # distanza dalla cima alla linea di base

def pulisci(a, x0, y0, x1, y1, maschera, cresci=5):
    m = np.zeros(a.shape[:2], np.uint8); m[y0:y1, x0:x1] = maschera[y0:y1, x0:x1]
    m = cv2.dilate(m, np.ones((cresci, cresci), np.uint8)); fuori = np.ones_like(m, bool); fuori[max(0, y0-2):y1+2, max(0, x0-2):x1+2] = False; m[fuori] = 0
    r = cv2.inpaint(a, m, 5, cv2.INPAINT_TELEA)
    n = np.random.default_rng(1).normal(0, 1.6, a.shape[:2]).astype(np.float32)   # un filo di grana, come la carta attorno
    v = r.astype(np.float32); v[m > 0] += n[m > 0][:, None]; return np.clip(v, 0, 255).astype(np.uint8)

COL_F = dict(us=(31, 109, 58), ge=(19, 98, 107), lr=(158, 116, 24), it=(62, 38, 22))
def fascia(a, f, atteso=443):
    """righe della fascia colorata del titolo, cercata vicino alla posizione attesa sui due bordi"""
    out = []; c = np.array(COL_F[f])
    for x in (slice(6, 26), slice(a.shape[1] - 26, a.shape[1] - 6)):
        d = np.abs(np.median(a[:, x].astype(int), axis=1) - c).sum(axis=1); v = [(d[y:y + 43] < 75).sum() - .3 * abs(y - atteso) for y in range(atteso - 22, atteso + 22)]
        y = atteso - 22 + int(np.argmax(v)); y0 = y
        while y0 > atteso - 25 and d[y0 - 1] < 75: y0 -= 1
        while d[y0] >= 75 and y0 < y + 20: y0 += 1
        y1 = y0 + 30
        while y1 < y0 + 70 and d[y1] < 75: y1 += 1
        out.append((y0, y1))
    return out

def cella(a, x0, x1, yc, testo, mezza=27, alto=21):
    y0, y1 = int(yc - mezza), int(yc + mezza); g = a[y0:y1, x0:x1].astype(int)
    lum = g.max(axis=2); ink = (lum < 150).astype(np.uint8)
    cyan = ((g[:, :, 0] - 40 > 0) & (g[:, :, 2] - g[:, :, 0] > 40)).astype(np.uint8)   # RGB: b > r = mirino azzurro della gittata
    ink |= cyan
    n, lab, st, cen = cv2.connectedComponentsWithStats(cv2.morphologyEx(ink, cv2.MORPH_CLOSE, np.ones((2, 2), np.uint8)))
    bol = [i for i in range(1, n) if st[i, 3] >= 28 and st[i, 2] >= 26]
    xs = np.where(ink.any(axis=0))[0]
    if len(xs) == 0: return a, False
    cx = (xs[0] + xs[-1]) / 2; pezzo = None
    if bol:
        bx = max(0, min(st[i, 0] for i in bol) - 2); ye = [st[i, 1] for i in bol]; yb = [st[i, 1] + st[i, 3] for i in bol]
        pezzo = a[max(0, y0 + min(ye) - 3):y0 + max(yb) + 3, x0 + bx:x0 + min(xs[-1] + 4, x1 - x0)].copy(); py = max(0, y0 + min(ye) - 3); base = (min(ye) + max(yb)) / 2 + alto / 2
    else:
        ys = np.where(ink.any(axis=1))[0]; base = None
    M = np.zeros(a.shape[:2], np.uint8); M[y0:y1, x0:x1] = (lum < 205) | (cyan > 0)
    a = pulisci(a, x0, y0, x1, y1, M)
    if base is None: base = mezza + alto / 2
    pw = pezzo.shape[1] + 7 if pezzo is not None else 0
    s, bl = scritta(testo, FA, alto, x1 - x0 - 6 - pw, (22, 20, 20), .66, .55)
    tot = s.width + pw; X = min(max(cx - tot / 2, 3), x1 - x0 - tot - 2) + x0
    im = Image.fromarray(a); im.paste(s, (round(X), round(y0 + base - bl)), s); a = np.array(im)
    if pezzo is not None:
        px = round(X + s.width + 7); z = a[py:py + pezzo.shape[0], px:px + pezzo.shape[1]]
        np.minimum(z, pezzo[:, :z.shape[1]], out=z)
    return a, True

def titolo(a, y0, y1, x0, x1, testo, alto):
    m = (a.min(axis=2) > 128).astype(np.uint8); xs = np.where(m[y0 + 8:y1 - 8, x0:x1].any(axis=0))[0]
    cx = x0 + (xs[0] + xs[-1]) / 2; ys = np.where(m[y0 + 4:y1 - 4, x0 + xs[0]:x0 + xs[-1]].sum(axis=1) > 6)[0]; base = y0 + 4 + ys[-1] + 1
    col = np.percentile(a[y0:y1, x0:x1].reshape(-1, 3)[m[y0:y1, x0:x1].reshape(-1) > 0], 80, axis=0).astype(int)
    M = (a.astype(int).min(axis=2) > np.median(a[y0+6:y1-6, x0:x1].astype(int).min(axis=2)) + 22).astype(np.uint8)
    a = pulisci(a, x0, y0 + 2, x1, y1 - 2, M, 5)
    s, bl = scritta(testo, FT, alto, x1 - x0 - 14, col, .9)
    X = min(max(cx - s.width / 2, x0 + 5), x1 - s.width - 5)
    im = Image.fromarray(a); im.paste(s, (round(X), round(base - bl)), s); return np.array(im)

def angoli(a, r):
    im = Image.fromarray(a).convert('RGBA'); k = 4; m = Image.new('L', (im.width * k, im.height * k)); ImageDraw.Draw(m).rounded_rectangle((k, k, im.width * k - 1 - k, im.height * k - 1 - k), r * k, fill=255)
    im.putalpha(m.resize(im.size, Image.LANCZOS)); return im

def carta(im, t):
    a = np.array(im.convert('RGB')); h, w = a.shape[:2]; fs = fascia(a, t['f']); y0 = round(np.mean([f[0] for f in fs])); y1 = round(np.mean([f[1] for f in fs]))
    a = titolo(a, y0, y1, 98 if t['sq'] else 12, w - 8, t['nome'].upper(), 29)
    az = t['az']; r1, r2 = y1 + 38, y1 + 103; n = len(az); err = []
    if t['f'] in ('lr', 'it'): r1, r2 = y1 + 37, y1 + 101
    if not az: pos = []
    elif t['cmd'] and n == 2: pos = [(106, 350, r1), (106, 350, r2)]
    elif t['cmd']: pos = [(88, 224, r1), (236, 370, r1), (106, 350, r2)]
    else: pos = [(10, 218, r1), (240, w - 8, r1), (10, 218, r2), (240, w - 8, r2)]
    # l'ordine delle azioni nei dati segue le caselle; alcune carte lasciano vuota la terza
    if t['k'] == 'lr_sa': pos = [pos[0], pos[1], pos[3]]
    if t['k'] == 'it_ce': pos = [pos[0], pos[1], (60, 400, r2)]
    for (x0, x1, yc), z in zip(pos, az):
        if z['a'] == 'demolisci': x0 = 226 if t['k'] == 'lr_sa' else 236
        a, ok = cella(a, x0, x1, yc, AZ[z['a']])
        if not ok: err.append(z['a'])
    if err: print('  senza testo', t['k'], err)
    return a

def salva(im, p, q=88): os.makedirs(os.path.dirname(p), exist_ok=True); im.save(p, 'WEBP', quality=q, method=6)

def carte():
    fogli = {'us': (apri(NO, '2F432DE0CF144'), 9, 6), 'ge': (apri(NO, '4847B5665B7CE4'), 9, 6), 'lr': (apri(AF, '6A482232EC7A6'), 5, 3), 'it': (apri(AF, '38FEBFA44B6E1'), 6, 3)}
    fatti = set()
    for t in D['tipi'].values():
        fg, c, r = fogli[t['f']]; cw, ch = fg.width / c, fg.height / r
        for k in t['carte']:
            if k in fatti: continue
            fatti.add(k); i = int(k[3:])
            im = fg.crop((round(i % c * cw), round(i // c * ch), round(i % c * cw) + 455, round(i // c * ch) + 631))
            salva(angoli(carta(im, t), 24), f'{R}/assets/carte/{k}.webp')
    for k, b, f in (('ge', NO, '4A5C35FD37D7F2'), ('us', NO, '0D0BCEE4C2F658'), ('lr', AF, '9E66BE95B46891'), ('it', AF, 'C90FC711BC989D')):
        im = apri(b, f).convert('RGB').resize((455, 631), Image.LANCZOS); salva(angoli(np.array(im), 24), f'{R}/assets/carte/{k}_dorso.webp')
    print(len(fatti), 'carte')

def veicoli():
    fg = apri(AF, 'CFB48F74ACC78').convert('RGB')
    for i, k in enumerate(('v_cannone', 'v_pilota', 'v_pattuglia', 'v_leggero', 'v_carro', 'v_camionetta')):
        a = np.array(fg.crop((i % 3 * 961, i // 3 * 632, i % 3 * 961 + 961, i // 3 * 632 + 632))); v = D['veicoli'][k]
        fs = fascia(a, v['f'], 537); y0, y1 = round(np.mean([f[0] for f in fs])), round(np.mean([f[1] for f in fs]))
        a = titolo(a, y0, y1, 205, 950, v['nome'].upper(), 34)
        for s, az in enumerate(v['posti']):
            for q, z in enumerate(az):
                yc = y0 - 30 if k != 'v_carro' else (y0 - 77 if q == 0 else y0 - 31)
                a, ok = cella(a, 40 + s * 305, 330 + s * 305, yc, AZ[z['a']], 23)
                if not ok: print('  senza testo', k, z)
        salva(angoli(a, 30), f'{R}/assets/carte/{k}.webp')

BREVI = {'fu':'FUCILIERI','es':'ESPLORATORI','mg':'MITRAGLIERI','mo':'MORTAIO','ce':'CECCHINI'}
SING = dict(lr_sm='SERG. MAGG.', lr_se='SERGENTE', lr_at='ANTICARRO', lr_ge='GENIERE', lr_mg='MITRAGLIERE', lr_sa='SABOTATORE', lr_es='ESPLORATORE', lr_ce='CECCHINO',
  lr_gr='GRANATIERE', lr_mi='MITRA', lr_gu='GUASTATORE', it_fu='FUCILIERE', it_es='ESPLORATORE', it_mg='MITRAGLIERE', it_at='ANTICARRO', it_cr='CARRISTA', it_pi='PILOTA',
  it_cn='CANNONIERE', it_mi='MITRA', it_ce='CECCHINO', it_me='MECCANICO', v_pilota='AUT. PILOTA', v_pattuglia='PATTUGLIA', v_cannone='AUTOCANNONE', v_leggero='AUT. LEGGERO', v_camionetta='CAMIONETTA', v_carro='CARRO MEDIO')
STR = dict(us=(38, 120, 66), ge=(20, 110, 140), lr=(214, 160, 20), it=(120, 96, 70))
def pedina(im, k, f):
    af = f in ('lr', 'it')
    im = im.convert('RGBA').resize((344, 344), Image.LANCZOS); al = np.array(im)[:, :, 3]; a = np.array(im.convert('RGB'))
    y0, y1 = (176, 228) if k in ('lr_mi', 'it_mi', 'lr_gr', 'lr_gu', 'it_ce', 'it_me') else (176, 239) if af else (180, 233); lx = 12 if af else 26; xs = slice(lx, 344 - lx); z = a[y0:y1, xs].astype(int); fondo = np.median(z.reshape(-1, 3), axis=0); chiaro = fondo.mean() > 150
    df = np.abs(z - fondo).sum(axis=2); M = np.zeros((344, 344), np.uint8); M[y0:y1, xs] = df > 70
    forte = z[df > 200]; col = np.percentile(forte, 25 if chiaro else 75, axis=0).astype(int)
    a = pulisci(a, lx, y0, 344 - lx, y1, M, 7 if af else 5); netto = Image.fromarray(a)
    t = SING.get(k) or BREVI[k[3:5]]
    s, bl = scritta(t, FT, 32, 252, col, .88); o = Image.fromarray(a); o.paste(s, (172 - s.width // 2, round(224 - bl)), s)
    fr = o.convert('RGBA'); fr.putalpha(Image.fromarray(al))
    g = 4; h = Image.new('L', (344 * g, 344 * g)); d = ImageDraw.Draw(h)
    for i in range(-344, 688, 21): d.line((i * g, 0, (i - 344) * g, 344 * g), fill=135, width=9 * g)
    h = h.resize((344, 344), Image.LANCZOS); re = Image.composite(Image.new('RGB', (344, 344), STR[f]), netto, h); re.paste(s, (172 - s.width // 2, round(224 - bl)), s); re = re.convert('RGBA'); re.putalpha(Image.fromarray(al))
    return fr, re

def pedine():
    j = json.load(open(glob.glob(NO + '/Mods/Workshop/*.json')[0])); U = {}
    def giro(L):
        for o in L:
            c = o.get('CustomImage')
            if c: U[o['GUID']] = re.sub(r'[^A-Za-z0-9]', '', c['ImageURL'])[-40:]
            giro(o.get('ContainedObjects') or [])
    giro(j['ObjectStates'])
    N = dict(us_ce='71a946', us_mo='765390', us_mga='913bcd', us_mgb='aca740', us_mgc='4f4c50', us_fua='088acb', us_fub='be906b', us_fuc='98e0c6', us_esa='4b16df', us_esb='0793f6', us_esc='b35ae7',
      ge_ce='14d988', ge_mo='d6080d', ge_mga='89943f', ge_mgb='69c3f8', ge_mgc='bf3f79', ge_fua='dfa702', ge_fub='7af007', ge_fuc='76660e', ge_esa='d294d0', ge_esb='77aa23', ge_esc='eb844e')
    A = dict(lr_at='E6FF1C47F59EFE', lr_ge='14C662F3627025', lr_mg='8D4C06A3E5997B', lr_sa='E0BAA0EC7EA4B3', lr_es='64AD2072D0FCC8', lr_se='93967398CF21D5', lr_ce='4BDD249B0706BC', lr_sm='B69393222D04E2',
      v_cannone='09043CCF430234', v_leggero='F9F4728D7329FE', v_carro='491E1C4657E3CB', v_pattuglia='276C75BD37E72D', v_pilota='804DF16FE7CE88', v_camionetta='59D0EF9FD7D398',
      it_at='81D44E04C31F90', it_mg='0F0F7FCE5FEFF7', it_fu='2C609F9C47DA54', it_es='926422BD995BFB', it_cr='AD3B79467AAB72', it_pi='6DB61E74A7FB2E', it_cn='105F3DA95F61B2',
      lr_gr='91A4B426C0D9D9', lr_mi='A9A97EFC16274F', lr_gu='FC2E18447C0926', it_mi='D93F1D309EF258', it_ce='5EDA2BF95C319B', it_me='24B9A022BBEA42')
    for k, g in N.items():
        p = [q for q in glob.glob(NO + '/Mods/Images/*') if os.path.splitext(q)[0].endswith(U[g])][0]; f, r = pedina(Image.open(p), k, k[:2])
        salva(f, f'{R}/assets/pedine/{k}.webp', 90); salva(r, f'{R}/assets/pedine/{k}_s.webp', 88)
    for k, x in A.items():
        fz = k[:2] if k[0] != 'v' else D['veicoli'][k]['f']; f, r = pedina(apri(AF, x), k, fz)
        salva(f, f'{R}/assets/pedine/{k}.webp', 90); salva(r, f'{R}/assets/pedine/{k}_s.webp', 88)

def tessere():
    j = json.load(open(glob.glob(NO + '/Mods/Workshop/*.json')[0]))
    T = [o for o in j['ObjectStates'] if o['Name'] == 'Custom_Tile' and o['Transform']['scaleX'] > 2.5]
    for i, o in enumerate(T):
        for l, u in (('A', 'ImageURL'), ('B', 'ImageSecondaryURL')):
            k = re.sub(r'[^A-Za-z0-9]', '', o['CustomImage'][u])[-40:]; p = [q for q in glob.glob(NO + '/Mods/Images/*') if os.path.splitext(q)[0].endswith(k)][0]
            salva(Image.open(p).convert('RGB').resize((560, 560), Image.LANCZOS), f'{R}/assets/tessere/n{i+1}{l}.webp', 86)
    for l, x in (('A', 'A027DDD6C419BE'), ('B', '274274795C0F8F')):
        fg = apri(AF, x).convert('RGB')
        for i in range(22): salva(fg.crop((i % 4 * 819, i // 4 * 819, i % 4 * 819 + 819, i // 4 * 819 + 819)).resize((560, 560), Image.LANCZOS), f'{R}/assets/tessere/a{i+1}{l}.webp', 86)

def disco(im, bordo=0):
    im = im.convert('RGB').resize((200, 200), Image.LANCZOS); m = Image.new('L', (800, 800)); ImageDraw.Draw(m).ellipse((12 + bordo, 12 + bordo, 788 - bordo, 788 - bordo), fill=255); im.putalpha(m.resize((200, 200), Image.LANCZOS)); return im
def quadro(im, r=18):
    im = im.convert('RGB').resize((200, 200), Image.LANCZOS); return angoli(np.array(im), r)
def segnalini():
    S = R + '/assets/segnalini/'
    for n, b, x in (('us_2', NO, 'EFDDE89C775DEF'), ('us_1', NO, '4D587BDBBC59D7'), ('ge_2', NO, '946C7BD772AD07'), ('ge_1', NO, '0B6A991F5AF99A')): salva(disco(apri(b, x)), S + n + '.webp', 90)
    for n, x in (('it_1', '80F503536F51EB'), ('it_2', 'A6FE0876A1EB2F'), ('lr_1', '0EB18C1485856E'), ('lr_2', '408055C3A517A0'), ('danno', '9FC8C4388ADF38')): salva(disco(apri(AF, x), 30), S + n + '.webp', 90)
    salva(disco(apri(NO, '081E4A84F2CA5C')), S + 'us_mira.webp', 90); g = apri(NO, '75F7EC8834921F').resize((200, 200), Image.LANCZOS); salva(g, S + 'ge_mira.webp', 90)
    salva(quadro(apri(NO, '2D677F57466085')), S + 'radio.webp', 90)
    for n, x in (('ob1', '9E08FACFB754B2'), ('ob2', 'DDBCB1A0505E70')): salva(apri(AF, x).convert('RGBA').resize((240, 200), Image.LANCZOS), S + n + '.webp', 90)
    # il 3 non esiste come immagine nel modulo (e' un modello): stessa bandierina, cifra rifatta
    o = apri(AF, '9E08FACFB754B2').convert('RGBA').resize((240, 200), Image.LANCZOS); d = ImageDraw.Draw(o); fondo = o.getpixel((20, 100)); d.rounded_rectangle((28, 24, 150, 178), 50, fill=fondo)
    for q in (0, 9, 18): d.ellipse((30 + q, 24 + q, 150 - q, 176 - q), outline=(250, 246, 236), width=4)
    f = ImageFont.truetype(FT, 92); b = f.getbbox('3'); d.text((90 - (b[0] + b[2]) / 2, 100 - (b[1] + b[3]) / 2), '3', font=f, fill=(255, 255, 255)); salva(o, S + 'ob3.webp', 90)
    salva(quadro(apri(AF, '96DE6BCC7EF8B8'), 30), S + 'fuga.webp', 90)
    for n, x in (('mina_c', '58C90BBE03FD9C'), ('mina_u', '4D8E6C723BFC12')):
        im = apri(AF, x).convert('RGB'); a = np.array(im); m = (a.min(axis=2) < 215).astype(np.uint8); m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((25, 25), np.uint8)); c = max(cv2.findContours(m, 0, 2)[0], key=cv2.contourArea); M = np.zeros_like(m); cv2.drawContours(M, [cv2.convexHull(c)], -1, 255, -1); M = cv2.erode(M, np.ones((5, 5), np.uint8)); im.putalpha(Image.fromarray(cv2.GaussianBlur(M, (3, 3), 0))); salva(im.resize((210, 182), Image.LANCZOS), S + n + '.webp', 90)
    for n, x in (('hangar', '35AB6373A4991E'), ('aereo', '51B875C8D14DBC'), ('barili', '1F8BA0A583F40E'), ('camion', '28B681888DD13F'), ('blocco1', '70D3C05F24C7B6'), ('blocco2', 'D5AB0C2A3142E3')): salva(angoli(np.array(apri(AF, x).convert('RGB').resize((484, 400), Image.LANCZOS)), 14), S + n + '.webp', 88)
    for n, b, x in (('ini_lr', AF, 'D08C0A3CC5CCC5'), ('ini_it', AF, '19EE63DEB77A0C')): salva(apri(b, x).convert('RGBA').resize((200, 200), Image.LANCZOS), S + n + '.webp', 90)
    for n, x in (('ini_us', '056D2B4D417A45'), ('ini_ge', '2D5D2B30E470A6')): salva(disco(apri(NO, x)), S + n + '.webp', 90)
    # punti d'ingresso
    f1, fo = (252, 251, 244), {'us': ((252, 251, 244), (31, 109, 58)), 'ge': ((19, 98, 107), (252, 251, 244))}
    CS = dict(A=(104, 138, 80), B=(196, 72, 56), C=(60, 168, 190))
    for s in D['scenari']:
        for f, _, u in s['ingressi']:
            n = 'ing_%s_%s' % (f, ''.join(u).replace('*', 'tutti')); p = S + n + '.webp'
            if os.path.exists(p): continue
            bg, ink = fo[f]; k = 3; im = Image.new('RGB', (200 * k, 200 * k), bg); d = ImageDraw.Draw(im); 
            r = [x for x in u if x in 'ABC'] ; r = [r] if r and u != ['*'] else []; altri = [{'*': 'TUTTI', 'ce': 'CECCHINI', 'mo': 'MORTAIO'}[x] for x in u if x not in list('ABC')]
            righe = r + altri; hh = 200 / (len(righe) + .4)
            for i, x in enumerate(righe):
                cy = (hh * (i + .7)) * k
                if isinstance(x, list):
                    q = min(30, 88 / len(x))
                    for m, l in enumerate(x):
                        cx = (100 + (m - (len(x) - 1) / 2) * q * 2.05) * k; d.ellipse((cx - q * k, cy - q * k, cx + q * k, cy + q * k), fill=(252, 251, 244), outline=ink if f == 'us' else None, width=4 * k); fn = ImageFont.truetype(FT, int(q * 1.4 * k)); d.text((cx, cy), l, font=fn, fill=CS[l], anchor='mm')
                else:
                    z = 52 * k; fn = ImageFont.truetype(FT, z)
                    while fn.getlength(x) > 178 * k: z -= 3; fn = ImageFont.truetype(FT, z)
                    d.text((100 * k, cy), x, font=fn, fill=ink, anchor='mm')
            salva(angoli(np.array(im.resize((200, 200), Image.LANCZOS)), 16), p, 90)

def sfondi():
    im = apri(NO, 'E458234BC53810').convert('RGB').crop((0, 0, 4400, 2050)).resize((1760, 820), Image.LANCZOS); salva(im, R + '/assets/sfondi/normandia.webp', 80)
    im = apri(AF, 'NAsurfacev3jpg').convert('RGB').crop((500, 860, 3300, 1660)).resize((1760, 503), Image.LANCZOS)
    o = Image.new('RGB', (1760, 1006)); o.paste(im, (0, 0)); o.paste(im.transpose(Image.FLIP_TOP_BOTTOM), (0, 503)); salva(o, R + '/assets/sfondi/africa.webp', 80)

if __name__ == '__main__':
    q = sys.argv[3:] or ['carte', 'veicoli', 'pedine', 'tessere', 'segnalini', 'sfondi']
    for n in q: print(n); globals()[n]()
