"""Vida bajo tierra (añadido, no es real): recorridos de parkour en las galerías, señales hacia la salida y el metro más cercanos, y puertas al andén."""
import os; SORT, CLAV = ('SALIDA', 'ALCANTARILLAS') if os.environ.get('CARACTER') == 'costa' else ('SORTIDA', 'CLAVEGUERAM')
import math, numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
VERDE, AZUL, MAD, BID = (.03, .24, .09), (.05, .12, .36), (1.1, .9, .7), ((1.9, .8, .25), (.35, .8, 1.5), (1.5, .35, .3))
def llena(s, A, lam):
    C = lambda mat, c, t, u, col=(1, 1, 1), ch=True: A.caja('subsol', 'detalle', mat, c, t, u, col, ch); Y = lambda q: float(s.y(q[0], q[1])); est = A.est; rn = np.random.RandomState(9); s.carteles = getattr(s, 'carteles', []); s.puertas = []
    # ---- puntos de la red cada 2 m, con su dirección, y qué hay cerca
    P, U, G = [], [], []; fila = []
    for g in s.L:
        n = max(2, int(g.length/2)); a0 = len(P)
        for i in range(n+1):
            p, q = (np.array(g.interpolate(min(max(g.length*i/n+o, 0), g.length)).coords[0]) for o in (0, .4)); 
            if i == n: p, q = np.array(g.interpolate(g.length-.4).coords[0]), np.array(g.coords[-1])
            u = q-p; P.append(np.array(g.interpolate(g.length*i/n).coords[0])); U.append(u/max(np.linalg.norm(u), 1e-6)); G.append(g.length*i/n)
        fila += [(k, k+1, g.length/n) for k in range(a0, len(P)-1)]
    if not P: return
    P, U = np.array(P), np.array(U); W = np.c_[-U[:, 1], U[:, 0]]; T = cKDTree(P); fila += [(i, j, float(np.linalg.norm(P[i]-P[j]))+.01) for i, j in T.query_pairs(2.3)]
    f = np.array(fila); M = csr_matrix((np.r_[f[:, 2], f[:, 2]], (np.r_[f[:, 0], f[:, 1]].astype(int), np.r_[f[:, 1], f[:, 0]].astype(int))), shape=(len(P), len(P)))
    def pared(i, sg, mx=9.0):
        R = .8
        while s.dist(*(P[i]+W[i]*sg*(R+.2))) > 0 and R < mx: R += .2
        return R-.18      # el borde de la red va por una rejilla: sin este margen lo pegado a la pared quedaba detrás del ladrillo
    def pie(i, q, y):       # adónde se llega: a lo largo de la acera, en seco y lejos de la placa para no volver a subir
        for k in (2.1, -2.1, 1.7, -1.7):
            z = q+U[i]*k
            if not s.canal.intersects(A.Point(z).buffer(.45)) and s.dist(*z) > .4: break
        g = 1 if k > 0 else -1; return float(z[0]), Y(z)+.15, float(z[1]), float(U[i][0]*g), float(U[i][1]*g)
    lejos = lambda q, L, r: all(math.dist(q, o) > r for o in L); pz = [np.array(c) for c in s.pozos]; ci = [np.array(c) for c in s.cis]; ocu = list(pz)
    # ---- puertas al metro: del punto de galería más cercano al andén, y vuelta
    for nom, an, fr, vuelta in getattr(A, 'ANDENES', []):
        for i in np.argsort(np.linalg.norm(P-np.array([an[0], an[2]]), axis=1))[:160]:
            sg = 1 if pared(i, 1) <= pared(i, -1) else -1; R = pared(i, sg)
            if R > 4.5 or not lejos(P[i], pz, 6) or not lejos(P[i], ci, 10) or s.CO.distance(A.Point(P[i])) < 2.5 or not lejos(P[i], [q[0] for q in s.puertas], 30): continue
            w = W[i]*sg; q = P[i]+w*(R-.85); y = Y(q); d = P[i]+w*(R-.08); u = tuple(U[i])
            C('cl_tapa', (d[0], y+1.05, d[1]), (1.7, 2.1, .10), u, (.6, .7, 1.1), False); C('cl_luz', (d[0], y+2.12, d[1]), (2.1, .16, .16), u, AZUL, False); [C('cl_luz', (d[0]+u[0]*o, y+1.06, d[1]+u[1]*o), (.12, 2.12, .16), u, AZUL, False) for o in (-.98, .98)]; C('cl_luz', (q[0], y+.03, q[1]), (1.6, .05, 1.2), u, AZUL, False); lam.append((q[0], y+1.8, q[1], (.45, .65, 1.4), 2.2))
            s.salidas.append([float(q[0]), y, float(q[1]), *[float(v) for v in an], float(fr[0]), float(fr[1])]); b = -w; s.salidas.append([*[float(v) for v in vuelta], *pie(i, q, y)])
            C('cl_luz', (vuelta[0], vuelta[1]+.03, vuelta[2]), (1.5, .05, 1.2), (float(fr[0]), float(fr[1])), (.30, .15, .03), False); s.carteles.append([vuelta[0], vuelta[1]+2.1, vuelta[2], 0, 0, 'puerta', CLAV, 0, 0]); f_ = P[i]+w*(R-.2); s.carteles.append([float(f_[0]), y+2.42, float(f_[1]), float(-w[0]), float(-w[1]), 'metro', 'METRO · '+nom, 0, 0]); s.puertas.append((P[i], nom, i)); ocu.append(P[i]); est['puertas del alcantarillado al metro'] += 1; break
    # ---- salidas con escalerilla: donde no hay pozo cerca, una puerta verde sube a la acera más próxima, y desde la acera se baja por el mismo sitio
    sal = [int(T.query(c)[1]) for c in pz]; arriba = [c for c in pz]
    dd = dijkstra(M, directed=False, indices=sorted(set(sal)), min_only=True) if sal else np.full(len(P), np.inf)
    for _ in range(90):
        orden = np.argsort(-np.where(np.isfinite(dd), dd, 1e6)); puesta = False
        for i in orden:
            if dd[i] < 34: break
            if not lejos(P[i], ocu, 5) or not lejos(P[i], ci, 9): continue      # en los colectores también: a los lados del agua hay acera
            sg = 1 if pared(i, 1) >= pared(i, -1) else -1; R = pared(i, sg)
            if R > 5.3: sg = -sg; R = pared(i, sg)
            if R > 5.3: continue
            top = next((q for r_ in (0, 3, 6, 9, 12, 16, 20, 25, 30) for a_ in np.arange(0, 6.28, .5 if r_ else 7) for q in [P[i]+np.array([math.cos(a_), math.sin(a_)])*r_] if s.libre(q, 1.6) and lejos(q, arriba, 9)), None)
            if top is None: continue
            w = W[i]*sg; q = P[i]+w*(R-.75); y = Y(q); d = P[i]+w*(R-.10); u = tuple(U[i]); gy = float(s.suelo(*top)); b = -w
            for k in range(9): C('cl_metal', (d[0], y+.35+k*.33, d[1]), (.62, .05, .07), u, (1.5, 1.6, 1.5), False)
            [C('cl_metal', (d[0]+u[0]*o, y+1.7, d[1]+u[1]*o), (.06, 3.2, .07), u, (1.5, 1.6, 1.5), False) for o in (-.33, .33)]; C('cl_luz', (q[0], y+.03, q[1]), (1.5, .05, 1.1), u, VERDE, False); C('cl_luz', (d[0], y+2.70, d[1]), (1.3, .08, .08), u, VERDE, False); lam.append((q[0], y+1.7, q[1], (.35, 1.1, .5), 1.9))
            A.caja('subsol', 'base', 'cl_tapa', (top[0], gy+.04, top[1]), (1.3, .05, 1.3), (1, 0), (.6, .6, .6)); [A.caja('subsol', 'base', 'cl_luz', (top[0]+o[0]*.72, gy+.05, top[1]+o[1]*.72), (.06, .04, 1.4) if o[0] else (1.4, .04, .06), (1, 0), VERDE) for o in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            s.salidas.append([float(q[0]), y, float(q[1]), float(top[0]+2.1), float(s.suelo(top[0]+2.1, top[1]))+.2, float(top[1]), 1.0, 0.0]); s.salidas.append([float(top[0]), gy, float(top[1]), *pie(i, q, y)])
            f_ = P[i]+w*(R-.16); s.carteles.append([float(f_[0]), y+2.42, float(f_[1]), float(-w[0]), float(-w[1]), 'salida', SORT, 0, 0]); s.carteles.append([float(top[0]), gy+1.5, float(top[1]), 0, 0, 'salida', CLAV+' ↓', 0, 0]); sal.append(int(i)); arriba.append(top); ocu.append(P[i]); est['salidas con escalerilla'] += 1; puesta = True; break
        if not puesta: break
        dd = np.minimum(dd, dijkstra(M, directed=False, indices=[sal[-1]], min_only=True))
    # ---- camino más corto a la salida y al metro desde cada punto
    metas = {}
    if sal: metas['salida'] = sal
    if s.puertas: metas['metro'] = [q[2] for q in s.puertas]
    cam = {k: dijkstra(M, directed=False, indices=sorted(set(v)), min_only=True, return_predecessors=True) for k, v in metas.items()}
    inal = sum(not np.isfinite(cam['salida'][0][i]) for i in range(len(P))) if 'salida' in cam else len(P); est['puntos de galería sin salida'] = int(inal); di = cam['salida'][0][np.isfinite(cam['salida'][0])] if 'salida' in cam else np.zeros(1); est['metros a la salida, el peor punto'] = int(di.max()); print('metros hasta una salida: mediana', int(np.median(di)), 'peor', int(di.max())); print('suburbio: galería', len(P)*2, 'm, sin camino a una salida', int(inal)*2, 'm')
    # ---- raya de luz verde en la pared, siempre hacia la salida, y carteles con flecha y metros
    puestos = []
    for i in range(1, len(P)-1):
        if i % 3 == 0 and lejos(P[i], ci, 9) and s.CO.distance(A.Point(P[i])) > 2:
            R = pared(i, 1)
            if R < 4.5: e = P[i]+W[i]*(R-.06); C('cl_luz', (e[0], Y(P[i])+1.18, e[1]), (1.5, .05, .05), tuple(U[i]), (.02, .15, .05), False)
        if not lejos(P[i], puestos, 17): continue
        R = pared(i, -1)
        if R > 4.5 or not lejos(P[i], ocu, 4): continue
        w = -W[i]; q = P[i]+w*(R-.12); fw = w; der = np.array([-fw[1], fw[0]]); k = 0
        for meta, (dis, pre, _) in cam.items():
            if not np.isfinite(dis[i]) or dis[i] < 5 or dis[i] > 400: continue
            j = i
            for _ in range(3): j = pre[j] if pre[j] >= 0 else j
            v = P[j]-P[i]; ha = 1 if v @ der > 0 else -1; d0 = i
            while pre[d0] >= 0: d0 = pre[d0]
            nom = next((n for p, n, a in s.puertas if a == d0), '') if meta == 'metro' else s.calle_de(P[d0]) if hasattr(s, 'calle_de') else ''
            s.carteles.append([round(float(q[0]), 2), round(Y(P[i])+2.45-.42*k, 2), round(float(q[1]), 2), round(float(-w[0]), 3), round(float(-w[1]), 3), meta, (SORT if meta == 'salida' else 'METRO')+(' · '+nom if nom else ''), int(round(dis[i])), ha]); k += 1
        if k: C('cl_tapa', (q[0], Y(P[i])+2.25, q[1]), (2.9, .95, .06), tuple(U[i]), (.4, .6, .5), False); puestos.append(P[i]); est['carteles del subsuelo'] += 1
    # ---- obstáculos: uno cada ~6 m, a un lado o a otro; siempre queda paso
    hechos = []; tipos = ('cajas', 'muro', 'viga', 'bidones', 'pasarela', 'escalon', 'doble', 'tubo'); n = 0
    for i in range(2, len(P)-2):
        if not lejos(P[i], hechos, 6.0) or not lejos(P[i], ocu, 5.0) or not lejos(P[i], ci, 10) or s.CO.distance(A.Point(P[i])) < 3.2: continue
        sg = 1 if n % 2 else -1; R, R2 = pared(i, sg), pared(i, -sg)
        if R > 4.4 or R2 > 4.4 or R < 1.6: continue
        t = tipos[(n*5+int(rn.randint(3))) % len(tipos)]; n += 1; hechos.append(P[i]); w = W[i]*sg; u = tuple(U[i]); y = Y(P[i]); at = lambda a, b: P[i]+U[i]*a+w*b; bx = lambda mat, a, b, h0, h1, la, an, col=(1, 1, 1), ch=True: C(mat, (at(a, b)[0], y+(h0+h1)/2, at(a, b)[1]), (la, h1-h0, an), u, col, ch)
        if t == 'cajas': bx('cl_madera', 0, R-.65, 0, .95, 1.1, 1.0, MAD); bx('cl_madera', .95, R-.6, 0, .6, .8, .9, (1.3, 1.0, .7)); bx('cl_madera', -.05, R-.7, .95, 1.65, .8, .75, (.95, .8, .65))
        elif t == 'muro': bx('cl_ladrillo', 0, (R-1.0)/2+.5, 0, .92, .38, R-.6, (1.2, 1.1, 1.0)); bx('cl_aviso', 0, (R-1.0)/2+.5, .92, .98, .44, R-.6, (.7, .7, .7), False)
        elif t == 'viga': bx('cl_metal', 0, (R-R2)/2, 1.05, 1.35, .30, R+R2-.05, (1.6, 1.2, .8)); [bx('cl_luz', o, (R-R2)/2, 1.12, 1.18, .02, R+R2-.4, (.30, .13, .02), False) for o in (-.17, .17)]      # por debajo deslizándose o por encima
        elif t == 'bidones': [A.prisma('subsol', 'detalle', 'cl_tubo', (at(a, b)[0], y, at(a, b)[1]), .31, .31, .92, 10, BID[(n+k) % 3], True) for k, (a, b) in enumerate(((0, R-.4), (.66, R-.42), (.3, R-1.02)))]
        elif t == 'pasarela':
            bx('cl_metal', 0, R-.55, 1.95, 2.05, 3.4, 1.0, (1.3, 1.3, 1.4)); [bx('cl_metal', a, R-1.0, 0, 1.95, .09, .09, (1.2, 1.2, 1.3)) for a in (-1.6, 1.6)]; bx('cl_madera', -2.15, R-.55, 0, .9, .9, .9, MAD)
        elif t == 'escalon': [bx('cl_suelo', -1.1+k*1.1, R-.6, 0, .5+.45*k, 1.0, 1.05, (1.2, 1.2, 1.2)) for k in range(3)]
        elif t == 'doble': [bx('cl_ladrillo', a, b, 0, .85, .34, 1.25, (1.2, 1.1, 1.0)) for a, b in ((-1.3, R-.65), (1.3, -(R2-.65)))]
        else: bx('cl_tubo', 0, (R-R2)/2, .42, .78, .36, R+R2-.05, (1.5, .9, .5))      # tubería cruzada: salto de valla
        est['obstáculos del subsuelo'] += 1
        if n % 4 == 0: c = at(1.6, R-.5); lam.append((c[0], y+2.0, c[1], ((1.2, .45, .25), (.35, .9, 1.2), (1.1, .9, .4), (.9, .35, 1.0))[(n//4) % 4], 1.6))
