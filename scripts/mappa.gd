class_name Mappa
extends Control
## Il campo di battaglia in 2D: tessere, segnalini, pedine e veicoli originali, bersagli evidenziati ed effetti.
## Mouse: trascina = sposta, rotella = zoom, tasto destro trascinato = ruota.
## Dita: una sposta, due ingrandiscono, ruotano (nel verso delle dita) e spostano.

signal tessera_cliccata(t: int)
signal pedina_cliccata(b: String)

const L := 200.0            # lato di una tessera
var m: Motore               # motore da cui leggere (tavolo vero, copia dell'ospite o replay)
var S := {}
var per := -1               # chi guarda (per il Guastatore nascosto); -1 = tutti
var font: Font
var font_t: Font

# evidenziazioni
var ev_tessere := {}        # tessera -> Color
var ev_pedine := {}         # pedina -> {"c": Color, "s": "55%"}
var ev_via: Array = []      # percorso in costruzione
var scelta := ""            # pedina della carta scelta
var ev_bordi: Array = []    # [t1, t2] confini su cui si può posare una mina

var zoom := 1.0
var centro := Vector2.ZERO  # punto della mappa al centro della vista
var rot := 0.0
var _vis := {}              # pedina -> {"p": Vector2, "d": diametro} posizione disegnata
var _eff: Array = []        # effetti: {"t": tipo, "p": punto, "n": secondi passati, "d": durata, ...}
var _tex := {}
var _tocco := ToccoMappa.new()
var _giu := false
var _mosso := false
var _da := Vector2.ZERO
var _tempo := 0.0
var _gira := false
var veloce := 1.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func(): adatta())

func st() -> bool:
	return m != null and m.sc.get("gioco", "") == "stalingrado"
## nome della pedina nell'archivio delle immagini (Stalingrad ha le sue)
func img_ped(b: String) -> String:
	return ("st_" + b) if st() else b

func tex(p: String) -> Texture2D:
	if not _tex.has(p):
		_tex[p] = load("res://assets/" + p + ".webp") if ResourceLoader.exists("res://assets/" + p + ".webp") else null
	return _tex[p]

# ============================================================================ geometria
var girata := false        # mappe più alte che larghe: girate di un quarto, con le pedine sempre dritte
var margine_sotto := 0.0
# Callisto: una tavola unica a spazi irregolari (coordinate dei poligoni a scala 1400)
const TAV := 1400.0
var _poli: Array = []      # PackedVector2Array per spazio
var _sc_poli := ""
func tavola() -> bool:
	return m != null and m.sc.has("tavola")
func _prepara_poli() -> void:
	if _sc_poli == m.sc["id"]:
		return
	_sc_poli = m.sc["id"]
	_poli = []
	for q in m.sc.get("tessere", []):
		var a := PackedVector2Array()
		for v in q.get("p", []):
			a.append(Vector2(v[0], v[1]))
		_poli.append(a)
func angolo(t: int) -> Vector2:
	if tavola():
		return mezzo(t) - Vector2(L, L) * 0.5
	var q = m.sc["tessere"][t]
	return Vector2(q["r"], -q["c"]) * L if girata else Vector2(q["c"], q["r"]) * L
func mezzo(t: int) -> Vector2:
	if tavola():
		var c = m.sc["tessere"][t]["c"]
		return Vector2(c[0], c[1])
	return angolo(t) + Vector2(L, L) * 0.5
func _riquadro() -> Rect2:
	if tavola():
		_prepara_poli()
		var r := Rect2(_poli[0][0], Vector2.ZERO)
		for a in _poli:
			for v in a:
				r = r.expand(v)
		return r.grow(30)
	var r := Rect2(angolo(0), Vector2(L, L))
	for t in m.sc["tessere"].size():
		r = r.merge(Rect2(angolo(t), Vector2(L, L)))
	return r
func trasf() -> Transform2D:
	return Transform2D(rot, Vector2(zoom, zoom), 0.0, size * 0.5) * Transform2D(0.0, -centro)
func a_schermo(p: Vector2) -> Vector2:
	return trasf() * p
