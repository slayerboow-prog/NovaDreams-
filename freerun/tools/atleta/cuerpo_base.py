"""PROJECT FREERUN · cuerpo base del atleta: el personaje sin ropa de calle (solo un bóxer deportivo), para vestirlo por piezas.
Uso: blender -b <cuerpo MakeHuman con su esqueleto>.blend --python tools/atleta/cuerpo_base.py -- <atleta.glb> <salida.glb> [carpeta de fotos]
Parte del cuerpo de MakeHuman (CC0) con el que se hizo el atleta. Brazos, cuello, manos y cabeza siguen siendo los de atleta.glb:
aquí van tronco, piernas y pies, con la musculatura esculpida, ajustados a aquel esqueleto y casados con su piel por las UV."""
import bpy, bmesh, sys, struct, json, math
import numpy as np
a = sys.argv[sys.argv.index('--') + 1:]
b_ = open(a[0], 'rb').read(); n_ = struct.unpack('<I', b_[12:16])[0]; J = json.loads(b_[20:20 + n_]); M = b_[28 + n_:]
def acc(i):
    q = J['accessors'][i]; w = J['bufferViews'][q['bufferView']]; t = {5126: 'f4', 5123: 'u2', 5125: 'u4', 5121: 'u1'}[q['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[q['type']]
    return np.frombuffer(M, t, q['count'] * c, w.get('byteOffset', 0) + q.get('byteOffset', 0)).reshape(-1, c)
pr = [q for m in J['meshes'] if m['name'] == 'piel' for q in m['primitives'] if J['materials'][q['material']]['name'] == 'fr_piel'][0]
PA = acc(pr['attributes']['POSITION']); UA = acc(pr['attributes']['TEXCOORD_0']); IA = acc(pr['indices']).reshape(-1, 3)
ob = bpy.data.objects['Human']; rig = bpy.data.objects['Human.rig']
gi = ob.vertex_groups['body'].index; hu = {g.index: g.name for g in ob.vertex_groups}
mw = rig.matrix_world; cad = (mw @ rig.data.bones['thigh_l'].head_local).z; cue = (mw @ rig.data.bones['neck_01'].head_local).z; ALTO = cue - cad
bm = bmesh.new(); bm.from_mesh(ob.data); dl = bm.verts.layers.deform.active
grupo = lambda *p: {g.index for g in ob.vertex_groups if g.name.split('_')[0] in p}
peso = lambda v, G: sum(w for g, w in v[dl].items() if g in G)
mano = grupo('hand', 'thumb', 'index', 'middle', 'ring', 'pinky'); cab_ = grupo('head')
bra = grupo('upperarm')
fu = [v for v in bm.verts if gi not in v[dl] or peso(v, mano) > .30 or peso(v, cab_) > .90 or v.co.z > cue + .068 + .045 * min(max((-v.co.y - .01) / .06, 0), 1)]      # de una pieza hasta la muñequera y hasta debajo de la mandíbula
bmesh.ops.delete(bm, geom=fu, context='VERTS')
# solo la pieza del tronco (fuera restos sueltos)
bm.verts.ensure_lookup_table(); se = min(bm.verts, key=lambda v: (v.co - mw @ rig.data.bones['spine_02'].head_local).length); vi = {se}; pi = [se]
while pi:
    for e in pi.pop().link_edges:
        for w in e.verts:
            if w not in vi: vi.add(w); pi.append(w)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in vi], context='VERTS')
me = bpy.data.meshes.new('t'); bm.to_mesh(me); o = bpy.data.objects.new('Cuerpo', me); bpy.context.scene.collection.objects.link(o)
for g in ob.vertex_groups: o.vertex_groups.new(name=g.name)
s = o.modifiers.new('s', 'SUBSURF'); s.levels = 1; s.boundary_smooth = 'PRESERVE_CORNERS'; s.uv_smooth = 'NONE'
bpy.context.view_layer.update(); ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = bpy.data.meshes.new_from_object(ev)
# cortes limpios para el bóxer: cintura y pernera a una altura exacta
CIN, PER = cad + .050, cad - .290
bm = bmesh.new(); bm.from_mesh(m)
for zc in (CIN, PER, CIN - .030, PER + .012, CIN + .012, CIN - .052): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=.0004, plane_co=(0, 0, zc), plane_no=(0, 0, 1))
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); m2 = bpy.data.meshes.new('m2'); bm.to_mesh(m2); m = m2
for g in ob.vertex_groups: pass
P = np.array([v.co for v in m.vertices]); P = np.stack([P[:, 0], P[:, 2], -P[:, 1]], 1)      # y arriba, +z delante
c4 = lambda l: l if len(l) == 4 else l + [l[-1]]
Q = np.array([c4(list(p.vertices)) for p in m.polygons]); T = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
UL = np.array([d.uv for d in m.uv_layers[0].data]); UL[:, 1] = 1 - UL[:, 1]; QL = np.array([c4(list(p.loop_indices)) for p in m.polygons]); T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
bn = [b.name for b in rig.data.bones]; W = np.zeros((len(P), len(bn)))
for v in m.vertices:
    for g in v.groups:
        if hu[g.group] in bn: W[v.index, bn.index(hu[g.group])] = g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-6)
def normales(P):
    n = np.zeros_like(P); f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for k in range(3): np.add.at(n, T[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
N = normales(P); x, y, z = P.T; ax = np.abs(x); del_ = np.clip(N[:, 2] * 1.6, 0, 1); esp = np.clip(-N[:, 2] * 1.6, 0, 1); lad = np.clip(np.abs(N[:, 0]) * 1.5 - .3, 0, 1)
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
ga = lambda v, s: np.exp(-(v / s) ** 2)
# ombligo: el punto más hondo de la línea media por delante
med = np.where((ax < .012) & (N[:, 2] > 0) & (y > cad + .05 * ALTO) & (y < cad + .42 * ALTO))[0]
orden = med[np.argsort(y[med])]; zl = np.interp(y[orden], [y[orden[0]], y[orden[-1]]], [z[orden[0]], z[orden[-1]]]); yo = float(y[orden[np.argmin(z[orden] - zl)]])
E = np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]); E = np.unique(np.sort(E[E[:, 0] != E[:, 1]], 1), axis=0)
def suave(v, k):
    for _ in range(k):
        s_ = np.zeros_like(v); c = np.zeros(len(v))
        np.add.at(s_, E[:, 0], v[E[:, 1]]); np.add.at(s_, E[:, 1], v[E[:, 0]]); np.add.at(c, E[:, 0], 1); np.add.at(c, E[:, 1], 1)
        c_ = c == 0; s_[c_] = v[c_]; c[c_] = 1; v = v * .5 + .5 * s_ / c.reshape((-1,) + (1,) * (v.ndim - 1))
    return v
