import numpy as np,json,collections,sys,glob,gzip
S='/tmp/claude-0/s/230363906054/scratchpad/'
z=sys.argv[1]; d=np.load(S+'salida_%s/malla.npz'%z,allow_pickle=True); C=collections.Counter(); N=collections.Counter()
for k in d.files:
    if not k.endswith('|t'): continue
    a=k.split('|'); n=len(d[k])//3 if d[k].ndim>1 and d[k].shape[1]==3 and False else d[k].shape[0]
    C[a[1]+' '+a[2]+' '+a[3]]+=n; N[a[1]+' '+a[2]]+=n
t=sum(N.values()); print(z,'triángulos (aprox)',t); print(' por capa',[(k,'%.0f%%'%(100*v/t)) for k,v in N.most_common(9)]); print(' por material',[(k,'%.1f%%'%(100*v/t)) for k,v in C.most_common(22)])
I=collections.Counter()
for f in glob.glob(S+'copia/freerun/assets/barcelona/%s/s_*.json'%z):
    j=json.load(open(f)); q=j.get('inst') or j.get('piezas') or j.get('mobiliario') or {}
    if isinstance(q,dict):
        for n,l in q.items(): I[n]+=len(l)
print(' json',list(j)[:14]); P={}
for f in sorted(glob.glob(S+'salida/*.npz')+glob.glob(S+'props*.npz')):
    try:
        p=np.load(f,allow_pickle=True)
        for k in p.files:
            if k.endswith('|t'): P.setdefault(k.split('|')[0],[0]); P[k.split('|')[0]][0]+=p[k].shape[0]
    except Exception as e: pass
R=sorted(((I[n]*P[n][0],n,I[n],P[n][0]) for n in I if n in P),reverse=True); print(' piezas repetidas: total',sum(r[0] for r in R),[(n,c,'x%d'%t) for _,n,c,t in R[:20]])
