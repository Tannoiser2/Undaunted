class_name IA
extends RefCounted
## Giocatore artificiale. Gioca come una persona seduta al tavolo: conosce la mappa, le riserve e gli scarti,
## ma NON guarda la mano né l'ordine dei mazzi (le copie su cui ragiona hanno le carte coperte rimescolate).
##
## Per ogni ordine possibile valuta la posizione che ne risulta (obiettivi, distanza dei reparti dagli obiettivi,
## esposizione al fuoco, vitalità delle unità, qualità del mazzo); i tiri valgono per la loro probabilità.
## Al livello Esperto guarda anche il seguito migliore di ogni ordine.

const PESO := {"fu": 12.0, "es": 7.5, "mg": 9.0, "ce": 9.5, "mo": 8.5, "sm": 9.0, "se": 9.5, "at": 8.0, "ge": 9.0, "sa": 9.0,
	"gr": 9.0, "mi": 9.0, "gu": 8.5, "cr": 7.0, "pi": 8.0, "cn": 8.0, "me": 7.5}
const VITA := [0.42, 0.85, 1.12, 1.3, 1.42, 1.5, 1.55]
const DADI := {"fu": 1, "es": 1, "mg": 2, "ce": 3, "mo": 1, "sm": 1, "se": 1, "at": 1, "ge": 1, "sa": 1, "gr": 1, "mi": 1, "gu": 1, "cr": 1, "pi": 1, "cn": 1, "me": 1}

var livello := 1            # 0 recluta, 1 veterano, 2 esperto
var carattere := {}         # piccole differenze fra un comandante e l'altro
var rng := RandomNumberGenerator.new()

# ricerca in corso
var _m: Motore
var _g := 0
var _base := 0.0
var _fila: Array = []
var _voti: Array = []
var _fase := 0
var _secondi: Array = []
var _indice := 0
var scelta := {}

func _init(l := 1, seme := -1) -> void:
	livello = l
	if seme >= 0:
		rng.seed = seme
	else:
		rng.randomize()
	carattere = {"fuoco": rng.randf_range(0.88, 1.15), "avanti": rng.randf_range(0.9, 1.15), "prudenza": rng.randf_range(0.8, 1.2), "nebbia": rng.randf_range(0.85, 1.2)}

# ============================================================================ ciò che si può sapere
## copia della partita con le informazioni coperte rimescolate
func _copia_onesta(m: Motore, g: int) -> Motore:
	var c := m.copia()
	c.muto = true
	c.rng.seed = rng.randi()
	c._mescola(c.S["p"][g]["mazzo"])
	var a: Dictionary = c.S["p"][1 - g]
	var n: int = a["mano"].size()
	var tutte: Array = a["mano"] + a["mazzo"]
	c._mescola(tutte)
	a["mano"] = tutte.slice(0, n)
	a["mazzo"] = tutte.slice(n)
	if c.S["scelta"][1 - g] >= 0:
		c.S["scelta"][1 - g] = -1
	if c.S["nasc"] != "" and g == 1:
		c.S["u"][c.S["nasc"]]["st"] = 0
		c.S["u"][c.S["nasc"]]["t"] = -1
	return c

# ============================================================================ valutazione
func valuta(m: Motore, g: int) -> float:
	if m.S["fase"] == "fine":
		return 1000.0 if m.S["esito"]["v"] == g else -1000.0
	var vite := _vite(m)
	return _parte(m, g, vite) * 1.0 - _parte(m, 1 - g, vite) * 0.92 - _pericolo(m, g, vite) * carattere["prudenza"] + _pericolo(m, 1 - g, vite) * 0.8 * carattere["fuoco"]

## carte ancora nel mazzo di ciascun tipo (tutte le zone tranne la riserva), per i due giocatori
func _vite(m: Motore) -> PackedInt32Array:
	var v := PackedInt32Array()
	v.resize(Motore.TL.size())
	for g in 2:
		var p: Dictionary = m.S["p"][g]
		for z in ["mano", "scarti", "mazzo", "gioco"]:
			for c in p[z]:
				v[c >> 4] += 1
	return v

