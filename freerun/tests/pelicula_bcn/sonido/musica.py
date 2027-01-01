"""Música original del tráiler de PROJECT FREERUN, calculada entera aquí (sin muestras ni programas de terceros).
Re menor, 120 pulsos por minuto: introducción → subida → pico → golpe final.

Uso:  python3 musica.py [salida.ogg|wav] [ritmo.json]
      (sin argumentos escribe audio/musica_trailer.ogg y audio/ritmo.json)

Desde mezcla.py se llama a genera(antes, pico) para encajarla con los tiempos del montaje.
Al ser una obra propia hecha con fórmulas, no tiene licencia de terceros.
"""
import json
import os
import subprocess
import sys

import numpy as np

from sonido_util import (SR, convoluciona, fft_filtro, fundidos, guarda_wav, ir_reverb, lin, pasa_alto, pasa_bajo, pasa_banda, pon)

AQUI = os.path.dirname(os.path.abspath(__file__))
PULSO_REF = 120.0
# Acordes: [nota del bajo, tres notas del acorde] en números MIDI
AC = {"Dm": [38, [62, 65, 69]], "Bb": [34, [62, 65, 70]], "F": [41, [60, 65, 69]], "C": [36, [60, 64, 67]],
      "Gm": [43, [62, 67, 70]], "A": [33, [61, 64, 69]]}
TERCERA = {"Dm": 3, "Bb": 4, "F": 4, "C": 4, "Gm": 3, "A": 4}      # semitonos de la tercera sobre el bajo
RUEDA = ["Dm", "Bb", "F", "C"]
CIERRE = ["Dm", "Bb", "Gm", "A"]
# Melodía del pico: por compás, [tiempo, duración, nota]
MELO = {"Dm": [[0, 1, 69], [1, 1, 74], [2, 2, 77]], "Bb": [[0, 1, 77], [1, 1, 74], [2, 2, 70]],
        "F": [[0, 1, 69], [1, 1, 72], [2, 2, 77]], "C": [[0, 1, 76], [1, 1, 79], [2, 2, 84]]}
MELO_CIERRE = [[[0, 1, 74], [1, 1, 77], [2, 2, 81]], [[0, 3, 82], [3, 1, 81]], [[0, 2, 79], [2, 2, 82]], [[0, 1, 81], [1, 1, 85], [2, 2, 88]]]
OSTINATO = [0, 0, 7, 0, "T", 0, 7, 0, 12, 0, 7, 0, "T", 7, 12, 7]


def hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def plan(antes=40.0, pico=24.0):
    """Reparte compases para que el pico caiga justo a `antes` segundos del inicio y el golpe final lo más cerca
    posible de `pico` segundos después (siempre sobre un compás). Devuelve tempo, compases y tiempos."""
    mejor = None
    ref = antes / (240.0 / PULSO_REF)
    for n_antes in range(max(4, int(ref) - 2), int(ref) + 4):
        pulso = antes / (4.0 * n_antes)
        bpm = 60.0 / pulso
        if not 106.0 <= bpm <= 134.0:
            continue
        n_pico = max(4, int(round(pico / (4.0 * pulso))))
        err = abs(n_pico * 4.0 * pulso - pico)
        nota = (round(err, 3), abs(bpm - PULSO_REF))
        if mejor is None or nota < mejor[0]:
            mejor = (nota, n_antes, n_pico, pulso)
    if mejor is None:
        raise ValueError("No hay tempo razonable para %.2f s antes del pico" % antes)
    _, n_antes, n_pico, pulso = mejor
    n_intro = max(2, int(round(n_antes * 0.4 / 2.0)) * 2)
    return {"bpm": 60.0 / pulso, "pulso": pulso, "compas": 4.0 * pulso, "n_intro": n_intro, "n_subida": n_antes - n_intro,
            "n_pico": n_pico, "t_subida": n_intro * 4.0 * pulso, "t_pico": antes, "t_final": antes + n_pico * 4.0 * pulso}


# ------------------------------------------------------------------ osciladores

_TAB = {}


def tabla(k_max, caida, impar=False):
    """Un ciclo de onda con k_max armónicos (amplitud 1/k^caida): sin frecuencias por encima del límite."""
    clave = (k_max, caida, impar)
    if clave not in _TAB:
        n = 2048
        ph = np.arange(n) / n
        y = np.zeros(n)
        for k in range(1, k_max + 1):
            if impar and k % 2 == 0:
                continue
            y += np.sin(2 * np.pi * k * ph) / k ** caida
        y /= np.abs(y).max()
        _TAB[clave] = np.append(y, y[0]).astype(np.float32)
    return _TAB[clave]


