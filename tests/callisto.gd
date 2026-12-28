extends SceneTree
## Callisto: partite a caso per provare il motore. godot --headless --path . -s tests/callisto.gd -- [partite] [missioni]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rip := int(a[0]) if a.size() > 0 else 3
	Motore.prepara()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for sc in Motore.D["scenari"]:
		if sc["gioco"] != "callisto" or (a.size() > 1 and not (a[1] as String).split(",").has(sc["id"])):
			continue
		var esiti := {}
		var usate := {}
		var rounds := 0
		for r in rip:
			var m := Motore.new()
			m.nuova(sc["id"], r + 1)
			var passi := 0
			while m.S["fase"] != "fine" and m.S["round"] < 40 and passi < 4000:
				passi += 1
				var g: int = m.attori()[0]
				var cmd := {}
				if m.S["fase"] == "iniziativa":
					var mano: Array = m.S["p"][g]["mano"]
					cmd = {"t": "ini", "g": g, "c": mano[rng.randi_range(0, mano.size() - 1)]}
				else:
					var tutte: Array = []
					for c in m.S["p"][g]["mano"]:
						for o in m.opzioni_carta(g, c):
							tutte.append([c, o])
					if tutte.is_empty() or rng.randf() < 0.04:
						cmd = {"t": "fine"}
					else:
						var q: Array = tutte[rng.randi_range(0, tutte.size() - 1)]
						var o: Dictionary = q[1]
						cmd = {"t": "az", "c": q[0], "i": o["i"]}
						match o["m"]:
							"no":
								pass
							"riserva":
								cmd["x"] = [o["l"][rng.randi_range(0, o["l"].size() - 1)]]
							"gioco":
								cmd["x"] = [o["l"][rng.randi_range(0, o["l"].size() - 1)]]
							"bersaglio":
								var b: Dictionary = o["l"][rng.randi_range(0, o["l"].size() - 1)]
								cmd["x"] = {"b": b["b"], "o": b["o"]}
							"traccia":
								var l: Array = [o["l"][rng.randi_range(0, o["l"].size() - 1)]]
								cmd["x"] = l
							_:
								cmd["x"] = o["l"][rng.randi_range(0, o["l"].size() - 1)]
						usate[o["a"]] = usate.get(o["a"], 0) + 1
				var ev := m.esegui(cmd)
				if ev.is_empty():
					if cmd["t"] == "az" and m.opzioni_carta(g, cmd["c"]).filter(func(o): return o["m"] == "traccia").size() > 0:
						m.esegui({"t": "fine"})
						continue
					print("RIFIUTATO ", sc["id"], " ", cmd)
					m.esegui({"t": "fine"})
			var e: String = m.S["esito"].get("m", "non finita") if m.S["fase"] == "fine" else "non finita (round %d)" % m.S["round"]
			e = ("%s: " % m.faz(m.S["esito"]["v"]) if m.S["fase"] == "fine" else "") + e
			esiti[e.left(60)] = esiti.get(e.left(60), 0) + 1
			rounds += m.S["round"]
		print(sc["id"], " ", sc["titolo"], "  round medi ", float(rounds) / rip, "  ", esiti)
		print("    ", usate)
	quit()
