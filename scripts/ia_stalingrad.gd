class_name IAStalingrad
extends IACallisto
## Avversario per Undaunted: Stalingrad. Ragiona come le altre IA (prova ogni ordine su una copia onesta della
## partita e valuta la posizione), con una valutazione propria di Stalingrad: rotta invece della perdita della
## pedina, Rotta Totale, punti obiettivo e punti missione, segnalini missione e fuga, carri armati, edifici.

const PESO_S := {"fu": 13.0, "es": 7.5, "mi": 9.0, "gn": 8.5, "cec": 9.0, "tir": 8.5, "rom": 7.0, "par": 7.0, "acc": 8.0, "carro": 12.0}

func _peso(_m: Motore, b: String) -> float:
	if Motore.corazzata(b):
		return PESO_S["carro"]
	var k := b.substr(3)
	for x in PESO_S:
		if k.begins_with(x):
			return PESO_S[x]
	return 8.0

func _lato(m: Motore, g: int, vite: PackedInt32Array) -> float:
	var ms := m as MotoreStalingrad
	var v := 0.0
	var fu_vivi := 0
	var fu_tot := 0
	for b in m.S["u"]:
		var u: Dictionary = m.S["u"][b]
		if u["g"] != g or u["st"] >= 2:
			continue
		var n := mini(_vita_u(m, b, vite), 6)
		var w := _peso(m, b)
		v += w * VITA_C[n] * (1.0 if u["st"] == 1 else 0.85) * P["unita"]
		if u["st"] == 1:
			if u["r"] == 1:
				v -= w * 0.9
			elif u["s"] == 1:
				v -= 2.0
		if ms.fucilieri(b) and u["st"] == 1:
			fu_tot += 1
			if u["r"] == 0:
				fu_vivi += 1 if n > 0 else 0
	# Rotta Totale: guai a restare con tutti i Fucilieri senza carte
	if fu_tot > 0 and fu_vivi == 0 and not m.regola("no_rotta_totale"):
		v -= 60.0
	elif fu_tot > 0 and fu_vivi == 1:
		v -= 12.0
	var p: Dictionary = m.S["p"][g]
	var ne := 0
	var tot := 0
	for z in ["mano", "scarti", "mazzo", "gioco"]:
		for c in p[z]:
			tot += 1
			if Motore.chiave(c).ends_with("_ne"):
				ne += 1
	v -= 34.0 * float(ne) / maxf(6.0, tot) * P["peso_mazzo"]
	v += _obiettivo_st(ms, g, m.sc["ob"][g], vite)
	return v

func _obiettivo_st(m: MotoreStalingrad, g: int, o: Dictionary, vite: PackedInt32Array) -> float:
	var n: float = maxf(1.0, o.get("n", 1))
	match o["t"]:
		"punti":
			return _curva(m.punti(g) / n) * P["punti"] * 0.6 + _accosta(m, g, vite) * P["accosta"] * 9.0
		"mix":
			return _curva((m.punti(g) + m.punti_missione(g)) / n) * P["punti"] * 0.6 + _accosta(m, g, vite) * P["accosta"] * 7.0
		"mp", "mpc":
			var v := _curva(m.punti_missione(g) / n) * 170.0
			# stare sui segnalini missione e vicino alle tessere di fuga
			v += _verso(m, g, func(t): return m.S["mis"][t] == 1, false) * 5.0
			if o.has("fuga") or o.get("fughe", 0) == 1:
				v += _verso(m, g, func(t): return m.S["fuga"][t] == 1, false) * 5.0
			return v
		"rotta":
			var l := m._lista_rotta(g, o)
			var quanti: int = o.get("n", l.size())
			var f := 0.0
			var vicini: Array = []
			for b in l:
				if m.in_rotta(b):
					vicini.append(1.0)
				else:
					vicini.append(0.25 * pow(0.55, _vita_u(m, b, vite)))
			vicini.sort()
			vicini.reverse()
			for i in mini(quanti, vicini.size()):
				f += vicini[i]
			return _curva(f / maxf(1.0, quanti)) * 170.0
		"su":
			var v := _curva(m._sul_segnalino(g, o) / n) * 150.0
			var mete: Array = []
			for t in m.adj.size():
				if m.S["mis"][t] == 1:
					mete.append(t)
			for b in m.S["u"]:
				var u: Dictionary = m.S["u"][b]
				if u["g"] != g or u["st"] != 1:
					continue
				var giusto: bool = Motore.corazzata(b) if o["l"] is String else (o["l"] as Array).has(b)
				if not giusto:
					continue
				var d := 9
				for t in mete:
					d = mini(d, m.dist_mossa(u["t"], t))
				v += (9 - mini(d, 9)) * 3.0
			return v
		"o":
			var v := _verso(m, g, func(t): return m.S["mis"][t] == 1, true) * 9.0
			for t in m.adj.size():
				if m.S["mis"][t] == 1 and m.S["ct"][t][g] == 2:
					v += 200.0
			return v
	return 0.0

