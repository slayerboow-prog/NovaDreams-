# PRENDA 2 · lo que cuelga de la cintura: falda pesada abierta, faldares de cuero, faldón largo en punta y fajín
exec(open('ny/sastre.py').read())
CIN=1.058; cu=capas(('base',['calzas','botas','corpino_a','corpino_b'])); tope=[(v,f,.005) for v,f in cu[:2]]; CB=[bvh(*c) for c in cu[2:]]+[BT]
# falda: mucha tela recogida en tablas; abierta por delante, más hacia su izquierda
na,nz=150,64; A=np.linspace(-.30,2*np.pi-.95,na)+.0; A=np.linspace(.62,2*np.pi-.20,na); t=np.linspace(0,1,nz); P=np.zeros((nz,na,3)); rc=np.array([radio(a,CIN)+.010 for a in A]); tab=np.sin(A*17+.8*np.sin(A*3))
for i,u in enumerate(t): z=CIN-u*(CIN-.045); r=rc+(.37+.05*np.sin(A))*u**.85+(.007+.030*u)*tab; P[i]=polar(A+.012*np.cos(A*17)*u,r,z)
fj=np.zeros((nz,na)); fj[:2]=1; P=cae(P,fj,tope,54,.42,20,.35,1.); np.save('ny/_falda.npy',P); v,f,U=rejilla(P,2); u,w=U.T; aa=.62+w*(2*np.pi-.82)
d1=(w)*3.2-.30*u**1.6; d2=(1-w)*3.2-.16*u**1.3; hem=(1-u)*1.01-.018-.012*np.abs(np.sin(aa*5))-.05*np.exp(-((aa-.8)/.3)**2); n=nor(v,fuera(v,f)); v=v+n*(.0022*rui(v,.06)+.0016*pliegue(aa*9+rui(v,.3)*.6,u*6,1.)*u)[:,None]; c=np.minimum.reduce([d1,d2,hem]); v,f,x=corta(v,f,c,np.c_[u]); mete('falda','falda',v,f,.003,b=borde(v,f,v[:,2]<1.02),rib=(.026,'ribete2',.0022))
falda=[(SAL['lig|falda|v'].astype(float),SAL['lig|falda|f'])]; BF=[bvh(*falda[0])]+CB
# faldares: placas de cuero flexible sobre las caderas, en pico
def faldar(n,a0,a1,largo,pico,dr,ab):
    na,nz=44,40; A=np.linspace(a0,a1,na); P=np.zeros((nz,na,3)); r0=np.array([radio(a,CIN,BF)+dr for a in A])
    for i,u in enumerate(np.linspace(0,1,nz)): z=CIN-u*(largo+.10); P[i]=polar(A,r0+ab*u**.9+.004*np.sin(A*9)*u,z)
    fj=np.zeros((nz,na)); fj[:2]=1; P=cae(P,fj,[(*falda[0],.008)],34,.55,40,6.,1.,dist=.008); v,f,U=rejilla(P,4); u,w=U.T; L=largo+.10; lar=abs(a1-a0)*.27
    c=np.minimum.reduce([w*lar,(1-w)*lar,(largo*(.60+.40*np.where(w<pico,w/pico,(1-w)/(1-pico)))-u*L)*.75]); v,f,x=corta(v,f,c); b=borde(v,f,v[:,2]<1.03); n_=nor(v,fuera(v,f)); gr=.0018*(np.exp(-((b-.034)/.0016)**2)+np.exp(-((b-.046)/.0016)**2)); mete(n,'cuero_az',v,f,.005,b=b,alza=gr,rib=(.018,'ribete',.0030))
faldar('faldar_d',-.16,-1.55,.50,.34,.012,.17); faldar('faldar_d2',-1.35,-2.75,.40,.45,.010,.15); faldar('faldar_i',.98,2.45,.34,.5,.010,.13)
BP=[bvh(SAL[f'lig|{k}|v'],SAL[f'lig|{k}|f']) for k in ('faldar_d','faldar_d2','faldar_i')]+BF
# faldón largo de lino, en punta
na,nz=30,80; X=np.linspace(-.128,.128,na); P=np.zeros((nz,na,3)); r0=np.full(na,max(radio(.16+x*3.4,z,BP) for x in X for z in (1.05,1.0,.95))+.016)
for i,u in enumerate(np.linspace(0,1,nz)): a=.16+X*3.4; p=polar(.16+X*5.2,r0,CIN+.004-u*.80); p[:,1]-=.13*u; P[i]=p
fj=np.zeros((nz,na)); fj[:2]=1; P=cae(P,fj,[(*falda[0],.008)]+[(SAL['lig|faldar_d|v'].astype(float),SAL['lig|faldar_d|f'],.008)]+tope,46,.36,40,9.,1.2,dist=.010); v,f,U=rejilla(P,4); u,w=U.T; c=np.minimum.reduce([w*.27,(1-w)*.27,(.50+.28*np.where(w<.66,w/.66,(1-w)/.34)-u*.80)*.62]); n=nor(v,fuera(v,f)); v=v+n*(.0016*pliegue(w*5+.3*np.sin(u*5),u*3,1.,.3)+.0014*rui(v,.05))[:,None]; v,f,x=corta(v,f,c); mete('faldon','lino',v,f,.0035,b=borde(v,f,v[:,2]<1.03),rib=(.017,'ribete',.0024))
# fajín ocre: dos colas
for k,(a0,an,L,dr,sl) in enumerate(((.10,.060,.44,.024,.05),(.30,.048,.60,.020,.09))):
    na,nz=10,50; X=np.linspace(-.5,.5,na); P=np.zeros((nz,na,3)); rr=radio(a0,CIN,BP)+dr
    for i,u in enumerate(np.linspace(0,1,nz)): wd=an*(.55+.75*u); p=polar(np.full(na,a0),rr+.10*u+.006*np.cos(X*9),CIN-.02-u*L); p[:,0]+=X*wd+sl*u; P[i]=p
    fj=np.zeros((nz,na)); fj[:2]=1; P=cae(P,fj,[(SAL['lig|faldon|v'].astype(float),SAL['lig|faldon|f'],.008),(*falda[0],.008)],40,.25,18,.5,1.2,dist=.008); v,f,U=rejilla(P,4); u,w=U.T; c=np.minimum.reduce([w*an,(1-w)*an,(.84+.16*w-u)*L*.9]); n=nor(v,fuera(v,f)); v=v+n*(.0028*pliegue(w*2.6+.2*np.sin(u*9+k),u,1.,k)*ss(1.,.3,u))[:,None]; mete(f'fajin{k}','ocre',*corta(v,f,c)[:2],.003)
guarda('falda')
