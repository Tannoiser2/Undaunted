class_name Effetti3D
extends Node3D
## Spari, traccianti, vampate, esplosioni, fumo e incendi della vista 3D, tutti generati al momento (nessuna immagine).
## Luci morbide, niente bianchi bruciati. Le particelle sono calcolate dalla CPU: vanno anche nel browser.

var _attivi: Array = []
var _t := 0.0
var _tex_morbida: Texture2D

func _ready() -> void:
	_tex_morbida = _sfumato()

func fermo() -> bool:
	return _attivi.is_empty()

func pulisci() -> void:
	for c in get_children():
		c.queue_free()
	_attivi = []

## uno sparo: vampata, una o più scie, polvere all'arrivo. modo: colpo, raffica, cannone
func sparo(p0: Vector3, p1: Vector3, modo: String) -> void:
	var grosso := modo == "cannone"
	var luce := _luce(p0, Color(1.0, 0.72, 0.38), 0.9 if grosso else 0.5, 1.6 if grosso else 0.9)
	_attivi.append({"nodo": luce, "t0": _t, "dur": 0.3 if grosso else 0.5, "tipo": "vampa", "e0": luce.light_energy, "raffica": modo == "raffica"})
	var fumo := Node3D.new()
	fumo.position = p0
	fumo.add_child(_particelle_fumo(0.34 if grosso else 0.13, false))
	fumo.add_child(_particelle_scoppio(0.35 if grosso else 0.15))
	add_child(fumo)
	_attivi.append({"nodo": fumo, "t0": _t, "dur": 2.6, "tipo": "resto"})
	for i in {"cannone": 1, "raffica": 9}.get(modo, 3):
		var tr := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02 if grosso else 0.008
		cm.bottom_radius = cm.top_radius
		cm.height = 0.24
		cm.radial_segments = 4
		cm.rings = 1
		tr.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.62, 0.3) if grosso else Color(1.0, 0.85, 0.45)
		tr.material_override = mat
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr.visible = false
		add_child(tr)
		var dev := Vector3(randf_range(-0.12, 0.12), randf_range(-0.05, 0.08), randf_range(-0.12, 0.12)) if i > 0 else Vector3.ZERO
		_attivi.append({"nodo": tr, "t0": _t + i * (0.07 if modo == "raffica" else 0.13), "dur": clampf(p0.distance_to(p1) * 0.07, 0.1, 0.45), "tipo": "tracciante", "p0": p0, "p1": p1 + dev, "pesante": grosso})

