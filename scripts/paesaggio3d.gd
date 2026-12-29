class_name Paesaggio3D
extends Node3D
## Il terreno della vista 3D: le tessere disegnate fanno da suolo e sopra, ricalcando il disegno (dati/terreno3d.json),
## si alzano case, chiese, tende, forti, ponti, siepi, alberi, palme, massi e campi. Tutto è generato qui; le chiome,
## i cespugli e i massi sono quelli di Ambush.

const U := 0.005          # una tessera del disegno è 400 unità = 2 metri di mondo
const TRAME := "res://assets/tre_d/trame/"
static var DATI := {}

var _st := {}             # materiale -> SurfaceTool
var _mat := {}
var ingombri := {}        # tessera -> [[centro (px mappa), mezza larghezza, mezza altezza, angolo], ...]
var alberi: Array = []    # [multimesh, indice, trasformazione, centro in px, raggio in px, nascosto 0-1]
var _rng := RandomNumberGenerator.new()

static func dati() -> Dictionary:
	if DATI.is_empty():
		DATI = JSON.parse_string(FileAccess.get_file_as_string("res://dati/terreno3d.json"))
	return DATI

## posizione nel mondo di un punto (px della mappa 2D)
static func mondo(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x * 0.01, y, p.y * 0.01)

func costruisci(mp) -> void:
	for c in get_children():
		c.queue_free()
	_st = {}
	ingombri = {}
	alberi = []
	var liste := {"alberi": [], "massi": [], "cespugli": [], "palme": [], "spighe": [], "girasoli": []}
	var m: Motore = mp.m
	var suolo := PlaneMesh.new()
	suolo.size = Vector2(2, 2)
	for t in m.sc["tessere"].size():
		var q: Dictionary = m.sc["tessere"][t]
		var giro: float = -(q["rot"] - (1 if mp.girata else 0)) * PI * 0.5
		var X := Transform3D(Basis(Vector3.UP, giro), mondo(mp.mezzo(t)))
		var mi := MeshInstance3D.new()
		mi.mesh = suolo
		var ms := StandardMaterial3D.new()
		ms.albedo_texture = mp.tex("tessere/" + q["id"])
		ms.albedo_color = Color(0.94, 0.94, 0.94)
		ms.roughness = 1.0
		ms.metallic_specular = 0.05
		ms.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mi.material_override = ms
		mi.transform = X
		add_child(mi)
		var b := BoxMesh.new()
		b.size = Vector3(1.995, 0.08, 1.995)
		var bi := MeshInstance3D.new()
		bi.mesh = b
		bi.material_override = _tinta("cartone", Color(0.24, 0.2, 0.15))
		bi.position = X.origin - Vector3(0, 0.0415, 0)
		add_child(bi)
		_rng.seed = hash(q["id"]) + t
		ingombri[t] = []
		if (q["id"] as String).begins_with("st"):
			_rovine(X, q["id"], t)
			continue
		var d: Dictionary = dati().get(q["id"], {})
		if q.get("str", "") != "":
			# al centro c'è una struttura: gli edifici e le piante lì sotto lasciano il posto
			d = d.duplicate()
			for k in ["case", "alberi", "massi", "cespugli", "palme"]:
				d[k] = d.get(k, []).filter(func(c):
					var i := 1 if k == "case" else 0
					return absf(c[i] - 200.0) > 125.0 or absf(c[i + 1] - 175.0) > 105.0)
		_tessera(X, d, t, liste)
	for k in _st:
		var st: SurfaceTool = _st[k]
		if (_mat[k] as StandardMaterial3D).normal_enabled:
			st.generate_tangents()
		var mesh := st.commit()
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _mat[k]
		add_child(mi)
	_piante(liste)

func _tessera(X: Transform3D, d: Dictionary, t: int, liste: Dictionary) -> void:
	for c in d.get("case", []):
		var Y := X * _dove(c[1], c[2], c[5])
		var w: float = c[3] * U
		var h: float = c[4] * U
		var ce := Y.origin
		ingombri[t].append([Vector2(ce.x, ce.z) * 100.0, w * 50.0, h * 50.0, -Y.basis.get_euler().y])
		match c[0]:
			"b": _casa(Y, w, h, 0.2, "legno", "scandole", 0.55)
			"g": _casa(Y, w, h, 0.24, "granaio", "scandole_b", 0.6)
			"c": _casa(Y, w, h, 0.3, "intonaco", "ardesia", 0.7)
			"k": _casa(Y, w, h, 0.5, "pietra", "ardesia", 0.95, true)
			"r": _torre(Y, w)
			"t": _tenda(Y, w, h)
			"p": _padiglione(Y, w, h)
			"a": _bianca(Y, w, h, 0.27)
			"d": _bianca(Y, w, h, 0.27, true)
	for l in d.get("siepi", []):
		for p in _lungo(l, 13.0):
			liste["cespugli"].append([X * _p(p + Vector2(_rng.randf_range(-2, 2), _rng.randf_range(-2, 2))), _rng.randf_range(10, 13) * U, 1.25])
	for l in d.get("recinti", []):
		_recinto(X, l)
	for l in d.get("muri", []):
		_muro(X, l, 0.17, 0.05, "sabbia")
	for l in d.get("sacchi", []):
		_muro(X, l, 0.09, 0.07, "sacchi")
	for q in d.get("ponti", []):
		_ponte(X * _dove(q[1], q[2], q[5]), q[3] * U, q[4] * U, q[0] == "l")
	if d.has("forte"):
		_forte(X, d["forte"], t)
	for q in d.get("campi", []):
		var passo := 13.0
		var y: float = q[2] + 8
		while y < q[2] + q[4]:
			var x: float = q[1] + 8
			while x < q[1] + q[3]:
				# in basso ci sono lo scudo e il nome della tessera
				if y < 325:
					var pt: Vector3 = X * _p(Vector2(x + _rng.randf_range(-3, 3), y + _rng.randf_range(-3, 3)))
					var rel := pt - X.origin
					# angoli liberi per i segnalini di controllo e per la bandiera
					if not (rel.x < -0.5 and rel.z < -0.32) and not (rel.x > 0.45 and rel.z < -0.6):
						liste["girasoli" if q[0] == "g" else "spighe"].append([pt, _rng.randf_range(0.8, 1.15), 1.0])
				x += passo
			y += passo
	for k in ["alberi", "massi", "cespugli", "palme"]:
		for q in d.get(k, []):
			var pt: Vector3 = X * _p(Vector2(q[0], q[1]))
			var rel := pt - X.origin
			var sg: float = q[2] * U
			# le chiome non coprono il segnalino di controllo
			if rel.x < -0.45 and rel.z < -0.42 and k != "massi":
				sg *= 0.62
			liste[k].append([pt, sg, 1.0])

