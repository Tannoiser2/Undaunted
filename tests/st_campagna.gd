extends SceneTree
## partite casuali lungo tutta la campagna di Stalingrad: controlla che nessuna regola si blocchi
func _init():
	var seme := int(OS.get_environment("SEME")) if OS.get_environment("SEME") != "" else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seme
	var camp := CampagnaST.nuova()
	var giri := 0
	while not CampagnaST.finita(camp) and giri < 20:
		giri += 1
		var righe := CampagnaST.applica_briefing(camp)
		if CampagnaST.finita(camp):
			break
		var sc := CampagnaST.prepara(camp)
		while sc.is_empty() and not camp["attese"].is_empty():
			var a: Dictionary = camp["attese"][0]
			print("  decisione ", a)
			CampagnaST.risolvi(camp, 0, "A" if a["k"] == "integra" else a["l"][-1])
			sc = CampagnaST.prepara(camp)
		MotoreStalingrad.registra(sc)
		var m := MotoreStalingrad.new()
		m.nuova(sc["id"], rng.randi() % 100000)
		var n := 0
		var rif := 0
		while m.S["fase"] != "fine" and n < 4000:
			n += 1
			var at := m.attori()
			if m.S["fase"] == "iniziativa":
				for g in at:
					var mano: Array = m.S["p"][g]["mano"]
					var mor := mano.filter(func(c): return Motore.tipo_di(c).get("morale", 0) == 1)
					var l: Array = mor if not mor.is_empty() else mano
					m.esegui({"t": "ini", "g": g, "c": l[rng.randi_range(0, l.size() - 1)]})
				continue
			var g: int = at[0]
			var cmds: Array = []
			var carte: Array = m.S["p"][g]["mano"].duplicate()
			if not m.S["att"].is_empty():
				carte.append(m.S["att"]["c"])
			for c in carte:
				for o in m.opzioni_carta(g, c):
					var x = null
					match o["m"]:
						"no": x = null
						"riserva", "gioco": x = [o["l"][rng.randi_range(0, o["l"].size() - 1)]]
						"bersaglio":
							var q = o["l"][rng.randi_range(0, o["l"].size() - 1)]
							x = {"b": q["b"], "o": q["o"]}
						_: x = o["l"][rng.randi_range(0, o["l"].size() - 1)]
					if o["i"] != Motore.RIPARO or rng.randf() < 0.05:
						cmds.append({"t": "az", "c": c, "i": o["i"], "x": x})
			if cmds.is_empty() or rng.randf() < 0.03:
				m.esegui({"t": "fine"})
			else:
				var cmd = cmds[rng.randi_range(0, cmds.size() - 1)]
				if m.esegui(cmd).is_empty():
					rif += 1
					if rif < 5:
						print("  RIFIUTATO ", cmd, " ", m.azione(cmd["c"], cmd["i"]))
					m.esegui({"t": "fine"})
			# la copia dell'IA deve funzionare
			if n % 97 == 0:
				var c2 := m.copia()
				c2.muto = true
		var vince: String
		if m.S["fase"] != "fine":
			vince = "su" if m.punti(0) + m.punti_missione(0) >= m.punti(1) + m.punti_missione(1) else "de"
			print("  (non finita: decido ai punti)")
		else:
			vince = m.sc["faz"][m.S["esito"]["v"]]
		var rep := CampagnaST.fine_scenario(camp, m.S, vince, rng)
		print("%s #%s %s: vince %s in %d round (%s) -> %s  perdite %s  potenziate %s" % [rep["da"], rep["n"], rep["titolo"], vince, m.S["round"], m.S["esito"].get("m", ""), rep["a"], rep["perdite"], rep["potenziate"]])
	print("FINE CAMPAGNA: ", camp["stato"], " ", CampagnaST.esito(camp), " pool ", camp["pool"]["su"].size(), "/", camp["pool"]["de"].size())
	quit()
