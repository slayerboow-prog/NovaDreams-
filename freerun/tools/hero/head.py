## Cabeza anime: esfera deformada (cráneo redondo, mandíbula estrecha y barbilla en punta), orejas
## simples y cara pintada proyectada desde delante (face.png).
import bpy, bmesh, math
from mathutils import Vector
import os
SP=os.environ.get("HERO_WORK", "/tmp/hero")
HERE=os.path.dirname(os.path.abspath(__file__))
# caja de la cabeza (metros): centro, semi-ancho, semi-fondo, semi-alto
HC=Vector((0,-0.012,1.685)); HW=0.096; HD=0.106; HH=0.120
def smooth(t): t=max(0,min(1,t)); return t*t*(3-2*t)
def shape(p):
    x,y,z=p.x,p.y,p.z          # esfera unidad; y<0 = cara
    if z<0:
        t=(-z)
        # mandíbula: se estrecha hacia la barbilla, la barbilla avanza un poco
        x*=1-0.30*smooth(t**2.6)        # mandíbula cuadrada y barbilla ancha (como la referencia)
        if y>0: y*=1-0.55*smooth(t*1.1)       # nuca recogida hacia el cuello
        else:   y*=1-0.10*smooth(t)
    else:
        x*=1.0+0.03*z-0.06*z*z
    # cara algo plana por delante
    if y<-0.55: y=-0.55-(-(y)-0.55)*0.55
    # pómulos
    if -0.6<z<0.1 and y<0: x*=1+0.05*math.exp(-((z+0.25)/0.25)**2)
    # nariz pequeña
    dn=math.hypot(x/0.12,(z+0.38)/0.14)
    if y<0 and dn<1: y-=0.06*(1-dn)**2
    return Vector((x*HW,y*HD,z*HH))+HC
def build_head():
    bm=bmesh.new(); bmesh.ops.create_uvsphere(bm,u_segments=48,v_segments=32,radius=1.0)
    for v in bm.verts: v.co=shape(v.co.copy())
    # UV: proyección frontal (x,z)
    uv=bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for l in f.loops:
            c=(l.vert.co-HC)
            l[uv].uv=(c.x/HW*0.5+0.5, c.z/HH*0.5+0.5)
    me=bpy.data.meshes.new("Face"); bm.to_mesh(me); bm.free()
    ob=bpy.data.objects.new("Face",me); bpy.context.scene.collection.objects.link(ob)   # no "Head": es el nombre del hueso
    for p in me.polygons: p.use_smooth=True
    # orejas
    for s in (1,-1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,radius=1,location=(s*HW*0.95,HC.y+0.018,HC.z-0.03))
        e=bpy.context.active_object; e.scale=(0.011,0.019,0.028); e.name="Ear"
        bpy.ops.object.shade_smooth(); bpy.ops.object.transform_apply(scale=True)
        for p in e.data.polygons: p.use_smooth=True
        e.data.uv_layers.new(name="UVMap")
        for l in e.data.loops: e.data.uv_layers[0].data[l.index].uv=(0.02,0.5)   # piel lisa (borde de la textura)
        bpy.ops.object.select_all(action='DESELECT'); e.select_set(True); ob.select_set(True)
        bpy.context.view_layer.objects.active=ob; bpy.ops.object.join()
    mat=bpy.data.materials.new("face_skin"); mat.use_nodes=True
    nt=mat.node_tree; bsdf=nt.nodes["Principled BSDF"]
    tx=nt.nodes.new("ShaderNodeTexImage"); tx.image=bpy.data.images.load(SP+"/face.png")
    nt.links.new(tx.outputs[0],bsdf.inputs["Base Color"]); bsdf.inputs["Roughness"].default_value=0.7
    ob.data.materials.append(mat)
    return ob
if __name__=="__main__":
    import sys; sys.path.insert(0,HERE)
    from render_util import setup_render
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_head()
    setup_render(SP+"/head", target=(0,0,1.68), dist=0.9, views=((0,'front'),(35,'tq'),(90,'side')), res=(400,480), lens=50)
