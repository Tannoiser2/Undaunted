#!/usr/bin/env python3
"""Undaunted 2200: Callisto — carte, pedine e le 8 missioni in dati/callisto.json.

Le tavole sono le immagini originali del modulo TTS; gli spazi sono stati ricalcati a mano
(tools/callisto/s1..s8.py: poligoni a scala 1400, i numeri sono vertici rilevati in sN_vtx.json).
Uso: python3 tools/costruisci_callisto.py
"""
import json, math, os, importlib.util
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
C = os.path.join(R, 'tools', 'callisto')

# ---------------------------------------------------------------- carte
# az: a = azione, x = dadi contro il personale (o valore), xv = dadi contro mezzi e mech, r = gittata, area = attacco ad area
def A(a, x=0, **k): d = {'a': a, 'x': x}; d.update(k); return d
TIPI = {}
def tipo(k, nome, ini, az, sq='', cmd=False, ped='', img=0, nomi=(''), copie=1):
    f = k[:2]
    TIPI[k] = {'k': k, 'f': f, 'nome': nome, 'ini': ini, 'az': az, 'sq': sq, 'cmd': cmd, 'ped': ped,
               'carte': ['%s_%02d' % (f, img)], 'nomi': [nomi] if isinstance(nomi, str) else list(nomi), 'spec': ''}

# Breakers (IMU)
tipo('br_sv', 'Sorvegliante', 9, [A('rinforza', 3), A('comanda', 2)], cmd=True, img=9, nomi='Rožė Yolonda')
tipo('br_qa', 'Caposquadra', 7, [A('rinforza', 2, sq='A'), A('ispira', 1, sq='A'), A('dirigi', 1, sq='A')], 'A', True, img=8, nomi='Tereza Natalia')
tipo('br_qb', 'Caposquadra', 7, [A('rinforza', 2, sq='B'), A('ispira', 1, sq='B'), A('traccia', 2, sq='B')], 'B', True, img=4, nomi='Şehrazad Ines')
tipo('br_qc', 'Caposquadra', 7, [A('rinforza', 2, sq='C'), A('ispira', 1, sq='C'), A('traccia', 2, sq='C')], 'C', True, img=0, nomi='Asmaa Randi')
tipo('br_qd', 'Caposquadra', 7, [A('rinforza', 2, sq='D'), A('ispira', 1, sq='D'), A('dirigi', 1, sq='D')], 'D', True, img=16, nomi='Shyr Wyngap')
def spacca(k, sq, img, nome):
    tipo(k, 'Spaccatore', 5, [A('muovi', 1), A('controlla'), A('attacca', 1), A('attacca', 2, r=0)], sq, ped=k, img=img, nomi=nome)
def scanner(k, sq, img, nome):
    tipo(k, 'Scanner', 6, [A('esplora', 2), A('ricognizione'), A('attacca', 1)], sq, ped=k, img=img, nomi=nome)
def blaster(k, sq, img, nome):
    tipo(k, 'Dinamitardo', 4, [A('muovi', 1), A('attacca', 2, r=2, area=1), A('attacca', 0, xv=3, r=0)], sq, ped=k, img=img, nomi=nome)
def chiodi(k, sq, img, nome):
    tipo(k, 'Sparachiodi', 4, [A('muovi', 1), A('attacca', 2), A('sopprimi', 4)], sq, ped=k, img=img, nomi=nome)
def squarta(k, sq, img, nome):
    tipo(k, 'Squartatore', 5, [A('muovi', 1), A('controlla'), A('attacca', 1), A('attacca', 0, xv=2, r=0)], sq, ped=k, img=img, nomi=nome)
def tecnico(k, sq, img, nome):
    tipo(k, 'Geometra', 6, [A('esplora', 1), A('ricognizione'), A('attacca', 1), A('attacca', 2, xv=2, r=0)], sq, ped=k, img=img, nomi=nome)
