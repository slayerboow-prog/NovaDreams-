"""Utilidades comunes del sonido del tráiler: leer/guardar audio (ffmpeg), filtros por FFT, reverb y medidas.
Solo usa numpy y el programa ffmpeg."""
import json
import re
import subprocess
import wave

import numpy as np

SR = 48000


def db(x):
    return 20.0 * np.log10(np.maximum(np.abs(x), 1e-9))


def lin(d):
    return 10.0 ** (np.asarray(d, dtype=np.float64) / 20.0)


def lee(ruta, canales=1, sr=SR):
    """Lee cualquier audio con ffmpeg. Devuelve float32: (n,) si canales=1, (n, 2) si canales=2."""
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", str(ruta), "-f", "f32le", "-ac", str(canales), "-ar", str(sr), "-"],
                       capture_output=True)
    if r.returncode != 0:
        raise RuntimeError("ffmpeg no pudo leer %s: %s" % (ruta, r.stderr.decode(errors="replace")[:200]))
    a = np.frombuffer(r.stdout, dtype=np.float32).copy()
    return a.reshape(-1, canales) if canales > 1 else a


def guarda_wav(ruta, x, sr=SR):
    """Guarda WAV de 16 bits. x: (n,) o (n, canales), en -1..1."""
    x = np.asarray(x, dtype=np.float32)
    ch = 1 if x.ndim == 1 else x.shape[1]
    d = (np.clip(x, -1.0, 1.0) * 32767.0).round().astype("<i2")
    with wave.open(str(ruta), "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(d.tobytes())


def _nfft(n):
    return 1 << int(np.ceil(np.log2(max(n, 2))))


def fft_filtro(x, curva, sr=SR):
    """Filtro de fase cero: multiplica el espectro por curva(f). Vale para mono o estéreo."""
    x = np.asarray(x, dtype=np.float32)
    n = x.shape[0]
    m = _nfft(n)
    g = curva(np.fft.rfftfreq(m, 1.0 / sr)).astype(np.float32)
    if x.ndim == 1:
        return np.fft.irfft(np.fft.rfft(x, m) * g, m)[:n].astype(np.float32)
    return np.stack([np.fft.irfft(np.fft.rfft(x[:, c], m) * g, m)[:n] for c in range(x.shape[1])], 1).astype(np.float32)


def pasa_bajo(x, fc, orden=2):
    return fft_filtro(x, lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * orden)))


def pasa_alto(x, fc, orden=2):
    return fft_filtro(x, lambda f: 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * orden)))


def pasa_banda(x, f1, f2, orden=2):
    return fft_filtro(x, lambda f: 1.0 / np.sqrt((1.0 + (f1 / np.maximum(f, 1e-3)) ** (2 * orden)) * (1.0 + (f / f2) ** (2 * orden))))


def media_movil(x, n):
    """Media móvil centrada de n muestras (misma longitud)."""
    n = max(int(n), 1)
    c = np.cumsum(np.concatenate([[0.0], np.asarray(x, dtype=np.float64)]))
    a = n // 2
    i = np.arange(len(x))
    hi = np.minimum(i + (n - a), len(x))
    lo = np.maximum(i - a, 0)
    return ((c[hi] - c[lo]) / (hi - lo)).astype(np.float32)


def envolvente(x, ms=50.0, sr=SR):
    """Nivel eficaz (RMS) suavizado, por muestra. x mono o estéreo."""
    p = x.astype(np.float64) ** 2
    if p.ndim > 1:
        p = p.mean(1)
    return np.sqrt(media_movil(p, sr * ms / 1000.0))


def ir_reverb(seg, rt60, semilla, corte=6000.0, sr=SR):
    """Respuesta de sala inventada: ruido que se apaga (los agudos, antes). Estéreo."""
    rn = np.random.default_rng(semilla)
    n = int(seg * sr)
    t = np.arange(n) / sr
    ir = np.zeros((n, 2), dtype=np.float32)
    for c in range(2):
        grave = pasa_bajo(rn.standard_normal(n).astype(np.float32), 900.0, 1) * np.exp(-6.91 * t / rt60)
        agudo = pasa_banda(rn.standard_normal(n).astype(np.float32), 900.0, corte, 1) * np.exp(-6.91 * t / (rt60 * 0.55))
        ir[:, c] = grave * 1.6 + agudo
    pre = int(0.018 * sr)
    ir[:pre] = 0.0
    ir[pre:pre + 240] *= np.linspace(0.0, 1.0, 240)[:, None]
    f = np.fft.rfftfreq(n, 1.0 / sr)                       # ganancia media 1 entre 300 y 3000 Hz
    H = np.abs(np.fft.rfft(ir, axis=0)) ** 2
    ir /= np.sqrt(H[(f > 300.0) & (f < 3000.0)].mean())
    return ir


