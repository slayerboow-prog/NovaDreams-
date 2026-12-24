"""Saca del guion del juego (historia/*.txt) los documentos para leer:
   docs/origins/campana/02_GUION.md, 06_DOCUMENTOS_Y_PISTAS.md y GRABACION_SEBASTIAN.md
   Se vuelve a pasar cada vez que cambie el guion:  python3 tools/historia/genera.py"""
import glob
import os
import re

R = os.path.join(os.path.dirname(__file__), "..", "..")
D = os.path.join(R, "docs/origins/campana")
EN_JUEGO = set(re.findall(r'"(r_\w+)"', "".join(open(f).read() for f in glob.glob(R + "/scripts/origins/*.gd"))))
TIPO = {"escena": "ESCENA", "radio": "PINGANILLO", "charla": "CONVERSACIÓN", "eco": "VOZ DEL LUGAR", "doc": "DOCUMENTO"}
guion, docs, voz = [], [], []
n_voz = palabras = 0
for f in sorted(glob.glob(R + "/historia/*.txt")):
    for l in open(f):
        l = l.rstrip("\n")
        if l.startswith("#"):
            t = "\n## " + l[1:].strip() + "\n"
            guion.append(t)
            voz.append(t)
        elif l.startswith("@"):
            c = [x.strip() for x in l[1:].split("|")]
            i, k = c[0], 0
            sal = docs if c[1] == "doc" else guion
            sal.append(f"\n### {c[2]}\n`{i}` · {TIPO[c[1]]} · {c[3]} · **{'en el juego' if i in EN_JUEGO else 'escrito, por construir'}**\n")
            cab = f"\n**{c[2]}** — {c[3]}\n"
        elif l.startswith("*"):
            sal.append(f"*{l[1:].strip()}*\n")
        elif l:
            k += 1
            q, t = l.split(": ", 1)
            sal.append(f"**{q}:** {t}\n")
            palabras += len(t.split())
            if q.startswith("SEBASTIÁN"):
                if cab:
                    voz.append(cab)
                    cab = ""
                e = re.search(r"\((\w+)\)", q)
                voz.append(f"- `{i}_{k:02d}` · _{e.group(1) if e else 'principal'}_ · {t}")
                n_voz += 1
open(D + "/02_GUION.md", "w").write("# LA RUNA DEL ORIGEN · Guion completo\n\nGenerado desde `historia/*.txt`, que es lo que lee el juego. No se edita aquí.\n"
    f"{palabras} palabras de diálogo. Entre paréntesis, la expresión de Sebastián; sin paréntesis, su retrato principal.\n" + "\n".join(guion) + "\n")
open(D + "/06_DOCUMENTOS_Y_PISTAS.md", "w").write("# LA RUNA DEL ORIGEN · Documentos y pistas\n\nGenerado desde `historia/*.txt`. No se edita aquí.\n" + "\n".join(docs) + "\n")
open(D + "/GRABACION_SEBASTIAN.md", "w").write(f"""# Hoja de grabación · Sebastián

{n_voz} frases. Cada una se graba en su propio archivo, con el nombre que lleva delante:

`assets/voz/sebastian/r_llegada_01.ogg` (también vale .mp3 o .wav)

Con solo poner el archivo, el juego lo reproduce, ajusta la duración de la frase y hace aparecer el texto a la vez que la voz.
Las que falten siguen saliendo escritas, así que se puede grabar por partes.

Si una frase cambia de ánimo a la mitad, se marca el segundo en `historia/voz.json`:

`"r_llegada_02": [[0.0, "sonrisa"], [1.4, "sorpresa"]]`

Expresiones: principal, serio, sonrisa, abatido, sorpresa, tenso, pensativo.
No cambies el orden de las frases ya grabadas dentro de una escena: el número es su posición.
""" + "\n".join(voz) + "\n")
print(palabras, "palabras;", n_voz, "frases de Sebastián")