spacca('br_spa', 'A', 6, 'Yakone'); scanner('br_sca', 'A', 7, 'Rayen Tage'); blaster('br_bla', 'A', 5, 'Wei Xinyue')
chiodi('br_ngb', 'B', 1, 'Osvald Coşkun'); squarta('br_sqb', 'B', 2, 'Tjaart Verwoerd'); tecnico('br_gtb', 'B', 3, 'Mitar Balbina')
chiodi('br_ngc', 'C', 17, 'Reenie Tjeerd'); squarta('br_sqc', 'C', 18, 'Jing Yun'); tecnico('br_gtc', 'C', 19, 'Jeanne Morris')
blaster('br_bld', 'D', 13, 'Irêna Karen'); spacca('br_spd', 'D', 14, 'Thalia Iola'); scanner('br_scd', 'D', 15, 'Konstantin Timo')
tipo('br_tr', 'Squadra Trivella', 2, [A('esplora', 1, tr=3), A('attacca', 2, xv=2, r=0)], ped='br_tri', img=10, nomi='Philander Nizzola')
tipo('br_ca', 'Squadra Cingolato', 3, [A('esplora', 1, tr=3), A('attacca', 2, r=0), A('sopprimi', 3)], ped='br_cin', img=11, nomi='Lindiwe Ildefonso')
tipo('br_ds', 'Disturbatore', 3, [A('muovi', 1), A('attacca', 1), A('sopprimi', 3, xv=3, area=1)], ped='br_ds', img=12, nomi='Sjaak Davoud')
tipo('br_ne', 'Interferenza', 1, [], img=20)
# LFA
tipo('lf_cp', 'Capitano', 9, [A('rinforza', 3), A('comanda', 2)], cmd=True, img=21, nomi='Siarl Wagner')
tipo('lf_sgy', 'Sergente', 7, [A('rinforza', 2, sq='Y'), A('ispira', 1, sq='Y')], 'Y', True, img=22, nomi='Luíseach Vāduva')
tipo('lf_sgz', 'Sergente', 7, [A('rinforza', 2, sq='Z'), A('ispira', 1, sq='Z')], 'Z', True, img=27, nomi='Meinhard van Laren')
def guardia(k, sq, img, nome):
    tipo(k, 'Guardia', 5, [A('muovi', 1), A('controlla'), A('attacca', 1), A('attacca', 0, xv=1, r=0)], sq, ped=k, img=img, nomi=nome)
def esplor(k, sq, img, nome):
    tipo(k, 'Esploratore', 6, [A('esplora', 2), A('ricognizione'), A('attacca', 1)], sq, ped=k, img=img, nomi=nome)
def merc(k, sq, img, nome):
    tipo(k, 'Mercenario', 5, [A('muovi', 1), A('controlla'), A('attacca', 1), A('attacca', 2, xv=2, r=0)], sq, ped=k, img=img, nomi=nome)
def cecch(k, sq, img, nome):
    tipo(k, 'Cacciatore', 6, [A('esplora', 2), A('ricognizione'), A('attacca', 2)], sq, ped=k, img=img, nomi=nome)
