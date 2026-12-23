"""LAS TRES AGUAS: lo que alimentaba el Obelisco. Cada mecanismo vive en la obra que le da sentido, y no hay dos iguales:
  la Galería de los Guardianes (peso) · la Clepsidra (tiempo) · el Castillo de Agua (compuerta, al otro lado del foso).
x este, y norte. Los cauces y las luces de la clepsidra salen en CAU y LUZ; el juego los mueve (scripts/origins/ruinas_agua.gd)."""
import math, numpy as np
from mathutils import noise, Vector
import geo as G, mecanismos as Q
from geo import R, block, wall, course, slabs, beam, solid, hexa
CAU, LUZ = [], []
def tapia(a, b, h, ops=(), t=.7, roto=0., tono=.6, z=0.):
    """Muro de dos caras con albardilla; fuera = derecha de a->b. roto: cuánto se ha desmoronado el remate."""
    a, b = np.array(a, float), np.array(b, float); L = math.dist(a, b); u = (b - a) / L; n = np.array([u[1], -u[0]]); an = math.atan2(u[1], u[0])
    c, d = b - n * t, a - n * t; O = [(q, 0, w, hh, 'aTq') for q, w, hh in ops]; I = [(L - q, 0, w, hh, 'aTq') for q, w, hh in ops]
    wall(a, b, z, h, O, .05, dirt=.7, moss=.35, back=t, tono=tono); wall(c, d, z, h, I, -.1, dirt=.7, moss=.3, back=.05, tono=tono)
    for p, q in ((b, c), (d, a)): wall(p, q, z, h, (), -1, dirt=.7, moss=.3, mat='rubble')
    q = 0
    while q < L - .05:
        l = min(R.uniform(.6, 1.1), L - q); m = a + u * (q + l / 2) - n * t / 2; k = noise.noise(Vector((q * .8 + a[0], a[1], 3)))
        block(m[0], m[1], z + h - .04, l - .015, t + (.12 if k > -roto else -.1), .26 if roto < .1 else .2 + max(0, k) * roto, 'trim', .04, an, (0, .4, None, .45), .012); q += l
    q = 0
    for o, w, hh in sorted(ops) + [(L, 0, 0)]:
        for s, e, z0 in ((q, o - w / 2, z), (o - w / 2, o + w / 2, z + hh)):
            if e - s > .05: m = a + u * (s + e) / 2 - n * t / 2; G.COL.append((m[0], m[1], (z0 + z + h + .16) / 2, e - s, t, z + h + .16 - z0, an))
        q = o + w / 2
def cascajo(x, y, r, n, z=0.):   # montón de derrumbe: sillares grandes abajo, menudos encima
    for i in range(n):
        a = R.random() * math.tau; d = r * math.sqrt(R.random()); s = R.uniform(.25, .6) * (1.25 - d / r * .6); block(x + d * math.cos(a), y + d * math.sin(a), z - .06, s * 1.4, s, s * .75, R.choice(('trim', 'rubble')), .06, R.random() * 3, (0, .65, None, .4), .05)
def cauce(p, q, w, ident, curva=False):
    """Reguera en el suelo, con bordillo a ras: seca hasta que su mecanismo despierta. El agua corre de p a q."""
    d = np.array(q, float) - p; L = np.linalg.norm(d); d /= L; n = np.array([-d[1], d[0]]); an = math.atan2(d[1], d[0]); k = max(1, round(L / 1.1))
    for i in range(k):
        m = np.array(p) + d * L * (i + .5) / k
        for s in (-1, 1): block(m[0] + n[0] * s * (w / 2 + .13), m[1] + n[1] * s * (w / 2 + .13), -.12, L / k - .012, .26, .17, 'trim', .02, an, (0, .45, .75, .25), .005)
        block(m[0], m[1], -.15, L / k - .01, w, .165, 'rubble', .01, an, (0, .9, .1, .3), 0)
    CAU.append(dict(tipo='llano', id=ident, a=[*p, .032], b=[*q, .032], w=w))
