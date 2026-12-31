"""Recorta el inventario municipal (Open Data BCN, CC BY 4.0) a una zona. uso: municipal.py nombre la0 lo0 la1 lo1"""
import json, sys
S = '/tmp/claude-0/s/230363906054/scratchpad/'; n = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); m = .001
def f(fi, k, ok=lambda q: True):
    L = []
    for q in json.load(open(S+'bcn/'+fi+'.json')):
        q = {a.lower(): b for a, b in q.items()}
        try: la, lo = float(q['latitud']), float(q['longitud'])
        except Exception: continue
        if la0-m < la < la1+m and lo0-m < lo < lo1+m and str(q.get('data_baixa') or '9999').startswith('9999') and ok(q): L.append([la, lo, k(q)])
    return L
D = dict(pasos=f('pasos', lambda q: q['codi_pas'].split('_')[-1]), semaforos=f('semaforos', lambda q: q['codi_semafor'], lambda q: q['codi_semafor'] in ('Col2400', 'Col4000', 'Baculo', 'Col2000', 'Columna')), bancos=f('bancos', lambda q: q.get('descripcio') or ''), pilones=f('pilones', lambda q: q.get('descripcio') or ''), senyals=f('senyals', lambda q: q.get('descripcio') or ''), arbres=f('arbol_zona', lambda q: q.get('cat_nom_cientific') or '')+f('arbol_parc', lambda q: q.get('cat_nom_cientific') or ''), fuente='Open Data BCN, Ajuntament de Barcelona, CC BY 4.0')
json.dump(D, open(S+f'osm/{n}_municipal.json', 'w')); print(n, {k: len(v) for k, v in D.items() if k != 'fuente'})
