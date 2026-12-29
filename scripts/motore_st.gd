class_name MotoreStalingrad
extends Motore
## Regole di Undaunted: Stalingrad. Stesso modello del motore di Normandy/North Africa (stato in S, opzioni,
## esegui), con le novità di Stalingrad:
## - le perdite vanno nella pila delle perdite; un'unità senza più carte non lascia il campo ma va in ROTTA
##   (segnalino di rotta: chi attacca la sposta di una tessera); Rotta Totale = tutti i Fucilieri nemici in rotta
## - edifici con difesa strutturale (si danneggiano: la tessera passa alla lettera successiva, per sempre),
##   copertura dell'edificio (contro chi spara da un'altra tessera) e delle fortificazioni (per chi controlla)
## - gallerie, mine sui bordi (antiuomo o anticarro), sorveglianza delle mitragliatrici, fumo, carri armati
## - punti missione, segnalini missione e fuga, azioni nuove (Assalto, Riposiziona, Forza, Perlustra, Sostegno,
##   Pronti, Contraerea, Bomba, Granata, Fiamme, Demolisci, Anticarro, Fumo, Mina, Vigila, Dirigi)
## Giocatore 0 = URSS, giocatore 1 = Germania. Le carte sono una per designazione (tipo «de_l037»): carta = tipo*16+copia.

const MISSIONE := 45     # azione speciale: punto missione dal segnalino (scenari 101/102)
const SECONDA := ["attacca", "sopprimi", "anticarro", "demolisci", "granata", "fiamme", "bomba"]
const MOSSE := ["muovi", "esplora", "infiltra", "dirigi"]

static var DES := {}        # designazione -> carta

static func prepara_st() -> void:
	prepara()
	if not DES.is_empty():
		return
	for k in D["tipi"]:
		var t: Dictionary = D["tipi"][k]
		if not t.has("des"):
			continue
		for i in t["des"].size():
			DES[t["des"][i]] = (TI[k] << 4) + i

static func carta_des(des: String) -> int:
	prepara_st()
	return DES.get(des, -1)

func copia() -> Motore:
	var m := MotoreStalingrad.new()
	m.sc = sc
	m.adj = adj
	m.dist = dist
	m.S = S.duplicate(true)
	m.rng.seed = rng.randi()
	return m

func ripristina(d: Dictionary) -> void:
	prepara_st()
	S = interi(d.duplicate(true))
	if S.has("sc_st"):
		registra(S["sc_st"])
		carica_scenario_da(S["sc_st"])
	else:
		carica_scenario(S["sc"])
	rng.randomize()

## mette lo scenario composto dalla campagna fra quelli noti (sostituisce quello con lo stesso id)
static func registra(s: Dictionary) -> void:
	prepara_st()
	var l: Array = D["scenari"]
	for i in l.size():
		if l[i]["id"] == s["id"]:
			l[i] = s
			return
	l.append(s)

# ============================================================================ preparazione
func nuova(id: String, seme := -1, _aiuto := []) -> void:
	prepara_st()
	carica_scenario(id)
	if seme >= 0:
		rng.seed = seme
	else:
		rng.randomize()
	var n: int = sc["tessere"].size()
	S = {"sc": id, "sc_st": sc, "round": 1, "ini": sc["faz"].find(sc["ini"]), "turno": -1, "fase": "iniziativa", "p": [], "u": {}, "v": {},
		"ct": [], "ob": [], "str": [], "mine": [], "mine_ris": 0, "scelta": [-1, -1], "att": {}, "esito": {}, "nasc": "", "primo": true,
		"cod": [], "mis": [], "fuga": [], "tun": [], "fumo": [], "mpt": [], "mp": [0, 0], "vig": {}, "mine_usate": {}, "fumi_usati": {},
		"danni": [], "tun_via": [], "ispst": {}, "forz": {}, "gall_trovate": []}
	for g in 2:
		var p := {"mazzo": [], "mano": [], "scarti": [], "gioco": [], "riserva": [], "elim": [], "via": [], "rimossi": [], "fuggite": [], "neut": [], "mira": -1, "punti": 0, "perdite": 0, "fuori": []}
		for des in sc["mazzo"][g]:
			var c := carta_des(des)
			if c >= 0:
				p["mazzo"].append(c)
		for des in sc["riserva"][g]:
			var c := carta_des(des)
			if c >= 0:
				p["riserva"].append(c)
		_mescola(p["mazzo"])
		S["p"].append(p)
		for c in p["mazzo"] + p["riserva"]:
			var ped: String = tipo_di(c)["ped"]
			if ped != "" and not S["u"].has(ped):
				S["u"][ped] = {"g": g, "t": -1, "s": 0, "v": "", "p": 0, "st": 0, "r": 0}
	for t in sc["tessere"]:
		S["ct"].append(t["ct"].duplicate() if t.has("ct") else [0, 0])
		S["ob"].append(t.get("ob", 0))
		S["str"].append("")
		S["cod"].append(t["cod"])
		S["mis"].append(t.get("mis", 0))
		S["fuga"].append(t.get("fuga", 0))
		S["tun"].append(t.get("tun", 0))
		S["fumo"].append("")
		S["mpt"].append(0)
	for q in sc["pedine"]:
		if not S["u"].has(q[0]):
			var g := 0 if (q[0] as String).begins_with(sc["faz"][0]) else 1
			S["u"][q[0]] = {"g": g, "t": -1, "s": 0, "v": "", "p": 0, "st": 0, "r": 0}
		S["u"][q[0]]["t"] = q[1]
		S["u"][q[0]]["st"] = 1
	for m in sc.get("mine_in", []):
		S["mine"].append(m.duplicate())
	S["pm"] = sc.get("pm", 0)
	_inizio_round()

static func gioco_st(s: Dictionary) -> bool:
	return s.get("gioco", "") == "stalingrado"

func nome_tessera(t: int) -> String:
	return str(sc["tessere"][t]["n"])

func dati_t(t: int) -> Array:
	return D["tessere"]["st" + S["cod"][t]]

## edificio ancora in piedi (con difesa strutturale)
func edificio(t: int) -> bool:
	return dati_t(t)[3] > 0

func impervia(t: int) -> bool:
	return dati_t(t)[1] == 1

func squadra_u(b: String) -> String:
	return D["pedine"][b]["sq"]

## squadre che contano come una sola (squadre integrate): «AC» vale per A e per C
func _sq_ok_st(sq: String, s: String) -> bool:
	if sq == "" or sq == "post":
		return true
	return s.contains(sq) or sq.contains(s) and s != ""

func fucilieri(b: String) -> bool:
	return b.substr(3, 2) == "fu"

func veicolo(b: String) -> bool:
	return corazzata(b)

func in_rotta(b: String) -> bool:
	return S["u"].has(b) and S["u"][b].get("r", 0) == 1

# ============================================================================ informazioni
func punti(g: int) -> int:
	var n := 0
	for t in S["ct"].size():
		if S["ct"][t][g] == 2:
			n += S["ob"][t]
	return n

## punti missione davanti al giocatore e (se lo scenario li assegna a lui) quelli sulle tessere
func punti_missione(g: int) -> int:
	var n: int = S["mp"][g]
	if _mpt_di() == g:
		for t in S["mpt"].size():
			n += S["mpt"][t]
	return n

## a chi appartengono i punti missione posati sulle tessere
func _mpt_di() -> int:
	for k in ["fari", "retroguardia"]:
		if sc["regole"].has(k):
			return sc["faz"].find(sc["regole"][k])
	return -1

func dettaglio_punti() -> Array:
	var r: Array = []
	for t in S["ct"].size():
		var chi := 0 if S["ct"][t][0] == 2 else (1 if S["ct"][t][1] == 2 else -1)
		if S["ob"][t] > 0:
			r.append(["Tessera %s" % nome_tessera(t), S["ob"][t], chi])
		if S["mpt"][t] > 0:
			r.append(["Punti missione sulla tessera %s" % nome_tessera(t), S["mpt"][t], _mpt_di()])
	for g in 2:
		if S["mp"][g] > 0:
			r.append(["Punti missione guadagnati", S["mp"][g], g])
	return r

