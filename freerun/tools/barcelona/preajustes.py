"""Añade (o rehace) en export_presets.cfg los cuatro paquetes de Barcelona: El Gòtic y el Fòrum, cada uno para móvil y para PC.
uso: preajustes.py carpeta_de_freerun      (copia las opciones de «Ruinas movil» y «Ruinas PC»)"""
import re, glob, sys
B = sys.argv[1].rstrip('/')+'/'; p = B+'export_presets.cfg'; s = open(p).read(); A = B+'assets/barcelona/'
NOM = (('Barcelona movil', 0, 1), ('Barcelona PC', 0, 0), ('Forum movil', 1, 1), ('Forum PC', 1, 0))
pre = [b for b in re.split(r'(?m)^(?=\[preset\.\d+\]$)', s) if b.startswith('[preset.')]; pre = [b for b in pre if not any('name="%s"' % n in b for n, _, _ in NOM)]
def lista(forum, movil):
    d = A+('forum/' if forum else ''); f = sorted(glob.glob(d+'s_*_base.glb'))+sorted(glob.glob(d+'s_*_det.glb'))+sorted(glob.glob(d+'mapa_*.png'))+sorted(glob.glob(A+'pieza_*.glb'))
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
    a = re.sub(r'(?m)^include_filter=.*$', 'include_filter="%s"' % ((('assets/barcelona/forum/*.json%s' if forum else 'assets/barcelona/s_*.json%s,assets/barcelona/distrito.json%s').replace('%s', '.gz' if movil else ''))), a)
    a = re.sub(r'(?m)^export_path=.*$', 'export_path="export/web/barcelona%s_%s.pck"' % ('_forum' if forum else '', 'movil' if movil else 'pc'), a)
    out += a.strip('\n')+'\n\n'; n += 1; print(nom, len(L), 'ficheros')
open(p, 'w').write(out.rstrip('\n')+'\n')
