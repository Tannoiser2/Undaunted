class_name Guida
extends RefCounted
## Tutorial passo passo, regolamento completo ed esiti della campagna.

const M := preload("res://scripts/motore.gd")

# ============================================================================ aiuti per le lezioni
## mette in cima le carte volute: le prime quattro in mano, le altre in ordine di pesca
static func _ordina(m: Motore, g: int, l: Array) -> void:
	var p: Dictionary = m.S["p"][g]
	var tutte: Array = p["mano"] + p["mazzo"]
	var scelte: Array = []
	for k in l:
		var i: int = M.TI[k]
		for z in [tutte, p["scarti"]]:
			var preso := false
			for c in z:
				if c >> 4 == i:
					z.erase(c)
					scelte.append(c)
					preso = true
					break
			if preso:
				break
	p["mano"] = scelte.slice(0, 4)
	var resto: Array = scelte.slice(4)
	resto.reverse()
	p["mazzo"] = tutte + resto

static func _in_mano(m: Motore, g: int, k: String) -> int:
	for z in ["mano", "gioco"]:
		for c in m.S["p"][g][z]:
			if c >> 4 == M.TI[k]:
				return c
	return -1

static func _az(m: Motore, g: int, k: String, a: String, x = null) -> Dictionary:
	var c := _in_mano(m, g, k)
	for o in m.opzioni_carta(g, c):
		if o["a"] == a:
			var cmd := {"t": "az", "c": c, "i": o["i"]}
			if x != null:
				cmd["x"] = x
			return cmd
	push_warning("lezione: %s non può %s" % [k, a])
	return {}

static func _ini(m: Motore, g: int, k: String) -> Dictionary:
	return {"t": "ini", "g": g, "c": _in_mano(m, g, k)}

## l'ordine dato è quello richiesto?
static func _e(m: Motore, cmd: Dictionary, k: String, a: String, prova := Callable()) -> bool:
	if cmd["t"] != "az" or M.chiave(cmd["c"]) != k:
		return false
	var n: String = m.azione(cmd["c"], cmd["i"]).get("a", {M.RIPARO: "riparo", M.RIPRENDI: "riprendi", M.SCAMBIA: "scambia"}.get(cmd["i"], ""))
	return n == a and (not prova.is_valid() or prova.call(cmd.get("x")))

static var FINE := func(_m, c): return c["t"] == "fine"
static var FINE_S := func(_m): return {"t": "fine"}

static func lezioni() -> Array:
	return [
		{"t": "Primi ordini", "sc": "N01", "f": ["us_ps", "us_20", "us_15"].map(func(k): return "us_00" if k == "us_ps" else k),
			"d": "Normandia, missione 1. Tre round guidati: iniziativa, esplorare, muovere, prendere obiettivi, attaccare, rinforzare il mazzo e liberarsi della Nebbia di Guerra. Poi continui da solo, con i consigli.", "passi": _primi_ordini()},
		{"t": "Veicoli ed esplosivi", "sc": "A010", "f": ["lr_05", "lr_04", "it_09"],
			"d": "Nord Africa, missione 10. Due round guidati: guidare e navigare, scendere dai veicoli, fermare un carro armato, riparare, demolire. Poi continui da solo, con i consigli.", "passi": _veicoli()}]

