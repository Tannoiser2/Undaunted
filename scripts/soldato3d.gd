class_name Soldato3D
extends Node3D
## Soldato animato della vista 3D: personaggio Mixamo con scheletro, animazioni condivise
## (assets/tre_d/soldati/animazioni.res), lo stesso di Ambush, e arma impugnata.
## La figura la sposta e la gira mappa3d.gd; qui si sceglie solo l’animazione:
## posture e passaggi tra le posture, movimento, tiro, lancio, colpo, morte.

const DIR := "res://assets/tre_d/soldati/"
const ALTEZZA := 0.5   # altezza in piedi, come le vecchie miniature (prima di SCALA_FIGURE)
const STATURA := 1.8   # metri reali del soldato: le armi si scalano in proporzione

## arma -> [lunghezza in metri, posizione della mano destra dal calcio (frazione della lunghezza)]
const ARMI := {
	"garand": [1.10, 0.30], "carabina": [0.90, 0.30], "bar": [1.21, 0.30], "kar98k": [1.11, 0.30],
	"mp40": [0.83, 0.42], "bazooka": [1.37, 0.45], "mg": [1.22, 0.33],
	# Callisto: armi di fantascienza costruite qui (vedi _arma_cal)
	"cal_fucile": [0.95, 0.36], "cal_corto": [0.75, 0.42], "cal_chiodi": [0.9, 0.4], "cal_pesante": [1.2, 0.36],
	"cal_scanner": [0.62, 0.45], "cal_cecchino": [1.35, 0.3],
}

## passaggi da una postura all’altra
const PASSAGGI := {
	"piedi>acc": ["piedi_acc"], "acc>piedi": ["acc_piedi"], "acc>prono": ["acc_prono"], "prono>acc": ["prono_acc"],
	"piedi>prono": ["piedi_acc", "acc_prono"], "prono>piedi": ["prono_acc", "acc_piedi"],
}
const FERMO := {"piedi": "fermo", "acc": "acc", "prono": "prono"}
const MORTI := ["morte_fronte", "morte_testa", "morte_destra", "morte"]

static var _scene: Dictionary = {}
static var _libreria: AnimationLibrary
static var _mesh_armi: Dictionary = {}

static var _tinte := {}       # divisa di ogni parte

var lato := "us"
var nome_arma := ""
var sk: Skeleton3D
var ap: AnimationPlayer
var corpo: MeshInstance3D
var arma: Node3D
var _arma_mi: MeshInstance3D
var _md := -1
var _ms := -1
var _rel := Transform3D()     # arma rispetto alla mano destra
var _rel_s := Transform3D()   # arma rispetto alla mano sinistra
var _rel_ok := false
var _presa := "due"            # due mani, solo destra o solo sinistra (lancio)
var postura := ""              # postura mostrata
var _coda: Array = []          # animazioni da fare in fila (passaggi di postura)
var _evento := ""              # animazione singola in corso (tiro, lancio, colpo)
var _a_terra := false
var _ultimo := {"sparo": -1.0, "lancio": -1.0, "colpo": -1.0}
var velocita := 1.0
var storia: Array = []   # ultime animazioni avviate (per i test)
var rinculo_procedurale := false   # da accovacciati il tiro non ha un’animazione: la figura arretra un attimo

static func libreria() -> AnimationLibrary:
	if _libreria == null:
		_libreria = load(DIR + "animazioni.res")
	return _libreria

static func _scena(lato_: String) -> PackedScene:
	if not _scene.has(lato_):
		_scene[lato_] = load(DIR + ("fante_americano.fbx" if lato_ in ["us", "lr", "su", "br", "civ"] else "fante_tedesco.fbx"))
	return _scene[lato_]

static func _mesh_arma(nome: String) -> Mesh:
	var file := {"carabina": "garand"}.get(nome, nome) as String
	if not _mesh_armi.has(file):
		_mesh_armi[file] = load("res://assets/tre_d/armi/%s.obj" % file) if ResourceLoader.exists("res://assets/tre_d/armi/%s.obj" % file) else null
	return _mesh_armi[file]