def osc(tab, fase):
    """Lee la tabla con la fase en ciclos."""
    p = (fase % 1.0) * (len(tab) - 1)
    i = p.astype(np.int32)
    fr = (p - i).astype(np.float32)
    return tab[i] * (1.0 - fr) + tab[i + 1] * fr


def sierra(f, n, rn, k_tope=40, caida=1.0, voces=(0.0,), vibra=None):
    """Onda de sierra limitada en banda, con varias voces desafinadas (en centésimas de semitono)."""
    t = np.arange(n) / SR
    tab = tabla(max(1, min(k_tope, int(19000.0 / f))), caida)
    y = np.zeros(n, dtype=np.float32)
    for c in voces:
        ff = f * 2.0 ** (c / 1200.0)
        fase = ff * t + rn.random()
        if vibra is not None:
            fase = fase + ff * vibra
        y += osc(tab, fase)
    return y / len(voces)


def env(n, ataque, suelta):
    e = np.ones(n, dtype=np.float32)
    a = min(int(ataque * SR), n)
    s = min(int(suelta * SR), n)
    if a > 1:
        e[:a] = np.linspace(0.0, 1.0, a)
    if s > 1:
        e[-s:] *= np.linspace(1.0, 0.0, s)
    return e


class Banda:
    """Todos los instrumentos. Cada nota se calcula una vez y se guarda."""

    def __init__(self, semilla=7):
        self.rn = np.random.default_rng(semilla)
        self.c = {}

    def ruido(self, n):
        return self.rn.standard_normal(n).astype(np.float32)

    def memo(self, clave, f):
        if clave not in self.c:
            self.c[clave] = f()
        return self.c[clave]

    # --- cuerda corta (ostinato)
    def cuerda(self, m, dur=0.17):
        def f():
            n = int(dur * SR)
            t = np.arange(n) / SR
            bri = sierra(hz(m), n, self.rn, 28, 1.05, (-8.0, 0.0, 7.0))
            osc_ = sierra(hz(m), n, self.rn, 6, 1.5, (-5.0, 6.0))
            a = np.exp(-t / 0.045)
            y = (bri * a + osc_ * (1.0 - a)) * np.exp(-t / 0.085) * env(n, 0.005, 0.03)
            y += pasa_banda(self.ruido(n), 1500.0, 6000.0, 1) * np.exp(-t / 0.012) * 0.12
            return y.astype(np.float32)
        return self.memo(("cu", m, dur), f)

    # --- bajo
    def bajo(self, m, dur):
        def f():
            n = int(dur * SR)
            t = np.arange(n) / SR
            bri = sierra(hz(m), n, self.rn, 24, 1.0, (-4.0, 4.0))
            osc_ = sierra(hz(m), n, self.rn, 4, 1.4)
            a = np.exp(-t / 0.07)
            y = (bri * a * 0.8 + osc_ * (1.0 - 0.5 * a)) * 0.7 + np.sin(2 * np.pi * hz(m) * t) * 0.6
            y = np.tanh(y * 1.6) * np.exp(-t / 0.4) * env(n, 0.004, 0.02)
            return y.astype(np.float32)
        return self.memo(("ba", m, round(dur, 4)), f)

    # --- colchón de acordes (estéreo)
    def colchon(self, notas, dur, brillo):
        n = int(dur * SR)
        y = np.zeros((n, 2), dtype=np.float32)
        for m in notas:
            for c in range(2):
                des = tuple(self.rn.uniform(-10.0, 10.0, 3))
                y[:, c] += sierra(hz(m), n, self.rn, 14, 1.25, des) * brillo + sierra(hz(m), n, self.rn, 4, 1.7, des) * (1.0 - brillo)
        t = np.arange(n) / SR
        y[:, 0] += np.sin(2 * np.pi * hz(notas[0] - 12) * t) * 0.5
        y[:, 1] += np.sin(2 * np.pi * hz(notas[0] - 12) * t + 0.6) * 0.5
        return y / len(notas)

    # --- metal grave que ruge (estéreo)
    def rugido(self, m, dur=3.5, cae=1.1):
        def f():
            n = int(dur * SR)
            t = np.arange(n) / SR
            y = np.zeros((n, 2), dtype=np.float32)
            for c in range(2):
                for mm, g in ((m, 1.0), (m + 12, 0.7), (m + 19, 0.35)):
                    des = tuple(self.rn.uniform(-16.0, 16.0, 4))
                    bri = sierra(hz(mm), n, self.rn, 40, 0.95, des)
                    osc_ = sierra(hz(mm), n, self.rn, 8, 1.3, des)
                    a = np.exp(-t / (cae * 0.6))
                    y[:, c] += (bri * a + osc_ * (1.0 - a)) * g
            e = np.minimum(t / 0.025, 1.0) * np.exp(-t / cae) * env(n, 0.0, 0.3)
            return (np.tanh(y * 1.8) * e[:, None]).astype(np.float32)
        return self.memo(("ru", m, dur, cae), f)

    # --- voz principal
    def voz(self, m, dur):
        def f():
            n = int((dur + 0.12) * SR)
            t = np.arange(n) / SR
            vib = 0.0015 * np.clip((t - 0.15) / 0.2, 0.0, 1.0) * np.sin(2 * np.pi * 5.6 * t) / (2 * np.pi * 5.6) * 2 * np.pi
            y = sierra(hz(m), n, self.rn, 22, 1.1, (-9.0, 0.0, 8.0), vib)
            y += sierra(hz(m - 12), n, self.rn, 16, 1.2, (-6.0, 6.0), vib) * 0.55
            y = pasa_bajo(y, 5200.0, 1)
            return (y * env(n, 0.03, 0.14)).astype(np.float32)
        return self.memo(("vo", m, round(dur, 4)), f)

    # --- nota de cristal de la introducción
    def cristal(self, m):
        def f():
            n = int(2.2 * SR)
            t = np.arange(n) / SR
            y = np.zeros(n)
            for par, g, tau in ((1.0, 1.0, 0.7), (2.0, 0.45, 0.4), (3.01, 0.22, 0.25), (4.2, 0.12, 0.15)):
                y += np.sin(2 * np.pi * hz(m) * par * t) * g * np.exp(-t / tau)
            return (y * np.minimum(t / 0.003, 1.0) * env(n, 0.0, 0.2)).astype(np.float32)
        return self.memo(("cr", m), f)

    # --- percusión
    def bombo(self):
        def f():
            n = int(0.4 * SR)
            t = np.arange(n) / SR
            fr = 47.0 + 135.0 * np.exp(-t / 0.026)
            y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / 0.15)
            y += pasa_alto(self.ruido(n), 2500.0, 1) * np.exp(-t / 0.004) * 0.22
            return (np.tanh(y * 2.4) / np.tanh(2.4) * env(n, 0.0, 0.05)).astype(np.float32)
        return self.memo("bombo", f)

    def tambor(self):
        """Tambor grande de película."""
        def f():
            n = int(1.4 * SR)
            t = np.arange(n) / SR
            fr = 56.0 + 62.0 * np.exp(-t / 0.05)
            y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / 0.33)
            y += pasa_bajo(self.ruido(n), 260.0, 2) * np.exp(-t / 0.11) * 1.6
            y += pasa_banda(self.ruido(n), 900.0, 3200.0, 1) * np.exp(-t / 0.012) * 0.35
            return (np.tanh(y * 1.5) * env(n, 0.0, 0.2)).astype(np.float32)
        return self.memo("tambor", f)

    def trueno(self, dur=5.0):
        """Golpe grave largo: el impacto de película."""
        def f():
            n = int(dur * SR)
            t = np.arange(n) / SR
            fr = 33.0 + 46.0 * np.exp(-t / 0.11)
            y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / 1.0)
            y += pasa_bajo(self.ruido(n), 170.0, 2) * np.exp(-t / 0.45) * 2.2
            y += pasa_banda(self.ruido(n), 250.0, 4200.0, 1) * np.exp(-t / 0.05) * 0.5
            return (np.tanh(y * 1.3) * env(n, 0.0, 0.5)).astype(np.float32)
        return self.memo(("trueno", dur), f)

    def caja(self, v):
        def f():
            n = int(0.36 * SR)
            t = np.arange(n) / SR
            y = pasa_banda(self.ruido(n), 320.0, 9000.0, 1) * np.exp(-t / 0.085)
            y += np.sin(2 * np.pi * (165.0 + 40.0 * np.exp(-t / 0.02)) * t) * np.exp(-t / 0.05) * 0.8
            return (np.tanh(y * 1.4) * env(n, 0.0, 0.05)).astype(np.float32)
        return self.memo(("caja", v), f)

    def palmada(self):
        def f():
            n = int(0.3 * SR)
            t = np.arange(n) / SR
            r = pasa_banda(self.ruido(n), 900.0, 3800.0, 2)
            e = np.zeros(n)
            for d in (0.0, 0.011, 0.023):
                e += np.where(t >= d, np.exp(-(t - d) / 0.008), 0.0)
            e += np.where(t >= 0.034, np.exp(-(t - 0.034) / 0.09), 0.0)
            return (r * e * 0.6).astype(np.float32)
        return self.memo("palmada", f)

    def plato(self, v, abierto=False):
        def f():
            n = int((0.22 if abierto else 0.07) * SR)
            t = np.arange(n) / SR
            y = pasa_alto(self.ruido(n), 7000.0, 2) * np.exp(-t / (0.07 if abierto else 0.02))
            return (y * env(n, 0.0, 0.01)).astype(np.float32)
        return self.memo(("plato", v, abierto), f)

    def platillo(self, dur=3.2):
        def f():
            n = int(dur * SR)
            t = np.arange(n) / SR
            y = pasa_alto(self.ruido(n), 2600.0, 1) * (0.7 * np.exp(-t / 0.9) + 0.3 * np.exp(-t / 0.12))
            for fr in (3120.0, 4270.0, 5630.0, 7410.0):
                y += np.sin(2 * np.pi * fr * t + self.rn.random() * 6.28) * np.exp(-t / 0.6) * 0.05
            return (y * np.minimum(t / 0.002, 1.0) * env(n, 0.0, 0.6)).astype(np.float32)
        return self.memo(("platillo", dur), f)

    def timbal(self, f0):
        def f():
            n = int(0.5 * SR)
            t = np.arange(n) / SR
            fr = f0 * (1.0 + 0.6 * np.exp(-t / 0.035))
            y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t / 0.17)
            y += pasa_bajo(self.ruido(n), 900.0, 1) * np.exp(-t / 0.02) * 0.5
            return (np.tanh(y * 1.5) * env(n, 0.0, 0.08)).astype(np.float32)
        return self.memo(("timbal", f0), f)

    def subida(self, dur):
        """Ruido que va subiendo de tono y de volumen (estéreo)."""
        n = int(dur * SR)
        t = np.arange(n) / SR
        u = t / dur
        y = np.zeros((n, 2), dtype=np.float32)
        for c in range(2):
            r = self.ruido(n)
            for (f1, f2, centro) in ((250.0, 700.0, 0.25), (700.0, 2000.0, 0.5), (2000.0, 5500.0, 0.75), (5500.0, 14000.0, 1.0)):
                y[:, c] += pasa_banda(r, f1, f2, 2) * np.exp(-((u - centro) / 0.33) ** 2) * (0.5 + centro)
            fase = np.cumsum(110.0 * 2.0 ** (u * 3.0)) / SR
            y[:, c] += np.sin(2 * np.pi * fase + c) * 0.18 * (0.6 + 0.4 * np.sin(2 * np.pi * (3.0 + 9.0 * u) * t))
        return y * (u ** 1.8)[:, None]


