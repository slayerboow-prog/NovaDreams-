"""Dibuja los planos del Templo ampliado a partir de los mismos datos que se comprueban."""
import sys, math, os
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Circle, Polygon, Arc, RegularPolygon
from matplotlib.lines import Line2D
import matplotlib.font_manager as fm
import comprobar_templo as K
from templo_datos import *
for f in fm.findSystemFonts():
    if "Barlow" in f: fm.fontManager.addfont(f)
plt.rcParams["font.family"] = ["Barlow" if any("Barlow" == f.name for f in fm.fontManager.ttflist) else "DejaVu Sans", "DejaVu Sans"]
OUT = "../img/templo"; os.makedirs(OUT, exist_ok=True)
MAR, PAP, PIE, PI2 = "#0c1626", "#fbf8f0", "#e6dcc3", "#c9b88f"
COL = dict(D="#0c1626", M="#6b7a90", Z="#1c6fd6", X="#7a3fb0", K="#c98a00", R="#17865a", F="#c8321f")
FOR = dict(D="s", M="o", Z="D", X="^", K="P", R="*", F="H")
RC = dict(P="#e0a800", A1="#1c9be0", A2="#d1541f"); RN = dict(P="Ruta principal", A1="Alternativa 1", A2="Alternativa 2")
SC = dict(S1="#d9a441", S2="#b8743a", S3="#7a8796", S4="#8a5a9e", S5="#4f9fd8", S6="#e2c650", S7="#d86a5a", P="#5c6f8c", C="#4c8f7a", T="#a8b3c4")
def fin(f, n, d=170): f.savefig(OUT + "/" + n, dpi=d, facecolor=PAP, bbox_inches="tight", pad_inches=.12, pil_kwargs=dict(quality=88)); plt.close(f)
# arquitectura de cada nivel: r rect (x,n,w,d) · c círculo (x,n,r) · g engranaje · l línea ancha · t texto
COLS = [(-33+i*4.1, -10+j*5.4) for i in range(5) for j in range(5)] + [(-16.4, 17)]
def pesas(): return [("l", 17, y, 33, y, 1.1, "") for y in (-28, -20, -12, -4, 6)] + [("c", 25 + d, y, 1.7, "") for d, y in ((5, -28), (-4, -20), (3, -12), (-2, -4), (4, 6))]
GEO = {
 "S1": {0: [("t",-25,-12.6,"Aljibe de arena")]+[("c",x,n,1.0,"b") for x,n in COLS]+[("c",-35,-12.8,.9,"b")], 1: [("c",x,n,.85,"") for x,n in COLS]+[("r",-16,-1.6,2,3.2,"")], 2: [("r",-36,-14,2,34,""),("r",-34,17.5,20,2.5,"")]+[("c",x,n,.7,"") for x,n in COLS[::3]], 3: [("r",-36,-14,1.6,34,""),("r",-34.4,18.4,20.4,1.6,""),("r",-34.4,-14,20.4,1.6,"")]},
 "S2": {0: [("c",19,2,3.4,"h"),("c",32,2,3.4,"h"),("t",25,-12,"Foso de los platillos")], 1: [("r",14,-3,3,6,""),("l",17,2,33,2,2,"Brazo de 16 m"),("c",25,2,1.6,"b"),("r",16,-13,5,4,""),("r",30,-13,5,4,"")], 2: [("r",14,-14,2,34,""),("c",28,14,1.4,""),("c",31.5,11,1.4,""),("c",25,17,1.4,"")], 3: [("r",14,18,22,2,""),("r",14,-14,22,2,""),("r",34.4,-12,1.6,30,""),("l",16,16,34,16,.4,"Cadena mayor")]},
 "S3": {0: [("k",-30,-34,8,54,"Roca"),("h",-30,-33,5,7,"")]+[("c",x,n,1.0,"b") for x,n in ((-19,-31),(-16.5,-28),(-20.5,-25),(-17,-21),(-20,-6),(-16.5,-2),(-20,4),(-17,10))]+[("t",-18,15,"Lecho seco")], 1: [("k",-30,-34,8,54,"Roca"),("h",-30,-34,4,6,""),("h",-30,0,8,4,"Nicho")], 2: [("k",-30,-34,8,54,"Roca"),("h",-30,15.4,8,4.6,""),("r",-16,-6,2,7,"")], 3: [("k",-30,-34,8,54,"Roca"),("r",-22,17,8,3,""),("r",-22,-34,8,3,"")]},
 "S4": {0: [("t",25,-32.6,"Suelo de los topes")]+[("c",x,n,.6,"b") for x,n in ((18,-26),(21,-22),(19,-18),(22,-14),(20,-10),(23,-6))], 1: [("r",14,-34,1.8,54,""),("r",34.2,-34,1.8,54,""),("r",28,-34,6,4,"")]+pesas(), 2: [("r",14,-3,4,6,""),("r",33,-12,3,4,""),("r",28,-32,6,3,"")]+pesas(), 3: [("l",25,-33,25,19,1.2,"Viga maestra"),("r",14,-34,1.8,54,"")]+[("l",15,y,35,y,.5,"") for y in (-28,-20,-12,-4,6)]},
 "S5": {0: [("r",-17,-3,3,6,""),("t",-20,11.5,"Lona")], 1: [("l",-24,y,-15,y,.18,"") for y in (-9,-12,-15,-18)]+[("r",-25,-25,11,4,"")], 2: [("l",-24,y,-15,y,.18,"") for y in (-10,-13,-16,-6)]+[("r",-25,-25,2,38,""),("p",-24.6,-10,.4,8)], 3: [("c",-19.5,4,4,"h"),("t",-19.5,4,"Óculo"),("r",-25,-25,1.2,38,""),("r",-25,-25,11,2.4,"")]},
 "S6": {0: [("r",14,-3,3,6,""),("e",20,-10),("r",14,-25,11,2,"")], 1: [("r",23.4,-25,1.6,38,""),("e",18,9),("r",14,10.8,9,2.2,"")], 2: [("r",14,-25,1.6,38,""),("e",21,-14),("r",20,-25,5,3,"")], 3: [("r",23.4,-25,1.6,38,""),("c",19.5,-2,2.4,"h"),("t",19.5,-2,"Lente"),("r",14,10.8,9,2.2,"")]},
 "S7": {i: [("p",a,14.1,b,.8) for a,b in q]+[("p",a,24.1,b,.8) for a,b in w]+m for i,(q,w,m) in enumerate([([(-12,24)],[(-24,14),(4,18)],[("l",-24,19.5,24,19.5,1.6,"Canal")]), ([(-24,10),(6,12)],[(-10,20)],[("c",-8,19,1.6,""),("c",3,20,1.6,"")]), ([(-20,14),(4,16)],[(-24,8),(8,14)],[("r",-25,16,4,6,"")]), ([(-10,20)],[(-6,14)],[("r",-25,21,4,4,""),("r",19,15,6,8,"")])])},
 "P": {0: [("c",0,0,3,"e"),("t",0,-11.6,"Fondo, bajo la arena"),("r",-13,-2,2.4,4,""),("r",10.6,-2,2.4,4,"")], 1: [("c",0,0,12,"a"),("c",0,0,8.5,"h"),("c",0,0,3,"e"),("r",-3,-14,6,2,""),("t",0,-24,"Vestíbulo")]+[("r",x,n,3,2.4,"") for x,n in ((-7,-22),(-1.5,-22),(4,-22),(-7,-28.4),(-1.5,-29),(4,-28.4))], 2: [("c",0,0,12,"a"),("c",0,0,9,"h"),("c",0,0,3,"e"),("l",-12.8,0,-3,0,1.6,""),("r",-13,-16,26,1.6,"")], 3: [("c",0,0,12,"a"),("c",0,0,9.6,"h"),("c",0,0,3,"e")]},
 "C": {0: [("g",-6,24,5.4),("g",5,30,3.6),("c",0,0,5,"h"),("t",0,0,"El Corazón"),("r",-13,-25.6,26,1.2,""),("t",0,-33.5,"Aljibes")], 1: [("g",4,20,4.2),("g",-6,29,3.4)]+[("c",x,n,.9,"") for x in (-9,-3,3,9) for n in (-32,-28,-22,-18)], 2: [("g",-5,20,3),("g",5,27,2.4),("r",-13,34,26,2,"")]+[("c",x,n,.9,"") for x in (-9,-3,3,9) for n in (-32,-28,-22,-18)], 3: [("r",-4,23,7,4,"Mesa del Arquitecto"),("r",-13,34,26,2,""),("r",11,15,2,12,"")]},
 "T": {0: [("r",-37,-37,74,74,"")]+[("w",-30,-30,60,60)]+[("r",x,n,11,11,"") for x in (-39.5,28.5) for n in (-39.5,28.5)], 1: [("r",-30,-30,60,60,""),("w",-26,-26,52,52)], 2: [("r",-26,-26,52,52,""),("w",-16,-16,32,32)], 3: [("r",-16,-16,32,32,""),("r",-7,-7,14,14,"")]}}
