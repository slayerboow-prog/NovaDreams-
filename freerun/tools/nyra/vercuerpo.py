import bpy,numpy as np,sys,math,os
sys.path.insert(0,'ny'); from mathutils import Vector
A=dict(x.split('=') for x in sys.argv[1:]); bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; import puas
def M(v): v=np.asarray(v,float)/100; return np.stack([v[:,1],-v[:,0],v[:,2]],1)
def obj(n,v,f,m):
    me=bpy.data.meshes.new(n); me.vertices.add(len(v)); me.vertices.foreach_set('co',np.asarray(v,'f4').ravel()); f=np.asarray(f); k=f.shape[1]; me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.astype('i4').ravel()); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',np.arange(0,f.size,k).astype('i4')); me.update(calc_edges=True); me.validate(); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); me.materials.append(m); return o
exec(open('isla/nodos.py').read()); exec(open('ny/piel.py').read()); exec(open('ny/telas.py').read()); ORI=np.array([0,-.062,1.690])
Z=np.load('ny/cabeza.npz'); o=obj('cabeza',M(Z['v'])+ORI,Z['f'][:,::-1],PI); pon_color(o,mascaras(Z['v']))
pv,pf,pu,pi=puas.todas(); q=obj('puas',M(pv)+ORI,pf,PU); u=q.data.uv_layers.new(name='u'); li=np.empty(len(q.data.loops),'i4'); q.data.loops.foreach_get('vertex_index',li); u.data.foreach_set('uv',pu[li].astype('f4').ravel())
for s in (1,-1):
    c=Z['ojo']*np.array([1,s,1]); bpy.ops.mesh.primitive_uv_sphere_add(segments=48,ring_count=32,radius=float(Z['ro'])/100,location=M(c[None])[0]+ORI); e=bpy.context.object; bpy.ops.object.shade_smooth(); yw=math.radians(36)*s; e.rotation_euler=Vector((math.sin(yw),-math.cos(yw),0.02)).to_track_quat('Z','Y').to_euler(); e.data.materials.append(OJ)
R={}
for q_ in A.get('partes','base,falda,capa,cosas,manos').split(','):
    z_=np.load(f'ny/r_{q_}.npz'); R.update({k:z_[k] for k in z_})
mt={}
for k in R:
    if not k.endswith('|v') or k.startswith('lig|'): continue
    n,m,_=k.split('|'); 
    if m not in mt: mt[m]=piel_brazo() if m=='piel' else TELAS[m]()
    if not len(R[k]): continue
    o=obj(n,R[k],R[f'{n}|{m}|f'],mt[m])
    if m=='piel': pon_color(o,R[f'{n}|{m}|z'])
    elif f'{n}|{m}|b' in R: at=o.data.attributes.new('borde','FLOAT','POINT'); at.data.foreach_set('value',R[f'{n}|{m}|b'].astype('f4'))
bpy.ops.mesh.primitive_plane_add(size=30); pl=bpy.context.object; G=N('suelo'); piel(G,G.mix(0.,(.10,.10,.10),(.1,.1,.1)),.9); pl.data.materials.append(G.m)
sc.render.engine='CYCLES'; sc.cycles.samples=int(A.get('sp',20)); sc.cycles.use_denoising=True; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'
def luz(p,e,c,t,a=(0,0,1.2)): l=bpy.data.lights.new('l','AREA'); l.energy=e; l.color=c; l.size=t; k=bpy.data.objects.new('l',l); k.location=p; k.rotation_euler=(Vector(a)-Vector(p)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(k)
luz((2.6,-2.6,3.),230,(1,.90,.78),1.); luz((-3.,-1.8,1.8),70,(.60,.74,1),2.2); luz((.8,3.,3.),260,(1,.82,.66),.9)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; [n for n in w.node_tree.nodes if n.type=='BACKGROUND'][0].inputs[0].default_value=(.11,.13,.18,1)
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; RX=int(A.get('r',520)); H=int(RX*1.75)
for i,(a,tz,D,l,rx,ry) in enumerate(((38,1.0,4.3,62,RX,H),(-42,1.0,4.3,62,RX,H),(165,1.0,4.3,62,RX,H),(-30,1.35,2.3,62,int(H*.95),H))):
    a=math.radians(a); c=Vector((0,0,tz)); co.location=c+Vector((math.sin(a),-math.cos(a),.06))*D; co.rotation_euler=(c-co.location).to_track_quat('-Z','Y').to_euler(); cam.lens=l; sc.render.resolution_x=rx; sc.render.resolution_y=ry; sc.render.filepath=f'{os.getcwd()}/ny/c{i}.png'
    if str(i) in A.get('v','0123'): bpy.ops.render.render(write_still=True)
