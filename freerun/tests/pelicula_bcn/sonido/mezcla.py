"""Mezcla el sonido del tráiler de PROJECT FREERUN: música + efectos + ambiente, a partir de una lista de eventos.

Uso:  python3 mezcla.py eventos.json salida.wav [--pistas] [--sin-musica]

  --pistas      guarda también salida_musica.wav, salida_efectos.wav y salida_ambiente.wav (para comprobar)
  --sin-musica  solo efectos y ambiente

Sale un WAV estéreo de 48 kHz y 16 bits que dura exactamente `dura` segundos, a unos -14 LUFS y con el pico real
por debajo de -1 dB, y un salida.informe.json con las medidas y la rejilla de pulsos de la música ya en tiempos del montaje.

El formato de eventos.json está explicado en CATALOGO.md. Solo hace falta python3 con numpy y el programa ffmpeg.
"""
import hashlib
import json
import os
import sys
import tempfile

import numpy as np

import musica
from sonido_util import (SR, cambia_tono, convoluciona, db, envolvente, fundidos, guarda_wav, ir_reverb, lee, lee_json, lin,
                         media_movil, mide, min_deslizante, pasa_alto, pasa_bajo, pasa_banda, pon)

AQUI = os.path.dirname(os.path.abspath(__file__))
AUDIO = os.path.join(AQUI, "audio")
ORIGINS = os.path.normpath(os.path.join(AQUI, "..", "..", "..", "assets", "audio", "origins"))   # ambientes CC0 que ya trae el juego
OBJETIVO_LUFS = -14.0
TECHO_DBTP = -1.0
TIPOS = {"paso", "salto", "cae", "mano", "desliza_ini", "desliza_fin", "aire_ini", "aire_fin", "giro", "ambiente_ini",
         "ambiente_fin", "golpe", "silencio_ini", "silencio_fin", "campana", "claxon"}
SUELO_DE = {"calle": "hormigon", "plaza": "hormigon", "azotea": "zapatilla", "parque": "grava"}


class Muestras:
    """Los sonidos de partida: grabaciones CC0 recortadas (audio/bsb), los del propio juego (audio/juego) y dos ambientes del repositorio."""

    def __init__(self, avisos):
        self.avisos = avisos
        with open(os.path.join(AUDIO, "bsb", "muestras.json"), encoding="utf-8") as f:
            idx = json.load(f)["archivos"]
        self.s = {}
        self.pico = {}
        for k, v in idx.items():
            if "n" not in v:
                continue
            x = lee(os.path.join(AUDIO, "bsb", k + ".wav"))
            n = int(v["casilla_s"] * SR)
            self.s[k] = [x[i * n:(i + 1) * n] for i in range(v["n"])]
            self.pico[k] = v["pico_s"]
        self.s["mano"] = [pasa_bajo(y, 4500.0, 1) for y in self.s["mano"]]       # palma sobre piedra: menos chasquido
        self.roce = lee(os.path.join(AUDIO, "bsb", "roce.wav"))
        self.juego = {k: lee(os.path.join(AUDIO, "juego", "fb_" + k + ".wav")) for k in ("step", "jump", "land", "slap", "roll", "whoosh")}
        self.amb = {"calle": lee(os.path.join(AUDIO, "bsb", "amb_calle.ogg")), "plaza": lee(os.path.join(AUDIO, "bsb", "amb_plaza.ogg"))}
        self.lejos = {k: pasa_bajo(lee(os.path.join(AUDIO, "juego", "bcn_" + k + ".wav")), 2800.0, 1) for k in ("campana", "claxon")}
        self.amb["azotea"] = self._origins("amb_ciudad.ogg", -27.0)
        self.viento = self._origins("amb_viento.ogg", -24.0)
        if self.amb["azotea"] is None:
            self.amb["azotea"] = self.amb["calle"] * 0.5
        if self.viento is None:                                                  # sin el archivo: viento calculado
            rn = np.random.default_rng(5)
            r = pasa_banda(rn.standard_normal(20 * SR).astype(np.float32), 200.0, 2500.0, 1)
            self.viento = (r * (0.06 / np.sqrt((r ** 2).mean()))).astype(np.float32)

    def _origins(self, nombre, nivel_db):
        ruta = os.path.join(ORIGINS, nombre)
        if not os.path.exists(ruta):
            self.avisos.append("Falta %s: se usa un sustituto." % ruta)
            return None
        x = pasa_alto(lee(ruta), 80.0, 2)
        return (x * (lin(nivel_db) / np.sqrt((x ** 2).mean()))).astype(np.float32)