## Stalingrad: edifici sventrati (più bassi quando sono danneggiati), macerie degli edifici crollati,
## sacchi a terra delle fortificazioni. d = [copertura, impervia, copertura edificio, difesa strutturale, fortificazione]
func _rovine(X: Transform3D, id: String, t: int) -> void:
	var d: Array = Motore.D["tessere"].get(id, [0, 0, 0, 0, 0])
	var lettera := id.right(1)
	var c := Vector3(0.05, 0, -0.12)
	if d[3] > 0:
		var alto: float = 0.62 if lettera == "A" else 0.36
		var w := 0.92
		var h := 0.66
		var ce := X * c
		ingombri[t].append([Vector2(ce.x, ce.z) * 100.0, w * 50.0, h * 50.0, -X.basis.get_euler().y])
		# quattro muri spezzati, con brecce e altezze diverse
		var muri := [[Vector3(0, 0, -h / 2), Vector3(w, 0, 0.06)], [Vector3(0, 0, h / 2), Vector3(w, 0, 0.06)], [Vector3(-w / 2, 0, 0), Vector3(0.06, 0, h)], [Vector3(w / 2, 0, 0), Vector3(0.06, 0, h)]]
		for i in muri.size():
			var q: Array = muri[i]
			var lungo: float = maxf(q[1].x, q[1].z)
			var pezzi := 4
			for j in pezzi:
				if _rng.randf() < 0.22:
					continue      # breccia
				var a := alto * _rng.randf_range(0.45, 1.0)
				var off := (j - (pezzi - 1) * 0.5) * lungo / pezzi
				var cc: Vector3 = c + q[0] + (Vector3(off, 0, 0) if q[1].x > q[1].z else Vector3(0, 0, off))
				var dd: Vector3 = (Vector3(lungo / pezzi, a, 0.06) if q[1].x > q[1].z else Vector3(0.06, a, lungo / pezzi))
				_box("intonaco" if i % 2 == 0 else "pietra", X, cc + Vector3(0, a / 2, 0), dd, 0.3)
		# pavimento interno e macerie
		_box("pietra", X, c + Vector3(0, 0.01, 0), Vector3(w - 0.08, 0.02, h - 0.08), 0.4)
		for k in 6:
			var r := _rng.randf_range(0.05, 0.1)
			_box("pietra", X, c + Vector3(_rng.randf_range(-w * 0.35, w * 0.35), r / 2, _rng.randf_range(-h * 0.35, h * 0.35)), Vector3(r * 1.6, r, r * 1.2), 0.2)
	elif d[2] == 0 and lettera != "A" and d[4] == 0:
		# edificio crollato: cumuli di macerie
		for k in 14:
			var r := _rng.randf_range(0.04, 0.11)
			_box("pietra", X, c + Vector3(_rng.randf_range(-0.45, 0.45), r / 2, _rng.randf_range(-0.35, 0.35)), Vector3(r * 1.7, r, r * 1.3), 0.2)
	if d[4] > 0:
		# fortificazione: un anello di sacchi a terra
		var l: Array = []
		for k in 13:
			var a := TAU * k / 12.0
			l.append(Vector2(200 + cos(a) * 92, 210 + sin(a) * 72))
		_muro(X, l, 0.09, 0.07, "sacchi")

static func _p(v: Vector2) -> Vector3:
	return Vector3((v.x - 200.0) * U, 0, (v.y - 200.0) * U)

static func _dove(x: float, y: float, gradi: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(gradi)), _p(Vector2(x, y)))

static func _lungo(l: Array, passo: float) -> Array:
	var r: Array = []
	for i in l.size() - 1:
		var a := Vector2(l[i][0], l[i][1])
		var b := Vector2(l[i + 1][0], l[i + 1][1])
		var n := maxi(1, roundi(a.distance_to(b) / passo))
		for k in n:
			r.append(a.lerp(b, float(k) / n))
	r.append(Vector2(l[-1][0], l[-1][1]))
	return r

# ============================================================================ materiali
static var _tr := {}
static func trama(n: String) -> Texture2D:
	if not _tr.has(n):
		_tr[n] = load(TRAME + n + ".png") if ResourceLoader.exists(TRAME + n + ".png") else null
	return _tr[n]

