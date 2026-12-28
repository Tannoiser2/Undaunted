class_name Bot
extends IA
## L'avversario del gioco in solitario: ogni carta che pesca viene risolta seguendo, riga per riga,
## la scheda BOT di quel soldato per quella missione (dati/bot.json, dalle carte di Reinforcements).
## Il bot non sceglie la carta per l'iniziativa: gira la prima del mazzo. Se vince, la gioca in più.

static var SCHEDE: Array = []

var _saltate := {}
var _round := -1
var _posti_cambiati := 0
var _piano: Array = []
var _segue: Array = []
var _dopo := {}           # carte da risolvere dopo tutte le altre -> riga da cui ripartire
var _dopo_ora := -1
var ultima_prova := 0
var ultima := -1          # riga della scheda appena applicata
var tracce: Array = []    # il ragionamento dell'ultima decisione, una voce per carta esaminata
var _tr := {}             # voce in corso: {c, tipo, righe {riga: esito}, riga, dado, meta, nota}
var _dado := 0
var _meta := ""
var _nota := ""

static func carica() -> void:
	if SCHEDE.is_empty():
		SCHEDE = JSON.parse_string(FileAccess.get_file_as_string("res://dati/bot.json"))["schede"]

## ci sono le schede per questa missione e questa parte?
static func disponibile(sc: Dictionary, g: int) -> bool:
	if sc["gioco"] == "callisto":
		return false
	carica()
	return not scheda("sp" if sc["faz"][g] == "it" else ("te" if sc["faz"][g] == "lr" else "ps"), numero(sc), sc["faz"][g]).is_empty()

static func scheda(tipo: String, n: int, f: String) -> Dictionary:
	carica()
	for q in SCHEDE:
		if q["tipo"] == tipo and (q.get(f, []) as Array).any(func(k): return int(k) == n):
			return q
	return {}

## numero con cui le schede chiamano la missione: le versioni «più» vanno da 101 a 111
static func numero(sc: Dictionary) -> int:
	var s: String = sc["n"]
	return int(s) if s.is_valid_int() else 100 + int(s.lstrip("P"))

func decidi(m: Motore, g: int) -> Dictionary:
	if m.S["fase"] == "iniziativa":
		var mano: Array = m.S["p"][g]["mano"]
		return {"t": "ini", "g": g, "c": mano[rng.randi() % mano.size()]}
	if m.S["fase"] == "posa":
		return posa(m)
	inizia(m, g)
	return scelta

## ogni carta può salire, scendere o cambiare posto al massimo quattro volte: di più sarebbe un giro a vuoto
var _saliscendi := {}
func inizia(m: Motore, g: int) -> void:
	if _round != m.S["round"]:
		_saliscendi = {}
	_decidi(m, g)
	if scelta["t"] == "vei":
		_saliscendi[scelta["c"]] = _saliscendi.get(scelta["c"], 0) + 1

func _decidi(m: Motore, g: int) -> void:
	scelta = {"t": "fine"}
	tracce = []
	if _round != m.S["round"]:
		_round = m.S["round"]
		_saltate = {}
		_posti_cambiati = 0
		_dopo = {}
		_piano = []
		_segue = []
	# mosse già decise della stessa carta (scendi, muovi, sali)
	while not _piano.is_empty():
		var cmd := _mossa_piano(m, g, _piano.pop_front())
		if not cmd.is_empty():
			scelta = cmd
			_tr["nota"] = "Continua la manovra decisa prima."
			_tr["meta"] = ""
			tracce.append(_tr.duplicate(true))
			return
		_piano = []
	# la carta continua da un'altra riga («esci, poi III»)
	if not _segue.is_empty():
		var c: int = _segue[0]
		var da: int = _segue[1]
		_segue = []
		var a: Dictionary = m.S["att"]
		if not a.is_empty() and a["c"] == c and not a["fatto"]:
			var cmd := _carta(m, g, c, da)
			tracce.append(_tr.duplicate(true))
			if not cmd.is_empty():
				scelta = cmd
				return
	var l: Array = m.S["p"][g]["mano"].filter(func(c): return Motore.chiave(c).substr(3) != "ne" and not _saltate.has(c))
	# senza più nemici in campo le schede non bastano: si va a prendere ciò che manca
	if not m.S["u"].values().any(func(u): return u["g"] != g and u["st"] == 1):
		super.inizia(m, g)
		while not super.passo(1000):
			pass
		# cambiare posto è gratis: non più di due volte per round, o non finirebbe mai
		if scelta["t"] == "vei":
			_posti_cambiati += 1
			if _posti_cambiati > 2:
				scelta = {"t": "fine"}
		return
	var voto := func(c): return _iniz(m, g, c) - (100 if _dopo.has(c) else 0)
	l.sort_custom(func(a, b): return voto.call(a) > voto.call(b))
	for c in l:
		var cmd := _carta(m, g, c, _dopo.get(c, 0))
		tracce.append(_tr.duplicate(true))
		if not cmd.is_empty():
			scelta = cmd
			return
		if not _dopo.has(c) or _dopo_ora != c:
			_saltate[c] = true
		_dopo_ora = -1

func _iniz(m: Motore, g: int, c: int) -> int:
	var s := scheda(_tipo(Motore.chiave(c)), numero(m.sc), m.sc["faz"][g])
	return int(s.get("ini", Motore.tipo_di(c)["ini"]))

func passo(_ms: int) -> bool:
	return true

func _tipo(k: String) -> String:
	return {"cs": "cs", "fu": "fu", "es": "es", "mg": "mg"}.get(k.substr(3, 2), k.substr(3, 2))

var _x := {}              # regole del solitario per la parte che gioca
var _chi := ""            # pedina della carta in corso
func _carta(m: Motore, g: int, c: int, da := 0) -> Dictionary:
	_x = m.dati_solo(g)
	_chi = Motore.tipo_di(c)["ped"]
	if da == 0 or _tr.get("c", -1) != c:
		_tr = {"c": c, "g": g, "righe": {}}
	_tr.merge({"tipo": _tipo(Motore.chiave(c)), "riga": -1, "dado": 0, "meta": "", "nota": ""}, true)
	if m.soppressa(c):
		return {"t": "az", "c": c, "i": Motore.RIPRENDI}
	var k := Motore.chiave(c)
	var s := scheda(_tipo(k), numero(m.sc), m.sc["faz"][g])
	if s.has("come") and _vera(m, g, c, s["come"][0]):
		s = scheda(s["come"][1], numero(m.sc), m.sc["faz"][g])
		_tr["tipo"] = s.get("tipo", _tr["tipo"])
	if s.is_empty():
		return {}
	# chi resta al volante al posto dell'autista guida come avrebbe fatto lui
	var v := _vei(m, _chi) if _chi != "" else ""
	if da == 0 and v != "" and _x.get("guida", {}).has(v) and k.substr(3, 2) != _x["guida"][v] and m.posti_di(_chi).has(0):
		var sost: Array = scheda(_x["guida"][v], numero(m.sc), m.sc["faz"][g]).get("linee", [])
		for i in sost.size():
			if sost[i]["fa"] == "conduci":
				_meta = ""
				var cmd := _riga(m, g, c, sost[i])
				if not cmd.is_empty():
					ultima = i
					_tr.merge({"tipo": _x["guida"][v], "riga": i, "meta": _meta, "nota": "Sta alla guida: segue la scheda dell'autista."}, true)
					return cmd
	return _linee(m, g, c, s["linee"], da)

