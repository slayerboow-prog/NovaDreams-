"""Límite municipal (OpenStreetMap) como contorno de una zona. uso: contorno.py consulta.json salida.json [margen m]"""
import json,sys
from shapely.geometry import LineString,Polygon
from shapely.ops import polygonize,linemerge,unary_union
r=[e for e in json.load(open(sys.argv[1]))['elements'] if e['type']=='relation' and 'bounds' in e][0]
K=(83300.,111200.); L=[LineString([(p['lon']*K[0],p['lat']*K[1]) for p in m['geometry']]) for m in r['members'] if m['role']=='outer' and m.get('geometry')]
g=max(polygonize(unary_union(L)),key=lambda q:q.area); m=float(sys.argv[3]) if len(sys.argv)>3 else 0
h=g.buffer(m).simplify(4); h=Polygon(h.exterior)
json.dump([[y/K[1],x/K[0]] for x,y in h.exterior.coords],open(sys.argv[2],'w')); print('término %.2f km2, con margen %.2f km2, puntos %d'%(g.area/1e6,h.area/1e6,len(h.exterior.coords)),[round(v/k,5) for v,k in zip(h.bounds,K*2)])
