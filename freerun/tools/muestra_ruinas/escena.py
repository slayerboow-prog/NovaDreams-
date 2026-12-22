"""Muestra de acabado: plaza de la ciudad antigua. blender -b --python escena.py -- <modelos> <cielo.hdr> <salida> [muestras]"""
import bpy, sys, os, math, json, time, numpy as np, bmesh
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
import geo as G
from geo import R, block, wall, house, course, slabs, steps, beam, hexa, solid, grid, quoins, tiles, hip
MOD, SKY, OUT = sys.argv[sys.argv.index('--') + 1:][:3]; SMP = int(sys.argv[-1]) if sys.argv[-1].isdigit() else 48; t0 = time.time()
bpy.ops.wm.read_factory_settings(use_empty=True)
WAT = -1.75
# ---------- suelo de la plaza, muelle y canal
gm = lambda p, u, v: (0, .5, .5, max(0, .5 + noise.noise(Vector((p[0] * .2, p[1] * .2, 9))) * .7))
grid('ground', (-50, -6.6, -.06), (1, 0, 0), (0, 1, 0), 100, 34, gm, step=.9, amp=.02); grid('ground', (-50, -34, -.06), (1, 0, 0), (0, 1, 0), 100, 21.2, gm, step=1.2, amp=.03)
slabs(-7.2, -6.3, 6.2, 10.6, 0, lambda x, y: noise.noise(Vector((x * .22, y * .22, 1))) < .34)
slabs(-4, 10.6, 3, 14, 0)
slabs(-14, -15.6, 14, -13.1, 0, lambda x, y: noise.noise(Vector((x * .3, y * .3, 5))) < .25)
wall((-50, -6.6), (50, -6.6), -3, 2.9, plaster=-1, dirt=.9, moss=.55, mat='rubble', ops=[(36.4, .3, 1.7, 2.0, 'a'), (63.5, .3, 1.7, 2.0, 'a')]); wall((50, -12.8), (-50, -12.8), -3, 2.9, plaster=-1, dirt=.9, moss=.5, mat='rubble')
course((-50, -6.5), (50, -6.5), -.12, .26, .62, l=1.2, moss=.45); course((-50, -12.9), (50, -12.9), -.12, .26, .62, l=1.2, moss=.45)
grid('ground', (-50, -12.9, -2.9), (1, 0, 0), (0, 1, 0), 100, 6.4, lambda *a: (0, .9, .5, .6), step=1.2, amp=.08)
solid(-34, -6.8, -3, 34, 40, 0); solid(-34, -30, -3, 34, -12.6, 0); solid(-34, -13, -3.4, 34, -6, -2.9)
# puente
def puente(x, w):
    y0, y1 = -13.1, -6.3; r = 2.3; cy = (y0 + y1) / 2
    for s, a, b in ((1, (x + w / 2, y0), (x + w / 2, y1)), (-1, (x - w / 2, y1), (x - w / 2, y0))): wall(a, b, -2.9, 3.05, [(3.4, 0, 2 * r, 2.55, 'aT')], -1, dirt=.8, moss=.4, back=w / 2 + .02)
    slabs(x - w / 2 - .1, y0, x + w / 2 + .1, y1, .2)
    for s in (-1, 1):
        for yy in (y0 + .2, y1 - .2): block(x + s * w / 2, yy, 0, .5, .5, 1.15, col=True); block(x + s * w / 2, yy, 1.15, .6, .6, .12); block(x + s * w / 2, yy, 1.27, .42, .42, .3, top=.2)
        course((x + s * w / 2, y0 + .45), (x + s * w / 2, y1 - .45), .2, .5, .28, l=.9); course((x + s * w / 2, y0 + .4), (x + s * w / 2, y1 - .4), .7, .13, .38, l=1.2, moss=.3); solid(x + s * w / 2 - .17, y0, .1, x + s * w / 2 + .17, y1, .83)
    solid(x - w / 2, y0 - .2, -.1, x + w / 2, y1 + .2, .2); steps(x, y0 - .45, 0, .2, w, .4, math.pi / 2); steps(x, y1 + .45, 0, .2, w, .4, -math.pi / 2)
puente(1.2, 3.4)
# ---------- casas (todas distintas)
house(-13.6, -1.6, -7.2, 5.4, 0, [3.5, 3.1], 'hip', 1.7, (.35, 1.15), tono=.4, dent=True, moss=.25,
      S=[(1.5, 1.1, .9, 1.3, 'wa'), (4.7, 1.1, .9, 1.3, 'wa'), (1.5, 4.5, .85, 1.35, 'ws'), (3.2, 4.5, .85, 1.35, 'ws'), (4.9, 4.5, .85, 1.35, 'ws')],
      E=[(1.5, 1.1, .9, 1.3, 'wa'), (3.6, .1, 1.35, 2.5, 'dba'), (5.7, 1.1, .9, 1.3, 'wa'), (1.4, 4.5, .85, 1.35, 'ws'), (3.6, 3.62, 1.2, 2.3, 'dbn'), (5.8, 4.5, .85, 1.35, 'ws')])
house(6.4, -3.6, 13.4, 1.6, 0, [3.9], 'flat', pl=(.75,), tono=.15, moss=.3, S=[(1.7, 1.2, 1, 1.5, 'ws'), (4.6, 1.2, 1, 1.5, 'ws')], W=[(1.3, .1, 1.3, 2.5, 'da'), (3.6, 1.2, 1.1, 1.4, 'wa')], N=[(3, 1.2, .9, 1.3, 'w')])
house(5.6, 4.6, 12.8, 11.8, 0, [3.9, 3.3, 3.0], 'hip', 1.5, (-.1, .2, 1.1), tono=.6, dent=True, moss=.25,
      W=[(1.35, .1, 1.7, 2.9, 'aT'), (3.6, .1, 1.7, 2.9, 'aT'), (5.85, .1, 1.7, 2.9, 'aT'), (1.35, 5, .95, 1.6, 'wa'), (3.6, 5, .95, 1.6, 'wa'), (5.85, 5, .95, 1.6, 'wa'), (1.7, 8.3, .8, 1.3, 'ws'), (5.5, 8.3, .8, 1.3, 'ws')],
      S=[(1.6, 5, .95, 1.6, 'wa'), (4.4, 5, .95, 1.6, 'wa'), (1.6, 8.3, .8, 1.3, 'ws'), (4.4, 8.3, .8, 1.3, 'ws'), (5.4, 1.2, .8, 1.3, 'w')])