## passi (pesati) da una tessera a tutte le altre: le tessere non esplorate costano di più
func _strade(m: Motore, g: int, da: int, libero: bool, veicolo := false) -> PackedInt32Array:
	var n := m.adj.size()
	var d := PackedInt32Array()
	d.resize(n)
	d.fill(99)
	d[da] = 0
	var secchi: Array = [[da], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], []]
	for q in 20:
		for t in secchi[q]:
			if d[t] != q:
				continue
			# un veicolo LRDG che entra in un blocco stradale ci resta finché non lo si demolisce
			var esce := 5 if veicolo and g == 0 and (m.S["str"][t] as String).begins_with("blocco") else 0
			for k in m.adj[t]:
				if veicolo and m.accidentata(k):
					continue
				var c := q + esce + (2 if libero or m.S["ct"][k][g] > 0 else 3)
				if c < d[k]:
					d[k] = c
					secchi[c].append(k)
	return d

func _parte(m: Motore, g: int, vite: PackedInt32Array) -> float:
	var S := m.S
	var tot := 0.0
	var afr := m.africa()
	var p: Dictionary = S["p"][g]
	# --- reparti
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g:
			continue
		var peso: float = PESO.get((b as String).substr(3, 2), 8.0)
		var w: float = VITA[mini(vite[Motore.TI[b]], 6)]
		if u["st"] == 1:
			tot += peso * w
			if u["s"] == 1:
				tot -= peso * 0.3
			if u["v"] != "":
				tot += 1.2
				var ap: Dictionary = Motore.D["veicoli"][u["v"]]
				if not (ap["posti"][u["p"]] as Array).is_empty() and (not ap.has("spec") or Motore.D["tipi"][b]["spec"] == ap["spec"][u["p"]]):
					tot += 2.5 if u["p"] == 0 else 1.5
		elif u["st"] == 0:
			tot += peso * (0.3 if vite[Motore.TI[b]] > 0 else 0.06)
		elif u["st"] == 3:
			tot += peso
	for v in S["v"]:
		var vv: Dictionary = S["v"][v]
		if vv["g"] == g and vv["st"] == 1:
			tot += 10.0 - vv["d"] * 2.0 - (3.0 if vv["d"] >= 3 else 0.0)
	# --- mazzo: conta la qualità media di ciò che si pesca
	var somma := 0.0
	var n := 0
	for i in Motore.TL.size():
		if vite[i] == 0:
			continue
		var k: String = Motore.TL[i]
		if k.left(2) != m.sc["faz"][g]:
			continue
		n += vite[i]
		somma += vite[i] * _pregio(m, g, k)
	if n > 0:
		tot += (somma / n) * 26.0 * carattere["nebbia"] + minf(n, 12) * 0.35 - maxf(0.0, n - 15) * 0.45
	# --- obiettivi
	for o in m._obiettivi(g):
		tot += _progresso(m, g, o, vite)
	return tot

func _pregio(m: Motore, g: int, k: String) -> float:
	var t: Dictionary = Motore.D["tipi"][k]
	if t["ini"] == 1 and t["az"].is_empty():
		return 0.0
	if t["cmd"]:
		var sq := m.squadra(k)
		if sq == "":
			return 1.75 if t["ini"] == 9 else 1.35
		# un caposquadra serve se la sua squadra è viva
		var vivi := 0
		for b in m.S["u"]:
			if m.S["u"][b]["g"] == g and m.S["u"][b]["st"] == 1 and m.squadra(b) == sq:
				vivi += 1
		return 0.45 + 0.3 * mini(vivi, 3)
	var u: Dictionary = m.S["u"][t["ped"]]
	if u["st"] >= 2:
		return 0.0
	return 1.0 if u["st"] == 1 else 0.85

## quanto vale trovarsi a una certa distanza (pesata) da una meta: cresce avvicinandosi, senza mai annullarsi del tutto
func _vicino(d: float) -> float:
	var f := maxf(0.0, 1.0 - d / 28.0)
	return 0.45 * f + 0.55 * f * f * f * f

