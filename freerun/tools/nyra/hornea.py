# Hornea una malla de Nyra (piel|cresta|ropa): de la escultura fina a la ligera. Un proceso por malla.
import bpy,sys,os,time
A=dict(x.split('=') for x in sys.argv[1:]); q=A['que']; T=int(A.get('tam',2048)); t0=time.time(); bpy.ops.wm.open_mainfile(filepath=os.getcwd()+'/ny/horno.blend'); sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.use_denoising=False; sc.render.threads_mode='FIXED'; sc.render.threads=int(A.get('hilos',2))
b=bpy.data.objects['nyra_'+q]; a=bpy.data.objects['ALTA_'+q]; [setattr(m,'show_render',False) or setattr(m,'show_viewport',False) for m in b.modifiers]
for o in list(bpy.data.objects):
    if o not in (a,b): bpy.data.objects.remove(o,do_unlink=True)
m=bpy.data.materials.new('destino'); m.use_nodes=True; n=m.node_tree.nodes.new('ShaderNodeTexImage'); b.data.materials.clear(); b.data.materials.append(m); b.data.polygons.foreach_set('material_index',[0]*len(b.data.polygons)); m.node_tree.nodes.active=n; n.select=True
b.data.uv_layers.active=b.data.uv_layers['horno']; b.data.uv_layers['horno'].active_render=True
bpy.ops.object.select_all(action='DESELECT'); a.select_set(True); b.select_set(True); bpy.context.view_layer.objects.active=b
for que in A.get('canales','cnra'):
    if que=='m':
        for x in a.data.materials:      # qué es metal
            t=x.node_tree; sal=[z for z in t.nodes if z.type=='OUTPUT_MATERIAL'][0]; e=t.nodes.new('ShaderNodeEmission'); k=1. if x.name.split('.')[0] in ('laton','placa') else 0.; e.inputs[0].default_value=(k,k,k,1); t.links.new(e.outputs[0],sal.inputs[0])
    for x in a.data.materials:      # el metal no tiene color difuso: para la lámina de color se hornea como si no lo fuera
        for z in x.node_tree.nodes:
            if z.type=='BSDF_PRINCIPLED': z['mt']=z.get('mt',z.inputs['Metallic'].default_value); z.inputs['Metallic'].default_value=0. if que=='c' else z['mt']
    tipo={'c':'DIFFUSE','n':'NORMAL','r':'ROUGHNESS','a':'AO','m':'EMIT'}[que]; im=bpy.data.images.new(f'{q}_{que}',T,T); im.colorspace_settings.name='sRGB' if que=='c' else 'Non-Color'; n.image=im; sc.cycles.samples=int(A.get('ao',12)) if que=='a' else int(A.get('sp',2))
    bpy.ops.object.bake(type=tipo,margin=8,use_clear=True,use_selected_to_active=True,cage_extrusion=float(A.get('jaula',.004)),max_ray_distance=float(A.get('rayo',.012)),**({'pass_filter':{'COLOR'}} if que=='c' else {})); im.filepath_raw=f'{os.getcwd()}/ny/nyra_{q}_{que}.png'; im.file_format='PNG'; im.save(); print(q,que,round(time.time()-t0,1),flush=True)