# ------------------------------------------------------------------ 1 · la Galería de los Guardianes
def guardian(f, M, zmin=-9, zmax=99):
    d = np.load(f); P, N, T = d['P'] * 1.02, d['N'], d['T']; z = P[T][:, :, 2].mean(1); T = T[(z > zmin) & (z < zmax)]; V = P[T].reshape(-1, 3); m = N[T].reshape(-1, 3)
    a = np.arctan2(V[:, 0], -V[:, 1]).reshape(-1, 3); a[(a.max(1) - a.min(1) > math.pi)] %= 2 * math.pi; UV = np.stack([a.reshape(-1) * .3 / 2.2 + .1, V[:, 2] / 2.2], 1)
    rot, o = np.array(M[0], float), np.array(M[1], float); W = V @ rot.T + o; G.add('trim', W, m @ rot.T, UV, np.arange(len(W)).reshape(-1, 3), [(0, .5, .5, .3 + .3 * noise.noise(Vector(tuple(p * .9)))) for p in W]); return W
def galeria(est):
    ys = (9.5, 7.5, 5.5); tapia((34, 10.6), (34, 4.4), 4.1, [(10.6 - y, 1.35, 2.75) for y in ys], roto=.5)
    for y in ys:
        block(34.78, y, 0, .2, 1.7, 3.0, 'trim', .03, 0, (0, .7, .3, .2)); solid(34.66, y - .85, 0, 34.9, y + .85, 3)
        Q.glifo(33.98, y, 3.05, math.pi / 2, .8)
    for y in (ys[0], ys[2]):   # peanas vacías: solo quedan los pies
        block(32.95, y, 0, 1.2, 1.2, .16, 'trim', .035, 0, (0, .6, .5, .3), 0); block(32.95, y, .16, 1.05, 1.05, .34, 'trim', .03, 0, (0, .4, .6, .25), 0); solid(32.35, y - .6, 0, 33.55, y + .6, .5); guardian(est, (np.eye(3), (32.95, y, .5)), zmax=.42 if y > 8 else .7)
    c, s = math.cos(.5), math.sin(.5)   # uno yace en el suelo, partido
    W = guardian(est, (np.array([[c, 0, s], [s, 0, -c], [0, 1, 0]]) @ np.eye(3), (29.2, 10.4, .26)), zmin=.5); G.casco(W); cascajo(31.4, 11.4, .6, 5)
    x = 32.
    while x > 26.7:   # carriles gastados por los que se arrastraban
        for v in (-.86, .86): block(x - .5, 7.5 + v, -.1, .98, .2, .135, 'trim', .02, 0, (0, .7, .2, .2), .005)
        x -= 1.
    # la esquina que se vino abajo: de ahí salió el sillar suelto
    tapia((28.3, 14.4), (28.3, 12.2), 1.5, roto=.9); cascajo(27.4, 11.4, .8, 7); block(27.35, 13.1, -.05, .95, .8, .62, 'trim', .06, .3, (0, .5, None, .4), .04, col=True)
    cauce((20, 9.15), (20, 6.95), .5, 304)
