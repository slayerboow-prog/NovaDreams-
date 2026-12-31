"""Mide una canción grabada para poder montar la imagen a su ritmo: tempo, pulsos, compases, energía por segundo y,
si se da una ventana, los pulsos ya en tiempos del montaje.

Uso:  python3 analiza_cancion.py cancion.ogg salida.json [opciones]
  --compas 4              pulsos por compás (por defecto 4)
  --tiempo1 0.94          segundo de la canción donde cae un primer tiempo de compás (si no, se estima)
  --desde 8.94            segundo de la canción con el que empieza el montaje
  --dura 70               duración del montaje
  --saltos 27.34-36.94,77.74-96.94    tramos de la canción que se quitan (los mismos que se pasan a mezcla.py)
  --marcas "pico=58.54,golpe_final=101.74"   momentos de la canción con nombre; salen también en tiempos del montaje
  --nota "texto"          se copia tal cual (licencia, recomendación...)

No decide nada «de oído»: todo son medidas. La regularidad del pulso sale en `pulso.regularidad`.
"""
import json
import sys

import numpy as np

from sonido_util import db, fft_filtro, lee, mide

SR = 22050


def flujo(x, n, h, lo=30.0, hi=11000.0, a=0.0, b=None):
    """Novedad espectral (cuánto sube el espectro de un instante al siguiente). Devuelve (tiempos, valores)."""
    s = x[int(a * SR):int(b * SR) if b else len(x)]
    nf = (len(s) - n) // h
    idx = np.arange(n)[None, :] + h * np.arange(nf)[:, None]
    S = np.abs(np.fft.rfft(s[idx] * np.hanning(n).astype(np.float32), axis=1))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    d = np.diff(np.log1p(40.0 * S[:, (f >= lo) & (f < hi)]), axis=0)
    d[d < 0] = 0.0
    return a + (np.arange(1, nf) * h + n * 0.75) / SR, d.sum(1)


def componente(t, o, frec):
    """Fuerza (0..1) y fase de la periodicidad `frec` (Hz) en la curva de novedad."""
    z = (o * np.exp(-2j * np.pi * frec * t)).sum() / max(o.sum(), 1e-9)
    return abs(z), (-np.angle(z) / (2 * np.pi)) % 1.0


