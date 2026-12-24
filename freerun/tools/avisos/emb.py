import bpy, json, math, sys, random
from mathutils import Vector
A=sys.argv[sys.argv.index('--')+1:]; CUAL=A[0]; RES=int(A[1]); SAL=A[2]
SIL=json.load(open('siluetas.json'))
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def srgb(h):
    c=[int(h[i:i+2],16)/255 for i in (0,2,4)]; return [((x+.055)/1.055)**2.4 if x>.04045 else x/12.92 for x in c]+[1]
def mat(n,col,met=1.,rou=.25,emi=0.,coat=0.,cep=0.):
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=srgb(col); b.inputs['Metallic'].default_value=met; b.inputs['Roughness'].default_value=rou
    b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.06
    if met<.3: b.inputs['Specular IOR Level'].default_value=.12
    if emi: b.inputs['Base Color'].default_value=(0,0,0,1); b.inputs['Specular IOR Level'].default_value=0; emi=1.0; b.inputs['Emission Color'].default_value=srgb(col); b.inputs['Emission Strength'].default_value=emi
    if cep:
        tc=t.nodes.new('ShaderNodeTexCoord'); mp=t.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(.7,210,.7); mp.inputs['Rotation'].default_value=(0,0,.5)
        no=t.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=2; no.inputs['Detail'].default_value=6
        bu=t.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=cep; bu.inputs['Distance'].default_value=.02
        mr=t.nodes.new('ShaderNodeMapRange'); mr.inputs[3].default_value=max(rou-.1,.05); mr.inputs[4].default_value=rou+.16
        t.links.new(tc.outputs['Object'],mp.inputs[0]); t.links.new(mp.outputs[0],no.inputs['Vector']); t.links.new(no.outputs[0],bu.inputs['Height']); t.links.new(bu.outputs[0],b.inputs['Normal'])
        t.links.new(no.outputs[0],mr.inputs[0]); t.links.new(mr.outputs[0],b.inputs['Roughness'])
    return m