guardia('lf_gy', 'Y', 23, 'Óengus Ó Catháin'); esplor('lf_ey', 'Y', 24, "D'Anjor Herlewe"); merc('lf_my', 'Y', 25, 'Ranjeet Bardakçı'); cecch('lf_cy', 'Y', 26, 'Ji-hye Joyner')
guardia('lf_gz', 'Z', 28, 'Jin Steiner'); esplor('lf_ez', 'Z', 29, 'Zviad Odysseus'); merc('lf_mz', 'Z', 39, 'Jacek Nelson'); cecch('lf_cz', 'Z', 30, 'Khonsu Hayden')
# mech: navigatore, artigliere, comandante (le carte di un mech hanno tutte la stessa pedina)
MECH = {'a': ('Artemis', 4, 0), 'l': ('Lyssa', 5, 0), 'h': ('Hades', 5, 0), 'c': ('Centurion', 6, 2), 'v': ('Vulcan', 5, 0)}
tipo('lf_na', 'Navigatore', 4, [A('esplora', 2), A('ricognizione')], 'A', ped='lf_a', img=32, nomi='Amar McTavish')
tipo('lf_aa', 'Artigliere', 3, [A('attacca', 2, r=0), A('sopprimi', 3)], 'A', ped='lf_a', img=31, nomi='Paquita Koolen')
tipo('lf_ca', 'Comandante', 5, [A('muovi', 2), A('rinforza', 2, sq='A'), A('attacca', 2, r=0), A('sopprimi', 3)], 'A', ped='lf_a', img=33, nomi='Danika Ruggeri')
tipo('lf_nl', 'Navigatore', 3, [A('esplora', 1), A('ricognizione')], 'L', ped='lf_l', img=34, nomi='Umid Dainhou')
tipo('lf_al', 'Artigliere', 2, [A('attacca', 2, r=2, area=1), A('attacca', 0, xv=2, r=2)], 'L', ped='lf_l', img=35, nomi='Sanjeet Sadik')
tipo('lf_cl', 'Comandante', 4, [A('muovi', 1), A('rinforza', 2, sq='L'), A('attacca', 2, r=2, area=1), A('attacca', 0, xv=2, r=2)], 'L', ped='lf_l', img=36, nomi='Liu Yong')
tipo('lf_nh', 'Navigatore', 3, [A('esplora', 1), A('ricognizione')], 'H', ped='lf_h', img=37, nomi='Iha Susumu')
tipo('lf_ah', 'Artigliere', 2, [A('impulso', 2, r=1)], 'H', ped='lf_h', img=38, nomi='Larissa Otis')
tipo('lf_ch', 'Comandante', 4, [A('muovi', 1), A('rinforza', 2, sq='H'), A('impulso', 2, r=1)], 'H', ped='lf_h', img=47, nomi='Isabel Vašek')
tipo('lf_nc', 'Navigatore', 3, [A('esplora', 1), A('ricognizione')], 'C', ped='lf_c', img=40, nomi='Sayyid Mata')
tipo('lf_ac', 'Artigliere', 2, [A('attacca', 2, r=0), A('sopprimi', 3)], 'C', ped='lf_c', img=41, nomi='Usama McCrae')
tipo('lf_cc', 'Comandante', 4, [A('muovi', 1), A('rinforza', 2, sq='C'), A('attacca', 2, r=0), A('sopprimi', 3)], 'C', ped='lf_c', img=42, nomi='Krunoslav Langenberg')
tipo('lf_nv', 'Navigatore', 3, [A('esplora', 1), A('ricognizione')], 'V', ped='lf_v', img=43, nomi='Klas Vespa')
tipo('lf_av', 'Artigliere', 2, [A('attacca', 2), A('sopprimi', 4)], 'V', ped='lf_v', img=44, nomi='Alen Abbà')
tipo('lf_cv', 'Comandante', 4, [A('muovi', 1), A('rinforza', 2, sq='V'), A('attacca', 2), A('sopprimi', 4)], 'V', ped='lf_v', img=45, nomi='Tali Stroud')
tipo('lf_dr', 'Drone', 8, [A('ricognizione'), A('ispira', 1, sq=['A', 'C', 'H', 'L', 'V'])], cmd=True, img=46, nomi='LFA CQ-9 Mk.II')
tipo('lf_ne', 'Interferenza', 1, [], img=48)

# ---------------------------------------------------------------- pedine (dif = difesa; arm = corazzata, cioè mezzo o mech)
PED = {}
def ped(k, nome, dif, sq='', arm=0, bonus=0, tr=0, img=''):
    PED[k] = {'f': k[:2], 'nome': nome, 'dif': dif, 'sq': sq, 'arm': arm, 'bonus': bonus, 'tr': tr, 'img': img or k}
for k, t in TIPI.items():
    if t['ped'] == k:
        PED_DIF = {'Spaccatore': 4, 'Scanner': 5, 'Dinamitardo': 4, 'Sparachiodi': 4, 'Squartatore': 4, 'Geometra': 6, 'Disturbatore': 5,
                   'Guardia': 4, 'Esploratore': 5, 'Mercenario': 5, 'Cacciatore': 6}
        ped(k, t['nome'] + (' ' + t['sq'] if t['sq'] else ''), PED_DIF[t['nome']], t['sq'])
ped('br_tri', 'Trivella', 4, arm=1, bonus=1, tr=3)
ped('br_cin', 'Cingolato', 4, arm=1, tr=3)
for m, (n, d, b) in MECH.items():
    ped('lf_' + m, n, d, m.upper(), arm=1, bonus=b)

# strutture: [difesa corazzata, copertura in più, punti obiettivo]
STR = {'edificio': [5, 1, 0], 'bunker': [8, 1, 1], 'capsula': [6, 2, 0], 'comms': [6, 0, 0], 'trappola': [4, 1, 0], 'porta': [8, 0, 0]}

# ---------------------------------------------------------------- tavole
def carica(n):
    sp = importlib.util.spec_from_file_location('t' + n, os.path.join(C, n + '.py')); t = importlib.util.module_from_spec(sp); sp.loader.exec_module(t)
    vf = os.path.join(C, n + '_vtx.json'); VT = json.load(open(vf)) if os.path.exists(vf) else {}
    for k in t.SP:
        t.SP[k]['p'] = [tuple(VT[str(v)]) if isinstance(v, int) else tuple(v) for v in t.SP[k]['p']]
    return t