# todo el torso se mide desde el pezón: el pectoral acaba tres dedos por debajo y ahí empiezan costillas y abdomen
uvv = np.zeros((len(P), 2)); uvv[Q] = UL[QL]; pz = [int(np.argmin(np.hypot(uvv[:, 0] - c, uvv[:, 1] - .3015) + 9 * (N[:, 2] < 0))) for c in (.3235, .4355)]
yn = float(np.mean(y[pz])); xn = float(np.mean(ax[pz])); yx = yn - .034
arcp = lambda a_: yx + .020 * np.clip(1 - a_ / .060, 0, 1) ** 1.6 + .62 * np.clip(a_ - .092, 0, 1) + 5.5 * np.clip(a_ - .092, 0, 1) ** 2      # borde de abajo del pectoral: una sola curva que sube hacia la axila
bz0 = W[:, [i for i, q in enumerate(bn) if q.startswith(('upperarm', 'lowerarm', 'hand'))]].sum(1)
# la anatomía del cuerpo de partida manda: se realzan sus propias formas (lo que sobresale de su entorno), sin tallar pliegues encima
pec = np.clip(N[:, 2] * 1.4 + .25, 0, 1) * ss(yn - .070, yn - .035, y) * ss(cue - .03, cue - .09, y) * ss(.60, .20, bz0) * ss(.200, .165, ax); pec = suave(pec, 4)
llano = suave(P, 70); rea = np.einsum('ij,ij->i', P - llano, N); rea = suave(rea, 3); P = P + N * (np.clip(rea, -.004, .012) * .55 * pec)[:, None]; N = normales(P)
cen = ga(ax, .020) * (N[:, 2] > 0) * ss(yn - .03, yn, y) * ss(cue - .04, cue - .08, y); cen = suave(cen, 3); P = P + (suave(P, 14) - P) * (.75 * cen)[:, None]; N = normales(P); x, y, z = P.T; ax = np.abs(x); del_ = np.clip(N[:, 2] * 1.6, 0, 1); esp = np.clip(-N[:, 2] * 1.6, 0, 1); lad = np.clip(np.abs(N[:, 0]) * 1.5 - .3, 0, 1)
# el valle entre los pectorales, lleno de músculo: como mucho 5 mm de hondo; si no, la luz entraba en cuña y dibujaba una V
hb = np.arange(yn - .03, cue - .035, .006); fz = np.array([np.median(z[(np.abs(y - h) < .008) & (np.abs(ax - .050) < .007) & (N[:, 2] > .2)]) for h in hb]); fz = np.convolve(np.pad(fz, 3, mode='edge'), np.ones(7) / 7, 'valid')
z0 = np.array([np.median(z[(np.abs(y - h) < .008) & (ax < .006) & (N[:, 2] > .2)]) for h in hb]); print('valle del pecho en mm', ((fz - z0) * 1000).round(1))
falta = np.clip(np.interp(y, hb, fz) - .005 * ga(ax, .020) - z, 0, .03) * (N[:, 2] > .2) * ss(.062, .034, ax) * ss(yn - .030, yn + .010, y) * ss(cue - .040, cue - .080, y)
P[:, 2] += suave(falta, 4); N = normales(P); x, y, z = P.T; ax = np.abs(x); del_ = np.clip(N[:, 2] * 1.6, 0, 1); esp = np.clip(-N[:, 2] * 1.6, 0, 1); lad = np.clip(np.abs(N[:, 0]) * 1.5 - .3, 0, 1)
print('CIN %.4f' % CIN); print('pezon y %.3f x %.3f' % (yn, xn))
print('cadera %.3f cuello %.3f ombligo %.3f xifoides %.3f vertices %d triangulos %d' % (cad, cue, yo, yx, len(P), len(T)))
u = (y - yo) / (yx - yo)                     # 0 ombligo · 1 xifoides
an = np.interp(u, [-1.0, -.4, 0, .5, 1.0], [.026, .046, .058, .064, .058])      # media anchura del recto abdominal
d = np.zeros(len(P)); som = np.ones(len(P)); tron = ss(cad - .10, cad - .02, y) * ss(cue, cue - .10, y) * (1 - ss(.15, .5, W[:, [bn.index(q) for q in bn if q.startswith(('upperarm', 'clavicle'))]].sum(1)))
dentro = ss(1.15, .80, ax / an) * del_ * ss(-.55, .05, u) * ss(1.0, .86, u)
# rectos: dos columnas con sus tres cortes
izq = np.where(x > 0, .018, -.018)      # los cortes no van a la par: uno un dedo más alto
cor = [.06, .34, .62]; sur = sum(ga(u - c - izq + .07 * (ax / an) ** 2, .045) for c in cor)
d += .0120 * dentro * (1 - ga(ax / an - .0, .16)) * np.sqrt(np.clip(1 - (np.clip(ax / an - .5, -1, 1) / .62) ** 2, 0, 1))
d -= .0165 * dentro * sur * ss(.10, .3, ax / an)
blq = np.cos(np.clip((ax / an - .5) / .5, -1, 1) * math.pi / 2); d += .0055 * dentro * blq * (1 - np.clip(sur, 0, 1))
alba = ga(ax, .0070) * del_ * ss(-.10, .12, u) * ss(.98, .80, u); d -= .0023 * alba; d += .0
semi = ga(ax / an - 1.12, .30) * del_ * ss(-.35, .15, u) * ss(.98, .70, u); d -= .0038 * semi
# la V de la ingle
yv = cad + .005 + (ax - .035) * .95; ve = ga(y - yv, .018) * ss(.03, .055, ax) * ss(.150, .115, ax) * np.clip(del_ + .5 * lad, 0, 1); d -= .0020 * ve
d += .0045 * ga(y - yv - .034, .024) * ss(.05, .09, ax) * np.clip(del_ + lad, 0, 1) * ss(.9, .2, u)      # oblicuo externo, por encima
# pectoral: volumen por encima del borde y pliegue suave en él
ya = y - arcp(ax); fp = np.clip(del_ + .6 * lad, 0, 1) * ss(.45, .15, bz0) * ss(-.020, .050, ax) * ss(.185, .100, ax)
# arco de las costillas
yc = yx - .030 - np.clip(ax - .012, 0, 1) ** 1.25 * 1.45; arco = ga(y - yc, .012) * ss(.01, .04, ax) * ss(.145, .10, ax) * del_; d += .0022 * ga(y - yc - .014, .014) * ss(.01, .04, ax) * ss(.145, .10, ax) * del_; d -= .0008 * arco
# serrato y dientes del oblicuo
fr = ss(.100, .130, ax) * ss(-.03, .015, z) * np.clip(1.2 - esp * 2.2, 0, 1); hh = (y - (yx - .150)) / .135
dien = ss(0, .12, hh) * ss(1.0, .86, hh) * fr; fase = (y + .55 * (z - .02)) / .040; d += .0012 * dien * np.cos(fase * 2 * math.pi)
# espalda: surco de la columna y lumbares
es = ss(1.35, .7, u); d -= .0014 * ga(ax, .024) * esp * ss(1.9, 1.5, u); d += .0038 * ga(ax - .036, .022) * esp * ss(-.95, -.35, u) * ss(1.5, .8, u)
d -= .0010 * ga(ax - .074, .022) * esp * es * ss(-.8, -.2, u)
for lx in (-1, 1): d -= .0030 * ga(np.hypot(x - lx * .030, y - (cad + .045)), .011) * esp      # hoyuelos
d -= .0032 * fp * ga(ya + .014, .012)
es2 = esp * ss(.60, .25, bz0); mo = lambda cx, cy, sx, sy, gi_=0.: (lambda a_, b_: np.exp(-(a_ / sx) ** 2 - (b_ / sy) ** 2))((ax - cx) * math.cos(gi_) + (y - cy) * math.sin(gi_), -(ax - cx) * math.sin(gi_) + (y - cy) * math.cos(gi_))
d += es2 * (.0140 * mo(.100, yn + .045, .034, .046, -.25)      # omóplato (infraespinoso)
            + .0095 * mo(.036, yn + .075, .020, .070, -.12)    # trapecio, a los lados de la columna
            + .0120 * mo(.118, yn - .055, .034, .070, .45)     # dorsal ancho, bajando hacia la cintura
            - .0045 * mo(.105, yn - .012, .045, .015, .30))    # pliegue bajo el omóplato