static func _primi_ordini() -> Array:
	return [
		{"t": "La missione", "s": "Comandi un plotone americano (verde). In alto a sinistra c'è il tuo obiettivo: 5 punti obiettivo prima dei tedeschi, che ne controllano già 3. Le bandierine marroni sulle tessere dicono quanto vale ognuna.",
			"pre": func(m):
				_ordina(m, 0, ["us_esb", "us_fub", "us_ne", "us_csb", "us_esa", "us_fua"])
				_ordina(m, 1, ["ge_esa", "ge_fub", "ge_ne", "ge_csa", "ge_fua"])},
		{"t": "La mappa", "s": "Ogni tessera ha uno scudo: è la copertura, cioè quanto protegge chi ci sta sopra. Il binocolo indica una tessera esplorata dalla tua parte, la stella una tessera che controlli. I tuoi reparti normali si muovono solo dove hai già un segnalino. Trascina per spostare la mappa, pizzica o usa la rotella per ingrandire."},
		{"t": "Le carte", "s": "Ogni round peschi 4 carte. Ogni carta è un soldato e ordina qualcosa alla pedina con lo stesso nome. Il numero in alto è il valore di iniziativa; i riquadri in basso sono le azioni, e giocando la carta ne usi una sola."},
		{"t": "L'iniziativa", "s": "Ognuno sacrifica in segreto una carta: il valore più alto comincia il round, a pari merito resta avanti chi lo era già. La Nebbia di Guerra vale 1 e non serve ad altro: è la carta ideale da buttare quando non hai fretta. Tocca la Nebbia di Guerra e poi il pulsante rosso.",
			"pre": func(m): m.S["scelta"][1] = _in_mano(m, 1, "ge_fub"),
			"fai": func(_m, c): return c["t"] == "ini" and M.chiave(c["c"]) == "us_ne", "sol": func(m): return _ini(m, 0, "us_ne")},
		{"t": "Turno tedesco", "s": "I tedeschi hanno offerto un 5 e cominciano. I loro Esploratori A avanzano nella tessera 12B e vi posano il binocolo. Quando un giocatore chiude il turno, le carte giocate e quelle rimaste in mano finiscono negli scarti.",
			"nemico": [func(m): return _az(m, 1, "ge_esa", "esplora", [8]), FINE_S]},
		{"t": "Esplora", "s": "Ora tocca a te. L'obiettivo da 2 punti è sulla tessera 13B, sotto i tuoi uomini, ma non è ancora esplorata. Tocca la carta Esploratore B, poi il riquadro «Esplora 2» sulla carta grande a destra, poi la tessera 13B. Potresti fare un altro passo: per ora premi «Fermati qui».",
			"fai": func(m, c): return _e(m, c, "us_esb", "esplora", func(x): return x == [9]), "sol": func(m): return _az(m, 0, "us_esb", "esplora", [9])},
		{"t": "Nebbia di Guerra", "s": "Per ogni tessera nuova che esplori prendi una Nebbia di Guerra dalla riserva: va negli scarti e prima o poi la pescherai al posto di un soldato. Allungare il fronte ha un prezzo."},
		{"t": "Muovi", "s": "Solo i Fucilieri possono prendere gli obiettivi. Tocca Fuciliere B, poi «Muovi 1», poi la tessera 13B: adesso è esplorata e ci possono entrare.",
			"fai": func(m, c): return _e(m, c, "us_fub", "muovi", func(x): return x == [9]), "sol": func(m): return _az(m, 0, "us_fub", "muovi", [9])},
		{"t": "Ispira", "s": "Ti serve ancora il Fuciliere B, ma l'hai già giocato. Il Caposquadra B può ispirarlo: riprendi in mano una carta della squadra B giocata in questo turno. Tocca Caposquadra B, «Ispira 1», e scegli il Fuciliere B.",
			"fai": func(m, c): return _e(m, c, "us_csb", "ispira", func(x): return M.chiave(x[0]) == "us_fub"), "sol": func(m): return _az(m, 0, "us_csb", "ispira", [_in_mano(m, 0, "us_fub")])},
		{"t": "Controlla", "s": "Gioca di nuovo il Fuciliere B e tocca «Controlla»: il binocolo diventa una stella e i 2 punti sono tuoi. Non si può fare se nella tessera c'è una pedina nemica.",
			"fai": func(m, c): return _e(m, c, "us_fub", "controlla"), "sol": func(m): return _az(m, 0, "us_fub", "controlla")},
		{"t": "Fine del turno", "s": "Hai finito le carte. Premi «Fine turno»: le carte giocate vanno negli scarti e comincia un nuovo round.", "fai": FINE, "sol": FINE_S},
		{"t": "Secondo round", "s": "Nuova mano. Stavolta conviene muovere per primo: offri il Fuciliere A, che vale 5.",
			"pre": func(m):
				_ordina(m, 0, ["us_ps", "us_esa", "us_ne", "us_fua", "us_csa"])
				_ordina(m, 1, ["ge_ne", "ge_fub", "ge_csb", "ge_esb"])
				m.S["scelta"][1] = _in_mano(m, 1, "ge_ne"),
			"fai": func(_m, c): return c["t"] == "ini" and M.chiave(c["c"]) == "us_fua", "sol": func(m): return _ini(m, 0, "us_fua")},
		{"t": "Rinforza", "s": "Il Sergente di Plotone è la carta più potente. «Rinforza 3» prende fino a 3 carte dalla riserva e le mette negli scarti: più copie di un'unità vuol dire pescarla più spesso e farla resistere di più. Scegli 3 carte: due Fucilieri B sono un'ottima idea, perché tengono l'obiettivo.",
			"fai": func(m, c): return _e(m, c, "us_ps", "rinforza", func(x): return x.size() == 3), "sol": func(m): return _az(m, 0, "us_ps", "rinforza", ["us_fub", "us_fub", "us_esb"])},
		{"t": "Ricognizione", "s": "Hai una Nebbia di Guerra in mano. Gioca l'Esploratore A e tocca «Ricognizione»: la Nebbia esce per sempre dal gioco e peschi subito un'altra carta.",
			"fai": func(m, c): return _e(m, c, "us_esa", "ricognizione"), "sol": func(m): return _az(m, 0, "us_esa", "ricognizione")},
		{"t": "Ancora Ispira", "s": "Hai pescato il Caposquadra A. Usa «Ispira 1» per riprendere l'Esploratore A.",
			"fai": func(m, c): return _e(m, c, "us_csa", "ispira"), "sol": func(m): return _az(m, 0, "us_csa", "ispira", [_in_mano(m, 0, "us_esa")])},
		{"t": "Nascondi", "s": "Con l'Esploratore A tocca «Nascondi»: mandi una Nebbia di Guerra negli scarti del nemico e rallenti il suo mazzo. È la scelta giusta quando non c'è di meglio.",
			"fai": func(m, c): return _e(m, c, "us_esa", "nascondi"), "sol": func(m): return _az(m, 0, "us_esa", "nascondi")},
		{"t": "Chiudi il turno", "s": "Premi «Fine turno» e guarda la risposta tedesca.", "fai": FINE, "sol": FINE_S},
		{"t": "Sotto il fuoco", "s": "I Fucilieri B tedeschi sono avanzati in 8A e ti hanno colpito. Per colpire, un dado da 10 deve raggiungere difesa della pedina (4) + copertura della tessera (1) + distanza (1) = 6. Lo 0 riesce sempre. Chi è colpito elimina una carta di quell'unità: prima dalla mano, poi dagli scarti, poi dal mazzo. Se non ne ha più, la pedina lascia il campo.",
			"nemico": [func(m): return _az(m, 1, "ge_fub", "muovi", [6]), func(m): return _az(m, 1, "ge_csb", "ispira", [_in_mano(m, 1, "ge_fub")]),
				func(m):
					m.fissi = [8]
					return _az(m, 1, "ge_fub", "attacca", {"b": "us_fub", "o": ""}), FINE_S]},
		{"t": "Terzo round", "s": "È il momento di rispondere. Offri il Fuciliere A per l'iniziativa.",
			"pre": func(m):
				_ordina(m, 0, ["us_fub", "us_csb", "us_fua", "us_esb"])
				_ordina(m, 1, ["ge_ne", "ge_fua", "ge_ps", "ge_esa"])
				m.S["scelta"][1] = _in_mano(m, 1, "ge_ne"),
			"fai": func(_m, c): return c["t"] == "ini" and M.chiave(c["c"]) == "us_fua", "sol": func(m): return _ini(m, 0, "us_fua")},
		{"t": "Attacca", "s": "Tocca Fuciliere B, poi «Attacca 1». Sopra ogni bersaglio compare la probabilità di riuscita: tocca i Fucilieri B tedeschi in 8A. Servono 4 + 2 + 1 = 7.",
			"pre": func(m): m.fissi = [9],
			"fai": func(m, c): return _e(m, c, "us_fub", "attacca", func(x): return x["b"] == "ge_fub"), "sol": func(m): return _az(m, 0, "us_fub", "attacca", {"b": "ge_fub", "o": ""})},
		{"t": "Ispira e insisti", "s": "Colpito! Usa il Caposquadra B per riprendere il Fuciliere B.",
			"fai": func(m, c): return _e(m, c, "us_csb", "ispira"), "sol": func(m): return _az(m, 0, "us_csb", "ispira", [_in_mano(m, 0, "us_fub")])},
		{"t": "Secondo attacco", "s": "Attacca ancora i Fucilieri B tedeschi. I dadi non sono sempre amici.",
			"pre": func(m): m.fissi = [3],
			"fai": func(m, c): return _e(m, c, "us_fub", "attacca", func(x): return x["b"] == "ge_fub"), "sol": func(m): return _az(m, 0, "us_fub", "attacca", {"b": "ge_fub", "o": ""})},
		{"t": "Al riparo", "s": "Una carta che non ti serve si può mettere al riparo: torna in riserva e il mazzo diventa più snello. Un mazzo piccolo ripesca prima i soldati importanti. Provalo con l'Esploratore B: toccalo e premi «Al riparo» sotto la carta.",
			"fai": func(m, c): return _e(m, c, "us_esb", "riparo"), "sol": func(m): return {"t": "az", "c": _in_mano(m, 0, "us_esb"), "i": M.RIPARO}},
		{"t": "Soppressione", "s": "Nelle prossime missioni troverai i Mitraglieri. «Sopprimi 4» tira quattro dadi ma non elimina carte: gira la pedina sul lato a strisce. La prossima carta di quell'unità serve soltanto a rimetterla in piedi, senza fare l'azione."},
		{"t": "Altri reparti", "s": "Il Cecchino tira 3 dadi e si infiltra dove nessuno ha esplorato. Il Mortaio punta una tessera ad almeno 3 di distanza e poi colpisce tutte le pedine che ci sono, amiche comprese. Le colline (3/1) danno copertura 3, ma solo 1 contro chi spara da un'altra collina."},
		{"t": "Ora tocca a te", "s": "Premi «Avanti» e porta a termine la missione contro il computer. In basso vedrai un consiglio a ogni decisione: puoi seguirlo o fare di testa tua. Dal pulsante Menu puoi spegnere i consigli."}]