house(-13.2, 7.4, -5.6, 14.6, 0, [3.3, 2.7], 'flat', pl=(.1, .95), tono=.15, moss=.3, E=[(1.4, 1.1, .9, 1.2, 'w'), (5.6, 4.1, .8, 1.2, 'ws')], S=[(5.6, .1, 1.2, 2.3, 'dn'), (2.6, 4.1, .8, 1.2, 'ws'), (5, 4.1, .8, 1.2, 'ws')])
house(16.4, -4, 23.4, 3, 0, [3.6, 3.2], 'hip', 1.7, (.4, 1.1), tono=.6, S=[(2, 1.1, .9, 1.3, 'ws'), (5, 1.1, .9, 1.3, 'ws'), (2, 4.6, .85, 1.3, 'ws'), (5, 4.6, .85, 1.3, 'ws')], W=[(2, 4.6, .85, 1.3, 'ws'), (4.6, 4.6, .85, 1.3, 'ws')])
house(-25, -3.4, -17, 3.6, 0, [3.4], 'flat', pl=(.8,), tono=.4, S=[(2, 1.1, .9, 1.3, 'ws'), (6, 1.1, .9, 1.3, 'ws')], E=[(3.5, .1, 1.2, 2.4, 'dba')])
house(-22.6, 5, -15.4, 12, 0, [3.5, 3.0, 2.8], 'hip', 1.6, (.1, .9, 1.1), tono=.15, S=[(2, 4.6, .9, 1.4, 'wa'), (5.2, 4.6, .9, 1.4, 'wa'), (2, 7.6, .8, 1.3, 'ws'), (5.2, 7.6, .8, 1.3, 'ws')], E=[(2, 4.6, .9, 1.4, 'wa'), (5, 7.6, .8, 1.3, 'ws')])
house(24, -24, 31, -17, 0, [3.5, 3.0], 'hip', 1.6, (.4, 1.1), tono=.15, N=[(2, 4.4, .85, 1.3, 'ws'), (5, 4.4, .85, 1.3, 'ws'), (3.5, .1, 1.2, 2.4, 'dba')], W=[(2, 4.4, .85, 1.3, 'ws'), (5, 4.4, .85, 1.3, 'ws')])
house(-31, -23, -23, -16.5, 0, [3.4, 2.8], 'flat', pl=(.3, 1), tono=.6, N=[(2, 4.2, .85, 1.3, 'ws'), (5.5, 4.2, .85, 1.3, 'ws')], E=[(2, 4.2, .85, 1.3, 'ws'), (4.6, 1.1, .85, 1.3, 'wa')])
puente(27, 3.0)
# soportal de la casa alta: fondo y arcos
wall((7.4, 11.4), (7.4, 5), 0, 3.6, [(3.1, .1, 1.3, 2.4, 'dba')], -.1); poly = G.poly; poly('wood', [(5.6, 4.7, 3.55), (5.6, 11.7, 3.55), (7.5, 11.7, 3.55), (7.5, 4.7, 3.55)], [(0, 0), (5, 0), (5, 1.4), (0, 1.4)], n=(0, 0, -1)); slabs(5.7, 4.8, 7.4, 11.6, .06)
wall((5.8, 4.85), (7.4, 4.85), 0, 3.6, (), -.2); wall((7.4, 11.55), (5.8, 11.55), 0, 3.6, (), -.2)
for c in list(G.COL):
    if c[3:6] == (12.8 - 5.6, 11.8 - 4.6, 3.9 + 3.3 + 3.0 + .15): G.COL.remove(c); solid(7.4, 4.6, 0, 12.8, 11.8, 10.3); solid(5.6, 4.6, 3.6, 7.5, 11.8, 10.3)
for yy in (4.85, 7.05, 9.35, 11.55): solid(5.5, yy - .28, 0, 6, yy + .28, 3.6)
# balcón de madera
bx = -7.2
for i in range(9): beam((bx + .02 + i * .155, .2, 3.56), (bx + .02 + i * .155, 3.9, 3.56), .145, .06)
for y in (.35, 2.05, 3.75): beam((bx - .1, y, 3.45), (bx + 1.45, y, 3.45), .13, .16); beam((bx, y, 2.6), (bx + 1.05, y, 3.4), .1, .12)
for y in np.linspace(.25, 3.85, 11): beam((bx + 1.36, y, 3.58), (bx + 1.36, y, 4.5), .055, .055)
for x in np.linspace(bx + .1, bx + 1.2, 4):
    for y in (.25, 3.85): beam((x, y, 3.58), (x, y, 4.5), .055, .055)
