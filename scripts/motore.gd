class_name Motore
extends RefCounted
## Motore delle regole di Undaunted (Normandy, North Africa, Reinforcements).
## Non sa nulla di grafica: tiene lo stato della partita (S, un dizionario che si può salvare in JSON),
## dice quali ordini sono possibili (opzioni) e li esegue (esegui), restituendo gli eventi da animare.
##
## Giocatore 0 = USA o LRDG, giocatore 1 = Germania o Italia.
## Una carta è un numero: indice del tipo * 16 + copia.

static var D := {}          # dati.json
static var EQUI := {}
static var TL: Array = []   # chiavi dei tipi di carta, in ordine
static var TI := {}         # chiave del tipo -> indice

const NOMI_AZ := {"muovi": "Muovi", "attacca": "Attacca", "controlla": "Controlla", "esplora": "Esplora", "ricognizione": "Ricognizione",
	"nascondi": "Nascondi", "sopprimi": "Sopprimi", "rinforza": "Rinforza", "ispira": "Ispira", "comanda": "Comanda", "dirigi": "Dirigi",
	"infiltra": "Infiltra", "punta": "Punta", "bombarda": "Bombarda", "ripara": "Ripara", "anticarro": "Anticarro", "demolisci": "Demolisci",
	"mitraglia": "Mitraglia", "sorveglia": "Sorveglia", "naviga": "Naviga", "guida": "Guida", "mina": "Mina", "granata": "Granata",
	"bomba": "Bomba", "aereo": "Supporto Aereo", "traccia": "Traccia", "impulso": "Impulso", "porte": "Porte",
	"assalto": "Assalto", "riposiziona": "Riposiziona", "perlustra": "Perlustra", "sostegno": "Sostegno", "forza": "Forza", "pronti": "Pronti",
	"contraerea": "Contraerea", "fumo": "Fumo", "vigila": "Vigila", "fiamme": "Fiamme", "missione": "Punto missione", "riparo": "Al riparo", "riprendi": "Riprendi", "scambia": "Scambia"}
const NOMI_FAZ := {"us": "USA", "ge": "Germania", "lr": "LRDG", "it": "Italia", "br": "Breakers", "lf": "LFA", "su": "URSS", "de": "Germania"}
const NOMI_STR_C := {"edificio": "Edificio", "bunker": "Bunker", "capsula": "Capsula di salvataggio", "comms": "Torre comms", "trappola": "Trappola", "porta": "Porta"}
const EQUIP := 50       # equipaggiamento dello spazio (Callisto)
const TRASP := 60       # movimento di un mezzo con i passeggeri (Callisto): 60 + numero dell'azione
const NOMI_STR := {"hangar": "Hangar", "barili": "Barili di carburante", "aereo": "Aereo a terra", "camion": "Camion parcheggiato"}
const RIPARO := 30      # mettersi al riparo
const RIPRENDI := 40    # unità soppressa che si riprende
const SCAMBIA := 20     # scambio di posto nel veicolo
const VEIC := 10        # azioni del posto occupato nel veicolo: 10, 11
const INTEGRITA := 5
const CRITICO := 3

var S := {}
var sc := {}                # scenario
var adj: Array = []         # tessere confinanti
var dist: Array = []        # distanze fra tessere
var rng := RandomNumberGenerator.new()
var ev: Array = []          # eventi dell'ultimo ordine
var muto := false           # copie di lavoro dell'IA: niente testi, ordini già controllati
var forza := -1             # nelle copie dell'IA: 1 = i tiri riescono, 0 = falliscono
var fissi: Array = []       # dadi decisi dal tutorial (1-10)

static func prepara() -> void:
	if not D.is_empty():
		return
	D = interi(JSON.parse_string(FileAccess.get_file_as_string("res://dati/dati.json")))
	# Undaunted 2200: Callisto (dati/callisto.json, costruito da tools/costruisci_callisto.py): i tipi vanno in coda,
	# così le carte delle partite salvate dei giochi precedenti non cambiano numero
	var cal = JSON.parse_string(FileAccess.get_file_as_string("res://dati/callisto.json")) if FileAccess.file_exists("res://dati/callisto.json") else null
	if cal is Dictionary:
		cal = interi(cal)
		for k in cal["tipi"]:
			D["tipi"][k] = cal["tipi"][k]
		for k in cal["pedine"]:
			D["pedine"][k] = cal["pedine"][k]
		D["str_cal"] = cal["strutture"]
		D["scenari"].append_array(cal["scenari"])
	# Undaunted: Stalingrad (dati/stalingrad.json, da tools/costruisci_stalingrad.py): carte una per designazione,
	# tessere con lettera (st105-A); gli scenari si compongono dalla campagna (scripts/campagna_st.gd)
	var st = JSON.parse_string(FileAccess.get_file_as_string("res://dati/stalingrad.json")) if FileAccess.file_exists("res://dati/stalingrad.json") else null
	if st is Dictionary:
		st = interi(st)
		for k in st["tipi"]:
			D["tipi"][k] = st["tipi"][k]
		for k in st["pedine"]:
			D["pedine"][k] = st["pedine"][k]
		for k in st["tessere"]:
			var q: Dictionary = st["tessere"][k]
			D["tessere"]["st" + k] = [q.get("cop", 0), q.get("imp", 0), q.get("bcop", 0), q.get("sd", 0), q.get("fort", 0)]
		D["st"] = st
		var ce = JSON.parse_string(FileAccess.get_file_as_string("res://dati/stalingrad_celle.json")) if FileAccess.file_exists("res://dati/stalingrad_celle.json") else null
		D["st_celle"] = interi(ce) if ce is Dictionary else {}
	for k in D["tipi"]:
		TI[k] = TL.size()
		TL.append(k)

## JSON trasforma tutti i numeri in decimali: li riporta interi
## il motore giusto per una missione (Stalingrad ha il suo: id «S011»)
static func crea(id: String) -> Motore:
	if id.begins_with("S"):
		return load("res://scripts/motore_st.gd").new()
	return Motore.new()

static func interi(v):
	if v is float:
		return int(v) if v == floorf(v) else v
	if v is Array:
		for i in v.size():
			v[i] = interi(v[i])
	elif v is Dictionary:
		for k in v:
			v[k] = interi(v[k])
	return v

static func scenario(id: String) -> Dictionary:
	for s in D["scenari"]:
		if s["id"] == id:
			return s
	return {}

static func tipo_di(c: int) -> Dictionary:
	return D["tipi"][TL[c >> 4]]
static func chiave(c: int) -> String:
	return TL[c >> 4]
static func immagine(c: int) -> String:
	var t := tipo_di(c)
	return t["carte"][mini(c & 15, t["carte"].size() - 1)]
static func nome_soldato(c: int) -> String:
	var t := tipo_di(c)
	return t["nomi"][mini(c & 15, t["nomi"].size() - 1)]
static func nome_pedina(b: String) -> String:
	if b.begins_with("v_"):
		return D["veicoli"][b]["nome"]
	return D["pedine"][b]["nome"] if D["pedine"].has(b) else b

# ============================================================================ preparazione
func carica_scenario(id: String) -> void:
	sc = scenario(id)
	var n: int = sc["tessere"].size()
	adj = []
	dist = []
	if sc["gioco"] == "callisto":
		# tavola a spazi irregolari: i confini sono nei dati; la gittata non passa mai per le porte
		var porta := {}
		for q in sc["porte"]:
			porta[mini(q[0], q[1]) * 1000 + maxi(q[0], q[1])] = true
		for i in n:
			adj.append(sc["tessere"][i]["adj"])
		for i in n:
			var d: Array = []
			d.resize(n)
			d.fill(99)
			d[i] = 0
			var coda: Array = [i]
			while not coda.is_empty():
				var q: int = coda.pop_front()
				for j in adj[q]:
					if d[j] == 99 and not porta.has(mini(q, j) * 1000 + maxi(q, j)):
						d[j] = d[q] + 1
						coda.append(j)
			dist.append(d)
		return
	for i in n:
		var a: Array = []
		var ti = sc["tessere"][i]
		for j in n:
			if i == j:
				continue
			var tj = sc["tessere"][j]
			var dc := absf(ti["c"] - tj["c"])
			var dr := absf(ti["r"] - tj["r"])
			if (is_equal_approx(dc, 1.0) and dr < 0.99) or (is_equal_approx(dr, 1.0) and dc < 0.99):
				a.append(j)
		adj.append(a)
	for i in n:
		var d: Array = []
		d.resize(n)
		d.fill(99)
		d[i] = 0
		var coda: Array = [i]
		while not coda.is_empty():
			var q: int = coda.pop_front()
			for j in adj[q]:
				if d[j] == 99:
					d[j] = d[q] + 1
					coda.append(j)
		dist.append(d)

## aiuto: [parte sfavorita, gradini] per le «forze equilibrate»; vuoto = preparazione del libro
func nuova(id: String, seme := -1, aiuto := []) -> void:
	prepara()
	carica_scenario(id)
	if seme >= 0:
		rng.seed = seme
	else:
		rng.randomize()
	S = {"sc": id, "round": 1, "ini": sc["faz"].find(sc["ini"]), "turno": -1, "fase": "iniziativa", "p": [], "u": {}, "v": {},
		"ct": [], "ob": [], "str": [], "mine": [], "mine_ris": 0, "scelta": [-1, -1], "att": {}, "esito": {}, "nasc": "", "primo": true}
	for g in 2:
		var p := {"mazzo": [], "mano": [], "scarti": [], "gioco": [], "riserva": [], "elim": [], "fuggite": [], "neut": [], "mira": -1, "punti": 0, "perdite": 0}
		for zona in ["mazzo", "riserva"]:
			for k in sc[zona][g]:
				for i in sc[zona][g][k]:
					var copia := i as int + (sc["mazzo"][g].get(k, 0) as int if zona == "riserva" else 0)
					p[zona].append((TI[k] << 4) + copia)
		_mescola(p["mazzo"])
		S["p"].append(p)
		for zona in ["mazzo", "riserva"]:
			for k in sc[zona][g]:
				var ped: String = D["tipi"][k]["ped"]
				if ped != "" and not S["u"].has(ped):
					S["u"][ped] = {"g": g, "t": -1, "s": 0, "v": "", "p": 0, "st": 0}   # st: 0 fuori, 1 in campo, 2 eliminata, 3 fuggita
	if not aiuto.is_empty():
		_equilibra(int(aiuto[0]), int(aiuto[1]))
	for t in sc["tessere"]:
		S["ct"].append(t["ct"].duplicate() if t.has("ct") else [0, 0])
		S["ob"].append(t.get("ob", 0))
		S["str"].append(t.get("str", ""))
	for q in sc["pedine"]:
		S["u"][q[0]]["t"] = q[1]
		S["u"][q[0]]["st"] = 1
	if cal():
		S["civ"] = []
		for t in sc["tessere"]:
			S["civ"].append(t.get("civ", ""))
			if t.get("str", "") == "bunker":
				S["ob"][S["civ"].size() - 1] += 1
		S["porte"] = sc["porte"].duplicate(true)
		for g in 2:
			S["p"][g]["dist"] = {}
			S["p"][g]["salvi"] = 0
		# Callisto 6: i mech della LFA cominciano spenti (soppressi, non si rinforzano)
		if regola("mech_spenti"):
			for q in sc["pedine"]:
				if D["pedine"][q[0]].get("arm", 0) == 1 and q[0].begins_with("lf"):
					S["u"][q[0]]["s"] = 1
					S["u"][q[0]]["spento"] = 1
	for v in sc["veicoli"]:
		S["v"][v["id"]] = {"g": v["g"], "t": v["t"], "d": v["danni"], "st": 1, "ob": v["ob"]}
		for i in 3:
			if v["posti"][i] != "":
				var u: Dictionary = S["u"][v["posti"][i]]
				u["t"] = v["t"]
				u["v"] = v["id"]
				u["p"] = i
				u["st"] = 1
	if sc["mine"] >= 0:
		S["mine_ris"] = 8
		for m in sc.get("mine_in", []):
			S["mine"].append([m[0], m[1], m[2], sc["mine"]])
			S["mine_ris"] -= 1
	if sc["regole"].has("nascosto"):
		S["nasc"] = sc["regole"]["nascosto"]
		S["fase"] = "posa"
		S["turno"] = 0
	elif sc["regole"].has("posa_mine"):
		S["fase"] = "posa"
		S["turno"] = 1
		S["posa"] = {"u": 3, "c": 3}
	else:
		_inizio_round()

## aiuto previsto per una missione: [parte, gradini], misurato con le partite automatiche (dati/equilibrio.json)
static func aiuto_per(id: String) -> Array:
	if EQUI.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://dati/equilibrio.json"))
		EQUI = d if d is Dictionary else {"": []}
	var a: Array = EQUI.get(id, [])
	return [int(a[0]), int(a[1])] if a.size() == 2 else []

