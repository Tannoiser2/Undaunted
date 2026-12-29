class_name CampagnaST
extends RefCounted
## Campagna di Undaunted: Stalingrad. Tiene lo stato fra una partita e l'altra (codice di stato, città con le
## tessere trasformate, aree conquistate, carte disponibili e rimosse dei due eserciti, Morale basso, squadre
## integrate, gallerie trovate), applica i briefing, compone lo scenario da giocare e svolge la Fase di campagna
## (vittoria, perdite permanenti con le riserve, due potenziamenti).
## Tutto è un dizionario che si salva in JSON.

const FAZ := ["su", "de"]
const LETTERA := {"su": "S", "de": "G"}
const BASE := [[1, "Platoon Sergeant", ""], [1, "Squad Leader", "A"], [1, "Squad Leader", "B"], [1, "Rifleman", "A"], [1, "Rifleman", "B"], [1, "Scout", "A"], [1, "Scout", "B"], [2, "Fog of War", ""]]
const AREE_INIZIO := {"HQ_G": "de", "HQ_S": "su"}

static func dati() -> Dictionary:
	MotoreStalingrad.prepara_st()
	return Motore.D["st"]

static func nuova() -> Dictionary:
	var d := dati()
	var c := {"stato": "1a", "storia": [], "citta": {}, "aree": AREE_INIZIO.duplicate(), "pool": {"su": [], "de": []}, "rimossi": {"su": [], "de": []},
		"morale": {"su": 0, "de": 0}, "integr": {"su": "", "de": ""}, "gallerie": [], "tun_via": [], "gioca": "", "note": [], "letti": [], "attese": [], "fort": {}}
	for k in d["tipi"]:
		var t: Dictionary = d["tipi"][k]
		if t.get("classe", "") == "S":
			c["pool"][t["f"]].append_array(t["des"])
	for f in FAZ:
		c["pool"][f].sort()
	return c

static func tipo_des(des: String) -> Dictionary:
	var c := MotoreStalingrad.carta_des(des)
	return Motore.tipo_di(c) if c >= 0 else {}

static func classe(des: String) -> String:
	return des.substr(2, 1)

static func numero(des: String) -> String:
	return des.right(3)

## squadre integrate: «C» confluisce in A o B (la squadra con meno carte non di riserva)
static func squadra_des(camp: Dictionary, f: String, des: String) -> String:
	var t := tipo_des(des)
	var sq: String = t.get("sq", "")
	var i: String = camp["integr"][f]
	if i != "" and sq != "" and i.contains(sq):
		return i
	return sq

static func titolo(des: String) -> String:
	return tipo_des(des).get("titolo", "")

## codice di stato corrente -> numero del briefing
static func briefing_n(camp: Dictionary) -> int:
	return int(dati()["stati"].get(camp["stato"], 0))

static func istruzioni(camp: Dictionary, f: String) -> Array:
	return dati()["briefing"][f].get(str(briefing_n(camp)), [])

static func finita(camp: Dictionary) -> bool:
	return (camp["stato"] as String).begins_with("END")

static func esito(camp: Dictionary) -> String:
	return dati()["esiti"].get(camp["stato"], "")

static func scenario_n(camp: Dictionary) -> String:
	if camp.get("gioca", "") != "":
		return camp["gioca"]
	return dati()["stato_scenario"].get(camp["stato"], "")