# ------------------------------------------------------------------ la pieza

def genera(antes=40.0, pico=24.0, cola=8.0, semilla=7, pistas=False):
    """Calcula la música. El segundo 0 es su primera nota; el pico cae en `antes`; el golpe final, `pico` s después.
    Devuelve (audio estéreo float32, info con tempo, pulsos y secciones). Con pistas=True añade info["pistas"]."""
    p = plan(antes, pico)
    pulso, compas = p["pulso"], p["compas"]
    t_sub, t_pic, t_fin = p["t_subida"], p["t_pico"], p["t_final"]
    n_i, n_s, n_p = p["n_intro"], p["n_subida"], p["n_pico"]
    total = t_fin + cola
    N = int(total * SR)
    b = Banda(semilla)
    nombres = ["bombo", "caja", "platos", "tambor", "bajo", "cuerda", "colchon", "rugido", "voz", "cristal", "efecto"]
    P = {k: np.zeros((N, 2), dtype=np.float32) for k in nombres}
    rev_c = np.zeros((N, 2), dtype=np.float32)       # envío a la sala corta
    rev_l = np.zeros((N, 2), dtype=np.float32)       # envío a la sala larga
    bombos = []                                       # tiempos de bombo, para que el colchón «respire»
    dieciseis = pulso / 4.0

    def acorde_antes(c):                              # compás contado desde el inicio (intro + subida): acorde cada 2 compases
        hueco = c // 2
        if hueco == (n_i + n_s - 1) // 2 and n_s >= 4:
            return "A"                                # la subida acaba en la dominante: pide resolver en el pico
        return RUEDA[hueco % 4]

    n_cierre = min(4, n_p)

    def acorde_pico(c):
        if c >= n_p - n_cierre:
            return CIERRE[c - (n_p - n_cierre) + (4 - n_cierre)]
        return RUEDA[c % 4]

    def ostinato(nombre, paso, t, vel):
        o = OSTINATO[paso % 16]
        m = AC[nombre][0] + 12 + (TERCERA[nombre] if o == "T" else o)
        g = vel * (1.0 if paso % 4 == 0 else 0.72)
        y = b.cuerda(m)
        pan = -0.35 if paso % 2 == 0 else 0.3
        pon(P["cuerda"], y, t, g, pan)
        pon(P["cuerda"], b.cuerda(m + 12), t, g * 0.5, -pan)
        pon(rev_c, y, t, g * 0.35, pan)

    def golpe_bombo(t, g=1.0):
        pon(P["bombo"], b.bombo(), t, g)
        bombos.append((t, g))

    def golpe_caja(t, g=1.0, sala=0.25):
        y = b.caja(int(b.rn.integers(0, 3)))
        pon(P["caja"], y, t, g, 0.05)
        pon(rev_c, y, t, g * sala)

    def golpe_tambor(t, g=1.0):
        y = b.tambor()
        pon(P["tambor"], y, t, g)
        pon(rev_l, y, t, g * 0.3)

    def impacto(t, g=1.0):
        y = b.trueno()
        pon(P["efecto"], y, t, g)
        pon(rev_l, y, t, g * 0.5)

    def platillo(t, g=1.0):
        y = b.platillo()
        pon(P["platos"], y, t, g * 0.8, -0.2)
        pon(P["platos"], b.platillo(2.6), t, g * 0.6, 0.25)
        pon(rev_l, y, t, g * 0.2)

    def al_reves(t_fin_, dur, g):
        y = fundidos(b.platillo(dur)[::-1].copy(), 0.05, 0.01)
        pon(P["platos"], y, t_fin_ - dur, g, 0.1)
        pon(rev_l, y, t_fin_ - dur, g * 0.3)

    # --- colchón de acordes: toda la intro y la subida (cada 2 compases) y el pico (cada compás)
    def pon_colchon(nombre, t, dur, brillo, g):
        y = b.colchon(AC[nombre][1], dur + 0.9, brillo)
        n = y.shape[0]
        e = env(n, min(0.7, dur * 0.4), 0.9)
        y = y * e[:, None]
        pon(P["colchon"], y, t, g)
        pon(rev_l, y, t, g * 0.5)

    for h in range((n_i + n_s + 1) // 2):
        c = h * 2
        u = c / max(n_i + n_s, 1)
        dur = min(2, n_i + n_s - c) * compas
        pon_colchon(acorde_antes(c), c * compas, dur, 0.12 + 0.6 * u * u, 0.32 + 0.68 * u)
    for c in range(n_p):
        pon_colchon(acorde_pico(c), t_pic + c * compas, compas, 0.85, 1.0)

    # --- INTRODUCCIÓN: expectación
    impacto(0.0, 0.4)
    y = b.rugido(26, 6.0, 2.4)
    pon(P["rugido"], y, 0.0, 0.35)
    pon(rev_l, y, 0.0, 0.2)
    for c in range(n_i):
        t0 = c * compas
        nom = acorde_antes(c)
        tri = AC[nom][1]
        if c % 2 == 0:                                # notas de cristal, con eco que rebota de lado a lado
            for (pu, m, g) in ((0.0, tri[2] + 12, 0.9), (1.5, tri[0] + 24, 0.7), (3.0, tri[1] + 24, 0.8), (5.5, tri[2] + 12, 0.6)):
                for eco in range(4):
                    yy = b.cristal(m)
                    tt = t0 + (pu + eco * 0.75) * pulso
                    gg = g * 0.5 ** eco
                    pon(P["cristal"], yy, tt, gg, (-0.5 if eco % 2 == 0 else 0.5))
                    pon(rev_l, yy, tt, gg * 0.6)
        if c >= n_i // 2:                             # latido
            golpe_tambor(t0, 0.42)
            golpe_tambor(t0 + 0.75 * pulso, 0.3)
        if c >= n_i - 2:                              # tic-tac antes de arrancar
            for k in range(8):
                pon(P["platos"], b.plato(k % 4), t0 + k * pulso / 2.0, 0.25 + 0.03 * k + 0.2 * (c - n_i + 2), 0.2)
    ys = b.subida(compas)
    pon(P["efecto"], ys, t_sub - compas, 0.3)
    al_reves(t_sub, min(compas, 2.0), 0.3)

    # --- SUBIDA
    impacto(t_sub, 0.7)
    y = b.rugido(26, 5.0, 1.8)
    pon(P["rugido"], y, t_sub, 0.5)
    pon(rev_l, y, t_sub, 0.25)
    n_redoble = min(4, n_s)
    for c in range(n_s):
        t0 = t_sub + c * compas
        u = c / max(n_s - 1, 1)                       # 0 → 1 a lo largo de la subida
        nom = acorde_antes(n_i + c)
        mitad2 = c >= n_s // 2
        ultimo = c == n_s - 1
        for k in range(16):
            t = t0 + k * dieciseis
            hueco = ultimo and k >= 12                # último pulso: se calla todo menos el redoble y la subida
            uu = u + (k / 16.0) / max(n_s - 1, 1)
            if not hueco:
                if k % 2 == 0:
                    pon(P["bajo"], b.bajo(AC[nom][0], pulso / 2.0), t, 0.55 + 0.45 * uu)
                if mitad2 or k % 2 == 0:
                    ostinato(nom, k, t, 0.28 + 0.62 * uu)
                if k % 4 == 0 and (mitad2 or k % 8 == 0):
                    golpe_bombo(t, 0.75 + 0.25 * uu)
                if k == 0 and (mitad2 or c % 2 == 0):
                    golpe_tambor(t, 0.5 + 0.3 * uu)
            if mitad2 or k % 2 == 0:
                pon(P["platos"], b.plato(k % 4), t, (0.3 + 0.4 * uu) * (1.0 if k % 4 == 0 else 0.6), 0.25)
        if c >= n_s - n_redoble:                      # redoble de caja que se acelera
            r = (c - (n_s - n_redoble)) / n_redoble
            div = 8 if r < 0.5 else 16
            for k in range(div):
                rr = r + (k / div) / n_redoble
                golpe_caja(t0 + k * compas / div, 0.08 + 0.5 * rr ** 1.5, 0.35)
            if ultimo:
                for k in range(16):                   # último medio compás: el doble de rápido
                    golpe_caja(t0 + compas / 2.0 + (k + 0.5) * compas / 32.0, 0.34 + 0.02 * k, 0.3)
                for k, f0 in enumerate((150.0, 125.0, 100.0, 82.0)):
                    pon(P["tambor"], b.timbal(f0), t0 + 3.0 * pulso + k * dieciseis, 0.8, -0.4 + 0.27 * k)
        if c == n_s // 2:
            impacto(t0, 0.6)
    dur_s = n_redoble * compas
    pon(P["efecto"], b.subida(dur_s), t_pic - dur_s, 0.55)
    al_reves(t_pic, min(2.0 * compas, 3.0), 0.6)

    # --- PICO
    cuerpo = n_p - n_cierre
    con_voz = cuerpo // 2 if cuerpo >= 4 else 0       # la melodía entra a mitad del cuerpo
    for c in range(n_p):
        t0 = t_pic + c * compas
        nom = acorde_pico(c)
        fin = c >= cuerpo
        u = (c - cuerpo) / max(n_cierre, 1) if fin else 0.0
        if c % 4 == 0 or fin and c % 2 == 0:
            platillo(t0, 1.0 if c == 0 else 0.7)
        if c == 0 or c == cuerpo or c == con_voz and c > 0:
            impacto(t0, 1.0 if c == 0 else 0.75)
        y = b.rugido(AC[nom][0] - (12 if AC[nom][0] >= 38 else 0), 2.6, 0.9)
        pon(P["rugido"], y, t0, 0.85 if c % 2 == 0 or fin else 0.6)
        pon(rev_l, y, t0, 0.15)
        for k in range(16):
            t = t0 + k * dieciseis
            m = AC[nom][0] + (12 if k in (6, 14) else 0)
            pon(P["bajo"], b.bajo(m, dieciseis * 1.05), t, 1.0 if k % 4 == 0 else 0.78)
            ostinato(nom, k, t, 1.0)
            if k % 4 == 0:
                golpe_bombo(t, 1.0)
            if k == 15 and c % 2 == 1:
                golpe_bombo(t, 0.6)
            if k in (4, 12):
                golpe_caja(t, 1.0, 0.3)
                pon(P["caja"], b.palmada(), t, 0.9, -0.1)
            pon(P["platos"], b.plato(k % 4), t, (1.0, 0.4, 0.7, 0.4)[k % 4], 0.3)
            if k % 4 == 2:
                pon(P["platos"], b.plato(k % 3, True), t, 0.55, -0.3)
            if k == 0:
                golpe_tambor(t, 0.85)
            if c % 4 == 3 and not fin and k >= 12:
                pon(P["tambor"], b.timbal((150.0, 125.0, 100.0, 82.0)[k - 12]), t, 0.8, -0.4 + 0.27 * (k - 12))
            if fin and c >= n_p - 2 and k % 2 == 0 and k not in (4, 12):
                golpe_caja(t, 0.3 + 0.5 * (u + k / 64.0), 0.3)
            if fin and c == n_p - 1 and k % 2 == 1:
                golpe_caja(t, 0.5 + 0.03 * k, 0.3)
        notas = None
        if fin:
            notas = MELO_CIERRE[c - cuerpo + (4 - n_cierre)]
        elif con_voz and c >= con_voz:
            notas = MELO[nom]
        if notas:
            for (pu, du, m) in notas:
                y = b.voz(m, du * pulso)
                pon(P["voz"], y, t0 + pu * pulso, 1.0, -0.12)
                pon(rev_l, y, t0 + pu * pulso, 0.45)
                if fin:                               # en el cierre, doblada una octava arriba
                    y2 = b.voz(m + 12, du * pulso)
                    pon(P["voz"], y2, t0 + pu * pulso, 0.4, 0.2)
    if n_cierre >= 2:
        pon(P["efecto"], b.subida(2 * compas), t_fin - 2 * compas, 0.5)
        al_reves(t_fin, min(compas, 2.0), 0.5)

    # --- GOLPE FINAL
    impacto(t_fin, 1.25)
    golpe_tambor(t_fin, 1.0)
    golpe_bombo(t_fin, 1.0)
    platillo(t_fin, 1.0)
    y = b.rugido(26, max(cola, 3.0), 2.2)
    pon(P["rugido"], y, t_fin, 1.1)
    pon(rev_l, y, t_fin, 0.5)
    y = b.colchon([50, 57, 62], max(cola - 1.0, 2.0), 0.5)
    y = y * (env(y.shape[0], 0.01, max(cola - 2.0, 1.0)) * np.exp(-np.arange(y.shape[0]) / SR / 2.5))[:, None]
    pon(P["colchon"], y, t_fin, 1.3)
    pon(rev_l, y, t_fin, 0.8)

    # --- el colchón, el rugido y el bajo se apartan con cada bombo
    hueco = np.zeros(N, dtype=np.float32)
    k_len = int(0.5 * SR)
    forma = np.exp(-np.arange(k_len) / SR / 0.11).astype(np.float32)
    for (tb, g) in bombos:
        i = int(tb * SR)
        m = min(k_len, N - i)
        if m > 0:
            hueco[i:i + m] = np.maximum(hueco[i:i + m], forma[:m] * g)
    P["colchon"] *= (1.0 - 0.55 * hueco)[:, None]
    P["rugido"] *= (1.0 - 0.5 * hueco)[:, None]
    P["bajo"] *= (1.0 - 0.35 * hueco)[:, None]

    # --- mezcla de la música
    G = {"bombo": 0.36, "caja": 0.62, "platos": 0.17, "tambor": 0.36, "bajo": 0.36, "cuerda": 0.85, "colchon": 0.55,
         "rugido": 1.0, "voz": 0.4, "cristal": 0.13, "efecto": 0.5}
    P["colchon"] = pasa_alto(P["colchon"], 110.0, 1)
    P["cuerda"] = pasa_alto(P["cuerda"], 140.0, 1)
    P["rugido"] = pasa_bajo(pasa_alto(P["rugido"], 45.0, 1), 3800.0, 1)
    x = np.zeros((N, 2), dtype=np.float32)
    for k in nombres:
        P[k] *= G[k]
        x += P[k]
    P["sala_c"] = convoluciona(pasa_alto(rev_c, 300.0, 2), ir_reverb(1.6, 1.1, 11, 7000.0)) * 0.9
    P["sala_l"] = convoluciona(pasa_alto(rev_l, 260.0, 2), ir_reverb(4.5, 3.4, 12, 5000.0)) * 0.28
    x += P["sala_c"] + P["sala_l"]
    x = fft_filtro(x, lambda f: 1.0 / np.sqrt((1.0 + (30.0 / np.maximum(f, 1e-3)) ** 4) * (1.0 + (f / 17500.0) ** 8)))
    x = np.tanh(x * 0.75)                             # satura suave los picos: junta la mezcla
    i0, i1 = int((t_pic - 0.11) * SR), int(t_pic * SR)   # un instante de vacío justo antes del pico: el golpe entra más fuerte
    nf = int(0.02 * SR)
    x[i0:i0 + nf] *= np.linspace(1.0, 0.06, nf)[:, None]
    x[i0 + nf:i1] *= 0.06
    cola_n = int(min(2.5, cola * 0.5) * SR)
    x[-cola_n:] *= np.linspace(1.0, 0.0, cola_n)[:, None] ** 2
    x *= float(lin(-1.0)) / np.abs(x).max()

    pulsos = [round(k * pulso, 4) for k in range(int(round(t_fin / pulso)) + 1)]
    info = {"bpm": round(p["bpm"], 4), "pulso_s": round(pulso, 6), "compas_s": round(compas, 6), "dura_s": round(total, 3),
            "compases": {"intro": n_i, "subida": n_s, "pico": n_p},
            "secciones": [
                {"nombre": "intro", "ini": 0.0, "fin": round(t_sub, 4), "que": "colchón, notas de cristal, latido desde la mitad"},
                {"nombre": "subida", "ini": round(t_sub, 4), "fin": round(t_pic, 4), "que": "bajo y cuerdas que crecen, bombo, redoble"},
                {"nombre": "pico", "ini": round(t_pic, 4), "fin": round(t_fin, 4), "que": "todo: batería, bajo, cuerdas, metal y melodía"},
                {"nombre": "cola", "ini": round(t_fin, 4), "fin": round(total, 4), "que": "golpe final y su resonancia"}],
            "marcas": {"latido": round((n_i // 2) * compas, 4), "subida": round(t_sub, 4),
                       "bombo_a_negras": round(t_sub + (n_s // 2) * compas, 4),
                       "redoble": round(t_pic - n_redoble * compas, 4), "vacio_previo": round(t_pic - 0.11, 4),
                       "pico": round(t_pic, 4), "melodia": round(t_pic + con_voz * compas, 4) if con_voz else None,
                       "cierre": round(t_pic + cuerpo * compas, 4), "golpe_final": round(t_fin, 4)},
            "compases_s": [round(k * compas, 4) for k in range(n_i + n_s + n_p + 1)],
            "pulsos_s": pulsos}
    if pistas:
        info["pistas"] = P
    return x.astype(np.float32), info


def main():
    sal = sys.argv[1] if len(sys.argv) > 1 else os.path.join(AQUI, "audio", "musica_trailer.ogg")
    rit = sys.argv[2] if len(sys.argv) > 2 else os.path.join(AQUI, "audio", "ritmo.json")
    x, info = genera()
    info = {"pista": os.path.basename(sal), "nota": "Tiempos en segundos desde la primera nota. Con mezcla.py, súmales musica.entra.", **info}
    if sal.endswith(".wav"):
        guarda_wav(sal, x)
    else:
        tmp = sal + ".tmp.wav"
        guarda_wav(tmp, x * 0.8)                      # margen: al comprimir a OGG los picos suben un poco
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "6", sal], check=True)
        os.remove(tmp)
    with open(rit, "w", encoding="utf-8") as f:
        json.dump(info, f, ensure_ascii=False, indent=1)
    print("música: %s (%.1f s, %.2f pulsos/min)  ritmo: %s" % (sal, info["dura_s"], info["bpm"], rit))


if __name__ == "__main__":
    main()