## forze equilibrate: a ogni gradino la parte sfavorita comincia con 2 carte in più (dalla sua riserva)
## e l'avversario con una Nebbia di Guerra in più
func _equilibra(g: int, gradini: int) -> void:
	var ordine: Array = []
	for o in _obiettivi(1 - g):
		for k in o.get("tutti", []) + o.get("uno", []):
			if not (k as String).begins_with("v_") and not ordine.has(k):
				ordine.append(k)
	for x in ["fu", "sa", "ge", "se", "at", "es", "mg", "sm", "gu", "ce", "cn", "pi"]:
		for i in TL.size():
			if TL[i].left(2) == sc["faz"][g] and TL[i].substr(3, 2) == x and sc["mazzo"][g].has(TL[i]) and not ordine.has(TL[i]):
				ordine.append(TL[i])
	var p: Dictionary = S["p"][g]
	var n := 0
	for giro in 3:
		for k in ordine:
			if n >= gradini * 2:
				break
			for c in p["riserva"]:
				if chiave(c) == k:
					p["riserva"].erase(c)
					p["mazzo"].append(c)
					n += 1
					break
	_mescola(p["mazzo"])
	var q: Dictionary = S["p"][1 - g]
	for i in gradini:
		for c in q["riserva"]:
			if chiave(c).ends_with("_ne"):
				q["riserva"].erase(c)
				q["mazzo"].append(c)
				break
	_mescola(q["mazzo"])

func copia() -> Motore:
	var m := Motore.new()
	m.sc = sc
	m.adj = adj
	m.dist = dist
	m.S = S.duplicate(true)
	m.rng.seed = rng.randi()
	return m

func ripristina(d: Dictionary) -> void:
	prepara()
	S = interi(d.duplicate(true))
	carica_scenario(S["sc"])
	rng.randomize()

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func africa() -> bool:
	return sc["gioco"] == "africa"

## Undaunted 2200: Callisto
func cal() -> bool:
	return sc["gioco"] == "callisto"

## pedina corazzata (mezzo o mech di Callisto)
static func corazzata(b: String) -> bool:
	return D["pedine"].has(b) and D["pedine"][b].get("arm", 0) == 1

## tipi di carta di un'unità (i mech di Callisto ne hanno tre: navigatore, artigliere, comandante)
static var _tipi_ped := {}
static func tipi_unita(b: String) -> Array:
	if not _tipi_ped.has(b):
		var l: Array = []
		for i in TL.size():
			if D["tipi"][TL[i]]["ped"] == b:
				l.append(i)
		_tipi_ped[b] = l
	return _tipi_ped[b]

func porta_chiusa(a: int, b: int) -> bool:
	if not cal():
		return false
	for q in S["porte"]:
		if (q[0] == a and q[1] == b) or (q[0] == b and q[1] == a):
			return true
	return false

func regola(k: String) -> bool:
	return sc["regole"].has(k)

# ============================================================================ testi ed eventi
func _e(d: Dictionary) -> void:
	if not muto:
		ev.append(d)
func _dico(g: int, testo: String) -> void:
	if not muto:
		if cal():
			testo = testo.replace("Nebbia di Guerra", "Interferenza").replace("Nebbie di Guerra", "Interferenze")
		ev.append({"e": "testo", "g": g, "s": testo})
func faz(g: int) -> String:
	return NOMI_FAZ[sc["faz"][g]]
func nome_tessera(t: int) -> String:
	if cal():
		return str(t + 1)
	return (sc["tessere"][t]["id"] as String).substr(1)

# ============================================================================ round e turni
func _pesca(g: int, n: int) -> int:
	var p: Dictionary = S["p"][g]
	var fatte := 0
	for i in n:
		if p["mazzo"].is_empty():
			if p["scarti"].is_empty():
				break
			p["mazzo"] = p["scarti"]
			p["scarti"] = []
			_mescola(p["mazzo"])
			_e({"e": "mescola", "g": g})
		p["mano"].append(p["mazzo"].pop_back())
		fatte += 1
	if fatte > 0:
		_e({"e": "pesca", "g": g, "n": fatte})
	return fatte

func _inizio_round() -> void:
	S["fase"] = "iniziativa"
	S["turno"] = -1
	S["scelta"] = [-1, -1]
	S["att"] = {}
	for g in 2:
		_pesca(g, 4)
		if S["p"][g]["mano"].is_empty():
			S["scelta"][g] = -2

func _risolvi_iniziativa() -> void:
	var c0: int = S["scelta"][0]
	var c1: int = S["scelta"][1]
	var v0: int = tipo_di(c0)["ini"] if c0 >= 0 else 0
	var v1: int = tipo_di(c1)["ini"] if c1 >= 0 else 0
	if v0 != v1:
		S["ini"] = 0 if v0 > v1 else 1
	for g in 2:
		var c: int = S["scelta"][g]
		# il bot che vince l'iniziativa si tiene la carta e la gioca in più (regole del solitario)
		if c >= 0 and not (solo(g) and S["ini"] == g):
			S["p"][g]["mano"].erase(c)
			S["p"][g]["scarti"].append(c)
	S["ult_ini"] = [c0, c1]
	S["fase"] = "turno"
	S["turno"] = S["ini"]
	S["att"] = {}
	_e({"e": "iniziativa", "c": [c0, c1], "g": S["ini"], "pari": v0 == v1})
	_dico(S["ini"], "Iniziativa: %s %d, %s %d. %s %s." % [faz(0), v0, faz(1), v1, "Parità, resta a" if v0 == v1 else "Comincia", faz(S["ini"])])

## la parte g è guidata dal BOT del gioco in solitario?
func solo(g: int) -> bool:
	return S.get("solo", [0, 0])[g] == 1

## Caposquadra del BOT: le prossime due carte della sua squadra si giocano due volte
func _cmd_ispira2(c: int) -> bool:
	var g: int = S["turno"]
	if g < 0 or not solo(g) or not _giocabile(g, c) or not azioni_carta(chiave(c)).any(func(q): return q["a"] == "ispira"):
		return false
	var p: Dictionary = S["p"][g]
	var sq := squadra(chiave(c))
	var l: Array = p["mano"].filter(func(k): return k != c and chiave(k).substr(3) != "ne" and squadra(chiave(k)) == sq)
	if l.is_empty():
		return false
	l.sort_custom(func(a, b): return tipo_di(a)["ini"] > tipo_di(b)["ini"])
	p["mano"].erase(c)
	p["gioco"].append(c)
	S["isp"] = l.slice(0, 2)
	_e({"e": "gioca", "g": g, "c": c, "a": "ispira"})
	_e({"e": "ispira", "g": g})
	_dico(g, "Ispira: %s agirà due volte." % ", ".join(S["isp"].map(func(k): return _nome_carta(k))))
	return true

func _fine_turno() -> void:
	var g: int = S["turno"]
	S.erase("isp")
	var p: Dictionary = S["p"][g]
	p["scarti"].append_array(p["gioco"])
	p["scarti"].append_array(p["mano"])
	p["gioco"] = []
	p["mano"] = []
	S["att"] = {}
	_e({"e": "fine_turno", "g": g})
	if g == S["ini"]:
		S["turno"] = 1 - g
		_dico(1 - g, "Turno: %s." % faz(1 - g))
	else:
		S["round"] += 1
		_dico(-1, "Round %d." % S["round"])
		_inizio_round()

## chi deve decidere adesso (iniziativa: anche entrambi)
func attori() -> Array:
	match S["fase"]:
		"iniziativa":
			var r: Array = []
			for g in 2:
				if S["scelta"][g] == -1:
					r.append(g)
			return r
		"turno", "posa":
			return [S["turno"]]
	return []

# ============================================================================ informazioni
func squadra(k: String) -> String:
	var sq: Dictionary = sc["regole"].get("squadra", {})
	return sq[k] if sq.has(k) else D["tipi"][k]["sq"]

## tessera in cui si trova un'unità o un veicolo (-1 se non è in campo)
func pos(b: String) -> int:
	if b.begins_with("v_"):
		var v: Dictionary = S["v"][b]
		return v["t"] if v["st"] == 1 else -1
	var u: Dictionary = S["u"][b]
	return u["t"] if u["st"] == 1 else -1

func ingresso(b: String) -> int:
	if cal():
		# Callisto: lo spazio col simbolo della forza dell'unità
		var fo: int = sc["forza"].get(b, 1)
		for t in sc["tessere"].size():
			var sp = sc["tessere"][t].get("spawn", [])
			if not sp.is_empty() and sp[0] == b.left(2) and sp[1].has(fo):
				return t
		return -1
	var f := b.left(2)
	var u := b.substr(3)
	var sq: String = D["pedine"][b]["sq"]
	for i in sc["ingressi"]:
		if i[0] == f and (i[2][0] == "*" or (sq != "" and i[2].has(sq)) or i[2].has(u)):
			return i[1]
	return -1

## tessera da cui l'unità agisce: quella dove si trova o il punto d'ingresso se deve ancora schierarsi
func pos_azione(b: String) -> int:
	var t := pos(b)
	if t < 0 and not africa() and S["u"][b]["st"] == 0:
		t = ingresso(b)
	return t

func equipaggio(v: String) -> Array:
	var r := ["", "", ""]
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["st"] == 1 and u["v"] == v:
			r[u["p"]] = b
	return r
func a_bordo(v: String) -> Array:
	return equipaggio(v).filter(func(b): return b != "")

func visibile(b: String, per: int) -> bool:
	return S["nasc"] != b or per == S["u"][b]["g"]

## pedine nemiche in una tessera (anche a bordo dei veicoli)
func nemici_in(g: int, t: int) -> Array:
	var r: Array = []
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g and u["st"] == 1 and u["t"] == t and S["nasc"] != b:
			r.append(b)
	return r

func punti(g: int) -> int:
	var n: int = S["p"][g]["punti"]
	for t in S["ct"].size():
		if S["ct"][t][g] == 2:
			n += S["ob"][t]
			if g == 1 and S["str"][t] != "" and not cal():
				n += D["strutture"][S["str"][t]][1]
	return n

## da dove vengono i punti: [testo, valore, chi li tiene adesso (-1 nessuno)], una voce per obiettivo
func dettaglio_punti() -> Array:
	var r: Array = []
	for t in S["ct"].size():
		var chi := 0 if S["ct"][t][0] == 2 else (1 if S["ct"][t][1] == 2 else -1)
		if S["ob"][t] > 0:
			r.append(["%s %s" % ["Spazio" if cal() else "Tessera", nome_tessera(t)], S["ob"][t], chi])
		if S["str"][t] != "" and not cal():
			var v: int = D["strutture"][S["str"][t]][1]
			if v > 0:
				# le strutture valgono per l'Italia se controlla la tessera, per gli LRDG solo quando le distruggono
				r.append(["%s (%s)" % [NOMI_STR.get(S["str"][t], "Struttura"), nome_tessera(t)], v, 1 if chi == 1 else -2])
	for g in 2:
		if S["p"][g]["punti"] > 0:
			r.append(["Distruzioni già compiute", S["p"][g]["punti"], g])
	return r

## avanzamento verso l'obiettivo: [«3/5», «punti»]
func stato_obiettivo(g: int) -> Array:
	if cal():
		var r: Array = []
		var ob: Dictionary = sc["ob"][g]
		for o in (ob["l"] if ob["t"] == "una" else [ob]):
			r.append(_stato_cal(g, o))
		return [" · ".join(r.map(func(q): return q[0])), " o ".join(r.map(func(q): return q[1]))]
	var l := _obiettivi(g)
	var o: Dictionary = l[0]
	for q in l:
		if not raggiunto(g, q):
			o = q
			break
	var neut: Array = S["p"][g]["neut"]
	match o["t"]:
		"punti":
			return ["%d/%d" % [punti(g), o["n"]], "punti"]
		"blocca":
			var n := 0
			for k in "abc":
				var u: String = sc["faz"][1 - g] + "_fu" + k
				if S["u"].has(u) and S["u"][u]["st"] == 1:
					n += 1
			return [str(n), "Fucilieri nemici"]
		"neutralizza":
			if o.get("n", 0) == 99:
				var tot := 0
				for b in S["u"]:
					if S["u"][b]["g"] != g and S["u"][b]["st"] == 1:
						tot += 1
				return [str(tot), "ancora in campo"]
			if o.has("n"):
				return ["%d/%d" % [neut.size(), o["n"]], "neutralizzati"]
			var tutti: Array = o.get("tutti", [])
			var uno: Array = o.get("uno", [])
			var f := tutti.filter(func(b): return neut.has(b)).size() + (1 if uno.any(func(b): return neut.has(b)) else 0)
			return ["%d/%d" % [f, tutti.size() + (0 if uno.is_empty() else 1)], "neutralizzati"]
		"fuga":
			var fug: Array = S["p"][g]["fuggite"]
			if o.has("veicoli"):
				return ["%d/%d" % [fug.filter(func(b): return (b as String).begins_with("v_")).size(), o["veicoli"]], "veicoli in salvo"]
			if o.has("n"):
				return ["%d/%d" % [fug.size(), o["n"]], "in salvo"]
			return ["%d/%d" % [o["tutti"].filter(func(b): return fug.has(b)).size(), o["tutti"].size()], "in salvo"]
		"fuori_uso":
			return ["%d/%d" % [o["tutti"].filter(func(b): return S["v"][b]["st"] == 2 or S["v"][b]["d"] >= CRITICO).size(), o["tutti"].size()], "fuori uso"]
		"ruote", "senza_ruote":
			var tot := 0
			var fatti := 0
			for v in S["v"]:
				if S["v"][v]["g"] != g:
					tot += 1
					if S["v"][v]["st"] == 2 or S["v"][v]["d"] >= CRITICO:
						fatti += 1
			return ["%d/%d" % [fatti, tot], "veicoli fermati"]
	return ["", ""]

