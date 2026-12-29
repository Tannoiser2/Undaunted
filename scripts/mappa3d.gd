class_name Mappa3D
extends Mappa
## Il campo di battaglia in 3D: stesse regole d'uso della mappa 2D (è la stessa mappa, disegnata in un altro modo).
## Soldati animati di Ambush su basetta, ognuno con la sua targhetta (tipo e squadra) che resta ferma sul tavolo,
## veicoli, edifici e alberi ricalcati dalle tessere, spari ed esplosioni generati al momento.
## Mouse: trascina = sposta, rotella = zoom, tasto destro trascinato = ruota e inclina.
## Dita: una sposta; due ingrandiscono, ruotano (nel verso delle dita) e, salendo o scendendo, inclinano.

const ARMI := {"fu": ["garand", "kar98k", "garand", "kar98k"], "es": ["garand", "mp40", "garand", "kar98k"], "mg": ["bar", "mg", "bar", "mg"], "ce": ["garand", "kar98k", "garand", "kar98k"],
	"at": ["", "", "bazooka", "bazooka"], "mi": ["mp40", "mp40", "mp40", "mp40"], "sm": ["mp40", "mp40", "mp40", "mp40"], "cn": ["", "", "", ""], "pi": ["", "", "", ""], "cr": ["", "", "", ""], "mo": ["", "", "", ""]}
const POSTURE := {"mg": "acc", "ce": "prono", "at": "acc", "es": "acc", "mo": "acc", "sa": "acc", "gu": "acc"}
const MEZZI := {"v_pilota": ["opel_blitz", 1.0, Color(0.66, 0.55, 0.42)], "v_pattuglia": ["opel_blitz", 0.98, Color(0.62, 0.53, 0.38)], "v_cannone": ["opel_blitz", 1.0, Color(0.56, 0.5, 0.42)],
	"v_leggero": ["opel_blitz", 1.0, Color(0.6, 0.57, 0.38)], "v_camionetta": ["kubelwagen", 0.88, Color(0.72, 0.62, 0.42)], "v_carro": ["sherman", 1.0, Color(0.64, 0.56, 0.38)]}
const TIPI := {"fu": "FUCILIERI", "es": "ESPLORATORI", "mg": "MITRAGLIERI", "mo": "MORTAIO", "ce": "CECCHINI"}
const CORTI := {"sm": "SERG. MAGGIORE", "at": "ANTICARRO", "mi": "MITR. ASSALTO", "pi": "PILOTA"}
const CORTI_V := {"v_pilota": "AUT. PILOTA", "v_pattuglia": "AUT. PATTUGLIA", "v_leggero": "AUT. LEGGERO"}
const CORSA := 170.0        # px al secondo: è il terreno che copre davvero l'animazione della corsa, così i piedi non scivolano
const PASSO := 72.0         # lo stesso per il passo, usato negli spostamenti brevi
const MARCIA := 230.0       # veicoli
const STERZO := 3.4         # radianti al secondo di un veicolo che gira
const MUSO := {"opel_blitz": PI, "kubelwagen": PI}      # modelli con il muso verso -Z: si girano, qui tutti guardano +Z

var vp: SubViewport
var quadro: TextureRect
var mondo: Node3D
var cam: Camera3D
var terreno: Paesaggio3D
var effetti: Effetti3D
var segni: Node3D           # segnalini posati sulle tessere
var luci_tess: Node3D       # tessere evidenziate
var pezzi := {}             # pedina -> nodo
var fuochi := {}
var bersaglio := Vector3.ZERO
var imbardata := 0.0
var beccheggio := 56.0
var distanza := 10.0
var _chiave := ""
var _firma_segni := ""
var _firma_ev := ""
var _tween: Tween
var _spari := {}            # pedina -> istante dell'ultimo sparo
var _colpi := {}

func _init() -> void:
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	quadro = TextureRect.new()
	quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quadro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	quadro.show_behind_parent = true
	add_child(quadro)
	mondo = Node3D.new()
	vp.add_child(mondo)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 120.0
	mondo.add_child(cam)
	var sole := DirectionalLight3D.new()
	sole.rotation_degrees = Vector3(-52, -38, 0)
	sole.light_energy = 0.42
	sole.light_color = Color(1.0, 0.95, 0.86)
	sole.shadow_enabled = true
	sole.shadow_bias = 0.03
	sole.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sole.directional_shadow_max_distance = 26.0
	mondo.add_child(sole)
	var riemp := DirectionalLight3D.new()
	riemp.rotation_degrees = Vector3(-35, 145, 0)
	riemp.light_energy = 0.12
	riemp.light_color = Color(0.8, 0.86, 1.0)
	mondo.add_child(riemp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("23251d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.8, 0.82)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	mondo.add_child(we)
	terreno = Paesaggio3D.new()
	mondo.add_child(terreno)
	luci_tess = Node3D.new()
	mondo.add_child(luci_tess)
	segni = Node3D.new()
	mondo.add_child(segni)
	effetti = Effetti3D.new()
	mondo.add_child(effetti)
	var tavolo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	tavolo.mesh = pm
	tavolo.name = "tavolo"
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.2, 0.2, 0.15)
	mt.roughness = 1.0
	mt.metallic_specular = 0.0
	tavolo.material_override = mt
	tavolo.position.y = -0.085
	mondo.add_child(tavolo)

## veicolo (Nord Africa) o carro armato (Stalingrad, che è una pedina corazzata)
func _mezzo(b: String) -> bool:
	return b.begins_with("v_") or ((st() or tavola()) and Motore.corazzata(b))

func _ready() -> void:
	super()
	visibility_changed.connect(_accendi)
	resized.connect(_misura)

func _accendi() -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED

func _misura() -> void:
	if size.x < 10:
		return
	quadro.position = Vector2.ZERO
	quadro.size = size
	# nitido quanto lo schermo, ma senza esagerare sugli schermi molto fitti
	var k: float = get_viewport().get_screen_transform().get_scale().x if is_inside_tree() else 1.0
	k = clampf(k, 0.5, 2.0)
	k = minf(k, 1900.0 / size.x)
	vp.size = Vector2i(size * k)
	quadro.texture = vp.get_texture()

# ============================================================================ geometria (schermo <-> mappa)
static func m3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x * 0.01, y, p.y * 0.01)

func _px3(v: Vector3) -> Vector2:
	if cam.is_position_behind(v):
		return Vector2(-9999, -9999)
	return cam.unproject_position(v) * size / Vector2(vp.size)

func a_schermo(p: Vector2) -> Vector2:
	return _px3(m3(p))

func a_mappa(p: Vector2) -> Vector2:
	var q := p * Vector2(vp.size) / size
	var o := cam.project_ray_origin(q)
	var d := cam.project_ray_normal(q)
	if d.y > -0.001:
		return Vector2(-9999, -9999)
	var v := o - d * (o.y / d.y)
	return Vector2(v.x, v.z) * 100.0

func adatta() -> void:
	super()
	if m == null or size.x < 10:
		return
	_misura()
	var r := _riquadro()
	imbardata = 0.0
	beccheggio = 51.0
	var alt := maxf(size.y - margine_sotto, 100.0)
	bersaglio = m3(r.get_center())
	# si allontana finché tutte le tessere stanno nella finestra, tenendole al centro
	var punti: Array = []
	if tavola():
		_prepara_poli()
		for a in _poli:
			for v in a:
				punti.append(v)
	else:
		for q in m.sc["tessere"].size():
			for a in [Vector2.ZERO, Vector2(L, 0), Vector2(L, L), Vector2(0, L)]:
				punti.append(angolo(q) + a)
	distanza = 3.0
	for i in 70:
		_camera()
		var b := Rect2(a_schermo(punti[0]), Vector2.ZERO)
		for a in punti:
			b = b.expand(a_schermo(a))
		var spazio := Rect2(16, 44, size.x - 32, alt - 56)
		var scala := 2.0 * distanza * tan(deg_to_rad(cam.fov * 0.5)) / size.y
		var dv := b.get_center() - spazio.get_center()
		bersaglio += Vector3(dv.x * scala, 0, dv.y * scala / sin(deg_to_rad(beccheggio))) * 0.7
		var troppo := maxf(b.size.x / spazio.size.x, b.size.y / spazio.size.y)
		if troppo <= 1.0 and dv.length() < 4.0:
			break
		if troppo > 1.0:
			distanza *= clampf(troppo, 1.0, 1.3)
	_camera()

func _camera() -> void:
	beccheggio = clampf(beccheggio, 20.0, 89.0)
	distanza = clampf(distanza, 1.6, 34.0)
	if m != null:
		var r := _riquadro()
		bersaglio.x = clampf(bersaglio.x, r.position.x * 0.01, r.end.x * 0.01)
		bersaglio.z = clampf(bersaglio.z, r.position.y * 0.01, r.end.y * 0.01 + 1.0)
	var b := deg_to_rad(beccheggio)
	cam.position = bersaglio + Vector3(sin(imbardata) * cos(b), sin(b), cos(imbardata) * cos(b)) * distanza
	cam.look_at_from_position(cam.position, bersaglio, Vector3.UP if beccheggio < 88.5 else Vector3(-sin(imbardata), 0, -cos(imbardata)))

# ============================================================================ stato
func mostra(mot: Motore, stato: Dictionary, subito := false) -> void:
	super(mot, stato, subito)
	if m == null:
		return
	var k: String = str(m.sc.get("id", "")) + str(girata) + str(stato.get("cod", []))
	if k != _chiave:
		_chiave = k
		for b in pezzi:
			pezzi[b].queue_free()
		pezzi = {}
		for f in fuochi:
			fuochi[f].queue_free()
		fuochi = {}
		effetti.pulisci()
		terreno.costruisci(self)
		var tv: StandardMaterial3D = (mondo.get_node("tavolo") as MeshInstance3D).material_override
		tv.albedo_color = Color(0.36, 0.28, 0.19) if m.africa() else Color(0.2, 0.22, 0.15)
		_firma_segni = ""
		_vis = {}
		super(mot, stato, false)
		adatta()
	_segnalini()
	_pezzi()
	_incendi()