beam((bx + 1.36, .2, 4.53), (bx + 1.36, 3.9, 4.53), .1, .08)
for y in (.25, 3.85): beam((bx, y, 4.53), (bx + 1.4, y, 4.53), .1, .08)
solid(bx, .2, 3.45, bx + 1.42, 3.9, 3.6); solid(bx + 1.3, .2, 3.6, bx + 1.42, 3.9, 4.57)
# ---------- arco de la calle, con paso por encima
def arco(x0, x1, y, th, h, ws, u):
    L = x1 - x0; op = [(u, 0, 3.3, 4.1, 'aT')]
    wall((x0, y - th / 2), (x1, y - th / 2), 0, h, op, -.5, dirt=.6, moss=.2, back=th / 2 + .02); wall((x1, y + th / 2), (x0, y + th / 2), 0, h, [(L - u, 0, 3.3, 4.1, 'aT')], -.5, dirt=.6, back=th / 2 + .02)
    for s in (-1, 1):
        for q in (-1, 1): quoins(x0 + u + s * 2.45, y + q * th / 2, -s, -q, 0, h)
        block(x0 + u + s * 1.72, y, 2.35, .34, th + .16, .16)
    for q in (-1, 1): course((x0, y + q * th / 2), (x1, y + q * th / 2), h - .25, .22, .3); course((x0, y + q * th / 2), (x1, y + q * th / 2), h, .55, .3, moss=.3); course((x0, y + q * th / 2), (x1, y + q * th / 2), h + .55, .12, .42, l=1.2, moss=.5)
    slabs(x0, y - th / 2 + .1, x1, y + th / 2 - .1, h + .05)
    solid(x0, y - th / 2, 0, x0 + u - 1.65, y + th / 2, h); solid(x0 + u + 1.65, y - th / 2, 0, x1, y + th / 2, h); solid(x0, y - th / 2, 4.1, x1, y + th / 2, h + .05)
    for q in (-1, 1): solid(x0, y + q * th / 2 - .15, h, x1, y + q * th / 2 + .15, h + .67)
    for i, m in enumerate((-1.0, 0, 1.0)):   # medallones de los Trazadores
        for j in range(12): a0, a1 = j / 12 * math.tau, (j + .93) / 12 * math.tau; f = lambda r, a, d: (x0 + u + m * 1.35 + r * math.cos(a), y - th / 2 - d, h - .72 + r * math.sin(a)); r1 = .27 if i != 1 else .36; hexa([f(r1 * .62, a1, .07), f(r1 * .62, a0, .07), f(r1 * .62, a0, 0), f(r1 * .62, a1, 0), f(r1, a1, .07), f(r1, a0, .07), f(r1, a0, 0), f(r1, a1, 0)], .012, 'trim', (0, .5, .7, 0))
arco(-5.7, 5.7, 11.9, 1.9, 5.6, 2.45, 5.2)
steps(-.5, 16, 0, 3.2, 4.2, 5.2, math.pi / 2)
for s in (-1, 1): course((-.5 + s * 2.4, 15.7), (-.5 + s * 2.4, 21.3), 0, 3.4, .5, 'wall', l=1.4)
# bancal de atrás
wall((-34, 21.2), (-2.9, 21.2), 0, 3.3, (), -1, mat='rubble', moss=.4, dirt=.7); wall((1.9, 21.2), (34, 21.2), 0, 3.3, (), -1, mat='rubble', moss=.4, dirt=.7)
course((-34, 21.2), (-2.7, 21.2), 3.3, .2, .6, l=1.2, moss=.5); course((1.7, 21.2), (34, 21.2), 3.3, .2, .6, l=1.2, moss=.5); grid('ground', (-34, 21.1, 3.25), (1, 0, 0), (0, 1, 0), 68, 14, gm, step=1.2, amp=.05); solid(-34, 21.2, 0, 34, 40, 3.25)
house(-10.6, 23, -4.6, 28, 3.2, [3.2, 2.8], 'hip', 1.4, (.4, 1.1), tono=.4, S=[(1.6, 1.1, .8, 1.2, 'ws'), (4.4, .1, 1.1, 2.2, 'dbn'), (1.6, 4.1, .8, 1.2, 'ws'), (4.4, 4.1, .8, 1.2, 'ws')], E=[(2.5, 4.1, .8, 1.2, 'ws')])
# torre y acueducto del fondo
house(2.6, 25.5, 7.4, 30.3, 3.2, [6.5, 5.5, 5], 'hip', 2.0, (-.2, -.1, 0), dent=True, S=[(2.4, 2.8, .8, 1.6, 'wa'), (2.4, 8.4, .8, 1.6, 'wa'), (1.35, 12.7, 1.1, 2.7, 'aT'), (3.45, 12.7, 1.1, 2.7, 'aT')], W=[(2.4, 8.4, .8, 1.6, 'wa'), (1.35, 12.7, 1.1, 2.7, 'aT'), (3.45, 12.7, 1.1, 2.7, 'aT')])
op = [(2.6 + i * 4.6, 0, 3.3, 7.2, 'aT') for i in range(5)]; wall((-34, 29), (-11, 29), 3.2, 9, op, -1, back=.85, dirt=.5); course((-34, 28.95), (-11, 28.95), 12.1, .4, .5); course((-34, 29.9), (-11, 29.9), 12.1, .4, .5)
print('casas', round(time.time() - t0, 1), flush=True)
# ---------- pozo, jardineras, puesto
def anillo(cx, cy, z, r0, r1, h, n, k=(0, .4, None, .2), mat='trim'):
    for i in range(n): a0, a1 = i / n * math.tau, (i + .97) / n * math.tau; f = lambda r, a, zz: (cx + r * math.cos(a), cy + r * math.sin(a), zz); hexa([f(r0, a0, z), f(r1, a0, z), f(r1, a1, z), f(r0, a1, z), f(r0, a0, z + h), f(r1, a0, z + h), f(r1, a1, z + h), f(r0, a1, z + h)], .025, mat, k, .008)