def trozo_en_bucle(x, ini, n):
    """n muestras de x empezando en ini, dando la vuelta al llegar al final."""
    i = (ini + np.arange(n)) % len(x)
    return x[i]


def rampa(n_total, tramos, sube, baja):
    """Curva 0..1 que vale 1 dentro de cada tramo (ini, fin) en segundos, con subida y bajada suaves."""
    g = np.zeros(n_total, dtype=np.float32)
    for (a, b) in tramos:
        i, j = max(int(a * SR), 0), min(int(b * SR), n_total)
        if j > i:
            g[i:j] = 1.0
    if not tramos:
        return g
    ns, nb = max(int(sube * SR), 1), max(int(baja * SR), 1)
    # la subida empieza antes del tramo y la bajada sigue después: media móvil asimétrica
    c = np.cumsum(np.concatenate([[0.0], g.astype(np.float64)]))
    i = np.arange(n_total)
    arr = (c[np.minimum(i + ns, n_total)] - c[i]) / ns          # mira hacia delante: sube antes de entrar
    aba = (c[i + 1] - c[np.maximum(i + 1 - nb, 0)]) / nb         # mira hacia atrás: tarda en bajar
    return np.maximum(np.maximum(arr, aba), g).astype(np.float32)


def empareja(ev, ini, fin, dura, avisos):
    """Parejas (t_ini, t_fin, valor) de los eventos de tipo ini/fin. Un ini nuevo cierra el anterior."""
    out = []
    abierto = None
    for e in ev:
        if e[1] == ini:
            if abierto is not None:
                out.append((abierto[0], e[0], abierto[2]))
            abierto = e
        elif e[1] == fin:
            if abierto is None:
                avisos.append("%s en %.2f s sin su %s: no se usa." % (fin, e[0], ini))
            else:
                out.append((abierto[0], e[0], abierto[2]))
                abierto = None
    if abierto is not None:
        if not ini.startswith("ambiente"):
            avisos.append("%s en %.2f s sin cerrar: dura hasta el final." % (ini, abierto[0]))
        out.append((abierto[0], dura, abierto[2]))
    return [(a, b, v) for (a, b, v) in out if b > a]


def musica_en_cache(antes, pico, cola):
    """La música tarda unos segundos en calcularse: se guarda para las siguientes mezclas con los mismos tiempos."""
    with open(musica.__file__, "rb") as f:
        firma = hashlib.sha1(f.read() + repr((round(antes, 4), round(pico, 4), round(cola, 3))).encode()).hexdigest()[:16]
    base = os.path.join(tempfile.gettempdir(), "freerun_musica_" + firma)
    if os.path.exists(base + ".npy") and os.path.exists(base + ".json"):
        with open(base + ".json", encoding="utf-8") as f:
            return np.load(base + ".npy"), json.load(f)
    x, info = musica.genera(antes, pico, cola)
    try:
        np.save(base + ".npy", x)
        with open(base + ".json", "w", encoding="utf-8") as f:
            json.dump(info, f)
    except OSError:
        pass
    return x, info


def pico_real_por_muestra(x):
    """Pico entre muestras (4 veces más resolución), por FFT: lo que mide un medidor de «pico real»."""
    n = x.shape[0]
    m = 1 << int(np.ceil(np.log2(n)))
    out = np.zeros(n, dtype=np.float32)
    for c in range(x.shape[1]):
        X = np.fft.rfft(x[:, c], m)
        Y = np.zeros(2 * m + 1, dtype=np.complex64)
        Y[:len(X)] = X
        y = np.fft.irfft(Y, 4 * m)[:4 * n] * 4.0
        out = np.maximum(out, np.abs(y).reshape(n, 4).max(1).astype(np.float32))
    return out


