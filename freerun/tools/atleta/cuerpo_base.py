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
mano = grupo('hand', 'thumb', 'index', 'middle', 'ring', 'pinky', 'lowerarm'); cab_ = grupo('head')
bra = grupo('upperarm')
fu = [v for v in bm.verts if gi not in v[dl] or peso(v, mano) > .30 or peso(v, cab_) > .05 or v.co.z > cue + .055]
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
yx = cad + .70 * ALTO                       # apéndice xifoides: donde se abren las costillas
print('cadera %.3f cuello %.3f ombligo %.3f xifoides %.3f vertices %d triangulos %d' % (cad, cue, yo, yx, len(P), len(T)))
u = (y - yo) / (yx - yo)                     # 0 ombligo · 1 xifoides
an = np.interp(u, [-1.0, -.4, 0, .5, 1.0], [.026, .046, .058, .064, .058])      # media anchura del recto abdominal
d = np.zeros(len(P)); som = np.ones(len(P)); tron = ss(cad - .10, cad - .02, y) * ss(cue, cue - .10, y) * (1 - ss(.15, .5, W[:, [bn.index(q) for q in bn if q.startswith(('upperarm', 'clavicle'))]].sum(1)))
dentro = ss(1.10, .90, ax / an) * del_ * ss(-1.25, -.8, u) * ss(1.16, 1.0, u)
# rectos: dos columnas con sus tres cortes
izq = np.where(x > 0, .018, -.018)      # los cortes no van a la par: uno un dedo más alto
cor = [.08, .40, .72]; sur = sum(ga(u - c - izq + .07 * (ax / an) ** 2, .045) for c in cor)
d += .0068 * dentro * (1 - ga(ax / an - .0, .16)) * np.sqrt(np.clip(1 - (np.clip(ax / an - .5, -1, 1) / .62) ** 2, 0, 1))
d -= .0074 * dentro * sur * ss(.10, .3, ax / an)
blq = np.cos(np.clip((ax / an - .5) / .5, -1, 1) * math.pi / 2); d += .0024 * dentro * blq * (1 - np.clip(sur, 0, 1))
alba = ga(ax, .0070) * del_ * ss(-.55, -.1, u) * ss(1.15, 1.0, u); d -= .0013 * alba; d += .0034 * ga(ax, .010) * del_ * ss(yx - .05, yx, y)
semi = ga(ax / an - 1.10, .22) * del_ * ss(-.9, -.3, u) * ss(1.12, .9, u); d -= .0038 * semi
# la V de la ingle
yv = cad + .005 + (ax - .035) * .95; ve = ga(y - yv, .011) * ss(.03, .055, ax) * ss(.150, .115, ax) * np.clip(del_ + .5 * lad, 0, 1); d -= .0036 * ve
d += .0045 * ga(y - yv - .034, .024) * ss(.05, .09, ax) * np.clip(del_ + lad, 0, 1) * ss(.9, .2, u)      # oblicuo externo, por encima
# arco de las costillas
yc = yx - .02 - np.clip(ax - .012, 0, 1) ** 1.3 * 1.55; arco = ga(y - yc, .012) * ss(.01, .04, ax) * ss(.145, .10, ax) * del_; d += .0022 * ga(y - yc - .014, .014) * ss(.01, .04, ax) * ss(.145, .10, ax) * del_; d -= .0014 * arco
# serrato y dientes del oblicuo
fr = ss(.100, .130, ax) * ss(-.03, .015, z) * np.clip(1.2 - esp * 2.2, 0, 1); hh = (y - (yx - .135)) / .135
dien = ss(0, .12, hh) * ss(1.0, .86, hh) * fr; fase = (y + .55 * (z - .02)) / .040; d += .0023 * dien * np.cos(fase * 2 * math.pi)
# espalda: surco de la columna y lumbares
es = ss(1.35, .7, u); d -= .0036 * ga(ax, .013) * esp * ss(1.9, 1.5, u); d += .0038 * ga(ax - .036, .022) * esp * ss(-.95, -.35, u) * ss(1.5, .8, u)
d -= .0024 * ga(ax - .074, .014) * esp * es * ss(-.8, -.2, u)
for lx in (-1, 1): d -= .0030 * ga(np.hypot(x - lx * .030, y - (cad + .045)), .011) * esp      # hoyuelos
d += .0045 * ga(ax - .125, .030) * esp * ss(.2, .9, u)      # dorsal
d += .0032 * ga(ax / an - 1.55, .34) * np.clip(del_ + lad, 0, 1) * ss(-.5, 0, u) * ss(1.0, .6, u) * (1 + .5 * np.cos((y + .7 * ax) / .034 * math.pi))      # oblicuos
bor = tron
P2 = P + N * (d * bor)[:, None]
# suaviza una pizca los escalones
E = np.concatenate([Q[:, [0, 1]], Q[:, [1, 2]], Q[:, [2, 3]], Q[:, [3, 0]]]); E = np.unique(np.sort(E[E[:, 0] != E[:, 1]], 1), axis=0)
def suave(v, k):
    for _ in range(k):
        s_ = np.zeros_like(v); c = np.zeros(len(v))
        np.add.at(s_, E[:, 0], v[E[:, 1]]); np.add.at(s_, E[:, 1], v[E[:, 0]]); np.add.at(c, E[:, 0], 1); np.add.at(c, E[:, 1], 1)
        v = v * .5 + .5 * s_ / c.reshape((-1,) + (1,) * (v.ndim - 1))
    return v
