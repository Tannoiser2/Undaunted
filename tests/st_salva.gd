extends SceneTree
func _init():
	var camp := CampagnaST.nuova()
	CampagnaST.applica_briefing(camp)
	camp["gioca"] = "121"
	var sc := CampagnaST.prepara(camp)
	MotoreStalingrad.registra(sc)
	var m := Motore.crea(sc["id"])
	m.nuova(sc["id"], 5)
	var ia := IA.per(m, 1, 1)
	for k in 30:
		m.esegui(ia.decidi(m, m.attori()[0]))
	var testo := JSON.stringify({"S": m.S})
	# nuova sessione: lo scenario composto non è registrato
	Motore.D["scenari"] = Motore.D["scenari"].filter(func(s): return s["id"] != "S121")
	var d = Motore.interi(JSON.parse_string(testo))
	var m2 := Motore.crea(str(d["S"]["sc"]))
	m2.ripristina(d["S"])
	print(m2 is MotoreStalingrad, " ", m2.sc["titolo"], " round ", m2.S["round"], " ", m2.stato_obiettivo(0), m2.stato_obiettivo(1))
	for k in 30:
		m2.esegui(ia.decidi(m2, m2.attori()[0]))
	print("ok ", m2.S["round"])
	quit()