def limita_pico_real(x, techo_db, ms=4.0):
    """Limitador que mira el pico entre muestras. Devuelve (señal, reducción máxima en dB)."""
    techo = float(lin(techo_db))
    pico = pico_real_por_muestra(x)
    g = np.minimum(1.0, techo / np.maximum(pico, 1e-9)).astype(np.float32)
    if g.min() >= 1.0:
        return x, 0.0
    w = max(int(ms * SR / 1000.0), 2)
    gm = min_deslizante(g, w)
    gm = np.minimum(gm, np.concatenate([np.ones(w // 2, dtype=np.float32), gm[:-(w // 2)]]))   # aguanta un poco tras el pico
    c = np.cumsum(np.concatenate([np.ones(w, dtype=np.float64), gm.astype(np.float64)]))
    gs = ((c[w:] - c[:-w]) / w).astype(np.float32)
    return (x * gs[:, None]).astype(np.float32), float(db(gs.min()))


def mezcla(datos, con_musica=True):
    """Devuelve (pistas, informe). pistas: dict con 'musica', 'efectos', 'ambiente' y 'final' (estéreo float32)."""
    avisos = []
    dura = float(datos["dura"])
    N = int(round(dura * SR))
    rn = np.random.default_rng(int(datos.get("semilla", 2026)))
    M = Muestras(avisos)
    ev = []
    for e in datos.get("eventos", []):
        if len(e) < 2 or e[1] not in TIPOS:
            avisos.append("Evento desconocido: %r" % (e,))
            continue
        t = float(e[0])
        if t < -0.5 or t > dura:
            avisos.append("Evento fuera del vídeo: %r" % (e,))
            continue
        ev.append([t, e[1], e[2] if len(e) > 2 else None] + list(e[3:]))
    ev.sort(key=lambda e: e[0])
    cuenta = {}
    for e in ev:
        cuenta[e[1]] = cuenta.get(e[1], 0) + 1

    sfx = np.zeros((N, 2), dtype=np.float32)
    amb = np.zeros((N, 2), dtype=np.float32)
    cine = np.zeros((N, 2), dtype=np.float32)       # golpes de título y acentos de corte: no bajan con el «silencio»
    sala = np.zeros((N, 2), dtype=np.float32)       # envío a una sala corta: pega los efectos a la imagen
    sala_amb = np.zeros((N, 2), dtype=np.float32)   # eco de calle para los detalles lejanos

    ambientes = empareja(ev, "ambiente_ini", "ambiente_fin", dura, avisos)
    silencios = empareja(ev, "silencio_ini", "silencio_fin", dura, avisos)
    golpes = [e[0] for e in ev if e[1] == "golpe"]

    def suelo_en(t, pedido):
        if pedido in ("hormigon", "zapatilla", "grava"):
            return pedido
        for (a, b, v) in ambientes:
            if a <= t < b:
                return SUELO_DE.get(v, "hormigon")
        return "hormigon"

    ultimo = {}

    def elige(clave, cuantos, evita=2):
        """Una muestra al azar que no repita las últimas."""
        prev = ultimo.setdefault(clave, [])
        libres = [i for i in range(cuantos) if i not in prev[-min(evita, cuantos - 1):]] or list(range(cuantos))
        i = int(rn.choice(libres))
        prev.append(i)
        return i

    def toca(clave, i, t, nivel_db, tono=1.0, pan=0.0, a_sala=0.12, adelanto=0.0):
        """Pone la muestra con su golpe justo en t (o `adelanto` segundos después)."""
        y = cambia_tono(M.s[clave][i], tono)
        g = float(lin(nivel_db))
        t0 = t + adelanto - M.pico[clave][i] / tono
        pon(sfx, y, t0, g, pan)
        if a_sala > 0.0:
            pon(sala, y, t0, g * a_sala, pan)

    def del_juego(nombre, t, nivel_db, tono=1.0, pan=0.0):
        y = cambia_tono(M.juego[nombre], tono)
        pon(sfx, y, t - 0.002, float(lin(nivel_db)), pan)

    def golpe_grave(t, nivel_db, f0=46.0):
        """Peso de una caída: un golpe sordo y corto, calculado."""
        n = int(0.26 * SR)
        tt = np.arange(n) / SR
        y = np.sin(2 * np.pi * np.cumsum(f0 + 55.0 * np.exp(-tt / 0.03)) / SR) * np.exp(-tt / 0.07)
        pon(sfx, fundidos(y.astype(np.float32), 0.001, 0.05), t, float(lin(nivel_db)))

    dm = datos.get("musica") if con_musica else None
    final_musica = None                              # dónde cae el golpe final de la música (ya trae su propio trueno)
    if dm:
        if not float(dm.get("entra", 0.0)) < float(dm["pico"]) < float(dm["final"]):
            raise ValueError("En 'musica' tiene que cumplirse entra < pico < final.")
        final_musica = float(dm.get("entra", 0.0)) + musica.plan(float(dm["pico"]) - float(dm.get("entra", 0.0)),
                                                                   float(dm["final"]) - float(dm["pico"]))["t_final"]

    def silbido(t_pico, nivel_db, tono, sentido):
        """Aire que pasa (giro): ruido filtrado que sube y baja y cruza de un lado a otro. Las grabaciones de «whoosh»
        disponibles son golpes de aire graves y muy cortos; esto pone el soplo largo que falta, como el del juego."""
        dur = 0.46
        n = int(dur * SR)
        tt = np.arange(n) / SR
        r = rn.standard_normal(n).astype(np.float32)
        medio = pasa_banda(r, 380.0 * tono, 1700.0 * tono, 2) * np.exp(-((tt - 0.23) / 0.105) ** 2)
        agudo = pasa_banda(r, 1700.0 * tono, 7500.0, 2) * np.exp(-((tt - 0.245) / 0.06) ** 2) * 0.9
        mono = medio + agudo
        mono *= float(lin(nivel_db)) / max(float(envolvente(mono, 20.0).max()), 1e-6)
        ang = (sentido * np.linspace(-0.7, 0.7, n) + 1.0) * np.pi / 4.0
        y = np.stack([mono * np.cos(ang) * 1.414, mono * np.sin(ang) * 1.414], 1).astype(np.float32)
        pon(sfx, y, t_pico - 0.235)
        pon(sala, y, t_pico - 0.235, 0.15)

    pie = 1
    cuenta_giros = 0
    for e in ev:
        t, tipo, val = e[0], e[1], e[2]
        if tipo == "paso":
            v = float(np.clip(val if val is not None else 5.0, 0.0, 9.0)) / 9.0
            s = "pasos_" + suelo_en(t, e[3] if len(e) > 3 else None)
            pie = -pie
            niv = -7.0 + 9.5 * v ** 0.7 + rn.uniform(-1.5, 1.5)
            pan = 0.11 * pie + rn.uniform(-0.05, 0.05)
            toca(s, elige(s, len(M.s[s])), t, niv, rn.uniform(0.94, 1.06), pan)
            del_juego("step", t, niv - 7.0, rn.uniform(0.85, 1.15), pan)          # la capa del propio juego, como él la varía
        elif tipo == "salto":
            s = "pasos_" + suelo_en(t, e[3] if len(e) > 3 else None)
            toca(s, elige(s, len(M.s[s])), t, 2.0, rn.uniform(0.84, 0.9), 0.0)
            del_juego("jump", t, -9.0, rn.uniform(0.95, 1.05))
            i = elige("ropa", len(M.s["ropa"]))
            toca("ropa", i, t, -12.0, rn.uniform(0.95, 1.1), rn.uniform(-0.2, 0.2), 0.1, 0.06)
        elif tipo == "cae":
            v = float(np.clip(val if val is not None else 6.0, 0.0, 14.0))
            k = v / 14.0
            grava = suelo_en(t, e[3] if len(e) > 3 else None) == "grava"
            i = 2 if grava else elige("cae01", 2, 1)
            toca("cae", i, t, -9.0 + 11.0 * k + rn.uniform(-1.0, 1.0), (1.0 - 0.12 * k) * rn.uniform(0.97, 1.03), 0.0, 0.1 + 0.25 * k)
            del_juego("land", t, -24.0 + 10.0 * k, rn.uniform(0.9, 1.05) - (0.15 if v > 9.0 else 0.0))
            golpe_grave(t, -20.0 + 16.0 * k)
            if v > 6.0:                                                            # caída fuerte: se oye el cuerpo
                toca("cae", 3, t, -18.0 + 11.0 * k, rn.uniform(0.92, 1.0), 0.0, 0.3, 0.012)
        elif tipo == "mano":
            f = float(np.clip(val if val is not None else 0.7, 0.2, 1.0))
            pan = rn.uniform(-0.2, 0.2)
            toca("mano", elige("mano", len(M.s["mano"])), t, -4.0 + 6.0 * f + rn.uniform(-1.5, 1.5), rn.uniform(0.78, 0.95), pan, 0.2)
            del_juego("slap", t, -17.0 + 6.0 * f, rn.uniform(0.9, 1.1), pan)
        elif tipo == "giro":
            vueltas = 2 if val is not None and float(val) >= 1.5 else 1
            cuenta_giros += 1
            for j in range(vueltas):
                tj = t + j * 0.3
                i = elige("giro", len(M.s["giro"]))
                lado = 1.0 if (j + cuenta_giros) % 2 == 0 else -1.0
                silbido(tj + 0.12, -15.0 + rn.uniform(-1.0, 1.0), (1.0 + 0.1 * j) * rn.uniform(0.94, 1.06), lado)
                toca("giro", i, tj, -6.0 + rn.uniform(-1.0, 1.0), (1.0 + 0.08 * j) * rn.uniform(0.96, 1.04), 0.2 * lado, 0.15, 0.12)
                toca("ropa", elige("ropa", len(M.s["ropa"])), tj, -15.0, rn.uniform(0.9, 1.1), 0.25 if j % 2 == 0 else -0.25, 0.1, 0.1)
                del_juego("whoosh", tj - 0.04, -15.0, rn.uniform(0.9, 1.15))
        elif tipo == "golpe":
            f = float(np.clip(val if val is not None else 1.0, 0.2, 1.5))
            if final_musica is not None and abs(t - final_musica) < 0.15:
                f *= 0.55                            # coincide con el golpe final de la música: solo lo refuerza
            b = musica.Banda(31)
            y = b.trueno(5.0)
            pon(cine, y, t, 0.32 * f)
            pon(cine, b.tambor(), t, 0.26 * f)
            pl = fundidos(pasa_bajo(b.platillo(3.2), 6000.0, 1), 0.001, 0.5)
            pon(cine, pl, t, 0.1 * f, -0.2)
            pon(cine, pl[::-1].copy()[-int(0.9 * SR):], t - 0.9, 0.05 * f, 0.2)     # un soplo que llega al golpe
            pon(sala, y, t, 0.12 * f)
        elif tipo in ("campana", "claxon"):                # detalles de ciudad, con los sonidos del propio juego, a lo lejos
            f = float(np.clip(val if val is not None else 1.0, 0.2, 2.0))
            y = M.lejos[tipo]
            pan = rn.uniform(-0.5, 0.5)
            pon(amb, y, t, 0.07 * f, pan)
            pon(sala_amb, y, t, 0.07 * f, pan)

    # --- roces (deslizar): bucle de escoba sobre hormigón, con entrada y salida suaves
    for (a, b, v) in empareja(ev, "desliza_ini", "desliza_fin", dura, avisos):
        n = int((b - a + 0.2) * SR)
        y = trozo_en_bucle(M.roce, int(rn.integers(0, len(M.roce))), n)
        e_ = np.ones(n, dtype=np.float32)
        na, ns = int(0.05 * SR), int(0.2 * SR)
        e_[:na] = np.linspace(0.0, 1.0, na)
        e_[-ns:] = np.linspace(1.0, 0.0, ns) ** 1.5
        e_ *= np.linspace(1.0, 0.65, n)                                           # pierde velocidad: pierde fuerza
        f = float(np.clip(v if v is not None else 1.0, 0.2, 1.5))
        pon(sfx, y * e_, a, float(lin(-6.0)) * f, rn.uniform(-0.1, 0.1))
        pon(sala, y * e_, a, float(lin(-6.0)) * f * 0.12)
        del_juego("roll", a, -2.0)
        toca("ropa", elige("ropa", len(M.s["ropa"])), a, -12.0, rn.uniform(0.9, 1.05), 0.0, 0.1, 0.08)

    # --- aire: viento que crece cuanto más dura el vuelo y se corta al caer
    giros = [e[0] + 0.12 for e in ev if e[1] == "giro"] + [e[0] + 0.42 for e in ev if e[1] == "giro" and e[2] is not None and float(e[2]) >= 1.5]
    for (a, b, v) in empareja(ev, "aire_ini", "aire_fin", dura, avisos):
        n = int((b - a) * SR)
        if n < int(0.15 * SR):
            continue
        tt = np.arange(n) / SR
        crece = np.clip(tt / 1.5, 0.0, 1.0) ** 1.3
        forma = crece * np.clip((b - a - tt) / 0.07, 0.0, 1.0)                     # se corta justo al tocar suelo: deja sitio al golpe
        for tg in giros:                                                           # y se aparta mientras silba un giro
            if a <= tg <= b:
                forma = forma * (1.0 - 0.6 * np.exp(-((tt - (tg - a)) / 0.16) ** 2))
        base = trozo_en_bucle(M.viento, int(rn.integers(0, len(M.viento))), n)
        y = np.zeros((n, 2), dtype=np.float32)
        grave = pasa_banda(base, 180.0, 1100.0, 1)
        agudo = pasa_banda(base, 1100.0, 6000.0, 1)
        mono = (grave * 1.2 + agudo * (0.4 + 2.2 * crece)) * forma
        otro = pasa_banda(trozo_en_bucle(M.viento, int(rn.integers(0, len(M.viento))), n), 300.0, 4000.0, 1) * forma * 0.5
        y[:, 0] = mono + otro
        y[:, 1] = mono - otro
        pon(sfx, y, a, float(lin(1.5)))

    # --- ambiente de ciudad
    for (a, b, v) in ambientes:
        if v == "parque":
            v = "plaza"
        if v not in M.amb:
            avisos.append("Ambiente desconocido %r en %.2f s (vale calle, azotea, plaza o parque)." % (v, a))
            continue
        base = M.amb[v]
        cruce = 0.8
        a0 = max(a - cruce / 2.0, 0.0)
        n = int((min(b + cruce / 2.0, dura) - a0) * SR)
        o = int(rn.integers(0, len(base)))
        y = np.stack([trozo_en_bucle(base, o, n), trozo_en_bucle(base, o + int(7.3 * SR), n)], 1)   # dos trozos distintos: ancho
        if v == "azotea":                                                          # arriba: ciudad lejana y algo de viento
            w = trozo_en_bucle(M.viento, int(rn.integers(0, len(M.viento))), n)
            y += (pasa_banda(w, 150.0, 3000.0, 1) * 0.45)[:, None]
        nc = min(int(cruce * SR), n // 2)
        y[:nc] *= np.sqrt(np.linspace(0.0, 1.0, nc))[:, None]
        y[-nc:] *= np.sqrt(np.linspace(1.0, 0.0, nc))[:, None]
        pon(amb, y, a0, float(lin(float(datos.get("nivel_ambiente_db", 0.0)))))

    # --- acentos en los cortes: pocos y suaves
    acentos = []
    for c in sorted(float(c) for c in datos.get("cortes", [])):
        if c < 0.3 or c > dura - 0.5:
            continue
        if acentos and c - acentos[-1] < 3.5:
            continue
        if any(abs(c - g) < 0.6 for g in golpes) or any(a - 0.1 <= c <= b + 0.1 for (a, b, _) in silencios):
            continue
        acentos.append(c)
        n = int(0.34 * SR)
        tt = np.arange(n) / SR
        r = pasa_banda(rn.standard_normal(n).astype(np.float32), 500.0, 5000.0, 1)
        soplo = r * np.exp(-((tt - 0.17) / 0.07) ** 2) * 0.03                      # un soplo de aire centrado en el corte
        lado = 1.0 if len(acentos) % 2 else -1.0
        pon(cine, soplo.astype(np.float32), c - 0.17, 1.0, 0.35 * lado)
        y = np.sin(2 * np.pi * np.cumsum(50.0 + 40.0 * np.exp(-tt / 0.04)) / SR) * np.exp(-tt / 0.09) * 0.07
        pon(cine, fundidos(y.astype(np.float32), 0.002, 0.05), c, 1.0)

    if np.abs(sala_amb).max() > 0.0:
        amb += convoluciona(sala_amb, ir_reverb(2.2, 1.6, 22, 3500.0)) * 0.8
    # --- sala corta para los efectos
    sfx += convoluciona(pasa_alto(sala, 250.0, 1), ir_reverb(0.9, 0.55, 21, 6000.0)) * 0.6

    # --- música
    mus = np.zeros((N, 2), dtype=np.float32)
    ritmo = None
    if dm:
        entra = float(dm.get("entra", 0.0))
        t_pico = float(dm["pico"])
        t_final = float(dm["final"])
        p = musica.plan(t_pico - entra, t_final - t_pico)
        cola = max(dura - (entra + p["t_final"]), 3.0) + 0.5
        x, info = musica_en_cache(t_pico - entra, t_final - t_pico, cola)
        pon(mus, x, entra, float(lin(float(dm.get("nivel_db", -3.0)))))
        final_real = entra + info["marcas"]["golpe_final"]
        if abs(final_real - t_final) > 0.02:
            avisos.append("El golpe final de la música cae en %.3f s (se pidió %.3f): solo puede caer en un compás. "
                          "Mueve ahí el plano final o cambia 'pico'/'final'." % (final_real, t_final))
        if final_real > dura - 1.0:
            avisos.append("El golpe final (%.2f s) queda a menos de 1 s del final del vídeo (%.2f s): la resonancia se corta." % (final_real, dura))

        def desplaza(v):
            return None if v is None else round(v + entra, 4)
        ritmo = {"bpm": info["bpm"], "pulso_s": info["pulso_s"], "compas_s": info["compas_s"],
                 "final_pedido": t_final, "final_real": round(final_real, 4),
                 "marcas": {k: desplaza(v) for k, v in info["marcas"].items()},
                 "secciones": [{**s, "ini": desplaza(s["ini"]), "fin": desplaza(s["fin"])} for s in info["secciones"]],
                 "compases_s": [desplaza(v) for v in info["compases_s"]],
                 "pulsos_s": [desplaza(v) for v in info["pulsos_s"]]}
    elif con_musica:
        avisos.append("Sin 'musica' en el JSON: la mezcla sale sin música.")

    # --- «silencio»: todo baja y queda un fondo grave (cámara lenta)
    if silencios:
        s = rampa(N, [(a, b) for (a, b, _) in silencios], 0.3, 0.12)
        mus = mus * (1.0 - s)[:, None] + pasa_bajo(mus, 450.0, 2) * (s * float(lin(-8.0)))[:, None]
        amb *= (1.0 - 0.75 * s)[:, None]
        sfx *= (1.0 - 0.5 * s)[:, None]
        tt = np.arange(N) / SR
        fondo = (np.sin(2 * np.pi * 55.0 * tt) * 0.6 + np.sin(2 * np.pi * 82.4 * tt + 1.0) * 0.3
                 + np.sin(2 * np.pi * 110.3 * tt + 2.0) * 0.12 * (1.0 + np.sin(2 * np.pi * 0.7 * tt))) * 0.035
        cine[:, 0] += (fondo * s).astype(np.float32)
        cine[:, 1] += (fondo * s).astype(np.float32)

    # --- los efectos suben un poco cuando la música va fuerte, y la música baja ~3 dB cuando hay muchos efectos
    if np.abs(mus).max() > 0.0:
        nivel_mus = db(media_movil(envolvente(mus, 400.0), SR))
        sube = np.clip(0.45 * (nivel_mus + 20.0), -3.0, 4.5)
        sfx *= lin(sube).astype(np.float32)[:, None]
        e_sfx = envolvente(sfx + cine * 0.5, 60.0)
        n_ag = int(0.25 * SR)
        aguanta = 1.0 / min_deslizante((1.0 / np.maximum(e_sfx, 1e-6)).astype(np.float32), n_ag)   # máximo de los 250 ms siguientes
        aguanta = np.maximum(aguanta, np.concatenate([np.zeros(n_ag, dtype=np.float32), aguanta[:-n_ag]]))
        baja = -3.0 * np.clip((db(media_movil(aguanta, 0.12 * SR)) + 36.0) / 10.0, 0.0, 1.0)
        mus *= lin(baja).astype(np.float32)[:, None]
        agacha = float(-baja.min())
    else:
        agacha = 0.0

    # --- los golpes de los efectos tienen picos muy altos para la energía que llevan: se redondean (saturación suave)
    sfx = (np.tanh(sfx / 0.6) * 0.6).astype(np.float32)
    cine = (np.tanh(cine / 0.7) * 0.7).astype(np.float32)

    # --- suma y ajuste final
    x = pasa_alto(mus + sfx + amb + cine, 25.0, 2)
    nf = int(0.03 * SR)
    x[-nf:] *= np.linspace(1.0, 0.0, nf)[:, None]
    x[:int(0.005 * SR)] *= np.linspace(0.0, 1.0, int(0.005 * SR))[:, None]
    tmp = os.path.join(tempfile.gettempdir(), "freerun_mezcla_%d.wav" % os.getpid())
    s0 = min(1.0, 0.9 / max(float(np.abs(x).max()), 1e-6))                          # primera medida, sin recortar
    guarda_wav(tmp, x * s0)
    g = s0 * float(lin(OBJETIVO_LUFS - mide(tmp)["lufs"]))
    techo = TECHO_DBTP - 0.3
    red = 0.0
    m = {}
    sin_mus = float(np.abs(mus).max()) == 0.0
    if sin_mus:
        g = 1.0                                      # sin música no se persigue -14 LUFS (subiría los efectos sin sentido)
    for _ in range(4):
        y, red = limita_pico_real(x * g, techo)
        guarda_wav(tmp, y)
        m = mide(tmp)
        if (sin_mus or abs(m["lufs"] - OBJETIVO_LUFS) <= 0.15) and m["pico_real"] <= TECHO_DBTP:
            break
        if m["pico_real"] > TECHO_DBTP:
            techo -= m["pico_real"] - TECHO_DBTP + 0.1
        if not sin_mus:
            g *= float(lin(OBJETIVO_LUFS - m["lufs"]))
    try:
        os.remove(tmp)
    except OSError:
        pass
    if red < -5.0:
        avisos.append("El limitador recorta hasta %.1f dB: hay golpes muy fuertes para -14 LUFS." % -red)
    informe = {"dura": dura, "muestras": N, "lufs": m.get("lufs"), "rango_lu": m.get("lra"), "pico_real_dbtp": m.get("pico_real"),
               "pico_muestra_dbfs": m.get("pico"), "ganancia_final_db": round(float(db(g)), 2), "limitador_max_db": round(red, 2), "musica_baja_max_db": round(agacha, 2),
               "eventos": cuenta, "acentos_en_cortes": [round(c, 3) for c in acentos], "ritmo": ritmo, "avisos": avisos}
    gf = g                                                                          # las pistas sueltas, con la misma ganancia final
    return {"final": y, "musica": mus * gf, "efectos": (sfx + cine) * gf, "ambiente": amb * gf}, informe


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 2:
        print(__doc__)
        sys.exit(2)
    datos = lee_json(args[0])
    pistas, informe = mezcla(datos, con_musica="--sin-musica" not in sys.argv)
    sal = args[1]
    guarda_wav(sal, pistas["final"])
    base = os.path.splitext(sal)[0]
    if "--pistas" in sys.argv:
        for k in ("musica", "efectos", "ambiente"):
            guarda_wav("%s_%s.wav" % (base, k), np.clip(pistas[k], -1.0, 1.0))
    with open(base + ".informe.json", "w", encoding="utf-8") as f:
        json.dump(informe, f, ensure_ascii=False, indent=1)
    print("%s: %.3f s, %.1f LUFS, pico real %.1f dBTP, limitador %.1f dB" % (sal, informe["dura"], informe["lufs"],
                                                                         informe["pico_real_dbtp"], informe["limitador_max_db"]))
    for a in informe["avisos"]:
        print("AVISO:", a, flush=True)


if __name__ == "__main__":
    main()
