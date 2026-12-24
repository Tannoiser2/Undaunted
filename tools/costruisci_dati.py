#!/usr/bin/env python3
"""Costruisce dati/dati.json (tipi di carta, pedine, tessere, veicoli, scenari) dai dati estratti dai moduli TTS.

Uso: python3 tools/costruisci_dati.py <grezzi Normandy .json> <scenari North Africa .json>
I due file si ottengono dagli script di preparazione contenuti nei moduli (tessere, pedine, mazzi, riserve).
"""
import json, sys, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
G = json.load(open(sys.argv[1])); A = json.load(open(sys.argv[2]))

def a(n, x=0, **k): return dict(a=n, x=x, **k)
T = {}   # tipo di carta -> dati
def tipo(k, faz, nome, ini, az, sq='', cmd=False, ped='', carte=(), nomi=(), spec=''):
    T[k] = dict(k=k, f=faz, nome=nome, ini=ini, az=az, sq=sq, cmd=cmd, ped=ped, carte=list(carte), nomi=list(nomi), spec=spec)

NOMI = {
 'us': ['Jack Sullivan','Joe Kutner','CC Arrington','James Allen','Robert Denton','Harold Henderson','Richard Johnson','Paul Miller','Joseph Bell',
  'John Harris','Grant Williams','Jerome Jackson','Paul Moore','William Price','Thomas Brown','Matt Dunstan','Brett Gilbert','Darren Green',
  'Rasmus Hervig','Chris Marling','Hale Mack','William Richardson','Edward Wilson','Robert Brown','Howard Davis','Otis Washington','Roy Dorsey',
  'Paul Hennekes','Michael Meister','Jon Seafide','Roger Tankersley','Isaac Whitt','Raymond Hall','George White','Walter Young','Thomas Anderson',
  'Frank Lee','Henry Taylor','Benjamin e Miller','Benjamin e Miller','Benjamin e Miller','Matt Blackmon','Jack Morris','Calvin Walker'],
 'ge': ['Rudolf Wagner','Hans Schulz','Hans Mayer','Herbert Krämer','Konrad Sauer','Ernst Seidel','Walter Winter','Fritz Wolf','Alfred Hoffmann',
  'Karl Hoffmann','Edgar Schulte','Alexander Busch','Heinrich Schneider','Gerhard Schuster','Günter Haas','Heinz Berger','Manfred Fischer','Harald Schneider',
  'Hermann Ziegler','Otto Zimmermann','Wolfgang Mayer','Dieter Pohl','Kurt Weber','Bruno Beck','Friedrich Koch','Wilhelm Müller','Waldemar Schwarz',
  'Ernst Bauer','Werner Neumann','Theodor Pfeiffer','Lothar Schmidt','Reinhold Schröder','Gert Klein','Gerhard Müller','Paul Richter','Klaus Braun',
  'Manfred Fischer','Helmut Müller','Schulte e Schäfer','Schulte e Schäfer','Schulte e Schäfer','Gustav Becker','Erwin Krüger','Georg Schmitt']}
for f in ('us', 'ge'):
    N = NOMI[f] + [''] * 10
    def t(k, nome, ini, az, i, n, sq='', cmd=False, ped=''):
        tipo(f'{f}_{k}', f, nome, ini, az, sq, cmd, ped and f'{f}_{ped}', [f'{f}_{x:02d}' for x in range(i, i+n)], N[i:i+n])
    t('ps', 'Sergente di Plotone', 9, [a('rinforza', 3), a('comanda', 2)], 0, 1, cmd=True)
    t('pg', 'Guida di Plotone', 8, [a('rinforza', 1), a('dirigi', 1)], 1, 1, cmd=True)
    for s, c, r, e, m in (('A', 2, 3, 8, 11), ('B', 14, 15, 20, 23), ('C', 26, 27, 32, 35)):
        l = s.lower()
        t('cs'+l, 'Caposquadra', 7, [a('rinforza', 2, sq=s), a('ispira', 1, sq=s)], c, 1, s, True)
        t('fu'+l, 'Fuciliere', 5, [a('muovi', 1), a('attacca', 1), a('controlla')], r, 5, s, ped='fu'+l)
        t('es'+l, 'Esploratore', 6, [a('esplora', 2), a('attacca', 1), a('ricognizione'), a('nascondi')], e, 3, s, ped='es'+l)
        t('mg'+l, 'Mitragliere', 3, [a('muovi', 1), a('attacca', 2), a('sopprimi', 4)], m, 3, s, ped='mg'+l)
    t('mo', 'Mortaio', 2, [a('muovi', 1), a('bombarda', 1), a('punta')], 38, 3, ped='mo')
    t('ce', 'Cecchino', 4, [a('infiltra', 1), a('attacca', 3)], 41, 3, ped='ce')
    t('ne', 'Nebbia di Guerra', 1, [], 44, 10); T[f+'_ne']['carte'] = [f+'_44'] * 10

