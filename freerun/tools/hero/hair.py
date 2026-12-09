## Pelo anime en mechones: casquete sobre el cráneo + picos curvos aplanados (arriba, laterales,
## nuca) y flequillo en punta que cae sobre la frente.
import bpy, bmesh, math, random, sys
from mathutils import Vector
import os
SP=os.environ.get("HERO_WORK", "/tmp/hero")
HERE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,HERE)
import head as HM
random.seed(7)
def surf(d, lift=1.0):
    """punto de la superficie de la cabeza en la dirección d (esfera unidad), algo inflado"""
    p=HM.shape(d.normalized())
    return HM.HC+(p-HM.HC)*lift
def normal_at(d):
    e=0.01; d=d.normalized()
    t1=d.cross(Vector((0,0,1))); 
    if t1.length<1e-3: t1=d.cross(Vector((1,0,0)))
    t1.normalize(); t2=d.cross(t1).normalized()
    a=surf(d+t1*e); b=surf(d-t1*e); c=surf(d+t2*e); f=surf(d-t2*e)
    n=(a-b).cross(c-f).normalized()
    if n.dot(surf(d)-HM.HC)<0: n=-n
    return n
def strand(bm, root, ctrl, tip, w, th, n_up, segs=7, ring=8):
    prev=None; first=None
    rings=[]
    for i in range(segs+1):
        t=i/segs
        p=root*(1-t)**2+ctrl*2*(1-t)*t+tip*t*t
        tan=(2*(1-t)*(ctrl-root)+2*t*(tip-ctrl)).normalized()
        side=tan.cross(n_up).normalized()
        up=side.cross(tan).normalized()
        r=(1-t)**0.85
        if i==segs:
            rings.append([bm.verts.new(p)]); break
        rv=[]
        for k in range(ring):
            a=2*math.pi*k/ring
            rv.append(bm.verts.new(p+side*math.cos(a)*w*r+up*math.sin(a)*th*r))
        rings.append(rv)
    for i in range(len(rings)-1):
        A=rings[i]; Bv=rings[i+1]
        for k in range(ring):
            if len(Bv)==1:
                bm.faces.new((A[k],A[(k+1)%ring],Bv[0]))
            else:
                bm.faces.new((A[k],A[(k+1)%ring],Bv[(k+1)%ring],Bv[k]))
    bm.faces.new(list(reversed(rings[0])))
def build_hair():
    bm=bmesh.new()
    # casquete: la cabeza inflada, solo donde hay pelo
    cap=bmesh.new(); bmesh.ops.create_uvsphere(cap,u_segments=48,v_segments=32,radius=1.0)
    kill=[]
    for v in cap.verts:
        d=v.co.copy()
        if not has_hair(d, margin=0.0): kill.append(v)
        v.co=surf(d,1.10)
    bmesh.ops.delete(cap,geom=kill,context='VERTS')
    me_cap=bpy.data.meshes.new("cap"); cap.to_mesh(me_cap); cap.free()
    bm.from_mesh(me_cap)
    UP=Vector((0,0,1)); BACK=Vector((0,1,0)); FRONT=Vector((0,-1,0))
    # mechones de arriba, laterales y nuca (esfera de Fibonacci)
    N=84; ga=math.pi*(3-math.sqrt(5))
    for i in range(N):
        z=1-(i+0.5)/N*2
        r=math.sqrt(max(0,1-z*z)); th=ga*i
        d=Vector((math.cos(th)*r, math.sin(th)*r, z))
        if not has_hair(d, margin=0.12) or d.z< -0.45: continue
        root=surf(d,1.02); n=normal_at(d)
        top=max(0,d.z)
        L=0.042+0.022*top+random.uniform(-0.004,0.016)   # pelo con volumen, mechones desiguales
        flow=(BACK*0.8+UP*(0.5 if d.z>0.1 else -0.9)+Vector((d.x*0.6,0,0))); flow=(flow-n*flow.dot(n)).normalized()
        dirv=(flow*0.85+n*(0.36+0.12*top))
        dirv+=Vector((random.uniform(-0.32,0.32),random.uniform(-0.25,0.25),random.uniform(-0.05,0.25)))   # despeinado
        dirv.normalize()
        tip=root+dirv*L
        ctrl=root+n*0.030+flow*L*0.5
        w=0.040+0.008*top+random.uniform(-0.005,0.005); strand(bm,root-n*0.016,ctrl,tip,w,w*0.38,n)   # mechón ancho y plano
    # flequillo: picos que caen sobre la frente
    for k in range(9):
        x=-0.62+k*(1.24/8)+random.uniform(-0.04,0.04)
        d=Vector((x,-0.80,0.48)).normalized()
        root=surf(d,1.04); n=normal_at(d)
        L=0.065+random.uniform(0,0.025)-0.02*abs(x)
        dirv=(Vector((0,0,-1))*0.80+FRONT*0.30+Vector((x*0.5+random.uniform(-0.2,0.2),0,0))).normalized()
        tip=root+dirv*L+n*0.012
        ctrl=root+n*0.035+dirv*L*0.3
        strand(bm,root-n*0.01,ctrl,tip,0.026,0.011,n)
    # patillas
    for s in (1,-1):
        d=Vector((s*0.93,-0.2,-0.05)).normalized()
        root=surf(d,1.04); n=normal_at(d)
        strand(bm,root-n*0.01,root+n*0.01+Vector((0,0,-0.02)),root+Vector((0,-0.006,-0.05)),0.016,0.007,n)
    me=bpy.data.meshes.new("Hair"); bm.to_mesh(me); bm.free()
    ob=bpy.data.objects.new("Hair",me); bpy.context.scene.collection.objects.link(ob)
    for p in me.polygons: p.use_smooth=True
    mat=bpy.data.materials.new("hair"); mat.use_nodes=True
    b=mat.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(0.20,0.10,0.045,1); b.inputs["Roughness"].default_value=0.55
    me.materials.append(mat)
    return ob
def has_hair(d, margin=0.0):
    d=d.normalized()
    if d.z>0.42-margin: return True                 # coronilla y frente alta
    if d.y>-0.35+margin and d.z>-0.55: return True   # laterales y nuca
    return False
if __name__=="__main__":
    from render_util import setup_render
    bpy.ops.wm.read_factory_settings(use_empty=True)
    HM.build_head(); build_hair()
    setup_render(SP+"/hair", target=(0,0,1.70), dist=1.0, views=((0,'front'),(35,'tq'),(90,'side'),(180,'back')), res=(400,480), lens=50)