func a_mappa(p: Vector2) -> Vector2:
	return trasf().affine_inverse() * p

func adatta() -> void:
	if m == null or size.x < 10:
		return
	var prima := girata
	var alt := size.y - margine_sotto
	girata = false
	if tavola():
		var rr := _riquadro()
		rot = 0.0
		zoom = minf(size.x / rr.size.x, alt / rr.size.y)
		centro = rr.get_center() + Vector2(0, margine_sotto * 0.5 / zoom)
		queue_redraw()
		return
	var r := _riquadro()
	var z1 := minf(size.x / (r.size.x + 24), alt / (r.size.y + 24))
	var z2 := minf(size.x / (r.size.y + 24), alt / (r.size.x + 24))
	girata = z2 > z1 * 1.12
	r = _riquadro()
	rot = 0.0
	zoom = maxf(z1, z2) if girata else z1
	centro = r.get_center() + Vector2(0, margine_sotto * 0.5 / zoom)
	if prima != girata and not S.is_empty():
		_vis = {}
		mostra(m, S)
	queue_redraw()

func mostra(mot: Motore, stato: Dictionary, subito := false) -> void:
	var nuova = m == null or mot == null or m.sc.get("id", "") != mot.sc.get("id", "")
	m = mot
	S = stato
	if m == null:
		return
	if nuova or subito:
		_vis = {}
	var mete := _posti()
	for b in _vis.keys():
		if not mete.has(b):
			_vis.erase(b)
	for b in mete:
		if not _vis.has(b):
			_vis[b] = {"p": mete[b]["p"], "d": mete[b]["d"]}
		_vis[b]["m"] = mete[b]["p"]
		_vis[b]["md"] = mete[b]["d"]
		_vis[b]["z"] = mete[b]["z"]
	if nuova:
		adatta.call_deferred()
		adatta()
	queue_redraw()

## dove va disegnata ogni pedina
func _posti() -> Dictionary:
	var r := {}
	var per_t := {}
	for v in S["v"]:
		if S["v"][v]["st"] == 1:
			per_t.get_or_add(S["v"][v]["t"], []).append(v)
	for b in S["u"]:
		var u: Dictionary = S["u"][b]
		if u["st"] == 1 and u["v"] == "" and u["t"] >= 0:
			if S["nasc"] == b and per != 0:
				continue
			per_t.get_or_add(u["t"], []).append(b)
	for t in per_t:
		var l: Array = per_t[t]
		# prima il giocatore 0 poi il giocatore 1, sempre nello stesso ordine
		l.sort_custom(func(a, b): return str(_g(a)) + a < str(_g(b)) + b)
		var n := l.size()
		if tavola():
			# attorno al punto più interno dello spazio, in file da tre
			var c := mezzo(t)
			var rag: float = m.sc["tessere"][t].get("rag", 60.0)
			var d := clampf(rag * (1.05 if n == 1 else (0.8 if n <= 2 else 0.62)), 42.0, 76.0)
			var col := mini(n, 3)
			var righe := ceili(float(n) / col)
			for i in n:
				var riga := i / col
				var in_riga := mini(col, n - riga * col)
				var x := ((i % col) - (in_riga - 1) * 0.5) * d * 1.04
				var y := (riga - (righe - 1) * 0.5) * d * 0.98
				r[l[i]] = {"p": c + Vector2(x, y + 8), "d": d, "z": i}
			continue
		var c := angolo(t)
		var col := 2 if n <= 4 else 3
		var d: float = [0.0, 0.58, 0.47, 0.44, 0.44, 0.34, 0.34][mini(n, 6)] if n <= 6 else 0.29
		var righe := ceili(float(n) / col)
		for i in n:
			var riga := i / col
			var in_riga := mini(col, n - riga * col)
			var x := 0.5 + ((i % col) - (in_riga - 1) * 0.5) * (d + 0.02)
			var y := 0.56 + (riga - (righe - 1) * 0.5) * (d * 0.94 + 0.01)
			r[l[i]] = {"p": c + Vector2(x, y) * L, "d": d * L, "z": i}
	return r

func _g(b: String) -> int:
	return S["v"][b]["g"] if b.begins_with("v_") else S["u"][b]["g"]