# ------------------------------------------------------------------ 2 · la Clepsidra
CL = (8.5, 5.2); FI = math.atan2(5.2, -11.5)
def clepsidra(g):
    x0, y0 = CL; Q.placa(g, x0, y0, 1.5, 'reloj'); n = 11
    for i in range(n):   # ábside: alto detrás y roído hacia las puntas
        a = FI + math.radians(-82 + 164 * (i + .5) / n); c, s = math.cos(a), math.sin(a); top = 3.1 - 2.3 * abs((i + .5) / n * 2 - 1) ** 1.7 + R.uniform(-.25, .25); z = 0; l = 2.75 * math.radians(164 / n) + .02
        while z < top: h = min(.5, max(.25, top - z)); block(x0 + 2.75 * c, y0 + 2.75 * s, z - (.05 if z == 0 else 0), l - .012, .55, h - .01, 'trim', .035, a + math.pi / 2, (0, .55 if z < .6 else .3, None, .3), .012); z += h
        G.COL.append((x0 + 2.75 * c, y0 + 2.75 * s, z / 2, l, .55, z, a + math.pi / 2))
    c, s = math.cos(FI), math.sin(FI); an = FI + math.pi / 2; q = lambda r, t: (x0 + c * r - s * t, y0 + s * r + c * t)
    px, py = q(2.05, 0); block(px, py, -.05, 1.5, .95, .4, 'trim', .04, an, (0, .6, .5, .35), 0); block(px, py, .35, 1.15, .7, 2.15, 'trim', .04, an, (0, .35, .7, .15), 0); block(px, py, 2.5, 1.4, .9, .22, 'trim', .04, an, (0, .3, .6, .35), 0)
    G.COL += [(px, py, .17, 1.5, .95, .36, an), (px, py, 1.5, 1.15, .7, 2.4, an)]; Q.glifo(*q(1.72, 0), 2.74, an, .8)
    for i in range(7):   # siete marcas: una por segundo
        z = .55 + i * .26; qx, qy = q(1.69, 0); block(qx, qy, z, .74, .05, .05, 'floor', .01, an, (0, .1, .9, 0), 0); LUZ.append([*q(1.665, 0), z + .14, an])
    for t in (-1, 1):   # tinajas de piedra por las que pasaba el agua
        qx, qy = q(1.75, t * 1.15); block(qx, qy, 0, .62, .62, .5, 'trim', .08, an + .2 * t, (0, .6, None, .4), .02, col=True, top=1.2); block(qx, qy, .5, .74, .74, .1, 'trim', .03, an + .2 * t, (0, .3, None, .2), .01)
    e = np.array(q(-1.15, 0)); o = np.array((20., 0)); u = (o - e) / math.dist(o, e); cauce(tuple(e), tuple(o - u * 6.95), .5, 314); cauce((29.5, 0), (26.95, 0), .5, 314)
def cadena(g, x, y, zt=5.35):
    """Tirador de contrapeso: cadena de bronce que cuelga del techo, con travesaño."""
    block(x, y, zt - .3, .7, .34, .28, 'trim', .03, 0, (0, .5, .5, .1), 0)
    def dib():
        z = 1.62; i = 0
        while z < zt + .5:
            for s in (-1, 1): beam((x + s * .035 * (i % 2), y + s * .035 * ((i + 1) % 2), z), (x + s * .035 * (i % 2), y + s * .035 * ((i + 1) % 2), z + .15), .022, .022, 'iron')
            z += .125; i += 1
        beam((x - .26, y, 1.6), (x + .26, y, 1.6), .06, .06, 'wood'); beam((x - .06, y, 1.6), (x + .06, y, 1.6), .1, .1, 'iron')
    Q.en(g, dib); Q.MEC.append(dict(id=g, tipo='palanca', estilo='cadena', p=[x, y, .5], eje=[1, 0, 0], dir=[0, 1, 0]))
# ------------------------------------------------------------------ 3 · el Castillo de Agua
YC = -2.3
def rueda(g, x, y, z):
    block(x + .33, y, z - 1.15, .5, .8, 1.75, 'trim', .04, 0, (0, .4, .6, .25), 0); solid(x + .08, y - .4, z - 1.15, x + .58, y + .4, z + .6); block(x + .33, y, z + .6, .62, .95, .16, 'trim', .03, 0, (0, .3, .6, .4), 0)
    def dib():
        c = lambda a, r: (x - .1, y + r * math.cos(a), z + r * math.sin(a))
        for i in range(14): beam(c(math.tau * i / 14, .43), c(math.tau * (i + 1.08) / 14, .43), .055, .055, 'iron')
        for i in range(3): beam(c(math.pi * i / 3, .43), c(math.pi * i / 3 + math.pi, .43), .045, .045, 'iron')
        beam((x - .16, y, z), (x + .1, y, z), .13, .13, 'iron')
    Q.en(g, dib); Q.MEC.append(dict(id=g, tipo='palanca', estilo='rueda', p=[x, y, z], eje=[-1, 0, 0], dir=[1, 0, 0]))