## colpi che i reparti di g rischiano al prossimo turno nemico
func _rischio(m: Motore, g: int, vite: PackedInt32Array) -> float:
	var ms := m as MotoreStalingrad
	var r := 0.0
	var nemici: Array = []
	for e in m.S["u"]:
		var u: Dictionary = m.S["u"][e]
		if u["g"] != g and u["st"] == 1 and u["s"] == 0 and u["r"] == 0:
			nemici.append(e)
	if nemici.is_empty():
		return 0.0
	for b in m.S["u"]:
		var u: Dictionary = m.S["u"][b]
		if u["g"] != g or u["st"] != 1:
			continue
		var vei := Motore.corazzata(b)
		var p1 := 0.0
		var p2 := 0.0
		for e in nemici:
			var te: int = m.S["u"][e]["t"]
			var d: int = m.dist[te][u["t"]]
			if d >= 99:
				continue
			var best := 0.0
			for k in Motore.tipi_unita(e):
				if vite[k] == 0:
					continue
				for a in Motore.D["tipi"][Motore.TL[k]]["az"]:
					var nd := 0
					if vei and a["a"] in ["anticarro", "demolisci"]:
						nd = a["x"]
					elif not vei and a["a"] in ["attacca", "granata", "fiamme"]:
						nd = a["x"]
					if nd <= 0 or (a.has("r") and d > a["r"]) or (a.has("rmin") and d < a["rmin"]):
						continue
					var sv: int = ms.serve("attacca" if not vei else "anticarro", te, b)
					best = maxf(best, Motore.probabilita(nd, sv))
			if best > p1:
				p2 = p1
				p1 = best
			elif best > p2:
				p2 = best
		var pr := 1.0 - (1.0 - p1) * (1.0 - p2 * 0.6)
		var n := _vita_u(m, b, vite)
		var perdita: float = _peso(m, b) * (VITA_C[mini(n, 6)] - (VITA_C[mini(n - 1, 6)] if n > 0 else 0.0))
		if n == 0:
			perdita = _peso(m, b) * 0.9 + (18.0 if ms.fucilieri(b) else 6.0)
		r += pr * perdita * 0.55
	return r

func mosse(m: Motore, g: int) -> Array:
	var r := super.mosse(m, g)
	if (m as MotoreStalingrad).puo_aggirare(g):
		r.append({"t": "fianco"})
	return r