func ferma() -> bool:
	for b in _vis:
		if (_vis[b]["p"] as Vector2).distance_to(_vis[b]["m"]) > 2.0:
			return false
	return true

func effetto(tipo: String, t: int, altro := {}) -> void:
	if t < 0 or m == null:
		return
	var p := mezzo(t)
	if altro.has("b") and _vis.has(altro["b"]):
		p = _vis[altro["b"]]["p"]
	_eff.append({"t": tipo, "p": p, "n": 0.0, "d": altro.get("d", 1.2), "s": altro.get("s", ""), "c": altro.get("c", Color.WHITE), "da": altro.get("da", p)})
	queue_redraw()

func punto_di(b: String) -> Vector2:
	return _vis[b]["p"] if _vis.has(b) else Vector2.INF

func _process(d: float) -> void:
	if m == null or not is_visible_in_tree():
		return
	_tempo += d
	var muove := false
	for b in _vis:
		var v: Dictionary = _vis[b]
		var dd: Vector2 = v["m"] - v["p"]
		if dd.length() > 0.5:
			v["p"] = v["m"] if dd.length() < 1.0 else (v["p"] as Vector2) + dd * minf(1.0, d * 7.0 * veloce)
			muove = true
		if absf(v["md"] - v["d"]) > 0.3:
			v["d"] = lerpf(v["d"], v["md"], minf(1.0, d * 8.0))
			muove = true
	for e in _eff:
		e["n"] += d
	if not _eff.is_empty():
		_eff = _eff.filter(func(e): return e["n"] < e["d"])
		muove = true
	if muove or not ev_tessere.is_empty() or not ev_pedine.is_empty() or scelta != "" or not ev_bordi.is_empty():
		queue_redraw()

# ============================================================================ disegno
func _cerchio_tex(t: Texture2D, p: Vector2, d: float, mod := Color.WHITE) -> void:
	if t:
		draw_texture_rect(t, Rect2(p - Vector2(d, d) * 0.5, Vector2(d, d)), false, mod)

