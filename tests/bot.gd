extends SceneTree
## Il BOT contro se stesso su tutte le missioni che ha: cerca ordini rifiutati, giri a vuoto e righe mai usate.
## godot --headless --path . -s tests/bot.gd -- [ripetizioni] [missioni]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rip := int(a[0]) if a.size() > 0 else 2
	Motore.prepara()
	Bot.carica()
	var usate := {}
	for sc in Motore.D["scenari"]:
		if not Bot.disponibile(sc, 0) or not Bot.disponibile(sc, 1) or (a.size() > 1 and not a[1].split(",").has(sc["id"])):
			continue
		var v := [0, 0, 0]
		var giri := 0
		var ordini := 0
		var vuote := 0
		for r in rip:
			var m := Motore.new()
			m.nuova(sc["id"], 11 + r)
			m.prepara_solo([1, 1])
			var b := [Bot.new(2, r), Bot.new(2, r + 50)]
			var fermo := 0
			while m.S["fase"] != "fine" and m.S["round"] < 45:
				var g: int = m.attori()[0]
				var cmd: Dictionary = b[g].decidi(m, g)
				if cmd["t"] == "fine":
					vuote += b[g]._saltate.size()
					fermo = 0
				elif cmd["t"] == "az":
					ordini += 1
					var k := "%s %d" % [Bot.scheda(Motore.chiave(cmd["c"]).substr(3, 2), Bot.numero(m.sc), sc["faz"][g]).get("n", "?"), b[g].ultima]
					usate[k] = usate.get(k, 0) + 1
				fermo += 1
				if m.esegui(cmd).is_empty() or fermo > 80:
					print("RIFIUTATO " if fermo <= 80 else "GIRO ", sc["id"], " ", cmd)
					quit(1)
					return
			v[m.S["esito"]["v"] if m.S["fase"] == "fine" else 2] += 1
			giri += m.S["round"]
		print("%-5s %s %d - %d %s  lunghe %d  round %.1f  ordini %d  carte a vuoto %d" % [sc["id"], sc["faz"][0], v[0], v[1], sc["faz"][1], v[2], float(giri) / rip, ordini, vuote])
	print("righe usate ", usate.size())
	quit()