func stato_obiettivo(g: int) -> Array:
	var o: Dictionary = sc["ob"][g]
	return _stato_o(g, o)

func _stato_o(g: int, o: Dictionary) -> Array:
	match o["t"]:
		"punti":
			return ["%d/%d" % [punti(g), o["n"]], "punti obiettivo"]
		"mp", "mpc":
			return ["%d/%d" % [punti_missione(g), o["n"]], "punti missione"]
		"mix":
			return ["%d/%d" % [punti(g) + punti_missione(g), o["n"]], "punti obiettivo e missione"]
		"rotta":
			var l := _lista_rotta(g, o)
			var n: int = o.get("n", l.size())
			return ["%d/%d" % [l.filter(func(b): return in_rotta(b)).size(), n], "unità nemiche in rotta"]
		"su":
			return ["%d/%d" % [_sul_segnalino(g, o), o["n"]], "sul segnalino missione"]
		"o":
			return ["", "segnalino missione o rotta"]
	return ["", ""]

func _lista_rotta(g: int, o: Dictionary) -> Array:
	if o["l"] is String:
		return S["u"].keys().filter(func(b): return S["u"][b]["g"] != g and S["u"][b]["st"] == 1)
	return (o["l"] as Array).filter(func(b): return S["u"].has(b))

func _sul_segnalino(g: int, o: Dictionary) -> int:
	var best := 0
	for t in S["mis"].size():
		if S["mis"][t] == 0:
			continue
		var n := 0
		for b in S["u"]:
			var u: Dictionary = S["u"][b]
			if u["g"] != g or u["st"] != 1 or u["t"] != t or u["r"] == 1:
				continue
			if o["l"] is String and o["l"] == "veicolo":
				if veicolo(b):
					n += 1
			elif (o["l"] as Array).has(b):
				n += 1
		best = maxi(best, n)
	return best

# ============================================================================ difesa
## copertura per un bersaglio della parte g: edificio se chi spara è su un'altra tessera, fortificazione se g la controlla
func cop_st(t: int, da: int, g: int) -> int:
	var d := dati_t(t)
	var c: int = d[0]
	if d[2] > 0 and da != t and da != -1:
		c = maxi(c, d[2])
	if d[4] > 0 and S["ct"][t][g] == 2:
		c = maxi(c, d[4])
	return c

func copertura(t: int, da: int, _alto := false) -> int:
	return dati_t(t)[0]

## valore da raggiungere: b = pedina, oppure «edificio:t» / «galleria:t»
func serve(az: String, da: int, b: String) -> int:
	if b.begins_with("edificio:") or b.begins_with("galleria:"):
		var t := int(b.get_slice(":", 1))
		var base: int = dati_t(t)[3] if b.begins_with("edificio:") else 7
		return base + (0 if az == "bomba" or da < 0 else dist[da][t])
	var t := pos(b)
	var u: Dictionary = S["u"][b]
	var v: int = D["pedine"][b]["dif"]
	if az != "demolisci" and az != "mina":
		v += cop_st(t, da, u["g"])
	if az != "bomba" and az != "mina" and da >= 0:
		v += dist[da][t]
	if S["fumo"][t] != "" and az != "demolisci" and az != "mina":
		v += 2
	return v

func vita(b: String) -> int:
	var n := 0
	var p: Dictionary = S["p"][S["u"][b]["g"]]
	var ks := tipi_unita(b)
	for z in ["mano", "scarti", "mazzo", "gioco"]:
		for c in p[z]:
			if ks.has(c >> 4):
				n += 1
	return n

func in_riserva(g: int, k: String) -> int:
	var i: int = TI[k]
	return S["p"][g]["riserva"].filter(func(c): return c >> 4 == i).size()

# ============================================================================ round e turni
func _inizio_round() -> void:
	S["fase"] = "iniziativa"
	S["turno"] = -1
	S["scelta"] = [-1, -1]
	S["att"] = {}
	for g in 2:
		_pesca(g, 4)
		if S["p"][g]["mano"].is_empty():
			S["scelta"][g] = -2

## Morale basso: chi l'ha in mano deve offrirla per l'iniziativa
func _cmd_iniziativa(g: int, c: int) -> bool:
	if S["fase"] != "iniziativa" or S["scelta"][g] != -1 or not S["p"][g]["mano"].has(c):
		return false
	var mor: Array = S["p"][g]["mano"].filter(func(k): return tipo_di(k).get("morale", 0) == 1)
	if not mor.is_empty() and not mor.has(c):
		return false
	S["scelta"][g] = c
	_e({"e": "scelta", "g": g})
	if not S["scelta"].has(-1):
		_risolvi_iniziativa()
		_inizio_turno()
	return true

func _fine_turno() -> void:
	super._fine_turno()
	S["ispst"] = {}
	S["forz"] = {}
	if S["fase"] == "turno":
		_inizio_turno()

## a inizio turno: punti missione dei fari (031/032) e della retroguardia (081)
func _inizio_turno() -> void:
	var g: int = S["turno"]
	if g < 0:
		return
	var pos_mp := _mpt_di()
	if pos_mp < 0:
		return
	var fa: String = sc["faz"][g]
	var fari: bool = sc["regole"].has("fari")
	if g == pos_mp:
		for t in S["mis"].size():
			if S["mis"][t] == 0:
				continue
			var miei := false
			var nemici := false
			for b in S["u"]:
				var u: Dictionary = S["u"][b]
				if u["st"] != 1 or u["t"] != t:
					continue
				if u["g"] == g and (not fari or fucilieri(b)):
					miei = true
				if u["g"] != g:
					nemici = true
			if miei and not nemici:
				S["mpt"][t] += 1
				_e({"e": "missione", "t": t})
				_dico(g, "Punto missione sulla tessera %s (%d)." % [nome_tessera(t), S["mpt"][t]])
	elif fari:
		for t in S["mpt"].size():
			if S["mpt"][t] <= 0:
				continue
			for b in S["u"]:
				var u: Dictionary = S["u"][b]
				if u["g"] == g and u["st"] == 1 and u["t"] == t and fucilieri(b):
					S["mpt"][t] -= 1
					S["mp"][g] += 1
					_e({"e": "missione", "t": t})
					_dico(g, "%s prende un punto missione dalla tessera %s." % [faz(g), nome_tessera(t)])
					break
	if fa == "":
		return

# ============================================================================ azioni
func _giocabile(g: int, c: int) -> bool:
	if S["fase"] != "turno" or S["turno"] != g:
		return false
	var t := tipo_di(c)
	if S["p"][g]["mano"].has(c):
		return not chiave(c).ends_with("_ne") and not t.get("morale", 0) and not t.has("cp")
	var a: Dictionary = S["att"]
	return not a.is_empty() and a["c"] == c and not a["fatto"]

func soppressa(c: int) -> bool:
	var b: String = tipo_di(c)["ped"]
	return b != "" and S["u"].has(b) and S["u"][b]["st"] == 1 and S["u"][b]["s"] == 1

func azioni_carta(k: String) -> Array:
	return D["tipi"][k]["az"]

func azione(c: int, i: int) -> Dictionary:
	if i == MISSIONE:
		return {"a": "missione", "x": 0}
	var az := azioni_carta(chiave(c))
	return az[i] if i < az.size() else {}

