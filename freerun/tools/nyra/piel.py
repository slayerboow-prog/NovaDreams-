# Piel, púas y ojo de Nyra. Máscaras por sitio (numpy, en los vértices) y grano por ruido (nodos). Se usa para mirar y para hornear.
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def _cad(c,ps):      # distancia a una línea quebrada (c con s en positivo)
    d=np.full(len(c),99.)
    for a,b in zip(ps[:-1],ps[1:]): a=np.array(a,float); b=np.array(b,float); v=b-a; t=np.clip((c-a)@v/(v@v),0,1); d=np.minimum(d,np.linalg.norm(c-a-t[:,None]*v,axis=1))
    return d
def mascaras(c):
    c=np.stack([c[:,0],np.abs(c[:,1]),c[:,2]],1).astype(float); f,s,u=c.T; cu=ss(-4.8,-8.,u)*ss(1.5,-1.,f)
    on=.55*np.sin(f*.8+u*.5)+.35*np.sin(u*1.3+s*1.1)
    atras=ss(-1.5,-5.0,f+.5*on)                                                  # de la sien hacia atrás, azul noche
    fr=ss(8.9,6.0,f)*ss(1.6,3.4,u); raya=ss(.35,.70,np.sin(s*4.2+1.1*np.sin(u*.55+1.)+.35*f)*.5+.5)*fr      # trazos que suben por la frente
    eje=ss(.42,.12,np.abs(s-.0))*ss(-1.2,.6,u)*ss(5.,7.,f); na=ss(.55,.15,_cad(c,[(8.9,.6,-1.5),(8.0,.95,1.6),(6.6,1.1,4.6)]))*.85
    lag=ss(.95,.30,_cad(c,[(5.6,3.9,.4),(6.6,3.3,.1),(7.5,2.6,-.5),(8.5,1.9,-1.9)])); cola=ss(1.1,.25,_cad(c,[(4.6,5.1,1.2),(1.2,5.9,1.9),(-3.5,6.4,2.6)])+.25*on); mej=ss(.50,.10,_cad(c,[(5.6,3.9,-2.7),(3.,5.1,-2.6),(.4,5.9,-2.0),(-1.5,5.6,-.4)]))
    o=np.sqrt((f-5.1)**2+(s-3.75)**2+((u-.75)*1.12)**2); ojo=ss(2.75,2.10,o)
    azc=np.arctan2(s,f+7.2); hil=.5+.5*np.sin(azc*19+u*1.15+1.4*np.sin(u*.45)); lado=ss(.72,1.25,azc+.30*(hil-.5)+.03*(u+12)); fib=ss(.35,.75,hil)
    os_=np.maximum.reduce([atras,raya*.85,eje*.8,na,cola*.95,mej*.75]); os_=os_*(1-cu)+cu*np.maximum(lado*(.70+.30*fib),.55*fib*ss(.30,.72,azc))
    negro=np.maximum.reduce([ojo,lag*.95,cola*ss(-1.,3.5,f)*.8,np.exp(-((u-puas.boca(f))/.16)**2)*ss(1.6,3.,f)*.95])*(1-cu)
    cal=np.exp(-((f-9.6)/1.1)**2)*ss(-6.5,-2.,u)*.30+eje*.0+ss(.9,.2,np.abs(s-.45))*ss(5.5,7.5,f)*ss(-2.5,0,u)*.22
    return np.stack([np.clip(os_,0,1),np.clip(cal,0,1),np.clip(negro,0,1),np.ones(len(c))],1)
