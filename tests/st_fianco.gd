extends SceneTree
## aggiramento di 091 (tedeschi) e 092 (sovietici): annuncio dopo il Sergente di plotone, poi partita IA
func _init():
	for n in ["091", "092"]:
		var camp := CampagnaST.nuova()
		CampagnaST.applica_briefing(camp)
		camp["gioca"] = n
		var sc := CampagnaST.prepara(camp)
		MotoreStalingrad.registra(sc)
		var m: MotoreStalingrad = Motore.crea(sc["id"])
		m.nuova(sc["id"], 4)
		var ia := [IA.per(m, 1, 1), IA.per(m, 1, 2)]
		var fatto := false
		var giri := 0
		while m.S["fase"] != "fine" and giri < 800:
			giri += 1
			var g: int = m.attori()[0]
			if not fatto and m.puo_aggirare(g):
				var t0: int = m.sc["tessere"].size()
				print(n, " aggira ", m.faz(g), " round ", m.S["round"], " -> ", m.esegui({"t": "fianco"}).size() > 0, " tessere ", t0, " -> ", m.sc["tessere"].size(), " ob ", m.testo_obiettivo(g))
				fatto = true
				# salvataggio e ripresa con le tessere nuove
				var d = Motore.interi(JSON.parse_string(JSON.stringify({"S": m.S})))
				var m2: MotoreStalingrad = Motore.crea(sc["id"])
				m2.ripristina(d["S"])
				print("   ripreso con ", m2.sc["tessere"].size(), " tessere, adj ", m2.adj.size())
				continue
			m.esegui(ia[g].decidi(m, g))
		print(n, " fine round ", m.S["round"], " ", m.S["esito"].get("m", ""), " aggirato ", m.S.get("fianco", false))
	quit()