def arq(ax, s, i):
    for g in GEO[s].get(i, []):
        k = g[0]; kw = dict(fc=PIE, ec=PI2, lw=.7, zorder=2)
        if k == "r": ax.add_patch(Rectangle(g[1:3], g[3], g[4], **kw)); g[5] and ax.text(g[1]+g[3]/2, g[2]+g[4]/2, g[5], ha="center", va="center", fontsize=5.5, color="#6b5a33", zorder=3)
        if k == "k": ax.add_patch(Rectangle(g[1:3], g[3], g[4], fc="#c9c2b4", ec="#a79f8c", hatch="///", lw=.6, zorder=2)); ax.text(g[1]+g[3]/2, 4+g[2]/9, g[5], ha="center", fontsize=6.5, style="italic", color="#5d5646", zorder=3)
        if k == "h": ax.add_patch(Rectangle(g[1:3], g[3], g[4], fc="#f4eede", ec=MAR, lw=1.2, zorder=3))
        if k == "p": ax.add_patch(Rectangle(g[1:3], g[3], g[4], fc="#b07a3a", ec="none", zorder=3))
        if k == "w": ax.add_patch(Rectangle(g[1:3], g[3], g[4], fc="#efe9da", ec=PI2, lw=.8, hatch="....", zorder=2))
        if k == "c": ax.add_patch(Circle(g[1:3], g[3], **{**kw, **dict(b=dict(fc="#d8cba6"), h=dict(fc="#dfe7ee", ec="#8fa3b8"), e=dict(fc="#b07a3a"), a=dict(fc="#d9c08a")).get(g[4], {})}))
        if k == "g":
            a = [math.pi*j/18 for j in range(36)]; ax.add_patch(Polygon([(g[1]+g[3]*(1 if (j//1)%2 else .86)*math.cos(v), g[2]+g[3]*(1 if j%2 else .86)*math.sin(v)) for j, v in enumerate(a)], fc="#cfa566", ec="#8a6a30", lw=.7, zorder=2)); ax.add_patch(Circle(g[1:3], g[3]*.25, fc=PAP, ec="#8a6a30", zorder=3))
        if k == "e": ax.add_patch(RegularPolygon(g[1:3], 4, radius=1.6, fc="#ffe58a", ec="#b08a00", zorder=3)); ax.text(g[1], g[2]-2.3, "Espejo", ha="center", va="top", fontsize=5.5, color="#7a6200")
        if k == "l": x0,n0,x1,n1,w = g[1:6]; ax.add_patch(Polygon([(x0,n0-w/2),(x1,n1-w/2),(x1,n1+w/2),(x0,n0+w/2)] if x0!=x1 else [(x0-w/2,n0),(x0+w/2,n0),(x1+w/2,n1),(x1-w/2,n1)], fc="#d8c092", ec=PI2, lw=.5, zorder=2)); g[6] and ax.text((x0+x1)/2+(1.4 if x0==x1 else 0), (n0+n1)/2+(0 if x0==x1 else w/2+.3), g[6], ha="center", va="bottom", rotation=90 if x0==x1 else 0, fontsize=5.5, color="#6b5a33", zorder=3)
        if k == "t": ax.text(g[1], g[2], g[3], ha="center", va="center", fontsize=6, style="italic", color="#6b5a33", zorder=3)
def niv(s, h): L = SEC[s][2]; return max([i for i, v in enumerate(L) if v - 1.6 <= h] or [0])
def ficha(ax, x, y, e, fs):
    c = COL[e["cl"]]; ax.plot([x], [y], FOR[e["cl"]], ms=4.6, mfc=c, mec="white", mew=.5, zorder=9)
def etiquetas(ax, pts, fs, lim, ex):
    """coloca los números junto a su marca sin pisarse"""
    puestos = []; w, hh = fs*.050*3.1*ex, fs*.05*1.35*ex
    for x, y, e in sorted(pts, key=lambda q: (-q[1], q[0])):
        best = None
        for r in (1, 1.7, 2.5, 3.5, 4.6):
            for a in (0, 180, 40, 140, -40, -140, 90, -90):
                u, v = x + r*(w*.86)*math.cos(math.radians(a)), y + r*hh*1.05*math.sin(math.radians(a))
                if not (lim[0]+w/2 < u < lim[1]-w/2 and lim[2]+hh/2 < v < lim[3]-hh/2): continue
                if any(abs(u-p) < w and abs(v-q) < hh for p, q in puestos): continue
                if any(abs(u-p) < w*.55 and abs(v-q) < hh*.6 for p, q, _ in pts): continue
                best = (u, v, r); break
            if best: break
        u, v, r = best or (x, y + hh, 1); puestos.append((u, v))
        if r > 1.2: ax.plot([x, u], [y, v], color=COL[e["cl"]], lw=.4, zorder=7)
        ax.text(u, v, e["id"], fontsize=fs, fontweight="bold", color=COL[e["cl"]], ha="center", va="center", zorder=10, bbox=dict(fc="white", ec="none", alpha=.78, pad=.35))
def lamina(s):
    nom, cajas, niveles = SEC[s]; x0 = min(b[0] for b in cajas); x1 = max(b[1] for b in cajas); n0 = min(b[2] for b in cajas); n1 = max(b[3] for b in cajas); h0 = min(b[4] for b in cajas); h1 = max(b[5] for b in cajas)
    A, B = x1-x0, n1-n0; ancho = B if s != "S7" else A; tum = s == "S7"
    if tum: f, ax = plt.subplots(5, 1, figsize=(10.4, 14), gridspec_kw=dict(height_ratios=[1,1,1,1,1.8], hspace=.24)); pl, al = list(ax[:4]), ax[4]
    else:
        f = plt.figure(figsize=(12.6, 12.6 if s in ("T",) else 13.2 if s in ("S1","S2") else 15)); r1, r2 = 2.75*(B+2)/(A+2), min(11*(h1-h0+3)/(B+4), 8); f.set_size_inches(12.6, r1+r2+2.2); g = f.add_gridspec(2, 4, height_ratios=[r1, r2], hspace=.75/((r1+r2)/2), wspace=.05, top=1-1.05/(r1+r2+2.2), bottom=.85/(r1+r2+2.2)); pl = [f.add_subplot(g[0, i]) for i in range(4)]; al = f.add_subplot(g[1, :])
    ex = max(A/2.9, 1)/4.2 if not tum else 50/9.6/4.2*2.3
    if tum: ex = 1.25
    f.suptitle("%s · %s" % (s if s[0]!="S" else "Sala "+s[1], nom), fontsize=19, fontweight="bold", color=MAR, x=.125, ha="left", va="top", y=1-.25/f.get_figheight() if not tum else .925)
    for i, ax in enumerate(pl):
        ax.set_facecolor(PAP)
        for b in cajas:
            if s == "T" or b[4]-2 <= niveles[i] <= b[5]: ax.add_patch(Rectangle((b[0], b[2]), b[1]-b[0], b[3]-b[2], fc="#f4eede" if s != "T" else "none", ec=MAR if s != "T" else "none", lw=2.2, zorder=1))
        arq(ax, s, i); lim = (x0-1, x1+1, n0-1, n1+1)
        for q, k, _, _, p in K.CAM:
            if q != s: continue
            for a, b in zip(p, p[1:]):
                if niv(s, a[2]) == i or niv(s, b[2]) == i: ax.plot([a[0], b[0]], [a[1], b[1]], color=RC[k], lw=1.7, alpha=.9, zorder=5, solid_capstyle="round")
            for a, b in zip(p, p[1:]):
                if b[3] not in ("w", "x") or niv(s, b[2]) != i: continue
                dx, dn = b[0]-a[0], b[1]-a[1]; L = math.hypot(dx, dn); xs, ns = K.PLANOS.get(s) or ([v for c in SEC[s][1] for v in c[:2]], [v for c in SEC[s][1] for v in c[2:4]])
                if b[3] == "w":
                    if abs(dn) > abs(dx): w = min(xs, key=lambda v: abs(v-a[0])); q0, q1 = (w, a[1]), (w, b[1])
                    else: w = min(ns, key=lambda v: abs(v-a[1])); q0, q1 = (a[0], w), (b[0], w)
                else: q0, q1 = (a[0]-dn/L*.9, a[1]+dx/L*.9), (b[0]-dn/L*.9, b[1]+dx/L*.9)
                ax.plot([q0[0], q1[0]], [q0[1], q1[1]], color="#a8642a", lw=4.6, zorder=6, solid_capstyle="butt")
            for a in p:
                if niv(s, a[2]) == i: ax.add_patch(Rectangle((a[0]-.65, a[1]-.65), 1.3, 1.3, fc="white", ec=RC[k], lw=1, zorder=4))
        pts = [(e["x"], e["n"], e) for e in K.S[s] if niv(s, e["h"]) == i]
        for x, y, e in pts: ficha(ax, x, y, e, 6)
        if s != 'T': [ax.add_patch(Rectangle((max(min(x-1.1, x1-2.2), x0), max(min(y-1.1, n1-2.2), n0)), 2.2, 2.2, fc=PIE, ec=PI2, lw=.6, zorder=3)) for x, y, e in pts]
        etiquetas(ax, pts, 6.4, lim, ex*1.05); ax.set_xlim(*lim[:2]); ax.set_ylim(*lim[2:]); ax.set_aspect("equal"); ax.axis("off")
        ax.set_title("Nivel %d · %s m" % (i+1, ("%+d" % niveles[i]).replace("-", "−").replace("+0", "0")), fontsize=11, fontweight="bold", color=MAR, loc="left", pad=3)
        if i == 0: ax.annotate("N", (x0+.8, n1-1), (x0+.8, n1-min(6, B*.45)), ha="center", fontsize=9, fontweight="bold", color=MAR, arrowprops=dict(arrowstyle="-|>", color=MAR, lw=1.4), zorder=12); ax.plot([x0+3, x0+13], [n0+.4]*2, color=MAR, lw=2.4, zorder=12); ax.text(x0+8, n0+1, "10 m", ha="center", fontsize=7, color=MAR, zorder=12)
    u = 0 if tum else 1; U = lambda p: p[u] if tum else p[u]; al.set_facecolor(PAP)
    for b in cajas: a = b[:2] if tum else b[2:4]; al.add_patch(Rectangle((a[0], b[4]), a[1]-a[0], b[5]-b[4], fc="#f4eede", ec=MAR, lw=2, zorder=1))
    if s == "P": al.add_patch(Rectangle((-3, -17), 6, 29, fc="#d8b27a", ec="#8a6a30", zorder=2)); al.text(0, -4, "Eje", ha="center", fontsize=9, color="#5b431a", zorder=3)
    if s == "P": [al.add_patch(Rectangle((-12, v), 24, .9, fc="#d9c08a", ec="#8a6a30", zorder=2)) for v in (0, 12, 24)]
    if s == "S4": [al.plot([y, y], [-10, -20], color="#8a6a30", lw=2, zorder=2) or al.add_patch(Circle((y, -20.5), 1.4, fc="#b07a3a", zorder=2)) for y in (-28,-20,-12,-4,6)]
    a0, a1 = (x0, x1) if tum else (n0, n1)
    for i, v in enumerate(niveles):
        for g in GEO[s].get(i, []):
            if g[0] in "rp" and s not in ("T",): c, w = (g[1], g[3]) if tum else (g[2], g[4]); al.add_patch(Rectangle((c, v-.7), w, .7, fc="#d9c9a0" if g[0] == "r" else "#a8642a", ec=PI2, lw=.6, zorder=2, alpha=.9))
            if g[0] == "c" and g[4] in ("", "b") and s in ("S1", "S2", "S3", "C"): c = g[1] if tum else g[2]; b0 = niveles[i-1] if i else h0; al.add_patch(Rectangle((c-g[3], b0), 2*g[3], v-b0, fc="#eadfc4", ec=PI2, lw=.5, zorder=1.6))
            if g[0] == "g": al.add_patch(Circle((g[2], v+1), g[3], fc="#e0c48e", ec="#8a6a30", lw=.8, alpha=.7, zorder=1.7))
    for e in K.S[s]: q = e["x"] if tum else e["n"]; al.plot([max(a0, q-1.2), min(a1, q+1.2)], [e["h"]-.35]*2, color="#b9a878", lw=2.2, zorder=3)
    for v in niveles: al.plot([a0, a1], [v, v], color=PI2, lw=.8, ls=(0, (5, 4)), zorder=2); al.text(a0-.4, v, ("%+d" % v).replace("-", "−").replace("+0", "0"), ha="right", va="center", fontsize=8, color=MAR)
    for q, k, nm, cd, p in K.CAM:
        if q == s:
            al.plot([U(a) for a in p], [a[2] for a in p], color=RC[k], lw=2.1, zorder=5)
            for a in p: al.add_patch(Rectangle((U(a)-.6, a[2]-.35), 1.2, .35, fc="white", ec=RC[k], lw=.9, zorder=6))
    pts = [((e["x"] if tum else e["n"]), e["h"], e) for e in K.S[s]]
    [ficha(al, *q, 6) for q in pts]; lim = (a0-1, a1+1, h0-1.5, h1+1.5); etiquetas(al, pts, 6.8, lim, (a1-a0)/50*(1.0)); al.set_xlim(a0-3, a1+1); al.set_ylim(h0-1.5, h1+1.5); al.set_aspect("equal"); al.axis("off"); al.set_title("Alzado · mirando al %s" % ("norte" if tum else "oeste, el sur a la izquierda" ), fontsize=11, fontweight="bold", color=MAR, loc="left")
    rs = [r for r in RUTAS if r[0] == s]; ls = [Line2D([], [], color=RC[r[1]], lw=3, label="%s: %s%s" % (RN[r[1]], r[2], " (%s)" % r[3] if r[3] else "")) for r in rs]; it = [Line2D([], [], ls="", marker=FOR[k], color=COL[k], ms=7, label=CLASE[k]) for k in CLASE if any(e["cl"] == k for e in K.S[s])]
    f.legend(handles=ls+it, loc="lower center", ncol=3, fontsize=8.5, frameon=False, bbox_to_anchor=(.5, 0 if not tum else .045)); fin(f, s.lower() + ".jpg", 150)
def reparto():
    P5 = [(-20, "Cota −20 · profundidades"), (3, "Cota +3 · planta de entrada"), (20, "Cota +20 · planta alta"), (38, "Cota +38 · cúpula")]; f, ax = plt.subplots(1, 4, figsize=(15, 4.9), gridspec_kw=dict(wspace=.06))
    for a, (h, t) in zip(ax, P5):
        r = K.media(h) if h > 0 else 37; a.add_patch(Rectangle((-37, -37), 74, 74, fc="#eee7d6", ec=PI2, ls="--")); a.add_patch(Rectangle((-r, -r), 2*r, 2*r, fc="#e3d8bd", ec=MAR, lw=2))
        for s in SEC:
            for b in SEC[s][1]:
                if b[4] <= h <= b[5] and (s != "T" or h > 34 or b[3] == -14): a.add_patch(Rectangle((b[0], b[2]), b[1]-b[0], b[3]-b[2], fc=SC[s], ec=MAR, lw=1.2, alpha=.92)); a.text((b[0]+b[1])/2, (b[2]+b[3])/2, {"P":"Vestíbulo" if b[2] < -14 else "El Pozo","C":"Taller" if h > 0 else "Corazón" if b[1] == 9 else "Aljibes" if b[2] < 0 else "Máquinas","T":"Cúpula" if h > 34 else "Cubiertas"}.get(s, SEC[s][0].replace("Sala de la ", "").replace("Sala del ", "").replace("Nave de los ", "").replace("Torre de la ", "").replace("Galería del ", "").replace("La ", "")), ha="center", va="center", rotation=90 if (b[1]-b[0]) < (b[3]-b[2])*.62 else 0, fontsize=10.5, fontweight="bold", color=MAR)
        a.set_xlim(-39, 39); a.set_ylim(-39, 39); a.set_aspect("equal"); a.axis("off"); a.set_title(t, fontsize=12.5, fontweight="bold", color=MAR)
    fin(f, "reparto.jpg", 150)
def seccion():
    f, a = plt.subplots(figsize=(13, 13.4)); a.set_facecolor(PAP); a.add_patch(Rectangle((-46, -34), 92, 34, fc="#d6c7a6", ec="none"))
    for r, h, t in ((37,0,12),(30,12,12),(26,24,10),(16,34,8),(7,42,11)): a.add_patch(Rectangle((-r, h), 2*r, t, fc="#e9dfc6", ec=MAR, lw=2))
    for x in (-34, 34): a.add_patch(Rectangle((x-5.5, 0), 11, 21, fc="#dccfae", ec=MAR, lw=1.4, zorder=0))
    for s in SEC:
        if s in ("S7", "T"): continue
        for b in SEC[s][1]:
            if s in ("P", "C") and b[2] in (-36, 14): continue
            a.add_patch(Rectangle((b[0], b[4]), b[1]-b[0], b[5]-b[4], fc=SC[s], alpha=.38, ec=MAR, lw=1.5, zorder=2)); a.text(b[0]+.5, b[5]-(.5 if s not in ("S1", "S2") else 1.9), SEC[s][0].replace("Torre de la Altura", "La Altura").replace("Sala del Vuelo", "El Vuelo").replace("Nave de los ", "") if s not in "PC" else "El Pozo" if s == "P" else "El Corazón", va="top", fontsize=10.5, fontweight="bold", color=MAR, zorder=8)
    a.add_patch(Rectangle((-22, 24.5), 44, 9, fc="none", ec=SC["S7"], lw=2.4, ls="--", zorder=3)); a.text(0, 26, "Galería del Trazo (detrás)", ha="center", fontsize=10, color="#a83a2c", fontweight="bold", zorder=8)
    a.add_patch(Rectangle((-3, -17), 6, 29, fc="#c9985a", ec="#7a5a20", zorder=3)); a.text(0, 5, "Eje", ha="center", fontsize=11, fontweight="bold", zorder=8)
    [a.add_patch(Rectangle((-12, v), 24, .8, fc="#b8862f", ec="#7a5a20", zorder=4)) for v in (0, 12, 24)]
    for q, k, _, _, p in K.CAM:
        if q in ("S1","S2","S3","S4","S5","S6","P"): a.plot([w[0] for w in p], [w[2] for w in p], color=RC[k], lw=1.7, zorder=5)
    for t, x, y, X, Y in (("La Chimenea", -18, -11, -18, -5), ("La Cadena Mayor", 24, -11, 24, -5), ("Hueco de las\nGolondrinas", -20, 13, -20, 10), ("Tiro del\nAscensor", 20, 13, 20, 10)): a.annotate("", (X, Y), (x, y), arrowprops=dict(arrowstyle="<|-|>", color="#17865a", lw=3), zorder=9); a.text(x-1 if x < 0 else x+1, (y+Y)/2, t, ha="right" if x < 0 else "left", va="center", fontsize=8.5, color="#0f6a45", fontweight="bold", zorder=9, bbox=dict(fc="white", ec="none", alpha=.75, pad=1))
    for v in (-32, -17, 0, 12, 24, 34, 42, 53): a.plot([39.5 if v > 21 or v <= 0 else 40.5, 42], [v, v], color=MAR, lw=1); a.text(42.6, v, ("%+d m" % v).replace("-", "−").replace("+0", "0"), va="center", fontsize=10, color=MAR)
    a.text(0, 47, "Linterna", ha="center", fontsize=10.5, fontweight="bold"); a.text(0, 38, "Cúpula y Sala\ndel Arquitecto", ha="center", va="center", fontsize=10, fontweight="bold")
    a.legend(handles=[Line2D([], [], color=RC[k], lw=3, label=RN[k]) for k in RC]+[Line2D([], [], color="#17865a", lw=3, label="Atajo que se abre")], loc="upper left", fontsize=10, frameon=False); a.set_xlim(-46, 50); a.set_ylim(-34, 55); a.set_aspect("equal"); a.axis("off"); fin(f, "seccion.jpg", 140)
def mandos():
    L = [e for e in EL if K.combo(e) >= 2]; f, a = plt.subplots(figsize=(13, 8.6)); a.set_facecolor(PAP); M = [("ag","Agua","#1c9be0"),("ej","Eje","#b07a3a"),("gi","Anillos","#8a5a9e"),("lu","Luz","#e0a800")]; TX = {"ag":dict(B="Balanza",R="Reloj",T="Torre"),"ej":{"-17":"−17","0":"0","12":"+12"},"gi":{"0":"Altura","1":"Vuelo"},"lu":dict(G="Garganta",V="Vuelo",T="Trazo")}
    for j, (k, t, c) in enumerate(M): a.add_patch(Rectangle((8.2+j*2.6, len(L)+.15), 2.4, .95, fc=c, ec="none")); a.text(9.4+j*2.6, len(L)+.62, t, ha="center", va="center", fontsize=14, fontweight="bold", color="white" if k != "lu" else MAR)
    for i, e in enumerate(sorted(L, key=lambda e: (-K.combo(e), e["cl"], e["id"]))):
        y = len(L)-1-i; a.add_patch(Rectangle((0, y+.06), 18.6, .88, fc="#f1ead8" if i % 2 else "#f8f3e6", ec="none")); a.plot([.4], [y+.5], FOR[e["cl"]], color=COL[e["cl"]], ms=9); a.text(.9, y+.5, "%s  %s" % (e["id"], e["nom"]), va="center", fontsize=11.5, color=MAR, fontweight="bold")
        for q in e["cond"].split(","):
            for j, (k, t, c) in enumerate(M):
                if q.startswith(k): a.add_patch(Rectangle((8.35+j*2.6, y+.16), 2.1, .68, fc=c, ec="none", alpha=.9)); a.text(9.4+j*2.6, y+.5, TX[k][q.split("=")[1]], ha="center", va="center", fontsize=11.5, color="white" if k != "lu" else MAR, fontweight="bold")
    a.set_xlim(0, 18.7); a.set_ylim(-.2, len(L)+1.3); a.axis("off"); fin(f, "mandos.jpg", 140)
def secretos():
    CR = [(-31, -8.01, "De −32 a −8 m"), (-8, 11.5, "De −8 a +11 m"), (11.6, 34, "De +12 a +34 m"), (34, 54, "Cúpula y Linterna")]; f, ax = plt.subplots(2, 2, figsize=(12.4, 13), gridspec_kw=dict(wspace=.03, hspace=.09)); TT = [e for e in EL if e["cl"] in "XKR"]
    for i, (a, (h0, h1, t)) in enumerate(zip(ax.flat, CR)):
        r = [37, 37, 38, 16][i]; a.add_patch(Rectangle((-r, -r), 2*r, 2*r, fc="#efe8d6", ec=PI2, lw=1))
        for s in SEC:
            for b in SEC[s][1]:
                if b[4] < h1 and b[5] > h0 + 1 and s != "T": a.add_patch(Rectangle((b[0], b[2]), b[1]-b[0], b[3]-b[2], fc=SC[s], ec=MAR, lw=1, alpha=.28))
        pts = [(e["x"], e["n"], e) for e in TT if (h0 <= e["h"] or i == 0) and e["h"] < h1]; [ficha(a, *q, 6) for q in pts]; etiquetas(a, pts, 6.8, (-39, 39, -39, 39), 1.55); a.set_xlim(-39, 39); a.set_ylim(-39, 39); a.set_aspect("equal"); a.axis("off"); a.set_title(t, fontsize=13, fontweight="bold", color=MAR)
    f.legend(handles=[Line2D([], [], ls="", marker=FOR[k], color=COL[k], ms=9, label="%s (%d)" % (CLASE[k], K.C[k])) for k in "XKR"], loc="lower center", ncol=3, fontsize=11, frameon=False, bbox_to_anchor=(.5, .07)); fin(f, "secretos.jpg", 135)
def curva():
    ORD = [("Vestíbulo", ["D28"]), ("Salto", ["D01","D02","D03"]), ("Balanza", ["D05","D06","D07"]), ("Arena", ["F1"]), ("Garganta", ["D09","D10","D11"]), ("Péndulos", ["D13","D14","D15"]), ("Eje", ["D29","F2"]), ("Vuelo", ["D17","D18","D19"]), ("Altura", ["D21","D22","D23","F3"]), ("Cuñas", ["Z02","Z04","Z06","Z08","D31"]), ("Trazo", ["D25","D26","F4"]), ("Derrumbe", ["F5"])]; B = {e["id"]: e for e in EL}
    f, a = plt.subplots(figsize=(13, 3.6)); a.set_facecolor(PAP); x = 0; X = []; Y = []
    for i, (t, l) in enumerate(ORD):
        a.add_patch(Rectangle((x-.5, 0), len(l), 5.4, fc="#efe6d0" if i % 2 else PAP, ec="none")); a.text(x-.5+len(l)/2, 5.05, t, ha="center", va="center", fontsize=8.4, fontweight="bold", color=MAR, rotation=0 if len(l) > 1 else 90, linespacing=.9) if len(l) > 1 else a.text(x, .28, t, ha="center", va="bottom", fontsize=8.4, fontweight="bold", color=MAR, rotation=90)
        for k in l: X.append(x); Y.append(B[k]["dif"]); x += 1
    a.plot(X, Y, color="#1c6fd6", lw=2.4, marker="o", ms=7, mfc="white", mew=2, zorder=5); a.set_ylim(0, 5.4); a.set_xlim(-.5, x-.5); a.set_yticks([1,2,3,4,5]); a.set_ylabel("Dificultad", fontsize=10); a.set_xticks([]); a.grid(axis="y", color="#d6ccb4", lw=.7); [a.spines[k].set_visible(False) for k in a.spines]; fin(f, "curva.jpg", 150); assert {k for _, l in ORD for k in l} == {e["id"] for e in EL if "!" in e["m"]}, {e["id"] for e in EL if "!" in e["m"]} ^ {k for _, l in ORD for k in l}
if __name__ == "__main__":
    q = sys.argv[1:] or list(SEC) + ["reparto", "seccion", "mandos", "curva", "secretos"]
    for k in q: lamina(k) if k in SEC else globals()[k]()
