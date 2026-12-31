import json,math,os
S=__import__('os').environ.get('TRABAJO','./'); F='assets/barcelona/'
ID=dict(centro='casc',sagrada_f='sagrada2',eix='eix',arc='arc2',mj='mj',fabra='fabra2',ripollet='ripollet',cerdanyola='cerdanyola',montcada='montcada')
C={"Museu d'Art Contemporani de Barcelona":"El MACBA","Centre de Cultura Contemporània de Barcelona":"El CCCB","Església de Sant Agustí Nou":"Sant Agustí Nou","Escoles de la Sagrada Família":"Escoles de Gaudí","Edifici de la Unión y el Fénix Español":"La Unión y el Fénix","Església de la Mare de Déu del Roser":"El Roser"}
def lee(n):
    p=S+n+'.json'; return json.load(open(p)) if os.path.exists(p) and os.path.getsize(p) else []
def junta(n,cam):
    v=json.load(open(F+n+'.json')); d={}
    for i,z in ID.items(): d[i]=cam(z)
    d['forum']=v['forum']; print(n,{k:len(x) for k,x in d.items()})
    open(F+n+'.json','w').write('{\n'+',\n'.join('%s: %s'%(json.dumps(k),json.dumps(x,ensure_ascii=False)) for k,x in d.items())+'\n}\n')
nom=lambda e:e[:4]+[C.get(e[4],e[4])]
junta('bocas',lambda z:[e[:4] for e in lee('boca_'+z)])
def tap(z):
    l=[nom(e) for e in lee('tap_'+z)]; bo=lee('boca_'+z)
    for e in map(nom,lee('to_'+z)):
        if len(l)<12 and all(math.dist(e[:3],q[:3])>=22 for q in l) and all(math.dist(e[:3],q[:3])>=14 for q in bo): l.append(e)
    return l
junta('tapiados',tap)
def bot(z):
    l=lee('bo_'+z); alt=lambda e:e[1]-(e[5][1] if len(e[5]) else e[1])
    if l:
        k=max(range(len(l)),key=lambda i:alt(l[i])); o=[i for i,e in enumerate(l) if e[4]==3]
        if o and o[0]!=k: l[o[0]][4],l[k][4]=l[k][4],3
    return l
def bot2(z):      # el cofre tapado de Sagrada Família, fuera
    l=bot(z); return [e for e in l if not(z=='sagrada2' and abs(e[0]+106.78)<.05)]
junta('botines',bot2)