func _tinta(k: String, c: Color, ruvido := 0.9) -> StandardMaterial3D:
	if not _mat.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = ruvido
		m.metallic_specular = 0.2
		_mat[k] = m
	return _mat[k]

const VESTI := {"legno": ["legno", Color(0.72, 0.68, 0.62)], "granaio": ["legno", Color(0.62, 0.42, 0.28)], "intonaco": ["intonaco", Color(0.86, 0.82, 0.74)], "pietra": ["pietra", Color(0.78, 0.77, 0.75)],
	"scandole": ["scandole", Color(0.62, 0.72, 0.78)], "scandole_b": ["scandole", Color(0.6, 0.44, 0.32)], "ardesia": ["ardesia", Color(0.62, 0.64, 0.68)], "sabbia": ["pietra", Color(0.93, 0.83, 0.65)],
	"calce": ["intonaco", Color(0.93, 0.86, 0.73)], "assi": ["legno", Color(0.7, 0.56, 0.4)]}
func _sup(k: String) -> SurfaceTool:
	if not _st.has(k):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[k] = s
		if VESTI.has(k):
			if not _mat.has(k):
				var m := StandardMaterial3D.new()
				m.albedo_texture = trama(VESTI[k][0] + "_c")
				m.albedo_color = VESTI[k][1]
				m.normal_enabled = true
				m.normal_texture = trama(VESTI[k][0] + "_n")
				m.normal_scale = 0.6
				m.roughness = 0.95
				m.metallic_specular = 0.15
				_mat[k] = m
		else:
			_tinta(k, {"vetro": Color(0.12, 0.15, 0.18), "telaio": Color(0.88, 0.84, 0.74), "porta": Color(0.32, 0.22, 0.14), "tela": Color(0.52, 0.47, 0.27), "tela_v": Color(0.47, 0.48, 0.33),
				"sacchi": Color(0.68, 0.58, 0.42), "buio": Color(0.1, 0.09, 0.07), "palo": Color(0.36, 0.27, 0.18), "pavimento": Color(0.75, 0.66, 0.5)}.get(k, Color.GRAY), 0.3 if k == "vetro" else 0.95)
	return _st[k]

# ============================================================================ mattoni
## quadrilatero: v in ordine attorno al bordo, n verso fuori, uv in metri / passo della trama
func _quad(k: String, X: Transform3D, v: Array, n: Vector3, passo := 0.35) -> void:
	var st := _sup(k)
	var u := ((v[1] - v[0]) as Vector3).normalized()
	var w := n.cross(u).normalized()
	var ordine := [0, 1, 2, 0, 2, 3] if v.size() == 4 else [0, 1, 2]
	if ((v[1] - v[0]) as Vector3).cross(v[2] - v[0]).dot(n) > 0:
		ordine = [0, 2, 1, 0, 3, 2] if v.size() == 4 else [0, 2, 1]
	var nm := (X.basis * n).normalized()
	for i in ordine:
		var p: Vector3 = v[i]
		st.set_normal(nm)
		st.set_uv(Vector2((p - v[0]).dot(u), -(p - v[0]).dot(w)) / passo)
		st.add_vertex(X * p)

func _box(k: String, X: Transform3D, c: Vector3, d: Vector3, passo := 0.35, sotto := false) -> void:
	var h := d * 0.5
	for a in 3:
		for s in [-1.0, 1.0]:
			if a == 1 and s < 0 and not sotto:
				continue
			var n := Vector3.ZERO
			n[a] = s
			var u := Vector3.ZERO
			u[(a + 1) % 3 if a != 1 else 0] = 1.0
			if a == 0:
				u = Vector3(0, 0, 1)
			elif a == 2:
				u = Vector3(1, 0, 0)
			var w := n.cross(u)
			var o := c + n * h[a]
			var hu := u * absf(u.dot(h))
			var hw := w * absf(w.dot(h))
			_quad(k, X, [o - hu - hw, o + hu - hw, o + hu + hw, o - hu + hw], n, passo)

## finestre lungo un lato (z = ±h/2 oppure x = ±w/2)
func _finestre(X: Transform3D, lungo: float, fuori: Vector3, y: float, alta: float, passo: float, porta := false) -> void:
	var n := maxi(1, int(lungo / passo))
	var u := Vector3.UP.cross(fuori.normalized())
	for i in n:
		var p := fuori + u * ((i + 0.5) / n - 0.5) * lungo
		var f := fuori.normalized()
		var B := Transform3D(X.basis * Basis(u, Vector3.UP, f), X * p)
		if porta and i == n / 2:
			_box("porta", B, Vector3(0, 0.075, 0.003), Vector3(0.08, 0.15, 0.012))
			_box("telaio", B, Vector3(0, 0.155, 0.004), Vector3(0.1, 0.012, 0.016))
			continue
		_box("telaio", B, Vector3(0, y, 0.002), Vector3(0.07, alta + 0.02, 0.012))
		_box("vetro", B, Vector3(-0.0145, y, 0.004), Vector3(0.022, alta, 0.014))
		_box("vetro", B, Vector3(0.0145, y, 0.004), Vector3(0.022, alta, 0.014))

