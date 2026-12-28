extends SceneTree
## Partite automatiche IA contro IA: godot --headless --path . --script res://tests/sim.gd -- [ripetizioni] [livello0] [livello1] [scenario]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rip := int(a[0]) if a.size() > 0 else 1
	var l0 := int(a[1]) if a.size() > 1 else 1
	var l1 := int(a[2]) if a.size() > 2 else 1
	Motore.prepara()
	var tot := [0, 0]
	for sc in Motore.D["scenari"]:
		if a.size() > 3 and not (a[3] as String).split(",").has(sc["id"]):
			continue
		var v := [0, 0]
		var round := 0
		var usate := {}
		var t0 := Time.get_ticks_msec()
		var nd := 0
		var peggio := 0
		var motivi := {}
		for r in rip:
			var m := Motore.new()
			m.nuova(sc["id"], r + 1)
			var ia := [IA.per(m, l0, r * 7 + 1), IA.per(m, l1, r * 7 + 2)]
			var giri := 0
			while m.S["fase"] != "fine" and m.S["round"] < 80:
				giri += 1
				var g: int = m.attori()[0]
				var t1 := Time.get_ticks_msec()
				var cmd: Dictionary = ia[g].decidi(m, g)
				peggio = maxi(peggio, Time.get_ticks_msec() - t1)
				nd += 1
				var ris := m.esegui(cmd)
				if ris.is_empty():
					print("ORDINE RIFIUTATO ", sc["id"], " ", cmd, " ", m.S["fase"], " ", m.S["att"])
					quit(1)
					return
				if cmd["t"] == "az":
					var n: String = m.azione(cmd["c"], cmd["i"]).get("a", str(cmd["i"]))
					usate[n] = usate.get(n, 0) + 1
				elif cmd["t"] == "vei":
					usate[cmd["m"]] = usate.get(cmd["m"], 0) + 1
				_controlla(m)
			if m.S["fase"] == "fine":
				v[m.S["esito"]["v"]] += 1
				tot[m.S["esito"]["v"]] += 1
				var mo: String = (m.S["esito"]["m"] as String).left(38)
				motivi[mo] = motivi.get(mo, 0) + 1
			round += m.S["round"]
		print("%s %-28s %s %d-%d %s  round medi %.1f  finite %d/%d  %.0f ms/dec max %d  %s" % [sc["id"], sc["titolo"], sc["faz"][0], v[0], v[1], sc["faz"][1], float(round) / rip, v[0] + v[1], rip, float(Time.get_ticks_msec() - t0) / nd, peggio, motivi])
		if a.has("azioni"):
			print("     ", usate)
	print("TOTALE ", tot)
	quit()

## il numero di carte non deve mai cambiare
func _controlla(m: Motore) -> void:
	for g in 2:
		var p: Dictionary = m.S["p"][g]
		var viste := {}
		for z in ["mazzo", "mano", "scarti", "gioco", "riserva", "elim"]:
			for c in p[z]:
				assert(not viste.has(c), "carta doppia")
				if viste.has(c):
					print("CARTA DOPPIA ", m.sc["id"], " ", z, " ", Motore.chiave(c), c & 15)
				viste[c] = true
	for b in m.S["u"]:
		var u: Dictionary = m.S["u"][b]
		if u["st"] == 1 and u["v"] != "" and m.S["v"][u["v"]]["t"] != u["t"]:
			print("POSIZIONE INCOERENTE ", b)