func _guadagno(m: Motore, g: int, cmd: Dictionary, base: float) -> float:
	if cmd["t"] == "fianco":
		# l'aggiramento conviene quando il fronte principale è bloccato
		return 9.0 if m.punti(g) <= 2 else -4.0
	if cmd["t"] == "az":
		var a: String = m.azione(cmd["c"], cmd["i"]).get("a", "")
		match a:
			"forza", "assalto", "riposiziona":
				# vale quanto il miglior seguito con la carta che torna in gioco
				var c := _applica(m, cmd)
				if c == null:
					return -99.0
				var b := valuta(c, g)
				var best := 0.0
				var ch: int = (cmd["x"][0] if a == "forza" else cmd["c"]) >> 4
				for q in mosse(c, g):
					if q["t"] == "az" and q["c"] >> 4 == ch and q["i"] != Motore.RIPARO:
						best = maxf(best, _guadagno_base(c, g, q, b))
				return best * (0.85 if a == "forza" else 0.97) + (b - base) * 0.5
			"sostegno":
				var vite := _vite(m)
				var v := 0.0
				for k in cmd["x"]:
					v += _bisogno(m, g, k, vite[Motore.TI[k]]) * _snello(m, g) * P["rinforza"] * 1.3
				return v
			"contraerea":
				var n := 0
				for z in ["mano", "scarti", "mazzo"]:
					for k in m.S["p"][1 - g][z]:
						if Motore.tipo_di(k)["nome"] in ["Bombardieri", "Streghe della Notte"]:
							n += 1
				return 6.0 if n > 0 else 0.5
			"fumo":
				var t: int = m.pos(Motore.tipo_di(cmd["c"])["ped"])
				var mie := 0
				for b in m.S["u"]:
					if m.S["u"][b]["g"] == g and m.S["u"][b]["st"] == 1 and m.S["u"][b]["t"] == t:
						mie += 1
				return mie * 1.6 - 0.8
			"vigila":
				var t: int = cmd["x"]
				var v := 0.0
				for b in m.S["u"]:
					var u: Dictionary = m.S["u"][b]
					if u["g"] != g and u["st"] == 1:
						var d: int = m.dist[u["t"]][t]
						if d <= 1:
							v += 1.2 if d == 1 else 0.4
				return v + (1.0 if m.S["ob"][t] > 0 or m.S["mis"][t] > 0 else 0.0) - 0.5
	return super._guadagno(m, g, cmd, base)

func _bisogno(m: Motore, g: int, k: String, ne_ho: int) -> float:
	var t: Dictionary = Motore.D["tipi"][k]
	if t.get("morale", 0) == 1:
		return 0.0
	if t["cmd"]:
		return 3.0 + _pregio(m, g, k)
	if t["ped"] == "":
		return 3.0
	var u: Dictionary = m.S["u"][t["ped"]]
	if u["st"] >= 2:
		return 0.0
	var v: float = _peso(m, t["ped"]) / 4.0
	v *= [1.9, 1.25, 0.85, 0.6, 0.42, 0.3][mini(_vita_u(m, t["ped"], _vite(m)), 5)]
	if u.get("r", 0) == 1:
		v *= 1.8
	if u["st"] == 0:
		v *= 0.7
	return v

func _pregio(m: Motore, g: int, k: String) -> float:
	var t: Dictionary = Motore.D["tipi"][k]
	if t["ped"] == "" or not m.S["u"].has(t["ped"]):
		return 0.0 if t["az"].is_empty() else 1.1
	return super._pregio(m, g, k)

func _prob_area(m: Motore, g: int, c: int, i: int, t: int) -> float:
	var ms := m as MotoreStalingrad
	var az: Dictionary = m.azione(c, i)
	var b: String = Motore.tipo_di(c)["ped"]
	var da: int = m.pos_azione(b) if b != "" else -2
	var l: Array = ms._bersagli_tessera(g, t, az["a"] != "bomba", false)
	if l.is_empty():
		return 0.3
	var p := 0.0
	for q in l:
		var a: String = "bomba" if az["a"] == "bomba" else ("sopprimi" if az["a"] == "sopprimi" else "attacca")
		p += Motore.probabilita(az["x"], ms.serve(a, da, q))
	return p / l.size()
