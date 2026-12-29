extends SceneTree
func _init():
	var camp := CampagnaST.nuova()
	camp["gioca"] = "124"
	var sc := CampagnaST.prepara(camp)
	MotoreStalingrad.registra(sc)
	var m := MotoreStalingrad.new()
	m.nuova(sc["id"], 7)
	print(sc["pedine"])
	print(sc["mazzo"])
	var ia := [IA.per(m, 1, 1), IA.per(m, 1, 2)]
	for k in 40:
		for g in m.attori():
			var cmd: Dictionary = ia[g].decidi(m, g)
			var ev := m.esegui(cmd)
			for e in ev:
				if e["e"] == "testo":
					print(g, " ", e["s"])
			break
	quit()
