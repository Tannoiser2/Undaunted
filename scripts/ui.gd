class_name UI
extends RefCounted
## Mattoncini dell'interfaccia: tutto ha posizione e misura precise, così nessun testo si schiaccia o si sovrappone.
## Lo stile richiama i libretti del gioco: carta color crema, fasce a tinta piena, titoli da stampino militare.

static var stencil: Font
static var macchina: Font
static var testo_f: Font
static var forte: Font

static var tema := "normandia"
const COL := {
	"normandia": {"fondo": Color(0.155, 0.175, 0.12), "fascia": Color(0.24, 0.42, 0.41), "carta": Color(0.955, 0.935, 0.875), "carta2": Color(0.89, 0.865, 0.79),
		"inch": Color(0.13, 0.15, 0.11), "acc": Color(0.12, 0.43, 0.23), "acc2": Color(0.78, 0.3, 0.2), "chiaro": Color(0.96, 0.95, 0.9), "tenue": Color(0.4, 0.41, 0.34)},
	"africa": {"fondo": Color(0.27, 0.19, 0.115), "fascia": Color(0.245, 0.15, 0.085), "carta": Color(0.965, 0.93, 0.85), "carta2": Color(0.905, 0.85, 0.74),
		"inch": Color(0.17, 0.11, 0.065), "acc": Color(0.6, 0.42, 0.07), "acc2": Color(0.72, 0.26, 0.13), "chiaro": Color(0.98, 0.95, 0.88), "tenue": Color(0.47, 0.38, 0.27)},
	"callisto": {"fondo": Color(0.07, 0.1, 0.125), "fascia": Color(0.06, 0.32, 0.38), "carta": Color(0.9, 0.95, 0.96), "carta2": Color(0.79, 0.87, 0.9),
		"inch": Color(0.06, 0.1, 0.13), "acc": Color(0.0, 0.55, 0.65), "acc2": Color(0.93, 0.66, 0.05), "chiaro": Color(0.9, 0.97, 1.0), "tenue": Color(0.34, 0.45, 0.5)},
	"stalingrado": {"fondo": Color(0.13, 0.135, 0.14), "fascia": Color(0.27, 0.29, 0.3), "carta": Color(0.94, 0.935, 0.92), "carta2": Color(0.86, 0.855, 0.84),
		"inch": Color(0.12, 0.12, 0.13), "acc": Color(0.62, 0.13, 0.14), "acc2": Color(0.18, 0.47, 0.45), "chiaro": Color(0.95, 0.95, 0.94), "tenue": Color(0.4, 0.41, 0.42)}}
const FAZ := {"us": Color(0.12, 0.43, 0.23), "ge": Color(0.07, 0.38, 0.42), "lr": Color(0.62, 0.45, 0.09), "it": Color(0.27, 0.165, 0.095),
	"br": Color(0.83, 0.6, 0.02), "lf": Color(0.0, 0.58, 0.68), "su": Color(0.62, 0.13, 0.14), "de": Color(0.18, 0.47, 0.45)}

static func c(n: String) -> Color:
	return COL[tema][n]

static func prepara() -> void:
	stencil = load("res://assets/font/SairaStencilOne-Regular.ttf")
	macchina = load("res://assets/font/Cutive-Regular.ttf")
	testo_f = load("res://assets/font/SairaCondensed-Medium.ttf")
	forte = load("res://assets/font/SairaCondensed-SemiBold.ttf")