func _stato_cal(g: int, o: Dictionary) -> Array:
	var neut: Array = S["p"][g]["neut"]
	match o["t"]:
		"punti":
			return ["%d/%d" % [punti(g), o["n"]], "punti"]
		"neutralizza":
			if o.has("mech"):
				return ["%d/%d" % [neut.filter(func(b): return corazzata(b)).size(), o["n"]], "mech neutralizzati"]
			return ["%d/%d" % [neut.size(), o["n"]], "neutralizzati"]
		"fuga":
			return ["%d/%d" % [S["p"][g]["fuggite"].size(), o["n"]], "mech in salvo"]
		"civili":
			return ["%d/%d" % [S["p"][g]["salvi"], o["n"]], "civili in salvo"]
		"distruggi":
			return ["%d/%d" % [S["p"][g]["dist"].get(o["s"], 0), o["n"]], {"edificio": "edifici", "capsula": "capsule"}.get(o["s"], "strutture") + " distrutt" + ("i" if o["s"] == "edificio" else "e")]
		"pv":
			return ["%d/%d" % [neut.size() + punti(g), o["n"]], "punti vittoria"]
		"prigioniero":
			return ["%d/1" % (1 if raggiunto(g, o) else 0), "prigioniero in salvo"]
	return ["", ""]

func collina(t: int) -> bool:
	return D["tessere"][sc["tessere"][t]["id"]][0] == 9
func accidentata(t: int) -> bool:
	return D["tessere"][sc["tessere"][t]["id"]][1] == 1
## copertura della tessera contro un attacco che parte da una certa tessera (-1 = dall'alto)
func copertura(t: int, da: int, dall_alto := false) -> int:
	if cal():
		var k: int = sc["tessere"][t].get("cov", 0)
		if S["str"][t] != "":
			k += D["str_cal"][S["str"][t]][1]
		return k
	var c: int = D["tessere"][sc["tessere"][t]["id"]][0]
	if c == 9:
		return 1 if dall_alto or (da >= 0 and collina(da)) else 3
	return c

## valore da raggiungere col dado
func serve(az: String, da: int, b: String) -> int:
	if cal():
		var t := pos(b)
		var v: int = D["pedine"][b]["dif"] + copertura(t, da) + dist[da][t]
		if not corazzata(b):
			v += scudo(t, S["u"][b]["g"])
		return v
	if az == "demolisci":
		return D["strutture"][S["str"][da]][0] if b == "str" else D["veicoli"][b]["cor"]
	var vei := b.begins_with("v_")
	var base: int = D["veicoli"][b]["cor" if az == "anticarro" else "dif"] if vei else D["pedine"][b]["dif"]
	var t := pos(b)
	match az:
		"bombarda", "mitraglia":
			return base + copertura(t, -1, true)
		"bomba":
			return base + copertura(t, -1)
	return base + copertura(t, da) + dist[da][t]

## Callisto: dado da 8, 10 o 12 facce secondo l'altezza di chi spara e del bersaglio; nessuna faccia vince sempre
func facce(da: int, t: int) -> int:
	var a: int = sc["tessere"][da].get("el", 0)
	var b: int = sc["tessere"][t].get("el", 0)
	return 12 if a > b else (8 if a < b else 10)
static func prob_f(dadi: int, valore: int, f: int) -> float:
	var p := clampf(float(f - valore + 1) / f, 0.0, 1.0)
	return 1.0 - pow(1.0 - p, dadi)
## bonus di difesa dato al personale amico da un mezzo o mech pronto nello stesso spazio (Callisto)
func scudo(t: int, g: int) -> int:
	var k := 0
	for q in S["u"]:
		var u: Dictionary = S["u"][q]
		if u["g"] == g and u["st"] == 1 and u["t"] == t and u["s"] == 0 and corazzata(q):
			k = maxi(k, D["pedine"][q].get("bonus", 0))
	return k

static func probabilita(dadi: int, valore: int) -> float:
	var p := clampf((11 - valore) / 10.0, 0.1, 1.0)
	return 1.0 - pow(1.0 - p, dadi)

func dadi(az: String, x: int, b: String, da: int, bersaglio: String) -> int:
	if regola("cecchino1") and b.ends_with("_ce") and az == "attacca" and bersaglio != "" and pos(bersaglio) == da:
		return 1
	return x

## carte che restano a un'unità (senza la riserva)
func vita(b: String) -> int:
	var n := 0
	var p: Dictionary = S["p"][S["u"][b]["g"]]
	if cal():
		var ks := tipi_unita(b)
		for z in ["mano", "scarti", "mazzo", "gioco"]:
			for c in p[z]:
				if ks.has(c >> 4):
					n += 1
		return n
	var k: int = TI[b]
	for z in ["mano", "scarti", "mazzo", "gioco"]:
		for c in p[z]:
			if c >> 4 == k:
				n += 1
	return n
func in_riserva(g: int, k: String) -> int:
	var i: int = TI[k]
	return S["p"][g]["riserva"].filter(func(c): return c >> 4 == i).size()

# ============================================================================ azioni di una carta
## azioni stampate sulla carta (più quelle aggiunte dallo scenario)
func azioni_carta(k: String) -> Array:
	var a: Array = D["tipi"][k]["az"]
	if k == "lr_gu" and regola("gu_ripara"):
		a = a.duplicate()
		a.append({"a": "ripara", "x": 0})
	return a

func azione(c: int, i: int) -> Dictionary:
	var k := chiave(c)
	if i >= TRASP and i < TRASP + 10:
		return azioni_carta(k)[i - TRASP] if i - TRASP < azioni_carta(k).size() else {}
	if i == EQUIP:
		return az_equip(tipo_di(c)["ped"])
	if i < VEIC:
		return azioni_carta(k)[i] if i < azioni_carta(k).size() else {}
	if i < SCAMBIA:
		var l := azioni_posto(D["tipi"][k]["ped"])
		return l[i - VEIC] if i - VEIC < l.size() else {}
	return {}

## azioni del posto occupato nel veicolo
func azioni_posto(b: String) -> Array:
	if b == "" or S["u"][b]["v"] == "" or S["u"][b]["st"] != 1:
		return []
	var u: Dictionary = S["u"][b]
	var dv: Dictionary = D["veicoli"][u["v"]]
	if S["v"][u["v"]]["d"] >= CRITICO:
		return []
	var r: Array = []
	for p in posti_di(b):
		if dv.has("spec") and D["tipi"][b]["spec"] != dv["spec"][p]:
			continue
		r = r + dv["posti"][p]
	return r

## i posti di cui una pedina può usare le azioni: di solito il suo. In certe missioni del solitario gli uomini
## del BOT stanno «davanti» (primo posto e centro) o «dietro» (centro e ultimo posto).
func posti_di(b: String) -> Array:
	var u: Dictionary = S["u"][b]
	var suo := [int(u["p"])]
	if not solo(u["g"]):
		return suo
	var x: Dictionary = dati_solo(u["g"]).get("posti", {})
	if x.is_empty() or not x["v"].has(u["v"]):
		return suo
	var l := a_bordo(u["v"])
	match x["se"]:
		"sempre":
			if l.size() == 1:
				return [0, 1] if suo[0] < 2 else [1, 2]
		"guida":
			if equipaggio(u["v"])[0] != "":
				return suo
			if l.size() == 1:
				return [0, 1]
	if l.size() != 2:
		return suo
	return [0, 1] if l[0] == b else [1, 2]

static var SOLO := {}
## regole del solitario per questa missione e questa parte (dati/solo.json); vuoto se la missione non ne ha
func dati_solo(g: int) -> Dictionary:
	if SOLO.is_empty():
		SOLO = JSON.parse_string(FileAccess.get_file_as_string("res://dati/solo.json"))
	return SOLO.get(("N" if sc["gioco"] == "normandia" else "A") + str(sc["n"]), {}).get(sc["faz"][g], {})

## da chiamare subito dopo nuova(): segna chi è guidato dal BOT e applica i cambi alla preparazione del solitario
func prepara_solo(chi: Array) -> void:
	S["solo"] = chi
	for g in 2:
		if chi[g] != 1:
			continue
		var x: Dictionary = dati_solo(g).get("pre", {})
		for id in x.get("ob", {}):
			for t in sc["tessere"].size():
				if (sc["tessere"][t]["id"] as String).substr(1) == id:
					S["ob"][t] = int(x["ob"][id])
		for q in x.get("posti", []):
			var u: Dictionary = S["u"][q[0]]
			u["v"] = q[1]
			u["p"] = int(q[2])
			u["t"] = S["v"][q[1]]["t"]
			u["st"] = 1
		if x.has("piu") or x.has("meno"):
			var p: Dictionary = S["p"][g]
			var in_mano: int = p["mano"].size()
			var l: Array = p["mazzo"] + p["mano"]
			for k in x.get("piu", []):
				var ch: String = sc["faz"][g] + "_" + k
				var c := -1
				for q in p["riserva"]:
					if chiave(q) == ch:
						c = q
						break
				if c >= 0:
					p["riserva"].erase(c)
					l.append(c)
			for k in x.get("meno", []):
				for q in l:
					if chiave(q) == sc["faz"][g] + "_" + k:
						l.erase(q)
						break
			_mescola(l)
			p["mano"] = l.slice(0, in_mano)
			p["mazzo"] = l.slice(in_mano)

## può giocare questa carta per un'azione?
func _giocabile(g: int, c: int) -> bool:
	if S["fase"] != "turno" or S["turno"] != g:
		return false
	if S["p"][g]["mano"].has(c):
		return chiave(c).substr(3) != "ne"
	var a: Dictionary = S["att"]
	return not a.is_empty() and a["c"] == c and not a["fatto"]

func soppressa(c: int) -> bool:
	var b: String = tipo_di(c)["ped"]
	return b != "" and S["u"][b]["st"] == 1 and S["u"][b]["s"] == 1

## tutto quello che si può fare con una carta: lista di voci
## {i: numero dell'azione, a: nome, x: valore, m: modo di scelta, l: scelte}
func opzioni_carta(g: int, c: int) -> Array:
	var r: Array = []
	if not _giocabile(g, c):
		return r
	var t := tipo_di(c)
	var b: String = t["ped"]
	if soppressa(c):
		# Callisto 6: un mech spento si riaccende solo se la LFA controlla il suo spazio
		if not S["u"][b].get("spento", 0):
			r.append({"i": RIPRENDI, "a": "riprendi", "x": 0, "m": "no", "l": []})
	elif cal():
		var az := azioni_carta(chiave(c))
		for i in az.size():
			var o := _opzione(g, c, i, az[i], b)
			if not o.is_empty():
				r.append(o)
			# mezzo che porta passeggeri
			if b != "" and az[i]["a"] in ["muovi", "esplora"] and D["pedine"][b].get("tr", 0) > 0 and not passeggeri(b).is_empty() and not o.is_empty():
				var o2 := o.duplicate()
				o2["i"] = TRASP + i
				o2["con"] = passeggeri(b)
				r.append(o2)
		var e := az_equip(b)
		if not e.is_empty():
			var o := _opzione(g, c, EQUIP, e, b)
			if not o.is_empty():
				o["eq"] = sc["tessere"][pos(b)]["equip"]
				r.append(o)
	else:
		var az := azioni_carta(chiave(c))
		for i in az.size():
			var o := _opzione(g, c, i, az[i], b)
			if not o.is_empty():
				r.append(o)
		var ap := azioni_posto(b)
		for i in ap.size():
			var o := _opzione(g, c, VEIC + i, ap[i], b)
			if not o.is_empty():
				r.append(o)
		if b != "" and S["u"][b]["st"] == 1 and S["u"][b]["v"] != "":
			var altri := a_bordo(S["u"][b]["v"]).filter(func(x): return x != b)
			if not altri.is_empty():
				r.append({"i": SCAMBIA, "a": "scambia", "x": 0, "m": "unita", "l": altri})
	if S["p"][g]["mano"].has(c):
		r.append({"i": RIPARO, "a": "riparo", "x": 0, "m": "no", "l": []})
	return r

