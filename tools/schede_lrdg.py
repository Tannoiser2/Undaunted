# Schede BOT degli LRDG, trascritte dalle carte: aggiunge a dati/bot.json (le altre sono già dentro)
import json
J=json.load(open('dati/bot.json')); S=[x for x in J['schede'] if not x.get('lr')]
def card(n,tipo,sc,*l,ini=0):
    d=dict(n=n,tipo=tipo,us=[],ge=[],lr=sc,linee=list(l))
    if ini: d['ini']=ini
    S.append(d)
def se(c,d): return dict(d,se=c)
def a(max=None,chi=None,fa="attacca",cond=None):
    d={"fa":fa,"per":True}
    if max: d["max"]=max
    if chi: d["chi"]=chi
    if cond: d["se"]=cond
    return d
def mv(cond,*v,fa="muovi",via=None):
    d={"se":cond,"fa":fa,"voci":[list(x) for x in v]}
    if via: d["via"]=via
    return d
def T(n,x,y): return {"fa":"tira","fino":n,"a":x,"b":y}
def esci(c,p): return {"se":c,"fa":"esci","poi":p}
def cam(lato,p,r=1,c="piedi_o_danno3"): return {"se":c,"fa":"cambia","lato":lato,"raggio":r,"poi":p}
def su(v,p,poi): return {"se":"a_piedi","fa":"sali_su","v":v,"posto":p,"raggio":0,"poi":poi}
C={"fa":"controlla"}; R={"fa":"ricognizione"}; N={"fa":"nascondi"}; A={"fa":"attacca"}; ST=a(cond="stessa")
A6=a(6); A8=a(8); S8=a(8,fa="sopprimi"); SX=a(fa="sopprimi"); AT7=a(7,fa="anticarro"); AT=a(fa="anticarro"); RIP={"fa":"ripara"}; R3=se("danno3",RIP)
DS={"fa":"demolisci","chi":"str"}; DV={"fa":"demolisci","chi":"vei"}; D={"fa":"demolisci"}
DAV={"fa":"davanti"}; FU={"fa":"fuggi"}; DAV3=se("strutture3",DAV); FU3=se("strutture3",FU)
VERSO={"fa":"verso","poi":["copertura"]}; GRA={"fa":"granata"}
LL=["esplorata","liscia","lontano_nemico","copertura"]; EE=["esplorata","nemico","esplorata_nemico","copertura"]
def tr(fa,c=""): return mv(c,(["traguardo"],[]),fa=fa,via=["avanti"])
US=[("uscita",[]),(["uscita"],["liscia","lontano_nemico","copertura"])]
def nu(): return mv("no_strada_uscita",*US,fa="naviga",via=["liscia"]+EE)
FF=["men_nemici","men_amici"]
OB=[("ob",FF),(["ob"],FF)]; NC=[("nc",FF),(["nc"],FF)]
NEL=[("ne",["liscia","lontano_nemico","copertura"]),(["ne"],["liscia","lontano_nemico","copertura"])]
VV=mv("",(["vei_nem"],["copertura"])); VU=mv("",(["vei_nem"],["vicino_uscita","copertura"]))
B4=[("4B",[]),(["4B"],[])]
def PS(n,*z): return T(n,{"fa":"rinforza","mazzi":list(z)},{"fa":"comanda"})
def MA(n,*z): return T(n,{"fa":"rinforza","mazzi":list(z)},{"fa":"ispira"})
# comandanti
card("1A","te",[1,2,3,4,6,7,8,9,201,202],PS(4,"?","?","?")); card("RE 1B","te",[203],PS(4,"F","D","X")); card("1B","te",[5],PS(4,"F","F","?")); card("2A","te",[10],PS(4,"D","D","F")); card("2B","te",[11],PS(4,"D","D","?")); card("RE 2A","te",[204],PS(4,"C","C","D"))
card("3A","ma",[1],MA(5,"?","?")); card("3B","ma",[2,3,4,7,8],MA(5,"?","?")); card("4A","ma",[5],MA(5,"F","F")); card("4B","ma",[6],MA(5,"?","?")); card("5A","ma",[9],MA(5,"?","?")); card("5B","ma",[10],MA(5,"D","F")); card("6A","ma",[11],MA(5,"D","?"))
card("RE 3A","ma",[201],MA(4,"?","?")); card("RE 3B","ma",[202],MA(5,"?","?")); card("RE 4A","ma",[203],MA(5,"F","D")); card("RE 4B","ma",[204],MA(5,"C","D"))
def MM(*z): return {"fa":"tira3","a":{"fa":"rinforza","mazzi":list(z)},"b":{"fa":"ispira"},"c":{"fa":"comanda"}}
card("RE 14A","mm",[201,202,203],MM("?","?")); card("RE 14B","mm",[204],MM("C","D"))
# Sergente Maggiore
card("7","sm",[3],C,cam("sin",3),mv("a_bordo+no_ob_vicino",(["ob"],FF+["copertura"]),fa="conduci"),dict(mv("piedi_o_vicino",*OB),scendi=True),R,ST,T(7,N,A))
card("8","sm",[4],C,cam("sin",3),mv("a_bordo+sicura",*NC,fa="conduci"),mv("a_piedi+sicura",*NC),R,ST,T(7,N,A))
card("9","sm",[5],DAV,FU,mv("",*US,fa="conduci"),nu(),DV,R,A)
card("10","sm",[7],mv("",*US,fa="conduci"),cam("sin",3),{"fa":"dopo"},R,ST,T(7,N,A))
card("11","sm",[8],C,cam("sin",4,1,"danno4"),dict(su("v_pilota",0,-1),raggio=1),mv("non_obiettivo",*NC,fa="conduci"),mv("",*NEL,fa="naviga",via=LL),mv("non_obiettivo",("ob",[]),(["nc"],FF)),R,ST,T(7,N,A))
card("12A","sm",[10],R,esci("danno3",3),AT,mv("non_obiettivo",*OB),A)
card("12B","sm",[11],cam("sin",3),tr("conduci"),tr("naviga"),R,tr("muovi"),A)
card("RE 5A","sm",[201],A6,R,su("v_pilota",1,3),mv("",(["nemico"],["copertura"]),fa="naviga"),mv("sicura",("minacciato",["valore","copertura"]),("ob",["vicino_nemico","valore","copertura"])),T(3,N,A))
card("RE 5B","sm",[202],esci("danno3",2),mv("non_obiettivo",*OB,fa="conduci"),mv("non_obiettivo",*OB),R,T(3,N,A))
card("RE 6A","sm",[203],DAV3,FU3,tr("conduci","non_obiettivo"),tr("naviga"),R,T(3,N,A))
# Sergente
card("13","se",[3],C,DV,cam("sin",4),mv("a_bordo+no_ob_vicino",(["ob"],FF+["copertura"]),fa="conduci"),dict(mv("piedi_o_vicino",*OB),scendi=True),A)
card("14","se",[4],C,cam("sin",3),mv("a_bordo+sicura",*NC,fa="conduci"),mv("a_piedi+sicura",*NC),DV,A)
card("15","se",[5],DAV,FU,mv("",*US,fa="conduci"),nu(),DV,A6,S8,A)
Z=[("minacciato",["valore","men_amici"]),("nc",["valore","men_amici"]),("vei_nem",["danneggiato","men_amici"]),(["minacciato","nc","vei_nem"],["men_amici","copertura"])]
card("16","se",[6],C,su("v_pattuglia",0,3),esci("danno3",3),DV,mv("sicura",*Z,fa="conduci"),mv("sicura",*Z),A)
card("17","se",[8],C,DS,cam("sin",4,1,"danno4"),mv("non_obiettivo",*NC,fa="conduci"),mv("non_obiettivo",("ob",[]),(["nc"],FF)),DV,A)
card("18A","se",[9],DV,VU,A)
OT=[("ob",FF+["copertura"]),(["traguardo"],[])]
card("18B","se",[10],DS,cam("sin",3,1,"danno4"),mv("non_obiettivo",*OT,fa="conduci"),mv("non_obiettivo",*OT),DV,A)
card("19A","se",[11],DS,cam("sin",5),tr("naviga"),tr("muovi"),DV,A)
card("RE 7A","se",[203],DAV3,FU3,DS,DV,AT7,tr("naviga"),A)
card("RE 7B","se",[204],DS,C,mv("a_piedi",("ob",["men_amici","men_nemici","valore","copertura"]),(["ob"],["men_amici","copertura"])),DV,A)
# anticarro
card("20A","at",[2],AT7,ST,mv("",("geniere",[]),(["geniere"],["copertura"])),mv("",("vei_nem",[]),(["vei_nem"],["copertura"])),AT)
card("20B","at",[4],cam("cen",2),mv("",*NEL,fa="naviga",via=EE),AT7,ST,AT)
B3=mv("",("4B!",[]),("16B!",[]),("17A!",[]),fa="naviga",via=["vicino:4B"])
card("21A","at",[7],esci("danno4",2),B3,AT7,ST,AT); card("21B","at",[8],AT7,ST,esci("danno3",3),VV,AT)
card("22A","at",[9],AT7,ST,VU,AT); card("22B","at",[10],tr("naviga"),AT7,ST,esci("danno4",4),VV,AT)
card("23A","at",[11],cam("des",3),tr("naviga"),AT7,ST,tr("muovi"),AT); card("RE 8A","at",[204],mv("",*NEL,fa="naviga",via=EE),AT7,ST,AT)
# Geniere
card("24A","ge",[1,2],D,mv("non_obiettivo",("ob",["valore","men_amici","copertura"]),(["ob"],["lontano_nemico","copertura"])),A)
VD=("vei_nem",["danneggiato","men_amici"])
card("24B","ge",[6],DV,su("v_pattuglia",1,2),mv("",VD,(["vei_nem"],["lontano_nemico","copertura"]),fa="naviga",via=LL),mv("sicura",("minacciato",[]),VD,(["minacciato","vei_nem"],["lontano_nemico","copertura"])),A)
card("25","ge",[5],DAV,FU,mv("",*US,fa="conduci"),nu(),DV,R3,A6,RIP,A)
card("26A","ge",[7],DS,mv("",*B4,fa="conduci"),mv("a_piedi",*B4),DV,{"fa":"dopo"},R3,A,ini=8)
card("26B","ge",[11],DS,R3,tr("conduci"),tr("naviga"),cam("sin",0,1,"a_piedi"),tr("muovi"),DV,A,ini=8)
card("27","ge",[10],DS,mv("",("ob",["men_amici","men_nemici"])),tr("naviga"),R3,tr("conduci"),mv("non_obiettivo",*OB),se("a_bordo",RIP),DV,A,ini=8)
TA=T(5,A,RIP); OBL=[("ob",[]),(["ob"],["liscia","copertura"])]
card("RE 9A","ge",[202],DS,esci("danno3",3),mv("no_strada",*OBL,fa="naviga",via=LL),mv("non_obiettivo",("ob",[]),(["ob"],["copertura","lontano_nemico"])),DV,TA)
card("RE 9B","ge",[203],DAV3,FU3,DS,R3,S8,tr("naviga"),TA)
card("RE 10A","ge",[204],DS,mv("a_piedi",("ob",["copertura"]),(["ob"],["copertura"])),S8,TA)
# Mitragliere
MG=[A6,S8,T(5,VERSO,SX)]
card("28A","mg",[1,6,9],*MG); card("28B","mg",[3],mv("",*NEL,fa="naviga",via=LL),cam("sin",2),*MG)
card("29A","mg",[4],cam("des",2),AT7,*MG); card("29B","mg",[5],DAV,FU,nu(),A6,S8,R3,T(5,SX,RIP))
card("30A","mg",[7],AT7,A6,S8,R3,T(5,AT,SX)); card("30B","mg",[10],A6,R3,S8,tr("naviga"),{"fa":"tira3","fino":4,"fino2":7,"a":VERSO,"b":SX,"c":RIP})
card("31A","mg",[11],{"se":"a_piedi","fa":"sali","posto":2,"raggio":1},R3,tr("naviga"),A6,S8,T(5,SX,RIP))
card("RE 11A","mg",[201],*MG); card("RE 11B","mg",[202],R3,AT7,A6,S8,T(5,AT,SX)); card("RE 12A","mg",[203],DAV3,FU3,R3,tr("conduci"),tr("naviga"),A6,S8,T(5,AT,SX)); card("RE 12B","mg",[204],R3,mv("",*NEL,fa="naviga",via=EE),A6,S8,T(5,AT,SX))
# Sabotatore
card("32A","sa",[6],DV,mv("sicura",("minacciato",["valore","copertura"]),VD,(["minacciato","vei_nem"],["copertura"])),A)
card("32B","sa",[7],DS,B3,DV,A)
card("33A","sa",[8],DS,mv("sicura",("struttura",[]),("minacciato",["valore","copertura"]),(["struttura","minacciato"],["copertura"])),DV,A)
card("33B","sa",[9],DV,VU,A)
card("34A","sa",[10],DS,esci("danno4",2),mv("",("ob",["men_amici","men_nemici"])),SX,mv("a_piedi",(["ob"],["copertura","men_nemici"])),DV,A)
card("34B","sa",[11],DS,cam("des",3),mv("",("blocco",[])),S8,mv("",(["blocco"],["copertura"])),DV,A)
# Esploratore
GE=["nemico","esplorata_nemico","vicino_fuc"]
for n,sc,v in (("35A",[1],GE),("35B",[2],["valore"])): card(n,"es",sc,R,mv("non_obiettivo",("ne",v),(["ne"],["esplorata"]+GE+["copertura"]),via=["esplorata"]+GE+["copertura"]),ST,T(7,N,A))
card("36","es",[3],R,cam("sin",3),mv("",*NEL,fa="naviga",via=LL),mv("a_piedi",("ne",["men_nemici"]),NEL[1],via=LL),ST,T(7,N,A))
card("37","es",[4],R,cam("cen",3),mv("",*NEL,fa="naviga",via=EE),mv("a_piedi",*NEL,via=EE),ST,T(7,N,A))
card("38","es",[5],DAV,FU,mv("a_piedi",*US,via=["esplorata","liscia"]),R,nu(),A6,N)
card("39A","es",[6],R,su("v_pattuglia",2,3),esci("danno3",4),S8,ST,T(7,N,A))
card("39B","es",[8],R,mv("",("ne",["valore"]),NEL[1],fa="naviga",via=LL),esci("danno3",3),mv("a_piedi",("ne",["valore"]),NEL[1],via=LL),ST,T(7,N,A))
card("40","es",[7],FU,cam("sin",2,2),mv("piedi_o_danno3",*B4,via=["esplorata"]),mv("",*B4,fa="conduci"),R,ST,T(7,N,A))
card("41A","es",[9],R,mv("",("vei_nem",["vicino_uscita"]),(["vei_nem"],["esplorata","esplorata_nemico","copertura"]),via=EE),a(None,"vei",cond="stessa"),T(7,N,A))
card("41B","es",[10],R,esci("danno4",3),mv("non_obiettivo",*OT,fa="conduci"),mv("a_piedi+non_obiettivo",("ne",["men_nemici","copertura"]),(["ne"],[]),via=["avanti"]),ST,T(7,N,A))
card("42","es",[11],R,cam("sin",3,2,"danno4"),tr("conduci"),tr("naviga"),mv("a_piedi",("uscita",[]),(["traguardo"],[]),via=["avanti"]),ST,T(7,N,A))
# Cecchino
VO=mv("a_piedi",(["ob"],["copertura","vicino_nemico"])); MO=mv("non_obiettivo",("ob",["copertura"]))
card("43A","ce",[2,8],A8,MO,T(5,N,VO)); card("43B","ce",[3],cam("sin",3),A8,se("a_bordo",T(5,N,A)),mv("a_piedi",("ob",["lontano_nemico"])),T(5,N,VO))
card("44A","ce",[5],DAV,FU,a(6,fa="anticarro"),A8,nu(),N); card("44B","ce",[9],A8,VU,N,A)
card("45A","ce",[10],esci("danno4",2),mv("non_obiettivo",*OT,fa="conduci"),A8,mv("",("ob",["copertura"])),T(5,N,VO)); card("45B","ce",[11],cam("des",3),tr("naviga"),AT7,A8,mv("",(["uscita"],["copertura"])),T(5,N,a()))
card("RE 13A","ce",[201],A8,mv("non_obiettivo",("ob",["vicino_nemico","valore","copertura"])),T(5,N,A))
# Granatiere, Guastatore, Mitragliere d'Assalto
card("RE 15A","gr",[201],GRA,su("v_pattuglia",2,2),S8,A)
card("RE 15B","gr",[202],esci("danno3",2),mv("non_obiettivo",*OBL,fa="conduci"),mv("non_obiettivo",("ob",[]),(["ob"],["copertura","lontano_nemico"])),GRA,A)
card("RE 16A","gr",[204],C,mv("a_piedi",("ob",["copertura"]),(["ob"],["copertura"])),mv("",("nc",["men_amici","men_nemici","valore","copertura"]),(["nc"],["copertura"]),fa="conduci"),GRA,A)
card("RE 19A","gu",[201],DV,ST,{"fa":"mina","chi":"vei"},{"fa":"mina","chi":"nemico"},A6,mv("",(["nemico"],[])),A)
card("RE 19B","gu",[203],DAV3,FU3,DS,{"fa":"smina"},DV,ST,tr("naviga"),A)
card("RE 20","gu",[202],DS,mv("",("ob",[])),{"fa":"smina"},DV,ST,esci("danno3",7),S8,a(6,"dem"),mv("a_piedi",("ob",[]),(["ob"],["copertura","lontano_nemico"])),A)
card("RE 17A","mi",[201],a(cond="contr_ob_nemico"),A6,R,mv("sicura",("minacciato",["valore","copertura"]),("ob",["vicino_nemico","valore","copertura"]),(["nemico"],["da_esplorare"])),A)
card("RE 17B","mi",[202],a(cond="contr_ob_nemico"),esci("danno3",3),mv("no_strada",*OBL,fa="naviga",via=["copertura"]),R,A)
card("RE 18A","mi",[203],DAV3,FU3,tr("conduci","non_obiettivo"),ST,tr("naviga"),R,A)
card("RE 18B","mi",[204],ST,AT7,R,mv("a_piedi",("ne",["valore","copertura"]),(["ne"],["copertura","liscia"])),A)
json.dump({"schede":S},open('dati/bot.json','w'),ensure_ascii=False,indent=0)
d=json.load(open('dati/dati.json'))
for s in d['scenari']:
  if s['id'][0]!='A' or not s['n'].isdigit() or s['n']=='12': continue
  tt=set()
  for m in (s['mazzo'],s['riserva']):
    for q in (m[0] if isinstance(m,list) else m['lr']): tt.add((q if isinstance(q,str) else q[0])[3:])
  n=int(s['n']); k={t:sum(x['tipo']==t and n in x.get('lr',[]) for x in S) for t in tt-{'ne'}}
  print(s['id'],{t:v for t,v in k.items() if v!=1})
print(len(S))