## quanto bene i miei reparti possono colpire un bersaglio dalla posizione attuale (0-1)
func _tiro_su(m: Motore, g: int, b: String, vite: PackedInt32Array) -> float:
	var S := m.S
	var u: Dictionary = S["u"][b]
	if u["st"] != 1:
		return 0.0
	var t: int = u["t"]
	var best := 0.0
	var second := 0.0
	var vei: String = u["v"]
	for q in S["u"]:
		var w: Dictionary = S["u"][q]
		if w["g"] != g or w["st"] != 1 or vite[Motore.TI[q]] == 0:
			continue
		var k := (q as String).substr(3, 2)
		var p := 0.0
		if vei == "":
			p = Motore.probabilita(DADI.get(k, 1), m.serve("attacca", w["t"], b))
		else:
			var dv: Dictionary = Motore.D["veicoli"][vei]
			if k == "at":
				p = Motore.probabilita(2, dv["cor"] + m.copertura(t, w["t"]) + m.dist[w["t"]][t])
			elif k in ["sa", "se", "ge", "gu"] and g == 0:
				p = 0.9 * maxf(0.0, 1.0 - m.dist[w["t"]][t] / 5.0)
			elif w["v"] != "" and not Motore.D["veicoli"][w["v"]]["posti"][w["p"]].is_empty() and Motore.D["veicoli"][w["v"]]["posti"][w["p"]][0]["a"] == "anticarro":
				p = Motore.probabilita(Motore.D["veicoli"][w["v"]]["posti"][w["p"]][0]["x"], dv["cor"] + m.copertura(t, w["t"]) + m.dist[w["t"]][t])
			elif dv["dif"] > 0:
				p = Motore.probabilita(DADI.get(k, 1), m.serve("attacca", w["t"], vei))
		if w["s"] == 1:
			p *= 0.5
		if p > best:
			second = best
			best = p
		elif p > second:
			second = p
	return minf(1.0, best + second * 0.4)