func _opzione(g: int, c: int, i: int, az: Dictionary, b: String) -> Dictionary:
	var a: String = az["a"]
	var x: int = az["x"]
	var o := {"i": i, "a": a, "x": x, "m": "no", "l": []}
	var da := -1
	if b != "":
		da = pos_azione(b)
		if da < 0:
			return {}
	var schiera := b != "" and pos(b) < 0
	var p: Dictionary = S["p"][g]
	if cal():
		match a:
			"attacca", "sopprimi", "impulso":
				if az.get("area", 0) == 1:
					o["m"] = "tessera"
					for t in adj.size():
						if (not az.has("r") or dist[da][t] <= az["r"]) and dist[da][t] < 99 and not _bersagli_area(g, az, da, t).is_empty():
							o["l"].append(t)
				else:
					o["m"] = "bersaglio"
					o["l"] = _bersagli_cal(g, a, az, da)
				if az.has("r"):
					o["r"] = az["r"]
				return {} if o["l"].is_empty() else o
			"controlla":
				if not puo_controllare(g, da):
					return {}
				o["l"] = [da]
				return o
			"dirigi":
				o["m"] = "dirigi"
				for q in S["u"]:
					var u: Dictionary = S["u"][q]
					if u["g"] == g and u["st"] == 1 and u["s"] == 0 and not corazzata(q) and (not az.has("sq") or _sq_ok(az["sq"], u_sq(q))):
						for w in percorsi(q, u["t"], x, "muovi"):
							o["l"].append({"b": q, "p": w})
				return {} if o["l"].is_empty() else o
			"traccia":
				o["m"] = "traccia"
				var base: Array = []
				for q in S["u"]:
					var u: Dictionary = S["u"][q]
					if u["g"] == g and u["st"] == 1 and (not az.has("sq") or _sq_ok(az["sq"], u_sq(q))):
						base.append(u["t"])
				if base.is_empty():
					return {}
				o["da"] = base
				for t in adj.size():
					for q in base:
						if dist_mossa(q, t) <= x:
							o["l"].append(t)
							break
				if not o["l"].any(func(t): return S["ct"][t][g] == 0):
					return {}
				return o
			"porte":
				o["m"] = "porta"
				for j in S["porte"].size():
					o["l"].append(j)
				return {} if o["l"].is_empty() else o
			"rinforza":
				o["m"] = "riserva"
				var visti := {}
				for k in p["riserva"]:
					var kk := chiave(k)
					if kk.ends_with("_ne") or visti.has(kk):
						continue
					if az.has("sq") and not _sq_ok(az["sq"], squadra(kk)):
						continue
					var pd: String = D["tipi"][kk]["ped"]
					if pd != "" and S["u"][pd].get("spento", 0):
						continue
					visti[kk] = true
					o["l"].append(kk)
				return {} if o["l"].is_empty() else o
			"ispira":
				o["m"] = "gioco"
				for k in p["gioco"]:
					if k == c or (az.has("sq") and not _sq_ok(az["sq"], squadra(chiave(k)))):
						continue
					o["l"].append(k)
				return {} if o["l"].is_empty() else o
	match a:
		"muovi", "infiltra", "esplora":
			if S["u"][b]["v"] != "":
				return {}
			o["m"] = "passi" if a == "esplora" else "meta"
			o["l"] = percorsi(b, da, x, a, schiera)
			if schiera:
				o["l"].append([])
		"guida":
			o["m"] = "meta"
			o["l"] = percorsi(S["u"][b]["v"], da, x, a)
		"dirigi":
			o["m"] = "dirigi"
			for q in S["u"]:
				var u: Dictionary = S["u"][q]
				if u["g"] == g and u["st"] == 1 and u["s"] == 0:
					for w in percorsi(q, u["t"], x, "muovi"):
						o["l"].append({"b": q, "p": w})
		"attacca", "sopprimi", "anticarro", "mitraglia":
			o["m"] = "bersaglio"
			o["l"] = bersagli(g, a, az, b, da)
			if az.has("r"):
				o["r"] = az["r"]
		"demolisci":
			o["m"] = "bersaglio"
			o["l"] = bersagli(g, a, az, b, da)
		"bombarda":
			if p["mira"] < 0:
				return {}
			var chi := in_tessera(p["mira"])
			if chi.is_empty():
				return {}
			for q in chi:
				var s := serve("bombarda", da, q)
				o["l"].append({"b": q, "o": "", "s": s, "d": x, "p": probabilita(x, s)})
		"punta":
			o["m"] = "tessera"
			for t in adj.size():
				if dist[da][t] >= 3 and dist[da][t] < 99 and t != p["mira"]:
					o["l"].append(t)
		"granata":
			o["m"] = "tessera"
			for t in adj.size():
				if dist[da][t] <= az["r"] and not _colpibili(g, t, true).is_empty():
					o["l"].append(t)
		"bomba":
			o["m"] = "tessera"
			for t in adj.size():
				if not _colpibili(g, t, true).is_empty():
					o["l"].append(t)
		"controlla":
			if not puo_controllare(g, da):
				return {}
			o["l"] = [da]
			return o
		"ricognizione":
			if p["mano"].filter(func(k): return chiave(k).ends_with("_ne")).is_empty():
				return {}
			return o
		"nascondi":
			if in_riserva(1 - g, sc["faz"][1 - g] + "_ne") == 0:
				return {}
			return o
		"comanda":
			if p["mazzo"].is_empty() and p["scarti"].is_empty():
				return {}
			return o
		"rinforza", "aereo":
			o["m"] = "riserva"
			var visti := {}
			for k in p["riserva"]:
				var kk := chiave(k)
				if kk.ends_with("_ne") or visti.has(kk):
					continue
				if az.has("sq") and squadra(kk) != az["sq"]:
					continue
				if a == "aereo" and not kk in ["it_ar", "it_aa"]:
					continue
				visti[kk] = true
				o["l"].append(kk)
		"ispira":
			o["m"] = "gioco"
			for k in p["gioco"]:
				if k == c or (az.has("sq") and squadra(chiave(k)) != az["sq"]):
					continue
				o["l"].append(k)
		"ripara":
			o["m"] = "unita"
			for v in S["v"]:
				var vv: Dictionary = S["v"][v]
				if vv["st"] == 1 and vv["t"] == da and vv["d"] > 0 and (S["u"][b]["v"] == v or (S["u"][b]["v"] == "" and vv["g"] == g)):
					o["l"].append(v)
		"naviga":
			o["m"] = "naviga"
			for t in adj[da]:
				o["l"].append(t)
			o["da"] = da
		"sorveglia":
			o["m"] = "sorveglia"
			for t in adj.size():
				if S["ct"][t][g] == 0:
					o["l"].append(t)
		"mina":
			o["m"] = "mina"
			if S["mine_ris"] > 0 and sc["mine"] == g:
				for t in adj[da]:
					o["l"].append([t, "u"])
					o["l"].append([t, "c"])
			for q in S["mine"].size():
				if S["mine"][q][0] == da or S["mine"][q][1] == da:
					o["l"].append([S["mine"][q][1] if S["mine"][q][0] == da else S["mine"][q][0], "via" + S["mine"][q][2]])
			o["da"] = da
	return {} if o["l"].is_empty() else o

# ============================================================================ Callisto: aiuti
func _sq_ok(sq, s: String) -> bool:
	return sq.has(s) if sq is Array else sq == s
func u_sq(b: String) -> String:
	return D["pedine"][b]["sq"]
## passi necessari per andare da a a b (senza porte chiuse); 99 se non si arriva
func dist_mossa(a: int, b: int) -> int:
	if a == b:
		return 0
	var d := {a: 0}
	var coda: Array = [a]
	while not coda.is_empty():
		var q: int = coda.pop_front()
		for j in adj[q]:
			if not d.has(j) and not porta_chiusa(q, j):
				d[j] = d[q] + 1
				if j == b:
					return d[j]
				coda.append(j)
	return 99
## personale amico, pronto, nello stesso spazio di un mezzo che può portarlo
func passeggeri(v: String) -> Array:
	var u: Dictionary = S["u"][v]
	if u["st"] != 1:
		return []
	var r: Array = []
	for q in S["u"]:
		var w: Dictionary = S["u"][q]
		if q != v and w["g"] == u["g"] and w["st"] == 1 and w["t"] == u["t"] and w["s"] == 0 and not corazzata(q):
			r.append(q)
	return r.slice(0, D["pedine"][v].get("tr", 0))
## azione dell'equipaggiamento dello spazio, se l'unità può usarla (personale, spazio controllato)
func az_equip(b: String) -> Dictionary:
	if not cal() or b == "" or corazzata(b) or S["u"][b]["st"] != 1:
		return {}
	var t: int = S["u"][b]["t"]
	var e: String = sc["tessere"][t].get("equip", "")
	if e == "" or S["ct"][t][S["u"][b]["g"]] != 2:
		return {}
	match e:
		"laser":
			return {"a": "attacca", "x": 2, "xv": 2 if sc["n"] == "7" else 0, "r": 2}
		"radio":
			return {"a": "dirigi", "x": 1}
		"porte":
			return {"a": "porte", "x": 1}
	return {}
## una struttura si può prendere di mira? (solo chi ha interesse a distruggerla)
func str_bersagliabile(g: int, t: int) -> bool:
	match S["str"][t]:
		"edificio", "capsula":
			return g == 1
		"comms":
			return g == (0 if sc["tessere"][t].get("area", 0) == 1 else 1)
	return S["str"][t] != ""
func _bersagli_cal(g: int, a: String, az: Dictionary, da: int) -> Array:
	var r: Array = []
	for q in S["u"]:
		var u: Dictionary = S["u"][q]
		if u["g"] == g or u["st"] != 1 or dist[da][u["t"]] >= 99:
			continue
		if az.has("r") and dist[da][u["t"]] > az["r"]:
			continue
		var n: int = az.get("xv", 0) if corazzata(q) else az["x"]
		if n <= 0 or (a == "sopprimi" and u["s"] == 1):
			continue
		var sv := serve(a, da, q)
		var f := facce(da, u["t"])
		r.append({"b": q, "o": "", "s": sv, "d": n, "f": f, "p": prob_f(n, sv, f)})
	if a == "attacca" and az.get("xv", 0) > 0:
		for t in adj.size():
			if S["str"][t] == "" or dist[da][t] >= 99 or (az.has("r") and dist[da][t] > az["r"]) or not str_bersagliabile(g, t):
				continue
			var sv: int = D["str_cal"][S["str"][t]][0] + dist[da][t]
			var f := facce(da, t)
			r.append({"b": "str", "o": str(t), "s": sv, "d": az["xv"], "f": f, "p": prob_f(az["xv"], sv, f)})
		for i in S["porte"].size():
			if S["porte"][i][0] == da or S["porte"][i][1] == da:
				var sv: int = D["str_cal"]["porta"][0]
				r.append({"b": "porta", "o": str(i), "s": sv, "d": az["xv"], "f": 10, "p": prob_f(az["xv"], sv, 10)})
	return r
func _bersagli_area(g: int, az: Dictionary, da: int, t: int) -> Array:
	var r: Array = []
	for q in S["u"]:
		var u: Dictionary = S["u"][q]
		if u["g"] != g and u["st"] == 1 and u["t"] == t:
			var n: int = az.get("xv", 0) if corazzata(q) else az["x"]
			if n > 0:
				r.append(q)
	return r

func puo_controllare(g: int, t: int) -> bool:
	if cal():
		return S["ct"][t][g] != 2 and not (S["ct"][t][1 - g] == 2 and not nemici_in(g, t).is_empty())
	if g == 1 and regola("it_no_controllo"):
		return false
	if S["ct"][t][g] == 0:
		return false
	if S["ct"][t][g] == 2:
		# radio (scenario 10 di Normandy): gli USA aumentano il valore della tessera
		return g == 0 and sc["tessere"][t].has("radio") and nemici_in(g, t).is_empty()
	var nem := not nemici_in(g, t).is_empty()
	if africa():
		return not (nem and S["ct"][t][1 - g] == 2)
	return not nem

## unità e veicoli in una tessera (non chi è a bordo)
func in_tessera(t: int) -> Array:
	var r: Array = []
	for b in S["u"]:
		if S["u"][b]["st"] == 1 and S["u"][b]["t"] == t and S["u"][b]["v"] == "":
			r.append(b)
	for v in S["v"]:
		if S["v"][v]["st"] == 1 and S["v"][v]["t"] == t:
			r.append(v)
	return r

func _colpibili(g: int, t: int, solo_nemici: bool) -> Array:
	return in_tessera(t).filter(func(b):
		if b.begins_with("v_"):
			return D["veicoli"][b]["dif"] > 0 and (not solo_nemici or S["v"][b]["g"] != g)
		return S["nasc"] != b and (not solo_nemici or S["u"][b]["g"] != g))