func prepara(lato_: String, arma_: String) -> void:
	lato = lato_
	nome_arma = arma_
	var sc: Node3D = _scena(lato).instantiate()
	add_child(sc)
	sk = sc.find_children("*", "Skeleton3D", true, false)[0]
	ap = sc.find_children("*", "AnimationPlayer", true, false)[0]
	corpo = sc.find_children("*", "MeshInstance3D", true, false)[0]
	if not _tinte.has(lato):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + lato + ".webp")
		m.roughness = 0.9
		_tinte[lato] = m
	corpo.material_override = _tinte[lato]
	sc.scale = Vector3.ONE * (ALTEZZA / corpo.get_aabb().size.y)
	ap.add_animation_library("s", libreria())
	ap.animation_finished.connect(_finita)
	_md = sk.find_bone("mixamorig_RightHand")
	_ms = sk.find_bone("mixamorig_LeftHand")
	arma = Node3D.new()
	add_child(arma)
	var mesh := (_arma_cal(nome_arma, lato) if nome_arma.begins_with("cal_") else _mesh_arma(nome_arma)) if nome_arma != "" else null
	if lato in ["br", "lf"]:
		_corazza()
	if mesh != null:
		_arma_mi = MeshInstance3D.new()
		_arma_mi.mesh = mesh
		var a := mesh.get_aabb()
		var dati: Array = ARMI.get(nome_arma, [1.1, 0.3])
		var k: float = float(dati[0]) * ALTEZZA / STATURA / a.size.x
		# l’impugnatura nell’origine, la canna verso −Z (le armi sono salvate col calcio verso +X)
		var presa := a.end.x - a.size.x * float(dati[1])
		_arma_mi.transform = Transform3D(Basis(Vector3.UP, -PI / 2) * Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) \
			* Transform3D(Basis(), Vector3(-presa, -a.get_center().y, -a.get_center().z))
		arma.add_child(_arma_mi)
		if nome_arma.begins_with("cal_"):
			_arma_mi.material_override = _mat_vertici()

# ---------------------------------------------------------------------------- Callisto
static var _armi_cal := {}
static var _mat_v: StandardMaterial3D
static func _mat_vertici() -> StandardMaterial3D:
	if _mat_v == null:
		_mat_v = StandardMaterial3D.new()
		_mat_v.vertex_color_use_as_albedo = true
		_mat_v.roughness = 0.6
		_mat_v.metallic = 0.3
	return _mat_v

static func _cubo(st: SurfaceTool, a: Vector3, b: Vector3, c: Color) -> void:
	var v := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z),
		Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	for f in [[0, 3, 2, 1, Vector3.BACK * -1], [4, 5, 6, 7, Vector3.BACK], [0, 4, 7, 3, Vector3.LEFT], [1, 2, 6, 5, Vector3.RIGHT], [3, 7, 6, 2, Vector3.UP], [0, 1, 5, 4, Vector3.DOWN]]:
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(c)
			st.set_normal(f[4])
			st.add_vertex(v[f[i]])

