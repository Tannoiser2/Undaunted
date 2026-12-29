#!/usr/bin/env python3
"""Costruisce dati/stalingrad.json dalle trascrizioni in tools/stalingrad/ (tessere, carte, mappe, schede, stati, briefing).

Undaunted: Stalingrad è una campagna: il motore compone ogni partita (tessere attuali della città, mazzi dalle carte
disponibili) a partire da questi dati e dallo stato della campagna salvato.
Fazioni: de = Germania (Wehrmacht), su = Unione Sovietica.
"""
import json, os, re
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
T = R + '/tools/stalingrad/'
FAZ = {'G': 'de', 'S': 'su'}

# ------------------------------------------------------------------ tessere
tess = {}
for l in open(T + 'tessere.txt'):
    l = l.strip()
    if not l or l.startswith('#'):
        continue
    p = l.split()
    img, cod, cop = p[0], p[1], int(p[2])
    d = {'img': img, 'cop': cop}
    rest = p[3:]
    if rest and rest[0] == 'E':
        d['bcop'] = int(rest[1]); d['sd'] = int(rest[2]); rest = rest[3:]
        if rest and rest[0] == 'imp':
            d['imp'] = 1; rest = rest[1:]
    if rest and rest[0] == 'F':
        d['fort'] = int(rest[1]); rest = rest[2:]
    if rest:
        d['nome'] = ' '.join(rest)
    tess[cod] = d
NOMI_LUOGHI = {"School No. 6": "Scuola n. 6", "The Milk House": "Casa del Latte", "The Voentorg": "Voentorg",
    "Metalworkers' House": "Casa dei Metallurgici", "School No. 38": "Scuola n. 38", "Zabolotny's House": "Casa di Zabolotnij",
    "Pavlov's House": "Casa di Pavlov", "L-Shaped House": "Casa a L", "Waterworks": "Acquedotto", "Grudinin's Steam Mill": "Mulino di Grudinin",
    "Railway Workers' House": "Casa dei Ferrovieri", "Brewery": "Birrificio", "Power Plant": "Centrale elettrica",
    "Locomotive Depot": "Deposito locomotive", "13th Guards Command Post": "Comando della 13a Guardie"}
for d in tess.values():
    if 'nome' in d:
        d['nome'] = NOMI_LUOGHI.get(d['nome'], d['nome'])
assert len(tess) == 129, len(tess)

# ------------------------------------------------------------------ unità (pedine)
UNI = {  # titolo -> (codice, nome, difesa, corazzato)
    'Rifleman': ('fu', 'Fucilieri', 4, 0), 'Scout': ('es', 'Esploratori', 5, 0), 'Machine Gunner': ('mi', 'Mitraglieri', 4, 0),
    'Engineer': ('gn', 'Genieri', 5, 0), 'Sniper': ('cec', 'Cecchini', 5, 0), 'Sharpshooter': ('tir', 'Tiratori scelti', 5, 0),
    'Romanian': ('rom', 'Romeni', 4, 0), 'Partisan': ('par', 'Partigiani', 4, 0), 'Antitank Gun': ('acc', 'Cannone anticarro', 5, 0),
    'Panzer III': ('p3', 'Panzer III', 4, 1), 'Panzer IV': ('p4', 'Panzer IV', 5, 1), 'StuG': ('sg', 'StuG', 6, 1),
    'T34': ('t34', 'T-34', 6, 1), 'T34-76 mod': ('t76', 'T-34/76 mod.', 6, 1), 'KV-1': ('kv', 'KV-1', 7, 1)}
COMANDO = {'Platoon Sergeant': 'Sergente di Plotone', 'Squad Leader': 'Caposquadra', 'Platoon Guide': 'Guida di Plotone',
    'Tank Commander': 'Comandante dei carri', 'Bomber': 'Bombardieri', 'Artillery': 'Artiglieria', 'Night Witches': 'Streghe della Notte',
    'AAA Gun': 'Contraerea', 'Low Morale': 'Morale basso', 'Fog of War': 'Nebbia di Guerra', 'Command Post': 'Schieramento'}
pedine = {}
def ped(f, titolo, sq):
    cod, nome, dif, arm = UNI[titolo]
    sq = sq.replace('cmd', '').strip()
    k = f + '_' + cod + (sq.lower() if sq else '')
    if k not in pedine:
        pedine[k] = {'f': f, 'nome': nome + (' ' + sq if sq else ''), 'dif': dif, 'sq': sq, 'arm': arm}
    return k