func bersagli(g: int, a: String, az: Dictionary, b: String, da: int) -> Array:
	var r: Array = []
	var x: int = az["x"]
	if a == "demolisci" and S["str"][da] != "" and g == 0:
		var s := serve(a, da, "str")
		r.append({"b": "str", "o": "", "s": s, "d": x, "p": probabilita(x, s)})
	if a != "anticarro" and a != "demolisci":
		for q in S["u"]:
			var u: Dictionary = S["u"][q]
			if u["g"] == g or u["st"] != 1 or u["v"] != "" or S["nasc"] == q:
				continue
			if az.has("r") and dist[da][u["t"]] > az["r"]:
				continue
			if a == "sopprimi" and u["s"] == 1:
				continue
			var s := serve(a, da, q)
			var n := dadi(a, x, b, da, q)
			r.append({"b": q, "o": "", "s": s, "d": n, "p": probabilita(n, s)})
	for v in S["v"]:
		var vv: Dictionary = S["v"][v]
		if vv["g"] == g or vv["st"] != 1:
			continue
		if a != "anticarro" and a != "demolisci" and D["veicoli"][v]["dif"] == 0:
			continue
		if az.has("r") and dist[da][vv["t"]] > az["r"]:
			continue
		if a == "demolisci" and vv["t"] != da:
			continue
		var s := serve(a, da, v)
		var n := dadi(a, x, b, da, v)
		var chi := a_bordo(v)
		if a == "sopprimi":
			chi = chi.filter(func(q): return S["u"][q]["s"] == 0)
			if chi.is_empty():
				continue
		if chi.is_empty():
			chi = [""]
		for q in chi:
			r.append({"b": v, "o": q, "s": s, "d": n, "p": probabilita(n, s)})
	return r

# ============================================================================ movimento
func _passo_lecito(b: String, da: int, a: int, modo: String, g: int) -> bool:
	if cal():
		if porta_chiusa(da, a):
			return false
		if corazzata(b) and (sc["tessere"][a].get("imp", 0) == 1 or S["str"][a] == "trappola"):
			return false
		return modo == "esplora" or S["ct"][a][g] > 0
	if b.begins_with("v_"):
		if accidentata(a) or S["ct"][a][g] == 0:
			return false
		return not bloccato(b, da)
	return modo != "muovi" or S["ct"][a][g] > 0

## un blocco stradale impedisce ai veicoli LRDG di lasciare la tessera
func bloccato(v: String, t: int) -> bool:
	return S["str"][t].begins_with("blocco") and S["v"][v]["g"] == 0

func puo_fuggire(b: String, t: int, g: int) -> bool:
	if cal():
		return sc["tessere"][t].get("uscita", 0) == 1 and corazzata(b) and g == 1 and regola("mech_spenti")
	if not sc["tessere"][t].has("fuga"):
		return false
	var vei := b.begins_with("v_")
	if vei and bloccato(b, t):
		return false
	var ob: Dictionary = sc["ob"][g]
	for o in (ob["l"] if ob["t"] == "tutte" else [ob]):
		if o["t"] != "fuga":
			continue
		if o.has("n"):
			return true
		if o.has("veicoli") and vei:
			return true
		if o.has("tutti"):
			if vei:
				if a_bordo(b).any(func(q): return o["tutti"].has(q)):
					return true
			elif o["tutti"].has(b) and not o.has("bordo"):
				return true
	return false

func mina_fra(a: int, b: int, g: int) -> int:
	for i in S["mine"].size():
		var m: Array = S["mine"][i]
		if m[3] != g and ((m[0] == a and m[1] == b) or (m[0] == b and m[1] == a)):
			return i
	return -1

func percorsi(b: String, da: int, x: int, modo: String, schiera := false) -> Array:
	var vei := b.begins_with("v_")
	var g: int = S["v"][b]["g"] if vei else S["u"][b]["g"]
	var tutti: Array = []
	var fronte: Array = [[]]
	for passo in x:
		var nuovo: Array = []
		for w in fronte:
			var qui: int = da if w.is_empty() else w[-1]
			if not w.is_empty() and duna(qui):
				continue
			if puo_fuggire(b, qui, g):
				tutti.append(w + [-1])
			for t in adj[qui]:
				if t == da or w.has(t) or not _passo_lecito(b, qui, t, modo, g):
					continue
				nuovo.append(w + [t])
		tutti.append_array(nuovo)
		fronte = nuovo
	if modo == "esplora":
		return tutti
	# per gli altri movimenti basta un percorso per meta: quello con meno mine, poi il più corto
	var meglio := {}
	for w in tutti:
		var mine := 0
		var qui := da
		for t in w:
			if t >= 0 and _mina_attiva(qui, t, g, vei):
				mine += 1
			qui = t
		var costo: int = mine * 10 + w.size()
		if not meglio.has(w[-1]) or costo < meglio[w[-1]][0]:
			meglio[w[-1]] = [costo, w]
	return meglio.values().map(func(q): return q[1])

func _mina_attiva(a: int, b: int, g: int, vei: bool) -> bool:
	var i := mina_fra(a, b, g)
	return i >= 0 and S["mine"][i][2] == ("c" if vei else "u")

func duna(t: int) -> bool:
	return regola("dune") and sc["regole"]["dune"].has(sc["tessere"][t]["id"])

func _nebbia(g: int, n: int) -> int:
	var p: Dictionary = S["p"][g]
	var k: int = TI[sc["faz"][g] + "_ne"]
	var prese := 0
	for i in n:
		var c := -1
		for q in p["riserva"]:
			if q >> 4 == k:
				c = q
				break
		if c < 0:
			break
		p["riserva"].erase(c)
		p["scarti"].append(c)
		prese += 1
	if prese > 0:
		_e({"e": "nebbia", "g": g, "n": prese})
	return prese

func _esplora(g: int, t: int) -> bool:
	if S["ct"][t][g] > 0:
		return false
	S["ct"][t][g] = 1
	_e({"e": "esplora", "g": g, "t": t})
	_nebbia(g, 1)
	return true

func _muovi(b: String, via: Array, modo: String, con: Array = []) -> void:
	var vei := b.begins_with("v_")
	var o: Dictionary = S["v"][b] if vei else S["u"][b]
	var g: int = o["g"]
	if b.ends_with("_mo") and not via.is_empty():
		_togli_mira(g)
	for t in via:
		var qui: int = o["t"]
		if t < 0:
			_fuga(b)
			return
		o["t"] = t
		if vei:
			for q in a_bordo(b):
				S["u"][q]["t"] = t
		_e({"e": "muovi", "b": b, "da": qui, "a": t})
		if cal():
			for q in con:
				S["u"][q]["t"] = t
				_e({"e": "muovi", "b": q, "da": qui, "a": t})
			# Callisto 5: un'unità dei Breakers che lascia lo spazio del prigioniero lo porta con sé
			if regola("prigioniero") and g == 0 and not corazzata(b) and S["civ"][qui] == "prigioniero":
				S["civ"][qui] = ""
				S["civ"][t] = "prigioniero"
				_e({"e": "civile", "t": t, "da": qui})
		if modo == "esplora":
			_esplora(g, t)
		# mine: scattano in ordine, una alla volta
		var ferito := false
		while true:
			var i := -1
			for j in S["mine"].size():
				var m: Array = S["mine"][j]
				if m[3] != g and m[2] == ("c" if vei else "u") and ((m[0] == qui and m[1] == t) or (m[0] == t and m[1] == qui)):
					i = j
					break
			if i < 0 or (S["v"][b]["st"] if vei else S["u"][b]["st"]) != 1:
				break
			S["mine"].remove_at(i)
			var s: int = D["veicoli"][b]["cor"] if vei else D["pedine"][b]["dif"]
			var colpo := _tira("mina", 3, s, "", b, t)
			if colpo:
				ferito = true
				if vei:
					_colpisci_veicolo(b, _vittima(b), 1 - g)
				else:
					_ferisci(b)
		if ferito:
			_dico(g, "La mina ferma il movimento.")
			break
		if S["nasc"] != "" and not vei:
			_scopri(t)
		elif S["nasc"] != "":
			_scopri(t)
		if duna(t):
			break
	if not via.is_empty() and o["st"] == 1:
		_dico(g, "%s: %s fino a %s%s%s." % [nome_pedina(b), {"muovi": "si muove", "esplora": "esplora", "infiltra": "si infiltra", "guida": "avanza"}.get(modo, "si muove"), "lo spazio " if cal() else "", nome_tessera(o["t"]), (" con " + ", ".join(con.map(nome_pedina))) if not con.is_empty() else ""])

## il Guastatore nascosto si rivela se condivide la tessera con un nemico
func _scopri(t: int) -> void:
	var n: String = S["nasc"]
	if n != "" and S["u"][n]["t"] == t:
		var nem := in_tessera(t).any(func(b): return (S["v"][b]["g"] if b.begins_with("v_") else S["u"][b]["g"]) == 1)
		if nem:
			S["nasc"] = ""
			_dico(0, "Il Guastatore nascosto si rivela!")

func _togli_mira(g: int) -> void:
	if S["p"][g]["mira"] >= 0:
		S["p"][g]["mira"] = -1
		_e({"e": "mira", "g": g, "t": -1})

func _vittima(v: String) -> String:
	# chi ha posato la mina sceglie: colpisce chi è più vicino a cadere
	var m := ""
	var n := 99
	for q in a_bordo(v):
		if vita(q) < n:
			n = vita(q)
			m = q
	return m

func _fuga(b: String) -> void:
	var l: Array = [b]
	var g: int
	if b.begins_with("v_"):
		g = S["v"][b]["g"]
		l.append_array(a_bordo(b))
		S["v"][b]["st"] = 3
	else:
		g = S["u"][b]["g"]
	var p: Dictionary = S["p"][g]
	_e({"e": "fuga", "b": b, "t": S["v"][b]["t"] if b.begins_with("v_") else S["u"][b]["t"]})
	if cal():
		p["fuggite"].append(b)
		S["u"][b]["st"] = 3
		S["u"][b]["t"] = -1
		_togli_carte(g, b)
		_dico(g, "%s lascia il campo: in salvo!" % nome_pedina(b))
		return
	for q in l:
		p["fuggite"].append(q)
		if not q.begins_with("v_"):
			S["u"][q]["st"] = 3
			S["u"][q]["t"] = -1
			S["u"][q]["v"] = ""
			_togli_carte(g, q)
	if regola("fuga_nebbia"):
		_nebbia(g, l.size())
	_dico(g, "%s in salvo!" % ", ".join(l.map(nome_pedina)))

func _togli_carte(g: int, b: String) -> void:
	var ks: Array = tipi_unita(b) if cal() else [TI[b]]
	var p: Dictionary = S["p"][g]
	for z in ["mano", "scarti", "mazzo", "gioco", "riserva"]:
		p[z] = p[z].filter(func(c): return not ks.has(c >> 4))
	if not S["att"].is_empty() and ks.has(S["att"]["c"] >> 4):
		S["att"] = {}

# ============================================================================ combattimento
var _facce := 10
func _tira(az: String, n: int, valore: int, chi: String, b: String, t: int) -> bool:
	if forza >= 0:
		return forza == 1
	var l: Array = []
	var ok := false
	var f := _facce if cal() else 10
	for i in n:
		var d: int = fissi.pop_front() if not fissi.is_empty() else rng.randi_range(1, f)
		l.append(d if cal() else d % 10)
		if (d == 10 and not cal()) or d >= valore:
			ok = true
	_e({"e": "dadi", "az": az, "d": l, "s": valore, "ok": ok, "chi": chi, "b": b, "t": t, "g": S["turno"], "f": f})
	return ok

## un'unità subisce una perdita: si toglie una sua carta, o la pedina se non ne ha più
func _ferisci(b: String) -> void:
	if cal():
		_ferisci_cal(b)
		return
	var u: Dictionary = S["u"][b]
	var g: int = u["g"]
	var p: Dictionary = S["p"][g]
	var k: int = TI[b]
	var zone := ["gioco", "mano", "scarti", "mazzo"] if S["turno"] == g else ["mano", "scarti", "mazzo"]
	if solo(g):
		zone.append("riserva")     # il BOT perde le carte anche dai mazzetti di rinforzo
	p["perdite"] += 0 if africa() else 1
	for z in zone:
		for c in p[z]:
			if c >> 4 == k:
				p[z].erase(c)
				p["elim"].append(c)
				if z == "mazzo":
					_mescola(p["mazzo"])
				_e({"e": "ferita", "b": b, "c": c, "t": u["t"], "z": z})
				_dico(g, "%s: perde %s (%s)." % [nome_pedina(b), nome_soldato(c), {"mano": "dalla mano", "scarti": "dagli scarti", "mazzo": "dal mazzo", "gioco": "dalle carte giocate", "riserva": "dalla riserva"}[z]])
				return
	# nessuna carta: la pedina lascia il campo
	_e({"e": "eliminata", "b": b, "t": u["t"]})
	if b.ends_with("_mo"):
		_togli_mira(g)
	u["s"] = 0
	u["v"] = ""
	u["t"] = -1
	if africa():
		u["st"] = 2
		p["perdite"] += 1
		S["p"][1 - g]["neut"].append(b)
		_togli_carte(g, b)
		_dico(g, "%s è fuori combattimento!" % nome_pedina(b))
	else:
		u["st"] = 0
		p["perdite"] -= 1
		_dico(g, "%s: unità annientata, la pedina lascia il campo." % nome_pedina(b))
	if S["nasc"] == b:
		S["nasc"] = ""

