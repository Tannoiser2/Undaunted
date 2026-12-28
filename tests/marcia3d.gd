extends SceneTree
## Vista 3D: soldati e mezzi si girano verso la direzione di marcia e i piedi non scivolano.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1200x800 -s tests/marcia3d.gd -- [cartella per le foto]
func _init() -> void:
	call_deferred("vai")

func vai() -> void:
	var a := OS.get_cmdline_user_args()
	UI.prepara()
	Motore.prepara()
	var m := Motore.new()
	m.nuova("A012", 3)
	var mp := Mappa3D.new()
	mp.font_t = UI.stencil
	root.add_child(mp)
	mp.size = Vector2(1200, 800)
	mp._accendi()
	mp._misura()
	mp.set_process(false)
	await process_frame
	mp.mostra(m, m.S)
	for i in 5:
		mp._process(1.0 / 30)
	var S := m.S
	var chi: Array = ["v_carro", "v_camionetta", "v_pilota"]
	for b in S["u"]:
		if S["u"][b]["st"] == 1 and S["u"][b]["v"] == "" and chi.size() < 7:
			chi.append(b)
	# qualche uomo a piedi anche se la missione parte coi veicoli
	for b in ["it_es", "it_mg", "lr_sm", "lr_mg", "it_fu"]:
		for k in S["u"]:
			if (k as String).begins_with(b) and not chi.has(k) and chi.size() < 8:
				S["u"][k]["st"] = 1
				S["u"][k]["v"] = ""
				S["u"][k]["t"] = 4 + chi.size()
				chi.append(k)
	mp.mostra(m, S)
	for i in 10:
		mp._process(1.0 / 30)
	for b in chi:
		var o: Dictionary = S["v"][b] if (b as String).begins_with("v_") else S["u"][b]
		o["t"] = m.adj[o["t"]][0]
	mp.mostra(m, S)
	mp.distanza *= 0.62
	var stat := {}
	for f in 130:
		if f == 9:
			for b in chi:
				var o: Dictionary = S["v"][b] if (b as String).begins_with("v_") else S["u"][b]
				o["t"] = m.adj[o["t"]][-1]
			mp.mostra(m, S)
		var prima := {}
		for b in chi:
			prima[b] = mp._vis[b]["p"]
		mp._process(1.0 / 30)
		for b in chi:
			var dp: Vector2 = mp._vis[b]["p"] - prima[b]
			if dp.length() < 0.6:
				continue
			var q: Array = stat.get_or_add(b, [0, 0, 0.0, 0])
			q[0] += 1
			var st := absf(angle_difference(atan2(dp.x, dp.y), (mp.pezzi[b].get_node("corpo") as Node3D).rotation.y))
			q[2] = maxf(q[2], rad_to_deg(st))
			if st > 0.7:
				q[1] += 1
			if not (b as String).begins_with("v_"):
				var s: Soldato3D = mp.pezzi[b].get_meta("soldato")
				if not s.ap.current_animation in ["s/corre", "s/cammina"]:
					q[3] += 1
		await process_frame
		if a.size() > 0 and f % 13 == 6:
			await RenderingServer.frame_post_draw
			mp.vp.get_texture().get_image().save_png("%s/m%03d.png" % [a[0], f])
	for b in stat:
		print(b, "  fotogrammi in moto ", stat[b][0], "  di traverso ", stat[b][1], "  angolo massimo ", roundi(stat[b][2]), "  senza passo ", stat[b][3])
	print("fermi: ", mp.ferma())
	quit()
