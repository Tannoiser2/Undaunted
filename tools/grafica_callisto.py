#!/usr/bin/env python3
"""Grafica di Undaunted 2200: Callisto dal modulo TTS: carte in italiano, pedine, segnalini e tavole.

Uso: python3 tools/grafica_callisto.py <cartella Mods/Images del modulo Callisto> <Workshop json>
Le carte restano quelle originali: si cancellano le parole inglesi (titolo e nomi delle azioni) ricostruendo
la carta sotto, e si scrive l'italiano nello stesso punto. Numeri, simboli, disegni e nomi non si toccano.
"""
import glob, json, os, sys
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont
Image.MAX_IMAGE_PIXELS = None
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
IMG, WS = sys.argv[1], sys.argv[2]
D = json.load(open(R + '/dati/callisto.json'))
FS = R + '/assets/font/SairaCondensed-SemiBold.ttf'
AZ = dict(muovi='MUOVI', attacca='ATTACCA', controlla='CONTROLLA', esplora='ESPLORA', ricognizione='RICOGNIZIONE', sopprimi='SOPPRIMI',
          rinforza='RINFORZA', ispira='ISPIRA', comanda='COMANDA', dirigi='DIRIGI', traccia='TRACCIA', impulso='IMPULSO')

def trova(k):
    l = glob.glob(os.path.join(IMG, '*' + k + '*'))
    assert len(l) == 1, (k, l); return l[0]

def scritta(testo, alto, largo_max, colore):
    k = 4; f = ImageFont.truetype(FS, 200); h = f.getbbox('H'); f = ImageFont.truetype(FS, int(200 * alto * k / (h[3] - h[1])))
    H = f.getbbox('H'); b = f.getbbox(testo)
    im = Image.new('L', (b[2] - b[0] + 8, b[3] - b[1] + 8)); ImageDraw.Draw(im).text((4 - b[0], 4 - b[1]), testo, font=f, fill=255)
    w = min(im.width / k, largo_max); m = im.resize((max(1, round(w)), round(im.height / k)), Image.LANCZOS)
    o = Image.new('RGBA', m.size, tuple(colore) + (0,)); o.putalpha(m)
    return o, (H[3] - b[1] + 4) / k

def cancella(a, mask):
    m = cv2.dilate(mask, np.ones((5, 5), np.uint8))
    return cv2.inpaint(a, m, 4, cv2.INPAINT_TELEA)

def parole(comp, gap=19, icone=()):
    """unisce le lettere vicine sulla stessa riga (fino a 32 px se in mezzo non c'è un'icona)"""
    comp = sorted(comp, key=lambda c: (round((c[1] + c[3] / 2) / 20), c[0]))
    out = []
    for c in comp:
        if out:
            x, y, w, h = out[-1]
            libero = not any(g[0] < c[0] and g[0] + g[2] > x + w and abs(g[1] + g[3] / 2 - c[1] - c[3] / 2) < 20 for g in icone)
            if abs((c[1] + c[3] / 2) - (y + h / 2)) < 8 and c[0] - (x + w) < (32 if libero else gap):
                x2 = max(x + w, c[0] + c[2]); y2 = max(y + h, c[1] + c[3]); y1 = min(y, c[1])
                out[-1] = (x, y1, x2 - x, y2 - y1); continue
        out.append(tuple(c))
    return out