## ingresso in campo: sulla tessera dei Fucilieri della stessa squadra (i veicoli non su tessere impervie)
## tessere da cui un'unità non ancora in campo può entrare
func entrate(b: String) -> Array:
	var g: int = S["u"][b]["g"]
	var sq := squadra_u(b)
	if sq in ["", "S"] and S.get("fianco_sq", "") != "" and sc.get("fianco", {}).get("g", -1) == g and not b.ends_with("_rom"):
		sq = S["fianco_sq"]
	var l: Array = []
	for q in S["u"]:
		var u: Dictionary = S["u"][q]
		if u["g"] == g and u["st"] == 1 and fucilieri(q) and not (veicolo(b) and impervia(u["t"])):
			if sq in ["", "S", "T"] or _sq_ok_st(sq, squadra_u(q)):
				if not l.has(u["t"]):
					l.append(u["t"])
	return l

func ingresso(b: String) -> int:
	var g: int = S["u"][b]["g"]
	var pref: int = S.get("entrata", {}).get(b, -1)
	if pref >= 0 and entrate(b).has(pref):
		return pref
	var sq := squadra_u(b)
	if sq in ["", "S"] and S.get("fianco_sq", "") != "" and sc.get("fianco", {}).get("g", -1) == g and not b.ends_with("_rom"):
		var lf := entrate(b)
		if not lf.is_empty():
			return lf[0]
	var l: Array = []
	for q in S["u"]:
		var u: Dictionary = S["u"][q]
		if u["g"] == g and u["st"] == 1 and fucilieri(q):
			if veicolo(b) and impervia(u["t"]):
				continue
			if sq in ["", "S", "T"] or _sq_ok_st(sq, squadra_u(q)):
				l.append(u["t"])
	if l.is_empty() and not (sq in ["", "S", "T"]):
		for q in S["u"]:
			var u: Dictionary = S["u"][q]
			if u["g"] == g and u["st"] == 1 and fucilieri(q) and not (veicolo(b) and impervia(u["t"])):
				l.append(u["t"])
	if l.is_empty():
		return -1
	# fra le tessere possibili, la più vicina agli obiettivi ancora da prendere
	var meglio: int = l[0]
	var mv := 999
	for t in l:
		var d := 99
		for q in S["ob"].size():
			if S["ob"][q] > 0 and S["ct"][q][g] != 2:
				d = mini(d, dist[t][q])
		if d < mv:
			mv = d
			meglio = t
	return meglio

func pos_azione(b: String) -> int:
	var t := pos(b)
	if t < 0 and S["u"][b]["st"] == 0:
		t = ingresso(b)
	return t

func opzioni_carta(g: int, c: int) -> Array:
	var r: Array = []
	if not _giocabile(g, c):
		return r
	var t := tipo_di(c)
	var b: String = t["ped"]
	var mano: bool = S["p"][g]["mano"].has(c)
	if not mano and soppressa(c):
		return r
	if soppressa(c) and mano:
		r.append({"i": RIPRENDI, "a": "pronti", "x": 0, "m": "no", "l": []})
	elif b == "" or S["u"][b]["st"] != 2:
		var az := azioni_carta(chiave(c))
		var solo: Array = S["att"].get("solo", []) if not mano else []
		for i in az.size():
			if az[i].get("up", 0) == 1 and S["ispst"].has(str(c)):
				continue
			if not solo.is_empty() and not solo.has(az[i]["a"]):
				continue
			var o := _opzione_st(g, c, i, az[i], b)
			if not o.is_empty():
				r.append(o)
		# 101/102: azione sul segnalino missione
		if mano and b != "" and sc["regole"].get("azione_mis", "") == sc["faz"][g] and S["u"][b]["st"] == 1 and S["mis"][S["u"][b]["t"]] == 1:
			r.append({"i": MISSIONE, "a": "missione", "x": 0, "m": "no", "l": []})
	if mano and not S["ispst"].has(str(c)):
		r.append({"i": RIPARO, "a": "riparo", "x": 0, "m": "no", "l": []})
	return r

func _opzione_st(g: int, c: int, i: int, az: Dictionary, b: String) -> Dictionary:
	var a: String = az["a"]
	var x: int = az["x"]
	var o := {"i": i, "a": a, "x": x, "m": "no", "l": []}
	var da := -1
	if b != "":
		da = pos_azione(b)
		if da < 0:
			return {}
	var p: Dictionary = S["p"][g]
	match a:
		"muovi", "infiltra", "esplora":
			if in_rotta(b) and false:
				return {}
			o["m"] = "passi" if a == "esplora" else "meta"
			o["l"] = percorsi(b, da, x, a, pos(b) < 0)
			if pos(b) < 0:
				o["l"].append([])
		"perlustra":
			o["m"] = "passi"
			o["l"] = percorsi(b, da, x, "esplora", pos(b) < 0)
			o["l"].append([])
			if p["mano"].filter(func(k): return chiave(k).ends_with("_ne")).is_empty() and o["l"].size() <= 1:
				return {}
		"dirigi":
			o["m"] = "dirigi"
			for q in S["u"]:
				var u: Dictionary = S["u"][q]
				if u["g"] != g or u["st"] != 1 or u["s"] == 1 or u["r"] == 1 or q.ends_with("_acc"):
					continue
				if az.has("sq") and not _sq_ok_st(az["sq"], squadra_u(q)):
					continue
				for w in percorsi(q, u["t"], x, "muovi"):
					o["l"].append({"b": q, "p": w})
		"attacca", "sopprimi", "fiamme":
			if az.get("area", 0) == 1:
				o["m"] = "tessera"
				for t in adj.size():
					if _bersagli_tessera(g, t, true, false).is_empty():
						continue
					o["l"].append(t)
			else:
				o["m"] = "bersaglio"
				o["l"] = _bersagli_st(g, a, az, b, da)
				if az.has("r"):
					o["r"] = az["r"]
		"anticarro", "demolisci":
			o["m"] = "bersaglio"
			o["l"] = _bersagli_st(g, a, az, b, da)
		"granata":
			o["m"] = "tessera"
			for t in adj.size():
				if dist[da][t] <= az.get("r", 0) and not _bersagli_tessera(g, t, true, false).is_empty():
					o["l"].append(t)
		"bomba":
			o["m"] = "tessera"
			for t in adj.size():
				if not _bersagli_tessera(g, t, false, false).is_empty() or edificio(t) or (S["tun"][t] and not S["tun_via"].has(t)):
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
		"contraerea":
			return o
		"rinforza", "sostegno":
			o["m"] = "riserva"
			var visti := {}
			for k in p["riserva"]:
				var kk := chiave(k)
				if kk.ends_with("_ne") or visti.has(kk):
					continue
				var tt: Dictionary = D["tipi"][kk]
				if az.has("sq") and not _sq_ok_st(az["sq"], _sq_carta(kk)):
					continue
				if tt["ped"] != "" and S["u"].has(tt["ped"]) and S["u"][tt["ped"]]["st"] == 2:
					continue
				visti[kk] = true
				o["l"].append(kk)
		"ispira", "forza":
			o["m"] = "gioco"
			for k in p["gioco"]:
				if k == c:
					continue
				var kt := tipo_di(k)
				if az.has("sq") and not _sq_ok_st(az["sq"], _sq_carta(chiave(k))):
					continue
				if kt["az"].is_empty() or kt.get("cmd", false) and a == "ispira" and kt["az"].all(func(q): return q["a"] == "ispira"):
					continue
				o["l"].append(k)
		"pronti":
			o["m"] = "unita"
			for q in S["u"]:
				var u: Dictionary = S["u"][q]
				if u["g"] == g and u["st"] == 1 and u["s"] == 1 and (not az.has("sq") or _sq_ok_st(az["sq"], squadra_u(q))):
					o["l"].append(q)
		"assalto":
			o["m"] = "no"
			if not azioni_carta(chiave(c)).any(func(q): return q["a"] in MOSSE and not _opzione_st(g, c, 0, q, b).is_empty()):
				return {}
			return o
		"riposiziona":
			o["m"] = "no"
			if not azioni_carta(chiave(c)).any(func(q): return q["a"] in SECONDA and not _opzione_st(g, c, 0, q, b).is_empty()):
				return {}
			return o
		"fumo":
			var sq: String = b
			if S["fumi_usati"].get(sq, 0) >= 2 or S["fumo"][da] != "":
				return {}
			o["l"] = [da]
			return o
		"mina":
			o["m"] = "mina"
			if S["mine_usate"].get(b, 0) >= 4:
				return {}
			for t in adj[da]:
				if _mina_bordo(da, t) >= 0:
					continue
				o["l"].append([t, "u"])
				o["l"].append([t, "c"])
			o["da"] = da
		"vigila":
			o["m"] = "tessera"
			for t in adj.size():
				if S["vig"].get(b, -1) != t:
					o["l"].append(t)
	return {} if o["l"].is_empty() else o

