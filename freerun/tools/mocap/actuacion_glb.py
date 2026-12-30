#!/usr/bin/env python3
"""Lote de ACTUACIÓN desde bibliotecas CC0 con el esqueleto UAL (Mesh2Motion, Quaternius): cada .glb de una carpeta
-> assets/mocap/cuerpo/act/<nombre>.json a 30 cuadros/s, pasando por cuerpo_entero.py como una captura.
Uso: actuacion_glb.py carpeta_de_trabajo carpeta_glb "Fuente (licencia)" [nombres]     (deja los clips en trabajo/glb/out)
De una animación que existe con y sin desplazamiento (-rm) se queda solo la que se desplaza; las que caminan sin
moverse del sitio reciben el avance que piden sus pies."""
import json, os, re, sys, subprocess, numpy as np
from concurrent.futures import ThreadPoolExecutor
import pathlib; R = str(pathlib.Path(__file__).resolve().parent); sys.path.insert(0, R)
from glb_a_toma import toma
S, G, FUENTE = sys.argv[1:4]
ANDA = re.compile(r'^(walk|jog|sprint|run-|crouch-walk|strafe|texting-walk|drunk-walk|tightrope|zombie-walk|zombie-run|rifle-walk|rifle-run|pistol-walk|polearm-run)')
todos = sorted(f[:-4] for f in os.listdir(G) if f.endswith('.glb'))
J = [n for n in todos if n != 'rest-pose' and n + '-rm' not in todos]
if len(sys.argv) > 4: J = [n for n in J if n in sys.argv[4:]]
for d in ('npz', 'rec', 'out', 'log'): os.makedirs(f'{S}/glb/{d}', exist_ok=True)
def uno(n):
    i = n.replace('-', '_')
    try:
        ns, M, fin = toma(f'{G}/{n}.glb', None, bool(ANDA.match(n)) and not n.endswith('-rm'))
    except BaseException as e: return f'{n} FALLA al leer: {str(e)[:150]}'
    np.savez_compressed(f'{S}/glb/npz/{i}.npz', n=np.array(ns), M=M.astype(np.float32))
    json.dump({"tramos": [{"toma": i, "de": 1, "a": len(M) - 1}], "fuente": f"{n}, {FUENTE}"}, open(f'{S}/glb/rec/{i}.json', 'w'))
    r = subprocess.run([sys.executable, '-I', f'{R}/cuerpo_entero.py', f'{S}/glb/npz', f'{S}/glb/rec/{i}.json', f'{S}/glb/out/{i}.json'], capture_output=True, text=True)
    open(f'{S}/glb/log/{i}.txt', 'w').write(r.stdout + r.stderr)
    if r.returncode: return n + ' FALLA ' + r.stderr[-200:].replace('\n', ' ')
    d = json.load(open(f'{S}/glb/out/{i}.json'))
    for k in ("q", "pelvis", "palma", "camino", "dedos"):
        if k in d: d[k] = d[k][::2]
    d["fps"] = 30; json.dump(d, open(f'{S}/glb/out/{i}.json', 'w'), separators=(',', ':'))
    return "%s %.1fs %dKB" % (i, (len(d['q']) - 1) / 30, os.path.getsize(f'{S}/glb/out/{i}.json') // 1024)
with ThreadPoolExecutor(4) as ex:
    for r in ex.map(uno, J): print(r, flush=True)
print("FIN_LOTE")
