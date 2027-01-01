# seis capturas para el control, repartidas por el mapa: aérea, cuatro calles y orilla (o una calle más). uso: capauto.sh zona
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; z=$1; A=copia/freerun/assets/barcelona/$z; rm -f capturas/${z}_*.jpg; export RES=1280x720
mapfile -t C < <(v/bin/python - $z <<'P'
import json,sys
m=json.load(open('/tmp/claude-0/s/230363906054/scratchpad/salida_%s/distrito.json'%sys.argv[1])); a,b,c,d=m['zona']
for u,v in((.5,.5),(.25,.3),(.7,.35),(.35,.75),(.75,.7)): print('%.6f %.6f'%(a+(c-a)*u,b+(d-b)*v))
P
)
P=(); for c in "${C[@]}"; do P+=("$(v/bin/python ptos.py $z "$(v/bin/python calle.py $z $c)" 2>/dev/null | tail -1)"); done
NIV=$(python3 -c "import json;print(json.load(open('$A/distrito.json')).get('mar') or '')"); [ -s $A/mapa_orilla.png ] && [ -n "$NIV" ] && P[4]="$(v/bin/python -I py/pto_orilla.py $z $NIV 1)"
P+=("$(v/bin/python - $z <<'P'
import json,sys,math
m=json.load(open('/tmp/claude-0/s/230363906054/scratchpad/copia/freerun/assets/barcelona/%s/distrito.json'%sys.argv[1])); x,z,l=m['mapa']; s=m['salida']; cx,cz=x+l/2,z+l/2; d=math.hypot(s[0]-cx,s[1]-cz) or 1; print('%.1f,%.1f,%.1f,%.1f,%.1f,%.1f'%(cx-(s[0]-cx)/d*l*.38,s[2]+85,cz-(s[1]-cz)/d*l*.38,cx,s[2],cz))
P
)")
i=0; for p in "${P[@]}"; do i=$((i+1)); [ -n "$p" ] || continue; (timeout 170 bash fotoc.sh $z cap_${z}_$i "$p" 2>&1 | grep -E "SCRIPT|SHADER"; cp ei_cap_${z}_$i.jpg capturas/${z}_$i.jpg) & wait; done; wait
v/bin/python -I - $z <<'P'
import sys,glob
from PIL import Image
S='/tmp/claude-0/s/230363906054/scratchpad/'; F=sorted(glob.glob(S+'capturas/%s_*.jpg'%sys.argv[1])); im=Image.new('RGB',(1600,1350))
for i,f in enumerate(F[:6]): im.paste(Image.open(f).resize((800,450)),((i%2)*800,(i//2)*450))
im.save(S+'hoja_%s.jpg'%sys.argv[1],quality=86); print(len(F))
P