def segd(p, a, b):
    ax, ay = a; bx, by = b; px, py = p; dx, dy = bx - ax, by - ay; L = dx * dx + dy * dy
    u = 0 if L == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / L)); return math.hypot(px - ax - u * dx, py - ay - u * dy)
def condiviso(P, Q, tol=9):
    tot = 0
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]; L = math.dist(a, b); k = max(2, int(L / 5))
        for j in range(k):
            x = (a[0] + (b[0] - a[0]) * (j + .5) / k, a[1] + (b[1] - a[1]) * (j + .5) / k)
            if min(segd(x, Q[m], Q[(m + 1) % len(Q)]) for m in range(len(Q))) < tol: tot += L / k
    return tot
def dentro(p, P):
    x, y = p; c = False
    for i in range(len(P)):
        (x1, y1), (x2, y2) = P[i], P[(i + 1) % len(P)]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1: c = not c
    return c
def centro(P):
    """punto interno più lontano dai bordi (per posare le pedine)"""
    xs = [p[0] for p in P]; ys = [p[1] for p in P]; meglio = None; dm = -1
    for i in range(41):
        for j in range(41):
            q = (min(xs) + (max(xs) - min(xs)) * i / 40, min(ys) + (max(ys) - min(ys)) * j / 40)
            if not dentro(q, P): continue
            d = min(segd(q, P[m], P[(m + 1) % len(P)]) for m in range(len(P)))
            if d > dm: dm, meglio = d, q
    return [round(meglio[0], 1), round(meglio[1], 1)], round(dm, 1)

def tavola(n):
    t = carica(n); ks = list(t.SP); adj = {k: set() for k in ks}
    for i, a in enumerate(ks):
        for b in ks[i + 1:]:
            if t.SP[a].get('area', 0) == t.SP[b].get('area', 0) and condiviso(t.SP[a]['p'], t.SP[b]['p']) > 18:
                adj[a].add(b); adj[b].add(a)
    ponti = getattr(t, 'PONTI', {})
    for d, sost in ponti.items():
        for x in list(adj[d]): adj[x].discard(d)
        adj[d] = set(sost) | (adj[d] & set(ponti))
        for x in sost: adj[x].add(d)
    porte = getattr(t, 'PORTE', [])
    for a, b in porte: adj[a].add(b); adj[b].add(a)
    for a, b in getattr(t, 'NO', []): adj[a].discard(b); adj[b].discard(a)
    for a, b in getattr(t, 'SI', []): adj[a].add(b); adj[b].add(a)
    idx = {k: i for i, k in enumerate(ks)}
    out = []
    for k in ks:
        s = t.SP[k]; c, rag = centro(s['p'])
        e = {'id': k, 'p': [list(map(round, q)) for q in s['p']], 'c': c, 'rag': rag, 'adj': sorted(idx[x] for x in adj[k])}
        for q in ('el', 'cov', 'ob', 'imp', 'uscita', 'equip', 'area'):
            if s.get(q): e[q] = s[q]
        if 'ponte' in s or k in ponti: e['ponte'] = 1
        if s.get('spawn'): e['spawn'] = [s['spawn'][0][:2], list(s['spawn'][1:])]
        st = [x for x in s.get('str', []) if x in STR]
        if st: e['str'] = st[0]
        pe = [x for x in s.get('str', []) if x in ('civile', 'prigioniero')]
        if pe: e['civ'] = pe[0]
        if s.get('seg'):
            ct = [0, 0]
            for f, z in s['seg']:
                g = 0 if f == 'br' else 1; ct[g] = max(ct[g], 2 if z == 'ct' else 1)
            e['ct'] = ct
        if s.get('unita'): e['unita'] = s['unita']
        out.append(e)
    pp = []
    for a, b in porte:
        P, Q = t.SP[a]['p'], t.SP[b]['p']; pts = []
        for i in range(len(P)):
            u, v = P[i], P[(i + 1) % len(P)]; L = math.dist(u, v); k = max(2, int(L / 4))
            for j in range(k):
                x = (u[0] + (v[0] - u[0]) * (j + .5) / k, u[1] + (v[1] - u[1]) * (j + .5) / k)
                if min(segd(x, Q[m], Q[(m + 1) % len(Q)]) for m in range(len(Q))) < 9: pts.append(x)
        if pts: pp.append([round(sum(q[0] for q in pts) / len(pts)), round(sum(q[1] for q in pts) / len(pts))])
        else: pp.append([round((centro(P)[0][0] + centro(Q)[0][0]) / 2), round((centro(P)[0][1] + centro(Q)[0][1]) / 2)])
    return out, [[idx[a], idx[b], q[0], q[1]] for (a, b), q in zip(porte, pp)]