# ============================================================================ edifici
func _casa(X: Transform3D, w: float, h: float, alto: float, muri: String, tetto: String, pend: float, chiesa := false) -> void:
	# il colmo corre lungo il lato maggiore
	if h > w:
		X = X * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		var z := w
		w = h
		h = z
	_box(muri, X, Vector3(0, alto * 0.5, 0), Vector3(w, alto, h))
	var g := 0.022
	var cy := alto + h * 0.5 * pend
	for s in [-1.0, 1.0]:
		var n := Vector3(0, h * 0.5, s * h * 0.5 * pend).normalized()
		var gz: float = s * (h * 0.5 + g)
		var gy := alto - g * pend
		_quad(tetto, X, [Vector3(-w * 0.5 - g, gy, gz), Vector3(w * 0.5 + g, gy, gz), Vector3(w * 0.5 + g, cy, 0), Vector3(-w * 0.5 - g, cy, 0)], n, 0.3)
		# frontoni
		_quad(muri, X, [Vector3(s * w * 0.5, alto, -h * 0.5), Vector3(s * w * 0.5, alto, h * 0.5), Vector3(s * w * 0.5, cy, 0)], Vector3(s, 0, 0))
		_box("palo", X, Vector3(0, gy - 0.004, gz), Vector3(w + 2 * g, 0.012, 0.01))
	_box(tetto, X, Vector3(0, cy, 0), Vector3(w + 2 * g, 0.014, 0.022))
	if chiesa:
		for s in [-1.0, 1.0]:
			_finestre(X, w * 0.8, Vector3(0, 0, s * h * 0.5), alto * 0.55, 0.2, 0.2)
		_finestre(X, 0.1, Vector3(w * 0.5, 0, 0), 0.2, 0.1, 0.2, true)
		return
	for s in [-1.0, 1.0]:
		_finestre(X, w * 0.86, Vector3(0, 0, s * h * 0.5), alto * 0.55, 0.07, 0.13, s > 0)
	_finestre(X, h * 0.6, Vector3(w * 0.5, 0, 0), alto * 0.55, 0.07, 0.16)
	_finestre(X, h * 0.6, Vector3(-w * 0.5, 0, 0), alto * 0.55, 0.07, 0.16)
	# comignolo
	if muri != "granaio":
		_box("pietra", X, Vector3(w * 0.28, cy + 0.0, -h * 0.16), Vector3(0.045, 0.13, 0.045), 0.2)

func _torre(X: Transform3D, w: float) -> void:
	_box("pietra", X, Vector3(0, 0.45, 0), Vector3(w, 0.9, w))
	_box("pietra", X, Vector3(0, 0.62, 0), Vector3(w + 0.03, 0.025, w + 0.03), 0.2)
	_box("pietra", X, Vector3(0, 0.9, 0), Vector3(w + 0.04, 0.03, w + 0.04), 0.2)
	for s in [-1.0, 1.0]:
		for f in [Vector3(0, 0, s * w * 0.5), Vector3(s * w * 0.5, 0, 0)]:
			var u: Vector3 = Vector3.UP.cross(f.normalized())
			var B := Transform3D(X.basis * Basis(u, Vector3.UP, f.normalized()), X * f)
			_box("buio", B, Vector3(0, 0.76, 0.002), Vector3(0.09, 0.16, 0.012))
	var c := Vector3(0, 1.35, 0)
	var q := w * 0.5 + 0.03
	var v := [Vector3(-q, 0.91, -q), Vector3(q, 0.91, -q), Vector3(q, 0.91, q), Vector3(-q, 0.91, q)]
	for i in 4:
		var a: Vector3 = v[i]
		var b: Vector3 = v[(i + 1) % 4]
		var n := ((a + b) * 0.5 - Vector3(0, 0.91, 0)).normalized() + Vector3(0, 0.4, 0)
		_quad("ardesia", X, [a, b, c], n.normalized(), 0.3)

## tenda canadese
func _tenda(X: Transform3D, w: float, h: float) -> void:
	var y := h * 0.62
	for s in [-1.0, 1.0]:
		_quad("tela", X, [Vector3(-w * 0.5, 0.0, s * h * 0.5), Vector3(w * 0.5, 0.0, s * h * 0.5), Vector3(w * 0.5, y, 0), Vector3(-w * 0.5, y, 0)], Vector3(0, h * 0.5, s * y).normalized())
		_quad("tela", X, [Vector3(s * w * 0.5, 0, -h * 0.5), Vector3(s * w * 0.5, 0, h * 0.5), Vector3(s * w * 0.5, y, 0)], Vector3(s, 0, 0))
	_quad("buio", X, [Vector3(w * 0.5 + 0.003, 0, -h * 0.17), Vector3(w * 0.5 + 0.003, 0, h * 0.17), Vector3(w * 0.5 + 0.003, y * 0.8, 0)], Vector3(1, 0, 0))
	_box("palo", X, Vector3(0, y + 0.002, 0), Vector3(w * 1.08, 0.008, 0.008))

## tendone del deserto a quattro falde, con i pali
func _padiglione(X: Transform3D, w: float, h: float) -> void:
	var b := 0.16
	var c := Vector3(0, 0.33, 0)
	var v := [Vector3(-w * 0.5, b, -h * 0.5), Vector3(w * 0.5, b, -h * 0.5), Vector3(w * 0.5, b, h * 0.5), Vector3(-w * 0.5, b, h * 0.5)]
	for i in 4:
		var p: Vector3 = v[i]
		var q: Vector3 = v[(i + 1) % 4]
		var fuori := ((p + q) * 0.5 - Vector3(0, b, 0)).normalized()
		_quad("tela_v", X, [p, q, c], (fuori + Vector3(0, 1.2, 0)).normalized())
		_quad("tela_v", X, [p, q, q + Vector3(0, -b * (0.55 if i == 2 else 1.0), 0), p + Vector3(0, -b * (0.55 if i == 2 else 1.0), 0)], fuori)
		_box("palo", X, p * Vector3(1.03, 0.5, 1.03), Vector3(0.014, b, 0.014))
	_quad("buio", X, [Vector3(-w * 0.45, 0.002, h * 0.49), Vector3(w * 0.45, 0.002, h * 0.49), Vector3(w * 0.45, b * 0.45, h * 0.49), Vector3(-w * 0.45, b * 0.45, h * 0.49)], Vector3(0, 0, 1))
	_box("palo", X, Vector3(0, 0.34, 0), Vector3(0.012, 0.05, 0.012))