static func _veicoli() -> Array:
	return [
		{"t": "La missione", "s": "Comandi una pattuglia LRDG (ocra) che attacca Barce. Per vincere devi distruggere strutture per 2 punti: barili, hangar e aereo. Gli italiani vincono se neutralizzano Sergente, Sabotatore e Geniere. Qui ogni pedina è un solo uomo: se cade, non torna più.",
			"pre": func(m):
				_ordina(m, 0, ["lr_ge", "lr_se", "lr_at", "lr_ne", "lr_sa"])
				_ordina(m, 1, ["it_ne", "it_es", "it_pi", "it_ca"])},
		{"t": "I veicoli", "s": "A sinistra vedi le schede dei veicoli: i tuoi in basso, quelli nemici in alto. Ogni veicolo ha tre posti e ogni posto dà un'azione in più a chi lo occupa: davanti si guida, al centro si naviga, dietro di solito si spara. Tocca una scheda per ingrandirla."},
		{"t": "Iniziativa", "s": "Offri la Nebbia di Guerra.",
			"pre": func(m): m.S["scelta"][1] = _in_mano(m, 1, "it_ca"),
			"fai": func(_m, c): return c["t"] == "ini" and M.chiave(c["c"]) == "lr_ne", "sol": func(m): return _ini(m, 0, "lr_ne")},
		{"t": "Arriva un carro", "s": "L'Italia ha offerto un Caposquadra (7) e comincia. Un esploratore apre la strada nella tessera 19A e il Carro Medio avanza. Non ha difesa normale: fucili e mitragliatrici non gli fanno nulla, servono Anticarro o Demolisci.",
			"nemico": [func(m): return _az(m, 1, "it_es", "esplora", [17]), func(m): return _az(m, 1, "it_pi", "guida", [17]), FINE_S]},
		{"t": "Naviga", "s": "Il Geniere siede al centro dell'Autocarro Pilota. Tocca la sua carta: sotto trovi il pulsante «Naviga 3 (veicolo)». Tocca poi 17A, 19A e 4A, una collegata all'altra: esplori senza muoverti. Le tessere già esplorate non costano Nebbia.",
			"fai": func(m, c): return _e(m, c, "lr_ge", "naviga", func(x): return x.has(17)), "sol": func(m): return _az(m, 0, "lr_ge", "naviga", [15, 17, 3])},
		{"t": "Guida", "s": "Il Sergente è al volante. Tocca la sua carta e «Guida 3 (veicolo)», poi la tessera 17A, accanto al carro. I veicoli non entrano nelle tessere con il divieto rosso.",
			"fai": func(m, c): return _e(m, c, "lr_se", "guida", func(x): return x[-1] == 15), "sol": func(m): return _az(m, 0, "lr_se", "guida", [15])},
		{"t": "Anticarro", "s": "Il Fuciliere Anticarro spara dal cassone. Tocca la sua carta, «Anticarro 2», poi il carro. Contro i veicoli si usa la corazza (5) più copertura e distanza. Se colpisci, il veicolo prende un danno e tu scegli chi viene ferito a bordo: scegli il Pilota.",
			"pre": func(m): m.fissi = [9, 2],
			"fai": func(m, c): return _e(m, c, "lr_at", "anticarro", func(x): return x["b"] == "v_carro" and x["o"] == "it_pi"), "sol": func(m): return _az(m, 0, "lr_at", "anticarro", {"b": "v_carro", "o": "it_pi"})},
		{"t": "Danni", "s": "Con 3 danni un veicolo è fuori uso: chi è a bordo non può usare le azioni dei posti finché non lo si ripara. Con 5 danni è distrutto e l'equipaggio resta a piedi. Chiudi il turno.", "fai": FINE, "sol": FINE_S},
		{"t": "Secondo round", "s": "Vuoi colpire prima che il carro risponda: offri il Sergente Maggiore, che vale 8.",
			"pre": func(m):
				_ordina(m, 0, ["lr_ge", "lr_ma", "lr_sm", "lr_mg"])
				_ordina(m, 1, ["it_ne", "it_cr", "it_cn", "it_fu"])
				m.S["scelta"][1] = _in_mano(m, 1, "it_ne"),
			"fai": func(_m, c): return c["t"] == "ini" and M.chiave(c["c"]) == "lr_sm", "sol": func(m): return _ini(m, 0, "lr_sm")},
		{"t": "Scendi", "s": "Quando giochi la carta di un soldato puoi anche salire, scendere o cambiare posto, gratis, prima o dopo l'azione. Tocca il Geniere e premi «Scendi dal veicolo».",
			"fai": func(_m, c): return c["t"] == "vei" and c["m"] == "scendi" and M.chiave(c["c"]) == "lr_ge", "sol": func(m): return {"t": "vei", "c": _in_mano(m, 0, "lr_ge"), "m": "scendi", "v": "", "p": 0}},
		{"t": "Sotto al carro", "s": "La carta è ancora attiva (bordo azzurro). Tocca di nuovo il Geniere, «Muovi 1», e raggiungi il carro in 19A.",
			"fai": func(m, c): return _e(m, c, "lr_ge", "muovi", func(x): return x == [17]), "sol": func(m): return _az(m, 0, "lr_ge", "muovi", [17])},
		{"t": "Ispira", "s": "Il Maresciallo ispira qualunque soldato, senza vincolo di squadra. Riprendi il Geniere.",
			"fai": func(m, c): return _e(m, c, "lr_ma", "ispira"), "sol": func(m): return _az(m, 0, "lr_ma", "ispira", [_in_mano(m, 0, "lr_ge")])},
		{"t": "Demolisci", "s": "Demolisci colpisce un veicolo o una struttura nella stessa tessera, ignora la copertura e qui tira 3 dadi. Tocca il Geniere, «Demolisci 3», poi il carro, e ferisci di nuovo il Pilota: chi non ha più carte è fuori combattimento. Allo stesso modo si fanno saltare barili, hangar e aerei.",
			"pre": func(m): m.fissi = [6, 1, 2],
			"fai": func(m, c): return _e(m, c, "lr_ge", "demolisci", func(x): return x["b"] == "v_carro" and x["o"] == "it_pi"), "sol": func(m): return _az(m, 0, "lr_ge", "demolisci", {"b": "v_carro", "o": "it_pi"})},
		{"t": "Fine turno", "s": "Chiudi il turno e guarda la risposta.", "fai": FINE, "sol": FINE_S},
		{"t": "La risposta", "s": "Il Carrista ripara un danno e il Cannoniere spara al tuo camion. Ripara funziona su un veicolo nella stessa tessera; chi è a bordo può riparare solo il proprio.",
			"nemico": [func(m): return _az(m, 1, "it_cr", "ripara", "v_carro"),
				func(m):
					m.fissi = [7, 2, 1]
					return _az(m, 1, "it_cn", "anticarro", {"b": "v_pilota", "o": "lr_se"}), FINE_S]},
		{"t": "Fuga e mine", "s": "In altre missioni si vince fuggendo: serve un movimento che esca da una tessera col segnalino delle ruote. Nell'espansione ci sono le mine, posate fra due tessere: le impronte scattano per i soldati a piedi, i cingoli per i veicoli."},
		{"t": "Ora tocca a te", "s": "Premi «Avanti» e porta a termine il raid. I consigli in basso ti accompagnano a ogni decisione."}]