# ---------------------------------------------------------------- missioni
NOMI_T = {'Supervisor': 'br_sv', 'SqL A': 'br_qa', 'SqL B': 'br_qb', 'SqL C': 'br_qc', 'SqL D': 'br_qd', 'Hewer A': 'br_spa', 'Hewer D': 'br_spd',
          'Hewer C': 'br_spd', 'Scanner A': 'br_sca', 'Scanner D': 'br_scd', 'Blaster A': 'br_bla', 'Blaster D': 'br_bld', 'Nailgunner B': 'br_ngb',
          'Nailgunner C': 'br_ngc', 'Ripper B': 'br_sqb', 'Ripper C': 'br_sqc', 'SurveyTech B': 'br_gtb', 'SurveyTech C': 'br_gtc', 'Drill Crew': 'br_tr',
          'Hauler Crew': 'br_ca', 'Disrupter': 'br_ds', 'Disruptor': 'br_ds',
          'Captain': 'lf_cp', 'Sgt Y': 'lf_sgy', 'Sgt Z': 'lf_sgz', 'CorpSec Y': 'lf_gy', 'CorpSec Z': 'lf_gz', 'Scout Y': 'lf_ey', 'Scout Z': 'lf_ez',
          'Merc Y': 'lf_my', 'Merc Z': 'lf_mz', 'Stalker Y': 'lf_cy', 'Stalker Z': 'lf_cz', 'Drone': 'lf_dr'}
for m in 'ALHCV':
    NOMI_T['Commander ' + m] = 'lf_c' + m.lower(); NOMI_T['Gunner ' + m] = 'lf_a' + m.lower(); NOMI_T['Nav ' + m] = 'lf_n' + m.lower()

def forze(testo):
    """'Supervisor D; SqL B S; Hewer A D+4S' -> {chiave: [mazzo, riserva]}"""
    r = {}
    for v in testo.split(';'):
        v = v.strip(); nome, q = v.rsplit(' ', 1); d = s = 0
        for p in q.split('+'):
            if p == 'D': d += 1
            elif p == 'S': s += 1
            elif p.endswith('S'): s += int(p[:-1])
        k = NOMI_T[nome]; r[k] = [d, s]
    return r

