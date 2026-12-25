extends SceneTree
## Trova, missione per missione, quanti gradini di aiuto servono perché le due parti si equivalgano (IA contro IA).
## godot --headless --path . -s tests/equilibra.gd -- partite ID:parte,ID:parte,...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	Motore.prepara()
	var n := int(a[0])
	for q in a[1].split(","):
		var id: String = q.get_slice(":", 0)
		var g := int(q.get_slice(":", 1))
		var prove := {}
		var gr := 2
		while true:
			var v := 0.0
			var lunghe := 0
			for r in n:
				var m := Motore.new()
				m.nuova(id, 500 + r, [g, gr])
				var ia := [IA.new(2, r * 3 + 11), IA.new(2, r * 3 + 12)]
				while m.S["fase"] != "fine" and m.S["round"] < 45:
					var k: int = m.attori()[0]
					m.esegui(ia[k].decidi(m, k))
				if m.S["fase"] != "fine":
					lunghe += 1
					v += 0.5
				elif m.S["esito"]["v"] == g:
					v += 1.0
			prove[gr] = v / n
			print("  ", id, " parte ", g, " gradini ", gr, ": ", v, "/", n, " lunghe ", lunghe)
			var prossimo := gr
			if v / n < 0.35:
				prossimo = gr + 2 if not prove.has(gr + 1) else gr + 1
			elif v / n > 0.65:
				prossimo = gr - 1
			if prossimo == gr or prossimo > 7 or prossimo < 1 or prove.has(prossimo):
				break
			gr = prossimo
		var best := 0
		var bd := 9.0
		for k in prove:
			if absf(prove[k] - 0.5) < bd:
				bd = absf(prove[k] - 0.5)
				best = k
		print("SCELTA ", id, " ", g, " ", best, " ", prove)
	quit()