def ta(k, f, nome, ini, az, n, i, chi, sq='', cmd=False, ped=False, spec=''):
    tipo(f'{f}_{k}', f, nome, ini, az, sq, cmd, f'{f}_{k}' if ped else '', [f'{f}_{i:02d}'] * n, [chi] * n, spec)
L = [
 ('te','Tenente',9,[a('rinforza',3),a('comanda',2)],1,'Tenente Darcy',True,False),
 ('ma','Maresciallo',8,[a('rinforza',2),a('ispira',1)],1,'Mr Perkins',True,False),
 ('sm','Sergente Maggiore',8,[a('esplora',1),a('attacca',1),a('controlla'),a('ricognizione')],4,'Kohli',False,True),
 ('se','Sergente',7,[a('muovi',1),a('attacca',1),a('controlla'),a('demolisci',2)],4,'Sergente Dunbar',False,True),
 ('at','Fuciliere Anticarro',4,[a('muovi',1),a('attacca',1),a('anticarro',2)],4,'"Rob" Taylor',False,True),
 ('ge','Geniere',2,[a('muovi',1),a('attacca',1),a('ripara'),a('demolisci',3)],4,'"Hanker Joe" Roberson',False,True),
 ('mg','Mitragliere',3,[a('muovi',1),a('attacca',2),a('sopprimi',4),a('ripara')],4,'Don "Brucey"',False,True),
 ('sa','Sabotatore',5,[a('infiltra',1),a('attacca',1),a('demolisci',2)],4,'Will Shepard',False,True),
 ('es','Esploratore',6,[a('esplora',2),a('attacca',1),a('nascondi'),a('ricognizione')],4,'"Bully" Bill Johnston',False,True),
 ('ce','Cecchino',2,[a('infiltra',1),a('attacca',3),a('nascondi')],4,'Peter Dempsey',False,True),
 ('ne','Nebbia di Guerra',1,[],8,'',False,False),
 ('mm','Maresciallo Capo',7,[a('rinforza',2),a('ispira',1),a('comanda',1)],1,'Andrew Mellor',True,False),
 ('gr','Granatiere',4,[a('muovi',1),a('attacca',1),a('controlla'),a('granata',1,r=2)],4,'Dinesh Sadow',False,True),
 ('mi',"Mitragliere d'Assalto",5,[a('esplora',1),a('attacca',1),a('attacca',2,r=0),a('ricognizione')],4,'Amrik Singh',False,True),
 ('gu','Guastatore',3,[a('muovi',1),a('attacca',1),a('mina',1),a('demolisci',2)],4,'Huntington Keith',False,True)]
KB = [None]
for i, (k, n, ini, az, q, chi, cmd, ped) in enumerate(L):
    ta(k, 'lr', n, ini, az, q, i, chi, '', cmd, ped); KB.append('lr_'+k)
L = [
 ('sp','Sergente di Plotone',9,[a('rinforza',3),a('comanda',2)],1,'Orazio Guerra','',True,False,''),
 ('ar','Aereo da Ricognizione',8,[a('ricognizione'),a('mitraglia',1),a('sorveglia',2)],1,'Caproni Ca.309 "Ghibli"','',True,False,''),
 ('ca','Caposquadra',7,[a('rinforza',2,sq='A'),a('ispira',1,sq='A')],1,'Guglielmo Zucca','A',True,False,''),
 ('fu','Fuciliere',5,[a('muovi',1),a('attacca',1),a('controlla')],4,'Benito Romano','A',False,True,''),
 ('es','Esploratore',6,[a('esplora',2),a('attacca',1),a('ricognizione'),a('nascondi')],4,'Cosimo Zucca','A',False,True,''),
 ('mg','Mitragliere',3,[a('muovi',1),a('attacca',2),a('sopprimi',4)],4,'Ignazio Pellegrini','A',False,True,''),
 ('at','Fuciliere Anticarro',2,[a('muovi',1),a('attacca',1),a('anticarro',2),a('ripara')],4,'Adriano Leone','A',False,True,''),
 ('cc','Capocarro',7,[a('rinforza',2,sq='T'),a('ispira',1,sq='T')],1,'Bruno Caruso','T',True,False,''),
 ('cr','Carrista',3,[a('muovi',1),a('attacca',1),a('ripara')],4,'Raffaele De Luca','T',False,True,'motore'),
 ('pi','Pilota Carrista',2,[a('muovi',1),a('attacca',1)],4,'Francesco De Luca','T',False,True,'guida'),
 ('cn','Cannoniere',4,[a('muovi',1),a('attacca',1)],4,'Carlo Russo','T',False,True,'mira'),
 ('ne','Nebbia di Guerra',1,[],8,'','',False,False,''),
 ('co','Capo Commando',7,[a('rinforza',2,sq='S'),a('aereo',1)],1,'Giuseppe Romano','S',True,False,''),
 ('aa',"Aereo d'Assalto",6,[a('mitraglia',1),a('sorveglia',1),a('bomba',1)],1,'Caproni Ca.309 Ghibli','',True,False,''),
 ('mi',"Mitragliere d'Assalto",5,[a('muovi',1),a('attacca',1),a('controlla'),a('attacca',2,r=0)],4,'Giorgio Pavolini','S',False,True,''),
 ('ce','Cecchino',2,[a('infiltra',1),a('attacca',3),a('ricognizione')],4,'Bennito Dumini','S',False,True,''),
 ('me','Meccanico',4,[a('muovi',1),a('attacca',1),a('attacca',2,r=0),a('ripara')],4,'Enrico Niccacci','S',False,True,'')]
