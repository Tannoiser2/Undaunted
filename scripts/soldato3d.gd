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
		_scene[lato_] = load(DIR + ("fante_americano.fbx" if lato_ in ["us", "lr", "su"] else "fante_tedesco.fbx"))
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
	var mesh := _mesh_arma(nome_arma) if nome_arma != "" else null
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