MIS = [
 dict(n=1, titolo='Lo prenderemo con la forza', luogo='Spazioporto Gateway Epsilon', ini='lf',
      ob=[{'t': 'una', 'l': [{'t': 'punti', 'n': 5}, {'t': 'neutralizza', 'n': 3}]}] * 2,
      testo="Primi colpi della guerra: le forze di sicurezza della LFA scendono a Gateway Epsilon per prendersi il ghiaccio d'acqua dei Breakers.",
      F=['Supervisor D; SqL B D; Ripper B D+4S; SurveyTech B D+2S; Nailgunner B D+2S', 'SqL C D; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S',
         'Captain D; Sgt Y D; CorpSec Y D+4S; Scout Y D+2S; Commander A D; Gunner A 2S; Nav A 2S', 'Sgt Z D; CorpSec Z D+4S; Scout Z D+2S; Commander V D; Gunner V 2S; Nav V 2S']),
 dict(n=2, titolo='Qui non siete i benvenuti', luogo='Scavo di ghiaccio Gamma 9', ini='br',
      ob=[{'t': 'una', 'l': [{'t': 'punti', 'n': 7}, {'t': 'neutralizza', 'n': 3}]}] * 2,
      testo='La LFA vuole lo scavo Gamma 9, ma i Breakers la aspettano nei tunnel: le fosse di ghiaccio si attraversano solo su ponti e passerelle.',
      F=['Supervisor D; SqL A D; Hewer A D+4S; Scanner A D+2S; Blaster A D+2S', 'SqL C D; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S',
         'Captain D; Sgt Y D; CorpSec Y D+4S; Stalker Y D+1S; Commander H D; Gunner H 2S; Nav H 2S', 'Sgt Z D; CorpSec Z D+4S; Stalker Z D+1S; Commander V D; Gunner V 2S; Nav V 2S']),
 dict(n=3, titolo='La rappresaglia', luogo='Zona abitativa 33-C', ini='lf',
      ob=[{'t': 'una', 'l': [{'t': 'civili', 'n': 6}, {'t': 'neutralizza', 'n': 3}]}, {'t': 'una', 'l': [{'t': 'distruggi', 's': 'edificio', 'n': 3}, {'t': 'neutralizza', 'n': 3}]}],
      testo="La LFA vuole radere al suolo la zona abitativa 33-C; i Breakers devono mettere in salvo le famiglie dei minatori.",
      nota='Quando i Breakers controllano uno spazio con un civile, il civile è in salvo. La LFA vince distruggendo 3 edifici.',
      F=['Supervisor D; SqL A D; Hewer A D+4S; Scanner A D+2S; Blaster A D+2S; Drill Crew D+2S', 'SqL C D; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S; Disrupter D+2S',
         'Captain D; Sgt Y D; CorpSec Y D+4S; Merc Y D+3S; Commander C D; Gunner C 2S; Nav C 2S; Commander H D; Gunner H 2S; Nav H 2S',
         'Drone D; Sgt Z D; CorpSec Z D+4S; Merc Z D+3S; Commander V D; Gunner V 2S; Nav V 2S; Commander A D; Gunner A 2S; Nav A 2S']),
 dict(n=4, titolo='Non sarà una guerra breve', luogo='Struttura Zeta', ini='lf',
      ob=[{'t': 'pv', 'n': 4}] * 2,
      testo="Corsa ai bunker della struttura Zeta, pieni di armi dimenticate: chi li svuota per primo avrà il vantaggio.",
      nota='Punti vittoria: 1 per ogni unità nemica neutralizzata e 1 per ogni punto obiettivo controllato, se la sua struttura è ancora in piedi.',
      F=['Supervisor D; SqL A D; SqL B S; Hewer A D+4S; Scanner A D+2S; Blaster A 3S; Ripper B 5S; SurveyTech B 3S; Nailgunner B 3S; Disrupter D+2S; Hauler Crew 3S',
         'SqL C D; SqL D S; Ripper C D+4S; SurveyTech C 3S; Nailgunner C D+2S; Hewer C 5S; Scanner D 3S; Blaster D 3S; Drill Crew D+2S',
         'Captain D; Sgt Y D; CorpSec Y D+4S; Scout Y D+2S; Merc Y 4S; Stalker Y 2S; Commander L D; Gunner L 2S; Nav L 2S; Commander H S; Gunner H 2S; Nav H 2S; Commander A S; Gunner A 2S; Nav A 2S',
         'Drone D; Sgt Z D; CorpSec Z D+4S; Scout Z D+2S; Merc Z 4S; Stalker Z 2S; Commander C D; Gunner C 2S; Nav C 2S; Commander V S; Gunner V 2S; Nav V 2S']),
 dict(n=5, titolo='Evasione', luogo='Piattaforma orbitale T6', ini='br',
      ob=[{'t': 'una', 'l': [{'t': 'prigioniero'}, {'t': 'neutralizza', 'n': 5}]}, {'t': 'una', 'l': [{'t': 'distruggi', 's': 'capsula', 'n': 2}, {'t': 'neutralizza', 'n': 5}]}],
      testo="Un caposquadra dei Breakers è prigioniero sulla piattaforma T6: bisogna liberarlo e portarlo a una capsula di salvataggio.",
      nota='Un\'unità dei Breakers che lascia lo spazio del prigioniero lo porta con sé. Le porte chiuse non si attraversano: si aprono con l\'equipaggiamento PORTE o abbattendole.',
      F=['Supervisor D; SqL A D; SqL B S; Hewer A D+4S; Scanner A D+2S; Blaster A D+2S; Ripper B 5S; SurveyTech B 3S; Nailgunner B 3S',
         'SqL C D; SqL D S; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S; Hewer D 5S; Scanner D 3S; Blaster D 3S; Disruptor D+2S',
         'Captain D; Sgt Y D; CorpSec Y 5S; Scout Y 3S; Merc Y D+3S; Stalker Y D+1S; Commander A D; Gunner A 2S; Nav A 2S; Commander V S; Gunner V 2S; Nav V 2S',
         'Drone S; Sgt Z D; CorpSec Z 5S; Scout Z 3S; Merc Z D+3S; Stalker Z D+1S; Commander H D; Gunner H 2S; Nav H 2S; Commander C S; Gunner C 2S; Nav C 2S']),
 dict(n=6, titolo='Rimetterli in sesto', luogo="Impianto di smantellamento", ini='br',
      ob=[{'t': 'neutralizza', 'mech': 1, 'n': 3}, {'t': 'una', 'l': [{'t': 'fuga', 'mech': 1, 'n': 2}, {'t': 'neutralizza', 'n': 3}]}],
      testo="La LFA riattiva i vecchi mech abbandonati nell'impianto e vuole portarli in orbita; i Breakers devono distruggerli prima.",
      nota="I mech della LFA cominciano disattivati: non si rinforzano finché un'unità LFA non controlla il loro spazio. Un mech fugge muovendosi da uno spazio col simbolo d'uscita. Le torrette laser: ATTACCA 2, gittata 2.",
      F=['Supervisor D; SqL A S; SqL B D; Hewer A 5S; Scanner A 3S; Blaster A 3S; Ripper B D+4S; SurveyTech B D+2S; Nailgunner B D+2S',
         'SqL C D; SqL D S; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S; Hewer D 5S; Scanner D 3S; Blaster D 3S; Hauler Crew D+2S',
         'Captain D; Sgt Y D; CorpSec Y D+4S; Scout Y D+2S; Merc Y D+3S; Stalker Y 2S; Commander L S; Gunner L 2S; Nav L 2S; Commander H S; Gunner H 2S; Nav H 2S; Commander A S; Gunner A 2S; Nav A 2S',
         'Sgt Z D; CorpSec Z D+4S; Scout Z D+2S; Merc Z D+3S; Stalker Z 2S; Commander C S; Gunner C 2S; Nav C 2S; Commander V S; Gunner V 2S; Nav V 2S']),
 dict(n=7, titolo='Dobbiamo controllare le stelle', luogo='Spazioporto Gateway Alpha 1', ini='lf',
      ob=[{'t': 'una', 'l': [{'t': 'punti', 'n': 6}, {'t': 'neutralizza', 'n': 5}]}] * 2,
      testo="Chi tiene Gateway Alpha 1 tiene l'orbita: la LFA attacca lo spazioporto principale dei Breakers.",
      nota='Torretta laser: ATTACCA 2, gittata 2, contro personale e mezzi. Torre radio: DIRIGI 1.',
      F=['Supervisor D; SqL A D; SqL B S; Hewer A D+4S; Scanner A D+2S; Blaster A D+2S; Ripper B 5S; SurveyTech B 3S; Nailgunner B 3S; Hauler Crew D+2S',
         'SqL C D; SqL D S; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S; Hewer D 5S; Scanner D 3S; Blaster D 3S; Disruptor 3S; Drill Crew D+2S',
         'Captain D; Drone S; Sgt Y D; CorpSec Y D+4S; Scout Y D+2S; Merc Y 4S; Stalker Y 2S; Commander L D; Gunner L 2S; Nav L 2S; Commander A D; Gunner A 2S; Nav A 2S',
         'Sgt Z D; CorpSec Z D+4S; Scout Z D+2S; Merc Z 4S; Stalker Z 2S; Commander C D; Gunner C 2S; Nav C 2S; Commander V D; Gunner V 2S; Nav V 2S; Commander H S; Gunner H 2S; Nav H 2S']),
 dict(n=8, titolo='Di superficie e di spazio', luogo='Crater Hills e stazione Cyclon 1A', ini='lf',
      ob=[{'t': 'una', 'l': [{'t': 'punti', 'n': 7}, {'t': 'neutralizza', 'n': 5}]}] * 2,
      testo="Lo scontro finale si combatte insieme sulla superficie e in orbita: chi distrugge le comunicazioni dell'altro lascia isolate le sue truppe.",
      nota="Due aree separate: niente movimenti né attacchi fra la stazione e Callisto. Se cade una torre comms della stazione, tutte le unità LFA su Callisto sono soppresse; se cade una torre comms su Callisto, tutte le unità dei Breakers sulla stazione sono soppresse.",
      F=['Supervisor D; SqL A D; SqL B S; Hewer A D+4S; Scanner A D+2S; Blaster A D+2S; Ripper B 5S; SurveyTech B 3S; Nailgunner B 3S; Drill Crew D+2S; Hauler Crew 3S',
         'SqL C D; SqL D S; Ripper C D+4S; SurveyTech C D+2S; Nailgunner C D+2S; Hewer D 5S; Scanner D 3S; Blaster D 3S; Disruptor 3S',
         'Captain D; Drone S; Sgt Y D; CorpSec Y 5S; Scout Y D+2S; Merc Y D+3S; Stalker Y 2S; Commander L D; Gunner L 2S; Nav L 2S; Commander V S; Gunner V 2S; Nav V 2S',
         'Sgt Z D; CorpSec Z 5S; Scout Z D+2S; Merc Z D+3S; Stalker Z 2S; Commander H D; Gunner H 2S; Nav H 2S; Commander A D; Gunner A 2S; Nav A 2S; Commander C S; Gunner C 2S; Nav C 2S']),
]

