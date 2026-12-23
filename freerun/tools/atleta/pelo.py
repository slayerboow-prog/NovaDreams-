## Pelo del atleta: casquete tupido pegado al cráneo y mechones en tarjetas curvas, por capas. Todo nace del remolino de la
## coronilla y baja por la cabeza, así ninguna zona queda abierta. UV: 4 columnas de mechón; la V va de la raíz (1) a la punta (0).
## COLOR: R luz ambiente · G 1 mechón, 0 casquete · B azar del mechón (tono y vaivén) · A cuánto se mueve la punta (m/0,06).
## Lo usan montar.py (modelo nuevo) y pelo_glb.py (cambia sólo el pelo de atleta.glb).
def pelo_datos(PIEL):
    st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (x - a) / (b - a))))
    rnd = random.Random(7); C = Vector((0, -.018, 1.815))   # centro del cráneo
    REM = Vector((.10, .50, .86)).normalized()              # remolino de la coronilla
    def suelo(d):   # la piel de la cabeza en esa dirección (los hombros y las orejas no cuentan)
        o = C + d * .17
        for _ in range(4):
            h, n, *_r = PIEL.ray_cast(o, -d)
            if h is None or not (abs(h.x) > .078 and -.080 < h.y < -.015 and h.z < 1.848): return h, n
            o = h - d * .002
        return h, n
    def linea(d):   # >0 dentro del nacimiento del pelo; medido en altura angular según el lado
        az = math.atan2(d.x, -d.y); el = math.asin(max(-1, min(1, d.z))); a = abs(az)
        lim = np.interp(a, [0, .5, .70, .82, .92, 1.04, 1.12, 1.40, 1.56, 2.1, 3.15], [.50, .47, .38, .20, .06, .00, .27, .21, -.34, -.82, -.92]); return el - lim, a
    V, F, UV, K, N = [], [], [], [], []
    nor_ = lambda p, n=None: (p - C).normalized() if n is None else ((p - C).normalized() * .82 + n * .18).normalized()
    # casquete
    nu, nv = 72, 36; ix = {}
    for j in range(nv):
        for i in range(nu):
            az = i / nu * math.tau; el = math.pi / 2 - j / (nv - 1) * 2.62; d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))); h, n = suelo(d); k, a = linea(d)
            if h is None or k < .02: continue
            ix[j, i] = len(V); p = h + d * (.0012 + .0075 * st(0, .40, k)); V.append(p); N.append(nor_(p)); UV.append((.02 + (i % 8) / 8 * .2, .45 + .3 * (j % 2))); K.append((.42 + .16 * st(0, .2, k), 0, .5, 0))
    for j in range(nv - 1):
        for i in range(nu):
            q = [ix.get(x) for x in ((j, i), (j + 1, i), (j + 1, (i + 1) % nu), (j, (i + 1) % nu))]
            if None not in q: F.append(q)
    def mechon(d, largo, ancho, alza, caida, giro, riza, capa, NS, rodea=False):
        h, n = suelo(d)
        if h is None: return
        nor = (n * .3 + d * .7).normalized(); p = h + nor * (.0015 + capa)
        lejos = math.acos(max(-1, min(1, d.dot(REM)))); t = -(REM - nor * REM.dot(nor)); t = t.normalized() if t.length > .02 else Vector((0, -1, 0))
        t = Matrix.Rotation(giro + 1.15 * math.exp(-(lejos / .42) ** 2), 3, nor) @ t      # en el remolino, en espiral
        if rodea: t = Vector((0, .35, -1)); t = (t - nor * nor.dot(t)).normalized(); alza *= .3; riza = 0; caida *= .4      # hacia abajo, por detrás de la oreja
        g = (t + nor * alza).normalized(); paso = largo / (NS - 1); pts = [p.copy()]; ns = [nor]
        for s in range(1, NS):
            q = pts[-1] + g * paso; dd = (q - C); hh, nn = suelo(dd.normalized()); m = (.003 + capa) * (1 if s < NS - 1 else .8)
            if hh is not None and (q - C).length < (hh - C).length + m: q = C + dd.normalized() * ((hh - C).length + m)
            g = (q - pts[-1]).normalized(); pts.append(q); ns.append((q - C).normalized()); g = (g + Vector((0, 0, -1)) * caida + Matrix.Rotation(riza, 3, ns[-1]) @ g * .6).normalized()
        if any(abs(q.x) > .070 and -.072 < q.y < -.024 and q.z < 1.834 for q in pts):      # la oreja queda libre
            if not rodea and pts[0].y > -.045: mechon(d, largo * .8, ancho, alza, caida, giro, riza, capa, NS, True)
            return
        b0 = len(V); u0 = rnd.randrange(4) / 4; inv = rnd.random() < .5; az = rnd.random(); br = rnd.uniform(.9, 1.05)
        for s, (q, no) in enumerate(zip(pts, ns)):
            tg = (pts[min(s + 1, NS - 1)] - pts[max(s - 1, 0)]).normalized(); l = tg.cross(no).normalized(); f = s / (NS - 1); w = ancho * (.80 + .32 * math.sin(math.pi * min(1, f * 1.15 + .1))) * (1 - .50 * f ** 3)
            for e in (-1, 0, 1):
                V.append(q + l * e * w / 2 - no * (abs(e) * w * .17)); N.append((nor_(q, no) + l * e * .22).normalized()); UV.append((u0 + (.125 + (e if not inv else -e) * .118), 1 - f))
                K.append((min(1, (.50 + .5 * min(1, f * 1.5)) * br), 1, az, min(1, largo * f ** 1.6 / .06)))
        for s in range(NS - 1):
            for c in (0, 1): a = b0 + s * 3 + c; F.append([a, a + 1, a + 4, a + 3])
    def lanza(nom, n, sel, sep, NS=6, **k):
        hechos, inten, pts = 0, 0, []
        while hechos < n and inten < n * 40:
            inten += 1; z = rnd.uniform(-.92, 1); az = rnd.uniform(0, math.tau); r = math.sqrt(1 - z * z); d = Vector((math.sin(az) * r, -math.cos(az) * r, z)); q, a = linea(d)
            if q < 0 or not sel(d, q, a): continue
            if any((d - x).length < sep for x in pts): continue
            pts.append(d); hechos += 1; v = lambda x: rnd.uniform(*k[x]); mechon(d, v("largo"), v("ancho"), v("alza"), v("caida"), v("giro"), v("riza"), v("capa"), NS)
        print("mechones", nom, hechos)
    # 0 contorno: pelo muy corto que difumina el nacimiento  1 base tupida  2 media  3 coronilla revuelta  4 remolino  5 flequillo
    lanza("contorno", 520, lambda d, q, a: q < .16, .026, 4, largo=(.010, .016), ancho=(.006, .009), alza=(.03, .10), caida=(.12, .25), giro=(-.25, .25), riza=(-.1, .1), capa=(.0, .001))
    lanza("base", 760, lambda d, q, a: q > .06, .050, 5, largo=(.022, .032), ancho=(.010, .015), alza=(.06, .16), caida=(.22, .36), giro=(-.3, .3), riza=(-.15, .15), capa=(.001, .003))
    lanza("media", 480, lambda d, q, a: q > .16 and d.z > -.05, .054, 6, largo=(.032, .046), ancho=(.009, .014), alza=(.14, .30), caida=(.30, .46), giro=(-.4, .4), riza=(-.28, .28), capa=(.003, .006))
    lanza("coronilla", 380, lambda d, q, a: d.z > .42 and q > .1, .054, 6, largo=(.038, .058), ancho=(.008, .013), alza=(.28, .55), caida=(.32, .50), giro=(-.6, .6), riza=(-.4, .4), capa=(.006, .012))
    lanza("remolino", 46, lambda d, q, a: d.dot(REM) > .93, .045, 6, largo=(.030, .042), ancho=(.010, .015), alza=(.10, .26), caida=(.26, .40), giro=(-.3, .3), riza=(-.3, .3), capa=(.005, .009))
    lanza("flequillo", 170, lambda d, q, a: a < 1.0 and .02 < q < .34, .034, 6, largo=(.036, .056), ancho=(.007, .011), alza=(.28, .55), caida=(.42, .62), giro=(-.6, .6), riza=(-.4, .4), capa=(.003, .010))
    return V, F, UV, K, N

def hacer_pelo(src, PIEL, malla):
    V, F, UV, K, N = pelo_datos(PIEL); o = malla("pelo", V, F, UV, "pelo"); ca = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, k in enumerate(K): ca.data[i].color = k
    o.data.normals_split_custom_set_from_vertices(N); return o      # normales redondeadas: el pelo se ilumina como un volumen