# ============================================================================ regolamento
static func regole() -> Array:
	return [
		{"t": "In breve", "b": [
			{"h1": "Di cosa si tratta"},
			{"p": "Undaunted è un duello fra due comandanti. Ognuno ha un mazzo di carte che sono i suoi soldati: giocando una carta dai un ordine alla pedina corrispondente sul campo. Strada facendo aggiungi soldati al mazzo, perdi quelli colpiti e ti ingombri di Nebbia di Guerra.", "f": ["carte/us_00", "carte/us_15"], "fh": 6.5},
			{"h1": "Come si vince"},
			{"p": "Ogni missione dà a ciascuna parte un obiettivo: conquistare punti, bloccare il nemico, neutralizzare certe pedine oppure fuggire. Appena un obiettivo è raggiunto la partita finisce, anche a metà turno."},
			{"h1": "Il round in tre fasi"},
			{"p": "1. Pesca: entrambi pescano 4 carte."},
			{"p": "2. Iniziativa: ognuno offre in segreto una carta; il valore più alto comincia."},
			{"p": "3. Turni: prima chi ha l'iniziativa, poi l'altro. Nel tuo turno giochi quante carte vuoi, una alla volta."},
			{"h1": "I giochi compresi"},
			{"p": "Normandia (12 missioni), Nord Africa (12), Rinforzi (missioni 201-204, con mine e nuove unità) e 11 varianti «+» delle missioni africane, tutte con le preparazioni del materiale originale."}]},
		{"t": "Il campo", "b": [
			{"h1": "Tessere"},
			{"p": "Il campo è fatto di tessere quadrate, spesso sfalsate. Due tessere sono vicine se hanno in comune un pezzo di lato: toccarsi solo per lo spigolo non basta. Le distanze si contano passando da una tessera vicina all'altra."},
			{"p": "Il numero nello scudo è la copertura, che si somma alla difesa di chi è attaccato lì."},
			{"p": "Collina (scudo 3/1): copertura 3; scende a 1 se anche chi attacca è in collina (la stessa o un'altra) oppure se l'attacco è un Bombarda o un Mitraglia."},
			{"p": "Terreno accidentato (divieto rosso): i veicoli non possono entrarci."},
			{"h1": "Segnalini di controllo"},
			{"p": "Binocolo: tessera esplorata, i tuoi possono entrarci. Simbolo della tua parte: tessera controllata, ne prendi i punti. Una tessera può essere esplorata da entrambi, ma controllata da uno solo.", "f": ["segnalini/us_1", "segnalini/us_2", "segnalini/it_1", "segnalini/it_2"], "fh": 3.2},
			{"h1": "Obiettivi, ingressi, fuga"},
			{"p": "Le bandierine danno i punti della tessera. I quadrati con le lettere (Normandia) dicono quali unità entrano in campo da lì. Le tracce di ruote segnano le tessere da cui si può fuggire.", "f": ["segnalini/ob1", "segnalini/ob2", "segnalini/ing_us_A", "segnalini/fuga"], "fh": 3.2}]},
		{"t": "Le carte", "b": [
			{"h1": "Carte combattimento"},
			{"p": "Portano il nome di un reparto e muovono la pedina con lo stesso nome (e la stessa squadra). In alto c'è il valore di iniziativa, in basso le azioni.", "f": ["carte/us_08", "carte/ge_11", "carte/lr_07"], "fh": 6.5},
			{"h1": "Carte comando"},
			{"p": "Hanno le stelle ai lati. Non hanno una pedina: servono a pescare, rinforzare e ispirare. Se riportano una squadra, agiscono solo su carte di quella squadra.", "f": ["carte/us_00", "carte/lr_01", "carte/it_02"], "fh": 6.5},
			{"h1": "Nebbia di Guerra"},
			{"p": "Rappresenta confusione e ordini persi. Si può solo offrire per l'iniziativa. Non si gioca e non si mette al riparo: esce dal mazzo soltanto con Ricognizione.", "f": ["carte/us_44"], "fh": 6.5}]},
		{"t": "Il round", "b": [
			{"h1": "1. Pesca"},
			{"p": "Peschi 4 carte. Se il mazzo finisce, mescoli gli scarti e ne fai un mazzo nuovo. Le carte già giocate nel turno in corso non si rimescolano mai."},
			{"h1": "2. Iniziativa"},
			{"p": "Entrambi scelgono una carta e la rivelano insieme. Chi ha il valore più alto prende l'iniziativa; in parità resta a chi l'aveva. Le due carte vanno negli scarti."},
			{"h1": "3. Turni"},
			{"p": "Giochi le carte una alla volta. Ogni carta serve a una sola cosa: un'azione scritta sulla carta, un'azione del posto occupato in un veicolo, uno scambio di posto, oppure mettersi al riparo."},
			{"p": "Quando non vuoi o non puoi più giocare, chiudi il turno: carte giocate e carte rimaste in mano vanno negli scarti. Non si conservano carte per il round dopo."},
			{"h1": "Al riparo"},
			{"p": "La carta torna in riserva invece di essere giocata. La riprenderai solo con Rinforza. Serve a tenere piccolo il mazzo: attento però a non mandare via l'unica carta che sa rinforzare."},
			{"h1": "Unità soppressa"},
			{"p": "Se la pedina è sul lato a strisce, la sua prossima carta la rimette soltanto in piedi: l'azione non si fa. Può comunque mettersi al riparo, e questo non la fa riprendere."}]},
		{"t": "Movimento", "b": [
			{"h1": "Muovi X"},
			{"p": "Sposta la pedina fino a X tessere. Ogni tessera attraversata deve avere un tuo segnalino (esplorata o controllata). Le pedine nemiche non ostacolano il passaggio."},
			{"h1": "Esplora X"},
			{"p": "Sposta la pedina fino a X tessere, anche mai viste. In ogni tessera senza un tuo segnalino ne posi uno sul lato esplorato e prendi una Nebbia di Guerra dalla riserva, che va negli scarti. Se in riserva non ce ne sono più, esplori gratis."},
			{"h1": "Infiltra X"},
			{"p": "Sposta la pedina fino a X tessere, esplorate o no, senza posare segnalini."},
			{"h1": "Dirigi X"},
			{"p": "Muove una qualsiasi tua pedina, purché non soppressa, fino a X tessere esplorate."},
			{"h1": "Guida X (veicoli)"},
			{"p": "Sposta il veicolo con tutto l'equipaggio fino a X tessere esplorate e non accidentate."},
			{"h1": "Entrare in campo (Normandia)"},
			{"p": "Se giochi una carta di un'unità che non è sul campo, la sua pedina entra nella tessera d'ingresso che la riguarda e poi fa l'azione. Mettendo la carta al riparo la pedina non entra."},
			{"h1": "Il Mortaio che si sposta"},
			{"p": "Se la pedina del Mortaio si muove, il suo mirino viene tolto dal campo."}]},
		{"t": "Azioni di supporto", "b": [
			{"p": "Rinforza X: prendi fino a X carte dalla riserva e mettile negli scarti. Con una lettera, solo carte di quella squadra."},
			{"p": "Comanda X: peschi X carte, giocabili subito."},
			{"p": "Ispira X: riprendi in mano fino a X carte giocate in questo turno (della squadra indicata, se c'è). Puoi rigiocarle."},
			{"p": "Controlla: gira il tuo segnalino sul lato controllato; se la tessera era del nemico, il suo torna esplorato. In Normandia è vietato se nella tessera c'è una pedina nemica. In Africa è vietato solo se il nemico controlla già la tessera e ha lì un soldato."},
			{"p": "Ricognizione: elimini dal gioco una Nebbia di Guerra che hai in mano e peschi una carta."},
			{"p": "Nascondi: una Nebbia di Guerra passa dalla riserva del nemico ai suoi scarti."},
			{"p": "Punta: metti il mirino del Mortaio su una tessera distante almeno 3."},
			{"p": "Naviga X: esplori fino a X tessere collegate fra loro, la prima vicina al veicolo. Per ogni segnalino nuovo prendi una Nebbia."},
			{"p": "Sorveglia X: come Naviga, ma su X tessere qualsiasi del campo."},
			{"p": "Ripara: togli un danno a un veicolo nella tua tessera; a bordo puoi riparare solo il tuo. Sotto i 3 danni il veicolo torna in servizio."},
			{"p": "Supporto Aereo X: prendi X aerei dalla riserva direttamente in mano."},
			{"p": "Mina X: posi una mina su un confine della tua tessera (solo la parte che ha le mine), oppure ne togli una che la tocca (tutti)."}]},
		{"t": "Attaccare", "b": [
			{"h1": "Il tiro"},
			{"p": "Tira tanti dadi a dieci facce quanto il valore dell'azione. Basta un dado uguale o superiore alla difesa totale. Lo 0 riesce sempre. Più successi non fanno più danni."},
			{"h1": "Difesa totale"},
			{"p": "Difesa scritta sulla pedina + copertura della tessera + distanza. La distanza conta le tessere fino al bersaglio, senza quella di chi spara: nella stessa tessera è 0, in quella accanto è 1. Non c'è limite di gittata e gli ostacoli non bloccano il tiro."},
			{"h1": "Tipi di attacco"},
			{"p": "Attacca X: il tiro normale. Se c'è un secondo numero in azzurro è la gittata massima (0 = stessa tessera)."},
			{"p": "Sopprimi X: non elimina carte, gira la pedina sul lato soppresso."},
			{"p": "Bombarda X: colpisce tutte le pedine nella tessera puntata, anche le tue, con un tiro per ognuna. Niente distanza; in collina la copertura è 1."},
			{"p": "Anticarro X: solo contro veicoli, usa la corazza."},
			{"p": "Demolisci X: contro un veicolo (corazza) o una struttura nella stessa tessera. Niente copertura né distanza."},
			{"p": "Mitraglia X: attacco aereo ovunque sul campo, senza distanza; in collina la copertura è 1."},
			{"p": "Granata X, gittata Y: colpisce tutti i nemici di una tessera entro Y."},
			{"p": "Bomba X: colpisce tutte le pedine con difesa normale di una tessera qualsiasi, amiche comprese, senza distanza."}]},
		{"t": "Perdite", "b": [
			{"h1": "Quando un attacco riesce"},
			{"p": "Chi è colpito elimina dal gioco una carta di quella pedina, cercandola in quest'ordine: mano, scarti, mazzo (che poi si rimescola)."},
			{"p": "Se non trova carte, la pedina lascia il campo. In Normandia potrà tornare: basta rinforzare quell'unità e giocarne una carta. In Africa ogni pedina è un uomo solo: è fuori combattimento per sempre e anche le sue carte in riserva escono dal gioco."},
			{"p": "Le carte in riserva non proteggono: contano solo quelle in mano, negli scarti e nel mazzo."},
			{"h1": "Fuoco amico"},
			{"p": "Se la perdita avviene nel tuo stesso turno (mine, Bombarda, Bomba) la carta si toglie prima di tutto da quelle già giocate, poi dalla mano, dagli scarti e dal mazzo."},
			{"h1": "Strutture"},
			{"p": "Hangar, aerei, barili e camion hanno una difesa e dei punti. Gli LRDG prendono i punti distruggendole con Demolisci, gli italiani controllando la tessera in cui si trovano. I blocchi stradali non danno punti, ma nessun veicolo LRDG può lasciare quella tessera finché il blocco non è demolito.", "f": ["segnalini/hangar", "segnalini/barili", "segnalini/blocco1"], "fh": 4.2}]},
		{"t": "Veicoli", "b": [
			{"p": "Ogni veicolo ha una pedina sul campo e una scheda con tre posti. Chi occupa un posto può usare la sua azione al posto di quelle della carta. Nel Carro Medio serve lo specialista giusto: Pilota al volante, Cannoniere al centro, Carrista dietro.", "f": ["carte/v_carro"], "fh": 5.0},
			{"h1": "Salire, scendere, spostarsi"},
			{"p": "Quando giochi la carta di un soldato puoi, gratis e una volta sola, prima o dopo l'azione: salire in un posto libero di un veicolo nella sua tessera, scendere, oppure passare a un posto libero. Scambiarsi di posto con un compagno costa invece l'intera carta."},
			{"p": "A bordo puoi fare azioni di supporto e di combattimento, non di movimento a piedi. Conti come presente nella tessera del veicolo."},
			{"p": "Puoi salire su un veicolo nemico se a bordo non c'è nessun nemico: da quel momento è tuo."},
			{"h1": "Colpire un veicolo"},
			{"p": "Chi è a bordo non si può prendere di mira direttamente. Con Attacca, Mitraglia e Sopprimi si usa la difesa normale (7), con Anticarro e Demolisci la corazza (4, il Carro Medio 5). Il Carro Medio non ha difesa normale: i tiri comuni non lo toccano."},
			{"p": "Se l'attacco riesce, chi attacca sceglie un occupante che subisce una ferita, poi il veicolo prende un danno. A 3 danni è fuori uso: i posti non danno azioni finché non viene riparato. A 5 è distrutto e l'equipaggio resta a piedi nella tessera. Sopprimi non fa danni: sopprime un occupante."}]},
		{"t": "Mine e rinforzi", "b": [
			{"h1": "Mine"},
			{"p": "Stanno sul confine fra due tessere. Le antiuomo (impronte) scattano quando un soldato nemico a piedi attraversa quel confine, le anticarro (cingoli) quando lo fa un veicolo nemico. Chi le ha posate non le fa mai scattare.", "f": ["segnalini/mina_u", "segnalini/mina_c"], "fh": 3.4},
			{"p": "La mina tira 3 dadi contro la difesa del soldato, o la corazza del veicolo, senza copertura né distanza. Se colpisce, il movimento finisce appena passata la mina. Poi la mina si toglie, colpito o no. A bordo di un veicolo la vittima la sceglie chi ha posato la mina: qui è automatica, e tocca a chi ha meno carte."},
			{"p": "Chi ha l'azione Mina può posarne una su un lato della propria tessera scegliendo il tipo, oppure toglierne una che la tocca."},
			{"h1": "Nuove unità"},
			{"p": "Granatiere, Mitragliere d'Assalto e Guastatore per gli LRDG; la squadra S dei commando italiani, con Mitragliere d'Assalto, Cecchino, Meccanico, e l'Aereo d'Assalto.", "f": ["carte/lr_12", "carte/lr_14", "carte/it_16", "carte/it_13"], "fh": 6.0},
			{"h1": "Varianti +"},
			{"p": "Alcune missioni ampliate hanno regole proprie, scritte nella pagina della missione: cecchini limitati a 1 dado nella stessa tessera, dune che fermano il movimento, unità assegnate ad altre squadre, il Guastatore che inizia nascosto, il campo minato di Barce."}]},
		{"t": "Fine partita", "b": [
			{"h1": "Punti obiettivo"},
			{"p": "Si sommano i punti delle tessere che controlli e delle strutture secondo la tua parte. In alcune varianti danno punti anche i veicoli italiani distrutti."},
			{"h1": "Bloccare il nemico (Normandia)"},
			{"p": "Un plotone è bloccato quando non ha più pedine di Fucilieri in campo. Se è il tuo obiettivo, vinci subito. Se sono bloccati entrambi, vince chi ha più punti; in parità chi ha l'iniziativa."},
			{"h1": "Fuggire (Africa)"},
			{"p": "Serve un movimento che porti fuori da una tessera con il segnalino Fuga. Può fuggire solo chi è previsto dalla missione. Un veicolo porta in salvo tutti gli occupanti. Le carte di chi fugge escono dal gioco."},
			{"h1": "Neutralizzare (Africa)"},
			{"p": "Conta chi lascia il campo perché ferito senza più carte, o i veicoli distrutti. Chi è fuggito non è neutralizzato."},
			{"h1": "Oltre ogni speranza"},
			{"p": "Se non puoi più raggiungere il tuo obiettivo: perdi subito se il nemico doveva bloccarti, neutralizzarti o fuggire; se cercava punti, perdi appena ne ha più di te. Se nessuno dei due può più vincere, contano i punti e poi l'iniziativa."}]},
		{"t": "Consigli", "b": [
			{"p": "Tieni il mazzo snello. Ogni carta in più ritarda il ritorno delle carte forti. Aggiungi solo soldati che userai spesso e metti al riparo i caposquadra senza più uomini."},
			{"p": "Rinforza presto. Le carte prese nei primi round si giocano molte volte; quelle prese alla fine forse mai."},
			{"p": "Proteggi chi conta. Fucilieri e bersagli della missione devono avere almeno due o tre carte in giro: una pedina senza carte cade al primo colpo."},
			{"p": "Offri bene. Per l'iniziativa sacrifica la carta che useresti meno. Punta in alto solo quando muovere per primo decide qualcosa: una conquista, un colpo, una fuga."},
			{"p": "Esplora con un piano. Ogni tessera nuova è una Nebbia nel mazzo: apri solo la strada che ti serve e alterna Esplora con Ricognizione."},
			{"p": "Sopprimi al momento giusto. Un'unità soppressa perde un ordine intero: fallo su chi sta per prendere un obiettivo, meglio se poi giochi tu per primo."},
			{"p": "Usa la copertura. Fra un campo aperto e un bosco ci sono tre punti di difesa. Fermati nei posti riparati e attraversa in fretta quelli scoperti."},
			{"p": "Nei veicoli, pensa ai posti. Un autista senza carte in mano è un camion fermo: tieni più copie di chi guida e spostati gratis quando giochi una carta."},
			{"p": "Ammucchiare le pedine è comodo per Ispira, ma è un invito per Mortai, Granate e Bombe."}]},
		{"t": "I comandi", "b": [
			{"p": "Tocca una carta della mano: compare in grande a destra. I riquadri bordati d'oro sono le azioni possibili in quel momento, quelli velati non si possono usare. Sotto la carta trovi le azioni del veicolo e «Al riparo»."},
			{"p": "Sulla mappa le tessere verdi sono mete, quelle dorate bersagli di zona, le pedine cerchiate di rosso bersagli con la probabilità di riuscita."},
			{"p": "Toccare una tua pedina sceglie la sua carta, se l'hai in mano. Toccare una pedina nemica ne mostra difesa e copertura."},
			{"p": "Mappa: trascina per spostarla, rotella o due dita per ingrandire, tasto destro o due dita in rotazione per girarla. «Vista intera» rimette tutto a posto."},
			{"p": "Vista 3D: il pulsante in alto a destra sulla mappa passa dal disegno al plastico e torna indietro, anche a metà partita. Ogni miniatura ha una targhetta con il tipo e la squadra; la bandierina col numero è l'obiettivo e prende il colore di chi lo controlla. Tasto destro o due dita per girare e inclinare."},
			{"p": "Riserve mostra riserve e scarti di entrambi, che sono pubblici. Diario racconta tutto quello che è successo. Consiglio chiede un parere al computer."},
			{"h1": "Giocare contro il BOT"},
			{"p": "Oltre a Recluta, Veterano ed Esperto, puoi scegliere il BOT, in tutte le missioni: l'avversario del gioco in solitario. Non ragiona, segue una scheda per ogni soldato e per ogni missione; le trovi in italiano nel Menu, alla voce Schede del BOT."},
			{"p": "Le schede della missione 12 del Nordafrica e delle undici versioni «più» non esistono nel gioco: le abbiamo scritte noi, seguendo l'obiettivo di ogni parte. Nel pannello sono segnate «scheda scritta da noi»."},
			{"p": "Vedere cosa pensa il BOT: nel Menu, o prima di iniziare la missione, scegli «Decisioni del BOT». Con «visibili» la colonna di destra mostra la carta che sta giocando, la sua scheda con le righe scartate e quella seguita, il dado e il motivo della scelta; sulla mappa si accendono il soldato e la sua meta. Con «passo passo» ogni ordine aspetta il tuo tocco su Avanti. Tocca la scheda per leggerla in grande."},
			{"p": "Nemici pericolosi: molte righe fanno scegliere al BOT il nemico più pericoloso. Ogni missione ha la sua classifica; la trovi nel Menu, in fondo alle Schede del BOT. A parità di posto viene prima la squadra A, poi la B, poi la C."},
			{"p": "Rinforzi del BOT: la sua riserva è divisa in mazzetti coperti, diversi per ogni missione. Quando rinforza, la scheda dice da quale mazzetto pescare, oppure lo decide un tiro di dado."},
			{"p": "Preparazione: in poche missioni il BOT parte un po' diverso. Nella 1 della Normandia l'obiettivo più ricco vale 2 punti invece di 3; nella 8 cambiano alcune carte del suo mazzo; nelle missioni 5 e 11 del Nordafrica e nella 203 cambia chi siede sui veicoli."},
			{"p": "Davanti e dietro: in alcune missioni del Nordafrica due soldati del BOT bastano per usare tutto il veicolo. Chi sta davanti può fare le azioni del primo posto e di quello centrale, chi sta dietro quelle del centrale e dell'ultimo."},
			{"p": "Bersaglio della missione: il nemico o il veicolo che il BOT deve eliminare per vincere. Se non ce n'è uno preciso, vale qualsiasi nemico."},
			{"p": "Il BOT offre per l'iniziativa una carta a caso; se vince, la tiene e la gioca in più. Poi risolve le carte dall'iniziativa più alta alla più bassa: per ognuna applica la prima riga che vale, e se non ne vale nessuna la carta è persa. Il Diario dice ogni volta quale riga ha seguito."},
			{"p": "Tessera al sicuro: il BOT non la controlla, oppure ha lì altri uomini, oppure sopra non c'è nessuno dei tuoi che possa controllarla. Obiettivo minacciato: lo controlla il BOT, non ci sono suoi uomini e c'è un tuo soldato con l'azione Controlla."},
			{"p": "Quando colpisci un'unità del BOT, la carta persa viene dalla mano, dagli scarti, dal mazzo e infine anche dalla riserva. Il suo Caposquadra fa agire due volte le prossime due carte della squadra."},
			{"h1": "Altre scelte"},
			{"p": "Forze equilibrate: nella scheda della missione puoi scegliere questa opzione al posto della preparazione del libro. La parte che di solito perde comincia con qualche carta in più, l'altra con qualche Nebbia di Guerra in più. Non vale nella campagna."},
			{"h1": "Online e telefoni"},
			{"p": "Online: apri la stanza e manda il link. TV e telefoni: la TV fa da tavolo, ogni giocatore inquadra il codice della sua parte e gioca le carte dal telefono. I posti liberi li prende il computer. La partita si salva da sola e si riprende dal menu."}]},
		{"t": "Callisto: il gioco", "b": [
			{"h1": "Undaunted 2200: Callisto"},
			{"p": "Anno 2200, luna Callisto: i minatori del sindacato IMU, i Breakers (giallo), combattono le forze di sicurezza della Lunar Frontier Authority, la LFA (azzurro). Le regole di base sono quelle di sempre: pesca 4 carte, offerta per l'iniziativa, turni in cui giochi le carte una alla volta.", "f": ["carte/br_09", "carte/lf_21"], "fh": 6.5},
			{"h1": "Le differenze principali"},
			{"p": "Si gioca su una tavola unica divisa in spazi irregolari, non su tessere. Al posto della Nebbia di Guerra ci sono le carte Interferenza (si offrono per l'iniziativa e si tolgono con RICOGNIZIONE)."},
			{"p": "CONTROLLA può farlo chiunque abbia l'azione sulla carta, nello spazio dove si trova: non puoi solo se il nemico controlla lo spazio e ha un'unità lì. Le unità che entrano in campo compaiono nello spazio col simbolo della loro forza (1 o 2)."},
			{"p": "Un'unità che non ha più carte nel mazzo, in mano o negli scarti è neutralizzata: la pedina lascia il campo e le sue carte escono dalla riserva."},
			{"h1": "Forze e squadre"},
			{"p": "Ogni parte ha due forze, con lettere di squadra: Breakers A, B, C, D; LFA Y e Z e i mech Artemis (A), Lyssa (L), Hades (H), Centurion (C) e Vulcan (V). Le azioni con la lettera valgono solo per quella squadra."}]},
		{"t": "Callisto: la tavola", "b": [
			{"h1": "Spazi"},
			{"p": "Due spazi sono vicini se hanno in comune un tratto di confine. Le distanze si contano passando da uno spazio vicino all'altro. Tocca uno spazio per leggerne le caratteristiche."},
			{"p": "Spazi rialzati (bordo tratteggiato): decidono il dado degli attacchi. Copertura: il numero +X si somma alla difesa di chi è attaccato lì. Divieto rosso: mezzi e mech non entrano."},
			{"p": "Ponti: la passerella rialzata si raggiunge solo dai due spazi che la sostengono; sotto si passa. Porte: chiuse non si attraversano; si aprono con i comandi delle porte o abbattendole (difesa 8). Attraverso una porta non si spara mai."},
			{"h1": "Strutture e segnalini"},
			{"p": "Edifici (difesa 5), bunker (8), capsule di salvataggio (6), torri comms (6) e trappole (4) si distruggono con gli attacchi contro i mezzi (icona corazzata): si somma la distanza, non la copertura. Alcune danno copertura in più a chi sta nello spazio; le trappole vietano lo spazio a mezzi e mech.", "f": ["segnalini/c_edificio", "segnalini/c_bunker", "segnalini/c_capsula", "segnalini/c_comms", "segnalini/c_trappola"], "fh": 3.0},
			{"p": "Equipaggiamento: un'unità di personale in uno spazio che controlla, con l'icona dell'equipaggiamento, può usare la carta per l'azione dell'equipaggiamento (torretta laser, torre radio, comandi delle porte) invece di quelle stampate."}]},
		{"t": "Callisto: le azioni", "b": [
			{"p": "MUOVI X: fino a X spazi esplorati o controllati. ESPLORA X: fino a X spazi, anche nuovi; per ogni segnalino posato prendi un'Interferenza. DIRIGI X: muovi un'altra unità di personale amica (della squadra indicata) fino a X spazi esplorati."},
			{"p": "TRACCIA X: scegli fino a X spazi collegati, il primo vicino a un'unità della squadra, e posa un segnalino in quelli nuovi, prendendo un'Interferenza per ciascuno. Nessuno si muove."},
			{"p": "RINFORZA X: fino a X carte dalla riserva agli scarti. COMANDA X: peschi X carte da giocare subito. ISPIRA X: riprendi in mano fino a X carte già giocate (della squadra indicata). RICOGNIZIONE: elimini un'Interferenza dalla mano e peschi una carta."},
			{"p": "Mezzi da trasporto (Trivella, Cingolato): muovendosi possono portare con sé fino a 3 unità di personale amiche e pronte che stanno nel loro spazio. Mezzi e mech pronti danno il loro bonus di difesa al personale amico nello stesso spazio (Centurion +2)."}]},
		{"t": "Callisto: il combattimento", "b": [
			{"h1": "Bersagli e dadi"},
			{"p": "Ogni attacco dice contro chi vale: l'esagono pieno contro il personale, quello col bordo contro mezzi e mech (e strutture); il numero è quanti dadi tiri. Il mirino è la gittata massima, l'esplosione indica un attacco ad area: colpisci tutti i nemici di quel tipo nello spazio scelto, uno per volta."},
			{"p": "Difesa totale: difesa della pedina + copertura dello spazio + strutture o mezzi che proteggono + distanza. Il dado dipende dall'altezza: da rialzato verso il basso d12, alla stessa altezza d10, dal basso verso un rialzato d8. Basta un dado uguale o più alto della difesa; nessuna faccia vince da sola."},
			{"h1": "Risultati"},
			{"p": "ATTACCA: il nemico perde una carta di quell'unità, dalla mano, poi dal mazzo, poi dagli scarti (di un mech prima il navigatore, poi l'artigliere). IMPULSO: come ATTACCA, e in più il bersaglio è scaraventato in uno spazio vicino. SOPPRIMI: l'unità (anche un mech) è soppressa."}]},
		{"t": "Callisto: le missioni", "b": [
			{"p": "1 Lo prenderemo con la forza. 2 Qui non siete i benvenuti (ponti sulle fosse di ghiaccio). 3 La rappresaglia: i Breakers salvano 6 civili controllando i loro spazi, la LFA distrugge 3 edifici. 4 Non sarà una guerra breve: punti vittoria per le unità neutralizzate e per i bunker controllati."},
			{"p": "5 Evasione: i Breakers portano il prigioniero (lo trascina chi lascia il suo spazio) a una capsula intatta; la LFA distrugge 2 capsule. 6 Rimetterli in sesto: i mech LFA sono spenti finché la LFA non controlla il loro spazio e fuggono dagli spazi d'uscita; i Breakers ne neutralizzano 3."},
			{"p": "7 Dobbiamo controllare le stelle (torretta laser e torre radio). 8 Di superficie e di spazio: due tavole separate; distruggere una torre comms nemica sopprime tutte le unità avversarie dall'altra parte."},
			{"p": "In ogni missione l'obiettivo di ciascuna parte è scritto in alto: basta raggiungerne uno per vincere subito."}]}]

