"""Lo que se ve alrededor de la zona, de verdad: el monte con su relieve (MDT del IGN), su color (foto aérea ICGC), las copas (láser ICGC) y los edificios de fuera (OpenStreetMap)
con su altura. No se pisa: es paisaje en la malla lejana. Datos en vista/ (mdt, alt, orto, ed). Todo a su sitio y a su tamaño."""
import os, json, math, numpy as np, shapely
from shapely.geometry import box, Polygon, Point
from PIL import Image
def hay(): return bool(os.environ.get('VISTA')) and os.path.exists(os.environ['VISTA']+'/mdt_'+os.environ.get('VISTAN', 'mj')+'.tif')
def monta(D, R):
    """R = radio de la escena lejana (dentro del horizonte dibujado)."""
    V, N = os.environ['VISTA']+'/', os.environ.get('VISTAN', 'mj'); T = Image.open(V+f'mdt_{N}.tif'); A = np.array(T).astype(float); sc, tp = T.tag_v2[33550], T.tag_v2[33922]; al, oo = np.load(V+f'alt_{N}.npz'), np.load(V+f'orto_{N}.npz'); zona = D.zona; cx, cz = zona.centroid.x, zona.centroid.y
    def geo(x, z): n = -np.asarray(z, float); x = np.asarray(x, float); e = x*D.COSG+n*D.SENG; no = -x*D.SENG+n*D.COSG; return no/D.KY+D.CLA, e/D.KX+D.CLO
    def lee(im, la, lo, la1, lo0, dla, dlo): i, j = np.clip((la1-la)/dla, 0, im.shape[0]-1.01), np.clip((lo-lo0)/dlo, 0, im.shape[1]-1.01); i0, j0 = i.astype(int), j.astype(int); fi, fj = i-i0, j-j0; fi, fj = (fi[..., None], fj[..., None]) if im.ndim == 3 else (fi, fj); return (im[i0, j0]*(1-fi)+im[i0+1, j0]*fi)*(1-fj)+(im[i0, j0+1]*(1-fi)+im[i0+1, j0+1]*fi)*fj
    f0 = D.suelo(np.array([cx]), np.array([cz])); la, lo = geo(np.array([cx]), np.array([cz])); dy = float(f0[0]-lee(A, la, lo, tp[4], tp[3], sc[1], sc[0])[0]); b_ = np.array(shapely.segmentize(zona.exterior, 15).coords); la, lo = geo(b_[:, 0], b_[:, 1]); dif = D.suelo(b_[:, 0], b_[:, 1])-lee(A, la, lo, tp[4], tp[3], sc[1], sc[0]); dy = float(np.median(dif))      # las dos medidas del relieve, a la misma cota
    def cota(x, z): la, lo = geo(x, z); return lee(A, la, lo, tp[4], tp[3], sc[1], sc[0])+dy
    from scipy import ndimage as ndi
    Hh = al['h'].astype(np.float32); im = oo['im'].astype(np.float32); g3 = ndi.uniform_filter(im, (5, 5, 1)); r, g, b = (g3[..., k] for k in range(3)); verde = (g > r*.92) & (g > b*1.05) & (g3.sum(2) < 440); hh = np.asarray(Image.fromarray(Hh).resize((im.shape[1], im.shape[0]), Image.BILINEAR))
    ed = []; dd = json.load(open(V+f'ed_{N}.json'))['elements'] if os.path.exists(V+f'ed_{N}.json') else []
    ofs = lambda M, la, lo: M[np.clip(((float(oo['lat1'])-la)/float(oo['dla'])).astype(int), 0, M.shape[0]-1), np.clip(((lo-float(oo['lon0']))/float(oo['dlo'])).astype(int), 0, M.shape[1]-1)]
    color = lambda q: np.clip(q/255.*1.12+.05, .02, 1)
    zi = zona.buffer(-1.0); shapely.prepare(zi)
    for e in dd:
        for p in D.polys(e):
            p = D.xz(p).buffer(0).simplify(.6)
            if p.geom_type != 'Polygon' or p.area < 25 or p.intersects(zona.buffer(1)) or p.centroid.distance(Point(cx, cz)) > R-20: continue
            ed.append(p); q = p.buffer(-1.5); q = p if q.is_empty else q; x0, z0, x1, z1 = q.bounds; gx, gz = np.meshgrid(np.linspace(x0, x1, 9), np.linspace(z0, z1, 9)); ok = shapely.contains_xy(q, gx.ravel(), gz.ravel()); gx, gz = (gx.ravel()[ok], gz.ravel()[ok]) if ok.any() else (np.array([q.centroid.x]), np.array([q.centroid.y])); la, lo = geo(gx, gz); h = float(np.percentile(ofs(hh, la, lo), 60)); h = h if h > 2.6 else 3.2; co = np.median(ofs(im, la, lo), 0); y = float(cota(p.centroid.x, p.centroid.y)); c = np.array(p.exterior.coords); y0 = float(cota(c[:, 0], c[:, 1]).min())-1; vv, tr = D.tria(p); K = (D.FK, 'real', 'base', 'vista'); t = [(i, k, j) if np.cross(np.r_[vv[j]-vv[i], 0], np.r_[vv[k]-vv[i], 0])[2] > 0 else (i, j, k) for i, j, k in tr]
            D.add(K, [(float(a[0]), y+h, float(a[1])) for a in vv], t, tuple(float(w) for w in color(co))); mu = tuple(float(w) for w in color(np.clip(co*.35+np.array([205, 190, 165])*.62, 0, 245)))
            for a, b2 in zip(c[:-1], c[1:]):
                L = math.dist(a, b2)
                if L < .3: continue
                u = (b2-a)/L; n = np.array([u[1], -u[0]]); n = n if not p.contains(Point((a+b2)/2+n*.1)) else -n; vs = [(a[0], y0, a[1]), (b2[0], y0, b2[1]), (b2[0], y+h, b2[1]), (a[0], y+h, a[1])]; vs = [tuple(map(float, w)) for w in vs]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); D.add(K, vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], mu)
    K = (D.FK, 'real', 'base', 'vista'); G = D.G[K]; nT = 0
    def malla(x, z, y, t, c):
        b0 = len(G[0])//3; G[0].extend(np.c_[x, y, z].astype(float).ravel().tolist()); G[1].extend((np.asarray(t)+b0).ravel().tolist()); G[2].extend(np.c_[c, np.ones(len(x))].astype(float).ravel().tolist())
    D.add(K, [(cx, -400., cz)]*3, [(0, 1, 2)], (0, 0, 0)) if not len(G[0]) else None
    for P, r0, r1 in ((8.0, 0, 160), (16.0, 160, 1e9)):      # cerca del borde, malla más fina
        n = int(R/16)+1; M = int(n*16/P); q = np.arange(-M, M)*P; X, Z = np.meshgrid(cx+q, cz+q); ce = np.c_[(X+P/2).ravel(), (Z+P/2).ravel()]; bl = np.c_[(np.floor((ce[:, 0]-cx)/16)*16+8+cx), (np.floor((ce[:, 1]-cz)/16)*16+8+cz)]; d = shapely.distance(zona, shapely.points(bl)); ok = (d >= r0) & (d < r1) & (np.hypot(bl[:, 0]-cx, bl[:, 1]-cz) < R-8); ce = ce[ok]; cel = shapely.box(ce[:, 0]-P/2, ce[:, 1]-P/2, ce[:, 0]+P/2, ce[:, 1]+P/2); den, toca = shapely.within(cel, zi), shapely.intersects(cel, zi)
        def alto(x, z, cop=True):
            y = cota(x, z); dz = shapely.distance(zona, shapely.points(np.c_[x, z])); la, lo = geo(x, z)
            if cop and P > 9: y = y+np.where(ofs(verde, la, lo), np.minimum(ofs(hh, la, lo), 14), 0)*np.clip((dz-30)/60, 0, 1)*.8
            return y-.35*np.clip(1-dz/6, 0, 1)-.15
        def tono(x, z): la, lo = geo(x, z); q = np.minimum(color(ofs(g3, la, lo)), .60); return q*.6+np.array([.40, .41, .28])*.4      # sin los blancos sueltos de un tejado o un coche
        ll = ~toca; C = ce[ll]; h_ = P/2; X4 = np.stack([C[:, 0]-h_, C[:, 0]-h_, C[:, 0]+h_, C[:, 0]+h_], 1).ravel(); Z4 = np.stack([C[:, 1]-h_, C[:, 1]+h_, C[:, 1]+h_, C[:, 1]-h_], 1).ravel(); kk = np.round(np.c_[X4, Z4]*4).astype(np.int64); _, pri, inv = np.unique(kk, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); ux, uz = X4[pri], Z4[pri]; i = np.arange(len(C))*4; t = np.r_[np.c_[i, i+1, i+2], np.c_[i, i+2, i+3]]; malla(ux, uz, alto(ux, uz), inv[t], tono(ux, uz)); nT += len(t)
        for k in np.nonzero(toca & ~den)[0]:
            for p in D.piezas(cel[k].difference(zi), .05):
                vv, tr = D.tria(p); t = [(i, k_, j) if np.cross(np.r_[vv[j]-vv[i], 0], np.r_[vv[k_]-vv[i], 0])[2] > 0 else (i, j, k_) for i, j, k_ in tr]; malla(vv[:, 0], vv[:, 1], alto(vv[:, 0], vv[:, 1]), t, tono(vv[:, 0], vv[:, 1])); nT += len(t)
    # copas sueltas en los primeros 190 m: donde el láser y la foto ven árbol
    rn = np.random.default_rng(7); x0, z0, x1, z1 = zona.buffer(190).bounds; X, Z = np.meshgrid(np.arange(x0, x1, 7.0), np.arange(z0, z1, 7.0)); X, Z = X.ravel()+rn.uniform(-2.4, 2.4, X.size), Z.ravel()+rn.uniform(-2.4, 2.4, X.size); d = shapely.distance(zona, shapely.points(np.c_[X, Z])); la, lo = geo(X, Z); hc = ofs(hh, la, lo); eu = shapely.union_all(ed).buffer(2) if ed else Polygon(); shapely.prepare(eu); ok = (d > 3.5) & (d < 190) & ofs(verde, la, lo) & (hc > 3) & ~shapely.contains_xy(eu, X, Z); X, Z, hc = X[ok], Z[ok], np.clip(hc[ok], 4, 17); Y = cota(X, Z); co = color(ofs(g3, la[ok], lo[ok])); na = 0; J = 7; an = np.arange(J)*2*math.pi/J
    KC = (D.FK, 'real', 'base', 'vistacopa'); D.add(KC, [(cx, -400., cz)]*3, [(0, 1, 2)], (0, 0, 0)); G = D.G[KC]      # las copas llevan en el color su dirección, para que el sombreador las redondee
    for x, z, y, h, c in zip(X, Z, Y, hc, co):
        r_ = min(4.8, 1.6+h*.28)*rn.uniform(.8, 1.15); gi = rn.uniform(0, 1); V_ = []; W_ = []
        for fr, fh, lu in ((.55, .28, .55), (1.0, .55, .85), (.66, .86, 1.1)): w = an+gi+fr; k = r_*fr*rn.uniform(.78, 1.16, J); V_.append(np.c_[x+k*np.cos(w), np.full(J, y+h*fh)+rn.uniform(-.06, .06, J)*h, z+k*np.sin(w)]); W_.append(np.tile(c*lu, (J, 1)))
        V_.append([[x, y+h, z]]); W_.append([c*1.2]); V_, W_ = np.vstack(V_), np.vstack(W_); t = [q_ for a in (0, 1) for j in range(J) for q_ in ((a*J+j, a*J+J+j, a*J+(j+1) % J), (a*J+(j+1) % J, a*J+J+j, a*J+J+(j+1) % J))]+[(2*J+j, 3*J, 2*J+(j+1) % J) for j in range(J)]; nn_ = V_-np.array([x, y+h*.42, z]); nn_[:, 1] *= 1.15; nn_ /= np.linalg.norm(nn_, axis=1)[:, None]; malla(V_[:, 0], V_[:, 2], V_[:, 1], t, nn_*.5+.5); na += 1
    D.est['paisaje real: edificios de fuera'] += len(ed); D.est['paisaje real: árboles de fuera'] += na; D.est['paisaje real: triángulos de monte'] += nT; ang = np.linspace(0, 2*math.pi, 90); return float(cota(cx+R*np.cos(ang), cz+R*np.sin(ang)).min())