wx, wy = -1.6, 3.6
anillo(wx, wy, -.02, .5, 1.75, .16, 11); anillo(wx, wy, .14, .72, 1.12, .3, 11); anillo(wx, wy, .44, .72, 1.1, .3, 12); anillo(wx, wy, .74, .66, 1.2, .14, 10); poly('dark', [(wx + .8 * math.cos(a), wy + .8 * math.sin(a), .3) for a in np.linspace(0, math.tau, 12, False)], [(0, 0)] * 12, n=(0, 0, 1)); solid(wx - .95, wy - .95, 0, wx + .95, wy + .95, .88)
for s in (-1, 1): beam((wx + s * .95, wy, .8), (wx + s * .95, wy, 2.75), .15, .15)
beam((wx - 1.2, wy, 2.75), (wx + 1.2, wy, 2.75), .15, .17); beam((wx - .95, wy, 2.1), (wx + .95, wy, 2.1), .14, .14)
tiles((wx - 1.3, wy - .85), (wx + 1.3, wy - .85), (wx - 1.3, wy), (wx + 1.3, wy), 2.72, 3.3, .1); tiles((wx + 1.3, wy + .85), (wx - 1.3, wy + .85), (wx + 1.3, wy), (wx - 1.3, wy), 2.72, 3.3, .1); G.ridge((wx - 1.3, wy, 3.36), (wx + 1.3, wy, 3.36))
beam((wx + .1, wy, 2.05), (wx + .1, wy, 1.3), .025, .025, 'iron')
def jard(x0, y0, x1, y1, h):
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))): course(a, b, 0, h - .14, .3, l=.7, moss=.4); course(a, b, h - .14, .14, .4, l=.9, moss=.4)
    grid('ground', (x0, y0, h - .1), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0, lambda *a: (0, .8, .5, .9), step=.4, amp=.05); solid(x0 - .18, y0 - .18, 0, x1 + .18, y1 + .18, h)
jard(-6.6, -5.6, -3.6, -3.4, .62); jard(14.2, 4, 15.8, 6.4, .6)
# toldo azul y mostrador
tx, ty0, ty1 = 6.3, -.6, 1.5
for y in (ty0 - 1.6, ty1): beam((tx - 2.1, y, 0), (tx - 2.1, y, 2.35), .1, .1); beam((tx, y, 2.95), (tx - 2.15, y, 2.33), .07, .07)
nx, ny = 12, 18; P = []; U = []
for i in range(nx + 1):
    for j in range(ny + 1):
        u, v = i / nx, j / ny; y = ty0 - 1.75 + v * (ty1 - ty0 + 1.9); sag = .16 * math.sin(u * math.pi) * (1 - .5 * abs(math.sin(v * math.pi * 2))) + .02 * math.sin(v * 31); P.append((tx - 2.3 * min(1, u * 1.12) - .02, y, 3.02 - .7 * min(1, u * 1.12) - sag - max(0, u - .9) * 2.6 * (1 + .25 * abs(math.sin(v * math.pi * 7))))); U.append((v * 8, u * 2))
T = [t for i in range(nx) for j in range(ny) for a in [i * (ny + 1) + j] for t in ((a, a + 1, a + ny + 2), (a, a + ny + 2, a + ny + 1))]; Pn = np.array(P); Nn = np.zeros_like(Pn)
for t in T: Nn[list(t)] += np.cross(Pn[t[1]] - Pn[t[0]], Pn[t[2]] - Pn[t[0]])
Nn /= np.linalg.norm(Nn, axis=1)[:, None]
if Nn[:, 2].mean() < 0: Nn = -Nn; T = [t[::-1] for t in T]
G.add('cloth', P, Nn, U, T, [(0, .3, .5, 0)] * len(P)); G.add('cloth', Pn - Nn * .01, -Nn, U, [t[::-1] for t in T], [(1, .3, .5, 0)] * len(P))
for y in (-1.9, .9): beam((5.1, y, 0), (5.1, y, .82), .09, .09); beam((4.2, y, 0), (4.2, y, .82), .09, .09)
for i in range(6): beam((4.15 + i * .19, -2.1, .85), (4.15 + i * .19, 1.1, .85), .18, .05)
solid(4.1, -2.1, 0, 5.25, 1.1, .88)
# muro bajo para saltar, bloque caído y tirante de madera entre tejados
course((-6.9, 7.1), (-3.4, 7.1), 0, .72, .45, l=1.1, moss=.3); course((-6.9, 7.1), (-3.4, 7.1), .72, .13, .56, l=1.2, moss=.4); solid(-6.9, 6.85, 0, -3.4, 7.35, .85)
block(3.2, 7.6, 0, 1.2, .8, .62, a=.4, col=True, b=.05); block(3.9, 8.5, 0, .7, .55, .4, a=1.1, b=.05); block(3.0, -4.6, 0, .75, .6, .42, a=.2, b=.05, col=True)
for i in (-.18, 0, .18): beam((4.0 + 1.5, 11.6 + i * 0, 5.72 + 0), (4.0 + 1.5, 11.6, 5.73), .1, .05)
# ---------- modelos escaneados
OBJ = []
def model(name, pat, ratio, places, tag, tint=0, smooth=True, cut=None):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{MOD}/{name}/{name}.gltf'); new = [o for o in bpy.data.objects if o not in before]; ms = [o for o in new if o.type == 'MESH' and pat in o.name]
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if cut is not None:
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index not in cut], context='FACES'); bm.to_mesh(o.data); bm.free()
    if ratio < 1: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = ratio; dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    else: me = o.data
    me.calc_loop_triangles(); n = len(me.loop_triangles); lt = np.empty(n * 3, 'i'); me.loop_triangles.foreach_get('loops', lt); lv = np.empty(len(me.loops), 'i'); me.loops.foreach_get('vertex_index', lv); co = np.empty(len(me.vertices) * 3, 'f'); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); uv = np.empty(len(me.loops) * 2, 'f'); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); nr = np.empty(len(me.loops) * 3, 'f'); me.corner_normals.foreach_get('vector', nr); nr = nr.reshape(-1, 3)
    key = np.concatenate([co[lv].round(4), uv.round(4), nr.round(1)], 1); _, fi, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); T = inv[lt].reshape(-1, 3); P0, N0, U0 = co[lv][fi], nr[fi], uv[fi]; U0 = np.stack([U0[:, 0], 1 - U0[:, 1]], 1)
    for (x, y, z, s, a, *e) in places:
        sc = np.array(s if hasattr(s, '__len__') else (s, s, s), 'f'); M3 = np.array(Matrix.Rotation(a, 3, 'Z') @ (Matrix.Rotation(e[0], 3, 'X') if e else Matrix.Identity(3))); P = (P0 * sc) @ M3.T + np.array([x, y, z]); N = (N0 / sc); N /= np.linalg.norm(N, axis=1)[:, None]; G.add(tag, P, N @ M3.T, U0, T, [(0, .1, R.random(), 0)] * len(P))
    for q in [q for q in bpy.data.objects if q not in before]: bpy.data.objects.remove(q)
    print(tag, n, 'x', len(places), flush=True)
