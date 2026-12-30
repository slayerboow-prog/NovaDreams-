"""Añade (o rehace) en export_presets.cfg los paquetes de Barcelona: uno por barrio, para móvil y para PC.
uso: preajustes.py carpeta_de_freerun      (copia las opciones de «Ruinas movil» y «Ruinas PC»)"""
import re, glob, sys
B = sys.argv[1].rstrip('/')+'/'; p = B+'export_presets.cfg'; s = open(p).read(); A = B+'assets/barcelona/'
SITIOS = (('', 'Barcelona'), ('forum', 'Forum'), ('rambla', 'Rambla'), ('fabra', 'Fabra i Puig'), ('macba', 'MACBA'))
NOM = tuple((n+(' movil' if m else ' PC'), l, m) for l, n in SITIOS for m in (1, 0))
pre = [b for b in re.split(r'(?m)^(?=\[preset\.\d+\]$)', s) if b.startswith('[preset.')]; pre = [b for b in pre if not any('name="%s"' % n in b for n, _, _ in NOM)]
def lista(forum, movil):
    d = A+(forum+'/' if forum else ''); f = [x for q in ('s_*_base', 's_*_det') for e in ('.glb', '.scn') for x in sorted(glob.glob(d+q+e))]+sorted(glob.glob(d+'mapa_*.png'))+sorted(glob.glob(A+'pieza_*.glb'))
    quita = ('cielo.hdr', 'cielo_noche.hdr') if movil else ('cielo_m.jpg',)      # el móvil lleva el cielo en JPG y solo de día
    f += [x for x in sorted(glob.glob(A+'mat/*')+glob.glob(A+'tex/*')) if not x.endswith('.import') and not x.endswith(quita)]
    return ['res://'+x[len(B):] for x in f]
out = ''
for k, b in enumerate(pre):
    k0 = int(re.match(r'\[preset\.(\d+)\]', b).group(1)); out += b.replace('[preset.%d]' % k0, '[preset.%d]' % k).replace('[preset.%d.options]' % k0, '[preset.%d.options]' % k).strip('\n')+'\n\n'
n = len(pre)
for nom, forum, movil in NOM:
    base = 'Ruinas movil' if movil else 'Ruinas PC'; a = [b for b in pre if 'name="%s"' % base in b][0]; k0 = int(re.match(r'\[preset\.(\d+)\]', a).group(1))
    a = a.replace('[preset.%d]' % k0, '[preset.%d]' % n).replace('[preset.%d.options]' % k0, '[preset.%d.options]' % n).replace('name="%s"' % base, 'name="%s"' % nom)
    L = lista(forum, movil); a = re.sub(r'(?m)^export_files=.*$', lambda m: 'export_files=PackedStringArray('+', '.join('"%s"' % x for x in L)+')', a)
    b = 'assets/barcelona/'+(forum+'/' if forum else ''); g = '.gz' if movil else ''; a = re.sub(r'(?m)^include_filter=.*$', 'include_filter="%s"' % (b+'s_*.json'+g+','+b+'distrito.json'+g), a)
    a = re.sub(r'(?m)^export_path=.*$', 'export_path="export/web/barcelona%s_%s.pck"' % ('_'+forum if forum else '', 'movil' if movil else 'pc'), a)
    out += a.strip('\n')+'\n\n'; n += 1; print(nom, len(L), 'ficheros')
open(p, 'w').write(out.rstrip('\n')+'\n')
