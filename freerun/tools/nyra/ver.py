import bpy,numpy as np,sys,math
sys.path.insert(0,'ny'); from mathutils import Vector
import puas
A=dict(x.split('=') for x in sys.argv[1:]); bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def M(v): v=np.asarray(v,float)/100; return np.stack([v[:,1],-v[:,0],v[:,2]],1)       # f→-y, s→x
def obj(n,v,f,m,suave=True):
    me=bpy.data.meshes.new(n); me.from_pydata(v.tolist(),[],[list(map(int,q)) for q in f]); me.update(); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); me.materials.append(m)
    if suave: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    return o
exec(open('isla/nodos.py').read())
Z=np.load('ny/cabeza.npz')
def mat(n,c,r=.5,sss=0):
    m=N(n); b=m.n('ShaderNodeBsdfPrincipled'); b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r; m.c(b.outputs[0],m.o.inputs[0]); return m.m
if 'color' in A: exec(open('ny/piel.py').read())
else: PI=mat('p',(.42,.44,.50)); PU=mat('q',(.16,.18,.30))
v=M(Z['v']); f=Z['f'][:,::-1]; o=obj('cabeza',v,f,PI)
if 'color' in A: pon_color(o,mascaras(Z['v']))
pv,pf,pu,pi=puas.todas(); q=obj('puas',M(pv),pf,PU); u=q.data.uv_layers.new(name='u'); li=np.empty(len(q.data.loops),'i4'); q.data.loops.foreach_get('vertex_index',li); u.data.foreach_set('uv',pu[li].astype('f4').ravel())
for s in (1,-1):
    c=Z['ojo']*np.array([1,s,1]); bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=32,radius=float(Z['ro'])/100,location=M(c[None])[0]); e=bpy.context.object; bpy.ops.object.shade_smooth(); yw=math.radians(41)*s; d=Vector((math.sin(yw)*1.,-math.cos(yw),0.02)); e.rotation_euler=d.to_track_quat('Z','Y').to_euler(); e.data.materials.append(OJ if 'color' in A else mat('o',(.02,.35,.30),.1))
sc.render.engine='CYCLES'; sc.cycles.samples=int(A.get('sp',24)); sc.cycles.use_denoising=True; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'
def luz(p,e,c,t): l=bpy.data.lights.new('l','AREA'); l.energy=e; l.color=c; l.size=t; k=bpy.data.objects.new('l',l); k.location=p; k.rotation_euler=(Vector((0,0,0))-Vector(p)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(k)
luz((.5,-1.,.9),12,(1,.90,.78),.3); luz((-1.,-.5,.1),3.,(.60,.74,1),.7); luz((.8,.6,.6),26,(1,.78,.58),.3); luz((-.6,.9,.8),14,(.7,.82,1),.3)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; [n for n in w.node_tree.nodes if n.type=='BACKGROUND'][0].inputs[0].default_value=(.10,.12,.17,1)
cam=bpy.data.cameras.new('c'); cam.lens=80; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; R=int(A.get('r',560)); sc.render.resolution_x=R; sc.render.resolution_y=R; c=Vector((0,.085,.028))
for i,(a,e) in enumerate(((-42,2),(0,4),(-88,2),(150,12))[:int(A.get('n',4))]):       # como en la lámina, de frente, tres cuartos y por detrás
    a=math.radians(a); e=math.radians(e); D=1.25; co.location=c+Vector((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e)))*D; co.rotation_euler=(c-co.location).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=f'{__import__("os").getcwd()}/ny/v{i}.png'; bpy.ops.render.render(write_still=True)
