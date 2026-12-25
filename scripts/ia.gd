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
const DEMOLISCE := {"sa": 2, "se": 2, "ge": 3, "gu": 2}
const DADI := {"fu": 1, "es": 1, "mg": 2, "ce": 3, "mo": 1, "sm": 1, "se": 1, "at": 1, "ge": 1, "sa": 1, "gr": 1, "mi": 1, "gu": 1, "cr": 1, "pi": 1, "cn": 1, "me": 1}

## pesi della valutazione, regolati con migliaia di partite automatiche (tests/sfida.gd)
const PESI := {"nemico": 0.92, "mio_rischio": 1.15, "suo_rischio": 0.8, "medio": 95.0, "tutti": 160.0, "tiro": 0.33, "attivo": 1.15, "veicolo": 4.0, "bersaglio": 0.22,
	"mazzo": 35.0, "unita": 0.76, "accosta": 0.36, "punti": 190.0, "minaccia": 0.13, "soppresso": 0.3, "largo": 0.42, "rinforza": 1.6, "comanda": 6.3,
	"ricognizione": 9.0, "urgenza": 4.6, "blocca": 1.0, "fuga": 1.0, "snello": 17.0, "peso_mazzo": 0.5, "sopprimi": 1.05, "assenza": 0.24, "occupata": 0.35, "altre": 0.35, "caccia": 1.2}
var P := PESI.duplicate()
var seguito := true          # Esperto: guarda anche l'ordine successivo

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
var _note := {}
static var _tipi_di := {}
var _terreno := 0
var _mira_mia := {}        # valore di un colpo sui miei reparti, probabilità che arrivi, carte che avevano
var _esposti := {}
var _ne_avevo := {}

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
	_terreno = (m.S["ct"] as Array).hash() ^ ((m.S["str"] as Array).hash() << 7)
	var rischio := [_bersagli(m, 0, vite), _bersagli(m, 1, vite)]     # quanto pesa, per chi li difende, un colpo su ciascun bersaglio
	return _parte(m, g, vite, rischio[1 - g]) - _parte(m, 1 - g, vite, rischio[g]) * P["nemico"] \
		- _pericolo(m, g, vite, rischio[g]) * carattere["prudenza"] * P["mio_rischio"] + _pericolo(m, 1 - g, vite, rischio[1 - g]) * P["suo_rischio"] * carattere["fuoco"]

## se l'avversario vince neutralizzando certi reparti di g: quanto gli frutta il prossimo colpo su ognuno.
## Ogni carta persa avvicina la fine, e l'ultimo bersaglio rimasto vale la partita: per questo il valore raddoppia a ogni colpo.
## In «tot» c'è quanto l'avversario è già vicino a riuscirci.
func _bersagli(m: Motore, g: int, vite: PackedInt32Array) -> Dictionary:
	var r := {"tot": 0.0}
	for o in m._obiettivi(1 - g):
		if o["t"] != "neutralizza":
			continue
		var neut: Array = m.S["p"][1 - g]["neut"]
		var l: Array = []          # [pedina, quanto manca a perderla: 1 = già persa]
		if o.has("n") and o["n"] < 99:
			for b in m.S["u"]:
				if m.S["u"][b]["g"] == g and m.S["u"][b]["st"] == 1:
					l.append([b, pow(0.5, vite[Motore.TI[b]] + 1)])
			l.sort_custom(func(a, b): return a[1] > b[1])
			var manca: int = maxi(1, o["n"] - neut.size())
			var per: float = 200.0 / o["n"]
			r["tot"] += per * neut.size()
			for i in l.size():
				var v: float = per * l[i][1] * (1.0 if i < manca else 0.5)
				if manca == 1:
					v += P["tutti"] * l[i][1] * (1.0 if i == 0 else 0.5)
				r[l[i][0]] = r.get(l[i][0], 0.0) + v
				if i < manca:
					r["tot"] += v
			continue
		var nomi: Array = o.get("tutti", []).duplicate()
		if o.has("n"):
			for b in m.S["u"]:
				if m.S["u"][b]["g"] == g and m.S["u"][b]["st"] in [1, 2]:
					nomi.append(b)
		for b in nomi:
			l.append([b, _persa(m, b, neut, vite)])
		if o.has("uno"):
			var best: Array = ["", 0.0]
			for b in o["uno"]:
				var q := _persa(m, b, neut, vite)
				if q > best[1]:
					best = [b, q]
			for b in o["uno"]:
				if b != best[0]:
					r[b] = r.get(b, 0.0) + 0.5 * P["medio"] / (nomi.size() + 1) * _persa(m, b, neut, vite)
			l.append(best)
		if l.is_empty():
			continue
		var insieme := 1.0
		for q in l:
			insieme *= q[1]
		for q in l:
			r["tot"] += P["medio"] / l.size() * q[1]
			if q[1] < 1.0 and q[0] != "":
				r[q[0]] = r.get(q[0], 0.0) + P["medio"] / l.size() * q[1] + P["tutti"] * insieme
		r["tot"] += P["tutti"] * insieme
	return r