# ============================================================================ briefing
## applica le istruzioni dei briefing dei due eserciti per lo stato corrente (una volta sola per stato).
## Restituisce le righe da mostrare.
static func applica_briefing(camp: Dictionary) -> Array:
	var r: Array = []
	var giri := 0
	while giri < 4:
		giri += 1
		var chiave: String = camp["stato"]
		if camp["letti"].has(chiave):
			break
		camp["letti"].append(chiave)
		camp["gioca"] = ""
		var nuovo := ""
		for f in FAZ:
			for i in istruzioni(camp, f):
				match i["k"]:
					"unlock":
						for d in i.get("v", []):
							_sblocca(camp, f, d)
					"replace":
						var via := _trova_titolo(camp, f, i["chi"])
						if via != "":
							camp["pool"][f].erase(via)
							camp["rimossi"][f].append(via)
						_sblocca(camp, f, i["con"])
						r.append("%s: %s sostituito da una carta nuova (%s)." % [Motore.NOMI_FAZ[f], _it(i["chi"]), i["con"]])
					"removecard":
						var via := _trova_titolo(camp, f, i["chi"])
						if via != "":
							camp["pool"][f].erase(via)
							camp["rimossi"][f].append(via)
							r.append("%s: %s lascia il plotone." % [Motore.NOMI_FAZ[f], _it(i["chi"])])
					"lowmorale+":
						camp["morale"][f] = 1
						var lm := "G-L-055" if f == "de" else "S-L-057"
						_sblocca(camp, f, lm)
						r.append("%s: il morale è basso (carta Morale basso nel mazzo)." % Motore.NOMI_FAZ[f])
					"lowmorale-":
						camp["morale"][f] = 0
						var lm := "G-L-055" if f == "de" else "S-L-057"
						camp["pool"][f].erase(lm)
						r.append("%s: il morale si risolleva." % Motore.NOMI_FAZ[f])
					"integrate":
						if umani(camp).has(f):
							camp["attese"].append({"k": "integra", "f": f})
						else:
							r.append(_integra(camp, f))
					"defection":
						pass
					"next":
						if i["v"].has(chiave):
							nuovo = i["v"][chiave]
					"play":
						camp["gioca"] = i["v"]
		if nuovo != "":
			camp["stato"] = nuovo
			continue
		break
	return r

static func _it(titolo_en: String) -> String:
	return {"Squad Leader A": "il Caposquadra A", "Squad Leader B": "il Caposquadra B", "Squad Leader C": "il Caposquadra C", "Platoon Sergeant": "il Sergente di plotone",
		"Tank Commander T": "il Comandante dei carri"}.get(titolo_en, titolo_en)

static func _sblocca(camp: Dictionary, f: String, des: String) -> void:
	if MotoreStalingrad.carta_des(des) < 0:
		return
	if not camp["pool"][f].has(des) and not camp["rimossi"][f].has(des):
		camp["pool"][f].append(des)

## carta del pool con quel titolo e squadra («Squad Leader A»)
static func _trova_titolo(camp: Dictionary, f: String, chi: String) -> String:
	var sq := ""
	var tit := chi
	var parti := chi.split(" ")
	if parti.size() > 1 and parti[-1].length() == 1:
		sq = parti[-1]
		tit = " ".join(parti.slice(0, -1))
	for d in camp["pool"][f]:
		var t := tipo_des(d)
		if t.get("titolo", "") == tit and (sq == "" or t.get("sq", "") == sq):
			return d
	return ""

## integrazione della squadra C con A o B (quella con meno soldati non di riserva): 5 Fucilieri, 3 Esploratori, 3 Mitraglieri
## le parti comandate da persone (le altre decidono da sole)
static func umani(camp: Dictionary) -> Array:
	if camp.get("modo", "ia") == "ia":
		return [FAZ[int(camp.get("lato", 0))]]
	return FAZ.duplicate()

## soldati non di riserva delle squadre A e B (per scegliere con chi integrare la C)
static func forza_squadre(camp: Dictionary, f: String) -> Dictionary:
	var conta := {"A": [0, 0], "B": [0, 0]}
	for d in camp["pool"][f]:
		var t := tipo_des(d)
		if t.get("sq", "") in ["A", "B"] and not t.get("cmd", false):
			conta[t["sq"]][1 if classe(d) == "R" else 0] += 1
	return conta

