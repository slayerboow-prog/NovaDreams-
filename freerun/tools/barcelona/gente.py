"""Peatones de Barcelona (Blender + MPFB, recursos CC0 de MakeHuman). Cada persona: una malla de cerca y otra de lejos, un atlas de 1024 y sus huesos.
uso: gente.py numero salida"""
import bpy, sys, os, math, json, numpy as np, addon_utils, random
from mathutils import Matrix, Vector
n, OUT = int(sys.argv[1]), sys.argv[2]
addon_utils.enable('bl_ext.user_default.mpfb', default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
from PIL import Image
D = LocationService.get_user_data()
# sexo, edad, músculo, peso, alto, raza, piel, ropa, pelo, zapatos, cejas, otro
G = [
 (1.0, .52, .55, .50, .55, 'caucasian', 'young_caucasian_male', 'male_casualsuit01', 'short02', 'shoes05', 'eyebrow001', None),
 (0.0, .50, .45, .45, .55, 'caucasian', 'young_caucasian_female', 'female_casualsuit01', 'long01', 'shoes01', 'eyebrow002', None),
 (1.0, .78, .45, .72, .45, 'caucasian', 'middleage_caucasian_male', 'male_casualsuit04', 'short04', 'shoes02', 'eyebrow004', None),
 (0.0, .75, .45, .62, .45, 'caucasian', 'middleage_caucasian_female', 'female_casualsuit02', 'bob01', 'shoes03', 'eyebrow005', None),
 (1.0, .50, .62, .45, .65, 'african', 'young_african_male', 'male_casualsuit03', 'afro01', 'shoes05', 'eyebrow006', None),
 (0.0, .50, .50, .50, .55, 'african', 'young_african_female', 'female_sportsuit01', 'braid01', 'shoes05', 'eyebrow007', None),
 (0.0, .48, .42, .40, .42, 'asian', 'young_asian_female', 'female_casualsuit01', 'bob02', 'shoes04', 'eyebrow008', None),
 (1.0, .55, .50, .48, .50, 'asian', 'young_asian_male', 'male_casualsuit05', 'short03', 'shoes06', 'eyebrow009', None),
 (1.0, .96, .35, .60, .38, 'caucasian', 'old_caucasian_male', 'male_elegantsuit01', 'short04', 'shoes02', 'eyebrow010', 'fedora01'),
 (0.0, .62, .48, .48, .62, 'caucasian', 'young_caucasian_female2', 'female_elegantsuit01', 'ponytail01', 'shoes03', 'eyebrow011', None)]
sx, ed, mu, pe, al, ra, piel, ropa, pelo, zap, ceja, otro = G[n]
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
raza = {'asian': 0.0, 'caucasian': 0.0, 'african': 0.0}; raza[ra] = 1.0
body = HumanService.create_human(scale=.1, macro_detail_dict={'gender': sx, 'age': ed, 'muscle': mu, 'weight': pe, 'proportions': .6, 'height': al, 'cupsize': .5, 'firmness': .6, 'race': raza})
rig = HumanService.add_builtin_rig(body, 'game_engine')
P = {}      # objeto -> (textura, casilla del atlas)
def tex(rel):      # la imagen de color que nombra el .mhmat de al lado
    d = os.path.dirname(os.path.join(D, rel)); r = None
    for f in sorted(os.listdir(d)):
        if f.endswith('.mhmat'):
            for l in open(os.path.join(d, f), errors='ignore'):
                if l.strip().startswith('diffuseTexture'): r = os.path.join(d, l.split(None, 1)[1].strip())
            if r and os.path.exists(r): return r
    return next((os.path.join(d, f) for f in sorted(os.listdir(d)) if f.endswith(('.png', '.jpg')) and 'normal' not in f and 'bump' not in f and not f.endswith('.thumb')), None)
HU = {'piel': (0, 0, 512, 512), 'ropa': (512, 0, 512, 512), 'pelo': (0, 512, 512, 512), 'zapato': (512, 512, 256, 256), 'ojo': (768, 512, 128, 128), 'ceja': (896, 512, 128, 128), 'pestana': (768, 640, 128, 128), 'otro': (512, 768, 256, 256)}
P[body] = (tex(f'skins/{piel}/x'), 'piel')
def add(rel, tipo, cas):
    p = os.path.join(D, rel); ob = HumanService.add_mhclo_asset(p, body, asset_type=tipo, subdiv_levels=0, material_type='GAMEENGINE'); P[ob] = (tex(rel) if cas != 'ojo' else os.path.join(D, 'eyes/materials/brown_eye.png'), cas); return ob
add('eyes/low-poly/low-poly.mhclo', 'Eyes', 'ojo'); add(f'eyebrows/{ceja}/{ceja}.mhclo', 'Eyebrows', 'ceja')
add(f'hair/{pelo}/{pelo}.mhclo', 'Hair', 'pelo'); add(f'clothes/{ropa}/{ropa}.mhclo', 'Clothes', 'ropa'); add(f'clothes/{zap}/{zap}.mhclo', 'Clothes', 'zapato')
if otro: add(f'clothes/{otro}/{otro}.mhclo', 'Clothes', 'otro')
A = Image.new('RGBA', (1024, 1024), (128, 110, 100, 0))
for ob, (t, c) in P.items():
    x, y, w, h = HU[c]; im = Image.open(t).convert('RGBA')
    if c not in ('pelo', 'ceja', 'pestana'): im.putalpha(255)
    else:      # el color sigue más allá del borde del pelo, para que no salgan halos
        q = np.array(im).astype(float); m = q[..., 3] > 90; q[~m, :3] = q[m][:, :3].mean(0) if m.any() else 40; im = Image.fromarray(q.astype(np.uint8), 'RGBA')
    A.paste(im.resize((w, h), Image.LANCZOS), (x, y))
A.save(f'{OUT}/p{n}.png')
BO = ['pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'head', 'clavicle_l', 'upperarm_l', 'lowerarm_l', 'hand_l', 'clavicle_r', 'upperarm_r', 'lowerarm_r', 'hand_r', 'thigh_l', 'calf_l', 'foot_l', 'ball_l', 'thigh_r', 'calf_r', 'foot_r', 'ball_r']
low = {b.name.lower(): b for b in rig.data.bones}; falta = [b for b in BO if b not in low]; print('huesos que faltan', falta)
def de(nm):      # dedos y demás -> el hueso conservado más cercano hacia arriba
    b = low.get(nm.lower())
    while b and b.name.lower() not in BO: b = b.parent
    return BO.index(b.name.lower()) if b else 0
rig.data.pose_position = 'REST'; dep = bpy.context.evaluated_depsgraph_get(); objs = []
for ob, (t, c) in P.items():
    ev = ob.evaluated_get(dep); me = bpy.data.meshes.new_from_object(ev, depsgraph=dep); me.transform(ob.matrix_world); o2 = bpy.data.objects.new(c, me); bpy.context.collection.objects.link(o2)
    for g in ob.vertex_groups: o2.vertex_groups.new(name=g.name)
    x, y, w, h = HU[c]; ul = me.uv_layers.active.data; uv = np.empty(len(ul)*2, np.float32); ul.foreach_get('uv', uv); uv = uv.reshape(-1, 2); uv = np.clip(uv, 0.004, .996); uv[:, 0] = (x+uv[:, 0]*w)/1024; uv[:, 1] = 1-(y+(1-uv[:, 1])*h)/1024; ul.foreach_set('uv', uv.ravel()); me.uv_layers.active.name = 'UV'
    for k in [l.name for l in me.uv_layers if l.name != 'UV']: me.uv_layers.remove(me.uv_layers[k])
    me.materials.clear(); objs.append((o2, c)); print(c, len(me.polygons), os.path.basename(t))
def malla(meta):      # meta: triángulos por casilla
    V = [[] for _ in range(6)]; of = 0
    for ob, c in objs:
        o = ob.copy(); o.data = ob.data.copy(); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active = o
        m = o.modifiers.new('t', 'TRIANGULATE'); nt = sum(len(p.vertices)-2 for p in o.data.polygons)
        if nt > meta[c]: d_ = o.modifiers.new('d', 'DECIMATE'); d_.ratio = meta[c]/nt
        ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh(); me.calc_loop_triangles(); gr = {g.index: de(g.name) if g.name.lower() in low else -1 for g in o.vertex_groups}
        W = np.zeros((len(me.vertices), len(BO)))
        for v in me.vertices:
            for g in v.groups:
                b = gr.get(g.group, -1)
                if b >= 0: W[v.index, b] += g.weight
        if (W.sum(1) == 0).any(): W[W.sum(1) == 0, BO.index('head') if c in ('pelo', 'ojo', 'ceja', 'otro') else 0] = 1
        idx = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, idx, 1); w /= w.sum(1)[:, None]
        co = np.array([v.co for v in me.vertices]); no = np.array([v.normal for v in me.vertices]); ul = me.uv_layers.active.data; mp = {}; T = []
        for t in me.loop_triangles:
            tr = []
            for vi, li in zip(t.vertices, t.loops):
                u = (round(ul[li].uv[0], 4), round(ul[li].uv[1], 4)); k = (vi, u)
                if k not in mp: mp[k] = len(mp)
                tr.append(mp[k]+of)
            T.append(tr)
        ks = list(mp); vi = np.array([k[0] for k in ks]); V[0].append(co[vi]); V[1].append(no[vi]); V[2].append(np.array([k[1] for k in ks])); V[3].append(idx[vi]); V[4].append(w[vi]); V[5].append(np.array(T)); of += len(ks)
        reg.setdefault(id(meta), []).append(np.full(len(ks), {'ropa': 1.0, 'pelo': .5}.get(c, 0.0)))
        ev.to_mesh_clear(); bpy.data.objects.remove(o)
    return [np.vstack(q) for q in V]+[np.concatenate(reg[id(meta)])]
reg = {}
M1 = {'piel': 1900, 'ropa': 1700, 'pelo': 1000, 'zapato': 420, 'ojo': 60, 'ceja': 60, 'pestana': 0, 'otro': 250}; M2 = {'piel': 260, 'ropa': 330, 'pelo': 170, 'zapato': 60, 'ojo': 0, 'ceja': 0, 'otro': 60}
cerca = malla(M1); _o = objs; objs = [q for q in objs if q[1] not in ('ojo', 'ceja')]; lejos = malla(M2)
# --- huesos: las animaciones CC0 del maniquí (UAL) pasadas a las proporciones de esta persona
R = {b: np.array(rig.matrix_world @ low[b].head_local) for b in BO}; PA = {}
for b in BO:
    q = low[b].parent
    while q and q.name.lower() not in BO: q = q.parent
    PA[b] = q.name.lower() if q else None
antes = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/home/user/NovaDreams-/freerun/assets/mocap/ual/UAL1_Standard.glb'); U = next(o for o in bpy.data.objects if o not in antes and o.type == 'ARMATURE')
ub = {b.name.lower(): b.name for b in U.data.bones}; RU = {b: U.matrix_world @ U.data.bones[ub[b]].matrix_local for b in BO}
HIJO = {'pelvis': 'spine_01', 'spine_01': 'spine_02', 'spine_02': 'spine_03', 'spine_03': 'neck_01', 'neck_01': 'head', 'head': None}
for s in 'lr': HIJO.update({f'clavicle_{s}': f'upperarm_{s}', f'upperarm_{s}': f'lowerarm_{s}', f'lowerarm_{s}': f'hand_{s}', f'hand_{s}': None, f'thigh_{s}': f'calf_{s}', f'calf_{s}': f'foot_{s}', f'foot_{s}': f'ball_{s}', f'ball_{s}': None})
AL = {}
for b in BO:
    h = HIJO[b]
    if h: AL[b] = (Vector(R[h]-R[b])).rotation_difference(RU[h].translation-RU[b].translation)
    else: AL[b] = AL.get(PA[b])
for b in ('pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01', 'head'): AL[b] = Matrix.Identity(3).to_quaternion()      # el tronco conserva su postura
for s in 'lr': AL[f'foot_{s}'] = AL[f'ball_{s}'] = Matrix.Identity(3).to_quaternion()
esc = R['thigh_l'][2]/max(RU['thigh_l'].translation.z, .01); AN = [('Walk_Loop', 32), ('Walk_Formal_Loop', 32), ('Idle_Loop', 32), ('Idle_Talking_Loop', 48), ('Jog_Fwd_Loop', 24), ('Sitting_Idle_Loop', 24), ('Sitting_Talking_Loop', 32)]; F = []; info = []
sc = bpy.context.scene
for an, nf in AN:
    ac = next(a for a in bpy.data.actions if a.name.startswith(an)); U.animation_data_create(); U.animation_data.action = ac
    if hasattr(U.animation_data, 'action_slot') and ac.slots: U.animation_data.action_slot = ac.slots[0]
    for tr_ in U.animation_data.nla_tracks: tr_.mute = True
    a, b_ = ac.frame_range; info.append([an, len(F), nf, round((b_-a)/sc.render.fps, 3)]); pies = []
    for k in range(nf):
        f = a+(b_-a)*k/nf; sc.frame_set(int(f), subframe=f-int(f)); m = {}; pos = {}
        for b in BO:
            pb = U.matrix_world @ U.pose.bones[ub[b]].matrix; dq = (pb.to_quaternion() @ RU[b].to_quaternion().inverted()) @ AL[b]; m[b] = np.array(dq.to_matrix())
            pos[b] = (np.array(pb.translation)-np.array(RU['pelvis'].translation))*esc+R['pelvis'] if PA[b] is None or b == 'pelvis' else pos[PA[b]]+m[PA[b]]@(R[b]-R[PA[b]])
        pies.append(min(pos['ball_l'][2]-R['ball_l'][2], pos['ball_r'][2]-R['ball_r'][2])); F.append((m, pos))
    if 'Sitting' not in an:      # los pies, al suelo
        baja = min(pies)
        for m, pos in F[-nf:]:
            for b in BO: pos[b] = pos[b]-np.array([0, 0, baja])
# a coordenadas de Godot: x, z, -y
C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); T = np.zeros((len(F), len(BO)*3, 4), np.float32)
for i, (m, pos) in enumerate(F):
    for j, b in enumerate(BO): r = m[b]; t = pos[b]-r@R[b]; r = C@r@C.T; t = C@t; T[i, j*3:j*3+3, :3] = r; T[i, j*3:j*3+3, 3] = t
s = {}
for nom, q in (('c', cerca), ('l', lejos)): s.update({nom+'v': (q[0]@C.T).astype(np.float32), nom+'n': (q[1]@C.T).astype(np.float32), nom+'u': np.c_[q[2][:, 0], 1-q[2][:, 1]].astype(np.float32), nom+'i': q[3].astype(np.uint8), nom+'w': q[4].astype(np.float32), nom+'t': q[5].astype(np.int32), nom+'r': q[6].astype(np.float32)})
np.savez_compressed(f'{OUT}/p{n}.npz', h=T, info=json.dumps(info), **s); print('PERSONA', n, 'cerca', len(cerca[5]), 'tri', len(cerca[0]), 'vért · lejos', len(lejos[5]), '· alto', round(float(cerca[0][:, 2].max()), 2), 'esc', round(float(esc), 2), info)
