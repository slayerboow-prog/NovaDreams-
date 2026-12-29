"""Mecanismos del Foro: dos cámaras con puerta de losa, placas de peso, estatua y sillar que se empujan, palancas y la pasarela que emerge.
Cada pieza móvil va en su grupo (#N) y se apunta en MEC con su pivote; el juego la mueve (scripts/origins/mecanismos.gd)."""
import math, numpy as np
from mathutils import noise, Vector
import geo as G
from geo import R, block, wall, course, quoins, beam, solid, grid, hexa
MEC = []
def en(g, f):   # f() dibuja la pieza móvil g; sus cajas de colisión quedan en el mismo grupo
    n = len(G.COL); G.GR = '#%d' % g; f(); G.GR = ''; G.COL[n:] = [(*c[:7], g) for c in G.COL[n:]]
def camara(x0, y0, x1, y1, h, puertas):
    """Sala de piedra: paredes por dentro y por fuera con hueco en medio (por ahí sube la losa) y azotea con pretil."""
    t = .5; C = dict(S=((x0, y0), (x1, y0)), E=((x1, y0), (x1, y1)), N=((x1, y1), (x0, y1)), W=((x0, y1), (x0, y0)))
    I = dict(S=((x1 - t, y0 + t), (x0 + t, y0 + t)), E=((x1 - t, y1 - t), (x1 - t, y0 + t)), N=((x0 + t, y1 - t), (x1 - t, y1 - t)), W=((x0 + t, y0 + t), (x0 + t, y1 - t)))
    for s in 'SENW':
        a, b = C[s]; L = math.dist(a, b); ops = []
        for u, w, hh in puertas.get(s, ()): ops.append((u, 0, w, hh, 'aTq'))
        wall(a, b, 0, h, ops + [(u, h - 1.35, .5, .8, 'w') for u in ((L * .2, L * .8) if ops else (L * .3, L * .7))], .15, dirt=.7, moss=.25, back=.12, tono=.6)
        c, d = I[s]; M = math.dist(c, d); wall(c, d, 0, h, [(L - u - t, 0, w, hh, 'aTq') for u, w, hh in puertas.get(s, ())], -.3, dirt=.8, moss=.2, back=.12, mat='wall', tono=.6)
        for z, hh, dd in ((0, .42, .22), (h - .14, .24, .3), (h + .1, .2, .46)):
            if z: course(a, b, z, hh, dd, moss=.3)
            else:
                u0 = 0
                for u, w, _ in list(puertas.get(s, ())) + [(L + .3, .6, 0)]:
                    p = np.array(a) + (np.array(b) - a) / L * u0; q = np.array(a) + (np.array(b) - a) / L * min(L, u - w / 2 - .42)
                    if math.dist(p, q) > .3: course(p, q, 0, hh, dd, moss=.5)
                    u0 = u + w / 2 + .42
        course(a, b, h + .3, .42, .34, l=.9, moss=.3); course(a, b, h + .72, .12, .46, l=1.1, moss=.5)
        # colisión del muro, con sus huecos
        u0 = 0; du = (np.array(b) - a) / L; n = np.array([-du[1], du[0]])
        for u, w, hh in list(puertas.get(s, ())) + [(L, 0, 0)]:
            for za, zb, ua, ub in ((0, h, u0, u - w / 2), (hh, h, u - w / 2, u + w / 2)):
                if ub - ua < .05: continue
                p = np.array(a) + du * ua; q = np.array(a) + du * ub + n * t; solid(min(p[0], q[0]), min(p[1], q[1]), za, max(p[0], q[0]), max(p[1], q[1]), zb)
            u0 = u + w / 2
        p, q = np.array(a) - n * .15, np.array(b) + n * .2; solid(min(p[0], q[0]), min(p[1], q[1]), h, max(p[0], q[0]), max(p[1], q[1]), h + .84)
    for x, y, a, b in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)): quoins(x, y, a, b, 0, h)
    grid('trim', (x0 + t, y1 - t, h - .02), (1, 0, 0), (0, -1, 0), x1 - x0 - 2 * t, y1 - y0 - 2 * t, lambda p, u, v: (0, .5, .5, .1), step=.6)
    grid('floor', (x0, y0, h + .12), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0, lambda p, u, v: (0, .5, .5, .3), step=.6); solid(x0, y0, h - .1, x1, y1, h + .12)
