class_name Guida_ST
extends RefCounted
## Testi di Undaunted: Stalingrad: presentazione degli scenari, regole speciali, pagine del regolamento.

const RACCONTO := {
	"01": "Il primo scontro per la piazza 9 Gennaio: due plotoni si contendono le rovine del centro.",
	"02": "Un cecchino tiene sotto tiro le strade: ogni colpo a segno avvicina la sua parte alla vittoria.",
	"03": "I fari sul Volga guidano i rifornimenti attraverso il fiume: chi li tiene accesi accumula punti missione.",
	"04": "I Genieri entrano in azione: abbattere gli edifici giusti apre la strada, perderli la chiude.",
	"05": "L'ansa meridionale: il genio ha preparato una posizione fortificata sulla tessera 402.",
	"06": "Un'imboscata ai carri: i Panzer devono raggiungere il punto indicato, i sovietici devono fermarli.",
	"07": "Senza aspettare i carri: ogni perdita inflitta dai sovietici vale un punto missione.",
	"08": "La retroguardia copre la ritirata mentre i rinforzi cercano di sfondare.",
	"09": "L'ansa settentrionale: obiettivi lontani e una possibile manovra di aggiramento.",
	"10": "Ricognizione in profondità: raccogliere informazioni sul segnalino missione e rientrare dalla tessera di fuga.",
	"11": "Lo sfondamento: i carri sovietici puntano al segnalino missione, la Germania deve metterli in rotta.",
	"12": "La roccaforte (o la ricerca dei passaggi sotterranei): carri, mine e fortificazioni.",
	"13": "Trovare una via d'accesso, o sfondare con i carri, nel cuore della città.",
	"14": "Rattenkrieg, la guerra dei topi: si combatte nelle fogne e nelle gallerie.",
	"15": "Uno resterà in piedi, uno cadrà: la battaglia finale su tutta la città."}

static func racconto(n: String) -> String:
	return RACCONTO.get(n.left(2), "")

static func regola(k: String, v) -> String:
	var f: String = Motore.NOMI_FAZ.get(v, "") if v is String else ""
	match k:
		"cecchino_mp": return "Ogni perdita inflitta dal Cecchino di %s vale un punto missione." % f
		"fari": return "Fari: a inizio turno %s mette un punto missione su ogni tessera col segnalino missione dove ha Fucilieri e nessun nemico; l'avversario a inizio turno se ne prende uno da ogni tessera dove ha Fucilieri." % f
		"genieri_mp": return "I Genieri di %s guadagnano un punto missione per ogni edificio danneggiato su una tessera esplorata o controllata dal nemico." % f
		"genio_402": return "%s comincia con un Geniere nel mazzo e la sua pedina sulla tessera 402." % f
		"perdite_mp": return "Ogni perdita inflitta da %s vale un punto missione." % f
		"retroguardia": return "Retroguardia: a inizio turno %s mette un punto missione su ogni tessera col segnalino missione dove ha un'unità e nessun nemico." % f
		"rotta_parziale": return "Mettere in rotta solo i Fucilieri della squadra arrivata in aiuto non è Rotta Totale."
		"aggiramento": return "Informazione segreta di %s: dopo aver giocato il Sergente di plotone può annunciare l'aggiramento (fine del turno, nuove tessere e la squadra B in campo, più carte, ma l'obiettivo sale a 10 punti)." % f
		"azione_mis": return "%s può usare un'azione di un'unità sul segnalino missione per guadagnare un punto missione." % f
		"gallerie": return "Se la Germania vince, le due tessere con punti obiettivo che controlla diventano gallerie trovate per gli scenari seguenti."
		"p701": return "Se un'unità tedesca raggiunge la tessera 701, arrivano i Tiratori scelti."
		"carri_mp": return "Ogni carro della squadra T messo in rotta vale un punto missione."
		"tunnel": return "Le tessere con le gallerie sono tutte vicine fra loro per i movimenti (non per i veicoli)."
		"diserzione": return "Se un'unità sovietica raggiunge la tessera dei Romeni, i Romeni disertano e diventano Partigiani sovietici."
		"gallerie_trovate": return "La Germania comincia controllando le gallerie trovate, con le sue squadre già dentro."
		"finale": return "Battaglia finale: ogni esercito si schiera dai posti di comando delle aree che controlla."
		"rotta_via": return "Un'unità in rotta lascia il campo e vale un punto missione per chi l'ha messa in rotta."
	return ""

static func regole() -> Array:
	return _pagine().map(func(q): return {"t": q[0], "b": q[1].map(func(x): return {"p": x})})