model('mountainside', '', .045, [(16, 33.5, 1, (2.0, 1.7, 1.7), .1), (31, 33, 0, (1.9, 1.8, 1.5), -.3), (-2.5, 40, 0, (2.2, 1.7, 1.9), .05), (-22, 39, 0, (2.2, 1.7, 1.75), -.05), (-39, 36, 0, (2.0, 1.7, 1.5), .5), (47, 14, 0, (1.9, 1.7, 1.3), -1.4), (49, -6, -2, (2.1, 1.7, 1.2), -1.6), (-47, 12, 0, (1.9, 1.7, 1.3), 1.4), (-49, -8, -2, (2.1, 1.7, 1.2), 1.6), (42, 27, 0, (1.9, 1.7, 1.5), -.8), (43, -27, -2, (2.0, 1.7, 1.2), -2.3), (29, -38, -2, (2.1, 1.7, 1.25), -2.6), (12, -40, -2, (2.2, 1.7, 1.1), 3.1), (-24, -39, -2, (2.2, 1.7, 1.2), 3.3)], 'm_cliff')
model('namaqualand_boulder_03', '', .06, [(-15.6, -5.4, -.1, .55, 1), (15.4, -5.2, -.15, .5, 2.2), (10.4, 23.4, 3, .9, .5), (-14.5, 22.8, 3, .8, 2), (20, 23.5, 3, 1.2, 3)], 'm_boulder')
model('planter_pot_clay', '', .35, [(-6.75, .9, 0, 2.0, 0), (-6.8, 3.0, 0, 1.8, 1), (6.05, 2.35, 0, 2.2, 1), (-6.05, .5, 3.6, 1.3, 0), (-6.05, 3.55, 3.6, 1.3, 2), (3.1, -5.9, .1, 1.9, 0), (10.1, -3.2, 4.0, 1.7, 0)], 'm_pot')
model('ceramic_vase_02', '', .12, [(4.45, -1.7, .87, 1.2, 0), (4.8, -1.35, .87, 1.0, 1), (4.0, 1.75, 0, 2.6, 2), (4.55, 2.15, 0, 2.2, .3), (6.6, 6.4, .06, 2.7, .3), (6.7, 10.7, .06, 2.4, .3)], 'm_vase')
model('wicker_basket_01', '', .12, [(4.6, -.7, .87, 1.4, 1.5), (4.65, -.15, .87, 1.3, 1.6), (4.6, .5, .87, 1.4, 1.5), (3.8, -2.9, 0, 1.5, .4)], 'm_basket')
model('wooden_bucket_01', '', .3, [(-.2, 2.55, .0, 1.05, .6), (-1.6 + .1, 3.6, .95, .8, 0)], 'm_bucket')
model('wine_barrel_01', '', .12, [(5.75, -3.1, 0, 1.0, 0), (5.7, 3.9, 0, 1.0, 1.4), (-6.7, 5.0, 0, .95, 2)], 'm_barrel'); solid(5.4, -3.45, 0, 6.1, -2.75, .87); solid(5.35, 3.55, 0, 6.05, 4.25, .87)
TREE = [(-5.1, -4.5, .5, 1.45, .4), (15, 5.2, .5, 1.5, 2.2), (-15.2, 18, 0, 1.7, 1), (12.2, 18, 0, 1.8, 3.2), (-1.5, 25.5, 3.2, 1.3, 5), (22, 25, 3.2, 1.7, .8), (-20, 24.5, 3.2, 1.7, 4), (-15.5, -16.5, 0, 1.6, 2), (20, -5.6, 0, 1.2, 1), (17, -17, 0, 1.6, .3), (33, -14.5, 0, 1.5, 2.6), (32, 8, 0, 1.7, 1.2), (-29, 1, 0, 1.6, 3)]
model('island_tree_01', '', .09, TREE, 'm_trunk', cut=(0,))
# centros de copa del árbol real
bpy.ops.import_scene.gltf(filepath=f'{MOD}/island_tree_01/island_tree_01.gltf'); o = next(o for o in bpy.data.objects if o.type == 'MESH' and 'island' in o.name); mi = np.empty(len(o.data.polygons), 'i'); o.data.polygons.foreach_get('material_index', mi); ce = np.empty(len(mi) * 3, 'f'); o.data.polygons.foreach_get('center', ce); ce = ce.reshape(-1, 3)[mi == 1]; ce = ce[np.random.default_rng(3).choice(len(ce), 9000, False)]; bpy.data.objects.remove(o)
cen = [ce[0]]; dd = np.linalg.norm(ce - ce[0], axis=1)
for _ in range(210): i = dd.argmax(); cen.append(ce[i]); dd = np.minimum(dd, np.linalg.norm(ce - ce[i], axis=1))
cen = np.array(cen); mid = np.array([*cen[:, :2].mean(0), 3.0])
# ---------- cartas de vegetación: P, N, UV, sombra propia y balanceo
VEG = dict(P=[], N=[], UV=[], T=[], K=[]); vn = 0
def card(c, x, y, cell, nfun, k, sway=(0, 1)):
    global vn
    c, x, y = (np.array(v, float) for v in (c, x, y)); u0, v0 = cell % 4 / 4, cell // 4 / 4; e = .004
    for i, (a, b) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))): p = c + x * a / 2 + y * b / 2; VEG['P'].append(p); VEG['N'].append(nfun(p)); VEG['UV'].append((u0 + (a + 1) / 2 * (.25 - 2 * e) + e, v0 + (1 - b) / 2 * (.25 - 2 * e) + e)); VEG['K'].append((*k(p), sway[0] if b < 0 else sway[1]))
    VEG['T'] += [(vn, vn + 1, vn + 2), (vn, vn + 2, vn + 3)]; vn += 4
