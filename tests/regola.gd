extends SceneTree
## Regolazione dei pesi dell'IA: due copie con pesi spostati in versi opposti si affrontano, ogni partita scrive una riga.
## godot --headless --path . -s tests/regola.gd -- secondi seme passo [pesi.json]  (poi tools/analizza_pesi.py)
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	Motore.prepara()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[1])
	var passo := float(a[2])
	var base: Dictionary = IA.PESI.duplicate()
	if a.size() > 3:
		var d = JSON.parse_string(FileAccess.get_file_as_string(a[3]))
		for k in d:
			base[k] = float(d[k])
	var fine := Time.get_ticks_msec() + int(a[0]) * 1000
	while Time.get_ticks_msec() < fine:
		var sc: Dictionary = Motore.D["scenari"][rng.randi() % Motore.D["scenari"].size()]
		var m := Motore.new()
		m.nuova(sc["id"], rng.randi() % 1000000)
		var segni := {}
		var ia := [IA.new(2, rng.randi() % 1000000), IA.new(2, rng.randi() % 1000000)]
		for g in 2:
			ia[g].prove = 0
			ia[g].seguito = false
		for k in base:
			var s := 1 if rng.randf() < 0.5 else -1
			segni[k] = s
			ia[0].P[k] = base[k] * exp(passo * s)
			ia[1].P[k] = base[k] * exp(-passo * s)
		while m.S["fase"] != "fine" and m.S["round"] < 40:
			var g: int = m.attori()[0]
			if m.esegui(ia[g].decidi(m, g)).is_empty():
				print("RIFIUTATO ", sc["id"])
				break
		print("@", JSON.stringify({"sc": sc["id"], "v": m.S["esito"]["v"] if m.S["fase"] == "fine" else -1, "r": m.S["round"], "s": segni}))
	quit()
