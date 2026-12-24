import json,re,glob,os,sys
os.chdir(sys.argv[1])   # cartella che contiene norm/ con il modulo estratto
j=json.load(open(glob.glob('norm/Mods/Workshop/*.json')[0]))
O={o['GUID']:o for o in j['ObjectStates']}
tiles=[o for o in j['ObjectStates'] if o['Name']=='Custom_Tile' and o['Transform']['scaleX']>2.5]
print('rot tessere',{(round(o['Transform']['rotY']),round(o['Transform']['rotZ'])) for o in tiles})
decks={}
for o in j['ObjectStates']:
    if o['Name'] in('Deck','Card','DeckCustom','CardCustom'):
        ids=[c['CardID'] for c in o.get('ContainedObjects') or [o]]
        decks[o['GUID']]=[i%100 for i in ids]
sc=['a96fa1','e622b7','92b063','fbb8fc','f730cb','882edd','649caf','a7f48c','0930a9','126d04','0353e5','c747b7']
UN={'sniper':'cecchino','mortar':'mortaio','gunner':'mitragliere','rifle':'fuciliere','scout':'esploratore'}
out=[]
num=r'(-?[\d.]+)'
for n,g in enumerate(sc,1):
    s=O[g]['LuaScript']
    s=re.sub(r'--[^\n]*','',s)
    var=dict(re.findall(r'(\w+)\s*=\s*getObjectFromGUID\([\'"](\w+)[\'"]\)',s))
    destr=set(re.findall(r'(\w+)\.destruct',s))
    pos={m[0]:tuple(map(float,m[1:])) for m in re.findall(r'(\w+)\.setPositionSmooth\(?\{%s,\s*%s,\s*%s\}'%(num,num,num),s)}
    rot={m[0]:tuple(map(float,m[1:])) for m in re.findall(r'(\w+)\.setRotationSmooth\(?\{%s,\s*%s,\s*%s\}'%(num,num,num),s)}
    def su(v): # faccia superiore visibile?
        r=rot.get(v); 
        if r is None: return None
        return not ((r[0]==180)^(r[2]==180))
    T=[]
    for i in range(1,19):
        v='terraintile%02d'%i
        if v in destr: continue
        assert v in pos,(n,v)
        x,_,z=pos[v]; f=su(v); T.append({'t':i,'l':'B' if f is False else 'A','x':x/5.888,'y':-z/5.888})
    mx=min(t['x'] for t in T); my=min(t['y'] for t in T)
    def dove(x,z):
        X,Y=x/5.888,-z/5.888
        b=min(T,key=lambda t:max(abs(t['x']-X),abs(t['y']-Y))); d=max(abs(b['x']-X),abs(b['y']-Y))
        return b,d
    G={g:v for v,g in var.items()}
    ob=[];un=[]
    for g2,x,y,z in re.findall(r'takeObject\(\{guid\s*=\s*"(\w+)",\s*position\s*=\s*\{%s,\s*%s,\s*%s\}'%(num,num,num),s):
        v=G.get(g2,'?'+g2); b,d=dove(float(x),float(z))
        (ob if v.startswith('Flag') else un).append((v,'%d%s'%(b['t'],b['l']),round(d,2)))
    ct=[];sp=[];ra=[]
    for v in pos:
        if re.match(r'[wb]control',v) or 'square' in v or 'crosshair' in v:
            b,d=dove(pos[v][0],pos[v][2])
            if d>0.6: continue
            (ct if 'control' in v else sp).append((v,'%d%s'%(b['t'],b['l']),su(v),round(d,2)))
    dk={}
    for v,g2 in var.items():
        if g2 not in decks: continue
        tot=len(decks[g2]); 
        if v in destr: continue
        inD=len(re.findall(r'\b%s\.takeObject'%v,s))
        dk[v]=(tot,inD,pos.get(v))
    out.append(dict(n=n,T=T,ob=ob,un=un,ct=ct,sp=sp,dk=dk,mx=mx,my=my))
    print('==',n,' '.join('%d%s(%.1f,%.1f)'%(t['t'],t['l'],t['x']-mx,t['y']-my) for t in T)); print(' ob',ob); print(' un',un); print(' ct',ct); print(' sp',sp)
    print(' dk',{k:(v[0],v[1],None if not v[2] else (round(v[2][0]),round(v[2][2]))) for k,v in dk.items()})
json.dump(out,open('norm/grezzi.json','w'))