func _progresso(m: Motore, g: int, o: Dictionary, vite: PackedInt32Array) -> float:
	var S := m.S
	var tot := 0.0
	# col passare dei round chi deve attaccare si fa più deciso
	var avanti: float = carattere["avanti"] * minf(1.45, 0.95 + 0.03 * S["round"])
	match o["t"]:
		"punti":
			var per: float = clampf(230.0 / o["n"], 21.0, 80.0)
			var fatti := m.punti(g)
			tot += per * minf(fatti, o["n"])
			var chi: Array = []       # [strade, forza] di chi controlla
			var demo: Array = []
			for b in S["u"]:
				var u: Dictionary = S["u"][b]
				if u["g"] != g or u["st"] == 2 or u["st"] == 3 or (S["nasc"] == b and g == 1):
					continue
				var az: Array = Motore.D["tipi"][b]["az"]
				var con := false
				var dem := false
				for a in az:
					if a["a"] == "controlla":
						con = true
					elif a["a"] == "demolisci":
						dem = true
				if b == "it_pi" and u["v"] == "v_carro":
					con = true
				if not con and not (dem and g == 0):
					continue
				var t := m.pos_azione(b)
				if t < 0:
					continue
				var forza := 1.0 if vite[Motore.TI[b]] > 0 else 0.35
				if u["st"] == 0:
					forza *= 0.5
				if u["s"] == 1:
					forza *= 0.75
				var st := _strade(m, g, t, (b as String).ends_with("_sa"), false)
				var svelto: float = 0.62 if u["v"] != "" and m.equipaggio(u["v"])[0] != "" else 1.0
				if con:
					chi.append([st, forza, svelto])
				if dem and g == 0:
					demo.append([st, forza, svelto])
			for t in S["ct"].size():
				var val: int = S["ob"][t]
				var str: String = S["str"][t]
				var vs: int = Motore.D["strutture"][str][1] if str != "" else 0
				if g == 1:
					val += vs
				if val > 0:
					if S["ct"][t][g] == 2:
						# minaccia: un nemico sopra o vicino può ribaltarla
						if not m.nemici_in(g, t).is_empty():
							tot -= per * val * 0.18
					else:
						var migliore := 0.0
						for q in chi:
							var dd: float = q[0][t] * q[2]
							migliore = maxf(migliore, q[1] * _vicino(dd))
						tot += per * val * 0.66 * avanti * migliore
						if S["ct"][t][g] == 1:
							tot += per * val * 0.07
				if g == 0 and vs > 0:
					var migliore := 0.0
					for q in demo:
						migliore = maxf(migliore, q[1] * _vicino(q[0][t] * q[2]))
					tot += per * vs * 0.66 * avanti * migliore
		"blocca":
			for s in "abc":
				var k: String = m.sc["faz"][1 - g] + "_fu" + s
				if S["u"].has(k):
					tot -= 9.0 * mini(vite[Motore.TI[k]], 5) + (16.0 if S["u"][k]["st"] == 1 else 0.0)
		"neutralizza":
			var neut: Array = S["p"][g]["neut"]
			if o.has("n"):
				var per: float = 26.0
				tot += per * neut.size()
				for b in S["u"]:
					if S["u"][b]["g"] != g and S["u"][b]["st"] == 1:
						tot -= 2.0 * mini(vite[Motore.TI[b]], 4)
						tot += 3.0 * _tiro_su(m, g, b, vite)
			else:
				var l: Array = o.get("tutti", []).duplicate()
				if o.has("uno"):
					l.append_array(o["uno"])
				for b in l:
					var per: float = 95.0 / l.size()
					if neut.has(b):
						tot += per * 1.6
					elif (b as String).begins_with("v_"):
						tot += per * 0.2 * S["v"][b]["d"]
						# chi può fermare un veicolo deve avvicinarsi
						var migliore := 0.0
						for q in S["u"]:
							var u: Dictionary = S["u"][q]
							if u["g"] == g and u["st"] == 1 and (q as String).substr(3) in ["at", "sa", "se", "ge", "gu"]:
								var f: float = m.dist[u["t"]][maxi(S["v"][b]["t"], 0)]
								migliore = maxf(migliore, maxf(0.0, 1.0 - (f if not (q as String).ends_with("_at") else f * 0.45) / 7.0))
						tot += per * 0.3 * migliore
					else:
						tot -= per * 0.16 * mini(vite[Motore.TI[b]], 4) + 0.03 * per * mini(m.in_riserva(1 - g, b), 4)
						tot += per * 0.45 * avanti * _tiro_su(m, g, b, vite)
		"fuga":
			var uscite: Array = []
			for t in m.adj.size():
				if m.sc["tessere"][t].has("fuga"):
					uscite.append(t)
			var fug: Array = S["p"][g]["fuggite"]
			if o.has("veicoli"):
				var migliore := 0.0
				if fug.any(func(b): return (b as String).begins_with("v_")):
					migliore = 1.6
				for v in S["v"]:
					var vv: Dictionary = S["v"][v]
					if vv["st"] != 1:
						continue
					var gu: String = m.equipaggio(v)[0]
					var mio: bool = vv["g"] == g
					var q := 0.0
					if mio and gu != "" and S["u"][gu]["g"] == g:
						q = 1.0 if vite[Motore.TI[gu]] > 0 else 0.4
						if S["u"][gu]["s"] == 1:
							q *= 0.8
					else:
						# quanto è lontano il prossimo autista
						var lon := 9
						for b in S["u"]:
							var u: Dictionary = S["u"][b]
							if u["g"] == g and u["st"] == 1 and (v != "v_carro" or b == "it_pi"):
								lon = mini(lon, m.dist[u["t"]][vv["t"]])
						q = maxf(0.0, 0.62 - 0.1 * lon)
					if vv["d"] >= 3:
						q *= 0.4
					if m.bloccato(v, vv["t"]):
						q *= 0.75
					var st := _strade(m, g, vv["t"], false, true)
					var lon2 := 99
					for t in uscite:
						lon2 = mini(lon2, st[t])
					migliore = maxf(migliore, q * maxf(0.05, 1.0 - lon2 / 22.0))
				tot += 150.0 * migliore * avanti
			else:
				var per: float = 24.0 if o.has("n") else 100.0
				for b in S["u"]:
					var u: Dictionary = S["u"][b]
					if u["g"] != g or (o.has("tutti") and not o["tutti"].has(b)):
						continue
					if u["st"] == 3:
						tot += per * 1.5
					elif u["st"] == 1:
						var st := _strade(m, g, u["t"], false, u["v"] != "")
						var lon2 := 99
						for t in uscite:
							lon2 = mini(lon2, st[t])
						var svelto: float = 0.55 if u["v"] != "" and m.equipaggio(u["v"])[0] != "" else 1.0
						tot += per * maxf(0.0, 1.0 - lon2 * svelto / 20.0) * (1.0 if vite[Motore.TI[b]] > 0 else 0.7)
				for v in S["v"]:
					if S["v"][v]["st"] == 3 and S["v"][v]["g"] == g:
						tot += per * 1.5
		"ruote", "fuori_uso", "senza_ruote":
			for v in S["v"]:
				var vv: Dictionary = S["v"][v]
				var conta: bool = vv["g"] != g if o["t"] != "senza_ruote" else not m.a_bordo(v).any(func(b): return S["u"][b]["g"] == g)
				if o["t"] == "fuori_uso" and not o["tutti"].has(v):
					continue
				if vv["st"] == 2:
					tot += 40.0
				elif conta and vv["st"] == 1:
					tot += 7.0 * vv["d"] + (8.0 if vv["d"] >= 3 else 0.0)
				elif o["t"] == "senza_ruote" and vv["st"] == 1:
					tot += 18.0
			for b in o.get("soldati", []):
				if S["u"][b]["st"] == 1:
					tot -= 4.0 * mini(vite[Motore.TI[b]], 4)
	return tot

