"""Limpia los clips de actuación ya convertidos (assets/mocap/cuerpo/act/*.json): quita los latigazos de un fotograma
(un hueso que salta más de 1500 °/s y vuelve: ruido de la captura o un cambio de signo) y reparte los escalones (un hueso
que cambia de golpe y se queda), sin tocar los gestos rápidos
de verdad (una patada sube y baja en varios fotogramas, no en uno).   python3 actuacion_limpia.py carpeta [--mira]"""
import json, sys, glob, os
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
from scipy.ndimage import gaussian_filter1d
TOPE = 1500.      # grados/s
def limpia(d):
    fps = d.get("fps", 30); q = np.array(d["q"], float); n = len(q); nb = len(d["huesos"]); q = q.reshape(n, nb, 4); cambios = []
    if n < 6: return cambios
    for b in range(nb):
        v = q[:, b].copy()
        v /= np.linalg.norm(v, axis=1, keepdims=True)
        for k in range(1, n):
            if v[k] @ v[k - 1] < 0: v[k] = -v[k]
        for _ in range(3):
            w = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(v[1:] * v[:-1], axis=1)), 0, 1))) * fps      # w[k]: de k a k+1
            malos = []
            for k in range(1, n - 1):
                ent, sal = w[k - 1], w[k]
                lejos = np.degrees(2 * np.arccos(np.clip(abs(v[k - 1] @ v[k + 1]), 0, 1))) * fps / 2      # sin el cuadro k
                if max(ent, sal) > TOPE and lejos < 0.45 * max(ent, sal): malos.append(k)      # salta y vuelve
            if not malos: break
            for k in malos:
                a, c = k - 1, k + 1
                while c in malos and c < n - 1: c += 1
                v[k] = Slerp([a, c], R.from_quat([v[a], v[c]]))([k]).as_quat()[0]
                if v[k] @ v[k - 1] < 0: v[k] = -v[k]
                cambios.append((d["huesos"][b], k))
        # escalones (salta y se queda: la rodilla o el pie cambian de solución de un cuadro a otro): se reparten en unos
        # cuadros alrededor, hasta que nada pase del tope de ese hueso
        tope = 2600. if d["huesos"][b].startswith(("hand", "lowerarm", "upperarm")) else (1500. if d["huesos"][b].startswith(("thigh", "calf")) else 1100.)
        for _ in range(6):
            w = np.degrees(2 * np.arccos(np.clip(np.abs(np.sum(v[1:] * v[:-1], axis=1)), 0, 1))) * fps
            mal = np.where(w > tope)[0]
            if not len(mal): break
            s2 = gaussian_filter1d(v, 1.6, axis=0, mode="nearest"); s2 /= np.linalg.norm(s2, axis=1, keepdims=True)
            peso = np.zeros(n)
            for k in mal: peso[max(0, k - 4):k + 6] = 1
            peso = gaussian_filter1d(peso, 1.5, mode="nearest")[:, None]
            v = v * (1 - peso) + s2 * peso; v /= np.linalg.norm(v, axis=1, keepdims=True)
            cambios.extend((d["huesos"][b], int(k)) for k in mal)
        q[:, b] = v
    d["q"] = np.round(q.reshape(n, -1), 4).tolist()
    return cambios
if __name__ == "__main__":
    mira = "--mira" in sys.argv; tot = 0
    for f in sorted(glob.glob(sys.argv[1] + "/*.json")):
        if f.endswith("catalogo.json"): continue
        d = json.load(open(f)); c = limpia(d)
        if c:
            tot += len(c); print(os.path.basename(f)[:-5], len(c), sorted(set(h for h, _ in c)))
            if not mira: json.dump(d, open(f, "w"), separators=(",", ":"))
    print("TOTAL", tot)