## casa bianca del deserto: tetto piano col parapetto, oppure cupola
func _bianca(X: Transform3D, w: float, h: float, alto: float, cupola := false) -> void:
	_box("calce", X, Vector3(0, alto * 0.5, 0), Vector3(w, alto, h), 0.5)
	var s := 0.028
	for k in [-1.0, 1.0]:
		_box("calce", X, Vector3(0, alto + 0.03, k * (h - s) * 0.5), Vector3(w, 0.06, s), 0.5)
		_box("calce", X, Vector3(k * (w - s) * 0.5, alto + 0.03, 0), Vector3(s, 0.06, h - 2 * s), 0.5)
		_finestre(X, w * 0.7, Vector3(0, 0, k * h * 0.5), alto * 0.58, 0.05, 0.17, k > 0)
	for i in 4:
		_box("palo", X, Vector3((i / 3.0 - 0.5) * w * 0.7, alto - 0.045, h * 0.5 + 0.012), Vector3(0.012, 0.012, 0.03))
	if cupola:
		_calotta("calce", X, Vector3(0, alto, 0), minf(w, h) * 0.4)
	else:
		# scala esterna
		for i in 5:
			_box("calce", X, Vector3(-w * 0.5 - 0.03, alto * (i + 1) / 10.0, h * (0.35 - 0.14 * i)), Vector3(0.06, alto * (i + 1) / 5.0, h * 0.14), 0.5)

func _calotta(k: String, X: Transform3D, c: Vector3, r: float) -> void:
	var lati := 14
	for j in 5:
		var a0 := PI * 0.5 * j / 5.0
		var a1 := PI * 0.5 * (j + 1) / 5.0
		for i in lati:
			var b0 := TAU * i / lati
			var b1 := TAU * (i + 1) / lati
			var f := func(a: float, b: float): return Vector3(cos(a) * cos(b), sin(a), cos(a) * sin(b))
			var n: Vector3 = f.call((a0 + a1) * 0.5, (b0 + b1) * 0.5)
			var v := [c + f.call(a0, b0) * r, c + f.call(a0, b1) * r, c + f.call(a1, b1) * r, c + f.call(a1, b0) * r]
			_quad(k, X, v if j < 4 else v.slice(0, 3), n, 0.5)

func _cilindro(k: String, X: Transform3D, c: Vector3, r: float, h: float, lati := 14) -> void:
	for i in lati:
		var a := Vector3(cos(TAU * i / lati), 0, sin(TAU * i / lati))
		var b := Vector3(cos(TAU * (i + 1) / lati), 0, sin(TAU * (i + 1) / lati))
		_quad(k, X, [c + a * r, c + b * r, c + b * r + Vector3(0, h, 0), c + a * r + Vector3(0, h, 0)], (a + b).normalized())
		_quad(k, X, [c + a * r + Vector3(0, h, 0), c + b * r + Vector3(0, h, 0), c + Vector3(0, h, 0)], Vector3.UP)

func _muro(X: Transform3D, l: Array, alto: float, spesso: float, k: String) -> void:
	for i in l.size() - 1:
		var a := _p(Vector2(l[i][0], l[i][1]))
		var b := _p(Vector2(l[i + 1][0], l[i + 1][1]))
		var d := b - a
		var n := maxi(1, int(d.length() / 0.12))
		var B := Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (a + b) * 0.5)
		for j in n:
			var hh := alto * _rng.randf_range(0.8, 1.08)
			_box(k, X * B, Vector3((float(j) + 0.5 - n * 0.5) * d.length() / n, hh * 0.5, 0), Vector3(d.length() / n + 0.004, hh, spesso * _rng.randf_range(0.9, 1.1)), 0.3)

func _recinto(X: Transform3D, l: Array) -> void:
	for i in l.size() - 1:
		var a := _p(Vector2(l[i][0], l[i][1]))
		var b := _p(Vector2(l[i + 1][0], l[i + 1][1]))
		var d := b - a
		var B := X * Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (a + b) * 0.5)
		var n := maxi(1, int(d.length() / 0.13))
		for j in n + 1:
			_box("palo", B, Vector3((float(j) / n - 0.5) * d.length(), 0.055, 0), Vector3(0.014, 0.11, 0.014))
		for y in [0.045, 0.085]:
			_box("palo", B, Vector3(0, y, 0), Vector3(d.length(), 0.01, 0.008))