d += .0015 * ga(ax - .112, .026) * esp * ss(.2, .9, u)      # dorsal: por la espalda, no por el costado
cos_ = ss(.35, .8, np.abs(N[:, 0])) * ss(yn - .21, yn - .09, y) * ss(yn + .050, yn + .005, y) * ss(.45, .15, bz0); cos_ = suave(cos_ * ss(.120, .175, ax), 24)
d += .0032 * ga(ax / an - 1.55, .34) * np.clip(del_ + lad, 0, 1) * ss(-.5, 0, u) * ss(1.0, .6, u) * (1 + .5 * np.cos((y + .7 * ax) / .034 * math.pi))      # oblicuos
bor = tron
P2 = P + N * (d * bor)[:, None]; P2[:, 0] -= np.sign(x) * .020 * cos_
# suaviza una pizca los escalones
P2 = P + suave(P2 - P, 3); N2 = normales(P2)
# espalda: el hoyo entre omóplato y columna se rellena hasta la superficie media; queda un borde largo y suave, igual a los dos lados
zo = esp * ss(.016, .040, ax) * ss(.150, .115, ax) * ss(yn - .20, yn - .13, y) * ss(cue - .02, cue - .06, y); ho = np.clip(np.einsum('ij,ij->i', suave(P2, 60) - P2, N2), 0, .012)
P2 = P2 + N2 * (suave(ho * zo, 6) * .9)[:, None]; P2 = P2 + (suave(P2, 8) - P2) * (zo * .5)[:, None]; N2 = normales(P2)
# sombra: lo hundido respecto a su entorno
hon = np.einsum('ij,ij->i', suave(P2, 14) - P2, N2); som = np.clip(1 - 26 * np.clip(hon, 0, 1) + 16 * np.clip(-hon, 0, .004), .74, 1.05); som = np.maximum(suave(som, 3), .93 * esp * ss(yn - .02, yn + .03, y))
om = ga(np.hypot(x, y - yo), .0085) * del_; som *= 1 - .45 * om
# ajuste al esqueleto actual: cada hueso llevó su sitio nuevo; donde hay piel del atleta (misma UV) se casa con ella
sk = J['skins'][0]; jn = [J['nodes'][q]['name'] for q in sk['joints']]; IB = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); HA = {q: np.linalg.inv(IB[i])[:3, 3] for i, q in enumerate(jn)}
H0 = {b.name: np.array(mw @ b.head_local)[[0, 2, 1]] * [1, 1, -1] for b in rig.data.bones}; DB = np.array([HA[q] - H0[q] if q in HA else np.zeros(3) for q in bn])
ib = [i for i, q in enumerate(bn) if q.startswith(('upperarm', 'lowerarm'))]; flan = ss(.255, .215, ax) * ss(yn + .050, yn + .015, y)      # el costado va con las costillas, no con el brazo
qu = W[:, ib].sum(1) * flan; W[:, ib] *= (1 - flan)[:, None]; W[:, bn.index('spine_03')] += qu
D = W @ DB
from mathutils.bvhtree import BVHTree
from mathutils import Vector
P3 = P2 + suave(D, 4); N3 = normales(P3)
arbol = BVHTree.FromPolygons([tuple(q) for q in PA], [tuple(map(int, t)) for t in IA]); bz = ss(.25, .6, W[:, [i for i, q in enumerate(bn) if q.startswith(('upperarm', 'lowerarm'))]].sum(1)); fijo = np.zeros(len(P), bool); des = np.zeros(len(P))
def largo(Z):      # distancia del hombro a lo largo del brazo
    t_ = np.full(len(Z), -1.)
    for l_, sg in (('l', 1), ('r', -1)):
        a_ = HA['upperarm_' + l_]; e_ = HA['lowerarm_' + l_] - a_; e_ = e_ / np.linalg.norm(e_); k_ = Z[:, 0] * sg > .20; t_[k_] = ((Z[k_] - a_) @ e_)
    return t_
