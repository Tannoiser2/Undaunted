class_name IACallisto
extends IA
## Avversario per Undaunted 2200: Callisto. Stesso modo di ragionare dell'IA dei giochi della Seconda guerra
## mondiale (prova ogni ordine su una copia onesta della partita e valuta la posizione che ne risulta), ma con una
## valutazione pensata per Callisto: spazi irregolari, dadi secondo l'altezza, strutture, mech, obiettivi propri
## di ogni missione (civili, prigioniero, capsule, bunker, fuga dei mech).

const PESO_C := {"arm": 12.0, "mech": 13.5, "pers": 8.0}
const VITA_C := [0.35, 0.8, 1.1, 1.3, 1.45, 1.55, 1.62]

func _init(l := 1, seme := -1) -> void:
	super._init(l, seme)
	P["dottrina"] = 0.0

func inizia(m: Motore, g: int) -> void:
	_m = _copia_onesta(m, g)
	_g = g
	_mira_mia = {}
	_esposti = {}
	_ne_avevo = {}
	_base = valuta(_m, g)
	_fila = mosse(_m, g)
	_voti = []
	_secondi = []
	_fase = 0
	_indice = 0
	scelta = {}

# ============================================================================ valutazione
func valuta(m: Motore, g: int) -> float:
	if m.S["fase"] == "fine":
		return 1000.0 if m.S["esito"]["v"] == g else -1000.0
	var vite := _vite(m)
	return _lato(m, g, vite) - _lato(m, 1 - g, vite) * 0.95 \
		- _rischio(m, g, vite) * carattere["prudenza"] * 1.1 + _rischio(m, 1 - g, vite) * 0.85 * carattere["fuoco"]

func _peso(m: Motore, b: String) -> float:
	if Motore.corazzata(b):
		return PESO_C["mech"] if b.begins_with("lf") else PESO_C["arm"]
	return PESO_C["pers"]

func _vita_u(m: Motore, b: String, vite: PackedInt32Array) -> int:
	var n := 0
	for k in Motore.tipi_unita(b):
		n += vite[k]
	return n

## quanto vale per g la sua parte di partita
func _lato(m: Motore, g: int, vite: PackedInt32Array) -> float:
	var v := 0.0
	# reparti vivi e loro carte
	for b in m.S["u"]:
		var u: Dictionary = m.S["u"][b]
		if u["g"] != g or u["st"] >= 2:
			continue
		var n := mini(_vita_u(m, b, vite), 6)
		v += _peso(m, b) * VITA_C[n] * (1.0 if u["st"] == 1 else 0.8) * P["unita"]
		if u["st"] == 1 and u["s"] == 1:
			v -= 2.2 if not u.get("spento", 0) else 0.6
	# mazzo: le interferenze lo appesantiscono
	var p: Dictionary = m.S["p"][g]
	var ne := 0
	var tot := 0
	for z in ["mano", "scarti", "mazzo", "gioco"]:
		for c in p[z]:
			tot += 1
			if Motore.chiave(c).ends_with("_ne"):
				ne += 1
	v -= 34.0 * float(ne) / maxf(6.0, tot) * P["peso_mazzo"]
	# obiettivi
	var ob: Dictionary = m.sc["ob"][g]
	var meglio := 0.0
	var somma := 0.0
	for o in (ob["l"] if ob["t"] == "una" else [ob]):
		var q := _progresso_c(m, g, o, vite)
		meglio = maxf(meglio, q)
		somma += q
	v += meglio * 0.75 + somma * 0.25
	return v