KI = [None]
for i, (k, n, ini, az, q, chi, sq, cmd, ped, sp) in enumerate(L):
    ta(k, 'it', n, ini, az, q, i, chi, sq, cmd, ped, sp); KI.append('it_'+k)

# pedine: difesa, etichetta breve
P = {}
DN = dict(fu=4, es=5, mg=4, mo=4, ce=6)
for f in ('us', 'ge'):
    for s in 'abc':
        for u, n in (('fu', 'Fucilieri'), ('es', 'Esploratori'), ('mg', 'Mitraglieri')):
            P[f'{f}_{u}{s}'] = dict(f=f, nome=f'{n} {s.upper()}', dif=DN[u], sq=s.upper())
    P[f'{f}_mo'] = dict(f=f, nome='Mortaio', dif=4, sq=''); P[f'{f}_ce'] = dict(f=f, nome='Cecchini', dif=6, sq='')
for k, d in dict(sm=5, se=5, at=4, ge=5, mg=4, sa=6, es=6, ce=6, gr=4, mi=5, gu=4).items(): P['lr_'+k] = dict(f='lr', nome=T['lr_'+k]['nome'], dif=d, sq='')
for k, d in dict(fu=4, es=5, mg=4, at=4, cr=4, pi=4, cn=4, mi=4, ce=6, me=4).items(): P['it_'+k] = dict(f='it', nome=T['it_'+k]['nome'], dif=d, sq=T['it_'+k]['sq'])
V = {
 'v_pilota':     dict(f='lr', nome='Autocarro Pilota', dif=7, cor=4, posti=[[a('guida', 3)], [a('naviga', 3)], []]),
 'v_pattuglia':  dict(f='lr', nome='Autocarro da Pattuglia', dif=7, cor=4, posti=[[a('guida', 2)], [a('naviga', 2)], [a('sopprimi', 3)]]),
 'v_cannone':    dict(f='lr', nome='Autocannone', dif=7, cor=4, posti=[[a('guida', 2)], [a('naviga', 2)], [a('anticarro', 2)]]),
 'v_leggero':    dict(f='it', nome='Autocarro Leggero', dif=7, cor=4, posti=[[a('guida', 1)], [a('naviga', 2)], [a('sopprimi', 3)]]),
 'v_camionetta': dict(f='it', nome='Camionetta', dif=7, cor=4, posti=[[a('guida', 2)], [a('naviga', 2)], [a('sopprimi', 3)]]),
 'v_carro':      dict(f='it', nome='Carro Medio', dif=0, cor=5, posti=[[a('guida', 1), a('controlla')], [a('anticarro', 3)], [a('attacca', 2), a('sopprimi', 4)]], spec=['guida', 'mira', 'motore'])}
KV = [None, 'v_pilota', 'v_pattuglia', 'v_cannone', 'v_leggero', 'v_camionetta', 'v_carro']
S = {'hangar': (6, 1), 'aereo': (6, 1), 'barili': (6, 1), 'camion': (6, 2), 'blocco1': (7, 0), 'blocco2': (7, 0)}
KS = [None, 'hangar', 'aereo', 'barili', 'camion', 'blocco1', 'blocco2']
CNT = [None] + KV[1:] + ['it_fu','it_es','it_mg','it_at','it_cr','it_pi','it_cn','it_mi','it_ce','it_me','lr_sm','lr_se','lr_at','lr_ge','lr_mg','lr_sa','lr_es','lr_ce','lr_gr','lr_mi','lr_gu']

