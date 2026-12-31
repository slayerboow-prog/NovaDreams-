"""Recorta el inventario municipal (Open Data BCN, CC BY 4.0) a una zona. uso: municipal.py nombre la0 lo0 la1 lo1"""
import json, sys
S=__import__('os').environ.get('TRABAJO','./'); n = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); m = .001
def f(fi, k, ok=lambda q: True):
    L = []
    for q in json.load(open(S+'bcn/'+fi+'.json')):
        q = {a.lower(): b for a, b in q.items()}
        try: la, lo = float(q['latitud']), float(q['longitud'])
        except Exception: continue
        if la0-m < la < la1+m and lo0-m < lo < lo1+m and str(q.get('data_baixa') or '9999').startswith('9999') and ok(q): L.append([la, lo, k(q)])
    return L
D = dict(pasos=f('pasos', lambda q: q['codi_pas'].split('_')[-1]), semaforos=f('semaforos', lambda q: q['codi_semafor'], lambda q: q['codi_semafor'] in ('Col2400', 'Col4000', 'Baculo', 'Col2000', 'Columna')), bancos=f('bancos', lambda q: q.get('descripcio') or ''), pilones=f('pilones', lambda q: q.get('descripcio') or ''), senyals=f('senyals', lambda q: q.get('descripcio') or ''), arbres=f('arbol_zona', lambda q: q.get('cat_nom_cientific') or '')+f('arbol_parc', lambda q: q.get('cat_nom_cientific') or ''), fuente='Open Data BCN, Ajuntament de Barcelona, CC BY 4.0')
import os, math
if not D['bancos'] and not D['semaforos'] and os.path.exists(S+f'osm/{n}_l.json'):      # fuera de Barcelona ciudad no hay inventario: lo que esté en OpenStreetMap, y nada más
    O = json.load(open(S+f'osm/{n}_l.json')); O = O.get('elements', O); T = lambda e: e.get('tags', {})
    no = lambda ok, k: [[e['lat'], e['lon'], k(T(e))] for e in O if e['type'] == 'node' and ok(T(e))]
    D['bancos'] = no(lambda t: t.get('amenity') == 'bench', lambda t: 'osm'); D['pilones'] = no(lambda t: t.get('barrier') == 'bollard', lambda t: 'osm')
    D['semaforos'] = no(lambda t: t.get('highway') == 'traffic_signals' or (t.get('highway') == 'crossing' and t.get('crossing') == 'traffic_signals'), lambda t: 'osm')
    for e in O:      # hileras de árboles: la hilera es dato; el árbol cada 8 m, una estimación
        if T(e).get('natural') != 'tree_row' or 'geometry' not in e: continue
        g = [(q['lat'], q['lon']) for q in e['geometry']]; falta = 0.0
        for (a1, o1), (a2, o2) in zip(g[:-1], g[1:]):
            L = math.hypot((a2-a1)*111200, (o2-o1)*83300); x = falta
            while x <= L and L > 0: D['arbres'].append([a1+(a2-a1)*x/L, o1+(o2-o1)*x/L, T(e).get('species') or T(e).get('genus') or '']); x += 8.0
            falta = x-L
json.dump(D, open(S+f'osm/{n}_municipal.json', 'w')); print(n, {k: len(v) for k, v in D.items() if k != 'fuente'})