## squadra di una carta (anche quelle di comando: Caposquadra A…)
func _sq_carta(k: String) -> String:
	var t: Dictionary = D["tipi"][k]
	if t["ped"] != "":
		return squadra_u(t["ped"])
	return t["sq"]

func puo_controllare(g: int, t: int) -> bool:
	if S["ct"][t][g] == 2:
		return false
	if S["ct"][t][1 - g] == 2:
		for b in S["u"]:
			var u: Dictionary = S["u"][b]
			if u["g"] != g and u["st"] == 1 and u["t"] == t and u["r"] == 0:
				return false
	return true

## bersagli di un'area: pedine non corazzate (nemiche, o di tutti per la Bomba)
func _bersagli_tessera(g: int, t: int, solo_nemici: bool, _vei: bool) -> Array:
	var r: Array = []
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["st"] == 1 and u["t"] == t and not veicolo(b) and (not solo_nemici or u["g"] != g):
			r.append(b)
	return r

func _bersagli_st(g: int, a: String, az: Dictionary, b: String, da: int) -> Array:
	var r: Array = []
	var x: int = az["x"]
	var contro_vei := a in ["anticarro", "demolisci"]
	for q in S["u"]:
		var u: Dictionary = S["u"][q]
		if u["g"] == g or u["st"] != 1:
			continue
		if veicolo(q) != contro_vei:
			continue
		var d: int = dist[da][u["t"]]
		if az.has("r") and d > az["r"]:
			continue
		if az.has("rmin") and d < az["rmin"]:
			continue
		if a == "sopprimi" and u["s"] == 1:
			continue
		var s := serve(a, da, q)
		r.append({"b": q, "o": "", "s": s, "d": x, "p": probabilita(x, s)})
	if contro_vei:
		var y: int = az.get("y", 0)
		for t in adj.size():
			var d: int = dist[da][t]
			if az.has("r") and d > az["r"]:
				continue
			if edificio(t):
				var k := "edificio:%d" % t
				var s := serve(a, da, k)
				r.append({"b": k, "o": "", "s": s, "d": y, "p": probabilita(y, s)})
			if S["tun"][t] and not S["tun_via"].has(t):
				var k := "galleria:%d" % t
				var s := serve(a, da, k)
				r.append({"b": k, "o": "", "s": s, "d": y, "p": probabilita(y, s)})
	return r

# ============================================================================ movimento
func _passo_lecito(b: String, _da: int, a: int, modo: String, g: int) -> bool:
	if veicolo(b) and impervia(a):
		return false
	return modo != "muovi" or S["ct"][a][g] > 0

func _vicini(b: String, t: int, modo: String) -> Array:
	var l: Array = adj[t]
	if regola("tunnel") and S["tun"][t] and not veicolo(b) and modo != "spinta" and not S["tun_via"].has(t):
		l = l.duplicate()
		for q in S["tun"].size():
			if q != t and S["tun"][q] and not S["tun_via"].has(q) and not l.has(q):
				l.append(q)
	return l

func puo_fuggire(_b: String, _t: int, _g: int) -> bool:
	return false

func percorsi(b: String, da: int, x: int, modo: String, schiera := false) -> Array:
	var g: int = S["u"][b]["g"]
	var tutti: Array = []
	var fronte: Array = [[]]
	for passo in x:
		var nuovo: Array = []
		for w in fronte:
			var qui: int = da if w.is_empty() else w[-1]
			for t in _vicini(b, qui, modo):
				if t == da or w.has(t) or not _passo_lecito(b, qui, t, modo, g):
					continue
				nuovo.append(w + [t])
		tutti.append_array(nuovo)
		fronte = nuovo
	if modo == "esplora":
		return tutti
	if modo == "infiltra":
		return tutti.filter(func(w): return true)
	var meglio := {}
	for w in tutti:
		var mine := 0
		var qui := da
		for t in w:
			if _mina_attiva(qui, t, g, veicolo(b)):
				mine += 1
			qui = t
		var costo: int = mine * 10 + w.size()
		if not meglio.has(w[-1]) or costo < meglio[w[-1]][0]:
			meglio[w[-1]] = [costo, w]
	return meglio.values().map(func(q): return q[1])

func _mina_bordo(a: int, b: int) -> int:
	for i in S["mine"].size():
		var m: Array = S["mine"][i]
		if (m[0] == a and m[1] == b) or (m[0] == b and m[1] == a):
			return i
	return -1

func mina_fra(a: int, b: int, g: int) -> int:
	var i := _mina_bordo(a, b)
	return i if i >= 0 and S["mine"][i][3] != g else -1

func _mina_attiva(a: int, b: int, g: int, vei: bool) -> bool:
	var i := mina_fra(a, b, g)
	return i >= 0 and S["mine"][i][2] == ("c" if vei else "u")

func _muovi(b: String, via: Array, modo: String, _con: Array = []) -> void:
	var u: Dictionary = S["u"][b]
	var g: int = u["g"]
	if not via.is_empty():
		_togli_vigila(b)
	for t in via:
		var qui: int = u["t"]
		# mina sul bordo
		var i := mina_fra(qui, t, g)
		if i >= 0 and S["mine"][i][2] == ("c" if veicolo(b) else "u"):
			var az := "demolisci" if veicolo(b) else "attacca"
			var s: int = D["pedine"][b]["dif"]
			var colpo := _tira("mina", 1, s, "", b, qui)
			_dico(g, "%s passa su una mina %s: %s." % [nome_pedina(b), "anticarro" if veicolo(b) else "antiuomo", "colpito" if colpo else "mancato"])
			if colpo:
				S["mine"].remove_at(i)
				_e({"e": "mina", "t": qui})
				_ferisci_st(b, 1 - g, az)
				break
		u["t"] = t
		_e({"e": "muovi", "b": b, "da": qui, "a": t})
		if modo == "esplora":
			_esplora(g, t)
		_arrivo(b, t)
		# sorveglianza nemica
		if not veicolo(b):
			var fermo := false
			for mg in S["vig"].keys():
				if S["vig"][mg] == t and S["u"][mg]["g"] != g and S["u"][mg]["st"] == 1:
					var sv := serve("sopprimi", S["u"][mg]["t"], b)
					var ok := _tira("sopprimi", 3, sv, mg, b, t)
					_dico(1 - g, "Sorveglianza di %s su %s: servono %d, %s." % [nome_pedina(mg), nome_pedina(b), sv, "soppresso" if ok else "mancato"])
					if ok and u["s"] == 0:
						u["s"] = 1
						_e({"e": "soppressa", "b": b, "t": t})
						_togli_vigila(b)
						fermo = true
						break
			if fermo:
				break
		if u["st"] != 1:
			break
	if not via.is_empty() and u["st"] == 1:
		_dico(g, "%s: %s fino a %s." % [nome_pedina(b), {"muovi": "si muove", "esplora": "esplora", "infiltra": "si infiltra"}.get(modo, "si muove"), nome_tessera(u["t"])])

