class_name Bot
extends IA
## L'avversario del gioco in solitario: ogni carta che pesca viene risolta seguendo, riga per riga,
## la scheda BOT di quel soldato per quella missione (dati/bot.json, dalle carte di Reinforcements).
## Il bot non sceglie la carta per l'iniziativa: gira la prima del mazzo. Se vince, la gioca in più.

static var SCHEDE: Array = []

var _saltate := {}
var _round := -1
var ultima := -1          # riga della scheda appena applicata

static func carica() -> void:
	if SCHEDE.is_empty():
		SCHEDE = JSON.parse_string(FileAccess.get_file_as_string("res://dati/bot.json"))["schede"]

## ci sono le schede per questa missione e questa parte?
static func disponibile(sc: Dictionary, g: int) -> bool:
	carica()
	return sc["gioco"] == "normandia" and not scheda("fu", int(sc["n"]), sc["faz"][g]).is_empty()

static func scheda(tipo: String, n: int, f: String) -> Dictionary:
	carica()
	if f == "lr" or f == "it":
		# mancano le schede del Nordafrica: valgono le più generali
		var gen: String = {"fu": "8A", "es": "17A", "mg": "7A", "mi": "7A", "ce": "24A", "gr": "8A", "at": "8A", "se": "8A", "sm": "8A", "ge": "8A"}.get(tipo, "")
		for q in SCHEDE:
			if q["n"] == gen:
				return q
		return {}
	for q in SCHEDE:
		if q["tipo"] == tipo and (q.get(f, []) as Array).any(func(k): return int(k) == n):
			return q
	return {}

func decidi(m: Motore, g: int) -> Dictionary:
	if m.S["fase"] == "iniziativa":
		var mano: Array = m.S["p"][g]["mano"]
		return {"t": "ini", "g": g, "c": mano[rng.randi() % mano.size()]}
	inizia(m, g)
	return scelta

func inizia(m: Motore, g: int) -> void:
	scelta = {"t": "fine"}
	if _round != m.S["round"]:
		_round = m.S["round"]
		_saltate = {}
	var l: Array = m.S["p"][g]["mano"].filter(func(c): return Motore.chiave(c).substr(3) != "ne" and not _saltate.has(c))
	l.sort_custom(func(a, b): return Motore.tipo_di(a)["ini"] > Motore.tipo_di(b)["ini"])
	for c in l:
		var cmd := _carta(m, g, c)
		if not cmd.is_empty():
			scelta = cmd
			return
		_saltate[c] = true

func passo(_ms: int) -> bool:
	return true

func _tipo(k: String) -> String:
	return {"cs": "cs", "fu": "fu", "es": "es", "mg": "mg"}.get(k.substr(3, 2), k.substr(3, 2))

func _carta(m: Motore, g: int, c: int) -> Dictionary:
	if m.soppressa(c):
		return {"t": "az", "c": c, "i": Motore.RIPRENDI}
	var k := Motore.chiave(c)
	var s := scheda(_tipo(k), int(m.sc["n"]), m.sc["faz"][g])
	if s.is_empty():
		return {}
	return _linee(m, g, c, s["linee"], 0)

func _linee(m: Motore, g: int, c: int, linee: Array, da: int) -> Dictionary:
	for i in range(da, linee.size()):
		var r := _riga(m, g, c, linee[i])
		if not r.is_empty():
			ultima = i
			return r
	return {}

# ---------------------------------------------------------------------------- condizioni
func _qui(m: Motore, c: int) -> int:
	return m.pos_azione(Motore.tipo_di(c)["ped"])

func _amici(m: Motore, g: int, t: int, tranne := "") -> Array:
	return m.in_tessera(t).filter(func(b): return b != tranne and not (b as String).begins_with("v_") and m.S["u"][b]["g"] == g)

func _fuc_nemici(m: Motore, g: int, t: int) -> int:
	return _amici(m, 1 - g, t).filter(func(b): return (b as String).substr(3, 2) == "fu").size()

## tessera al sicuro: il bot non la controlla, o ci sono altri suoi uomini, o nessuno che possa toglierla
func _sicura(m: Motore, g: int, t: int, b: String) -> bool:
	return m.S["ct"][t][g] != 2 or not _amici(m, g, t, b).is_empty() or _fuc_nemici(m, g, t) == 0

func _minacciato(m: Motore, g: int, t: int) -> bool:
	return m.S["ob"][t] > 0 and m.S["ct"][t][g] == 2 and _amici(m, g, t).is_empty() and _fuc_nemici(m, g, t) > 0