func _ponte(X: Transform3D, w: float, h: float, legno: bool) -> void:
	var k := "assi" if legno else "pietra"
	if legno:
		var n := int(w / 0.055)
		for i in n:
			_box(k, X, Vector3((i + 0.5 - n * 0.5) * w / n, 0.05 + 0.004 * (i % 2), _rng.randf_range(-0.006, 0.006)), Vector3(w / n * 0.86, 0.02, h))
		for s in [-1.0, 1.0]:
			_box("palo", X, Vector3(0, 0.13, s * h * 0.5), Vector3(w, 0.012, 0.012))
			for i in 6:
				_box("palo", X, Vector3((i / 5.0 - 0.5) * w, 0.07, s * h * 0.5), Vector3(0.018, 0.14, 0.018))
	else:
		_box(k, X, Vector3(0, 0.03, 0), Vector3(w, 0.06, h))
		for s in [-1.0, 1.0]:
			_box(k, X, Vector3(0, 0.09, s * h * 0.47), Vector3(w, 0.09, 0.03))

func _forte(X: Transform3D, f: Array, t: int) -> void:
	var a := Vector2(f[0], f[1])
	var d := Vector2(f[2], f[3])
	var c := a + d * 0.5
	var alto := 0.36
	var sp := 26.0
	for i in 4:
		var oriz := i % 2 == 0
		var s := -1.0 if i < 2 else 1.0
		var m := c + (Vector2(0, s * (d.y - sp) * 0.5) if oriz else Vector2(s * (d.x - sp) * 0.5, 0))
		var lung := d.x if oriz else d.y
		var Y := X * Transform3D(Basis(Vector3.UP, 0.0 if oriz else PI * 0.5), _p(m))
		var L := lung * U
		if i == 2:
			# ingresso
			for k in [-1.0, 1.0]:
				_box("sabbia", Y, Vector3(k * (L * 0.25 + 0.07), alto * 0.5, 0), Vector3(L * 0.5 - 0.14, alto, sp * U), 0.4)
			_box("sabbia", Y, Vector3(0, alto - 0.03, 0), Vector3(0.3, 0.09, sp * U), 0.4)
		else:
			_box("sabbia", Y, Vector3(0, alto * 0.5, 0), Vector3(L, alto, sp * U), 0.4)
		var n := int(L / 0.11)
		var est := s * (1.0 if oriz else -1.0) * (1.0 if oriz else -1.0)
		for j in n:
			_box("sabbia", Y, Vector3((j + 0.5 - n * 0.5) * L / n, alto + 0.03, est * sp * U * 0.36), Vector3(L / n * 0.55, 0.06, 0.035), 0.4)
		ingombri[t].append([_mp(X * _p(m)), (lung if oriz else sp) * 0.25, (sp if oriz else lung) * 0.25, -X.basis.get_euler().y])
	for q in [a, a + Vector2(d.x, 0), a + d, a + Vector2(0, d.y)]:
		var v: Vector2 = q + (c - q).normalized() * 10.0
		if int(f[4]) == 1:
			_cilindro("sabbia", X, _p(v), 0.2, alto + 0.08)
			for i in 9:
				var g := TAU * i / 9.0
				_box("sabbia", X * Transform3D(Basis(Vector3.UP, -g), _p(v)), Vector3(0.18, alto + 0.11, 0), Vector3(0.035, 0.06, 0.07))
		else:
			_box("sabbia", X, _p(v) + Vector3(0, (alto + 0.07) * 0.5, 0), Vector3(0.24, alto + 0.07, 0.24), 0.4)

func _mp(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z) * 100.0

# ============================================================================ piante e massi
func _mm(mesh: Mesh, l: Array, tr: Callable, ombra := true, tinte := [Color(0.85, 0.88, 0.7), Color(1.05, 1.05, 0.92)], registra := 0.0) -> void:
	if l.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = l.size()
	for i in l.size():
		var x: Transform3D = tr.call(l[i])
		mm.set_instance_transform(i, x)
		var c: Color = tinte[0].lerp(tinte[1], _rng.randf())
		mm.set_instance_color(i, c)
		if registra > 0.0:
			alberi.append([mm, i, x, _mp(l[i][0]), l[i][1] * 100.0 * registra, 0.0])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _piante(l: Dictionary) -> void:
	_rng.seed = 44
	var gira := func(): return Basis(Vector3.UP, _rng.randf() * TAU)
	var foglie := mat_foglie("foglie")
	var corteccia := mat_trama("corteccia", Color(0.85, 0.8, 0.74))
	for v in 3:
		var q: Array = []
		for i in (l["alberi"] as Array).size():
			if i % 3 == v:
				q.append(l["alberi"][i])
		_mm(albero(v, corteccia, foglie), q, func(e):
			var s: float = e[1] / 0.4
			return Transform3D(gira.call().scaled(Vector3(s, s * _rng.randf_range(0.95, 1.2), s)), e[0]), true, [Color(0.72, 0.8, 0.5), Color(0.98, 1.0, 0.72)], 1.0)
	_mm(cespuglio(foglie), l["cespugli"], func(e):
		var s: float = e[1] * 1.1
		return Transform3D(gira.call().scaled(Vector3(s, s * _rng.randf_range(0.8, 1.05) * e[2], s)), e[0]), false, [Color(0.85, 0.88, 0.55), Color(1.05, 1.05, 0.75)], 0.8)
	_mm(masso(), l["massi"], func(e):
		var s: float = e[1]
		return Transform3D(gira.call().scaled(Vector3(s, s * _rng.randf_range(0.55, 0.85), s * _rng.randf_range(0.75, 1.0))), e[0] - Vector3(0, s * 0.05, 0)), true, [Color(0.93, 0.84, 0.68), Color(1.08, 1.0, 0.84)], 0.8)
	_mm(palma(corteccia), l["palme"], func(e):
		var s: float = e[1] / 0.42
		return Transform3D(gira.call().scaled(Vector3(s, s * _rng.randf_range(1.2, 1.7), s)), e[0]), true, [Color(0.75, 0.85, 0.5), Color(0.95, 1.0, 0.7)], 1.0)
	_mm(ciuffo(Color(1, 1, 1)), l["spighe"], func(e): return Transform3D(gira.call().scaled(Vector3(0.62, e[1] * 0.62, 0.62)), e[0]), false, [Color(1.15, 0.95, 0.5), Color(1.3, 1.1, 0.62)], 0.05)
	_mm(ciuffo(Color(1, 1, 1)), l["girasoli"], func(e): return Transform3D(gira.call().scaled(Vector3(0.6, e[1] * 0.85, 0.6)), e[0]), false, [Color(1.0, 1.0, 0.4), Color(1.3, 1.15, 0.35)], 0.05)