## decisione in sospeso presa dal giocatore
static func risolvi(camp: Dictionary, i: int, scelta) -> String:
	var a: Dictionary = camp["attese"][i]
	camp["attese"].remove_at(i)
	if a["k"] == "integra":
		return _integra(camp, a["f"], str(scelta))
	if a["k"] == "fortifica":
		camp["fort"][a["f"] + a["n"]] = int(scelta)
		return "%s fortifica la tessera %d." % [Motore.NOMI_FAZ[a["f"]], int(scelta)]
	return ""

static func _integra(camp: Dictionary, f: String, scelta := "") -> String:
	var fs := forza_squadre(camp, f)
	var x := scelta if scelta in ["A", "B"] else ("A" if fs["A"][0] < fs["B"][0] else "B")
	var nuova: String = ("A" + "C") if x == "A" else "BC"
	camp["integr"][f] = nuova
	for tit in [["Rifleman", 5], ["Scout", 3], ["Machine Gunner", 3]]:
		var l: Array = camp["pool"][f].filter(func(d): return titolo(d) == tit[0] and tipo_des(d).get("sq", "") in [x, "C"])
		# si tolgono prima le riserve (tornano nel mazzo delle riserve), poi le normali
		l.sort_custom(func(a, b): return _pregio(a) < _pregio(b))
		while l.size() > tit[1]:
			var d: String = l.pop_front()
			camp["pool"][f].erase(d)
			if classe(d) != "R":
				camp["rimossi"][f].append(d)
	return "%s: la squadra C si integra con la squadra %s (una sola pedina, carte di entrambe)." % [Motore.NOMI_FAZ[f], x]

static func _pregio(d: String) -> int:
	return {"R": 0, "S": 1, "L": 1, "U": 2}.get(classe(d), 1)

# ============================================================================ scenario
## prepara lo scenario corrente: sblocchi e fortificazioni della scheda, poi la composizione
static func prepara(camp: Dictionary) -> Dictionary:
	var n := scenario_n(camp)
	var sd: Dictionary = dati()["scenari"][n]
	if not camp.has("attese"):
		camp["attese"] = []
		camp["fort"] = {}
	if not camp.has("preparato") or camp["preparato"] != camp["stato"] + n:
		# fortificazioni a scelta: le decide chi comanda quella parte
		for f in FAZ:
			var q: Dictionary = sd["p"][f]
			var fo = q.get("fortifica_scelta")
			if fo is Array and fo.size() > 1 and umani(camp).has(f) and not camp["fort"].has(f + n):
				if not camp["attese"].any(func(a): return a["k"] == "fortifica" and a["f"] == f):
					camp["attese"].append({"k": "fortifica", "f": f, "n": n, "l": fo})
		if not camp["attese"].is_empty():
			return {}
		camp["preparato"] = camp["stato"] + n
		for f in FAZ:
			var q: Dictionary = sd["p"][f]
			for d in q.get("unlock", []) if q.get("unlock") is Array else []:
				_sblocca(camp, f, d)
			var fo = q.get("fortifica")
			if fo is Array and not fo.is_empty():
				for t in fo:
					_fortifica(camp, int(t))
			var fs = q.get("fortifica_scelta")
			if fs is Array and not fs.is_empty():
				_fortifica(camp, int(camp["fort"].get(f + n, fs[0])))
	if not camp["attese"].is_empty():
		return {}
	return componi(camp, n)

static func _fortifica(camp: Dictionary, t: int) -> void:
	var l: String = camp["citta"].get(str(t), "A")
	var nl := char(l.unicode_at(0) + 1)
	if Motore.D["tessere"].has("st%d-%s" % [t, nl]):
		camp["citta"][str(t)] = nl

static func lettera(camp: Dictionary, n: int, dal_libro: String) -> String:
	var l: String = camp["citta"].get(str(n), "A")
	return l if l > dal_libro else dal_libro