func _vera(m: Motore, g: int, c: int, se: String) -> bool:
	if se == "":
		return true
	var S := m.S
	var b: String = Motore.tipo_di(c)["ped"]
	var t := _qui(m, c) if b != "" else -1
	match se:
		"controllata_nemico":
			return (S["ct"][t][0] == 2 or S["ct"][t][1] == 2) and not m.nemici_in(g, t).is_empty()
		"sicura":
			return _sicura(m, g, t, b)
		"non_obiettivo":
			return S["ob"][t] == 0
		"sicura_non_nc":
			return _sicura(m, g, t, b) and not (S["ob"][t] > 0 and S["ct"][t][g] != 2)
		"stessa":
			return not m.nemici_in(g, t).is_empty()
		"stessa_fuc":
			return _fuc_nemici(m, g, t) > 0
		"solo_nemico":
			return not m.nemici_in(g, t).is_empty() and not _amici(m, g, t, b).any(func(q): return (q as String).substr(3, 2) == "fu")
		"nessun_ob_esplorato":
			return not range(S["ob"].size()).any(func(q): return S["ob"][q] > 0 and S["ct"][q][g] > 0)
		"ob_non_esplorato":
			return range(S["ob"].size()).any(func(q): return S["ob"][q] > 0 and S["ct"][q][g] == 0)
		"radio":
			return m.sc["tessere"][t].has("radio") and S["ct"][t][g] == 2 and _fuc_nemici(m, g, t) == 0
		"radio_nemico":
			return m.sc["tessere"][t].has("radio") and _fuc_nemici(m, g, t) > 0
	return false

# ---------------------------------------------------------------------------- righe
func _opz(m: Motore, g: int, c: int, a: String) -> Dictionary:
	for o in m.opzioni_carta(g, c):
		if o["a"] == a:
			return o
	return {}

