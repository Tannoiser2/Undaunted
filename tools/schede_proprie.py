#!/usr/bin/env python3
"""Schede BOT scritte da noi per le missioni che non ne hanno: la 12 del Nordafrica e le undici «più».
Ogni parte ha un compito (prendere punti, dare la caccia, fuggire...) e ogni soldato lo svolge secondo il suo mestiere.
Si rilancia quando si vuole: toglie le schede «nostre» da dati/bot.json e le riscrive."""
import json, os
os.chdir(os.path.join(os.path.dirname(__file__), ".."))
D = json.load(open("dati/dati.json"))
B = json.load(open("dati/bot.json"))
B["schede"] = [s for s in B["schede"] if not s["n"].startswith("nostra")]

# compito di ogni parte: numero della missione -> (LRDG, Italia)
COMPITI = {12: ("caccia", "caccia"), 101: ("punti", "punti"), 102: ("punti", "punti"), 103: ("punti", "caccia"), 104: ("punti", "punti"),
           105: ("fuga", "sbarra"), 106: ("caccia", "punti"), 107: ("scorta", "sbarra"), 108: ("punti", "caccia"), 109: ("caccia", "convoglio"),
           110: ("punti", "caccia"), 111: ("convoglio", "sbarra")}

def L(fa, **k):
    k["fa"] = fa
    return k
def via(compito, chi="uomo"):
    """le mete di chi si muove"""
    if compito == "punti":
        return [["minacciato", ["valore", "copertura"]], ["nc", ["men_nemici", "valore", "copertura"]], [["minacciato", "nc"], ["men_nemici", "copertura"]]]
    if compito == "fuga" or (compito == "convoglio" and chi == "guida"):
        return [["uscita", []], [["uscita"], ["lontano_nemico", "copertura"]]]
    if compito == "sbarra":
        return [["bersaglio", ["vicino_uscita", "men_amici"]], [["bersaglio"], ["vicino_uscita", "copertura"]]]
    return [["bersaglio", ["men_amici", "copertura"]], [["bersaglio"], ["copertura"]]]
def spara(forte=False):
    r = [L("attacca", per=True, max=7, chi="bers"), L("attacca", per=True, max=6)]
    return r + ([L("attacca", per=True, se="stessa")] if forte else [])
FUOCO = L("attacca")
def muovi(c, se=""):
    return L("muovi", se=se, voci=via(c))
def guida(c, se=""):
    # da qualunque posto: chi sta davanti guida, chi sta in mezzo esplora la strada
    if c == "scorta":
        # chi guida: prima raccoglie l'Esploratore, poi lo porta fuori
        return [L("conduci", se="con_es", voci=[["uscita", []], [["uscita"], ["lontano_nemico", "copertura"]]]), L("conduci", se="senza_es", voci=[["es_mio", []], [["es_mio"], ["copertura"]]]), esplora(c)]
    return [L("conduci", se=se, voci=via(c, "guida")), esplora(c)]
def esplora(c, se=""):
    v = [["ne", ["valore", "men_nemici"]], [["ne"], ["men_nemici", "copertura"]]] if c == "punti" else via("fuga" if c == "scorta" else c, "guida")
    return L("naviga", se=se, voci=v, via=["esplorata", "liscia", "copertura"])
def via_di_qui(l):
    """scende da un relitto e riprende dalla riga dopo"""
    l.append(L("esci", se="danno4", poi=len(l) + 1))
def a_bordo(l, c, lato="sin"):
    if c in ("convoglio", "fuga", "scorta"):
        l.append(L("cambia", se="piedi_o_danno3", lato=lato, raggio=1, poi=len(l) + 1))
    else:
        via_di_qui(l)
def scappa(c):
    return [L("davanti"), L("fuggi")] if c in ("fuga", "convoglio", "scorta") else []

