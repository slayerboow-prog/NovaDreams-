#!/usr/bin/env python3
"""Monta el tráiler: corta cada plano rodado (trailer.gd) según el guion de montaje, los pone sobre el compás de la
música (120 pulsos por minuto: un pulso cada 0,5 s), añade el título y mezcla el sonido con lo que pasó en cada plano.

    python3 monta_trailer.py guion.json <carpeta de planos> <carpeta del título> <salida.mp4>

guion.json: {"dura": 70, "titulo_en": 63.5, "musica": {"entra": 0, "pico": 40, "final": 64},
             "planos": [{"plano": "t_cork", "t": 40.0, "d": 1.5, "ancla": "salto", "pre": 0.45, "amb": "plaza"}, ...]}
  ancla: "salto" (el primer despegue del plano), "cae" (la primera recepción tras él), "inicio", "fin" o un número (s)
  pre:   segundos de plano que se dejan antes del ancla
"""
import json
import os
import subprocess
import sys

FPS = 30


def carga(carpeta, plano):
    with open(os.path.join(carpeta, plano, "eventos.json"), encoding="utf-8") as f:
        d = json.load(f)
    n = len([x for x in os.listdir(os.path.join(carpeta, plano)) if x.startswith("f_") and x.endswith(".jpg")])
    d["n"] = n
    # el juego avisa del mortal cuando lo clava; el soplido del giro va cuando gira: un cuarto de segundo tras despegar
    saltos = [e[0] for e in d["eventos"] if e[1] == "salto" and e[0] > 0.3]
    ev = []
    for e in d["eventos"]:
        if e[0] < 0.07:
            continue                      # recepciones de cuando se le coloca, antes de rodar
        if e[1] == "giro":
            antes = [s for s in saltos if s < e[0]]
            if antes:
                e = [antes[-1] + 0.25, "giro", e[2]]
        ev.append(e)
    d["eventos"] = ev
    d["saltos"] = saltos
    return d


def entrada(c, d):
    total = d["n"] / FPS
    ancla = c.get("ancla", "inicio")
    pre = float(c.get("pre", 0.0))
    if ancla == "salto" and d["saltos"]:
        t = d["saltos"][0] - pre
    elif ancla == "cae":
        caes = [e[0] for e in d["eventos"] if e[1] == "cae" and d["saltos"] and e[0] > d["saltos"][0] + 0.2]
        t = (caes[0] if caes else total * 0.5) - pre
    elif ancla == "fin":
        t = total - c["d"] - pre
    elif isinstance(ancla, (int, float)):
        t = float(ancla) - pre
    else:
        t = pre
    return max(2.0 / FPS, min(t, total - c["d"]))


def main():
    guion_f, planos_dir, titulo_dir, salida = sys.argv[1:5]
    with open(guion_f, encoding="utf-8") as f:
        g = json.load(f)
    tmp = salida + ".tmp"
    os.makedirs(tmp, exist_ok=True)
    for x in os.listdir(tmp):
        os.remove(os.path.join(tmp, x))
    dura = float(g["dura"])
    total_f = int(round(dura * FPS))
    eventos = []
    cortes = []
    cuadro = [None] * total_f
    resumen = []
    for c in sorted(g["planos"], key=lambda c: c["t"]):
        d = carga(planos_dir, c["plano"])
        t_in = entrada(c, d)
        f0 = int(round(c["t"] * FPS))
        nf = int(round(c["d"] * FPS))
        for k in range(nf):
            if f0 + k >= total_f:
                break
            i = min(int(round(t_in * FPS)) + k, d["n"] - 1)
            cuadro[f0 + k] = os.path.join(planos_dir, c["plano"], "f_%05d.jpg" % i)
        if c["t"] > 0.01:
            cortes.append(round(c["t"], 3))
        amb = c.get("amb", "plaza")
        eventos.append([round(c["t"], 3), "ambiente_ini", amb])
        for e in d["eventos"]:
            if t_in <= e[0] < t_in + c["d"]:
                eventos.append([round(c["t"] + e[0] - t_in, 3)] + e[1:])
        # lo que se queda a medias al cortar se cierra en el corte
        for tipo in ("aire", "silencio", "desliza"):
            abiertos = sum(1 for e in d["eventos"] if t_in <= e[0] < t_in + c["d"] and e[1] == tipo + "_ini") - \
                sum(1 for e in d["eventos"] if t_in <= e[0] < t_in + c["d"] and e[1] == tipo + "_fin")
            if abiertos > 0:
                eventos.append([round(c["t"] + c["d"] - 0.02, 3), tipo + "_fin", 0])
        eventos.append([round(min(c["t"] + c["d"], dura) - 0.01, 3), "ambiente_fin", amb])
        resumen.append("%5.1f s  %-16s %4.1f s  (desde %.2f de %.1f)  %s" % (c["t"], c["plano"], c["d"], t_in, d["n"] / FPS, ",".join(d.get("hechos", [])[:3])))
    # huecos: se alarga el plano anterior (no debe haber ninguno si el guion cuadra)
    ultimo = None
    huecos = 0
    for i in range(total_f):
        if cuadro[i] is None:
            cuadro[i] = ultimo
            huecos += 1
        ultimo = cuadro[i]
    for i, p in enumerate(cuadro):
        os.symlink(p, os.path.join(tmp, "m_%05d.jpg" % i))
    tit = float(g.get("titulo_en", dura - 6.0))
    eventos.append([float(g["musica"]["final"]), "golpe", 1])
    eventos.sort(key=lambda e: e[0])
    mezcla = {"dura": dura, "musica": g["musica"], "cortes": cortes, "eventos": eventos}
    with open(salida + ".eventos.json", "w", encoding="utf-8") as f:
        json.dump(mezcla, f)
    aqui = os.path.dirname(os.path.abspath(__file__))
    subprocess.run([sys.executable, os.path.join(aqui, "sonido", "mezcla.py"), salida + ".eventos.json", salida + ".wav"], check=True)
    n_tit = len([x for x in os.listdir(titulo_dir) if x.endswith(".png")])
    filtro = (
        "[0:v]eq=contrast=1.04:saturation=1.05,vignette=PI/7,fade=t=in:st=0:d=0.5,fade=t=out:st=%.2f:d=1.2[v];"
        "[1:v]setpts=PTS+%.3f/TB,fade=t=out:st=%.2f:d=1.0:alpha=1[t];"
        "[v][t]overlay=0:0:eof_action=repeat:enable='gte(t,%.3f)',format=yuv420p[o]" % (dura - 1.2, tit, dura - 1.2, tit))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(FPS), "-i", os.path.join(tmp, "m_%05d.jpg"),
                    "-framerate", str(FPS), "-i", os.path.join(titulo_dir, "t_%04d.png"), "-i", salida + ".wav",
                    "-filter_complex", filtro, "-map", "[o]", "-map", "2:a", "-c:v", "libx264", "-crf", "17", "-preset", "slow",
                    "-c:a", "aac", "-b:a", "256k", "-t", "%.3f" % dura, "-movflags", "+faststart", salida], check=True)
    print("\n".join(resumen))
    print("fotogramas %d (%.1f s), huecos rellenados %d, eventos de sonido %d, título desde %.1f s (%d fotogramas)" % (total_f, dura, huecos, len(eventos), tit, n_tit))


if __name__ == "__main__":
    main()
