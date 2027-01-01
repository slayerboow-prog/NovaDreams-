# 4 fotos y una hoja: f4.sh zona salida "pto1" "pto2" ...
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; export RES=${RES:-800x450}; z=$1; o=$2; shift 2; i=0; for p in "$@"; do i=$((i+1)); rm -f ei_f4$i.jpg; (timeout 100 bash fotoc.sh $z f4$i "$p" 2>&1 | grep -E "^EIX D|ERR" | cut -c1-200) & done; wait
v/bin/python -I - $i $o <<'P'
import sys
from PIL import Image
S='/tmp/claude-0/s/230363906054/scratchpad/'; n=int(sys.argv[1]); im=Image.new('RGB',(1600,450*((n+1)//2)))
for i in range(n):
    try: im.paste(Image.open(S+f'ei_f4{i+1}.jpg').resize((800,450)),((i%2)*800,(i//2)*450))
    except Exception as e: print(e)
im.save(S+sys.argv[2],quality=88)
P