def analiza(ruta, por_compas=4, tiempo1=None):
    x = lee(ruta, 1, SR)
    dura = len(x) / SR
    # --- tempo: la periodicidad más fuerte de la novedad, afinada
    t, o = flujo(x, 2048, 256)
    k = int(SR / 256 * 0.5)
    c = np.cumsum(np.concatenate([[0.0], o]))
    i = np.arange(len(o))
    o = np.maximum(o - (c[np.minimum(i + k, len(o))] - c[np.maximum(i - k, 0)]) / (2 * k), 0.0)
    frs = np.arange(50.0, 420.0, 0.25) / 60.0
    fz = np.array([componente(t, o, f)[0] for f in frs])
    f_rap = frs[int(np.argmax(fz))]
    fino = np.linspace(f_rap * 0.99, f_rap * 1.01, 801)
    fz2 = np.array([componente(t, o, f)[0] for f in fino])
    f_rap = float(fino[int(np.argmax(fz2))])
    fuerza_rap = float(fz2.max())
    bpm = f_rap * 60.0
    # el pulso (negra) es esa periodicidad agrupada de 1 en 1, de 2 en 2, de 3 en 3...: la agrupación con más fuerza entre 70 y 150
    cands = [d for d in (1, 2, 3, 4, 6, 8) if 70.0 <= bpm / d <= 150.0] or [1]
    div = max(cands, key=lambda d: componente(t, o, f_rap / d)[0])
    pulso = div / f_rap                               # segundos por pulso (negra)
    p_rap = 1.0 / f_rap
    # --- fase: dónde caen los golpes dentro del pulso rápido, con resolución de 1 ms
    tf, of = flujo(x, 256, 22)
    of = np.convolve(of, np.ones(5) / 5.0, "same")
    nb = max(int(p_rap / 0.002), 8)
    h = np.bincount(((tf % p_rap) / p_rap * nb).astype(int) % nb, of, nb)
    h = np.convolve(np.concatenate([h[-2:], h, h[:2]]), np.ones(5) / 5.0, "valid")
    fase = (int(np.argmax(h)) + 0.5) * p_rap / nb
    if div > 1:                                       # cuál de los pulsos rápidos es el pulso de verdad
        cand = [fase + j * p_rap for j in range(int(div))]
        fz_c = []
        for ph in cand:
            m = np.abs(((tf - ph + pulso / 2) % pulso) - pulso / 2) < 0.02
            fz_c.append(of[m].mean())
        fase = cand[int(np.argmax(fz_c))]
    fase %= pulso
    pulsos = np.arange(fase, dura - 0.05, pulso)
    # --- regularidad: el arranque más fuerte cerca de cada pulso, ¿cae siempre en el mismo sitio?
    desv, fzas = [], []
    for tb in pulsos:
        m = (tf >= tb - 0.07) & (tf < tb + 0.07)
        if m.sum() < 10:
            continue
        j = int(np.argmax(of[m]))
        desv.append(tf[m][j] - tb)
        fzas.append(of[m][j])
    desv, fzas = np.array(desv), np.array(fzas)
    marc = fzas > np.percentile(fzas, 50)
    med = float(np.median(desv[marc]))
    dentro = float((np.abs(desv[marc] - med) < 0.02).mean())
    deriva = []
    for a in range(0, int(dura), 20):
        m = marc & (pulsos[:len(desv)] >= a) & (pulsos[:len(desv)] < a + 20)
        if m.sum() >= 6:
            deriva.append([a, round(1000 * float(np.median(desv[m])), 1), round(float((np.abs(desv[m] - med) < 0.02).mean()), 2)])
    pulsos = pulsos + med                             # la rejilla, centrada en los golpes medidos
    fase = float(pulsos[0])
    # --- compás: el primer tiempo es el que mejor separa tramos distintos (los cambios de sección caen en línea de compás)
    N2, H2 = 2048, 512
    nf = (len(x) - N2) // H2
    idx = np.arange(N2)[None, :] + H2 * np.arange(nf)[:, None]
    S = np.abs(np.fft.rfft(x[idx] * np.hanning(N2).astype(np.float32), axis=1)) ** 2
    fr = np.fft.rfftfreq(N2, 1.0 / SR)
    ts = (np.arange(nf) * H2 + N2 / 2) / SR
    B = np.stack([S[:, (fr >= lo) & (fr < hi)].sum(1) for lo, hi in ((30, 150), (150, 500), (500, 2000), (2000, 6000), (6000, 11000))], 1)
    compas = pulso * por_compas
    notas = []
    for j in range(por_compas):
        ini = pulsos[j]
        nbar = int((dura - ini) / compas)
        E = np.array([np.log10(B[(ts >= ini + q * compas) & (ts < ini + (q + 1) * compas)].mean(0) + 1e-9) for q in range(nbar)])
        notas.append(float(np.abs(np.diff(E, axis=0)).sum()))
    orden = np.argsort(notas)[::-1]
    if tiempo1 is None:
        j1 = int(orden[0])
        conf_compas = "estimado: el primer tiempo elegido separa las secciones un %.0f %% mejor que el siguiente candidato" % (
            100.0 * (notas[orden[0]] / max(notas[orden[1]], 1e-9) - 1.0)) if por_compas > 1 else "un pulso por compás"
    else:
        j1 = int(np.argmin([abs(((tiempo1 - pulsos[j] + compas / 2) % compas) - compas / 2) for j in range(por_compas)]))
        conf_compas = "primer tiempo dado a mano (%.2f s)" % tiempo1
    compases = np.arange(pulsos[j1], dura - 0.05, compas)
    # --- energía por segundo (dB respecto al segundo más fuerte), total y graves
    g = fft_filtro(x, lambda f: 1.0 / np.sqrt(1.0 + (f / 150.0) ** 8), SR)
    ns = int(dura)
    et = np.array([10 * np.log10((x[i * SR:(i + 1) * SR].astype(np.float64) ** 2).mean() + 1e-10) for i in range(ns)])
    eg = np.array([10 * np.log10((g[i * SR:(i + 1) * SR].astype(np.float64) ** 2).mean() + 1e-10) for i in range(ns)])
    ec = []
    for q in range(len(compases) - 1):
        s = x[int(compases[q] * SR):int(compases[q + 1] * SR)].astype(np.float64)
        ec.append(10 * np.log10((s ** 2).mean() + 1e-10))
    m = mide(ruta)
    if dentro >= 0.9:
        conf = "alta: tempo constante; el %d %% de los pulsos marcados cae a menos de 20 ms de la rejilla" % round(100 * dentro)
    elif dentro >= 0.7:
        conf = "media: el %d %% de los pulsos marcados cae a menos de 20 ms de la rejilla; hay tramos sin golpes claros" % round(100 * dentro)
    else:
        conf = "baja: solo el %d %% de los pulsos marcados cae a menos de 20 ms de la rejilla; puede haber cambios de tempo o de compás" % round(100 * dentro)
    return {"dura_s": round(dura, 3), "lufs": m["lufs"], "pico_real_dbtp": m["pico_real"],
            "pulso": {"bpm": round(60.0 / pulso, 3), "pulso_s": round(pulso, 5), "primer_pulso_s": round(fase, 4),
                      "periodicidad_mas_fuerte_por_min": round(bpm, 3), "fuerza": round(fuerza_rap, 3), "confianza": conf,
                      "regularidad": {"dentro_de_20ms": round(dentro, 3),
                                      "cuartiles_ms": [round(1000 * float(np.percentile(desv[marc], q)), 1) for q in (25, 50, 75)],
                                      "por_tramos_de_20s": deriva,
                                      "leyenda_por_tramos": "[segundo inicial, desfase mediano en ms, parte de pulsos a menos de 20 ms]"}},
            "compas": {"pulsos": por_compas, "compas_s": round(compas, 5), "primer_tiempo_s": round(float(compases[0]), 4), "confianza": conf_compas},
            "energia_por_segundo_db": [round(float(v - et.max()), 1) for v in et],
            "graves_por_segundo_db": [round(float(v - et.max()), 1) for v in eg],
            "energia_por_compas_db": [round(float(v - max(ec)), 1) for v in ec],
            "pulsos_cancion_s": [round(float(v), 3) for v in pulsos],
            "compases_cancion_s": [round(float(v), 3) for v in compases]}