dd = np.einsum('ij,ij->i', P2 - P, N); P2 = P + N * suave(dd, 1)[:, None]; N2 = normales(P2)
# sombra: lo hundido respecto a su entorno
hon = np.einsum('ij,ij->i', suave(P2, 14) - P2, N2); som = np.clip(1 - 42 * np.clip(hon, 0, 1) + 28 * np.clip(-hon, 0, .004), .66, 1.08)
om = ga(np.hypot(x, y - yo), .0085) * del_; som *= 1 - .45 * om
# ajuste al esqueleto actual: cada hueso llevó su sitio nuevo; donde hay piel del atleta (misma UV) se casa con ella
sk = J['skins'][0]; jn = [J['nodes'][q]['name'] for q in sk['joints']]; IB = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); HA = {q: np.linalg.inv(IB[i])[:3, 3] for i, q in enumerate(jn)}
H0 = {b.name: np.array(mw @ b.head_local)[[0, 2, 1]] * [1, 1, -1] for b in rig.data.bones}; DB = np.array([HA[q] - H0[q] if q in HA else np.zeros(3) for q in bn])
D = W @ DB
from mathutils.bvhtree import BVHTree
from mathutils import Vector
P3 = P2 + suave(D, 4); N3 = normales(P3)
arbol = BVHTree.FromPolygons([tuple(q) for q in PA], [tuple(map(int, t)) for t in IA]); bz = ss(.25, .6, W[:, [i for i, q in enumerate(bn) if q.startswith(('upperarm', 'lowerarm'))]].sum(1)); fijo = np.zeros(len(P), bool); des = np.zeros(len(P))
for vuelta in range(4):
    fijo[:] = False
    for i in np.where((y > cad + .30) | (bz > .5))[0]:
        q, nq, _, dq = arbol.find_nearest(Vector(P3[i]), .045)
        if q is None or np.dot(np.array(nq), N3[i]) < .35: continue
        v = np.array(q) - P3[i]; h_ = float(v @ N3[i])
        if np.linalg.norm(v - h_ * N3[i]) < .006: fijo[i] = True; des[i] = h_
    for _ in range(160):      # el desnivel se reparte hacia el pecho y la espalda sin escalón
        l_ = suave(des, 1); des = np.where(fijo, des, l_)
    P3 = P3 + N3 * (des * np.maximum(ss(cad + .18, cad + .36, y), bz))[:, None]; N3 = normales(P3); des[:] = 0
print('casados con la piel del atleta: %d de %d' % (fijo.sum(), len(P)))
# por encima del borde dentado de la piel de siempre y, cuatro centímetros más allá, por debajo de ella: el cruce de las dos no se ve
_, mi_ = np.unique(np.round(PA, 5), axis=0, return_inverse=True); mi_ = mi_.ravel(); ar_ = np.sort(mi_[np.concatenate([IA[:, [0, 1]], IA[:, [1, 2]], IA[:, [2, 0]]])], 1); au, ac_ = np.unique(ar_, axis=0, return_counts=True)
inv = np.zeros(mi_.max() + 1, int); inv[mi_] = np.arange(len(mi_)); bo = PA[inv[np.unique(au[ac_ == 1])]]; bo = bo[(bo[:, 1] > cad + .2) & ((np.abs(bo[:, 0]) > .2) | (bo[:, 1] < cue + .03))]
bo = bo[~((np.abs(bo[:, 0]) > .30) & (bo[:, 1] < 1.45))]
dB = np.full(len(P), 9.)
for i in np.where(y > cad + .25)[0]: dB[i] = np.min(np.linalg.norm(bo - P3[i], axis=1))
P3 += N3 * (fijo * (.0012 - .0062 * ss(.014, .040, dB)))[:, None]
# en la unión, la misma luz que la piel de al lado: se copia su normal y se reparte hacia dentro
f_ = np.cross(PA[IA[:, 1]] - PA[IA[:, 0]], PA[IA[:, 2]] - PA[IA[:, 0]]); _, mis = np.unique(np.round(PA, 5), axis=0, return_inverse=True); mis = mis.ravel(); na = np.zeros((mis.max() + 1, 3))
for k in range(3): np.add.at(na, mis[IA[:, k]], f_)
na = na[mis]; na /= np.maximum(np.linalg.norm(na, axis=1, keepdims=True), 1e-9); dn = np.zeros_like(P3)
for i in np.where(fijo)[0]:
    q, _, t, _ = arbol.find_nearest(Vector(P3[i])); w = 1 / (np.linalg.norm(PA[IA[t]] - np.array(q), axis=1) + 1e-5); v = (w[:, None] * na[IA[t]]).sum(0); dn[i] = v / np.linalg.norm(v) - N3[i]
