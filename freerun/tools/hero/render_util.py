import bpy, math, mathutils
def setup_render(out, target=(0,0,1.0), dist=4.0, views=((0,'front'),(90,'side'),(180,'back')), lens=50, res=(512,768)):
    scn=bpy.context.scene
    scn.render.engine='CYCLES'; scn.cycles.samples=24; scn.cycles.device='CPU'; scn.cycles.use_denoising=True
    scn.render.resolution_x, scn.render.resolution_y = res
    scn.render.film_transparent=False
    w=bpy.data.worlds.new("w"); scn.world=w; w.use_nodes=True
    w.node_tree.nodes['Background'].inputs[0].default_value=(0.55,0.65,0.8,1); w.node_tree.nodes['Background'].inputs[1].default_value=0.8
    sun=bpy.data.objects.new("sun",bpy.data.lights.new("sun",'SUN')); scn.collection.objects.link(sun)
    sun.data.energy=3; sun.rotation_euler=(math.radians(50),0,math.radians(30))
    cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera=cam
    cam.data.lens=lens
    t=mathutils.Vector(target)
    for ang,name in views:
        a=math.radians(ang)
        cam.location=t+mathutils.Vector((math.sin(a)*dist,-math.cos(a)*dist,0.1))
        d=t-cam.location; cam.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
        scn.render.filepath=f"{out}_{name}.png"; bpy.ops.render.render(write_still=True)