static func mat_foglie(nome: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = trama(nome)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.metallic_specular = 0.1
	m.backlight_enabled = true
	m.backlight = Color(0.2, 0.26, 0.1)
	return m

static func mat_trama(nome: String, c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = trama(nome + "_c")
	m.albedo_color = c
	m.roughness = 0.95
	return m


## albero alto 1, chioma larga circa 0,84 (tre forme)
static func albero(forma: int, mat_c: Material, mat_f: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + forma * 31
	var legno := SurfaceTool.new()
	legno.begin(Mesh.PRIMITIVE_TRIANGLES)
	var chioma_c := Vector3(rng.randf_range(-0.03, 0.03), [0.62, 0.66, 0.58][forma], rng.randf_range(-0.03, 0.03))
	var raggi: Vector3 = [Vector3(0.42, 0.34, 0.42), Vector3(0.36, 0.38, 0.36), Vector3(0.46, 0.3, 0.44)][forma]
	var cima_tronco := Vector3(chioma_c.x * 0.5, 0.5, chioma_c.z * 0.5)
	ramo(legno, Vector3.ZERO, cima_tronco, 0.05, 0.03, 7)
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf_range(-0.4, 0.4)
		var da := cima_tronco.lerp(Vector3.ZERO, rng.randf_range(0.05, 0.3))
		var verso := chioma_c + Vector3(cos(a) * raggi.x * 0.7, rng.randf_range(-0.05, 0.15), sin(a) * raggi.z * 0.7)
		ramo(legno, da, verso, 0.022, 0.008, 5)
	var foglie := SurfaceTool.new()
	foglie.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 46
	for k in n:
		# punti più fitti verso la superficie della chioma
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1)).normalized()
		var r := pow(rng.randf(), 0.35)
		var pos := chioma_c + Vector3(dir.x * raggi.x, dir.y * raggi.y, dir.z * raggi.z) * r
		var lato := rng.randf_range(0.24, 0.34)
		var quad := rng.randi() % 4
		var uv0 := Vector2((quad % 2) * 0.5, (quad / 2) * 0.5)
		for piano in 2:
			var asse_u := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)).normalized()
			var asse_v := asse_u.cross(Vector3(rng.randf_range(-0.6, 0.6), 1, rng.randf_range(-0.6, 0.6)).normalized()).normalized()
			if piano == 1:
				asse_v = Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3)) + asse_u.cross(Vector3.UP).normalized()
				asse_v = asse_v.normalized()
				asse_u = asse_u.rotated(asse_v, PI / 2.0)
			var vs := [pos - asse_u * lato / 2 - asse_v * lato / 2, pos + asse_u * lato / 2 - asse_v * lato / 2,
					pos + asse_u * lato / 2 + asse_v * lato / 2, pos - asse_u * lato / 2 + asse_v * lato / 2]
			var uvs := [uv0, uv0 + Vector2(0.5, 0), uv0 + Vector2(0.5, 0.5), uv0 + Vector2(0, 0.5)]
			for t in [[0, 1, 2], [0, 2, 3]]:
				for q in t:
					var vtx: Vector3 = vs[q]
					var nrm := ((vtx - chioma_c) / Vector3(raggi.x, raggi.y, raggi.z) + Vector3(0, 0.35, 0)).normalized()
					foglie.set_normal(nrm)
					foglie.set_uv(uvs[q])
					foglie.add_vertex(vtx)
	legno.generate_tangents()
	var mesh := legno.commit()
	mesh.surface_set_material(0, mat_c)
	foglie.commit(mesh)
	mesh.surface_set_material(1, mat_f)
	return mesh