func _linee(m: Motore, g: int, c: int, linee: Array, da: int) -> Dictionary:
	for i in range(da, linee.size()):
		if linee[i]["fa"] == "dopo":
			if not _dopo.has(c):
				_dopo[c] = i + 1
				_dopo_ora = c
				_tr["righe"][i] = "dopo"
				return {}
			_tr["righe"][i] = "no"
			continue
		ultima_prova = i
		_dado = 0
		_meta = ""
		_nota = ""
		var r := _riga(m, g, c, linee[i])
		if not r.is_empty():
			ultima = i
			_tr["righe"][i] = "si"
			_tr.merge({"riga": i, "dado": _dado, "meta": _meta, "nota": _nota}, true)
			return r
		_tr["righe"][i] = "no" if _vera(m, g, c, linee[i].get("se", "")) else "falsa"
	return {}

# ---------------------------------------------------------------------------- condizioni
func _qui(m: Motore, c: int) -> int:
	return m.pos_azione(Motore.tipo_di(c)["ped"])

func _amici(m: Motore, g: int, t: int, tranne := "") -> Array:
	return m.S["u"].keys().filter(func(b): return b != tranne and m.S["u"][b]["st"] == 1 and m.S["u"][b]["t"] == t and m.S["u"][b]["g"] == g and m.S["nasc"] != b)

func _fuc_nemici(m: Motore, g: int, t: int) -> int:
	return _amici(m, 1 - g, t).filter(func(b): return _ha(b, "controlla")).size()

## la pedina ha questa azione sulla sua carta?
static func _ha(b: String, a: String) -> bool:
	return Motore.D["tipi"][b]["az"].any(func(q): return q["a"] == a)

## valore dell'obiettivo in una tessera, strutture comprese
func _ob(m: Motore, t: int) -> int:
	if _x.has("niente") and (m.sc["tessere"][t]["id"] as String).substr(1) == _x["niente"]:
		return 0
	return m.S["ob"][t] + (Motore.D["strutture"][m.S["str"][t]][1] if m.S["str"][t] != "" else 0)

## obiettivo che il bot non ha ancora in mano (per gli LRDG le strutture restano da distruggere)
func _da_prendere(m: Motore, g: int, t: int) -> bool:
	if g == 0 and m.S["str"][t] != "" and _ob(m, t) > 0:
		return true
	return _ob(m, t) > 0 and m.S["ct"][t][g] != 2

func _vei(m: Motore, b: String) -> String:
	return m.S["u"][b]["v"] if b != "" and m.S["u"][b]["st"] == 1 else ""

func _danno(m: Motore, b: String) -> int:
	var v := _vei(m, b)
	return m.S["v"][v]["d"] if v != "" else -1

## veicoli con nemici a bordo
func _vei_nemici(m: Motore, g: int) -> Array:
	return m.S["v"].keys().filter(func(v): return m.S["v"][v]["st"] == 1 and m.a_bordo(v).any(func(b): return m.S["u"][b]["g"] != g))

## dove si vince: le strutture da distruggere o gli obiettivi da prendere, poi le uscite
func _traguardo(m: Motore, g: int) -> Array:
	var r: Array = []
	for o in m._obiettivi(g):
		if o["t"] == "punti" and m.punti(g) < o["n"]:
			for t in m.S["ob"].size():
				if _da_prendere(m, g, t):
					r.append(t)
	return r if not r.is_empty() else _uscite(m)

## chi deve cadere perché il bot vinca (pedine e veicoli ancora in campo); senza un bersaglio preciso, tutti i nemici
func _prede(m: Motore, g: int) -> Array:
	var r: Array = []
	var neut: Array = m.S["p"][g]["neut"]
	for o in m._obiettivi(g):
		match o["t"]:
			"neutralizza", "fuori_uso":
				var l: Array = (o.get("tutti", []) as Array).duplicate()
				if not (o.get("uno", []) as Array).any(func(b): return neut.has(b)):
					l.append_array(o.get("uno", []))
				for b in l:
					if (b as String).begins_with("v_"):
						if m.S["v"].has(b) and m.S["v"][b]["st"] == 1 and (o["t"] == "neutralizza" or m.S["v"][b]["d"] < Motore.CRITICO):
							r.append(b)
					elif m.S["u"].has(b) and m.S["u"][b]["st"] == 1 and m.S["nasc"] != b:
						r.append(b)
			"senza_ruote":
				for v in m.S["v"]:
					if m.S["v"][v]["st"] == 1 and not m.a_bordo(v).any(func(b): return m.S["u"][b]["g"] == g):
						r.append(v)
	if r.is_empty():
		r = m.S["u"].keys().filter(func(b): return m.S["u"][b]["g"] != g and m.S["u"][b]["st"] == 1 and m.S["nasc"] != b)
	return r

func _uscite(m: Motore) -> Array:
	return range(m.adj.size()).filter(func(t): return m.sc["tessere"][t].has("fuga"))

## missione 5: ogni autocarro ha la sua uscita preferita, che cambia con la situazione
func _uscita_preferita(m: Motore, g: int) -> Array:
	var v := _vei(m, _chi) if _chi != "" else ""
	if not _x.has("uscite") or v == "":
		return _uscite(m)
	var qui: int = m.S["v"][v]["t"]
	var a3 := _tessera(m, "3A")
	var a4 := _tessera(m, "4A")
	var a6 := _tessera(m, "6A")
	var a18 := _tessera(m, "18A")
	match v:
		"v_cannone":
			if m.nemici_in(g, a4).is_empty() and m.dist[qui][a4] < m.dist[qui][a18]:
				return [a4]
			return [a18] if _strada(m, g, qui, [a18], true) else [a4]
		"v_pilota":
			var cam: Dictionary = m.S["v"]["v_camionetta"]
			var leg: Dictionary = m.S["v"]["v_leggero"]
			var dc: int = m.dist[cam["t"]][a6] if cam["st"] == 1 else 99
			var dl: int = m.dist[leg["t"]][a3] if leg["st"] == 1 else 99
			return [a3] if dc < dl else [a6]
		"v_pattuglia":
			var nem: Array = m.S["u"].values().filter(func(u): return u["g"] != g and u["st"] == 1)
			return [a3] if m.dist[qui][a18] > 2 and nem.all(func(u): return m.dist[u["t"]][a18] < m.dist[u["t"]][a3]) else [a18]
	return _uscite(m)

## missioni 10, 11 e 203: le tessere del percorso verso la vittoria
func _percorso(m: Motore) -> Array:
	if not _x.has("via"):
		return []
	var l = _x["via"]
	if l is Dictionary:
		var v := _vei(m, _chi) if _chi != "" else ""
		if not l.has(v):
			return []
		l = l[v]
	return l.map(func(id): return _tessera(m, id))

## a che punto del percorso si trova una tessera; fuori dal percorso, poco prima della più vicina
func _tappa(m: Motore, via: Array, t: int) -> float:
	if via.has(t):
		return via.find(t)
	var best := 0
	for i in via.size():
		if m.dist[t][via[i]] <= m.dist[t][via[best]]:
			best = i
	return best - 0.5 * m.dist[t][via[best]]

func _tessera(m: Motore, id: String) -> int:
	for t in m.adj.size():
		if (m.sc["tessere"][t]["id"] as String).substr(1) == id:
			return t
	return -1

## c'è già una strada esplorata dal soldato a una di queste mete?
func _strada(m: Motore, g: int, da: int, mete: Array, liscia := false) -> bool:
	var visti := {da: true}
	var coda := [da]
	while not coda.is_empty():
		var q: int = coda.pop_front()
		if mete.has(q):
			return true
		for t in m.adj[q]:
			if not visti.has(t) and m.S["ct"][t][g] > 0 and not (liscia and m.accidentata(t)):
				visti[t] = true
				coda.append(t)
	return false

## tessera al sicuro: il bot non la controlla, o ci sono altri suoi uomini, o nessuno che possa toglierla
func _sicura(m: Motore, g: int, t: int, b: String) -> bool:
	return m.S["ct"][t][g] != 2 or (m.africa() and _ob(m, t) == 0) or not _amici(m, g, t, b).is_empty() or _fuc_nemici(m, g, t) == 0

