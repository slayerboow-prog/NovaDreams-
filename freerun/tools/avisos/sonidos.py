#!/usr/bin/env python3
"""Sonidos de los avisos de Project Freerun, sintetizados desde cero (sin muestras de terceros).
   python3 sonidos.py <carpeta de salida>      (necesita numpy y ffmpeg)"""
import numpy as np, subprocess, sys, os, wave
SR = 44100; OUT = sys.argv[1]; R = np.random.default_rng(7)
def T(d): return np.arange(int(SR * d)) / SR
def env(t, a, d): return np.clip(t / max(a, 1e-4), 0, 1) * np.exp(-np.maximum(t - a, 0) / d)
def filtra(x, lo, hi):
    F = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(F / (1 + (np.maximum(f, 1) / hi) ** 4) * (1 - 1 / (1 + (f / max(lo, 1)) ** 4)), len(x))
def campana(f, d, a=.003, br=1.):       # metal afinado: parciales no armónicos
    t = T(d * 3); s = 0
    for k, g, v in ((1, 1, 1), (2.0, .45 * br, .7), (3.01, .28 * br, .5), (4.2, .16 * br, .32), (6.8, .09 * br, .18)):
        s = s + g * np.sin(2 * np.pi * f * k * t + k) * env(t, a, d * v)
    return s
def cuerdas(fs, d, a, r):               # acorde ancho: sierras desafinadas y filtradas
    t = T(d); s = 0
    for f in fs:
        for de in (-.0035, .0, .004): 
            ph = f * (1 + de) * t + R.random(); s = s + (2 * (ph % 1) - 1)
    return filtra(s / len(fs) / 3, 60, 3200) * np.clip(t / a, 0, 1) * np.clip((d - t) / r, 0, 1) ** 1.5
def golpe(f=52, d=.42, g=1.):            # impacto grave con chasquido
    t = T(1.4); fr = f * (1 + 2.2 * np.exp(-t / .03))
    s = np.sin(2 * np.pi * np.cumsum(fr) / SR) * env(t, .002, d)
    return g * np.tanh(1.8 * s) + .5 * g * filtra(R.normal(size=len(t)), 900, 6000) * env(t, .001, .035)
def soplo(d, lo, hi, pico=.75):          # aire que sube
    t = T(d); n = R.normal(size=len(t)); s = 0
    for k in range(6):
        c = lo * (hi / lo) ** (k / 5); s = s + filtra(n, c * .75, c * 1.3) * np.exp(-((t / d - pico * k / 5) / .16) ** 2)
    return s * .8
def pon(b, x, t0, g=1., pan=0.):
    i = int(t0 * SR); n = min(len(x), b.shape[0] - i)
    if n > 0: b[i:i + n, 0] += x[:n] * g * np.sqrt(.5 * (1 - pan)) * 1.414; b[i:i + n, 1] += x[:n] * g * np.sqrt(.5 * (1 + pan)) * 1.414
def sala(b, mez, d=1.3):
    n = int(SR * d); t = np.arange(n) / SR; o = b.copy()
    for c in (0, 1):
        ir = filtra(R.normal(size=n), 250, 5200) * np.exp(-t / (d / 5)); ir /= np.sqrt((ir ** 2).sum()); N = len(b) + n
        o[:, c] += mez * np.fft.irfft(np.fft.rfft(b[:, c], N) * np.fft.rfft(ir, N), N)[:len(b)]
    return o
def guarda(n, b, pico=.82, mez=.25):
    b = sala(b, mez); b = np.tanh(b / np.abs(b).max() * 1.25); b = b / np.abs(b).max() * pico
    m = int(.05 * SR); b[-m:] *= np.linspace(1, 0, m)[:, None]
    w = wave.open('/tmp/_a.wav', 'wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((b * 32767).astype('<i2').tobytes()); w.close()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', '/tmp/_a.wav', '-c:a', 'libvorbis', '-q:a', '3', os.path.join(OUT, n + '.ogg')], check=True); os.remove('/tmp/_a.wav')
def B(d): return np.zeros((int(SR * d), 2))
def no(n): return 440 * 2 ** ((n - 69) / 12)
b = B(.55); pon(b, soplo(.16, 900, 5000), 0, .12); pon(b, campana(no(86), .07), .05, .5, -.2); pon(b, campana(no(93), .09), .11, .42, .25); guarda('toast', b, .5, .15)
b = B(.7); pon(b, golpe(80, .1, .5), 0); pon(b, campana(no(58), .12, br=.5), 0, .6); pon(b, campana(no(57), .16, br=.5), .13, .6); guarda('alerta', b, .55, .12)
b = B(1.3); pon(b, soplo(.3, 500, 6000), 0, .2, -.5); pon(b, golpe(70, .16, .5), .22)
for k, n in enumerate((74, 81, 86)): pon(b, campana(no(n), .16), .24 + k * .07, .42, -.3 + .3 * k)
guarda('objetivo', b, .62, .22)
b = B(4.2); pon(b, soplo(.75, 200, 7000, .9), 0, .4); pon(b, golpe(46, .5, 1.1), .78); pon(b, cuerdas([no(n) for n in (38, 50, 57, 62, 66, 69)], 2.9, .03, 1.9), .78, .95)
for k, n in enumerate((74, 78, 81, 86)): pon(b, campana(no(n), .34), .80 + k * .11, .30, -.5 + .33 * k)
pon(b, soplo(.6, 2500, 9000), 1.35, .16, .4); guarda('mision', b, .85, .4)
b = B(3.4); pon(b, soplo(.62, 400, 9000, .95), 0, .34, -.4)
for k, n in enumerate((73, 76, 80, 85, 88, 92)): pon(b, campana(no(n), .28 + .03 * k), .62 + k * .055, .36, -.6 + .24 * k)
pon(b, golpe(55, .3, .8), .62); pon(b, cuerdas([no(n) for n in (49, 56, 61, 64, 68)], 2.2, .2, 1.5), .66, .5); guarda('logro', b, .8, .42)
b = B(3.0); 
for k in range(3): pon(b, soplo(.2, 700 + 500 * k, 6000), k * .13, .22, -.6 + .6 * k)
for k in range(2): pon(b, golpe(58, .16, .85), .42 + k * .16)
pon(b, golpe(44, .42, 1.15), .78); pon(b, cuerdas([no(n) for n in (40, 47, 52, 59, 64)], 1.7, .015, 1.2), .78, .9)
for k, n in enumerate((76, 83, 88)): pon(b, campana(no(n), .22), .80 + k * .08, .3, -.3 + .3 * k)
guarda('desafio', b, .85, .28)
b = B(4.0); t = T(1.25); f = no(45) * 2 ** (t / 1.25 * 2); pon(b, filtra(2 * ((np.cumsum(f) / SR) % 1) - 1, 80, 2600) * (t / 1.25) ** 2 * .8, 0, .45); pon(b, soplo(1.25, 200, 9000, .97), 0, .35)
pon(b, golpe(42, .6, 1.25), 1.25); pon(b, cuerdas([no(n) for n in (43, 50, 55, 59, 62, 67)], 2.5, .02, 1.8), 1.25, 1.)
for k, n in enumerate((79, 83, 86, 91, 95)): pon(b, campana(no(n), .32), 1.27 + k * .07, .3, -.6 + .3 * k)
guarda('nivel', b, .88, .4)
b = B(.32); pon(b, campana(no(91), .05), 0, .5); pon(b, campana(no(98), .06), .03, .4); guarda('premio', b, .42, .12)
b = B(.06); pon(b, campana(no(96), .008, .001), 0, .5); guarda('cuenta', b, .22, 0)