static func componi(camp: Dictionary, n: String) -> Dictionary:
	var d := dati()
	var sd: Dictionary = d["scenari"][n]
	var mp: Dictionary = d["mappe"][n]
	var sc := {"id": "S" + n, "n": n, "gioco": "stalingrado", "titolo": sd["titolo"], "data": sd["data"], "faz": FAZ.duplicate(), "ini": sd["ini"],
		"tessere": [], "pedine": [], "veicoli": [], "ingressi": [], "mine": -1, "mine_in": [], "pm": mp.get("pm", 0), "regole": sd["regole"].duplicate(true),
		"ob": [sd["ob"][1], sd["ob"][0]], "mazzo": [[], []], "riserva": [[], []], "testo": "", "nota": "", "area": sd.get("area", ""), "next": sd.get("next", {})}
	var indice := {}
	var fortif: Dictionary = {}
	for f in FAZ:
		var q: Dictionary = sd["p"][f]
		var fs = q.get("fortifica_scelta")
		if fs is Array and not fs.is_empty():
			fortif[int(camp.get("fort", {}).get(f + n, fs[0]))] = f
	for t in mp["tessere"]:
		var l := lettera(camp, int(t["n"]), (t["cod"] as String).get_slice("-", 1))
		var cod := "%d-%s" % [t["n"], l]
		if not Motore.D["tessere"].has("st" + cod):
			cod = t["cod"]
		var q := {"id": "st" + cod, "n": t["n"], "cod": cod, "c": t["c"], "r": t["r"], "rot": 0}
		for k in ["ob", "mis", "fuga", "tun", "cp", "tz", "area"]:
			if t.has(k):
				q[k] = t[k]
		if t.has("ct"):
			q["ct"] = [t["ct"][1], t["ct"][0]]     # nel libro mappe prima la Germania, nel motore prima l'URSS
		if fortif.has(int(t["n"])):
			var ct: Array = q.get("ct", [0, 0]).duplicate()
			ct[FAZ.find(fortif[int(t["n"])])] = 2
			q["ct"] = ct
		if camp["tun_via"].has(int(t["n"])):
			q.erase("tun")
		indice[int(t["n"])] = sc["tessere"].size()
		sc["tessere"].append(q)
	for m in mp.get("mine", []):
		if indice.has(int(m[0])) and indice.has(int(m[1])):
			sc["mine_in"].append([indice[int(m[0])], indice[int(m[1])], m[3], FAZ.find(m[2]), ""])
	# carte: riserva (supply) e mazzo iniziale
	for g in 2:
		var f: String = FAZ[g]
		var q: Dictionary = sd["p"][f]
		var supply := _supply(camp, f, q["riserva"])
		var mazzo := _mazzo(camp, f, q["mazzo"], supply)
		if sd["regole"].get("genio_402", "") == f:
			for x in supply:
				if titolo(x) == "Engineer" and not mazzo.has(x):
					mazzo.append(x)
					var ped: String = tipo_des(x)["ped"]
					if indice.has(402):
						sc["pedine"].append([_ped(camp, f, ped), indice[402]])
					break
		if camp["morale"][f] == 1:
			var lm := "G-L-055" if f == "de" else "S-L-057"
			if supply.has(lm) and not mazzo.has(lm):
				mazzo.append(lm)
		for x in mazzo:
			supply.erase(x)
		sc["mazzo"][g] = mazzo
		sc["riserva"][g] = supply
	# pedine dal libro mappe
	var messe := {}
	for p in sc["pedine"]:
		messe[p[0]] = true
	var gallerie: Array = camp["gallerie"].duplicate() if sd["regole"].has("gallerie_trovate") else []
	if sd["regole"].has("gallerie_trovate") and gallerie.size() < 2:
		# nessuna galleria annotata: le due tessere con galleria più lontane dai sovietici
		var sov: Array = []
		for t in mp["tessere"]:
			if not t.get("ps", []).is_empty():
				sov.append(t)
		var cand: Array = mp["tessere"].filter(func(t): return t.get("tun", 0) == 1)
		cand.sort_custom(func(a, b):
			var da := 99.0
			var db := 99.0
			for q in sov:
				da = minf(da, absf(a["c"] - q["c"]) + absf(a["r"] - q["r"]))
				db = minf(db, absf(b["c"] - q["c"]) + absf(b["r"] - q["r"]))
			return da > db)
		gallerie = cand.slice(0, 2).map(func(t): return int(t["n"]))
	for t in mp["tessere"]:
		for k in ["ps", "pg"]:
			for b in t.get(k, []):
				var f: String = (b as String).left(2)
				var bb := _ped(camp, f, b)
				if messe.has(bb):
					continue
				var dove: int = indice[int(t["n"])]
				if f == "de" and gallerie.size() >= 2:
					if b in ["de_fua", "de_esa", "de_rom"] and indice.has(int(gallerie[0])):
						dove = indice[int(gallerie[0])]
					elif b in ["de_fub", "de_esb"] and indice.has(int(gallerie[1])):
						dove = indice[int(gallerie[1])]
				messe[bb] = true
				sc["pedine"].append([bb, dove])
	if gallerie.size() >= 2:
		for b in ["de_fua", "de_esa", "de_rom", "de_fub", "de_esb"]:
			var bb := _ped(camp, "de", b)
			if messe.has(bb):
				continue
			var x: int = int(gallerie[0] if b in ["de_fua", "de_esa", "de_rom"] else gallerie[1])
			if indice.has(x):
				messe[bb] = true
				sc["pedine"].append([bb, indice[x]])
		for x in gallerie.slice(0, 2):
			if indice.has(int(x)):
				var q: Dictionary = sc["tessere"][indice[int(x)]]
				var ct: Array = q.get("ct", [0, 0]).duplicate()
				ct[1] = 2
				q["ct"] = ct
	if sd["regole"].has("finale"):
		_finale(camp, sc, indice)
	if sd["regole"].has("aggiramento"):
		_aggiramento(camp, sc, sd["regole"]["aggiramento"])
	sc["testo"] = _testo(sd)
	sc["nota"] = _nota(sd)
	return sc

