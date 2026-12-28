#!/usr/bin/env python3
"""Dati del solitario per missione e per parte guidata dal BOT -> dati/solo.json
m  mazzetti di rinforzo {nome: soldati}      u  «unico»: tiro di dado [[fino a, mazzetto], ...]
p  unità pericolose, dalla più alla meno: "soldati@dove"   (* chiunque, C chi controlla, D chi demolisce)
pre  cambi alla preparazione      posti  veicoli con i posti «davanti» e «dietro»      via  percorso verso la vittoria
Inoltre in dati/bot.json corregge i nomi dei mazzetti di Tenente e Maresciallo."""
import json, os
os.chdir(os.path.join(os.path.dirname(__file__), ".."))
S = {}
def sq(q, t="fu,es,mg"): return ",".join(k + q for k in t.split(","))
ABC = {"A": sq("a"), "B": sq("b"), "C": sq("c")}
AB = {"A": sq("a"), "B": sq("b")}
FE = {"A": sq("a", "fu,es"), "B": sq("b", "fu,es")}
D2 = [[5, "A"], [10, "B"]]; D3 = [[4, "A"], [8, "B"], [10, "S"]]; D4 = [[3, "A"], [6, "B"], [9, "C"], [10, "S"]]
P7 = ["fu@omv", "fu@o", "ce", "mg", "mo", "fu", "es"]
def due(n, **k): S[n] = {"us": dict(k), "ge": dict(k)}
P2 = ["fu@omv", "*@onct", "mg", "fu", "es"]
due("N1", m=FE, p=["fu", "es"], pre={"ob": {"5B": 2}})
S["N2"] = {"us": {"m": FE, "p": P2}, "ge": {"m": {"A": sq("a")}, "p": P2}}
due("N3", m=AB, p=["fu@omv", "fu@onc", "mg", "fu", "es"])
P4 = ["fu@omv", "fu@onc", "ce", "mg", "fu", "es"]
S["N4"] = {"us": {"m": AB, "u": D2, "p": P4, "primario": "17A", "niente": "1B"}, "ge": {"m": AB, "u": D2, "p": P4, "primario": "1B"}}
P5 = ["fu@omv", "*@onct", "ce", "mo", "mg", "fu", "es"]
S["N5"] = {"us": {"m": {**AB, "S": "ce"}, "u": D3, "p": P5}, "ge": {"m": {"A": "fua,mga", "B": "fub,mgb", "S": "ce,mo,esa,esb"}, "u": D3, "p": P5}}
S["N6"] = {"us": {"m": FE, "u": D2, "p": P7}, "ge": {"m": {**AB, "S": "mo,ce"}, "u": D3, "p": P7}}
due("N7", m={**ABC, "S": "mo,ce,pg,csc"}, u=D4, p=P7)
S["N8"] = {"us": {"m": {**ABC, "S": "mo,ce,pg,csc"}, "u": D4, "p": P7, "pre": {"piu": ["fua", "fub", "fuc"]}},
           "ge": {"m": {**ABC, "S": "mo,ce,pg,csc"}, "u": D4, "p": P7, "pre": {"piu": ["mo"], "meno": ["esa"]}}}
due("N9", m={**ABC, "S": "mo,ce"}, u=D3, p=P7)
P10 = ["fu@omv", "fu@o", "mg", "mo", "fu", "es"]
S["N10"] = {"us": {"m": AB, "u": D2, "p": P10}, "ge": {"m": {"A": "fua,mga", "B": "fub,mgb", "S": "csa,csb,mo"}, "u": D3, "p": P10}}
S["N11"] = {"us": {"m": {**ABC, "S": "mo,ce,pg"}, "u": D4, "p": P7}, "ge": {"m": {**ABC, "S": "mo,ce,pg"}, "u": D4, "p": P7, "cima": "es", "cima_una": 1}}
due("N12", m={**ABC, "S": "mo,ce,pg,csc"}, u=D4, p=P7)