static func ramo(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, lati: int) -> void:
	var asse := (b - a).normalized()
	var u := asse.cross(Vector3.FORWARD if absf(asse.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var v := asse.cross(u)
	var lung := a.distance_to(b)
	for i in lati:
		var a0 := TAU * i / lati
		var a1 := TAU * (i + 1) / lati
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var p00 := a + d0 * r0
		var p01 := a + d1 * r0
		var p10 := b + d0 * r1
		var p11 := b + d1 * r1
		var u0 := float(i) / lati
		var u1 := float(i + 1) / lati
		var verts := [[p00, d0, Vector2(u0, 0)], [p10, d0, Vector2(u0, -lung * 3.0)], [p11, d1, Vector2(u1, -lung * 3.0)],
				[p00, d0, Vector2(u0, 0)], [p11, d1, Vector2(u1, -lung * 3.0)], [p01, d1, Vector2(u1, 0)]]
		# faccia anteriore verso fuori
		if (p10 - p00).cross(p11 - p00).dot(d0 + d1) > 0:
			verts = [verts[0], verts[2], verts[1], verts[3], verts[5], verts[4]]
		for vv in verts:
			st.set_normal(vv[1])
			st.set_uv(vv[2])
			st.add_vertex(vv[0])

## cespuglio di raggio 1
static func cespuglio(mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centro := Vector3(0, 0.25, 0)
	for k in 16:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.75
		var pos := Vector3(cos(a) * r, rng.randf_range(0.25, 0.55) * (1.0 - r * 0.5), sin(a) * r)
		var lato := rng.randf_range(0.7, 1.0)
		var quad := rng.randi() % 4
		var uv0 := Vector2((quad % 2) * 0.5, (quad / 2) * 0.5)
		var asse_u := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU)).normalized()
		var asse_v := Vector3(0, 1, 0).lerp(asse_u.cross(Vector3.UP), rng.randf_range(0.0, 0.8)).normalized()
		var vs := [pos - asse_u * lato / 2 - asse_v * lato / 2, pos + asse_u * lato / 2 - asse_v * lato / 2,
				pos + asse_u * lato / 2 + asse_v * lato / 2, pos - asse_u * lato / 2 + asse_v * lato / 2]
		var uvs := [uv0, uv0 + Vector2(0.5, 0), uv0 + Vector2(0.5, 0.5), uv0 + Vector2(0, 0.5)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for q in t:
				var vtx: Vector3 = vs[q]
				st.set_normal(((vtx - centro) * Vector3(1, 1.6, 1) + Vector3(0, 0.4, 0)).normalized())
				st.set_uv(uvs[q])
				st.add_vertex(vtx)
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh

## masso di raggio 1
static func masso() -> ArrayMesh:
	var sf := SphereMesh.new()
	sf.radius = 1.0
	sf.height = 2.0
	sf.radial_segments = 10
	sf.rings = 6
	var arr := sf.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var cache := {}
	for i in v.size():
		var k := v[i].snapped(Vector3.ONE * 0.01)
		if not cache.has(k):
			cache[k] = rng.randf_range(0.8, 1.15)
		v[i] = v[i] * float(cache[k])
		v[i].y = maxf(v[i].y, -0.2)
	arr[Mesh.ARRAY_VERTEX] = v
	var st := SurfaceTool.new()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(m, 0)
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	var mat := mat_trama("pietra", Color(0.95, 0.93, 0.9))
	mat.vertex_color_use_as_albedo = true
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(2, 2, 2)
	mesh.surface_set_material(0, mat)
	return mesh

static func ciuffo(c: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alto := 0.13
	var largo := 0.14
	for k in 3:
		var a := PI * k / 3.0
		var u := Vector3(cos(a), 0, sin(a)) * largo / 2.0
		var vs := [-u, u, u + Vector3(0, alto, 0), -u + Vector3(0, alto, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for q in t:
				st.set_normal((Vector3.UP + (vs[q] as Vector3).normalized() * 0.3).normalized() if (vs[q] as Vector3).length() > 0.001 else Vector3.UP)
				st.set_uv(uvs[q])
				st.add_vertex(vs[q])
	var mesh := st.commit()
	var m := mat_foglie("erba")
	m.albedo_color = c
	m.backlight = Color(0.3, 0.3, 0.15)
	mesh.surface_set_material(0, m)
	return mesh


# ================================================================== edifici
## Ogni gruppo di esagoni edificio adiacenti dello stesso tipo è una casa: muri pieni sui lati
## verso l'esterno, finestre e porte dove le regole le mettono (lati «window» e «door»), tetto piatto.
## Quando si gioca con chi sta dentro (pedine, esagoni evidenziati, esagono sotto il dito)
## il tetto sparisce e i muri diventano trasparenti.
const ALTEZZA_CASA := 0.95
const SPESSORE_MURO := 0.1
const GRONDA := 0.075          # sporgenza del tetto oltre i muri (unità 3D)
const DIR_TRAME := "res://assets/trame3d/"
var _case: Array = []   # {hex, muri: [MeshInstance3D], tetto: [Node3D], dettagli: [Node3D], mat: [StandardMaterial3D], aperta}
var _trame3d: Dictionary = {}

## palma: tronco sottile e una corona di foglie ricadenti
static func palma(mat_c: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ramo(st, Vector3.ZERO, Vector3(0.03, 0.3, 0.01), 0.035, 0.028, 6)
	ramo(st, Vector3(0.03, 0.3, 0.01), Vector3(0.05, 0.6, 0.0), 0.028, 0.022, 6)
	var f := SurfaceTool.new()
	f.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0.05, 0.6, 0.0)
	for i in 13:
		var a := TAU * i / 13.0 + rng.randf_range(-0.15, 0.15)
		var su := rng.randf_range(0.05, 0.32)
		var d := Vector3(cos(a), 0, sin(a))
		var lato := Vector3(-sin(a), 0, cos(a))
		var prima := c
		var largo := 0.02
		for k in 4:
			var u := (k + 1) / 4.0
			var p := c + d * 0.42 * u + Vector3(0, su * u - 0.42 * u * u, 0)
			var l2: float = [0.07, 0.075, 0.05, 0.004][k]
			for t in [[prima - lato * largo, prima + lato * largo, p + lato * l2], [prima - lato * largo, p + lato * l2, p - lato * l2]]:
				for v in t:
					f.set_normal((Vector3.UP + d * 0.4).normalized())
					f.add_vertex(v)
			prima = p
			largo = l2
	var mesh := st.commit()
	mesh.surface_set_material(0, mat_c)
	f.commit(mesh)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.5, 0.2)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	mesh.surface_set_material(1, m)
	return mesh
