class_name QR
extends Control
## Disegna un codice QR dalla stringa di 0 e 1 calcolata dalla pagina web.
var dati := ""
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	var n := int(sqrt(dati.length()))
	if n == 0:
		return
	var l := minf(size.x, size.y) / (n + 6)
	for y in n:
		for x in n:
			if dati[y * n + x] == "1":
				draw_rect(Rect2((x + 3) * l, (y + 3) * l, l + 0.5, l + 0.5), Color.BLACK)
