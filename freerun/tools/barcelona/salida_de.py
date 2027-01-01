"""Punto de salida sobre una calle tranquila cercana. uso: salida_de.py zona lat lon -> la,lo,la,lo"""
import json,sys,math
S='/tmp/claude-0/s/230363906054/scratchpad/osm/'; z,la,lo=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); k=87700
E=json.load(open(S+z+'_l.json'))['elements']; N={e['id']:(e['lat'],e['lon']) for e in E if e['type']=='node'}; b=None
for e in E:
    t=e.get('tags',{})
    if e['type']!='way' or t.get('highway') not in('pedestrian','residential','living_street','footway') or t.get('area')=='yes': continue
    g=[(p['lat'],p['lon']) for p in e['geometry']] if e.get('geometry') else [N[n] for n in e.get('nodes',[]) if n in N]
    for i in range(len(g)-1):
        d=math.hypot((g[i][0]-la)*111200,(g[i][1]-lo)*k); l=math.hypot((g[i][0]-g[i+1][0])*111200,(g[i][1]-g[i+1][1])*k)
        if l>15 and (b is None or d<b[0]): b=(d,g[i],g[i+1],t.get('name'),t['highway'])
d,p,q,n,h=b; l=math.hypot((p[0]-q[0])*111200,(p[1]-q[1])*k); m=6/l; u=(p[0]+(q[0]-p[0])*m,p[1]+(q[1]-p[1])*m)
print('%.5f,%.5f,%.5f,%.5f'%(u+q)); print(n,h,round(d),file=sys.stderr)