ORO=mat('oro','FFB400',1,.2,cep=.035); OROB=mat('orob','FFC93A',1,.12); ACERO=mat('acero','AEBBD2',1,.24,cep=.05); OSC=mat('osc','1A2D55',1,.34,cep=.05)
NAVY=mat('navy','081A45',0,.62); AZUL=mat('azul','0560E0',.15,.42); CIAN=mat('cian','20BFFF',0,.3,emi=1.5); VIO=mat('vio','4A12B8',.2,.5); VIOE=mat('vioe','863DFF',0,.3,emi=1.25); HIELO=mat('hielo','F5F8FF',.1,.3); ORE=mat('ore','FFC400',0,.3,emi=1.3)
BRON=mat('bron','C96F35',1,.22,cep=.035); PLATA=mat('plata','DDE6F5',1,.16,cep=.035)
def pieza(cont,m,z=0,h=.1,b=.03,esc=1,off=(0,0),rot=0,seg=3):
    cu=bpy.data.curves.new('c','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=h/2; cu.bevel_depth=b; cu.bevel_resolution=seg; cu.offset=-b
    for p in cont:
        s=cu.splines.new('POLY'); s.points.add(len(p)-1); s.use_cyclic_u=True
        c,q=math.cos(rot),math.sin(rot)
        for i,(x,y) in enumerate(p): s.points[i].co=((x*c-y*q)*esc+off[0],(x*q+y*c)*esc+off[1],0,1)
    o=bpy.data.objects.new('p',cu); o.location.z=z; cu.materials.append(m); sc.collection.objects.link(o); return o
def reg(n,r,a0=0): return [(r*math.cos(a0+2*math.pi*k/n),r*math.sin(a0+2*math.pi*k/n)) for k in range(n)]
def circ(r,n=128): return reg(n,r)
def corta(P,c):       # corta las esquinas
    o=[]
    for i,p in enumerate(P):
        a=Vector(P[i-1]);b=Vector(p);d=Vector(P[(i+1)%len(P)]); o+=[tuple(b+(a-b).normalized()*c),tuple(b+(d-b).normalized()*c)]
    return o
def esc(P,k): return [(x*k,y*k) for x,y in P]
def bloque(w,h,c=.03): return [(-w/2+c,-h/2),(w/2-c,-h/2),(w/2,-h/2+c),(w/2,h/2-c),(w/2-c,h/2),(-w/2+c,h/2),(-w/2,h/2-c),(-w/2,-h/2+c)]
def sect(r0,r1,a0,a1,n=40):
    L=[(r1*math.cos(a0+(a1-a0)*k/n),r1*math.sin(a0+(a1-a0)*k/n)) for k in range(n+1)]
    return L+[(r0*math.cos(a1+(a0-a1)*k/n),r0*math.sin(a1+(a0-a1)*k/n)) for k in range(n+1)]
def atleta(n,m,z,e,off=(0,0),h=.10,b=.018):
    b=.012
    P=SIL[n]; pieza([x['p'] for x in P],m,z,h,b,e,off)
def chevrones(z,lado,m,r=1.05,n=3,k=1.):
    for i in range(n):
        x=lado*(r+i*.19); a=.30-.05*i; w=.10
        P=[(0,a),(w,a),(w+.17,0),(w,-a),(0,-a),(.17,0)]
        pieza([[(x+lado*px*k-lado*.05,py*1.15) for px,py in P]],m if i else ORO,z,.07,.012)
def tornillos(r,n,z,m,a0=0,t=.028):
    for k in range(n):
        a=a0+2*math.pi*k/n; pieza([reg(6,t,a)],m,z,.03,.008,off=(r*math.cos(a),r*math.sin(a)))

if CUAL=='mision':           # la puerta de ORIGINS: anillo de sillares con sus tres aros
    pieza([circ(1.02),circ(.80)],OSC,-.02,.20,.03)
    for k in range(12):
        a0=2*math.pi*k/12+.03; pieza([sect(.83,1.12,a0,a0+2*math.pi/12-.06)],ACERO,.04,.18,.022)
    pieza([circ(.805),circ(.745)],CIAN,.07,.06,.004)
    pieza([circ(.75),circ(.64)],ORO,.05,.20,.025)
    pieza([circ(.66)],NAVY,-.05,.08,.01)
    for a in (90,215,325):
        r=math.radians(a); p=(1.17*math.cos(r),1.17*math.sin(r)); 
        pieza([bloque(.30,.34,.05)],ORO,.10,.22,.02,off=(1.0*math.cos(r),1.0*math.sin(r)),rot=r)
        g=.25 if a==90 else .18; q=((1.12+g)*math.cos(r),(1.12+g)*math.sin(r))
        pieza([circ(g),circ(g*.62)],ORO,.10,.13,.022,off=q); pieza([circ(g*.64),circ(g*.52)],CIAN,.10,.10,.004,off=q)
        pieza([[(0,.6),(.34,0),(0,-.6),(-.34,0)]],CIAN,.10,.06,.01,g*.5,off=q)
    for a in (30,150,270): r=math.radians(a); pieza([bloque(.10,.36,.02)],ORO,.15,.07,.012,off=(.975*math.cos(r),.975*math.sin(r)),rot=r)
    tornillos(.695,18,.16,OSC,t=.018)
    atleta('zancada',HIELO,.10,.56,(.0,-.01),.12)
    CAM=3.35; CY=.12
elif CUAL.startswith('logro'):
    R=CUAL.split('_')[1]; pose=CUAL.split('_')[2]
    M,F,L={'legendario':(ORO,NAVY,ORE),'epico':(ACERO,VIO,VIOE),'raro':(ACERO,AZUL,CIAN),'comun':(ACERO,NAVY,HIELO)}[R]
    H=corta(reg(6,1.18,math.pi/2),.16)
    pieza([esc(H,1.06)],OSC,-.10,.12,.03)
    pieza([H,esc(H,.80)],M,.0,.24,.045)
    pieza([esc(H,.815),esc(H,.765)],L,.05,.10,.004)
    pieza([esc(H,.80)],F,-.04,.10,.01)
    pieza([esc(H,.70),esc(H,.67)],M,.03,.06,.008)
    for k in range(6):
        a=math.pi/2+k*math.pi/3; pieza([bloque(.20,.34,.05)],ORO if R in('epico','legendario') else M,.10,.18,.02,off=(1.07*math.cos(a),1.07*math.sin(a)),rot=a)
        pieza([[(0,.5),(.3,0),(0,-.5),(-.3,0)]],L,.21,.03,.004,.16,off=(1.07*math.cos(a),1.07*math.sin(a)),rot=a-math.pi/2)
    if R in('epico','legendario'):
        for s in(-1,1): chevrones(-.06,s,M,1.08,3)
        # estela del giro
        pieza([sect(.585,.625,math.radians(200),math.radians(325))],L,.06,.03,.004); pieza([sect(.585,.625,math.radians(20),math.radians(145))],L,.06,.03,.004)
    atleta(pose,OROB if R=='legendario' else HIELO,.09,.58,(0,0),.14,.02)
    CAM=3.45 if R in('epico','legendario') else 2.75; CY=0
elif CUAL.startswith('desafio'):
    M={'oro':ORO,'plata':PLATA,'bronce':BRON}[CUAL.split('_')[1]]
    for i,(a,l) in enumerate([(24,1.62),(8,1.78),(-8,1.62),(-24,1.36)]):   # alas de velocidad
        for s in(-1,1):
            r=math.radians(a); P=[(.55,.075),(l-.12,.075),(l,-.02),(l-.16,-.075),(.55,-.075)]
            P=[(x,y) for x,y in P]; c,q=math.cos(r),math.sin(r); pieza([[(s*(x*c-y*q),x*q+y*c) for x,y in P]],M if i%2==0 else AZUL,-.12-.02*i,.07,.014)
    E=corta([(-.86,.88),(.86,.88),(.98,-.12),(0,-1.18),(-.98,-.12)],.13)
    pieza([esc(E,1.07)],OSC,-.08,.12,.03)
    pieza([E,esc(E,.82)],M,0,.24,.045); pieza([esc(E,.835),esc(E,.79)],CIAN,.05,.10,.004); pieza([esc(E,.82)],NAVY,-.04,.10,.01)
    for y in(-.52,-.66): pieza([[(-.30-y*.0,y+.12),(0,y-.05),(.30,y+.12),(.30,y+.05),(0,y-.12),(-.30,y+.05)]],M,.04,.05,.008)
    atleta('corre',HIELO,.09,.54,(0,.20),.14,.02)
    pieza([[(-.34,.98),(-.42,1.30),(-.17,1.13),(0,1.42),(.17,1.13),(.42,1.30),(.34,.98)]],M,.06,.16,.03)
    pieza([[(0,.5),(.3,0),(0,-.5),(-.3,0)]],CIAN,.16,.04,.004,.20,off=(0,1.12))
    CAM=3.9; CY=.08
elif CUAL=='nivel':
    H=corta(reg(8,1.14,math.pi/8),.10)
    for k in range(8):
        a=math.pi/8+k*math.pi/4+math.pi/8; l=1.52 if k%2 else 1.36
        P=[(1.0,.15),(l-.1,.055),(l,0),(l-.1,-.055),(1.0,-.15)]; c,q=math.cos(a),math.sin(a); pieza([[(x*c-y*q,x*q+y*c) for x,y in P]],ORO if k%2 else AZUL,-.10,.08,.016)
    pieza([esc(H,1.05)],OSC,-.08,.12,.03); pieza([H,esc(H,.80)],ORO,0,.24,.045); pieza([esc(H,.815),esc(H,.765)],CIAN,.05,.10,.004)
    pieza([esc(H,.80)],NAVY,-.04,.10,.01); pieza([esc(H,.70),esc(H,.675)],AZUL,.02,.05,.006); tornillos(.965,8,.13,OSC,math.pi/8,.035)
    CAM=3.4; CY=0
elif CUAL=='moneda':
    pieza([circ(1.0)],ORO,-.02,.16,.05); pieza([circ(1.0),circ(.80)],OROB,.05,.14,.04); pieza([circ(.80)],ORO,.0,.08,.01); atleta('corre',OROB,.08,.60,(0,0),.12,.02); CAM=2.3; CY=0
elif CUAL=='xp':
    V=[(0,1.05),(.62,.36),(.62,-.36),(0,-1.05),(-.62,-.36),(-.62,.36)]
    import bmesh
    me=bpy.data.meshes.new('g'); bm=bmesh.new(); 
    f=[bm.verts.new((x*.55,y*.6,.42)) for x,y in V]; o=[bm.verts.new((x,y,.0)) for x,y in V]; ba=[bm.verts.new((x*.6,y*.6,-.3)) for x,y in V]
    bm.faces.new(f); bm.faces.new(ba[::-1])
    for i in range(6): j=(i+1)%6; bm.faces.new([o[i],o[j],f[j],f[i]]); bm.faces.new([ba[i],ba[j],o[j],o[i]])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); ob=bpy.data.objects.new('g',me); sc.collection.objects.link(ob)
    g=mat('gema','0FA4FF',.55,.08,coat=1); g.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=srgb('0869E8'); g.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=.9; me.materials.append(g)
    b=ob.modifiers.new('b','BEVEL'); b.width=.022; b.segments=2
    pieza([esc(V,1.16),esc(V,1.02)],ORO,-.05,.14,.02); CAM=2.75; CY=0
