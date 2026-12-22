"""Hornea ramas, arbustos, hierba y hiedra escaneados (Poly Haven, CC0) en un atlas de cartas 4x4.
blender -b --python cartas.py -- <carpeta modelos> <salida> <celdas i,j,...>"""
import bpy, sys, os, math, mathutils
src, out, cells = sys.argv[sys.argv.index('--') + 1:][:3]
V = mathutils.Vector
# celda: (modelo, objeto, centro (o None=todo), radio, giro z, inclinación)
C = {0: ('island_tree_01', '', V((1.2, 0.3, 3.6)), 0.85, 0, 0), 1: ('island_tree_01', '', V((-1.1, -.8, 3.4)), 0.85, 1.3, 0), 2: ('island_tree_01', '', V((.2, 1.2, 4.0)), 0.8, 2.6, 0), 3: ('island_tree_01', '', V((-.4, 0, 4.4)), 0.8, 4, 0),
     4: ('searsia_lucida', 'lucida_a', None, 0, 0, 0), 5: ('searsia_lucida', 'lucida_c', None, 0, 1, 0), 6: ('searsia_lucida', 'lucida_d', None, 0, 2, 0), 7: ('searsia_burchellii', 'small', None, 0, 0, 0),
     8: ('grass_medium_01', 'tall_a', None, 0, 0, 0), 9: ('grass_medium_01', 'mid_a', None, 0, 0, 0), 10: ('fern_02', 'fern_02_b', None, 0, 0, .5), 11: ('periwinkle_plant', '01', None, 0, 0, 0),
     12: ('shrub_01', '', V((0, 0, .2)), .28, 0, 0), 13: ('shrub_01', '', V((1.1, 0, .2)), .28, 0, 0), 14: ('grass_medium_01', 'tall_c', None, 0, 1, 0), 15: ('periwinkle_plant', '02', None, 0, 1, 0)}
for cell in map(int, cells.split(',')):
    mod, pat, c, r, rz, tilt = C[cell]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f'{src}/{mod}/{mod}.gltf')
    for o in list(bpy.data.objects):
        if o.type != 'MESH' or pat not in o.name: bpy.data.objects.remove(o)
    pts = []
    for o in bpy.data.objects:
        if c is None: o.location = (0, 0, 0)
        else:
            import numpy as np
            me = o.data; co = np.empty(len(me.vertices) * 3, 'f'); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3) + np.array(o.location)
            far = np.linalg.norm(co - np.array(c), axis=1) > r * (1 + .0 * r)
            import bmesh
            bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(far)[0]], context='VERTS'); bm.to_mesh(me); bm.free()
        pts += [o.matrix_basis @ v.co for v in o.data.vertices]
    for m in bpy.data.materials:
        if not m.node_tree: continue
        nt = m.node_tree; b = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if not b: continue
        base = b.inputs['Base Color']; al = b.inputs['Alpha']; ou = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
        e = nt.nodes.new('ShaderNodeEmission'); ao = nt.nodes.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = .25; ao.samples = 4
        mu = nt.nodes.new('ShaderNodeMix'); mu.data_type = 'RGBA'; mu.blend_type = 'MULTIPLY'; mu.inputs[0].default_value = .65
        if base.is_linked: nt.links.new(base.links[0].from_socket, mu.inputs[6])
        else: mu.inputs[6].default_value = base.default_value
        nt.links.new(ao.outputs['Color'], mu.inputs[7]); nt.links.new(mu.outputs[2], e.inputs[0])
        t = nt.nodes.new('ShaderNodeBsdfTransparent'); x = nt.nodes.new('ShaderNodeMixShader')
        if al.is_linked: nt.links.new(al.links[0].from_socket, x.inputs[0])
        else: x.inputs[0].default_value = 1
        nt.links.new(t.outputs[0], x.inputs[1]); nt.links.new(e.outputs[0], x.inputs[2]); nt.links.new(x.outputs[0], ou.inputs[0])
    R = mathutils.Matrix.Rotation(tilt, 3, 'X') @ mathutils.Matrix.Rotation(rz, 3, 'Z')
    q = [R @ p for p in pts[::7]]; lo = V([min(p[i] for p in q) for i in range(3)]); hi = V([max(p[i] for p in q) for i in range(3)])
    s = max(hi.x - lo.x, hi.z - lo.z) * 1.02; cx = (lo.x + hi.x) / 2; bottom = lo.z if c is None else (lo.z + hi.z) / 2 - s / 2
    E = bpy.data.objects.new('E', None); bpy.context.collection.objects.link(E)
    for o in bpy.data.objects:
        if o.type == 'MESH': o.matrix_world = R.to_4x4() @ o.matrix_basis
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = s; co = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(co)
    co.location = (cx, lo.y - 5, bottom + s / 2); co.rotation_euler = (math.pi / 2, 0, 0); S = bpy.context.scene; S.camera = co
    S.render.engine = 'CYCLES'; S.cycles.samples = 24; S.cycles.use_denoising = False; S.cycles.transparent_max_bounces = 32; S.cycles.max_bounces = 2; S.render.film_transparent = True
    S.render.resolution_x = S.render.resolution_y = 512; S.view_settings.view_transform = 'Standard'; S.render.image_settings.color_mode = 'RGBA'; S.render.threads_mode = 'FIXED'; S.render.threads = 1
    S.render.filepath = f'{out}/c{cell:02d}.png'; bpy.ops.render.render(write_still=True); print('CELDA', cell, round(s, 2), flush=True)