func impatto(p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	n.add_child(_particelle_impatto(true))
	n.add_child(_particelle_scoppio(0.3))
	add_child(n)
	_attivi.append({"nodo": n, "t0": _t, "dur": 1.6, "tipo": "resto"})

func esplosione(p: Vector3, s := 1.0) -> void:
	var n := Node3D.new()
	n.position = p + Vector3(0, 0.05, 0)
	add_child(n)
	var l := _luce(Vector3(0, 0.35, 0), Color(1.0, 0.62, 0.3), 0.8 * s, 2.2 * s, n)
	n.add_child(_particelle_scoppio(0.75 * s))
	n.add_child(_particelle_detriti(0.8 * s))
	n.add_child(_particelle_fumo(0.62 * s, false))
	n.add_child(_particelle_onda(s))
	_attivi.append({"nodo": n, "t0": _t, "dur": 4.0, "tipo": "esplosione", "luce": l, "e0": l.light_energy})

## fuoco e fumo che restano (relitti, strutture distrutte)
func incendio(p: Vector3, fiamme := true) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.add_child(_particelle_fumo(0.55, true))
	if fiamme:
		n.add_child(_particelle_fiamme(0.55))
		n.set_meta("luce", _luce(Vector3(0, 0.25, 0), Color(1.0, 0.55, 0.22), 0.45, 1.4, n))
	add_child(n)
	return n

func _luce(p: Vector3, c: Color, e: float, r: float, dove: Node3D = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	l.position = p
	(dove if dove else self).add_child(l)
	return l

func _process(d: float) -> void:
	_t += d
	for c in get_children():
		if c.has_meta("luce"):
			(c.get_meta("luce") as OmniLight3D).light_energy = 0.4 + 0.1 * sin(_t * 13.0 + c.position.x * 3.0) + 0.06 * sin(_t * 31.0)
	for e in _attivi.duplicate():
		var nodo: Node3D = e["nodo"]
		if not is_instance_valid(nodo):
			_attivi.erase(e)
			continue
		var k: float = (_t - e["t0"]) / e["dur"]
		if k < 0.0:
			continue
		match e["tipo"]:
			"vampa":
				var a := maxf(0.0, 1.0 - k)
				if e.get("raffica", false):
					a *= 0.35 + 0.65 * float(int(_t * 28.0) % 2)
				(nodo as OmniLight3D).light_energy = e["e0"] * a
			"tracciante":
				nodo.visible = k <= 1.0
				var p0: Vector3 = e["p0"]
				var p1: Vector3 = e["p1"]
				if k <= 1.0 and p0.distance_to(p1) > 0.02:
					nodo.position = p0.lerp(p1, k)
					var dir := (p1 - p0).normalized()
					nodo.quaternion = Quaternion(Vector3.UP, dir) if absf(dir.y) < 0.999 else Quaternion.IDENTITY
				elif k > 1.0:
					var sb := Node3D.new()
					sb.position = p1
					sb.add_child(_particelle_impatto(e["pesante"]))
					add_child(sb)
					_attivi.append({"nodo": sb, "t0": _t, "dur": 1.5, "tipo": "resto"})
			"esplosione":
				if is_instance_valid(e["luce"]):
					(e["luce"] as OmniLight3D).light_energy = e["e0"] * maxf(0.0, 1.0 - k * 5.0)
		if k > 1.0:
			nodo.queue_free()
			_attivi.erase(e)

## polvere che corre a terra attorno allo scoppio
func _particelle_onda(scala: float) -> CPUParticles3D:
	var c := _base(26, 0.9, true)
	c.mesh = _quad(0.3 * scala, false)
	c.direction = Vector3(1, 0.05, 0)
	c.spread = 180.0
	c.flatness = 0.95
	c.gravity = Vector3.ZERO
	c.initial_velocity_min = 0.7 * scala
	c.initial_velocity_max = 1.2 * scala
	c.damping_min = 1.2
	c.damping_max = 1.6
	c.color_ramp = _rampa([Color(0.6, 0.52, 0.4, 0.0), Color(0.58, 0.5, 0.4, 0.45), Color(0.55, 0.5, 0.42, 0.0)])
	return c

# ------------------------------------------------------------------ particelle (CPU: vanno anche in GL Compatibility)
func _sfumato() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t

func _mat_particella(additivo: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additivo else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex_morbida
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func _quad(lato: float, additivo: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(lato, lato)
	q.material = _mat_particella(additivo)
	return q

func _rampa(colori: Array) -> Gradient:
	var g := Gradient.new()
	var off := PackedFloat32Array()
	var col := PackedColorArray()
	for i in colori.size():
		off.append(float(i) / float(colori.size() - 1))
		col.append(colori[i])
	g.offsets = off
	g.colors = col
	return g

func _base(n: int, vita: float, uno_solo: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = vita
	c.one_shot = uno_solo
	c.explosiveness = 1.0 if uno_solo else 0.0
	c.emitting = true
	c.local_coords = false
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c

func _particelle_fumo(scala: float, continuo: bool) -> CPUParticles3D:
	var c := _base(28 if continuo else 18, 3.2 if continuo else 2.4, not continuo)
	c.mesh = _quad(0.62 * scala, false)
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.08 * scala
	c.direction = Vector3(0.15, 1, 0)
	c.spread = 18.0
	c.gravity = Vector3(0.05, 0.12, 0)
	c.initial_velocity_min = 0.18 * scala
	c.initial_velocity_max = 0.35 * scala
	c.scale_amount_min = 0.8
	c.scale_amount_max = 1.6
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.5))
	curva.add_point(Vector2(1, 2.4))
	c.scale_amount_curve = curva
	c.color_ramp = _rampa([Color(0.33, 0.31, 0.29, 0.0), Color(0.30, 0.29, 0.28, 0.55), Color(0.42, 0.42, 0.42, 0.3), Color(0.5, 0.5, 0.5, 0.0)])
	return c

func _particelle_fiamme(scala: float) -> CPUParticles3D:
	var c := _base(40, 0.8, false)
	c.mesh = _quad(0.42 * scala, true)
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.1 * scala
	c.direction = Vector3(0, 1, 0)
	c.spread = 12.0
	c.gravity = Vector3(0, 0.5, 0)
	c.initial_velocity_min = 0.15
	c.initial_velocity_max = 0.4
	c.color_ramp = _rampa([Color(1.0, 0.85, 0.45, 0.0), Color(1.0, 0.62, 0.22, 0.8), Color(0.85, 0.28, 0.08, 0.5), Color(0.2, 0.1, 0.05, 0.0)])
	return c

func _particelle_scoppio(scala: float) -> CPUParticles3D:
	var c := _base(40, 0.55, true)
	c.mesh = _quad(0.55 * scala, true)
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.05
	c.direction = Vector3(0, 1, 0)
	c.spread = 80.0
	c.gravity = Vector3(0, 0.3, 0)
	c.initial_velocity_min = 0.8 * scala
	c.initial_velocity_max = 2.0 * scala
	c.damping_min = 2.0
	c.damping_max = 3.0
	c.color_ramp = _rampa([Color(1.0, 0.9, 0.6, 0.95), Color(1.0, 0.55, 0.18, 0.8), Color(0.45, 0.18, 0.06, 0.4), Color(0.1, 0.08, 0.06, 0.0)])
	return c

func _particelle_detriti(scala: float) -> CPUParticles3D:
	var c := _base(22, 1.1, true)
	var b := BoxMesh.new()
	b.size = Vector3(0.025, 0.025, 0.025) * scala
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.22, 0.18)
	b.material = m
	c.mesh = b
	c.direction = Vector3(0, 1, 0)
	c.spread = 55.0
	c.gravity = Vector3(0, -6.0, 0)
	c.initial_velocity_min = 1.2 * scala
	c.initial_velocity_max = 2.4 * scala
	c.angular_velocity_min = -400.0
	c.angular_velocity_max = 400.0
	return c

func _particelle_impatto(pesante: bool) -> CPUParticles3D:
	var c := _base(10 if not pesante else 18, 0.8, true)
	c.mesh = _quad(0.16 if not pesante else 0.32, false)
	c.direction = Vector3(0, 1, 0)
	c.spread = 60.0
	c.gravity = Vector3(0, -0.6, 0)
	c.initial_velocity_min = 0.3
	c.initial_velocity_max = 0.7
	c.color_ramp = _rampa([Color(0.55, 0.48, 0.38, 0.7), Color(0.5, 0.45, 0.4, 0.0)])
	return c