def pon_color(o,C,n='zona'): at=o.data.color_attributes.new(n,'FLOAT_COLOR','POINT'); at.data.foreach_set('color',C.astype('f4').ravel())
P_=N('piel'); g=P_.n('ShaderNodeNewGeometry'); P=g.outputs['Position']; z=sep(P_,P_.n('ShaderNodeAttribute',attribute_name='zona').outputs['Color'])
def voro(m,p,e,que='DISTANCE_TO_EDGE'): q=m.n('ShaderNodeTexVoronoi',feature=que); q.inputs['Scale'].default_value=e; m.c(p,q.inputs['Vector']); return q.outputs[0]
pt=g.outputs['Pointiness']; ruga=P_.ruido(P,26.,9.,.62); fi=P_.ruido(P,160.,6.,.62); gr=P_.ruido(P,60.,8.,.66); rr=P_.ruido(P,16.,7.,.72)
mp=P_.n('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1,.7,1.25); P_.c(P,mp.inputs[0]); wv=P_.n('ShaderNodeVectorMath',operation='ADD'); P_.c(mp.outputs[0],wv.inputs[0]); wn=P_.n('ShaderNodeCombineXYZ'); P_.c(P_.mat('MULTIPLY',P_.mat('SUBTRACT',gr,.5),.006),wn.inputs[0]); P_.c(P_.mat('MULTIPLY',P_.mat('SUBTRACT',rr,.5),.01),wn.inputs[2]); P_.c(wn.outputs[0],wv.inputs[1])
esc=voro(P_,wv.outputs[0],330.); esm=voro(P_,wv.outputs[0],330.,'F1')
m_=P_.rampa(P_.mat('ADD',z[0],P_.mat('MULTIPLY',P_.mat('SUBTRACT',gr,.5),.70)),.34,.58)
clara=P_.mix(P_.rampa(rr,.32,.66),(.135,.145,.235),(.37,.36,.42)); clara=P_.mix(P_.mat('MULTIPLY',P_.rampa(ruga,.52,.70),.55),clara,(.085,.10,.20)); oscura=P_.mix(P_.rampa(gr,.40,.66),(.007,.010,.026),(.020,.042,.125))
c=P_.mix(m_,clara,oscura); c=P_.mix(P_.mat('MULTIPLY',z[1],P_.rampa(gr,.30,.60)),c,(.50,.25,.155))
filo=P_.rampa(pt,.515,.60); hueco=P_.mat('SUBTRACT',1.,P_.rampa(pt,.40,.495))
c=P_.mix(P_.mat('MULTIPLY',filo,.55),c,(.46,.47,.56)); c=P_.mix(P_.mat('MULTIPLY',hueco,.85),c,(.010,.011,.022)); c=P_.mix(P_.mat('MULTIPLY',P_.rampa(z[2],.25,.70),.96),c,(.006,.007,.012))
c=P_.mix(P_.mat('MULTIPLY',P_.mat('SUBTRACT',1.,P_.rampa(esc,.0,.09)),.28),c,(.02,.024,.05)); c=P_.mix(P_.mat('MULTIPLY',P_.rampa(fi,.60,.74),.35),c,(.05,.07,.16))
alt=P_.mat('ADD',P_.mat('MULTIPLY',P_.rampa(esc,.0,.16),.42),P_.mat('ADD',P_.mat('MULTIPLY',ruga,.9),P_.mat('MULTIPLY',fi,.30)))
b=piel(P_,c,P_.mat('ADD',.24,P_.mat('MULTIPLY',gr,.30)),alt,.50,.0011); b.inputs['Specular IOR Level'].default_value=.55; b.inputs['Subsurface Weight'].default_value=.10; b.inputs['Subsurface Radius'].default_value=(.008,.006,.010); PI=P_.m
Q=N('pua'); uv=Q.n('ShaderNodeUVMap',uv_map='u'); q=Q.n('ShaderNodeSeparateXYZ'); Q.c(uv.outputs[0],q.inputs[0]); t=q.outputs[0]; an=q.outputs[1]; cv=Q.n('ShaderNodeCombineXYZ'); Q.c(Q.mat('MULTIPLY',t,1.6),cv.inputs[0]); Q.c(Q.mat('MULTIPLY',an,26.),cv.inputs[1]); gi=Q.n('ShaderNodeNewGeometry'); Q.c(Q.ruido(gi.outputs['Position'],9.,2.),cv.inputs[2])
es=Q.ruido(cv.outputs[0],2.2,6.,.62); pq=Q.n('ShaderNodeNewGeometry').outputs['Pointiness']; mn=Q.ruido(gi.outputs['Position'],34.,7.,.66)
bor=Q.mat('ABSOLUTE',Q.mat('SUBTRACT',Q.mat('FRACT',Q.mat('MULTIPLY',an,2.)),.5)); bor=Q.rampa(bor,.34,.48)          # 1 en los bordes de la hoja
az_=Q.mix(Q.rampa(es,.38,.66),(.006,.009,.024),(.022,.055,.185)); cl=Q.mix(Q.rampa(mn,.35,.65),(.10,.13,.27),(.36,.38,.50))
raiz=Q.mat('SUBTRACT',1.,Q.rampa(Q.mat('ADD',t,Q.mat('MULTIPLY',Q.mat('SUBTRACT',es,.5),.9)),.04,.40)); c=Q.mix(Q.mat('MULTIPLY',Q.rampa(es,.56,.70),.60),az_,cl); c=Q.mix(Q.mat('MULTIPLY',raiz,.72),c,cl)
fi_=Q.rampa(pq,.51,.58); c=Q.mix(Q.mat('MULTIPLY',fi_,.65),c,(.34,.38,.52)); c=Q.mix(Q.mat('MULTIPLY',Q.mat('SUBTRACT',1.,Q.rampa(pq,.42,.497)),.80),c,(.005,.006,.014))
pn=Q.mat('ADD',Q.mat('ADD',t,Q.mat('MULTIPLY',Q.mat('SUBTRACT',mn,.5),.40)),Q.mat('MULTIPLY',bor,.46)); c=Q.mix(Q.mat('MULTIPLY',Q.rampa(pn,.74,.98),.92),c,Q.mix(Q.rampa(es,.35,.65),(.30,.085,.030),(.55,.235,.11))); c=Q.mix(Q.mat('MULTIPLY',Q.rampa(pn,1.03,1.20),.7),c,(.62,.42,.33))
piel(Q,c,Q.mat('ADD',.24,Q.mat('MULTIPLY',es,.34)),Q.mat('ADD',es,Q.mat('MULTIPLY',mn,.6)),.75,.0016); PU=Q.m
O_=N('ojo'); tc=O_.n('ShaderNodeTexCoord'); vn=O_.n('ShaderNodeVectorMath',operation='NORMALIZE'); O_.c(tc.outputs['Object'],vn.inputs[0]); so=O_.n('ShaderNodeSeparateXYZ'); O_.c(vn.outputs[0],so.inputs[0]); an=O_.mat('ARCCOSINE',so.outputs[2]); az=O_.mat('ARCTAN2',so.outputs[1],so.outputs[0]); ca=O_.n('ShaderNodeCombineXYZ'); O_.c(O_.mat('MULTIPLY',az,3.),ca.inputs[0]); O_.c(O_.mat('MULTIPLY',an,1.2),ca.inputs[1]); fb=O_.ruido(ca.outputs[0],3.,5.,.7)
iris=O_.mix(O_.rampa(fb,.35,.68),(.003,.045,.06),(.03,.36,.33)); iris=O_.mix(O_.rampa(an,.40,.20),iris,(.20,.80,.62)); pup=O_.mat('SUBTRACT',1.,O_.rampa(O_.mat('ADD',an,O_.mat('MULTIPLY',O_.mat('ABSOLUTE',so.outputs[0]),.55)),.17,.23)); esc_=(.012,.012,.018); c=O_.mix(O_.rampa(an,.54,.62),iris,esc_); c=O_.mix(O_.mat('MULTIPLY',O_.mat('SUBTRACT',1.,O_.mat('ABSOLUTE',O_.mat('MULTIPLY',O_.mat('SUBTRACT',an,.57),16.),)),1.,0.,True),c,(.004,.010,.014)); c=O_.mix(pup,c,(.002,.002,.003))
b=piel(O_,c,.05); b.inputs['Coat Weight'].default_value=1.; em=O_.mix(1.,c,(1.,1.,1.),'MULTIPLY'); O_.c(em,b.inputs['Emission Color']); O_.c(O_.mat('MULTIPLY',O_.mat('SUBTRACT',1.,O_.rampa(an,.34,.52)),.75),b.inputs['Emission Strength']); OJ=O_.m