uvt = BVHTree.FromPolygons([(float(q[0]), float(q[1]), 0.) for q in UA], [tuple(map(int, t)) for t in IA])
def gemelo(i):
    q, _, t, dq = uvt.find_nearest(Vector((uvv[i, 0], uvv[i, 1], 0.)), .004)
    if q is None: return None
    a_, b_, c_ = [np.array([UA[k][0], UA[k][1]]) for k in IA[t]]; M_ = np.array([b_ - a_, c_ - a_]).T
    if abs(np.linalg.det(M_)) < 1e-12: return None
    f_, g_ = np.linalg.solve(M_, np.array(q)[:2] - a_); w_ = np.array([1 - f_ - g_, f_, g_]); return (w_[:, None] * PA[IA[t]]).sum(0), t, w_
fin_ = {}      # lo que falta hasta el corte de la muñeca, a lo largo del antebrazo
def muneca(Z):
    o_ = np.full(len(Z), 9.)
    for l_, sg in (('l', 1), ('r', -1)):
        a_ = HA['lowerarm_' + l_]; e_ = HA['hand_' + l_] - a_; e_ = e_ / np.linalg.norm(e_); k_ = (Z[:, 0] * sg > .20) & brazo; t_ = (Z[k_] - a_) @ e_; o_[k_] = t_.max() - t_
    return o_
UNE = .172; tb = largo(P3); brazo = bz > .5      # antes de ahí la piel del atleta se afina para esconderse en la manga
for vuelta in range(4):
    fijo[:] = False
    for i in np.where((y > cad + .30) | (bz > .5))[0]:
        q, nq, _, dq = arbol.find_nearest(Vector(P3[i]), .045)
        if q is None or np.dot(np.array(nq), N3[i]) < .35 or (brazo[i] and tb[i] < UNE): continue
        v = np.array(q) - P3[i]; h_ = float(v @ N3[i])
        if np.linalg.norm(v - h_ * N3[i]) < .006: fijo[i] = True; des[i] = h_
    for _ in range(160):      # el desnivel se reparte hacia el pecho y la espalda sin escalón
        l_ = suave(des, 1); des = np.where(fijo, des, l_)
    P3 = P3 + N3 * (des * np.maximum(ss(cad + .18, cad + .36, y), bz))[:, None]; N3 = normales(P3); des[:] = 0
print('casados con la piel del atleta: %d de %d' % (fijo.sum(), len(P)))
# por encima del borde dentado de la piel de siempre y, cuatro centímetros más allá, por debajo de ella: el cruce de las dos no se ve
_, mi_ = np.unique(np.round(PA, 5), axis=0, return_inverse=True); mi_ = mi_.ravel(); ar_ = np.sort(mi_[np.concatenate([IA[:, [0, 1]], IA[:, [1, 2]], IA[:, [2, 0]]])], 1); au, ac_ = np.unique(ar_, axis=0, return_counts=True)
inv = np.zeros(mi_.max() + 1, int); inv[mi_] = np.arange(len(mi_)); bo = PA[inv[np.unique(au[ac_ == 1])]]; bo = bo[(bo[:, 1] > cad + .2) & ((np.abs(bo[:, 0]) > .2) | (bo[:, 1] < cue + .03))]
bo = bo[(np.abs(bo[:, 0]) > .31) | (np.abs(bo[:, 0]) < .12)]
dB = np.full(len(P), 9.)
for i in np.where(y > cad + .25)[0]: dB[i] = (max(tb[i] - UNE, 0.) if tb[i] > UNE else 9.) if brazo[i] else np.min(np.linalg.norm(bo - P3[i], axis=1))
# lo que aún no ha casado en brazos y cuello va al punto más cercano de la piel (si no, el contorno hacía un escalón)
pega = np.zeros(len(P)); mov = np.zeros_like(P3)
for i in np.where((brazo & (tb > UNE)) | (y > cue + .038 - .058 * ss(.015, .050, z)))[0]:
    g_ = gemelo(i)
    if g_ is None or np.linalg.norm(g_[0] - P3[i]) > .05: continue
    if not brazo[i] and np.min(np.linalg.norm(bo - g_[0], axis=1)) < .022: continue      # el faldón del cuello viejo, pensado para ir bajo la camiseta, no se copia
    mov[i] = g_[0] - P3[i]; pega[i] = 1; fijo[i] = True