## pedina dell'unità tenendo conto delle squadre integrate (de_fua -> de_fuac)
static func _ped(camp: Dictionary, f: String, b: String) -> String:
	var i: String = camp["integr"][f]
	if i == "" or not b.substr(3, 2) in ["fu", "es", "mi", "gn"]:
		return b
	var sq := b.right(1).to_upper()
	if not i.contains(sq):
		return b
	var k := b.left(5) + i.to_lower()
	return k if Motore.D["pedine"].has(k) else b

static func _supply(camp: Dictionary, f: String, spec: Dictionary) -> Array:
	var pool: Array = camp["pool"][f].duplicate()
	var r: Array = []
	if spec.get("tutti", false):
		for d in pool:
			var no := false
			for e in spec.get("tranne", []):
				if titolo(d) == e[0] and (e[1] == "" or squadra_des(camp, f, d).contains(e[1])):
					no = true
			if not no:
				r.append(d)
		return r
	for v in spec.get("voci", []):
		var presi := 0
		for d in _ordina(pool):
			if presi >= int(v[0]):
				break
			if r.has(d):
				continue
			if _combacia(camp, f, d, v[1], v[2]):
				r.append(d)
				presi += 1
	return r

static func _ordina(l: Array) -> Array:
	var c := l.duplicate()
	c.sort_custom(func(a, b): return _pregio(a) > _pregio(b) or (_pregio(a) == _pregio(b) and a < b))
	return c

static func _combacia(camp: Dictionary, f: String, d: String, tit: String, sq: String) -> bool:
	if tit != "*" and titolo(d) != tit:
		return false
	if sq == "":
		return true
	return squadra_des(camp, f, d).contains(sq)