func _progresso_c(m: Motore, g: int, o: Dictionary, vite: PackedInt32Array) -> float:
	var neut: Array = m.S["p"][g]["neut"]
	var n: float = maxf(1.0, o.get("n", 1))
	match o["t"]:
		"punti", "pv":
			var gia: float = m.punti(g) + (neut.size() if o["t"] == "pv" else 0)
			return _curva(gia / n) * P["punti"] * 0.55 + _accosta(m, g, vite) * P["accosta"] * 9.0
		"neutralizza":
			var f := 0.0
			for b in m.S["u"]:
				var u: Dictionary = m.S["u"][b]
				if u["g"] == g or (o.has("mech") and not Motore.corazzata(b)):
					continue
				if u["st"] >= 2:
					f += 1.0 if neut.has(b) else 0.0
				else:
					f += 0.22 * pow(0.55, _vita_u(m, b, vite))
			return _curva(f / n) * 160.0
		"civili":
			var f: float = m.S["p"][g]["salvi"]
			return _curva(f / n) * 170.0 + _verso(m, g, func(t): return m.S["civ"][t] == "civile", true) * 7.0
		"distruggi":
			var f: float = m.S["p"][g]["dist"].get(o["s"], 0)
			return _curva(f / n) * 170.0 + _verso(m, g, func(t): return m.S["str"][t] == o["s"], false, true) * 6.0
		"prigioniero":
			var pr := -1
			for t in m.adj.size():
				if m.S["civ"][t] == "prigioniero":
					pr = t
			if pr < 0:
				return 0.0
			var d := 99
			for t in m.adj.size():
				if m.S["str"][t] == "capsula":
					d = mini(d, m.dist_mossa(pr, t))
			var v := (1.0 - minf(d, 10) / 10.0) * 120.0
			# qualcuno dei Breakers vicino al prigioniero per portarlo via
			var vic := 9
			for b in m.S["u"]:
				var u: Dictionary = m.S["u"][b]
				if u["g"] == g and u["st"] == 1 and not Motore.corazzata(b):
					vic = mini(vic, m.dist_mossa(u["t"], pr))
			return v + (9 - vic) * 3.0
		"fuga":
			var f: float = m.S["p"][g]["fuggite"].size()
			var v := _curva(f / n) * 170.0
			for b in m.S["u"]:
				var u: Dictionary = m.S["u"][b]
				if u["g"] == g and u["st"] == 1 and Motore.corazzata(b):
					var d := 9
					for t in m.adj.size():
						if m.sc["tessere"][t].get("uscita", 0):
							d = mini(d, m.dist_mossa(u["t"], t))
					v += (9 - d) * (1.5 if u.get("spento", 0) else 4.0)
			# avvicinarsi ai mech spenti per riaccenderli
			v += _verso(m, g, func(t): return m.S["u"].keys().any(func(b): return m.S["u"][b]["t"] == t and m.S["u"][b].get("spento", 0)), true) * 6.0
			return v
	return 0.0