## posti attorno al centro della tessera, lontano dai muri degli edifici
func _posti() -> Dictionary:
	if tavola():
		_prepara_poli()
	var r := super()
	var per := {}
	for b in r:
		var t: int = S["v"][b]["t"] if (b as String).begins_with("v_") else S["u"][b]["t"]
		per.get_or_add(t, []).append(b)
	for t in per:
		var presi: Array = []
		var l: Array = per[t]
		l.sort_custom(func(a, b): return (_mezzo(a) and not _mezzo(b)) or (_mezzo(a) == _mezzo(b) and r[a]["z"] < r[b]["z"]))
		var a0 := angolo(t)
		var cand: Array[Vector2] = []
		var tav := tavola()
		if tav:
			# Callisto: punti dentro lo spazio, lontani dai bordi; il posto del civile è già preso
			var rag: float = m.sc["tessere"][t].get("rag", 60.0)
			var pol: PackedVector2Array = _poli[t]
			var c := mezzo(t)
			for i in 15:
				for j in 15:
					var p := c + Vector2(i - 7, j - 7) * rag * 0.17
					if Geometry2D.is_point_in_polygon(p, pol) and _dal_bordo(p, pol) > 20.0:
						cand.append(p)
			if cand.is_empty():
				cand.append(c)
			if S.has("civ") and S["civ"][t] != "":
				presi.append([posto_civile(t), false])
			if S["str"][t] != "":
				presi.append([posto_struttura(t), true])
		else:
			for i in 8:
				for j in 7:
					cand.append(a0 + Vector2(24 + i * 21.7, 34 + j * 22.5))
		for b in l:
			var vei := _mezzo(b)
			var ideale: Vector2 = r[b]["p"]
			var best := ideale
			var bv := 1e9
			for p in cand:
				var v := p.distance_to(ideale) * 0.6
				for q in presi:
					var minimo: float = (78.0 if vei or q[1] else 56.0) * (0.8 if tav else 1.0)
					# le targhette sono larghe: due uomini affiancati stanno più distanti di due in fila
					var dq: Vector2 = p - q[0]
					v += maxf(0.0, minimo - (dq * Vector2(0.86, 1.15)).length()) * 14.0
				for q in terreno.ingombri.get(t, []):
					var loc: Vector2 = (p - q[0]).rotated(-q[3])
					var dx: float = absf(loc.x) - q[1] - (20.0 if vei else 11.0)
					var dy: float = absf(loc.y) - q[2] - (20.0 if vei else 11.0)
					if dx < 0 and dy < 0:
						v += 60.0 + 3.0 * minf(-dx, -dy)
				if v < bv:
					bv = v
					best = p
			presi.append([best, vei])
			r[b]["p"] = best
			r[b]["d"] = (84.0 if vei else 50.0) * (0.85 if tav else 1.0)
	return r

static func _dal_bordo(p: Vector2, pol: PackedVector2Array) -> float:
	var d := 1e9
	for i in pol.size():
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, pol[i], pol[(i + 1) % pol.size()]).distance_to(p))
	return d

## dove stanno, dentro uno spazio di Callisto, il civile (in basso a sinistra) e la struttura (in alto a destra)
func posto_civile(t: int) -> Vector2:
	return _dentro(t, Vector2(-0.5, 0.45))
func posto_struttura(t: int) -> Vector2:
	return _dentro(t, Vector2(0.48, -0.45))
func _dentro(t: int, verso: Vector2) -> Vector2:
	var c := mezzo(t)
	var rag: float = m.sc["tessere"][t].get("rag", 60.0)
	var k := 1.0
	while k > 0.1:
		var p := c + verso * rag * k
		if Geometry2D.is_point_in_polygon(p, _poli[t]) and _dal_bordo(p, _poli[t]) > 22.0:
			return p
		k -= 0.15
	return c

func ferma() -> bool:
	for b in _vis:
		if (_vis[b]["p"] as Vector2).distance_to(_vis[b]["m"]) > 3.0:
			return false
	return true

func _process(d: float) -> void:
	if m == null or not is_visible_in_tree():
		return
	_tempo += d
	for b in _vis:
		var v: Dictionary = _vis[b]
		_marcia(b, v, d)
		_muovi_pezzo(b, v, d)
	_dirada(d)
	for e in _eff:
		e["n"] += d
	_eff = _eff.filter(func(e): return e["n"] < e["d"])
	_evidenzia()
	_camera()
	queue_redraw()

## Una pedina segue le tappe del suo percorso: prima si gira verso la direzione di marcia, poi avanza.
func _marcia(b: String, v: Dictionary, d: float) -> void:
	var via: Array = v.get_or_add("via", [])
	var ultima: Vector2 = v.get("meta", v["m"])
	if ultima != v["m"]:
		# una nuova tessera si aggiunge al percorso; un ritocco dentro la tessera sposta solo l'arrivo
		if ultima.distance_to(v["p"]) > 60.0 and ultima.distance_to(v["m"]) > 110.0:
			via.append(ultima)
	v["meta"] = v["m"]
	var meta: Vector2 = via[0] if not via.is_empty() else v["m"]
	var dd := meta - (v["p"] as Vector2)
	var resta := dd.length()
	for i in via.size():
		resta += (via[i] as Vector2).distance_to(via[i + 1] if i + 1 < via.size() else v["m"])
	var vei := _mezzo(b)
	if resta <= 1.5:
		v["p"] = v["m"]
		v["corre"] = false
		v["vel"] = 0.0
		return
	if not v.get("corre", false):
		v["breve"] = resta < 75.0
	elif resta > 90.0:
		v["breve"] = false
	v["corre"] = true
	var breve: bool = v["breve"]
	var fretta := clampf(resta / 330.0, 1.0, 1.7) * veloce      # i percorsi lunghi non fanno aspettare troppo
	var rotta := atan2(dd.x, dd.y)
	var gira: float = v.get("rot", rotta)
	if vei and breve and absf(angle_difference(gira, rotta)) > PI * 0.5:
		rotta += PI          # per una manovra corta il veicolo va in retromarcia
	v["verso"] = rotta
	var storto := absf(angle_difference(gira, rotta))
	var vel := (MARCIA if vei else (PASSO if breve else CORSA)) * fretta
	if vei and breve:
		vel *= 0.4
	# avanza solo quando è (quasi) girato nella direzione giusta
	vel *= clampf(1.0 - (storto - 0.12) / (0.5 if vei else 0.9), 0.0, 1.0)
	if vei:
		# accelera piano, frena in fretta: arriva alla svolta quasi fermo, si gira e riparte
		vel = minf(vel, move_toward(v.get("vel", 0.0), vel, 520.0 * veloce * d))
		vel = minf(vel, maxf(26.0, dd.length() * 3.4))
	v["vel"] = vel
	v["p"] = (v["p"] as Vector2).move_toward(meta, vel * d)
	if not via.is_empty() and (v["p"] as Vector2).distance_to(meta) < 14.0:
		via.pop_front()

# ============================================================================ targhette
static var _mat_t := {}
static func _opaco(c: Color) -> StandardMaterial3D:
	if not _mat_t.has(c):
		var x := StandardMaterial3D.new()
		x.albedo_color = c
		x.roughness = 0.85
		x.metallic_specular = 0.1
		_mat_t[c] = x
	return _mat_t[c]