for _ in range(40): mov = np.where(pega[:, None] > 0, mov, suave(mov, 1))
P3 = P3 + mov
# trapecio: una sola curva limpia del cuello al hombro (el borde de la piel vieja, pensado para ir tapado, dejaba bultos)
ax3 = np.abs(P3[:, 0]); zt = ss(cue - .165, cue - .055, P3[:, 1]) * ss(.165, .120, ax3) * ss(.062, .020, P3[:, 2]) * (pega < 1) * ~brazo
for _ in range(220): P3 = P3 + (suave(P3, 1) - P3) * zt[:, None]
N3 = normales(P3)
# el hueco entre los omóplatos era un valle en V de 3 cm que empezaba de golpe: se rellena hasta dejar solo un surco estrecho y suave
yb = np.linspace(cue - .62, cue - .02, 61); lo_ = (N3[:, 2] < -.2) & ~brazo & (np.abs(P3[:, 0]) < .105) & (pega < 1)
rb = np.array([P3[lo_ & (np.abs(P3[:, 1] - q) < .012), 2].min(initial=0) for q in yb]); rb = np.convolve(np.pad(rb, 3, mode='edge'), np.ones(7) / 7, 'valid')
te = np.interp(P3[:, 1], yb, rb) + .0045 + .0075 * ga(P3[:, 0], .017); hu = np.clip(P3[:, 2] - te, 0, .04) * lo_ * ss(.105, .070, np.abs(P3[:, 0])) * ss(cue - .60, cue - .48, P3[:, 1]) * ss(cue - .05, cue - .13, P3[:, 1]) * .85
P3[:, 2] -= suave(hu, 5); N3 = normales(P3)
# y encima, la espalda marcada igual a los dos lados: surco de la columna, rombo del trapecio y borde largo del omóplato
es3 = ss(.25, .6, -N3[:, 2]) * ~brazo * (pega < 1); ax3 = np.abs(P3[:, 0]); y3 = P3[:, 1]
ov = lambda cx, cy, sx, sy, g_: np.exp(-(((ax3 - cx) * math.cos(g_) + (y3 - cy) * math.sin(g_)) / sx) ** 2 - ((-(ax3 - cx) * math.sin(g_) + (y3 - cy) * math.cos(g_)) / sy) ** 2)
ma = es3 * (-.0014 * ga(ax3, .012) * ss(cue - .36, cue - .22, y3) * ss(cue - .03, cue - .10, y3) + .0058 * ov(.042, cue - .13, .022, .085, .22) + .0066 * ov(.100, cue - .195, .026, .078, -.28) + .0034 * ov(.105, cue - .105, .050, .016, -.18) + .0035 * ov(.125, cue - .33, .030, .060, .42))
P3 = P3 + N3 * suave(ma, 3)[:, None]; N3 = normales(P3)
ytop = P3[~brazo][:, 1].max(); dB = np.where(brazo, np.clip(.034 - muneca(P3), 0, .034), np.where(y > cue - .02, np.clip(.034 - (cue + .068 + .045 * np.clip((P3[:, 2] - .01) / .06, 0, 1) - P3[:, 1]), 0, .034), 0.)); print('pegados por UV: %d' % pega.sum())
P3 += N3 * (fijo * (.0009 - .0016 * ss(.012, .034, dB)))[:, None]
# areola y pezón, hacia fuera y después de todos los alisados
for i in pz:
    q = P3[i].copy(); nq_ = N3[np.linalg.norm(P3 - q, axis=1) < .02].mean(0); nq_ /= np.linalg.norm(nq_); rp_ = np.linalg.norm((P3 - q) - ((P3 - q) @ nq_)[:, None] * nq_, axis=1); cer = (np.linalg.norm(P3 - q, axis=1) < .03)
    P3 += nq_ * (cer * (.0008 * ss(.0150, .0080, rp_) + .0022 * ss(.0052, .0012, rp_)))[:, None]; som[cer] = np.maximum(som[cer], ss(.022, .014, rp_[cer]))
N3 = normales(P3)
# bíceps y tríceps: el brazo llega a la unión con el mismo grosor que trae de abajo
for l_, sg in (('l', 1), ('r', -1)):
    a_ = HA['upperarm_' + l_]; e_ = HA['lowerarm_' + l_] - a_; e_ = e_ / np.linalg.norm(e_); k_ = np.where(brazo & (P3[:, 0] * sg > .20) & (tb > .05) & (tb <= UNE + .02))[0]
    rd = (P3[k_] - a_) - ((P3[k_] - a_) @ e_)[:, None] * e_; lr = np.linalg.norm(rd, axis=1); P3[k_] += rd / np.maximum(lr, 1e-6)[:, None] * (np.clip(.0505 - lr, 0, .009) * ss(.07, .115, tb[k_]) * ss(UNE + .012, UNE - .010, tb[k_]) * bz[k_])[:, None]
P3 = P3 + (suave(P3, 2) - P3) * (brazo & (tb > .06) & (tb < UNE - .01))[:, None]; N3 = normales(P3)
sal = np.zeros(len(P))
for i in np.where(brazo & (tb > .09) & (tb <= UNE))[0]:
    q, nq, _, dq = arbol.find_nearest(Vector(P3[i]), .03)
    if q is not None and np.dot(np.array(nq), N3[i]) > .3: sal[i] = max(float((np.array(q) - P3[i]) @ N3[i]) + .0018, 0.)
for _ in range(6): sal = np.maximum(sal, suave(sal, 1) * brazo)
P3 += N3 * suave(sal, 2)[:, None]; N3 = normales(P3)
# en la unión, la misma luz que la piel de al lado: se copia su normal y se reparte hacia dentro
f_ = np.cross(PA[IA[:, 1]] - PA[IA[:, 0]], PA[IA[:, 2]] - PA[IA[:, 0]]); _, mis = np.unique(np.round(PA, 5), axis=0, return_inverse=True); mis = mis.ravel(); na = np.zeros((mis.max() + 1, 3))
for k in range(3): np.add.at(na, mis[IA[:, k]], f_)
na = na[mis]; na /= np.maximum(np.linalg.norm(na, axis=1, keepdims=True), 1e-9); dn = np.zeros_like(P3)
for i in np.where(fijo)[0]:
    q, _, t, _ = arbol.find_nearest(Vector(P3[i])); w = 1 / (np.linalg.norm(PA[IA[t]] - np.array(q), axis=1) + 1e-5); v = (w[:, None] * na[IA[t]]).sum(0); dn[i] = v / np.linalg.norm(v) - N3[i]
