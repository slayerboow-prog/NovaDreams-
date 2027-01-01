"""Recorta las grabaciones de BigSoundBank (CC0) y deja en audio/bsb/ los trozos que usa mezcla.py.

Uso:  python3 prepara_muestras.py CARPETA_CON_LAS_DESCARGAS
La carpeta tiene los archivos NNNN.ogg bajados de https://bigsoundbank.com/UPLOAD/ogg/NNNN.ogg
(los números están en FUENTES). Solo hace falta volver a ejecutarlo si se cambian los recortes.
"""
import json
import os
import subprocess
import sys

import numpy as np

from sonido_util import SR, fundidos, guarda_wav, lee, pasa_alto

AQUI = os.path.dirname(os.path.abspath(__file__))
DEST = os.path.join(AQUI, "audio", "bsb")

FUENTES = {"1319": "Fast Steps on Concrete (correr sobre hormigón)", "0514": "Footsteps, Shoe on Concrete (zapatillas)",
           "0510": "Footsteps on gravels #1", "1835": "Jumping on concrete #1", "1836": "Jumping on Concrete #2",
           "1837": "Jumping on dirt road #1", "2452": "Body Fall #1", "0597": "Slaps", "1795": "Whoosh #3", "1796": "Whoosh #4",
           "1798": "Whoosh #10", "1799": "Whoosh #6", "1802": "Whoosh #9", "1104": "Synthetic Coat Rubbed",
           "0024": "Broom (escoba sobre hormigón)", "0608": "Street and Roads (cruce con tráfico)",
           "0526": "Pedestrian Place (plaza con terrazas)",
           # segunda tanda: suelo roto, chispas, rayo y detalles de entorno
           "1022": "Fall of Stone (piedras que caen)", "2205": "Cracking ice #1", "2206": "Cracking ice #2", "2207": "Cracking ice #3",
           "0952": "Short welds (arco de soldadura)", "3114": "Thunder #3", "3572": "Barn Swallows in the City #1",
           "2889": "Feet in leaves #2", "1519": "Splash, Big #1", "1529": "Splash, Small #1",
           "1771": "Falling sheet steel bar #1", "0235": "Iron bar falls #2", "0165": "Man Footsteps on the Wooden Floor",
           "1300": "Broken twigs #2"}


def picos(x, sep=0.25, rel=-22.0):
    """Golpes de una grabación: [inicio, pico, nivel dB, nivel previo dB] con pasos de 1 ms."""
    n = SR // 1000
    k = len(x) // n
    e = np.sqrt((x[:k * n].reshape(k, n) ** 2).mean(1) + 1e-12)
    e = np.convolve(e, np.ones(3) / 3.0, "same")
    d = 20.0 * np.log10(e / e.max())
    v = int(sep * 500)
    out = []
    for i in range(2, k - 2):
        if d[i] > rel and d[i] == d[max(0, i - v):i + v].max():
            j = i
            while j > 0 and d[j] > d[i] - 20.0 and i - j < 40:
                j -= 1
            pre = d[max(0, j - 30):j].mean() if j > 30 else -99.0
            out.append([j / 1000.0, i / 1000.0, float(d[i]), float(pre)])
    return out


def corta(x, ini, dur, antes=0.008, sal=0.05, pico=0.7):
    a = max(int((ini - antes) * SR), 0)
    y = fundidos(x[a:a + int(dur * SR)], 0.004, sal)
    return (y * (pico / max(np.abs(y).max(), 1e-6))).astype(np.float32)


def casillas(trozos, largo):
    """Varios sonidos en un solo archivo, cada uno en una casilla de `largo` segundos."""
    n = int(largo * SR)
    out = np.zeros(n * len(trozos), dtype=np.float32)
    for i, y in enumerate(trozos):
        m = min(len(y), n)
        out[i * n:i * n + m] = y[:m]
    return out


def bucle(x, ini, dur, cruce=2.0, nivel_db=-26.0):
    """Trozo que se puede repetir sin que se note la vuelta: el final se funde con lo que venía antes del principio."""
    a = int(ini * SR)
    n = int(dur * SR)
    c = int(cruce * SR)
    y = x[a:a + n].copy()
    f = np.linspace(0.0, 1.0, c)
    y[:c] = y[:c] * np.sqrt(f) + x[a + n:a + n + c] * np.sqrt(1.0 - f)
    y = pasa_alto(y, 70.0, 2)
    return (y * (10 ** (nivel_db / 20.0) / np.sqrt((y ** 2).mean()))).astype(np.float32)


