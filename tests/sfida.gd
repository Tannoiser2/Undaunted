extends SceneTree
## Bilancio e confronto fra versioni dell'IA, una riga per missione.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rip := int(a[0])
	var liv := [int(a[1]), int(a[2])]
	var opz := {"seme": "1", "max": "60"}
	for k in a.slice(4):
		opz[k.get_slice("=", 0)] = k.get_slice("=", 1)
	Motore.prepara()
	var tot := [0, 0, 0]
	for sc in Motore.D["scenari"]:
		if a[3] != "tutte" and not a[3].split(",").has(sc["id"]):
			continue
		var v := [0, 0, 0]
		var giri := 0
		var nd := 0
		var t0 := Time.get_ticks_msec()
		var motivi := {}
		var passi := [0, 0]      # turni in cui la parte sposta qualcuno
		var turni := [0, 0]
		for r in rip:
			var seme := int(opz["seme"]) + r
			var m := Motore.new()
			m.nuova(sc["id"], seme)
			var ia := []
			for g in 2:
				if int(opz.get("bot", "-1")) == g:
					ia.append(Bot.new(2, seme * 7 + g))
					var so := [0, 0]
					so[g] = 1
					m.prepara_solo(so)
				else:
					ia.append(IA.new(liv[g], seme * 7 + g))
					ia[g].seguito = opz.get("seguito", "1") == "1"
					for k in opz:
						if ia[g].P.has(k):
							ia[g].P[k] = float(opz[k])
			var dove := {}
			while m.S["fase"] != "fine" and m.S["round"] < int(opz["max"]):
				var g: int = m.attori()[0]
				var cmd: Dictionary = ia[g].decidi(m, g)
				nd += 1
				if cmd["t"] == "fine":
					turni[g] += 1
					for b in m.S["u"]:
						if m.S["u"][b]["g"] == g and dove.get(b, m.S["u"][b]["t"]) != m.S["u"][b]["t"]:
							passi[g] += 1
							break
					for b in m.S["u"]:
						if m.S["u"][b]["g"] == g:
							dove[b] = m.S["u"][b]["t"]
				if m.esegui(cmd).is_empty():
					print("ORDINE RIFIUTATO ", sc["id"], " ", cmd)
					quit(1)
					return
			var e: int = m.S["esito"]["v"] if m.S["fase"] == "fine" else 2
			v[e] += 1
			tot[e] += 1
			giri += m.S["round"]
			var mo: String = (("%d " % e) + (m.S["esito"]["m"] as String).left(24)) if e < 2 else "2 lunga"
			motivi[mo] = motivi.get(mo, 0) + 1
		print("%-5s %-26s %s %d - %d %s  lunghe %d  round %.1f  %.0f ms  muove %d%% %d%%  %s" % [sc["id"], sc["titolo"].left(26), sc["faz"][0], v[0], v[1], sc["faz"][1], v[2], float(giri) / rip, float(Time.get_ticks_msec() - t0) / nd, 100 * passi[0] / maxi(1, turni[0]), 100 * passi[1] / maxi(1, turni[1]), motivi])
	print("TOTALE ", tot)
	quit()