elif CUAL=='punto':
    R4=corta(reg(4,1.1,math.pi/2),.18); pieza([R4,esc(R4,.76)],ORO,0,.2,.04); pieza([esc(R4,.78)],AZUL,-.03,.1,.01)
    pieza([[(-.12,-.44),(.12,-.44),(.12,-.12),(.44,-.12),(.44,.12),(.12,.12),(.12,.44),(-.12,.44),(-.12,.12),(-.44,.12),(-.44,-.12),(-.12,-.12)]],HIELO,.07,.12,.02); CAM=2.5; CY=0
# estudio
def luz(p,s,e,c,sy=None):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=s; l.color=srgb(c)[:3]
    if sy: l.shape='RECTANGLE'; l.size_y=sy
    o=bpy.data.objects.new('l',l); o.location=p; o.rotation_euler=(Vector((0,0,0))-Vector(p)).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(o)
luz((-2.2,3.2,4.2),1.6,210,'FFFFFF',.5); luz((3.6,1.2,2.6),.5,110,'FFFFFF',3.2); luz((-3.8,-1.4,2.0),.5,110,'E8F2FF',3.0); luz((1.2,-3.4,2.4),2.6,60,'FFE0B0',.5); luz((0,2.6,6.5),1.6,60,'DCE8FF')
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; t=w.node_tree; bg=t.nodes['Background']
tc=t.nodes.new('ShaderNodeTexCoord'); sp=t.nodes.new('ShaderNodeSeparateXYZ'); cr=t.nodes.new('ShaderNodeValToRGB'); t.links.new(tc.outputs['Generated'],sp.inputs[0]); mr=t.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-1
t.links.new(sp.outputs['Y'],mr.inputs[0]); t.links.new(mr.outputs[0],cr.inputs[0]); t.links.new(cr.outputs[0],bg.inputs[0])
e=cr.color_ramp.elements; e[0].color=srgb('1A1C22'); e[1].color=srgb('FFFFFF')
for p,c in((.40,'3A3A40'),(.455,'8C8A88'),(.50,'C4C2C0'),(.545,'FFFFFF'),(.565,'9A9896'),(.62,'5C5C62'),(.80,'D8DCE4')): x=e.new(p); x.color=srgb(c)
bg.inputs[1].default_value=.95
c=bpy.data.cameras.new('c'); c.type='PERSP'; c.lens=110; co=bpy.data.objects.new('c',c); d=CAM*110/36; co.location=(0,CY,d); sc.collection.objects.link(co); sc.camera=co
r=sc.render; r.engine='CYCLES'; sc.cycles.samples=int(A[3]) if len(A)>3 else 72; sc.cycles.use_denoising=True; r.film_transparent=True; r.resolution_x=r.resolution_y=RES; r.threads_mode='FIXED'; r.threads=2; sc.cycles.seed=3
sc.view_settings.view_transform='Standard'; sc.view_settings.look='None'; r.image_settings.file_format='PNG'; r.image_settings.color_mode='RGBA'
sc.view_layers[0].use_pass_normal=True; sc.use_nodes=True; nt=sc.node_tree; nt.nodes.clear(); rl=nt.nodes.new('CompositorNodeRLayers'); co=nt.nodes.new('CompositorNodeComposite')
gl=nt.nodes.new('CompositorNodeGlare'); gl.glare_type='FOG_GLOW'; gl.quality='HIGH'; gl.threshold=1.0; gl.size=6; gl.mix=-.8
nt.links.new(rl.outputs['Image'],gl.inputs[0]); sa=nt.nodes.new('CompositorNodeSetAlpha'); sa.mode='REPLACE_ALPHA'; nt.links.new(gl.outputs[0],sa.inputs[0]); nt.links.new(rl.outputs['Alpha'],sa.inputs[1]); nt.links.new(sa.outputs[0],co.inputs[0])
fo=nt.nodes.new('CompositorNodeOutputFile'); fo.base_path=SAL; fo.file_slots[0].path=CUAL+'_n_'; fo.format.file_format='PNG'; fo.format.color_mode='RGB'
ad=nt.nodes.new('CompositorNodeMixRGB'); ad.blend_type='ADD'; ad.inputs[0].default_value=1; ad.inputs[2].default_value=(.5,.5,.5,1); mu=nt.nodes.new('CompositorNodeMixRGB'); mu.blend_type='MULTIPLY'; mu.inputs[0].default_value=1; mu.inputs[2].default_value=(.5,.5,.5,1)
nt.links.new(rl.outputs['Normal'],mu.inputs[1]); nt.links.new(mu.outputs[0],ad.inputs[1]); nt.links.new(ad.outputs[0],fo.inputs[0])
r.filepath=SAL+'/'+CUAL+'.png'; bpy.ops.render.render(write_still=True)