## quanto sono esposti al fuoco i reparti del giocatore g
func _pericolo(m: Motore, g: int, vite: PackedInt32Array) -> float:
	var S := m.S
	var tot := 0.0
	var tiratori: Array = []
	for e in S["u"]:
		var u: Dictionary = S["u"][e]
		if u["g"] == g or u["st"] != 1 or vite[Motore.TI[e]] == 0 or S["nasc"] == e:
			continue
		var k := (e as String).substr(3, 2)
		tiratori.append([u["t"], DADI.get(k, 1), (0.45 if u["s"] == 1 else 1.0) * minf(1.0, 0.45 + 0.2 * vite[Motore.TI[e]]), k == "mo"])
	if tiratori.is_empty():
		return 0.0
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g or u["st"] != 1 or u["v"] != "" or S["nasc"] == b:
			continue
		var salvi := 1.0
		var dif: int = Motore.D["pedine"][b]["dif"]
		for q in tiratori:
			if q[3]:
				if S["p"][1 - g]["mira"] == u["t"]:
					salvi *= 1.0 - Motore.probabilita(1, dif + m.copertura(u["t"], -1, true)) * q[2] * 0.6
				continue
			var s: int = dif + m.copertura(u["t"], q[0]) + m.dist[q[0]][u["t"]]
			salvi *= 1.0 - Motore.probabilita(q[1], s) * q[2] * 0.5
		var v := vite[Motore.TI[b]]
		var perdita: float = PESO.get((b as String).substr(3, 2), 8.0) * (VITA[mini(v, 6)] - (VITA[mini(v - 1, 6)] if v > 0 else 0.0))
		tot += (1.0 - salvi) * (perdita + 1.5)
	return tot

# ============================================================================ ordini possibili
func mosse(m: Motore, g: int) -> Array:
	var r: Array = []
	var visti := {}
	var carte: Array = m.S["p"][g]["mano"].duplicate()
	var att: Dictionary = m.S["att"]
	if not att.is_empty() and not att["fatto"]:
		carte.append(att["c"])
	if not att.is_empty() and not carte.has(att["c"]):
		for o in m.opzioni_veicolo(g, att["c"]):
			r.append({"t": "vei", "c": att["c"], "m": o["m"], "v": o["v"], "p": o["p"]})
	for c in carte:
		var ch: int = c >> 4
		if visti.has(ch):
			continue
		visti[ch] = true
		for o in m.opzioni_veicolo(g, c):
			r.append({"t": "vei", "c": c, "m": o["m"], "v": o["v"], "p": o["p"]})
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
				"naviga":
					for t in o["l"]:
						var l := _rotta(m, g, o, t)
						if l.any(func(k): return m.S["ct"][k][g] == 0):
							r.append(cmd.merged({"x": l}))
				"sorveglia":
					var l: Array = o["l"].duplicate()
					var mete := _mete(m, g)
					l.sort_custom(func(a, b): return _lontano(m, a, mete) < _lontano(m, b, mete))
					r.append(cmd.merged({"x": l.slice(0, o["x"])}))
					r.append(cmd.merged({"x": l.slice(0, 1)}))
				"dirigi":
					for q in o["l"]:
						r.append(cmd.merged({"x": q}))
				"bersaglio":
					if o["a"] == "bombarda":
						continue
					for q in o["l"]:
						r.append(cmd.merged({"x": {"b": q["b"], "o": q["o"]}, "pr": q["p"]}))
				_:
					for q in o["l"]:
						r.append(cmd.merged({"x": q}))
	return r

