"""Puerta 1 del control de calidad (docs/CALIDAD_MAPAS.md). Lo que no se puede comprobar, suspende.
uso: GODOT=ruta [TRABAJO=carpeta con est_<zona>.txt y capturas/] python3 tools/barcelona/calidad.py zona [zona...]"""
import sys, os, re, json, gzip, glob, subprocess, time, tempfile, concurrent.futures as cf
G = os.environ['GODOT']; TR = os.environ.get('TRABAJO', ''); D = 'assets/barcelona/'; PAR = int(os.environ.get('A_LA_VEZ', '2'))

def corre(t, z, *a):
    with tempfile.TemporaryDirectory() as x:      # partida limpia en cada prueba
        try:
            return subprocess.run([G, '--headless', '--fixed-fps', '60', '--audio-driver', 'Dummy', f'res://tests/barcelona/{t}.tscn', '--', '--lugar='+z, *a],
                                  capture_output=True, text=True, timeout=900, env=dict(os.environ, XDG_DATA_HOME=x)).stdout
        except subprocess.TimeoutExpired as e:
            s = e.stdout or ''
            return (s.decode(errors='replace') if isinstance(s, bytes) else s)+'\nSE CORTA'

def cero(*pat):      # todas las cifras tienen que salir, y ser 0
    def f(s):
        v = [re.findall(p, s) for p in pat]
        return all(v) and all(int(q) == 0 for l in v for q in l), ' · '.join(','.join(l) or 'sin cifra' for l in v)
    return f

def parte(pat, minimo):
    def f(s):
        v = [(int(a), int(b)) for a, b in re.findall(pat, s)]
        a, b = map(sum, zip(*v)) if v else (0, 0)
        return b > 0 and a >= minimo*b, f'{a} de {b}' if b else 'sin cifra'
    return f

P = [('alcantarillas: agujeros y caídas', 'cloacas', (), cero(r'agujeros (\d+)', r'se cae del mapa (\d+)')),
     ('atleta suelto: se sale', 'suelto', ('--seg=90',), cero(r'se sale (\d+)')),
     ('atleta suelto: atascos', 'suelto', ('--seg=90', '--semilla=2'), cero(r'atascos (\d+)')),
     ('bordillos: atascos', 'bordillos', (), cero(r'(\d+) ATASCADOS')),
     ('vallas: tumbado en el aire', 'vallas', (), cero(r'tumbado en el aire (\d+) de [1-9]')),
     ('azoteas pisables', 'azoteas', ('--parte=pisar',), parte(r'pisables: (\d+) de (\d+)', 1)),
     ('fachadas hasta arriba (90 %)', 'azoteas', ('--parte=trepar', '--seg=90'), parte(r'desde la calle: (\d+) de (\d+)', .9)),
     ('botines', 'botines', (), parte(r'BOTIN (\d+)/(\d+)', 1)),
     ('ambiente', 'ambiente', (), parte(r'AMBIENTE (\d+)/(\d+)', 1))]

def prueba(z, q):
    n, t, a, f = q
    s = corre(t, z, *a)
    ok, v = f(s)
    if 'SCRIPT ERROR' in s: ok, v = False, v+' (error de código)'
    if 'SE CORTA' in s: ok, v = False, v+' (se corta)'
    return n, ok, v

def datos(z):
    f0 = D+z+'/distrito.json.gz'; m = json.load(gzip.open(f0)); e = m['estimado']; L = []; nuevo = os.path.getmtime(f0)
    for nom, real, puesto in (('bancos', 'bancos reales', 'mobiliario: banco'), ('semáforos', 'semáforos reales', 'mobiliario: semaforo')):
        a, b = e.get(puesto, 0), e.get(real)
        L.append((f'{nom}: puestos frente a reales', b is not None and a <= b, f'{a} puestos, {b} reales'))
    f = f'{TR}/est_{z}.txt'; hay = bool(TR) and os.path.exists(f)
    k = re.findall(r'ESTORBOS (\d+)', open(f).read()) if hay else []
    viejo = hay and os.path.getmtime(f) < nuevo
    L.append(('objetos en la calzada', bool(k) and int(k[-1]) == 0 and not viejo, (k[-1] if k else 'sin comprobar')+(' (informe viejo)' if viejo else '')))
    c = [q for q in glob.glob(f'{TR}/capturas/{z}_*.jpg') if os.path.getmtime(q) >= nuevo] if TR else []
    L.append(('capturas recientes', len(c) >= 4, str(len(c))))
    return L

mal = 0
for z in sys.argv[1:]:
    t = time.time()
    try: R = datos(z)
    except Exception as e: R = [('datos del mapa', False, repr(e)[:90])]
    with cf.ThreadPoolExecutor(PAR) as x: R += list(x.map(lambda q: prueba(z, q), P))
    n = sum(not r[1] for r in R); mal += n
    print(f'\n== {z}: '+('PASA la puerta 1' if not n else f'RECHAZADO, {n} requisitos sin cumplir')+f' ({time.time()-t:.0f} s)', flush=True)
    for a, ok, v in R: print(('  bien  ' if ok else '  MAL   ')+f'{a}: {v}', flush=True)
sys.exit(1 if mal else 0)