func _scatola(n: Node3D, c: Vector3, d: Vector3, col: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = d
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = _opaco(col)
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return mi

func _scritta(n: Node3D, s: String, p: Vector3, alto: float, largo: float, c: Color, carattere: Font = null) -> Label3D:
	var l := Label3D.new()
	l.text = s
	var ft := carattere if carattere else font_t
	l.font = ft
	l.font_size = 64
	var w := ft.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	l.pixel_size = minf(alto / 64.0, largo / maxf(w, 1.0))
	l.modulate = c
	l.outline_size = 0
	l.position = p
	l.double_sided = false
	l.shaded = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	n.add_child(l)
	return l

## targhetta a due facce sopra la testa, come un cartellino da tavolo: si legge davanti e da dietro e non gira con la vista
func _targa(nome: String, lettera: String, col: Color, w := 0.68) -> Node3D:
	var n := Node3D.new()
	var h := 0.165
	for lato in 2:
		var f := Node3D.new()
		f.rotation = Vector3(deg_to_rad(-38), PI * lato, 0)
		f.position = Vector3(0, 0, 0.05 if lato == 0 else -0.05)
		if lato == 1:
			f.rotation_order = EULER_ORDER_YXZ
		n.add_child(f)
		_scatola(f, Vector3.ZERO, Vector3(w + 0.016, h + 0.016, 0.008), Color(0.96, 0.92, 0.82))
		_scatola(f, Vector3(0, 0, 0.003), Vector3(w, h, 0.008), col)
		var spazio := w - 0.03
		if lettera != "":
			_scatola(f, Vector3(-w * 0.5 + 0.075, 0, 0.006), Vector3(0.13, h - 0.02, 0.006), Color(0.96, 0.92, 0.82))
			_scritta(f, lettera, Vector3(-w * 0.5 + 0.075, 0.0, 0.0105), 0.17, 0.12, col.darkened(0.25))
			spazio -= 0.14
		_scritta(f, nome, Vector3(0.07 if lettera != "" else 0.0, 0.0, 0.0085), 0.15, spazio, Color(1, 0.98, 0.93), font)
	return n

func _nome_targa(b: String) -> Array:
	var k := b.substr(3, 2)
	var sq: String = Motore.D["pedine"][b]["sq"]
	if b.left(2) in ["us", "ge"]:
		return [TIPI.get(k, k), sq]
	return [CORTI.get(k, (Motore.D["pedine"][b]["nome"] as String).to_upper()), sq]

# ============================================================================ pedine
func _pezzi() -> void:
	for b in pezzi.keys():
		if not _vis.has(b):
			if not (b as String).begins_with("v_") and S["u"].has(b) and S["u"][b]["st"] != 1 and pezzi[b].has_meta("soldato"):
				_cade(pezzi[b])
			else:
				pezzi[b].queue_free()
			pezzi.erase(b)
	for b in _vis:
		if not pezzi.has(b):
			pezzi[b] = _crea(b)
			_vis[b]["nuovo"] = true
		var n: Node3D = pezzi[b]
		if (b as String).begins_with("v_"):
			_equipaggio(n, b)
		else:
			var gu: bool = S["u"][b]["s"] == 1
			var rt: bool = S["u"][b].get("r", 0) == 1
			(n.get_node("giu") as Node3D).visible = gu and not rt
			if n.has_node("rotta"):
				(n.get_node("rotta") as Node3D).visible = rt

func _cade(n: Node3D) -> void:
	# chi è fuori combattimento cade e poi svanisce
	n.set_meta("caduto", 0.0)
	n.name = "caduto"
	(n.get_node("targa") as Node3D).visible = false
	(n.get_node("giu") as Node3D).visible = false
	(n.get_node("base") as Node3D).visible = false
	if n.has_node("anello"):
		(n.get_node("anello") as Node3D).visible = false
	var s: Soldato3D = n.get_meta("soldato")
	s.aggiorna({"postura": s.postura, "incapacitato": false, "morto": true, "ora": _tempo})
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(n, "position:y", -0.25, 1.2)
	tw.tween_callback(n.queue_free)

func _anello(n: Node3D, r: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = r
	t.outer_radius = r + 0.035
	t.rings = 28
	t.ring_segments = 6
	var a := MeshInstance3D.new()
	a.name = "anello"
	a.mesh = t
	a.scale.y = 0.5
	a.position.y = 0.02
	var x := StandardMaterial3D.new()
	x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	a.material_override = x
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.visible = false
	n.add_child(a)

func _crea(b: String) -> Node3D:
	var n := Node3D.new()
	mondo.add_child(n)
	var f: String = m.sc["faz"][_g(b)]
	var col: Color = UI.FAZ[f]
	if st():
		return _crea_st(b, n, f, col)
	if tavola():
		return _crea_cal(b, n, f, col)
	if b.begins_with("v_"):
		var dv: Array = MEZZI[b]
		var corpo := Node3D.new()
		corpo.name = "corpo"
		n.add_child(corpo)
		var telaio := Node3D.new()        # il modello e le sue armi, col muso verso +Z
		telaio.rotation.y = MUSO.get(dv[0], 0.0)
		corpo.add_child(telaio)
		telaio.add_child(_modello(dv[0], dv[1], dv[2]))
		if b == "v_cannone":
			# il pezzo anticarro sul cassone
			_scatola(telaio, Vector3(0, 0.36, -0.2), Vector3(0.2, 0.12, 0.02), Color(0.4, 0.38, 0.3))
			_canna(telaio, Vector3(0, 0.37, -0.36), 0.36, 0.014)
		elif b in ["v_pattuglia", "v_leggero", "v_camionetta"]:
			_canna(telaio, Vector3(0, 0.4 if b != "v_camionetta" else 0.34, -0.2), 0.26, 0.009)
			_scatola(telaio, Vector3(0, 0.33 if b != "v_camionetta" else 0.28, -0.16), Vector3(0.015, 0.14, 0.015), Color(0.2, 0.2, 0.18))
		_anello(n, 0.42)
		var t := _targa(CORTI_V.get(b, (Motore.D["veicoli"][b]["nome"] as String).to_upper()), "", col, 0.8)
		t.name = "targa"
		t.position.y = 0.94
		n.add_child(t)
		var e := Node3D.new()
		e.name = "bordo"
		n.add_child(e)
		n.rotation.y = 0.0
		corpo.rotation.y = PI if _g(b) == 0 else 0.0
		return n
	var g: int = ["us", "ge", "lr", "it"].find(f)
	var k := b.substr(3, 2)
	var arma: String = ARMI[k][g] if ARMI.has(k) else ["garand", "kar98k", "garand", "kar98k"][g]
	var base := MeshInstance3D.new()
	base.name = "base"
	var c := CylinderMesh.new()
	c.top_radius = 0.19
	c.bottom_radius = 0.205
	c.height = 0.03
	c.radial_segments = 28
	base.mesh = c
	base.material_override = _opaco(col)
	base.position.y = 0.015
	n.add_child(base)
	var corpo := Node3D.new()
	corpo.name = "corpo"
	corpo.position.y = 0.03
	corpo.scale = Vector3.ONE * 1.25
	n.add_child(corpo)
	var s := Soldato3D.new()
	corpo.add_child(s)
	s.prepara(f, arma)
	n.set_meta("soldato", s)
	n.set_meta("tipo", k)
	if k == "mo":
		var mm := _modello("mortaio", 0.24, Color(0.3, 0.32, 0.26))
		mm.position = Vector3(0.0, 0.0, 0.17)
		corpo.add_child(mm)
	corpo.rotation.y = 0.0 if _g(b) == 1 else PI
	_anello(n, 0.23)
	var nt := _nome_targa(b)
	var t := _targa(nt[0], nt[1], col)
	t.name = "targa"
	t.position.y = 0.9 if POSTURE.get(k, "piedi") == "piedi" else (0.72 if POSTURE[k] == "acc" else 0.5)
	n.set_meta("alto", t.position.y)
	n.add_child(t)
	# striscia di chi è soppresso
	var giu := _targa("SOPPRESSA" if f in ["us", "ge"] else "SOPPRESSO", "", Color(0.75, 0.5, 0.08), 0.5)
	giu.name = "giu"
	giu.scale = Vector3.ONE * 0.8
	giu.visible = false
	n.add_child(giu)
	return n

# ---------------------------------------------------------------------------- Stalingrad
const ARMI_ST := {"su": {"fu": "kar98k", "es": "mp40", "mi": "bar", "gn": "mp40", "ce": "kar98k", "ti": "kar98k", "pa": "kar98k", "ac": ""},
	"de": {"fu": "kar98k", "es": "mp40", "mi": "mg", "gn": "mp40", "ce": "kar98k", "ti": "kar98k", "ro": "kar98k"}}
const POSTURE_ST := {"mi": "acc", "ce": "prono", "ti": "prono", "ac": "acc", "es": "acc", "gn": "acc"}
const TIPI_ST := {"fu": "FUCILIERI", "es": "ESPLORATORI", "mi": "MITRAGLIERI", "gn": "GENIERI", "ce": "CECCHINI", "ti": "TIRATORI", "ro": "ROMENI", "pa": "PARTIGIANI", "ac": "ANTICARRO"}
const CARRI_ST := {"de_p3s": ["PANZER III", Color(0.42, 0.45, 0.42), 0.92], "de_p4s": ["PANZER IV", Color(0.4, 0.43, 0.4), 1.0], "de_p3t": ["PANZER III", Color(0.44, 0.46, 0.43), 0.92],
	"de_p4t": ["PANZER IV", Color(0.4, 0.43, 0.4), 1.0], "de_sgt": ["STUG", Color(0.5, 0.5, 0.45), 0.95], "su_t34t": ["T-34", Color(0.33, 0.38, 0.24), 1.0],
	"su_t76t": ["T-34/76", Color(0.36, 0.4, 0.26), 1.0], "su_kvt": ["KV-1", Color(0.3, 0.35, 0.23), 1.08]}

## carro costruito a pezzi, con la sagoma del modello vero (muso verso +Z)
func _carro(n: Node3D, b: String, c: Color) -> void:
	var scuro := c.darkened(0.35)
	var cingoli := Color(0.16, 0.15, 0.14)
	var k := b.substr(3, 2)
	var lungo := 0.66
	var largo := 0.34
	var alto := 0.13
	if k == "kv":
		lungo = 0.72
		largo = 0.38
		alto = 0.16
	elif k in ["t3", "t7"]:
		lungo = 0.68
		largo = 0.36
	for x in [-1.0, 1.0]:
		var tr := _scatola(n, Vector3(x * (largo * 0.5 - 0.02), 0.065, 0), Vector3(0.09, 0.12, lungo + 0.04), cingoli)
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in 5:
			var r := CylinderMesh.new()
			r.top_radius = 0.045
			r.bottom_radius = 0.045
			r.height = 0.095
			var mi := MeshInstance3D.new()
			mi.mesh = r
			mi.material_override = _opaco(Color(0.24, 0.23, 0.21))
			mi.rotation.z = PI * 0.5
			mi.position = Vector3(x * (largo * 0.5 - 0.02), 0.05, -lungo * 0.4 + i * lungo * 0.2)
			n.add_child(mi)
	var scafo := _scatola(n, Vector3(0, 0.08 + alto * 0.5, 0), Vector3(largo - 0.1, alto, lungo), c)
	scafo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if k in ["t3", "t7"]:
		# corazza inclinata davanti
		var ob := _scatola(n, Vector3(0, 0.1 + alto * 0.35, lungo * 0.5 + 0.03), Vector3(largo - 0.1, alto * 0.7, 0.1), c)
		ob.rotation.x = -0.9
	if k == "sg":
		# StuG: niente torretta, casamatta bassa e cannone corto
		var cm := _scatola(n, Vector3(0, 0.08 + alto + 0.05, 0.05), Vector3(largo - 0.12, 0.1, lungo * 0.5), scuro)
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_canna(n, Vector3(0, 0.08 + alto + 0.05, 0.05 + lungo * 0.25 + 0.12), 0.26, 0.016)
		return
	var ty := 0.08 + alto + 0.06
	var tz := -0.02 if k in ["p3", "p4"] else 0.06
	var tw := 0.24
	var th := 0.11
	if k == "kv":
		tw = 0.3
		th = 0.15
	var torre := _scatola(n, Vector3(0, ty, tz), Vector3(tw, th, tw * 1.05), scuro)
	torre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_scatola(n, Vector3(0, ty + th * 0.5 + 0.02, tz - 0.04), Vector3(0.08, 0.04, 0.08), scuro.darkened(0.2))
	var canna := 0.42 if b in ["de_p4s", "de_p4t", "su_t76t"] else (0.3 if k == "p3" else 0.34)
	_canna(n, Vector3(0, ty, tz + tw * 0.5 + canna * 0.5), canna, 0.014)

func _crea_st(b: String, n: Node3D, f: String, col: Color) -> Node3D:
	var sq: String = Motore.D["pedine"][b]["sq"]
	if Motore.corazzata(b):
		var dv: Array = CARRI_ST.get(b, ["CARRO", Color(0.4, 0.42, 0.38), 1.0])
		var corpo := Node3D.new()
		corpo.name = "corpo"
		n.add_child(corpo)
		_carro(corpo, b, dv[1])
		_anello(n, 0.42)
		var t := _targa(dv[0], sq if sq != "S" else "S", col, 0.8)
		t.name = "targa"
		t.position.y = 0.94
		n.add_child(t)
		var giu := Node3D.new()
		giu.name = "giu"
		n.add_child(giu)
		var rt := _targa("IN ROTTA", "", Color(0.7, 0.16, 0.12), 0.5)
		rt.name = "rotta"
		rt.position.y = 1.12
		rt.visible = false
		n.add_child(rt)
		corpo.rotation.y = PI if _g(b) == 0 else 0.0
		return n
	var k := b.substr(3, 2)
	var arma: String = ARMI_ST[f].get(k, "kar98k")
	var base := MeshInstance3D.new()
	base.name = "base"
	var c := CylinderMesh.new()
	c.top_radius = 0.19
	c.bottom_radius = 0.205
	c.height = 0.03
	c.radial_segments = 28
	base.mesh = c
	base.material_override = _opaco(col)
	base.position.y = 0.015
	n.add_child(base)
	var corpo := Node3D.new()
	corpo.name = "corpo"
	corpo.position.y = 0.03
	corpo.scale = Vector3.ONE * 1.25
	n.add_child(corpo)
	var s := Soldato3D.new()
	corpo.add_child(s)
	s.prepara(f, arma)
	n.set_meta("soldato", s)
	n.set_meta("tipo", "mg" if k == "mi" else k)
	if k == "ac":
		# il cannone anticarro accanto ai serventi
		var pz := Node3D.new()
		pz.position = Vector3(0.0, 0.0, 0.2)
		corpo.add_child(pz)
		_scatola(pz, Vector3(0, 0.09, 0), Vector3(0.16, 0.1, 0.012), Color(0.32, 0.36, 0.24))
		_canna(pz, Vector3(0, 0.1, 0.17), 0.36, 0.012)
		for x in [-0.07, 0.07]:
			var r := CylinderMesh.new()
			r.top_radius = 0.045
			r.bottom_radius = 0.045
			r.height = 0.02
			var mi := MeshInstance3D.new()
			mi.mesh = r
			mi.material_override = _opaco(Color(0.15, 0.15, 0.13))
			mi.rotation.z = PI * 0.5
			mi.position = Vector3(x, 0.045, 0.0)
			pz.add_child(mi)
	corpo.rotation.y = 0.0 if _g(b) == 1 else PI
	_anello(n, 0.23)
	var t := _targa(TIPI_ST.get(k, (Motore.D["pedine"][b]["nome"] as String).to_upper()), sq, col)
	t.name = "targa"
	var post: String = POSTURE_ST.get(k, "piedi")
	t.position.y = 0.9 if post == "piedi" else (0.72 if post == "acc" else 0.5)
	n.set_meta("alto", t.position.y)
	n.add_child(t)
	var giu := _targa("SOPPRESSA", "", Color(0.75, 0.5, 0.08), 0.5)
	giu.name = "giu"
	giu.scale = Vector3.ONE * 0.8
	giu.visible = false
	n.add_child(giu)
	var rt := _targa("IN ROTTA", "", Color(0.7, 0.16, 0.12), 0.5)
	rt.name = "rotta"
	rt.scale = Vector3.ONE * 0.8
	rt.visible = false
	n.add_child(rt)
	return n

# ---------------------------------------------------------------------------- Callisto
const ARMI_CAL := {"Spaccatore": "cal_pesante", "Scanner": "cal_scanner", "Dinamitardo": "cal_corto", "Sparachiodi": "cal_chiodi",
	"Squartatore": "cal_pesante", "Geometra": "cal_scanner", "Disturbatore": "cal_scanner", "Guardia": "cal_fucile",
	"Esploratore": "cal_corto", "Mercenario": "cal_pesante", "Cacciatore": "cal_cecchino"}
const POSTURE_CAL := {"Squartatore": "mg", "Spaccatore": "mg", "Cacciatore": "ce", "Sparachiodi": "es", "Mercenario": "es"}
const MECH_CAL := {"lf_a": [0.72, Color(0.62, 0.66, 0.7)], "lf_l": [0.8, Color(0.46, 0.5, 0.56)], "lf_h": [0.84, Color(0.32, 0.35, 0.4)],
	"lf_c": [1.0, Color(0.5, 0.52, 0.48)], "lf_v": [0.86, Color(0.56, 0.36, 0.26)]}

func _crea_cal(b: String, n: Node3D, f: String, col: Color) -> Node3D:
	var nome: String = Motore.D["pedine"][b]["nome"]
	var primo := nome.get_slice(" ", 0)
	var sq: String = Motore.D["pedine"][b]["sq"]
	if Motore.corazzata(b):
		var corpo := Node3D.new()
		corpo.name = "corpo"
		n.add_child(corpo)
		if f == "lf":
			_mech(corpo, b, n)
		else:
			_mezzo_br(corpo, b)
		_anello(n, 0.4)
		var t := _targa(nome.to_upper(), "", col, 0.72)
		t.name = "targa"
		t.position.y = 0.95 if f == "lf" else 0.8
		n.add_child(t)
		var giu := _targa("SPENTO" if f == "lf" else "SOPPRESSO", "", Color(0.75, 0.5, 0.08), 0.5)
		giu.name = "giu"
		giu.position.y = t.position.y + 0.18
		giu.scale = Vector3.ONE * 0.8
		giu.visible = false
		n.add_child(giu)
		corpo.rotation.y = 0.0 if _g(b) == 1 else PI
		return n
	var base := MeshInstance3D.new()
	base.name = "base"
	var c := CylinderMesh.new()
	c.top_radius = 0.16
	c.bottom_radius = 0.175
	c.height = 0.03
	c.radial_segments = 28
	base.mesh = c
	base.material_override = _opaco(col)
	base.position.y = 0.015
	n.add_child(base)
	var corpo := Node3D.new()
	corpo.name = "corpo"
	corpo.position.y = 0.03
	corpo.scale = Vector3.ONE * 1.08
	n.add_child(corpo)
	var s := Soldato3D.new()
	corpo.add_child(s)
	s.prepara(f, ARMI_CAL.get(primo, "cal_fucile"))
	n.set_meta("soldato", s)
	n.set_meta("tipo", POSTURE_CAL.get(primo, "fu"))
	n.set_meta("k", 0.88)
	corpo.rotation.y = 0.0 if _g(b) == 1 else PI
	_anello(n, 0.2)
	var t := _targa(primo.to_upper(), sq, col, 0.62)
	t.name = "targa"
	var post: String = POSTURE.get(n.get_meta("tipo"), "piedi")
	t.position.y = (0.9 if post == "piedi" else (0.72 if post == "acc" else 0.5)) * 0.88
	n.set_meta("alto", t.position.y)
	n.add_child(t)
	var giu := _targa("SOPPRESSO", "", Color(0.75, 0.5, 0.08), 0.5)
	giu.name = "giu"
	giu.scale = Vector3.ONE * 0.8
	giu.visible = false
	n.add_child(giu)
	return n

static var _mat_luce := {}
static func _luminoso(c: Color) -> StandardMaterial3D:
	if not _mat_luce.has(c):
		var x := StandardMaterial3D.new()
		x.albedo_color = c
		x.emission_enabled = true
		x.emission = c
		x.emission_energy_multiplier = 1.1
		_mat_luce[c] = x
	return _mat_luce[c]

func _pezzo(n: Node3D, c: Vector3, d: Vector3, col: Color, ombra := true) -> MeshInstance3D:
	var x := _scatola(n, c, d, col)
	if ombra:
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return x

## mech della LFA a due gambe (muso verso +Z): bacino, gambe a ginocchio rovesciato che si muovono camminando,
## abitacolo con la visiera luminosa, braccia armate; il Centurion è più grande, il Vulcan ha i lanciarazzi sulle spalle
func _mech(corpo: Node3D, b: String, n: Node3D) -> void:
	var dv: Array = MECH_CAL.get(b, [0.8, Color(0.5, 0.52, 0.55)])
	var k: float = dv[0]
	var c: Color = dv[1]
	var scuro := c.darkened(0.45)
	var r := Node3D.new()
	r.scale = Vector3.ONE * k * 0.82
	corpo.add_child(r)
	var gambe: Array = []
	for sg in [-1.0, 1.0]:
		var anca := Node3D.new()
		anca.position = Vector3(sg * 0.13, 0.42, 0)
		r.add_child(anca)
		_pezzo(anca, Vector3(0, -0.1, 0.03), Vector3(0.07, 0.22, 0.08), c)
		var ginocchio := Node3D.new()
		ginocchio.position = Vector3(0, -0.2, 0.06)
		anca.add_child(ginocchio)
		_pezzo(ginocchio, Vector3(0, -0.1, -0.04), Vector3(0.06, 0.22, 0.06), scuro)
		_pezzo(ginocchio, Vector3(0, -0.205, -0.02), Vector3(0.11, 0.03, 0.17), scuro)
		gambe.append(anca)
	n.set_meta("gambe", gambe)
	_pezzo(r, Vector3(0, 0.45, 0), Vector3(0.3, 0.08, 0.16), scuro)
	var busto := Node3D.new()
	busto.name = "busto"
	busto.position = Vector3(0, 0.5, 0)
	r.add_child(busto)
	_pezzo(busto, Vector3(0, 0.13, 0), Vector3(0.32, 0.22, 0.3), c)
	_pezzo(busto, Vector3(0, 0.13, 0.155), Vector3(0.22, 0.12, 0.02), scuro)
	var vis := _scatola(busto, Vector3(0, 0.17, 0.166), Vector3(0.17, 0.035, 0.01), Color.WHITE)
	vis.material_override = _luminoso(Color(0.35, 0.9, 1.0))
	_pezzo(busto, Vector3(0, 0.255, -0.03), Vector3(0.24, 0.04, 0.22), scuro)
	for sg in [-1.0, 1.0]:
		_pezzo(busto, Vector3(sg * 0.2, 0.18, 0), Vector3(0.08, 0.1, 0.14), scuro)
		_pezzo(busto, Vector3(sg * 0.21, 0.09, 0.08), Vector3(0.07, 0.07, 0.22), c)
		_canna(busto, Vector3(sg * 0.21, 0.09, 0.26), 0.16, 0.018)
		if b == "lf_v" or b == "lf_c":
			_pezzo(busto, Vector3(sg * 0.12, 0.32, -0.04), Vector3(0.1, 0.08, 0.14), scuro)
			for i in 2:
				var lr := _scatola(busto, Vector3(sg * 0.12 + (i - 0.5) * 0.04, 0.32, 0.035), Vector3(0.025, 0.025, 0.01), Color.WHITE)
				lr.material_override = _luminoso(Color(0.95, 0.4, 0.15))
	if b == "lf_h":
		_canna(busto, Vector3(0, 0.3, 0.1), 0.34, 0.02)
	var luce := _scatola(busto, Vector3(0, 0.28, -0.14), Vector3(0.03, 0.03, 0.03), Color.WHITE)
	luce.material_override = _luminoso(Color(1.0, 0.3, 0.2))

## mezzi dei Breakers: la Trivella (cingolata con la punta da miniera davanti) e il Cingolato da trasporto
func _mezzo_br(corpo: Node3D, b: String) -> void:
	var giallo := Color(0.74, 0.55, 0.16)
	var scuro := Color(0.2, 0.2, 0.2)
	for sg in [-1.0, 1.0]:
		_pezzo(corpo, Vector3(sg * 0.17, 0.06, 0), Vector3(0.1, 0.12, 0.6), scuro)
		for i in 4:
			var ru := CylinderMesh.new()
			ru.top_radius = 0.045
			ru.bottom_radius = 0.045
			ru.height = 0.105
			var mi := MeshInstance3D.new()
			mi.mesh = ru
			mi.material_override = _opaco(Color(0.32, 0.3, 0.28))
			mi.rotation.z = PI * 0.5
			mi.position = Vector3(sg * 0.17, 0.05, -0.22 + i * 0.147)
			corpo.add_child(mi)
	_pezzo(corpo, Vector3(0, 0.15, -0.02), Vector3(0.26, 0.1, 0.5), giallo)
	_pezzo(corpo, Vector3(0.0, 0.25, -0.12), Vector3(0.2, 0.12, 0.18), giallo.darkened(0.15))
	var v := _scatola(corpo, Vector3(0, 0.27, -0.025), Vector3(0.16, 0.05, 0.01), Color.WHITE)
	v.material_override = _luminoso(Color(1.0, 0.85, 0.45))
	if b == "br_tri":
		var cono := CylinderMesh.new()
		cono.top_radius = 0.0
		cono.bottom_radius = 0.11
		cono.height = 0.3
		cono.radial_segments = 12
		var mi := MeshInstance3D.new()
		mi.mesh = cono
		mi.material_override = _opaco(Color(0.55, 0.56, 0.58))
		mi.rotation.x = PI * 0.5
		mi.position = Vector3(0, 0.17, 0.38)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		corpo.add_child(mi)
		_pezzo(corpo, Vector3(0, 0.17, 0.24), Vector3(0.24, 0.16, 0.04), scuro)
	else:
		_pezzo(corpo, Vector3(0, 0.24, 0.12), Vector3(0.24, 0.08, 0.22), giallo)
		_canna(corpo, Vector3(0, 0.33, 0.12), 0.22, 0.012)
		_pezzo(corpo, Vector3(0, 0.32, 0.04), Vector3(0.06, 0.05, 0.06), scuro)

## passi del mech: le gambe oscillano finché cammina
func _passi_mech(n: Node3D, v: Dictionary, d: float) -> void:
	var g: Array = n.get_meta("gambe")
	var cammina: bool = v.get("corre", false)
	var fase: float = n.get_meta("fase", 0.0)
	if cammina:
		fase += d * 7.0 * veloce
	n.set_meta("fase", fase)
	var a := sin(fase) * 0.45 if cammina else 0.0
	for i in g.size():
		var gg: Node3D = g[i]
		gg.rotation.x = lerpf(gg.rotation.x, a * (1.0 if i == 0 else -1.0), minf(1.0, d * 10.0))
	var busto: Node3D = n.get_node("corpo").get_child(0).get_node("busto") if n.get_node("corpo").get_child_count() > 0 and n.get_node("corpo").get_child(0).has_node("busto") else null
	if busto:
		busto.position.y = 0.5 + (absf(sin(fase)) * 0.025 if cammina else 0.0)

## segnalini di controllo, strutture, civili e porte sulla tavola di Callisto
func _segnalini_cal() -> void:
	_prepara_poli()
	for t in m.sc["tessere"].size():
		var c := mezzo(t)
		var rag: float = m.sc["tessere"][t].get("rag", 60.0)
		var k := 0
		for g in 2:
			var stc: int = S["ct"][t][g]
			if stc > 0:
				var d := 40.0 if stc == 2 else 30.0
				_piatto(tex("segnalini/%s_%d" % [m.sc["faz"][g], stc]), _dentro(t, Vector2(-0.62, -0.62)) + Vector2(k * 36, 0), d, d, 0.03, segni)
				k += 1
		if S["str"][t] != "":
			_struttura_cal(S["str"][t], t)
		if S.has("civ") and S["civ"][t] != "":
			_civile(S["civ"][t], posto_civile(t))
	for q in S.get("porte", []):
		if q.size() >= 4:
			_porta_cal(q)

func _struttura_cal(s: String, t: int) -> void:
	var n := Node3D.new()
	n.position = m3(posto_struttura(t))
	segni.add_child(n)
	var grigio := Color(0.5, 0.52, 0.52)
	var scuro := Color(0.24, 0.25, 0.27)
	match s:
		"bunker":
			_pezzo(n, Vector3(0, 0.06, 0), Vector3(0.36, 0.12, 0.3), Color(0.46, 0.46, 0.42))
			_pezzo(n, Vector3(0, 0.14, -0.02), Vector3(0.28, 0.06, 0.24), Color(0.42, 0.42, 0.38))
			_scatola(n, Vector3(0, 0.09, 0.152), Vector3(0.22, 0.03, 0.01), Color(0.05, 0.05, 0.05))
			var l := _scatola(n, Vector3(0.12, 0.18, 0), Vector3(0.025, 0.025, 0.025), Color.WHITE)
			l.material_override = _luminoso(Color(1.0, 0.3, 0.2))
		"capsula":
			var cy := CylinderMesh.new()
			cy.top_radius = 0.07
			cy.bottom_radius = 0.1
			cy.height = 0.34
			var mi := MeshInstance3D.new()
			mi.mesh = cy
			mi.material_override = _opaco(Color(0.82, 0.8, 0.74))
			mi.position.y = 0.2
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			n.add_child(mi)
			var sf := SphereMesh.new()
			sf.radius = 0.07
			sf.height = 0.1
			var cap := MeshInstance3D.new()
			cap.mesh = sf
			cap.material_override = _opaco(Color(0.7, 0.42, 0.14))
			cap.position.y = 0.37
			n.add_child(cap)
			for i in 3:
				var a := TAU * i / 3.0
				var p := _pezzo(n, Vector3(cos(a) * 0.1, 0.06, sin(a) * 0.1), Vector3(0.02, 0.12, 0.08), scuro)
				p.rotation.y = -a
			var lu := _scatola(n, Vector3(0, 0.25, 0.085), Vector3(0.05, 0.03, 0.01), Color.WHITE)
			lu.material_override = _luminoso(Color(0.35, 0.9, 1.0))
		"comms":
			_pezzo(n, Vector3(0, 0.03, 0), Vector3(0.18, 0.06, 0.18), scuro)
			var asta := _pezzo(n, Vector3(0, 0.3, 0), Vector3(0.025, 0.54, 0.025), grigio)
			var piatto := CylinderMesh.new()
			piatto.top_radius = 0.1
			piatto.bottom_radius = 0.06
			piatto.height = 0.03
			var mi := MeshInstance3D.new()
			mi.mesh = piatto
			mi.material_override = _opaco(grigio)
			mi.position = Vector3(0, 0.46, 0.05)
			mi.rotation.x = -0.8
			n.add_child(mi)
			var lu := _scatola(n, Vector3(0, 0.58, 0), Vector3(0.025, 0.025, 0.025), Color.WHITE)
			lu.material_override = _luminoso(Color(0.95, 0.6, 0.2))
			asta.name = "asta"
		"trappola":
			var cy := CylinderMesh.new()
			cy.top_radius = 0.15
			cy.bottom_radius = 0.15
			cy.height = 0.006
			var mi := MeshInstance3D.new()
			mi.mesh = cy
			mi.material_override = _opaco(Color(0.04, 0.04, 0.04))
			mi.position.y = 0.006
			n.add_child(mi)
			for i in 8:
				var a := TAU * i / 8.0
				var p := _scatola(n, Vector3(cos(a) * 0.17, 0.015, sin(a) * 0.17), Vector3(0.05, 0.03, 0.02), Color(0.85, 0.65, 0.1) if i % 2 == 0 else Color(0.08, 0.08, 0.08))
				p.rotation.y = -a + PI * 0.5
		_:
			# edificio civile: modulo abitativo con le finestre accese
			_pezzo(n, Vector3(0, 0.1, 0), Vector3(0.34, 0.2, 0.24), Color(0.62, 0.6, 0.55))
			_pezzo(n, Vector3(0, 0.21, 0), Vector3(0.38, 0.02, 0.28), scuro)
			for i in 3:
				var w := _scatola(n, Vector3(-0.1 + i * 0.1, 0.12, 0.121), Vector3(0.05, 0.04, 0.006), Color.WHITE)
				w.material_override = _luminoso(Color(1.0, 0.82, 0.5))
	var val: int = Motore.D["str_cal"][s][1]
	var tg := _targa({"capsula": "CAPSULA", "comms": "TORRE COMMS"}.get(s, Motore.NOMI_STR_C.get(s, s).to_upper()), str(val) if val > 0 else "", Color(0.3, 0.33, 0.36), 0.5)
	tg.position.y = 0.66
	tg.scale = Vector3.ONE * 0.85
	n.add_child(tg)

func _civile(chi: String, p: Vector2) -> void:
	var n := Node3D.new()
	n.position = m3(p)
	segni.add_child(n)
	var c := CylinderMesh.new()
	c.top_radius = 0.12
	c.bottom_radius = 0.13
	c.height = 0.02
	var base := MeshInstance3D.new()
	base.mesh = c
	base.material_override = _opaco(Color(0.75, 0.72, 0.62))
	base.position.y = 0.01
	n.add_child(base)
	var corpo := Node3D.new()
	corpo.position.y = 0.02
	n.add_child(corpo)
	var s := Soldato3D.new()
	corpo.add_child(s)
	s.prepara("civ", "")
	s.aggiorna({"postura": "piedi", "resa": true, "nuovo": true})
	corpo.rotation.y = PI
	var t := _targa("PRIGIONIERO" if chi == "prigioniero" else "CIVILE", "", Color(0.45, 0.42, 0.36), 0.5)
	t.position.y = 0.7
	t.scale = Vector3.ONE * 0.8
	n.add_child(t)

## porta stagna chiusa fra due spazi: una paratia a strisce di pericolo sul bordo in comune
func _porta_cal(q: Array) -> void:
	var p := Vector2(q[2], q[3])
	var pol: PackedVector2Array = _poli[q[0]]
	var dir := Vector2.RIGHT
	var dm := 1e9
	for i in pol.size():
		var a: Vector2 = pol[i]
		var b: Vector2 = pol[(i + 1) % pol.size()]
		var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
		if d < dm:
			dm = d
			dir = (b - a).normalized()
	var n := Node3D.new()
	n.position = m3(p)
	n.rotation.y = atan2(-dir.y, dir.x)
	segni.add_child(n)
	for i in 6:
		_pezzo(n, Vector3(-0.25 + i * 0.1, 0.12, 0), Vector3(0.1, 0.24, 0.05), Color(0.82, 0.62, 0.1) if i % 2 == 0 else Color(0.12, 0.12, 0.12))
	_pezzo(n, Vector3(0, 0.25, 0), Vector3(0.64, 0.03, 0.08), Color(0.3, 0.32, 0.34))
	for sg in [-1.0, 1.0]:
		_pezzo(n, Vector3(sg * 0.32, 0.13, 0), Vector3(0.05, 0.27, 0.09), Color(0.3, 0.32, 0.34))
		var l := _scatola(n, Vector3(sg * 0.32, 0.2, 0.047), Vector3(0.02, 0.02, 0.006), Color.WHITE)
		l.material_override = _luminoso(Color(1.0, 0.3, 0.2))

## spazio evidenziato: velo pulsante sul poligono e bordo luminoso
func _cornice_cal(t: int, c: Color) -> void:
	_prepara_poli()
	var pol: PackedVector2Array = _poli[t]
	var tri := Geometry2D.triangulate_polygon(pol)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tri:
		st.set_normal(Vector3.UP)
		st.add_vertex(m3(pol[i], 0.024))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var x := StandardMaterial3D.new()
	x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	x.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	x.cull_mode = BaseMaterial3D.CULL_DISABLED
	x.albedo_color = Color(c, 0.2)
	mi.material_override = x
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("velo", true)
	luci_tess.add_child(mi)
	var y := StandardMaterial3D.new()
	y.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	y.albedo_color = Color(c, 1.0)
	for i in pol.size():
		var a: Vector2 = pol[i]
		var b: Vector2 = pol[(i + 1) % pol.size()]
		var d := b - a
		var bb := BoxMesh.new()
		bb.size = Vector3(d.length() * 0.01 + 0.04, 0.012, 0.045)
		var e := MeshInstance3D.new()
		e.mesh = bb
		e.material_override = y
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = m3((a + b) * 0.5, 0.03)
		e.rotation.y = atan2(-d.y, d.x)
		luci_tess.add_child(e)

func _canna(n: Node3D, p: Vector3, lungo: float, r: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = lungo
	c.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = _opaco(Color(0.16, 0.16, 0.15))
	mi.rotation.x = PI * 0.5
	mi.position = p
	n.add_child(mi)

static var _mesh_m := {}
## modello di un mezzo, lungo quanto chiesto
static func _modello(nome: String, lungo: float, c: Color) -> MeshInstance3D:
	if not _mesh_m.has(nome):
		var sc: Node = load("res://assets/tre_d/mezzi/%s.glb" % nome).instantiate()
		_mesh_m[nome] = (sc.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		sc.free()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_m[nome]
	mi.material_override = _opaco(c)
	mi.scale = Vector3.ONE * (lungo / mi.mesh.get_aabb().size.z)
	return mi

## chi è a bordo: una targhetta per posto, sotto quella del veicolo; i danni sono i dischi rossi
func _equipaggio(n: Node3D, v: String) -> void:
	var e := _equip(v)
	var su: Array = e.map(func(b): return S["u"][b]["s"] if b != "" else 0)
	var firma := str(e, su, S["v"][v]["d"], S["v"][v]["g"])
	if n.get_meta("firma", "") == firma:
		return
	n.set_meta("firma", firma)
	var q: Node3D = n.get_node("bordo")
	for c in q.get_children():
		c.queue_free()
	var x := 0
	for i in 3:
		if e[i] == "":
			continue
		var nt := _nome_targa(e[i])
		var t := _targa(nt[0], nt[1] if nt[1] != "" else "", Color(0.75, 0.5, 0.08) if su[i] == 1 else UI.FAZ[m.sc["faz"][S["u"][e[i]]["g"]]].lightened(0.12), 0.46)
		t.scale = Vector3.ONE * 0.74
		t.position = Vector3((i - 1) * 0.36, 0.72, 0.1)
		q.add_child(t)
		x += 1
	for i in S["v"][v]["d"]:
		var d := CylinderMesh.new()
		d.top_radius = 0.032
		d.bottom_radius = 0.032
		d.height = 0.02
		var mi := MeshInstance3D.new()
		mi.mesh = d
		mi.material_override = _opaco(Color(0.75, 0.12, 0.08))
		mi.rotation.x = deg_to_rad(52)
		mi.position = Vector3(-0.2 + i * 0.1, 1.08, 0)
		q.add_child(mi)

func _muovi_pezzo(b: String, v: Dictionary, d: float) -> void:
	if not pezzi.has(b):
		return
	var n: Node3D = pezzi[b]
	n.position = m3(v["p"])
	var corpo: Node3D = n.get_node("corpo")
	if v.has("verso"):
		if _mezzo(b):
			corpo.rotation.y = rotate_toward(corpo.rotation.y, v["verso"], STERZO * veloce * d)
		else:
			corpo.rotation.y = lerp_angle(corpo.rotation.y, v["verso"], minf(1.0, d * 11.0 * veloce))
	v["rot"] = corpo.rotation.y
	var an: MeshInstance3D = n.get_node("anello")
	var acceso: bool = scelta == b or ev_pedine.has(b)
	an.visible = acceso
	if acceso:
		(an.material_override as StandardMaterial3D).albedo_color = ev_pedine[b]["c"] if ev_pedine.has(b) else Color(1, 0.88, 0.35)
		var z := 1.0 + 0.06 * sin(_tempo * 4.0)
		an.scale = Vector3(z, 0.5, z)
	if _mezzo(b):
		if n.has_meta("gambe"):
			_passi_mech(n, v, d)
		return
	var s: Soldato3D = n.get_meta("soldato")
	var k: String = n.get_meta("tipo")
	var giu: bool = S["u"].has(b) and S["u"][b]["s"] == 1
	var p: String = "piedi" if v.get("corre", false) else ("prono" if giu else (POSTURE_ST.get(k, POSTURE.get(k, "piedi")) if st() else POSTURE.get(k, "piedi")))
	if k == "mg" and not v.get("corre", false) and not giu and _tempo - _spari.get(b, -9.0) < 1.6:
		p = "acc"
	s.aggiorna({"postura": p, "muove": "" if not v.get("corre", false) else ("cammina" if v["breve"] else "corre"), "passo": v.get("vel", 0.0) / (PASSO if v.get("breve", false) else CORSA), "ora": _tempo, "sparo": _spari.get(b, -1.0), "colpo": _colpi.get(b, -1.0), "nuovo": v.get("nuovo", false)})
	v["nuovo"] = false
	var t: Node3D = n.get_node("targa")
	var alto: float = (0.5 if p == "prono" else (0.72 if p == "acc" else 0.9)) * float(n.get_meta("k", 1.0))
	t.position.y = lerpf(t.position.y, alto, minf(1.0, d * 6.0))
	(n.get_node("giu") as Node3D).position = t.position + Vector3(0, 0.17, 0)
	if n.has_node("rotta"):
		(n.get_node("rotta") as Node3D).position = t.position + Vector3(0, 0.17, 0)

## gli alberi sotto i piedi dei soldati si ritirano, così le miniature si vedono sempre
func _dirada(d: float) -> void:
	for a in terreno.alberi:
		var vuole := 0.0
		for b in _vis:
			var r: float = (30.0 if _mezzo(b) else 15.0)
			if (_vis[b]["p"] as Vector2).distance_to(a[3]) < a[4] * 0.85 + r:
				vuole = 1.0
				break
		if absf(vuole - a[5]) > 0.01:
			a[5] = move_toward(a[5], vuole, d * 3.5)
			var x: Transform3D = a[2]
			(a[0] as MultiMesh).set_instance_transform(a[1], Transform3D(x.basis.scaled(Vector3.ONE * maxf(0.001, 1.0 - a[5])), x.origin))

# ============================================================================ segnalini sulle tessere
func _piatto(tx: Texture2D, p: Vector2, w: float, h: float, y: float, dove: Node3D, mod := Color.WHITE) -> void:
	if tx == null:
		return
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h) * 0.01
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var x := StandardMaterial3D.new()
	x.albedo_texture = tx
	x.albedo_color = mod * Color(0.95, 0.95, 0.95)
	x.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	x.alpha_scissor_threshold = 0.5
	x.roughness = 1.0
	x.metallic_specular = 0.0
	x.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = x
	mi.position = m3(p, y)
	dove.add_child(mi)

func _segnalini() -> void:
	var f := str(S["ob"], S["ct"], S["str"], S["mine"], S["p"][0]["mira"], S["p"][1]["mira"], girata, S.get("fumo", []), S.get("vig", {}), S.get("mpt", []), S.get("tun_via", []), S.get("cod", []), S.get("civ", []), S.get("porte", []))
	if f == _firma_segni:
		return
	_firma_segni = f
	for c in segni.get_children():
		c.queue_free()
	if tavola():
		_segnalini_cal()
		return
	var occ := {}
	for i in m.sc["ingressi"]:
		var x: int = occ.get(i[1], 0)
		occ[i[1]] = x + 1
		_piatto(tex("segnalini/ing_%s_%s" % [i[0], "".join(i[2]).replace("*", "tutti")]), angolo(i[1]) + Vector2(0.36 + 0.2 * x, 0.105) * L, 0.18 * L, 0.18 * L, 0.012, segni)
	for t in m.sc["tessere"].size():
		var q: Dictionary = m.sc["tessere"][t]
		var a := angolo(t)
		if q.has("fuga"):
			_piatto(tex("segnalini/fuga"), a + Vector2(0.87, 0.36) * L, 0.22 * L, 0.22 * L, 0.012, segni)
		if q.has("radio"):
			_piatto(tex("segnalini/radio"), a + Vector2(0.86, 0.36) * L, 0.2 * L, 0.2 * L, 0.012, segni)
		if S["str"][t] != "":
			_struttura(S["str"][t], t)
		var v: int = S["ob"][t]
		if v > 0:
			_bandiera(a + Vector2(0.86, 0.13) * L, v, t)
		var k := 0
		for g in 2:
			var st: int = S["ct"][t][g]
			if st > 0:
				var d := (0.23 if st == 2 else 0.14) * L
				_piatto(tex("segnalini/%s_%d" % [m.sc["faz"][g], st]), a + Vector2(0.13, 0.13 + k * 0.2) * L, d, d, 0.014, segni)
				k += 1
	var conta := {}
	for q in S["mine"]:
		var p := _confine(q[0], q[1])
		var kk := "%d-%d" % [mini(q[0], q[1]), maxi(q[0], q[1])]
		var i: int = conta.get(kk, 0)
		conta[kk] = i + 1
		var lato := mezzo(q[1]) - mezzo(q[0])
		p += (Vector2(0, 1) if absf(lato.x) > absf(lato.y) else Vector2(1, 0)) * (i * 0.17 - 0.08) * L
		if st():
			var tx := tex("segnalini/" + _mina_st(q))
			if tx:
				_piatto(tx, p, 0.22 * L, 0.22 * L * tx.get_size().y / tx.get_size().x, 0.02, segni)
		else:
			_piatto(tex("segnalini/mina_" + q[2]), p, 0.19 * L, 0.165 * L, 0.02, segni)
	for g in 2:
		var t: int = S["p"][g]["mira"]
		if t >= 0:
			_piatto(tex("segnalini/%s_mira" % m.sc["faz"][g]), mezzo(t) + Vector2(0.3, 0.3) * L, 0.34 * L, 0.34 * L, 0.02, segni)
	if st():
		_segnalini_st()

## Stalingrad: gallerie, segnalini missione e fuga, punti missione, fumo, sorveglianza
func _segnalini_st() -> void:
	for t in m.sc["tessere"].size():
		var a := angolo(t)
		var k := 0
		if S["tun"][t] and not S["tun_via"].has(t):
			var tx := tex("segnalini/st_tunnel")
			if tx:
				_piatto(tx, a + Vector2(0.16, 0.82) * L, 0.24 * L, 0.24 * L * tx.get_size().y / tx.get_size().x, 0.016, segni)
		for x in [["st_mp0", S["mis"][t]], ["st_fuga", S["fuga"][t]], ["st_mp1", S["mpt"][t]]]:
			if x[1]:
				_piatto(tex("segnalini/" + x[0]), a + Vector2(0.86, 0.4 + 0.2 * k) * L, 0.19 * L, 0.19 * L, 0.016, segni)
				if x[0] == "st_mp1" and S["mpt"][t] > 1:
					var e := _scritta(segni, str(S["mpt"][t]), m3(a + Vector2(0.86, 0.4 + 0.2 * k) * L, 0.03), 0.14, 0.14, Color(0.1, 0.08, 0.05))
					e.rotation.x = -PI * 0.5
				k += 1
		if S["fumo"][t] != "":
			effetti_fumo(t)
		for mg in S["vig"]:
			if S["vig"][mg] == t:
				var sq: String = (Motore.D["pedine"][mg]["sq"] as String).left(1)
				_piatto(tex("segnalini/st_vig_%s%s" % [mg.left(2), sq if sq in ["A", "B"] else "A"]), a + Vector2(0.5, 0.82) * L, 0.24 * L, 0.24 * L, 0.018, segni)

## fumo: dischi grigi sovrapposti, sollevati dal tavolo
func effetti_fumo(t: int) -> void:
	for i in 5:
		var sp := SphereMesh.new()
		sp.radius = 0.32
		sp.height = 0.34
		var mi := MeshInstance3D.new()
		mi.mesh = sp
		var x := StandardMaterial3D.new()
		x.albedo_color = Color(0.78, 0.78, 0.76, 0.42)
		x.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		x.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = x
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := i * TAU / 5.0
		mi.position = m3(mezzo(t) + Vector2(cos(ang), sin(ang)) * 34.0, 0.22 + 0.06 * (i % 2))
		segni.add_child(mi)

## bandierina sull'asta col valore dell'obiettivo: ha i colori di chi lo controlla
func _bandiera(p: Vector2, v: int, t: int) -> void:
	var n := Node3D.new()
	n.position = m3(p)
	segni.add_child(n)
	var chi := -1
	for g in 2:
		if S["ct"][t][g] == 2:
			chi = g
	_scatola(n, Vector3(0, 0.33, 0), Vector3(0.018, 0.66, 0.018), Color(0.3, 0.22, 0.14))
	_scatola(n, Vector3(0, 0.012, 0), Vector3(0.12, 0.024, 0.12), Color(0.3, 0.22, 0.14))
	var col: Color = UI.FAZ[m.sc["faz"][chi]] if chi >= 0 else Color(0.62, 0.36, 0.16)
	for lato in 2:
		var f := Node3D.new()
		f.position = Vector3(-0.13, 0.56, 0.05 if lato == 0 else -0.05)
		f.rotation = Vector3(deg_to_rad(-26), PI * lato, 0)
		n.add_child(f)
		_scatola(f, Vector3(0, 0, 0.004), Vector3(0.25, 0.19, 0.006), Color(0.96, 0.92, 0.82))
		_scatola(f, Vector3(0, 0, 0.007), Vector3(0.232, 0.172, 0.006), col)
		_scritta(f, str(v), Vector3(0, 0, 0.0115), 0.2, 0.2, Color(1, 0.98, 0.93))

func _struttura(s: String, t: int) -> void:
	var n := Node3D.new()
	n.position = m3(mezzo(t) + Vector2(0, -14))
	segni.add_child(n)
	var verde := Color(0.42, 0.42, 0.28)
	match s:
		"camion":
			var x := _modello("opel_blitz", 0.85, Color(0.55, 0.5, 0.34))
			x.rotation.y = 0.6
			n.add_child(x)
		"barili":
			for i in 7:
				var c := CylinderMesh.new()
				c.top_radius = 0.075
				c.bottom_radius = 0.075
				c.height = 0.2
				c.radial_segments = 14
				var mi := MeshInstance3D.new()
				mi.mesh = c
				mi.material_override = _opaco([Color(0.35, 0.38, 0.26), Color(0.5, 0.2, 0.13), Color(0.4, 0.38, 0.32)][i % 3])
				mi.position = Vector3([-0.17, 0.0, 0.17, -0.09, 0.09, -0.08, 0.1][i], 0.1 if i < 5 else 0.3, [0.05, 0.08, 0.04, -0.12, -0.11, 0.0, -0.02][i])
				n.add_child(mi)
		"hangar":
			for i in 9:
				var a := PI * (i + 0.5) / 9.0
				var x := _scatola(n, Vector3(cos(a) * 0.4, sin(a) * 0.4, 0), Vector3(0.145, 0.02, 0.8), Color(0.5, 0.52, 0.46) if i % 2 else Color(0.44, 0.47, 0.42))
				x.rotation.z = a - PI * 0.5
				x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_scatola(n, Vector3(0, 0.13, -0.39), Vector3(0.66, 0.26, 0.02), Color(0.36, 0.38, 0.34))
			_scatola(n, Vector3(0, 0.15, 0.36), Vector3(0.5, 0.3, 0.01), Color(0.1, 0.1, 0.09))
		"aereo":
			_canna(n, Vector3(0, 0.15, 0.02), 0.78, 0.062)
			for c in n.get_children():
				(c as MeshInstance3D).material_override = _opaco(verde)
			_scatola(n, Vector3(0, 0.15, 0.14), Vector3(0.98, 0.02, 0.17), Color(0.46, 0.45, 0.3))
			_scatola(n, Vector3(0, 0.18, -0.33), Vector3(0.36, 0.014, 0.09), verde)
			_scatola(n, Vector3(0, 0.24, -0.35), Vector3(0.014, 0.14, 0.1), verde)
			_scatola(n, Vector3(0, 0.21, 0.1), Vector3(0.07, 0.05, 0.16), Color(0.25, 0.32, 0.36))
			_scatola(n, Vector3(0, 0.15, 0.43), Vector3(0.3, 0.02, 0.012), Color(0.2, 0.16, 0.12))
			for x in [-0.16, 0.16]:
				_scatola(n, Vector3(x, 0.05, 0.16), Vector3(0.03, 0.1, 0.07), Color(0.15, 0.14, 0.13))
			for x in [-0.36, 0.36]:
				_scatola(n, Vector3(x, 0.162, 0.14), Vector3(0.1, 0.004, 0.1), Color(0.93, 0.92, 0.88))
			n.rotation.y = 0.35
		_:
			# blocco stradale: bidoni, tronchi e cavalletti incrociati
			for i in 4:
				var c := CylinderMesh.new()
				c.top_radius = 0.07
				c.bottom_radius = 0.07
				c.height = 0.19
				c.radial_segments = 14
				var mi := MeshInstance3D.new()
				mi.mesh = c
				mi.material_override = _opaco([Color(0.42, 0.36, 0.26), Color(0.34, 0.37, 0.27)][i % 2])
				mi.position = Vector3(-0.48 + i * 0.32, 0.095, 0.05 - 0.04 * (i % 2))
				n.add_child(mi)
			for i in 3:
				var x := _scatola(n, Vector3(-0.32 + i * 0.32, 0.12, -0.12), Vector3(0.36, 0.035, 0.035), Color(0.45, 0.33, 0.2))
				x.rotation.z = 0.7
				var y := _scatola(n, Vector3(-0.32 + i * 0.32, 0.12, -0.12), Vector3(0.36, 0.035, 0.035), Color(0.4, 0.29, 0.18))
				y.rotation.z = -0.7
			_scatola(n, Vector3(0, 0.13, -0.12), Vector3(1.1, 0.03, 0.03), Color(0.48, 0.36, 0.22))
	var val: int = Motore.D["strutture"][s][1]
	var tg := _targa({"hangar": "HANGAR", "aereo": "AEREO", "barili": "CARBURANTE", "camion": "CAMION"}.get(s, "BLOCCO"), str(val) if val > 0 else "", Color(0.35, 0.27, 0.18), 0.44)
	tg.rotation.y = -n.rotation.y
	tg.position.y = 0.7
	n.add_child(tg)

func _incendi() -> void:
	var vuole := {}
	for v in S["v"]:
		if S["v"][v]["st"] == 1 and S["v"][v]["d"] >= Motore.CRITICO and pezzi.has(v):
			vuole[v] = true
	for t in m.sc["tessere"].size():
		if (m.sc["tessere"][t].get("str", "") as String) != "" and S["str"][t] == "":
			vuole["t%d" % t] = true       # struttura demolita
	for k in fuochi.keys():
		if not vuole.has(k):
			fuochi[k].queue_free()
			fuochi.erase(k)
	for v in vuole:
		if not fuochi.has(v) and (v as String).begins_with("t"):
			fuochi[v] = effetti.incendio(m3(mezzo(int((v as String).substr(1))), 0.05))
		elif not fuochi.has(v):
			var n := effetti.incendio(Vector3.ZERO, S["v"][v]["d"] >= Motore.INTEGRITA - 1)
			n.reparent(pezzi[v], false)
			n.position = Vector3(0, 0.25, 0.1)
			fuochi[v] = n

# ============================================================================ tessere evidenziate
func _evidenzia() -> void:
	var f := str(ev_tessere, ev_via, ev_bordi)
	if f != _firma_ev:
		_firma_ev = f
		for c in luci_tess.get_children():
			c.queue_free()
		for t in ev_tessere:
			_cornice(t, ev_tessere[t])
	var a := 0.16 + 0.12 * (0.5 + 0.5 * sin(_tempo * 4.0))
	for c in luci_tess.get_children():
		if c.has_meta("velo"):
			((c as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = a

func _cornice(t: int, c: Color) -> void:
	if tavola():
		_cornice_cal(t, c)
		return
	for i in 5:
		var mi := MeshInstance3D.new()
		var x := StandardMaterial3D.new()
		x.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		x.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		x.albedo_color = Color(c, 0.2 if i == 0 else 0.95)
		mi.material_override = x
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := PlaneMesh.new()
		p.size = Vector2(1.94, 1.94) if i == 0 else (Vector2(1.96, 0.06) if i < 3 else Vector2(0.06, 1.96))
		mi.mesh = p
		mi.position = m3(mezzo(t), 0.022) + [Vector3.ZERO, Vector3(0, 0.002, -0.95), Vector3(0, 0.002, 0.95), Vector3(-0.95, 0.002, 0), Vector3(0.95, 0.002, 0)][i]
		if i == 0:
			mi.set_meta("velo", true)
		luci_tess.add_child(mi)

# ============================================================================ effetti
func effetto(tipo: String, t: int, altro := {}) -> void:
	super(tipo, t, altro)
	if t < 0 or m == null or _eff.is_empty():
		return
	var e: Dictionary = _eff[-1]
	var b: String = altro.get("b", "")
	var p := m3(e["p"], 0.22)
	match tipo:
		"sparo":
			var chi: String = altro.get("chi", "")
			var da := m3(e["da"], 0.3)
			if chi != "" and pezzi.has(chi):
				var n: Node3D = pezzi[chi]
				var verso: Vector2 = e["p"] - e["da"]
				if verso.length() > 4:
					_vis[chi]["verso"] = atan2(verso.x, verso.y)
					da += Vector3(verso.x, 0, verso.y).normalized() * 0.2
				_spari[chi] = _tempo
				da.y = float((n.get_node("targa") as Node3D).position.y) - 0.36
				if _mezzo(chi):
					da.y = 0.38
			match altro.get("az", ""):
				"bombarda", "bomba", "granata", "mina", "demolisci":
					pass
				"sopprimi", "mitraglia":
					effetti.sparo(da, p, "raffica")
				"anticarro":
					effetti.sparo(da, p, "cannone")
				_:
					effetti.sparo(da, p, "colpo")
		"colpo":
			effetti.impatto(p)
			if b != "":
				_colpi[b] = _tempo
		"boom":
			effetti.esplosione(m3(e["p"]), 1.25 if _mezzo(b) or altro.get("s", "") == "Distrutta" else 0.85)

# ============================================================================ scritte sopra la scena
func _draw() -> void:
	if m == null:
		return
	for i in ev_via.size():
		if ev_via[i] >= 0:
			var p := a_schermo(mezzo(ev_via[i]))
			draw_circle(p, 19, Color(1, 0.85, 0.3, 0.95))
			_testo_c(str(i + 1), p, 24, Color(0.15, 0.1, 0), font_t)
	for q in ev_bordi:
		var p := a_schermo(_confine(q[0], q[1]))
		draw_circle(p, 20 + 3 * sin(_tempo * 4.0), Color(1, 0.85, 0.3, 0.9))
		draw_circle(p, 20, Color(0.2, 0.12, 0), false, 3.0)
		_testo_c("+", p, 30, Color(0.15, 0.1, 0), font_t)
	for b in ev_pedine:
		if ev_pedine[b]["s"] == "" or not _vis.has(b):
			continue
		_cartello(_px3(m3(_vis[b]["p"], 0.2)) + Vector2(0, 14), ev_pedine[b]["s"], 23, ev_pedine[b]["c"], 1.0)
	for e in _eff:
		if e["s"] == "":
			continue
		var k: float = e["n"] / e["d"]
		_cartello(_px3(m3(e["p"], 1.15)) + Vector2(0, -36.0 * k), e["s"], 24, Color(0.9, 0.8, 0.6, 0.5), 1.0 if k < 0.7 else (1.0 - k) / 0.3)

func _cartello(p: Vector2, s: String, corpo: int, c: Color, a: float) -> void:
	var w := font_t.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x + 16
	var r := Rect2(p - Vector2(w / 2, 16), Vector2(w, 32))
	draw_rect(r, Color(0.12, 0.08, 0.05, 0.92 * a))
	draw_rect(r, Color(c, a), false, 2.0)
	_testo_c(s, p, corpo, Color(1, 0.96, 0.86, a), font_t)

# ============================================================================ comandi
func _clic(p: Vector2) -> void:
	if m == null:
		return
	# prima le miniature, puntate sul corpo o sulla targhetta
	var meglio := ""
	var dm := 1e9
	for b in _vis:
		var c := m3(_vis[b]["p"])
		var piedi := _px3(c)
		var testa := _px3(c + Vector3(0, 0.95, 0))
		var largo := maxf(22.0, piedi.distance_to(_px3(c + cam.global_basis.x * (0.36 if _mezzo(b) else 0.2))))
		var d := Geometry2D.get_closest_point_to_segment(p, piedi, testa).distance_to(p)
		if d < largo and d < dm:
			dm = d
			meglio = b
	if meglio != "":
		pedina_cliccata.emit(meglio)
		return
	tessera_cliccata.emit(tessera_in(p))

func _zooma(f: float, _attorno: Vector2) -> void:
	distanza /= f

func _limita() -> void:
	pass

## trascinare porta con sé il terreno sotto il dito
func _trascina(rel: Vector2) -> void:
	var avanti := Vector3(-sin(imbardata), 0, -cos(imbardata))
	var destra := Vector3(cos(imbardata), 0, -sin(imbardata))
	var scala := 2.0 * distanza * tan(deg_to_rad(cam.fov * 0.5)) / maxf(size.y, 200.0)
	bersaglio -= destra * rel.x * scala
	bersaglio += avanti * rel.y * scala / maxf(0.35, sin(deg_to_rad(beccheggio)))

func _gui_input(e: InputEvent) -> void:
	if m == null:
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		var g := _tocco.evento(e)
		if g["dita"] >= 2:
			distanza /= g["zoom"]
			imbardata += g["ruota"]
			beccheggio += g["inclina"] * 0.22
			_trascina(Vector2(g["sposta"].x, 0))
		elif g["sposta"] != Vector2.ZERO and _tocco._mosso:
			_trascina(g["sposta"])
		if g["clic"]:
			ultimo_clic = g["centro"]
			_clic(g["centro"])
		accept_event()
		return
	if ToccoMappa.mouse_finto(e):
		return
	if e is InputEventMouseMotion and _gira:
		imbardata -= e.relative.x * 0.007
		beccheggio += e.relative.y * 0.22
		return
	if e is InputEventMouseMotion and _giu:
		if e.position.distance_to(_da) > 7:
			_mosso = true
		if _mosso:
			_trascina(e.relative)
		return
	super(e)
