##   blender -b --python tools/hero/assemble.py [-- salida.glb [--render]]
## Monta el protagonista completo sobre el esqueleto UAL: cuerpo, cabeza, pelo, ropa y zapatillas,
## pesos de piel y export a glb (solo la malla y el esqueleto, sin animaciones).
import bpy, bmesh, math, sys, json
from mathutils import Vector
import os
SP=os.environ.get("HERO_WORK", "/tmp/hero")
HERE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,HERE)
import body as BD, head as HM, hair as HR
import subprocess
os.makedirs(SP, exist_ok=True)
# texturas pintadas con PIL (python del sistema: el de Blender no lo trae)
subprocess.run(["python3", os.path.join(HERE,"face_tex.py"), SP+"/face.png"], check=True)
subprocess.run(["python3", os.path.join(HERE,"cloth_tex.py"), SP+"/top.png"], check=True)
subprocess.run(["python3", os.path.join(HERE,"cloth_tex.py"), SP+"/pants.png"], check=True)
OUT=sys.argv[sys.argv.index("--")+1] if "--" in sys.argv else os.path.join(HERE,"..","..","assets","characters","hero.glb")

def mat(name, col, rough=0.7, tex=None):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=col+(1,) if len(col)==3 else col
    b.inputs["Roughness"].default_value=rough
    if tex:
        t=m.node_tree.nodes.new("ShaderNodeTexImage"); t.image=bpy.data.images.load(tex)
        m.node_tree.links.new(t.outputs[0],b.inputs["Base Color"])
    return m

def from_region(src, name, keep, offset, inner=1.0):
    """copia de las caras de src cuyos 3 vértices cumplen keep(p), empujada offset(p) por la normal"""
    bm=bmesh.new(); bm.from_mesh(src.data); bm.normal_update()
    dele=[f for f in bm.faces if not all(keep(v.co) for v in f.verts)]
    bmesh.ops.delete(bm,geom=dele,context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=loose,context='VERTS')
    bm.normal_update()
    for v in bm.verts:
        k=inner if (v.normal.x*v.co.x<0 and v.co.z<0.80) else 1.0   # entrepierna: no juntar las perneras
        v.co=v.co+v.normal*offset(v.co)*k
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth=True
    return ob

def snap_hem(ob, zmax, zval):
    bm=bmesh.new(); bm.from_mesh(ob.data)
    for v in bm.verts:
        if v.is_boundary and v.co.z<zmax: v.co.z=zval
    bm.to_mesh(ob.data); bm.free()

def smooth_border(ob, iters=25):
    bm=bmesh.new(); bm.from_mesh(ob.data)
    bv=[v for v in bm.verts if v.is_boundary]
    for _ in range(iters):
        new={}
        for v in bv:
            nb=[e.other_vert(v) for e in v.link_edges if e.is_boundary]
            if len(nb)==2: new[v]=v.co*0.4+(nb[0].co+nb[1].co)*0.3
        for v,c in new.items(): v.co=c
    # la fila de dentro acompaña un poco (sin pliegue en el borde)
    for _ in range(3):
        for v in bm.verts:
            if v.is_boundary: continue
            if any(e.other_vert(v).is_boundary for e in v.link_edges):
                v.co=v.co*0.5+sum((e.other_vert(v).co for e in v.link_edges),Vector())/len(v.link_edges)*0.5
    bm.to_mesh(ob.data); bm.free()

def front_uv(ob, x0,x1,z0,z1):
    me=ob.data; uv=me.uv_layers.new(name="UVMap")
    for l in me.loops:
        c=me.vertices[l.vertex_index].co
        u=(c.x-x0)/(x1-x0)
        if c.y>0.02: u=1-u          # espalda: la P se lee bien también detrás
        uv.data[l.index].uv=(u,(c.z-z0)/(z1-z0))

def delete_verts(ob, cond):
    bm=bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if cond(v.co)],context='VERTS')
    bm.to_mesh(ob.data); bm.free()

