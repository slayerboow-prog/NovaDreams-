## Pelo del atleta. Un casquete oscuro pegado al cráneo y, encima, mechones de verdad: cada uno es un grupo de cintas finas que
## nacen repartidas por el cuero cabelludo y se van juntando hacia la punta de su mechón. Todo sale del remolino de la coronilla.
## UV: 8 cintas; la V va de la raíz (1) a la punta (0).  COLOR: R luz ambiente (hondo u oculto = oscuro) · G 1 cinta, 0 casquete ·
## B azar del mechón (tono y vaivén) · A cuánto se mueve la punta (m/0,06).
## Lo usan montar.py (modelo nuevo) y pelo_glb.py (cambia sólo el pelo de atleta.glb). La textura es de pelo_tex.py.
def pelo_datos(PIEL):
    st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (x - a) / (b - a))))
    rnd = random.Random(11); C = Vector((0, -.018, 1.815))  # centro del cráneo
    REM = Vector((.16, .50, .86)).normalized()              # remolino de la coronilla
    def piel(d):    # la piel de la cabeza en esa dirección (los hombros y las orejas no cuentan)
        o = C + d * .17
        for _ in range(4):
            h, n, *_r = PIEL.ray_cast(o, -d)
            if h is None or not (abs(h.x) > .078 and -.080 < h.y < -.015 and h.z < 1.848): return h, n
            o = h - d * .002
        return h, n
    NA, NE = 180, 90; T = [[None] * NA for _ in range(NE + 1)]      # radio del cráneo en una tabla: miles de consultas al instante
    for j in range(NE + 1):
        for i in range(NA):
            el = math.pi * (j / NE - .5); az = i / NA * math.tau; h, _n = piel(Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))); T[j][i] = (h - C).length if h is not None else .10
    def radio(d):
        a = (math.atan2(d.x, -d.y) % math.tau) / math.tau * NA; e = (math.asin(max(-1, min(1, d.z))) / math.pi + .5) * NE
        i, j = int(a) % NA, min(NE - 1, int(e)); a -= int(a); e -= j; k = (i + 1) % NA
        return (T[j][i] * (1 - a) + T[j][k] * a) * (1 - e) + (T[j + 1][i] * (1 - a) + T[j + 1][k] * a) * e
    def linea(d):   # >0 dentro del nacimiento del pelo; medido en altura angular según el lado
        az = math.atan2(d.x, -d.y); el = math.asin(max(-1, min(1, d.z))); a = abs(az)
        lim = np.interp(a, [0, .5, .70, .82, .92, 1.04, 1.12, 1.40, 1.56, 1.75, 2.1, 3.15], [.50, .47, .38, .20, .06, .00, .17, .14, -.14, -.52, -.84, -.95])
        az += .05 * math.sin(el * 31 + 1) * st(1.3, 1.5, a)        # nada de bordes a regla
        return el - lim - (.030 * math.sin(az * 19 + 2) + .022 * math.sin(az * 43) + .016 * math.sin(el * 47)) * st(.75, 1.0, a) - .014 * math.sin(az * 27 + .6), a
    oreja = lambda q: abs(q.x) > .068 and -.074 < q.y < -.020 and q.z < 1.831
    V, F, UV, K, N = [], [], [], [], []
    # casquete: fondo oscuro para que entre los mechones nunca se vea piel
    nu, nv = 72, 40; ix = {}
    for j in range(nv):
        for i in range(nu):
            az = i / nu * math.tau; el = math.pi / 2 - j / (nv - 1) * 2.62; d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))); k, a = linea(d)
            if k < np.interp(a, [0, .85, .95, 1.75, 2.1, 3.15], [.015, .03, .40, .46, .40, .42]): continue
            ix[j, i] = len(V); p = C + d * (radio(d) + .0006 + .0050 * st(.18, .6, k)); V.append(p); N.append(d.copy()); UV.append((.02, .5)); K.append((.55 + .25 * st(.2, -.5, d.z), 0, .5, 0))
    for j in range(nv - 1):
        for i in range(nu):
            q = [ix.get(x) for x in ((j, i), (j + 1, i), (j + 1, (i + 1) % nu), (j, (i + 1) % nu))]
            if None not in q: F.append(q)
    def corriente(d, giro=0.):     # hacia dónde se peina en cada punto
        lejos = math.acos(max(-1, min(1, d.dot(REM)))); t = d * REM.dot(d) - REM; t = t.normalized() if t.length > .02 else Vector((0, -1, 0))
        t = Matrix.Rotation(giro + 1.25 * math.exp(-(lejos / .40) ** 2), 3, d) @ t
        ar = st(.1, .75, d.z) * st(.35, -.55, d.y)                 # arriba y delante, peinado un poco hacia un lado
        t = t + Vector((-.42, 0, 0)) * ar
        la = st(.55, .95, abs(d.x)) * st(.45, .05, d.z)             # a los lados, abajo y hacia atrás
        t = t + Vector((0, .55, -.5)) * la; t -= d * t.dot(d); return t.normalized()
    def curva(d, largo, alza, caida, giro, riza, base, NS):
        """Una hebra guía: nace en el cráneo, se levanta y el peso la dobla; nunca entra en la cabeza."""
        p = C + d * (radio(d) + .0010); g = (corriente(d, giro) + d * alza).normalized(); paso = largo / (NS - 1); pts = [p]
        for s in range(1, NS):
            q = pts[-1] + g * paso; dd = (q - C).normalized(); m = .0012 + base * math.sin(math.pi * min(1, .12 + .62 * s / (NS - 1))); R = radio(dd) + m
            if (q - C).length < R: q = C + dd * R
            g = (q - pts[-1]).normalized(); pts.append(q); g = (g + corriente(dd, giro) * .22 + Vector((0, 0, -1)) * caida * (.5 + s / NS) + d.cross(g) * riza * (s / NS)).normalized()
        return pts
    def largo_en(d, q):      # largo de siempre arriba; se va acortando a los lados y en la nuca
        x = .050 * st(-.62, .66, d.z) + .017 + .006 * st(.2, -.8, d.y) * st(.3, .7, d.z); fr = st(-.45, -.80, d.y) * st(-.1, .25, d.z); return (x + .004 * fr) * (.45 + .55 * max(st(0, .30, q), .92 * fr))      # el flequillo conserva su largo
    def reparte(n, sel, sep, tope=60):
        pts, i = [], 0; cel = {}
        while len(pts) < n and i < n * tope:
            i += 1; z = rnd.uniform(-.92, 1); az = rnd.uniform(0, math.tau); r = math.sqrt(1 - z * z); d = Vector((math.sin(az) * r, -math.cos(az) * r, z)); q, a = linea(d)
            if q < 0 or not sel(d, q, a): continue
            c = tuple(int(math.floor(x / sep)) for x in d)
            if any((d - x).length < sep for u in (-1, 0, 1) for v in (-1, 0, 1) for w in (-1, 0, 1) for x in cel.get((c[0] + u, c[1] + v, c[2] + w), ())): continue
            cel.setdefault(c, []).append(d); pts.append(d)
        return pts
    NS = 7
    guias = []          # mechones
    for d in reparte(330, lambda d, q, a: True, .092):
        q, a = linea(d); L = largo_en(d, q) * (rnd.uniform(.88, 1.12) if d.y > -.55 or d.z < .2 else rnd.uniform(.80, 1.28)); ar = st(.05, .7, d.z)
        guias.append(dict(d=d, giro=rnd.uniform(-.34, .34), alza=.05 + ar * rnd.uniform(.30, .75) * (1 - .65 * st(.90, .985, d.dot(REM))), caida=.16 + .20 * ar, riza=rnd.uniform(-.30, .30), base=.0020 + ar * rnd.uniform(.0050, .0125), L=L, az=rnd.random()))
        g = guias[-1]; g["pts"] = curva(d, L, g["alza"], g["caida"], g["giro"], g["riza"], g["base"], NS)
    def cinta(d, g, ancho, une, dl=1., hondo=1., cols=(0, 6), suelta=0., claro=.34, NS=7):
        """Una cinta fina: sale de su raíz y se arrima a la guía de su mechón."""
        q, a = linea(d); L = g["L"] * dl; pr = curva(d, L, g["alza"] * hondo + suelta, g["caida"], g["giro"] + rnd.uniform(-.10, .10), g["riza"], g["base"] * hondo, NS); G = [g["pts"][int(round(s * 6 / (NS - 1)))] for s in range(NS)]; ab = pr[0] - G[0]; pts = []
        for s in range(NS):
            f = s / (NS - 1); u = une * st(.05, .9, f); eje = G[s] + ab * (1 - .72 * f); m = pr[s].lerp(eje, u); dd = (m - C).normalized(); R = radio(dd) + .0012 + g["base"] * hondo * .55 * math.sin(math.pi * min(1, .1 + .6 * f))
            pts.append(C + dd * max(R, (m - C).length))
        while len(pts) > 3 and oreja(pts[-1]): pts.pop()
        if any(oreja(x) for x in pts): return
        n_ = len(pts); b0 = len(V); u0 = rnd.randrange(*cols) / 8; inv = rnd.choice((-1, 1)); rolar = rnd.uniform(-.55, .55); br = rnd.uniform(.94, 1.04)
        for s, p in enumerate(pts):
            f = s / (n_ - 1); dd = (p - C).normalized(); tg = (pts[min(s + 1, n_ - 1)] - pts[max(s - 1, 0)]).normalized(); l = Matrix.Rotation(rolar, 3, tg) @ tg.cross(dd).normalized(); w = ancho * (.85 + .15 * math.sin(math.pi * f)) * (1 - .45 * f ** 2)
            fuera = p - G[s]; fuera -= tg * fuera.dot(tg); alto = (p - C).length - radio(dd)            # volumen del mechón entero, no de cada cinta
            nor = (dd + fuera * 42 + tg * .18).normalized(); hueco = st(.008, .0015, fuera.length) if s else .5
            cl = max(claro, .80 * st(.05, -.55, d.z), .82 * st(.86, .97, d.dot(REM))); luz = (cl + (1 - cl) * st(.0015, .0125 if d.z > .1 else .0065, alto)) * (.80 + .20 * hueco) * br * (.86 + .14 * f)
            for e in (-1, 1): V.append(p + l * e * w / 2); N.append((nor + l * e * .10).normalized()); UV.append((u0 + .0625 + e * inv * .058, 1 - f)); K.append((min(1, luz), 1, g["az"], min(1, L * f ** 1.6 / .06)))
        for s in range(n_ - 1): a_ = b0 + s * 2; F.append([a_, a_ + 1, a_ + 3, a_ + 2])
    def cercana(d): return max(guias, key=lambda g: g["d"].dot(d))
    def capa(nom, n, sel, sep, **k):
        P = reparte(n, sel, sep)
        for d in P: v = {x: (rnd.uniform(*y) if isinstance(y, tuple) and x != "cols" else y) for x, y in k.items()}; cinta(d, cercana(d), **v)
        print("cintas", nom, len(P))
    # 1 fondo corto y tupido  2 cuerpo de los mechones  3 capa de arriba  4 nacimiento difuminado  5 pelos sueltos
    capa("fondo", 900, lambda d, q, a: q > .03, .046, ancho=(.0075, .0105), une=(.15, .45), dl=(.55, .80), hondo=(.15, .45), NS=4)
    capa("cuerpo", 1650, lambda d, q, a: q > .015, .034, ancho=(.0046, .0070), une=(.55, .95), dl=(.80, 1.05), hondo=(.55, .95))
    capa("arriba", 760, lambda d, q, a: d.z > .12 and q > .05, .044, ancho=(.0036, .0060), une=(.60, 1.0), dl=(.90, 1.12), hondo=(.95, 1.25))
    capa("nacimiento", 900, lambda d, q, a: q < (.42 if a > 1.6 else .13), .0225, ancho=(.0040, .0062), une=(.0, .35), dl=(.50, 1.0), hondo=(.2, .7), claro=(.86, 1.0), cols=(4, 8), NS=4)
    capa("flequillo", 480, lambda d, q, a: a < 1.0 and q < .30, .019, ancho=(.0048, .0070), une=(.70, 1.0), dl=(.70, 1.08), hondo=(.15, .85), NS=6)
    capa("patillas", 300, lambda d, q, a: .85 < a < 2.2 and q < .34, .020, ancho=(.0036, .0056), une=(.0, .3), dl=(.45, .85), hondo=(.2, .7), claro=(.7, .9), cols=(3, 8), NS=4)
    capa("coronilla", 90, lambda d, q, a: d.dot(REM) > .93, .028, ancho=(.0045, .0065), une=(.1, .4), dl=(.45, .70), hondo=(.3, .7), claro=(.78, .92))
    capa("sueltos", 150, lambda d, q, a: q > .1, .08, ancho=(.0030, .0050), une=(.0, .3), dl=(.95, 1.2), hondo=(1.0, 1.4), cols=(7, 8), suelta=(.03, .14))
    return V, F, UV, K, N

def hacer_pelo(src, PIEL, malla):
    V, F, UV, K, N = pelo_datos(PIEL); o = malla("pelo", V, F, UV, "pelo"); ca = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, k in enumerate(K): ca.data[i].color = k
    o.data.normals_split_custom_set_from_vertices(N); return o      # normales redondeadas: el pelo se ilumina como un volumen