def af(n, lr, it): S["A%d" % n] = {"lr": lr, "it": it}
T3 = "cr,pi,cn"; A3 = "fu,es,mg"
tutti = lambda s: {"?": s}
af(1, {"m": tutti("ge,mg,es"), "p": ["fu@omv", "fu@o", "mg", "fu", "es"]}, {"m": tutti(A3), "p": ["ge@omv", "ge@o", "mg", "ge", "es"]})
af(2, {"m": tutti("at,ge,es,ce"), "p": ["fu@omv", "fu@o", "mg", "fu", "cr", "pi", "es"]}, {"m": {"A": A3, "T": "cr,pi"}, "p": ["ge@om", "ge@o", "ce", "at", "ge", "es"]})
af(3, {"m": tutti("sm,se,mg,es,ce"), "p": ["at", "mg", "es"]}, {"m": tutti("es,mg,at"), "p": ["sm", "se", "ce", "mg", "es"]})
af(4, {"m": tutti("sm,se,at,mg,es"), "p": ["C@omv", "C@o", "at", "cn", "pi", "cr", "fu"]}, {"m": {"A": "fu,at", "T": T3}, "p": ["C@omv", "C@o", "at", "mg", "sm", "se", "es"]})
TV = ["v_pilota", "v_pattuglia", "v_cannone", "v_leggero", "v_camionetta"]
af(5, {"m": {"F": "sm,se,ge", "R": "mg,es,ce"}, "p": ["*@retro_vicino", "at", "mg", "fu", "es"], "pre": {"posti": [["lr_sm", "v_pilota", 0], ["lr_es", "v_pilota", 2]]}, "posti": {"v": TV, "se": "sempre"}, "uscite": 1},
      {"m": tutti(A3 + ",at"), "p": ["*@fronte_uscita", "sm", "se", "ge", "ce", "mg", "es"], "pre": {"posti": [["it_es", "v_camionetta", 0], ["it_mg", "v_camionetta", 2], ["it_fu", "v_leggero", 0], ["it_at", "v_leggero", 2]]}, "posti": {"v": TV, "se": "sempre"}})
af(6, {"m": tutti("se,ge,mg,sa,es"), "p": ["fu,pi@o", "fu,pi", "cn", "cr", "mg", "es"]}, {"m": {"A": A3, "T": T3}, "p": ["D@om", "D@o", "D", "mg", "es"]})
af(7, {"m": tutti("sm,at,ge,mg,sa,es"), "p": ["at", "cn", "mg", "fu", "cr", "pi", "es"]}, {"m": {"A": A3 + ",at", "T": T3}, "p": ["es", "sm", "ge", "at", "sa", "mg"]})
af(8, {"m": tutti("sm,se,at,sa,es"), "p": ["fu@omv", "fu@o", "cn", "mg", "fu", "cr", "pi", "es"]}, {"m": {"A": A3, "T": T3}, "p": ["C@omv", "D@om", "sm", "ge", "at", "sa", "mg"]})
af(9, {"m": tutti("se,at,mg,sa,es,ce"), "p": ["cn", "mg", "cr", "fu", "pi", "es"]}, {"m": {"A": A3, "T": T3}, "p": ["D@veicolo_mio", "se", "sa", "at", "ce", "mg", "es"]})
af(10, {"m": {"D": "ge,se,sa", "F": "es,ce", "S": "sm,at,mg"}, "vuoto": "S", "p": ["cn", "mg", "cr", "at", "fu", "pi", "es"], "via": ["11A", "12A", "8A", "16A", "9B", "20B", "15B", "14B", "21B"]},
       {"m": {"A": A3 + ",at", "T": T3}, "p": ["D@om", "D@o", "D", "ce", "mg", "at", "sm", "es"], "posti": {"v": ["v_leggero", "v_camionetta"], "se": "sempre"}})
P11 = {"v": ["v_pilota", "v_cannone", "v_leggero", "v_camionetta"], "se": "sempre"}
af(11, {"m": {"F": "es,se,sm,ge", "S": "at,mg,ce,sa"}, "p": ["cn", "cr", "mg", "at", "fu", "pi", "es"], "via": ["16A", "18A", "20A", "4B", "17A"], "pre": {"posti": [["lr_sm", "v_cannone", 0], ["lr_ce", "v_cannone", 2]]}, "posti": P11},
       {"m": {"A": A3 + ",at", "T": T3}, "p": ["*@fronte_su_uscita", "*@fronte_uscita2", "se", "ge", "sa", "sm", "es", "ce", "mg", "at"], "pre": {"posti": [["it_mg", "v_leggero", 0], ["it_at", "v_leggero", 2]]}, "posti": P11})
