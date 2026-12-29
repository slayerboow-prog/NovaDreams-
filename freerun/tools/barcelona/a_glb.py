"""Blender: une las mallas por sector, limpia caras coplanarias y exporta GLB (base = siempre a la vista; det = de cerca)."""
import bpy, sys, collections, numpy as np, os
npz, out = sys.argv[1:3]; d = np.load(npz); os.makedirs(out, exist_ok=True)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
g = collections.defaultdict(list)
for k in d.files:
    n, q = k.rsplit('|', 1)
    if q == 'v': s, capa, niv, mat = n.split('|'); g[(s, 'base' if niv in ('base', 'lejos', 'x') else 'det')].append((capa, niv, mat, n))
tot = 0; PZ = {k.split('|')[0] for k in d.files if '|x|' in k}
for (s, tipo), L in sorted(g.items()):
    objs = []; por = collections.defaultdict(list)
    for capa, niv, mat, n in L: por[f'{capa}_{niv}'].append((mat, n))
    for nom, ms in por.items():
        V, T, C, M, U, o = [], [], [], [], [], 0; me = bpy.data.meshes.new(f'{nom}'); 
        for i, (mat, n) in enumerate(ms):
            v, t, c = d[n+'|v'], d[n+'|t'], d[n+'|c']; V.append(np.c_[v[:,0], -v[:,2], v[:,1]]); T.append(t+o); C.append(c); U.append(d[n+'|u'] if n+'|u' in d.files else None); M.append(np.full(len(t), i)); o += len(v)
            me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        V, T, C, M = np.vstack(V), np.vstack(T), np.vstack(C), np.concatenate(M)
        me.vertices.add(len(V)); me.vertices.foreach_set('co', V.ravel().astype(np.float32)); me.loops.add(T.size); me.loops.foreach_set('vertex_index', T.ravel().astype(np.int32))
        me.polygons.add(len(T)); me.polygons.foreach_set('loop_start', np.arange(len(T), dtype=np.int32)*3); me.polygons.foreach_set('material_index', M.astype(np.int32))
        me.update(calc_edges=True); ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', (C if C.shape[1] == 4 else np.c_[C, np.ones(len(C))]).ravel().astype(np.float32)); me.color_attributes.active_color = ca; me.color_attributes.render_color_index = 0
        if U[0] is not None:
            uu = np.vstack(U)[T.ravel()]; uu[:,1] = 1-uu[:,1]; me.uv_layers.new(name='UVMap').data.foreach_set('uv', uu.ravel().astype(np.float32))
        SU = [i for i, (mat, _) in enumerate(ms) if mat in ('chapa', 'vidrio', 'trencadis', 'pluma')]; me.polygons.foreach_set('use_smooth', np.isin(M, SU))
        ob = bpy.data.objects.new(nom, me); bpy.context.collection.objects.link(ob); objs.append(ob); tot += len(me.polygons)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{out}/s_{s}_{tipo}.glb' if s not in PZ else f'{out}/pieza_{s}.glb', export_format='GLB', use_selection=True, export_yup=True, export_texcoords=True, export_normals=True, export_vertex_color='ACTIVE', export_materials='EXPORT', export_animations=False)
    for o in objs: bpy.data.objects.remove(o)
print('triángulos exportados', tot, 'MB', sum(os.path.getsize(f'{out}/{f}') for f in os.listdir(out) if f.endswith('.glb'))/1e6)