func _draw() -> void:
	if m == null:
		return
	var tr := trasf()
	draw_set_transform_matrix(tr)
	var pulsa := 0.5 + 0.5 * sin(_tempo * 4.0)
	var n: int = m.sc["tessere"].size()
	var r := _riquadro()
	if tavola():
		_disegna_tavola(tr, pulsa)
		return
	# ombra del tavolo di gioco
	for t in n:
		draw_rect(Rect2(angolo(t) + Vector2(5, 7), Vector2(L, L)), Color(0, 0, 0, 0.35))
	for t in n:
		var q: Dictionary = m.sc["tessere"][t]
		var c := mezzo(t)
		draw_set_transform_matrix(tr * Transform2D((q["rot"] - (1 if girata else 0)) * PI * 0.5, c))
		draw_texture_rect(tex("tessere/" + q["id"]), Rect2(-L / 2, -L / 2, L, L), false)
		draw_set_transform_matrix(tr)
		draw_rect(Rect2(angolo(t), Vector2(L, L)), Color(0, 0, 0, 0.45), false, 1.5)
	# strutture, fuga, obiettivi, controllo, ingressi
	for t in n:
		var q: Dictionary = m.sc["tessere"][t]
		var a := angolo(t)
		if S["str"][t] != "":
			var tx := tex("segnalini/" + S["str"][t])
			draw_set_transform_matrix(tr * Transform2D(0.0, mezzo(t)))
			draw_texture_rect(tx, Rect2(-0.36 * L, -0.30 * L, 0.72 * L, 0.6 * L), false)
			draw_rect(Rect2(-0.36 * L, -0.30 * L, 0.72 * L, 0.6 * L), Color(0.2, 0.12, 0.05, 0.8), false, 1.5)
			draw_set_transform_matrix(tr)
		if q.has("fuga"):
			_cerchio_tex(tex("segnalini/fuga"), a + Vector2(0.87, 0.14) * L, 0.22 * L)
		if q.has("radio"):
			_cerchio_tex(tex("segnalini/radio"), a + Vector2(0.86, 0.36) * L, 0.2 * L)
	var occ := {}
	for i in m.sc["ingressi"]:
		var x: int = occ.get(i[1], 0)
		occ[i[1]] = x + 1
		var nome := "ing_%s_%s" % [i[0], "".join(i[2]).replace("*", "tutti")]
		var a := angolo(i[1])
		_cerchio_tex(tex("segnalini/" + nome), a + Vector2(0.38 + 0.2 * x, 0.115) * L, 0.19 * L, Color(1, 1, 1, 0.94))
	# mine sui confini
	var conta := {}
	for q in S["mine"]:
		var a := mezzo(q[0])
		var b := mezzo(q[1])
		var p := _confine(q[0], q[1])
		var k := "%d-%d" % [mini(q[0], q[1]), maxi(q[0], q[1])]
		var i: int = conta.get(k, 0)
		conta[k] = i + 1
		var lato := (b - a)
		var tang := Vector2(0, 1) if absf(lato.x) > absf(lato.y) else Vector2(1, 0)
		p += tang * (i * 0.17 - 0.08) * L
		var w := 0.19 * L
		draw_texture_rect(tex("segnalini/mina_" + q[2]), Rect2(p - Vector2(w, w * 0.87) * 0.5, Vector2(w, w * 0.87)), false)
	# tessere evidenziate
	for t in ev_tessere:
		var c: Color = ev_tessere[t]
		draw_rect(Rect2(angolo(t) + Vector2(4, 4), Vector2(L - 8, L - 8)), Color(c, 0.13 + 0.12 * pulsa))
		draw_rect(Rect2(angolo(t) + Vector2(4, 4), Vector2(L - 8, L - 8)), Color(c, 0.95), false, 6.0)
	for i in ev_via.size():
		if ev_via[i] >= 0:
			draw_circle(mezzo(ev_via[i]), 20, Color(1, 0.85, 0.3, 0.95))
			_testo_c(str(i + 1), mezzo(ev_via[i]), 26, Color(0.15, 0.1, 0), font_t)
	for q in ev_bordi:
		var p := _confine(q[0], q[1])
		draw_circle(p, 22 + 3 * pulsa, Color(1, 0.85, 0.3, 0.9))
		draw_circle(p, 22 + 3 * pulsa, Color(0.2, 0.12, 0), false, 3.0)
		_testo_c("+", p, 34, Color(0.15, 0.1, 0), font_t)
	# mirini dei mortai
	for g in 2:
		var t: int = S["p"][g]["mira"]
		if t >= 0:
			_cerchio_tex(tex("segnalini/%s_mira" % m.sc["faz"][g]), mezzo(t) + Vector2(0.3, 0.3) * L, 0.34 * L, Color(1, 1, 1, 0.92))
	# pedine
	var l := _vis.keys()
	l.sort_custom(func(a, b): return _vis[a]["z"] < _vis[b]["z"])
	for b in l:
		_pedina(b, pulsa)
	# obiettivi e controllo stanno sopra le pedine: si devono vedere sempre
	for t in n:
		_segni(t)
		if st():
			_segni_st(t)
	for e in _eff:
		_effetto(e)
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Callisto: la tavola originale, gli spazi evidenziati, strutture, porte, civili, segnalini e pedine
func _disegna_tavola(tr: Transform2D, pulsa: float) -> void:
	_prepara_poli()
	draw_texture_rect(tex(m.sc["tavola"]), Rect2(0, 0, TAV, TAV), false)
	var n: int = _poli.size()
	for t in ev_tessere:
		var c: Color = ev_tessere[t]
		draw_colored_polygon(_poli[t], Color(c, 0.16 + 0.14 * pulsa))
		var a: PackedVector2Array = _poli[t].duplicate()
		a.append(a[0])
		draw_polyline(a, Color(c, 0.95), 5.0)
	for t in n:
		var c := mezzo(t)
		var rag: float = m.sc["tessere"][t].get("rag", 60.0)
		if S["str"][t] != "":
			var w := clampf(rag * 0.7, 40, 64)
			_cerchio_tex(tex("segnalini/c_" + S["str"][t]), c + Vector2(rag * 0.55, -rag * 0.55), w)
		if S.has("civ") and S["civ"][t] != "":
			var w := clampf(rag * 0.62, 36, 56)
			_cerchio_tex(tex("segnalini/c_" + S["civ"][t]), c + Vector2(-rag * 0.55, rag * 0.55), w)
	for q in S.get("porte", []):
		if q.size() >= 4:
			var p := Vector2(q[2], q[3])
			var tx := tex("segnalini/c_porta")
			if tx:
				var w := 74.0
				var h := w * tx.get_size().y / tx.get_size().x
				draw_texture_rect(tx, Rect2(p - Vector2(w, h) * 0.5, Vector2(w, h)), false)
	for i in ev_via.size():
		if ev_via[i] >= 0:
			draw_circle(mezzo(ev_via[i]), 18, Color(0.35, 0.95, 1.0, 0.95))
			_testo_c(str(i + 1), mezzo(ev_via[i]), 24, Color(0.02, 0.1, 0.14), font_t)
	var l := _vis.keys()
	l.sort_custom(func(a, b): return _vis[a]["z"] < _vis[b]["z"])
	for b in l:
		_pedina(b, pulsa)
	for t in n:
		_segni_tav(t)
	for e in _eff:
		_effetto(e)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _segni_tav(t: int) -> void:
	var c := mezzo(t)
	var rag: float = m.sc["tessere"][t].get("rag", 60.0)
	var k := 0
	for g in 2:
		var st: int = S["ct"][t][g]
		if st > 0:
			var d := 40.0 if st == 2 else 30.0
			var p := c + Vector2(-rag * 0.62 + k * 36, -rag * 0.62)
			if st == 2:
				draw_circle(p, d * 0.5 + 3, Color(1, 1, 1, 0.9))
			_cerchio_tex(tex("segnalini/%s_%d" % [m.sc["faz"][g], st]), p, d)
			k += 1