def convoluciona(x, ir):
    """Convolución estéreo por FFT. Devuelve la misma longitud que x (la cola que no cabe se pierde)."""
    n = x.shape[0]
    m = _nfft(n + ir.shape[0])
    out = np.empty_like(x)
    for c in range(x.shape[1]):
        out[:, c] = np.fft.irfft(np.fft.rfft(x[:, c], m) * np.fft.rfft(ir[:, c], m), m)[:n]
    return out


def pon(bus, y, t0, g=1.0, pan=0.0, sr=SR):
    """Suma el sonido y (mono o estéreo) en el bus estéreo a partir del segundo t0. pan: -1 izquierda … 1 derecha."""
    i = int(round(t0 * sr))
    n = y.shape[0]
    if i < 0:
        y = y[-i:]
        n += i
        i = 0
    n = min(n, bus.shape[0] - i)
    if n <= 0:
        return
    if y.ndim == 1:
        a = (pan + 1.0) * np.pi / 4.0
        bus[i:i + n, 0] += y[:n] * (g * np.cos(a) * 1.41421356)
        bus[i:i + n, 1] += y[:n] * (g * np.sin(a) * 1.41421356)
    else:
        bus[i:i + n] += y[:n] * g


def fundidos(y, ent=0.003, sal=0.02, sr=SR):
    y = y.copy()
    a = min(int(ent * sr), len(y) // 2)
    b = min(int(sal * sr), len(y) // 2)
    if a > 1:
        y[:a] *= np.linspace(0.0, 1.0, a) if y.ndim == 1 else np.linspace(0.0, 1.0, a)[:, None]
    if b > 1:
        y[-b:] *= np.linspace(1.0, 0.0, b) if y.ndim == 1 else np.linspace(1.0, 0.0, b)[:, None]
    return y


def cambia_tono(y, factor):
    """Sube (>1) o baja (<1) el tono volviendo a muestrear; cambia también la duración. Para variaciones pequeñas."""
    if abs(factor - 1.0) < 1e-4:
        return y
    n = int(len(y) / factor)
    return np.interp(np.arange(n) * factor, np.arange(len(y)), y).astype(np.float32)


def min_deslizante(g, w):
    """Mínimo de cada ventana [i, i+w) (lo que queda fuera cuenta como 1)."""
    n = len(g)
    m = (n + w - 1) // w * w
    a = np.ones(m + w, dtype=g.dtype)
    a[:n] = g
    b = a.reshape(-1, w)
    pref = np.minimum.accumulate(b, 1).reshape(-1)
    suf = np.minimum.accumulate(b[:, ::-1], 1)[:, ::-1].reshape(-1)
    return np.minimum(suf[:n], pref[w - 1:w - 1 + n])


def mide(ruta):
    """Sonoridad con ffmpeg (EBU R128): integrada (LUFS), rango (LU), pico real (dBTP) y pico de muestra (dBFS)."""
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(ruta), "-af", "ebur128=peak=true+sample", "-f", "null", "-"],
                       capture_output=True)
    t = r.stderr.decode(errors="replace")
    t = t[t.rfind("Summary:"):]

    def num(patron):
        m = re.search(patron, t, flags=re.S)
        return float(m.group(1)) if m else float("nan")
    return {"lufs": num(r"I:\s+(-?[\d.]+) LUFS"), "lra": num(r"LRA:\s+(-?[\d.]+) LU"),
            "pico_real": num(r"True peak:.*?Peak:\s+(-?[\d.]+) dBFS"), "pico": num(r"Sample peak:.*?Peak:\s+(-?[\d.]+) dBFS")}


def lee_json(ruta):
    """JSON con comentarios // al final de línea permitidos."""
    with open(ruta, encoding="utf-8") as f:
        t = f.read()
    t = re.sub(r"(?m)(^|[\s,\[{])//[^\n]*", r"\1", t)
    return json.loads(t)