func _persa(m: Motore, b: String, neut: Array, vite: PackedInt32Array) -> float:
	if neut.has(b):
		return 1.0
	if b.begins_with("v_"):
		return pow(0.5, 0.8 * (Motore.INTEGRITA - m.S["v"][b]["d"])) if m.S["v"][b]["st"] == 1 else 0.0
	return pow(0.5, vite[Motore.TI[b]] + 1) if m.S["u"][b]["st"] in [0, 1] else 0.0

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
	# le strade cambiano solo quando si esplora o si demolisce: si ricalcolano di rado
	var k := (_terreno << 9) ^ (da << 3) ^ (g << 2) ^ (2 if libero else 0) ^ (1 if veicolo else 0)
	if not _note.has(k):
		if _note.size() > 4000:
			_note.clear()
		_note[k] = _calcola_strade(m, g, da, libero, veicolo)
	return _note[k]

func _calcola_strade(m: Motore, g: int, da: int, libero: bool, veicolo: bool) -> PackedInt32Array:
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

func _parte(m: Motore, g: int, vite: PackedInt32Array, mira: Dictionary) -> float:
	var S := m.S
	var tot := 0.0
	var afr := m.africa()
	var p: Dictionary = S["p"][g]
	# --- reparti
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g:
			continue
		var peso: float = PESO.get((b as String).substr(3, 2), 8.0) * P["unita"]
		var w: float = VITA[mini(vite[Motore.TI[b]], 6)]
		if u["st"] == 1:
			tot += peso * w
			if u["s"] == 1:
				tot -= peso * P["soppresso"]
			if u["v"] != "":
				tot += 1.2
				var ap: Dictionary = Motore.D["veicoli"][u["v"]]
				if not (ap["posti"][u["p"]] as Array).is_empty() and (not ap.has("spec") or Motore.D["tipi"][b]["spec"] == ap["spec"][u["p"]]):
					tot += 2.5 if u["p"] == 0 else 1.5
		elif u["st"] == 0:
			tot += peso * (P["assenza"] if vite[Motore.TI[b]] > 0 else 0.06)
		elif u["st"] == 3:
			tot += peso
	for v in S["v"]:
		var vv: Dictionary = S["v"][v]
		if vv["g"] == g and vv["st"] == 1:
			tot += 10.0 - vv["d"] * 2.0 - (3.0 if vv["d"] >= 3 else 0.0)
	# --- mazzo: conta la qualità media di ciò che si pesca
	var somma := 0.0
	var n := 0
	var fz: String = m.sc["faz"][g]
	if not _tipi_di.has(fz):
		_tipi_di[fz] = range(Motore.TL.size()).filter(func(i): return Motore.TL[i].left(2) == fz)
	for i in _tipi_di[fz]:
		if vite[i] == 0:
			continue
		var k: String = Motore.TL[i]
		n += vite[i]
		somma += vite[i] * _pregio(m, g, k)
	if n > 0:
		tot += (somma / n) * P["mazzo"] * carattere["nebbia"] + minf(n, 12) * 0.35 - maxf(0.0, n - 15) * P["peso_mazzo"]
	# --- obiettivi
	tot += mira["tot"]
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
	return P["largo"] * f + (1.0 - P["largo"]) * f * f * f * f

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