## le tessere che contano per l'obiettivo di g
func _mete(m: Motore, g: int) -> Array:
	var r: Array = []
	for t in m.adj.size():
		var te: Dictionary = m.sc["tessere"][t]
		for o in m._obiettivi(g):
			if o["t"] == "fuga" and te.has("fuga"):
				r.append(t)
			elif o["t"] == "punti" and ((m.S["ob"][t] > 0 and m.S["ct"][t][g] < 2) or m.S["str"][t] != ""):
				r.append(t)
	if r.is_empty():
		for b in m.S["u"]:
			if m.S["u"][b]["g"] != g and m.S["u"][b]["st"] == 1:
				r.append(m.S["u"][b]["t"])
	return r

func _lontano(m: Motore, t: int, mete: Array) -> int:
	var d := 99
	for q in mete:
		d = mini(d, m.dist[t][q])
	# le tessere fra i miei uomini e la meta valgono di più
	return d

func _rotta(m: Motore, g: int, o: Dictionary, prima: int) -> Array:
	var l: Array = [prima]
	var mete := _mete(m, g)
	while l.size() < o["x"]:
		var best := -1
		var bv := 999
		for q in l:
			for t in m.adj[q]:
				if l.has(t) or m.S["ct"][t][g] > 0 or m.accidentata(t):
					continue
				var d := _lontano(m, t, mete) * 2 + (0 if q == l[-1] else 1)
				if d < bv:
					bv = d
					best = t
		if best < 0:
			break
		l.append(best)
	return l

## quali carte prendere dalla riserva: chi rischia di sparire, chi serve all'obiettivo, i comandanti per primi
func _rinforzi(m: Motore, g: int, o: Dictionary) -> Array:
	var vite := _vite(m)
	var l: Array = []
	var presi := {}
	var snello := _snello(m, g)
	for i in o["x"]:
		var best := ""
		var bv := 1.15
		for k in o["l"]:
			if m.in_riserva(g, k) - presi.get(k, 0) <= 0:
				continue
			var v := _bisogno(m, g, k, vite[Motore.TI[k]] + presi.get(k, 0)) * snello
			if v > bv:
				bv = v
				best = k
		if best == "":
			break
		l.append(best)
		presi[best] = presi.get(best, 0) + 1
	if l.is_empty() and not o["l"].is_empty() and o["a"] == "aereo":
		l = [o["l"][0]]
	return l

## un mazzo grosso gira piano: più è grande, meno conviene aggiungere carte
func _snello(m: Motore, g: int) -> float:
	var p: Dictionary = m.S["p"][g]
	var n: int = p["mano"].size() + p["scarti"].size() + p["mazzo"].size() + p["gioco"].size()
	return clampf(15.0 / maxf(n, 1.0), 0.35, 1.25)

func _bisogno(m: Motore, g: int, k: String, ne_ho: int) -> float:
	var t: Dictionary = Motore.D["tipi"][k]
	if t["cmd"]:
		return 4.0 + _pregio(m, g, k)
	var u: Dictionary = m.S["u"][t["ped"]]
	if u["st"] >= 2:
		return 0.0
	var v: float = PESO.get(k.substr(3, 2), 8.0) / 4.0
	v *= [1.6, 1.15, 0.8, 0.55, 0.4, 0.3][mini(ne_ho, 5)]
	if u["st"] == 0:
		v *= 0.62
	# chi è bersaglio dell'obiettivo nemico va protetto
	for ob in m._obiettivi(1 - g):
		if (ob.has("tutti") and ob["tutti"].has(k)) or (ob.has("uno") and ob["uno"].has(k)):
			v *= 1.7
		if ob["t"] == "blocca" and k.substr(3, 2) == "fu":
			v *= 1.35
	return v

# ============================================================================ scelta dell'ordine
func inizia(m: Motore, g: int) -> void:
	_m = _copia_onesta(m, g)
	_g = g
	_base = valuta(_m, g)
	_fila = mosse(_m, g)
	_voti = []
	_secondi = []
	_fase = 0
	_indice = 0
	scelta = {}