static func _mazzo(camp: Dictionary, f: String, spec: Dictionary, supply: Array) -> Array:
	var voci: Array = []
	if spec.get("base", false):
		voci.append_array(BASE)
	voci.append_array(spec.get("voci", []))
	var r: Array = []
	for v in voci:
		var presi := 0
		for d in _ordina(supply):
			if presi >= int(v[0]):
				break
			if r.has(d):
				continue
			if _combacia(camp, f, d, v[1], v[2]):
				r.append(d)
				presi += 1
	if spec.get("ogni_unita", false):
		var unita := {}
		for d in r:
			unita[tipo_des(d).get("ped", "")] = true
		for d in _ordina(supply):
			var p: String = tipo_des(d).get("ped", "")
			if p != "" and not unita.has(p):
				unita[p] = true
				r.append(d)
	return r

## 091/092: l'aggiramento che chi ha l'informazione segreta può annunciare dopo il Sergente di plotone
## (tessere e pedine della voce 500 del suo libro, carte messe da parte, Fucilieri B ed Esploratori B nel mazzo)
static func _aggiramento(camp: Dictionary, sc: Dictionary, f: String) -> void:
	var mp: Dictionary = dati()["mappe"]["500G" if f == "de" else "500S"]
	var g := FAZ.find(f)
	var fi := {"g": g, "tessere": [], "pedine": [], "riserva": [], "via": "Bomber" if f == "de" else "Artillery", "ob": 10}
	for t in mp["tessere"]:
		var l := lettera(camp, int(t["n"]), (t["cod"] as String).get_slice("-", 1))
		var cod := "%d-%s" % [t["n"], l]
		if not Motore.D["tessere"].has("st" + cod):
			cod = t["cod"]
		var q := {"id": "st" + cod, "n": t["n"], "cod": cod, "c": t["c"], "r": t["r"], "rot": 0}
		if t.has("ob"):
			q["ob"] = t["ob"]
		if t.has("ct"):
			q["ct"] = [t["ct"][1], t["ct"][0]]
		for k in ["pg", "ps"]:
			for b in t.get(k, []):
				fi["pedine"].append([_ped(camp, f, b), fi["tessere"].size()])
		fi["tessere"].append(q)
	for d in camp["pool"][f]:
		if not sc["riserva"][g].has(d) and not sc["mazzo"][g].has(d):
			fi["riserva"].append(d)
	sc["fianco"] = fi

## scenario finale (151/152): posti di comando delle aree controllate
static func _finale(camp: Dictionary, sc: Dictionary, _indice: Dictionary) -> void:
	var raccolta := "de" if sc["n"] == "151" else "su"
	for g in 2:
		var f: String = FAZ[g]
		var aree: Array = []
		for a in camp["aree"]:
			if camp["aree"][a] == f:
				aree.append(a)
		if not aree.has("ST") and raccolta == f:
			aree.append("ST")
		if aree.is_empty():
			aree.append("HQ_G" if f == "de" else "HQ_S")
		var cps: Array = []
		var tzs: Array = []
		for i in sc["tessere"].size():
			var q: Dictionary = sc["tessere"][i]
			if not aree.has(q.get("area", "")):
				continue
			var ct: Array = q.get("ct", [0, 0]).duplicate()
			if q.get("cp", 0):
				ct[g] = 2
				cps.append(i)
			else:
				ct[g] = maxi(ct[g], 1)
			if q.get("tz", 0):
				tzs.append(i)
			q["ct"] = ct
		if cps.is_empty():
			continue
		var unita := {}
		for d in sc["mazzo"][g] + sc["riserva"][g]:
			var p: String = tipo_des(d).get("ped", "")
			if p != "":
				unita[_ped(camp, f, p)] = true
		var i := 0
		for b in unita:
			var vei: bool = Motore.D["pedine"][b].get("arm", 0) == 1
			var dove: int = tzs[i % tzs.size()] if vei and not tzs.is_empty() else cps[i % cps.size()]
			sc["pedine"].append([b, dove])
			i += 1

static func _testo(sd: Dictionary) -> String:
	return "%s. %s" % [sd["data"].capitalize(), Guida_ST.racconto(sd["n"])]

static func _nota(sd: Dictionary) -> String:
	var r: Array = []
	var rg: Dictionary = sd["regole"]
	for k in rg:
		var s := Guida_ST.regola(k, rg[k])
		if s != "":
			r.append(s)
	return " ".join(r)