## quanto i miei cacciatori di mezzi (guastatori, genieri, anticarro, cannoniere) sono vicini a colpire un veicolo (0-1)
func _caccia(m: Motore, g: int, v: String, vite: PackedInt32Array) -> float:
	var t: int = m.S["v"][v]["t"]
	if t < 0 or m.S["v"][v]["st"] != 1:
		return 0.0
	var best := 0.0
	var altri := 0.0
	for q in m.S["u"]:
		var u: Dictionary = m.S["u"][q]
		if u["g"] != g or u["st"] != 1 or vite[Motore.TI[q]] == 0:
			continue
		var k := (q as String).substr(3, 2)
		var d: int = m.dist[u["t"]][t]
		var f := 0.0
		if g == 0 and DEMOLISCE.has(k):
			f = pow(0.7, d)
		if k == "at" or (k == "cn" and u["v"] != ""):
			f = maxf(f, 0.6 * pow(0.82, d))
		if f == 0.0:
			continue
		f *= (0.7 if u["s"] == 1 else 1.0) * minf(1.0, 0.7 + 0.15 * vite[Motore.TI[q]])
		altri += minf(best, f)
		best = maxf(best, f)
	return minf(1.3, best + 0.3 * altri)

func _progresso(m: Motore, g: int, o: Dictionary, vite: PackedInt32Array) -> float:
	var S := m.S
	var afr := m.africa()
	var tot := 0.0
	# col passare dei round chi deve attaccare si fa più deciso
	var avanti: float = carattere["avanti"] * (minf(1.3, 0.95 + 0.03 * S["round"]) + clampf(0.07 * (S["round"] - 14), 0.0, 1.8))
	match o["t"]:
		"punti":
			var per: float = clampf(P["punti"] / o["n"], 21.0, 80.0 * P["punti"] / 230.0)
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
			# conta soprattutto la strada più corta ai punti che mancano: il resto delle tessere vale poco
			var vie: Array = []        # [facilità, punti]
			for t in S["ct"].size():
				var val: int = S["ob"][t]
				var str: String = S["str"][t]
				var vs: int = Motore.D["strutture"][str][1] if str != "" else 0
				if g == 1:
					val += vs
				if val > 0:
					var ostili := m.nemici_in(g, t).size()
					if S["ct"][t][g] == 2:
						# minaccia: un nemico sopra o vicino può ribaltarla
						if ostili > 0:
							tot -= per * val * P["minaccia"]
					else:
						var migliore := 0.0
						for q in chi:
							migliore = maxf(migliore, q[1] * _vicino(q[0][t] * q[2]))
						# in Normandia una tessera occupata dal nemico non si può prendere
						if ostili > 0 and not afr:
							migliore *= P["occupata"] / ostili
						vie.append([migliore, val])
						if S["ct"][t][g] == 1:
							tot += per * val * 0.07
				if g == 0 and vs > 0:
					var migliore := 0.0
					for q in demo:
						migliore = maxf(migliore, q[1] * _vicino(q[0][t] * q[2]))
					vie.append([migliore, vs])
			vie.sort_custom(func(x, y): return x[0] > y[0])
			var manca: int = o["n"] - fatti
			for q in vie:
				var utili: float = clampf(manca, 0, q[1])
				tot += per * P["accosta"] * avanti * q[0] * (utili + (q[1] - utili) * P["altre"])
				manca -= q[1]
		"blocca":
			for s in "abc":
				var k: String = m.sc["faz"][1 - g] + "_fu" + s
				if S["u"].has(k):
					tot -= P["blocca"] * (9.0 * mini(vite[Motore.TI[k]], 5) + (16.0 if S["u"][k]["st"] == 1 else 0.0))
		"neutralizza":
			var neut: Array = S["p"][g]["neut"]
			if o.has("n"):
				var per: float = 26.0
				for b in S["u"]:
					if S["u"][b]["g"] != g and S["u"][b]["st"] == 1:
						tot += per * P["tiro"] * 0.4 * _tiro_su(m, g, b, vite)
			else:
				var l: Array = o.get("tutti", []).duplicate()
				if o.has("uno"):
					l.append_array(o["uno"])
				for b in l:
					var per: float = 95.0 / l.size()
					if neut.has(b):
						tot += per * 0.45
					elif (b as String).begins_with("v_"):
						# chi può fermare un veicolo deve avvicinarsi
						tot += per * P["caccia"] * avanti * _caccia(m, g, b, vite)
					else:
						tot -= 0.02 * per * mini(m.in_riserva(1 - g, b), 4)
						tot += per * P["tiro"] * avanti * _tiro_su(m, g, b, vite)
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
				tot += 150.0 * P["fuga"] * migliore * avanti
			else:
				var per: float = (24.0 if o.has("n") else 100.0) * P["fuga"]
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
					if o["t"] != "senza_ruote":
						tot += 30.0 * P["caccia"] * avanti * _caccia(m, g, v, vite)
				elif o["t"] == "senza_ruote" and vv["st"] == 1:
					tot += 18.0
			for b in o.get("soldati", []):
				if S["u"][b]["st"] == 1:
					tot -= 4.0 * mini(vite[Motore.TI[b]], 4)
	return tot