## lavora per al massimo ms millisecondi; vero quando ha deciso (in «scelta»)
func passo(ms: int) -> bool:
	var fine := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < fine:
		if _fase == 0:
			if _indice >= _fila.size():
				_voti.sort_custom(func(a, b): return a[0] > b[0])
				if livello < 2 or _voti.size() < 2:
					_scegli()
					return true
				_fase = 1
				_indice = 0
				continue
			var cmd: Dictionary = _fila[_indice]
			_indice += 1
			_voti.append([_guadagno(_m, _g, cmd, _base), cmd])
		else:
			# il seguito migliore dei primi ordini
			if _secondi.is_empty():
				if _indice >= mini(5, _voti.size()) or _voti[_indice][0] < -2.0:
					_voti.sort_custom(func(a, b): return a[0] > b[0])
					_scegli()
					return true
				var c := _applica(_m, _voti[_indice][1])
				if c == null or c.S["fase"] != "turno" or c.S["turno"] != _g:
					_indice += 1
					continue
				var b := valuta(c, _g)
				_secondi = [c, b, mosse(c, _g), 0, 0.0]
			else:
				var l: Array = _secondi[2]
				if _secondi[3] >= l.size():
					_voti[_indice][0] += 0.75 * _secondi[4]
					_secondi = []
					_indice += 1
					continue
				var v := _guadagno(_secondi[0], _g, l[_secondi[3]], _secondi[1])
				_secondi[4] = maxf(_secondi[4], v)
				_secondi[3] += 1
	return false

func _applica(m: Motore, cmd: Dictionary) -> Motore:
	var c := m.copia()
	c.muto = true
	c.forza = 1 if cmd.get("pr", 1.0) > 0.35 else 0
	if c.esegui(cmd).is_empty():
		return null
	c.forza = -1
	return c

func _guadagno(m: Motore, g: int, cmd: Dictionary, base: float) -> float:
	var bonus := 0.0
	if cmd["t"] == "az":
		var a: String = m.azione(cmd["c"], cmd["i"]).get("a", "")
		match a:
			"comanda":
				return 6.0 * m.azione(cmd["c"], cmd["i"])["x"]
			"rinforza":
				var vite := _vite(m)
				var v := 0.0
				for k in cmd["x"]:
					v += _bisogno(m, g, k, vite[Motore.TI[k]]) * _snello(m, g) * 1.55
				# rinforzare presto rende di più che rinforzare tardi
				return v * clampf(1.25 - 0.05 * m.S["round"], 0.55, 1.2)
			"aereo":
				return 7.0
			"ricognizione":
				bonus = 6.0
			"ispira":
				# vale quanto il miglior uso della carta che torna in mano
				var c := _applica(m, cmd)
				if c == null:
					return -99.0
				var b := valuta(c, g)
				var best := 0.0
				var ch: int = cmd["x"][0] >> 4
				for q in mosse(c, g):
					if q["c"] >> 4 == ch and q["t"] == "az":
						best = maxf(best, _guadagno_base(c, g, q, b))
				return best * 0.95
			"bombarda":
				var c := m.copia()
				c.muto = true
				c.forza = 1
				if c.esegui(cmd).is_empty():
					return -99.0
				var p := 0.0
				var chi := m.in_tessera(m.S["p"][g]["mira"])
				for q in chi:
					p += Motore.probabilita(1, m.serve("bombarda", 0, q))
				return (valuta(c, g) - base) * p / maxf(1.0, chi.size())
			"granata", "bomba":
				var c := m.copia()
				c.muto = true
				c.forza = 1
				if c.esegui(cmd).is_empty():
					return -99.0
				return (valuta(c, g) - base) * 0.3
			"punta":
				var v := 0.0
				for q in m.in_tessera(cmd["x"]):
					var mio: bool = m.S["v"][q]["g"] == g if (q as String).begins_with("v_") else m.S["u"][q]["g"] == g
					if (q as String).begins_with("v_"):
						continue
					v += (-1.3 if mio else 1.0) * Motore.probabilita(1, m.serve("bombarda", 0, q)) * 9.0
				var ora := 0.0
				if m.S["p"][g]["mira"] >= 0:
					for q in m.in_tessera(m.S["p"][g]["mira"]):
						if not (q as String).begins_with("v_"):
							ora += (-1.3 if m.S["u"][q]["g"] == g else 1.0) * Motore.probabilita(1, m.serve("bombarda", 0, q)) * 9.0
				return v - ora - 0.5
			"mina":
				if (cmd["x"][1] as String).begins_with("via"):
					return 1.5
				var t: int = cmd["x"][0]
				var vicini := 0.0
				for b in m.S["u"]:
					if m.S["u"][b]["g"] != g and m.S["u"][b]["st"] == 1:
						vicini = maxf(vicini, 3.0 - m.dist[m.S["u"][b]["t"]][t])
				return 1.2 + vicini
	return _guadagno_base(m, g, cmd, base) + bonus