rv = lambda: Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1))).normalized()
unit = lambda v: v / (np.linalg.norm(v) + 1e-9)
for x, y, z, s, a in TREE:
    M3 = np.array(Matrix.Rotation(a, 3, 'Z')); base = np.array([x, y, z]); m = M3 @ mid * s + base; tv = R.random()
    for c in cen:
        c = M3 @ c * s + base
        for _ in range(4 if abs(x) < 16 and y < 6 else 2):
            d = np.array(rv()); d[2] *= .6; ux = unit(np.cross(d, rv())); uy = unit(np.cross(d, ux)); uy = uy if uy[2] > 0 else -uy; w = R.uniform(.5, .85) * s
            nf = lambda p: unit((p - m) * np.array([1, 1, 1.15]) + np.array([0, 0, .35 * s])); card(c + d * .12, ux * w, uy * w, R.choice((0, 1, 2, 2, 3)), nf, lambda p: (min(1, .28 + .72 * (np.linalg.norm((p - m) / np.array([1, 1, .85])) / (2.5 * s)) ** 1.4) * (.8 + .2 * max(-1, min(1, (p[2] - m[2]) / (1.6 * s)))), tv), (.6, 1))
up = lambda p: np.array([0, 0, 1.])
def planta(x, y, z, h, cell, n=3, w=None, tone=None, lean=.12):
    tv = R.random() if tone is None else tone; a = R.random() * 3
    for i in range(n): b = a + i * math.pi / n; d = np.array([math.cos(b), math.sin(b), 0]); card((x + R.uniform(-.03, .03), y, z + h * .49), d * (w or h), np.array([R.uniform(-lean, lean), R.uniform(-lean, lean), 1]) * h, cell, lambda p: unit(np.array([(p[0] - x) * .6, (p[1] - y) * .6, .8 * h])), lambda p: (.45 + .55 * min(1, max(0, (p[2] - z) / h)), tv), (0, 1))
def mata(x, y, z, h, cells=(4, 5, 6), n=5):
    for _ in range(n): planta(x + R.gauss(0, h * .22), y + R.gauss(0, h * .22), z - .05, h * R.uniform(.7, 1.1), R.choice(cells), 3)
for x, y, z, h in [(-4, -4, .5, .9), (-6.1, -4.9, .5, .8), (15, 4.6, .5, .9), (15.1, 6, .5, 1), (-14.6, 0, 0, 1.4), (-14.5, 3, 0, 1.6), (14.4, -2, 0, 1.5), (14.3, 1, 0, 1.3), (-14, 6.4, 0, 1.4), (-9, 6.4, 0, 1), (14, 9, 0, 1.6), (-3.6, 15.5, 0, 1.1), (3.4, 15.8, 0, 1.2), (-12, 16, 0, 1.6), (8, 16.5, 0, 1.6), (-15, -6, 0, 1.3), (14, -5.7, 0, 1.2), (-9.5, -14.8, 0, 1.0), (10.5, -15.2, 0, 1.1), (9, -5.4, 0, .8), (11.5, -5.2, 0, 1), (7.2, -4.6, 0, .7), (-10.5, -4.4, 0, 1.1), (-8.2, -2.6, 0, .9), (-12.5, -3.2, 0, 1.2), (-4.7, 10.2, 0, .8), (4.9, 10.3, 0, .8), (-7.6, 6.2, 0, .8), (-5.6, -14.6, 0, .9), (5, -14.9, 0, .8), (-2.2, -15.6, 0, .7)] + [(R.uniform(-32, 32), R.uniform(22, 27), 3.2, R.uniform(1.2, 2.2)) for _ in range(34)]:
    if -11.5 < x < -4 and 22.4 < y < 28.6 or 2 < x < 8 and y > 24.9 or abs(x + .5) < 2.6 and y < 24: continue
    mata(x, y, z, h)
for x, y, z in [(-6.75, .9, .42), (-6.8, 3, .38), (6.05, 2.35, .46), (-6.05, .5, 3.86), (-6.05, 3.55, 3.86), (3.1, -5.9, .5), (10.1, -3.2, 4.35)]:
    for _ in range(3): planta(x + R.uniform(-.08, .08), y + R.uniform(-.08, .08), z - .08, R.uniform(.5, .7), 11, 2, tone=.5)
    planta(x, y, z - .08, .5, 10, 2, .7)
inside = lambda x, y: any(abs((x - c[0]) * math.cos(c[6]) + (y - c[1]) * math.sin(c[6])) < c[3] / 2 - .02 and abs(-(x - c[0]) * math.sin(c[6]) + (y - c[1]) * math.cos(c[6])) < c[4] / 2 - .02 and c[2] + c[5] / 2 > .05 for c in G.COL)
cnt = 0
for _ in range(20000):   # hierba en juntas, bordes y claros
    x, y = R.uniform(-17, 17), R.choice((R.uniform(-6.2, 20), R.uniform(-19, -13.2)))
    if inside(x, y): continue
    near = any(inside(x + a, y + b) for a, b in ((.35, 0), (-.35, 0), (0, .35), (0, -.35))); m = noise.noise(Vector((x * .22, y * .22, 1 if y > -7 else 5))); want = .75 if near else (.9 if m > .3 else .06)
    if abs(x) > 7.3 and y < 10 and y > -6: want = .8
    if R.random() > want: continue
    planta(x, y, -.03, R.uniform(.12, .3) * (1.4 if m > .3 else 1), R.choice((8, 14, 9, 9)), 2, None, None, .25); cnt += 1
    if R.random() < .05: planta(x, y, -.02, R.uniform(.3, .45), R.choice((10, 11, 15)), 2)
