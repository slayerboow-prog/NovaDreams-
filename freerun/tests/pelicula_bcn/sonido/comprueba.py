"""Comprueba con números una mezcla hecha con `mezcla.py ... --pistas` (nadie la ha escuchado: esto es lo que se puede medir).

Uso:  python3 comprueba.py eventos.json salida.wav

Mira: formato y duración exacta, sonoridad y pico real (ffmpeg ebur128), que cada evento haya dejado energía en su
instante en la pista de efectos (y con cuánto desfase), cuánto sobresale de la música en la banda de 1 a 6 kHz,
y el nivel dentro y fuera de los tramos (deslizar, aire, ambiente, silencio). Sale con código 1 si algo falla.
"""
import os
import sys
import wave

import numpy as np

from sonido_util import SR, db, lee, lee_json, mide, pasa_banda

GOLPES = ("paso", "salto", "cae", "mano", "giro", "golpe")


def nivel(x, a, b):
    i, j = max(int(a * SR), 0), min(int(b * SR), len(x))
    if j <= i:
        return -120.0
    s = x[i:j].astype(np.float64)
    return float(db(np.sqrt((s ** 2).mean()) + 1e-9))


def main():
    datos = lee_json(sys.argv[1])
    sal = sys.argv[2]
    base = os.path.splitext(sal)[0]
    dura = float(datos["dura"])
    fallos = []
    with wave.open(sal, "rb") as w:
        fmt = (w.getnchannels(), w.getframerate(), w.getsampwidth() * 8, w.getnframes())
    print("formato: %d canales, %d Hz, %d bits, %d muestras = %.4f s (pedido %.4f s)" % (fmt + (fmt[3] / fmt[1], dura)))
    if fmt[:3] != (2, 48000, 16) or fmt[3] != int(round(dura * 48000)):
        fallos.append("formato o duración")
    m = mide(sal)
    print("sonoridad: %.1f LUFS (objetivo -14), rango %.1f LU, pico real %.1f dBTP (tope -1), pico de muestra %.1f dBFS"
          % (m["lufs"], m["lra"], m["pico_real"], m["pico"]))
    if abs(m["lufs"] + 14.0) > 0.5:
        fallos.append("sonoridad")
    if m["pico_real"] > -1.0:
        fallos.append("pico real")
    x = lee(sal, 2)
    rec = float((np.abs(x) >= 32766.0 / 32768.0).mean())
    print("muestras al tope: %.5f %%   correlación izquierda/derecha: %.2f" % (100.0 * rec, np.corrcoef(x[:, 0], x[:, 1])[0, 1]))
    if not os.path.exists(base + "_efectos.wav"):
        print("Sin pistas sueltas (%s_efectos.wav): vuelve a mezclar con --pistas para comprobar los eventos." % base)
        sys.exit(1 if fallos else 0)
    fx = lee(base + "_efectos.wav")
    mu = lee(base + "_musica.wav")
    am = lee(base + "_ambiente.wav")
    fx_b = pasa_banda(fx, 1000.0, 6000.0, 2)
    mu_b = pasa_banda(mu, 1000.0, 6000.0, 2)
    n5 = SR // 200                                         # envolvente cada 5 ms
    k = len(fx) // n5
    e5 = db(np.sqrt((pasa_banda(fx, 700.0, 9000.0, 2)[:k * n5].reshape(k, n5) ** 2).mean(1) + 1e-12))
    n20 = SR // 50
    k20 = len(fx) // n20
    e20 = db(np.sqrt((pasa_banda(fx, 50.0, 9000.0, 2)[:k20 * n20].reshape(k20, n20) ** 2).mean(1) + 1e-12))
    ev = sorted((e for e in datos.get("eventos", []) if len(e) >= 2), key=lambda e: e[0])
    flojos = []
    print("\neventos de golpe: energía en su instante (pista de efectos)")
    print("  tipo    n   con energía   desfase medio/máx (ms)   sobre la música 1-6 kHz: mín / mediana (dB)   tapados (<0 dB)")
    for tipo in GOLPES:
        ts = [float(e[0]) for e in ev if e[1] == tipo]
        if not ts:
            continue
        ok, desf, smr = 0, [], []
        for t in ts:
            ret = 0.12 if tipo == "giro" else 0.0          # el silbido del giro llega 0,12 s después, a propósito
            i = int((t + ret) * 200)
            if tipo == "giro":                             # silbido: sube y baja en unas décimas; se compara con lo de alrededor
                v = e5[max(i - 12, 0):i + 16]
                fondo = np.median(e5[max(i - 80, 0):i + 120])
                umbral, paso_ms, cero = 5.0, 5.0, min(12, i)
            elif tipo in ("cae", "golpe"):                 # golpe con peso: toda la banda, en tramos de 20 ms
                j = int(t * 50)
                v = e20[max(j - 1, 0):j + 5]
                antes = 70 if tipo == "golpe" else 10      # el golpe de título trae un soplo previo: se mira más atrás
                fondo = np.median(e20[max(j - antes, 0):max(j - antes + 8, 1)])
                umbral = 6.0
            else:                                          # golpe seco: se compara con los 70 ms de justo antes
                v = e5[max(i - 3, 0):i + 9]
                fondo = np.median(e5[max(i - 20, 0):max(i - 6, 1)])
                umbral, paso_ms, cero = 8.0, 5.0, min(3, i)
            if len(v) and v.max() - fondo >= umbral and v.max() > -55.0:
                ok += 1
                if tipo in ("cae", "golpe"):               # el desfase, con el chasquido del golpe (resolución de 5 ms)
                    w = e5[max(i - 3, 0):i + 9]
                    desf.append((np.argmax(w) - min(3, i)) * 5.0 + 2.5)
                else:
                    desf.append((np.argmax(v) - cero) * paso_ms + paso_ms / 2.0)
            else:
                flojos.append("%s en %.3f s (sobresale %.1f dB; hacen falta %.0f)" % (tipo, t, (v.max() - fondo) if len(v) else 0.0, umbral))
            largo = 0.3 if tipo in ("giro", "golpe") else 0.07
            smr.append(nivel(fx_b, t + ret - 0.01, t + ret + largo) - nivel(mu_b, t + ret - 0.01, t + ret + largo))
        d = np.array(desf) if desf else np.array([0.0])
        print("  %-6s %3d   %3d/%-3d       %+6.1f / %5.1f              %+6.1f / %+6.1f                              %d"
              % (tipo, len(ts), ok, len(ts), d.mean(), np.abs(d).max(), min(smr), float(np.median(smr)), sum(1 for s in smr if s < 0.0)))
        if ok < len(ts):
            fallos.append("%s sin energía clara: %d de %d" % (tipo, len(ts) - ok, len(ts)))

    for f in flojos:
        print("  sin energía clara: " + f)

    def tramos(ini, fin):
        out, ab = [], None
        for e in ev:
            if e[1] == ini:
                if ab is not None:
                    out.append((ab[0], e[0], ab[2] if len(ab) > 2 else None))
                ab = e
            elif e[1] == fin and ab is not None:
                out.append((ab[0], e[0], ab[2] if len(ab) > 2 else None))
                ab = None
        if ab is not None:
            out.append((ab[0], dura, ab[2] if len(ab) > 2 else None))
        return [(float(a), float(b), v) for (a, b, v) in out if b > a]

    print("\ntramos: nivel dentro (dB)")
    for (a, b, v) in tramos("desliza_ini", "desliza_fin"):
        d = nivel(fx, a + 0.05, b)
        print("  deslizar %.2f-%.2f s: %.1f dB en efectos" % (a, b, d))
        if d < -50.0:
            fallos.append("deslizar sin sonido en %.2f" % a)
    for (a, b, v) in tramos("aire_ini", "aire_fin"):
        print("  aire %.2f-%.2f s (%.2f s): empieza a %.1f dB y acaba a %.1f dB en efectos (tiene que crecer)"
              % (a, b, b - a, nivel(fx, a + 0.05, a + 0.25), nivel(fx, max(b - 0.2, a), b)))
    for (a, b, v) in tramos("ambiente_ini", "ambiente_fin"):
        d = nivel(am, a + 0.5, b - 0.5)
        print("  ambiente %-7s %.2f-%.2f s: %.1f dB (música en ese tramo: %.1f dB)" % (v, a, b, d, nivel(mu, a + 0.5, b - 0.5)))
        if d < -60.0:
            fallos.append("ambiente %s sin sonido" % v)
    xm = x.mean(1)
    for (a, b, v) in tramos("silencio_ini", "silencio_fin"):
        print("  silencio %.2f-%.2f s: mezcla a %.1f dB dentro, %.1f dB en el segundo anterior, %.1f dB en el siguiente; música dentro %.1f dB"
              % (a, b, nivel(xm, a + 0.3, b - 0.1), nivel(xm, a - 1.0, a), nivel(xm, b, b + 1.0), nivel(mu, a + 0.3, b - 0.1)))
    seg = int(dura)
    print("\nnivel por segundo (dB): mezcla / música / efectos / ambiente")
    for nombre, s in (("mezcla ", xm), ("música ", mu), ("efectos", fx), ("ambient", am)):
        print("  " + nombre + " " + " ".join("%4.0f" % nivel(s, i, i + 1) for i in range(seg)))
    print("\n" + ("FALLOS: " + "; ".join(fallos) if fallos else "Todo lo medible está en su sitio."))
    sys.exit(1 if fallos else 0)


if __name__ == "__main__":
    main()