def lrdg(t, c, n):
    l = scappa(c)
    if t == "te": return [L("tira", fino=5, a=L("comanda"), b=L("rinforza", mazzi=["C", "D", "?"] if c == "punti" else ["D", "?", "?"]))]
    if t == "ma": return [L("tira", fino=6, a=L("ispira"), b=L("rinforza", mazzi=["D", "?"])), L("rinforza", mazzi=["?", "?"])]
    if t == "mm": return [L("tira3", fino=4, fino2=7, a=L("ispira"), b=L("comanda"), c=L("rinforza", mazzi=["D", "?"]))]
    if t in ("sm", "se"):
        if c == "punti": l.append(L("controlla"))
        if t == "se": l += [L("demolisci", chi="bers"), L("demolisci")]
        a_bordo(l, c)
        l += guida(c, "sicura" if c == "punti" else "")
        if t == "sm": l.append(L("ricognizione"))
        l += spara() + [muovi(c, "sicura" if c == "punti" else ""), FUOCO]
        return l
    if t in ("sa", "ge", "gu"):
        l.append(L("demolisci"))
        if t == "gu": l.append(L("mina", chi="vei"))
        if t == "ge": l.append(L("ripara", se="danno3"))
        a_bordo(l, c, "cen" if t == "sa" else "sin")
        l += guida(c)
        l.append(L("muovi", se="", voci=[["traguardo", ["men_nemici"]], [["traguardo"], ["men_nemici", "copertura"]]]) if c == "punti" else muovi(c))
        if t == "gu": l.append(L("mina", chi="piedi"))
        return l + [L("attacca", per=True, max=7), FUOCO]
    if t == "gr":
        if c == "punti": l.append(L("controlla"))
        l.append(L("granata"))
        a_bordo(l, c)
        return l + spara() + guida(c) + [muovi(c, "sicura" if c == "punti" else ""), FUOCO]
    if t == "mg":
        l += [L("ripara", se="danno3"), *spara(), L("sopprimi", per=True, max=8)]
        a_bordo(l, c, "des")
        return l + guida(c) + [L("tira", fino=4, a=muovi(c), b=L("sopprimi", per=True)), L("sopprimi", per=True)]
    if t == "mi":
        a_bordo(l, c)
        return l + [L("attacca", per=True, se="stessa"), *spara(), *guida(c), L("ricognizione"), muovi(c), FUOCO]
    if t == "at":
        l += [L("anticarro", per=True, max=8, chi="bers"), L("anticarro", per=True, max=7), L("attacca", per=True, se="stessa")]
        a_bordo(l, c, "cen")
        return l + guida(c) + [L("muovi", se="", voci=[[["vei_nem"], ["copertura"]]]), L("anticarro", per=True), muovi(c)]
    if t == "es":
        if c == "scorta":
            return l + [L("sali", se="a_piedi", posto=2, raggio=2), L("sali", se="a_piedi", posto=1, raggio=2), L("sali", se="a_piedi", posto=0, raggio=2), L("conduci", se="a_bordo", voci=via("fuga")),
                        L("naviga", se="a_bordo", voci=via("fuga"), via=["liscia", "esplorata", "lontano_nemico"]), L("nascondi"), L("muovi", se="a_piedi", voci=via("fuga"))]
        a_bordo(l, c, "des")
        return l + guida(c) + [L("muovi", se="", voci=[["ne", ["valore", "men_nemici"]], [["ne", "bersaglio"], ["da_esplorare", "copertura"]]]) if c == "punti" else muovi(c),
                    L("ricognizione"), *spara(), L("tira", fino=6, a=L("nascondi"), b=FUOCO)]
    if t == "ce":
        a_bordo(l, c, "cen")
        return l + [L("attacca", per=True, max=8, chi="bers"), L("attacca", per=True, max=8), *guida(c), muovi(c), L("tira", fino=4, a=L("nascondi"), b=FUOCO)]

