"""Calles de verdad (barrios con tráfico): calzada con sus carriles y anchura reales, bordillos redondeados en los cruces, medianas e islas, carril bus y bici,
flechas, líneas de parada y pasos de peatones del tipo que hay en cada sitio (dos filas de tacos o cebra).
Datos: OpenStreetMap (ODbL) e inventario municipal de pasos, semáforos y bancos (Open Data BCN, CC BY 4.0)."""
import math, json, os, collections, numpy as np, shapely
from shapely.geometry import LineString, Point, Polygon, MultiPolygon, box
from shapely.ops import unary_union, polygonize
from shapely.strtree import STRtree
from shapely.prepared import prep
CLASE = {'motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'residential', 'unclassified', 'primary_link', 'secondary_link', 'tertiary_link', 'service', 'busway', 'living_street'}
ANCHO = {'primary': 12.0, 'secondary': 9.5, 'tertiary': 8.0, 'residential': 5.5, 'unclassified': 5.5, 'living_street': 4.5, 'service': 3.6}
LETRA = {'B': ['110', '101', '110', '101', '110'], 'U': ['101', '101', '101', '101', '111'], 'S': ['111', '100', '111', '001', '111'], 'T': ['111', '010', '010', '010', '010'], 'A': ['010', '101', '111', '101', '101'], 'X': ['101', '101', '010', '101', '101'], 'I': ['1', '1', '1', '1', '1']}
def num(x):
    try: return float(str(x).replace('m', '').replace(',', '.').split(';')[0])
    except Exception: return None
def perp(d): return np.array([-d[1], d[0]])
class Vials:
    def __init__(s, A):
        s.A = A; E, xz, plano = A.E, A.xz, A.plano; s.est = collections.Counter(); s.vias = []; s.ped = []; s.bici = []; s.cruces = []; islas = []
        for e in E:
            t = e.get('tags', {}); h = t.get('highway')
            if e['type'] == 'way' and h and len(e.get('geometry', [])) > 1 and t.get('area') != 'yes' and 'tunnel' not in t and (num(t.get('layer')) or 0) >= 0:
                l = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']]))
                if l.is_empty or not l.intersects(A.zona.buffer(20)): continue
                if h in CLASE and t.get('surface', 'asphalt') in ('asphalt', 'concrete', 'paved') and t.get('service') not in ('driveway', 'parking_aisle') and t.get('access') not in ('private', 'no'):
                    n = int(num(t.get('lanes')) or (2 if t.get('oneway') != 'yes' and h != 'service' else 1)); w = num(t.get('width'))
                    if not w or w < n*2.4: w = max(n*3.05+.6, ANCHO.get(h, 5.0) if 'lanes' not in t else 0)
                    s.vias.append(dict(l=l, w=w, n=n, uno=t.get('oneway') in ('yes', '1', 'true'), bus=(t.get('psv:lanes') or t.get('bus:lanes') or '').split('|'), gira=(t.get('turn:lanes') or '').split('|'), nom=t.get('name', ''), h=h, id=e['id'], nodos=e.get('nodes', [])))
                elif h in ('living_street', 'pedestrian'): s.ped.append((l, t.get('name', '')))
                elif h == 'cycleway': s.bici.append((l, num(t.get('width')) or (1.7 if t.get('oneway') == 'yes' else 2.5), t))
                elif h == 'footway' and t.get('footway') == 'crossing': s.cruces.append((l, t))
            if t.get('area:highway') == 'traffic_island' or t.get('landuse') == 'traffic_island' or t.get('leisure') == 'garden' or t.get('landuse') == 'grass' or t.get('amenity') == 'fountain' or t.get('natural') == 'water':
                for p in A.polys(e): islas.append((xz(p).buffer(0), 'agua' if t.get('amenity') == 'fountain' or t.get('natural') == 'water' else 'isla'))
        if __import__('os').environ.get('CARACTER') == 'costa': s.ensancha()
        U = unary_union([v['l'].buffer(v['w']/2, cap_style='round', join_style='round') for v in s.vias]) if s.vias else Polygon()
        # esquinas: el bordillo dobla en curva; las medianas largas se respetan
        re = [p for p in A.piezas(U.buffer(6.0).buffer(-6.0).difference(U), .2) if p.area < 90]
        U = unary_union([U]+[p.buffer(.02) for p in re]).buffer(.3).buffer(-.3)
        s.islas = [p for p, k in islas if p.area > 2 and p.intersection(U).area > .35*p.area]; s.agua = [p for p, k in islas if k == 'agua' and p.area > 2]
        rot = [p for p in s.agua if p.area > 60 and p.intersection(U.buffer(4)).area > .3*p.area]      # fuente en medio de la rotonda: anillo de césped y bordillo alrededor
        s.rot = []
        for p in rot:
            c = np.array(p.centroid.coords[0]); r = math.sqrt(p.area/math.pi)
            if any(math.dist(c, o[0]) < 12 for o in s.rot): continue
            s.rot.append((c, r)); s.islas.append(Point(c).buffer(r+3.4))
        U = U.difference(unary_union([p.buffer(.05) for p in s.islas])) if s.islas else U
        if os.environ.get('BORD'): U = s.bordillos(U, json.load(open(os.environ['BORD'])))
        s.calz = unary_union([p for p in A.piezas(U, 6)]).intersection(A.libre); s.huecos = [Polygon(r) for p in A.piezas(s.calz) for r in p.interiors if Polygon(r).area < 1.5]
        if s.huecos: s.calz = s.calz.union(unary_union(s.huecos))
        s.P = prep(s.calz); s.P1 = prep(s.calz.buffer(-.12)); print('calles: vías', len(s.vias), 'calzada m2', round(s.calz.area), 'islas', len(s.islas), 'rotondas con fuente', [(q[0].round().tolist(), round(q[1], 1)) for q in s.rot], 'bici', len(s.bici), 'cruces', len(s.cruces))
    def bordillos(s, U, L):
        """Calzada sobre los bordillos reales (ICGC). Se parte la calle en celdas con los bordillos, los edificios y cortes a través de cada vía;
        la celda por la que pasa una vía y que cierra bien es calzada entera; donde no hay bordillo dibujado (calle a un nivel) queda la anchura de OSM."""
        A = s.A; Z = A.zona.buffer(8, join_style='mitre'); ls = [A.xz(LineString([A.plano(*p) for p in l])) for l in L]; ls = [l for l in ls if l.intersects(Z)]; s.lineas = ls
        muros = unary_union([shapely.set_precision(l, .02) for l in ls]+[A.OCB.boundary]); tb = STRtree(ls); cor = []
        dur = shapely.STRtree(list(getattr(muros, 'geoms', [muros])))
        def rayo(m, n, mx=26.0):
            r = LineString([m, m+n*mx]); best = None
            for i in dur.query(r, predicate='intersects'):
                g = r.intersection(dur.geometries[i])
                if not g.is_empty: d = Point(m).distance(g); best = d if best is None or d < best else best
            return best
        CO = []; oc = A.OCB.boundary; shapely.prepare(oc); shapely.prepare(A.OCB)
        for v in s.vias:
            l = v['l']; k = max(1, int(l.length/9)); des = []
            for i in range(k):
                t = l.length*(i+.5)/k; a, b = (np.array(l.interpolate(min(max(t+o, 0), l.length)).coords[0]) for o in (-.8, .8)); d = (b-a)/max(math.dist(a, b), 1e-6); n = perp(d); m = (a+b)/2; r0, r1 = rayo(m, n), rayo(m, -n)
                if r0 is not None and r1 is not None: cor.append(LineString([m+n*(r0+.03), m-n*(r1+.03)])); des.append((t, r0, r1, m, n)); q0, q1 = (A.OCB.distance(Point(m+n*o)) < .15 for o in (r0, -r1)); CO.append((m, r0+r1, q0, q1))
            v['cortes'] = des
        caras = list(polygonize(unary_union([muros, Z.exterior]+cor))); ta = STRtree([v['l'] for v in s.vias]); si = []; buenas = malas = 0; T0 = []
        U = U.intersection(Z); tc = STRtree([Point(c[0]) for c in CO]); acera = 0
        for f in caras:
            f = f.difference(A.OCB) if f.intersects(A.OCB) else f
            if f.is_empty or f.area < .3: continue
            pasa = sum(s.vias[i]['l'].intersection(f).length for i in ta.query(f)); u = U.intersection(f).area
            if pasa < .6: T0.append(f); continue
            fach = f.boundary.intersection(A.OCB.intersection(box(*f.buffer(1).bounds)).buffer(.12)).length if f.distance(A.OCB) < .1 else 0.0
            if fach > 1.5 and f.area <= u*3.2+30:       # sin bordillo dibujado a un lado: la acera sale del ancho de la calle entre fachadas (5+10+5 m en una calle tipo del Eixample)
                c = [CO[i] for i in tc.query(f.buffer(9))]
                if c:
                    W = float(np.median([q[1] for q in c])); dos = np.mean([q[2] and q[3] for q in c]) > .5; a = float(np.clip(W*(.25 if dos else .38), .9, 5.0)); a = min(a, max(.9, 1.7 if W < 15 else W*.2)) if os.environ.get('CARACTER') == 'costa' else a; g = f.difference(A.OCB.intersection(box(*f.buffer(a+1).bounds)).buffer(a, join_style='mitre')); si.append(g); acera += g.area; continue
            if f.area <= u*2.1+12: si.append(f); buenas += f.area
            else: si.append(U.intersection(f)); malas += u
        R = unary_union([shapely.make_valid(p).buffer(.03) for p in si]).buffer(-.03).buffer(.9).buffer(-1.8).buffer(.9)
        # motas de acera encerradas en la calzada por un corte, y calzada suelta sin vía
        R = unary_union([p for p in A.piezas(R, 8)]); s.est['m2 de calzada con bordillo oficial'] += int(buenas); s.est['m2 de calzada sin bordillo (OSM)'] += int(malas); s.est['m2 de calzada con acera deducida del ancho de la calle'] += int(acera); print('bordillos reales: calzada con bordillo', int(buenas), 'm2, por ancho de calle', int(acera), ', sin él', int(malas), 'trazos', len(ls))
        # cada vía se centra entre sus bordillos para que las líneas de carril caigan bien
        for v in s.vias:
            D = [q for q in v['cortes'] if q[1]+q[2] < 24]
            if len(D) < 2 or v['h'] == 'service': continue
            an, of = np.array([q[1]+q[2] for q in D]), np.array([(q[1]-q[2])/2 for q in D])
            if np.std(an) > 2.2 or np.std(of) > 1.3: continue
            w, o = float(np.median(an)), float(np.median(of)); x = LineString([D[len(D)//2][3]+D[len(D)//2][4]*D[len(D)//2][1], D[len(D)//2][3]-D[len(D)//2][4]*D[len(D)//2][2]])
            if any(s.vias[i] is not v and s.vias[i]['l'].intersects(x) for i in ta.query(x)) or abs(o) > 4: continue
            c = np.array(v['l'].coords); g = np.gradient(c, axis=0); g /= np.maximum(np.linalg.norm(g, axis=1), 1e-6)[:, None]; v['l'] = LineString(c+np.c_[-g[:, 1], g[:, 0]]*o); v['w'] = min(w, v['n']*3.5); s.est['vías centradas entre sus bordillos'] += 1
        return R
    # --- pintura
    def poli(s, P, mat='blanco', col=(.86, .86, .83), alza=.012):
        """Polígono pintado sobre la calzada (o la acera), pegado al terreno."""
        A = s.A; c = np.mean(P, 0); base = -.13 if s.P.contains(Point(c)) else 0.0; vs = [(float(q[0]), float(A.suelo(*q))+base+alza, float(q[1])) for q in P]
        nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); t = [(0, k, k+1) for k in range(1, len(P)-1)]; A.add((A.sec(*c), 'real', 'detalle', mat), vs, t if nn[1] > 0 else [(a, d, b) for a, b, d in t], col)
    def raya(s, a, b, w, col=(.86, .86, .83), dentro=True, trozo=5.0):
        a, b = np.array(a, float), np.array(b, float); L = math.dist(a, b)
        if L < .05: return
        d = (b-a)/L; n = perp(d)*w/2; k = max(1, math.ceil(L/trozo))
        for i in range(k):
            p, q = a+d*L*i/k, a+d*L*(i+1)/k
            if dentro and not (s.P1.contains(Point(p)) and s.P1.contains(Point(q))): continue
            s.poli([p-n, q-n, q+n, p+n], col=col)
    def flecha(s, c, d, tipo, e=1.0):
        n = perp(d); loc = lambda P: [c+n*x*e+d*y*e for x, y in P]      # x a la derecha de la marcha
        if 'through' in tipo or tipo in ('', 'none'): s.poli(loc([(-.09, -1.6), (.09, -1.6), (.09, .7), (-.09, .7)])); s.poli(loc([(-.36, .7), (.36, .7), (0, 1.9)]))
        else: s.poli(loc([(-.09, -1.6), (.09, -1.6), (.09, .4), (-.09, .4)]))
        for lado, sg in (('left', -1), ('right', 1)):
            if lado in tipo: s.poli(loc([(0, -.1), (0, .16), (sg*.55, .56), (sg*.55, .30)])); s.poli(loc([(sg*.45, .02), (sg*.45, .92), (sg*1.1, .60)]))
    def texto(s, c, d, tx, alto=2.6, ancho=.42):
        n = perp(d); W = sum(len(LETRA[k][0])+1 for k in tx)-1; x = -W/2
        for k in tx:
            g = LETRA[k]
            for r, f in enumerate(g):
                for j, v in enumerate(f):
                    if v == '1': px = (x+j+.5)*ancho*.62; py = alto*(.5-(r+.5)/5); s.poli([c+n*(px+a)+d*(py+b) for a, b in ((-ancho*.32, -alto/10), (ancho*.32, -alto/10), (ancho*.32, alto/10), (-ancho*.32, alto/10))])
            x += len(g[0])+1
    def pinta(s, pasos, semaforos):
        """pasos: [(punto, 'Taco'|'Pastilla'|'Ciclista')] del inventario; semaforos: puntos con semáforo (para la línea de parada)."""
        A = s.A; dz = prep(A.zona.buffer(1)); tp = STRtree([Point(p) for p, k in pasos]) if pasos else None; ts = STRtree([Point(p) for p in semaforos]) if semaforos else None; zc = []
        for l, t in s.cruces:
            for g in (l.intersection(s.calz.buffer(.3)).geoms if hasattr(l.intersection(s.calz.buffer(.3)), 'geoms') else [l.intersection(s.calz.buffer(.3))]):
                if g.is_empty or g.geom_type != 'LineString' or g.length < 2.2 or not dz.contains(g.centroid): continue
                a, b = np.array(g.coords[0]), np.array(g.coords[-1]); L = math.dist(a, b)
                if L < 2: continue
                d = (b-a)/L; n = perp(d); m = (a+b)/2; k = [pasos[i][1] for i in tp.query(Point(m).buffer(L/2+3))] if tp is not None else []
                if any(math.dist(m, q[0]) < 2.5 for q in zc): continue
                cebra = k.count('Pastilla') > k.count('Taco') if k else t.get('crossing:markings', '') in ('zebra', '') and t.get('crossing') != 'traffic_signals'
                if cebra:
                    for x in np.arange(.5, L-.2, 1.0): c = a+d*x; s.raya(c-n*2.0, c+n*2.0, .5, trozo=9)
                    s.est['pasos de cebra'] += 1
                else:
                    for sg in (-1, 1):
                        for x in np.arange(.4, L-.2, 1.0): c = a+d*x+n*sg*2.0; s.raya(c-d*.25, c+d*.25, .5)
                    s.est['pasos de tacos'] += 1
                zc.append((m, d, L, (ts is not None and len(ts.query(Point(m).buffer(L/2+4))) > 0) or t.get('crossing') == 'traffic_signals'))
        s.zc = zc; CR = unary_union([LineString([m-d*L/2, m+d*L/2]).buffer(3.2, cap_style='flat') for m, d, L, _ in zc]) if zc else Polygon(); s.CR = CR; pc = prep(CR)
        cab = collections.Counter(q for v in s.vias for q in v['nodos']); s.fl = []
        # zona de cruce: donde se pisan calzadas de calles distintas no hay líneas de carril
        X = []; tv = STRtree([v['l'].buffer(v['w']/2, cap_style='flat') for v in s.vias]); B = [v['l'].buffer(v['w']/2, cap_style='flat') for v in s.vias]
        for i, v in enumerate(s.vias):
            for j in tv.query(B[i]):
                if j <= i: continue
                o = s.vias[j]; ang = abs(np.dot(*[(lambda c: (c[-1]-c[0])/max(np.linalg.norm(c[-1]-c[0]), 1e-6))(np.array(q['l'].coords)) for q in (v, o)]))
                if ang < .8 and o['h'] != 'service' and v['h'] != 'service':
                    g = B[i].intersection(B[j])
                    if g.area > 4: X.append(g.buffer(1.0))
        X = unary_union(X) if X else Polygon(); px = prep(X); B1 = [v['l'].buffer(v['w']/2-.25, cap_style='flat') for v in s.vias]; t1 = STRtree(B1); yo = [0]
        # donde dos calzadas se juntan o se separan manda una sola: nada de líneas ni rótulos encima de otros
        solo = lambda c: not any(j < yo[0] and s.vias[j]['h'] != 'service' for j in t1.query(Point(c), predicate='intersects'))
        ok = lambda p, q: s.P1.contains(LineString([p, q])) and not pc.intersects(LineString([p, q])) and not px.intersects(LineString([p, q])) and solo((np.array(p)+np.array(q))/2)
        rot_ = []
        for iv, v in enumerate(s.vias):
            yo[0] = iv; l, W, n = v['l'], v['w'], v['n']
            if l.length < 5 or v['h'] == 'service': continue
            T = np.arange(0, l.length, .5); C = np.array([l.interpolate(t).coords[0] for t in T]); D = np.gradient(C, axis=0); D /= np.maximum(np.linalg.norm(D, axis=1), 1e-6)[:, None]; N = np.c_[D[:, 1], -D[:, 0]]; lw = W/n
            for i in range(1, n):      # de izquierda a derecha de la marcha
                of = W/2-i*lw; bus = v['uno'] and len(v['bus']) == n and (v['bus'][i] == 'designated') != (v['bus'][i-1] == 'designated'); medio = not v['uno'] and i == n//2
                P = C+N*of; k = 0
                while k+5 < len(P):
                    if bus or medio: q = k+6; w_ = .30 if bus else .12
                    else: q = k+5; w_ = .12
                    q = min(q, len(P)-1)
                    if ok(P[k], P[q]): s.raya(P[k], P[q], w_, trozo=9)
                    k += 6 if bus or medio else 15      # raya de 2,5 y hueco de 5 m
                s.est['m de línea de carril'] += round(l.length)
            if v['uno'] and v['h'] in ('primary', 'secondary', 'tertiary'):
                for sg in (-1, 1):
                    P = C+N*sg*(W/2-.35)
                    for k in range(0, len(P)-6, 6):
                        if ok(P[k], P[k+6]): s.raya(P[k], P[k+6], .10, trozo=9)
            # flechas antes del cruce y rótulos del carril bus
            for i in range(n):
                of = W/2-(i+.5)*lw; tipo = v['gira'][i] if len(v['gira']) == n else ''
                if v['uno'] and l.length > 26 and any(cab[q] > 1 for q in v['nodos'][-1:]):
                    for atras in (11.0, 34.0):
                        k = int((l.length-atras)*2)
                        if 0 < k < len(C) and ok((C+N*of)[k]-D[k]*2, (C+N*of)[k]+D[k]*2): s.flecha((C+N*of)[k], D[k], tipo); s.est['flechas'] += 1
                if len(v['bus']) == n and v['bus'][i] == 'designated':
                    for k in range(24, len(C)-16, 90):
                        q = (C+N*of)[k]
                        if any(math.dist(q, r_) < 45 for r_ in rot_): continue
                        if ok(q-D[k]*3.4, q+D[k]*3.4) and not any(j != iv for j in t1.query(Point(q).buffer(3.5), predicate='intersects')): rot_.append(q); s.texto(q-D[k]*1.6, D[k], 'BUS'); s.texto(q+D[k]*1.9, D[k], 'TAXI'); s.est['rótulos BUS TAXI'] += 1
            # línea de parada: justo antes de un paso con semáforo
            for m, d, L, sem in zc:
                if not sem: continue
                h = l.intersection(LineString([m-d*(L/2+1), m+d*(L/2+1)]))
                if h.is_empty or h.geom_type != 'Point': continue
                for sg in ((1,) if v['uno'] else (1, -1)):
                    t = l.project(h)-sg*3.6
                    if not 0 < t < l.length: continue
                    k = min(int(t*2), len(C)-1)
                    if abs(D[k]@d) > .5: continue
                    a, b = (W/2-.3, -W/2+.3) if v['uno'] else ((-.1, -W/2+.3) if sg == 1 else (W/2-.3, .1)); p, q = C[k]+N[k]*a, C[k]+N[k]*b
                    s.raya(p, q, .4, trozo=2.0); s.est['líneas de parada'] += 1
        # carril bici: dos líneas y el dibujo de la bici cada 25 m
        for l, w, t in s.bici:
            if l.length < 4: continue
            T = np.arange(0, l.length, .5); C = np.array([l.interpolate(x).coords[0] for x in T]); D = np.gradient(C, axis=0); D /= np.maximum(np.linalg.norm(D, axis=1), 1e-6)[:, None]; N = np.c_[D[:, 1], -D[:, 0]]
            for of, cont in ((w/2, True), (-w/2, True))+(((0, False),) if t.get('oneway') != 'yes' else ()):
                P = C+N*of
                for k in range(0, len(P)-4, 4 if cont else 8):
                    q = LineString([P[k], P[k+3 if not cont else k+4]])
                    if A.libre.contains(q) and dz.contains(q.centroid) and not (s.P.intersects(q) and pc.intersects(q)): s.raya(P[k], P[k+3 if not cont else k+4], .10, dentro=False)
            for k in range(16, len(C)-8, 50):
                if A.libre.contains(Point(C[k])) and dz.contains(Point(C[k])):
                    d, n_, c = D[k], N[k], C[k]; ar = lambda o, r: [c+d*(o+r*math.cos(a))+n_*r*math.sin(a) for a in np.linspace(0, 6.283, 9)[:-1]]
                    for o in (-.45, .45):
                        a1, a2 = ar(o, .30), ar(o, .22)
                        for i in range(8): j = (i+1) % 8; s.poli([a1[i], a1[j], a2[j], a2[i]])
                    s.raya(c-d*.45, c+d*.1, .06, dentro=False); s.raya(c+d*.1, c+d*.45+n_*.02, .06, dentro=False); s.est['bicis pintadas'] += 1
            s.est['m de carril bici'] += round(l.length)

    def ensancha(s):
        """Sin bordillos oficiales: la calzada real va de acera a acera, con sitio para aparcar. Se mide el hueco entre fachadas, se descuentan dos aceras de 1,7 m y se centra la vía."""
        A = s.A; oc = A.OCB; B = STRtree(list(getattr(oc, 'geoms', [oc]))); G = B.geometries; cu = 0
        def rayo(m, n):
            l = LineString([m, m+n*16]); d = [Point(m).distance(l.intersection(G[i])) for i in B.query(l, predicate='intersects')]; return min(d) if d else None
        for v in s.vias:
            v['ancha'] = False
            if v['h'] not in ('residential', 'unclassified', 'living_street', 'tertiary') or v['l'].length < 14: continue
            l = v['l']; D = []
            for t in np.arange(5, l.length-4, 6):
                a, b = (np.array(l.interpolate(t+o).coords[0]) for o in (-.8, .8)); d = (b-a)/max(math.dist(a, b), 1e-6); n = perp(d); r0, r1 = rayo((a+b)/2, n), rayo((a+b)/2, -n)
                if r0 is not None and r1 is not None: D.append((r0+r1, (r0-r1)/2))
            k = len(np.arange(5, l.length-4, 6)); W = np.median([q[0] for q in D]) if D else 99
            if k and len(D) >= .5*k and W < 15:
                w = float(np.clip(W-3.4, min(v['w'], W-2.2), 9.4)); of = float(np.median([q[1] for q in D]))
                if abs(of) > .25 and np.std([q[1] for q in D]) < 1.4:
                    m = shapely.offset_curve(l, float(np.clip(of, -2.2, 2.2)))
                    if m.geom_type == 'LineString' and m.length > l.length*.8: v['l'] = m if np.dot(np.subtract(m.coords[-1], m.coords[0]), np.subtract(l.coords[-1], l.coords[0])) > 0 else shapely.reverse(m)
            else: w = max(v['w'], 7.0)      # chalés con jardín: la calle mide unos 7 m en la foto aérea
            if w > v['w']+.3: v['w'] = w; v['ancha'] = True; cu += 1
        s.est['calles con el ancho medido entre fachadas'] += cu; print('calles ensanchadas', cu, 'de', len(s.vias))
    def trafico(s):
        """Carriles para los coches que circulan: puntos cada ~4 m por el eje de cada carril y por cuáles se puede seguir."""
        A = s.A; L = []; ini = collections.defaultdict(list); CI_ = s.calz.buffer(-.95).simplify(.1); shapely.prepare(CI_); s.calz_int = CI_
        def encarrila(P, N, W, i, n, uno):
            """Lleva cada punto del carril a la calzada que hay de verdad (bordillos medidos): reparte los carriles en el ancho real. Donde no la hay, None."""
            Q = []
            for p_, n_ in zip(P, N):
                if CI_.contains(Point(p_)): Q.append(p_); continue
                x_ = CI_.intersection(LineString([p_-n_*(W/2+4), p_+n_*(W/2+4)]))
                if x_.is_empty: Q.append(None); continue
                Q.append(np.array(shapely.shortest_line(Point(p_), x_).coords[-1]))
            bu = [k for k, q in enumerate(Q) if q is not None]
            if len(bu) < max(2, .5*len(Q)): return None
            of_ = np.array([(Q[k]-P[k])@N[k] for k in bu]); of_ = np.interp(range(len(P)), bu, of_)
            for _ in range(3):      # sin volantazos de un punto a otro
                so = np.convolve(np.r_[of_[0], of_, of_[-1]], (.25, .5, .25), 'valid'); R = P+N*so[:, None]; of_ = np.where([CI_.distance(Point(r)) < .25 for r in R], so, of_)
            return P+N*of_[:, None]
        for v in s.vias:
            if v['h'] == 'service' or v['l'].length < 6 or len(v['nodos']) < 2: continue
            hechos = []
            for sentido in ((1,) if v['uno'] else (1, -1)):
                l = v['l'] if sentido == 1 else shapely.reverse(v['l']); nn = v['nodos'] if sentido == 1 else v['nodos'][::-1]; n = v['n'] if v['uno'] else max(1, v['n']//2); lw = min(v['w']/v['n'], 2.25 if v['n'] == 2 else 2.6) if v.get('ancha') else v['w']/v['n']      # con coches aparcados a los lados se circula por el centro
                T = np.linspace(0, l.length, max(2, int(l.length/4)+1)); C = np.array([l.interpolate(t).coords[0] for t in T]); D = np.gradient(C, axis=0); D /= np.maximum(np.linalg.norm(D, axis=1), 1e-6)[:, None]; N = np.c_[D[:, 1], -D[:, 0]]      # izquierda
                for i in range(n):
                    of = ((n-1)/2-i)*lw if v['uno'] else -(i+.5)*lw; P = encarrila(C+N*of, N, v['w'], i, n, v['uno'])
                    if P is None or any(shapely.LineString(P).hausdorff_distance(shapely.LineString(h)) < 1.9 or np.median([np.min(np.linalg.norm(h-q, axis=1)) for q in P]) < 1.7 for h in hechos): s.est['carriles sin calzada'] = s.est.get('carriles sin calzada', 0)+1; continue
                    hechos.append(P); bus = v['uno'] and len(v['bus']) == n and v['bus'][i] == 'designated'
                    para = [round(float(l.project(l.intersection(LineString([m-d*(LL/2+1), m+d*(LL/2+1)])))-4.2), 1) for m, d, LL, sem in s.zc if sem and not l.intersection(LineString([m-d*(LL/2+1), m+d*(LL/2+1)])).is_empty and l.intersection(LineString([m-d*(LL/2+1), m+d*(LL/2+1)])).geom_type == 'Point']
                    ini[nn[0]].append(len(L)); pu_ = __import__('puentes').IDS.get(v['id']); alt_ = (lambda a, b: __import__('puentes').alto(A, pu_, a, b)+.15) if pu_ else A.suelo; L.append(dict(p=[[round(float(a), 2), round(float(alt_(a, b))-.13, 2), round(float(b), 2)] for a, b in P], fin=nn[-1], d0=D[0], d1=D[-1], a=P[0], b=P[-1], bus=bool(bus), rap={'primary': 12.5, 'secondary': 11.5, 'tertiary': 9.0}.get(v['h'], 7.0), para=sorted(q for q in para if q > 3), eje=int(abs(D[-1][0]) > abs(D[-1][1]))))
        for q in L: q['sig'] = [j for j in ini.get(q['fin'], []) if float(L[j]['d0']@q['d1']) > -.35 and math.dist(L[j]['a'], q['b']) < 22]
        for q in L:      # si puede seguir recto por su carril, los demás son giros
            if len(q['sig']) > 1: q['sig'] = sorted(q['sig'], key=lambda j: math.dist(L[j]['a'], q['b'])-6*float(L[j]['d0']@q['d1']))[:3]
        print('tráfico: carriles', len(L), 'km', round(sum(len(q['p']) for q in L)*4/1000, 1), 'sin salida', sum(not q['sig'] for q in L)); return [{k: q[k] for k in ('p', 'sig', 'bus', 'rap', 'para', 'eje')} for q in L]