## Callisto: la carta si toglie dalla mano, poi dal mazzo, poi dagli scarti; senza carte l'unità è neutralizzata
func _ferisci_cal(b: String) -> void:
	var u: Dictionary = S["u"][b]
	var g: int = u["g"]
	var p: Dictionary = S["p"][g]
	var ks := tipi_unita(b)
	# di un mech si perde prima il navigatore, poi l'artigliere, il comandante per ultimo
	var ordine := ks.duplicate()
	ordine.sort_custom(func(x, y): return "nac".find(TL[x].substr(3, 1)) < "nac".find(TL[y].substr(3, 1)))
	p["perdite"] += 1
	for z in ["mano", "mazzo", "scarti"]:
		for k in ordine:
			for c in p[z]:
				if c >> 4 == k:
					p[z].erase(c)
					p["elim"].append(c)
					if z == "mazzo":
						_mescola(p["mazzo"])
					_e({"e": "ferita", "b": b, "c": c, "t": u["t"], "z": z})
					_dico(g, "%s: perde %s (%s)." % [nome_pedina(b), nome_soldato(c), {"mano": "dalla mano", "scarti": "dagli scarti", "mazzo": "dal mazzo"}[z]])
					return
	p["perdite"] -= 1
	_e({"e": "eliminata", "b": b, "t": u["t"]})
	u["st"] = 2
	u["s"] = 0
	u["t"] = -1
	p["perdite"] += 1
	S["p"][1 - g]["neut"].append(b)
	_togli_carte(g, b)
	_dico(g, "%s è neutralizzato!" % nome_pedina(b))

## Callisto: attacco contro un'unità, una struttura o una porta
func _attacco_cal(g: int, a: String, az: Dictionary, b: String, da: int, q: String, o: String) -> void:
	var nome_a: String = nome_pedina(b) if b != "" else NOMI_AZ[a]
	if q == "str" or q == "porta":
		var t := int(o) if q == "str" else da
		var sv: int = (D["str_cal"][S["str"][t]][0] + dist[da][t]) if q == "str" else D["str_cal"]["porta"][0]
		_facce = facce(da, t) if q == "str" else 10
		var ok := _tira(a, az.get("xv", 0), sv, b, q, t)
		var nome: String = NOMI_STR_C.get(S["str"][t], "Struttura") if q == "str" else "Porta"
		_dico(g, "%s contro %s: d%d, servono %d o più, %s." % [nome_a, nome.to_lower(), _facce, sv, "colpito" if ok else "mancato"])
		if ok:
			if q == "porta":
				var pp: Array = S["porte"][int(o)]
				S["porte"].remove_at(int(o))
				_e({"e": "porta", "t": pp[0], "u": pp[1]})
				_dico(g, "La porta è abbattuta.")
			else:
				_distruggi(g, t)
		return
	var t := pos(q)
	var n: int = az.get("xv", 0) if corazzata(q) else az["x"]
	var sv := serve(a, da, q)
	_facce = facce(da, t)
	var ok := _tira(a, n, sv, b, q, t)
	_dico(g, "%s, %s contro %s: d%d, servono %d o più, %s." % [nome_a, (NOMI_AZ[a] as String).to_lower(), nome_pedina(q), _facce, sv, "colpito" if ok else "mancato"])
	if not ok:
		return
	if a == "sopprimi":
		S["u"][q]["s"] = 1
		_e({"e": "soppressa", "b": q, "t": t})
		return
	_ferisci(q)
	if a == "impulso" and S["u"][q]["st"] == 1:
		_spingi(g, q)

## Impulso: il bersaglio viene spinto in uno spazio vicino esplorato o controllato dal suo esercito
func _spingi(g: int, q: String) -> void:
	var u: Dictionary = S["u"][q]
	var da: int = u["t"]
	var meglio := -1
	var mv := 999.0
	for t in adj[da]:
		if porta_chiusa(da, t) or S["ct"][t][u["g"]] == 0:
			continue
		if corazzata(q) and (sc["tessere"][t].get("imp", 0) == 1 or S["str"][t] == "trappola"):
			continue
		var v: float = copertura(t, -1) * 3 + sc["tessere"][t].get("el", 0) * 2 - S["ob"][t] + rng.randf() * 0.5
		if v < mv:
			mv = v
			meglio = t
	if meglio < 0:
		return
	u["t"] = meglio
	if u["s"] == 1:
		u["s"] = 0
	_e({"e": "muovi", "b": q, "da": da, "a": meglio})
	_dico(g, "L'impulso scaraventa %s nello spazio %s." % [nome_pedina(q), nome_tessera(meglio)])

func _distruggi(g: int, t: int) -> void:
	var k: String = S["str"][t]
	S["str"][t] = ""
	S["p"][g]["dist"][k] = S["p"][g]["dist"].get(k, 0) + 1
	if k == "bunker":
		S["ob"][t] = maxi(0, S["ob"][t] - 1)
	_e({"e": "demolita", "t": t, "g": g})
	_dico(g, "%s distrutto!" % NOMI_STR_C.get(k, "Struttura"))
	# Callisto 8: cadute le comunicazioni, le truppe dall'altra parte restano isolate
	if k == "comms" and regola("comms"):
		var area: int = sc["tessere"][t].get("area", 0)
		var chi := 1 if area == 1 else 0
		var n := 0
		for q in S["u"]:
			var u: Dictionary = S["u"][q]
			if u["g"] == chi and u["st"] == 1 and sc["tessere"][u["t"]].get("area", 0) != area and u["s"] == 0:
				u["s"] = 1
				n += 1
				_e({"e": "soppressa", "b": q, "t": u["t"]})
		_dico(g, "Comunicazioni interrotte: %d unità %s soppresse." % [n, faz(chi)])

func _colpisci_veicolo(v: String, o: String, att: int) -> void:
	var vv: Dictionary = S["v"][v]
	if o != "":
		_ferisci(o)
	vv["d"] += 1
	_e({"e": "danno", "b": v, "t": vv["t"], "d": vv["d"]})
	if vv["d"] >= INTEGRITA:
		for q in a_bordo(v):
			S["u"][q]["v"] = ""
		vv["st"] = 2
		_e({"e": "distrutto", "b": v, "t": vv["t"]})
		S["p"][1 - vv["g"]]["neut"].append(v)
		if vv["ob"] > 0 and vv["g"] == 1:
			S["p"][0]["punti"] += vv["ob"]
		_dico(vv["g"], "%s distrutto!" % nome_pedina(v))
	elif vv["d"] == CRITICO:
		_dico(vv["g"], "%s fuori uso (%d danni)." % [nome_pedina(v), vv["d"]])
	else:
		_dico(vv["g"], "%s: %d danni." % [nome_pedina(v), vv["d"]])

func _attacco(g: int, a: String, n: int, b: String, da: int, q: String, o: String) -> void:
	var s := serve(a, da, q)
	var chi := b if b != "" else ""
	var t := da if q == "str" else pos(q)
	var ok := _tira(a, n, s, chi, q, t)
	var nome: String = "la struttura" if q == "str" else nome_pedina(q)
	_dico(g, "%s, %s contro %s: servono %s, %s." % [nome_pedina(b) if b != "" else NOMI_AZ[a], (NOMI_AZ[a] as String).to_lower(), nome, "0" if s >= 10 else "%d o più" % s, "colpito" if ok else "mancato"])
	if not ok:
		return
	if q == "str":
		var pt: int = D["strutture"][S["str"][da]][1]
		S["str"][da] = ""
		S["p"][g]["punti"] += pt
		_e({"e": "demolita", "t": da, "g": g})
		_dico(g, "Struttura distrutta%s!" % ((": %d punt%s" % [pt, "o" if pt == 1 else "i"]) if pt > 0 else ""))
	elif a == "sopprimi":
		var w := o if o != "" else q
		S["u"][w]["s"] = 1
		_e({"e": "soppressa", "b": w, "t": t})
	elif q.begins_with("v_"):
		_colpisci_veicolo(q, o, g)
	else:
		_ferisci(q)

# ============================================================================ esecuzione degli ordini
## esegue un ordine; restituisce gli eventi, o un elenco vuoto se l'ordine non è lecito
func esegui(cmd: Dictionary) -> Array:
	ev = []
	var ok := false
	match cmd.get("t", ""):
		"ini":
			ok = _cmd_iniziativa(int(cmd["g"]), int(cmd["c"]))
		"az":
			ok = _cmd_azione(int(cmd["c"]), int(cmd["i"]), cmd.get("x"))
		"ispira2":
			ok = _cmd_ispira2(int(cmd["c"]))
		"vei":
			ok = _cmd_veicolo(int(cmd["c"]), str(cmd["m"]), str(cmd.get("v", "")), int(cmd.get("p", 0)))
		"fine":
			if S["fase"] == "turno":
				_fine_turno()
				ok = true
		"posa":
			ok = _cmd_posa(cmd)
		"resa":
			if S["fase"] != "fine":
				_vince(1 - int(cmd["g"]), "%s si arrende." % faz(int(cmd["g"])))
				ok = true
		"tregua":
			if S["fase"] != "fine" and S["round"] >= 30:
				_ai_punti("Tregua dopo %d round." % S["round"])
				ok = true
	if not ok:
		return []
	if S["fase"] != "fine":
		controlla_fine()
	if ev.is_empty():
		ev.append({"e": "niente"})
	return ev

func _cmd_iniziativa(g: int, c: int) -> bool:
	if S["fase"] != "iniziativa" or S["scelta"][g] != -1 or not S["p"][g]["mano"].has(c):
		return false
	S["scelta"][g] = c
	_e({"e": "scelta", "g": g})
	if not S["scelta"].has(-1):
		_risolvi_iniziativa()
	return true

## opzioni per la posa iniziale (Guastatore nascosto, campo minato di Barce)
func opzioni_posa() -> Array:
	var r: Array = []
	if S["fase"] != "posa":
		return r
	if S["turno"] == 0:
		for t in S["ct"].size():
			if S["ct"][t][0] > 0:
				r.append({"t": "posa", "x": t})
	else:
		var visti := {}
		for t in sc["regole"]["posa_mine"]:
			for q in adj[t]:
				var k := mini(t, q) * 100 + maxi(t, q)
				if visti.has(k):
					continue
				visti[k] = true
				for z in ["u", "c"]:
					if S["posa"][z] > 0:
						r.append({"t": "posa", "x": t, "y": q, "z": z})
	return r

func _cmd_posa(cmd: Dictionary) -> bool:
	if S["fase"] != "posa":
		return false
	var lec := opzioni_posa().any(func(o): return o["x"] == int(cmd["x"]) and o.get("y", -1) == int(cmd.get("y", -1)) and o.get("z", "") == cmd.get("z", ""))
	if not lec:
		return false
	if S["turno"] == 0:
		S["u"][S["nasc"]]["t"] = int(cmd["x"])
		S["u"][S["nasc"]]["st"] = 1
		S["u"][S["nasc"]]["v"] = ""
		_dico(0, "Il Guastatore si nasconde in attesa del convoglio.")
		_inizio_round()
		return true
	S["mine"].append([int(cmd["x"]), int(cmd["y"]), cmd["z"], 1])
	S["posa"][cmd["z"]] -= 1
	S["mine_ris"] = maxi(0, S["mine_ris"] - 1)
	_e({"e": "mina", "t": int(cmd["x"])})
	if S["posa"]["u"] + S["posa"]["c"] == 0:
		S.erase("posa")
		_inizio_round()
	return true

## salire, scendere, spostarsi nel veicolo: gratis, una volta per carta giocata
func opzioni_veicolo(g: int, c: int) -> Array:
	var r: Array = []
	if not africa() or S["fase"] != "turno" or S["turno"] != g or S["v"].is_empty():
		return r
	var b: String = tipo_di(c)["ped"]
	if b == "" or S["u"][b]["st"] != 1:
		return r
	var a: Dictionary = S["att"]
	var gia: bool = not a.is_empty() and a["c"] == c
	if gia:
		if a["libero"] and not solo(g):
			return r
	elif not S["p"][g]["mano"].has(c) or S["u"][b]["s"] == 1:
		return r
	var u: Dictionary = S["u"][b]
	if u["v"] != "":
		r.append({"m": "scendi", "v": u["v"], "p": 0})
		var e := equipaggio(u["v"])
		for i in 3:
			if e[i] == "":
				r.append({"m": "sposta", "v": u["v"], "p": i})
	else:
		for v in S["v"]:
			var vv: Dictionary = S["v"][v]
			if vv["st"] != 1 or vv["t"] != u["t"]:
				continue
			var e := equipaggio(v)
			if e.any(func(q): return q != "" and S["u"][q]["g"] != g):
				continue
			for i in 3:
				if e[i] == "":
					r.append({"m": "sali", "v": v, "p": i})
	return r