def italia(t, c, n):
    guida_c = "punti" if c == "punti" else c
    l = [L("fuggi")] if c == "convoglio" else []
    carro = n == 12 and t in ("pi", "cr", "cn")
    if carro:
        # il Carro Medio è vuoto: l'equipaggio ci corre dentro
        l.append(L("sali_su", se="a_piedi", v="v_carro", posto={"pi": 0, "cn": 1, "cr": 2}[t], raggio=1, poi=-1))
        l.append(L("muovi", se="a_piedi", voci=[["carro", []], [["carro"], ["copertura"]]]))
    if t == "sp": return [L("tira", fino=5, a=L("comanda"), b=L("rinforza", mazzi=["S", "?", "?"]))]
    if t in ("ca", "cc"): return [L("tira", fino=6, a=L("ispira"), b=L("rinforza", mazzi=["sq", "sq"])), L("rinforza", mazzi=["sq", "?"])]
    if t == "co": return [L("aereo", k="it_aa"), L("aereo", k="it_ar"), L("rinforza", mazzi=["S", "?"])]
    if t == "ar": return [L("sorveglia", mete="uscita" if c in ("sbarra", "convoglio") else "ne"), L("mitraglia", per=True, chi="bers"), L("ricognizione"), L("mitraglia", per=True)]
    if t == "aa": return [L("bomba", su="folla"), L("mitraglia", per=True, chi="bers"), L("mitraglia", per=True)]
    if t == "fu":
        if c == "punti": l.append(L("controlla"))
        l.append(L("attacca", per=True, se="stessa"))
        via_di_qui(l)
        return l + guida(guida_c, "sicura" if c == "punti" else "") + spara() + [muovi(c, "sicura" if c == "punti" else ""), FUOCO]
    if t == "es":
        via_di_qui(l)
        return l + [*guida(guida_c), L("muovi", se="", voci=[["ne", ["valore", "men_nemici"]], [["ne", "bersaglio"], ["da_esplorare", "copertura"]]]) if c == "punti" else muovi(c),
                    L("ricognizione"), *spara(), L("tira", fino=6, a=L("nascondi"), b=FUOCO)]
    if t == "mg":
        l += spara() + [L("sopprimi", per=True, max=8)]
        via_di_qui(l)
        return l + [*guida(guida_c), L("tira", fino=4, a=muovi(c), b=L("sopprimi", per=True)), L("sopprimi", per=True)]
    if t == "at":
        l += [L("anticarro", per=True, max=8, chi="bers"), L("anticarro", per=True, max=7), L("attacca", per=True, se="stessa"), L("ripara", se="danno3")]
        via_di_qui(l)
        return l + guida(guida_c) + [L("muovi", se="a_piedi", voci=[[["vei_nem"], ["copertura"]]]), L("anticarro", per=True), muovi(c, "a_piedi"), L("ripara")]
    if t in ("cr", "me"):
        l += [L("ripara", se="danno3")]
        via_di_qui(l)
        return l + [*guida(guida_c), L("attacca", per=True, se="stessa"), *spara(), muovi(c, "a_piedi"), L("tira", fino=5, a=L("ripara"), b=FUOCO)]
    if t == "pi":
        # dal Carro Medio il pilota può anche controllare
        if c == "punti": l.append(L("controlla"))
        via_di_qui(l)
        return l + [*guida(guida_c, "sicura" if c == "punti" else ""), L("attacca", per=True, se="stessa"), *spara(), muovi(c, "a_piedi"), FUOCO]
    if t == "cn":
        l += [L("anticarro", per=True, chi="bers"), L("anticarro", per=True)]
        via_di_qui(l)
        return l + spara() + [*guida(guida_c), muovi(c, "a_piedi"), FUOCO]
    if t == "mi":
        if c == "punti": l.append(L("controlla"))
        l += [L("attacca", per=True, se="stessa")]
        via_di_qui(l)
        return l + guida(guida_c, "sicura" if c == "punti" else "") + spara() + [muovi(c, "sicura" if c == "punti" else ""), FUOCO]
    if t == "ce":
        l += [L("attacca", per=True, max=8, chi="bers"), L("attacca", per=True, max=8)]
        via_di_qui(l)
        return l + [*guida(guida_c), L("ricognizione"), muovi(c), FUOCO]

fatte = {}
for s in D["scenari"]:
    if s["gioco"] != "africa": continue
    n = 100 + int(s["n"][1:]) if s["n"].startswith("P") else int(s["n"])
    if n not in COMPITI: continue
    for g, f in enumerate(("lr", "it")):
        tipi = set()
        for m in (s["mazzo"], s["riserva"]):
            for k in m[g]: tipi.add((k if isinstance(k, str) else k[0])[3:5])
        for t in sorted(tipi - {"ne"}):
            r = (lrdg if f == "lr" else italia)(t, COMPITI[n][g], n)
            assert r and len(r) <= 12, (n, f, t)
            fatte.setdefault((f, t, json.dumps(r, sort_keys=True)), []).append(n)
for (f, t, r), nn in fatte.items():
    B["schede"].append({"n": "nostra", "tipo": t, "us": [], "ge": [], f: nn, "linee": json.loads(r)})
json.dump(B, open("dati/bot.json", "w"), ensure_ascii=False, indent=0)
print(len(fatte), "schede nostre,", len(B["schede"]), "in tutto")
