import lupa,json,re
import sys
R=sys.argv[1]
s=open(R+'/global.lua').read()
i=s.index('eCardsB ='); j=s.index('function onSave()')
L=lupa.LuaRuntime(); L.execute(s[i:j])
def conv(t,n=None):
    if lupa.lua_type(t)!='table': return t
    ks=list(t.keys())
    if not ks: return []
    if all(isinstance(k,int) for k in ks): 
        return [conv(t[k]) for k in range(1,max(ks)+1)]
    return {k:conv(v) for k,v in t.items()}
out={}
for m in re.findall(r'(ScenarioDefinition\w+) =',s): out[m[18:]]=conv(L.globals()[m])
json.dump(out,open(R+'/scen.json','w'),indent=0)
for k,v in out.items():
    print(k,v[0],v[1],'|',v[2],'|',v[3],'| mine',v[4],'|',v[5:8],'veh',v[11:13], [t[7] for t in v[8] if t and len(t)>7 and t[7]])