# en la unión los dos se doblan igual: mismos pesos que la piel del atleta
JA = acc(pr['attributes']['JOINTS_0']).astype(int); WA0 = acc(pr['attributes']['WEIGHTS_0']).astype(float); WA0 = WA0 / WA0.sum(1, keepdims=True); WA = np.zeros((len(PA), len(bn)))
for c in range(4):
    for q_, n__ in enumerate(jn):
        if n__ in bn: kk_ = JA[:, c] == q_; WA[kk_, bn.index(n__)] += WA0[kk_, c]
from mathutils.kdtree import KDTree
kd = KDTree(len(PA)); [kd.insert(tuple(q), i) for i, q in enumerate(PA)]; kd.balance()
for i in np.where(fijo)[0]:
    v3 = kd.find_n(tuple(P3[i]), 3); w3 = np.array([1 / (q[2] + 1e-4) for q in v3]); W[i] = (WA[[q[1] for q in v3]] * (w3 / w3.sum())[:, None]).sum(0)
Wf = W.copy()
for _ in range(10): W = np.where(fijo[:, None], Wf, suave(W, 1))
funde = np.where(fijo, 1 - ss(.004, .034, dB), 1.)
pe = fijo.astype(float)
for _ in range(36): pe = np.where(fijo, 1., suave(pe, 1))
pe = ss(.02, .98, pe)
for _ in range(14): dn = np.where(fijo[:, None], dn, suave(dn, 1))
N3 = N3 + dn; N3 /= np.linalg.norm(N3, axis=1, keepdims=True)
# por dentro, el brazo adelgaza poco a poco hasta el codo: se aplastaba contra el dorsal y acababa en un escalón
for l_, sg in (('l', 1), ('r', -1)):
    a_ = HA['upperarm_' + l_]; e_ = HA['lowerarm_' + l_] - a_; L_ = np.linalg.norm(e_); e_ = e_ / L_; h_ = np.array([-sg, 0., 0.]); h_ = h_ - (h_ @ e_) * e_; h_ /= np.linalg.norm(h_)
    k_ = np.where(brazo & (P3[:, 0] * sg > .18))[0]; t_ = (P3[k_] - a_) @ e_; rd = P3[k_] - a_ - t_[:, None] * e_; lr = np.maximum(np.linalg.norm(rd, axis=1), 1e-6); d_ = np.clip(rd @ h_ / lr, 0, 1)
    P3[k_] -= (rd / lr[:, None]) * (.0062 * d_ * ss(.06, .11, t_) * ss(.262, .200, t_) * bz[k_])[:, None]
N3 = normales(P3)
# piernas de saltador: volumen en cuádriceps, isquios y gemelos; rodilla y tobillo se quedan finos
dP = np.zeros(len(P3)); N3 = normales(P3)
for l_, sg in (('l', 1), ('r', -1)):
    ca_, ro_, to_ = HA['thigh_' + l_], HA['calf_' + l_], HA['foot_' + l_]; en = (P3[:, 0] * sg > 0) & (P3[:, 1] < ca_[1] + .06) & ~brazo
    def marco(a_, b_):
        e_ = (b_ - a_) / np.linalg.norm(b_ - a_); t_ = (P3 - a_) @ e_ / np.linalg.norm(b_ - a_); r_ = P3 - a_ - ((P3 - a_) @ e_)[:, None] * e_; g_ = np.arctan2(r_[:, 0] * sg, r_[:, 2]); return t_, g_, np.linalg.norm(r_, axis=1)
    def bu(t_, g_, ct, cg, st, sg_): return np.exp(-((t_ - ct) / st) ** 2 - (np.angle(np.exp(1j * (g_ - cg))) / sg_) ** 2)
    t, g, r = marco(ca_, ro_); base = ss(.02, .30, t) * ss(.98, .62, t); dentro_ = ss(-2.6, -1.9, -np.abs(np.angle(np.exp(1j * (g + 1.57)))) - 1.2)      # g: 0 delante, +90 por fuera, -90 por dentro
    mus = .0085 * base * (1 - .75 * bu(t, g, .08, -1.57, .30, .9))
    mus += .0120 * bu(t, g, .50, .95, .27, .62) + .0085 * bu(t, g, .42, .0, .26, .48) + .0125 * bu(t, g, .80, -.72, .10, .50) + .0060 * bu(t, g, .78, .85, .11, .42)      # vasto externo, recto femoral, gota, vasto externo bajo
    mus += .0120 * bu(t, g, .46, 2.55, .25, .50) + .0110 * bu(t, g, .50, -2.60, .24, .48) - .0040 * bu(t, g, .52, 1.75, .28, .20) - .0025 * bu(t, g, .55, .48, .22, .15)      # isquios y los surcos que los separan
    mus -= .0030 * bu(t, g, .93, .0, .05, .9)
    k_ = en & (t < 1.0); dP[k_] = mus[k_]
    t, g, r = marco(ro_, to_); mu2 = .0035 * ss(.02, .22, t) * ss(.72, .45, t) + .0140 * bu(t, g, .335, -2.45, .20, .66) + .0112 * bu(t, g, .30, 2.50, .18, .62) + .0050 * bu(t, g, .30, .55, .20, .40) + .0045 * bu(t, g, .52, 1.9, .16, .40) - .0030 * bu(t, g, .28, 3.14, .16, .16) - .0030 * bu(t, g, .80, 2.4, .12, .30) - .0030 * bu(t, g, .80, -2.4, .12, .30)
    k_ = en & (P3[:, 1] < ro_[1]) & (t >= 0); dP[k_] = mu2[k_]
    dy_ = (P3[:, 1] - ro_[1]); dP += en * (.0034 * np.exp(-(dy_ / .050) ** 2) * np.abs(np.sin(g)) ** 2 + .0042 * np.exp(-((dy_ - .012) / .026) ** 2 - (g / .55) ** 2) - .0022 * np.exp(-((dy_ - .012) / .030) ** 2 - ((np.abs(g) - .95) / .22) ** 2))      # rodilla algo más ancha y la rótula
