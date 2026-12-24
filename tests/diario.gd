extends SceneTree
## Racconta una partita IA contro IA: -- scenario seme livello [max round]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	Motore.prepara()
	var m := Motore.new()
	m.nuova(a[0], int(a[1]))
	var ia := [IA.new(int(a[2]), 1), IA.new(int(a[2]), 2)]
	while m.S["fase"] != "fine" and m.S["round"] <= (int(a[3]) if a.size() > 3 else 80):
		var g: int = m.attori()[0]
		var r := m.esegui(ia[g].decidi(m, g))
		for e in r:
			if e["e"] == "testo":
				print("  " if e["g"] == 0 else "        ", e["s"])
			elif e["e"] == "iniziativa":
				print("== punti ", m.punti(0), "-", m.punti(1), " mazzi ", m.S["p"][0]["mazzo"].size() + m.S["p"][0]["scarti"].size() + m.S["p"][0]["mano"].size(), "-", m.S["p"][1]["mazzo"].size() + m.S["p"][1]["scarti"].size() + m.S["p"][1]["mano"].size())
	quit()
