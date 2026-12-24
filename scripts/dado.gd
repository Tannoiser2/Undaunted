class_name Dado
extends Control
## Un dado a dieci facce, visto di fronte.
var valore := 0
var bene := false
func _draw() -> void:
	var w := size.x
	var h := size.y
	var base := Color(0.93, 0.9, 0.82) if bene else Color(0.55, 0.52, 0.47)
	var p := PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w * 0.97, h * 0.38), Vector2(w * 0.97, h * 0.6), Vector2(w * 0.5, h), Vector2(w * 0.03, h * 0.6), Vector2(w * 0.03, h * 0.38)])
	draw_colored_polygon(p, base.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w * 0.84, h * 0.56), Vector2(w * 0.5, h * 0.72), Vector2(w * 0.16, h * 0.56)]), base)
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w * 0.97, h * 0.38), Vector2(w * 0.84, h * 0.56)]), base.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w * 0.03, h * 0.38), Vector2(w * 0.16, h * 0.56)]), base.lightened(0.15))
	p.append(p[0])
	draw_polyline(p, Color(0.12, 0.1, 0.08), 2.5, true)
	var f := UI.stencil
	var s := str(valore)
	var k := int(h * 0.44)
	var x := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x
	draw_string(f, Vector2(w * 0.5 - x / 2, h * 0.58), s, HORIZONTAL_ALIGNMENT_LEFT, -1, k, Color(0.1, 0.35, 0.1) if bene else Color(0.15, 0.12, 0.1))