def carta(a, t):
    h, w = a.shape[:2]; lfa = t['f'] == 'lf'; err = []
    # --- azioni: lettere bianche sottili nella parte bassa, fuori dalle icone
    y0 = int(h * 0.79) if t['k'].endswith('_ne') else int(h * 0.785)
    reg = a[y0:]; bianco = (reg.min(axis=2) > 150).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(bianco)
    grandi = [st[i] for i in range(1, n) if 24 <= st[i, 3] <= 50 and 20 <= st[i, 2] <= 300]
    lett = []
    for i in range(1, n):
        x, y, ww, hh, ar = st[i]
        if 11 <= hh <= 18 and 2 <= ww <= 15 and ar >= 14:
            cx, cy = x + ww / 2, y + hh / 2
            if any(g[0] - 3 <= cx <= g[0] + g[2] + 3 and g[1] - 3 <= cy <= g[1] + g[3] + 3 for g in grandi):
                continue
            lett.append((x, y, ww, hh))
    pw = [p for p in parole(lett, icone=grandi) if p[2] >= 18]
    az = t['az']
    if len(pw) != len(az):
        err.append('azioni %d/%d' % (len(pw), len(az)))
    else:
        mask = np.zeros(a.shape[:2], np.uint8)
        for (x, y, ww, hh) in pw:
            mask[y0 + y - 2:y0 + y + hh + 2, x - 2:x + ww + 2] = bianco[y - 2:y + hh + 2, x - 2:x + ww + 2]
        a = cancella(a, mask)
        im = Image.fromarray(a)
        for (x, y, ww, hh), z in zip(pw, az):
            testo = AZ[z['a']]
            # spazio libero a sinistra fino al bordo della casella (divisore centrale a metà carta)
            sx = 10 if x < w / 2 - 20 or x + ww > w / 2 + 20 and x < w / 2 else w // 2 + 6
            if x < w / 2 < x + ww: sx = 10
            dx = x + ww - sx
            s, bl = scritta(testo, hh - 1.5, dx, (236, 238, 240))
            X = x + ww - s.width
            if s.width < ww: X = x + (ww - s.width) / 2
            im.paste(s, (round(X), round(y0 + y + hh - bl - 0.5)), s)
        a = np.array(im)
    # --- titolo
    ty0, ty1 = int(h * 0.62), int(h * 0.715)
    x0, x1 = int(w * 0.19), int(w * 0.79)
    if t['cmd'] or t['k'].endswith('_ne') or not t['sq']: x0 = int(w * 0.06)
    reg = a[ty0:ty1, x0:x1].astype(int)
    ink = (reg.min(axis=2) > 205) if lfa else (reg.max(axis=2) < 95)
    ink = ink.astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(ink)
    lett = [tuple(st[i, :4]) for i in range(1, n) if 15 <= st[i, 3] <= 30 and 3 <= st[i, 2] <= 26 and st[i, 4] > 25]
    if lett:
        alto = np.median([l[3] for l in lett]); ym = np.median([l[1] + l[3] / 2 for l in lett])
        riga = [l for l in lett if abs(l[1] + l[3] / 2 - ym) < 7]
        xa = min(l[0] for l in riga); xb = max(l[0] + l[2] for l in riga); ya = min(l[1] for l in riga); yb = max(l[1] + l[3] for l in riga)
        mask = np.zeros(a.shape[:2], np.uint8)
        sub = np.zeros_like(ink); sub[max(0, ya - 2):yb + 3, max(0, xa - 3):xb + 4] = ink[max(0, ya - 2):yb + 3, max(0, xa - 3):xb + 4]
        mask[ty0:ty1, x0:x1] = cv2.dilate(sub, np.ones((3, 3), np.uint8))
        col = np.percentile(reg[ink > 0].reshape(-1, 3), 50, axis=0).astype(int)
        a = cancella(a, mask)
        testo = t['nome'].upper()
        s, bl = scritta(testo, yb - ya, (x1 - x0) - xa - 4, tuple(col))
        im = Image.fromarray(a); im.paste(s, (x0 + xa, round(ty0 + yb - bl)), s); a = np.array(im)
    else:
        err.append('titolo')
    if err: print('  ', t['k'], err, [p for p in pw])
    return a

def angoli(a, r=14):
    im = Image.fromarray(a).convert('RGBA'); k = 4; m = Image.new('L', (im.width * k, im.height * k)); ImageDraw.Draw(m).rounded_rectangle((k, k, im.width * k - 1 - k, im.height * k - 1 - k), r * k, fill=255)
    im.putalpha(m.resize(im.size, Image.LANCZOS)); return im

def salva(im, p, q=86): os.makedirs(os.path.dirname(p), exist_ok=True); im.save(p, 'WEBP', quality=q, method=6)

