class_name Rete
extends Node
## Ponte tra Godot e la pagina web (web/js/ponte.js): stanza su Firebase, giocatori online, salvataggi e suoni.
## Fuori dal browser (editor di Godot, test) non fa nulla: si gioca in locale.

signal evento(e: Dictionary)

var web := false
var fr = null
var codice := ""
var url := ""
var uid := ""
var url_casa := ""   # link per chi gioca da casa (apre il gioco intero)
var url_tel := ""    # link della pagina dei telefoni

func _ready() -> void:
	web = OS.has_feature("web")
	if web:
		fr = JavaScriptBridge.get_interface("FR")
		if fr == null:
			web = false

func _process(_d: float) -> void:
	if fr == null:
		return
	var s = fr.preleva()
	if s == null or str(s) == "" or str(s) == "[]":
		return
	var l = JSON.parse_string(str(s))
	if l is Array:
		for e in l:
			if e is Dictionary:
				if e.get("e") == "stanza":
					codice = e.get("codice", "")
					url = e.get("url", "")
					url_casa = e.get("casa", "")
					url_tel = e.get("tel", "")
				if e.get("e") == "seduto":
					codice = e.get("codice", "")
				if e.has("uid") and e.get("e") in ["stanza", "pronto", "seduto"]:
					uid = e.get("uid", "")
				evento.emit(e)

## la connessione (Firebase o la rete locale di prova) è pronta: c'è l'identità del giocatore
func pronto_rete() -> bool:
	return uid != ""

func parametri() -> Dictionary:
	if fr == null:
		return {}
	var p = JSON.parse_string(str(fr.parametri()))
	return p if p is Dictionary else {}

func inizia() -> void:
	if fr:
		fr.inizia()

func avvia(riprendi := "") -> void:
	if fr:
		fr.avvia(riprendi)

func stato(d: Dictionary) -> void:
	if fr:
		fr.stato(JSON.stringify(d))

func togli(slot: int) -> void:
	if fr:
		fr.togli(slot)

func salva_remoto(testo: String) -> void:
	if fr:
		fr.salvaRemoto(testo)

func suono(n: String) -> void:
	if fr:
		fr.suono(n)

func schermo_intero() -> void:
	if fr:
		fr.schermoIntero()

func qr(testo: String) -> String:
	if fr:
		return str(fr.qr(testo))
	return ""

func salva(k: String, v: String) -> void:
	if fr:
		fr.salva(k, v)

func carica(k: String) -> String:
	if fr:
		var s = fr.carica(k)
		return "" if s == null else str(s)
	return ""

func entra(c: String, nome: String, posto := -1) -> void:
	if fr:
		fr.entra(c, nome, posto)

func atto(slot: int, k: String, v: String) -> void:
	if fr:
		fr.atto(slot, k, v)

func scarica(nome: String, testo: String) -> void:
	if fr:
		fr.scarica(nome, testo)

func copia(t: String) -> void:
	if fr:
		fr.copia(t)
	else:
		DisplayServer.clipboard_set(t)
