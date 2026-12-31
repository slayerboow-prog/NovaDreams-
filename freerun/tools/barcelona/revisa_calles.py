"""Doble comprobación de las calles de una zona: bordillos propios frente a los oficiales y fachadas sin acera. uso: revisa_calles.py nombre"""
import sys,pickle,numpy as np,shapely
from shapely.geometry import Point,LineString
from shapely.ops import unary_union
d=pickle.load(open('topo/%s.pkl'%sys.argv[1],'rb')); cz,oc=d['cz'],d['oc']; b=cz.boundary; via=unary_union([l.buffer(w/2+7) for l,w,n in d['v']]); C,Sn=d['giro']; CLA,CLO,KX,KY=d['c']
geo=lambda p:(round(CLA-(p[0]*Sn+p[1]*C)/KY,5),round(CLO+(p[0]*C-p[1]*Sn)/KX,5))
P=[l.interpolate(t) for l in d['l'] for t in np.arange(.5,l.length,2)]; P=[p for p in P if via.contains(p) and cz.distance(p)<12]; e=np.array([b.distance(p) for p in P]); print('bordillo oficial junto a calzada: puntos',len(e),'a <0,5 m: %.0f %%'%(100*(e<.5).mean()),'a <1,5 m: %.0f %%'%(100*(e<1.5).mean()))
f=oc.boundary; G=[l.interpolate(t) for l in getattr(f,'geoms',[f]) for t in np.arange(1,l.length,3)]; G=[p for p in G if cz.distance(p)<30]; m=np.array([cz.distance(p) for p in G]); print('fachadas a la calle: puntos',len(m),'con calzada a <0,8 m: %.1f %%'%(100*(m<.8).mean())); mal=[geo((p.x,p.y)) for p,q in zip(G,m) if q<.8]; print('sin acera, ejemplos',mal[::max(1,len(mal)//8)][:8])
s=np.array([q for q in m if .8<=q<14]); print('ancho de acera m: p10 %.1f mediana %.1f p90 %.1f'%tuple(np.percentile(s,[10,50,90])))
lejos=[geo((p.x,p.y)) for p,q in zip(P,e) if q>3]; print('bordillos oficiales no seguidos (>3 m):',len(lejos),lejos[::max(1,len(lejos)//8)][:8])
