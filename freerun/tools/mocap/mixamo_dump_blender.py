"""Alternativa a mixamo_dump.gd cuando el importador FBX de Godot (ufbx) no puede leer el archivo:
  /opt/mh/blender-4.2.9-linux-x64/blender -b --python tools/mocap/mixamo_dump_blender.py -- anim.fbx pos.json
Mismo formato de salida (Y arriba, metros, 30 fps). Validado contra mixamo_dump.gd con "Sprint": idéntico."""
# Blender: vuelca posiciones de huesos de un FBX de Mixamo al formato de mixamo_dump.gd (Y arriba, metros)
import bpy, sys, json
argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src, automatic_bone_orientation=False)
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
act = arm.animation_data.action
f0, f1 = [int(round(v)) for v in act.frame_range]
sc = bpy.context.scene
src_fps = sc.render.fps / sc.render.fps_base
frames = []
n = int((f1 - f0) / src_fps * 30.0) + 1
for i in range(n):
    t = f0 + i / 30.0 * src_fps
    sc.frame_set(int(t), subframe=t - int(t))
    fr = {}
    for pb in arm.pose.bones:
        p = arm.matrix_world @ pb.head
        fr[pb.name.replace(":", "_")] = [round(p.x, 4), round(p.z, 4), round(-p.y, 4)]
    frames.append(fr)
json.dump({"anim": act.name, "bones": [b.name.replace(":", "_") for b in arm.pose.bones], "fps": 30.0,
           "frames": frames, "length": (f1 - f0) / src_fps}, open(out, "w"))
print("OK", len(frames), src_fps)
