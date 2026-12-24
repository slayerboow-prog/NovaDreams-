"""PROJECT FREERUN · atleta premium: quita la piel del hombro y del arranque del brazo, que la manga tapa siempre.
Uso: python3 tools/atleta/oculta_sisa.py entrada.glb salida.glb [hasta]
Con el brazo por delante o el hombro encogido esa piel salía por fuera de la tela en la sisa. Se quita hasta `hasta` metros
del hombro hacia el codo (la manga llega mucho más abajo); los vértices se quedan, sólo se van los triángulos."""
import sys, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0]); from glb import Glb
g = Glb(sys.argv[1]); hasta = float(sys.argv[3]) if len(sys.argv) > 3 else .10
nom = [n.get('name') for n in g.j['nodes']]; m = g.malla('piel')
nodo = next(n for n in g.j['nodes'] if 'mesh' in n and g.j['meshes'][n['mesh']]['name'] == 'piel'); sk = g.j['skins'][nodo['skin']]
ib = g.lee(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); de = {nom[k]: i for i, k in enumerate(sk['joints'])}
o = lambda b: np.linalg.inv(ib[de[b]])[:3, 3]
for p in m['primitives']:
    P = g.lee(p['attributes']['POSITION']).astype(float); F = g.lee(p['indices']).reshape(-1, 3); fuera = np.zeros(len(P), bool)
    for l in 'lr':
        a, c = o('upperarm_' + l), o('lowerarm_' + l); L = np.linalg.norm(c - a); e = (c - a) / L; t = (P - a) @ e; r = np.linalg.norm(P - a - t[:, None] * e, axis=1)
        s = np.sign(a[0]); fuera |= (t < hasta) & (t > -.09) & (r < .13) & (P[:, 0] * s > abs(a[0]) - .06); print(l, 'hombro', a.round(3), 'largo', L.round(3))
    q = F[~fuera[F].any(1)]; print('PIEL', len(F), '->', len(q)); 
    if len(q) < len(F): p['indices'] = g.mete(q.reshape(-1, 1).astype(F.dtype), 'SCALAR')
g.guarda(sys.argv[2])