static func _pagine() -> Array:
	return [
		["Undaunted: Stalingrad", ["Una campagna di 15 partite fra l'Armata Rossa e la Wehrmacht, settembre-novembre 1942. Ogni partita cambia la città e i due plotoni: le perdite diventano permanenti, i sopravvissuti si fanno veterani, gli edifici crollano."]],
		["Il turno", ["Ognuno pesca 4 carte; si sceglie in segreto una carta per l'iniziativa e chi ha il valore più alto gioca per primo (a parità resta a chi l'aveva). Si giocano le carte una alla volta: un'azione della carta, oppure «Pronti» se l'unità è soppressa, oppure «Al riparo» (la carta torna nella riserva). La Nebbia di Guerra non si gioca. Il Morale basso, se è in mano, va offerto per l'iniziativa."]],
		["Pedine in campo", ["Quando giochi la carta di un'unità non ancora in campo, la sua pedina entra sulla tessera dei Fucilieri della stessa squadra (senza squadra: con uno qualunque dei tuoi Fucilieri; i carri non su tessere impervie)."]],
		["Combattimento", ["Difesa totale = difesa della pedina + copertura della tessera + distanza in tessere. Si tirano tanti dadi da 10 quanto il valore dell'azione: basta un dado uguale o superiore, lo 0 colpisce sempre. Una perdita toglie una carta dell'unità: prima dall'area di gioco, poi dalla mano, dagli scarti, dal mazzo. Va nella pila delle perdite.", "Copertura dell'edificio: vale contro chi spara da un'altra tessera. Copertura della fortificazione: vale per chi controlla la tessera. Fumo: +2 a chi sta sulla tessera.", "Alcune azioni hanno una gittata massima (solo fino a un certo numero di tessere, 0 = la stessa tessera) o minima (solo da una certa distanza in su)."]],
		["Rotta", ["Un'unità che non ha più carte va in rotta: la pedina resta, chi l'ha colpita la può spostare di una tessera (esplorata o controllata dal difensore). Ogni nuova perdita la sposta ancora. Rinforza e Sostegno tolgono la rotta.", "Rotta Totale: se tutti i Fucilieri nemici sono in rotta, vinci subito."]],
		["Carri armati", ["Hanno una difesa corazzata e si colpiscono solo con Anticarro e Demolisci. Non vengono soppressi e non entrano nelle tessere impervie (edifici in piedi)."]],
		["Edifici e gallerie", ["Anticarro, Demolisci e Bomba colpiscono anche edifici (difesa strutturale + distanza, senza copertura) e gallerie (difesa 7). Un edificio colpito passa alla lettera successiva, per il resto della campagna; alla fine crolla e perde la copertura. Una galleria colpita sparisce."]],
		["Mine, sorveglianza, fumo", ["Mina: sul bordo fra due tessere, antiuomo o anticarro; chi la attraversa subisce un Attacco 1 (Demolisci 1 per i carri) senza copertura né distanza; se colpito si ferma e la mina sparisce. Ogni Geniere ne posa al massimo quattro.", "Vigila: la mitragliatrice tiene d'occhio una tessera; chi ci entra subisce un Sopprimi 3 e, se soppresso, si ferma.", "Fumo: +2 alla difesa sulla tessera fino a fine partita; due per Geniere."]],
		["Azioni nuove", ["Assalto: un movimento della carta, poi un combattimento. Riposiziona: un combattimento, poi un movimento. Forza: rigioca una carta dell'area di gioco (anche azioni potenziate), poi l'unità è soppressa. Ispira: rigioca una carta dell'area di gioco, senza azioni potenziate. Perlustra: Ricognizione, poi Esplora. Sostegno: carte dalla riserva direttamente in mano. Pronti: un'unità soppressa torna pronta. Dirigi: muove un'altra unità. Contraerea: l'avversario perde i bombardieri. Bomba: tutti su una tessera, anche i tuoi. Granata: tutti i nemici della tua tessera. Fiamme: colpisce e respinge."]],
		["Scelte del comandante", ["Quando un'unità entra in campo e può farlo da più tessere (più gruppi di Fucilieri della sua squadra), sotto la carta compaiono i pulsanti «Entra da...» per scegliere la tessera prima di dare l'ordine.", "Le decisioni della campagna spettano a chi comanda: con quale squadra integrare la squadra C, quale tessera fortificare quando lo scenario lascia la scelta. Le prendi nella schermata della campagna prima della battaglia; la parte guidata dal computer decide da sola.", "Quando un'unità subisce una perdita e ha più carte nella stessa zona, perde la meno preziosa: prima una carta di riserva (non può diventare una perdita permanente), poi una normale, per ultima una potenziata. È sempre la scelta migliore per chi difende."]],
		["Aggiramento (scenari 091 e 092)", ["Chi ha l'informazione segreta, dopo aver giocato il Sergente di plotone, può toccare «Annuncia l'aggiramento»: il turno finisce, si aggiungono le tessere della voce 500 del suo libro con la squadra B, le carte messe da parte tornano nella riserva, esce il bombardiere (o l'artiglieria), un Fuciliere B e un Esploratore B entrano nel mazzo insieme agli scarti, e l'obiettivo diventa controllare 10 punti obiettivo."]],
		["Fase di campagna", ["Vittoria: chi vince prende l'area dello scenario e il codice di stato avanza. Perdite: dalla pila delle perdite si pescano 0, 1, 2 o 3 carte (0, 1-4, 5-9, 10 o più perdite): sono perse per sempre; Fucilieri, Esploratori e Mitraglieri vengono sostituiti da carte di riserva, più deboli. Potenziamento: due soldati che hanno combattuto diventano veterani (carta potenziata)."]]]