def a_montaje(t, desde, saltos):
    """Tiempo de la canción → tiempo del montaje (None si cae dentro de un tramo quitado o antes del inicio)."""
    if t < desde:
        return None
    quitado = 0.0
    for (a, b) in saltos:
        if b <= desde:
            continue
        a = max(a, desde)
        if a <= t < b:
            return None
        if t >= b:
            quitado += b - a
    return t - desde - quitado


def main():
    args = sys.argv[1:]
    op = {}
    pos = []
    i = 0
    while i < len(args):
        if args[i].startswith("--"):
            op[args[i][2:]] = args[i + 1]
            i += 2
        else:
            pos.append(args[i])
            i += 1
    if len(pos) != 2:
        print(__doc__)
        sys.exit(2)
    r = analiza(pos[0], int(op.get("compas", 4)), float(op["tiempo1"]) if "tiempo1" in op else None)
    r = {"cancion": pos[0].replace("\\", "/").split("/")[-1], **r}
    if "nota" in op:
        r["nota"] = op["nota"]
    if "desde" in op:
        desde = float(op["desde"])
        dura = float(op.get("dura", 70.0))
        saltos = sorted([float(v) for v in s.split("-", 1)] if not s.startswith("-") else None for s in op.get("saltos", "").split(",") if s)
        marcas = {}
        for par in op.get("marcas", "").split(","):
            if "=" in par:
                k, v = par.split("=")
                tm = a_montaje(float(v), desde, saltos)
                marcas[k.strip()] = {"cancion_s": float(v), "montaje_s": None if tm is None else round(tm, 3)}

        def lista(ts):
            out = []
            for t in ts:
                tm = a_montaje(t, desde, saltos)
                if tm is not None and tm <= dura:
                    out.append(round(tm, 3))
            return out
        cortes = [round(a_montaje(a - 1e-6, desde, saltos), 3) for (a, b) in saltos if a > desde]
        r["ventana"] = {"desde": desde, "dura": dura, "saltos": saltos, "empalmes_montaje_s": cortes, "marcas": marcas,
                        "pulsos_s": lista(r["pulsos_cancion_s"]), "compases_s": lista(r["compases_cancion_s"]),
                        "para_mezcla": {"archivo": pos[0], "desde": desde, "saltos": saltos}}
    with open(pos[1], "w", encoding="utf-8") as f:
        json.dump(r, f, ensure_ascii=False, indent=1)
    p = r["pulso"]
    print("%s: %.2f pulsos/min, primer pulso %.3f s, compás de %.3f s desde %.3f s. Confianza: %s" % (
        r["cancion"], p["bpm"], p["primer_pulso_s"], r["compas"]["compas_s"], r["compas"]["primer_tiempo_s"], p["confianza"]))


if __name__ == "__main__":
    main()
