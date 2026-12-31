"""Cuenta lo que se puede tocar (choques) en dos generaciones de la misma zona, por altura sobre la calle. uso: agarres.py salida_a salida_b"""
import json,glob,sys,collections
for z in sys.argv[1:]:
    C=collections.Counter(); 
    for f in glob.glob('/tmp/claude-0/s/230363906054/scratchpad/%s/s_*.json'%z):
        j=json.load(open(f))
        for c in j['cajas']:
            if c[2]>-3: C[c[0]]+=1; C['~ techo/azotea' if c[2]>16 else '~ fachada' if c[2]>3 else '~ calle']+=1
        C['convexos']+=len(j['convexos'])
        for n,l in j['piezas'].items():
            if n in('mesa','jardinera','banco','sombrilla','clima','silla'): C['pieza '+n]+=len(l)
    print(z,dict(sorted(C.items())))
    m=json.load(open('/tmp/claude-0/s/230363906054/scratchpad/%s/distrito.json'%z)); e={}
    [e.update(v) for v in m.values() if isinstance(v,dict)]; print('  ',{k:e.get(k,0) for k in('casetas de escalera','chimeneas','tendederos','balcones','balcones corridos','ventanas','barras de obra','tablones al vacío','franjas de escalada','farolas de pie')})