# copertura delle tessere: 9 = collina (3/1); * = terreno accidentato (niente veicoli)
CN = {'A': [0,9,3,3,1,1,2,2,9,1,1,1,0,0,0,9,0,0], 'B': [1,2,0,0,1,1,1,1,0,0,0,0,1,1,2,2,3,3]}
CA = {'A': '0 0 0 0 0 0 1 1 1 1 1 2 1* 9* 9* 0 0 0 0 0 1 1'.split(), 'B': '9* 1* 2 0 2* 1 2 1* 2* 9* 9* 1* 9* 0 0 0 1 1 1 2* 1 1'.split()}
TES = {}
for l in 'AB':
    for i, c in enumerate(CN[l]): TES[f'n{i+1}{l}'] = [c, 0]
    for i, c in enumerate(CA[l]): TES[f'a{i+1}{l}'] = [int(c.strip('*')), 1 if '*' in c else 0]

SC = []
def punti(n): return dict(t='punti', n=n)
PIN = dict(t='blocca')
NT = [
 ('La Raye', '15 giugno 1944', 'Prima azione della 30a Divisione: si avanza fra siepi e casolari a sud-est di Carentan per prendere il borgo di La Raye.',
  'Per controllare un obiettivo devi avere il tuo segnalino sul lato «controllato» nella sua tessera. Solo i Fucilieri possono farlo, e mai se c\'è una pedina nemica.'),
 ('Montmartin-en-Graignes', '15 giugno 1944', 'Oltre la ferrovia gli americani trovano i nidi di mitragliatrice tedeschi e si fanno largo casa per casa fino al paese col campanile.',
  'Arrivano i Mitraglieri: più dadi in attacco e l\'azione Sopprimi, che non uccide ma blocca l\'unità colpita.'),
 ('Incursione oltre il canale', '16 giugno 1944', 'Di notte i tedeschi tentano un contrattacco attraverso il canale Vire-et-Taute.',
  'A volte conviene mettersi al riparo: una carta che non serve più torna in riserva e il mazzo gira più in fretta.'),
 ('Dietro le linee nemiche', '17 giugno - 6 luglio 1944', 'Settimane di pattuglie notturne: piccoli gruppi entrano in territorio nemico per colpire punti chiave.',
  'Il Cecchino americano parte già dietro le linee: tira tre dadi e si infiltra anche dove nessuno ha esplorato.'),
 ('Attraverso la Vire', '7 luglio 1944', 'All\'alba, con passerelle e scale improvvisate, gli americani attaccano la riva opposta del fiume.',
  'Il Mortaio tedesco colpisce tutte le pedine di una tessera, ma prima deve puntarla (almeno a tre tessere di distanza).'),
 ('Ritirata disperata', '24 luglio 1944', 'Le bombe alleate cadono sulle proprie truppe: un plotone avanzato deve ripiegare mentre i tedeschi ne approfittano.',
  'La Guida di Plotone sposta qualunque pedina amica e rinforza una carta di qualsiasi tipo.'),
 ('La Huberderie', '25 luglio 1944', 'Comincia l\'operazione Cobra: oltre il ruscello c\'è la linea di resistenza tedesca, attorno al casale di La Huberderie.',
  'Plotone al completo: in riserva ci sono tutte le carte. Scegli con cura quali unità portare in campo.'),
 ('Le strade di Tessy-sur-Vire', '1 agosto 1944', 'Si combatte casa per casa per liberare la cittadina, sotto il fuoco dei mortai dalle alture.',
  'Le colline (3/1) danno copertura 3, ma solo 1 se chi attacca è anche lui in collina o usa il Mortaio.'),
 ('Rinforzi', '7 agosto 1944', 'I tedeschi contrattaccano a Mortain. I rinforzi americani attraversano la città per salire sulla quota 314.',
  'Terreno scoperto: usa gli Esploratori per riempire di Nebbia di Guerra il mazzo avversario e guadagnare tempo.'),
 ('Informazioni vitali', '7 agosto 1944', 'Una pattuglia americana si scontra con l\'avanguardia tedesca a Romagny e deve trasmettere per radio ciò che scopre.',
  'Radio: se gli USA controllano la tessera con l\'antenna, un Fuciliere che vi si trova può usare Controlla per aumentarne il valore di 1, senza limite.'),
 ('Quota 314', '10 agosto 1944', 'L\'ultimo grande assalto tedesco alla collina, difesa per giorni da reparti isolati.',
  'Tre squadre in campo fin dall\'inizio: decidi presto su quale puntare, o il mazzo diventa dispersivo.'),
 ('Mortain', '7 - 12 agosto 1944', 'La battaglia finale per la città: strada per strada fino alla ritirata tedesca.', 'Occupa presto gli incroci centrali: i punti si contano su tutta la mappa.')]