func _curva(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * (0.6 + 0.4 * x)

## vicinanza ai punti obiettivo ancora da prendere di chi può prenderne il controllo
func _accosta(m: Motore, g: int, _vite) -> float:
	var v := 0.0
	var chi := _controllori(m, g)
	for t in m.adj.size():
		var o: int = m.S["ob"][t]
		if o <= 0:
			continue
		if m.S["ct"][t][g] == 2:
			# tenerlo: qualcuno sul posto aiuta
			v += o * (0.6 if chi.any(func(q): return q == t) else 0.0)
			continue
		var d := 9
		for q in chi:
			d = mini(d, m.dist_mossa(q, t) + (0 if m.S["ct"][t][g] > 0 else 1))
		v += o * (9 - mini(d, 9)) / 9.0 * (1.3 if m.S["ct"][t][1 - g] == 2 else 1.0)
	return v

## spazi dove si trovano (o entrano) le mie unità capaci di CONTROLLA
func _controllori(m: Motore, g: int) -> Array:
	var r: Array = []
	for b in m.S["u"]:
		var u: Dictionary = m.S["u"][b]
		if u["g"] != g or u["st"] >= 2:
			continue
		var ok := false
		for k in Motore.tipi_unita(b):
			for a in Motore.D["tipi"][Motore.TL[k]]["az"]:
				if a["a"] == "controlla":
					ok = true
		if ok:
			r.append(u["t"] if u["st"] == 1 else m.ingresso(b))
	return r.filter(func(t): return t >= 0)

## avvicinamento delle mie unità agli spazi che soddisfano una condizione
func _verso(m: Motore, g: int, cond: Callable, solo_controllo := false, solo_corazzate_o_attacco := false) -> float:
	var mete: Array = []
	for t in m.adj.size():
		if cond.call(t):
			mete.append(t)
	if mete.is_empty():
		return 0.0
	var l: Array = _controllori(m, g) if solo_controllo else []
	if not solo_controllo:
		for b in m.S["u"]:
			var u: Dictionary = m.S["u"][b]
			if u["g"] == g and u["st"] == 1:
				if solo_corazzate_o_attacco and not _ha_xv(b):
					continue
				l.append(u["t"])
	var v := 0.0
	for t in mete:
		var d := 9
		for q in l:
			d = mini(d, m.dist_mossa(q, t))
		v += (9 - mini(d, 9)) / 9.0
	return v

func _ha_xv(b: String) -> bool:
	for k in Motore.tipi_unita(b):
		for a in Motore.D["tipi"][Motore.TL[k]]["az"]:
			if a.get("xv", 0) > 0:
				return true
	return false

## colpi che i reparti di g rischiano di prendere al prossimo turno nemico
func _rischio(m: Motore, g: int, vite: PackedInt32Array) -> float:
	var r := 0.0
	var nemici: Array = []
	for e in m.S["u"]:
		var u: Dictionary = m.S["u"][e]
		if u["g"] != g and u["st"] == 1 and u["s"] == 0:
			nemici.append(e)
	if nemici.is_empty():
		return 0.0
	var ob_n := 1.0
	for o in (m.sc["ob"][1 - g]["l"] if m.sc["ob"][1 - g]["t"] == "una" else [m.sc["ob"][1 - g]]):
		if o["t"] == "neutralizza" or o["t"] == "pv":
			ob_n = 1.6
	for b in m.S["u"]:
		var u: Dictionary = m.S["u"][b]
		if u["g"] != g or u["st"] != 1:
			continue
		var p1 := 0.0
		var p2 := 0.0
		for e in nemici:
			var te: int = m.S["u"][e]["t"]
			var d: int = m.dist[te][u["t"]]
			if d >= 99:
				continue
			var best := 0.0
			for k in Motore.tipi_unita(e):
				if m.S["p"][1 - g]["riserva"].size() >= 0 and vite[k] == 0:
					continue
				for a in Motore.D["tipi"][Motore.TL[k]]["az"]:
					if not a["a"] in ["attacca", "impulso"]:
						continue
					var nd: int = a.get("xv", 0) if Motore.corazzata(b) else a["x"]
					if nd <= 0 or (a.has("r") and d > a["r"]):
						continue
					var sv: int = m.serve("attacca", te, b)
					best = maxf(best, Motore.prob_f(nd, sv, m.facce(te, u["t"])))
			if best > p1:
				p2 = p1
				p1 = best
			elif best > p2:
				p2 = best
		var pr := 1.0 - (1.0 - p1) * (1.0 - p2 * 0.6)
		var n := _vita_u(m, b, vite)
		var perdita: float = _peso(m, b) * (VITA_C[mini(n, 6)] - (VITA_C[mini(n - 1, 6)] if n > 0 else 0.0))
		if n == 0:
			perdita = _peso(m, b) * 0.8 + 22.0 * ob_n
		r += pr * perdita * 0.55
	return r

func _pregio(m: Motore, g: int, k: String) -> float:
	var t: Dictionary = Motore.D["tipi"][k]
	if t["ini"] == 1 and t["az"].is_empty():
		return 0.0
	if t["cmd"]:
		return 1.5 if t["ini"] >= 8 else 1.2
	var u: Dictionary = m.S["u"][t["ped"]]
	if u["st"] >= 2:
		return 0.0
	return 1.0 if u["st"] == 1 else 0.85

func _bisogno(m: Motore, g: int, k: String, ne_ho: int) -> float:
	var t: Dictionary = Motore.D["tipi"][k]
	if t["cmd"]:
		return 3.5 + _pregio(m, g, k)
	var u: Dictionary = m.S["u"][t["ped"]]
	if u["st"] >= 2:
		return 0.0
	var v: float = _peso(m, t["ped"]) / 4.0
	v *= [1.7, 1.2, 0.85, 0.6, 0.42, 0.3][mini(_vita_u(m, t["ped"], _vite(m)), 5)]
	if u["st"] == 0:
		v *= 0.7
	return v

## per i rinforzi conta la vita dell'unità intera (un mech ha tre tipi di carta)
func _rinforzi(m: Motore, g: int, o: Dictionary) -> Array:
	var l: Array = []
	var presi := {}
	for i in o["x"]:
		var best := ""
		var bv := 1.1
		for k in o["l"]:
			if m.in_riserva(g, k) - presi.get(k, 0) <= 0:
				continue
			var v := _bisogno(m, g, k, presi.get(k, 0)) * (0.6 if presi.has(k) else 1.0) * _snello(m, g)
			if v > bv:
				bv = v
				best = k
		if best == "":
			break
		l.append(best)
		presi[best] = presi.get(best, 0) + 1
	return l

# ============================================================================ ordini possibili
func mosse(m: Motore, g: int) -> Array:
	var r: Array = []
	var visti := {}
	for c in m.S["p"][g]["mano"]:
		var ch: int = c >> 4
		if visti.has(ch):
			continue
		visti[ch] = true
		for o in m.opzioni_carta(g, c):
			var cmd := {"t": "az", "c": c, "i": o["i"]}
			match o["m"]:
				"no":
					r.append(cmd)
				"riserva":
					var l := _rinforzi(m, g, o)
					if not l.is_empty():
						r.append(cmd.merged({"x": l}))
				"gioco":
					var gia := {}
					for k in o["l"]:
						if not gia.has(k >> 4) and not Motore.D["tipi"][Motore.chiave(k)].get("cmd", false):
							gia[k >> 4] = true
							r.append(cmd.merged({"x": [k]}))
				"traccia":
					for l in _tracce(m, g, o):
						r.append(cmd.merged({"x": l}))
				"bersaglio":
					for q in o["l"]:
						r.append(cmd.merged({"x": {"b": q["b"], "o": q["o"]}, "pr": q["p"]}))
				"tessera":
					var az: Dictionary = m.azione(c, o["i"])
					for t in o["l"]:
						r.append(cmd.merged({"x": t, "pr": _prob_area(m, g, c, o["i"], t)}))
				"dirigi":
					for q in o["l"]:
						r.append(cmd.merged({"x": q}))
				_:
					for q in o["l"]:
						r.append(cmd.merged({"x": q}))
	return r

func _prob_area(m: Motore, g: int, c: int, i: int, t: int) -> float:
	var az: Dictionary = m.azione(c, i)
	var b: String = Motore.tipo_di(c)["ped"]
	var da: int = m.pos_azione(b)
	var l: Array = m._bersagli_area(g, az, da, t)
	if l.is_empty():
		return 0.0
	var p := 0.0
	for q in l:
		var n: int = az.get("xv", 0) if Motore.corazzata(q) else az["x"]
		p += Motore.prob_f(n, m.serve("attacca", da, q), m.facce(da, t))
	return p / l.size()

## tracciati sensati per TRACCIA: catene di spazi non ancora esplorati verso gli obiettivi
func _tracce(m: Motore, g: int, o: Dictionary) -> Array:
	var mete: Array = []
	for t in m.adj.size():
		if m.S["ob"][t] > 0 and m.S["ct"][t][g] < 2:
			mete.append(t)
	if mete.is_empty():
		for b in m.S["u"]:
			if m.S["u"][b]["g"] != g and m.S["u"][b]["st"] == 1:
				mete.append(m.S["u"][b]["t"])
	var inizi: Array = o["l"].filter(func(t): return m.S["ct"][t][g] == 0 and o["da"].any(func(q): return q == t or m.adj[q].has(t)))
	var r: Array = []
	for s in inizi.slice(0, 5):
		var l: Array = [s]
		while l.size() < o["x"]:
			var best := -1
			var bv := 999
			for q in l:
				for t in m.adj[q]:
					if l.has(t) or m.S["ct"][t][g] > 0 or not o["l"].has(t):
						continue
					var d := 99
					for x in mete:
						d = mini(d, m.dist_mossa(t, x))
					if d < bv:
						bv = d
						best = t
			if best < 0:
				break
			l.append(best)
		r.append(l)
	return r

func _guadagno_base(m: Motore, g: int, cmd: Dictionary, base: float) -> float:
	var c := m.copia()
	c.muto = true
	c.forza = 1
	if c.esegui(cmd).is_empty():
		return -99.0
	var v := valuta(c, g) - base
	if cmd.has("pr"):
		v = v * cmd["pr"]
		# un tiro mancato non costa niente, ma la carta è spesa: chi ha poche probabilità aspetta
		if cmd["pr"] < 0.2:
			v -= 0.6
	if cmd["i"] == Motore.RIPARO:
		v = v * 0.8 - 0.6
	return v

# ============================================================================ iniziativa
func iniziativa(m: Motore, g: int) -> Dictionary:
	var c := _copia_onesta(m, g)
	c.S["fase"] = "turno"
	c.S["turno"] = g
	var base := valuta(c, g)
	var uso := {}
	for q in mosse(c, g):
		if q["i"] == Motore.RIPARO:
			continue
		uso[q["c"] >> 4] = maxf(uso.get(q["c"] >> 4, 0.0), _guadagno(c, g, q, base))
	var imp := 5.0
	for q in 2:
		var ob: Dictionary = m.sc["ob"][q]
		for o in (ob["l"] if ob["t"] == "una" else [ob]):
			if o["t"] == "punti":
				var manca: int = o["n"] - m.punti(q)
				imp += 7.0 if manca <= 1 else (4.0 if manca <= 2 else 1.5)
	var pool: Array = m.S["p"][1 - g]["mano"] + m.S["p"][1 - g]["mazzo"]
	var best := -1
	var bv := -999.0
	for k in m.S["p"][g]["mano"]:
		var ini: int = Motore.tipo_di(k)["ini"]
		var vinte := 0.0
		for q in pool:
			var i2: int = Motore.tipo_di(q)["ini"]
			vinte += 1.0 if ini > i2 or (ini == i2 and m.S["ini"] == g) else 0.0
		var pr: float = vinte / maxf(1.0, pool.size())
		var v: float = pr * imp - uso.get(k >> 4, 0.0) * 0.8 + rng.randf_range(0.0, [5.0, 1.0, 0.4][livello])
		if v > bv:
			bv = v
			best = k
	return {"t": "ini", "g": g, "c": best}