def rounded_box(name, center, size, bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1,location=center)
    o=bpy.context.active_object; o.name=name; o.scale=size
    bpy.ops.object.transform_apply(scale=True)
    bv=o.modifiers.new("b",'BEVEL'); bv.width=bevel; bv.segments=4
    ss=o.modifiers.new("s",'SUBSURF'); ss.levels=1
    bpy.context.view_layer.objects.active=o
    bpy.ops.object.modifier_apply(modifier="b"); bpy.ops.object.modifier_apply(modifier="s")
    bpy.ops.object.shade_smooth()
    return o

def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE,"..","..","assets","mocap","ual","UAL1_Standard.glb"))
    arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
    for o in list(bpy.data.objects):
        if o.type=='MESH': bpy.data.objects.remove(o)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    arm.animation_data_clear()
    body=BD.build_body()
    dense=BD.build_body(3); dense.name='Dense'
    # camiseta de tirantes: tronco con sisas amplias y escote redondo
    def top_keep(p):
        if p.z<0.93 or p.z>1.53: return False
        ax=abs(p.x)
        if ax>0.235: return False
        if ((ax-0.250)/0.075)**2+((p.z-1.40)/0.16)**2<1: return False             # sisa de camiseta sin mangas
        if p.y<0.02 and (ax/0.062)**2+((p.z-1.50)/0.05)**2<1: return False        # cuello redondo delante
        if p.y>=0.02 and (ax/0.062)**2+((p.z-1.51)/0.04)**2<1: return False        # cuello detrás
        return True
    top=from_region(dense,"Top",top_keep,lambda p:0.009+0.012*max(0,(1.08-p.z)/0.15))
    smooth_border(top,6); snap_hem(top,1.0,0.945)
    front_uv(top,-0.25,0.25,0.90,1.50)
    top.data.materials.append(mat("suit_top",(1,1,1),0.8,SP+"/top.png"))
    # pantalón cargo holgado: más ancho hacia el tobillo
    def pants_keep(p): return 0.10<p.z<1.01 and abs(p.x)<0.24
    pants=from_region(dense,"Pants",pants_keep,lambda p:0.020+0.045*max(0,min(1,(0.8-p.z)/0.6))**1.1, inner=0.3)
    smooth_border(pants); snap_hem(pants,0.2,0.075); snap_hem(pants,2.0,1.0) if False else None
    # franja blanca lateral: textura con proyección de lado (u = fondo y, v = altura)
    me=pants.data; uvl=me.uv_layers.new(name="UVMap")
    for l in me.loops:
        c=me.vertices[l.vertex_index].co
        uvl.data[l.index].uv=((c.y+0.2)/0.4, c.z)
    pm=mat("cargo",(1,1,1),0.85,SP+"/pants.png"); pants.data.materials.append(pm)
    for ob in (top,pants):
        dm=ob.modifiers.new("dec",'DECIMATE'); dm.ratio=0.45
        bpy.context.view_layer.objects.active=ob; bpy.ops.object.modifier_apply(modifier="dec")
    bpy.data.objects.remove(dense)
    # bolsillos cargo en el lateral de los muslos
    pockets=[]
    for s in (1,-1):
        pk=rounded_box("Pocket",(s*0.165,0.0,0.60),(0.03,0.11,0.13),0.012)
        pk.data.materials.append(mat("cargo_pocket",(0.04,0.04,0.045),0.85)); pockets.append(pk)
    # el cuerpo se queda solo con lo visible (brazos, hombros, cuello) bajo la ropa no hace falta
    delete_verts(body,lambda p: (0.15<p.z<0.97 and abs(p.x)<0.23) or p.z<0.12)
    body.data.validate()
    body.data.materials.append(mat("body_skin",(0.86,0.58,0.42),0.7))
    head=HM.build_head(); hair=HR.build_hair()
    # proporción anime suave: cabeza ~10 % mayor (desde la base del cuello) y algo más baja
    piv=Vector((0,0.0,1.555))
    for ob in (head,hair):
        for v in ob.data.vertices: v.co=piv+(v.co-piv)*1.04+Vector((0,0,-0.03))
    # zapatillas: puntera redondeada blanca y suela negra
    shoes=[]
    for s in (1,-1):
        up=rounded_box("Shoe",(s*0.089,-0.05,0.068),(0.122,0.29,0.105),0.05)
        up.data.materials.append(mat("shoe_white",(0.92,0.92,0.92),0.5))
        so=rounded_box("Sole",(s*0.089,-0.05,0.018),(0.13,0.30,0.036),0.014)
        so.data.materials.append(mat("shoe_sole",(0.03,0.03,0.035),0.7))
        bpy.ops.object.select_all(action='DESELECT'); so.select_set(True); up.select_set(True)
        bpy.context.view_layer.objects.active=up; bpy.ops.object.join(); shoes.append(up)
    # muñequera negra (muñeca izquierda)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=0.037,depth=0.05,location=(0.715,0.066,1.441),rotation=(0,math.pi/2,0))
    band=bpy.context.active_object; band.name="Band"; bpy.ops.object.shade_smooth()
    band.data.materials.append(mat("band_cargo",(0.03,0.03,0.035),0.8))
    # ---- pesos
    bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); arm.select_set(True)
    bpy.context.view_layer.objects.active=arm
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    def rigid(ob, bone):
        vg=ob.vertex_groups.new(name=bone); vg.add(list(range(len(ob.data.vertices))),1.0,'REPLACE')
        ob.parent=arm; m=ob.modifiers.new("arm",'ARMATURE'); m.object=arm
    def transfer(ob):
        ob.parent=arm; m=ob.modifiers.new("arm",'ARMATURE'); m.object=arm
        dt=ob.modifiers.new("dt",'DATA_TRANSFER'); dt.object=body_full; dt.use_vert_data=True
        dt.data_types_verts={'VGROUP_WEIGHTS'}; dt.vert_mapping='POLYINTERP_NEAREST'
        dt.layers_vgroup_select_src='ALL'; dt.layers_vgroup_select_dst='NAME'
        bpy.context.view_layer.objects.active=ob
        bpy.ops.object.datalayout_transfer(modifier="dt")
        bpy.ops.object.modifier_move_to_index(modifier="dt",index=0)
        bpy.ops.object.modifier_apply(modifier="dt")
    # cuerpo completo (sin recortar) solo como fuente de pesos para la ropa
    body_full=BD.build_body(); body_full.name="BodyFull"
    bpy.ops.object.select_all(action='DESELECT'); body_full.select_set(True); arm.select_set(True)
    bpy.context.view_layer.objects.active=arm; bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    for ob in [top,pants]+pockets: transfer(ob)
    rigid(head,"Head"); rigid(hair,"Head"); rigid(band,"lowerarm_l")
    for sh in shoes:
        side="l" if sh.location.x>0 or sum(v.co.x for v in sh.data.vertices)>0 else "r"
        f=sh.vertex_groups.new(name="foot_"+side); b=sh.vertex_groups.new(name="ball_"+side)
        for v in sh.data.vertices:
            w=max(0,min(1,(-0.08-(v.co.y+sh.location.y))/0.06))
            f.add([v.index],1-w,'REPLACE'); b.add([v.index],w,'REPLACE')
        sh.parent=arm; m=sh.modifiers.new("arm",'ARMATURE'); m.object=arm
    bpy.data.objects.remove(body_full)
    return arm

if __name__=="__main__":
    arm=build()
    for o in list(bpy.data.objects):
        if o.type=='MESH' and o.parent is None:
            bpy.data.objects.remove(o)       # restos del archivo UAL (esfera de referencia)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=False, export_skins=True, export_apply=False)
    print("EXPORTED", OUT)
    if "--render" in sys.argv:
        from render_util import setup_render
        setup_render(SP+"/hero", target=(0,0,1.0), dist=3.4, views=((0,'front'),(35,'tq'),(180,'back')), res=(500,700), lens=45)
