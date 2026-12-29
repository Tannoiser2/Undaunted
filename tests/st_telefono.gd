extends SceneTree
## scrive lo stato che la TV manda al telefono in una partita di Stalingrad (per provare web/js/telefono.js)
func _init():
	var camp := CampagnaST.nuova()
	CampagnaST.applica_briefing(camp)
	camp["gioca"] = OS.get_environment("SCEN") if OS.get_environment("SCEN") != "" else "121"
	var sc := CampagnaST.prepara(camp)
	MotoreStalingrad.registra(sc)
	var m := Motore.crea(sc["id"])
	m.nuova(sc["id"], 3)
	var ia := IA.per(m, 1, 1)
	for k in int(OS.get_environment("GIRI") if OS.get_environment("GIRI") != "" else "25"):
		m.esegui(ia.decidi(m, m.attori()[0]))
	var g := 1
	while not (m.S["fase"] == "turno" and m.S["turno"] == g):
		m.esegui(ia.decidi(m, m.attori()[0]))
	var C: Array = []
	for c in m.S["p"][g]["mano"]:
		var t := Motore.tipo_di(c)
		var o: Array = m.opzioni_carta(g, c).duplicate(true)
		for q in o:
			if q["m"] == "riserva":
				var gr := {}
				for k in q["l"]:
					gr.get_or_add(Motore.D["tipi"][k]["nome"], []).append(k)
				q["l"] = gr.keys().map(func(nm): return [gr[nm][0], Motore.D["tipi"][gr[nm][0]]["carte"][0], gr[nm].size(), gr[nm]])
			elif q["m"] == "gioco":
				q["l"] = q["l"].map(func(k): return [k, Motore.immagine(k)])
		C.append({"c": c, "img": Motore.immagine(c), "k": Motore.chiave(c), "n": t["nome"], "ini": t["ini"], "ped": t["ped"], "naz": t["az"].size(), "cmd": t["cmd"], "o": o, "v": [], "ce": Motore.D["st_celle"].get(t["des"][0], [])})
	var d := {"fase": "gioco", "v": 1, "sc": sc["id"], "gp": [{"tipo": "ia", "nome": "IA", "slot": -1}, {"tipo": "telefono", "nome": "Stefano", "slot": 1}], "pub": m.vista(-1), "pt": [m.stato_obiettivo(0), m.stato_obiettivo(1)], "log": [{"g": 1, "s": "Tocca a te."}]}
	var p := {"mano": m.S["p"][g]["mano"], "sc": -1, "C": C}
	var f := FileAccess.open("/tmp/tel/web/stato.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"d": d, "p": p}))
	print("ok ", C.size(), " carte")
	quit()
