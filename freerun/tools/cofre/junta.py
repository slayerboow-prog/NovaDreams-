# Tras modelo.py: junta lo cocido en las tres hojas del juego (color, normal, orm) y borra las intermedias.  python3 tools/cofre/junta.py
from PIL import Image
import os
D = os.path.join(os.path.dirname(__file__), '../../assets/cofre/')
a = lambda n, m: Image.open(D + n + '.png').convert(m)
a('c', 'RGB').save(D + 'color.jpg', quality=93, subsampling=0)
a('n', 'RGB').resize((1024, 1024), Image.LANCZOS).save(D + 'normal.png', optimize=True)
Image.merge('RGB', [a(n, 'L').resize((1024, 1024), Image.LANCZOS) for n in ('ao', 'r', 'm')]).save(D + 'orm.jpg', quality=93, subsampling=0)
for n in ('c', 'n', 'r', 'ao', 'm'): os.remove(D + n + '.png')