## effetti dell'arrivo su una tessera (diserzione dei romeni, tessera 701)
func _arrivo(b: String, t: int) -> void:
	var g: int = S["u"][b]["g"]
	if regola("p701") and sc["faz"][g] == "de" and nome_tessera(t) == "701" and not S.get("p701", false):
		S["p701"] = true
		var p: Dictionary = S["p"][g]
		var l: Array = []
		for d in ["G-L-096", "G-L-097", "G-L-098"]:
			var c := carta_des(d)
			if c >= 0:
				l.append(c)
		if not l.is_empty():
			p["mano"].append(l[0])
			p["scarti"].append_array(l.slice(1))
			var tp: String = tipo_di(l[0])["ped"]
			if tp != "":
				if not S["u"].has(tp):
					S["u"][tp] = {"g": g, "t": -1, "s": 0, "v": "", "p": 0, "st": 0, "r": 0}
				S["u"][tp]["t"] = t
				S["u"][tp]["st"] = 1
				_e({"e": "schiera", "b": tp, "t": t})
			S["sblocca"] = S.get("sblocca", []) + ["G-L-096", "G-L-097", "G-L-098"]
			_dico(g, "Tessera 701 raggiunta: i Tiratori scelti si uniscono al plotone!")
	if regola("diserzione"):
		_diserzione()

func _diserzione() -> void:
	if not S["u"].has("de_rom") or S["u"]["de_rom"]["st"] != 1 or S.get("diserzione", false):
		return
	var t: int = S["u"]["de_rom"]["t"]
	var sov := false
	for b in S["u"]:
		if S["u"][b]["g"] == sc["faz"].find("su") and S["u"][b]["st"] == 1 and S["u"][b]["t"] == t:
			sov = true
	if not sov:
		return
	S["diserzione"] = true
	var gd: int = sc["faz"].find("de")
	var gs: int = 1 - gd
	var pd: Dictionary = S["p"][gd]
	var ps: Dictionary = S["p"][gs]
	var ks := tipi_unita("de_rom")
	for z in ["gioco", "mano", "mazzo", "scarti", "riserva", "elim"]:
		for c in pd[z].duplicate():
			if not ks.has(c >> 4):
				continue
			pd[z].erase(c)
			var des: String = tipo_di(c)["des"][0].replace("G-", "S-")
			var q := carta_des(des)
			if q >= 0 and z != "elim":
				ps["riserva" if z == "riserva" else "scarti"].append(q)
	S["u"]["de_rom"]["st"] = 2
	S["u"]["de_rom"]["t"] = -1
	if not S["u"].has("su_par"):
		S["u"]["su_par"] = {"g": gs, "t": -1, "s": 0, "v": "", "p": 0, "st": 0, "r": 0}
	S["u"]["su_par"]["t"] = t
	S["u"]["su_par"]["st"] = 1
	S["diserzione_t"] = true
	_e({"e": "schiera", "b": "su_par", "t": t})
	_dico(gs, "Diserzione! I romeni passano coi sovietici: ora sono Partigiani.")

func _togli_vigila(b: String) -> void:
	if S["vig"].has(b):
		S["vig"].erase(b)
		_e({"e": "vigila", "b": b, "t": -1})

func _esplora(g: int, t: int) -> bool:
	if S["ct"][t][g] > 0:
		return false
	S["ct"][t][g] = 1
	_e({"e": "esplora", "g": g, "t": t})
	_nebbia(g, 1)
	return true

# ============================================================================ combattimento
## una perdita: carta dall'area di gioco, poi mano, scarti, mazzo (pila delle perdite). Senza carte: rotta.
func _ferisci_st(b: String, att: int, az := "attacca") -> void:
	var u: Dictionary = S["u"][b]
	var g: int = u["g"]
	var p: Dictionary = S["p"][g]
	var ks := tipi_unita(b)
	if az != "mina":
		_punti_perdita(att, b)
	_togli_vigila(b)
	for z in ["gioco", "mano", "scarti", "mazzo"]:
		# il difensore sceglie: perde prima le carte di riserva, poi le normali, per ultime le potenziate
		var l: Array = p[z].filter(func(c): return ks.has(c >> 4))
		if l.is_empty():
			continue
		l.sort_custom(func(x, y): return _valore_carta(x) < _valore_carta(y))
		var c: int = l[0]
		p[z].erase(c)
		p["elim"].append(c)
		p["perdite"] += 1
		if z == "mazzo":
			_mescola(p["mazzo"])
		_e({"e": "ferita", "b": b, "c": c, "t": u["t"], "z": z})
		_dico(g, "%s: perde %s (%s)." % [nome_pedina(b), _nome_carta(c), {"mano": "dalla mano", "scarti": "dagli scarti", "mazzo": "dal mazzo", "gioco": "dalle carte giocate"}[z]])
		return
	# rotta
	var gia: bool = u["r"] == 1
	u["r"] = 1
	_e({"e": "rotta", "b": b, "t": u["t"]})
	if regola("rotta_via"):
		# finale: la pedina in rotta va all'avversario
		_dico(g, "%s è in rotta e lascia il campo." % nome_pedina(b))
		_e({"e": "eliminata", "b": b, "t": u["t"]})
		u["st"] = 2
		u["t"] = -1
		S["p"][att]["neut"].append(b)
		if regola("rotta_mp"):
			S["mp"][att] += 1
		_togli_carte(g, b)
		return
	_dico(g, "%s %s in rotta!" % [nome_pedina(b), "è di nuovo" if gia else "va"])
	if regola("carri_mp") and squadra_u(b) == "T" and not gia:
		S["mp"][att] += 1
		_dico(att, "Carro in rotta: un punto missione.")
	if not S["p"][att]["neut"].has(b):
		S["p"][att]["neut"].append(b)
	_spingi_st(att, b, false)

func _valore_carta(c: int) -> int:
	var t := tipo_di(c)
	match t.get("classe", "S"):
		"R":
			return 0
		"U":
			return 2
	return 1

## punti missione per le perdite inflitte (secondo lo scenario)
func _punti_perdita(att: int, b: String) -> void:
	var fa: String = sc["faz"][att]
	if sc["regole"].get("perdite_mp", "") == fa:
		S["mp"][att] += 1
	if sc["regole"].get("cecchino_mp", "") == fa and S.get("_chi", "").ends_with("_cec"):
		S["mp"][att] += 1
		S["cecchino_mp"] = S.get("cecchino_mp", 0) + 1
	if b == "":
		return

## chi attacca sposta l'unità colpita di una tessera, su una esplorata o controllata dal difensore (Fiamme o rotta)
func _spingi_st(att: int, b: String, fiamme: bool) -> void:
	var u: Dictionary = S["u"][b]
	if u["st"] != 1 or veicolo(b) and fiamme:
		return
	var da: int = u["t"]
	var meglio := -1
	var mv := 999.0
	for t in adj[da]:
		if S["ct"][t][u["g"]] == 0:
			continue
		if veicolo(b) and impervia(t):
			continue
		# per chi attacca: la tessera peggiore per il difensore (poca copertura, lontana dai suoi obiettivi, vicina ai miei)
		var v: float = cop_st(t, -1, u["g"]) * 3.0 + S["ob"][t] * 2.0 + rng.randf() * 0.5
		for q in S["u"]:
			var w: Dictionary = S["u"][q]
			if w["st"] == 1 and w["g"] == att and w["t"] == t:
				v -= 1.5
		if v < mv:
			mv = v
			meglio = t
	if meglio < 0:
		return
	u["t"] = meglio
	if u["s"] == 1:
		u["s"] = 0
	_e({"e": "muovi", "b": b, "da": da, "a": meglio})
	_dico(att, "%s viene respinto sulla tessera %s." % [nome_pedina(b), nome_tessera(meglio)])

func _ferisci(b: String) -> void:
	_ferisci_st(b, 1 - S["u"][b]["g"])

