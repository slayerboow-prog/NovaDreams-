import bpy,sys,numpy as np,json
for p in sys.argv[sys.argv.index('--')+1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=p)
    a=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; sc=bpy.context.scene
    act=a.animation_data.action; f0,f1=map(int,act.frame_range)
    ns=[b.name for b in a.pose.bones]; M=[]
    for f in range(f0,f1+1):
        sc.frame_set(f); W=a.matrix_world
        M.append([np.array(W@b.matrix) for b in a.pose.bones])
    tail=[b.length for b in a.data.bones]
    np.savez_compressed(p.replace('.fbx','.npz').replace('/fbx/','/npz/'),n=ns,M=np.array(M,np.float32),L=tail,par=[b.parent.name if b.parent else '' for b in a.data.bones],rest=np.array([a.matrix_world@b.matrix_local for b in a.data.bones],np.float32),fps=sc.render.fps/sc.render.fps_base)
    print("LEE",p.split('/')[-1],f1-f0+1,sc.render.fps,tuple(round(x,3) for x in a.scale))
print("HUESOS",ns)