# ------------------------------------------------------------------ carte
AZ = {'Move': 'muovi', 'Attack': 'attacca', 'Control': 'controlla', 'Scout': 'esplora', 'Recon': 'ricognizione',
    'Conceal': 'nascondi', 'Suppress': 'sopprimi', 'Bolster': 'rinforza', 'Inspire': 'ispira', 'Command': 'comanda',
    'Guide': 'dirigi', 'Stalk': 'infiltra', 'Mine': 'mina', 'Demo': 'demolisci', 'Antitank': 'anticarro', 'Grenade': 'granata',
    'Bomb': 'bomba', 'Assault': 'assalto', 'Reposition': 'riposiziona', 'Explore': 'perlustra', 'Support': 'sostegno',
    'Force': 'forza', 'Ready': 'pronti', 'Antiair': 'contraerea', 'Smoke': 'fumo', 'Overwatch': 'vigila', 'Flame': 'fiamme',
    'Area Suppress': 'sopprimi'}
def azione(s):
    s = s.strip()
    up = '*' in s
    s = s.replace('*', '')
    m = re.match(r'(Area Suppress|[A-Za-z]+)\s*(\d+)?(?:/(\d+))?\s*([ABCTS])?\s*(?:(<=|>=)\s*(\d+))?$', s)
    assert m, s
    n, x, y, sq, cmp, rr = m.groups()
    a = {'a': AZ[n], 'x': int(x) if x else 0}
    if y:
        a['y'] = int(y)
    if sq:
        a['sq'] = sq
    if cmp == '<=':
        a['r'] = int(rr)
    elif cmp == '>=':
        a['rmin'] = int(rr)
    if n == 'Area Suppress':
        a['area'] = 1
    if up:
        a['up'] = 1
    return a

tipi = {}
for l in open(T + 'carte.txt'):
    l = l.strip()
    if not l or l.startswith('#'):
        continue
    des, ini, tit, sq, az = l.split('|')
    f = FAZ[des[0]]
    classe = des[2]          # S L U R
    num = des[4:]
    if tit == 'Fog of War':
        k = f + '_ne'
        t = tipi.setdefault(k, {'k': k, 'f': f, 'nome': 'Nebbia di Guerra', 'ini': 1, 'az': [], 'sq': '', 'cmd': False, 'ped': '',
            'carte': [], 'nomi': [], 'spec': '', 'des': [], 'titolo': 'Fog of War', 'classe': 'S'})
        t['carte'].append('st_' + des); t['des'].append(des); t['nomi'].append('Nebbia di Guerra')
        continue
    k = f + '_' + classe.lower() + num
    cmd = 'cmd' in sq or tit in COMANDO
    sqd = sq.replace('cmd', '').strip()
    t = {'k': k, 'f': f, 'nome': COMANDO.get(tit, UNI.get(tit, ('', tit))[1]) + (' ' + sqd if sqd and sqd not in 'S' else (' ' + sqd if sqd else '')),
        'ini': int(ini) if ini != '-' else 0, 'az': [], 'sq': sqd, 'cmd': cmd, 'ped': '', 'carte': ['st_' + des], 'nomi': [des],
        'spec': '', 'des': [des], 'titolo': tit, 'classe': classe}
    t['nomi'] = [t['nome'] + {'U': ' (veterano)', 'R': ' (riserva)'}.get(classe, '')]
    if tit == 'Command Post':
        t['nome'] = t['nomi'][0] = 'Posto di comando'
        t['cp'] = [int(v) for v in az.split(';')]
    elif tit == 'Low Morale':
        t['morale'] = 1
    else:
        for s in az.split(';'):
            if s.strip() == 'Remove at scenario end':
                t['via'] = 1
            elif s.strip() == 'Low Morale':
                t['morale'] = 1
            else:
                t['az'].append(azione(s))
    if not cmd and tit in UNI:
        t['ped'] = ped(f, tit, sqd)
    tipi[k] = t