OBN = [(5,5),(1,0),(6,6),(5,5),(2,0),(1,0),(10,10),(7,7),(1,0),(5,5),(0,1),(10,10)]
INI = ['us','us','ge','us','us','ge','us','us','ge','ge','ge','ge']
ENTR = [  # punti d'ingresso (dal libro scenari): fazione, tessera, unità ammesse
 [('us','17B','*'),('ge','5B','*')], [('us','15B','A'),('us','4A','B'),('ge','18B','*')], [('us','1A','*'),('ge','11B','*')],
 [('us','13B','A'),('us','10A','B'),('us','6A','ce'),('ge','14A','A'),('ge','15A','B')],
 [('us','1A','B ce'),('us','5A','A'),('ge','2B','*')], [('us','15B','*'),('ge','17B','ce mo'),('ge','3A','A B')],
 [('us','13B','A'),('us','16B','C ce mo'),('us','18B','B'),('ge','7A','ce'),('ge','6B','A B C'),('ge','14B','mo')],
 [('us','16A','B C ce mo'),('us','2A','A'),('ge','12A','C ce'),('ge','7B','B'),('ge','10A','A'),('ge','9A','mo')],
 [('us','8B','*'),('ge','14B','A'),('ge','7B','ce mo'),('ge','18B','B')],
 [('us','4B','*'),('ge','14B','A'),('ge','13B','B ce mo')],
 [('us','2A','A'),('us','9A','B ce mo'),('us','16A','C'),('ge','1B','A'),('ge','8A','B ce mo'),('ge','14B','C')],
 [('us','16A','*'),('ge','2A','*')]]
UN = dict(rifle='fu', scout='es', gunner='mg', sniper='ce', mortar='mo')
MZ = {'FOW':'ne','PG':'pg','PS':'ps','S':'ce','M':'mo'}
for s in 'ABC': MZ.update({s+'SL':'cs'+s.lower(), s+'RM':'fu'+s.lower(), s+'MG':'mg'+s.lower(), s+'S':'es'+s.lower()})
def ped_n(v):
    if v == '?d6080d': return 'ge_mo'
    f = 'us' if v[0] == 'w' else 'ge'
    for k, u in UN.items():
        if v[1:].startswith(k): return f'{f}_{u}{v[1+len(k):]}'
    raise KeyError(v)
for q, g in enumerate(G):
    tl = []; idx = {}
    for t in g['T']:
        k = f"{t['t']}{t['l']}"; idx[k] = len(tl)
        tl.append(dict(id='n'+k, c=round((t['x']-g['mx'])*2)/2, r=round((t['y']-g['my'])*2)/2, rot=0))
    if q == 3: tl[idx['17A']]['rot'] = 2; tl[idx['15A']]['rot'] = 2
    if q == 7: tl[idx['17A']]['rot'] = 2
    for v, k, _ in g['ob']: tl[idx[k]]['ob'] = int(v[4])
    for v, k, su, _ in g['ct']:
        tl[idx[k]].setdefault('ct', [0, 0])[0 if v[0] == 'w' else 1] = 2 if su else 1
    if q == 9: tl[idx['6B']]['radio'] = 1
    pd = [[ped_n(v), idx[k]] for v, k, _ in g['un']]
    mz = [{}, {}]; ri = [{}, {}]
    for v, (tot, inD, pos) in g['dk'].items():
        fz = 0 if v[0] == 'W' else 1; k = ('us_', 'ge_')[fz] + MZ[v[2:]]
        if pos and abs(abs(pos[0]) - 26.487) < .1 and pos[2] < -20: inD = tot
        if inD: mz[fz][k] = inD
        if tot - inD: ri[fz][k] = tot - inD
    ing = [[f, idx[k], u.split()] for f, k, u in ENTR[q]]
    o = OBN[q]; ti = NT[q]
    SC.append(dict(id=f'N{q+1:02d}', gioco='normandia', n=str(q+1), titolo=ti[0], data=ti[1], testo=ti[2], nota=ti[3], faz=['us','ge'], ini=INI[q],
        ob=[punti(o[0]) if o[0] else PIN, punti(o[1]) if o[1] else PIN], tessere=tl, pedine=pd, ingressi=ing, mazzo=mz, riserva=ri, veicoli=[], mine=-1, regole={}))