func _minacciato(m: Motore, g: int, t: int) -> bool:
	return _ob(m, t) > 0 and m.S["ct"][t][g] == 2 and _amici(m, g, t).is_empty() and _fuc_nemici(m, g, t) > 0

func _vera(m: Motore, g: int, c: int, se: String) -> bool:
	if se == "":
		return true
	if se.contains("+"):
		return Array(se.split("+")).all(func(q): return _vera(m, g, c, q))
	var S := m.S
	var b: String = Motore.tipo_di(c)["ped"]
	var t := _qui(m, c) if b != "" else -1
	if b != "" and t < 0:
		return false
	if se.begins_with("danno") or se.begins_with("piedi_o_danno"):
		var n := int(se.right(1))
		return _danno(m, b) >= n or (se.begins_with("piedi") and _vei(m, b) == "" and S["u"][b]["st"] == 1)
	var aut := {"leggero": "v_leggero", "camionetta": "v_camionetta"}
	if aut.has(se.left(-1)):
		return _vei(m, b) == aut[se.left(-1)] and S["u"][b]["p"] == int(se.right(1))
	match se:
		"a_bordo":
			return _vei(m, b) != ""
		"con_es", "senza_es":
			return (_vei(m, b) != "" and _vei(m, "lr_es") == _vei(m, b)) == (se == "con_es")
		"a_piedi":
			return _vei(m, b) == ""
		"carro":
			return _vei(m, b) == "v_carro"
		"camionetta":
			return _vei(m, b) == "v_camionetta"
		"carro_fuori":
			return not S["v"].has("v_carro") or S["v"]["v_carro"]["st"] != 1
		"carro_rotto":
			return not S["v"].has("v_carro") or S["v"]["v_carro"]["st"] != 1 or S["v"]["v_carro"]["d"] >= 3
		"leggero_rotto":
			return not S["v"].has("v_leggero") or S["v"]["v_leggero"]["st"] != 1 or S["v"]["v_leggero"]["d"] >= 3
		"ob_nemico_qui":
			return _ob(m, t) > 0 and not m.nemici_in(g, t).is_empty()
		"contr_ob_nemico":
			return _ob(m, t) > 0 and S["ct"][t][g] == 2 and not m.nemici_in(g, t).is_empty()
		"non_contr_nemico":
			return not (_ob(m, t) > 0 and S["ct"][t][1 - g] == 2)
		"non_su_nc":
			return not _da_prendere(m, g, t)
		"ne_esistono":
			return not _voce(m, g, "ne", t).is_empty()
		"no_ob_vicino":
			return not _voce(m, g, "ob", t).any(func(q): return m.dist[t][q] <= 1)
		"piedi_o_vicino":
			return _vei(m, b) == "" or (_ob(m, t) == 0 and _voce(m, g, "ob", t).any(func(q): return m.dist[t][q] <= 1))
		"no_strada":
			return not _voce(m, g, "ob", t).is_empty() and not _strada(m, g, t, _voce(m, g, "ob", t))
		"no_strada_uscita":
			return not _strada(m, g, t, _uscite(m))
		"mi_fuori":
			return not S["u"].has("it_mi") or S["u"]["it_mi"]["st"] == 2
		"strutture3":
			return m.punti(0) >= 3
		"controllata_nemico":
			return (S["ct"][t][0] == 2 or S["ct"][t][1] == 2) and not m.nemici_in(g, t).is_empty()
		"sicura":
			return _sicura(m, g, t, b)
		"non_obiettivo":
			return _ob(m, t) == 0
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
	if a == "conduci":
		a = "guida"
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
			# si controlla solo ciò che dà punti
			if r["fa"] == "controlla" and not o.is_empty() and (_ob(m, _qui(m, c)) == 0 or (g == 0 and m.S["ob"][_qui(m, c)] == 0)):
				return {}
			return {} if o.is_empty() else {"t": "az", "c": c, "i": o["i"]}
		"attacca", "sopprimi", "anticarro", "mitraglia", "demolisci":
			return _fuoco(m, g, c, r)
		"tira3":
			var tre: Array = []
			var spieg: Array = []
			for q in ["a", "b", "c"]:
				_meta = ""
				_nota = ""
				tre.append(_riga(m, g, c, r[q]))
				spieg.append([_meta, _nota])
			var n := rng.randi_range(1, 10)
			_dado = n
			var q := 0 if n <= int(r.get("fino", 3)) else (1 if n <= int(r.get("fino2", 6)) else 2)
			for k in 3:
				if not tre[(q + k) % 3].is_empty():
					_meta = spieg[(q + k) % 3][0]
					_nota = spieg[(q + k) % 3][1]
					return tre[(q + k) % 3]
			return {}
		"ripara":
			var o := _opz(m, g, c, "ripara")
			if o.is_empty():
				return {}
			var v := _vei(m, Motore.tipo_di(c)["ped"])
			return {"t": "az", "c": c, "i": o["i"], "x": v if o["l"].has(v) else o["l"][0]}
		"naviga":
			return _naviga(m, g, c, r)
		"conduci":
			return _muovi(m, g, c, r, Motore.tipo_di(c)["ped"], ["guida"])
		"esci":
			if _vei(m, Motore.tipo_di(c)["ped"]) == "" or not _libero(m, g, c):
				return {}
			_segue = [c, int(r["poi"])]
			return {"t": "vei", "c": c, "m": "scendi", "v": "", "p": 0}
		"cambia", "sali", "sali_su":
			return _sali(m, g, c, r)
		"balza":
			return _balza(m, g, c)
		"davanti":
			var b: String = Motore.tipo_di(c)["ped"]
			var v := _vei(m, b)
			if v == "" or m.S["u"][b]["p"] == 0 or _danno(m, b) > 2 or m.equipaggio(v)[0] != "":
				return {}
			var altra: bool = m.S.get("isp", []).has(c) or m.S["p"][g]["mano"].any(func(k): return k != c and k >> 4 == c >> 4)
			if not altra or not _uscite(m).any(func(t): return m.dist[m.S["u"][b]["t"]][t] <= 2):
				return {}
			_segue = [c, 1]
			return {"t": "vei", "c": c, "m": "sposta", "v": v, "p": 0}
		"fuggi":
			for a in ["guida", "muovi", "esplora", "infiltra"]:
				var o := _opz(m, g, c, a)
				if o.is_empty():
					continue
				var vie: Array = o["l"].filter(func(w): return not w.is_empty() and w[-1] == -1)
				if not vie.is_empty():
					vie.sort_custom(func(x, y): return x.size() < y.size())
					return {"t": "az", "c": c, "i": o["i"], "x": vie[0]}
			return {}
		"sorveglia":
			return _sorveglia(m, g, c, r)
		"bomba", "granata":
			return _scoppio(m, g, c, r)
		"aereo":
			var o := _opz(m, g, c, "aereo")
			return {} if o.is_empty() or not o["l"].has(r["k"]) else {"t": "az", "c": c, "i": o["i"], "x": [r["k"]]}
		"mina", "smina":
			return _mina(m, g, c, r)
		"tira":
			# un tiro di dado decide; se una sola delle azioni è possibile si fa quella
			var a := _riga(m, g, c, r["a"])
			var sa := [_meta, _nota]
			_meta = ""
			_nota = ""
			var b := _riga(m, g, c, r["b"])
			var prima: bool = b.is_empty()
			if not a.is_empty() and not b.is_empty():
				_dado = rng.randi_range(1, 10)
				prima = _dado <= int(r["fino"])
			if prima:
				_meta = sa[0]
				_nota = sa[1]
			return a if prima else b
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