# ============================================================================ fase di campagna
## dopo la partita: vittoria, perdite permanenti, potenziamenti. vince = "su" o "de". Restituisce il resoconto.
static func fine_scenario(camp: Dictionary, S: Dictionary, vince: String, rng: RandomNumberGenerator) -> Dictionary:
	var d := dati()
	var n := scenario_n(camp)
	var sd: Dictionary = d["scenari"][n]
	var rep := {"n": n, "titolo": sd["titolo"], "vince": vince, "da": camp["stato"], "righe": [], "perdite": {}, "riserve": {}, "potenziate": {}}
	# 1. vittoria
	var area: String = sd.get("area", "")
	if area != "":
		camp["aree"][area] = vince
		rep["righe"].append("%s controlla ora l'area %s." % [Motore.NOMI_FAZ[vince], d["aree"].get(area, area)])
	var nx: Dictionary = sd.get("next", {})
	var nuovo: String = camp["stato"]
	if nx.has(camp["stato"]):
		nuovo = nx[camp["stato"]][0 if vince == "su" else 1]
	elif nx.has("*"):
		nuovo = nx["*"][0 if vince == "su" else 1]
	# città: edifici danneggiati, gallerie distrutte
	for k in S.get("danni", []):
		camp["citta"][(k as String).get_slice("-", 0)] = (k as String).get_slice("-", 1)
	var sc: Dictionary = S.get("sc_st", {})
	for t in S.get("tun_via", []):
		camp["tun_via"].append(int(sc["tessere"][t]["n"]))
	# gallerie trovate (112, 113, 131, 132): le due tessere con punti obiettivo controllate dai tedeschi
	if sd["regole"].has("gallerie") and vince == "de":
		camp["gallerie"] = []
		for t in S["ct"].size():
			if S["ob"][t] > 0 and S["ct"][t][1] == 2 and camp["gallerie"].size() < 2:
				camp["gallerie"].append(int(sc["tessere"][t]["n"]))
		rep["righe"].append("Gallerie trovate sotto le tessere %s." % ", ".join(camp["gallerie"].map(func(x): return str(x))))
	for g in 2:
		var f: String = FAZ[g]
		var p: Dictionary = S["p"][g]
		# carte sbloccate durante la partita (tessera 701)
		if f == "de":
			for x in S.get("sblocca", []):
				_sblocca(camp, f, x)
		# 2. perdite permanenti
		var pila: Array = p["elim"].map(func(c): return Motore.tipo_di(c)["des"][c & 15])
		var valide: Array = pila.filter(func(x): return classe(x) != "R" and titolo(x) != "Fog of War")
		var quante := 0
		var np := pila.size()
		if np >= 10:
			quante = 3
		elif np >= 5:
			quante = 2
		elif np >= 1:
			quante = 1
		var perm: Array = []
		var mazzo := valide.duplicate()
		for i in quante:
			if mazzo.is_empty():
				break
			var x: String = mazzo.pop_at(rng.randi_range(0, mazzo.size() - 1))
			perm.append(x)
		rep["perdite"][f] = []
		rep["riserve"][f] = []
		for x in perm:
			camp["pool"][f].erase(x)
			camp["rimossi"][f].append(x)
			rep["perdite"][f].append(x)
			if titolo(x) in ["Rifleman", "Scout", "Machine Gunner"]:
				var ris: String = LETTERA[f] + "-R-" + numero(x)
				if camp["integr"][f] != "" and (camp["pool"][f].has(ris) or MotoreStalingrad.carta_des(ris) < 0):
					ris = _riserva_integrata(camp, f, x)
				if ris != "" and MotoreStalingrad.carta_des(ris) >= 0 and not camp["pool"][f].has(ris):
					camp["pool"][f].append(ris)
					rep["riserve"][f].append(ris)
		# carte valide solo per questo scenario, e quelle tolte dal gioco (bombardieri abbattuti, «via a fine partita»)
		var rem = sd["p"][f].get("remove", [])
		if rem is Array:
			for x in rem:
				if (x as String).contains("-"):
					camp["pool"][f].erase(x)
				else:
					for y in camp["pool"][f].duplicate():
						if titolo(y) == x:
							camp["pool"][f].erase(y)
		for c in p.get("rimossi", []):
			var x: String = Motore.tipo_di(c)["des"][c & 15]
			camp["pool"][f].erase(x)
		# diserzione dei romeni (123/124/141/142)
		if S.get("diserzione", false):
			if f == "de":
				for y in camp["pool"][f].duplicate():
					if titolo(y) == "Romanian":
						camp["pool"][f].erase(y)
						camp["rimossi"][f].append(y)
						_sblocca(camp, "su", y.replace("G-", "S-"))
		# 3. potenziamenti
		var in_gioco: Array = []
		for z in ["gioco", "mano", "mazzo", "scarti", "elim"]:
			for c in p[z]:
				var x: String = Motore.tipo_di(c)["des"][c & 15]
				if camp["pool"][f].has(x) and classe(x) in ["S", "L"] and not Motore.tipo_di(c).get("cmd", false) and titolo(x) != "Fog of War":
					var up: String = LETTERA[f] + "-U-" + numero(x)
					if MotoreStalingrad.carta_des(up) >= 0 and not camp["pool"][f].has(up) and not camp["rimossi"][f].has(up):
						in_gioco.append(x)
		var quanti := 2
		if sd["regole"].get("cecchino_mp", "") == FAZ[1 - g] and vince == f:
			quanti += 1      # 022 (021 per i sovietici): un potenziamento in più a chi vince contro il cecchino
		if sd["regole"].get("cecchino_mp", "") == f and vince == f:
			for x in in_gioco:
				if titolo(x) == "Sniper":
					in_gioco.erase(x)
					in_gioco.push_front(x)
					break
		rep["potenziate"][f] = []
		var scelti: Array = []
		var resto := in_gioco.duplicate()
		if sd["regole"].get("cecchino_mp", "") == f and vince == f and not resto.is_empty() and titolo(resto[0]) == "Sniper":
			scelti.append(resto.pop_front())
		while scelti.size() < quanti and not resto.is_empty():
			var x: String = resto.pop_at(rng.randi_range(0, resto.size() - 1))
			if not scelti.has(x):
				scelti.append(x)
		for x in scelti:
			var up: String = LETTERA[f] + "-U-" + numero(x)
			camp["pool"][f].erase(x)
			camp["rimossi"][f].append(x)
			camp["pool"][f].append(up)
			rep["potenziate"][f].append(up)
		camp["pool"][f].sort()
	camp["storia"].append({"n": n, "titolo": sd["titolo"], "vince": vince, "stato": camp["stato"], "round": S["round"], "perdite": [S["p"][0]["elim"].size(), S["p"][1]["elim"].size()]})
	camp["stato"] = nuovo
	camp["gioca"] = ""
	camp.erase("preparato")
	rep["a"] = nuovo
	return rep

static func _riserva_integrata(camp: Dictionary, f: String, x: String) -> String:
	var tit := titolo(x)
	var i: String = camp["integr"][f]
	for k in dati()["tipi"]:
		var t: Dictionary = dati()["tipi"][k]
		if t.get("classe", "") != "R" or t["f"] != f or t.get("titolo", "") != tit or not i.contains(t.get("sq", "-")):
			continue
		for des in t["des"]:
			if not camp["pool"][f].has(des):
				return des
	return ""

## nome leggibile di una carta per i resoconti: «Fucilieri A (G-S-005)»
static func nome_des(des: String) -> String:
	var t := tipo_des(des)
	if t.is_empty():
		return des
	var cl := {"R": " di riserva", "U": " potenziato"}.get(classe(des), "")
	return "%s%s" % [t["nome"], cl]
