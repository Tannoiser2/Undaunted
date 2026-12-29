extends SceneTree
## IA contro IA su uno scenario di Stalingrad (SCEN, LIV)
func _init():
	var n := OS.get_environment("SCEN") if OS.get_environment("SCEN") != "" else "011"
	var liv := int(OS.get_environment("LIV")) if OS.get_environment("LIV") != "" else 1
	var camp := CampagnaST.nuova()
	camp["gioca"] = n
	var sc := CampagnaST.prepara(camp)
	MotoreStalingrad.registra(sc)
	var m := MotoreStalingrad.new()
	m.nuova(sc["id"], int(OS.get_environment("SEME")) if OS.get_environment("SEME") != "" else 7)
	m.muto = false
	var ia := [IA.per(m, liv, 1), IA.per(m, liv, 2)]
	var t0 := Time.get_ticks_msec()
	var mosse := 0
	var lento := 0
	while m.S["fase"] != "fine" and m.S["round"] < 40:
		for g in m.attori():
			var t1 := Time.get_ticks_msec()
			var cmd: Dictionary = ia[g].decidi(m, g)
			lento = maxi(lento, Time.get_ticks_msec() - t1)
			mosse += 1
			if m.esegui(cmd).is_empty():
				print("RIFIUTATO ", cmd)
				m.esegui({"t": "fine"})
			break
	print("#%s fine round %d, mosse %d, %.1f s, mossa più lenta %d ms, esito %s" % [n, m.S["round"], mosse, (Time.get_ticks_msec() - t0) / 1000.0, lento, m.S["esito"]])
	print("punti ", m.punti(0), "/", m.punti(1), " mp ", m.punti_missione(0), "/", m.punti_missione(1), " perdite ", m.S["p"][0]["elim"].size(), "/", m.S["p"][1]["elim"].size())
	quit()