func _guadagno_base(m: Motore, g: int, cmd: Dictionary, base: float) -> float:
	var c := m.copia()
	c.muto = true
	c.forza = 1
	if c.esegui(cmd).is_empty():
		return -99.0
	var v := valuta(c, g) - base
	if cmd.has("pr"):
		v = v * cmd["pr"]
		var a: String = m.azione(cmd["c"], cmd["i"])["a"]
		if a == "sopprimi":
			v = v * 1.3 + cmd["pr"] * _urgenza(m, g, cmd["x"])
	if cmd["t"] == "az" and cmd["i"] == Motore.RIPARO:
		v = v * 0.8 - 0.6
	if cmd["t"] == "vei":
		v -= 0.4 if not m.S["att"].is_empty() else 1.6
	return v

## sopprimere chi sta per prendere un obiettivo vale di più
func _urgenza(m: Motore, g: int, x: Dictionary) -> float:
	var b: String = x["b"]
	if b.begins_with("v_") or b.substr(3, 2) != "fu":
		return 0.0
	var t: int = m.S["u"][b]["t"]
	return 4.0 if m.S["ob"][t] > 0 and m.S["ct"][t][1 - g] < 2 else 0.0

func _scegli() -> void:
	if _voti.is_empty():
		scelta = {"t": "fine"}
		return
	# una recluta non vede sempre la mossa migliore
	if livello == 0:
		for v in _voti:
			v[0] += rng.randf_range(-15.0, 15.0)
		_voti.sort_custom(func(a, b): return a[0] > b[0])
	elif livello == 1:
		for v in _voti:
			v[0] += rng.randf_range(-2.0, 2.0)
		_voti.sort_custom(func(a, b): return a[0] > b[0])
	if _voti[0][0] <= (0.05 if livello > 0 else -1.0):
		scelta = {"t": "fine"}
	else:
		scelta = (_voti[0][1] as Dictionary).duplicate()
		scelta.erase("pr")

func decidi(m: Motore, g: int) -> Dictionary:
	if m.S["fase"] == "iniziativa":
		return iniziativa(m, g)
	if m.S["fase"] == "posa":
		return posa(m)
	inizia(m, g)
	while not passo(1000):
		pass
	return scelta

# ============================================================================ iniziativa e posa iniziale
func iniziativa(m: Motore, g: int) -> Dictionary:
	var c := _copia_onesta(m, g)
	# quanto varrebbe ogni carta se giocata nel turno
	c.S["fase"] = "turno"
	c.S["turno"] = g
	var base := valuta(c, g)
	var uso := {}
	for q in mosse(c, g):
		if q["t"] != "az" or q["i"] == Motore.RIPARO:
			continue
		uso[q["c"] >> 4] = maxf(uso.get(q["c"] >> 4, 0.0), _guadagno(c, g, q, base))
	# importanza di muovere per primi: chi è vicino a colpire o a chiudere la partita
	var imp := 4.0
	for q in 2:
		for o in m._obiettivi(q):
			if o["t"] == "punti":
				var manca: int = o["n"] - m.punti(q)
				if manca <= 3:
					imp += 7.0 if manca <= 1 else (4.0 if manca == 2 else 2.0)
			elif o["t"] == "blocca":
				imp += 2.5
			else:
				imp += 3.0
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

func posa(m: Motore) -> Dictionary:
	var l := m.opzioni_posa()
	if m.S["turno"] == 0:
		# il Guastatore aspetta sulla strada del convoglio
		var uscita := _mete(m, 1)
		var best: Dictionary = l[0]
		var bv := 999.0
		for o in l:
			var d := 0.0
			for v in m.S["v"]:
				d += m.dist[o["x"]][m.S["v"][v]["t"]]
			for t in uscita:
				d += m.dist[o["x"]][t] * 0.5
			d += rng.randf()
			if d < bv:
				bv = d
				best = o
		return best
	return l[rng.randi_range(0, l.size() - 1)]
