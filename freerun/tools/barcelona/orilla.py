"""Distancia a la línea de agua en las playas, para la espuma, la arena mojada y el agua que transparenta (sombreadores aigua y arena).
Sale mapa_orilla.png: 128 = la línea; +8 por metro hacia el mar, -8 por metro hacia la arena seca; 255 mar sin playa cerca, 0 tierra adentro. uso: orilla.py malla.npz carpeta_del_mapa"""
import sys, json, math, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
M = np.load(sys.argv[1], allow_pickle=True); A = sys.argv[2].rstrip('/'); m = json.load(open(A+'/distrito.json')); X0, Z0, LAD = m['mapa']['x'] if isinstance(m['mapa'], dict) else m['mapa'][0], m['mapa']['z'] if isinstance(m['mapa'], dict) else m['mapa'][1], m['mapa']['lado'] if isinstance(m['mapa'], dict) else m['mapa'][2]; N = 1024
if m.get('mar') is None: print(A.split('/')[-1], 'sin mar (un estanque no tiene olas)'); sys.exit()
def tris(mat):
    for k in M.files:
        if k.endswith('|'+mat+'|v'):
            v = np.asarray(M[k], float).reshape(-1, 3); t = np.asarray(M[k[:-1]+'t'], int).reshape(-1, 3)
            if len(t): yield v[t]
ag = [t for t in tris('aigua')]
if not ag: print(A.split('/')[-1], 'sin mar'); sys.exit()
niv = float(np.median(np.concatenate([t[:, :, 1].ravel() for t in ag]))); H = np.full((N, N), np.nan); k = N/LAD
for t in tris('arena'):
    for q in t:
        x, y, z = (q[:, 0]-X0)*k, q[:, 1], (q[:, 2]-Z0)*k; a, b = int(max(0, x.min()-.5)), int(min(N-1, x.max()+.5)); c, d = int(max(0, z.min()-.5)), int(min(N-1, z.max()+.5))
        if a > b or c > d: continue
        D = (x[1]-x[0])*(z[2]-z[0])-(x[2]-x[0])*(z[1]-z[0])
        if abs(D) < 1e-9: continue
        gx, gz = np.meshgrid(np.arange(a, b+1)+.5, np.arange(c, d+1)+.5); u = ((gx-x[0])*(z[2]-z[0])-(x[2]-x[0])*(gz-z[0]))/D; w = ((x[1]-x[0])*(gz-z[0])-(gx-x[0])*(z[1]-z[0]))/D; e = .03
        d0 = (u >= -e) & (w >= -e) & (u+w <= 1+e); h = y[0]+u*(y[1]-y[0])+w*(y[2]-y[0]); s = H[c:d+1, a:b+1]; s[d0] = np.fmax(s[d0], h[d0])
mar = Image.new('L', (N, N), 0); dr = ImageDraw.Draw(mar)
for t in ag:
    for q in t: dr.polygon([((p[0]-X0)*k, (p[2]-Z0)*k) for p in q], fill=1)
mar = np.asarray(mar) > 0; seca = np.isfinite(H) & (H > niv+.01); moja = mar & ~seca
if seca.sum() < 20: print(A.split('/')[-1], 'mar sin playa'); sys.exit()
dm = ndi.distance_transform_edt(~seca)/k; ds = ndi.distance_transform_edt(~moja)/k      # metros a la arena seca y al agua
v = np.where(seca, -(ds-.5/k), np.where(moja, dm-.5/k, 16)); nada = ~seca & ~moja; v[nada] = -np.minimum(ds[nada], 16); v = ndi.gaussian_filter(np.clip(v, -16, 16), .8)      # lo que no es arena ni agua es tierra seca
Image.fromarray(np.clip(128+v*8, 0, 255).astype(np.uint8)).save(A+'/mapa_orilla.png'); print(A.split('/')[-1], 'nivel %.2f, orilla de %d m' % (niv, (np.abs(v) < 1/k).sum()/k/2))