for _ in range(1500): x, y = R.uniform(-33, 33), R.uniform(21.5, 25); planta(x, y, 3.22, R.uniform(.25, .5), R.choice((8, 9, 14)), 2, None, None, .25)
def hiedra(o, du, dv, n, pts, s=.42):
    """Hiedra: crece desde varios puntos y se aclara hacia los bordes."""
    o, du, dv, n = (np.array(v, float) for v in (o, du, dv, n))
    for u, v, r, q in pts:
        for _ in range(q):
            a, t = R.random() * math.tau, R.random() ** .6 * r; uu, vv = u + math.cos(a) * t, v + math.sin(a) * t * 1.35
            if vv < .02: continue
            p = o + du * uu + dv * vv + n * R.uniform(.05, .16); b = R.uniform(-.9, .9) + math.pi; w = s * R.uniform(.7, 1.3); x = du * math.cos(b) + dv * math.sin(b); y = -du * math.sin(b) + dv * math.cos(b); y = y + n * .25; tv = R.random()
            card(p, x * w, y * w, R.choice((12, 13)), lambda p: unit(n + np.array([0, 0, .5]) + np.array(rv()) * .25), lambda p: (R.uniform(.55, 1), tv), (.3, .5))
hiedra((-7.2, -1.6, 0), (0, 1, 0), (0, 0, 1), (1, 0, 0), [(.3, .8, .9, 60), (.4, 2.4, .9, 80), (.7, 4.2, 1.0, 90), (.5, 5.6, .8, 60), (1.9, 6.1, .7, 40)])
hiedra((-13.6, -1.6, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), [(6.2, 1, .8, 60), (5.9, 2.8, .9, 70), (6, 5, .8, 60)])
hiedra((5.6, 11.8, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(.2, 4.2, .9, 70), (.5, 6.2, 1.1, 90), (.8, 8, .8, 50)]); hiedra((-5.7, 10.95, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), [(10.4, 4.5, 1.1, 90), (9.4, 5.6, 1.0, 80), (1, 5.4, 1.1, 90), (.6, 3.4, .9, 60), (2.5, 6, .7, 40)])
hiedra((-34, -6.95, -3), (1, 0, 0), (0, 0, 1), (0, -1, 0), [(R.uniform(12, 56), 2.5, R.uniform(.5, 1.1), 34) for _ in range(20)]); hiedra((-34, 21, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), [(R.uniform(2, 66), 2.8, R.uniform(.7, 1.3), 30) for _ in range(26)]); hiedra((6.4, 1.6, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(4.9, 3.6, .7, 40), (4.6, 4.5, .6, 34)])
print('vegetación', vn // 2, 'hierba', cnt, round(time.time() - t0, 1), flush=True)
# ---------- a mallas de Blender para hornear la luz
objs = {}; cat = {}
for k, m in G.M.items():
    c = {q: np.concatenate(m[q]) for q in ('P', 'N', 'UV', 'T', 'K')}; cat[k] = c; me = bpy.data.meshes.new(k); me.vertices.add(len(c['P'])); me.vertices.foreach_set('co', c['P'].ravel()); n = len(c['T']); me.loops.add(n * 3); me.loops.foreach_set('vertex_index', c['T'].ravel()); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(n) * 3); me.polygons.foreach_set('use_smooth', np.ones(n, bool)); me.update(calc_edges=True); me.normals_split_custom_set_from_vertices(c['N'].tolist()); o = bpy.data.objects.new(k, me); bpy.context.collection.objects.link(o); objs[k] = o; me.color_attributes.new('luz', 'FLOAT_COLOR', 'POINT')
# vegetación: solo tapa luz (elipsoides en las copas)
for x, y, z, s, a in TREE:
    M3 = np.array(Matrix.Rotation(a, 3, 'Z')); m = M3 @ mid * s + np.array([x, y, z]); bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=m, scale=(1.7 * s, 1.7 * s, 1.1 * s)); bpy.context.object.name = 'copa'
ALB = dict(wall=(.62, .5, .36), rubble=(.45, .34, .23), trim=(.66, .54, .4), floor=(.58, .47, .35), ground=(.4, .3, .18), roof=(.5, .2, .1), wood=(.25, .16, .1), blue=(.08, .2, .35), cloth=(.05, .2, .5), dark=(.02, .02, .02), iron=(.05, .05, .05), under=(.2, .1, .06), m_cliff=(.45, .22, .13))
for k, o in list(objs.items()) + [('copa', o) for o in bpy.data.objects if o.name.startswith('copa')]:
    m = bpy.data.materials.new(k); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*ALB.get(k, (.12, .16, .06) if k == 'copa' else (.35, .25, .17)), 1); b.inputs['Roughness'].default_value = 1; b.inputs['Specular IOR Level'].default_value = 0; o.data.materials.append(m)