## senza una classifica della missione (la 12 del Nordafrica e le «più») vale questa
const PERICOLO := {"mg": 6, "mo": 5, "at": 5, "ge": 5, "gu": 5, "sa": 5, "cn": 5, "mi": 4, "ce": 4, "gr": 3, "pi": 3, "sm": 3, "se": 3, "cr": 2, "fu": 2, "me": 2, "es": 1}

## quanto è pericoloso un nemico: la classifica della missione, poi squadra A, B e C
func _peri(m: Motore, g: int, b: String) -> float:
	if not m.S["u"].has(b):
		return 0.0
	var l: Array = _x.get("p", [])
	if l.is_empty():
		return PERICOLO.get(b.substr(3, 2), 0)
	var q: float = {"a": 0.3, "b": 0.2, "c": 0.1}.get(b.substr(5), 0.0)
	for i in l.size():
		var s: String = l[i]
		if _e_uno(b, s.get_slice("@", 0)) and (not s.contains("@") or _sta(m, g, b, s.get_slice("@", 1))):
			return l.size() - i + q
	return q

static func _e_uno(b: String, chi: String) -> bool:
	match chi:
		"*": return true
		"C": return _ha(b, "controlla")
		"D": return _ha(b, "demolisci")
	return chi.split(",").has(b.substr(3, 2))

func _sta(m: Motore, g: int, b: String, dove: String) -> bool:
	var u: Dictionary = m.S["u"][b]
	var t: int = u["t"]
	if u["st"] != 1:
		return false
	match dove:
		"o": return _ob(m, t) > 0
		"om": return _ob(m, t) > 0 and m.S["ct"][t][g] == 2
		"omv": return _ob(m, t) > 0 and m.S["ct"][t][g] == 2 and _amici(m, g, t).is_empty()
		"onc": return _ob(m, t) > 0 and m.S["ct"][t][0] != 2 and m.S["ct"][t][1] != 2
		"onct": return _ob(m, t) > 0 and m.S["ct"][t][g] != 2
		"veicolo_mio": return m.S["v"].keys().any(func(v): return m.S["v"][v]["st"] == 1 and m.S["v"][v]["t"] == t and m.a_bordo(v).any(func(q): return m.S["u"][q]["g"] == g))
	if u["v"] == "":
		return false
	var l := m.a_bordo(u["v"])
	match dove:
		"fronte_su_uscita": return l[0] == b and _uscite(m).has(t)
		"fronte_uscita2": return l[0] == b and _lontano(m, t, _uscite(m)) <= 2
		"fronte_uscita":
			return l[0] == b and _vei_nemici(m, g).all(func(v): return _lontano(m, m.S["v"][v]["t"], _uscite(m)) >= _lontano(m, t, _uscite(m)))
		"retro_vicino":
			if l.size() < 2 or l[-1] != b or _chi == "":
				return false
			var da: int = m.pos_azione(_chi)
			return da >= 0 and _vei_nemici(m, g).all(func(v): return m.dist[da][m.S["v"][v]["t"]] >= m.dist[da][t])
	return false

## bersagli che le regole della missione escludono
func _escluso(m: Motore, g: int, b: String, v: String) -> bool:
	if v != "" and _x.has("solo_d") and not m.a_bordo(v).any(func(q): return m.S["u"][q]["g"] != g and _ha(q, "demolisci")):
		return true
	if _x.has("solo_c"):
		for q in [["it_mi", "S"], ["it_fu", "A"]]:
			if m.S["u"].has(q[0]) and m.S["u"][q[0]]["st"] == 2:
				var l: Array = m.a_bordo(v) if v != "" else [b]
				if not l.is_empty() and l.all(func(z): return Motore.D["pedine"][z]["sq"] == q[1]):
					return true
	return false

