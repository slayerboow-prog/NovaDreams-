## Pelo del atleta: casquete pegado al cráneo y mechones en tarjetas curvas, por capas (nuca y laterales cortos, coronilla
## revuelta y flequillo). Lo ejecuta montar.py. UV: 4 columnas de mechón; la V va de la raíz (1) a la punta (0).
def hacer_pelo(src, PIEL, malla):
    rnd = random.Random(7); C = Vector((0, -.018, 1.815))   # centro del cráneo
    top = max(v.co.z for v in src.data.vertices)
    def suelo(d): h, n, *_ = PIEL.ray_cast(C + d * .3, -d); return h, n
    def linea(d):   # >0 dentro del nacimiento del pelo; medido en altura angular según el lado
        az = math.atan2(d.x, -d.y); el = math.asin(max(-1, min(1, d.z))); a = abs(az)
        lim = np.interp(a, [0, .5, .80, .95, 1.12, 1.42, 1.62, 1.9, 2.3, 3.15], [.42, .40, .33, .10, -.34, -.34, -.04, -.45, -.80, -.95]); return el - lim, a
    V, F, UV, K = [], [], [], []
    # casquete: esfera proyectada sobre la cabeza
    nu, nv = 56, 26; ix = {}
    for j in range(nv):
        for i in range(nu):
            az = i / nu * math.tau; el = math.pi / 2 - j / (nv - 1) * 2.35; d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el))); h, n = suelo(d); k, a = linea(d)
            if h is None or k < .0: continue
            ix[j, i] = len(V); V.append(h + d * (.0015 + .006 * st(0, .35, k))); UV.append((.02 + (i % 8) / 8 * .2, .55 + .3 * (j % 2))); K.append(st(-.03, .1, k))
    for j in range(nv - 1):
        for i in range(nu):
            q = [ix.get(x) for x in ((j, i), (j + 1, i), (j + 1, (i + 1) % nu), (j, (i + 1) % nu))]
            if None not in q: F.append(q)
    ncas = len(V)
    REM = Vector((.018, .045, 0))   # remolino de la coronilla
    def mechon(d, largo, ancho, alza, caida, giro, riza, capa):
        h, n = suelo(d)
        if h is None: return
        nor = (n * .35 + d * .65).normalized(); p = h + nor * (.002 + capa)
        rad = Vector((p.x - REM.x, p.y - REM.y, 0)); rad = rad.normalized() if rad.length > .01 else Vector((0, -1, 0)); t = rad - nor * rad.dot(nor); t = (t.normalized() if t.length > .05 else (Vector((0, 0, -1)) - nor * -nor.z).normalized()); t = Matrix.Rotation(giro, 3, nor) @ t
        g = (t + nor * alza).normalized(); N = 6; paso = largo / (N - 1); pts = [p.copy()]; ns = [nor]
        for s in range(1, N):
            q = pts[-1] + g * paso; dd = (q - C); hh, nn = suelo(dd.normalized()); m = (.004 + capa) * (1 if s < N - 1 else .8)
            if hh is not None and (q - C).length < (hh - C).length + m: q = C + dd.normalized() * ((hh - C).length + m)
            g = (q - pts[-1]).normalized(); pts.append(q); ns.append((q - C).normalized()); g = (g + Vector((0, 0, -1)) * caida + Matrix.Rotation(riza, 3, ns[-1]) @ g * .6).normalized()
        b0 = len(V); u0 = rnd.randrange(4) / 4; inv = rnd.random() < .5
        for s, (q, no_) in enumerate(zip(pts, ns)):
            tg = (pts[min(s + 1, N - 1)] - pts[max(s - 1, 0)]).normalized(); l = tg.cross(no_).normalized(); f = s / (N - 1); w = ancho * (.75 + .35 * math.sin(math.pi * min(1, f * 1.15 + .1))) * (1 - .55 * f ** 3)
            for e in (-1, 0, 1): V.append(q + l * e * w / 2 - no_ * (abs(e) * w * .17)); UV.append((u0 + (.125 + (e if not inv else -e) * .118), 1 - f)); K.append(.45 + .55 * min(1, f * 1.6) if capa > .004 else .3 + .5 * f)
        for s in range(N - 1):
            for c in (0, 1): a = b0 + s * 3 + c; F.append([a, a + 1, a + 4, a + 3])
    def lanza(n, sel, **k):
        hechos, inten, pts = 0, 0, []
        while hechos < n and inten < n * 60:
            inten += 1; z = rnd.uniform(-.75, 1); az = rnd.uniform(0, math.tau); r = math.sqrt(1 - z * z); d = Vector((math.sin(az) * r, -math.cos(az) * r, z)); q, a = linea(d)
            if q < .03 or not sel(d, q, a): continue
            if any((d - x).length < k["sep"] for x in pts): continue
            pts.append(d); hechos += 1; v = lambda x: rnd.uniform(*k[x]); mechon(d, v("largo"), v("ancho"), v("alza"), v("caida"), v("giro"), v("riza"), v("capa"))
        print("mechones", hechos)
    # 1 nuca y laterales cortos y pegados  2 capa media  3 coronilla revuelta  4 flequillo que cae sobre la frente
    lanza(460, lambda d, q, a: d.z < .55 and a > .8, sep=.058, largo=(.020, .034), ancho=(.009, .014), alza=(.10, .22), caida=(.20, .34), giro=(-.4, .4), riza=(-.15, .15), capa=(.001, .004))
    lanza(330, lambda d, q, a: d.z > .20, sep=.066, largo=(.032, .050), ancho=(.009, .015), alza=(.28, .50), caida=(.30, .50), giro=(-.7, .7), riza=(-.3, .3), capa=(.003, .008))
    lanza(260, lambda d, q, a: d.z > .45, sep=.070, largo=(.038, .060), ancho=(.008, .014), alza=(.45, .80), caida=(.34, .55), giro=(-1.0, 1.0), riza=(-.4, .4), capa=(.006, .013))
    lanza(90, lambda d, q, a: a < .95 and .03 < q < .30, sep=.045, largo=(.036, .058), ancho=(.008, .013), alza=(.40, .65), caida=(.45, .65), giro=(-.8, .8), riza=(-.35, .35), capa=(.003, .009))
    o = malla("pelo", V, F, UV, "pelo"); ca = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, k in enumerate(K): ca.data[i].color = (k, 0 if i < ncas else 1, 0, 1)
    # normales redondeadas: el pelo se ilumina como un volumen
    o.data.normals_split_custom_set_from_vertices([((v.co - C).normalized() * .88 + v.normal * .12 * (1 if v.normal.dot(v.co - C) > 0 else -1)).normalized() for v in o.data.vertices]); return o