static func riq(col: Color, bordo := Color.TRANSPARENT, sp := 0, raggio := 4, ombra := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = bordo
	s.set_border_width_all(sp)
	s.set_corner_radius_all(raggio)
	if ombra > 0:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = ombra
		s.shadow_offset = Vector2(0, ombra * 0.4)
	return s

static func metti(p: Node, n: Control, r: Rect2) -> Control:
	n.position = r.position
	n.custom_minimum_size = r.size
	n.size = r.size
	p.add_child(n)
	return n

static func pannello(p: Node, r: Rect2, col: Color, bordo := Color.TRANSPARENT, sp := 0, raggio := 4, ombra := 0) -> Panel:
	var n := Panel.new()
	n.add_theme_stylebox_override("panel", riq(col, bordo, sp, raggio, ombra))
	n.mouse_filter = Control.MOUSE_FILTER_STOP
	metti(p, n, r)
	return n

static func scritta(p: Node, r: Rect2, s: String, corpo: int, col: Color, f: Font = null, al := HORIZONTAL_ALIGNMENT_LEFT, vert := VERTICAL_ALIGNMENT_CENTER, a_capo := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", f if f else testo_f)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = al
	l.vertical_alignment = vert
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = not a_capo
	if a_capo:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# il corpo si riduce finché il testo entra nel suo riquadro
	var ff: Font = f if f else testo_f
	var k := corpo
	while k > 11:
		if a_capo:
			if alto(ff, s, r.size.x, k) <= r.size.y + 2:
				break
		elif ff.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x <= r.size.x:
			break
		k -= 1
	l.add_theme_font_size_override("font_size", k)
	l.add_theme_constant_override("line_spacing", -int(k * stretta(ff)))
	metti(p, l, r)
	return l

## l'interlinea di questi font è molto larga: la si stringe
static func stretta(f: Font) -> float:
	return 0.08 if f == macchina else 0.36
static func alto(f: Font, s: String, w: float, k: int) -> float:
	var h := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, k).y
	var riga := f.get_height(k)
	var n := maxi(1, roundi(h / riga))
	return n * riga - (n - 1) * int(k * stretta(f))

static func bottone(p: Node, r: Rect2, s: String, cb: Callable, tipo := "", corpo := 24, attivo := true) -> Button:
	var b := Button.new()
	b.text = s
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	var f := stencil
	var k := corpo
	while k > 12 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > r.size.x - 18:
		k -= 1
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", k)
	var base := c("carta2")
	var ink := c("inch")
	match tipo:
		"forte":
			base = c("acc")
			ink = c("chiaro")
		"rosso":
			base = c("acc2")
			ink = c("chiaro")
		"scuro":
			base = c("fascia")
			ink = c("chiaro")
	var bordo := base.darkened(0.45)
	b.add_theme_stylebox_override("normal", riq(base, bordo, 2, 5, 3))
	b.add_theme_stylebox_override("hover", riq(base.lightened(0.12), bordo, 2, 5, 4))
	b.add_theme_stylebox_override("pressed", riq(base.darkened(0.15), bordo, 2, 5, 0))
	b.add_theme_stylebox_override("disabled", riq(Color(base, 0.45), Color(bordo, 0.4), 2, 5, 0))
	for q in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(q, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.45))
	b.disabled = not attivo
	b.pressed.connect(cb)
	metti(p, b, r)
	return b

static var _tex := {}
static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var q := "res://assets/" + n + ".webp"
		_tex[n] = load(q) if ResourceLoader.exists(q) else null
	return _tex[n]

static func figura(p: Node, r: Rect2, n: String, mod := Color.WHITE, copri := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(n)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if copri else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.modulate = mod
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if copri:
		t.clip_contents = true
	metti(p, t, r)
	return t

## zona invisibile che si può toccare
static func zona(p: Node, r: Rect2, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for q in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(q, StyleBoxEmpty.new())
	b.pressed.connect(cb)
	metti(p, b, r)
	return b

## foglio di carta con la fascia del titolo
static func foglio(p: Node, r: Rect2, titolo: String, col := Color.TRANSPARENT) -> Panel:
	var n := pannello(p, r, c("carta"), c("inch"), 2, 4, 14)
	var f := pannello(n, Rect2(0, 0, r.size.x, 52), col if col.a > 0 else c("fascia"), Color.TRANSPARENT, 0, 2)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scritta(n, Rect2(20, 4, r.size.x - 40, 44), titolo.to_upper(), 30, c("chiaro"), stencil, HORIZONTAL_ALIGNMENT_CENTER)
	return n