# ------------------------------------------------------------------ mappe
mappe = {}
cur = None
for l in open(T + 'mappe.txt'):
    l = l.rstrip()
    if not l or (l.startswith('#') and not re.match(r'#\d|#500', l)):
        continue
    if l.startswith('#'):
        m = re.match(r'#(\w+)\s+(.*)', l)
        cur = {'id': m.group(1), 'titolo': m.group(2), 'tessere': [], 'mine': [], 'pm': 0}
        mappe[cur['id']] = cur
        continue
    p = l.split()
    if p[0] == 'P':
        cur['pm'] = int(p[1]); continue
    if p[0] == 'M':
        cur['mine'].append([int(p[1]), int(p[2]), FAZ['G' if p[3] == 'g' else 'S'], p[4]]); continue
    assert p[0] == 'T', l
    cod = p[1]
    t = {'n': int(cod[:3]), 'cod': cod, 'c': float(p[2]), 'r': float(p[3])}
    for a in p[4:]:
        if a.startswith('o='): t['ob'] = int(a[2:])
        elif a in ('sg', 'ss', 'cg', 'cs'):
            g = 0 if a[1] == 'g' else 1
            v = 2 if a[0] == 'c' else 1
            t.setdefault('ct', [0, 0]); t['ct'][g] = max(t['ct'][g], v)
        elif a.startswith('g=') or a.startswith('s='):
            t.setdefault('u' + a[0], []).extend(a[2:].split(','))
        elif a == 'mis': t['mis'] = 1
        elif a == 'fuga': t['fuga'] = 1
        elif a == 'tun': t['tun'] = 1
        elif a == 'cp': t['cp'] = 1
        elif a == 'tz': t['tz'] = 1
        elif a.startswith('a='): t['area'] = a[2:]
        else: raise Exception(l)
    cur['tessere'].append(t)
# codici delle pedine sulle mappe -> pedine
PM = {'Fu': 'fu', 'Es': 'es', 'Mi': 'mi', 'Gen': 'gn'}
SPEC = {'Cec': ('Sniper', ''), 'Tir': ('Sharpshooter', ''), 'Acc': ('Antitank Gun', ''), 'Rom': ('Romanian', ''),
    'CarIII_S': ('Panzer III', 'S'), 'CarIV_S': ('Panzer IV', 'S'), 'CarIII_T': ('Panzer III', 'T'), 'CarIV_T': ('Panzer IV', 'T'),
    'Stug_T': ('StuG', 'T'), 'T34_T': ('T34', 'T'), 'T3476_T': ('T34-76 mod', 'T'), 'KV1_T': ('KV-1', 'T')}
TIT = {'fu': 'Rifleman', 'es': 'Scout', 'mi': 'Machine Gunner', 'gn': 'Engineer'}
for m in mappe.values():
    for t in m['tessere']:
        for fz in ('g', 's'):
            l = t.pop('u' + fz, [])
            f = 'de' if fz == 'g' else 'su'
            out = []
            for q in l:
                if q in SPEC:
                    out.append(ped(f, *SPEC[q]))
                else:
                    mm = re.match(r'(Fu|Es|Mi|Gen)([ABC])$', q)
                    assert mm, q
                    out.append(ped(f, TIT[PM[mm.group(1)]], mm.group(2)))
            if out:
                t['p' + ('g' if fz == 'g' else 's')] = out

# ------------------------------------------------------------------ schede scenario
schede = {'G': {}, 'S': {}}
cur = None
for l in open(T + 'scenari.txt'):
    l = l.rstrip()
    if not l or l.startswith('#'):
        continue
    m = re.match(r'@([GS]) #(\d+)\s*(.*)', l)
    if m:
        cur = {'titolo': m.group(3)}
        schede[m.group(1)][m.group(2)] = cur
        continue
    k, v = l.split(':', 1)
    cur[k.strip()] = v.strip()
TITOLI = {'9 JANUARY SQUARE': 'Piazza 9 Gennaio', 'TAKE AIM': 'Prendere la mira', 'DEFEND THE LIGHTHOUSES': 'Difendere i fari',
    'CALL IN THE ENGINEERS': 'Chiamate il genio', 'THE SOUTHERN REACH': 'L\'ansa meridionale', 'AMBUSH': 'Imboscata',
    "WE CAN'T WAIT FOR THE TANKS": 'Non possiamo aspettare i carri', 'TANK SUPPORT': 'Appoggio dei carri', 'THE REAR GUARD': 'La retroguardia',
    'SEND IN THE REINFORCEMENTS': 'Mandate i rinforzi', 'THE NORTHERN REACH': 'L\'ansa settentrionale', 'RECONNAISSANCE': 'Ricognizione',
    'BREAKTHROUGH': 'Sfondamento', 'FIND A WAY IN': 'Trovare un passaggio', 'THE STRONGHOLD': 'La roccaforte', 'RATTENKRIEG': 'Rattenkrieg',
    'ONE SHALL STAND, ONE SHALL FALL': 'Uno resterà in piedi, uno cadrà'}
