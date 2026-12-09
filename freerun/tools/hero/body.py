## Cuerpo estilizado con modificador Skin sobre las articulaciones del esqueleto UAL (T-pose, mira a -Y).
import bpy, bmesh, json, math
from mathutils import Vector
import os
SP=os.environ.get("HERO_WORK", "/tmp/hero")
HERE=os.path.dirname(os.path.abspath(__file__))
B=json.load(open(os.path.join(HERE,"ual_bones.json")))   # articulaciones del maniquí UAL (T-pose)
def H(n): return Vector(B[n][0])
def T(n): return Vector(B[n][1])
def build_body(levels=2):
    verts=[]; rad=[]; edges=[]
    def v(p, rx, ry=None):
        verts.append(Vector(p)); rad.append((rx, ry if ry is not None else rx)); return len(verts)-1
    def chain(ids):
        for a,b in zip(ids,ids[1:]): edges.append((a,b))
    # tronco (x ancho, y fondo)
    pel=v((0,0.02,0.90),0.150,0.105)
    sp1=v((0,0.01,1.03),0.132,0.095)
    sp2=v((0,0.0,1.16),0.150,0.100)
    lat=v((0,0.0,1.25),0.182,0.110)
    sp3=v((0,-0.008,1.33),0.200,0.124)
    chest=v((0,0.002,1.41),0.192,0.110)
    neck0=v((0,0.012,1.47),0.090,0.080)
    neck1=v((0,-0.004,1.55),0.078,0.074)
    neck2=v((0,-0.012,1.65),0.056)   # se mete dentro de la cabeza: sin hueco bajo la barbilla
    chain([pel,sp1,sp2,lat,sp3,chest,neck0,neck1,neck2])
    for s in (1,-1):
        X=lambda p:(p[0]*s,p[1],p[2])
        sfx='_l' if s==1 else '_r'
        # brazo
        sh=v(X((0.19,0.045,1.43)),0.098)
        dl=v(X((0.25,0.055,1.437)),0.094)
        ua=v(X((0.35,0.058,1.438)),0.080,0.082)
        ue=v(X((0.43,0.066,1.441)),0.060)
        el=v(X(H('lowerarm_l')),0.050)
        fb=v(X((0.53,0.066,1.443)),0.064,0.058)
        fa=v(X((0.63,0.066,1.441)),0.048)
        wr=v(X(H('hand_l')),0.032,0.027)
        palm=v(X((0.80,0.07,1.440)),0.020,0.045)
        kn=v(X((0.852,0.07,1.440)),0.016,0.044)
        chain([chest,sh,dl,ua,ue,el,fb,fa,wr,palm,kn])
        for f,r in (('index',0.0105),('middle',0.011),('ring',0.0102),('pinky',0.009)):
            ids=[kn] if f in('middle','ring') else [palm]
            ids+= [v(X(H(f+'_01_l')),r), v(X(H(f+'_02_l')),r*0.92), v(X(H(f+'_03_l')),r*0.85), v(X(T(f+'_03_l')),r*0.7)]
            chain(ids)
        th=[wr, v(X(H('thumb_01_l')),0.016), v(X(H('thumb_02_l')),0.0125), v(X(H('thumb_03_l')),0.011), v(X(T('thumb_03_l')),0.009)]
        chain(th)
        # pierna
        hip=v(X((0.092,0.01,0.86)),0.105,0.11)
        th1=v(X((0.092,0.0,0.72)),0.090,0.092)
        kn2=v(X(H('calf_l')),0.058)
        ca=v(X((0.089,0.022,0.38)),0.062,0.066)
        an=v(X((0.089,0.035,0.13)),0.036)
        heel=v(X((0.089,0.05,0.04)),0.035)
        toe=v(X((0.089,-0.15,0.03)),0.04,0.025)
        chain([pel,hip,th1,kn2,ca,an,heel]); edges.append((an,toe))
    me=bpy.data.meshes.new("Body"); me.from_pydata(verts,edges,[]); me.update()
    ob=bpy.data.objects.new("Body",me); bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob; ob.select_set(True)
    sk=ob.modifiers.new("skin",'SKIN'); sk.use_smooth_shade=True; sk.branch_smoothing=0.6
    for i,(rx,ry) in enumerate(rad):
        ob.data.skin_vertices[0].data[i].radius=(rx,ry)
    ob.data.skin_vertices[0].data[pel].use_root=True
    ss=ob.modifiers.new("sub",'SUBSURF'); ss.levels=levels; ss.render_levels=levels
    bpy.ops.object.modifier_apply(modifier="skin"); bpy.ops.object.modifier_apply(modifier="sub")
    return ob
if __name__=="__main__":
    import sys; sys.path.insert(0,HERE)
    from render_util import setup_render
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ob=build_body(); print("verts",len(ob.data.vertices))
    setup_render(SP+"/body", target=(0,0,0.95), dist=3.2, res=(700,700), lens=40)
