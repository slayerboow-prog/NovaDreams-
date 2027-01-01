# une capas de una zona ya comprimida. uso: junta.sh zona
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; z=$1; A=copia/freerun/assets/barcelona/$z; W=$S/junta_$z; rm -rf "${W:?}"; mkdir -p $W; cp tubo/junta_capas.gd copia/freerun/tools/barcelona/
(cd copia/freerun; timeout 600 $(ls $S/godot/Godot*x86_64) --headless --path . --script res://tools/barcelona/junta_capas.gd -- $z $W 2>&1 | grep -E "JUNTA|MAL|SCRIPT|at:")
v/bin/python - $W $A <<'P'
import sys,os,brotli
from multiprocessing import Pool
E,A=sys.argv[1:3]
def f(n):
    b=open(E+'/'+n,'rb').read(); c=brotli.compress(b,quality=10,lgwin=24); d=A+'/'+n+'.br'; v=os.path.getsize(d); open(d+'.n','wb').write(c); os.replace(d+'.n',d); return v,len(c)
L=sorted(os.listdir(E)); R=Pool(2).map(f,L,chunksize=1); print('comprimidos %d · %.1f -> %.1f MB'%(len(L),sum(r[0] for r in R)/1e6,sum(r[1] for r in R)/1e6))
P
rm -rf "${W:?}"