## bandierina dell'obiettivo (bordata col colore di chi lo tiene) e segnalini di esplorazione e controllo
func _segni(t: int) -> void:
	var a := angolo(t)
	if S["ob"][t] > 0:
		var v: int = S["ob"][t]
		var w := 0.23 * L
		var r := Rect2(a + Vector2(L - w - 3, 0.03 * L), Vector2(w, w * 0.83))
		for g in 2:
			if S["ct"][t][g] == 2:
				draw_rect(r.grow(5), Color(1, 0.98, 0.9))
				draw_rect(r.grow(4), UI.FAZ[m.sc["faz"][g]])
		if v <= 3:
			draw_texture_rect(tex("segnalini/ob%d" % v), r, false)
		else:
			draw_rect(r, Color(0.62, 0.36, 0.16))
			_testo_c(str(v), r.get_center(), 30, Color.WHITE, font_t)
	var k := 0
	for g in 2:
		var st: int = S["ct"][t][g]
		if st > 0:
			var d := (0.25 if st == 2 else 0.15) * L
			var p := a + Vector2(0.135 * L, 0.135 * L + k * 0.21 * L)
			if st == 2:
				draw_circle(p, d * 0.5 + 3, Color(1, 0.98, 0.9))
			_cerchio_tex(tex("segnalini/%s_%d" % [m.sc["faz"][g], st]), p, d)
			k += 1

## Stalingrad: segnalino della mina secondo esercito, squadra del Geniere e lato (antiuomo o anticarro)
func _mina_st(q: Array) -> String:
	var f: String = m.sc["faz"][q[3]]
	var sq := ""
	if q.size() > 4 and q[4] != "" and Motore.D["pedine"].has(q[4]):
		sq = (Motore.D["pedine"][q[4]]["sq"] as String).left(1)
	if f == "su" and not sq in ["A", "B"]:
		sq = "A"
	if f == "de" and not sq in ["A", "B", "C"]:
		sq = ""
	return "st_mina_%s_%s%s" % [f, sq, "x" if q[2] == "c" else ""]