def neu(*u, almeno=0): return dict(t='neutralizza', tutti=list(u), **({'uno': []} if 0 else {}))
def fuga_v(n=1): return dict(t='fuga', veicoli=n)
NA = {
 '001': ('Pista d\'atterraggio 7', 'Settembre 1940', 'La pattuglia del deserto scopre un campo d\'aviazione italiano sulla strada fra Gialo e Cufra: carburante e apparecchi sono un bersaglio perfetto.',
   'Gli LRDG non prendono punti controllando le strutture: devono farle saltare con Demolisci. Qui può farlo solo il Geniere: proteggilo!', punti(3), punti(3), {}),
 '002': ('Il martello', '11 gennaio 1941', 'Attacco a sorpresa all\'aeroporto di Murzuch, mille miglia a sud-ovest del Cairo.',
   'Il Carro Medio non ha difesa normale: si ferma solo con Anticarro o Demolisci, oppure si evita.', punti(2), punti(2), {}),
 '003': ('...e l\'incudine', '11 gennaio 1941', 'Mentre brucia l\'aeroporto, un\'altra squadra tiene inchiodata la guarnigione nel forte di Murzuch.',
   'I veicoli abbandonati si possono usare: basta entrarci quando non c\'è a bordo nessun nemico.', punti(1), dict(t='neutralizza', tutti=['lr_se','lr_sm']), {}),
 '004': ('Minaccia dal cielo', '15 gennaio 1941', 'Una tempesta di sabbia copre la ritirata degli LRDG, ma a Gatrun la guarnigione italiana ha il sostegno dell\'aviazione.',
   'Entra in scena il Ghibli: Sorveglia esplora tessere ovunque, Mitraglia colpisce senza penalità di distanza.', punti(2), punti(2), {}),
 '005': ('Fuga disperata', '31 gennaio 1941', 'Una pattuglia LRDG, avvistata dall\'aria, è braccata fra le rocce del Gebel Sherif.',
   'Per fuggire bisogna muoversi fuori da una tessera con il segnalino Fuga. Un veicolo porta in salvo tutto l\'equipaggio.', dict(t='fuga', n=5), dict(t='neutralizza', n=5), {}),
 '006': ('Accampamenti vulnerabili', '8 aprile 1941', 'Durante l\'offensiva dell\'Asse un campo LRDG presso Mechili finisce sotto attacco.',
   'Un veicolo con 3 danni è fuori uso: il Carrista può rimetterlo in funzione con Ripara.', dict(t='neutralizza', tutti=['it_pi','it_fu']), punti(2), {}),
 '007': ('Taxi del deserto', '11 giugno 1941', 'Gli LRDG scortano un agente arabo dietro le linee: ormai li chiamano «taxi libico».',
   'L\'Esploratore protegge l\'agente: se cade, la missione è fallita. I blocchi stradali fermano i veicoli LRDG finché non vengono demoliti.',
   dict(t='fuga', tutti=['lr_es']), dict(t='neutralizza', tutti=['lr_es']), {}),
 '008': ('Città e fortino', '24 novembre 1941', 'Ordine dell\'Ottava Armata: colpire ovunque. Uno dei bersagli è il fortino di El Ezzeiat.',
   'Quando un soldato ferito non ha più carte in mano, scarti o mazzo, è fuori combattimento per sempre: rinforzalo in tempo.',
   punti(2), dict(t='neutralizza', tutti=['lr_se'], uno=['lr_sm','lr_sa']), {}),
 '009': ('L\'imboscata', 'Novembre 1941', 'Sulla strada costiera i convogli italiani sono la preda preferita delle pattuglie.',
   'I veicoli non entrano nel terreno accidentato: puoi prevedere dove passeranno.', dict(t='neutralizza', tutti=['v_carro','v_camionetta']), fuga_v(), {}),
 '010': ('Operazione Caravan', '13 settembre 1942', 'Il colpo più famoso degli LRDG: attacco notturno all\'aeroporto e alla caserma di Barce.',
   'Salire, scendere o cambiare posto è gratis quando giochi la carta del soldato; scambiarsi di posto con un compagno costa l\'intera azione.',
   punti(2), dict(t='neutralizza', tutti=['lr_se','lr_sa','lr_ge']), {}),
 '011': ('La grande fuga', '14 settembre 1942', 'Dopo il raid di Barce resta la parte più difficile: tornare a casa.',
   'Il blocco stradale impedisce ai veicoli di lasciare la tessera finché non viene demolito.', fuga_v(), dict(t='neutralizza', n=99), {}),
 '012': ('Il premio', 'Novembre 1941', 'Nei pressi di un deposito automezzi c\'è un bersaglio che vale il rischio: un carro armato da mettere fuori gioco.',
   'Il Carro Medio parte già con 2 danni.', dict(t='neutralizza', tutti=['v_carro']), dict(t='neutralizza', uno=['v_pilota','v_pattuglia']), {}),
 '201': ('La difesa di Mechili', 'Aprile 1941', 'Mechili è circondata: gli LRDG, senza più ordini, aiutano a difenderla.',
   'Il Guastatore posa mine fra una tessera e l\'altra: usale per costringere il nemico a strade più lunghe.', dict(t='neutralizza', tutti=['it_mi','it_fu']), punti(3), {}),
 '202': ('Agite con il massimo vigore', '1 dicembre 1941', 'Due squadre assaltano di sera un grande accampamento a un incrocio presso Derna.',
   'Attento alle mine italiane: impronte = antiuomo, cingoli = anticarro.', punti(1), dict(t='neutralizza', tutti=['lr_gu','lr_ge']), {}),
 '203': ('Uniti nella distruzione', 'Dicembre 1941', 'LRDG e SAS colpiscono insieme gli aeroporti di Sirte: distruggere e sparire.',
   'Il Capo Commando chiama gli aerei direttamente dalla riserva alla mano.', dict(t='tutte', l=[punti(3), fuga_v()]),
   dict(t='ruote', soldati=['lr_ge','lr_mg']), {}),
 '204': ('Operazione Nicety', '15 settembre 1942', 'Conquistare l\'oasi di Gialo per coprire la ritirata dagli altri raid. I rinforzi non arriveranno.',
   'Puoi prendere il controllo di una tessera con un nemico sopra, purché non la controlli già lui.', punti(6), punti(6), {}),
 'P01': ('Pista d\'atterraggio 7 +', 'Settembre 1940', 'Versione ampliata della prima missione, con i reparti dell\'espansione.', '', punti(4), punti(4), dict(cecchino1=1, stallo=1)),
 'P02': ('Il martello +', '11 gennaio 1941', 'L\'attacco all\'aeroporto di Murzuch con mine e nuove unità.', 'Il Meccanico italiano fa parte della squadra T.', punti(3), punti(3), dict(squadra={'it_me':'T'})),
 'P03': ('...e l\'incudine +', '11 gennaio 1941', 'Il forte di Murzuch, stavolta minato.', 'Gli italiani non possono usare Controlla. Il Guastatore LRDG può anche riparare.', punti(1), dict(t='neutralizza', tutti=['lr_se','lr_sm']), dict(it_no_controllo=1, gu_ripara=1, cecchino1=1)),
 'P04': ('Minaccia dal cielo +', '15 gennaio 1941', 'La battaglia di Gatrun con più mezzi in campo.', '', punti(3), punti(3), dict(cecchino1=1)),
 'P05': ('Fuga disperata +', '31 gennaio 1941', 'La fuga dal Gebel Sherif attraverso le dune.', 'Dune 5A e 6A: chi ci entra si ferma subito. Ogni pedina LRDG in salvo aggiunge una Nebbia di Guerra agli scarti LRDG.', dict(t='fuga', n=5), dict(t='neutralizza', n=5), dict(dune=['a5A','a6A'], fuga_nebbia=1, cecchino1=1)),
 'P06': ('Accampamenti vulnerabili +', '8 aprile 1941', 'Il campo di Mechili sotto l\'attacco dei commando.', 'L\'Esploratore italiano fa parte della squadra S.', dict(t='neutralizza', tutti=['it_pi','it_mi']), punti(2), dict(squadra={'it_es':'S'})),
 'P07': ('Taxi del deserto +', '11 giugno 1941', 'L\'agente va portato fuori a bordo di un veicolo.', 'L\'Esploratore deve fuggire a bordo di un veicolo LRDG.', dict(t='fuga', tutti=['lr_es'], bordo=1), dict(t='neutralizza', tutti=['lr_es']), dict(cecchino1=1)),
 'P08': ('Città e fortino +', '24 novembre 1941', 'L\'assalto a El Ezzeiat, con i mezzi italiani come bersagli.', 'Ogni veicolo italiano distrutto vale 1 punto per gli LRDG.', punti(3), dict(t='neutralizza', tutti=['lr_gr','lr_se','lr_sa']), dict(cecchino1=1)),
 'P09': ('L\'imboscata +', 'Novembre 1941', 'Un guastatore nascosto aspetta il convoglio.', 'Il Guastatore LRDG inizia nascosto: il nemico non lo vede e non può colpirlo finché non si trova nella stessa tessera di una sua pedina. Il Meccanico fa parte della squadra T.', dict(t='fuori_uso', tutti=['v_carro','v_leggero']), fuga_v(), dict(squadra={'it_me':'T'}, nascosto='lr_gu')),
 'P10': ('Operazione Caravan +', '13 settembre 1942', 'Barce si è preparata: campi minati attorno all\'aeroporto.', 'Prima di iniziare gli italiani posano 3 mine antiuomo e 3 anticarro attorno alle tessere 11, 3, 18, 13 e 9. I veicoli italiani distrutti valgono punti.', punti(4), dict(t='neutralizza', tutti=['lr_gu','lr_ge','lr_sa']), dict(cecchino1=1, squadra={}, posa_mine=[11,3,18,13,9])),
 'P11': ('La grande fuga +', '14 settembre 1942', 'La ritirata da Barce con mezzi danneggiati e nemici alle calcagna.', 'Il Mitragliere d\'Assalto italiano fa parte della squadra A, il Meccanico della T.', fuga_v(), dict(t='senza_ruote'), dict(cecchino1=1, squadra={'it_mi':'A','it_me':'T'}))}