func _cmd_veicolo(c: int, m: String, v: String, posto: int) -> bool:
	var g: int = S["turno"]
	if g < 0:
		return false
	var lec := opzioni_veicolo(g, c).any(func(o): return o["m"] == m and (m == "scendi" or (o["v"] == v and o["p"] == posto)))
	if not lec:
		return false
	var b: String = tipo_di(c)["ped"]
	var u: Dictionary = S["u"][b]
	if S["att"].is_empty() or S["att"]["c"] != c:
		S["p"][g]["mano"].erase(c)
		S["p"][g]["gioco"].append(c)
		S["att"] = {"c": c, "fatto": false, "libero": true}
		_e({"e": "gioca", "g": g, "c": c, "a": m})
	else:
		S["att"]["libero"] = true
	match m:
		"scendi":
			v = u["v"]
			u["v"] = ""
			_dico(g, "%s scende da %s." % [nome_pedina(b), nome_pedina(v)])
		"sposta":
			u["p"] = posto
			_dico(g, "%s cambia posto." % nome_pedina(b))
		"sali":
			u["v"] = v
			u["p"] = posto
			S["v"][v]["g"] = g
			_dico(g, "%s sale su %s." % [nome_pedina(b), nome_pedina(v)])
			if S["nasc"] == b:
				S["nasc"] = ""
	_e({"e": "veicolo", "b": b, "v": v, "t": u["t"]})
	return true

func _cmd_azione(c: int, i: int, x) -> bool:
	var g: int = S["turno"]
	if g < 0 or not _giocabile(g, c):
		return false
	var p: Dictionary = S["p"][g]
	var o := {}
	if muto:
		var az := azione(c, i)
		o = {"i": i, "a": az.get("a", ""), "x": az.get("x", 0)}
	else:
		for q in opzioni_carta(g, c):
			if q["i"] == i:
				o = q
				break
		if o.is_empty() or not _scelta_lecita(g, o, x):
			return false
	var t := tipo_di(c)
	var b: String = t["ped"]
	# al riparo: la carta torna nella riserva
	if i == RIPARO:
		p["mano"].erase(c)
		p["riserva"].append(c)
		S["att"] = {}
		_e({"e": "riparo", "g": g, "c": c})
		_dico(g, "%s si mette al riparo." % t["nome"])
		return true
	var libero := false
	if S.get("isp", []).has(c):
		S["isp"].erase(c)          # carta ispirata del BOT: resta e si gioca di nuovo
	elif p["mano"].has(c):
		p["mano"].erase(c)
		p["gioco"].append(c)
	else:
		libero = S["att"]["libero"]
	S["att"] = {}
	_e({"e": "gioca", "g": g, "c": c, "a": o["a"]})
	if i == RIPRENDI:
		S["u"][b]["s"] = 0
		_e({"e": "ripresa", "b": b, "t": S["u"][b]["t"]})
		_dico(g, "%s si riprende." % nome_pedina(b))
		return true
	# schieramento dal punto d'ingresso
	if b != "" and S["u"][b]["st"] == 0:
		S["u"][b]["st"] = 1
		S["u"][b]["t"] = ingresso(b)
		S["u"][b]["s"] = 0
		_e({"e": "schiera", "b": b, "t": S["u"][b]["t"]})
		_dico(g, "%s entra in campo." % nome_pedina(b))
	var da := pos(b) if b != "" else -1
	if i == SCAMBIA:
		var q: String = x
		var pp: int = S["u"][b]["p"]
		S["u"][b]["p"] = S["u"][q]["p"]
		S["u"][q]["p"] = pp
		_e({"e": "veicolo", "b": b, "v": S["u"][b]["v"], "t": da})
		_dico(g, "%s e %s si scambiano di posto." % [nome_pedina(b), nome_pedina(q)])
		return true
	_risolvi(g, c, o, x, b, da)
	if africa() and b != "" and not S["v"].is_empty() and S["u"][b]["st"] == 1 and p["gioco"].has(c):
		S["att"] = {"c": c, "fatto": true, "libero": libero}
	return true

## la scelta (x) è fra quelle permesse?
func _scelta_lecita(_g: int, o: Dictionary, x) -> bool:
	match o["m"]:
		"no":
			return true
		"passi", "meta":
			return x is Array and o["l"].has(interi(x))
		"dirigi":
			return x is Dictionary and o["l"].any(func(q): return q["b"] == x["b"] and q["p"] == interi(x["p"]))
		"bersaglio":
			return x is Dictionary and o["l"].any(func(q): return q["b"] == x["b"] and q["o"] == x.get("o", ""))
		"tessera":
			return o["l"].has(int(x))
		"unita":
			return o["l"].has(x)
		"riserva":
			if not x is Array or x.is_empty() or x.size() > o["x"]:
				return false
			var conta := {}
			for k in x:
				if not o["l"].has(k):
					return false
				conta[k] = conta.get(k, 0) + 1
			for k in conta:
				if conta[k] > in_riserva(S["turno"], k):
					return false
			return true
		"gioco":
			if not x is Array or x.is_empty() or x.size() > o["x"]:
				return false
			interi(x)
			return x.all(func(k): return o["l"].has(k)) and x.size() == _unici(x)
		"naviga":
			if not x is Array or x.is_empty() or x.size() > o["x"]:
				return false
			interi(x)
			for i in x.size():
				if not (adj[o["da"]].has(x[i]) or x.slice(0, i).any(func(k): return adj[k].has(x[i]))):
					return false
			return x.size() == _unici(x)
		"sorveglia":
			if not x is Array or x.is_empty() or x.size() > o["x"]:
				return false
			interi(x)
			return x.all(func(k): return o["l"].has(k)) and x.size() == _unici(x)
		"mina":
			return x is Array and x.size() == 2 and o["l"].has(interi(x))
		"porta":
			return o["l"].has(int(x))
		"traccia":
			if not x is Array or x.is_empty() or x.size() > o["x"]:
				return false
			interi(x)
			if x.size() != _unici(x) or not x.all(func(k): return o["l"].has(k)):
				return false
			# spazi uniti fra loro, almeno uno vicino a un'unità della squadra
			for i in range(1, x.size()):
				if not x.slice(0, i).any(func(k): return adj[k].has(x[i])):
					return false
			return x.any(func(k): return o["da"].any(func(q): return q == k or adj[q].has(k)))
	return false

func _unici(a: Array) -> int:
	var d := {}
	for k in a:
		d[k] = 1
	return d.size()

func _risolvi(g: int, c: int, o: Dictionary, x, b: String, da: int) -> void:
	var p: Dictionary = S["p"][g]
	var a: String = o["a"]
	var n: int = o["x"]
	if cal():
		var az := azione(c, o["i"])
		match a:
			"attacca", "sopprimi", "impulso":
				if az.get("area", 0) == 1:
					var t := int(x)
					_e({"e": "bomba", "t": t})
					for q in _bersagli_area(g, az, da, t):
						if S["u"][q]["st"] == 1 and S["u"][q]["t"] == t:
							_attacco_cal(g, a, az, b, da, q, "")
				else:
					_attacco_cal(g, a, az, b, da, x["b"], x.get("o", ""))
				return
			"muovi", "esplora":
				var con: Array = passeggeri(b) if o["i"] >= TRASP else []
				_muovi(b, x, a, con)
				return
			"traccia":
				for t in x:
					_esplora(g, t)
				_dico(g, "Traccia: %s." % ", ".join(x.map(func(t): return "spazio " + nome_tessera(t))))
				return
			"porte":
				var pp: Array = S["porte"][int(x)]
				S["porte"].remove_at(int(x))
				_e({"e": "porta", "t": pp[0], "u": pp[1]})
				_dico(g, "Porta aperta fra gli spazi %s e %s." % [nome_tessera(pp[0]), nome_tessera(pp[1])])
				return
			"controlla":
				S["ct"][da][g] = 2
				if S["ct"][da][1 - g] == 2:
					S["ct"][da][1 - g] = 1
				_e({"e": "controllo", "g": g, "t": da})
				_dico(g, "%s prende il controllo dello spazio %s." % [faz(g), nome_tessera(da)])
				# Callisto 3: i civili sono in salvo quando i Breakers controllano il loro spazio
				if regola("civili") and g == 0 and S["civ"][da] == "civile":
					S["civ"][da] = ""
					p["salvi"] += 1
					_e({"e": "civile", "t": -1, "da": da})
					_dico(g, "Civili in salvo: %d." % p["salvi"])
				# Callisto 6: la LFA riaccende i mech dello spazio che controlla
				if g == 1:
					for q in S["u"]:
						var u: Dictionary = S["u"][q]
						if u["st"] == 1 and u["t"] == da and u.get("spento", 0):
							u.erase("spento")
							u["s"] = 0
							_e({"e": "ripresa", "b": q, "t": da})
							_dico(g, "%s si riaccende!" % nome_pedina(q))
				return
	match a:
		"muovi", "infiltra", "esplora":
			_muovi(b, x, a)
		"guida":
			_muovi(S["u"][b]["v"], x, a)
		"dirigi":
			_muovi(x["b"], x["p"], "muovi")
		"attacca", "sopprimi", "anticarro", "mitraglia", "demolisci":
			_attacco(g, a, dadi(a, n, b, da, "" if x["b"] == "str" else x["b"]), b, da, x["b"], x.get("o", ""))
		"bombarda":
			var t: int = p["mira"]
			_e({"e": "bomba", "t": t})
			for q in in_tessera(t):
				_attacco(g, a, n, b, da, q, "")
		"granata", "bomba":
			var t := int(x)
			_e({"e": "bomba", "t": t})
			for q in _colpibili(g, t, a == "granata"):
				if pos(q) == t:
					_attacco(g, a, n, b, da, q, _vittima(q) if q.begins_with("v_") else "")
		"punta":
			p["mira"] = int(x)
			_e({"e": "mira", "g": g, "t": int(x)})
			_dico(g, "Il Mortaio punta la tessera %s." % nome_tessera(int(x)))
		"controlla":
			if S["ct"][da][g] == 2:
				S["ob"][da] += 1
				_dico(g, "Informazioni trasmesse: la tessera %s vale ora %d." % [nome_tessera(da), S["ob"][da]])
			else:
				S["ct"][da][g] = 2
				if S["ct"][da][1 - g] == 2:
					S["ct"][da][1 - g] = 1
				_dico(g, "%s prende il controllo di %s." % [faz(g), nome_tessera(da)])
			_e({"e": "controllo", "g": g, "t": da})
		"ricognizione":
			for k in p["mano"]:
				if chiave(k).ends_with("_ne"):
					p["mano"].erase(k)
					p["elim"].append(k)
					break
			_dico(g, "Ricognizione: una Nebbia di Guerra in meno.")
			_pesca(g, 1)
		"nascondi":
			_nebbia(1 - g, 1)
			_dico(g, "Manovra diversiva: Nebbia di Guerra negli scarti di %s." % faz(1 - g))
		"comanda":
			var k := _pesca(g, n)
			_dico(g, "Comanda: pesca %d carte." % k)
		"rinforza", "aereo":
			var nomi: Array = []
			for k in x:
				for q in p["riserva"]:
					if q >> 4 == TI[k]:
						p["riserva"].erase(q)
						p["mano" if a == "aereo" else "scarti"].append(q)
						nomi.append(_nome_carta(q))
						break
			_e({"e": "rinforza", "g": g, "n": nomi.size()})
			_dico(g, "%s: %s." % [NOMI_AZ[a], ", ".join(nomi)])
		"ispira":
			for k in x:
				p["gioco"].erase(k)
				p["mano"].append(k)
				_dico(g, "Ispira: %s torna in mano." % _nome_carta(k))
			_e({"e": "ispira", "g": g})
		"ripara":
			var v: Dictionary = S["v"][x]
			v["d"] -= 1
			_e({"e": "riparato", "b": x, "t": v["t"]})
			_dico(g, "%s riparato (%d danni)." % [nome_pedina(x), v["d"]])
		"naviga", "sorveglia":
			for t in x:
				_esplora(g, t)
			_dico(g, "%s: %s." % [NOMI_AZ[a], ", ".join(x.map(nome_tessera))])
		"mina":
			if (x[1] as String).begins_with("via"):
				for i in S["mine"].size():
					var m: Array = S["mine"][i]
					if "via" + m[2] == x[1] and ((m[0] == da and m[1] == x[0]) or (m[1] == da and m[0] == x[0])):
						S["mine"].remove_at(i)
						break
				_dico(g, "Mina rimossa.")
			else:
				S["mine"].append([da, x[0], x[1], g])
				S["mine_ris"] -= 1
				_dico(g, "Mina %s posata fra %s e %s." % ["antiuomo" if x[1] == "u" else "anticarro", nome_tessera(da), nome_tessera(x[0])])
			_e({"e": "mina", "t": da})