def carte():
    fo = Image.open(trova('C3AC70E0887AA5D0')).convert('RGB'); W, H = fo.width // 10, fo.height // 7
    for k, t in D['tipi'].items():
        i = int(t['carte'][0][3:]); a = np.array(fo.crop(((i % 10) * W, (i // 10) * H, (i % 10 + 1) * W, (i // 10 + 1) * H)))
        a = carta(a, t)
        salva(angoli(a), R + '/assets/carte/%s.webp' % t['carte'][0])

def ritaglia_tondo(im, d):
    im = im.convert('RGBA'); a = np.array(im); al = a[:, :, 3]
    ys, xs = np.where(al > 40)
    if len(xs): im = im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    im.thumbnail((d, d), Image.LANCZOS); return im

def pedine():
    ws = json.load(open(WS)); fatti = set()
    nomi = {'Corp Sec': 'g', 'Merc': 'm', 'Scout': 'e', 'Stalker': 'c'}
    for o in ws['ObjectStates']:
        n = o.get('Nickname', ''); ci = o.get('CustomImage', {})
        if o['Name'] == 'Custom_Tile' and n == 'Initiative Marker':
            for lato, u in (('br', ci['ImageURL']), ('lf', ci.get('ImageSecondaryURL', ''))):
                im = ritaglia_tondo(Image.open(trova(u.rstrip('/').split('/')[-1][:16])), 160)
                salva(im, R + '/assets/segnalini/ini_%s.webp' % lato, 88)
        if o['Name'] == 'Custom_Tile' and ci:
            k = None
            br = {'Hewer': 'sp', 'Scanner': 'sc', 'Blaster': 'bl', 'Nailgunner': 'ng', 'Ripper': 'sq', 'Survey Tech': 'gt'}
            for a, b in br.items():
                if n.startswith(a + ' '): k = 'br_' + b + n[-1].lower()
            for a, b in nomi.items():
                if n.startswith(a + ' '): k = 'lf_' + b + n[-1].lower()
            if n == 'Disruptor': k = 'br_ds'
            if not k or k in fatti: continue
            fatti.add(k)
            for lato, u in (('', ci['ImageURL']), ('_s', ci.get('ImageSecondaryURL', ''))):
                if not u: continue
                im = ritaglia_tondo(Image.open(trova(u.rstrip('/').split('/')[-1][:16])), 256)
                salva(im, R + '/assets/pedine/%s%s.webp' % (k, lato), 88)
        if o['Name'] == 'Custom_Token' and n:
            mm = {'Artemis A': 'lf_a', 'Vulcan V': 'lf_v', 'Hades H': 'lf_h', 'Lyssa L': 'lf_l', 'Centurion C': 'lf_c', 'Drill D': 'br_tri', 'Hauler H': 'br_cin'}
            if n in mm:
                im = ritaglia_tondo(Image.open(trova(ci['ImageURL'].rstrip('/').split('/')[-1][:16])), 320)
                salva(im, R + '/assets/pedine/%s.webp' % mm[n], 88)
        if o['Name'] == 'Custom_Tile_Stack' and n:
            mm = {'Door': 'c_porta', 'Prisoner': 'c_prigioniero', 'Civilian': 'c_civile', 'Building': 'c_edificio', 'Comms': 'c_comms',
                  'Escape Pod': 'c_capsula', 'Pit Trap': 'c_trappola', 'Bunker': 'c_bunker'}
            if n in mm:
                im = ritaglia_tondo(Image.open(trova(ci['ImageURL'].rstrip('/').split('/')[-1][:16])), 200)
                salva(im, R + '/assets/segnalini/%s.webp' % mm[n], 88)
            mm = {'LFA Scout Control': 'lf', 'BR Scout Control': 'br'}
            if n in mm:
                for lato, u in (('_1', ci['ImageURL']), ('_2', ci.get('ImageSecondaryURL', ''))):
                    im = ritaglia_tondo(Image.open(trova(u.rstrip('/').split('/')[-1][:16])), 128)
                    salva(im, R + '/assets/segnalini/%s%s.webp' % (mm[n], lato), 88)
        if o['Name'] == 'Custom_Tile' and n == 'Initiative Marker':
            for lato, u in (('br', ci['ImageURL']), ('lf', ci.get('ImageSecondaryURL', ''))):
                im = ritaglia_tondo(Image.open(trova(u.rstrip('/').split('/')[-1][:16])), 160)
                salva(im, R + '/assets/segnalini/ini_%s.webp' % lato, 88)
        if o['Name'] == 'Custom_Board':
            nn = int(n.split()[-1])
            im = Image.open(trova(ci['ImageURL'].rstrip('/').split('/')[-1][:16])).convert('RGB').resize((2048, 2048), Image.LANCZOS)
            salva(im, R + '/assets/tavole/c%02d.webp' % nn, 80)

if __name__ == '__main__':
    carte(); pedine()