func _fuoco(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var b: String = Motore.tipo_di(c)["ped"]
	var t := _qui(m, c) if b != "" else -1
	var chi: String = r.get("chi", "")
	var qui: bool = r.get("se", "").contains("stessa") or r.get("se", "").contains("nemico_qui") or r.get("se", "") in ["controllata_nemico", "solo_nemico", "radio_nemico", "contr_ob_nemico"]
	var voci: Array = []          # [opzione, bersaglio]
	var mira: Array = _prede(m, g) if chi == "bers" else []
	for o in m.opzioni_carta(g, c):
		if o["a"] != r["fa"]:
			continue
		for q in o["l"]:
			var v: bool = (q["b"] as String).begins_with("v_")
			var su: String = q["o"] if v else (q["b"] if q["b"] != "str" else "")
			if q["b"] == "str":
				if chi == "vei":
					continue
			elif v:
				if su == "" and not mira.has(q["b"]) and not (r["fa"] == "demolisci" and m.S["v"][q["b"]]["g"] != g):
					continue
				if su != "" and m.S["u"][su]["g"] == g:
					continue
			elif m.S["u"][su]["g"] == g:
				continue
			if q["b"] != "str" and _escluso(m, g, su, q["b"] if v else ""):
				continue
			if r.has("max") and q["s"] > int(r["max"]):
				continue
			if r["fa"] == "sopprimi" and su != "" and m.S["u"][su]["s"] == 1:
				continue
			if qui and q["b"] != "str" and m.pos(q["b"]) != t:
				continue
			var va := true
			match chi:
				"fu": va = su.substr(3, 2) == "fu"
				"es": va = su.substr(3, 2) == "es"
				"dem": va = su != "" and _ha(su, "demolisci")
				"vei": va = v
				"piedi": va = not v
				"bers": va = mira.has(q["b"]) or (su != "" and mira.has(su))
				"str": va = q["b"] == "str"
				"fronte": va = v and su != "" and m.S["u"][su]["p"] == 0
				"retro": va = v and su != "" and m.S["u"][su]["p"] == 2
			if va:
				voci.append([o, q])
	if voci.is_empty():
		return {}
	var per: bool = r.get("per", false)       # prima il più pericoloso, poi il più facile
	var best: Array = []
	var bv := -1e9
	for x in voci:
		var q: Dictionary = x[1]
		var su: String = q["o"] if q["o"] != "" else q["b"]
		var p: float = 20.0 if q["b"] == "str" else _peri(m, g, su)
		var v: float = (p * 100 - q["s"] if per else p - q["s"] * 100) + q["p"] * 0.9 + rng.randf() * 0.05
		if v > bv:
			bv = v
			best = x
	_nota = "Difesa totale %d, riesce al %d%%." % [int(best[1]["s"]), roundi(best[1]["p"] * 100)]
	if voci.size() > 1:
		_nota += " Scelto fra %d bersagli possibili%s." % [voci.size(), ": è il più pericoloso" if per and best[1]["b"] != "str" else ""]
	return {"t": "az", "c": c, "i": best[0]["i"], "x": {"b": best[1]["b"], "o": best[1]["o"]}, "pr": best[1]["p"]}

# ---------------------------------------------------------------------------- veicoli
## può ancora salire o scendere con questa carta?
func _libero(m: Motore, g: int, c: int) -> bool:
	return _saliscendi.get(c, 0) < 4 and not m.opzioni_veicolo(g, c).is_empty()

func _posto_libero(m: Motore, g: int, v: String, r: Dictionary) -> int:
	var vv: Dictionary = m.S["v"][v]
	if vv["st"] != 1:
		return -1
	var e := m.equipaggio(v)
	if e.any(func(q): return q != "" and m.S["u"][q]["g"] != g):
		return -1
	if r.has("posto"):
		return int(r["posto"]) if e[int(r["posto"])] == "" else -1
	for p in {"sin": [0, 1, 2], "des": [2, 1, 0], "cen": [1, 0, 2]}[r["lato"]]:
		if e[p] == "":
			return p
	return -1

## scendere da un veicolo malconcio e salire su uno buono, qui o a poca distanza
func _sali(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var b: String = Motore.tipo_di(c)["ped"]
	if m.pos(b) < 0 or not _libero(m, g, c):
		return {}
	var mio := _vei(m, b)
	var t := m.pos(b)
	var scelte: Array = []
	for v in m.S["v"]:
		if v == mio or m.S["v"][v]["st"] != 1 or (r.has("v") and r["v"] != v) or (r["fa"] != "sali" and m.S["v"][v]["d"] > 2):
			continue
		var p := _posto_libero(m, g, v, r)
		var d: int = m.dist[t][m.S["v"][v]["t"]]
		if p >= 0 and d <= int(r["raggio"]):
			scelte.append([d, m.S["v"][v]["d"], v, p])
	scelte.sort()
	for s in scelte:
		var dv: int = m.S["v"][s[2]]["t"]
		if s[0] > 0 and mio == "":
			var o := _passi(m, g, c)
			if o.is_empty() or not o["l"].any(func(w): return not w.is_empty() and w[-1] == dv):
				continue
		var l: Array = []
		if mio != "":
			l.append(["scendi"])
		if s[0] > 0:
			l.append(["muovi", dv])
		l.append(["sali", s[2], s[3]])
		_piano = l.slice(1).map(func(q): return [c] + q)
		if s[0] == 0 and int(r.get("poi", -1)) >= 0 and r["fa"] == "sali_su":
			_segue = [c, int(r["poi"])]
		elif s[0] == 0:
			_segue = [c, 0]        # appena salito può ancora agire
		var cmd := _mossa_piano(m, g, [c] + l[0])
		if not cmd.is_empty():
			return cmd
		_piano = []
		_segue = []
	if r["fa"] == "cambia" and mio != "":
		_segue = [c, int(r["poi"])]
		return {"t": "vei", "c": c, "m": "scendi", "v": "", "p": 0}
	return {}

func _passi(m: Motore, g: int, c: int) -> Dictionary:
	for a in ["muovi", "esplora", "infiltra"]:
		var o := _opz(m, g, c, a)
		if not o.is_empty():
			return o
	return {}

func _mossa_piano(m: Motore, g: int, q: Array) -> Dictionary:
	var c: int = q[0]
	match q[1]:
		"scendi":
			return {"t": "vei", "c": c, "m": "scendi", "v": "", "p": 0}
		"sali":
			if m.opzioni_veicolo(g, c).any(func(o): return o["m"] == "sali" and o["v"] == q[2] and o["p"] == q[3]):
				return {"t": "vei", "c": c, "m": "sali", "v": q[2], "p": q[3]}
		"muovi":
			var o := _passi(m, g, c)
			if not o.is_empty():
				return _via(o, c, q[2])
	return {}

## un obiettivo libero a una tessera: ci si va subito, scendendo dal veicolo se serve
func _balza(m: Motore, g: int, c: int) -> Dictionary:
	var b: String = Motore.tipo_di(c)["ped"]
	var t := m.pos(b)
	if t < 0:
		return {}
	var l: Array = m.adj[t].filter(func(q): return _da_prendere(m, g, q) and m.S["ct"][q][g] > 0 and m.nemici_in(g, q).is_empty())
	l = _ordina(m, g, c, l, ["valore"])
	if l.is_empty():
		return {}
	if _vei(m, b) != "":
		if not _libero(m, g, c):
			return {}
		_piano = [[c, "muovi", l[0]]]
		return {"t": "vei", "c": c, "m": "scendi", "v": "", "p": 0}
	var o := _passi(m, g, c)
	return {} if o.is_empty() else _via(o, c, l[0])

func _naviga(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, "naviga")
	if o.is_empty():
		return {}
	var da: int = o["da"]
	var raggio: Array = range(m.adj.size()).filter(func(t): return m.dist[da][t] <= o["x"] and t != da and m.S["ct"][t][g] == 0 and not m.accidentata(t))
	var t := _dove(m, g, c, r["voci"], raggio, da)
	if t < 0:
		return {}
	# la strada più corta, passo per passo
	var via: Array = []
	var qui := da
	while qui != t:
		var l: Array = m.adj[qui].filter(func(q): return m.dist[q][t] == m.dist[qui][t] - 1)
		if l.is_empty():
			return {}
		qui = t if l.has(t) else _ordina(m, g, c, l, r.get("via", []))[0]
		via.append(qui)
	if via.size() > o["x"]:
		return {}
	return {"t": "az", "c": c, "i": o["i"], "x": via}

func _sorveglia(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, "sorveglia")
	if o.is_empty():
		return {}
	var mete := _uscite(m) if r["mete"] == "uscita" else range(m.adj.size()).filter(func(t): return _da_prendere(m, g, t))
	if mete.is_empty():
		mete = _vei_nemici(m, g).map(func(v): return m.S["v"][v]["t"])
	if mete.is_empty():
		return {}
	var voti := {}
	for t in o["l"]:
		var v := 0.0
		if mete.has(t):
			v = 100.0 + _ob(m, t)
		else:
			# collega un soldato a una meta?
			var best := 99
			for b in m.S["u"]:
				var u: Dictionary = m.S["u"][b]
				if u["g"] == g and u["st"] == 1:
					for q in mete:
						best = mini(best, m.dist[u["t"]][t] + m.dist[t][q])
			v = 50.0 - best * 3 - (5 if m.accidentata(t) else 0)
		voti[t] = v + rng.randf()
	var l: Array = voti.keys()
	l.sort_custom(func(x, y): return voti[x] > voti[y])
	return {"t": "az", "c": c, "i": o["i"], "x": l.slice(0, o["x"])}

func _scoppio(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, r["fa"])
	if o.is_empty():
		return {}
	var best := -1
	var bv := 0.0
	for t in o["l"]:
		var nem: Array = _amici(m, 1 - g, t)
		if nem.is_empty():
			continue
		var v := 0.0
		if r["fa"] == "bomba":
			v = _pop(m, g, t) * 10.0
			if r["su"] == "dem":
				v = -100.0
				if nem.any(func(b): return _ha(b, "demolisci")):
					v = 60.0 - 4 * _lontano(m, t, _voce(m, g, "ob", t)) + _pop(m, g, t)
		else:
			v = nem.size() * 10.0 + nem.map(func(b): return _peri(m, g, b)).max() - m.copertura(t, -1)
		v += rng.randf() * 0.5
		if v > bv:
			bv = v
			best = t
	return {} if best < 0 else {"t": "az", "c": c, "i": o["i"], "x": best}

func _mina(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, "mina")
	if o.is_empty():
		return {}
	var l: Array = []
	if r["fa"] == "smina":
		l = o["l"].filter(func(q): return (q[1] as String).begins_with("via"))
	elif r["chi"] == "vei":
		var dove: Array = _vei_nemici(m, g).map(func(v): return m.S["v"][v]["t"])
		l = o["l"].filter(func(q): return q[1] == "c" and dove.has(q[0]))
	else:
		l = o["l"].filter(func(q): return q[1] == "u" and _amici(m, 1 - g, q[0]).any(func(b): return m.S["u"][b]["v"] == ""))
	return {} if l.is_empty() else {"t": "az", "c": c, "i": o["i"], "x": l[rng.randi() % l.size()]}

func _via(o: Dictionary, c: int, t: int) -> Dictionary:
	for w in o["l"]:
		if not w.is_empty() and w[-1] == t:
			return {"t": "az", "c": c, "i": o["i"], "x": w}
	return {}

# ---------------------------------------------------------------------------- mete
## tessere che corrispondono a una voce («minacciato», «nc», ...)
func _voce(m: Motore, g: int, s: String, da := -1) -> Array:
	var S := m.S
	if s.contains("@"):
		# non più lontano di adesso da una tessera
		var rif := _tessera(m, s.get_slice("@", 1))
		return _voce(m, g, s.get_slice("@", 0), da).filter(func(t): return rif < 0 or da < 0 or m.dist[t][rif] <= m.dist[da][rif])
	match s:
		"uscita":
			return _uscita_preferita(m, g)
		"traguardo":
			return _traguardo(m, g)
		"bersaglio":
			return _prede(m, g).map(func(b): return S["v"][b]["t"] if (b as String).begins_with("v_") else S["u"][b]["t"])
		"es_mio", "carro":
			var q: Dictionary = S["u"].get("lr_es", {}) if s == "es_mio" else S["v"].get("v_carro", {})
			return [q["t"]] if q.get("st", 0) == 1 else []
		"vei_nem":
			return _vei_nemici(m, g).map(func(v): return S["v"][v]["t"])
		"nemico", "es_nem", "geniere":
			var l: Array = []
			for b in S["u"]:
				var u: Dictionary = S["u"][b]
				if u["st"] == 1 and S["nasc"] != b and ((s == "nemico" and u["g"] != g) or (s == "es_nem" and u["g"] != g and (b as String).substr(3, 2) == "es") or (s == "geniere" and b == "lr_ge")):
					l.append(u["t"])
			return l
		"vei_nem_av", "nem_av":
			var l := _voce(m, g, "vei_nem" if s == "vei_nem_av" else "nemico", da)
			var mete := _traguardo(m, g)
			l.sort_custom(func(x, y): return _lontano(m, x, mete) < _lontano(m, y, mete))
			return l.slice(0, 1)
		"struttura":
			return range(m.adj.size()).filter(func(t): return S["str"][t] != "" and _ob(m, t) > 0)
		"blocco":
			return range(m.adj.size()).filter(func(t): return (S["str"][t] as String).begins_with("blocco"))
	var r: Array = []
	var prim := 0
	for t in S["ob"].size():
		prim = maxi(prim, _ob(m, t))
	for t in S["ob"].size():
		var ob := _ob(m, t) > 0
		var ok := false
		match s:
			"minacciato": ok = _minacciato(m, g, t)
			"nc": ok = _da_prendere(m, g, t)
			"ne": ok = ob and S["ct"][t][g] == 0
			"ob": ok = ob
			"ob_nemico": ok = ob and S["ct"][t][1 - g] > 0
			"primario": ok = ob and (_ob(m, t) == prim if not _x.has("primario") else (m.sc["tessere"][t]["id"] as String).substr(1) == _x["primario"])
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
		var perche := ""
		if v[0] is Array:
			# avvicinarsi alla prima meta esistente fra quelle elencate
			for s in v[0]:
				perche = "più vicino a: " + _nome_voce(s)
				var via := _percorso(m) if s == "traguardo" else []
				if not via.is_empty():
					# avanti lungo il percorso: la tappa più lontana che si raggiunge
					var bt := _tappa(m, via, da)
					for t in raggio:
						var q := _tappa(m, via, t)
						if q > bt + 0.01:
							bt = q
							l = [t]
						elif not l.is_empty() and absf(q - bt) < 0.01:
							l.append(t)
					if not l.is_empty():
						break
					continue
				var mete := _voce(m, g, s, da)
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
			perche = _nome_voce(v[0])
			var mete := _voce(m, g, v[0], da)
			l = raggio.filter(func(t): return mete.has(t))
		l = _ordina(m, g, c, l, v[1])
		if not l.is_empty():
			_meta = "%s) %s" % ["ABCD"[voci.find(v)], perche]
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
				"valore": v = _ob(m, t)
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
				"obiettivo": v = _ob(m, t)
				"liscia": v = 0.0 if m.accidentata(t) else 1.0
				"vicino_uscita": v = -_lontano(m, t, _uscite(m))
				"avanti": v = -_lontano(m, t, _traguardo(m, g)) if _percorso(m).is_empty() else _tappa(m, _percorso(m), t)
				"pericoloso":
					for b in _amici(m, 1 - g, t):
						v = maxf(v, _peri(m, g, b))
				"danneggiato":
					for q in _vei_nemici(m, g):
						if S["v"][q]["t"] == t:
							v = maxf(v, S["v"][q]["d"])
				"vicino:geniere": v = -_lontano(m, t, _voce(m, g, "geniere"))
				"vicino:4B", "vicino:20B": v = -_lontano(m, t, [_tessera(m, s.get_slice(":", 1))]) if _tessera(m, s.get_slice(":", 1)) >= 0 else 0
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

func _muovi(m: Motore, g: int, c: int, r: Dictionary, b: String, come := ["muovi", "esplora", "infiltra"]) -> Dictionary:
	if r.get("scendi", false) and _vei(m, b) != "":
		if not _libero(m, g, c):
			return {}
		_segue = [c, ultima_prova]
		return {"t": "vei", "c": c, "m": "scendi", "v": "", "p": 0}
	var o := {}
	for a in come:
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
		var v: float = _peri(m, g, q) * 100 - m.dist[da][u["t"]] + rng.randf()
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
	var riserva: Array = m.S["p"][g]["riserva"].filter(func(k): return o["l"].has(Motore.chiave(k)) and Motore.chiave(k).substr(3) != "ne")
	var scelte: Array = []
	for d in r["mazzi"]:
		var per := _pile(m, g, riserva)
		if per.is_empty():
			break
		var s: String = d
		if s == "sq":
			s = m.squadra(Motore.chiave(c))
		elif s in ["?", "U"] and _x.has("u"):
			var n := rng.randi_range(1, 10)
			for q in _x["u"]:
				if n <= int(q[0]):
					s = q[1]
					break
			# finché il Caposquadra C è fra gli specialisti, la squadra C aspetta lui
			if s == "C" and riserva.any(func(k): return Motore.chiave(k).ends_with("_csc")) and (_x["m"].get("S", "") as String).contains("csc"):
				s = "S"
		if not per.has(s) and per.has(_x.get("vuoto", "")):
			s = _x["vuoto"]
		if not per.has(s):
			s = per.keys()[rng.randi() % per.size()]
		var pila: Array = per[s]
		if _x.has("cima"):
			# carte messe in cima al mazzetto
			var su: Array = pila.filter(func(k): return (_x["cima"] as String).split(",").has(Motore.chiave(k).substr(3, 2)))
			if _x.has("cima_una") and not su.is_empty():
				var ch := Motore.chiave(su[0])
				if su.size() < int(m.sc["riserva"][g].get(ch, 0)):
					su = []
			if not su.is_empty():
				pila = su
		var k: int = pila[rng.randi() % pila.size()]
		riserva.erase(k)
		scelte.append(Motore.chiave(k))
	return {} if scelte.is_empty() else {"t": "az", "c": c, "i": o["i"], "x": scelte.slice(0, o["x"])}

## le carte ancora in riserva, divise nei mazzetti di rinforzo della missione
func _pile(m: Motore, g: int, riserva: Array) -> Dictionary:
	var per := {}
	for k in riserva:
		var ch := Motore.chiave(k)
		if _x.has("m"):
			for z in _x["m"]:
				if (_x["m"][z] as String).split(",").has(ch.substr(3)):
					per.get_or_add(z, []).append(k)
		else:
			for z in _mazzetti(m, ch):
				per.get_or_add(z, []).append(k)
	return per

static func _mazzetti(m: Motore, k: String) -> Array:
	if k.left(2) == "lr":
		var r: Array = []
		if _ha(k, "demolisci"):
			r.append("D")
		if _ha(k, "controlla"):
			r.append("C")
		if k.substr(3) in ["se", "sm", "ge"]:
			r.append("F")
		return r if not r.is_empty() else ["X"]
	var sq := m.squadra(k)
	return [sq if sq != "" else ("U" if m.africa() else "S")]

## la Guida di Plotone rinforza, poi fa muovere un Fuciliere, un Cecchino o una Mitragliatrice
func _guida(m: Motore, g: int, c: int, r: Dictionary) -> Dictionary:
	var o := _opz(m, g, c, "dirigi")
	if o.is_empty():
		return {}
	var n := numero(m.sc)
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
const ROMANI := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII"]
const NOMI := {"fu": "Fuciliere", "es": "Esploratore", "mg": "Mitragliere", "cs": "Caposquadra", "ps": "Sergente di Plotone", "pg": "Guida di Plotone", "mo": "Mortaio", "ce": "Cecchino",
	"sp": "Sergente di Plotone", "ca": "Caposquadra", "cc": "Capocarro", "co": "Capo Commando", "ar": "Aereo da Ricognizione", "aa": "Aereo d'Assalto", "at": "Fuciliere Anticarro", "cr": "Carrista", "pi": "Pilota Carrista",
	"cn": "Cannoniere", "mi": "Mitragliere d'Assalto", "me": "Meccanico", "te": "Tenente", "ma": "Maresciallo", "mm": "Maresciallo Capo", "sm": "Sergente Maggiore", "se": "Sergente", "ge": "Geniere", "sa": "Sabotatore",
	"gr": "Granatiere", "gu": "Guastatore"}
const T_SE := {"controllata_nemico": "Tessera controllata (da chiunque) con nemici sopra", "sicura": "Tessera al sicuro", "non_obiettivo": "La tessera non è un obiettivo",
	"sicura_non_nc": "Tessera al sicuro e non è un obiettivo da prendere", "stessa": "Nemico sulla stessa tessera", "stessa_fuc": "Fucilieri nemici sulla tessera",
	"solo_nemico": "Nemici sulla tessera e nessun altro Fuciliere amico", "nessun_ob_esplorato": "Nessun obiettivo ancora esplorato", "ob_non_esplorato": "C'è un obiettivo non esplorato",
	"a_bordo": "A bordo di un veicolo", "a_piedi": "A piedi", "carro": "Nel Carro Medio", "camionetta": "Sulla Camionetta", "carro_fuori": "Il Carro Medio è distrutto", "carro_rotto": "Il Carro Medio ha 3 o più danni",
	"leggero_rotto": "L'Autocarro Leggero ha 3 o più danni", "ob_nemico_qui": "Obiettivo con nemici sopra", "contr_ob_nemico": "Obiettivo controllato con nemici sopra", "non_contr_nemico": "Obiettivo non in mano al nemico",
	"non_su_nc": "Non è già su un obiettivo da prendere", "ne_esistono": "Ci sono obiettivi da esplorare", "no_ob_vicino": "Nessun obiettivo entro 1 tessera", "no_strada": "Manca una strada esplorata fino all'obiettivo",
	"no_strada_uscita": "Manca una strada esplorata fino all'uscita", "mi_fuori": "Il Mitragliere d'Assalto è fuori combattimento", "strutture3": "3 strutture distrutte", "piedi_o_vicino": "A piedi, o in un veicolo accanto a un obiettivo",
	"con_es": "Con l'Esploratore a bordo", "senza_es": "Senza l'Esploratore a bordo",
	"radio": "Tessera della radio controllata, senza Fucilieri nemici", "radio_nemico": "Tessera della radio con Fucilieri nemici"}
const T_VOCE := {"minacciato": "obiettivo minacciato", "nc": "obiettivo da controllare", "ne": "obiettivo da esplorare", "ob": "obiettivo", "ob_nemico": "obiettivo esplorato dal nemico",
	"primario": "obiettivo principale", "fuc_nemico": "Fucilieri nemici", "ingresso_nemico": "ingresso nemico", "uscita": "uscita", "traguardo": "traguardo (strutture o obiettivi, poi l'uscita)", "vei_nem": "veicolo nemico",
	"bersaglio": "bersaglio della missione", "es_mio": "il proprio Esploratore", "carro": "il Carro Medio", "nemico": "nemico", "es_nem": "Esploratore nemico", "geniere": "Geniere", "vei_nem_av": "veicolo nemico più avanti", "nem_av": "nemico più avanti", "struttura": "struttura", "blocco": "blocco stradale"}
const T_POI := {"valore": "valore", "copertura": "copertura", "scoperta": "meno copertura", "men_amici": "meno amici", "men_nemici": "meno nemici", "piu_nemici": "più nemici", "piu_fuc": "più Fucilieri nemici",
	"senza_fuc": "senza Fucilieri amici", "nemico": "nemici presenti", "esplorata": "esplorata", "da_esplorare": "da esplorare", "esplorata_nemico": "esplorata dal nemico", "obiettivo": "obiettivo",
	"primario": "principale", "ingresso": "ingresso nemico", "vicino_nemico": "vicino al nemico", "lontano_nemico": "lontano dal nemico", "vicino_fuc": "vicino ai Fucilieri nemici", "vicino_miei": "vicino ai propri Fucilieri", "liscia": "terreno non accidentato", "vicino_uscita": "vicino all'uscita", "avanti": "più avanti verso il traguardo",
	"pericoloso": "il più pericoloso", "danneggiato": "il più danneggiato", "vicino:geniere": "vicino al Geniere", "vicino:4B": "vicino a 4B", "vicino:20B": "vicino a 20B"}

static func _nome_voce(s: String) -> String:
	if s.contains("@"):
		return "%s, non più lontano da %s" % [_nome_voce(s.get_slice("@", 0)), s.get_slice("@", 1)]
	return T_VOCE[s] if T_VOCE.has(s) else ("tessera " + s.trim_suffix("!").replace(",", ", ") + (" se da esplorare" if s.ends_with("!") else ""))

static func _poi(l: Array) -> String:
	return "" if l.is_empty() else " (" + ", poi ".join(l.map(func(q): return T_POI[q])) + ")"

static func _mazzi(l: Array) -> String:
	return ", ".join(l.map(func(q): return {"?": "un mazzetto a caso", "U": "un mazzetto a caso", "S": "specialisti", "sq": "la sua squadra", "D": "chi demolisce", "C": "chi controlla o demolisce", "F": "chi guida", "R": "chi sta dietro nei veicoli"}.get(q, "squadra " + q)))

static func _nome_se(s: String) -> String:
	if s.begins_with("piedi_o_danno"):
		return "A piedi o in un veicolo con %s o più danni" % s.right(1)
	if s.begins_with("danno"):
		return "In un veicolo con %s o più danni" % s.right(1)
	if s.left(-1) in ["leggero", "camionetta"] and T_SE.has(s) == false:
		return "%s, posto %s" % ["Autocarro Leggero" if s.left(-1) == "leggero" else "Camionetta", ["davanti", "al centro", "dietro"][int(s.right(1))]]
	return T_SE[s]

const T_CHI := {"bers": "un bersaglio della missione", "es": "l'Esploratore nemico", "dem": "chi può demolire", "vei": "un veicolo nemico", "piedi": "chi è a piedi", "fronte": "chi guida un veicolo", "retro": "chi sta dietro in un veicolo", "str": "la struttura", "fu": "i Fucilieri"}
const T_LATO := {"sin": "primo posto libero", "des": "ultimo posto libero", "cen": "posto centrale, se libero"}

## testo di una riga: [condizione, azione]
static func testo_riga(r: Dictionary) -> Array:
	var se := " e ".join(Array((r.get("se", "") as String).split("+", false)).map(_nome_se))
	var s := ""
	match r["fa"]:
		"controlla": s = "Controlla" if r.get("se", "") != "radio" else "aumenta di 1 il valore dell'obiettivo"
		"ricognizione": s = "Ricognizione, se ha una Nebbia di Guerra"
		"nascondi": s = "Nascondi"
		"comanda": s = "Comanda 2"
		"attacca", "sopprimi", "anticarro", "mitraglia", "demolisci":
			if r.has("max"):
				se += (" e " if se != "" else "") + "%s con difesa totale di %d o meno" % [{"anticarro": "veicolo nemico", "sopprimi": "nemico non soppresso"}.get(r["fa"], "Fucilieri nemici" if r.get("chi", "") == "fu" else "nemico"), int(r["max"])]
				se = se.left(1).to_upper() + se.substr(1)
			s = {"attacca": "Attacca", "sopprimi": "Sopprimi", "anticarro": "Anticarro", "mitraglia": "Mitraglia", "demolisci": "Demolisci"}[r["fa"]]
			if r.has("chi"):
				s += " " + T_CHI[r["chi"]]
			elif r.get("per", false) and r["fa"] != "demolisci":
				s += " il più pericoloso"
		"tira3":
			s = "Dado 1-%d: %s. %d-%d: %s. %d-10: %s" % [int(r.get("fino", 3)), testo_riga(r["a"])[1], int(r.get("fino", 3)) + 1, int(r.get("fino2", 6)), testo_riga(r["b"])[1], int(r.get("fino2", 6)) + 1, testo_riga(r["c"])[1]]
		"ripara": s = "Ripara"
		"esci": s = "Scendi, poi continua dalla riga " + ROMANI[int(r["poi"])]
		"cambia": s = "sali su un veicolo amico o vuoto con 2 danni al massimo, entro %d tessere (%s). Se non c'è, scendi e continua dalla riga %s" % [int(r["raggio"]), T_LATO[r["lato"]], ROMANI[int(r["poi"])]]
		"sali": s = "Sali su un veicolo amico o vuoto entro %d tessere, posto %s" % [int(r["raggio"]), ["davanti", "al centro", "dietro"][int(r["posto"])]]
		"sali_su": s = "Sali su %s se è entro %d tessere e il posto %s è libero" % [Motore.nome_pedina(r["v"]), int(r["raggio"]), ["davanti", "al centro", "dietro"][int(r["posto"])]]
		"balza":
			se = "Obiettivo da prendere a 1 tessera, senza nemici"
			s = "Scendi e muovi lì"
		"davanti": s = "se un'altra carta uguale può portare il veicolo in salvo, passa al posto di guida"
		"fuggi": s = "Fuga: in veicolo se guida, altrimenti a piedi"
		"dopo": s = "Rimanda questa carta: si risolve dopo tutte le altre"
		"sorveglia": s = "Sorveglia: " + ("uscite" if r["mete"] == "uscita" else "obiettivi") + " da esplorare, poi le tessere che collegano i suoi uomini"
		"bomba": s = "Bomba sulla tessera " + ("più affollata di nemici" if r["su"] == "folla" else "di chi può demolire, il più vicino a un obiettivo")
		"granata": s = "Granata sulla tessera con più nemici entro 2"
		"aereo": s = "Fa entrare " + Motore.D["tipi"][r["k"]]["nome"] + ", se è in riserva"
		"mina": s = "Posa una mina " + ("anticarro verso un veicolo nemico vicino" if r["chi"] == "vei" else "antiuomo verso un nemico vicino")
		"smina": s = "Togli una mina vicina"
		"tira":
			s = "Dado 1-%d: %s. %d-10: %s" % [int(r["fino"]), testo_riga(r["a"])[1], int(r["fino"]) + 1, testo_riga(r["b"])[1]]
		"muovi", "conduci", "naviga":
			var l: Array = []
			for i in r["voci"].size():
				var v: Array = r["voci"][i]
				l.append("%s) %s%s" % ["ABCD"[i], "più vicino a: " + ", ".join((v[0] as Array).map(_nome_voce)) if v[0] is Array else _nome_voce(v[0]), _poi(v[1])])
			s = {"muovi": "Muovi", "conduci": "Guida il veicolo", "naviga": "Naviga"}[r["fa"]] + " verso\n" + "\n".join(l)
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

const T_DOVE := {"o": "su un obiettivo", "om": "su un obiettivo del BOT", "omv": "su un obiettivo del BOT senza suoi uomini", "onc": "su un obiettivo di nessuno", "onct": "su un obiettivo che il BOT non controlla",
	"veicolo_mio": "accanto a un veicolo del BOT", "fronte_su_uscita": "alla guida, sulla tessera d'uscita", "fronte_uscita2": "alla guida, entro 2 tessere dall'uscita", "fronte_uscita": "alla guida del veicolo più vicino a un'uscita",
	"retro_vicino": "nel posto dietro del veicolo più vicino"}
## la classifica dei nemici pericolosi per il pannello delle schede
static func testo_pericolosi(m: Motore, g: int) -> Array:
	var l: Array = m.dati_solo(g).get("p", [])
	if l.is_empty():
		var k: Array = PERICOLO.keys().filter(func(q): return m.S["u"].keys().any(func(b): return m.S["u"][b]["g"] != g and (b as String).substr(3, 2) == q))
		k.sort_custom(func(a, b): return PERICOLO[a] > PERICOLO[b])
		l = k
	return l.map(func(s):
		var chi: String = s.get_slice("@", 0)
		var t: String = {"*": "Chiunque sia", "C": "Chi può controllare", "D": "Chi può demolire"}.get(chi, " o ".join(Array(chi.split(",")).map(func(q): return NOMI.get(q, q))))
		return t + ("" if not s.contains("@") else " " + T_DOVE[s.get_slice("@", 1)]))

## la decisione detta in una frase, per la colonna del tavolo
static func spiega(m: Motore, cmd: Dictionary) -> String:
	match cmd["t"]:
		"ispira2":
			return "Ispira la sua squadra: le prossime 2 carte agiscono due volte."
		"vei":
			var posto: String = ["davanti", "al centro", "dietro"][int(cmd.get("p", 0))]
			return {"scendi": "Scende dal veicolo.", "sali": "Sale su %s, %s." % [Motore.nome_pedina(cmd["v"]) if cmd["v"] != "" else "", posto], "sposta": "Cambia posto: %s." % posto}[cmd["m"]]
		"az":
			if cmd["i"] == Motore.RIPRENDI:
				return "Era soppresso: usa la carta per riprendersi."
			var a: String = m.azione(cmd["c"], cmd["i"]).get("a", "")
			var nome: String = Motore.NOMI_AZ.get(a, "Agisce")
			var x = cmd.get("x")
			if x is Dictionary and x.has("p"):
				return "Muove %s fino a %s." % [Motore.nome_pedina(x["b"]), m.nome_tessera(x["p"][-1])]
			if x is Dictionary:
				var su: String = "la struttura" if x["b"] == "str" else Motore.nome_pedina(x["b"])
				if x["o"] != "" and x["o"] != x["b"]:
					su += " (%s)" % Motore.nome_pedina(x["o"])
				return "%s: %s." % [nome, su]
			if a in ["muovi", "esplora", "infiltra", "guida", "naviga"] and x is Array and not x.is_empty():
				return "%s: fuori dalla mappa, in salvo!" % nome if x[-1] < 0 else "%s fino a %s." % [nome, m.nome_tessera(x[-1])]
			if a == "sorveglia" and x is Array:
				return "%s: %s." % [nome, ", ".join(x.map(func(t): return m.nome_tessera(t)))]
			if a in ["rinforza", "aereo"] and x is Array:
				return "%s: %s." % [nome, ", ".join(x.map(func(k): return Motore.D["tipi"][k]["nome"] + (" " + Motore.D["tipi"][k]["sq"] if m.sc["gioco"] == "normandia" and Motore.D["tipi"][k]["sq"] != "" else "")))]
			if a in ["bomba", "granata", "punta", "bombarda"] and x is int:
				return "%s su %s." % [nome, m.nome_tessera(x)]
			if a == "ripara" and x is String:
				return "%s: %s." % [nome, Motore.nome_pedina(x)]
			return nome + "."
	return ""
