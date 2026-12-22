"""Plano de la entrada norte y del foso. python3 dibujar_entrada.py entrada.json salida.png (el json lo escribe estudio_entrada.js)"""
import json, sys, numpy as np, matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap, LightSource
from matplotlib.lines import Line2D
o = json.load(open(sys.argv[1])); A = np.array(o['A']).reshape(o['H'], o['W']); ex = [o['X0'], o['X0'] + o['W'], o['N0'], o['N0'] + o['H']]
cm = LinearSegmentedColormap.from_list('t', ['#5b7f86', '#8a9a72', '#c9b886', '#dcc79a', '#c98f68', '#8f5a45']); cm.set_bad('#dfeaf0')
f, a = plt.subplots(figsize=(13, 9.6)); a.imshow(LightSource(315, 50).shade(np.clip(A, -26, 34), cm, vert_exag=1.5, blend_mode='soft', vmin=-26, vmax=34), origin='lower', extent=ex)
g = np.radians(np.arange(0, 361)); d = np.abs((np.degrees(g) % 360) - 180); t = np.clip((d - 20) / 32, 0, 1); k = 1 - t * t * (3 - 2 * t)
for L, c, s in ((14, '#ffffff', '-'), (30, '#ffd21f', '-'), (46, '#d8261c', '--')): r = 34 + (L - 14) * k; a.plot(r * np.cos(g), r * np.sin(g), s, c=c, lw=2.6)
an = plt.Circle((-78, 26), 15.4, fill=False, ec='#3b2a1e', lw=2); a.add_patch(an)
def ruta(caso, a_, c, s='-'): l = np.array(o['casos'][caso][a_]['l']); a.plot(l[:, 0], l[:, 1], s, c='white', lw=6, alpha=.75); a.plot(l[:, 0], l[:, 1], s, c=c, lw=3.2)
ruta('Hoy, puente en pie', 'Plaza del Templo', '#1f6feb'); ruta('Muralla cerrada, puente en pie', 'Plaza del Templo', '#0a2a5e')
m = np.array(o['MU']); a.plot(m[:, 0], m[:, 1], c='#2a1c14', lw=8, solid_capstyle='round'); a.plot(m[:, 0], m[:, 1], c='#f2e2ba', lw=4.5); a.plot([-54], [53], 's', c='#ffd21f', mec='#2a1c14', ms=13)
for n, x, y, dx, dy in (('Llegada', -146, 38, 0, 9), ('Puerta del Norte', -54, 53, -37, 4), ('Coloso', -62, 66, -20, 8), ('Coloso', -46, 40, 12, 9), ('Anfiteatro', -78, 26, -4, -20), ('Plaza del Templo', 0, 48, 24, 5), ('Templo', 0, 90, 0, 0), ('Foro', 8, 0, 0, 0), ('Ciudad', 80, -30, 0, 0), ('Santuario', 112, 112, 0, 0), ('Lago', -84, -99, 0, 0)):
    a.text(x + dx, y + dy, n, ha='center', va='center', fontsize=12, weight='bold', color='#10233f', bbox=dict(fc='white', ec='none', alpha=.82, pad=2.5))
a.legend(handles=[Line2D([], [], c='#1f6feb', lw=4, label='Camino directo al Templo: %d m' % o['casos']['Hoy, puente en pie']['Plaza del Templo']['m']), Line2D([], [], c='#0a2a5e', lw=4, label='Con la puerta cerrada, por el puente: %d m' % o['casos']['Muralla cerrada, puente en pie']['Plaza del Templo']['m']), Line2D([], [], c='#cdb98c', lw=5, label='Muralla con la Puerta del Norte'), Line2D([], [], c='white', lw=3, label='Foso con puente de 14 m'), Line2D([], [], c='#ffd21f', lw=3, label='Foso con puente de 30 m'), Line2D([], [], c='#d8261c', lw=3, ls='--', label='Foso con puente de 46 m')], loc='lower right', fontsize=11, facecolor='#b9c4c9')
a.set_xlim(-170, 175); a.set_ylim(-120, 150); a.axis('off'); f.tight_layout(pad=.3); f.savefig(sys.argv[2], dpi=130)