## arma di fantascienza col calcio verso +X, come i modelli salvati: corpo squadrato, canna, caricatore, mirino e una striscia di colore
static func _arma_cal(nome: String, lato_: String) -> Mesh:
	var k := nome + lato_
	if _armi_cal.has(k):
		return _armi_cal[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scuro := Color(0.16, 0.17, 0.18)
	var grigio := Color(0.42, 0.44, 0.45)
	var tinta := Color(0.85, 0.5, 0.12) if lato_ == "br" else Color(0.3, 0.78, 0.86)
	match nome:
		"cal_chiodi":
			_cubo(st, Vector3(-0.2, -0.07, -0.045), Vector3(0.3, 0.07, 0.045), grigio)
			_cubo(st, Vector3(-0.5, -0.03, -0.03), Vector3(-0.2, 0.03, 0.03), scuro)
			_cubo(st, Vector3(-0.08, -0.2, -0.06), Vector3(0.1, -0.06, 0.06), tinta)
			_cubo(st, Vector3(0.3, -0.06, -0.03), Vector3(0.5, 0.04, 0.03), scuro)
		"cal_pesante":
			_cubo(st, Vector3(-0.25, -0.09, -0.06), Vector3(0.3, 0.09, 0.06), grigio)
			_cubo(st, Vector3(-0.5, -0.045, -0.045), Vector3(-0.25, 0.045, 0.045), scuro)
			_cubo(st, Vector3(-0.2, 0.09, -0.04), Vector3(0.15, 0.13, 0.04), scuro)
			_cubo(st, Vector3(0.0, -0.2, -0.05), Vector3(0.14, -0.09, 0.05), scuro)
			_cubo(st, Vector3(-0.24, -0.02, 0.06), Vector3(0.28, 0.03, 0.068), tinta)
			_cubo(st, Vector3(0.3, -0.07, -0.035), Vector3(0.5, 0.05, 0.035), scuro)
		"cal_scanner":
			_cubo(st, Vector3(-0.3, -0.07, -0.08), Vector3(0.25, 0.07, 0.08), grigio)
			_cubo(st, Vector3(-0.5, -0.12, -0.12), Vector3(-0.3, 0.12, 0.12), scuro)
			_cubo(st, Vector3(-0.49, -0.08, -0.08), Vector3(-0.47, 0.08, 0.08), tinta)
			_cubo(st, Vector3(0.25, -0.05, -0.04), Vector3(0.5, 0.03, 0.04), scuro)
		"cal_cecchino":
			_cubo(st, Vector3(-0.1, -0.05, -0.035), Vector3(0.3, 0.05, 0.035), grigio)
			_cubo(st, Vector3(-0.5, -0.018, -0.018), Vector3(-0.1, 0.018, 0.018), scuro)
			_cubo(st, Vector3(-0.08, 0.05, -0.03), Vector3(0.18, 0.1, 0.03), scuro)
			_cubo(st, Vector3(-0.09, 0.06, -0.031), Vector3(-0.07, 0.09, 0.031), tinta)
			_cubo(st, Vector3(0.3, -0.07, -0.028), Vector3(0.5, 0.04, 0.028), scuro)
		_:
			_cubo(st, Vector3(-0.15, -0.06, -0.04), Vector3(0.32, 0.06, 0.04), grigio)
			_cubo(st, Vector3(-0.5, -0.022, -0.022), Vector3(-0.15, 0.022, 0.022), scuro)
			_cubo(st, Vector3(0.0, -0.17, -0.03), Vector3(0.1, -0.06, 0.03), scuro)
			_cubo(st, Vector3(-0.1, 0.06, -0.025), Vector3(0.2, 0.095, 0.025), scuro)
			_cubo(st, Vector3(-0.14, -0.01, 0.04), Vector3(0.3, 0.02, 0.046), tinta)
			_cubo(st, Vector3(0.32, -0.08, -0.03), Vector3(0.5, 0.03, 0.03), scuro)
	_armi_cal[k] = st.commit()
	return _armi_cal[k]

## corazza di Callisto attaccata alle ossa: casco (elmetto da minatore con lampada per i Breakers, casco chiuso con
## visiera luminosa per la LFA), zaino e spallacci
func _corazza() -> void:
	var ks: float = global_transform.basis.get_scale().x / maxf(sk.global_transform.basis.get_scale().x, 0.00001)
	var br := lato == "br"
	var tinta := Color(0.78, 0.46, 0.12) if br else Color(0.2, 0.24, 0.3)
	var luce := Color(1.0, 0.85, 0.45) if br else Color(0.35, 0.9, 1.0)
	var pezzo := func(osso: String) -> Node3D:
		var i := sk.find_bone("mixamorig_" + osso)
		if i < 0:
			return null
		var ba := BoneAttachment3D.new()
		ba.bone_idx = i
		sk.add_child(ba)
		var h := Node3D.new()
		h.scale = Vector3.ONE * ks
		ba.add_child(h)
		return h
	var mat := func(c: Color, emette := false) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.55
		m.metallic = 0.25
		if emette:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 1.2
		return m
	var mesh := func(dove: Node3D, me: Mesh, p: Vector3, m: Material, sc := Vector3.ONE) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.material_override = m
		mi.position = p
		mi.scale = sc
		dove.add_child(mi)
	var testa: Node3D = pezzo.call("Head")
	if testa:
		var sf := SphereMesh.new()
		sf.radius = 0.036 if br else 0.038
		sf.height = sf.radius * (1.3 if br else 2.0)
		sf.is_hemisphere = br
		mesh.call(testa, sf, Vector3(0, 0.045 if br else 0.032, 0.0), mat.call(tinta))
		var vis := BoxMesh.new()
		if br:
			vis.size = Vector3(0.016, 0.012, 0.01)
			mesh.call(testa, vis, Vector3(0, 0.058, 0.034), mat.call(luce, true))
			var tesa := CylinderMesh.new()
			tesa.top_radius = 0.044
			tesa.bottom_radius = 0.044
			tesa.height = 0.004
			mesh.call(testa, tesa, Vector3(0, 0.045, 0.004), mat.call(tinta.darkened(0.2)))
		else:
			vis.size = Vector3(0.05, 0.016, 0.014)
			mesh.call(testa, vis, Vector3(0, 0.036, 0.032), mat.call(luce, true))
	var schiena: Node3D = pezzo.call("Spine2")
	if schiena:
		var z := BoxMesh.new()
		z.size = Vector3(0.07, 0.08, 0.035) if br else Vector3(0.075, 0.07, 0.03)
		mesh.call(schiena, z, Vector3(0, 0.02, -0.05), mat.call(Color(0.3, 0.3, 0.28) if br else tinta.darkened(0.2)))
		if br:
			var c := CylinderMesh.new()
			c.top_radius = 0.013
			c.bottom_radius = 0.013
			c.height = 0.08
			mesh.call(schiena, c, Vector3(0.022, 0.03, -0.07), mat.call(Color(0.75, 0.62, 0.2)))
			mesh.call(schiena, c, Vector3(-0.022, 0.03, -0.07), mat.call(Color(0.75, 0.62, 0.2)))
		else:
			var pt := BoxMesh.new()
			pt.size = Vector3(0.08, 0.06, 0.02)
			mesh.call(schiena, pt, Vector3(0, 0.02, 0.04), mat.call(tinta))
			var st := BoxMesh.new()
			st.size = Vector3(0.05, 0.006, 0.004)
			mesh.call(schiena, st, Vector3(0, 0.035, 0.051), mat.call(luce, true))
	for osso in ["LeftArm", "RightArm"]:
		var sp: Node3D = pezzo.call(osso)
		if sp:
			var b := BoxMesh.new()
			b.size = Vector3(0.034, 0.03, 0.034) if not br else Vector3(0.026, 0.022, 0.026)
			mesh.call(sp, b, Vector3(0, 0.012, 0), mat.call(tinta if not br else Color(0.36, 0.34, 0.3)))

func trasparenza(v: float) -> void:
	corpo.transparency = v
	if _arma_mi != null:
		_arma_mi.transparency = v

func _suona(nome: String, fusione := 0.2, vel := 1.0) -> void:
	ap.play("s/" + nome, fusione, vel * velocita)
	storia.append(nome)
	if storia.size() > 30:
		storia.pop_front()

## Stato voluto, chiamato a ogni fotogramma da mappa3d:
## postura (piedi, acc, prono), morto, incapacitato, muove ("", "cammina", "corre") col suo passo, seduto, resa, sparo/lancio/colpo (istante), alle_spalle, nuovo.
func aggiorna(st: Dictionary) -> void:
	velocita = float(st.get("velocita", 1.0))
	var nuovo: bool = st.get("nuovo", false)
	# a terra: morto o incapacitato
	if st.get("morto", false) or st.get("incapacitato", false):
		if not _a_terra:
			_a_terra = true
			_coda.clear()
			_evento = ""
			_presa = "destra"
			var nome := "agonia" if st.get("incapacitato", false) else ""
			if nome == "":
				if postura == "prono":
					nome = "morte_testa"
				elif postura == "acc":
					nome = "morte_acc"
				elif st.get("alle_spalle", false):
					nome = "morte_schiena"
				else:
					nome = MORTI[absi(hash(str(get_parent().name))) % MORTI.size()]
			_suona(nome, 0.0 if nuovo else 0.15)
			if nuovo:
				ap.seek(ap.current_animation_length, true)
		return
	if _a_terra:
		# rimesso in piedi (rivedere una sequenza, caricare una partita)
		_a_terra = false
		postura = ""
		_presa = "due"
	if st.get("seduto", false):
		if ap.current_animation != "s/seduto":
			_suona("seduto", 0.0 if nuovo else 0.2)
		postura = "acc"
		return
	# in marcia: si passa subito al passo o alla corsa, al ritmo dello spostamento, qualunque cosa stesse facendo
	var marcia: String = st.get("muove", "")
	if marcia != "":
		postura = "piedi"
		_coda.clear()
		_evento = ""
		_presa = "due"
		if ap.current_animation != "s/" + marcia:
			_suona(marcia, 0.0 if nuovo else 0.18)
		ap.speed_scale = clampf(float(st.get("passo", 1.0)), 0.35, 2.0)
		return
	ap.speed_scale = 1.0
	var voluta: String = st.get("postura", "piedi")
	if postura == "" or nuovo:
		postura = voluta
		_coda.clear()
		_suona(FERMO[voluta], 0.0)
	elif voluta != postura:
		var passi: Array = PASSAGGI.get(postura + ">" + voluta, [])
		postura = voluta
		_evento = ""
		_coda = passi.duplicate()
		if _coda.is_empty():
			_suona(FERMO[voluta])
		else:
			_suona(_coda.pop_front(), 0.15, 1.6)
		return
	if not _coda.is_empty() or ap.current_animation in ["s/piedi_acc", "s/acc_piedi", "s/acc_prono", "s/prono_acc"]:
		return
	# eventi: sparo, lancio, colpo (solo se nuovi rispetto all’ultimo visto)
	rinculo_procedurale = false
	for ev in ["sparo", "lancio", "colpo"]:
		var t := float(st.get(ev, -1.0))
		if t > float(_ultimo[ev]):
			_ultimo[ev] = t
			if nuovo or float(st.get("ora", 0.0)) - t > 1.5:
				continue
			var nome := ""
			match ev:
				"sparo":
					nome = {"piedi": "spara", "prono": "prono_spara"}.get(postura, "")
					rinculo_procedurale = nome == ""
				"lancio":
					nome = "granata" if postura != "prono" else ""
				"colpo":
					nome = "colpito" if postura == "piedi" else ""
			if nome != "":
				_evento = nome
				_presa = "sinistra" if nome == "granata" else "due"
				_suona(nome, 0.1, 1.3 if nome == "granata" else 1.0)
				return
	if _evento != "":
		return
	var base: String = FERMO[postura]
	if st.get("resa", false):
		base = "riposo"
	if ap.current_animation != "s/" + base:
		_suona(base, 0.25)

func _finita(nome: StringName) -> void:
	if _a_terra:
		return
	if not _coda.is_empty():
		_suona(_coda.pop_front(), 0.1, 1.6)
		return
	_evento = ""
	_presa = "due"
	if postura != "":
		_suona(FERMO[postura], 0.25)

func _mano(b: int) -> Transform3D:
	return sk.global_transform * sk.get_bone_global_pose(b)

## L’arma segue le mani: impugnatura nella destra, canna verso la sinistra. Quando le mani si separano
## (lancio, caduta) resta attaccata a una mano sola con l’ultima posizione relativa.
func _process(_d: float) -> void:
	if sk == null or _arma_mi == null:
		return
	var d := _mano(_md)
	var s := _mano(_ms)
	var scala := global_transform.basis.get_scale().x
	var soglia := ALTEZZA * scala * 0.08
	if _presa == "due" and d.origin.distance_to(s.origin) > soglia:
		var avanti := (s.origin - d.origin).normalized()
		var su := Vector3.UP - avanti * Vector3.UP.dot(avanti)
		if su.length() < 0.05:
			su = d.basis.y
		su = su.normalized()
		arma.global_transform = Transform3D(Basis(su.cross(-avanti).normalized(), su, -avanti).scaled(Vector3.ONE * scala), d.origin)
		_rel = d.affine_inverse() * arma.global_transform
		_rel_s = s.affine_inverse() * arma.global_transform
		_rel_ok = true
		return
	if not _rel_ok:
		# mai impugnata a due mani (caricato già a terra): l’arma segue l’osso della mano, a grandezza giusta
		arma.global_transform = Transform3D(d.basis.orthonormalized().scaled(Vector3.ONE * scala), d.origin)
		_rel = d.affine_inverse() * arma.global_transform
		_rel_s = s.affine_inverse() * arma.global_transform
		_rel_ok = true
	if _presa == "sinistra":
		arma.global_transform = s * _rel_s
	else:
		arma.global_transform = d * _rel
