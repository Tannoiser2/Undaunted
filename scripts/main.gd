extends Control
## Undaunted: menu, scelta della missione, tavolo di gioco, IA, due sullo stesso schermo, online,
## TV e telefoni, campagna, tutorial, regolamento e replay finale.

const M := preload("res://scripts/motore.gd")

var mappa: Mappa
var altra_mappa: Mappa = null      # la vista che in questo momento non si usa (2D o 3D)
var radice: Control
var sopra: Control            # dadi, carte rivelate, avvisi
var fondo: TextureRect
var rete: Rete
var par := {}
var schermo := "menu"
var sporco := true
var W := 1600.0
var H := 1000.0

# impostazioni della nuova partita
var gruppo := "normandia"     # normandia, africa, rinforzi, piu
var sc_id := "N01"
var modo := "ia"              # ia, locale, online, tv, assisti
var lato := 0
var livello := 1

# partita
var m: Motore = null
var posti: Array = []         # per giocatore {tipo, nome, slot}
var ia: Array = [null, null]
var pensa := false
var attesa := 0.0
var diario: Array = []        # {g, s}
var coda: Array = []          # eventi da mostrare
var t_ev := 0.0
var vetrina := {}             # carta mostrata nella colonna di destra {g, c, a}
var esito_dadi := {}          # ultimo tiro mostrato
var rivela := {}              # iniziativa rivelata
var sel := {}                 # ordine in costruzione {c, o, x, ...}
var consiglio := ""
var c_ia: IA = null
var pannello_ap := ""         # riserve, diario, opzioni, veicolo:<id>, fine
var coperto := false          # due sullo stesso schermo: aspetta che l'altro prenda il posto
var chi_vede := 0
var storia: Array = []        # per il replay {S, ev}
var replay := {}
var salvato := ""
var versione := 0
var guidata := false          # consigli automatici a ogni decisione
var tabella: Array = []        # punti mostrati in alto, aggiornati insieme alla mappa
var registro := {}             # log completo della partita, per studiarla e addestrare l'IA
var equilibrio := false      # forze equilibrate invece di quelle del libro
var tut := {}                 # tutorial in corso
var pagina := 0
var ritorno := "menu"
var campagna := {}
var camp_st := {}               # campagna di Stalingrad (scripts/campagna_st.gd)
var st_rapporto := {}           # resoconto dell'ultima Fase di campagna
var st_modo := "ia"

# online
var stanza_posti := {}
var ospite := false
var osp := {"codice": "", "nome": "", "stato": "", "slot": -1, "g": -1, "v": -1}
var inviato := false