MESI = {'SEPTEMBER': 'settembre', 'OCTOBER': 'ottobre', 'NOVEMBER': 'novembre'}
AREE = {'9 January Square': 'PQ', 'Southern Reach': 'SR', 'Northern Reach': 'NR', 'German Headquarters': 'HQ_G', 'Soviet Headquarters': 'HQ_S'}
NOMI_AREE = {'PQ': 'Piazza 9 Gennaio', 'SR': 'Ansa meridionale', 'NR': 'Ansa settentrionale', 'HQ_G': 'Quartier generale tedesco',
    'HQ_S': 'Quartier generale sovietico', 'ST': 'Area di raccolta'}
def designazioni(s):
    """'G-L-037..G-L-039' o 'G-L-040' -> elenco"""
    out = []
    for part in s.split(','):
        part = part.strip()
        if '..' in part:
            a, b = part.split('..')
            for n in range(int(a[4:]), int(b[4:]) + 1):
                out.append(a[:4] + '%03d' % n)
        elif re.match(r'[GS]-[LURS]-\d{3}$', part):
            out.append(part)
        elif part:
            out.append(part)    # nome di carta (es. Bomber)
    return out
def mazzo(s):
    """testo del mazzo/rifornimento -> {base, tutti, tranne, voci:[[n, titolo, squadra]], morale}"""
    d = {'base': False, 'tutti': False, 'tranne': [], 'voci': [], 'ogni_unita': False}
    s = s.strip()
    if s.startswith('all'):
        d['tutti'] = True
        m = re.search(r'except (.*)', s)
        if m:
            for q in m.group(1).split(','):
                q = q.strip()
                mm = re.match(r'(.*?)\s+([ABCTS])$', q)
                d['tranne'].append([mm.group(1), mm.group(2)] if mm else [q, ''])
        return d
    parts = re.split(r'\s*\+\s*|,\s*', s)
    for q in parts:
        q = q.strip()
        if not q:
            continue
        if q.startswith('baseline'):
            d['base'] = True; continue
        if q == 'all Squad T cards':
            d['voci'].append([99, '*', 'T']); continue
        if q.startswith('1 card from every other unit'):
            d['ogni_unita'] = True; continue
        if q in ('Low Morale',):
            d['voci'].append([1, 'Low Morale', '']); continue
        mm = re.match(r'(\d+)?\s*(.*?)(?:\s+([ABCTS]))?$', q)
        n = int(mm.group(1)) if mm.group(1) else 99
        tit = mm.group(2).replace('Snipers', 'Sniper')
        if tit.endswith('s') and tit[:-1] in ('Bomber', 'Romanian'):
            tit = tit[:-1]
        d['voci'].append([n, tit, mm.group(3) or ''])
    return d
scenari = {}
for num, g in schede['G'].items():
    s = schede['S'].get(num, {})
    tit, data = g['titolo'].split(' - ')
    gg, mese, anno = data.split()
    sc = {'n': num, 'titolo': TITOLI[tit.strip()], 'data': '%s %s %s' % (gg, MESI[mese], anno), 'ini': 'de' if g['ini'] == 'G' else 'su',
        'area': AREE.get(g.get('area', ''), ''), 'next': {}, 'regole_testo': [g.get('special', ''), g.get('intel', ''), s.get('intel', '')],
        'p': {}}
    for part in g['next'].split(';'):
        a, b = part.split('->')
        sv, gv = b.split('/')
        sc['next'][a.strip()] = [sv.strip(), gv.strip()]   # [vittoria sovietica, vittoria tedesca]
    for F, src in (('G', g), ('S', s)):
        f = FAZ[F]
        d = {}
        for k in ('unlock', 'remove'):
            if src.get(k):
                d[k] = designazioni(src[k])
        if src.get('fortify'):
            v = src['fortify']
            if v.startswith('choose'):
                d['fortifica_scelta'] = [int(x) for x in re.findall(r'\d{3}', v)]
            else:
                d['fortifica'] = [int(x) for x in re.findall(r'\d{3}', v)]
        if src.get('setup'):
            d['setup'] = src['setup']
        if src.get('supply'):
            d['riserva'] = mazzo(src['supply'])
            d['mazzo'] = mazzo(src['deck'])
        sc['p'][f] = d
    scenari[num] = sc