for q, (k, d) in enumerate(A.items()):
    ti = NA[k]; tl = []; pd = []; num = {}; mine = []
    tt = [t for t in d[8] if t]
    mr = min(t[0] for t in tt); mc = min(t[1] for t in tt)
    for i, t in enumerate(d[8]):
        if not t: continue
        num[i+1] = len(tl); t = t + [None] * 10
        e = dict(id=f"a{i+1}{'B' if t[3] else 'A'}", c=t[1]-mc, r=t[0]-mr, rot=int(t[2]) % 4)
        if t[4] or t[5]: e['ct'] = [t[4] or 0, t[5] or 0]
        if t[6] == 3: e['fuga'] = 1
        elif t[6]: e['ob'] = t[6]
        if t[7]: e['str'] = KS[t[7][0]]; e['strr'] = t[7][1] // 90
        for c in t[8] or []:
            if c: pd.append([CNT[c], len(tl)])
        for m in t[9] or []: mine.append([len(tl), m[0], 'u' if m[1] == 1 else 'c'])
        tl.append(e)
    # le mine stanno sul bordo fra due tessere
    M = []
    for ti_, dove, tp in mine:
        x, y = tl[ti_]['c'], tl[ti_]['r']
        px, py = {1: (x-.3, y-1), 2: (x+.3, y-1), 3: (x-1, y-.3), 4: (x-1, y+.3)}[dove]
        b = [i for i, z in enumerate(tl) if i != ti_ and abs(z['c']-px) < .51 and abs(z['r']-py) < .51]
        b = min(b, key=lambda i: abs(tl[i]['c']-px)+abs(tl[i]['r']-py))
        M.append([ti_, b, tp])
    ve = []
    for fz, li in ((0, d[11]), (1, d[12])):
        for v in li:
            v = v + [None] * 4; kv = KV[v[0]]
            tv = [p for p in pd if p[0] == kv]; assert tv, (k, kv)
            pd = [p for p in pd if p[0] != kv]
            occ = [CNT[x] if x else '' for x in ((v[2] or []) + [None]*3)[:3]]
            ve.append(dict(id=kv, g=fz, t=tv[0][1], danni=v[1] or 0, posti=occ, ob=v[3] or 0))
    assert not [p for p in pd if p[0].startswith('v_')], (k, pd)
    mz = [{}, {}]; ri = [{}, {}]
    for fz, (li, KK) in enumerate(((d[9], KB), (d[10], KI))):
        visti = set()
        for c in li:
            if c[1] is None or c[0] in visti: continue
            visti.add(c[0]); t = KK[c[0]]; tot = len(T[t]['carte'])
            if c[1]: mz[fz][t] = c[1]
            if tot - c[1]: ri[fz][t] = tot - c[1]
    re = dict(ti[6]); 
    if 'posa_mine' in re: re['posa_mine'] = [num[n] for n in re['posa_mine']]
    SC.append(dict(id='A'+k, gioco='africa', n=k.lstrip('0') if k[0] == '0' else k, titolo=ti[0], data=ti[1], testo=ti[2], nota=ti[3], faz=['lr','it'], ini='it' if d[7] else 'lr',
        ob=[ti[4], ti[5]], tessere=tl, pedine=pd, ingressi=[], mazzo=mz, riserva=ri, veicoli=ve, mine=d[4]-1, mine_in=M, regole=re))
