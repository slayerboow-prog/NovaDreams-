# modelos de una zona -> .scn.br  (deja los .scn fuera)
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; N=$1; A=copia/freerun/assets/barcelona/$N; W=pesob_$N; rm -rf "${W:?}"; mkdir -p $W/ent $W/sal; cp pesop/project.godot $W/; cp br.gd $W/; cp $A/s_*_det.scn $W/ent/ || exit 1
timeout 900 xvfb-run -a $(ls godot/Godot*x86_64) --rendering-driver opengl3 --path $W --script res://br.gd 2>&1 | grep -E "MAL|SCRIPT"
v/bin/python - $W/sal $A <<'P'
import sys,os,brotli
from multiprocessing import Pool
E,A=sys.argv[1:3]
def f(n):
    b=open(E+'/'+n,'rb').read(); c=brotli.compress(b,quality=10,lgwin=24); open(A+'/'+n+'.br','wb').write(c); return len(b),len(c),os.path.getsize(A+'/'+n)
L=sorted(os.listdir(E)); R=Pool(4).map(f,L,chunksize=1); print('BR',A.split('/')[-1],len(L),'ficheros · en bruto %.0f MB · antes %.1f -> ahora %.1f MB'%tuple(sum(r[i] for r in R)/1e6 for i in (0,2,1)))
P
[ $(ls $A/*_det.scn.br | wc -l) = $(ls $A/*_det.scn | wc -l) ] && rm -f $A/*_det.scn && date > ${N}g/br; rm -rf "${W:?}"
