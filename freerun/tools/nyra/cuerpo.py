# El cuerpo de Nyra: proporciones de mujer alta y fibrosa (MakeHuman, CC0) con el esqueleto del juego. Aquí solo se prepara: se viste en viste.py
import bpy,sys,os,addon_utils,glob,numpy as np
addon_utils.enable("bl_ext.user_default.mpfb",default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
for o in list(bpy.data.objects): bpy.data.objects.remove(o,do_unlink=True)
body=HumanService.create_human(macro_detail_dict={"gender":0.0,"age":0.5,"muscle":0.62,"weight":0.36,"proportions":0.80,"height":0.66,"cupsize":0.30,"firmness":0.6,"race":{"asian":0.33,"caucasian":0.34,"african":0.33}},feet_on_ground=True,scale=0.1)
TD=LocationService.get_mpfb_data('targets'); idx={os.path.basename(f).replace('.target.gz',''):f for f in glob.glob(TD+'/**/*.target.gz',recursive=True)}
for k,w in {"torso-vshape-incr":.2,"measure-waist-circ-decr":.25,"l-hand-fingers-length-incr":.55,"r-hand-fingers-length-incr":.55,"l-lowerarm-scale-vert-incr":.25,"r-lowerarm-scale-vert-incr":.25,"l-upperarm-muscle-incr":.3,"r-upperarm-muscle-incr":.3}.items():
    if k in idx: TargetService.load_target(body,idx[k],weight=w,name=k)
    else: print('FALTA',k)
rig=HumanService.add_builtin_rig(body,"game_engine"); bpy.context.view_layer.update()
TargetService.bake_targets(body)
me=body.data; vg={g.index:g.name for g in body.vertex_groups}; n=len(me.vertices); v=np.empty(n*3); me.vertices.foreach_get('co',v); v=(np.array(body.matrix_world)[:3,:3]@v.reshape(-1,3).T).T+np.array(body.matrix_world.translation)
hu={b.name:[list(rig.matrix_world@b.head_local),list(rig.matrix_world@b.tail_local),[list(r) for r in (rig.matrix_world@b.matrix_local)],b.parent.name if b.parent else ''] for b in rig.data.bones}
W=np.zeros((n,len(hu)),'f4'); hn=list(hu)
cu=np.zeros(n,bool)
for q in me.vertices:
    for g in q.groups:
        m=vg[g.group]
        if m in hu: W[q.index,hn.index(m)]=g.weight
        if m=='body': cu[q.index]=True
u=np.empty(len(me.loops)*2,'f4'); me.uv_layers[0].data.foreach_get('uv',u); F=[p.vertices[:] for p in me.polygons]; L=[p.loop_indices[:] for p in me.polygons]
k=[i for i,f in enumerate(F) if len(f)==4 and all(cu[a] for a in f)]
import json; np.savez(os.path.dirname(os.path.abspath(__file__))+'/cuerpo.npz',v=v,f=np.array([F[i] for i in k]),uv=u.reshape(-1,2)[np.array([L[i] for i in k])],w=W,cu=cu); json.dump({'huesos':hu},open(os.path.dirname(os.path.abspath(__file__))+'/huesos.json','w'))
print('CUERPO',n,len(k),'alto',v[cu,2].max(),{b:[round(x,3) for x in hu[b][0]] for b in ('pelvis','spine_03','neck_01','head','Head','upperarm_l','hand_l','thigh_l','foot_l') if b in hu}); print(hn)