## Stalingrad: segnalini sulla tessera (gallerie, fumo, sorveglianza, missione, fuga, punti missione)
func _segni_st(t: int) -> void:
	var a := angolo(t)
	var k := 0
	var posto := func() -> Vector2:
		var v := a + Vector2(0.86 * L, (0.36 + 0.2 * k) * L)
		k += 1
		return v
	if S["tun"][t] and not S["tun_via"].has(t):
		var tx := tex("segnalini/st_tunnel")
		if tx:
			var w := 0.24 * L
			draw_texture_rect(tx, Rect2(a + Vector2(0.03 * L, 0.72 * L), Vector2(w, w * tx.get_size().y / tx.get_size().x)), false)
	if S["mis"][t]:
		_cerchio_tex(tex("segnalini/st_mp0"), posto.call(), 0.2 * L)
	if S["fuga"][t]:
		_cerchio_tex(tex("segnalini/st_fuga"), posto.call(), 0.19 * L)
	if S["mpt"][t] > 0:
		var p: Vector2 = posto.call()
		_cerchio_tex(tex("segnalini/st_mp1"), p, 0.2 * L)
		if S["mpt"][t] > 1:
			draw_circle(p + Vector2(0.07, 0.07) * L, 0.055 * L, Color(0.1, 0.08, 0.05))
			_testo_c(str(S["mpt"][t]), p + Vector2(0.07, 0.07) * L, 24, Color.WHITE, font_t)
	if S["fumo"][t] != "":
		var e: String = S["fumo"][t]
		var sq: String = (Motore.D["pedine"][e]["sq"] as String).left(1) if Motore.D["pedine"].has(e) else "A"
		_cerchio_tex(tex("segnalini/st_%s_fumo%s" % [e.left(2), sq if sq in ["A", "B"] else "A"]), a + Vector2(0.5, 0.5) * L, 0.42 * L, Color(1, 1, 1, 0.8))
	for mg in S["vig"]:
		if S["vig"][mg] == t:
			var sq: String = (Motore.D["pedine"][mg]["sq"] as String).left(1)
			var tx := tex("segnalini/st_vig_%s%s" % [mg.left(2), sq if sq in ["A", "B"] else "A"])
			if tx:
				var w := 0.26 * L
				draw_texture_rect(tx, Rect2(a + Vector2(0.36 * L, 0.7 * L), Vector2(w, w)), false)

func _confine(a: int, b: int) -> Vector2:
	# punto medio del lato in comune fra due tessere
	var ra := Rect2(angolo(a), Vector2(L, L))
	var rb := Rect2(angolo(b), Vector2(L, L))
	var i := ra.grow(1.0).intersection(rb.grow(1.0))
	return i.get_center()