def glifo(x, y, z, an, s=1.):   # signo de los Ancestrales en relieve: tres zancadas
    c, q = math.cos(an), math.sin(an)
    for d, l in ((-.3, .34), (0, .6), (.3, .34)): block(x + c * d * s, y + q * d * s, z + abs(d) * .55 * s, .13 * s, .07, l * s, 'floor', .015, an, (0, .1, .9, 0))
def losa(g, x, y, w, h, an):
    """Puerta: losa de una pieza con cerco y signo por las dos caras."""
    c, q = math.cos(an), math.sin(an); n = (-q, c)
    def f():
        block(x, y, .02, w, .2, h, 'trim', .035, an, (0, .5, .35, .1), 0)
        for s in (-1, 1):
            ox, oy = x + n[0] * s * .1, y + n[1] * s * .1
            for d in (-1, 1): block(ox + c * d * (w / 2 - .22), oy + q * d * (w / 2 - .22), .14, .16, .06, h - .5, 'trim', .015, an, (0, .3, .7, 0), 0)
            for zz in (.14, h - .5): block(ox, oy, zz, w - .6, .06, .16, 'trim', .015, an, (0, .3, .7, 0), 0)
            glifo(ox, oy, h * .36, an, 1.35)
        G.COL.append((x, y, h / 2, w, .24, h, an))
    en(g, f); MEC.append(dict(id=g, tipo='puerta', p=[x, y, 0], alto=h))
def placa(g, x, y, s, tipo):
    for a in range(4):   # cerco fijo, a ras
        dx, dy = ((s / 2 + .13, 0), (-s / 2 - .13, 0), (0, s / 2 + .13), (0, -s / 2 - .13))[a]; block(x + dx, y + dy, -.1, .24 if dx else s + .5, .24 if dy else s + .5, .125, 'trim', .02, 0, (0, .5, .8, .15), 0)
    def f():
        for i in (-1, 1):
            for j in (-1, 1): block(x + i * s / 4, y + j * s / 4, -.12, s / 2 - .015, s / 2 - .015, .21, 'floor', .025, 0, (0, .15, .85, 0), 0)
        for a in range(4): block(x + math.cos(a * math.pi / 2) * s * .24, y + math.sin(a * math.pi / 2) * s * .24, .085, s * .3, .09, .02, 'trim', .008, a * math.pi / 2, (0, .1, .1, 0), 0)
    en(g, f); MEC.append(dict(id=g, tipo=tipo, p=[x, y, 0], lado=s))
def estatua(g, x, y, f):
    d = np.load(f); P, N, T = d['P'], d['N'], d['T']; P = P * 1.02 + np.array([x, y, .5])
    def dib():
        block(x, y, .0, 1.3, 1.3, .16, 'trim', .035, 0, (0, .6, .5, .3), 0); block(x, y, .16, 1.12, 1.12, .24, 'trim', .03, 0, (0, .4, .6, .15), 0); block(x, y, .4, 1.22, 1.22, .11, 'trim', .03, 0, (0, .3, .6, .1), 0)
        for a in range(4): glifo(x + math.sin(a * math.pi / 2) * .56, y - math.cos(a * math.pi / 2) * .56, .19, a * math.pi / 2, .3)
        V = P[T].reshape(-1, 3); M = N[T].reshape(-1, 3); q = V - (x, y, 0)   # textura envuelta alrededor del cuerpo, sin costuras por cara
        a = np.arctan2(q[:, 0], -q[:, 1]).reshape(-1, 3); a[(a.max(1) - a.min(1) > math.pi)] %= 2 * math.pi; UV = np.stack([a.reshape(-1) * .3 / 2.2 + .1, V[:, 2] / 2.2], 1)
        G.add('trim', V, M, UV, np.arange(len(V)).reshape(-1, 3), [(0, .12 + .3 * max(0, 1 - (p[2] - .5) / .7), .62, .06 + .35 * max(0, noise.noise(Vector((p[0] * 1.3, p[1] * 1.3, p[2] * .9))) - .15)) for p in V])
        G.COL.append((x, y, .255, 1.3, 1.3, .51, 0)); G.COL.append((x, y, 1.45, .62, .5, 1.95, 0))
    en(g, dib); MEC.append(dict(id=g, tipo='peso', p=[x, y, 0], lado=1.3, alto=.51, kilos=3, nombre='estatua'))
