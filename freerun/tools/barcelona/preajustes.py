"""Añade (o rehace) en export_presets.cfg los paquetes de Barcelona: el común (texturas y piezas) para móvil y para PC, y uno por barrio, igual en los dos.
uso: preajustes.py carpeta_de_freerun      (copia las opciones de «Ruinas movil» y «Ruinas PC»)"""
import re, glob, sys
B = sys.argv[1].rstrip('/')+'/'; p = B+'export_presets.cfg'; s = open(p).read(); A = B+'assets/barcelona/'
SITIOS = (('', 'Barcelona'), ('forum', 'Forum'), ('rambla', 'Rambla'), ('fabra', 'Fabra i Puig'), ('macba', 'MACBA'), ('arc', 'Arc de Triomf'), ('sagrada_f', 'Sagrada Familia'))
COM = (('Barcelona comun movil', None, 1), ('Barcelona comun PC', None, 0))
import os, collections, math, json, gzip
BLO = collections.defaultdict(list)      # ciudad grande: un paquete con lo de siempre y uno por bloque de 256 m
for f in sorted(glob.glob(A+'centro/s_*_det.scn')):
    a, b = [int(v) for v in os.path.basename(f)[2:-8].split('_')]; BLO[(math.floor(a/4), math.floor(b/4))].append(f)
NOM = COM+((('Barcelona centro', 'centro', 1),) if BLO else ())+tuple(('Barcelona centro %d %d' % b, ('centro', b), 1) for b in sorted(BLO))+tuple(('Barcelona '+('Gotic' if not l else n), l, 1) for l, n in SITIOS)
VIEJOS = [n+q for _, n in SITIOS for q in (' movil', ' PC')]
pre = [b for b in re.split(r'(?m)^(?=\[preset\.\d+\]$)', s) if b.startswith('[preset.')]; pre = [b for b in pre if not 'name="Barcelona ' in b]
def lista(forum, movil):
    if forum is None:
        quita = ('cielo.hdr', 'cielo_noche.hdr') if movil else ('cielo_m.jpg',)      # el móvil lleva el cielo en JPG y solo de día
        f = [x for x in sorted(glob.glob(A+'mat/*')+glob.glob(A+'tex/*')) if not x.endswith('.import') and not x.endswith(quita)]+sorted(glob.glob(A+'pieza_*.glb'))+([x for n in range(6) for x in (A+'gente/p%d.res' % n, A+'gente/p%d_m.png' % n)] if movil else [x for n in range(10) for x in (A+'gente/p%d.res' % n, A+'gente/p%d.png' % n)])+sorted(glob.glob(A+'son/*.ogg'))
    elif forum == 'centro': f = sorted(glob.glob(A+'centro/j_*.scn'))+[A+'centro/s_f_f_base.scn']+sorted(glob.glob(A+'centro/mapa_*.png'))
    elif isinstance(forum, tuple): f = BLO[forum[1]]+sorted(glob.glob(A+'centro/b_%d_%d_*.png' % forum[1]))
    else:
        d = A+(forum+'/' if forum else ''); f = [x for q in ('s_*_base', 's_*_det') for e in ('.glb', '.scn') for x in sorted(glob.glob(d+q+e))]+sorted(glob.glob(d+'mapa_*.png'))
    return ['res://'+x[len(B):] for x in f]
out = ''
for k, b in enumerate(pre):
    k0 = int(re.match(r'\[preset\.(\d+)\]', b).group(1)); out += b.replace('[preset.%d]' % k0, '[preset.%d]' % k).replace('[preset.%d.options]' % k0, '[preset.%d.options]' % k).strip('\n')+'\n\n'
n = len(pre)
for nom, forum, movil in NOM:
    base = 'Ruinas movil' if movil else 'Ruinas PC'; a = [b for b in pre if 'name="%s"' % base in b][0]; k0 = int(re.match(r'\[preset\.(\d+)\]', a).group(1))
    a = a.replace('[preset.%d]' % k0, '[preset.%d]' % n).replace('[preset.%d.options]' % k0, '[preset.%d.options]' % n).replace('name="%s"' % base, 'name="%s"' % nom)
    L = lista(forum, movil); a = re.sub(r'(?m)^export_files=.*$', lambda m: 'export_files=PackedStringArray('+', '.join('"%s"' % x for x in L)+')', a)
    bl = isinstance(forum, tuple); b = 'assets/barcelona/'+('centro/' if bl else forum+'/' if forum else ''); a = re.sub(r'(?m)^include_filter=.*$', 'include_filter="%s"' % ('assets/barcelona/tapiados.json' if forum is None else ','.join('res://'[6:]+x[len(B):].replace('_det.scn', '.bin') for x in BLO[forum[1]]) if bl else b+'gente.bin,'+b+'distrito.json.gz' if forum == 'centro' else b+'s_*.bin,'+b+'gente.bin,'+b+'distrito.json.gz'), a)
    a = re.sub(r'(?m)^export_path=.*$', 'export_path="export/web/barcelona_%s.pck"' % (('comun_movil' if movil else 'comun_pc') if forum is None else 'centro_%d_%d' % forum[1] if bl else forum or 'gotic'), a)
    out += a.strip('\n')+'\n\n'; n += 1; print(nom, len(L), 'ficheros')
open(p, 'w').write(out.rstrip('\n')+'\n')
