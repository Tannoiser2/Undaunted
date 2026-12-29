extends SceneTree
func _init():
	var camp := CampagnaST.nuova()
	print(camp["pool"]["de"].size(), " ", camp["pool"]["su"].size())
	print(CampagnaST.applica_briefing(camp))
	var sc := CampagnaST.prepara(camp)
	print(sc["id"], " ", sc["tessere"].size(), " mazzo ", sc["mazzo"], " ris ", sc["riserva"][0].size(), " ped ", sc["pedine"])
	MotoreStalingrad.registra(sc)
	var m := MotoreStalingrad.new()
	m.nuova(sc["id"], 1)
	print(m.S["fase"], m.S["p"][0]["mano"].map(func(c): return Motore.chiave(c)))
	var rng := RandomNumberGenerator.new()
	var n := 0
	while m.S["fase"] != "fine" and n < 3000:
		n += 1
		var at := m.attori()
		if m.S["fase"] == "iniziativa":
			for g in at:
				var mano: Array = m.S["p"][g]["mano"]
				var mor := mano.filter(func(c): return Motore.tipo_di(c).get("morale", 0) == 1)
				m.esegui({"t": "ini", "g": g, "c": (mor if not mor.is_empty() else mano)[rng.randi_range(0, (mor if not mor.is_empty() else mano).size() - 1)]})
			continue
		var g: int = at[0]
		var cmds: Array = []
		for c in m.S["p"][g]["mano"] + ([m.S["att"]["c"]] if not m.S["att"].is_empty() else []):
			for o in m.opzioni_carta(g, c):
				var x = null
				match o["m"]:
					"no": x = null
					"riserva": x = [o["l"][0]]
					"gioco": x = [o["l"][0]]
					"bersaglio": x = {"b": o["l"][0]["b"], "o": o["l"][0]["o"]}
					_: x = o["l"][rng.randi_range(0, o["l"].size() - 1)]
				if o["i"] != Motore.RIPARO or rng.randf() < 0.1:
					cmds.append({"t": "az", "c": c, "i": o["i"], "x": x})
		if cmds.is_empty() or rng.randf() < 0.05:
			m.esegui({"t": "fine"})
		else:
			var cmd = cmds[rng.randi_range(0, cmds.size() - 1)]
			if m.esegui(cmd).is_empty():
				print("RIFIUTATO ", cmd, " ", m.azione(cmd["c"], cmd["i"]))
				m.esegui({"t": "fine"})
	print("fine dopo ", n, " round ", m.S["round"], " ", m.S["esito"])
	var rep := CampagnaST.fine_scenario(camp, m.S, m.sc["faz"][m.S["esito"]["v"]], rng)
	print(rep)
	print(CampagnaST.applica_briefing(camp), " stato ", camp["stato"], " scen ", CampagnaST.scenario_n(camp))
	quit()