func _pedina(b: String, pulsa: float) -> void:
	var v: Dictionary = _vis[b]
	var p: Vector2 = v["p"]
	var d: float = v["d"]
	var vei := b.begins_with("v_")
	var giu: bool = S["v"][b]["d"] >= Motore.CRITICO if vei else S["u"][b]["s"] == 1
	draw_circle(p + Vector2(2.5, 4), d * 0.5, Color(0, 0, 0, 0.45))
	if scelta == b:
		draw_circle(p, d * 0.5 + 6 + 3 * pulsa, Color(1, 0.9, 0.35, 0.95))
	if ev_pedine.has(b):
		draw_circle(p, d * 0.5 + 6 + 3 * pulsa, ev_pedine[b]["c"])
	var nascosta: bool = S["nasc"] == b
	if tavola() and Motore.corazzata(b):
		# figurina (mech o mezzo): base rossa se soppressa
		var tx := tex("pedine/" + b)
		if tx:
			var sz := tx.get_size()
			var h := d * 1.25
			var w := h * sz.x / sz.y
			if giu:
				draw_circle(p + Vector2(0, h * 0.38), d * 0.46, Color(0.85, 0.12, 0.1, 0.85))
			draw_texture_rect(tx, Rect2(p - Vector2(w / 2, h * 0.55), Vector2(w, h)), false, Color(0.75, 0.75, 0.75) if giu else Color.WHITE)
	else:
		var tp := tex("pedine/" + img_ped(b) + ("_s" if giu else ""))
		if tp == null:
			tp = tex("pedine/" + img_ped(b))
		_cerchio_tex(tp, p, d, Color(1, 1, 1, 0.55) if nascosta else Color.WHITE)
		if st() and S["u"][b].get("r", 0) == 1:
			var tr := tex("segnalini/st_rotta")
			if tr:
				var w := d * 0.62
				draw_texture_rect(tr, Rect2(p + Vector2(d * 0.12, -d * 0.58), Vector2(w, w * tr.get_size().y / tr.get_size().x)), false)
	if vei:
		# chi è a bordo, nei tre posti
		var e := m.equipaggio(b) if m.S == S else _equip(b)
		for i in 3:
			var q := p + Vector2((i - 1) * d * 0.36, d * 0.52)
			var r := d * 0.36
			if e[i] != "":
				draw_circle(q, r * 0.5 + 2, Color(0.12, 0.08, 0.04))
				_cerchio_tex(tex("pedine/" + e[i] + ("_s" if S["u"][e[i]]["s"] == 1 else "")), q, r)
				if ev_pedine.has(e[i]) or scelta == e[i]:
					draw_circle(q, r * 0.5 + 3, Color(1, 0.9, 0.35), false, 3.0)
			else:
				draw_circle(q, r * 0.3, Color(0.12, 0.08, 0.04, 0.55))
				draw_circle(q, r * 0.3, Color(0.95, 0.9, 0.8, 0.7), false, 1.5)
		for i in S["v"][b]["d"]:
			_cerchio_tex(tex("segnalini/danno"), p + Vector2(-d * 0.42 + i * d * 0.2, -d * 0.42), d * 0.25)
	if ev_pedine.has(b) and ev_pedine[b]["s"] != "":
		var s: String = ev_pedine[b]["s"]
		var w := font_t.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 14
		var q := p + Vector2(0, -d * 0.5 - 4)
		draw_rect(Rect2(q - Vector2(w / 2, 16), Vector2(w, 30)), Color(0.12, 0.08, 0.05, 0.94))
		draw_rect(Rect2(q - Vector2(w / 2, 16), Vector2(w, 30)), ev_pedine[b]["c"], false, 2.0)
		_testo_c(s, q, 24, Color(1, 0.96, 0.86), font_t)

func _equip(v: String) -> Array:
	var r := ["", "", ""]
	for b in S["u"]:
		if S["u"][b]["st"] == 1 and S["u"][b]["v"] == v:
			r[S["u"][b]["p"]] = b
	return r