## perdite attese nel prossimo turno nemico per i reparti del giocatore g, a piedi e a bordo dei veicoli.
## Un nemico conta quanto è probabile che peschi la sua carta. «esiti» (se c'è) riceve la probabilità di colpo su ognuno.
func _pericolo(m: Motore, g: int, vite: PackedInt32Array, mira: Dictionary, esiti = null) -> float:
	var S := m.S
	var tot := 0.0
	var tiratori: Array = []          # [tessera, dadi, dadi anticarro, dadi di demolizione, quanto è attivo, mortaio]
	var pe: Dictionary = S["p"][1 - g]
	var mazzo: int = pe["mano"].size() + pe["mazzo"].size() + pe["scarti"].size() + pe["gioco"].size()
	for e in S["u"]:
		var u: Dictionary = S["u"][e]
		if u["g"] == g or u["st"] != 1 or vite[Motore.TI[e]] == 0 or S["nasc"] == e:
			continue
		var k := (e as String).substr(3, 2)
		var fuoco: int = DADI.get(k, 1)
		var at := 2 if k == "at" else 0
		var de: int = DEMOLISCE.get(k, 0) if g == 1 else 0
		if u["v"] != "":
			de = 0
			for a in m.azioni_posto(e):
				if a["a"] == "attacca":
					fuoco = maxi(fuoco, a["x"])
				elif a["a"] == "anticarro":
					at = maxi(at, a["x"])
		var attivo := 1.0 - pow(1.0 - minf(0.9, 4.2 / maxf(mazzo, 5.0)), vite[Motore.TI[e]])
		tiratori.append([u["t"], fuoco, at, de, attivo * (0.5 if u["s"] == 1 else 1.0) * P["attivo"], k == "mo"])
	if tiratori.is_empty():
		return 0.0
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["g"] != g or u["st"] != 1 or u["v"] != "" or S["nasc"] == b:
			continue
		var salvi := 1.0
		var dif: int = Motore.D["pedine"][b]["dif"]
		for q in tiratori:
			if q[5]:
				if S["p"][1 - g]["mira"] == u["t"]:
					salvi *= 1.0 - Motore.probabilita(1, dif + m.copertura(u["t"], -1, true)) * q[4]
				continue
			salvi *= 1.0 - Motore.probabilita(q[1], dif + m.copertura(u["t"], q[0]) + m.dist[q[0]][u["t"]]) * q[4]
		tot += (1.0 - salvi) * (_ferita(b, vite) + 1.0 + mira.get(b, 0.0))
		if esiti != null:
			esiti[b] = 1.0 - salvi
	for v in S["v"]:
		var vv: Dictionary = S["v"][v]
		if vv["st"] != 1:
			continue
		var chi := m.a_bordo(v)
		if chi.is_empty() and vv["g"] != g:
			continue
		if not chi.is_empty() and S["u"][chi[0]]["g"] != g:
			continue
		var dv: Dictionary = Motore.D["veicoli"][v]
		var salvi := 1.0
		for q in tiratori:
			var d: int = m.dist[q[0]][vv["t"]]
			var c: int = d + m.copertura(vv["t"], q[0])
			var p := 0.0
			if q[2] > 0:
				p = Motore.probabilita(q[2], dv["cor"] + c)
			if dv["dif"] > 0:
				p = maxf(p, Motore.probabilita(q[1], dv["dif"] + c))
			if q[3] > 0 and d <= 1:
				p = maxf(p, Motore.probabilita(q[3], dv["cor"]) * (1.0 if d == 0 else 0.5))
			salvi *= 1.0 - p * q[4]
		# chi colpisce sceglie la vittima: conta la peggiore
		var danno := 0.0
		for b in chi:
			danno = maxf(danno, _ferita(b, vite) + mira.get(b, 0.0))
			if esiti != null:
				esiti[b] = 1.0 - salvi
		danno += P["veicolo"] * (1.6 if vv["d"] == Motore.CRITICO - 1 else 1.0) + mira.get(v, 0.0)
		tot += (1.0 - salvi) * danno
	return tot