func _nome_carta(c: int) -> String:
	var t := tipo_di(c)
	return t["nome"] + (" " + t["sq"] if t["sq"] != "" else "")

# ============================================================================ fine della partita
func _obiettivi(g: int) -> Array:
	var o: Dictionary = sc["ob"][g]
	return o["l"] if o["t"] == "tutte" else [o]

func bloccata(g: int) -> bool:
	for s in "abc":
		var k: String = sc["faz"][g] + "_fu" + s
		if S["u"].has(k) and S["u"][k]["st"] == 1:
			return false
	return true

func raggiunto(g: int, o: Dictionary) -> bool:
	var neut: Array = S["p"][g]["neut"]
	var fug: Array = S["p"][g]["fuggite"]
	if cal():
		match o["t"]:
			"una":
				return o["l"].any(func(q): return raggiunto(g, q))
			"neutralizza":
				return (neut.filter(func(b): return corazzata(b)).size() if o.has("mech") else neut.size()) >= o["n"]
			"fuga":
				return fug.size() >= o["n"]
			"civili":
				return S["p"][g]["salvi"] >= o["n"]
			"distruggi":
				return S["p"][g]["dist"].get(o["s"], 0) >= o["n"]
			"pv":
				return neut.size() + punti(g) >= o["n"]
			"prigioniero":
				for t in adj.size():
					if S["civ"][t] == "prigioniero" and S["str"][t] == "capsula":
						return true
				return false
	match o["t"]:
		"punti":
			return punti(g) >= o["n"]
		"blocca":
			return bloccata(1 - g)
		"neutralizza":
			if o.get("n", 0) == 99:
				return not _vivi(1 - g) and not S["v"].values().any(func(v): return v["g"] != g and v["st"] == 1)
			if o.has("n"):
				return neut.size() >= o["n"]
			if o.has("tutti") and not o["tutti"].all(func(b): return neut.has(b)):
				return false
			return not o.has("uno") or o["uno"].any(func(b): return neut.has(b))
		"fuga":
			if o.has("veicoli"):
				return fug.filter(func(b): return b.begins_with("v_")).size() >= o["veicoli"]
			if o.has("n"):
				return fug.size() >= o["n"]
			return o["tutti"].all(func(b): return fug.has(b))
		"ruote":
			var vv: Array = S["v"].values().filter(func(v): return v["g"] != g)
			var iniz: Array = sc["veicoli"].filter(func(v): return v["g"] != g).map(func(v): return S["v"][v["id"]])
			if iniz.all(func(v): return v["st"] == 2):
				return true
			return vv.all(func(v): return v["st"] == 2 or v["d"] >= CRITICO) and iniz.all(func(v): return v["st"] == 2 or v["d"] >= CRITICO) and o["soldati"].all(func(b): return neut.has(b))
		"fuori_uso":
			return o["tutti"].all(func(b): return S["v"][b]["st"] == 2 or S["v"][b]["d"] >= CRITICO)
		"senza_ruote":
			for v in S["v"]:
				if S["v"][v]["st"] == 1 and not a_bordo(v).any(func(b): return S["u"][b]["g"] == g):
					return false
			return true
	return false

func _vivi(g: int) -> bool:
	return S["u"].values().any(func(u): return u["g"] == g and u["st"] == 1)

func _fucilieri_finiti(g: int) -> bool:
	for s in "abc":
		var k: String = sc["faz"][g] + "_fu" + s
		if S["u"].has(k) and (vita(k) > 0 or in_riserva(g, k) > 0):
			return false
	return true

## l'obiettivo non si può più raggiungere («oltre ogni speranza»)
func impossibile(g: int, o: Dictionary) -> bool:
	if cal():
		return false
	var neut: Array = S["p"][g]["neut"]
	match o["t"]:
		"punti":
			if not africa():
				return punti(g) < o["n"] and _fucilieri_finiti(g)
			return _punti_max(g) < o["n"]
		"neutralizza":
			var via: Array = S["p"][1 - g]["fuggite"]
			if o.get("n", 0) == 99:
				return not via.is_empty()
			if o.has("n"):
				var resta := 0
				for b in S["u"]:
					if S["u"][b]["g"] != g and S["u"][b]["st"] == 1:
						resta += 1
				for v in S["v"]:
					if S["v"][v]["g"] != g and S["v"][v]["st"] == 1:
						resta += 1
				return neut.size() + resta < o["n"] or not _vivi(g)
			if o.has("tutti") and o["tutti"].any(func(b): return via.has(b)):
				return true
			if o.has("uno") and o["uno"].all(func(b): return via.has(b)):
				return true
			return not _vivi(g)
		"fuga":
			var fug: Array = S["p"][g]["fuggite"]
			if o.has("tutti"):
				return o["tutti"].any(func(b): return S["u"][b]["st"] == 2)
			if o.has("n"):
				var resta := 0
				for b in S["u"]:
					if S["u"][b]["g"] == g and S["u"][b]["st"] == 1:
						resta += 1
				for v in S["v"]:
					if S["v"][v]["st"] == 1 and S["v"][v]["g"] == g:
						resta += 1
				return fug.size() + resta < o["n"]
			var gia := fug.filter(func(b): return b.begins_with("v_")).size()
			return gia < o["veicoli"] and (not _vivi(g) or not S["v"].values().any(func(v): return v["st"] == 1))
		"ruote", "fuori_uso", "senza_ruote":
			return not _vivi(g)
	return false

func _punti_max(g: int) -> int:
	var n := punti(g)
	var controlla := false
	var demolisce := false
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g or u["st"] != 1:
			continue
		for a in D["tipi"][b]["az"]:
			if a["a"] == "controlla":
				controlla = true
			if a["a"] in ["demolisci"]:
				demolisce = true
		if b == "it_pi" and S["v"].has("v_carro") and S["v"]["v_carro"]["st"] == 1:
			controlla = true
	if g == 1 and regola("it_no_controllo"):
		controlla = false
	for t in S["ct"].size():
		if S["ct"][t][g] != 2 and controlla:
			n += S["ob"][t]
			if g == 1 and S["str"][t] != "":
				n += D["strutture"][S["str"][t]][1]
		if g == 0 and demolisce and S["str"][t] != "":
			n += D["strutture"][S["str"][t]][1]
	if g == 0 and _vivi(0):
		for v in S["v"].values():
			if v["g"] == 1 and v["st"] == 1:
				n += v["ob"]
	return n

func _vince(g: int, motivo: String) -> void:
	S["fase"] = "fine"
	S["esito"] = {"v": g, "m": motivo, "p": [punti(0), punti(1)], "perd": [S["p"][0]["perdite"], S["p"][1]["perdite"]]}
	S["turno"] = -1
	_e({"e": "fine", "g": g})
	_dico(g, "Vince %s! %s" % [faz(g), motivo])

func _ai_punti(motivo: String) -> void:
	var a := punti(0)
	var b := punti(1)
	if a == b:
		_vince(S["ini"], motivo + " Punti pari: decide l'iniziativa.")
	else:
		_vince(0 if a > b else 1, motivo + " Ha più punti obiettivo (%d a %d)." % [maxi(a, b), mini(a, b)])

func controlla_fine() -> void:
	if S["fase"] == "posa":
		return
	var ordine := [S["turno"], 1 - S["turno"]] if S["turno"] >= 0 else [S["ini"], 1 - S["ini"]]
	for g in ordine:
		if _obiettivi(g).all(func(o): return raggiunto(g, o)):
			_vince(g, _motivo(g))
			return
	if not africa() and not cal():
		if bloccata(0) and bloccata(1):
			_ai_punti("Entrambi i plotoni sono bloccati.")
			return
	var imp: Array = []
	for g in 2:
		imp.append(_obiettivi(g).any(func(o): return impossibile(g, o)))
	if imp[0] and imp[1]:
		_ai_punti("Nessuno può più raggiungere il proprio obiettivo.")
		return
	for g in ordine:
		if not imp[g]:
			continue
		var t: String = _obiettivi(1 - g)[0]["t"]
		if t == "punti":
			if punti(1 - g) > punti(g):
				_vince(1 - g, "%s non può più raggiungere il suo obiettivo ed è in svantaggio." % faz(g))
				return
		else:
			_vince(1 - g, "%s non può più raggiungere il suo obiettivo." % faz(g))
			return

func _motivo(g: int) -> String:
	if cal():
		var ob: Dictionary = sc["ob"][g]
		for o in (ob["l"] if ob["t"] == "una" else [ob]):
			if raggiunto(g, o):
				return _testo_ob(g, o).replace("Controlla", "Controllati").replace("Neutralizza", "Neutralizzati") + "."
	match _obiettivi(g)[0]["t"]:
		"punti":
			return "Obiettivi conquistati: %d punti." % punti(g)
		"blocca":
			return "Il nemico non ha più Fucilieri in campo: è bloccato."
		"fuga":
			return "Fuga riuscita."
	return "Bersagli neutralizzati."

## l'obiettivo in parole
func testo_obiettivo(g: int) -> String:
	var r: Array = []
	for o in _obiettivi(g):
		r.append(_testo_ob(g, o))
	return " e ".join(r)

func _testo_ob(g: int, o: Dictionary) -> String:
	if cal():
		match o["t"]:
			"una":
				return " oppure ".join(o["l"].map(func(q): return _testo_ob(g, q)))
			"punti":
				return "Controlla %d punti obiettivo" % o["n"]
			"neutralizza":
				return "Neutralizza %d %s %s" % [o["n"], "mech" if o.has("mech") else "unità", faz(1 - g)]
			"fuga":
				return "Fai fuggire %d mech" % o["n"]
			"civili":
				return "Metti in salvo %d civili" % o["n"]
			"distruggi":
				return "Distruggi %d %s" % [o["n"], {"edificio": "edifici", "capsula": "capsule di salvataggio"}.get(o["s"], "strutture")]
			"pv":
				return "Ottieni %d punti vittoria (unità nemiche neutralizzate e punti obiettivo controllati)" % o["n"]
			"prigioniero":
				return "Porta il prigioniero in uno spazio con una capsula di salvataggio intatta"
	var elenco := func(l: Array, e: String) -> String:
		var n: Array = l.map(nome_pedina)
		return n[0] if n.size() == 1 else ", ".join(n.slice(0, -1)) + " " + e + " " + n[-1]
	match o["t"]:
		"punti":
			var come := "controllando le tessere"
			if africa():
				var ha_str: bool = sc["tessere"].any(func(t): return t.has("str") and not (t["str"] as String).begins_with("blocco"))
				var ha_ob: bool = sc["tessere"].any(func(t): return t.has("ob"))
				if ha_str:
					come = "distruggendo le strutture" if g == 0 else "controllando le strutture"
					if ha_ob:
						come += " e controllando le tessere" if g == 0 else " e le tessere"
			return "Conquista %d punt%s obiettivo (%s)" % [o["n"], "o" if o["n"] == 1 else "i", come]
		"blocca":
			return "Blocca il nemico (nessuna pedina di Fucilieri %s in campo)" % faz(1 - g)
		"neutralizza":
			if o.get("n", 0) == 99:
				return "Neutralizza tutte le pedine %s" % faz(1 - g)
			if o.has("n"):
				return "Neutralizza %d pedine %s (soldati o veicoli)" % [o["n"], faz(1 - g)]
			var s := "Neutralizza "
			if o.has("tutti"):
				s += elenco.call(o["tutti"], "e")
			if o.has("uno"):
				s += (" e " if o.has("tutti") else "") + elenco.call(o["uno"], "oppure")
			return s
		"fuga":
			if o.has("veicoli"):
				return "Fuggi con 1 veicolo"
			if o.has("n"):
				return "Fuggi con %d pedine (soldati o veicoli)" % o["n"]
			return "Fuggi con %s%s" % [elenco.call(o["tutti"], "e"), " a bordo di un veicolo" if o.has("bordo") else ""]
		"ruote":
			return "Distruggi tutti i veicoli LRDG, oppure mettili tutti fuori uso e neutralizza " + elenco.call(o["soldati"], "e")
		"fuori_uso":
			return "Metti fuori uso o distruggi " + elenco.call(o["tutti"], "e")
		"senza_ruote":
			return "Distruggi tutti i veicoli senza italiani a bordo"
	return ""

# ============================================================================ vista per un giocatore (online e telefoni)
## stato senza le informazioni segrete dell'avversario; g = -1: solo ciò che è pubblico (TV)
func vista(g: int) -> Dictionary:
	var v := S.duplicate(true)
	for q in 2:
		var p: Dictionary = v["p"][q]
		p["mazzo"] = _coperte(p["mazzo"].size())
		if q != g:
			p["mano"] = _coperte(p["mano"].size())
			if v["scelta"][q] >= 0:
				v["scelta"][q] = 0
	if v["nasc"] != "" and g != 0:
		v["u"][v["nasc"]]["t"] = -1
	return v

static func _coperte(n: int) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(-1)
	return a