func _testo_c(s: String, p: Vector2, corpo: int, c: Color, f: Font) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
	draw_string(f, p + Vector2(-w / 2, corpo * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, c)

func _effetto(e: Dictionary) -> void:
	var k: float = e["n"] / e["d"]
	var p: Vector2 = e["p"]
	match e["t"]:
		"sparo":
			var da: Vector2 = e["da"]
			if da.distance_to(p) > 5:
				var a := clampf(k * 2.2, 0, 1)
				var b := clampf(k * 2.2 - 0.25, 0, 1)
				for i in 3:
					var off := Vector2(sin(i * 7.1), cos(i * 4.3)) * 9.0
					draw_line(da.lerp(p + off, b), da.lerp(p + off, a), Color(1, 0.85, 0.4, 1.0 - k), 3.0)
			draw_circle(da, 14 * (1.0 - k), Color(1, 0.8, 0.3, 0.8 * (1.0 - k)))
		"colpo":
			for i in 9:
				var an := i * TAU / 9 + 0.4
				var r1 := 14 + 50 * k
				draw_line(p + Vector2.from_angle(an) * r1 * 0.5, p + Vector2.from_angle(an) * r1, Color(0.95, 0.3, 0.12, 1.0 - k), 5.0)
			draw_circle(p, 26 * (1.0 - k), Color(1, 0.55, 0.15, 0.7 * (1.0 - k)))
		"boom":
			draw_circle(p, 20 + 75 * k, Color(0.25, 0.2, 0.16, 0.5 * (1.0 - k)))
			draw_circle(p, 14 + 50 * k, Color(1, 0.5, 0.12, 0.75 * (1.0 - k)))
			draw_circle(p, 8 + 26 * k, Color(1, 0.9, 0.5, 0.85 * (1.0 - k)))
			for i in 12:
				var an := i * TAU / 12
				draw_circle(p + Vector2.from_angle(an) * (20 + 95 * k * (0.7 + 0.3 * sin(i * 3.0))), 5 * (1.0 - k), Color(0.3, 0.22, 0.15, 1.0 - k))
		"onda":
			draw_circle(p, 20 + 70 * k, Color(e["c"], 1.0 - k), false, 7.0)
	if e["s"] != "":
		var y := -46.0 - 40.0 * k
		var a := 1.0 if k < 0.7 else (1.0 - k) / 0.3
		var w := font_t.get_string_size(e["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_rect(Rect2(p + Vector2(-w / 2 - 8, y - 18), Vector2(w + 16, 34)), Color(0.1, 0.07, 0.05, 0.85 * a))
		_testo_c(e["s"], p + Vector2(0, y), 26, Color(1, 0.95, 0.85, a), font_t)

# ============================================================================ comandi
func _clic(p: Vector2) -> void:
	if m == null:
		return
	var q := a_mappa(p)
	# prima le pedine (anche chi è a bordo), poi la tessera
	var meglio := ""
	var dm := 1e9
	for b in _vis:
		var v: Dictionary = _vis[b]
		var d := (v["p"] as Vector2).distance_to(q)
		if d < v["d"] * 0.55 and d < dm:
			dm = d
			meglio = b
	if meglio != "":
		pedina_cliccata.emit(meglio)
		return
	tessera_cliccata.emit(_tessera_a(q))

func _tessera_a(q: Vector2) -> int:
	if tavola():
		_prepara_poli()
		for t in _poli.size():
			if Geometry2D.is_point_in_polygon(q, _poli[t]):
				return t
		return -1
	for t in m.sc["tessere"].size():
		if Rect2(angolo(t), Vector2(L, L)).has_point(q):
			return t
	return -1

func bordo_vicino(p: Vector2) -> int:
	var q := a_mappa(p)
	for i in ev_bordi.size():
		if _confine(ev_bordi[i][0], ev_bordi[i][1]).distance_to(q) < 40:
			return i
	return -1

func tessera_in(p: Vector2) -> int:
	return _tessera_a(a_mappa(p))

var ultimo_clic := Vector2.ZERO

func _zooma(f: float, attorno: Vector2) -> void:
	var prima := a_mappa(attorno)
	zoom = clampf(zoom * f, 0.25, 3.0)
	centro += prima - a_mappa(attorno)
	queue_redraw()

func _limita() -> void:
	var r := _riquadro()
	centro = centro.clamp(r.position, r.end)

func _gui_input(e: InputEvent) -> void:
	if m == null:
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		var g := _tocco.evento(e)
		if g["zoom"] != 1.0 or g["ruota"] != 0.0:
			var prima := a_mappa(g["centro"])
			zoom = clampf(zoom * g["zoom"], 0.25, 3.0)
			rot += g["ruota"]
			centro += prima - a_mappa(g["centro"])
		if g["sposta"] != Vector2.ZERO and (g["dita"] >= 2 or _tocco._mosso):
			centro -= (g["sposta"] as Vector2).rotated(-rot) / zoom
			_limita()
		if g["clic"]:
			ultimo_clic = g["centro"]
			_clic(g["centro"])
		queue_redraw()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e):
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zooma(1.12, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zooma(1.0 / 1.12, e.position)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_gira = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_giu = true
				_mosso = false
				_da = e.position
			else:
				if _giu and not _mosso:
					ultimo_clic = e.position
					_clic(e.position)
				_giu = false
		accept_event()
	elif e is InputEventMouseMotion:
		if _giu:
			if e.position.distance_to(_da) > 7:
				_mosso = true
			if _mosso:
				centro -= e.relative.rotated(-rot) / zoom
				_limita()
				queue_redraw()
		elif _gira:
			rot += e.relative.x * 0.006
			queue_redraw()
	elif e is InputEventMagnifyGesture:
		_zooma(e.factor, e.position)