S = bpy.context.scene; S.render.engine = 'CYCLES'; S.cycles.samples = SMP; S.cycles.max_bounces = 4; S.cycles.diffuse_bounces = 3; S.cycles.device = 'CPU'
wd = bpy.data.worlds.new('w'); S.world = wd; wd.use_nodes = True; nt = wd.node_tree; bg = nt.nodes['Background']; env = nt.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(SKY); w, h = env.image.size; px = np.empty(w * h * 4, 'f'); env.image.pixels.foreach_get(px); px = px.reshape(h, w, 4); lum = px[..., :3].mean(2); iy, ix = np.unravel_index(lum.argmax(), lum.shape); el = ((iy + .5) / h - .5) * math.pi; az = math.pi - (ix + .5) / w * math.tau   # az: ángulo desde +x en Blender (centro = -y)
az = -((ix + .5) / w - .5) * math.tau; px[..., :3] = np.minimum(px[..., :3], 3.0); im = bpy.data.images.new('cielo', w, h, float_buffer=True, alpha=False); im.pixels.foreach_set(px.ravel()); env.image = im
SUN_AZ = math.radians(222); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value[2] = math.pi + az - SUN_AZ; tc = nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Generated'], mp.inputs[0]); nt.links.new(mp.outputs[0], env.inputs[0]); nt.links.new(env.outputs[0], bg.inputs[0])
sd = Vector((math.cos(SUN_AZ) * math.cos(el), math.sin(SUN_AZ) * math.cos(el), math.sin(el))); sl = bpy.data.lights.new('sol', 'SUN'); sl.energy = 4.2; sl.color = (1, .86, .68); sl.angle = .01; so = bpy.data.objects.new('sol', sl); bpy.context.collection.objects.link(so); so.rotation_euler = sd.to_track_quat('Z', 'Y').to_euler()
S.render.bake.target = 'VERTEX_COLORS'; S.render.bake.use_pass_color = False; bake = {k: np.zeros((len(o.data.vertices), 4), 'f') for k, o in objs.items()}
# sondas: un triangulito por vértice, despegado de la cara y metido hacia dentro, para que lo tapado por otra piedra no ennegrezca la cara entera
PP, NN = [], []
for k, c in cat.items():
    P, N, T = c['P'], c['N'], c['T']; ce = P[T].mean(1); ac = np.zeros_like(P); nc = np.zeros(len(P)); np.add.at(ac, T.ravel(), np.repeat(ce, 3, 0)); np.add.at(nc, T.ravel(), 1); d = ac / np.maximum(nc, 1)[:, None] - P; l = np.linalg.norm(d, axis=1) + 1e-6
    PP.append(P + N * .02 + d * (np.minimum(l * .45, .16) / l)[:, None]); NN.append(N)
PP, NN = np.concatenate(PP), np.concatenate(NN); t1 = np.cross(NN, np.where(np.abs(NN[:, 2:]) < .9, [[0, 0, 1.]], [[1., 0, 0]])); t1 /= np.linalg.norm(t1, axis=1)[:, None] + 1e-9; t2 = np.cross(NN, t1); r = .004; n = len(PP)
co = np.stack([PP + t1 * r, PP - t1 * r * .5 + t2 * r * .87, PP - t1 * r * .5 - t2 * r * .87], 1).reshape(-1, 3); me = bpy.data.meshes.new('sonda'); me.vertices.add(n * 3); me.vertices.foreach_set('co', co.astype('f').ravel()); me.loops.add(n * 3); me.loops.foreach_set('vertex_index', np.arange(n * 3, dtype='i')); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(n) * 3); me.update(calc_edges=True); me.color_attributes.new('luz', 'FLOAT_COLOR', 'POINT')
so_ = bpy.data.objects.new('sonda', me); bpy.context.collection.objects.link(so_); so_.data.materials.append(bpy.data.materials['trim'])
for q in ('visible_diffuse', 'visible_glossy', 'visible_shadow', 'visible_transmission', 'visible_camera'): setattr(so_, q, False)
bpy.ops.object.select_all(action='DESELECT'); so_.select_set(True); bpy.context.view_layer.objects.active = so_; S.cycles.samples = max(2, SMP // 3)
for paso, sky_on in (('cielo', 1), ('rebote', 0)):
    bg.inputs[1].default_value = 1.0 * sky_on; so.hide_render = bool(sky_on); S.render.bake.use_pass_direct = bool(sky_on); S.render.bake.use_pass_indirect = True; bpy.ops.object.bake(type='DIFFUSE')
    a = np.empty(n * 12, 'f'); me.color_attributes['luz'].data.foreach_get('color', a); a = a.reshape(n, 3, 4).mean(1); i0 = 0
    for k in cat: m = len(cat[k]['P']); bake[k] += a[i0:i0 + m]; i0 += m
    print('luz', paso, round(time.time() - t0, 1), flush=True)
for k, c in cat.items():   # lo que aún queda enterrado toma luz de sus vecinos de cara
    T = c['T']
    for _ in range(3):
        B = bake[k]; mx = np.zeros_like(B)
        for i in range(3):
            for j in (1, 2): np.maximum.at(mx, T[:, i], B[T[:, (i + j) % 3]])
        lo = B[:, :3].mean(1) < .3 * mx[:, :3].mean(1); B[lo] = mx[lo] * .5
# ---------- exportar (ejes de Godot: x, z, -y)
os.makedirs(OUT, exist_ok=True); blob = open(OUT + '/plaza.bin', 'wb'); man = dict(mats=[], col=[[round(float(v), 4) for v in c] for c in G.COL], sun=[sd.x, sd.z, -sd.y], sky_az=az, sun_az=SUN_AZ, sun_el=el, water=WAT)
sw = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1).astype('<f4')
def dump(name, P, N, UV, T, C, K):
    q = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype('u1'); e = dict(name=name, nv=len(P), nt=len(T))
    for key, d in (('P', sw(P)), ('N', sw(N)), ('UV', UV.astype('<f4')), ('T', T[:, ::-1].astype('<i4')), ('C', q(C)), ('K', q(K))): e[key] = [blob.tell(), d.nbytes]; blob.write(d.tobytes())
    man['mats'].append(e)
for k, c in cat.items(): dump(k, c['P'], c['N'], c['UV'], c['T'], np.sqrt(np.clip(bake[k], 0, 4) / 4), c['K'])
V = {k: np.array(v) for k, v in VEG.items()}; K = V['K']; dump('veg', V['P'], V['N'], V['UV'], V['T'], np.stack([K[:, 0]] * 3 + [K[:, 0] * 0 + 1], 1), np.stack([K[:, 2], K[:, 0], K[:, 1], K[:, 0] * 0], 1))
blob.close(); json.dump(man, open(OUT + '/plaza.json', 'w')); print('TOTAL triángulos', sum(m['nt'] for m in man['mats']), {m['name']: m['nt'] for m in man['mats']}, 'sol', [round(v, 2) for v in man['sun']], round(time.time() - t0, 1))