## quanto vale la prossima carta che un reparto perde
func _ferita(b: String, vite: PackedInt32Array) -> float:
	var v := vite[Motore.TI[b]]
	return PESO.get(b.substr(3, 2), 8.0) * (VITA[mini(v, 6)] - (VITA[mini(v - 1, 6)] if v > 0 else 0.0))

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
	return clampf(P["snello"] / maxf(n, 1.0), 0.35, 1.25)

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
	# chi è bersaglio dell'obiettivo nemico va tenuto in vita, soprattutto se è sotto tiro
	v += _mira_mia.get(k, 0.0) * pow(0.5, ne_ho - _ne_avevo.get(k, ne_ho) + 1) * (0.06 + P["bersaglio"] * _esposti.get(k, 0.0))
	for ob in m._obiettivi(1 - g):
		if ob["t"] == "blocca" and k.substr(3, 2) == "fu":
			v *= 1.35
	return v

# ============================================================================ scelta dell'ordine
func inizia(m: Motore, g: int) -> void:
	_m = _copia_onesta(m, g)
	_g = g
	var vite := _vite(_m)
	_mira_mia = _bersagli(_m, g, vite)
	_esposti = {}
	_pericolo(_m, g, vite, _mira_mia, _esposti)
	_ne_avevo = {}
	for b in _mira_mia:
		if Motore.TI.has(b):
			_ne_avevo[b] = vite[Motore.TI[b]]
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
				if livello >= 2 and prove > 0 and _voti.size() >= 1:
					_prepara_prove()
					_fase = 2
					continue
				if livello < 2 or not seguito or _voti.size() < 2:
					_scegli()
					return true
				_fase = 1
				_indice = 0
				continue
			var cmd: Dictionary = _fila[_indice]
			_indice += 1
			_voti.append([_guadagno(_m, _g, cmd, _base), cmd])
		elif _fase == 2:
			if _passo_prove():
				return true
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

# ---------------------------------------------------------------------------- partite immaginate (Esperto)
## Per gli ordini migliori immagina come va avanti: il resto del turno e la risposta del nemico, con dadi e carte a caso.
var prove := 4                 # quante volte per ordine
var _rosa: Array = []          # [somma, quante, ordine, voto di partenza]
var _gara := {}                # partita immaginata in corso

func _prepara_prove() -> void:
	_rosa = []
	for v in _voti.slice(0, 4):
		if v[0] > -4.0 or _rosa.is_empty():
			_rosa.append([0.0, 0, v[1], v[0]])
	_rosa.append([0.0, 0, {"t": "fine"}, 0.0])
	_gara = {}
	_indice = 0