static func esito_campagna(gruppo: String, d: int) -> String:
	if d == 0:
		return "Stallo: nessuno riesce a imporsi. Si continua a combattere, e a caro prezzo."
	var forte := absi(d) > 5
	var medio := absi(d) >= 4
	if gruppo == "normandia":
		if d > 0:
			return "Trionfo USA: il fronte tedesco crolla e la strada per la Germania è aperta." if forte else ("Avanzata rapida USA: la Normandia è libera prima della fine dell'estate." if medio else "Vittoria USA di misura: si avanza piano, ma senza fermarsi.")
		return "Trionfo tedesco: lo sbarco si impantana e il fronte resta fermo per mesi." if forte else ("Gravi ritardi per gli Alleati: la Normandia resta contesa fino a primavera." if medio else "Resistenza tedesca tenace: ogni campo costa caro agli Alleati.")
	if d > 0:
		return "Trionfo LRDG: le linee di rifornimento dell'Asse sono in pezzi." if forte else ("Successo LRDG: l'Asse deve distogliere uomini e mezzi dal fronte." if medio else "Successo di misura: gli LRDG restano una spina nel fianco.")
	return "Trionfo italiano: gli LRDG sono braccati e messi fuori gioco." if forte else ("Successo italiano: il deserto non è più un rifugio sicuro per gli LRDG." if medio else "Successo di misura: la vigilanza italiana limita i danni dei raid.")