func _togli_carte(g: int, b: String) -> void:
	var ks: Array = tipi_unita(b)
	var p: Dictionary = S["p"][g]
	for z in ["mano", "scarti", "mazzo", "gioco", "riserva"]:
		var via: Array = p[z].filter(func(c): return ks.has(c >> 4))
		p[z] = p[z].filter(func(c): return not ks.has(c >> 4))
		p["fuori"].append_array(via)
	if not S["att"].is_empty() and ks.has(S["att"]["c"] >> 4):
		S["att"] = {}

func _attacco_st(g: int, a: String, n: int, b: String, da: int, q: String) -> void:
	S["_chi"] = b
	if q.begins_with("edificio:") or q.begins_with("galleria:"):
		var t := int(q.get_slice(":", 1))
		var s := serve(a, da, q)
		var ok := _tira(a, n, s, b, q, t)
		var ed := q.begins_with("edificio:")
		_dico(g, "%s contro %s della tessera %s: servono %s, %s." % [nome_pedina(b) if b != "" else NOMI_AZ_ST.get(a, a), "l'edificio" if ed else "la galleria", nome_tessera(t), "0" if s >= 10 else "%d o più" % s, "colpito" if ok else "mancato"])
		if ok:
			if ed:
				_danneggia(g, t, b)
			else:
				S["tun_via"].append(t)
				_e({"e": "demolita", "t": t, "g": g})
				_dico(g, "Galleria distrutta.")
		S.erase("_chi")
		return
	var s := serve(a, da, q)
	var t := pos(q)
	var ok := _tira(a, n, s, b, q, t)
	_dico(g, "%s, %s contro %s: servono %s, %s." % [nome_pedina(b) if b != "" else NOMI_AZ_ST.get(a, a), (NOMI_AZ_ST.get(a, a) as String).to_lower(), nome_pedina(q), "0" if s >= 10 else "%d o più" % s, "colpito" if ok else "mancato"])
	if ok:
		if a == "sopprimi":
			if not veicolo(q):
				S["u"][q]["s"] = 1
				_togli_vigila(q)
				_e({"e": "soppressa", "b": q, "t": t})
		else:
			var era: int = S["u"][q]["r"]
			_ferisci_st(q, g, a)
			if a == "fiamme" and S["u"][q]["st"] == 1 and (era == 1 or S["u"][q]["r"] == 0):
				_spingi_st(g, q, true)
	S.erase("_chi")

func _danneggia(g: int, t: int, b: String) -> void:
	var cod: String = S["cod"][t]
	var n: String = cod.get_slice("-", 0)
	var l: String = cod.get_slice("-", 1)
	var nuova_l := char(l.unicode_at(0) + 1)
	var k := n + "-" + nuova_l
	if D["tessere"].has("st" + k):
		S["cod"][t] = k
		S["danni"].append(k)
		_e({"e": "demolita", "t": t, "g": g})
		_dico(g, "Edificio della tessera %s danneggiato%s." % [nome_tessera(t), "" if edificio(t) else ": ora è distrutto"])
	# 041/042: punti missione ai Genieri che danneggiano edifici su tessere esplorate o controllate dal nemico
	if sc["regole"].get("genieri_mp", "") == sc["faz"][g] and b.substr(3, 2) == "gn" and S["ct"][t][1 - g] > 0:
		S["mp"][g] += 1
		_dico(g, "Punto missione per l'edificio danneggiato.")

const NOMI_AZ_ST := {"muovi": "Muovi", "attacca": "Attacca", "controlla": "Controlla", "esplora": "Esplora", "ricognizione": "Ricognizione",
	"nascondi": "Nascondi", "sopprimi": "Sopprimi", "rinforza": "Rinforza", "ispira": "Ispira", "comanda": "Comanda", "dirigi": "Dirigi",
	"infiltra": "Infiltra", "anticarro": "Anticarro", "demolisci": "Demolisci", "mina": "Mina", "granata": "Granata", "bomba": "Bomba",
	"assalto": "Assalto", "riposiziona": "Riposiziona", "perlustra": "Perlustra", "sostegno": "Sostegno", "forza": "Forza", "pronti": "Pronti",
	"contraerea": "Contraerea", "fumo": "Fumo", "vigila": "Vigila", "fiamme": "Fiamme", "missione": "Missione", "riparo": "Al riparo"}

# ============================================================================ esecuzione
func _cmd_azione(c: int, i: int, x) -> bool:
	var g: int = S["turno"]
	if g < 0 or not _giocabile(g, c):
		return false
	var p: Dictionary = S["p"][g]
	var o := {}
	if muto:
		var az := azione(c, i)
		o = {"i": i, "a": "pronti" if i == RIPRENDI else ("riparo" if i == RIPARO else az.get("a", "")), "x": az.get("x", 0)}
	else:
		for q in opzioni_carta(g, c):
			if q["i"] == i:
				o = q
				break
		if o.is_empty() or not _scelta_lecita(g, o, x):
			return false
	var t := tipo_di(c)
	var b: String = t["ped"]
	if i == RIPARO:
		p["mano"].erase(c)
		p["riserva"].append(c)
		S["att"] = {}
		_e({"e": "riparo", "g": g, "c": c})
		_dico(g, "%s si mette al riparo." % _nome_carta(c))
		return true
	var seconda: bool = not p["mano"].has(c)
	if not seconda:
		p["mano"].erase(c)
		p["gioco"].append(c)
	var forzata: bool = S["forz"].has(str(c))
	S["ispst"].erase(str(c))
	S["forz"].erase(str(c))
	var prima: Dictionary = S["att"]
	S["att"] = {}
	_e({"e": "gioca", "g": g, "c": c, "a": o["a"]})
	if i == RIPRENDI:
		S["u"][b]["s"] = 0
		_e({"e": "ripresa", "b": b, "t": S["u"][b]["t"]})
		_dico(g, "%s è di nuovo pronta." % nome_pedina(b))
		return true
	if b != "" and S["u"][b]["st"] == 0:
		var dove := ingresso(b)
		if dove < 0:
			return false
		S["u"][b]["st"] = 1
		S["u"][b]["t"] = dove
		S["u"][b]["s"] = 0
		_e({"e": "schiera", "b": b, "t": dove})
		_dico(g, "%s entra in campo sulla tessera %s." % [nome_pedina(b), nome_tessera(dove)])
	var da := pos(b) if b != "" else -1
	_risolvi_st(g, c, o, x, b, da)
	if forzata and b != "" and S["u"][b]["st"] == 1 and not veicolo(b):
		S["u"][b]["s"] = 1
		_togli_vigila(b)
		_e({"e": "soppressa", "b": b, "t": S["u"][b]["t"]})
	# seconda parte di Assalto / Riposiziona / Mina 2
	var solo: Array = []
	var poi: Array = []
	if not seconda:
		match o["a"]:
			"assalto":
				solo = MOSSE
				poi = SECONDA
			"riposiziona":
				solo = SECONDA
				poi = MOSSE
			"mina":
				if o["x"] >= 2:
					solo = ["mina"]
	else:
		solo = prima.get("poi", [])
	if not solo.is_empty() and p["gioco"].has(c) and (b == "" or (S["u"][b]["st"] == 1 and S["u"][b]["s"] == 0)):
		S["att"] = {"c": c, "fatto": false, "libero": false, "solo": solo, "poi": poi}
	return true

func _scelta_lecita(g: int, o: Dictionary, x) -> bool:
	if o["m"] == "gioco":
		return x is Array and x.size() >= 1 and x.size() <= o["x"] and x.all(func(k): return o["l"].has(int(k)))
	if o["m"] == "mina":
		return x is Array and x.size() == 2 and o["l"].has(interi(x))
	return super._scelta_lecita(g, o, x)