def missione(M):
    sp, porte = tavola('s%d' % M['n'])
    mazzo = [{}, {}]; riserva = [{}, {}]; forza = {}
    for i, testo in enumerate(M['F']):
        g = i // 2; f = i % 2 + 1
        for k, (d, s) in forze(testo).items():
            if d: mazzo[g][k] = mazzo[g].get(k, 0) + d
            if s: riserva[g][k] = riserva[g].get(k, 0) + s
            p = TIPI[k]['ped']
            if p: forza[p] = f
    for g, f in enumerate(('br', 'lf')):
        mazzo[g][f + '_ne'] = 2; riserva[g][f + '_ne'] = 8
    pedine = []
    for i, s in enumerate(sp):
        for b in s.pop('unita', []):
            b = {'br_dis': 'br_ds', 'br_bla': 'br_bla', 'br_dri': 'br_tri', 'br_hau': 'br_cin'}.get(b, b.replace('lfa_', 'lf_'))
            pedine.append([b, i])
    regole = {}
    if M['n'] == 6: regole['mech_spenti'] = 1
    if M['n'] == 8: regole['comms'] = 1
    if M['n'] == 3: regole['civili'] = 1
    if M['n'] == 5: regole['prigioniero'] = 1
    return {'id': 'C%02d' % M['n'], 'gioco': 'callisto', 'n': str(M['n']), 'titolo': M['titolo'], 'data': M['luogo'], 'testo': M['testo'],
            'nota': M.get('nota', 'Per controllare uno spazio usa CONTROLLA con un\'unità che vi si trova; non puoi se il nemico lo controlla e ha un\'unità lì.'),
            'faz': ['br', 'lf'], 'ini': M['ini'], 'ob': M['ob'], 'tavola': 'tavole/c%02d' % M['n'], 'tessere': sp, 'porte': porte,
            'pedine': pedine, 'ingressi': [], 'forza': forza, 'mazzo': mazzo, 'riserva': riserva, 'veicoli': [], 'mine': -1, 'regole': regole}