# obiettivi e regole speciali, scritti a mano scenario per scenario (indice 0 = tedeschi, 1 = sovietici)
def P(n): return {'t': 'punti', 'n': n}
def MP(n, **k): d = {'t': 'mp', 'n': n}; d.update(k); return d
OB = {
    '011': [P(4), P(4)], '021': [MP(5), P(4)], '022': [P(4), MP(5)],
    '031': [MP(3), {'t': 'mpc', 'n': 12}], '032': [{'t': 'mpc', 'n': 12}, MP(3)],
    '041': [{'t': 'rotta', 'l': ['su_gna', 'su_gnb']}, MP(3)], '042': [MP(3), {'t': 'rotta', 'l': ['de_gna', 'de_gnb']}],
    '051': [P(5), P(5)], '052': [P(5), P(5)], '053': [P(5), P(5)], '054': [P(5), P(5)],
    '061': [{'t': 'su', 'n': 1, 'l': ['de_p3s', 'de_p4s'], 'dove': 'mis'}, {'t': 'rotta', 'l': ['de_p3s', 'de_p4s']}],
    '071': [P(3), MP(10)], '072': [P(3), MP(10)],
    '081': [{'t': 'mpc', 'n': 7, 'fughe': 1}, {'t': 'o', 'l': [{'t': 'ctrl_mis'}, {'t': 'rotta_tutti'}]}],
    '082': [{'t': 'rotta', 'n': 2, 'l': ['su_fuc', 'su_esc', 'su_mic']}, {'t': 'su', 'n': 2, 'l': ['su_fuc', 'su_esc', 'su_mic'], 'dove': 'mis'}],
    '091': [P(6), P(10)], '092': [P(10), P(6)],
    '101': [{'t': 'rotta', 'n': 2, 'l': '*'}, MP(7, fuga=2)], '102': [MP(7, fuga=2), {'t': 'rotta', 'n': 2, 'l': '*'}],
    '111': [{'t': 'rotta', 'n': 2, 'l': ['su_kvt', 'su_t34t', 'su_t76t']}, {'t': 'su', 'n': 1, 'l': 'veicolo', 'dove': 'mis'}],
    '133': [{'t': 'rotta', 'n': 2, 'l': ['su_kvt', 'su_t34t', 'su_t76t']}, {'t': 'su', 'n': 1, 'l': 'veicolo', 'dove': 'mis'}],
    '112': [P(2), MP(12)], '113': [P(2), MP(12)], '131': [P(2), MP(12)], '132': [P(2), MP(12)],
    '121': [{'t': 'mix', 'n': 10}, {'t': 'mix', 'n': 6}], '122': [{'t': 'mix', 'n': 10}, {'t': 'mix', 'n': 6}],
    '143': [{'t': 'mix', 'n': 10}, {'t': 'mix', 'n': 6}], '144': [{'t': 'mix', 'n': 10}, {'t': 'mix', 'n': 6}],
    '123': [P(6), P(10)], '124': [P(6), P(10)], '141': [P(6), P(10)], '142': [P(6), P(10)],
    '151': [{'t': 'mix', 'n': 14}, {'t': 'mix', 'n': 14}],
}
REG = {
    '021': {'cecchino_mp': 'de'}, '022': {'cecchino_mp': 'su'},
    '031': {'fari': 'su'}, '032': {'fari': 'de'},
    '041': {'genieri_mp': 'su'}, '042': {'genieri_mp': 'de'},
    '052': {'genio_402': 'de'}, '054': {'genio_402': 'de'}, '051': {'genio_402': 'su'}, '053': {'genio_402': 'su'},
    '071': {'perdite_mp': 'su'}, '072': {'perdite_mp': 'su'},
    '081': {'retroguardia': 'de', 'rotta_parziale': ['de_fuc']}, '082': {'rotta_parziale': ['su_fuc']},
    '091': {'aggiramento': 'de'}, '092': {'aggiramento': 'su'},
    '101': {'azione_mis': 'su', 'rotta_parziale': ['su_fua']}, '102': {'azione_mis': 'de', 'rotta_parziale': ['de_fua']},
    '112': {'perdite_mp': 'su', 'gallerie': 1, 'p701': 1}, '113': {'perdite_mp': 'su', 'gallerie': 1, 'p701': 1},
    '131': {'perdite_mp': 'su', 'gallerie': 1, 'p701': 1}, '132': {'perdite_mp': 'su', 'gallerie': 1, 'p701': 1},
    '121': {'carri_mp': 1}, '122': {'carri_mp': 1}, '143': {'carri_mp': 1}, '144': {'carri_mp': 1},
    '123': {'tunnel': 1, 'diserzione': 1}, '124': {'tunnel': 1, 'diserzione': 1, 'gallerie_trovate': 1},
    '141': {'tunnel': 1, 'diserzione': 1}, '142': {'tunnel': 1, 'diserzione': 1, 'gallerie_trovate': 1},
    '151': {'finale': 1, 'rotta_via': 1, 'rotta_mp': 1, 'no_rotta_totale': 1},
}
for n, sc in scenari.items():
    sc['ob'] = OB[n]
    sc['regole'] = REG.get(n, {})