func _risolvi_st(g: int, c: int, o: Dictionary, x, b: String, da: int) -> void:
	var p: Dictionary = S["p"][g]
	var a: String = o["a"]
	var n: int = o["x"]
	var az := azione(c, o["i"])
	match a:
		"muovi", "infiltra", "esplora":
			_muovi(b, x, a)
		"perlustra":
			_ricognizione(g)
			_muovi(b, x, "esplora")
		"dirigi":
			_muovi(x["b"], x["p"], "muovi")
		"attacca", "sopprimi", "fiamme", "anticarro", "demolisci":
			if az.get("area", 0) == 1:
				var t := int(x)
				_e({"e": "bomba", "t": t})
				for q in _bersagli_tessera(g, t, true, false):
					if S["u"][q]["st"] == 1 and S["u"][q]["t"] == t:
						_attacco_st(g, "sopprimi", n, b, da, q)
			else:
				var q: String = x["b"]
				var dd: int = az.get("y", n) if (q.begins_with("edificio:") or q.begins_with("galleria:")) else n
				_attacco_st(g, a, dd, b, da, q)
		"granata":
			var t := int(x)
			_e({"e": "bomba", "t": t})
			for q in _bersagli_tessera(g, t, true, false):
				_attacco_st(g, "attacca", n, b, da, q)
		"bomba":
			var t := int(x)
			_e({"e": "bomba", "t": t})
			for q in _bersagli_tessera(g, t, false, false):
				if S["u"][q]["st"] == 1 and S["u"][q]["t"] == t:
					_attacco_st(g, "bomba", n, b, -2, q)
			if edificio(t):
				_attacco_st(g, "bomba", az.get("y", 0), b, -2, "edificio:%d" % t)
			if S["tun"][t] and not S["tun_via"].has(t):
				_attacco_st(g, "bomba", az.get("y", 0), b, -2, "galleria:%d" % t)
		"controlla":
			S["ct"][da][g] = 2
			if S["ct"][da][1 - g] == 2:
				S["ct"][da][1 - g] = 1
			_e({"e": "controllo", "g": g, "t": da})
			_dico(g, "%s prende il controllo della tessera %s." % [faz(g), nome_tessera(da)])
		"ricognizione":
			_ricognizione(g)
		"nascondi":
			_nebbia(1 - g, 1)
			_dico(g, "Nascondi: una Nebbia di Guerra negli scarti di %s." % faz(1 - g))
		"comanda":
			var k := _pesca(g, n)
			_dico(g, "Comanda: pesca %d carte." % k)
		"rinforza", "sostegno":
			var nomi: Array = []
			for k in x:
				for q in p["riserva"]:
					if q >> 4 == TI[k]:
						p["riserva"].erase(q)
						p["mano" if a == "sostegno" else "scarti"].append(q)
						nomi.append(_nome_carta(q))
						var pd: String = D["tipi"][k]["ped"]
						if pd != "" and in_rotta(pd):
							S["u"][pd]["r"] = 0
							S["p"][1 - g]["neut"].erase(pd)
							_e({"e": "ripresa", "b": pd, "t": S["u"][pd]["t"]})
							_dico(g, "%s non è più in rotta." % nome_pedina(pd))
						break
			_e({"e": "rinforza", "g": g, "n": nomi.size()})
			_dico(g, "%s: %s." % [NOMI_AZ_ST[a], ", ".join(nomi)])
		"ispira", "forza":
			for k in x:
				k = int(k)
				p["gioco"].erase(k)
				p["mano"].append(k)
				S["ispst" if a == "ispira" else "forz"][str(k)] = 1
				_dico(g, "%s: %s agisce di nuovo." % [NOMI_AZ_ST[a], _nome_carta(k)])
			_e({"e": "ispira", "g": g})
		"pronti":
			S["u"][x]["s"] = 0
			_e({"e": "ripresa", "b": x, "t": S["u"][x]["t"]})
			_dico(g, "%s è di nuovo pronta." % nome_pedina(x))
		"assalto", "riposiziona":
			_dico(g, "%s: %s." % [NOMI_AZ_ST[a], "prima il movimento, poi il combattimento" if a == "assalto" else "prima il combattimento, poi il movimento"])
		"contraerea":
			var q: Dictionary = S["p"][1 - g]
			var tolte := 0
			for z in ["mano", "scarti", "mazzo"]:
				for k in q[z].duplicate():
					if tolte < n and tipo_di(k)["nome"] in ["Bombardieri", "Streghe della Notte"]:
						q[z].erase(k)
						q["rimossi"].append(k)
						tolte += 1
						if z == "mazzo":
							_mescola(q["mazzo"])
			if tolte > 0:
				_dico(g, "Contraerea: %d bombardieri nemici abbattuti." % tolte)
			else:
				p["gioco"].erase(c)
				p["riserva"].append(c)
				_dico(g, "Contraerea: nessun bombardiere nemico, la carta torna nella riserva.")
		"fumo":
			S["fumo"][da] = b
			S["fumi_usati"][b] = S["fumi_usati"].get(b, 0) + 1
			_e({"e": "fumo", "t": da})
			_dico(g, "Fumo sulla tessera %s: +2 alla difesa." % nome_tessera(da))
		"mina":
			S["mine"].append([da, int(x[0]), x[1], g, b])
			S["mine_usate"][b] = S["mine_usate"].get(b, 0) + 1
			_e({"e": "mina", "t": da})
			_dico(g, "Mina %s posata fra le tessere %s e %s." % ["antiuomo" if x[1] == "u" else "anticarro", nome_tessera(da), nome_tessera(int(x[0]))])
		"vigila":
			S["vig"][b] = int(x)
			_e({"e": "vigila", "b": b, "t": int(x)})
			_dico(g, "%s sorveglia la tessera %s." % [nome_pedina(b), nome_tessera(int(x))])
		"missione":
			S["mp"][g] += 1
			_e({"e": "missione", "t": da})
			_dico(g, "Punto missione dal segnalino (%d)." % S["mp"][g])

func _ricognizione(g: int) -> void:
	var p: Dictionary = S["p"][g]
	for k in p["mano"]:
		if chiave(k).ends_with("_ne"):
			p["mano"].erase(k)
			p["via"].append(k)
			_dico(g, "Ricognizione: una Nebbia di Guerra messa da parte.")
			_pesca(g, 1)
			return

func _nome_carta(c: int) -> String:
	var t := tipo_di(c)
	return t["nome"]

# ============================================================================ aggiramento (091/092)
func puo_aggirare(g: int) -> bool:
	if not sc.has("fianco") or sc["fianco"]["g"] != g or S.get("fianco", false):
		return false
	if S["fase"] != "turno" or S["turno"] != g:
		return false
	return S["p"][g]["gioco"].any(func(c): return tipo_di(c).get("titolo", "") == "Platoon Sergeant")

func esegui(cmd: Dictionary) -> Array:
	if cmd.get("t", "") == "fianco":
		ev = []
		if not puo_aggirare(S["turno"]):
			return []
		_aggira(S["turno"])
		if S["fase"] != "fine":
			controlla_fine()
		return ev
	if cmd.get("t", "") == "entra":
		ev = []
		var g: int = S["turno"]
		var b: String = cmd.get("b", "")
		if g < 0 or not S["u"].has(b) or S["u"][b]["g"] != g or S["u"][b]["st"] != 0 or not entrate(b).has(int(cmd.get("tt", -1))):
			return []
		S["entrata"] = S.get("entrata", {})
		S["entrata"][b] = int(cmd["tt"])
		_e({"e": "niente"})
		return ev
	return super.esegui(cmd)