def ogg(ruta, x, sr=32000):
    tmp = ruta + ".tmp.wav"
    guarda_wav(tmp, x)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-ar", str(sr), "-c:a", "libvorbis", "-q:a", "4", ruta], check=True)
    os.remove(tmp)


def main():
    src = sys.argv[1]
    os.makedirs(DEST, exist_ok=True)
    L = {k: lee(os.path.join(src, k + ".ogg")) for k in FUENTES}
    idx = {}

    def guarda(nombre, trozos, largo, fuente):
        guarda_wav(os.path.join(DEST, nombre + ".wav"), casillas(trozos, largo))
        idx[nombre] = {"n": len(trozos), "casilla_s": largo, "fuente": fuente,
                       "pico_s": [round(float(np.argmax(np.abs(y))) / SR, 4) for y in trozos]}   # dónde cae el golpe en cada casilla

    # pasos: los golpes limpios (silencio antes, ataque rápido, fuerza media)
    p = [q for q in picos(L["1319"]) if q[3] <= -43.0 and q[1] - q[0] <= 0.006 and -15.0 <= q[2] <= -7.0][:10]
    guarda("pasos_hormigon", [corta(L["1319"], q[0], 0.24) for q in p], 0.25, "BSB 1319")
    p = [q for q in picos(L["0514"]) if q[3] <= -31.0][:8]
    guarda("pasos_zapatilla", [corta(L["0514"], q[0], 0.26, 0.012) for q in p], 0.27, "BSB 0514")
    p = [q for q in picos(L["0510"], 0.1) if q[3] <= -35.0 and q[2] >= -17.0][:10]
    tr = [corta(L["0510"], q[0], 0.29, 0.012) for q in p]
    guarda("pasos_grava", [y for y in tr if np.argmax(np.abs(y)) < 0.06 * SR], 0.3, "BSB 0510")
    # caídas: el golpe de cada salto grabado (hormigón x2, tierra) y un cuerpo que cae
    guarda("cae", [corta(L["1835"], 0.975, 0.55, 0.01, 0.2), corta(L["1836"], 0.395, 0.48, 0.01, 0.2),
                   corta(L["1837"], 0.535, 0.55, 0.01, 0.2), corta(L["2452"], 0.2, 0.6, 0.0, 0.2)], 0.6, "BSB 1835, 1836, 1837, 2452")
    # manos: palmadas
    p = picos(L["0597"], 0.3, -10.0)[:10]
    guarda("mano", [corta(L["0597"], q[0], 0.16, 0.004) for q in p], 0.17, "BSB 0597")
    # giros: silbidos de cuerda, vara y plancha cortando el aire (enteros)
    guarda("giro", [fundidos(L[k] * (0.7 / np.abs(L[k]).max()), 0.004, 0.05) for k in ("1795", "1796", "1798", "1799", "1802")], 1.1,
           "BSB 1795, 1796, 1798, 1799, 1802")
    # ropa: frotes de tela
    guarda("ropa", [corta(L["1104"], t, d, 0.02, 0.12, 0.6) for t, d in ((0.36, 0.5), (2.6, 0.5), (3.52, 0.32), (5.9, 0.3), (7.18, 0.32))],
           0.5, "BSB 1104")
    # roce: las pasadas de escoba sobre hormigón, la parte sostenida de cada una, cosidas en un bucle
    partes = []
    for (a, b) in ((0.52, 0.88), (1.94, 2.38), (3.34, 3.66), (4.74, 5.02), (5.92, 6.22), (7.02, 7.26)):
        partes.append(fundidos(L["0024"][int(a * SR):int(b * SR)], 0.04, 0.04))
    n_cruce = int(0.04 * SR)
    y = partes[0]
    for q in partes[1:]:
        y = np.concatenate([y[:-n_cruce], y[-n_cruce:] + q[:n_cruce], q[n_cruce:]])
    y = np.concatenate([y[n_cruce:-n_cruce], y[-n_cruce:] + y[:n_cruce]])
    guarda_wav(os.path.join(DEST, "roce.wav"), (y * (0.5 / np.abs(y).max())).astype(np.float32))
    idx["roce"] = {"bucle_s": round(len(y) / SR, 3), "fuente": "BSB 0024"}
    # ambientes: tramos estables, sin sustos, preparados para repetirse
    ogg(os.path.join(DEST, "amb_calle.ogg"), bucle(L["0608"], 30.0, 24.0))
    idx["amb_calle"] = {"bucle_s": 24.0, "fuente": "BSB 0608, de 30 a 54 s"}
    ogg(os.path.join(DEST, "amb_plaza.ogg"), bucle(L["0526"], 13.0, 24.0))
    idx["amb_plaza"] = {"bucle_s": 24.0, "fuente": "BSB 0526, de 13 a 37 s"}
    # --- segunda tanda
    def entero(k, a, b, pico=0.7, sal=0.15):
        y = fundidos(L[k][int(a * SR):int(b * SR)], 0.003, sal)
        return (y * (pico / max(np.abs(y).max(), 1e-6))).astype(np.float32)

    def guarda_ini(nombre, trozos, largo, fuente, umbral=0.3):
        """Como guarda(), pero el «golpe» es el primer momento en que el sonido pasa de `umbral` de su máximo."""
        guarda(nombre, trozos, largo, fuente)
        idx[nombre]["pico_s"] = [round(float(np.argmax(np.abs(y) > umbral * np.abs(y).max())) / SR, 4) for y in trozos]

    p = [q for q in picos(L["1022"], 0.2, -16.0) if q[3] <= -40.0][:12]
    guarda("piedras", [corta(L["1022"], q[0], 0.28, 0.006, 0.08) for q in p], 0.3, "BSB 1022")
    guarda_ini("crujido", [entero("2205", 0.2, 1.9), entero("2206", 0.05, 1.3), entero("2207", 0.05, 0.86)], 1.75, "BSB 2205, 2206, 2207")
    guarda_ini("arco", [entero("0952", 0.2, 0.55, 0.7, 0.1), entero("0952", 2.76, 3.7, 0.7, 0.1), entero("0952", 5.36, 5.95, 0.7, 0.1),
                        entero("0952", 7.95, 8.85, 0.7, 0.1)], 0.95, "BSB 0952")
    guarda_ini("trueno", [entero("3114", 0.9, 5.9, 0.7, 1.5)], 5.0, "BSB 3114", 0.5)
    e = np.array([np.sqrt((L["3572"][i * SR:(i + 3) * SR] ** 2).mean()) for i in range(0, len(L["3572"]) // SR - 3)])
    ini = []
    for i in np.argsort(e)[::-1]:                    # los tres tramos de 3 s con más canto, sin pisarse
        if all(abs(int(i) - j) >= 4 for j in ini):
            ini.append(int(i))
        if len(ini) == 3:
            break
    guarda_ini("pajaros", [entero("3572", i, i + 3.0, 0.7, 0.6) for i in ini], 3.0, "BSB 3572, tramos en s: %s" % ini, 0.35)
    e = np.array([np.sqrt((L["2889"][int(i * 0.1 * SR):int((i * 0.1 + 0.7) * SR)] ** 2).mean()) for i in range(0, int(len(L["2889"]) / SR * 10) - 8)])
    ini = []
    for i in np.argsort(e)[::-1]:
        if all(abs(int(i) - j) >= 12 for j in ini):
            ini.append(int(i))
        if len(ini) == 4:
            break
    guarda("hojas", [entero("2889", i * 0.1, i * 0.1 + 0.7, 0.6, 0.25) for i in ini], 0.7, "BSB 2889")
    guarda("agua", [entero("1519", 0.1, 2.0, 0.7, 0.6), entero("1529", 0.0, 1.5, 0.7, 0.5)], 1.9, "BSB 1519, 1529")
    guarda("metal", [entero("1771", 0.0, 1.03, 0.7, 0.2), entero("0235", 0.0, 1.2, 0.7, 0.3)], 1.2, "BSB 1771, 0235")
    p = [q for q in picos(L["0165"], 0.3, -12.0)][:5]
    guarda("madera", [corta(L["0165"], q[0], 0.34, 0.01, 0.12) for q in p] + [corta(L["1300"], 0.17, 0.3, 0.004, 0.1)], 0.35,
           "BSB 0165 (golpes) y 1300 (chasquido)")
    with open(os.path.join(DEST, "muestras.json"), "w", encoding="utf-8") as f:
        json.dump({"licencia": "CC0 1.0 — BigSoundBank.com (Joseph Sardin) — https://bigsoundbank.com/licenses.html",
                   "titulos": FUENTES, "archivos": idx}, f, ensure_ascii=False, indent=1)
    for k, v in idx.items():
        print(k, v)


if __name__ == "__main__":
    main()