func _ready() -> void:
	M.prepara()
	UI.prepara()
	var th := Theme.new()
	th.default_font = UI.testo_f
	theme = th
	set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo = TextureRect.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	mappa = _nuova_mappa(false)
	radice = Control.new()
	radice.set_anchors_preset(Control.PRESET_FULL_RECT)
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(radice)
	sopra = Control.new()
	sopra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sopra)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	par = rete.parametri()
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			par[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			par[a] = "1"
	salvato = rete.carica("undaunted_salvato") if rete.web else _leggi_file("user://salvato.json")
	var cc := rete.carica("undaunted_campagna") if rete.web else _leggi_file("user://campagna.json")
	if cc != "":
		var d = JSON.parse_string(cc)
		if d is Dictionary:
			campagna = M.interi(d)
	var cs := rete.carica("undaunted_stalingrado") if rete.web else _leggi_file("user://stalingrado.json")
	if cs != "":
		var d = JSON.parse_string(cs)
		if d is Dictionary:
			camp_st = M.interi(d)
	if par.has("s"):
		osp["codice"] = str(par["s"]).to_upper().left(4)
		osp["nome"] = rete.carica("undaunted_nome")
		schermo = "entra"
	bot_mostra = clampi(int(par.get("botvista", rete.carica("undaunted_bot_mostra") if rete.web else _leggi_file("user://bot_mostra.json"))), 0, 2)
	if (rete.carica("undaunted_vista") if rete.web else _leggi_file("user://vista.json")) == "3d" or par.get("vista", "") == "3d":
		_cambia_vista(true)
	if rete.web:
		rete.inizia()
	get_viewport().size_changed.connect(func(): sporco = true)
	if par.has("prova"):
		_prova.call_deferred(str(par["prova"]))

func _nuova_mappa(tre: bool) -> Mappa:
	var q: Mappa = Mappa3D.new() if tre else Mappa.new()
	q.font = UI.forte
	q.font_t = UI.stencil
	q.visible = false
	add_child(q)
	move_child(q, fondo.get_index() + 1)
	q.tessera_cliccata.connect(_clic_tessera)
	q.pedina_cliccata.connect(_clic_pedina)
	return q

## passa dalla mappa disegnata alla vista 3D e viceversa, anche a metà partita
func _cambia_vista(tre: bool) -> void:
	if (mappa is Mappa3D) == tre:
		return
	var prima := mappa
	mappa = altra_mappa if altra_mappa != null else _nuova_mappa(tre)
	altra_mappa = prima
	prima.visible = false
	mappa.position = prima.position
	mappa.size = prima.size
	mappa.margine_sotto = prima.margine_sotto
	mappa.per = prima.per
	mappa.veloce = prima.veloce
	mappa.visible = schermo == "tavolo"
	if prima.m != null and not prima.S.is_empty():
		mappa.m = null
		mappa.mostra(prima.m, prima.S)
	for k in ["ev_tessere", "ev_pedine", "ev_via", "ev_bordi", "scelta"]:
		mappa.set(k, prima.get(k))
	sporco = true

func _leggi_file(p: String) -> String:
	return FileAccess.open(p, FileAccess.READ).get_as_text() if FileAccess.file_exists(p) else ""
func _scrivi_file(p: String, t: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(t)
func _conserva(k: String, t: String) -> void:
	if rete.web:
		rete.salva("undaunted_" + k, t)
	else:
		_scrivi_file("user://%s.json" % k, t)

# ============================================================================ ciclo
func _process(d: float) -> void:
	if not replay.is_empty():
		_passo_replay(d)
	elif schermo == "tavolo" and m != null:
		_passo_eventi(d)
		if coda.is_empty() and t_ev <= 0.0 and not ospite:
			_turno_ia(d)
			_passo_consiglio()
	if sporco:
		sporco = false
		ridisegna()

func _attori() -> Array:
	return m.attori() if m != null else []

## il giocatore comandato adesso da questo schermo (-1 = nessuno)
func _io() -> int:
	if m == null or m.S["fase"] == "fine" or not replay.is_empty() or not coda.is_empty() or t_ev > 0.0:
		return -1
	if ospite:
		return osp["g"] if _attori().has(osp["g"]) and not inviato else -1
	for g in _attori():
		if posti[g]["tipo"] == "umano":
			if modo == "locale" and (coperto or g != chi_vede):
				continue
			return g
	return -1

# ---------------------------------------------------------------------------- il BOT a carte scoperte
const T_MOSTRA := ["nascoste", "visibili", "passo passo"]
var bot_mostra := 0           # 0 nascoste, 1 visibili con ritmo automatico, 2 si va avanti con un tocco
var bot_viste: Array = []     # decisioni ancora da mostrare: {tr, testo, cmd}
var bot_vista := {}           # quella nella colonna di destra
var bot_attende := false      # è mostrata ma non ancora eseguita
var bot_t := 0.0

func _bot_attivo() -> bool:
	return bot_mostra > 0 and not ospite and m != null and replay.is_empty() and m.S.get("solo", [0, 0]).has(1)

func _bot_a_passi() -> bool:
	return bot_mostra == 2 and not modo in ["tv", "assisti"]

func _cambia_mostra() -> void:
	bot_mostra = (bot_mostra + 1) % 3
	_conserva("bot_mostra", str(bot_mostra))
	bot_t = 0.6
	sporco = true

## prepara la spiegazione: le carte che non hanno trovato una riga valida, poi quella che agisce
func _bot_mostra(b: Bot) -> void:
	bot_viste = []
	for tr in b.tracce:
		if tr["riga"] < 0 and not tr["righe"].is_empty():
			var dopo: bool = tr["righe"].values().has("dopo")
			bot_viste.append({"tr": tr, "testo": "Rimandata: la risolve dopo tutte le altre." if dopo else "Nessuna riga vale: la carta va persa.", "cmd": {}})
	if b.scelta["t"] != "fine":
		var tr: Dictionary = b.tracce[-1] if not b.tracce.is_empty() and b.tracce[-1]["c"] == b.scelta["c"] else {"c": b.scelta["c"], "g": m.S["turno"], "tipo": M.chiave(b.scelta["c"]).substr(3, 2), "righe": {}, "riga": -1, "dado": 0, "meta": "", "nota": ""}
		bot_viste.append({"tr": tr, "testo": Bot.spiega(m, b.scelta), "cmd": b.scelta})
	else:
		bot_viste.append({"tr": {}, "testo": "", "cmd": b.scelta})
	_bot_avanti()

func _bot_avanti() -> void:
	if bot_attende and not bot_vista.is_empty() and not bot_vista["cmd"].is_empty():
		bot_attende = false
		_esegui(bot_vista["cmd"])
		attesa = 0.3
		return
	bot_attende = false
	if bot_viste.is_empty():
		return
	var v: Dictionary = bot_viste.pop_front()
	if v["tr"].is_empty():
		_esegui(v["cmd"])
		attesa = 0.4
		return
	bot_vista = v
	bot_attende = true
	bot_t = 1.7 if v["cmd"].is_empty() else 2.8
	rete.suono("carta")
	_pulisci_scelta()
	var ped: String = M.tipo_di(v["tr"]["c"])["ped"]
	if ped != "":
		mappa.scelta = _visto(ped)
	var x = v["cmd"].get("x")
	if x is Dictionary and x.has("p"):
		mappa.ev_tessere[x["p"][-1]] = C_VERDE
	elif x is Dictionary and x["b"] != "str":
		mappa.ev_pedine[x["b"]] = {"c": C_ROSSO, "s": "%d%%" % roundi(v["cmd"].get("pr", 0.0) * 100)}
	elif x is Dictionary and ped != "":
		mappa.ev_tessere[m.pos_azione(ped)] = C_ROSSO
	elif x is Array:
		for t in x:
			if t is int and t >= 0:
				mappa.ev_tessere[t] = C_VERDE
	elif x is int and x >= 0 and x < m.adj.size():
		mappa.ev_tessere[x] = C_ROSSO
	sporco = true

## colonna di destra: la carta, la decisione in chiaro e la scheda con le righe scartate e quella seguita
func _d_bot(n: Control, r: Rect2) -> void:
	var w := r.size.x - 24
	var tr: Dictionary = bot_vista["tr"]
	var fa: String = m.sc["faz"][tr["g"]]
	var tit := UI.pannello(n, Rect2(12, 8, w, 34), UI.FAZ[fa], Color.TRANSPARENT, 0, 3)
	UI.scritta(tit, Rect2(8, 0, w - 16, 34), "BOT: " + M.tipo_di(tr["c"])["nome"], 22, Color(1, 0.98, 0.93), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	var ch := 184.0
	var cw := ch * 455 / 631
	_carta(n, Rect2(12, 48, cw, ch), tr["c"])
	# la decisione
	var q := UI.pannello(n, Rect2(20 + cw, 48, w - cw - 8, ch), Color(0.97, 0.95, 0.88), Color(1, 0.86, 0.35) if bot_attende else Color.TRANSPARENT, 3, 6)
	var qw := w - cw - 28
	var capo: String = "Riga " + Bot.ROMANI[tr["riga"]] if tr["riga"] >= 0 else ("Carta persa" if bot_vista["cmd"].is_empty() and not tr["righe"].values().has("dopo") else "Carta")
	if tr["dado"] > 0:
		capo += ", dado %d" % tr["dado"]
	UI.scritta(q, Rect2(10, 4, qw, 30), capo, 23, Color(0.62, 0.16, 0.08), UI.stencil)
	var t: String = bot_vista["testo"]
	if tr["meta"] != "":
		t += "\nMeta " + tr["meta"] + "."
	if tr["nota"] != "":
		t += "\n" + tr["nota"]
	var corpo := 23
	while corpo > 12 and _alto_testo(t, qw, corpo) > ch - 42:
		corpo -= 1
	UI.scritta(q, Rect2(10, 36, qw, ch - 40), t, corpo, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
	# la scheda
	var y0 := 48 + ch + 8
	var alto := r.size.y - y0 - 58
	var s := Bot.scheda(tr["tipo"], Bot.numero(m.sc), fa)
	var testi: Array = s.get("linee", []).map(func(l):
		var z := Bot.testo_riga(l)
		var tutto: String = (z[0] + ": " if z[0] != "" else "") + z[1]
		return tutto.left(1).to_upper() + tutto.substr(1))
	var tw := w - 40 - 70
	var intere := true
	var alt := func(i: int, cc: int, tutte: bool) -> float: return _alto_testo(testi[i], tw - 10, cc) if tutte or i == tr["riga"] else float(cc + 8)
	corpo = 19
	while testi.size() > 0:
		var tot := 0.0
		for i in testi.size():
			tot += alt.call(i, corpo, intere) + 7
		if tot <= alto:
			break
		corpo -= 1
		if corpo < 15 and intere:
			# non ci sta tutta: per esteso resta solo la riga seguita, le altre su una riga sola
			intere = false
			corpo = 18
		elif corpo < 11:
			break
	var y := y0
	for i in testi.size():
		var a: float = alt.call(i, corpo, intere)
		var esito: String = tr["righe"].get(i, "")
		var si: bool = i == tr["riga"]
		var p := UI.pannello(n, Rect2(12, y, w, a + 4), Color(1, 0.9, 0.55) if si else (Color(0.97, 0.95, 0.88, 0.32) if esito != "" else Color(0.97, 0.95, 0.88, 0.62)), Color(0.85, 0.5, 0.05), 3 if si else 0, 4)
		var tinta: Color = UI.c("inch") if si or esito == "" else Color(1, 0.97, 0.88, 0.8)
		UI.scritta(p, Rect2(2, 0, 36, a + 4), Bot.ROMANI[i], corpo, Color(0.62, 0.16, 0.08) if si else tinta, UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		var testo: String = testi[i]
		if not intere and not si:
			testo = testo.replace("\n", " ")
			var largo := func(z: String) -> float: return UI.testo_f.get_string_size(z, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
			if largo.call(testo) > tw - 10:
				while testo.length() > 4 and largo.call(testo + "...") > tw - 10:
					testo = testo.left(-1)
				testo += "..."
		UI.scritta(p, Rect2(40, 1, tw - 6, a + 2), testo, corpo, tinta, UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, intere or si)
		UI.scritta(p, Rect2(w - 72, 0, 68, a + 4), {"si": "seguita", "falsa": "non vale", "no": "non può", "dopo": "rimanda"}.get("si" if si else esito, ""), mini(corpo, 15), Color(0.62, 0.16, 0.08) if si else tinta, UI.forte, HORIZONTAL_ALIGNMENT_RIGHT)
		y += a + 7
	UI.zona(n, Rect2(12, 8, w, r.size.y - 66), func():
		bot_scelta = tr["tipo"]
		_apri("bot"))
	var bw := (w - 8) / 2
	UI.bottone(n, Rect2(12, r.size.y - 52, bw, 46), "Ritmo: " + ("a tocco" if _bot_a_passi() else "da solo"), func():
		bot_mostra = 1 if bot_mostra == 2 else 2
		_conserva("bot_mostra", str(bot_mostra))
		sporco = true, "", 20, not modo in ["tv", "assisti"])
	UI.bottone(n, Rect2(20 + bw, r.size.y - 52, bw, 46), "Avanti", func(): _bot_avanti(), "rosso", 23, bot_attende)

func _turno_ia(d: float) -> void:
	if bot_attende:
		if pannello_ap == "" and mappa.ferma():
			bot_t -= d
		if not _bot_attivo() or (bot_t <= 0.0 and not _bot_a_passi()):
			_bot_avanti()
		return
	if not bot_viste.is_empty():
		_bot_avanti()
		return
	if m.S["fase"] == "fine" or (not tut.is_empty() and not tut.get("libero", false)):
		return
	var g := -1
	for q in _attori():
		if posti[q]["tipo"] == "ia":
			g = q
			break
	if g < 0:
		pensa = false
		return
	attesa -= d
	if attesa > 0.0 or not mappa.ferma():
		return
	if m.S["fase"] != "turno":
		_esegui(ia[g].decidi(m, g))
		attesa = 0.5
		return
	if not pensa:
		pensa = true
		ia[g].inizia(m, g)
	if ia[g].passo(12):
		pensa = false
		if ia[g] is Bot and ia[g].scelta.has("c") and ia[g].scelta.get("i", 0) != M.RIPRENDI:
			diario.append({"g": g, "s": "BOT, scheda %s, riga %s." % [Bot.NOMI[M.chiave(ia[g].scelta["c"]).substr(3, 2)], Bot.ROMANI[ia[g].ultima]]})
		if ia[g] is Bot and _bot_attivo():
			_bot_mostra(ia[g])
			return
		_esegui(ia[g].scelta)
		attesa = 0.55

# ============================================================================ esecuzione degli ordini
func _esegui(cmd: Dictionary) -> bool:
	if m == null:
		return false
	var prima := _attori()
	if ospite:
		inviato = true
		rete.atto(osp["slot"], "c", JSON.stringify(cmd))
		_pulisci_scelta()
		sporco = true
		return true
	var att: int = cmd.get("g", m.S["turno"])
	if not tut.is_empty() and not tut.get("libero", false) and not tut.get("auto", false):
		if not _tut_lecito(cmd):
			_avviso("Segui il passo del tutorial: è scritto nel riquadro in alto.")
			rete.suono("no")
			return false
	var caso := str(m.rng.state)
	var round_ora: int = m.S["round"]
	var ev := m.esegui(cmd)
	if not ev.is_empty() and not registro.is_empty():
		var riga := {"r": round_ora, "g": att, "chi": posti[att]["tipo"] if att >= 0 and att < posti.size() else "", "cmd": cmd, "caso": caso}
		var dadi := ev.filter(func(e): return e["e"] == "dadi")
		if not dadi.is_empty():
			riga["dadi"] = dadi
		registro["ordini"].append(riga)
	if ev.is_empty():
		push_warning("ordine non lecito: " + str(cmd))
		return false
	if storia.size() < 1500:
		storia.append({"S": _foto(), "ev": ev.filter(func(e): return e["e"] != "testo")})
	for e in ev:
		if e["e"] == "testo":
			diario.append({"g": e["g"], "s": e["s"]})
	coda.append_array(ev)
	_pulisci_scelta()
	consiglio = ""
	c_ia = null
	versione += 1
	if modo == "locale" and m.S["fase"] != "fine":
		var ora := _attori()
		if not ora.is_empty() and not ora.has(chi_vede):
			coperto = true
	if m.S["fase"] == "fine":
		_fine_partita()
	elif tut.is_empty():
		_salva()
	_pubblica(ev)
	if not tut.is_empty():
		_tut_fatto(cmd)
	sporco = true
	return true

## fotografia leggera dello stato, per il replay
func _foto() -> Dictionary:
	return {"u": m.S["u"].duplicate(true), "v": m.S["v"].duplicate(true), "ct": m.S["ct"].duplicate(true), "ob": m.S["ob"].duplicate(), "str": m.S["str"].duplicate(),
		"mine": m.S["mine"].duplicate(true), "p": [{"mira": m.S["p"][0]["mira"]}, {"mira": m.S["p"][1]["mira"]}], "nasc": "", "round": m.S["round"], "sc": m.S["sc"]}

func _pulisci_scelta() -> void:
	sel = {}
	mappa.ev_tessere = {}
	mappa.ev_pedine = {}
	mappa.ev_via = []
	mappa.ev_bordi = []
	mappa.scelta = ""

const DURATA := {"dadi": 1.15, "ferita": 0.55, "eliminata": 0.8, "distrutto": 0.9, "danno": 0.45, "muovi": 0.28, "iniziativa": 2.3, "gioca": 0.45, "controllo": 0.5,
	"soppressa": 0.55, "demolita": 0.8, "bomba": 0.5, "fuga": 0.8, "riparo": 0.35, "ripresa": 0.4, "schiera": 0.3, "rinforza": 0.35, "mina": 0.3, "mira": 0.4, "esplora": 0.15}

func _passo_eventi(d: float) -> void:
	if t_ev > 0.0:
		t_ev -= d
		if t_ev <= 0.0:
			if not rivela.is_empty():
				rivela = {}
				sporco = true
			if coda.is_empty():
				esito_dadi = {}
				_aggiorna_mappa()
				sporco = true
		return
	if coda.is_empty():
		return
	while not coda.is_empty() and t_ev <= 0.0:
		var e: Dictionary = coda.pop_front()
		_mostra_evento(e)
		t_ev = DURATA.get(e["e"], 0.0)
		if modo == "assisti":
			t_ev *= 0.8
	if coda.is_empty() and t_ev <= 0.0:
		_aggiorna_mappa()
		sporco = true

func _mostra_evento(e: Dictionary) -> void:
	match e["e"]:
		"gioca", "riparo":
			vetrina = {"g": e["g"], "c": e["c"], "a": e.get("a", "riparo")}
			if not bot_vista.is_empty() and bot_vista["tr"]["g"] != e["g"]:
				bot_vista = {}
			esito_dadi = {}
			rete.suono("carta")
			sporco = true
		"iniziativa":
			rivela = e
			rete.suono("turno")
			sporco = true
		"muovi", "schiera":
			_aggiorna_mappa()
			rete.suono("motore" if (e["b"] as String).begins_with("v_") else "passo")
		"dadi":
			esito_dadi = e
			var da := mappa.punto_di(e["chi"]) if e["chi"] != "" else Vector2.INF
			var alt := {"b": e["b"], "d": 0.9, "chi": e["chi"], "az": e["az"]}
			if da != Vector2.INF:
				alt["da"] = da
			mappa.effetto("sparo", e["t"], alt)
			rete.suono({"sopprimi": "raffica", "bombarda": "botto", "bomba": "botto", "granata": "botto", "anticarro": "cannone", "demolisci": "botto", "mina": "botto"}.get(e["az"], "sparo"))
			sporco = true
		"ferita":
			mappa.effetto("colpo", e["t"], {"b": e["b"], "s": "-1  " + M.nome_soldato(e["c"])})
			rete.suono("colpo")
		"eliminata":
			mappa.effetto("boom", e["t"], {"b": e["b"], "s": "Fuori combattimento"})
			_aggiorna_mappa()
			rete.suono("colpo")
		"danno":
			mappa.effetto("colpo", e["t"], {"b": e["b"], "s": "Danno %d" % e["d"]})
			_aggiorna_mappa()
		"distrutto":
			mappa.effetto("boom", e["t"], {"b": e["b"], "s": "Distrutto"})
			_aggiorna_mappa()
			rete.suono("botto")
		"demolita":
			mappa.effetto("boom", e["t"], {"s": "Distrutta"})
			_aggiorna_mappa()
			rete.suono("botto")
		"soppressa":
			mappa.effetto("onda", e["t"], {"b": e["b"], "s": "Soppressa", "c": Color(0.95, 0.75, 0.2)})
			_aggiorna_mappa()
		"ripresa":
			mappa.effetto("onda", e["t"], {"b": e["b"], "s": "Di nuovo pronta", "c": Color(0.5, 0.9, 0.5)})
			_aggiorna_mappa()
		"controllo":
			mappa.effetto("onda", e["t"], {"s": "Controllo", "c": UI.FAZ[m.sc["faz"][e["g"]]].lightened(0.3)})
			_aggiorna_mappa()
			rete.suono("bandiera")
		"esplora":
			_aggiorna_mappa()
			mappa.effetto("onda", e["t"], {"c": Color(1, 1, 1), "d": 0.7})
		"bomba":
			mappa.effetto("boom", e["t"], {"d": 1.0})
			rete.suono("botto")
		"fuga":
			mappa.effetto("onda", e["t"], {"s": "In salvo", "c": Color(0.5, 0.9, 0.5)})
			_aggiorna_mappa()
		"riparato":
			mappa.effetto("onda", e["t"], {"b": e["b"], "s": "Riparato", "c": Color(0.5, 0.9, 0.5)})
			_aggiorna_mappa()
		"mina", "mira", "veicolo", "fumo", "vigila":
			_aggiorna_mappa()
		"rotta":
			mappa.effetto("onda", e["t"], {"b": e["b"], "s": "In rotta", "c": Color(0.95, 0.4, 0.3)})
			_aggiorna_mappa()
			rete.suono("colpo")
		"aggiramento":
			_aggiorna_mappa()
			mappa.adatta()
			rete.suono("turno")
		"missione":
			mappa.effetto("onda", e["t"], {"s": "Punto missione", "c": Color(1.0, 0.82, 0.25)})
			_aggiorna_mappa()

func _aggiorna_mappa() -> void:
	if m == null:
		return
	mappa.per = _punto_vista()
	mappa.mostra(m, m.S)
	var t := [m.stato_obiettivo(0), m.stato_obiettivo(1)]
	if t != tabella:
		tabella = t
		sporco = true

## di chi si vedono le informazioni su questo schermo
func _punto_vista() -> int:
	if ospite:
		return osp["g"]
	if modo == "tv" or modo == "assisti":
		return -1
	if modo == "locale":
		return chi_vede
	for g in 2:
		if posti[g]["tipo"] == "umano":
			return g
	return -1

# ============================================================================ nuova partita, salvataggio, fine
func _nuova() -> void:
	m = Motore.crea(sc_id)
	m.nuova(sc_id, -1, M.aiuto_per(sc_id) if equilibrio and campagna.get("attiva", false) != true else [])
	m.muto = false
	posti = []
	var nomi_ia := {"us": "Ten. Harper", "ge": "Lt. Brandt", "lr": "Cap. Wilder", "it": "Ten. Morelli", "br": "Sorv. Yolonda", "lf": "Cap. Wagner", "su": "Ten. Volkov", "de": "Lt. Hoffmann"}
	for g in 2:
		var tipo := "ia"
		var nome: String = nomi_ia[m.sc["faz"][g]]
		var slot := -1
		if modo == "locale" or ((modo == "ia" or modo == "online") and g == lato):
			tipo = "umano"
			nome = "Tu" if modo != "locale" else m.faz(g)
		elif modo == "online" and stanza_posti.size() > 0:
			tipo = "online"
			slot = stanza_posti.keys()[0]
			nome = stanza_posti[slot]["nome"]
		elif modo == "tv" and stanza_posti.has(g):
			tipo = "telefono"
			slot = g
			nome = stanza_posti[g]["nome"]
		posti.append({"tipo": tipo, "nome": nome, "slot": slot})
	_fai_ia(true)
	diario = []
	storia = [{"S": _foto(), "ev": []}]
	_apri_registro()
	_avvia_tavolo()
	_salva()
	_pubblica([])

## gli avversari guidati dal computer: IA oppure il BOT del gioco in solitario
func _fai_ia(nuova: bool) -> void:
	ia = []
	var so := [0, 0]
	for g in 2:
		if livello == 3 and posti[g]["tipo"] == "ia" and Bot.disponibile(m.sc, g):
			ia.append(Bot.new(2))
			so[g] = 1
		else:
			ia.append(IA.per(m, mini(livello, 2)))
	if nuova:
		m.prepara_solo(so)

func _avvia_tavolo() -> void:
	bot_viste = []
	bot_vista = {}
	bot_attende = false
	tabella = []
	coda = []
	t_ev = 0.0
	vetrina = {}
	esito_dadi = {}
	rivela = {}
	replay = {}
	pannello_ap = ""
	consiglio = ""
	c_ia = null
	pensa = false
	attesa = 0.6
	coperto = false
	UI.tema = m.sc["gioco"]
	if modo == "locale":
		chi_vede = _attori()[0] if not _attori().is_empty() else 0
		coperto = true
	schermo = "tavolo"
	_pulisci_scelta()
	mappa.m = null
	_aggiorna_mappa()
	sporco = true

func _salva(via := false) -> void:
	if via or modo == "online" or modo == "assisti" or ospite:
		if via:
			salvato = ""
			_conserva("salvato", "")
			rete.salva_remoto("")
		return
	var d := {"S": m.S, "modo": modo, "posti": posti, "livello": livello, "diario": diario.slice(-30), "guidata": guidata, "stanza": rete.codice if modo == "tv" else "", "registro": registro}
	salvato = JSON.stringify(d)
	_conserva("salvato", salvato)
	rete.salva_remoto(salvato)

func _riprendi() -> void:
	var d = JSON.parse_string(salvato)
	if not d is Dictionary or not d.has("S"):
		return
	d = M.interi(d)
	m = Motore.crea(str(d["S"]["sc"]))
	m.ripristina(d["S"])
	sc_id = m.S["sc"]
	modo = d["modo"]
	posti = d["posti"]
	livello = d["livello"]
	diario = d["diario"]
	guidata = d.get("guidata", false)
	registro = d.get("registro", {})
	_fai_ia(false)
	storia = [{"S": _foto(), "ev": []}]
	if modo == "tv":
		rete.avvia(d.get("stanza", ""))
	_avvia_tavolo()

func _fine_partita() -> void:
	_salva(true)
	pannello_ap = "fine"
	var v: int = m.S["esito"]["v"]
	var bene: bool = modo in ["locale", "tv", "assisti"] or posti[v]["tipo"] == "umano"
	rete.suono("vittoria" if bene else "sconfitta")
	if not campagna.is_empty() and campagna.get("attiva", false) and not m is MotoreStalingrad:
		campagna["ris"].append({"sc": sc_id, "v": v, "perd": m.S["esito"]["perd"], "round": m.S["round"]})
		campagna["attiva"] = false
		_conserva("campagna", JSON.stringify(campagna))
	if m is MotoreStalingrad and camp_st.get("attiva", false) and camp_st.get("id", "") == m.S["sc"]:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		st_rapporto = CampagnaST.fine_scenario(camp_st, m.S, m.sc["faz"][v], rng)
		camp_st["attiva"] = false
		camp_st["rapporto"] = st_rapporto
		_salva_st()

# ============================================================================ consigli
func _passo_consiglio() -> void:
	var g := _io()
	if g < 0:
		return
	if guidata and consiglio == "" and c_ia == null:
		_chiedi_consiglio()
	if c_ia != null and m.S["fase"] == "turno":
		if c_ia.passo(10):
			consiglio = "Consiglio: " + _descrivi(g, c_ia.scelta)
			c_ia = null
			sporco = true

func _chiedi_consiglio() -> void:
	var g := _io()
	if g < 0:
		return
	c_ia = IA.per(m, 2)
	if m.S["fase"] == "turno":
		c_ia.inizia(m, g)
	else:
		var cmd := c_ia.decidi(m, g)
		c_ia = null
		consiglio = "Consiglio: " + _descrivi(g, cmd)
		sporco = true

func _descrivi(_g: int, cmd: Dictionary) -> String:
	match cmd["t"]:
		"ini":
			var t := M.tipo_di(cmd["c"])
			return "offri %s (%d) per l'iniziativa. %s" % [_nome_c(cmd["c"]), t["ini"], "Muovere per primo adesso conta." if t["ini"] >= 6 else "Tieni in mano le carte che ti servono di più."]
		"fine":
			return "chiudi il turno: nessun altro ordine migliora la situazione."
		"posa":
			return "posa sulla tessera %s." % m.nome_tessera(cmd["x"])
		"vei":
			return "%s: %s." % [_nome_c(cmd["c"]), {"sali": "fallo salire su " + M.nome_pedina(cmd["v"]), "scendi": "fallo scendere dal veicolo", "sposta": "cambia posto nel veicolo"}[cmd["m"]]]
	if cmd["i"] == M.RIPARO:
		return "metti al riparo %s: ti serve poco e alleggerisci il mazzo." % _nome_c(cmd["c"])
	if cmd["i"] == M.RIPRENDI:
		return "gioca %s per far riprendere l'unità soppressa." % _nome_c(cmd["c"])
	if cmd["i"] == M.SCAMBIA:
		return "%s: scambia il posto con %s." % [_nome_c(cmd["c"]), M.nome_pedina(cmd["x"])]
	var a: String = m.azione(cmd["c"], cmd["i"])["a"]
	var s := "%s, azione %s" % [_nome_c(cmd["c"]), M.NOMI_AZ[a]]
	var x = cmd.get("x")
	match a:
		"muovi", "esplora", "infiltra", "guida":
			if x is Array and not x.is_empty():
				s += " fino a " + (m.nome_tessera(x[-1]) if x[-1] >= 0 else "fuori dal campo (fuga)")
		"attacca", "sopprimi", "anticarro", "mitraglia", "demolisci":
			s += " contro " + ("la struttura" if x["b"] == "str" else M.nome_pedina(x["b"]))
		"rinforza", "aereo":
			s += ": " + ", ".join(x.map(func(k): return _nome_k(k)))
		"ispira":
			s += " su " + _nome_c(x[0])
		"naviga", "sorveglia":
			s += " su " + ", ".join(x.map(m.nome_tessera))
		"dirigi":
			s += ": %s fino a %s" % [M.nome_pedina(x["b"]), m.nome_tessera(x["p"][-1]) if x["p"][-1] >= 0 else "la fuga"]
		"punta":
			s += " sulla tessera " + m.nome_tessera(x)
	var perche: String = {"rinforza": " Più copie di un'unità significano più resistenza.", "comanda": " Più carte in mano, più ordini.", "controlla": " Sono punti obiettivo.", "ricognizione": " Via la Nebbia dal mazzo.",
		"nascondi": " Rallenti il mazzo avversario.", "sopprimi": " Un'unità soppressa perde un ordine.", "esplora": " Apri la strada ai Fucilieri."}.get(a, "")
	return s + "." + perche

func _nome_k(k: String) -> String:
	var t: Dictionary = M.D["tipi"][k]
	if t.has("des"):
		return t["nomi"][0]
	return t["nome"] + (" " + t["sq"] if t["sq"] != "" else "")
func _nome_c(c: int) -> String:
	return _nome_k(M.chiave(c))

# ============================================================================ scelta degli ordini
func _scegli_carta(c: int) -> void:
	var g := _io()
	if g < 0:
		return
	rete.suono("tocca")
	if sel.get("c", -1) == c and not sel.has("o"):
		_pulisci_scelta()
	else:
		_pulisci_scelta()
		sel = {"c": c}
		var b: String = M.tipo_di(c)["ped"]
		if b != "" and m.S["u"][b]["st"] == 1:
			mappa.scelta = b if m.S["u"][b]["v"] == "" else m.S["u"][b]["v"]
	sporco = true

func _opzioni() -> Array:
	var g := _io()
	return m.opzioni_carta(g, sel["c"]) if g >= 0 and sel.has("c") and m.S["fase"] == "turno" else []

func _scegli_azione(o: Dictionary) -> void:
	rete.suono("tocca")
	mappa.ev_tessere = {}
	mappa.ev_pedine = {}
	mappa.ev_via = []
	mappa.ev_bordi = []
	sel = {"c": sel["c"], "o": o, "x": []}
	if o["m"] == "no":
		_manda(null)
		return
	if o["m"] == "unita" and o["l"].size() == 1:
		_manda(o["l"][0])
		return
	if o["m"] == "mina":
		var tipi: Array = []
		for q in o["l"]:
			if not tipi.has(q[1]):
				tipi.append(q[1])
		sel["tipi"] = tipi
		sel["tipo"] = tipi[0]
	_evidenzia()
	sporco = true

func _manda(x) -> void:
	var cmd := {"t": "az", "c": sel["c"], "i": sel["o"]["i"]}
	if x != null:
		cmd["x"] = x
	_esegui(cmd)

const C_VERDE := Color(0.45, 0.95, 0.4)
const C_ROSSO := Color(1.0, 0.32, 0.2)
const C_ORO := Color(1.0, 0.82, 0.25)

func _evidenzia() -> void:
	mappa.ev_tessere = {}
	mappa.ev_pedine = {}
	mappa.ev_bordi = []
	mappa.ev_via = []
	var o: Dictionary = sel["o"]
	var x: Array = sel["x"] if sel["x"] is Array else []
	match o["m"]:
		"passi":
			mappa.ev_via = x
			for w in o["l"]:
				if w.size() > x.size() and w.slice(0, x.size()) == x and w[x.size()] >= 0:
					mappa.ev_tessere[w[x.size()]] = C_VERDE
		"meta":
			for w in o["l"]:
				if not w.is_empty() and w[-1] >= 0:
					mappa.ev_tessere[w[-1]] = C_VERDE
		"dirigi":
			if sel.has("b"):
				mappa.scelta = sel["b"]
				for w in o["l"]:
					if w["b"] == sel["b"] and w["p"][-1] >= 0:
						mappa.ev_tessere[w["p"][-1]] = C_VERDE
			else:
				for w in o["l"]:
					mappa.ev_pedine[_visto(w["b"])] = {"c": C_VERDE, "s": ""}
		"bersaglio":
			for w in o["l"]:
				if w["b"] == "str" and m.cal():
					mappa.ev_tessere[int(w["o"])] = C_ROSSO
				elif w["b"] == "porta":
					var pp: Array = m.S["porte"][int(w["o"])]
					var da := m.pos(M.tipo_di(sel["c"])["ped"])
					mappa.ev_tessere[pp[1] if pp[0] == da else pp[0]] = C_ROSSO
				elif w["b"] == "str":
					mappa.ev_tessere[m.pos(M.tipo_di(sel["c"])["ped"])] = C_ROSSO
				elif (w["b"] as String).contains(":"):
					mappa.ev_tessere[int((w["b"] as String).get_slice(":", 1))] = C_ROSSO
				else:
					mappa.ev_pedine[w["b"]] = {"c": C_ROSSO, "s": "%d%%" % roundi(w["p"] * 100)}
		"tessera":
			for t in o["l"]:
				mappa.ev_tessere[t] = C_ORO
		"unita":
			for b in o["l"]:
				mappa.ev_pedine[_visto(b)] = {"c": C_VERDE, "s": ""}
		"naviga":
			mappa.ev_via = x
			if x.size() < o["x"]:
				for t in m.adj[o["da"]]:
					mappa.ev_tessere[t] = C_VERDE
				for q in x:
					for t in m.adj[q]:
						mappa.ev_tessere[t] = C_VERDE
			for q in x:
				mappa.ev_tessere.erase(q)
		"sorveglia":
			mappa.ev_via = x
			if x.size() < o["x"]:
				for t in o["l"]:
					if not x.has(t):
						mappa.ev_tessere[t] = C_VERDE
		"traccia":
			mappa.ev_via = x
			if x.size() < o["x"]:
				for t in o["l"]:
					if x.has(t):
						continue
					var ok: bool = x.any(func(q): return m.adj[q].has(t)) if not x.is_empty() else o["da"].any(func(q): return q == t or m.adj[q].has(t))
					if ok:
						mappa.ev_tessere[t] = C_VERDE
		"mina":
			for q in o["l"]:
				if q[1] == sel["tipo"]:
					mappa.ev_bordi.append([o["da"], q[0]])
	mappa.queue_redraw()

func _visto(b: String) -> String:
	if not b.begins_with("v_") and m.S["u"][b]["v"] != "":
		return m.S["u"][b]["v"]
	return b

func _clic_tessera(t: int) -> void:
	if schermo != "tavolo" or not replay.is_empty():
		return
	var g := _io()
	if t >= 0 and not sel.has("o") and m.S["fase"] != "posa" and _avv == "" and m.cal():
		_avviso(_info_spazio(t))
	elif t >= 0 and not sel.has("o") and _avv == "" and m is MotoreStalingrad:
		_avviso(_info_tessera_st(t))
	elif t >= 0 and not sel.has("o") and m.S["fase"] != "posa" and _avv == "":
		var q: Dictionary = m.sc["tessere"][t]
		var cop: int = M.D["tessere"][q["id"]][0]
		var info := "Tessera %s: copertura %s" % [m.nome_tessera(t), "3, o 1 da un'altra collina" if cop == 9 else str(cop)]
		if m.accidentata(t):
			info += ", vietata ai veicoli"
		if m.S["ob"][t] > 0:
			info += ", vale %d punt%s" % [m.S["ob"][t], "o" if m.S["ob"][t] == 1 else "i"]
		if q.has("fuga"):
			info += ", da qui si può fuggire"
		if m.S["str"][t] != "":
			info += ", struttura con difesa %d" % M.D["strutture"][m.S["str"][t]][0]
		_avviso(info + ".")
	if g < 0:
		return
	if m.S["fase"] == "posa":
		_clic_posa(t)
		return
	if not sel.has("o"):
		if sel.has("c") and t < 0:
			_pulisci_scelta()
			sporco = true
		return
	var o: Dictionary = sel["o"]
	match o["m"]:
		"passi":
			if not mappa.ev_tessere.has(t):
				return
			sel["x"].append(t)
			var lunghi: Array = o["l"].filter(func(w): return w.size() > sel["x"].size() and w.slice(0, sel["x"].size()) == sel["x"])
			if lunghi.is_empty():
				_manda(sel["x"])
			else:
				_evidenzia()
				sporco = true
		"meta":
			for w in o["l"]:
				if not w.is_empty() and w[-1] == t:
					_manda(w)
					return
		"dirigi":
			if sel.has("b"):
				for w in o["l"]:
					if w["b"] == sel["b"] and w["p"][-1] == t:
						_manda(w)
						return
		"tessera":
			if o["l"].has(t):
				_manda(t)
		"bersaglio":
			if mappa.ev_tessere.has(t) and m.cal():
				var da := m.pos(M.tipo_di(sel["c"])["ped"])
				for w in o["l"]:
					if (w["b"] == "str" and int(w["o"]) == t) or (w["b"] == "porta" and (m.S["porte"][int(w["o"])][0] == t or m.S["porte"][int(w["o"])][1] == t) and t != da):
						_manda({"b": w["b"], "o": w["o"]})
						return
			elif mappa.ev_tessere.has(t) and m is MotoreStalingrad:
				var l: Array = o["l"].filter(func(w): return (w["b"] as String).contains(":") and int((w["b"] as String).get_slice(":", 1)) == t)
				if l.size() == 1:
					_manda({"b": l[0]["b"], "o": ""})
				elif l.size() > 1:
					sel["bersagli_t"] = l
					sporco = true
			elif mappa.ev_tessere.has(t):
				_manda({"b": "str", "o": ""})
		"naviga", "sorveglia", "traccia":
			if sel["x"].has(t):
				sel["x"].erase(t)
				_evidenzia()
				sporco = true
			elif mappa.ev_tessere.has(t):
				sel["x"].append(t)
				if sel["x"].size() >= o["x"]:
					_manda(sel["x"])
				else:
					_evidenzia()
					sporco = true
		"mina":
			var i := mappa.bordo_vicino(mappa.ultimo_clic)
			if i < 0 and t >= 0:
				for q in mappa.ev_bordi.size():
					if mappa.ev_bordi[q][1] == t:
						i = q
			if i >= 0:
				_manda([mappa.ev_bordi[i][1], sel["tipo"]])

func _clic_pedina(b: String) -> void:
	if schermo != "tavolo" or not replay.is_empty():
		return
	var g := _io()
	if sel.has("o") and g >= 0:
		var o: Dictionary = sel["o"]
		match o["m"]:
			"bersaglio":
				var l: Array = o["l"].filter(func(w): return w["b"] == b)
				if l.size() == 1:
					_manda({"b": b, "o": l[0]["o"]})
				elif l.size() > 1:
					sel["vittime"] = l
					sporco = true
				elif mappa.ev_tessere.has(m.pos(b)):
					_clic_tessera(m.pos(b))
				return
			"unita":
				for q in o["l"]:
					if q == b or _visto(q) == b:
						_manda(q)
						return
				return
			"dirigi":
				if not sel.has("b"):
					for w in o["l"]:
						if w["b"] == b:
							sel["b"] = b
							_evidenzia()
							sporco = true
							return
				else:
					_clic_tessera(m.pos(b))
				return
			_:
				_clic_tessera(m.pos(b))
				return
	if b.begins_with("v_"):
		pannello_ap = "veicolo:" + b
		sporco = true
		return
	# toccare una propria pedina sceglie la sua carta in mano
	if g >= 0 and m.S["fase"] == "turno" and m.S["u"][b]["g"] == g:
		for c in m.S["p"][g]["mano"]:
			if M.tipo_di(c)["ped"] == b:
				_scegli_carta(c)
				return
	_avviso(_info(b))

## Stalingrad: com'è fatta una tessera
func _info_tessera_st(t: int) -> String:
	var ms := m as MotoreStalingrad
	var d := ms.dati_t(t)
	var l: Array = ["Tessera %s: copertura %d" % [m.nome_tessera(t), d[0]]]
	if d[2] > 0:
		l.append("edificio (copertura %d contro chi spara da fuori, difesa strutturale %d)" % [d[2], d[3]])
	if d[4] > 0:
		l.append("fortificazione (copertura %d per chi la controlla)" % d[4])
	if d[1] == 1:
		l.append("vietata ai carri")
	if m.S["ob"][t] > 0:
		l.append("vale %d punt%s" % [m.S["ob"][t], "o" if m.S["ob"][t] == 1 else "i"])
	if m.S["mis"][t]:
		l.append("segnalino missione")
	if m.S["fuga"][t]:
		l.append("tessera di fuga")
	if m.S["mpt"][t] > 0:
		l.append("%d punti missione" % m.S["mpt"][t])
	if m.S["tun"][t] and not m.S["tun_via"].has(t):
		l.append("galleria")
	if m.S["fumo"][t] != "":
		l.append("fumo: +2 alla difesa")
	return ", ".join(l) + "."

## Callisto: com'è fatto uno spazio
func _info_spazio(t: int) -> String:
	var q: Dictionary = m.sc["tessere"][t]
	var l: Array = ["Spazio %s" % m.nome_tessera(t)]
	l.append("rialzato" if q.get("el", 0) else "in basso")
	l.append("copertura %d" % m.copertura(t, -1))
	if q.get("imp", 0):
		l.append("vietato a mezzi e mech")
	if m.S["ob"][t] > 0:
		l.append("vale %d punt%s" % [m.S["ob"][t], "o" if m.S["ob"][t] == 1 else "i"])
	if m.S["str"][t] != "":
		l.append("%s (difesa %d)" % [M.NOMI_STR_C[m.S["str"][t]].to_lower(), M.D["str_cal"][m.S["str"][t]][0]])
	if m.S["civ"][t] != "":
		l.append({"civile": "civili da mettere in salvo", "prigioniero": "il prigioniero"}[m.S["civ"][t]])
	if q.has("equip"):
		l.append({"laser": "torretta laser", "radio": "torre radio", "porte": "comandi delle porte"}[q["equip"]] + " (equipaggiamento)")
	if q.get("uscita", 0):
		l.append("uscita per i mech")
	if q.has("spawn"):
		l.append("ingresso %s, forza %s" % [M.NOMI_FAZ[q["spawn"][0]], " e ".join(q["spawn"][1].map(str))])
	return ", ".join(l) + "."

func _info(b: String) -> String:
	if m.cal():
		var w: Dictionary = m.S["u"][b]
		var s2 := "%s (%s): difesa %d%s, nello spazio %s (copertura %d)." % [M.nome_pedina(b), m.faz(w["g"]), M.D["pedine"][b]["dif"], " corazzata" if M.corazzata(b) else "", m.nome_tessera(w["t"]), m.copertura(w["t"], -1)]
		if M.D["pedine"][b].get("bonus", 0) > 0:
			s2 += " Dà +%d di difesa al personale amico nel suo spazio." % M.D["pedine"][b]["bonus"]
		if M.D["pedine"][b].get("tr", 0) > 0:
			s2 += " Trasporta fino a %d unità di personale." % M.D["pedine"][b]["tr"]
		if w.get("spento", 0):
			s2 += " È spento: si riaccende quando la LFA controlla il suo spazio."
		elif w["s"] == 1:
			s2 += " È soppresso: la prossima carta serve solo a riprendersi."
		if w["g"] == _punto_vista():
			s2 += " Carte rimaste: %d." % m.vita(b)
		return s2
	var u: Dictionary = m.S["u"][b]
	var t: int = u["t"]
	if m is MotoreStalingrad:
		var ms := m as MotoreStalingrad
		var s3 := "%s (%s): difesa %s%d, copertura della tessera %d." % [M.nome_pedina(b), m.faz(u["g"]), "corazzata " if M.corazzata(b) else "", M.D["pedine"][b]["dif"], ms.cop_st(t, t, u["g"])]
		if u.get("r", 0) == 1:
			s3 += " È in rotta: chi la colpisce la sposta; Rinforza o Sostegno la rimettono in sesto."
		elif u["s"] == 1:
			s3 += " È soppressa: la prossima carta serve solo a renderla di nuovo pronta."
		if u["g"] == _punto_vista():
			s3 += " Carte rimaste: %d." % m.vita(b)
		return s3
	var c: int = M.D["tessere"][m.sc["tessere"][t]["id"]][0]
	var s := "%s (%s): difesa %d, copertura della tessera %s." % [M.nome_pedina(b), m.faz(u["g"]), M.D["pedine"][b]["dif"], "3 (1 da un'altra collina)" if c == 9 else str(c)]
	if u["s"] == 1:
		s += " È soppressa: la prossima carta serve solo a riprendersi."
	if u["g"] == _punto_vista():
		s += " Carte rimaste: %d, in riserva %d." % [m.vita(b), m.in_riserva(u["g"], b)]
	return s

func _clic_posa(t: int) -> void:
	var l := m.opzioni_posa()
	if m.S["turno"] == 0:
		for q in l:
			if q["x"] == t:
				_esegui(q)
				return
	else:
		var i := mappa.bordo_vicino(mappa.ultimo_clic)
		if i >= 0:
			var z: String = sel.get("tipo", "u")
			if m.S["posa"][z] == 0:
				z = "c" if z == "u" else "u"
			_esegui({"t": "posa", "x": mappa.ev_bordi[i][0], "y": mappa.ev_bordi[i][1], "z": z})

var _avv := ""
var _avv_t := 0.0
func _avviso(s: String) -> void:
	_avv = cal_testo(s)
	sporco = true

## a Callisto si parla di spazi e di Interferenze
func cal_testo(s: String) -> String:
	if m == null or not m.cal():
		return s
	return s.replace("Nebbia di Guerra", "Interferenza").replace("Nebbie di Guerra", "Interferenze").replace("le tessere verdi", "gli spazi verdi").replace("la tessera verde", "lo spazio verde") \
		.replace("Tessera", "Spazio").replace("tessere", "spazi").replace("tessera", "spazio").replace("ai Fucilieri", "alle squadre")

# ============================================================================ disegno
func _svuota(n: Control) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func ridisegna() -> void:
	var v := get_viewport_rect().size
	W = v.x
	H = v.y
	_svuota(radice)
	_svuota(sopra)
	mappa.visible = schermo == "tavolo"
	match schermo:
		"tavolo":
			UI.tema = m.sc["gioco"]
		"menu", "entra":
			UI.tema = "normandia"
		"scenari", "dettaglio", "campagna", "stanza":
			UI.tema = "normandia" if gruppo == "normandia" else ("callisto" if gruppo == "callisto" else ("stalingrado" if gruppo == "stalingrado" else "africa"))
		"stalingrado", "st_rapporto":
			UI.tema = "stalingrado"
	fondo.texture = UI.tex("sfondi/" + UI.tema)
	fondo.modulate = Color(0.95, 0.95, 0.95) if UI.tema != "africa" else Color(0.72, 0.64, 0.55)
	match schermo:
		"menu":
			_d_menu()
		"scenari":
			_d_scenari()
		"dettaglio":
			_d_dettaglio()
		"stanza":
			_d_stanza()
		"entra":
			_d_entra()
		"campagna":
			_d_campagna()
		"stalingrado":
			_d_stalingrado()
		"st_rapporto":
			_d_st_rapporto()
		"regole":
			_d_regole()
		"tutorial":
			_d_tutorial()
		"tavolo":
			_d_tavolo()

func _logo(p: Node, r: Rect2, sotto: String) -> void:
	var n := UI.pannello(p, r, Color(0.955, 0.94, 0.89), Color(0.1, 0.09, 0.07), 0, 0, 12)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.pannello(n, Rect2(24, 12, r.size.x - 48, 2), Color(0.12, 0.1, 0.08))
	UI.scritta(n, Rect2(20, 14, r.size.x - 40, r.size.y * 0.62), "UNDAUNTED", int(r.size.y * 0.54), Color(0.12, 0.1, 0.08), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	UI.pannello(n, Rect2(24, r.size.y * 0.72, r.size.x - 48, 2), Color(0.12, 0.1, 0.08))
	UI.scritta(n, Rect2(30, r.size.y * 0.75, r.size.x - 60, r.size.y * 0.2), sotto, int(r.size.y * 0.14), Color(0.25, 0.2, 0.15), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER)

func _d_menu() -> void:
	# figure dei due schieramenti ai lati
	for i in 4:
		var k: String = ["us_15", "ge_03", "lr_02", "it_03"][i]
		var w := minf(W * 0.17, 300)
		var h := w * 631 / 455
		var x: float = [0.02 * W, 0.98 * W - w, 0.045 * W, 0.955 * W - w][i]
		var y: float = [H * 0.06, H * 0.06, H * 0.52, H * 0.52][i]
		var f := UI.figura(radice, Rect2(x, y, w, h), "carte/" + k)
		f.pivot_offset = Vector2(w, h) * 0.5
		f.rotation = [-0.06, 0.05, 0.04, -0.05][i]
	var cw := minf(W * 0.5, 860.0)
	var cx := (W - cw) / 2
	_logo(radice, Rect2(cx, H * 0.05, cw, 190), "Normandia  -  Nord Africa  -  Callisto  -  Stalingrad")
	var y := H * 0.05 + 214
	if salvato != "":
		var d = JSON.parse_string(salvato)
		if d is Dictionary and d.has("S"):
			var s: Dictionary = d["S"]["sc_st"] if d["S"].has("sc_st") else M.scenario(d["S"]["sc"])
			UI.bottone(radice, Rect2(cx, y, cw, 62), "Riprendi: %s, round %d" % [s.get("titolo", ""), int(d["S"]["round"])], _riprendi, "rosso", 28)
			y += 74
	var bw := (cw - 14) / 2
	var voci := [["Normandia", "12 missioni, estate 1944", "us_00", func(): _apri_scenari("normandia")], ["Nord Africa", "12 missioni nel deserto", "lr_00", func(): _apri_scenari("africa")],
		["Rinforzi", "Missioni 201-204: mine e commando", "lr_14", func(): _apri_scenari("rinforzi")], ["Varianti +", "11 missioni africane ampliate", "it_12", func(): _apri_scenari("piu")],
		["Callisto 2200", "8 missioni sulle lune di Giove", "lf_33", func(): _apri_scenari("callisto")],
		["Stalingrad 1942", "Campagna di 15 battaglie nella città", "st_S-S-006", func(): _apri_stalingrado()]]
	var bh := clampf((H - y - 230) / 3, 86, 190)
	for i in voci.size():
		var r := Rect2(cx + (i % 2) * (bw + 14), y + (i / 2) * (bh + 12), bw, bh)
		var n := UI.pannello(radice, r, UI.c("carta"), UI.c("inch"), 2, 5, 8)
		var ritaglio := Control.new()
		ritaglio.clip_contents = true
		ritaglio.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.metti(n, ritaglio, Rect2(4, 4, bh * 0.95, bh - 8))
		UI.figura(ritaglio, Rect2(-bh * 0.18, -4, bh * 1.3, bh * 1.8), "carte/" + voci[i][2])
		UI.scritta(n, Rect2(bh + 10, bh * 0.14, r.size.x - bh - 22, bh * 0.42), voci[i][0], 34, UI.c("inch"), UI.stencil)
		UI.scritta(n, Rect2(bh + 10, bh * 0.56, r.size.x - bh - 22, bh * 0.3), voci[i][1], 21, UI.c("tenue"), UI.testo_f)
		UI.zona(n, Rect2(Vector2.ZERO, r.size), voci[i][3])
	y += 3 * (bh + 12) + 4
	UI.bottone(radice, Rect2(cx, y, bw, 58), "Tutorial passo passo", func(): _vai("tutorial"), "forte", 26)
	UI.bottone(radice, Rect2(cx + bw + 14, y, bw, 58), "Regolamento", func(): _apri_regole("menu"), "forte", 26)
	y += 70
	UI.bottone(radice, Rect2(cx, y, bw, 58), "Campagna", func(): _apri_campagna(), "scuro", 26)
	UI.bottone(radice, Rect2(cx + bw + 14, y, bw, 58), "Entra in una stanza online", func(): _vai("entra"), "scuro", 26)
	UI.scritta(radice, Rect2(cx, H - 34, cw, 26), "Gioco di David Thompson e Trevor Benjamin, illustrazioni di Roland MacDonald (Osprey Games)", 17, Color(0.85, 0.84, 0.75), UI.testo_f, HORIZONTAL_ALIGNMENT_CENTER)

func _vai(s: String) -> void:
	rete.suono("tocca")
	schermo = s
	pagina = 0
	sporco = true

func _apri_scenari(gr: String) -> void:
	gruppo = gr
	_vai("scenari")

func _lista(gr: String) -> Array:
	return M.D["scenari"].filter(func(s):
		var id: String = s["id"]
		match gr:
			"normandia": return id[0] == "N"
			"africa": return id[0] == "A" and id[1] == "0"
			"rinforzi": return id[0] == "A" and id[1] == "2"
			"callisto": return id[0] == "C"
		return id[0] == "A" and id[1] == "P")

func _barra(titolo: String, indietro: Callable) -> void:
	var n := UI.pannello(radice, Rect2(0, 0, W, 70), UI.c("fascia"), Color.TRANSPARENT, 0, 0, 8)
	UI.bottone(n, Rect2(14, 11, 150, 48), "Indietro", indietro, "", 22)
	UI.scritta(n, Rect2(180, 8, W - 360, 54), titolo.to_upper(), 36, UI.c("chiaro"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)

func _d_scenari() -> void:
	_barra({"normandia": "Normandia 1944", "africa": "Nord Africa 1940-42", "rinforzi": "Rinforzi", "piu": "Nord Africa, varianti +", "callisto": "Callisto 2200"}[gruppo], func(): _vai("menu"))
	var l := _lista(gruppo)
	var col := 4 if l.size() > 4 else 2
	var righe := ceili(float(l.size()) / col)
	var gap := 16.0
	var w := (W - 48 - gap * (col - 1)) / col
	var h := minf((H - 100 - gap * righe) / righe, 400)
	for i in l.size():
		var s: Dictionary = l[i]
		var r := Rect2(24 + (i % col) * (w + gap), 88 + (i / col) * (h + gap), w, h)
		var n := UI.pannello(radice, r, UI.c("carta"), UI.c("inch"), 2, 5, 8)
		var mw := minf(h - 20, w * 0.46)
		var mini_m := _mini(n, Rect2(w - mw - 10, 10, mw, h - 20), s["id"])
		mini_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := w - mw - 34
		UI.scritta(n, Rect2(14, 12, tw, 30), "Missione " + s["n"], 19, UI.c("acc2"), UI.stencil)
		UI.scritta(n, Rect2(14, 42, tw, 74), s["titolo"], 28, UI.c("inch"), UI.stencil, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		UI.scritta(n, Rect2(14, 118, tw, 26), s["data"], 18, UI.c("tenue"), UI.testo_f)
		if h > 220:
			UI.scritta(n, Rect2(14, 150, tw, h - 162), s["testo"], 19, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		UI.zona(n, Rect2(Vector2.ZERO, r.size), func():
			sc_id = s["id"]
			_vai("dettaglio"))

func _mini(p: Node, r: Rect2, id: String) -> Mappa:
	var mm := Motore.crea(id)
	mm.nuova(id, 1)
	var q := Mappa.new()
	q.font = UI.forte
	q.font_t = UI.stencil
	UI.metti(p, q, r)
	q.mostra(mm, mm.S)
	q.adatta()
	return q

func _d_dettaglio() -> void:
	var s := M.scenario(sc_id)
	_barra("Missione %s: %s" % [s["n"], s["titolo"]], func(): _vai("scenari"))
	var mw := W * 0.47
	var n := UI.foglio(radice, Rect2(24, 90, mw, H - 114), "Preparazione")
	_mini(n, Rect2(12, 62, mw - 24, H - 114 - 74), sc_id)
	var x := mw + 44
	var w := W - x - 24
	var mm := Motore.crea(sc_id)
	mm.nuova(sc_id, 1)
	var alto := H - 114
	var f := UI.pannello(radice, Rect2(x, 90, w, alto), UI.c("carta"), UI.c("inch"), 2, 4, 14)
	UI.scritta(f, Rect2(20, 10, w - 40, 26), s["data"], 21, UI.c("acc2"), UI.stencil)
	UI.scritta(f, Rect2(20, 38, w - 40, 78), s["testo"], 22, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
	var y := 126.0
	for g in 2:
		var fa: String = s["faz"][g]
		var b := UI.pannello(f, Rect2(20, y, w - 40, 84), UI.FAZ[fa], Color.TRANSPARENT, 0, 5)
		UI.figura(b, Rect2(8, 8, 68, 68), "segnalini/ini_" + fa)
		UI.scritta(b, Rect2(88, 6, w - 160, 30), "%s%s" % [M.NOMI_FAZ[fa], "  (inizia con l'iniziativa)" if s["ini"] == fa else ""], 25, Color(1, 0.98, 0.92), UI.stencil)
		UI.scritta(b, Rect2(88, 36, w - 140, 44), mm.testo_obiettivo(g) + ".", 20, Color(1, 0.98, 0.92), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		y += 92
	if s["nota"] != "":
		var b := UI.pannello(f, Rect2(20, y, w - 40, 74), UI.c("carta2"), UI.c("acc2"), 0, 4)
		UI.scritta(b, Rect2(14, 6, w - 68, 62), "Da ricordare: " + s["nota"], 20, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, true)
		y += 84
	var inc := campagna.get("attiva", false) as bool
	UI.scritta(f, Rect2(20, y, w - 40, 28), "Come vuoi giocare?", 23, UI.c("acc"), UI.stencil)
	y += 32
	var modi := [["ia", "Contro il computer"], ["locale", "Due sullo stesso schermo"], ["tv", "TV e telefoni (QR)"], ["online", "Online con un amico"], ["assisti", "Guarda due computer"]]
	var bw := (w - 40 - 20) / 3
	for i in modi.size():
		UI.bottone(f, Rect2(20 + (i % 3) * (bw + 10), y + (i / 3) * 56, bw, 48), modi[i][1], func():
			modo = modi[i][0]
			sporco = true, "forte" if modo == modi[i][0] else "", 21)
	y += 122
	if modo in ["ia", "online"]:
		UI.scritta(f, Rect2(20, y, 150, 46), "Comandi:", 22, UI.c("inch"), UI.forte)
		for g in 2:
			UI.bottone(f, Rect2(140 + g * ((w - 170) / 2), y, (w - 190) / 2, 46), M.NOMI_FAZ[s["faz"][g]], func():
				lato = g
				sporco = true, "forte" if lato == g else "", 22)
		y += 56
	if modo != "locale":
		UI.scritta(f, Rect2(20, y, 150, 46), "Computer:", 22, UI.c("inch"), UI.forte)
		var nl := 4
		for i in nl:
			UI.bottone(f, Rect2(140 + i * ((w - 170) / nl), y, (w - 170) / nl - 10, 46), ["Recluta", "Veterano", "Esperto", "BOT"][i], func():
				livello = i
				sporco = true, "forte" if mini(livello, nl - 1) == i else "", 22)
		y += 56
		if livello == 3:
			UI.bottone(f, Rect2(140, y, w - 180, 46), "Carta e decisioni del BOT: " + T_MOSTRA[bot_mostra], _cambia_mostra, "forte" if bot_mostra > 0 else "", 21)
			y += 56
	var aiuto := M.aiuto_per(sc_id)
	var mz := (w - 50) / 2
	var scritta := "Forze: come nel libro"
	if aiuto.is_empty():
		scritta = "Forze già in equilibrio"
	elif equilibrio:
		scritta = "Forze equilibrate: +%d carte %s" % [aiuto[1] * 2, M.NOMI_FAZ[s["faz"][aiuto[0]]]]
	var solo := not (modo == "ia" or modo == "locale")
	UI.bottone(f, Rect2(20, y, w - 40 if solo else mz, 44), scritta, func():
		equilibrio = not equilibrio
		sporco = true, "forte" if equilibrio and not aiuto.is_empty() else "", 20, not aiuto.is_empty())
	if not solo:
		UI.bottone(f, Rect2(30 + mz, y, mz, 44), "Consigli a ogni decisione: " + ("sì" if guidata else "no"), func():
			guidata = not guidata
			sporco = true, "forte" if guidata else "", 20)
	UI.bottone(f, Rect2(20, alto - 74, w - 40, 60), "Apri la stanza" if modo in ["tv", "online"] else "Inizia la missione", func(): _comincia(), "rosso", 30)

func _comincia() -> void:
	tut = {}
	if modo in ["tv", "online"]:
		stanza_posti = {}
		if not rete.web:
			_avviso("Online e telefoni funzionano nella versione web.")
		rete.avvia()
		_vai("stanza")
	else:
		_nuova()

# ---------------------------------------------------------------------------- stanza online / TV
func _d_stanza() -> void:
	var s := M.scenario(sc_id)
	_barra("%s: %s" % ["TV e telefoni" if modo == "tv" else "Partita online", s["titolo"]], func(): _vai("stalingrado" if sc_id.begins_with("S") else "dettaglio"))
	var cx := W / 2
	if rete.codice == "":
		UI.scritta(radice, Rect2(cx - 500, H / 2 - 40, 1000, 80), "Preparo la stanza..." if rete.web else "Online e telefoni funzionano nella versione web del gioco.", 34, UI.c("chiaro"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		return
	UI.scritta(radice, Rect2(cx - 500, 84, 1000, 70), "Codice stanza  " + rete.codice, 56, UI.c("chiaro"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	if modo == "tv":
		var w := minf(W * 0.4, 640)
		for g in 2:
			var fa: String = s["faz"][g]
			var x := cx + (g * 2 - 1) * (w / 2 + 14) - w / 2
			var n := UI.foglio(radice, Rect2(x, 170, w, H - 300), M.NOMI_FAZ[fa], UI.FAZ[fa])
			var lq := minf(w - 80, H - 300 - 210)
			var q := QR.new()
			q.dati = rete.qr(rete.url_tel + "&p=%d" % g)
			UI.metti(n, q, Rect2((w - lq) / 2, 68, lq, lq))
			var chi: Dictionary = stanza_posti.get(g, {})
			UI.scritta(n, Rect2(16, 78 + lq, w - 32, 40), ("Pronto: " + chi["nome"]) if not chi.is_empty() else "Inquadra il codice col telefono", 27, UI.c("acc") if not chi.is_empty() else UI.c("inch"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
			UI.scritta(n, Rect2(16, 120 + lq, w - 32, 60), "Se nessuno entra, questa parte la comanda il computer.", 20, UI.c("tenue"), UI.testo_f, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP, true)
	else:
		var n := UI.foglio(radice, Rect2(cx - 480, 170, 960, H - 300), "Invita il tuo avversario")
		var lq := minf(H - 300 - 140, 420)
		var q := QR.new()
		q.dati = rete.qr(rete.url_casa)
		UI.metti(n, q, Rect2(30, 80, lq, lq))
		var x := lq + 60
		UI.scritta(n, Rect2(x, 80, 930 - x, 120), "Manda il link (o fai inquadrare il codice): chi lo apre entra direttamente nella tua stanza e gioca dal suo schermo.", 24, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		UI.bottone(n, Rect2(x, 215, 930 - x, 56), "Copia il link", func(): rete.copia(rete.url_casa), "forte", 25)
		UI.scritta(n, Rect2(x, 290, 930 - x, 80), "Tu comandi: %s" % M.NOMI_FAZ[s["faz"][lato]], 26, UI.c("inch"), UI.forte)
		var chi := "In attesa dell'avversario..."
		if not stanza_posti.is_empty():
			chi = "%s è arrivato!" % stanza_posti.values()[0]["nome"]
		UI.scritta(n, Rect2(x, 370, 930 - x, 60), chi, 28, UI.c("acc"), UI.stencil)
	UI.bottone(radice, Rect2(cx - 260, H - 100, 520, 66), "Inizia la missione", func(): _nuova(), "rosso", 32)

func _d_entra() -> void:
	_barra("Entra in una stanza", func():
		ospite = false
		_vai("menu"))
	var n := UI.foglio(radice, Rect2(W / 2 - 360, 170, 720, 470), "Partita online")
	UI.scritta(n, Rect2(40, 74, 640, 34), "Codice della stanza (4 lettere)", 23, UI.c("inch"), UI.forte)
	var e1 := _campo(n, Rect2(40, 110, 640, 66), osp["codice"], 4, func(t): osp["codice"] = t.to_upper())
	e1.text_changed.connect(func(t):
		var p := e1.caret_column
		e1.text = t.to_upper()
		e1.caret_column = p)
	UI.scritta(n, Rect2(40, 190, 640, 34), "Il tuo nome", 23, UI.c("inch"), UI.forte)
	_campo(n, Rect2(40, 226, 640, 66), osp["nome"], 14, func(t): osp["nome"] = t)
	UI.bottone(n, Rect2(40, 322, 640, 66), "Entra", func():
		if (osp["codice"] as String).length() != 4 or (osp["nome"] as String).strip_edges() == "":
			osp["stato"] = "Scrivi il codice e il tuo nome."
			sporco = true
			return
		rete.salva("undaunted_nome", osp["nome"])
		ospite = true
		osp["stato"] = "Entro nella stanza..."
		rete.entra(osp["codice"], osp["nome"], 1)
		sporco = true, "rosso", 30)
	UI.scritta(n, Rect2(40, 400, 640, 54), osp["stato"], 22, UI.c("acc2"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, true)

func _campo(p: Node, r: Rect2, v: String, maxl: int, cb: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = v
	e.max_length = maxl
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.add_theme_font_override("font", UI.stencil)
	e.add_theme_font_size_override("font_size", 34)
	e.add_theme_color_override("font_color", UI.c("inch"))
	e.add_theme_color_override("caret_color", UI.c("inch"))
	e.add_theme_stylebox_override("normal", UI.riq(Color.WHITE, UI.c("inch"), 2, 5))
	e.add_theme_stylebox_override("focus", UI.riq(Color.WHITE, UI.c("acc"), 4, 5))
	e.text_changed.connect(cb)
	UI.metti(p, e, r)
	return e

# ---------------------------------------------------------------------------- campagna
func _apri_campagna() -> void:
	if not campagna.is_empty():
		gruppo = campagna["gruppo"]
	_vai("campagna")

func _d_campagna() -> void:
	_barra("Campagna", func(): _vai("menu"))
	if campagna.is_empty():
		var n := UI.foglio(radice, Rect2(W / 2 - 480, 140, 960, 560), "Una guerra, molte battaglie")
		UI.scritta(n, Rect2(40, 74, 880, 150), "Giochi le missioni una dopo l'altra contro il computer. Alla fine contano le vittorie meno le perdite: in Normandia un punto in meno ogni 10 carte eliminate, in Africa ogni 3 soldati persi. Il margine decide l'esito della campagna.", 24, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		var v := [["normandia", 0], ["normandia", 1], ["africa", 0], ["africa", 1]]
		for i in 4:
			var fa: String = [["us", "ge"], ["lr", "it"]][i / 2][i % 2]
			UI.bottone(n, Rect2(40 + (i % 2) * 450, 250 + (i / 2) * 90, 430, 74), "%s, %s" % ["Normandia" if i < 2 else "Nord Africa", M.NOMI_FAZ[fa]], func():
				campagna = {"gruppo": v[i][0], "g": v[i][1], "ris": [], "attiva": false, "livello": livello}
				gruppo = v[i][0]
				_conserva("campagna", JSON.stringify(campagna))
				sporco = true, "forte", 28)
		UI.scritta(n, Rect2(40, 450, 160, 50), "Computer:", 23, UI.c("inch"), UI.forte)
		for i in 3:
			UI.bottone(n, Rect2(180 + i * 250, 450, 236, 50), ["Recluta", "Veterano", "Esperto"][i], func():
				livello = i
				sporco = true, "forte" if livello == i else "", 22)
		return
	var l := _lista(campagna["gruppo"])
	var g: int = campagna["g"]
	var faz: Array = l[0]["faz"]
	var n := UI.foglio(radice, Rect2(W / 2 - 620, 90, 1240, H - 116), "%s, comandi %s" % ["Normandia 1944" if gruppo == "normandia" else "Nord Africa", M.NOMI_FAZ[faz[g]]])
	var ris: Array = campagna["ris"]
	var rh := minf((H - 116 - 240) / 13.0, 46)
	var y := 62.0
	var col := [20, 560, 760, 950, 1090]
	for i in 5:
		UI.scritta(n, Rect2(col[i], y, 190 if i > 0 else 500, rh), ["Missione", "Vince", "Perdite " + M.NOMI_FAZ[faz[0]], "Perdite " + M.NOMI_FAZ[faz[1]], "Round"][i], 21, UI.c("acc2"), UI.stencil)
	y += rh
	var vit := [0, 0]
	var per := [0, 0]
	for i in l.size():
		if i % 2 == 0:
			UI.pannello(n, Rect2(12, y, 1216, rh), UI.c("carta2"), Color.TRANSPARENT, 0, 2)
		UI.scritta(n, Rect2(col[0], y, 520, rh), "%s. %s" % [l[i]["n"], l[i]["titolo"]], 23, UI.c("inch"), UI.forte)
		if i < ris.size():
			var q: Dictionary = ris[i]
			vit[q["v"]] += 1
			per[0] += q["perd"][0]
			per[1] += q["perd"][1]
			UI.scritta(n, Rect2(col[1], y, 190, rh), M.NOMI_FAZ[faz[q["v"]]], 23, UI.FAZ[faz[q["v"]]], UI.stencil)
			for k in 2:
				UI.scritta(n, Rect2(col[2 + k], y, 120, rh), str(q["perd"][k]), 23, UI.c("inch"), UI.forte)
			UI.scritta(n, Rect2(col[4], y, 120, rh), str(q["round"]), 23, UI.c("inch"), UI.forte)
		y += rh
	var ogni := 10 if gruppo == "normandia" else 3
	var tot := [vit[0] - per[0] / ogni, vit[1] - per[1] / ogni]
	UI.scritta(n, Rect2(20, y + 6, 1200, 36), "Vittorie %d - %d,  perdite %d - %d,  punteggio %d - %d" % [vit[0], vit[1], per[0], per[1], tot[0], tot[1]], 26, UI.c("inch"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	if ris.size() >= l.size():
		UI.scritta(n, Rect2(40, y + 44, 1160, 60), Guida.esito_campagna(gruppo, tot[0] - tot[1]), 22, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP, true)
	else:
		UI.bottone(n, Rect2(400, H - 116 - 78, 560, 62), "Gioca: " + l[ris.size()]["titolo"], func():
			sc_id = l[ris.size()]["id"]
			modo = "ia"
			lato = g
			livello = campagna["livello"]
			campagna["attiva"] = true
			tut = {}
			_nuova(), "rosso", 28)
	UI.bottone(n, Rect2(20, H - 116 - 70, 260, 48), "Ricomincia da capo", func():
		campagna = {}
		_conserva("campagna", "")
		sporco = true, "", 20)

# ---------------------------------------------------------------------------- Stalingrad: campagna
func _salva_st() -> void:
	_conserva("stalingrado", JSON.stringify(camp_st) if not camp_st.is_empty() else "")

func _apri_stalingrado() -> void:
	gruppo = "stalingrado"
	_vai("stalingrado")

## prepara il prossimo scenario della campagna (briefing applicati una volta sola per stato)
func _prepara_st() -> Dictionary:
	if CampagnaST.finita(camp_st):
		return {}
	var righe := CampagnaST.applica_briefing(camp_st)
	if not righe.is_empty():
		camp_st["righe"] = righe
	if CampagnaST.finita(camp_st):
		_salva_st()
		return {}
	var sc := CampagnaST.prepara(camp_st)
	if sc.is_empty():
		_salva_st()
		return {}
	MotoreStalingrad.registra(sc)
	camp_st["id"] = sc["id"]
	_salva_st()
	return sc

func _d_stalingrado() -> void:
	_barra("Stalingrad 1942", func(): _vai("menu"))
	if camp_st.is_empty():
		var n := UI.foglio(radice, Rect2(W / 2 - 520, 110, 1040, H - 150), "Una città, quindici battaglie")
		UI.scritta(n, Rect2(40, 70, 960, 210), "Settembre-novembre 1942: l'Armata Rossa e la Wehrmacht si contendono Stalingrado strada per strada. Ogni partita della campagna cambia la città (gli edifici crollano, si fortificano le posizioni) e i due plotoni: le perdite diventano permanenti e sono sostituite da riserve più deboli, i sopravvissuti diventano veterani. Chi vince sceglie la strada della battaglia successiva, fino allo scontro finale.", 24, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		var bw := (960 - 20) / 3.0
		var voci := [["Comando l'URSS", 0, "ia"], ["Comando la Germania", 1, "ia"], ["Due sullo stesso schermo", 0, "locale"]]
		for i in 3:
			UI.bottone(n, Rect2(40 + i * (bw + 10), 300, bw, 74), voci[i][0], func():
				camp_st = CampagnaST.nuova()
				camp_st["lato"] = voci[i][1]
				camp_st["modo"] = voci[i][2]
				camp_st["livello"] = livello
				_prepara_st()
				sporco = true, "forte" if i < 2 else "", 26)
		UI.scritta(n, Rect2(40, 400, 160, 50), "Computer:", 23, UI.c("inch"), UI.forte)
		for i in 3:
			UI.bottone(n, Rect2(200 + i * 250, 400, 236, 50), ["Recluta", "Veterano", "Esperto"][i], func():
				livello = i
				sporco = true, "forte" if livello == i else "", 22)
		UI.bottone(n, Rect2(40, 480, 460, 56), "Regolamento di Stalingrad", func(): _apri_regole("stalingrado"), "", 23)
		return
	var fin := CampagnaST.finita(camp_st)
	var sc: Dictionary = {}
	if not fin and camp_st.get("attese", []).is_empty():
		sc = M.scenario(camp_st.get("id", "")) if camp_st.has("id") and not M.scenario(camp_st["id"]).is_empty() else _prepara_st()
		if sc.is_empty():
			sc = _prepara_st()
		fin = CampagnaST.finita(camp_st)
	# sinistra: il registro della campagna
	var lw := minf(W * 0.36, 560.0)
	var reg := UI.foglio(radice, Rect2(20, 86, lw, H - 106), "Registro della campagna")
	var y := 62.0
	UI.scritta(reg, Rect2(20, y, lw - 40, 30), "Stato: %s   Partita %d di 15" % [camp_st["stato"], camp_st["storia"].size() + (0 if fin else 1)], 22, UI.c("acc"), UI.stencil)
	y += 38
	var storia: Array = camp_st["storia"]
	var rh := minf((H - 106 - 330) / maxf(storia.size(), 8), 34)
	for i in storia.size():
		var q: Dictionary = storia[i]
		if i % 2 == 0:
			UI.pannello(reg, Rect2(12, y, lw - 24, rh), UI.c("carta2"), Color.TRANSPARENT, 0, 2)
		UI.scritta(reg, Rect2(20, y, lw - 190, rh), "#%s %s" % [q["n"], q["titolo"]], 19, UI.c("inch"), UI.forte)
		UI.scritta(reg, Rect2(lw - 170, y, 150, rh), M.NOMI_FAZ[q["vince"]], 19, UI.FAZ[q["vince"]], UI.stencil, HORIZONTAL_ALIGNMENT_RIGHT)
		y += rh
	if storia.is_empty():
		UI.scritta(reg, Rect2(20, y, lw - 40, 30), "Nessuna battaglia ancora combattuta.", 19, UI.c("tenue"), UI.testo_f)
		y += 34
	y += 10
	UI.scritta(reg, Rect2(20, y, lw - 40, 28), "Aree della città", 21, UI.c("acc2"), UI.stencil)
	y += 30
	var aree: Dictionary = CampagnaST.dati()["aree"]
	for a in aree:
		var chi: String = camp_st["aree"].get(a, "")
		UI.scritta(reg, Rect2(20, y, lw - 200, 26), aree[a], 18, UI.c("inch"), UI.testo_f)
		UI.scritta(reg, Rect2(lw - 180, y, 160, 26), M.NOMI_FAZ.get(chi, "contesa"), 18, UI.FAZ.get(chi, UI.c("tenue")), UI.forte, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 26
	y += 8
	for f in ["su", "de"]:
		var pool: Array = camp_st["pool"][f]
		var vet := pool.filter(func(d): return CampagnaST.classe(d) == "U").size()
		var ris := pool.filter(func(d): return CampagnaST.classe(d) == "R").size()
		UI.scritta(reg, Rect2(20, y, lw - 40, 26), "%s: %d carte, %d veterani, %d riserve, %d perse%s" % [M.NOMI_FAZ[f], pool.size(), vet, ris, camp_st["rimossi"][f].size(), ", morale basso" if camp_st["morale"][f] == 1 else ""], 18, UI.FAZ[f], UI.forte)
		y += 28
	UI.bottone(reg, Rect2(20, H - 106 - 64, (lw - 50) / 2, 50), "Regolamento", func(): _apri_regole("stalingrado"), "", 21)
	UI.bottone(reg, Rect2(30 + (lw - 50) / 2, H - 106 - 64, (lw - 50) / 2, 50), "Ricomincia", func():
		camp_st = {}
		_salva_st()
		sporco = true, "", 21)
	# destra: il prossimo scenario
	var x := lw + 40
	var w := W - x - 20
	if fin:
		var n := UI.foglio(radice, Rect2(x, 86, w, H - 106), "La campagna è finita")
		var es := CampagnaST.esito(camp_st)
		var vin := "su" if es.contains("sovietica") else "de"
		UI.figura(n, Rect2(w / 2 - 90, 80, 180, 180), "segnalini/ini_" + vin)
		UI.scritta(n, Rect2(30, 280, w - 60, 70), es, 46, UI.FAZ[vin], UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		UI.scritta(n, Rect2(40, 360, w - 80, 120), "Codice finale %s, dopo %d battaglie. Per giocarla di nuovo tocca «Ricomincia»." % [camp_st["stato"], storia.size()], 23, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP, true)
		return
	if not camp_st.get("attese", []).is_empty():
		_d_st_scelta(Rect2(x, 86, w, H - 106))
		return
	var n := UI.foglio(radice, Rect2(x, 86, w, H - 106), "Scenario #%s: %s" % [sc["n"], sc["titolo"]])
	var mw := minf(w * 0.42, H - 106 - 200)
	_mini(n, Rect2(w - mw - 16, 62, mw, mw * 1.1), sc["id"])
	var tw := w - mw - 52
	y = 62.0
	UI.scritta(n, Rect2(20, y, tw, 26), sc["data"], 21, UI.c("acc2"), UI.stencil)
	y += 28
	UI.scritta(n, Rect2(20, y, tw, 80), sc["testo"].get_slice(". ", 1) if sc["testo"].contains(". ") else sc["testo"], 21, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
	y += 86
	var mm := Motore.crea(sc["id"])
	mm.nuova(sc["id"], 1)
	for g in 2:
		var fa: String = sc["faz"][g]
		var b := UI.pannello(n, Rect2(20, y, tw, 78), UI.FAZ[fa], Color.TRANSPARENT, 0, 5)
		UI.figura(b, Rect2(8, 8, 62, 62), "segnalini/ini_" + fa)
		UI.scritta(b, Rect2(80, 4, tw - 90, 28), "%s%s" % [M.NOMI_FAZ[fa], "  (inizia con l'iniziativa)" if sc["ini"] == fa else ""], 22, Color(1, 0.98, 0.92), UI.stencil)
		UI.scritta(b, Rect2(80, 32, tw - 90, 44), mm.testo_obiettivo(g) + ". Oppure: Rotta Totale.", 18, Color(1, 0.98, 0.92), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		y += 84
	var note: Array = camp_st.get("righe", []).duplicate()
	if sc["nota"] != "":
		note.append(sc["nota"])
	if not note.is_empty():
		var hn := minf(H - 106 - y - 210, 200)
		if hn > 60:
			var bn := UI.pannello(n, Rect2(20, y, tw, hn), UI.c("carta2"), UI.c("acc2"), 0, 4)
			UI.scritta(bn, Rect2(12, 6, tw - 24, hn - 12), " ".join(note), 19, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
			y += hn + 10
	var yb: float = H - 106 - 196
	UI.scritta(n, Rect2(20, yb, 150, 46), "Comandi:", 22, UI.c("inch"), UI.forte)
	var opz := [["URSS", 0, "ia"], ["Germania", 1, "ia"], ["Due giocatori", 0, "locale"], ["TV e telefoni", 0, "tv"]]
	var bw := (w - 190 - 8) / 4.0
	for i in 4:
		var att: bool = camp_st.get("modo", "ia") == opz[i][2] and (opz[i][2] != "ia" or camp_st.get("lato", 0) == opz[i][1])
		UI.bottone(n, Rect2(150 + i * (bw + 8), yb, bw, 46), opz[i][0], func():
			camp_st["lato"] = opz[i][1]
			camp_st["modo"] = opz[i][2]
			_salva_st()
			sporco = true, "forte" if att else "", 21)
	yb += 56
	var bw3 := (w - 190) / 3.0
	if camp_st.get("modo", "ia") in ["ia", "tv"]:
		UI.scritta(n, Rect2(20, yb, 150, 46), "Computer:", 22, UI.c("inch"), UI.forte)
		for i in 3:
			UI.bottone(n, Rect2(150 + i * (bw3 + 8), yb, bw3, 46), ["Recluta", "Veterano", "Esperto"][i], func():
				camp_st["livello"] = i
				_salva_st()
				sporco = true, "forte" if camp_st.get("livello", 1) == i else "", 21)
	yb += 56
	UI.bottone(n, Rect2(20, yb, w - 40, 62), "Combatti: scenario #%s" % sc["n"], func():
		sc_id = sc["id"]
		modo = camp_st.get("modo", "ia")
		lato = camp_st.get("lato", 0)
		livello = camp_st.get("livello", 1)
		camp_st["attiva"] = true
		camp_st["righe"] = []
		st_rapporto = {}
		_salva_st()
		tut = {}
		if modo == "tv":
			_comincia()
		else:
			_nuova(), "rosso", 30)

## decisioni della campagna che spettano al giocatore (integrazione della squadra C, tessera da fortificare)
func _d_st_scelta(r: Rect2) -> void:
	var a: Dictionary = camp_st["attese"][0]
	var f: String = a["f"]
	var w := r.size.x
	var n := UI.foglio(radice, r, "Decisione per %s" % M.NOMI_FAZ[f], UI.FAZ[f])
	var testo := ""
	var voci: Array = []
	if a["k"] == "integra":
		var fs := CampagnaST.forza_squadre(camp_st, f)
		testo = "La squadra C ha subito troppe perdite e si integra con un'altra squadra: da qui in poi avranno una sola pedina e contano come una squadra unica (5 Fucilieri, 3 Esploratori, 3 Mitraglieri, tenendo prima le carte migliori). Con quale squadra la unisci?"
		for x in ["A", "B"]:
			voci.append(["Con la squadra %s (%d soldati, %d riserve)" % [x, fs[x][0], fs[x][1]], x])
	elif a["k"] == "fortifica":
		testo = "Lo scenario #%s ti fa scegliere quale tessera fortificare: la fortificazione resta per il resto della campagna e all'inizio la tessera è controllata da te." % a["n"]
		for t in a["l"]:
			voci.append(["Fortifica la tessera %d" % int(t), int(t)])
	var bw := w - 120
	if a["k"] == "fortifica":
		# la mappa dello scenario con le tessere fra cui scegliere
		var prova := CampagnaST.componi(camp_st, a["n"])
		prova["id"] = "Sscelta"
		MotoreStalingrad.registra(prova)
		bw = w * 0.42
		var mh: float = r.size.y - 300
		var mq := _mini(n, Rect2(w * 0.5, 280, w * 0.48, mh), "Sscelta")
		for i in prova["tessere"].size():
			if a["l"].has(int(prova["tessere"][i]["n"])):
				mq.ev_tessere[i] = C_ORO
		mq.queue_redraw()
	UI.scritta(n, Rect2(30, 70, w - 60, 200), testo, 24, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
	for i in voci.size():
		UI.bottone(n, Rect2(40, 300 + i * 76, bw, 62), voci[i][0], func():
			var riga := CampagnaST.risolvi(camp_st, 0, voci[i][1])
			camp_st["righe"] = camp_st.get("righe", []) + [riga]
			camp_st.erase("id")
			_salva_st()
			sporco = true, "forte", 26)

## Fase di campagna dopo la battaglia
func _d_st_rapporto() -> void:
	_barra("Fase di campagna", func(): _vai("stalingrado"))
	var rep := st_rapporto if not st_rapporto.is_empty() else camp_st.get("rapporto", {})
	if rep.is_empty():
		_vai("stalingrado")
		return
	var vin: String = rep["vince"]
	var n := UI.foglio(radice, Rect2(40, 86, W - 80, H - 106), "#%s %s: vince %s" % [rep["n"], rep["titolo"], M.NOMI_FAZ[vin]], UI.FAZ[vin])
	var y := 64.0
	var righe: Array = rep["righe"].duplicate()
	righe.append("Nuovo stato della campagna: %s." % rep["a"])
	UI.scritta(n, Rect2(30, y, W - 140, 60), " ".join(righe), 22, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
	y += 70
	var cw := (W - 140 - 20) / 2.0
	for i in 2:
		var f: String = ["su", "de"][i]
		var x := 30 + i * (cw + 20)
		var b := UI.pannello(n, Rect2(x, y, cw, 36), UI.FAZ[f], Color.TRANSPARENT, 0, 4)
		UI.scritta(b, Rect2(10, 0, cw - 20, 36), M.NOMI_FAZ[f], 24, Color(1, 0.98, 0.92), UI.stencil)
		var yy := y + 44
		var gruppi := [["Perdite permanenti", rep["perdite"].get(f, [])], ["Riserve arrivate", rep["riserve"].get(f, [])], ["Veterani (potenziati)", rep["potenziate"].get(f, [])]]
		var ch := minf((H - 106 - yy - 90) / 3.0 - 30, 150)
		for q in gruppi:
			UI.scritta(n, Rect2(x, yy, cw, 26), q[0] + (": nessuno" if q[1].is_empty() else ""), 20, UI.c("acc2"), UI.forte)
			yy += 28
			var cwc := ch * 455 / 631
			for j in q[1].size():
				UI.figura(n, Rect2(x + j * (cwc + 8), yy, cwc, ch), "carte/st_" + q[1][j])
			yy += ch + 4 if not q[1].is_empty() else 0
	UI.bottone(n, Rect2(W / 2 - 40 - 200, H - 106 - 74, 400, 60), "Avanti", func():
		st_rapporto = {}
		_vai("stalingrado"), "rosso", 28)

# ---------------------------------------------------------------------------- regolamento e tutorial
func _apri_regole(da: String) -> void:
	ritorno = da
	_vai("regole")

func _d_regole() -> void:
	var pg := Guida_ST.regole() if (ritorno in ["stalingrado", "st_rapporto"] or (ritorno == "tavolo" and m is MotoreStalingrad)) else Guida.regole()
	_barra("Regolamento", func(): _vai(ritorno))
	var lw := 300.0
	var l := UI.pannello(radice, Rect2(20, 86, lw, H - 106), UI.c("carta"), UI.c("inch"), 2, 4, 10)
	var h := (H - 126) / pg.size()
	for i in pg.size():
		UI.bottone(l, Rect2(8, 8 + i * h, lw - 16, h - 5), pg[i]["t"], func():
			pagina = i
			sporco = true, "forte" if pagina == i else "", 20)
	var p: Dictionary = pg[pagina]
	var w := W - lw - 60
	var n := UI.foglio(radice, Rect2(lw + 40, 86, w, H - 106), p["t"])
	_impagina(n, Rect2(30, 66, w - 60, H - 106 - 140), p["b"])
	if pagina > 0:
		UI.bottone(n, Rect2(20, H - 106 - 62, 200, 50), "Precedente", func():
			pagina -= 1
			sporco = true, "", 22)
	UI.scritta(n, Rect2(w / 2 - 100, H - 106 - 62, 200, 50), "%d di %d" % [pagina + 1, pg.size()], 22, UI.c("tenue"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	if pagina < pg.size() - 1:
		UI.bottone(n, Rect2(w - 220, H - 106 - 62, 200, 50), "Successiva", func():
			pagina += 1
			sporco = true, "forte", 22)

## una pagina: paragrafi {h: titoletto}, {p: testo}, {f: [figure], h: altezza}; il corpo si adatta per stare in una sola pagina
func _impagina(p: Node, r: Rect2, blocchi: Array) -> void:
	var corpo := 25
	while corpo > 14 and _misura(blocchi, r.size.x, corpo) > r.size.y:
		corpo -= 1
	var y := r.position.y
	for b in blocchi:
		if b.has("h1"):
			UI.scritta(p, Rect2(r.position.x, y, r.size.x, corpo * 1.5), b["h1"], int(corpo * 1.12), UI.c("acc2"), UI.stencil)
			y += corpo * 1.55
		elif b.has("p"):
			var x := r.position.x
			var w := r.size.x
			if b.has("f"):
				var fh: float = b.get("fh", 5.0) * corpo
				var fw: float = fh * 0.72 * b["f"].size()
				for i in b["f"].size():
					UI.figura(p, Rect2(x + i * fh * 0.72, y, fh * 0.7, fh), b["f"][i])
				x += fw + 14
				w -= fw + 14
			var h := UI.alto(UI.testo_f, b["p"], w, corpo)
			UI.scritta(p, Rect2(x, y, w, h + 6), b["p"], corpo, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
			if b.has("f"):
				h = maxf(h, b.get("fh", 5.0) * corpo)
			y += h + corpo * 0.45

func _misura(blocchi: Array, w: float, corpo: int) -> float:
	var y := 0.0
	for b in blocchi:
		if b.has("h1"):
			y += corpo * 1.55
		else:
			var ww := w
			var fh := 0.0
			if b.has("f"):
				fh = b.get("fh", 5.0) * corpo
				ww -= fh * 0.72 * b["f"].size() + 14
			y += maxf(fh, UI.alto(UI.testo_f, b["p"], ww, corpo)) + corpo * 0.45
	return y

func _d_tutorial() -> void:
	_barra("Tutorial passo passo", func(): _vai("menu"))
	var l := Guida.lezioni()
	var w := (W - 80 - 24) / l.size()
	for i in l.size():
		var q: Dictionary = l[i]
		var n := UI.foglio(radice, Rect2(40 + i * (w + 24), 110, w, H - 160), q["t"])
		var h := H - 160
		for k in 3:
			var cw := minf((w - 80) / 3, (h - 330) * 0.7)
			UI.figura(n, Rect2(w / 2 + (k - 1.5) * (cw + 8), 74, cw, cw * 1.39), "carte/" + q["f"][k])
		UI.scritta(n, Rect2(30, h - 240, w - 60, 140), q["d"], 24, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		UI.bottone(n, Rect2(30, h - 84, w - 60, 64), "Comincia", func(): _avvia_tutorial(i), "rosso", 28)

func _avvia_tutorial(i: int) -> void:
	var q: Dictionary = Guida.lezioni()[i]
	sc_id = q["sc"]
	modo = "ia"
	lato = 0
	livello = 0
	campagna["attiva"] = false
	if campagna.size() == 1:
		campagna = {}
	guidata = false
	tut = {"n": i, "i": 0, "passi": q["passi"], "libero": false, "auto": false}
	m = Motore.new()
	m.nuova(sc_id, 5)
	posti = [{"tipo": "umano", "nome": "Tu", "slot": -1}, {"tipo": "ia", "nome": "Avversario", "slot": -1}]
	ia = [IA.new(0), IA.new(0)]
	diario = []
	storia = [{"S": _foto(), "ev": []}]
	_avvia_tavolo()
	_tut_entra()

func _tut_passo() -> Dictionary:
	return tut["passi"][tut["i"]] if tut["i"] < tut["passi"].size() else {}

func _tut_entra() -> void:
	var p := _tut_passo()
	if p.is_empty():
		tut["libero"] = true
		guidata = true
		sporco = true
		return
	if p.has("pre"):
		p["pre"].call(m)
	if p.has("nemico"):
		# mosse dell'avversario già scritte
		tut["auto"] = true
		for f in p["nemico"]:
			var cmd = f.call(m)
			if cmd is Dictionary and not cmd.is_empty():
				_esegui(cmd)
		tut["auto"] = false
	_aggiorna_mappa()
	sporco = true

func _tut_avanti() -> void:
	tut["i"] += 1
	_tut_entra()

func _tut_lecito(cmd: Dictionary) -> bool:
	var p := _tut_passo()
	return p.has("fai") and p["fai"].call(m, cmd)

func _tut_fatto(_cmd: Dictionary) -> void:
	if tut.get("auto", false) or tut.get("libero", false):
		return
	tut["i"] += 1
	_tut_entra()

## riquadro del tutorial, sopra la mappa: restituisce quanto spazio occupa
func _d_tut_riquadro(area: Rect2) -> float:
	if tut.is_empty() or tut.get("libero", false):
		return 0.0
	var p := _tut_passo()
	if p.is_empty():
		return 0.0
	var pronto := coda.is_empty() and t_ev <= 0.0
	var ha: bool = not p.has("fai")
	var w := area.size.x - 16
	var tw := w - (250 if ha else 40)
	var th := UI.alto(UI.testo_f, p["s"], tw, 23)
	var h := maxf(48 + th + 12, 96)
	var n := UI.pannello(radice, Rect2(area.position.x + 8, area.position.y + 6, w, h), Color(1, 0.985, 0.92), UI.c("acc2"), 4, 6, 10)
	UI.scritta(n, Rect2(20, 8, tw, 32), "%d/%d  %s" % [tut["i"] + 1, tut["passi"].size(), p["t"]], 25, UI.c("acc2"), UI.stencil)
	UI.scritta(n, Rect2(20, 42, tw, th + 4), p["s"], 23, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
	if ha:
		UI.bottone(n, Rect2(w - 210, h / 2 - 28, 190, 56), "Avanti", _tut_avanti, "rosso", 27, pronto)
	return h + 10

## carta e azione che il passo del tutorial chiede di toccare
func _tut_aiuto() -> Dictionary:
	if tut.is_empty() or tut.get("libero", false):
		return {}
	var p := _tut_passo()
	return p["sol"].call(m) if p.has("sol") else {}

# ============================================================================ il tavolo
func _d_tavolo() -> void:
	var S := m.S
	var io := _io()
	var pv := _punto_vista()
	var tv := modo in ["tv", "assisti"] and not ospite
	var top := 78.0
	var basso := 112.0 if tv else 276.0
	var destra := 430.0 if _bot_attivo() else 332.0
	var ha_vei: bool = not S["v"].is_empty()
	var sinistra := 196.0 if ha_vei else 0.0
	var area := Rect2(sinistra, top, W - sinistra - destra, H - top - basso)
	var occupato := _d_tut_riquadro(area)
	area.position.y += occupato
	area.size.y -= occupato
	var cambiata := mappa.size != area.size
	mappa.position = area.position
	mappa.margine_sotto = 48.0
	mappa.size = area.size
	if cambiata:
		mappa.adatta()
	if m.cal():
		# Callisto per ora si gioca sulla tavola disegnata
		if mappa is Mappa3D:
			_cambia_vista.call_deferred(false)
	else:
		UI.bottone(radice, Rect2(area.end.x - 168, area.position.y + 10, 158, 44), "Vista 2D" if mappa is Mappa3D else "Vista 3D", func():
			_cambia_vista(not mappa is Mappa3D)
			_conserva("vista", "3d" if mappa is Mappa3D else "2d"), "scuro", 21)
	_d_testata(top)
	if ha_vei:
		_d_veicoli(Rect2(0, top, sinistra, H - top - basso), pv)
	_d_colonna(Rect2(W - destra, top, destra, H - top - basso), io)
	if tv:
		_d_sotto_tv(Rect2(0, H - basso, W, basso))
	else:
		_d_mano(Rect2(0, H - basso, W, basso), io, pv)
	_d_messaggio(area, io)
	if m is MotoreStalingrad and io >= 0 and not sel.has("o") and (m as MotoreStalingrad).puo_aggirare(io):
		UI.bottone(radice, Rect2(area.position.x + 12, area.position.y + 10, 330, 52), "Annuncia l'aggiramento", func(): _esegui({"t": "fianco"}), "rosso", 24)
	if sel.has("o") and io >= 0:
		_d_scelta(area)
	if S["fase"] == "posa" and io >= 0:
		_d_posa(area)
	if not esito_dadi.is_empty():
		_d_dadi(area)
	if not rivela.is_empty():
		_d_rivela()
	if coperto and modo == "locale" and coda.is_empty() and t_ev <= 0.0 and S["fase"] != "fine":
		_d_passa()
	elif pannello_ap != "" and (pannello_ap != "fine" or (coda.is_empty() and t_ev <= 0.0)):
		_d_pannello()

func _d_testata(h: float) -> void:
	var S := m.S
	var n := UI.pannello(radice, Rect2(0, 0, W, h), UI.c("fascia"), Color.TRANSPARENT, 0, 0, 8)
	var lw := minf((W - 420) / 2, 640)
	for g in 2:
		var fa: String = m.sc["faz"][g]
		var x := 0.0 if g == 0 else W - lw
		var attivo: bool = S["turno"] == g or (S["fase"] == "iniziativa" and S["scelta"][g] == -1)
		var b := UI.pannello(n, Rect2(x, 0, lw, h), UI.FAZ[fa], Color(1, 0.86, 0.35), 4 if attivo else 0, 0)
		UI.pannello(b, Rect2(6, 5, 68, 68), Color(0.97, 0.94, 0.86), Color.TRANSPARENT, 0, 34).mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.figura(b, Rect2(8, 7, 64, 64), "segnalini/" + fa + "_2")
		var nome: String = m.faz(g) + ("" if posti.is_empty() or posti[g]["nome"] == m.faz(g) else ", " + posti[g]["nome"])
		var cw := lw - 80 - 118
		UI.scritta(b, Rect2(80, 5, cw - (54 if S["ini"] == g else 0), 28), nome, 24, Color(1, 0.98, 0.93), UI.stencil)
		if S["ini"] == g:
			UI.figura(b, Rect2(80 + cw - 46, 3, 32, 32), "segnalini/ini_" + fa)
		UI.scritta(b, Rect2(80, 33, cw, 42), m.testo_obiettivo(g), 17, Color(1, 0.98, 0.93, 0.95), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		# avanzamento dell'obiettivo: segue le animazioni, non le anticipa
		var ob: Array = tabella[g] if tabella.size() == 2 else m.stato_obiettivo(g)
		var s: String = ob[0]
		var sotto: String = ob[1]
		var q := UI.pannello(b, Rect2(lw - 112, 8, 102, 62), Color(0, 0, 0, 0.28), Color.TRANSPARENT, 0, 5)
		UI.scritta(q, Rect2(4, 0, 94, 40), s, 34, Color.WHITE, UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		UI.scritta(q, Rect2(1, 38, 100, 20), sotto, 15 if sotto.length() < 14 else 13, Color(1, 1, 1, 0.9), UI.testo_f, HORIZONTAL_ALIGNMENT_CENTER)
		UI.zona(b, Rect2(lw - 116, 4, 110, 70), func():
			pannello_ap = "" if pannello_ap == "punti" else "punti"
			sporco = true)
	var cx := lw
	var cw := W - lw * 2
	UI.scritta(n, Rect2(cx + 8, 4, cw - 16, 28), m.sc["titolo"], 23, UI.c("chiaro"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	var fasi := ["Iniziativa", m.faz(S["ini"]), m.faz(1 - S["ini"])]
	var att := 0 if S["fase"] in ["iniziativa", "posa"] else (1 if S["turno"] == S["ini"] else 2)
	UI.scritta(n, Rect2(cx + 8, 30, cw - 16, 20), "Round %d" % S["round"], 17, UI.c("chiaro"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)
	var fw := (cw - 40) / 3
	for i in 3:
		var qui: bool = i == att and S["fase"] != "fine"
		var r := UI.pannello(n, Rect2(cx + 16 + i * (fw + 4), 51, fw, 23), Color(1, 0.86, 0.35) if qui else Color(1, 1, 1, 0.16), Color.TRANSPARENT, 0, 3)
		UI.scritta(r, Rect2(4, 0, fw - 8, 23), fasi[i], 16, Color(0.15, 0.12, 0.05) if qui else UI.c("chiaro"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)

func _carta(p: Node, r: Rect2, c: int, mod := Color.WHITE) -> void:
	UI.figura(p, r, "carte/" + M.immagine(c), mod)

func _d_mano(r: Rect2, io: int, pv: int) -> void:
	var S := m.S
	var n := UI.pannello(radice, r, Color(UI.c("fondo"), 0.93), Color.TRANSPARENT, 0, 0)
	if pv < 0:
		return
	var g := pv
	var fa: String = m.sc["faz"][g]
	var p: Dictionary = S["p"][g]
	# mazzo e scarti
	var ch := r.size.y - 52
	var cw := ch * 455 / 631
	var dw := cw * 0.72
	var dh := ch * 0.72
	for i in 2:
		var x := 14 + i * (dw + 12)
		var l: Array = p["mazzo"] if i == 0 else p["scarti"]
		UI.pannello(n, Rect2(x, 14, dw, dh), Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.2), 2, 8)
		if not l.is_empty():
			if i == 0:
				UI.figura(n, Rect2(x, 14, dw, dh), "carte/%s_dorso" % fa)
			else:
				_carta(n, Rect2(x, 14, dw, dh), l[-1])
		UI.scritta(n, Rect2(x - 4, 16 + dh, dw + 8, 24), "%s: %d" % ["Mazzo" if i == 0 else "Scarti", l.size()], 19, UI.c("chiaro"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)
	if not p["scarti"].is_empty():
		UI.zona(n, Rect2(14 + dw + 12, 14, dw, dh), func(): _apri("riserve"))
	UI.scritta(n, Rect2(14, 44 + dh, dw * 2 + 12, 24), ("Riserva: %d   Perdite: %d" if m is MotoreStalingrad else "Riserva: %d   Eliminate: %d") % [p["riserva"].size(), p["elim"].size()], 17, Color(UI.c("chiaro"), 0.8), UI.testo_f, HORIZONTAL_ALIGNMENT_CENTER)
	# pulsanti a destra
	var bw := 316.0
	var bx := W - bw - 10
	var mio := io == g
	var turno: bool = mio and S["fase"] == "turno"
	UI.bottone(n, Rect2(bx, 12, bw, 62), "Fine turno", _fine_turno, "rosso", 30, turno and (tut.is_empty() or tut.get("libero", false) or _tut_passo().has("fai")))
	var mw := (bw - 8) / 2
	UI.bottone(n, Rect2(bx, 82, mw, 52), "Consiglio", func(): _chiedi_consiglio(), "forte", 22, mio and not ospite and (tut.is_empty() or tut.get("libero", false)))
	UI.bottone(n, Rect2(bx + mw + 8, 82, mw, 52), "Riserve", func(): _apri("riserve"), "", 22)
	UI.bottone(n, Rect2(bx, 142, mw, 52), "Diario", func(): _apri("diario"), "", 22)
	UI.bottone(n, Rect2(bx + mw + 8, 142, mw, 52), "Regole", func(): _apri_regole("tavolo"), "", 22)
	UI.bottone(n, Rect2(bx, 202, mw, 52), "Vista intera", func(): mappa.adatta(), "", 22)
	UI.bottone(n, Rect2(bx + mw + 8, 202, mw, 52), "Menu", func(): _apri("opzioni"), "", 22)
	# mano
	if modo == "locale" and coperto:
		return
	var x0 := 14 + dw * 2 + 40
	var spazio := bx - x0 - 16
	var mano: Array = p["mano"].duplicate()
	var attiva: Dictionary = S["att"]
	var tutte: Array = mano.duplicate()
	if not attiva.is_empty() and mio and p["gioco"].has(attiva["c"]) and (not attiva["fatto"] or not m.opzioni_veicolo(g, attiva["c"]).is_empty()):
		tutte.push_front(attiva["c"])
	var k := tutte.size()
	if k == 0:
		var s := "Nessuna carta in mano: chiudi il turno." if turno else ("Hai scelto la carta per l'iniziativa." if S["fase"] == "iniziativa" and S["scelta"][g] != -1 else "La mano si pesca all'inizio del round.")
		UI.scritta(n, Rect2(x0, 80, spazio, 60), s, 24, Color(UI.c("chiaro"), 0.85), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER)
	var aiuto := _tut_aiuto() if mio else {}
	var passo := minf(cw + 12, (spazio - cw) / maxf(1, k - 1))
	var larg := passo * (k - 1) + cw
	var x := x0 + (spazio - larg) / 2
	for i in k:
		var c: int = tutte[i]
		var scelta: bool = sel.get("c", -1) == c
		var ne := M.chiave(c).ends_with("_ne")
		var spenta: bool = (mio and S["fase"] == "turno" and ne) or not mio
		var y := 6.0 if scelta else 26.0
		var rc := Rect2(x + i * passo, y, cw, ch)
		if aiuto.get("c", -1) == c and not scelta:
			UI.pannello(n, rc.grow(6), Color(0.4, 0.95, 0.35), Color.TRANSPARENT, 0, 14)
		if scelta:
			UI.pannello(n, rc.grow(4), Color(1, 0.86, 0.35), Color.TRANSPARENT, 0, 14)
		elif attiva.get("c", -1) == c and p["gioco"].has(c):
			UI.pannello(n, rc.grow(3), Color(0.5, 0.85, 1.0), Color.TRANSPARENT, 0, 14)
		_carta(n, rc, c, Color(0.62, 0.62, 0.6) if spenta else Color.WHITE)
		if not ne and m.soppressa(c):
			UI.scritta(UI.pannello(n, Rect2(rc.position + Vector2(6, ch * 0.42), Vector2(cw - 12, 28)), Color(0.75, 0.3, 0.12, 0.95), Color.TRANSPARENT, 0, 3), Rect2(2, 0, cw - 16, 28), "Soppressa", 19, Color.WHITE, UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		if mio and (not ne or S["fase"] == "iniziativa"):
			UI.zona(n, rc, func(): _scegli_carta(c))

func _fine_turno() -> void:
	# prima di chiudere: se restano carte utili lo si dice una volta sola
	if not sel.is_empty():
		_pulisci_scelta()
	_esegui({"t": "fine"})

func _apri(s: String) -> void:
	pannello_ap = "" if pannello_ap == s else s
	rete.suono("tocca")
	sporco = true

# ---------------------------------------------------------------------------- la carta scelta: è lei il pannello dei comandi
## riquadri delle azioni sulla carta, in proporzione (455 x 631)
func _celle(k: String) -> Array:
	var t: Dictionary = M.D["tipi"][k]
	var n: int = t["az"].size()
	if t.has("des"):
		# Stalingrad: riquadri misurati sulle carte (tools/celle_stalingrad.py)
		var ce: Array = M.D.get("st_celle", {}).get(t["des"][0], [])
		return ce.map(func(q): return Rect2(q[0], q[1], q[2], q[3]))
	var r1 := 526.0
	var r2 := 591.0
	var l: Array
	if t.has("lay"):
		# Callisto: righe da una o due azioni
		var rr: Array = [r1, r2] if t["lay"].size() == 2 else [(r1 + r2) / 2]
		for i in t["lay"].size():
			if t["lay"][i] == 1:
				l.append([60, 396, rr[i]])
			else:
				l.append([12, 226, rr[i]])
				l.append([234, 446, rr[i]])
		return l.map(func(q): return Rect2(q[0], q[2] - 29, q[1] - q[0], 57))
	if t["cmd"] and n == 2:
		l = [[106, 350, r1], [106, 350, r2]]
	elif t["cmd"]:
		l = [[88, 226, r1], [234, 370, r1], [106, 350, r2]]
	else:
		l = [[12, 226, r1], [234, 446, r1], [12, 226, r2], [234, 446, r2]]
	if k == "lr_sa":
		l = [l[0], l[1], l[3]]
	if k == "it_ce":
		l = [l[0], l[1], [60, 400, r2]]
	return l.map(func(q): return Rect2(q[0], q[2] - 31, q[1] - q[0], 61))

func _d_colonna(r: Rect2, io: int) -> void:
	var S := m.S
	var n := UI.pannello(radice, r, Color(UI.c("fondo"), 0.93), Color.TRANSPARENT, 0, 0)
	var w := r.size.x - 24
	if io >= 0 and sel.has("c") and S["fase"] in ["turno", "iniziativa"]:
		var c: int = sel["c"]
		var k := M.chiave(c)
		var ini: bool = S["fase"] == "iniziativa"
		var opz := _opzioni()
		var vei := m.opzioni_veicolo(io, c)
		var extra := opz.filter(func(o): return o["i"] >= M.VEIC or o["i"] >= _celle(k).size())
		var nb := extra.size() + vei.size()
		var righe := ceili(nb / 2.0) if nb > 2 else nb
		var bh := 44.0
		var ch := minf(r.size.y - 16 - righe * (bh + 6), w * 631 / 455)
		if ini:
			ch = minf(r.size.y - 90, w * 631 / 455)
		var cw := ch * 455 / 631
		var cx := (r.size.x - cw) / 2
		_carta(n, Rect2(cx, 8, cw, ch), c)
		var y := 14 + ch
		if ini:
			UI.bottone(n, Rect2(12, y, w, 60), "Offri per l'iniziativa: %d" % M.tipo_di(c)["ini"], func(): _esegui({"t": "ini", "g": io, "c": c}), "rosso", 24)
			return
		var f := cw / 455.0
		var ce := _celle(k)
		var aiuto := _tut_aiuto()
		var guida_i: int = aiuto.get("i", -1) if aiuto.get("c", -1) == c else -1
		for i in ce.size():
			if i >= M.D["tipi"][k]["az"].size():
				break
			var q: Rect2 = ce[i]
			var rr := Rect2(cx + q.position.x * f, 8 + q.position.y * f, q.size.x * f, q.size.y * f)
			var o := {}
			for z in opz:
				if z["i"] == i:
					o = z
			if o.is_empty():
				UI.pannello(n, rr, Color(0.93, 0.92, 0.88, 0.72), Color.TRANSPARENT, 0, 4).mouse_filter = Control.MOUSE_FILTER_IGNORE
			else:
				var attiva: bool = sel.has("o") and sel["o"]["i"] == i
				var pan := UI.pannello(n, rr, Color(1, 0.8, 0.2, 0.45) if attiva else Color(1, 0.86, 0.35, 0.13), Color(0.85, 0.5, 0.05) if attiva else (Color(0.2, 0.75, 0.2) if guida_i == i else Color(0.9, 0.62, 0.1)), 4 if attiva or guida_i == i else 2, 6)
				pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
				UI.zona(n, rr.grow(3), func(): _scegli_azione(o))
		var voci: Array = []
		for o in extra:
			voci.append([_nome_extra(c, o), func(): _scegli_azione(o), "rosso" if o["i"] == M.RIPRENDI else ("forte" if o["i"] < M.SCAMBIA else "")])
		for o in vei:
			var posto: String = ["guida", "centro", "retro"][o["p"]]
			var s: String = {"sali": "Sali: %s, %s" % [M.nome_pedina(o["v"]), posto], "scendi": "Scendi dal veicolo", "sposta": "Spostati: %s" % posto}[o["m"]]
			voci.append([s, func(): _esegui({"t": "vei", "c": c, "m": o["m"], "v": o["v"], "p": o["p"]}), "scuro"])
		var due := voci.size() > 2
		for i in voci.size():
			var bw := (w - 6) / 2 if due else w
			UI.bottone(n, Rect2(12 + (i % 2) * (bw + 6) if due else 12.0, y + (i / 2 if due else i) * (bh + 6), bw, bh), voci[i][0], voci[i][1], voci[i][2], 19)
		return
	if _bot_attivo() and not bot_vista.is_empty():
		_d_bot(n, r)
		return
	# niente di scelto: l'ultima carta giocata e le carte già giocate nel turno
	if not vetrina.is_empty() and vetrina["c"] >= 0:
		var fa: String = m.sc["faz"][vetrina["g"]]
		var tit := UI.pannello(n, Rect2(12, 8, w, 34), UI.FAZ[fa], Color.TRANSPARENT, 0, 3)
		var a: String = {"riparo": "Al riparo", "riprendi": "Si riprende", "scambia": "Scambio di posto", "sali": "Sale a bordo", "scendi": "Scende", "sposta": "Cambia posto"}.get(vetrina["a"], M.NOMI_AZ.get(vetrina["a"], ""))
		UI.scritta(tit, Rect2(8, 0, w - 16, 34), "%s: %s" % [m.faz(vetrina["g"]), a], 22, Color(1, 0.98, 0.93), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		var gio: Array = S["p"][vetrina["g"]]["gioco"].filter(func(c): return c != vetrina["c"])
		var ch := minf(r.size.y - 58 - 104, w * 631 / 455)
		var cw := ch * 455 / 631
		_carta(n, Rect2((r.size.x - cw) / 2, 48, cw, ch), vetrina["c"])
		if not gio.is_empty():
			var sh := minf(96, r.size.y - 60 - ch)
			var sw := sh * 455 / 631
			var ps := minf(sw + 5, (w - sw) / maxf(1, gio.size() - 1))
			for i in gio.size():
				if gio[i] >= 0:
					_carta(n, Rect2(12 + i * ps, 54 + ch, sw, sh), gio[i])
	else:
		var ch := minf(r.size.y - 70, w * 631 / 455)
		UI.figura(n, Rect2(12, 14, w, ch), "carte/%s_dorso" % m.sc["faz"][maxi(_punto_vista(), 0)], Color(1, 1, 1, 0.35))
		UI.scritta(n, Rect2(22, ch * 0.55, w - 20, 120), "Tocca una carta della mano: qui compare in grande e i suoi riquadri diventano i comandi.", 21, UI.c("chiaro"), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, true)

func _nome_extra(c: int, o: Dictionary) -> String:
	if o["i"] >= M.TRASP:
		return "%s %d con %d passegger%s" % [M.NOMI_AZ[o["a"]], o["x"], o["con"].size(), "o" if o["con"].size() == 1 else "i"]
	if o["i"] == M.EQUIP:
		return {"laser": "Torretta laser: Attacca 2", "radio": "Torre radio: Dirigi 1", "porte": "Apri una porta"}.get(o.get("eq", ""), "Equipaggiamento")
	match o["i"]:
		M.RIPARO:
			return "Al riparo (in riserva)"
		M.RIPRENDI:
			return "Riprenditi"
		M.SCAMBIA:
			return "Scambia posto"
	return "%s%s%s" % [M.NOMI_AZ[o["a"]], " %d" % o["x"] if o["x"] > 0 else "", " (veicolo)" if o["i"] >= M.VEIC else ""]

func _d_messaggio(area: Rect2, io: int) -> void:
	var s := ""
	var S := m.S
	if _avv != "":
		s = _avv
	elif consiglio != "" and io >= 0:
		s = consiglio
	elif c_ia != null:
		s = "Studio la situazione..."
	elif not coda.is_empty() or t_ev > 0.0 or io < 0:
		s = diario[-1]["s"] if not diario.is_empty() else ""
		if io < 0 and S["fase"] != "fine" and coda.is_empty() and t_ev <= 0.0:
			var a := _attori()
			if not a.is_empty() and not posti.is_empty() and s == "":
				s = "Tocca a %s." % posti[a[0]]["nome"]
	elif S["fase"] == "iniziativa":
		s = "Iniziativa: tocca una carta e offrila. Il valore in alto a sinistra più alto comincia; la carta va negli scarti."
	elif S["fase"] == "posa":
		s = "Tocca la tessera in cui nascondere il Guastatore." if S["turno"] == 0 else "Posa le mine: tocca un segno + (antiuomo %d, anticarro %d da posare)." % [S["posa"]["u"], S["posa"]["c"]]
	elif sel.has("o"):
		s = _istruzione()
	elif sel.has("c"):
		s = "Tocca un riquadro della carta qui a destra per dare l'ordine."
	else:
		s = "Tocca a te: scegli una carta da giocare, oppure chiudi il turno."
	if s == "":
		return
	var w := minf(area.size.x - 20, UI.forte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40)
	var righe := 1 if UI.forte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 36 <= w else 2
	var h := 36.0 if righe == 1 else 62.0
	var n := UI.pannello(radice, Rect2(area.position.x + (area.size.x - w) / 2, area.end.y - h - 6, w, h), Color(0.1, 0.09, 0.07, 0.9), Color(1, 0.86, 0.35, 0.8), 2 if consiglio != "" and s == consiglio else 0, 6)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.scritta(n, Rect2(16, 0, w - 32, h), s, 22, Color(1, 0.97, 0.88), UI.forte, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, righe > 1)
	_avv = ""

func _istruzione() -> String:
	return cal_testo(_istruzione0())

func _istruzione0() -> String:
	var o: Dictionary = sel["o"]
	match o["m"]:
		"passi":
			return "Tocca le tessere verdi in cui esplorare: su quelle nuove posi un segnalino e prendi una Nebbia di Guerra."
		"meta":
			return "Tocca la tessera verde in cui andare."
		"dirigi":
			return "Tocca la tessera verde di arrivo." if sel.has("b") else "Tocca la pedina da spostare."
		"bersaglio":
			if sel.has("vittime"):
				return "Scegli chi colpire a bordo."
			return "Tocca un bersaglio: la percentuale è la probabilità di riuscita."
		"tessera":
			return {"punta": "Tocca la tessera da puntare (almeno a 3 tessere di distanza)."}.get(o["a"], "Tocca la tessera da colpire.")
		"unita":
			return "Tocca la pedina."
		"riserva":
			return "Scegli fino a %d carte dalla riserva: vanno %s." % [o["x"], "in mano" if o["a"] == "aereo" else "negli scarti"]
		"gioco":
			return "Scegli la carta giocata da riprendere in mano."
		"naviga":
			return "Tocca fino a %d tessere collegate fra loro, a partire dal veicolo." % o["x"]
		"sorveglia":
			return "Tocca fino a %d tessere, ovunque." % o["x"]
		"mina":
			return "Scegli il tipo di mina, poi tocca un segno + sul confine."
		"traccia":
			return "Tocca fino a %d spazi collegati fra loro, il primo vicino a un'unità della squadra: su quelli nuovi posi un segnalino e prendi un'Interferenza." % o["x"]
		"porta":
			return "Scegli la porta da aprire."
	return ""

## pulsanti che completano la scelta sulla mappa e strisce di carte
func _d_scelta(area: Rect2) -> void:
	var o: Dictionary = sel["o"]
	var b: Array = []
	match o["m"]:
		"passi", "meta":
			var x: Array = sel["x"]
			if o["m"] == "passi" and not x.is_empty() and o["l"].has(x):
				b.append(["Fermati qui", func(): _manda(sel["x"]), "forte"])
			for w in o["l"]:
				if not w.is_empty() and w[-1] == -1 and (o["m"] == "meta" or w.slice(0, -1) == x):
					b.append(["Fuggi dal campo", func(): _manda(w), "rosso"])
					break
			if o["l"].has([]) and x.is_empty():
				b.append(["Schiera e resta", func(): _manda([]), "forte"])
		"dirigi":
			if sel.has("b"):
				for w in o["l"]:
					if w["b"] == sel["b"] and w["p"][-1] == -1:
						b.append(["Fuggi dal campo", func(): _manda(w), "rosso"])
		"naviga", "sorveglia", "traccia":
			if not sel["x"].is_empty():
				b.append(["Conferma", func(): _manda(sel["x"]), "forte"])
		"porta":
			for i in o["l"]:
				var pp: Array = m.S["porte"][i]
				b.append(["Porta %s-%s" % [m.nome_tessera(pp[0]), m.nome_tessera(pp[1])], func(): _manda(i), "forte"])
		"mina":
			for t in sel["tipi"]:
				b.append([{"u": "Antiuomo", "c": "Anticarro", "viau": "Togli antiuomo", "viac": "Togli anticarro"}[t], func():
					sel["tipo"] = t
					_evidenzia()
					sporco = true, "forte" if sel["tipo"] == t else ""])
	b.append(["Annulla", func():
		var c: int = sel["c"]
		_pulisci_scelta()
		_scegli_carta(c), ""])
	if o["m"] in ["riserva", "gioco"] or sel.has("vittime"):
		_d_striscia(area)
		return
	var bw := 190.0
	var tot := b.size() * (bw + 10) - 10
	for i in b.size():
		UI.bottone(radice, Rect2(area.position.x + (area.size.x - tot) / 2 + i * (bw + 10), area.end.y - 102, bw, 50), b[i][0], b[i][1], b[i][2], 22)

func _d_striscia(area: Rect2) -> void:
	var o: Dictionary = sel["o"]
	var g := _io()
	var voci: Array = []        # [immagine, quante, presa, callback]
	var tit := ""
	if sel.has("vittime"):
		tit = "Chi colpisci a bordo?"
		for w in sel["vittime"]:
			voci.append(["pedine/" + w["o"], -1, 0, func(): _manda({"b": w["b"], "o": w["o"]})])
	elif o["m"] == "riserva" and m is MotoreStalingrad:
		tit = "Riserva: scegli fino a %d carte" % o["x"]
		var gr := _gruppi_st(o["l"])
		for nome in gr:
			var ks: Array = gr[nome]
			var prese: int = ks.filter(func(k): return sel["x"].has(k)).size()
			voci.append(["carte/" + M.D["tipi"][ks[0]]["carte"][0], ks.size() - prese, prese, func():
				var libere: Array = ks.filter(func(k): return not sel["x"].has(k))
				if sel["x"].size() < o["x"] and not libere.is_empty():
					sel["x"].append(libere[0])
				else:
					for k in ks:
						sel["x"].erase(k)
				rete.suono("tocca")
				sporco = true])
	elif o["m"] == "riserva":
		tit = "Riserva: scegli fino a %d carte" % o["x"]
		for k in o["l"]:
			var quante := m.in_riserva(g, k)
			var prese: int = sel["x"].count(k)
			voci.append(["carte/" + M.D["tipi"][k]["carte"][0], quante - prese, prese, func():
				if sel["x"].size() < o["x"] and sel["x"].count(k) < m.in_riserva(g, k):
					sel["x"].append(k)
				elif sel["x"].has(k):
					while sel["x"].has(k):
						sel["x"].erase(k)
				rete.suono("tocca")
				sporco = true])
	else:
		tit = "Carte giocate: scegli %s" % ("la carta da riprendere" if o["x"] == 1 else "fino a %d carte" % o["x"])
		for c in o["l"]:
			voci.append(["carte/" + M.immagine(c), -1, 1 if sel["x"].has(c) else 0, func():
				if o["x"] == 1:
					_manda([c])
					return
				if sel["x"].has(c):
					sel["x"].erase(c)
				elif sel["x"].size() < o["x"]:
					sel["x"].append(c)
				sporco = true])
	var righe := 2 if voci.size() > 8 else 1
	var col := ceili(float(voci.size()) / righe)
	var disp := area.size.x - 40
	var ch := minf((area.size.y - 150) / righe - 34, 300)
	var cw := ch * 455 / 631
	if sel.has("vittime"):
		cw = minf(ch, 200)
		ch = cw
	if col * (cw + 10) > disp:
		cw = disp / col - 10
		ch = cw * (1.0 if sel.has("vittime") else 631.0 / 455)
	var w := maxf(col * (cw + 10) + 30, 560)
	var h := 60 + righe * (ch + 34) + 64
	var n := UI.foglio(radice, Rect2(area.position.x + (area.size.x - w) / 2, area.position.y + maxf(6, (area.size.y - h - 40) / 2), w, h), tit)
	for i in voci.size():
		var q: Array = voci[i]
		var in_riga := mini(col, voci.size() - (i / col) * col)
		var x := (w - in_riga * (cw + 10) + 10) / 2 + (i % col) * (cw + 10)
		var y := 62 + (i / col) * (ch + 34)
		if q[2] > 0:
			UI.pannello(n, Rect2(x - 4, y - 4, cw + 8, ch + 8), Color(0.9, 0.55, 0.05), Color.TRANSPARENT, 0, 12)
		UI.figura(n, Rect2(x, y, cw, ch), q[0], Color.WHITE if q[1] != 0 or q[2] > 0 else Color(0.6, 0.6, 0.6))
		if q[1] >= 0:
			UI.scritta(n, Rect2(x, y + ch + 2, cw, 26), "restano %d" % q[1] if q[2] == 0 else "prendi %d, restano %d" % [q[2], q[1]], 18, UI.c("acc2") if q[2] > 0 else UI.c("inch"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)
		UI.zona(n, Rect2(x, y, cw, ch), q[3])
	UI.bottone(n, Rect2(20, h - 58, 200, 46), "Annulla", func():
		var c: int = sel["c"]
		_pulisci_scelta()
		_scegli_carta(c), "", 22)
	if o["m"] == "riserva" or (o["m"] == "gioco" and o["x"] > 1):
		if not sel["x"].is_empty():
			UI.bottone(n, Rect2(230, h - 58, 130, 46), "Svuota", func():
				sel["x"] = []
				sporco = true, "", 20)
		UI.bottone(n, Rect2(w - 220, h - 58, 200, 46), "Conferma %d" % sel["x"].size(), func(): _manda(sel["x"]), "rosso", 24, not sel["x"].is_empty())

## Stalingrad: carte uguali (stesso nome e classe) raggruppate; prima le potenziate
func _gruppi_st(ks: Array) -> Dictionary:
	var l := ks.duplicate()
	l.sort_custom(func(a, b): return _rango_st(a) > _rango_st(b) or (_rango_st(a) == _rango_st(b) and a < b))
	var r := {}
	for k in l:
		var t: Dictionary = M.D["tipi"][k]
		var nome: String = t["nome"] + "|" + t.get("classe", "") + "|" + str(t["ini"])
		r.get_or_add(nome, []).append(k)
	return r

func _rango_st(k: String) -> int:
	return {"U": 2, "R": 0}.get(M.D["tipi"][k].get("classe", "S"), 1)

func _d_posa(area: Rect2) -> void:
	mappa.ev_tessere = {}
	mappa.ev_bordi = []
	if m.S["turno"] == 0:
		for q in m.opzioni_posa():
			mappa.ev_tessere[q["x"]] = C_VERDE
	else:
		var z: String = sel.get("tipo", "u")
		if m.S["posa"][z] == 0:
			z = "c" if z == "u" else "u"
		for q in m.opzioni_posa():
			if q["z"] == z:
				mappa.ev_bordi.append([q["x"], q["y"]])
		for i in 2:
			var k: String = ["u", "c"][i]
			UI.bottone(radice, Rect2(area.get_center().x - 230 + i * 240, area.end.y - 122, 220, 50), "%s: %d" % ["Antiuomo" if i == 0 else "Anticarro", m.S["posa"][k]], func():
				sel["tipo"] = k
				sporco = true, "forte" if z == k else "", 22, m.S["posa"][k] > 0)
	mappa.queue_redraw()

# ---------------------------------------------------------------------------- veicoli
func _d_veicoli(r: Rect2, pv: int) -> void:
	var n := UI.pannello(radice, r, Color(UI.c("fondo"), 0.93), Color.TRANSPARENT, 0, 0)
	var S := m.S
	var ordine: Array = []
	for g in ([1, 0] if pv != 1 else [0, 1]):
		for v in S["v"]:
			if S["v"][v]["g"] == g and S["v"][v]["st"] == 1:
				ordine.append(v)
	if ordine.is_empty():
		return
	var h := minf((r.size.y - 12) / ordine.size() - 8, (r.size.x - 16) * 632 / 961 + 8)
	var w := minf(r.size.x - 16, (h - 4) * 961 / 632)
	h = w * 632 / 961
	var tot := ordine.size() * (h + 8)
	var y := maxf(6, (r.size.y - tot) / 2)
	for v in ordine:
		_scheda_veicolo(n, Rect2((r.size.x - w) / 2, y, w, h), v)
		UI.zona(n, Rect2((r.size.x - w) / 2, y, w, h), func(): _apri("veicolo:" + v))
		y += h + 8

func _scheda_veicolo(p: Node, r: Rect2, v: String) -> void:
	var k := r.size.x / 961.0
	var vv: Dictionary = m.S["v"][v]
	UI.figura(p, r, "carte/" + v, Color(0.75, 0.7, 0.68) if vv["d"] >= M.CRITICO else Color.WHITE)
	var e := m.equipaggio(v)
	var cy := 455.0 if v == "v_carro" else 355.0
	if v == "v_carro":
		cy = 305.0
	for i in 3:
		if e[i] != "":
			var d := 236.0 * k
			UI.figura(p, Rect2(r.position + Vector2((177 + i * 304) * k - d / 2, cy * k - d / 2), Vector2(d, d)), "pedine/" + e[i] + ("_s" if m.S["u"][e[i]]["s"] == 1 else ""))
	for i in vv["d"]:
		var d := 92.0 * k
		UI.figura(p, Rect2(r.position + Vector2((60 + i * 96) * k, 20 * k), Vector2(d, d)), "segnalini/danno")

# ---------------------------------------------------------------------------- dadi, iniziativa, passaggio di schermo
func _d_dadi(area: Rect2) -> void:
	var e := esito_dadi
	var l: Array = e["d"]
	var lato := 92.0
	var w := maxf(l.size() * (lato + 14) + 50, 380)
	var n := UI.pannello(sopra, Rect2(area.position.x + (area.size.x - w) / 2, area.position.y + 14, w, 176), Color(0.1, 0.08, 0.06, 0.92), Color(0.45, 0.85, 0.4) if e["ok"] else Color(0.85, 0.35, 0.2), 4, 10, 12)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: int = e["s"]
	UI.scritta(n, Rect2(10, 6, w - 20, 32), "Serve %s" % ("uno 0" if s >= 10 else "%d o più (0 riesce sempre)" % s), 22, Color(1, 0.95, 0.85), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)
	for i in l.size():
		var v := 10 if l[i] == 0 else int(l[i])
		var bene := v == 10 or v >= s
		var d := Dado.new()
		d.valore = l[i]
		d.bene = bene
		UI.metti(n, d, Rect2((w - l.size() * (lato + 14) + 14) / 2 + i * (lato + 14), 40, lato, lato))
	UI.scritta(n, Rect2(10, 134, w - 20, 36), "COLPITO" if e["ok"] else "MANCATO", 30, Color(0.6, 0.95, 0.5) if e["ok"] else Color(1, 0.55, 0.4), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)

func _d_rivela() -> void:
	var c: Array = rivela["c"]
	var h := minf(H * 0.5, 470)
	var w := h * 455 / 631
	var n := UI.pannello(sopra, Rect2(W / 2 - w - 70, H * 0.16, w * 2 + 140, h + 130), Color(0.1, 0.09, 0.07, 0.94), UI.c("chiaro"), 3, 10, 20)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.scritta(n, Rect2(20, 8, w * 2 + 100, 44), "INIZIATIVA", 34, UI.c("chiaro"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	for g in 2:
		var x := 40 + g * (w + 60)
		if rivela["g"] == g:
			UI.pannello(n, Rect2(x - 6, 52, w + 12, h + 12), Color(1, 0.86, 0.35), Color.TRANSPARENT, 0, 20)
		if c[g] >= 0:
			_carta(n, Rect2(x, 58, w, h), c[g])
	UI.scritta(n, Rect2(20, h + 72, w * 2 + 100, 46), ("Parità: comincia %s" if rivela["pari"] else "Comincia %s") % m.faz(rivela["g"]), 30, Color(1, 0.86, 0.35), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)

func _d_passa() -> void:
	var g: int = _attori()[0]
	UI.pannello(sopra, Rect2(0, 0, W, H), Color(UI.c("fondo"), 0.97), Color.TRANSPARENT, 0, 0)
	var n := UI.foglio(sopra, Rect2(W / 2 - 380, H / 2 - 230, 760, 460), "Passa lo schermo", UI.FAZ[m.sc["faz"][g]])
	UI.figura(n, Rect2(300, 80, 160, 160), "segnalini/%s_2" % m.sc["faz"][g])
	UI.scritta(n, Rect2(30, 250, 700, 60), "Tocca a %s" % m.faz(g), 40, UI.c("inch"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	UI.scritta(n, Rect2(30, 306, 700, 40), "L'altro giocatore non guardi le carte." , 22, UI.c("tenue"), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER)
	UI.bottone(n, Rect2(160, 366, 440, 70), "Sono pronto", func():
		chi_vede = g
		coperto = false
		_aggiorna_mappa()
		sporco = true, "rosso", 30)

func _d_sotto_tv(r: Rect2) -> void:
	var n := UI.pannello(radice, r, Color(UI.c("fondo"), 0.95), Color.TRANSPARENT, 0, 0)
	var S := m.S
	var cw := 330.0
	for g in 2:
		var p: Dictionary = S["p"][g]
		var x := 14.0 if g == 0 else W - cw - 14
		var fa: String = m.sc["faz"][g]
		var k: int = p["mano"].size()
		for i in k:
			UI.figura(n, Rect2(x + i * minf(30, 150.0 / maxf(k, 1)), 14, 60, 83), "carte/%s_dorso" % fa)
		UI.scritta(n, Rect2(x + 200, 14, cw - 200, 28), "Mazzo %d" % p["mazzo"].size(), 20, UI.c("chiaro"), UI.forte)
		UI.scritta(n, Rect2(x + 200, 42, cw - 200, 28), "Scarti %d" % p["scarti"].size(), 20, UI.c("chiaro"), UI.forte)
		UI.scritta(n, Rect2(x + 200, 70, cw - 200, 28), "Eliminate %d" % p["elim"].size(), 20, UI.c("chiaro"), UI.forte)
	var x0 := cw + 30
	var w := W - 2 * x0 - 220
	for i in 3:
		var q := diario.size() - 3 + i
		if q >= 0:
			var d: Dictionary = diario[q]
			UI.scritta(n, Rect2(x0, 10 + i * 31, w, 30), d["s"], 23, Color(UI.c("chiaro"), 0.6 + 0.2 * i), UI.forte)
	UI.bottone(n, Rect2(W - x0 - 210, 10, 200, 44), "Diario", func(): _apri("diario"), "", 21)
	UI.bottone(n, Rect2(W - x0 - 210, 58, 200, 44), "Menu", func(): _apri("opzioni"), "", 21)

# ---------------------------------------------------------------------------- pannelli
func _d_pannello() -> void:
	var chiudi_a := ""         # il conto dei punti aperto a fine partita torna al riepilogo
	var velo := UI.pannello(sopra, Rect2(0, 0, W, H), Color(0, 0, 0, 0.55), Color.TRANSPARENT, 0, 0)
	if m.S["fase"] == "fine" and pannello_ap == "punti":
		chiudi_a = "fine"
	if pannello_ap != "fine":
		UI.zona(velo, Rect2(0, 0, W, H), func():
			pannello_ap = chiudi_a
			sporco = true)
	var chiudi := func():
		pannello_ap = chiudi_a
		sporco = true
	if pannello_ap.begins_with("veicolo:"):
		var v := pannello_ap.substr(8)
		var w := minf(W * 0.6, 1000)
		var n := UI.pannello(sopra, Rect2((W - w) / 2, (H - w * 0.66 - 110) / 2, w, w * 0.66 + 110), UI.c("carta"), UI.c("inch"), 3, 14, 16)
		_scheda_veicolo(n, Rect2(12, 12, w - 24, (w - 24) * 632 / 961), v)
		var vv: Dictionary = m.S["v"][v]
		UI.scritta(n, Rect2(20, w * 0.66 + 6, w - 40, 40), "Danni %d: fuori uso a %d, distrutto a %d. Difesa %s, corazza %d." % [vv["d"], M.CRITICO, M.INTEGRITA, "nessuna (solo Anticarro e Demolisci)" if M.D["veicoli"][v]["dif"] == 0 else str(M.D["veicoli"][v]["dif"]), M.D["veicoli"][v]["cor"]], 23, UI.c("inch"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)
		UI.bottone(n, Rect2(w / 2 - 110, w * 0.66 + 52, 220, 48), "Chiudi", chiudi, "forte", 24)
		return
	match pannello_ap:
		"riserve":
			_p_riserve(chiudi)
		"diario":
			var n := UI.foglio(sopra, Rect2(W / 2 - 560, 60, 1120, H - 120), "Diario di guerra")
			var righe := int((H - 120 - 130) / 31)
			var l := diario.slice(-righe)
			for i in l.size():
				var d: Dictionary = l[i]
				var c: Color = UI.FAZ[m.sc["faz"][d["g"]]] if d["g"] >= 0 else UI.c("acc2")
				UI.pannello(n, Rect2(20, 64 + i * 31, 8, 26), c, Color.TRANSPARENT, 0, 1)
				UI.scritta(n, Rect2(38, 62 + i * 31, 1060, 30), d["s"], 21, UI.c("inch") if d["g"] >= 0 else c, UI.testo_f if d["g"] >= 0 else UI.stencil)
			UI.bottone(n, Rect2(450, H - 120 - 60, 220, 48), "Chiudi", chiudi, "forte", 24)
		"punti":
			_p_punti(chiudi)
		"bot":
			_p_bot(chiudi)
		"opzioni":
			var n := UI.foglio(sopra, Rect2(W / 2 - 300, H / 2 - 355, 600, 710), "Menu")
			var v := [["Continua", chiudi, "forte"], ["Consigli a ogni decisione: " + ("sì" if guidata else "no"), func():
				guidata = not guidata
				consiglio = ""
				sporco = true, ""], ["Regolamento", func(): _apri_regole("tavolo"), ""], ["Schermo intero", func(): rete.schermo_intero(), ""], ["Ricomincia la missione", func():
				pannello_ap = ""
				if tut.is_empty():
					_nuova()
				else:
					_avvia_tutorial(tut["n"]), ""], ["Torna al menu (la partita resta salvata)", _esci, "rosso"]]
			if not ospite and tut.is_empty() and m.S["fase"] != "fine":
				if m.S["round"] >= 30:
					v.insert(5, ["Tregua: decidono i punti obiettivo", func():
						pannello_ap = ""
						_esegui({"t": "tregua"}), ""])
				elif modo in ["ia", "locale", "online"] and _punto_vista() >= 0:
					v.insert(5, ["Arrenditi", func():
						pannello_ap = ""
						_esegui({"t": "resa", "g": _punto_vista()}), ""])
			if m.S.get("solo", [0, 0]).has(1):
				v.insert(2, ["Schede del BOT", func():
					pannello_ap = "bot"
					sporco = true, ""])
				if not ospite:
					v.insert(3, ["Decisioni del BOT: " + T_MOSTRA[bot_mostra], _cambia_mostra, ""])
			var passo := minf(74, 620.0 / v.size())
			for i in v.size():
				if ospite and ((v[i][0] as String).begins_with("Consigli") or (v[i][0] as String).begins_with("Ricomincia")):
					continue
				UI.bottone(n, Rect2(40, 74 + i * passo, 520, passo - 11), v[i][0], v[i][1], v[i][2], 24)
		"fine":
			_p_fine()

func _esci() -> void:
	pannello_ap = ""
	tut = {}
	replay = {}
	if ospite:
		ospite = false
		osp["stato"] = ""
	m = null
	_vai("menu")

func _p_riserve(chiudi: Callable) -> void:
	var n := UI.foglio(sopra, Rect2(20, 40, W - 40, H - 80), "Riserve, scarti e perdite")
	var hh := (H - 80 - 130) / 2
	for q in 2:
		var g := q if _punto_vista() != 1 else 1 - q
		var fa: String = m.sc["faz"][g]
		var y := 62 + q * (hh + 4)
		var p: Dictionary = m.S["p"][g]
		var f := UI.pannello(n, Rect2(14, y, W - 68, 32), UI.FAZ[fa], Color.TRANSPARENT, 0, 3)
		var cont := {}
		for c in p["scarti"]:
			var kk := _nome_c(c)
			cont[kk] = cont.get(kk, 0) + 1
		var sca: Array = []
		for k in cont:
			sca.append(k + (" x%d" % cont[k] if cont[k] > 1 else ""))
		UI.scritta(f, Rect2(12, 0, W - 92, 32), "%s, riserva.   Scarti: %s" % [m.faz(g), ", ".join(sca) if not sca.is_empty() else "nessuno"], 20, Color(1, 0.98, 0.93), UI.forte)
		var tipi: Array = []
		for c in p["riserva"]:
			if not tipi.has(M.chiave(c)):
				tipi.append(M.chiave(c))
		tipi.sort_custom(func(a, b): return M.TI[a] < M.TI[b])
		var quante := {}
		if m is MotoreStalingrad:
			var gr := _gruppi_st(tipi)
			tipi = []
			for nome in gr:
				tipi.append(gr[nome][0])
				quante[gr[nome][0]] = 0
				for k in gr[nome]:
					quante[gr[nome][0]] += m.in_riserva(g, k)
		var ch := hh - 72
		var cw := minf(ch * 455 / 631, (W - 80) / maxf(tipi.size(), 1) - 6)
		for i in tipi.size():
			var k: String = tipi[i]
			UI.figura(n, Rect2(20 + i * (cw + 6), y + 38, cw, ch), "carte/" + M.D["tipi"][k]["carte"][0])
			UI.scritta(n, Rect2(20 + i * (cw + 6), y + 38 + ch, cw, 24), "x%d" % quante.get(k, m.in_riserva(g, k)), 20, UI.c("inch"), UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	UI.bottone(n, Rect2(W / 2 - 130, H - 80 - 56, 220, 46), "Chiudi", chiudi, "forte", 24)

var bot_scelta := "fu"

## le schede che guidano il BOT in questa missione
func _p_bot(chiudi: Callable) -> void:
	var g: int = m.S["solo"].find(1)
	var tr: Dictionary = bot_vista.get("tr", {})
	if not tr.is_empty() and _bot_attivo():
		g = tr["g"]
	else:
		tr = {}
	var fa: String = m.sc["faz"][g]
	var n := UI.foglio(sopra, Rect2(16, 16, W - 32, H - 32), "Schede del BOT, %s" % m.faz(g))
	var tipi: Array = []
	for k in Bot.NOMI:
		var ha: bool = m.S["p"][g]["riserva"].any(func(c): return M.chiave(c).substr(3, 2) == k) or m.S["p"][g]["mano"].any(func(c): return M.chiave(c).substr(3, 2) == k) \
			or m.S["p"][g]["mazzo"].any(func(c): return c >= 0 and M.chiave(c).substr(3, 2) == k) or m.S["p"][g]["scarti"].any(func(c): return M.chiave(c).substr(3, 2) == k)
		if ha and not Bot.scheda(k, Bot.numero(m.sc), fa).is_empty():
			tipi.append(k)
	tipi.append("peric")
	if not tipi.has(bot_scelta):
		bot_scelta = tipi[0]
	var titolo := func(k: String) -> String: return "Nemici pericolosi" if k == "peric" else Bot.NOMI[k]
	# a sinistra i soldati, a destra la scheda di quello scelto
	var alto := H - 32 - 62 - 66
	var bh := minf(60, alto / tipi.size() - 6)
	for i in tipi.size():
		UI.bottone(n, Rect2(12, 62 + i * (bh + 6), 330, bh), titolo.call(tipi[i]), func():
			bot_scelta = tipi[i]
			sporco = true, "forte" if tipi[i] == bot_scelta else "", 23)
	var s := Bot.scheda(bot_scelta, Bot.numero(m.sc), fa)
	var elenco := bot_scelta == "peric"
	if elenco:
		s = {"n": "nostra" if m.dati_solo(g).is_empty() else "", "linee": []}
	var cw := W - 32 - 366
	var q := UI.pannello(n, Rect2(354, 62, cw, alto), Color(0.97, 0.95, 0.88), Color(0.16, 0.13, 0.09), 2, 12)
	var testa := UI.pannello(q, Rect2(0, 0, cw, 46), UI.FAZ[fa], Color.TRANSPARENT, 0, 10)
	UI.scritta(testa, Rect2(18, 0, cw - 200, 46), titolo.call(bot_scelta), 30, Color(1, 0.98, 0.93), UI.stencil)
	UI.scritta(testa, Rect2(cw - 200, 0, 184, 46), "dal più al meno" if elenco else (("scheda " + s["n"]) if s["n"] != "nostra" else "scheda scritta da noi"), 21, Color(1, 0.98, 0.93, 0.85), UI.macchina, HORIZONTAL_ALIGNMENT_RIGHT)
	var testi: Array = s["linee"].map(func(r):
		var t := Bot.testo_riga(r)
		var tutto: String = (t[0] + ": " if t[0] != "" else "") + t[1]
		return tutto.left(1).to_upper() + tutto.substr(1))
	if elenco:
		testi = Bot.testo_pericolosi(m, g)
	if s.has("come"):
		testi.push_front("%s: vale la scheda del %s" % [Bot.testo_riga({"se": s["come"][0], "fa": "ripara"})[0], Bot.NOMI[s["come"][1]]])
	var corpo := 25
	while corpo > 13:
		var tot := 0.0
		for t in testi:
			tot += _alto_testo(t, cw - 100, corpo) + 14
		if tot <= alto - 60:
			break
		corpo -= 1
	var y := 56.0
	for r in testi.size():
		var a := _alto_testo(testi[r], cw - 100, corpo)
		var k := r - (1 if s.has("come") else 0)
		if k >= 0:
			UI.scritta(q, Rect2(8, y, 60, a + 6), Bot.ROMANI[k], corpo + 3, UI.FAZ[fa], UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		var seguita: bool = k >= 0 and tr.get("tipo", "") == bot_scelta and tr.get("riga", -1) == k
		var b := UI.pannello(q, Rect2(72, y, cw - 86, a + 6), Color(1, 0.86, 0.35, 0.6) if seguita else Color(UI.FAZ[fa], 0.13), Color(0.85, 0.5, 0.05) if seguita else (Color.TRANSPARENT if k >= 0 else UI.FAZ[fa]), 3 if seguita else (0 if k >= 0 else 2), 4)
		UI.scritta(b, Rect2(8, 3, cw - 100, a), testi[r], corpo, UI.c("inch"), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, true)
		y += a + 14
	UI.bottone(n, Rect2((W - 32) / 2 - 110, H - 32 - 56, 220, 46), "Chiudi", chiudi, "forte", 24)

func _alto_testo(t: String, w: float, corpo: int) -> float:
	return UI.testo_f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w - 4, corpo).y + 2

## il conto dei punti, voce per voce
func _p_punti(chiudi: Callable) -> void:
	var l := m.dettaglio_punti()
	var con_punti := false
	for g in 2:
		for o in m._obiettivi(g):
			if o["t"] == "punti":
				con_punti = true
	if not con_punti:
		l = []
	var righe := ceili(l.size() / 2.0) if l.size() > 8 else l.size()
	var h := 330.0 + righe * 42
	var n := UI.foglio(sopra, Rect2(W / 2 - 520, (H - h) / 2, 1040, h), "A che punto siamo")
	for g in 2:
		var fa: String = m.sc["faz"][g]
		var q := UI.pannello(n, Rect2(20 + g * 505, 66, 495, 116), UI.FAZ[fa], Color.TRANSPARENT, 0, 6)
		var st := m.stato_obiettivo(g)
		UI.scritta(q, Rect2(16, 6, 300, 36), m.faz(g), 28, Color(1, 0.98, 0.93), UI.stencil)
		UI.scritta(q, Rect2(16, 44, 320, 66), m.testo_obiettivo(g), 20, Color(1, 0.98, 0.93), UI.testo_f, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP, true)
		UI.scritta(q, Rect2(330, 12, 155, 56), st[0], 46, Color.WHITE, UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		UI.scritta(q, Rect2(330, 74, 155, 30), st[1], 19, Color.WHITE, UI.testo_f, HORIZONTAL_ALIGNMENT_CENTER)
	for i in l.size():
		var v: Array = l[i]
		var due := l.size() > 8
		var x := 20.0 + (505.0 * (i / righe) if due else 0.0)
		var w := 495.0 if due else 1000.0
		var y := 194.0 + (i % righe) * 42
		var col: Color = UI.FAZ[m.sc["faz"][v[2]]] if v[2] >= 0 else Color(0.62, 0.58, 0.5)
		var r := UI.pannello(n, Rect2(x, y, w, 37), Color(1, 1, 1, 0.55), col, 2, 4)
		UI.pannello(r, Rect2(0, 0, 46, 37), col, Color.TRANSPARENT, 0, 4)
		UI.scritta(r, Rect2(0, 1, 46, 35), str(v[1]), 25, Color.WHITE, UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
		UI.scritta(r, Rect2(58, 2, w - 210, 33), v[0], 21, UI.c("inch"), UI.forte)
		UI.scritta(r, Rect2(w - 150, 2, 140, 33), m.faz(v[2]) if v[2] >= 0 else ("di nessuno" if v[2] == -1 else "intatta"), 20, col.darkened(0.15), UI.forte, HORIZONTAL_ALIGNMENT_RIGHT)
	var y2 := 200.0 + righe * 42
	UI.scritta(n, Rect2(30, y2, 980, 58), ("Contano solo le tessere controllate, col simbolo della nazione: il binocolo dice solo che la tessera è stata esplorata." + (" Le strutture danno punti all'Italia se controlla la tessera, agli LRDG se le distruggono." if m.africa() else " Se il nemico ne prende il controllo, i punti passano a lui.")) if con_punti else "In questa missione non si contano i punti: decidono gli obiettivi scritti qui sopra.", 20, UI.c("tenue"), UI.testo_f, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, true)
	UI.bottone(n, Rect2(410, h - 62, 220, 48), "Chiudi", chiudi, "forte", 24)

## il log della partita: posizione iniziale, tutti gli ordini, dadi ed esito
func _scarica_log() -> void:
	var d := registro.duplicate()
	d["esito"] = m.S["esito"]
	d["diario"] = diario
	var ora := Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")
	var nome := "undaunted_%s_%s.json" % [sc_id, ora]
	if rete.web:
		rete.scarica(nome, JSON.stringify(d))
	else:
		_scrivi_file("user://" + nome, JSON.stringify(d))
	_avviso("Log della partita salvato: " + nome)
	sporco = true

func _apri_registro() -> void:
	registro = {"gioco": "undaunted", "formato": 1, "scenario": sc_id, "modo": modo, "livello": livello, "posti": posti.map(func(q): return q["tipo"]), "inizio": m.S.duplicate(true), "ordini": []}

func _p_fine() -> void:
	var e: Dictionary = m.S["esito"]
	var v: int = e["v"]
	var fa: String = m.sc["faz"][v]
	var n := UI.foglio(sopra, Rect2(W / 2 - 460, H / 2 - 340, 920, 680), "Missione conclusa", UI.FAZ[fa])
	UI.figura(n, Rect2(380, 66, 160, 160), "segnalini/ini_" + fa)
	UI.scritta(n, Rect2(30, 232, 860, 60), "Vince %s" % m.faz(v), 48, UI.FAZ[fa], UI.stencil, HORIZONTAL_ALIGNMENT_CENTER)
	UI.scritta(n, Rect2(40, 296, 840, 62), e["m"], 25, UI.c("inch"), UI.macchina, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, true)
	UI.scritta(n, Rect2(40, 364, 840, 34), "Round %d.  Perdite: %s %d, %s %d." % [m.S["round"], m.faz(0), e["perd"][0], m.faz(1), e["perd"][1]], 23, UI.c("tenue"), UI.forte, HORIZONTAL_ALIGNMENT_CENTER)
	UI.bottone(n, Rect2(40, 420, 410, 64), "Rivedi la battaglia", _avvia_replay, "forte", 26, not ospite)
	if m is MotoreStalingrad and not st_rapporto.is_empty() and st_rapporto.get("n", "") == m.sc.get("n", "-"):
		UI.bottone(n, Rect2(470, 420, 410, 64), "Fase di campagna", func():
			m = null
			pannello_ap = ""
			_vai("st_rapporto"), "rosso", 26)
	elif not campagna.is_empty() and not campagna["ris"].is_empty() and campagna["ris"][-1]["sc"] == sc_id and tut.is_empty() and modo == "ia":
		UI.bottone(n, Rect2(470, 420, 410, 64), "Vai alla campagna", func():
			m = null
			pannello_ap = ""
			_apri_campagna(), "rosso", 26)
	else:
		UI.bottone(n, Rect2(470, 420, 410, 64), "Rivincita", func():
			pannello_ap = ""
			tut = {}
			_nuova(), "rosso", 26, not ospite)
	UI.bottone(n, Rect2(40, 500, 410, 64), "Guarda il campo", func():
		pannello_ap = ""
		sporco = true, "", 26)
	UI.bottone(n, Rect2(470, 500, 410, 64), "Torna al menu", _esci, "", 26)
	UI.bottone(n, Rect2(40, 580, 410, 64), "Conto dei punti", func():
		pannello_ap = "punti"
		sporco = true, "", 26)
	UI.bottone(n, Rect2(470, 580, 410, 64), "Scarica il log della partita", _scarica_log, "", 26, not registro.is_empty())

# ============================================================================ replay continuo
func _avvia_replay() -> void:
	pannello_ap = ""
	replay = {"i": 0, "t": 0.6}
	mappa.veloce = 1.7 if mappa is Mappa3D else 0.8
	mappa.per = -1
	mappa.mostra(m, _stato_replay(0), true)
	sporco = true

func _stato_replay(i: int) -> Dictionary:
	return storia[i]["S"]

func _passo_replay(d: float) -> void:
	replay["t"] -= d
	if replay["t"] > 0.0:
		return
	replay["i"] += 1
	if replay["i"] >= storia.size():
		if replay["i"] > storia.size() + 1:
			replay = {}
			mappa.veloce = 1.0
			pannello_ap = "fine"
			_aggiorna_mappa()
			sporco = true
		else:
			replay["t"] = 1.2
		return
	var q: Dictionary = storia[replay["i"]]
	var pausa := 0.03
	# i colpi partono mentre le pedine si muovono: niente soste
	for e in q["ev"]:
		match e["e"]:
			"dadi":
				var da := mappa.punto_di(e["chi"]) if e["chi"] != "" else Vector2.INF
				var alt := {"b": e["b"], "d": 0.8, "chi": e["chi"], "az": e["az"]}
				if da != Vector2.INF:
					alt["da"] = da
				mappa.effetto("sparo", e["t"], alt)
				if e["ok"]:
					mappa.effetto("colpo", e["t"], {"b": e["b"], "d": 0.9})
				rete.suono("sparo")
				pausa = 0.2
			"eliminata", "distrutto", "demolita":
				mappa.effetto("boom", e["t"], {"d": 1.0})
				rete.suono("botto")
				pausa = 0.25
			"bomba":
				mappa.effetto("boom", e["t"], {"d": 0.9})
			"muovi", "controllo", "schiera":
				pausa = maxf(pausa, 0.22)
	mappa.mostra(m, q["S"])
	replay["t"] = pausa
	if replay["i"] % 6 == 0:
		_d_replay()

func _d_replay() -> void:
	_svuota(sopra)
	var n := UI.pannello(sopra, Rect2(W / 2 - 330, 86, 660, 60), Color(0.1, 0.09, 0.07, 0.9), UI.c("chiaro"), 2, 8)
	UI.scritta(n, Rect2(20, 0, 400, 60), "Replay, round %d" % storia[mini(replay["i"], storia.size() - 1)]["S"]["round"], 28, UI.c("chiaro"), UI.stencil)
	UI.bottone(n, Rect2(470, 7, 176, 46), "Salta", func():
		replay = {}
		mappa.veloce = 1.0
		pannello_ap = "fine"
		_aggiorna_mappa()
		sporco = true, "rosso", 22)

# ============================================================================ online e telefoni
func _pubblica(ev: Array) -> void:
	if ospite or m == null or not modo in ["tv", "online"] or rete.codice == "":
		return
	var d := {"fase": "gioco", "v": versione, "sc": sc_id, "gp": posti, "pub": m.vista(-1), "pt": [m.stato_obiettivo(0), m.stato_obiettivo(1)], "log": diario.slice(-6), "ev": ev.filter(func(e): return e["e"] in ["gioca", "iniziativa", "dadi", "muovi", "ferita", "eliminata", "distrutto", "demolita", "danno", "controllo", "soppressa", "riparo", "bomba", "fuga", "esplora", "schiera", "ripresa", "rotta", "missione"]), "priv": {}}
	for g in 2:
		var q: Dictionary = posti[g]
		if not q["tipo"] in ["telefono", "online"]:
			continue
		var pr := {"mano": m.S["p"][g]["mano"], "sc": m.S["scelta"][g]}
		if m is MotoreStalingrad and (m as MotoreStalingrad).puo_aggirare(g):
			pr["fianco"] = true
		if g == 0 and m.S["nasc"] != "":
			pr["nt"] = m.S["u"][m.S["nasc"]]["t"]
		if q["tipo"] == "telefono":
			pr["C"] = _carte_telefono(g)
			if m.S["fase"] == "posa" and m.S["turno"] == g:
				pr["posa"] = m.opzioni_posa()
		var uid: String = stanza_posti.get(q["slot"], {}).get("uid", "")
		d["priv"][str(q["slot"])] = vela(JSON.stringify(pr), uid + rete.codice)
	rete.stato(d)

## per il telefono: per ogni carta le azioni possibili già calcolate
func _carte_telefono(g: int) -> Array:
	var r: Array = []
	var l: Array = m.S["p"][g]["mano"].duplicate()
	var a: Dictionary = m.S["att"]
	if m.S["turno"] == g and not a.is_empty() and m.S["p"][g]["gioco"].has(a["c"]):
		l.push_front(a["c"])
	for c in l:
		var t := M.tipo_di(c)
		var o: Array = []
		var v: Array = []
		if m.S["fase"] == "turno" and m.S["turno"] == g:
			o = m.opzioni_carta(g, c).duplicate(true)
			for q in o:
				if q["m"] == "riserva" and m is MotoreStalingrad:
					# carte uguali raggruppate: il telefono prende via via le chiavi libere del gruppo
					var gr := _gruppi_st(q["l"])
					q["l"] = gr.keys().map(func(nm): return [gr[nm][0], M.D["tipi"][gr[nm][0]]["carte"][0], gr[nm].size(), gr[nm]])
				elif q["m"] == "riserva":
					q["l"] = q["l"].map(func(k): return [k, M.D["tipi"][k]["carte"][0], m.in_riserva(g, k)])
				elif q["m"] == "gioco":
					q["l"] = q["l"].map(func(k): return [k, M.immagine(k)])
			v = m.opzioni_veicolo(g, c)
		if not m.S["p"][g]["mano"].has(c) and o.is_empty() and v.is_empty():
			continue
		var e := {"c": c, "img": M.immagine(c), "k": M.chiave(c), "n": _nome_c(c), "ini": t["ini"], "ped": t["ped"], "naz": t["az"].size(), "cmd": t["cmd"], "o": o, "v": v}
		if t.has("des"):
			e["ce"] = M.D.get("st_celle", {}).get(t["des"][0], [])
		r.append(e)
	return r

## stessa funzione di web/js/rete.js: non è crittografia, serve solo a non lasciare le carte in chiaro nella stanza
static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := (chiave if chiave != "" else "x").to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 255)
	return Marshalls.raw_to_base64(b)
static func svela(velato: String, chiave: String) -> String:
	var b := Marshalls.base64_to_raw(velato)
	var k := (chiave if chiave != "" else "x").to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 255)
	return b.get_string_from_utf8()

func _evento_rete(e: Dictionary) -> void:
	match e.get("e", ""):
		"pronto":
			if salvato == "" and e.get("salvato", "") != "":
				salvato = e["salvato"]
				sporco = true
		"stanza":
			sporco = true
			if schermo == "tavolo":
				_pubblica([])
		"posto":
			var s := int(e["s"])
			stanza_posti[s] = {"uid": e["uid"], "nome": e["nome"]}
			rete.suono("turno")
			if schermo == "tavolo" and not ospite:
				for g in posti.size():
					# un telefono che entra o rientra a partita iniziata prende il suo posto
					if modo == "tv" and g == s:
						posti[g] = {"tipo": "telefono", "nome": e["nome"], "slot": s}
					elif modo == "online" and posti[g]["tipo"] != "umano":
						posti[g] = {"tipo": "online", "nome": e["nome"], "slot": s}
				pensa = false
				_pubblica([])
			sporco = true
		"via":
			stanza_posti.erase(int(e["s"]))
			sporco = true
		"atto":
			_atto_rete(e)
		"seduto":
			osp["slot"] = int(e["slot"])
			osp["stato"] = "Sei nella stanza: aspetta che la partita cominci."
			sporco = true
		"gioco":
			if ospite:
				_ricevi(e["d"])
		"errore_stanza", "errore":
			osp["stato"] = str(e.get("msg", "Errore di rete"))
			if schermo == "entra":
				ospite = false
			sporco = true

func _atto_rete(e: Dictionary) -> void:
	if m == null or ospite or schermo != "tavolo" and schermo != "regole":
		return
	var g := -1
	for q in 2:
		if posti[q]["slot"] == int(e["s"]) and posti[q]["tipo"] in ["telefono", "online"]:
			g = q
	var cmd = JSON.parse_string(e["v"])
	if g < 0 or not cmd is Dictionary or not _attori().has(g):
		return
	cmd = M.interi(cmd)
	if cmd.get("t") == "ini":
		cmd["g"] = g
	if not _esegui(cmd):
		_pubblica([])

## l'ospite online riceve lo stato dal tavolo dell'amico
func _ricevi(testo: String) -> void:
	var d = JSON.parse_string(testo)
	if not d is Dictionary or d.get("fase") != "gioco":
		return
	d = M.interi(d)
	var g := -1
	for q in 2:
		if d["gp"][q]["slot"] == osp["slot"] and d["gp"][q]["tipo"] in ["online", "telefono"]:
			g = q
	if g < 0 or not d["priv"].has(str(osp["slot"])):
		return
	var pr = M.interi(JSON.parse_string(svela(d["priv"][str(osp["slot"])], rete.uid + osp["codice"])))
	if not pr is Dictionary:
		return
	var nuova: bool = m == null or schermo != "tavolo" or m.S["sc"] != d["sc"] or d["v"] < osp["v"]
	if m == null or (m is MotoreStalingrad) != str(d["sc"]).begins_with("S"):
		m = Motore.crea(str(d["sc"]))
	m.S = d["pub"]
	if d["pub"].has("sc_st"):
		MotoreStalingrad.registra(d["pub"]["sc_st"])
	m.S["p"][g]["mano"] = pr["mano"]
	m.S["scelta"][g] = pr["sc"]
	if pr.has("nt"):
		m.S["u"][m.S["nasc"]]["t"] = pr["nt"]
	m.carica_scenario(d["sc"])
	sc_id = d["sc"]
	osp["g"] = g
	osp["v"] = d["v"]
	posti = d["gp"].duplicate(true)
	posti[g]["nome"] = "Tu"
	if posti[1 - g]["nome"] == "Tu":
		posti[1 - g]["nome"] = "Avversario"
	diario = d["log"]
	inviato = false
	modo = "online"
	if nuova:
		storia = []
		_avvia_tavolo()
	else:
		_pulisci_scelta()
		coda.append_array(d["ev"])
	if m.S["fase"] == "fine":
		pannello_ap = "fine"
	sporco = true

# ============================================================================ prove e fotografie
func _prova(s: String) -> void:
	var a := s.split(":")
	match a[0]:
		"scenari":
			_apri_scenari(a[1])
		"dettaglio":
			sc_id = a[1]
			livello = int(par.get("livello", str(livello)))
			gruppo = "normandia" if sc_id[0] == "N" else ("callisto" if sc_id[0] == "C" else "africa")
			_vai("dettaglio")
		"regole":
			_apri_regole("menu")
			pagina = int(a[1])
		"campagna", "tutorial", "entra":
			_vai(a[0])
		"stalingrado", "st_rapporto":
			camp_st = CampagnaST.nuova()
			CampagnaST.applica_briefing(camp_st)
			if a.size() > 1:
				camp_st["gioca"] = a[1]
			gruppo = "stalingrado"
			_prepara_st()
			if a[0] == "st_rapporto":
				var mm := Motore.crea(camp_st["id"])
				mm.nuova(camp_st["id"], 3)
				for g in 2:
					for k in 6:
						if not mm.S["p"][g]["mazzo"].is_empty():
							mm.S["p"][g]["elim"].append(mm.S["p"][g]["mazzo"].pop_back())
				var rng := RandomNumberGenerator.new()
				st_rapporto = CampagnaST.fine_scenario(camp_st, mm.S, "su", rng)
			_vai(a[0])
		"stanza":
			if a.size() > 1:
				sc_id = a[1]
			modo = a[2] if a.size() > 2 else "tv"
			_comincia()
		"tut":
			_avvia_tutorial(int(a[1]))
			await _tut_automatico(int(a[2]))
		"tavolo", "tv", "fine":
			sc_id = a[1]
			if sc_id.begins_with("S"):
				camp_st = CampagnaST.nuova()
				CampagnaST.applica_briefing(camp_st)
				camp_st["gioca"] = sc_id.substr(1)
				if par.has("citta"):
					# prove: tutta la città nello stesso stato (B colpita, C distrutta) dove la tessera esiste
					for k in Motore.D["tessere"]:
						if (k as String).begins_with("st") and (k as String).ends_with("-" + str(par["citta"])):
							camp_st["citta"][(k as String).substr(2).get_slice("-", 0)] = str(par["citta"])
				_prepara_st()
			modo = "ia" if a[0] != "tv" else "assisti"
			lato = int(a[3]) if a.size() > 3 else 0
			livello = int(par.get("livello", str(livello)))
			_nuova()
			var giri := int(a[2]) if a.size() > 2 else 0
			var cons := IA.per(m, 1, 3)
			while giri > 0 and m.S["fase"] != "fine":
				var ev := m.esegui(cons.decidi(m, _attori()[0]))
				storia.append({"S": _foto(), "ev": ev.filter(func(e): return e["e"] != "testo")})
				for e in ev:
					if e["e"] == "testo":
						diario.append({"g": e["g"], "s": e["s"]})
					elif e["e"] == "gioca":
						vetrina = {"g": e["g"], "c": e["c"], "a": e["a"]}
				giri -= 1
			while modo == "ia" and m.S["fase"] != "fine" and (not _attori().has(lato) or (a.has("turno") and m.S["fase"] != "turno")):
				m.esegui(cons.decidi(m, _attori()[0]))
			mappa.m = null
			_aggiorna_mappa()
			if m.S["fase"] == "fine":
				pannello_ap = "fine"
			sporco = true
			await get_tree().process_frame
			if par.has("carta"):
				var l: Array = m.S["p"][lato]["mano"].filter(func(c): return M.chiave(c).substr(3).begins_with(par["carta"]))
				if not l.is_empty():
					_scegli_carta(l[0])
					if par.has("az"):
						for o in _opzioni():
							if o["a"] == par["az"]:
								_scegli_azione(o)
			if par.has("pannello"):
				pannello_ap = par["pannello"]
				bot_scelta = par.get("scheda", bot_scelta)
	sporco = true
	if par.has("cam") and mappa is Mappa3D:
		# prove: distanza, inclinazione, rotazione, tessera al centro
		await get_tree().process_frame
		await get_tree().process_frame
		var q := str(par["cam"]).split(",")
		mappa.distanza = float(q[0])
		mappa.beccheggio = float(q[1])
		mappa.imbardata = deg_to_rad(float(q[2]))
		mappa.bersaglio = Mappa3D.m3(mappa.mezzo(int(q[3])))
	if par.has("fx"):
		var q := str(par["fx"]).split(",")
		await get_tree().create_timer(1.5).timeout
		var l: Array = m.S["u"].keys().filter(func(b): return m.S["u"][b]["st"] == 1)
		var a0: String = l.filter(func(b): return m.S["u"][b]["g"] == 0)[0]
		var b0: String = l.filter(func(b): return m.S["u"][b]["g"] == 1)[-1]
		if par.has("cam") and mappa is Mappa3D:
			mappa.bersaglio = Mappa3D.m3(mappa.mezzo(m.S["u"][b0]["t"]))
		mappa.effetto(q[0], m.S["u"][b0]["t"], {"b": b0, "chi": a0, "az": q[1], "da": mappa.punto_di(a0), "s": "Prova"})
	if par.has("foto"):
		await get_tree().create_timer(float(par.get("dopo", "1.2"))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(par["foto"])
		get_tree().quit()

## percorre il tutorial da solo fino a un certo passo (prove automatiche)
func _tut_automatico(fino: int) -> void:
	while tut["i"] < fino and not tut.get("libero", false):
		var p := _tut_passo()
		if not p.has("fai"):
			_tut_avanti()
		else:
			coda = []
			t_ev = 0.0
			if p.has("sol"):
				var cmd: Dictionary = p["sol"].call(m)
				if not _esegui(cmd):
					print("TUTORIAL BLOCCATO al passo ", tut["i"], " ", p["t"], " ", cmd)
					break
		await get_tree().process_frame
	coda = []
	t_ev = 0.0
	esito_dadi = {}
	rivela = {}
	_aggiorna_mappa()
	print("tutorial passo ", tut["i"], " di ", tut["passi"].size())