func _aggira(g: int) -> void:
	var fi: Dictionary = sc["fianco"]
	var nuovo: Dictionary = sc.duplicate(true)
	var base: int = nuovo["tessere"].size()
	for q in fi["tessere"]:
		nuovo["tessere"].append(q.duplicate(true))
		S["ct"].append(q["ct"].duplicate() if q.has("ct") else [0, 0])
		S["ob"].append(q.get("ob", 0))
		S["str"].append("")
		S["cod"].append(q["cod"])
		S["mis"].append(0)
		S["fuga"].append(0)
		S["tun"].append(0)
		S["fumo"].append("")
		S["mpt"].append(0)
	nuovo["ob"][g] = {"t": "punti", "n": fi["ob"]}
	sc = nuovo
	S["sc_st"] = nuovo
	carica_scenario_da(nuovo)
	if not muto:
		registra(nuovo)
	for q in fi["pedine"]:
		var b: String = q[0]
		if not S["u"].has(b):
			S["u"][b] = {"g": g, "t": -1, "s": 0, "v": "", "p": 0, "st": 0, "r": 0}
		S["u"][b]["t"] = base + int(q[1])
		S["u"][b]["st"] = 1
		_e({"e": "schiera", "b": b, "t": base + int(q[1])})
	var p: Dictionary = S["p"][g]
	# carte messe da parte: in riserva; via il bombardiere (o l'artiglieria)
	for d in fi["riserva"]:
		var c := carta_des(d)
		if c >= 0 and not p["riserva"].has(c):
			p["riserva"].append(c)
			var ped: String = tipo_di(c)["ped"]
			if ped != "" and not S["u"].has(ped):
				S["u"][ped] = {"g": g, "t": -1, "s": 0, "v": "", "p": 0, "st": 0, "r": 0}
	for z in ["mano", "scarti", "mazzo", "gioco", "riserva"]:
		for c in p[z].duplicate():
			if tipo_di(c).get("titolo", "") == fi["via"]:
				p[z].erase(c)
				p["fuori"].append(c)
	# un Fuciliere B e un Esploratore B negli scarti, poi gli scarti nel mazzo
	for tit in ["Rifleman", "Scout"]:
		var l: Array = p["riserva"].filter(func(c): return tipo_di(c).get("titolo", "") == tit and squadra_u(tipo_di(c)["ped"]).contains("B"))
		l.sort_custom(func(a, b): return _valore_carta(a) > _valore_carta(b))
		if not l.is_empty():
			p["riserva"].erase(l[0])
			p["scarti"].append(l[0])
	p["mazzo"].append_array(p["scarti"])
	p["scarti"] = []
	_mescola(p["mazzo"])
	S["fianco"] = true
	S["fianco_sq"] = "B"
	_e({"e": "aggiramento", "g": g})
	_dico(g, "%s annuncia l'aggiramento: nuove tessere sul campo, ora deve controllare %d punti obiettivo." % [faz(g), fi["ob"]])
	_fine_turno()

## ricalcola confini e distanze per uno scenario che cambia (aggiramento)
func carica_scenario_da(s: Dictionary) -> void:
	sc = s
	var n: int = sc["tessere"].size()
	adj = []
	dist = []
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

# ============================================================================ fine della partita
func _obiettivi(g: int) -> Array:
	return [sc["ob"][g]]

func bloccata(_g: int) -> bool:
	return false

func raggiunto(g: int, o: Dictionary) -> bool:
	match o["t"]:
		"punti":
			return punti(g) >= o["n"]
		"mp", "mpc":
			if punti_missione(g) < o["n"]:
				return false
			if o.has("fuga"):
				return _su_fuga(g) >= o["fuga"]
			if o.get("fughe", 0) == 1:
				for t in S["fuga"].size():
					if S["fuga"][t] and not _qualcuno(g, t):
						return false
			return true
		"mix":
			return punti(g) + punti_missione(g) >= o["n"]
		"rotta":
			var l := _lista_rotta(g, o)
			var n: int = o.get("n", l.size())
			return l.filter(func(b): return in_rotta(b)).size() >= n and n > 0
		"su":
			return _sul_segnalino(g, o) >= o["n"]
		"o":
			for q in o["l"]:
				if q["t"] == "ctrl_mis":
					for t in S["mis"].size():
						if S["mis"][t] and S["ct"][t][g] == 2:
							return true
				elif q["t"] == "rotta_tutti":
					var tutti := true
					var qualcuno := false
					for b in S["u"]:
						if S["u"][b]["g"] != g and S["u"][b]["st"] == 1:
							qualcuno = true
							if not in_rotta(b):
								tutti = false
					if qualcuno and tutti:
						return true
			return false
	return false

func _qualcuno(g: int, t: int) -> bool:
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] == g and u["st"] == 1 and u["t"] == t and u["r"] == 0:
			return true
	return false

func _su_fuga(g: int) -> int:
	var best := 0
	for t in S["fuga"].size():
		if not S["fuga"][t]:
			continue
		var n := 0
		for b in S["u"]:
			var u: Dictionary = S["u"][b]
			if u["g"] == g and u["st"] == 1 and u["t"] == t and u["r"] == 0:
				n += 1
		best = maxi(best, n)
	return best

## Rotta Totale: tutti i Fucilieri nemici in campo sono in rotta (salvo le eccezioni dello scenario)
func rotta_totale(g: int) -> bool:
	if regola("no_rotta_totale"):
		return false
	var esc: Array = sc["regole"].get("rotta_parziale", [])
	var l: Array = []
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g and fucilieri(b) and u["st"] == 1:
			l.append(b)
	if l.is_empty():
		return false
	if not l.all(func(b): return in_rotta(b)):
		return false
	# se gli unici in rotta sono quelli esclusi, non vale
	var altri := l.filter(func(b): return not esc.has(b))
	return not altri.is_empty() or esc.is_empty()

func impossibile(_g: int, _o: Dictionary) -> bool:
	return false

func controlla_fine() -> void:
	var ordine := [S["turno"], 1 - S["turno"]] if S["turno"] >= 0 else [S["ini"], 1 - S["ini"]]
	for g in ordine:
		if raggiunto(g, sc["ob"][g]):
			_vince(g, _motivo(g))
			return
	for g in ordine:
		if rotta_totale(g):
			_vince(g, "Rotta Totale: tutti i Fucilieri di %s sono in rotta." % faz(1 - g))
			return

func _motivo(g: int) -> String:
	return testo_obiettivo(g).replace("Controlla", "Controllati").replace("Guadagna", "Guadagnati") + "."

func _testo_ob(g: int, o: Dictionary) -> String:
	var elenco := func(l: Array) -> String:
		var n: Array = l.map(nome_pedina)
		return n[0] if n.size() == 1 else ", ".join(n.slice(0, -1)) + " e " + n[-1]
	match o["t"]:
		"punti":
			return "Controlla %d punti obiettivo" % o["n"]
		"mp":
			var s := "Guadagna %d punti missione" % o["n"]
			if o.has("fuga"):
				s += " e tieni %d unità sulla tessera di fuga" % o["fuga"]
			return s
		"mpc":
			var s := "Controlla %d punti missione" % o["n"]
			if o.get("fughe", 0) == 1:
				s += " e tieni un'unità su entrambe le tessere di fuga"
			return s
		"mix":
			return "Controlla %d punti fra obiettivi e punti missione" % o["n"]
		"rotta":
			if o["l"] is String:
				return "Metti in rotta %d unità di %s" % [o["n"], faz(1 - g)]
			if o.has("n"):
				return "Metti in rotta %d fra %s" % [o["n"], elenco.call(o["l"])]
			return "Metti in rotta %s" % elenco.call(o["l"])
		"su":
			if o["l"] is String:
				return "Porta un carro sulla tessera del segnalino missione"
			return "Porta %d fra %s sulla tessera del segnalino missione" % [o["n"], elenco.call(o["l"])]
		"o":
			return "Controlla una tessera con un segnalino missione, oppure metti in rotta tutte le unità di %s" % faz(1 - g)
	return ""

func testo_obiettivo(g: int) -> String:
	return _testo_ob(g, sc["ob"][g])