AS = [[5, "A"], [10, "S"]]; ISP = "me,ce,mi"
af(201, {"m": tutti("sm,mg,ce,gr,mi,gu"), "p": ["C@onct", "mi", "fu", "me", "mg", "ce", "es"], "solo_c": 1},
        {"m": {"A": A3, "S": ISP}, "u": AS, "p": ["gr", "ce", "mg", "mi", "gu", "sm"], "posti": {"v": ["v_leggero", "v_camionetta"], "se": "guida"}, "guida": {"v_camionetta": "fu", "v_leggero": "mi"}})
af(202, {"m": tutti("sm,ge,mg,gr,mi,gu"), "cima": "gu,ge", "p": ["mg", "at", "mi", "ce", "fu", "me", "es"]},
        {"m": {"A": A3 + ",at", "S": ISP}, "u": AS, "p": ["D@o", "gu", "ge", "gr", "mi", "mg", "sm"], "solo_d": 1})
# il libro elenca per l'Italia il mazzetto A, ma nella 203 la squadra in campo è la T
af(203, {"m": {"F": "sm,mg,mi", "D": "se,gu,ge"}, "u": [[5, "F"], [10, "D"]], "p": ["cn", "ce", "cr", "mi", "me", "pi"], "posti": {"v": TV, "se": "sempre"},
         "pre": {"posti": [["lr_sm", "v_pattuglia", 0], ["lr_ge", "v_pattuglia", 2], ["lr_mi", "v_pilota", 0], ["lr_gu", "v_pilota", 2], ["lr_mg", "v_cannone", 0], ["lr_se", "v_cannone", 2]]},
         "via": {"v_pilota": ["10A", "22A", "9A", "7A", "4B"], "v_pattuglia": ["14B", "16A", "11A", "17A", "4B"], "v_cannone": ["14B", "5A", "6B", "12A", "3A", "20A"]}},
        {"m": {"T": T3, "S": ISP}, "u": [[5, "T"], [10, "S"]], "p": ["D@o", "se", "ge", "gr", "mi", "mg", "sm"], "posti": {"v": ["v_camionetta"], "se": "due"}})
af(204, {"m": {"C": "se,gr,ge", "S": "mg,mi,at"}, "u": [[5, "C"], [10, "S"]], "p": ["pi,mi@onc", "cn", "mi", "ce", "cr", "pi", "me"], "posti": {"v": TV + ["v_carro"], "se": "due"}},
        {"m": {"T": T3, "S": ISP}, "u": [[5, "T"], [10, "S"]], "p": ["D@o", "se", "gr", "ge", "mi", "at", "mg"], "posti": {"v": TV + ["v_carro"], "se": "due"}})
json.dump(S, open("dati/solo.json", "w"), ensure_ascii=False, indent=0)

NOMI = {("te", 5): ["F", "F", "R"], ("te", 11): ["F", "F", "S"], ("ma", 11): ["F", "S"], ("te", 203): ["F", "D", "U"], ("te", 204): ["C", "C", "C"], ("ma", 204): ["C", "C"], ("mm", 204): ["C", "C"]}
B = json.load(open("dati/bot.json"))
def cambia(o, l):
    if isinstance(o, dict):
        if "mazzi" in o: o["mazzi"] = l
        for v in o.values(): cambia(v, l)
    elif isinstance(o, list):
        for v in o: cambia(v, l)
for s in B["schede"]:
    for (t, n), l in NOMI.items():
        if s["tipo"] == t and n in s.get("lr", []) and s["n"] != "nostra":
            assert len(s["lr"]) == 1, s
            cambia(s["linee"], l)
json.dump(B, open("dati/bot.json", "w"), ensure_ascii=False, indent=0)
print(len(S), "missioni")