def sillar(g, x, y):
    def dib():
        for z, h in ((0, .5), (.51, .52)):
            for i in (-1, 1): block(x + i * .315, y, z, .62, 1.25, h, 'trim', .045, 0, (0, .5 if z == 0 else .3, None, .35 if z else .2), .012)
        G.COL.append((x, y, .515, 1.25, 1.25, 1.03, 0))
    en(g, dib); MEC.append(dict(id=g, tipo='peso', p=[x, y, 0], lado=1.25, alto=1.03, kilos=2, nombre='sillar'))
def palanca(g, x, y, an):
    """Bancada de piedra con ranura y brazo de bronce y madera. El brazo gira sobre su eje."""
    c, q = math.cos(an), math.sin(an)
    for d in (-1, 1): block(x - q * d * .2, y + c * d * .2, 0, .95, .26, .62, 'trim', .03, an, (0, .5, .6, .15), 0, top=.9)
    block(x, y, 0, 1.15, .86, .12, 'trim', .03, an, (0, .6, .5, .3), 0); G.COL.append((x, y, .31, .95, .66, .62, an))
    def dib():
        p = np.array([x, y, .5]); u = np.array([-c * .5, -q * .5, .86]); n = np.array([-q, c, 0]); beam(p - u * .15, p + u * 1.0, .075, .09, 'iron'); beam(p + u * .98, p + u * 1.2, .06, .06, 'wood'); beam(p + u * 1.18 - n * .17, p + u * 1.18 + n * .17, .07, .07, 'wood'); beam(p - n * .3, p + n * .3, .11, .11, 'iron')
    en(g, dib); MEC.append(dict(id=g, tipo='palanca', p=[x, y, .5], eje=[-q, c, 0], dir=[c, q, 0]))
def pasarela(g0, xa, xb, n, bed, w=2.7):
    P = (xb - xa) / n
    for i in range(n):
        x = xa + (i + .5) * P
        def dib():
            l = P - .3
            for j in (-1, 0, 1): block(x, j * w / 3, -.32, l, w / 3 - .015, .32, 'floor' if j else 'trim', .035, 0, (0, .35, None, .3), .01)
            block(x, 0, -.56, l - .3, w - .4, .25, 'trim', .03, 0, (0, .5, .5, .3)); z = -.56; k = 0
            while z > bed - .6:
                h = min(.62, z - bed + .7); z -= h
                for j in (-1, 1): block(x + (.0 if k % 2 else j * .36), (j * .5 if k % 2 else 0), z, 1.42 if k % 2 else .7, .98 if k % 2 else 1.98, h - .015, 'trim', .035, 0, (0, .5, None, .45), .012)
                k += 1
            for j in (-1, 1): block(x, j * (w / 2 - .14), 0, .5, .24, .26, 'trim', .03, 0, (0, .3, .8, .1))
            G.COL.append((x, 0, -.28, l, w, .56, 0)); G.COL.append((x, 0, (bed - .6 - .56) / 2, 1.42, 1.98, -(bed - .6) - .56, 0))
        en(g0 + i, dib); MEC.append(dict(id=g0 + i, tipo='tramo', p=[x, 0, 0], orden=i))
def escala(cx, cy, r, a, bed, s):
    """Sillares escalonados para salir del foso trepando."""
    for k, (h, d) in enumerate(((1.35, -2.6), (2.75, -.9), (4.25, .8))): b = a + d / r; x, y = cx + r * math.cos(b), cy + r * math.sin(b); block(x, y, bed - .2, 1.7, 1.6, h + .2, 'trim', .06, b + math.pi / 2, (0, .55, None, .4), .04, col=True)