func _passo_prove() -> bool:
	if _gara.is_empty():
		if _indice >= _rosa.size() * prove:
			var best := 0
			for i in _rosa.size():
				_rosa[i][0] = _rosa[i][0] / maxi(1, _rosa[i][1]) + 0.35 * _rosa[i][3]
				if _rosa[i][0] > _rosa[best][0]:
					best = i
			scelta = (_rosa[best][2] as Dictionary).duplicate()
			scelta.erase("pr")
			return true
		var r: Array = _rosa[_indice % _rosa.size()]
		# le stesse carte coperte e gli stessi dadi per tutti gli ordini dello stesso giro: confronto più equo
		var seme = (_indice / _rosa.size()) * 7919 + _m.S["round"] * 31 + 5
		var c := _m.copia()
		c.muto = true
		c.rng.seed = seme
		var a: Dictionary = c.S["p"][1 - _g]
		var tutte: Array = a["mano"] + a["mazzo"]
		var n: int = a["mano"].size()
		c._mescola(tutte)
		a["mano"] = tutte.slice(0, n)
		a["mazzo"] = tutte.slice(n)
		c._mescola(c.S["p"][_g]["mazzo"])
		var cmd: Dictionary = (r[2] as Dictionary).duplicate()
		cmd.erase("pr")
		if c.esegui(cmd).is_empty():
			r[0] -= 99.0
			r[1] += 1
			_indice += 1
			return false
		_gara = {"m": c, "r": r, "fine": _m.S["round"] + (1 if _m.S["ini"] == _g else 2), "passi": 0}
		return false
	var c: Motore = _gara["m"]
	# si ferma quando il nemico ha avuto il suo turno
	var finita: bool = c.S["fase"] == "fine" or _gara["passi"] > 24 or (_gara.get("risposta", false) and not (c.S["fase"] == "turno" and c.S["turno"] == 1 - _g))
	if finita:
		var v := valuta(c, _g)
		_gara["r"][0] += clampf(v - _base, -250.0, 250.0)
		_gara["r"][1] += 1
		_gara = {}
		_indice += 1
		return false
	_gara["passi"] += 1
	var g: int = c.attori()[0]
	if c.S["fase"] == "iniziativa":
		var mano: Array = c.S["p"][g]["mano"]
		c.esegui({"t": "ini", "g": g, "c": mano[c.rng.randi() % mano.size()]})
		return false
	if g != _g:
		_gara["risposta"] = true
	c.esegui(_svelta(c, g))
	return false

## scelta rapida per le partite immaginate
func _svelta(m: Motore, g: int) -> Dictionary:
	var c_rapida := true       # nelle prove niente salite e discese: costano troppo tempo
	var base := valuta(m, g)
	var best := {"t": "fine"}
	var bv := 0.05
	for cmd in mosse(m, g):
		if cmd["t"] == "vei":
			if c_rapida:
				continue
		elif cmd["t"] == "az" and cmd["i"] == Motore.RIPARO:
			continue
		var v := _guadagno(m, g, cmd, base)
		if v > bv:
			bv = v
			best = cmd
	best = best.duplicate()
	best.erase("pr")
	return best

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
	# salire, scendere o cambiare posto è gratis: vale quanto ciò che la stessa carta può fare subito dopo
	if cmd["t"] == "vei" and (m.S["att"].is_empty() or not m.S["att"]["fatto"]):
		var c := _applica(m, cmd)
		if c == null:
			return -99.0
		var b := valuta(c, g)
		var best := 0.0
		for q in mosse(c, g):
			if q["t"] == "az" and q["c"] == cmd["c"] and q["i"] != Motore.RIPARO:
				best = maxf(best, _guadagno(c, g, q, b))
		return b - base + best - 0.4
	if cmd["t"] == "az":
		var a: String = m.azione(cmd["c"], cmd["i"]).get("a", "")
		match a:
			"comanda":
				return P["comanda"] * m.azione(cmd["c"], cmd["i"])["x"]
			"rinforza":
				var vite := _vite(m)
				var v := 0.0
				for k in cmd["x"]:
					v += _bisogno(m, g, k, vite[Motore.TI[k]]) * _snello(m, g) * P["rinforza"]
				# rinforzare presto rende di più che rinforzare tardi
				return v * clampf(1.25 - 0.05 * m.S["round"], 0.55, 1.2)
			"aereo":
				return 7.0
			"ricognizione":
				bonus = P["ricognizione"]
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
			v = v * P["sopprimi"] + cmd["pr"] * _urgenza(m, g, cmd["x"])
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
	return P["urgenza"] if m.S["ob"][t] > 0 and m.S["ct"][t][1 - g] < 2 else 0.0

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