LAY = {'br_sv': [1, 1], 'br_tr': [1, 1], 'br_ca': [1, 2], 'br_ds': [1, 2], 'lf_cp': [1, 1], 'lf_sgy': [1, 1], 'lf_sgz': [1, 1], 'lf_dr': [1, 1], 'lf_ah': [1]}
for k, t in TIPI.items():
    n = len(t['az'])
    if k in LAY: t['lay'] = LAY[k]
    elif k.startswith('br_q'): t['lay'] = [2, 1]
    elif t['nome'] in ('Scanner', 'Esploratore', 'Cacciatore'): t['lay'] = [2, 1]
    elif t['nome'] in ('Dinamitardo', 'Sparachiodi'): t['lay'] = [1, 2]
    elif n == 4: t['lay'] = [2, 2]
    elif n == 2: t['lay'] = [1, 1]
    elif n: t['lay'] = [n]
    assert sum(t.get('lay', [])) == n, k

if __name__ == '__main__':
    out = {'tipi': TIPI, 'pedine': PED, 'strutture': STR, 'scenari': [missione(M) for M in MIS]}
    json.dump(out, open(os.path.join(R, 'dati', 'callisto.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
    for s in out['scenari']:
        print(s['id'], len(s['tessere']), 'spazi', sum(s['mazzo'][0].values()), sum(s['mazzo'][1].values()), 'carte in mazzo', s['pedine'])
