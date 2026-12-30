"""Nada de calle vacía: busca los sitios donde el atleta no tendría nada que usar cerca y pone un módulo de parkour que quepa.
Todo va en la capa «parkour» (añadido, no es geometría real)."""
import math, random, numpy as np, shapely
from shapely.geometry import Point
R = 8.0; QUIERE = 4          # apoyos (bordes de 0,35 a 4,5 m) que debe haber a menos de R metros
H1, H2 = .35, 4.5
class Red:                   # rejilla de apoyos, para sumar sobre la marcha
    def __init__(s, COL, suelo):
        s.c = {}; s.suelo = suelo; s.v = {}
        for d in COL.values():
            for q in d['cajas']: s.mete(q[1], q[3], q[2]+q[5]/2); s.vol(q[1], q[3], q[4]/2, q[6]/2, q[7], q[2]-q[5]/2, q[2]+q[5]/2)
            for q in d['convexos']: p = np.array(q[1:]).reshape(-1, 3); a, b = p.min(0), p.max(0); s.mete((a[0]+b[0])/2, (a[2]+b[2])/2, b[1]); s.vol((a[0]+b[0])/2, (a[2]+b[2])/2, (b[0]-a[0])/2, (b[2]-a[2])/2, 0, a[1], b[1])
    def vol(s, x, z, hx, hz, g, y0, y1):
        R_ = math.hypot(hx, hz)
        for i in range(int((x-R_)//R), int((x+R_)//R)+1):
            for j in range(int((z-R_)//R), int((z+R_)//R)+1): s.v.setdefault((i, j), []).append((x, z, hx, hz, math.cos(g), math.sin(g), y0, y1))
    def libre(s, q, r):
        g = s.suelo(*q)
        for i in range(int((q[0]-r)//R), int((q[0]+r)//R)+1):
            for j in range(int((q[1]-r)//R), int((q[1]+r)//R)+1):
                for x, z, hx, hz, c, n, y0, y1 in s.v.get((i, j), ()):
                    if y0 > g+2.7 or y1 < g+.2: continue
                    dx, dz = q[0]-x, q[1]-z; u, w = abs(dx*c-dz*n)-hx, abs(dx*n+dz*c)-hz
                    if math.hypot(max(u, 0), max(w, 0)) < r: return False
        return True
    def mete(s, x, z, y): s.c.setdefault((int(x//R), int(z//R)), []).append((x, z, y))
    def cuantos(s, x, z):
        g = s.suelo(x, z); a, b = int(x//R), int(z//R)
        return sum(1 for i in (-1, 0, 1) for j in (-1, 0, 1) for q in s.c.get((a+i, b+j), ()) if H1 < q[2]-g < H2 and (q[0]-x)**2+(q[1]-z)**2 < R*R)
def rellena(COL, zona, cabe, suelo, caja, prisma, cable, OC, est, paso=3.0, azar=7, ocupa=None, porque=None):
    """cabe(q, r): ¿hay sitio libre de radio r en q? · ocupa(q, r): lo reserva"""
    rn = random.Random(azar); red = Red(COL, suelo); x0, z0, x1, z1 = zona.bounds; borde = OC.boundary; n = [0, 0]
    def bl(q, u, a, b, t, col=(.90,.89,.86), mat='hormigon', y0=0.0):
        v = np.array([-u[1], u[0]]); c = q+u*a+v*b; e = [suelo(*(c+u*i*t[0]/2+v*j*t[2]/2)) for i in (-1, 1) for j in (-1, 1)]; lo, hi = min(e), max(e); y = hi+y0
        caja('parkour', 'detalle', mat, (c[0], (y+t[1]+(lo-.12 if not y0 else y))/2, c[1]), (t[0], y+t[1]-(lo-.12 if not y0 else y), t[2]), tuple(u), col, True); red.mete(c[0], c[1], y+t[1]); red.vol(c[0], c[1], t[0]/2, t[2]/2, math.atan2(-u[1], u[0]), y, y+t[1])
    def ba(q, u, a0, b0, a1, b1, h, r=.03):
        v = np.array([-u[1], u[0]]); A, B = q+u*a0+v*b0, q+u*a1+v*b1; y = max(suelo(*A), suelo(*B)); cable('parkour', A, B, y+h, 'cromo_o', r); red.mete(*(A+B)/2, y+h)
        for P in (A, B): g = suelo(*P); prisma('parkour', 'detalle', 'cromo_o', (P[0], g-.1, P[1]), .045, .045, y+h+.13-g, 8, choca=True)
    # --- módulos, por radio que necesitan
    def serie(q, u):          # muretes que suben, para precisiones y zancadas
        for k, h in enumerate((.5, .75, 1.0, .75)): bl(q, u, -3.3+k*2.2, .5*(-1)**k, (.40, h, 2.2))
        ba(q, u, -2.2, -2.6, 2.2, -2.6, 2.55)
    def gato(q, u):           # dos muros enfrentados y salida por barra
        bl(q, u, 0, -1.5, (3.6, 2.3, .35), (.95,.95,.94)); bl(q, u, .6, 1.4, (3.6, 1.8, .35), (.95,.95,.94)); bl(q, u, -2.6, 1.4, (.8, .9, .8)); ba(q, u, 2.9, -1.4, 2.9, 1.2, 2.5)
    def cubos(q, u):          # mesa escalonada con hueco
        bl(q, u, -1.3, 0, (1.7, .55, 2.6)); bl(q, u, .5, 0, (1.3, 1.1, 2.6)); bl(q, u, 2.6, 0, (.45, .85, 2.6)); ba(q, u, -1.9, 2.1, 1.9, 2.1, .95)
    def barras(q, u):         # columpio de barras encadenadas
        for k, h in enumerate((2.45, 2.75, 2.45)): ba(q, u, -2.6+k*2.6, -1.2, -2.6+k*2.6, 1.2, h)
        bl(q, u, 0, 2.3, (4.2, .5, .45))
    def banca(q, u):          # banco corrido de hormigón y barandilla
        bl(q, u, 0, -.6, (3.0, .48, .5)); ba(q, u, -1.4, .7, 1.4, .7, .95)
    def par(q, u): bl(q, u, -.9, 0, (.45, .9, 1.7)); bl(q, u, 1.1, 0, (.45, .6, 1.7))
    def cubo(q, u): bl(q, u, 0, 0, (.75, rn.choice((.55, .75, .95)), .75))
    def pasa(q, u): ba(q, u, -.85, 0, .85, 0, rn.choice((.85, 1.05)))
    M = ((4.6, (serie, gato, cubos, barras)), (2.0, (banca, par)), (.95, (cubo, pasa)))
    P = [np.array((x, z)) for x in np.arange(x0+2, x1-2, paso) for z in np.arange(z0+2, z1-2, paso)]; rn.shuffle(P); quedan = []
    for vuelta, minimo in ((0, 1), (1, QUIERE), (2, QUIERE)):      # primero lo del todo vacío, con los módulos grandes
        for q in P:
            if red.cuantos(*q) >= minimo or not red.libre(q, 1.2) or not cabe(q, .95): continue
            a = borde.interpolate(borde.project(Point(q))); d = np.array((a.x-q[0], a.y-q[1])); L = np.hypot(*d); u = np.array((-d[1], d[0]))/L if .1 < L < 40 else np.array((1.0, 0.0))
            for r, F in (M if vuelta < 2 else M[1:]):
                if r > 1 and not (red.libre(q, r+.7) and cabe(q, r)): continue
                f = F[n[0] % len(F)]; f(q, u); n[0] += 1; est['relleno: '+f.__name__] += 1
                if ocupa: ocupa(q, r)
                break
    if porque:
        c = {}
        for q in P:
            if suelo(*q) > -50 and red.cuantos(*q) < 3 and red.libre(q, .1): m = porque(q, .95) or ('sin sitio' if not red.libre(q, 1.2) else 'otro'); c[m] = c.get(m, 0)+1
        print('  huecos que quedan y por qué:', c)
    return n[0]