# #152 è la stessa scheda di #151 (cambia solo chi ha l'Area di raccolta)
s152 = json.loads(json.dumps(scenari['151'])); s152['n'] = '152'; scenari['152'] = s152
mappe['152'] = mappe['151']

# ------------------------------------------------------------------ stati e briefing
stati = {}
for l in open(T + 'stati.txt'):
    if l.startswith('#'):
        continue
    for p in l.strip().split('|'):
        if p:
            a, b = p.split(); stati[a] = int(b)
stato_scenario = {}
for n, sc in scenari.items():
    for a in sc['next']:
        if a != '*':
            stato_scenario[a] = n
brief = {'de': {}, 'su': {}}
esiti = {}
for l in open(T + 'briefing.txt'):
    l = l.strip()
    if not l or l.startswith('#'):
        continue
    if l.startswith('END-'):
        k, v = l.split(':', 1); esiti[k] = v.strip(); continue
    m = re.match(r'([GS]) (\d+): (.*)', l)
    f = FAZ[m.group(1)]
    out = brief[f].setdefault(m.group(2), [])
    for part in m.group(3).split(';'):
        part = part.strip()
        if part.startswith('next'):
            out.append({'k': 'next', 'v': dict(x.split('=') for x in part[4:].split())})
        elif part.startswith('replace'):
            mm = re.match(r'replace (.*?) with ([GS]-L-\d{3})', part)
            out.append({'k': 'replace', 'chi': mm.group(1), 'con': mm.group(2)})
        elif part.startswith('removecard'):
            out.append({'k': 'removecard', 'chi': part[11:].strip()})
        elif part in ('lowmorale+', 'lowmorale-', 'integrate', 'defection'):
            out.append({'k': part})
        elif part.startswith('play'):
            out.append({'k': 'play', 'v': part.split()[1]})
        else:
            raise Exception(l)
# scenario di ogni stato del capitolo 15 (dal briefing: #151 o #152)
for s, b in stati.items():
    if s.startswith('15'):
        for x in brief['de'].get(str(b), []):
            if x['k'] == 'play':
                stato_scenario[s] = x['v']

# ------------------------------------------------------------------ edifici disegnati (vista 3D)
edifici = {}
for l in open(T + 'edifici.txt'):
    l = l.split('#')[0].strip()
    if ':' not in l:
        continue
    n, resto = l.split(':', 1)
    lista = []
    for e in resto.split(';'):
        q = e.split()
        if len(q) < 5:
            continue
        lista.append([int(q[0]), int(q[1]), int(q[2]), int(q[3]), q[4], int(q[5]) if len(q) > 5 else 0])
    edifici[n.strip()] = lista

out = {'edifici': edifici, 'tessere': tess, 'tipi': tipi, 'pedine': pedine, 'mappe': mappe, 'scenari': scenari, 'stati': stati,
    'stato_scenario': stato_scenario, 'briefing': brief, 'esiti': esiti, 'aree': NOMI_AREE}
json.dump(out, open(R + '/dati/stalingrad.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print('tessere', len(tess), 'tipi', len(tipi), 'pedine', len(pedine), 'mappe', len(mappe), 'scenari', len(scenari),
    'stati', len(stati), 'stati con scenario', len(stato_scenario))
miss = [s for s in stati if not s.startswith(('R-', 'END')) and s not in stato_scenario]
print('stati senza scenario:', miss)
