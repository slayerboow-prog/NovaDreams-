# lleva al repositorio zonas terminadas. uso: lleva2.sh destino=origen ...
set -e; S=/tmp/claude-0/s/230363906054/scratchpad; F=/home/user/NovaDreams-/freerun/assets/barcelona; O=$S/copia/freerun/assets/barcelona
for k in "$@"; do n=${k%%=*}; o=${k##*=}; [ -f $S/${o}g/listo ] || { echo "$o sin terminar"; exit 1; }; rm -rf "${F:?}/$n"; mkdir -p $F/$n; cd $O/$o
cp j_*.scn s_f_f_base.scn s_*_det.scn.br *.bin *.png *.png.import distrito.json.gz trafico.json.gz $F/$n/; cp *.jpg *.jpg.import $F/$n/ 2>/dev/null || true
sed -i "s#assets/barcelona/$o/#assets/barcelona/$n/#g; /^uid=/d" $F/$n/*.import; echo "$n <- $o $(du -sm $F/$n | cut -f1) MB"; done