func _riga(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	if not _vera(m, g, c, r.get("se", "")):
		return {}
	match r["fa"]:
		"controlla", "ricognizione", "nascondi", "comanda":
			var o := _opz(m, g, c, r["fa"])
			return {} if o.is_empty() else {"t": "az", "c": c, "i": o["i"]}
		"attacca", "sopprimi":
			return _fuoco(m, g, c, r)
		"tira":
			# un tiro di dado decide; se una sola delle azioni è possibile si fa quella
			var a := _riga(m, g, c, r["a"])
			var b := _riga(m, g, c, r["b"])
			if a.is_empty() or b.is_empty():
				return b if a.is_empty() else a
			return a if rng.randi_range(1, 10) <= int(r["fino"]) else b
		"muovi":
			return _muovi(m, g, c, r, Motore.tipo_di(c)["ped"])
		"verso":
			return _verso(m, g, c, r, Motore.tipo_di(c)["ped"])
		"allontana":
			var o := _opz(m, g, c, "muovi")
			if o.is_empty():
				return {}
			var l := _ordina(m, g, c, (o["l"] as Array).filter(func(w): return not w.is_empty()).map(func(w): return w[-1]), r["poi"])
			return {} if l.is_empty() else _via(o, c, l[0])
		"rinforza":
			return _rinforza(m, g, c, r)
		"ispira":
			var sq: String = m.squadra(Motore.chiave(c))
			var l: Array = m.S["p"][g]["mano"].filter(func(k): return k != c and m.squadra(Motore.chiave(k)) == sq and Motore.chiave(k).substr(3) != "ne")
			return {} if l.is_empty() else {"t": "ispira2", "c": c}
		"bombarda":
			var o := _opz(m, g, c, "bombarda")
			if o.is_empty():
				return {}
			var qui: int = _pop(m, g, m.S["p"][g]["mira"])
			if qui < 1 or range(m.adj.size()).any(func(t): return _pop(m, g, t) >= qui + 2):
				return {}
			return {"t": "az", "c": c, "i": o["i"], "x": o["l"][0]}
		"punta":
			var o := _opz(m, g, c, "punta")
			if o.is_empty():
				return {}
			var best := 0
			for t in m.adj.size():
				best = maxi(best, _pop(m, g, t))
			var l: Array = o["l"].filter(func(t): return best > 0 and _pop(m, g, t) == best)
			return {} if l.is_empty() else {"t": "az", "c": c, "i": o["i"], "x": l[rng.randi() % l.size()]}
		"guida":
			return _guida(m, g, c, r)
	return {}

func _pop(m: Motore, g: int, t: int) -> int:
	return _amici(m, 1 - g, t).size() - _amici(m, g, t).size()

const PERICOLO := {"mg": 5, "mo": 4, "ce": 3, "fu": 2, "es": 1}

func _fuoco(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, r["fa"])
	if o.is_empty():
		return {}
	var t := _qui(m, c)
	var l: Array = o["l"].filter(func(q):
		if (q["b"] as String).begins_with("v_") or m.S["u"][q["b"]]["g"] == g:
			return false
		if r.has("max") and q["s"] > int(r["max"]):
			return false
		if r.get("chi", "") == "fu" and (q["b"] as String).substr(3, 2) != "fu":
			return false
		if r["fa"] == "sopprimi" and m.S["u"][q["b"]]["s"] == 1:
			return false
		return not (r.get("se", "") in ["stessa", "stessa_fuc", "controllata_nemico", "solo_nemico", "radio_nemico"] and m.pos(q["b"]) != t))
	if l.is_empty():
		return {}
	var per: bool = r.get("per", false)       # prima il più pericoloso, poi il più facile
	var voto := func(q):
		var p: int = PERICOLO.get((q["b"] as String).substr(3, 2), 0)
		return (p * 100 - q["s"] if per else p - q["s"] * 100) + rng.randf()
	var best = l[0]
	var bv := -1e9
	for q in l:
		var v: float = voto.call(q)
		if v > bv:
			bv = v
			best = q
	return {"t": "az", "c": c, "i": o["i"], "x": {"b": best["b"], "o": best["o"]}, "pr": best["p"]}

func _via(o: Dictionary, c: int, t: int) -> Dictionary:
	for w in o["l"]:
		if not w.is_empty() and w[-1] == t:
			return {"t": "az", "c": c, "i": o["i"], "x": w}
	return {}

# ---------------------------------------------------------------------------- mete
## tessere che corrispondono a una voce («minacciato», «nc», ...)
func _voce(m: Motore, g: int, s: String) -> Array:
	var S := m.S
	var r: Array = []
	var prim := 0
	for t in S["ob"].size():
		prim = maxi(prim, S["ob"][t])
	for t in S["ob"].size():
		var ob: bool = S["ob"][t] > 0
		var ok := false
		match s:
			"minacciato": ok = _minacciato(m, g, t)
			"nc": ok = ob and S["ct"][t][g] != 2
			"ne": ok = ob and S["ct"][t][g] == 0
			"ob": ok = ob
			"ob_nemico": ok = ob and S["ct"][t][1 - g] > 0
			"primario": ok = ob and S["ob"][t] == prim
			"fuc_nemico": ok = _fuc_nemici(m, g, t) > 0
			"ingresso_nemico":
				for i in m.sc["ingressi"]:
					if i[0] != m.sc["faz"][g] and i[1] == t:
						ok = true
			_:
				# un elenco di tessere («6A,13B»)
				var id: String = (m.sc["tessere"][t]["id"] as String).substr(1)
				ok = s.trim_suffix("!").split(",").has(id) and (not s.ends_with("!") or S["ct"][t][g] == 0)
		if ok:
			r.append(t)
	return r

## la destinazione secondo le voci A, B, C: la prima che si può raggiungere
func _dove(m: Motore, g: int, c: int, voci: Array, raggio: Array, da: int) -> int:
	for v in voci:
		var l: Array = []
		if v[0] is Array:
			# avvicinarsi alla prima meta esistente fra quelle elencate
			for s in v[0]:
				var mete := _voce(m, g, s)
				if s == "nc" or s == "ne":
					var libere := mete.filter(func(t): return _amici(m, g, t).is_empty())
					if not libere.is_empty():
						mete = libere
				if mete.is_empty():
					continue
				var ora := 99
				for q in mete:
					ora = mini(ora, m.dist[da][q])
				var bd := 99
				for t in raggio:
					var d := 99
					for q in mete:
						d = mini(d, m.dist[t][q])
					if d < bd:
						bd = d
						l = []
					if d == bd:
						l.append(t)
				if bd >= ora:
					l = []
				if not l.is_empty():
					break
		else:
			var mete := _voce(m, g, v[0])
			l = raggio.filter(func(t): return mete.has(t))
		l = _ordina(m, g, c, l, v[1])
		if not l.is_empty():
			return l[0]
	return -1

func _ordina(m: Motore, g: int, c: int, l: Array, poi: Array) -> Array:
	if l.size() < 2:
		return l
	var S := m.S
	var voti := {}
	for t in l:
		var a: Array = []
		for s in poi:
			var v := 0.0
			match s:
				"valore": v = S["ob"][t]
				"copertura": v = m.copertura(t, -1)
				"scoperta": v = -m.copertura(t, -1)
				"men_amici": v = -_amici(m, g, t).size()
				"men_nemici": v = -m.nemici_in(g, t).size()
				"piu_nemici": v = m.nemici_in(g, t).size()
				"piu_fuc": v = _fuc_nemici(m, g, t)
				"senza_fuc": v = 0.0 if _amici(m, g, t).any(func(b): return (b as String).substr(3, 2) == "fu") else 1.0
				"nemico": v = 0.0 if m.nemici_in(g, t).is_empty() else 1.0
				"esplorata": v = 1.0 if S["ct"][t][g] > 0 else 0.0
				"da_esplorare": v = 1.0 if S["ct"][t][g] == 0 else 0.0
				"esplorata_nemico": v = 1.0 if S["ct"][t][1 - g] > 0 else 0.0
				"obiettivo": v = S["ob"][t]
				"primario": v = 1.0 if _voce(m, g, "primario").has(t) else 0.0
				"ingresso": v = -_lontano(m, t, _voce(m, g, "ingresso_nemico"))
				"vicino_nemico", "lontano_nemico", "vicino_fuc", "vicino_miei":
					var d := 99
					for b in S["u"]:
						if S["u"][b]["st"] != 1 or (S["u"][b]["g"] == g) != (s == "vicino_miei") or (s in ["vicino_fuc", "vicino_miei"] and (b as String).substr(3, 2) != "fu"):
							continue
						d = mini(d, m.dist[t][S["u"][b]["t"]])
					v = d if s == "lontano_nemico" else -d
			a.append(v)
		a.append(rng.randf())
		voti[t] = a
	l = l.duplicate()
	l.sort_custom(func(x, y):
		for i in voti[x].size():
			if voti[x][i] != voti[y][i]:
				return voti[x][i] > voti[y][i]
		return false)
	return l

func _muovi(m: Motore, g: int, c: int, r: Dictionary, b: String) -> Dictionary:
	var o := {}
	for a in ["muovi", "esplora", "infiltra"]:
		if o.is_empty():
			o = _opz(m, g, c, a)
	if o.is_empty():
		return {}
	var da := m.pos_azione(b)
	var raggio := {}
	for w in o["l"]:
		if not w.is_empty() and w[-1] >= 0:
			raggio[w[-1]] = true
	var t := _dove(m, g, c, r["voci"], raggio.keys(), da)
	if t < 0:
		return {}
	var vie: Array = o["l"].filter(func(w): return not w.is_empty() and w[-1] == t)
	if vie.any(func(w): return w.size() == 1):
		vie = vie.filter(func(w): return w.size() == 1)
	if vie.size() > 1:
		var prima := _ordina(m, g, c, vie.map(func(w): return w[0]), r.get("via", []))
		vie = vie.filter(func(w): return w[0] == prima[0])
	return {"t": "az", "c": c, "i": o["i"], "x": vie[0]}

## verso il nemico più pericoloso, passando per tessere esplorate
func _verso(m: Motore, g: int, c: int, r: Dictionary, b: String) -> Dictionary:
	var o := _opz(m, g, c, "esplora" if b.substr(3, 2) == "es" else "muovi")
	if o.is_empty():
		return {}
	var da := m.pos_azione(b)
	var w := _passo_verso(m, g, c, o["l"], da, r["poi"])
	return {} if w.is_empty() else {"t": "az", "c": c, "i": o["i"], "x": w}

func _passo_verso(m: Motore, g: int, c: int, vie: Array, da: int, poi: Array) -> Array:
	var meta := -1
	var bv := -1e9
	for q in m.S["u"]:
		var u: Dictionary = m.S["u"][q]
		if u["g"] == g or u["st"] != 1:
			continue
		var v: float = PERICOLO.get((q as String).substr(3, 2), 0) * 100 - m.dist[da][u["t"]] + rng.randf()
		if v > bv:
			bv = v
			meta = u["t"]
	if meta < 0:
		return []
	var l: Array = vie.filter(func(w): return not w.is_empty() and w[-1] >= 0 and m.dist[w[-1]][meta] < m.dist[da][meta])
	if l.is_empty():
		return []
	var md := 99
	for w in l:
		md = mini(md, m.dist[w[-1]][meta])
	l = l.filter(func(w): return m.dist[w[-1]][meta] == md)
	var t: int = _ordina(m, g, c, l.map(func(w): return w[-1]), poi)[0]
	for w in l:
		if w[-1] == t:
			return w
	return []

# ---------------------------------------------------------------------------- comandanti
## i mazzetti di rinforzo del bot (A, B, C e specialisti) sono coperti: si prende una carta a caso
func _rinforza(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, "rinforza")
	if o.is_empty():
		return {}
	var riserva: Array = m.S["p"][g]["riserva"].filter(func(k): return o["l"].has(Motore.chiave(k)))
	var scelte: Array = []
	for d in r["mazzi"]:
		var per := {}
		for k in riserva:
			per.get_or_add(m.squadra(Motore.chiave(k)) if m.squadra(Motore.chiave(k)) != "" else "S", []).append(k)
		if per.is_empty():
			break
		var s: String = d
		if s == "sq":
			s = m.squadra(Motore.chiave(c))
		if not per.has(s):
			s = per.keys()[rng.randi() % per.size()]
		var k: int = per[s][rng.randi() % per[s].size()]
		riserva.erase(k)
		scelte.append(Motore.chiave(k))
	return {} if scelte.is_empty() else {"t": "az", "c": c, "i": o["i"], "x": scelte.slice(0, o["x"])}

## la Guida di Plotone rinforza, poi fa muovere un Fuciliere, un Cecchino o una Mitragliatrice
func _guida(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, "dirigi")
	if o.is_empty():
		return {}
	var n := int(m.sc["n"])
	for tipo in ["fu", "ce"]:
		var s := scheda(tipo, n, m.sc["faz"][g])
		if s.is_empty():
			continue
		var righe: Array = s["linee"].filter(func(q): return q["fa"] == "muovi")
		var uomini: Array = m.S["u"].keys().filter(func(b): return m.S["u"][b]["g"] == g and m.S["u"][b]["st"] == 1 and m.S["u"][b]["s"] == 0 and (b as String).substr(3, 2) == tipo)
		uomini.shuffle()
		for b in uomini:
			var t: int = m.S["u"][b]["t"]
			for riga in righe:
				if not _vera_per(m, g, b, riga.get("se", "")):
					continue
				var vie: Array = o["l"].filter(func(q): return q["b"] == b)
				var meta := _dove(m, g, c, riga["voci"], vie.map(func(q): return q["p"][-1]), t)
				for q in vie:
					if q["p"][-1] == meta:
						return {"t": "az", "c": c, "i": o["i"], "x": q}
	for s in "abc":
		var b: String = m.sc["faz"][g] + "_mg" + s
		if not m.S["u"].has(b) or m.S["u"][b]["st"] != 1 or m.S["u"][b]["s"] == 1:
			continue
		var w := _passo_verso(m, g, c, o["l"].filter(func(q): return q["b"] == b).map(func(q): return q["p"]), m.S["u"][b]["t"], ["copertura"])
		if not w.is_empty():
			return {"t": "az", "c": c, "i": o["i"], "x": {"b": b, "p": w}}
	return {}

func _vera_per(m: Motore, g: int, b: String, se: String) -> bool:
	var t: int = m.S["u"][b]["t"]
	match se:
		"", "ob_non_esplorato", "nessun_ob_esplorato": return true
		"sicura", "radio_nemico": return _sicura(m, g, t, b)
		"non_obiettivo": return m.S["ob"][t] == 0
		"sicura_non_nc": return _sicura(m, g, t, b) and not (m.S["ob"][t] > 0 and m.S["ct"][t][g] != 2)
	return false

# ---------------------------------------------------------------------------- le schede in italiano
const NOMI := {"fu": "Fuciliere", "es": "Esploratore", "mg": "Mitragliere", "cs": "Caposquadra", "ps": "Sergente di Plotone", "pg": "Guida di Plotone", "mo": "Mortaio", "ce": "Cecchino"}
const T_SE := {"controllata_nemico": "Tessera controllata (da chiunque) con nemici sopra", "sicura": "Tessera al sicuro", "non_obiettivo": "La tessera non è un obiettivo",
	"sicura_non_nc": "Tessera al sicuro e non è un obiettivo da prendere", "stessa": "Nemico sulla stessa tessera", "stessa_fuc": "Fucilieri nemici sulla tessera",
	"solo_nemico": "Nemici sulla tessera e nessun altro Fuciliere amico", "nessun_ob_esplorato": "Nessun obiettivo ancora esplorato", "ob_non_esplorato": "C'è un obiettivo non esplorato",
	"radio": "Tessera della radio controllata, senza Fucilieri nemici", "radio_nemico": "Tessera della radio con Fucilieri nemici"}
const T_VOCE := {"minacciato": "obiettivo minacciato", "nc": "obiettivo da controllare", "ne": "obiettivo da esplorare", "ob": "obiettivo", "ob_nemico": "obiettivo esplorato dal nemico",
	"primario": "obiettivo principale", "fuc_nemico": "Fucilieri nemici", "ingresso_nemico": "ingresso nemico"}
const T_POI := {"valore": "valore", "copertura": "copertura", "scoperta": "meno copertura", "men_amici": "meno amici", "men_nemici": "meno nemici", "piu_nemici": "più nemici", "piu_fuc": "più Fucilieri nemici",
	"senza_fuc": "senza Fucilieri amici", "nemico": "nemici presenti", "esplorata": "esplorata", "da_esplorare": "da esplorare", "esplorata_nemico": "esplorata dal nemico", "obiettivo": "obiettivo",
	"primario": "principale", "ingresso": "ingresso nemico", "vicino_nemico": "vicino al nemico", "lontano_nemico": "lontano dal nemico", "vicino_fuc": "vicino ai Fucilieri nemici", "vicino_miei": "vicino ai propri Fucilieri"}

static func _nome_voce(s: String) -> String:
	return T_VOCE[s] if T_VOCE.has(s) else ("tessera " + s.trim_suffix("!").replace(",", ", ") + (" se da esplorare" if s.ends_with("!") else ""))

static func _poi(l: Array) -> String:
	return "" if l.is_empty() else " (" + ", poi ".join(l.map(func(q): return T_POI[q])) + ")"

static func _mazzi(l: Array) -> String:
	return ", ".join(l.map(func(q): return {"?": "un mazzetto a caso", "S": "specialisti", "sq": "la sua squadra"}.get(q, "squadra " + q)))

## testo di una riga: [condizione, azione]
static func testo_riga(r: Dictionary) -> Array:
	var se: String = T_SE.get(r.get("se", ""), "")
	var s := ""
	match r["fa"]:
		"controlla": s = "Controlla" if r.get("se", "") != "radio" else "aumenta di 1 il valore dell'obiettivo"
		"ricognizione": s = "Ricognizione, se ha una Nebbia di Guerra"
		"nascondi": s = "Nascondi"
		"comanda": s = "Comanda 2"
		"attacca", "sopprimi":
			if r.has("max"):
				se = "%s con difesa totale di %d o meno" % ["Fucilieri nemici" if r.get("chi", "") == "fu" else ("Nemico" if r["fa"] == "attacca" else "Nemico non soppresso"), int(r["max"])]
			s = ("Attacca" if r["fa"] == "attacca" else "Sopprimi") + (" il più pericoloso" if r.get("per", false) else "")
		"tira":
			s = "Dado 1-%d: %s. %d-10: %s" % [int(r["fino"]), testo_riga(r["a"])[1], int(r["fino"]) + 1, testo_riga(r["b"])[1]]
		"muovi":
			var l: Array = []
			for i in r["voci"].size():
				var v: Array = r["voci"][i]
				l.append("%s) %s%s" % ["ABCD"[i], "più vicino a: " + ", ".join((v[0] as Array).map(_nome_voce)) if v[0] is Array else _nome_voce(v[0]), _poi(v[1])])
			s = "Muovi verso\n" + "\n".join(l)
		"verso": s = "Muovi verso il nemico più pericoloso" + _poi(r["poi"])
		"allontana": s = "Muovi in una tessera vicina esplorata" + _poi(r["poi"])
		"rinforza": s = "Rinforza: " + _mazzi(r["mazzi"])
		"ispira": s = "Ispira le prossime 2 carte della sua squadra: agiscono due volte"
		"bombarda":
			se = "La tessera puntata è la più affollata di nemici"
			s = "Bombarda"
		"punta":
			se = "La più affollata è a 3 o più tessere"
			s = "Punta quella tessera"
		"guida": s = "Muove un Fuciliere o un Cecchino come dice la sua scheda, altrimenti una Mitragliatrice verso il nemico"
	return [se, s]
