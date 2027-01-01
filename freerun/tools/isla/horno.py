# Hornea la luz en dos láminas (roca y obra) y en el color de las hojas de la hiedra, y lo saca todo en un .glb sin texturas
import bmesh
bm=bmesh.new(); bm.from_mesh(R.data); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.calc_center_median().z<-11.5],context='FACES'); bm.to_mesh(R.data); bm.free()
ROC=une([R]+SUE,'roca')
def uv(o):
    for l in list(o.data.uv_layers):
        if l.name!='UVMap': o.data.uv_layers.remove(l)
    if 'UVMap' not in o.data.uv_layers: o.data.uv_layers.new(name='UVMap')
    o.data.uv_layers['UVMap'].active_render=True; u=o.data.uv_layers.new(name='horno'); o.data.uv_layers.active=u
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.15,island_margin=.0012,area_weight=.4,correct_aspect=True,scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
for o in (ROC,O):
    uv(o); im=bpy.data.images.new('h_'+o.name,TAM,TAM,float_buffer=True,alpha=True)
    for m in o.data.materials:
        t=m.node_tree; q=t.nodes.new('ShaderNodeTexImage'); q.image=im; [setattr(a,'select',False) for a in t.nodes]; q.select=True; t.nodes.active=q
        # las fotos de las peñas escaneadas siguen en su propio mapa
        if m not in (M1.id_data if hasattr(M1,'id_data') else M1,):
            um=None
            for a in list(t.nodes):
                if a.type=='TEX_IMAGE' and a is not q and not a.inputs[0].is_linked: um=um or t.nodes.new('ShaderNodeUVMap'); um.uv_map='UVMap'; t.links.new(um.outputs[0],a.inputs[0])
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT','COLOR'},margin=6,use_clear=True); a=np.empty(TAM*TAM*4,'f4'); im.pixels.foreach_get(a); np.save(f'{OUT}_{o.name}.npy',a.reshape(TAM,TAM,4)[::-1].astype('f2')); print('HORNO',o.name,len(o.data.polygons),time.time()-t0)
ca=E_.data.color_attributes.new('Color','FLOAT_COLOR','POINT'); E_.data.color_attributes.active_color=ca; bpy.ops.object.select_all(action='DESELECT'); E_.select_set(True); bpy.context.view_layer.objects.active=E_
bpy.ops.object.bake(type='DIFFUSE',pass_filter={'DIRECT','INDIRECT','COLOR'},target='VERTEX_COLORS'); c=np.empty(len(E_.data.vertices)*4,'f4'); ca.data.foreach_get('color',c); print('HIEDRA',c.reshape(-1,4)[:,:3].mean(0),time.time()-t0)
# mallas a pelo para el juego (Godot: x, z, -y)
def malla_np(o,uvn=None):
    m=o.data; m.calc_loop_triangles(); n=len(m.loop_triangles); li=np.empty(n*3,'i4'); m.loop_triangles.foreach_get('loops',li); vi=np.empty(n*3,'i4'); m.loop_triangles.foreach_get('vertices',vi); v=verts(o); no=np.empty(len(m.loops)*3,'f4'); m.corner_normals.foreach_get('vector',no); no=no.reshape(-1,3)[li]; d={'v':v[vi].astype('f4'),'n':no}
    if uvn: u=np.empty(len(m.loops)*2,'f4'); m.uv_layers[uvn].data.foreach_get('uv',u); d['uv']=u.reshape(-1,2)[li]
    else: d['c']=c.reshape(-1,4)[vi][:,:3]
    K=np.round(np.concatenate([d[k] for k in d],1),5); _,ix,inv=np.unique(K,axis=0,return_index=True,return_inverse=True); return {**{k:d[k][ix] for k in d},'i':inv.ravel().astype('i4')}
np.savez_compressed(f'{OUT}_mallas.npz',**{f'{n}_{k}':x for n,o,u in (('roca',ROC,'horno'),('obra',O,'horno'),('hiedra',E_,None)) for k,x in malla_np(o,u).items()}); print('FIN',time.time()-t0)
