class N:
    def __init__(s,n): s.m=bpy.data.materials.new(n); s.m.use_nodes=True; s.t=s.m.node_tree; s.t.nodes.clear(); s.o=s.n('ShaderNodeOutputMaterial')
    def n(s,t,**k):
        q=s.t.nodes.new(t)
        for a,b in k.items():
            if hasattr(q,a): setattr(q,a,b)
        return q
    def c(s,a,b): s.t.links.new(a,b)
    def mix(s,f,a,b,modo='MIX'):
        q=s.n('ShaderNodeMix',data_type='RGBA',blend_type=modo)
        for i,x in ((0,f),(6,a),(7,b)):
            if hasattr(x,'links') : s.c(x,q.inputs[i])
            else: q.inputs[i].default_value=x if i==0 else (*x,1)
        return q.outputs[2]
    def mat(s,op,a,b=0.,c=0.,cl=False):
        q=s.n('ShaderNodeMath',operation=op,use_clamp=cl)
        for i,x in enumerate((a,b,c)):
            if hasattr(x,'links'): s.c(x,q.inputs[i])
            else: q.inputs[i].default_value=x
        return q.outputs[0]
    def rampa(s,x,a,b): q=s.n('ShaderNodeMapRange',interpolation_type='SMOOTHSTEP'); s.c(x,q.inputs[0]); q.inputs[1].default_value=a; q.inputs[2].default_value=b; return q.outputs[0]
    def ruido(s,p,e,d=6.,r=.6): q=s.n('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=e; q.inputs['Detail'].default_value=d; q.inputs['Roughness'].default_value=r; s.c(p,q.inputs['Vector']); return q.outputs['Fac'] if 'Fac' in q.outputs else q.outputs[0]
    def foto(s,p,n,e,que='diff',caja=True):
        m=s.n('ShaderNodeMapping'); m.inputs['Scale'].default_value=(1/e,)*3; s.c(p,m.inputs[0]); q=s.n('ShaderNodeTexImage'); q.image=bpy.data.images.load(f'//tex/{n}_{que}.jpg' if 0 else __import__('os').path.abspath(f'tex/{n}_{que}.jpg'),check_existing=True)
        if caja: q.projection='BOX'; q.projection_blend=.25
        if que!='diff': q.image.colorspace_settings.name='Non-Color'
        s.c(m.outputs[0],q.inputs[0]); return q.outputs[0]
def piel(nm,col,rug,bump=None,fb=1.,dist=1.):
    b=nm.n('ShaderNodeBsdfPrincipled'); nm.c(col,b.inputs['Base Color'])
    if hasattr(rug,'links'): nm.c(rug,b.inputs['Roughness'])
    else: b.inputs['Roughness'].default_value=rug
    b.inputs['Specular IOR Level'].default_value=.3
    if bump is not None: q=nm.n('ShaderNodeBump'); q.inputs['Strength'].default_value=fb; q.inputs['Distance'].default_value=dist; nm.c(bump,q.inputs['Height']); nm.c(q.outputs[0],b.inputs['Normal'])
    nm.c(b.outputs[0],nm.o.inputs[0]); return b
def sep(nm,a): q=nm.n('ShaderNodeSeparateColor'); nm.c(a,q.inputs[0]); return q.outputs