def castillo():
    slabs(54.6, -7.4, 57.9, 6, 0, lambda x, y: noise.noise(Vector((x * .3, y * .3, 8))) < .3 or abs(y) < 1.3, s=1.1); slabs(58.8, -9.3, 69.4, 5.8, 0, lambda x, y: noise.noise(Vector((x * .23, y * .23, 2))) < .24, s=1.05)
    # la fachada: puerta con reja en el centro y un lienzo caído al sur
    tapia((58, 6), (58, 2.1), 4.0, roto=.3); tapia((58, 2.1), (58, -2.1 + .6), 5.7, [(2.1, 2.3, 3.0)]); tapia((58, -1.5), (58, -4.1), 3.9, roto=.5); tapia((58, -4.1), (58, -7), 1.85, roto=.9); tapia((58, -7), (58, -9.5), 3.3, roto=.8)
    for y in (1.75, -1.75 + .3): block(57.9, y, 0, .5, .55, 3.5, 'trim', .04, 0, (0, .5, .5, .25)); block(57.85, y, 3.5, .62, .7, .26, 'trim', .03, 0, (0, .3, .6, .3)); solid(57.65, y - .28, 0, 58.05, y + .28, 3.7)
    for y in (-.9, 0, .9): Q.glifo(57.96, y, 4.15, math.pi / 2, .75)
    def reja():
        for i in range(8): beam((58.35, -1.05 + i * .3, .03), (58.35, -1.05 + i * .3, 3.0), .05, .05, 'iron')
        for z in (.5, 1.3, 2.1, 2.8): beam((58.35, -1.12, z), (58.35, 1.12, z), .06, .04, 'iron')
        G.COL.append((58.35, 0, 1.5, .14, 2.3, 3.0, 0))
    Q.en(331, reja); Q.MEC.append(dict(id=331, tipo='puerta', p=[58.35, 0, 0], alto=2.7))
    # la brecha: se sube por lo que cayó fuera y se baja por lo que cayó dentro
    for x, y, a, b, h, r in ((56.9, -5.4, 1.3, 1.5, .95, .12), (55.9, -6.5, 1.1, .9, .5, .5), (59.7, -5.6, 1.3, 1.4, .9, -.2), (60.8, -4.9, .8, .7, .45, .7)): block(x, y, -.05, a, b, h, 'trim', .06, r, (0, .5, None, .4), .04, col=True)
    cascajo(57., -7.2, .9, 8); cascajo(59.9, -7, .9, 9); cascajo(56.8, -3.4, .7, 6)
    # el patio, cerrado por la torre y las casas
    tapia((69.5, 6), (69.5, 0), 4.2, roto=.4); tapia((69.5, -5), (69.5, -9.5), 4.2, roto=.4); tapia((69.5, -9.5), (65.9, -9.5), 4.2, roto=.4); tapia((66.9, 6), (69.5, 6), 4.2, roto=.4)
    # el arca: el depósito al pie de la torre
    zt = 3.4
    wall((65.5, .1), (65.5, -4.7), 0, zt, (), .1, dirt=.8, moss=.5); wall((70, .1), (65.5, .1), 0, zt, (), .1, dirt=.8, moss=.4); wall((65.5, -4.7), (70, -4.7), 0, zt, (), .1, dirt=.8, moss=.4); G.grid('floor', (65.5, -4.7, zt), (1, 0, 0), (0, 1, 0), 4.5, 4.8, lambda p, u, v: (0, .6, .5, .35), step=.6); solid(65.5, -4.7, 0, 70, .1, zt)
    course((65.5, .1), (65.5, -4.7), 0, .5, .3, moss=.6); course((65.5, -4.7), (70, -4.7), 0, .5, .3, moss=.5); course((70, .1), (65.5, .1), 0, .5, .3, moss=.5)
    for y in (YC - 1.45, YC + 1.45): Q.glifo(65.46, y, 1.1, math.pi / 2, 1.5)
    for y in (YC - .78, YC + .78):   # reguera sobre el arca y marco de la compuerta
        x = 66.
        while x < 69.9: block(x + .5, y, zt - .06, .98, .3, .2, 'trim', .03, 0, (0, .5, None, .5), .01); x += 1.
        block(65.72, y, zt - .4, .42, .42, 2.5, 'trim', .035, 0, (0, .4, .5, .3), 0); solid(65.5, y - .21, zt - .4, 65.94, y + .21, zt + 2.1)
    block(65.72, YC, zt + 2.1, .55, 2.3, .34, 'trim', .04, 0, (0, .35, .6, .4), 0); solid(65.45, YC - 1.15, zt + 2.1, 66, YC + 1.15, zt + 2.44)
    block(69.85, YC, zt, .4, 1.3, 1.1, 'trim', .06, 0, (0, .6, .5, .5), 0); block(69.6, YC, zt + .45, .3, .5, .35, 'trim', .08, 0, (0, .9, .2, .5), 0); solid(69.6, YC - .65, zt, 70, YC + .65, zt + 1.1)
    def comp():
        block(65.72, YC, 2.98, .16, 1.16, 1.5, 'trim', .03, 0, (0, .5, .3, .4), 0); Q.glifo(65.62, YC, 3.5, math.pi / 2, .7); G.COL.append((65.72, YC, 3.75, .18, 1.2, 1.55, 0))
    Q.en(332, comp); Q.MEC.append(dict(id=332, tipo='puerta', p=[65.72, YC, 3], alto=1.7)); rueda(330, 69.3, -3.95, zt + 1.12)
    # el canal: del arca al foso, por encima de la fachada
    zc = 3.0
    for a, b in ((58.7, 62.1), (62.1, 65.5), (54.7, 58.)):
        op = [((b - a) / 2, 0, b - a - 1.1, (b - a - 1.1) / 2 + .35, 'aTq')]; wall((a, YC - .8), (b, YC - .8), .95, zc - .95, op, -1, dirt=.7, moss=.45, back=1.6); wall((b, YC + .8), (a, YC + .8), .95, zc - .95, op, -1, dirt=.7, moss=.45, back=.1)
        slabs(a, YC - .5, b, YC + .5, zc, None, s=.8); solid(a, YC - .8, zc - .45, b, YC + .8, zc)
        for v in (-.64, .64):
            x = a
            while x < b - .05: l = min(1.0, b - x); block(x + l / 2, YC + v, zc - .02, l - .015, .34, .36 if R.random() > .15 else .16, 'trim', .035, 0, (0, .4, None, .5), .012); x += l
            solid(a, YC + v - .17, zc, b, YC + v + .17, zc + .32)
    wall((54.7, YC + .8), (54.7, YC - .8), .95, zc - 1.0, (), -1, dirt=.8, moss=.5, mat='rubble')
    for x, w in ((54.98, .56), (57.75, .5), (58.95, .5), (62.1, 1.1), (65.25, .5)):
        z = -.1
        while z < 1.4: block(x, YC, z, w, 1.62, .5, 'trim', .035, 0, (0, .6, None, .5), .012); z += .51
        solid(x - w / 2, YC - .8, 0, x + w / 2, YC + .8, zc - .45)
    # la subida: tambores de una columna y un contrafuerte partido, hasta saltar al arca
    for x, y, r, h in ((62.4, 4.3, .72, 1.05), (64.8, 4.5, .68, 2.05)):
        z = 0
        while z < h - .05: n = 14; hh = min(.72, h - z); [hexa([(x + q * math.cos(t), y + q * math.sin(t), zz) for zz in (z, z + hh - .015) for q, t in ((.02, math.tau * i / n), (r, math.tau * i / n), (r, math.tau * (i + 1) / n), (.02, math.tau * (i + 1) / n))], .02, 'trim', (0, .5, .5, .35), .004) for i in range(n)]; z += hh
        G.cono(x, y, 0, h, r, r)
    wall((66.3, 2.6), (68.8, 2.6), 0, 2.85, (), -.2, dirt=.8, moss=.5, mat='rubble'); wall((66.3, 4.9), (66.3, 2.6), 0, 2.85, (), -.2, dirt=.8, moss=.5, mat='rubble'); wall((68.8, 2.6), (68.8, 4.9), 0, 2.85, (), -.2, dirt=.8, moss=.5, mat='rubble'); wall((68.8, 4.9), (66.3, 4.9), 0, 2.85, (), -.2, dirt=.8, moss=.5, mat='rubble')
    for i in range(3):
        for j in range(3): block(66.72 + i * .83, 3.0 + j * .76, 2.75, .82, .75, .17, 'trim', .035, 0, (0, .5, None, .5), .01)
    for z, e in ((0, .16), (1.3, .08)):   # es el arranque de un arco: zócalo, imposta y dovelas que aún vuelan
        for p, q in (((68.8, 2.6), (68.8, 4.9)), ((66.3, 4.9), (66.3, 2.6)), ((66.3, 2.6), (68.8, 2.6))): course(p, q, z, .34 if z == 0 else .2, .2 + e, moss=.6)
    for i in range(3): t0, t1 = math.pi - i * .24, math.pi - (i + 1) * .24 + .02; f = lambda r, t, x: (x, 1.75 - 0 + r * math.cos(t) * -1, 1.7 + r * math.sin(t)); hexa([f(r, t, x) for x in (66.6, 67.5) for r, t in ((.9, t0), (.9, t1), (1.45, t1), (1.45, t0))], .04, 'trim', (0, .4, None, .4), .01)
    for x, y, h in ((68.45, 4.55, .75), (67.6, 4.6, .42), (68.5, 3.75, .3)): block(x, y, 2.9, .7, .6, h, 'trim', .06, .1, (0, .4, None, .5), .03, col=True)
    solid(66.3, 2.6, 0, 68.8, 4.9, 2.9); solid(66.12, 2.42, 0, 68.98, 4.9, .34); solid(66.2, 2.5, 1.3, 68.9, 4.9, 1.5); solid(65.35, -4.85, 0, 70, .25, .45); solid(66.6, 1.95, 1.75, 67.5, 2.6, 2.45); cascajo(65.7, 2.4, .7, 7)
    # lavadero junto a la casa y andamio abandonado de los que quisieron arreglarlo
    for p, q in (((60.4, -7.75), (65, -7.75)), ((65, -7.75), (65, -9.2)), ((60.4, -9.2), (60.4, -7.75))): course(p, q, -.05, .62, .36, l=.9, moss=.5)
    solid(60.4, -7.95, 0, 65.2, -7.6, .55); solid(60.2, -9.4, 0, 60.6, -7.6, .55); solid(64.8, -9.4, 0, 65.2, -7.6, .55); CAU.append(dict(tipo='llano', id=330, a=[60.6, -8.6, .4], b=[64.8, -8.6, .4], w=1.45, espera=2.6))
    for x in (66.2, 68.9):
        for y in (-5.2, -6.6): beam((x, y, -.1), (x, y, 3.0), .11, .11)
        beam((x, -5.0, 2.1), (x, -6.9, 2.1), .09, .09)
    for y in (-5.3, -5.75, -6.2): beam((65.9, y, 2.19), (69.2, y, 2.19 + (.0 if y > -6 else -.0)), .4, .06)
    beam((66.2, -6.6, .2), (68.9, -6.6, 2.0), .07, .07); solid(65.9, -6.42, 2.1, 69.2, -5.08, 2.22); beam((65.2, -7.1, 0), (66.6, -6.5, 2.2), .3, .07)
    CAU.extend([dict(tipo='llano', id=330, a=[69.5, YC, zt + .12], b=[65.5, YC, zt + .12], w=1.24, espera=.6), dict(tipo='llano', id=330, a=[65.5, YC, zc + .16], b=[54.68, YC, zc + .16], w=.96, espera=1.3), dict(tipo='salto', id=330, a=[54.66, YC, zc + .16], b=[53.7, YC, -5.9], w=.96, espera=3.0)])
def todo(est): galeria(est); clepsidra(311); cadena(314, 32.4, 1.9); castillo()