# controlli: ogni pedina ha carte, posizioni distinte, tessere distinte
for s in SC:
    pos = {(t['c'], t['r']) for t in s['tessere']}; assert len(pos) == len(s['tessere']), s['id']
    for p, t in s['pedine'] + [[o, 0] for v in s['veicoli'] for o in v['posti'] if o]:
        f = 0 if p[:2] == s['faz'][0] else 1; assert p in P, p
        if p not in s['mazzo'][f] and p not in s['riserva'][f]: print('ATTENZIONE', s['id'], p, 'senza carte')
    for f in (0, 1):
        for t in list(s['mazzo'][f]) + list(s['riserva'][f]):
            if T[t]['ped'] and s['gioco'] == 'africa' and T[t]['ped'] not in [p[0] for p in s['pedine']] + [o for v in s['veicoli'] for o in v['posti']]: print('ATTENZIONE', s['id'], t, 'senza pedina')
json.dump(dict(tipi=T, pedine=P, veicoli=V, strutture=S, tessere=TES, scenari=SC), open(R+'/dati/dati.json', 'w'), ensure_ascii=False, separators=(',', ':'))
print(len(SC), 'scenari', len(T), 'tipi'); print([ (s['id'], len(s['mine_in'])) for s in SC if s.get('mine_in')], os.path.getsize(R+'/dati/dati.json'))