for l_ in 'lr':
    for nom, cm in (('muslo', HA['thigh_' + l_] * .5 + HA['calf_' + l_] * .5), ('gemelo', HA['calf_' + l_] * .70 + HA['foot_' + l_] * .30)):
        k_ = (np.abs(P3[:, 1] - cm[1]) < .008) & (np.abs(P3[:, 0] - cm[0]) < .13) & ~brazo; Z_ = P3[k_]; Y_ = Z_ + (N3 * suave(dP, 4)[:, None])[k_]; print(nom, l_, 'ancho %.1f -> %.1f cm, fondo %.1f -> %.1f cm' % tuple(100 * q for q in (np.ptp(Z_[:, 0]), np.ptp(Y_[:, 0]), np.ptp(Z_[:, 2]), np.ptp(Y_[:, 2]))))
P3 = P3 + N3 * suave(dP, 4)[:, None]; N3 = normales(P3)
# bóxer: de la cintura a medio muslo alto, separado 3 mm y sin relieve debajo
yc_ = P3[:, 1]; bx = (y < CIN + .0006) & (y > PER - .0006); cara = bx[Q].all(1)
PB = P3.copy(); liso = suave(P3, 30); entre = ga(x, .07) * ss(cad - .17, cad - .10, y) * ss(cad + .03, cad - .02, y); PB = PB * (1 - .8 * entre[:, None]) + liso * .8 * entre[:, None]
PB += normales(PB) * (.0030 + .0016 * np.clip(ss(CIN - .031, CIN - .029, y) + ss(PER + .0125, PER + .0115, y), 0, 1) - .0026 * (ss(CIN - .002, CIN, y) + ss(PER + .002, PER, y)))[:, None]; NB = normales(PB)
arr = y[Q].mean(1) > cad - .08; piel_ = ~cara | (np.minimum(CIN - y[Q].max(1), y[Q].min(1) - PER) < .022)
sup = [(P3, N3, piel_ & arr, som), (P3, N3, piel_ & ~arr, som), (PB, NB, cara, som * 0 + 1)]
# cinturilla del pantalón
bc = (y < CIN + .0126) & (y > CIN - .0526); cc_ = bc[Q].all(1); PC = P3.copy()
qp = [q for m_ in J['meshes'] if m_['name'] == 'pantalon' for q in m_['primitives']][0]; PP_ = acc(qp['attributes']['POSITION']); zp = PP_[(PP_[:, 1] > cad - .028) & (PP_[:, 1] < cad - .004)]
cz = float((zp[:, 2].max() + zp[:, 2].min()) / 2); tp = np.arctan2(zp[:, 0], zp[:, 2] - cz); rp = np.hypot(zp[:, 0], zp[:, 2] - cz); gr = np.linspace(-math.pi, math.pi, 73)[:-1]
ri = np.array([rp[np.abs(np.angle(np.exp(1j * (tp - g_)))) < .16].max() for g_ in gr]); ker = np.exp(-(np.arange(-6, 7) / 2.6) ** 2); ker /= ker.sum(); ri = np.convolve(np.concatenate([ri[-6:], ri, ri[:6]]), ker, 'valid')
tc = np.arctan2(PC[:, 0], PC[:, 2] - cz); rr = np.interp(tc, np.append(gr, math.pi), np.append(ri, ri[0])) - .003; rb = np.hypot(PC[:, 0], PC[:, 2] - cz)
rm = np.zeros(len(PC))      # contorno liso de la cadera: la cinturilla pasa por encima del surco de la espalda, no se mete en él
fr_ = np.where(bc & np.isfinite(rb))[0]
for i in fr_:
    w_ = np.exp(-(np.angle(np.exp(1j * (tc[fr_] - tc[i]))) / .30) ** 2 - ((PC[fr_, 1] - PC[i, 1]) / .007) ** 2); rm[i] = (w_ * rb[fr_]).sum() / w_.sum()
rb = np.maximum(rb, rm) - .002; rr = np.where(PC[:, 1] > CIN - .031, np.maximum(rr, rb + .004), rr)      # por debajo manda el pantalón: ahí ya no hay piel que tapar
rr = rr + (rb + .005 - rr) * ss(-.25, .85, (PC[:, 1] - (CIN - .0526)) / .065)      # arriba el elástico aprieta la cintura
bj_ = 1 - ss(.0, .009, PC[:, 1] - (CIN - .0526)); rr -= .005 * bj_; PC[:, 1] -= .008 * bj_      # el borde de abajo remata hacia dentro: no queda rendija con el pantalón
PC[:, 0] = np.sin(tc) * rr; PC[:, 2] = cz + np.cos(tc) * rr
sup.append((PC, normales(PC), cc_, som * 0 + 1))
# glb
buf = bytearray(); G = {"asset": {"version": "2.0", "generator": "cuerpo_base.py"}, "scene": 0, "scenes": [dict(J['scenes'][0])], "nodes": [], "skins": [], "meshes": [{"name": q, "primitives": []} for q in ("tronco", "piernas", "boxer", "cintura")], "materials": [{"name": q} for q in ("cb_tronco", "cb_piernas", "cb_boxer", "cb_cintura")], "accessors": [], "bufferViews": []}
def pon(v, ct, ty, nrm=False, mm=False):
    while len(buf) % 4: buf.append(0)
    G['bufferViews'].append({"buffer": 0, "byteOffset": len(buf), "byteLength": v.nbytes}); q = {"bufferView": len(G['bufferViews']) - 1, "componentType": ct, "count": len(v), "type": ty}
    if nrm: q["normalized"] = True
    if mm: q["min"] = v.min(0).tolist(); q["max"] = v.max(0).tolist()
    buf.extend(v.tobytes()); G['accessors'].append(q); return len(G['accessors']) - 1