pe = fijo.astype(float)
for _ in range(9): pe = np.where(fijo, 1., suave(pe, 1))
pe = ss(.08, .8, pe)
for _ in range(14): dn = np.where(fijo[:, None], dn, suave(dn, 1))
N3 = N3 + dn; N3 /= np.linalg.norm(N3, axis=1, keepdims=True)
# bóxer: de la cintura a medio muslo alto, separado 3 mm y sin relieve debajo
yc_ = P3[:, 1]; bx = (y < CIN + .0006) & (y > PER - .0006); cara = bx[Q].all(1)
PB = P3.copy(); liso = suave(P3, 30); entre = ga(x, .07) * ss(cad - .17, cad - .10, y) * ss(cad + .03, cad - .02, y); PB = PB * (1 - .8 * entre[:, None]) + liso * .8 * entre[:, None]
PB += normales(PB) * (.0030 + .0016 * np.clip(ss(CIN - .031, CIN - .029, y) + ss(PER + .0125, PER + .0115, y), 0, 1) - .0026 * (ss(CIN - .002, CIN, y) + ss(PER + .002, PER, y)))[:, None]; NB = normales(PB)
arr = y[Q].mean(1) > cad - .08; piel_ = ~cara | (np.minimum(CIN - y[Q].max(1), y[Q].min(1) - PER) < .022)
sup = [(P3, N3, piel_ & arr, som), (P3, N3, piel_ & ~arr, som), (PB, NB, cara, som * 0 + 1)]
# cinturilla del pantalón
bc = (y < CIN + .0126) & (y > CIN - .0526); cc_ = bc[Q].all(1); PC = P3.copy()
qp = [q for m_ in J['meshes'] if m_['name'] == 'pantalon' for q in m_['primitives']][0]; PP_ = acc(qp['attributes']['POSITION']); zp = PP_[(PP_[:, 1] > cad - .01) & (PP_[:, 1] < cad + .06)]
cz = float((zp[:, 2].max() + zp[:, 2].min()) / 2); tp = np.arctan2(zp[:, 0], zp[:, 2] - cz); rp = np.hypot(zp[:, 0], zp[:, 2] - cz); gr = np.linspace(-math.pi, math.pi, 73)[:-1]
ri = np.array([rp[np.abs(np.angle(np.exp(1j * (tp - g_)))) < .16].max() for g_ in gr]); ker = np.exp(-(np.arange(-6, 7) / 2.6) ** 2); ker /= ker.sum(); ri = np.convolve(np.concatenate([ri[-6:], ri, ri[:6]]), ker, 'valid')
tc = np.arctan2(PC[:, 0], PC[:, 2] - cz); rr = np.interp(tc, np.append(gr, math.pi), np.append(ri, ri[0])) + .003; rb = np.hypot(PC[:, 0], PC[:, 2] - cz); rr = np.maximum(rr, rb + .004)
rr = rr + (rb + .005 - rr) * ss(.62, 1., (PC[:, 1] - (CIN - .0526)) / .065)      # arriba el elástico aprieta la cintura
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
    L = QL[ca]; V_ = Q[ca]; cl = np.concatenate([V_.reshape(-1, 1).astype('f8'), np.round(UL[L.ravel()], 5)], 1); un, ix = np.unique(cl, axis=0, return_inverse=True); vv = un[:, 0].astype(int); tr = ix.reshape(-1, 4); tr = np.concatenate([tr[:, [0, 1, 2]], tr[:, [0, 2, 3]]]); tr = tr[(tr[:, 0] != tr[:, 1]) & (tr[:, 1] != tr[:, 2]) & (tr[:, 0] != tr[:, 2])]
    w = W[vv]; k4 = np.argsort(-w, 1)[:, :4]; w4 = np.take_along_axis(w, k4, 1); w4 /= w4.sum(1, keepdims=True); kk = np.array(orden)[k4]; kk[w4 == 0] = 0
    col = np.ones((len(vv), 4), 'f4'); col[:, 0] = so[vv] / 1.15; col[:, 1] = ss(cad + .14, cad + .30, y[vv]); col[:, 2] = ss(.105, .125, y[vv]); col[:, 3] = pe[vv]      # A junto a la piel de siempre · R sombra · G pecho (bajo la camiseta se encoge) · B 0 en el pie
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