orden = [jn.index(q) if q in jn else jn.index('pelvis') for q in bn]
for im, (PP, NN, ca, so) in enumerate(sup):
    L = QL[ca]; V_ = Q[ca]; uv_ = UL[L.ravel()]
    if im == 3:      # cinturilla: coordenadas en metros, sin costura que cruce una cara
        ta = tc[V_]; ta = ta[:, :1] + np.angle(np.exp(1j * (ta - ta[:, :1]))); uv_ = np.stack([ta.ravel() * .145, PP[V_.ravel(), 1] - PP[np.unique(V_), 1].min()], 1)
    cl = np.concatenate([V_.reshape(-1, 1).astype('f8'), np.round(uv_, 5)], 1); un, ix = np.unique(cl, axis=0, return_inverse=True); vv = un[:, 0].astype(int); tr = ix.reshape(-1, 4); tr = np.concatenate([tr[:, [0, 1, 2]], tr[:, [0, 2, 3]]]); tr = tr[(tr[:, 0] != tr[:, 1]) & (tr[:, 1] != tr[:, 2]) & (tr[:, 0] != tr[:, 2])]
    w = W[vv]; k4 = np.argsort(-w, 1)[:, :4]; w4 = np.take_along_axis(w, k4, 1); w4 /= w4.sum(1, keepdims=True); kk = np.array(orden)[k4]; kk[w4 == 0] = 0
    col = np.ones((len(vv), 4), 'f4'); col[:, 0] = so[vv] / 1.15; col[:, 1] = np.maximum(ss(cad + .14, cad + .30, y[vv]), bz[vv] > .5); col[:, 2] = ss(.105, .125, y[vv]) * (.55 + .45 * funde[vv]); col[:, 3] = pe[vv]      # A junto a la piel de siempre · R sombra · G pecho (bajo la camiseta se encoge) · B 0 en el pie
    G['meshes'][im]['primitives'].append({"material": im, "attributes": {"POSITION": pon(PP[vv].astype('<f4'), 5126, "VEC3", mm=True), "NORMAL": pon(NN[vv].astype('<f4'), 5126, "VEC3"), "TEXCOORD_0": pon(un[:, 1:].astype('<f4'), 5126, "VEC2"), "COLOR_0": pon(np.round(col * 255).clip(0, 255).astype('u1'), 5121, "VEC4", True), "JOINTS_0": pon(kk.astype('<u2'), 5123, "VEC4"), "WEIGHTS_0": pon(w4.astype('<f4'), 5126, "VEC4")}, "indices": pon(tr.astype('<u4').reshape(-1), 5125, "SCALAR")})
    print('superficie', im, len(vv), 'vertices', len(tr), 'triangulos')
for q in J['nodes']: G['nodes'].append({c: v for c, v in q.items() if c not in ('mesh', 'skin', 'extras')})
G['skins'].append({"joints": sk['joints'], "inverseBindMatrices": pon(acc(sk['inverseBindMatrices']).astype('<f4'), 5126, "MAT4")})
if 'skeleton' in sk: G['skins'][0]['skeleton'] = sk['skeleton']
for i, q in enumerate(J['nodes']):
    if 'mesh' in q and J['meshes'][q['mesh']]['name'] == 'piel': G['nodes'][i].update(name='tronco', mesh=0, skin=0); ip = i
pad = [q for q in G['nodes'] + G['scenes'] if ip in q.get('children', q.get('nodes', []))][0]
for i, q in ((1, 'piernas'), (2, 'boxer'), (3, 'cintura')): G['nodes'].append({"name": q, "mesh": i, "skin": 0}); pad['children' if 'children' in pad else 'nodes'].append(len(G['nodes']) - 1)
quita = {i for i, q in enumerate(J['nodes']) if 'mesh' in q and J['meshes'][q['mesh']]['name'] != 'piel'}
for q in G['nodes'] + G['scenes']:
    for c in ('children', 'nodes'):
        if c in q: q[c] = [z_ for z_ in q[c] if z_ not in quita]
        if c in q and not q[c]: q.pop(c)
while len(buf) % 4: buf.append(0)
G['buffers'] = [{"byteLength": len(buf)}]; t = json.dumps(G, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
open(a[1], 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(buf)) + struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(buf), 0x004E4942) + bytes(buf))
if len(a) > 2:
    from mathutils import Vector
    sc = bpy.context.scene
    def malla(nom, PP, caras, color, som_):
        q = bpy.data.meshes.new(nom); q.from_pydata([(p[0], -p[2], p[1]) for p in PP], [], [list(dict.fromkeys(map(int, c))) for c in caras]); z_ = bpy.data.objects.new(nom, q); sc.collection.objects.link(z_)
        for p in q.polygons: p.use_smooth = True
        k = q.color_attributes.new('som', 'FLOAT_COLOR', 'POINT')
        for i, c in enumerate(som_): k.data[i].color = (color[0] * c, color[1] * c ** 1.25, color[2] * c ** 1.35, 1)
    for q in bpy.data.objects: q.hide_render = True
    pi_ = (.62, .40, .29); malla('a', P3, Q[piel_], pi_, som); malla('b', PB, Q[cara], (.06, .06, .07), som * 0 + 1); malla('c', PA, IA, pi_, np.ones(len(PA)))
    sc.render.engine = 'BLENDER_WORKBENCH'; h = sc.display.shading; h.light = 'STUDIO'; h.color_type = 'VERTEX'; sc.render.resolution_x = 560; sc.render.resolution_y = 800
    ca = bpy.data.cameras.new('k'); cc = bpy.data.objects.new('k', ca); sc.collection.objects.link(cc); sc.camera = cc; ca.lens = 85
    for i, (g, al, di) in enumerate(((0, 1.35, 1.9), (40, 1.35, 1.9), (180, 1.35, 1.9), (0, .97, 4.9), (90, .97, 4.9), (180, .97, 4.9))):
        c = Vector((0, 0, al)); r = math.radians(g); cc.location = c + Vector((math.sin(r), -math.cos(r), .05)) * di; cc.rotation_euler = (c - cc.location).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = '%s/t%d.png' % (a[2], i); bpy.ops.render.render(write_still=True)
