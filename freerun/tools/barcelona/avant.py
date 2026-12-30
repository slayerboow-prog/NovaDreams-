"""Familiar alemán de 2006 a medida (4,586 x 1,772 x 1,427 m; batalla 2,643). Sin logotipos.
Superficie curva continua con normales analíticas; ventanas, ópticas, parrilla, pasos de rueda y juntas se recortan sobre ella.
Uso: avant.py props.npz [nombre] [detalle 0|1]"""
import sys, math, collections, numpy as np, mapbox_earcut as ear
from scipy.interpolate import PchipInterpolator as Pch
from scipy.spatial import cKDTree
from shapely.geometry import Polygon, Point, LineString, box
from shapely import affinity
from shapely.ops import unary_union
npz = sys.argv[1]; NOM = sys.argv[2] if len(sys.argv) > 2 else 'a4'; FINO = len(sys.argv) < 4 or sys.argv[3] == '1'
G = {}; KQ = 1.0 if FINO else .38
PAL = {k: i for i, k in enumerate(('goma', 'cromo', 'negro', 'llanta', 'asiento', 'placa', 'azul', 'reflector', 'ambar', 'freno', 'disco', 'niebla', 'oscuro', 'rojo', 'faro_int'))}
def emite(m, v, n, t, uv=None):
    if m in PAL: uv = np.tile(((PAL[m]+.5)/16, 0), (len(v), 1)); m = 'c_piezas'
    g = G.setdefault(m, [[], [], [], [], 0]); g[0].append(np.asarray(v, float)); g[1].append(np.asarray(n, float)); g[2].append(np.asarray(t, int).reshape(-1, 3)+g[4]); g[3].append(np.zeros((len(v), 2)) if uv is None else np.asarray(uv, float)); g[4] += len(v)
def orienta(v, n, t):
    v = np.asarray(v, float); t = np.asarray(t, int); w = np.cross(v[t[:,1]]-v[t[:,0]], v[t[:,2]]-v[t[:,0]]); m = np.asarray(n)[t].mean(1); f = (w*m).sum(1) < 0; t = t.copy(); t[f] = t[f][:, ::-1]; return t
def pon(m, v, n, t, uv=None): emite(m, v, n, orienta(v, n, t), uv)
def rejilla(m, P, cerrada=False, inv=False, uv=None):
    """Malla de una rejilla de puntos [i][j] con normales suaves"""
    P = np.asarray(P, float); a, b = P.shape[:2]; du = np.gradient(P, axis=0)
    dv = (np.roll(P, -1, 1)-np.roll(P, 1, 1)) if cerrada else np.gradient(P, axis=1)
    n = np.cross(du, dv); n /= np.linalg.norm(n, axis=2, keepdims=True)+1e-12; n = -n if inv else n
    q = [(i*b+j, (i+1)*b+j, (i+1)*b+(j+1)%b, i*b+(j+1)%b) for i in range(a-1) for j in range(b if cerrada else b-1)]
    pon(m, P.reshape(-1, 3), n.reshape(-1, 3), [t for x in q for t in ((x[0], x[1], x[2]), (x[0], x[2], x[3]))], uv)
def torno(m, c, eje, perfil, n=32):
    """Pieza torneada: perfil = [(avance por el eje, radio)]; la normal mira a la izquierda del avance"""
    n = max(13, int(n*KQ)); c, e = np.array(c, float), np.array(eje, float); e /= np.linalg.norm(e); a = np.cross(e, (0, 1, 0) if abs(e[1]) < .9 else (1, 0, 0)); a /= np.linalg.norm(a); b = np.cross(e, a); an = np.arange(n)*2*math.pi/n
    k = np.outer(np.cos(an), a)+np.outer(np.sin(an), b); pr = np.array(perfil, float); d = np.gradient(pr, axis=0); V, N = [], []
    for (x, r), (dx, dr) in zip(pr, d): l = math.hypot(dx, dr)+1e-9; V.append(c+e*x+k*r); N.append(k*(dx/l)-e*(dr/l))
    T = [t for i in range(len(pr)-1) for j in range(n) for t in ((i*n+j, (i+1)*n+j, (i+1)*n+(j+1)%n), (i*n+j, (i+1)*n+(j+1)%n, i*n+(j+1)%n))]
    pon(m, np.vstack(V), np.vstack(N), T)
def tubo(m, pts, r, n=8, chato=1.0):
    n = max(4, int(n*(KQ*.5+.5))); P = np.array(pts, float); D = np.gradient(P, axis=0); D /= np.linalg.norm(D, axis=1, keepdims=True)+1e-12; R = np.broadcast_to(r, len(P)); V = []
    for p, d, rr in zip(P, D, R):
        a = np.cross(d, (0, 1, 0)) if abs(d[1]) < .95 else np.cross(d, (1, 0, 0)); a /= np.linalg.norm(a); b = np.cross(a, d); V.append([p+a*rr*math.cos(k*2*math.pi/n)+b*rr*chato*math.sin(k*2*math.pi/n) for k in range(n)])
    V = np.array(V); c = V.mean(1, keepdims=True); N = V-c; N /= np.linalg.norm(N, axis=2, keepdims=True)+1e-12; L = len(P)
    pon(m, V.reshape(-1, 3), N.reshape(-1, 3), [t for i in range(L-1) for j in range(n) for t in ((i*n+j, (i+1)*n+j, (i+1)*n+(j+1)%n), (i*n+j, (i+1)*n+(j+1)%n, i*n+(j+1)%n))])
    for i, s in ((0, -1), (L-1, 1)): pon(m, V[i], np.tile(D[i]*s, (n, 1)), [(0, j, j+1) for j in range(1, n-1)])
def elip(m, c, r, n=18, k=10, e=1.0, rx=0.0, ry=0.0):
    n, k = max(8, int(n*(KQ*.4+.6))), max(5, int(k*(KQ*.4+.6))); f = lambda q: np.sign(q)*np.abs(q)**e; th = np.linspace(.001, math.pi-.001, k); ph = np.arange(n)*2*math.pi/n
    P = np.array([[(r[0]*f(math.sin(a))*f(math.cos(b)), r[1]*f(math.cos(a)), r[2]*f(math.sin(a))*f(math.sin(b))) for b in ph] for a in th]); N = P/np.array(r)**2; N /= np.linalg.norm(N, axis=2, keepdims=True)
    cx, sx, cy, sy = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry); M = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])@np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]); P = P@M.T+np.array(c); N = N@M.T
    pon(m, P.reshape(-1, 3), N.reshape(-1, 3), [t for i in range(k-1) for j in range(n) for t in ((i*n+j, (i+1)*n+j, (i+1)*n+(j+1)%n), (i*n+j, (i+1)*n+(j+1)%n, i*n+(j+1)%n))])
def caja(m, c, s, rx=0, ry=0):
    for ax in range(3):
        for sg in (-1, 1):
            a, b = [q for q in range(3) if q != ax]; V = np.zeros((4, 3)); V[:, ax] = sg*s[ax]/2; V[:, a] = np.array((-1, 1, 1, -1))*s[a]/2; V[:, b] = np.array((-1, -1, 1, 1))*s[b]/2; n = np.zeros(3); n[ax] = sg
            M = np.array([[math.cos(ry), 0, math.sin(ry)], [0, 1, 0], [-math.sin(ry), 0, math.cos(ry)]])@np.array([[1, 0, 0], [0, math.cos(rx), -math.sin(rx)], [0, math.sin(rx), math.cos(rx)]]); pon(m, V@M.T+np.array(c), np.tile(M@n, (4, 1)), [(0, 1, 2), (0, 2, 3)])
SM = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
# ------------------------------------------------------------------ carrocería
ZF, ZR, RA, RY = 1.385, -1.258, .352, .318
f_ = lambda P: Pch(*zip(*P)); ZMAX = 2.293
TOP = f_([(-2.293,.70),(-2.282,.80),(-2.262,.88),(-2.235,.945),(-2.19,1.000),(-2.10,1.092),(-1.95,1.232),(-1.84,1.322),(-1.76,1.360),(-1.40,1.400),(-.90,1.423),(-.40,1.427),(0,1.416),(.22,1.385),(.40,1.322),(.70,1.172),(1.00,1.005),(1.10,.972),(1.30,.945),(1.55,.918),(1.80,.884),(2.00,.850),(2.12,.822),(2.20,.792),(2.25,.762),(2.28,.732),(2.293,.70)])
SH = f_([(-2.293,.66),(-2.27,.82),(-2.2,.905),(-2.0,.930),(-1.6,.928),(-.5,.914),(.6,.893),(1.05,.880),(1.5,.856),(1.85,.822),(2.05,.795),(2.2,.758),(2.27,.715),(2.293,.67)])
WM = f_([(-1.70,.866),(-1.2,.880),(-.4,.878),(.4,.878),(1.1,.880),(1.5,.872)])
ZD, ZT = 1.50, -1.70; PD, QD, PT_, QT = 2.7, 2.9, 3.3, 3.4
def ancho(z):
    if z > ZD: return WM(1.5)*max(1-((z-ZD)/(ZMAX-ZD))**PD, 0)**(1/QD)
    if z < ZT: return WM(-1.7)*max(1-((ZT-z)/(ZMAX+ZT))**PT_, 0)**(1/QT)
    return float(WM(z))
def chai(L, n=2):
    for _ in range(n):
        o = [L[0]]
        for a, b in zip(L[:-1], L[1:]): o += [a*.75+b*.25, a*.25+b*.75]
        L = o+[L[-1]]
    return L
def seccion(z):
    w, sh, tp = ancho(z), float(SH(z)), float(TOP(z)); gh = max(tp-sh-.03, 0); t = SM(0, 1, min(gh/.26, 1)); be = sh+.026*t+.012*(1-t); yg = tp-.050*t-(1-t)*(.016+.10*(tp-be)); xr = (1-t)*w*.80+t*(w*.965-.290*min(max(yg-be, 0)/.46, 1.05)); xb = w*.905
    L = [(w*.930,.195),(w*.975,.205),(w*.996,.270),(w*1.002,.42),(w,.56),(w*.995,.68),(w*.988,sh-.085),(w*.980,sh-.034),(w*.962,sh-.008),(w*.925,sh+.010*(1-t)+.004),(xb,be),(xb+(xr-xb)*.33,be+(yg-be)*.36),(xb+(xr-xb)*.67,be+(yg-be)*.70),(xr,yg),(xr-.032*t-.10*w*(1-t),yg+.026*t+.35*(tp-yg)*(1-t)),(xr*.62,tp-.010*t-.004),(xr*.30,tp-.001),(0,tp)]
    return chai([np.array(q) for q in L])
fz = np.linspace(0, 1, 27)[1:]; fd = 1-(1-np.sqrt(1-(1-fz)**2)) if 0 else np.sin(np.linspace(math.pi/2, .02, 30))
zd = [ZD+(ZMAX-ZD)*max(1-f**QD, 0)**(1/PD) for f in fd]; zt = [ZT-(ZMAX+ZT)*max(1-f**QT, 0)**(1/PT_) for f in fd]
zs = np.unique(np.round(np.concatenate([np.linspace(ZT, ZD, 74), [z for z in np.linspace(ZD, 2.1, 14)], [z for z in np.linspace(-2.05, ZT, 9)], zd, zt]), 5)); zs = np.array([z for i, z in enumerate(zs) if i == 0 or z-zs[i-1] > 1e-5])
B = np.array([[(p[0], p[1], z) for p in seccion(z)] for z in zs])
def deforma(P):
    x, y, z = P[..., 0].copy(), P[..., 1], P[..., 2].copy(); lado = SM(.60, .80, x)
    for c in (ZF, ZR): d = np.hypot(z-c, y-RY); x = x+.012*lado*np.exp(-((d-RA)/.040)**2)*(y < .82)
    x = x-.011*lado*np.exp(-((y-.55)/.13)**2)*SM(-1.0, -.7, P[..., 2])*(1-SM(.75, 1.0, P[..., 2])); x = x-.020*lado*SM(.32, .20, y)
    r = SM(1.55, 2.2, P[..., 2]); z = z-r*(.22*np.maximum(0, y-.47)+.45*np.maximum(0, .33-y)*1.0-.042*SM(.24, .33, y)*(1-SM(.46, .60, y))); r = SM(-1.95, -2.2, P[..., 2]); yl = .588; z = z+r*(.030*SM(yl-.022, yl+.022, y)-.052*SM(.24, .36, y)*(1-SM(yl-.022, yl+.022, y))+.30*np.maximum(0, .34-y)-.012*np.exp(-((y-(yl-.055))/.030)**2))
    zz_ = P[..., 2]; xl = .36+(2.25-zz_)*.235; y = y+.010*np.exp(-((x-xl)/.040)**2)*SM(2.24, 2.0, zz_)*SM(.98, 1.12, zz_)*(P[..., 1] > .68); xm = x > 0      # nervios del capó
    x = x+.007*lado*np.exp(-((y-(SH(np.clip(zz_, -2.29, 2.29))-.050))/.020)**2)                       # línea de hombro
    return np.stack([x, y, z], -1)
P = deforma(B); ni, nk = P.shape[:2]
def tangente(Q):
    d = np.linalg.norm(np.diff(Q, axis=0), axis=2, keepdims=True)+1e-9; e = np.diff(Q, axis=0)/d; t = np.empty_like(Q); t[0], t[-1] = e[0], e[-1]; t[1:-1] = (e[:-1]*d[1:]+e[1:]*d[:-1])/(d[1:]+d[:-1]); return t
N = np.cross(tangente(P), tangente(P.transpose(1, 0, 2)).transpose(1, 0, 2)); ll = np.linalg.norm(N, axis=2, keepdims=True); N = N/(ll+1e-15)
ce = np.stack([np.zeros((ni, nk)), np.full((ni, nk), .62), np.clip(P[..., 2], -1.6, 1.6)], -1); f = ((P-ce)*N).sum(2) < 0; N[f] *= -1
for i, j in ((0, 2), (1, 2), (ni-1, ni-3), (ni-2, ni-3)): N[i] = N[j]
S3 = N.copy(); S3[1:-1] = N[1:-1]*.5+(N[:-2]+N[2:])*.25; N = S3; N[:, -1, 0] = 0; N[0, :, 0] = N[ni-1, :, 0] = 0; N /= np.linalg.norm(N, axis=2, keepdims=True)
# desarrollo por la planta: s = recorrido desde el centro del morro (o de la zaga) dando la vuelta por la esquina
def planta(sg):
    z = np.concatenate([np.linspace(1.0, 1.5, 30), zd]) if sg > 0 else np.concatenate([np.linspace(-1.0, -1.7, 30), zt]); q = np.array([(ancho(a), a) for a in z]+[(0, sg*ZMAX)])[::-1]; s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]); ss = np.linspace(0, s[-1], 1600); return cKDTree(np.c_[np.interp(ss, s, q[:, 0]), np.interp(ss, s, q[:, 1])]), ss, q, s
PF, PZ_ = planta(1), planta(-1)
Sd = np.where(B[..., 2] > 0, PF[1][PF[0].query(B[..., [0, 2]].reshape(-1, 2))[1]].reshape(ni, nk), PZ_[1][PZ_[0].query(B[..., [0, 2]].reshape(-1, 2))[1]].reshape(ni, nk))
s_de_z = lambda z: float(np.interp(-abs(z), -np.abs((PF if z > 0 else PZ_)[2][:, 1]), (PF if z > 0 else PZ_)[3]))
S0, S1 = .425, s_de_z(1.880); T0, TJ, T1 = .455, .700, s_de_z(-1.935)
red = lambda L, r: Polygon(L).buffer(-r).buffer(2*r).buffer(-r)
def curva(L, n=3): return [tuple(q) for q in chai([np.array(p, float) for p in L]+[np.array(L[0], float)], n)]
# faro: contorno normalizado (u hacia fuera, v hacia arriba) medido sobre fotos
FN = [(0,.13),(.015,.20),(.06,.42),(.13,.66),(.24,.86),(.38,.97),(.54,1.0),(.70,.93),(.84,.87),(.99,.80),(1.0,.74),(.980,.33),(.965,.28),(.86,.27),(.76,.23),(.68,.13),(.58,.05),(.46,.02),(.25,.05),(.03,.09)]
fy = lambda u, v: .578+.176*v+.016*u
FARO = Polygon([(S0+u*(S1-S0), fy(u, v)) for u, v in FN]).buffer(.004).buffer(-.004)
PA = red([(TJ+.004,.728),(TJ+.004,.918),(TJ+(T1-TJ)*.5,.912),(T1,.892),(T1+.004,.80),(T1-.006,.752),(TJ+(T1-TJ)*.55,.736)], .008)      # piloto de la aleta
PG = Polygon([(TJ-0.0040,.918),(TJ-0.0854,.917),(TJ-0.1586,.905),(TJ-0.2050,.880),(TJ-0.2269,.845),(TJ-0.2318,.820),(TJ-0.1464,.812),(TJ-0.0915,.796),(TJ-0.0512,.770),(TJ-0.0244,.742),(TJ-0.0040,.728)])  # la "aleta" del portón
PAR = red([(-.262,.228),(.262,.228),(.352,.440),(.364,.682),(.345,.697),(-.345,.697),(-.364,.682),(-.352,.440)], .030)
TOM = red([(.375,.262),(.375,.372),(.74,.385),(.90,.372),(.86,.300),(.80,.262)], .010)
VEN = red([(.835,.945),(.62,1.082),(.40,1.203),(.235,1.287),(.10,1.322),(-.30,1.346),(-.80,1.346),(-1.25,1.328),(-1.50,1.300),(-1.585,1.265),(-1.80,.990),(-1.795,.965),(-1.0,.956),(0,.945)], .012)
LUN = red([(-.64,1.005),(.64,1.005),(.515,1.362),(.30,1.378),(-.30,1.378),(-.515,1.362)], .02); TRA = red([(-.665,.985),(.665,.985),(.700,1.03),(.575,1.300),(.53,1.322),(-.53,1.322),(-.575,1.300),(-.700,1.03)], .03)
MON = unary_union([Polygon([(-.045,.9),(-.045,1.4),(-.125,1.4),(-.125,.9)]), Polygon([(-.985,.9),(-.985,1.4),(-1.062,1.4),(-1.062,.9)])])
J = lambda L, r=.0028: LineString(chai([np.array(q, float) for q in L], 2)).buffer(r, cap_style='flat')
sR = s_de_z
REC = red([(-.335,.640),(.335,.640),(.392,.815),(-.392,.815)], .020)
JL = unary_union([J([(.905,.20),(.905,.50),(.902,.70),(.885,.86),(.862,.945)]), J([(-.085,.20),(-.085,.60),(-.080,.95)]), J([(-.79,.20),(-.80,.36),(-.86,.52),(-.965,.68),(-1.01,.80),(-1.015,.955)]), J([(1.752,.42),(1.80,.52),(1.835,.60),(1.86,.655)]), J([(-1.468,.594),(-1.70,.593),(-1.98,.591)], .0034)])
JD = LineString(curva([(-1.40,.735),(-1.56,.735),(-1.56,.885),(-1.40,.885)])).buffer(.0024)
JS = unary_union([J([(0,.592),(.40,.592),(.60,.592),(.650,.597),(.672,.625),(TJ-.012,.680),(TJ,.735)], .0050), J([(.640,.590),(.90,.590),(TJ+.42,.592)], .0034), J([(TJ,.72),(TJ,.93)], .0040), J([(TJ,.93),(TJ+.03,.99)], .003)]); JT = J([(.655,2.13),(.700,1.98),(.745,1.60),(.775,1.20),(.770,.97)], .003)
lad = lambda c: c[0] > .4
REG = [(None, unary_union([Point(ZF, RY).buffer(RA, 48), Point(ZR, RY).buffer(RA, 48)]), 'l', lambda c: c[0] > .5 and c[1] < .75),
  ('par', PAR, 'f', lambda c: c[2] > 1.9), ('tom', TOM, 's', lambda c: c[2] > 1.6 and c[1] < .45), ('faro', FARO, 's', lambda c: c[2] > 1.6 and c[1] > .5), ('goma', FARO.buffer(.0018), 's', lambda c: c[2] > 1.6 and c[1] > .5),
  ('rec', REC, 'f', lambda c: c[2] < -1.9), ('pa', PA, 's', lambda c: c[2] < -1.7), ('pg', PG, 's', lambda c: c[2] < -1.7), ('goma', unary_union([PA, PG]).buffer(.0035), 's', lambda c: c[2] < -1.7),
  ('negro', MON.intersection(VEN.buffer(.012)), 'l', lambda c: lad(c) and c[1] > .92), ('cristal', VEN, 'l', lambda c: lad(c) and c[1] > .92), ('goma', VEN.buffer(.011), 'l', lambda c: lad(c) and c[1] > .92 and -1.95 < c[2] < 1.0),
  ('cristal', LUN.buffer(-.022), 'f', lambda c: c[1] > .97 and .1 < c[2] < 1.15), ('negro', LUN, 'f', lambda c: c[1] > .97 and .1 < c[2] < 1.15), ('cristal', TRA.buffer(-.035), 'f', lambda c: c[1] > .96 and c[2] < -1.72), ('negro', TRA, 'f', lambda c: c[1] > .96 and c[2] < -1.72),
  ('oscuro', red([(-.1,.18),(.62,.18),(.60,.285),(.54,.315),(-.1,.315)], .02), 's', lambda c: c[2] < -1.7 and c[1] < .45), ('junta', JL, 'l', lambda c: lad(c)), ('junta', JD, 'd', lambda c: lad(c)), ('junta', JS, 's', lambda c: c[2] < -1.7), ('junta', JT, 't', lambda c: c[1] > .7 and c[2] > .95)]
CO = {'l': P[..., [2, 1]], 'd': P[..., [2, 1]], 'f': P[..., [0, 1]], 's': np.stack([Sd, P[..., 1]], -1), 't': P[..., [0, 2]]}
BB = [r[1].bounds for r in REG]; UNI = Polygon([(0, 0), (1, 0), (0, 1)])
pasoi, pasok = (1, 1) if FINO else (3, 2)
ii = sorted(set(range(0, ni, pasoi)) | {ni-1}); kk = sorted(set(range(0, nk, pasok)) | {nk-1}); PZ = collections.defaultdict(list); por_lado = {1: {}, -1: {}}
def tri(poly):
    r = [np.array(poly.exterior.coords)[:-1]]+[np.array(h.coords)[:-1] for h in poly.interiors]; v = np.vstack(r); t = np.asarray(ear.triangulate_float64(v, np.cumsum([len(q) for q in r]).astype(np.uint32))).reshape(-1, 3); return v, t
def polis(g): return [q for q in (g.geoms if hasattr(g, 'geoms') else [g]) if q.geom_type == 'Polygon' and q.area > 1e-7]
for sg in (1, -1):
    for a, b in zip(ii[:-1], ii[1:]):
        for c, d in zip(kk[:-1], kk[1:]):
            for T in (((a, c), (b, c), (b, d)), ((a, c), (b, d), (a, d))):
                p = np.array([P[q] for q in T]); n = np.array([N[q] for q in T]); cc = p.mean(0)
                if np.linalg.norm(np.cross(p[1]-p[0], p[2]-p[0])) < 1e-10: continue
                resto = [UNI]; sal = []
                for (nom, g, e, cond), bb in zip(REG, BB):
                    if e == 'd' and sg > 0 or not cond(cc): continue
                    q = np.array([CO[e][w] for w in T])
                    if q[:, 0].max() < bb[0] or q[:, 0].min() > bb[2] or q[:, 1].max() < bb[1] or q[:, 1].min() > bb[3]: continue
                    M = np.array([q[1]-q[0], q[2]-q[0]]).T; D = np.linalg.det(M)
                    if abs(D) < 1e-11: continue
                    I_ = np.linalg.inv(M); o = -I_@q[0]; h = affinity.affine_transform(g.intersection(box(*q.min(0)-.01, *q.max(0)+.01)), [I_[0,0], I_[0,1], I_[1,0], I_[1,1], o[0], o[1]])
                    if h.is_empty: continue
                    h = h.buffer(0); nr = []
                    for x in resto: sal += [(nom, y) for y in polis(x.intersection(h))]; nr += polis(x.difference(h))
                    resto = nr
                    if not resto: break
                for nom, g in sal+[('chapa', x) for x in resto]:
                    if nom is None: continue
                    v, t = (np.array([(0, 0), (1, 0), (0, 1)]), np.array([(0, 1, 2)])) if g is UNI else tri(g); w = np.c_[1-v.sum(1), v]; X = w@p; Y = w@n; Y /= np.linalg.norm(Y, axis=1, keepdims=True); S_ = w@np.array([CO['s'][k] for k in T]); PZ[(nom, sg)].append((X*[sg, 1, 1], Y*[sg, 1, 1], t, S_))
def junto(nom, sg):
    V, N_, T, S_, o = [], [], [], [], 0
    for x, y, t, s in PZ[(nom, sg)]: V.append(x); N_.append(y); T.append(t+o); S_.append(s); o += len(x)
    V, N_, T, S_ = np.vstack(V), np.vstack(N_), np.vstack(T), np.vstack(S_); _, i, j = np.unique(np.round(np.c_[V, N_*.2], 4), axis=0, return_index=True, return_inverse=True); T = j.ravel()[T]; return V[i], N_[i], T[(T[:,0] != T[:,1]) & (T[:,1] != T[:,2]) & (T[:,0] != T[:,2])], S_[i]
def borde(V, T):
    c = collections.Counter(tuple(sorted((a, b))) for t in T for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))); return [e for e, k in c.items() if k == 1]
def cubeta(V, N_, T, m, h, pared='negro'):          # fondo hundido y paredes
    D = V-N_*h; pon(m, D, N_, T); E_ = borde(V, T); c = V.mean(0)
    for a, b in E_:
        if abs(V[a][0]) < 1e-3 and abs(V[b][0]) < 1e-3: continue      # el plano de simetría no lleva pared
        q = np.array([V[a], V[b], D[b], D[a]]); n = np.cross(q[1]-q[0], q[3]-q[0]); l = np.linalg.norm(n)
        if l > 1e-9: n = n/l*(1 if n@(c-q[0]) > 0 else -1); pon(pared, q, np.tile(n, (4, 1)), [(0, 1, 2), (0, 2, 3)])
for nom, sg in list(PZ):
    V, Q, T, S_ = junto(nom, sg)
    if nom == 'chapa': pon('c_pintura', V, Q, T)
    elif nom == 'cristal': pon('c_cristal', V, Q, T, np.zeros((len(V), 2)))
    elif nom == 'junta': pon('oscuro', V-Q*.004, Q, T)
    elif nom == 'faro':
        pon('c_cristal', V, Q, T, np.tile((1, 0), (len(V), 1))); u = (S_[:, 0]-S0)/(S1-S0); cubeta(V, Q, T, 'faro_int', .060, 'faro_int')
    elif nom in ('pa', 'pg'): u = (S_[:, 0]-TJ)/(T1-TJ) if nom == 'pa' else (TJ-S_[:, 0])/.232+2; pon('c_piloto', V, Q, T, np.c_[u, (S_[:, 1]-.728)/.19])
    elif nom == 'rec': cubeta(V, Q, T, 'c_pintura', .038, 'c_pintura')
    elif nom in ('par', 'tom'): cubeta(V, Q, T, 'oscuro', .045, 'negro')
    else: pon(nom, V, Q, T)
# punto y normal de la superficie en (s, y) o en (z, y)
KS = {1: P[..., 2] > 1.0, -1: P[..., 2] < -1.0}; TS = {}
for sg_, m_ in KS.items(): X_ = np.c_[Sd[m_], P[..., 1][m_]]; TS[sg_] = (cKDTree(X_), P[m_], N[m_], X_)
def sup(s, y, fr=1):
    k, p, n, X_ = TS[fr]; d, i = k.query((s, y), 6); w = 1/(d+1e-5); w /= w.sum(); g = w@X_[i]; q = w@p[i]; m = w@n[i]; m /= np.linalg.norm(m); t = np.cross((0, 1, 0), m); t /= np.linalg.norm(t); t = t if (t[0] > 0 if fr > 0 else t[0] > 0) else -t; up = np.cross(m, t); up = up if up[1] > 0 else -up; return q+t*(s-g[0])+up*(y-g[1]), m
KL = cKDTree(P[..., [2, 1]][P[..., 0] > .55]); QL = P[P[..., 0] > .55]
def lat(z, y): d, i = KL.query((z, y), 4); w = 1/(d+1e-5); return float((w/w.sum())@QL[i][:, 0])
ESP = lambda q, sg: np.asarray(q, float)*np.array([sg, 1, 1])
nR = 40 if FINO else 22
def anillo_borde(m, L, r, pr, fr=1, sg=1, sale=.004, n=8):
    Q = []
    for a, b in L: q, k = sup(a, b, fr) if pr == 's' else (np.array((lat(a, b), b, a)), np.array((1, 0, 0))); Q.append(ESP(q+k*sale, sg))
    tubo(m, Q, r, n)
dens = lambda g, n: [g.exterior.interpolate(i/n, normalized=True).coords[0] for i in range(n+1)]
# parrilla: marco cromado, lamas finas hundidas, matrícula
def zpar(x, y): q, k = sup(max(abs(x), .06), y); return q[2]
tubo('cromo', [(x, y, zpar(x, y)+.003) for x, y in dens(PAR, 90 if FINO else 44)], .0115, 8)
for y in np.arange(.246, .690, .0225):
    a = [q for q in np.linspace(-.40, .40, 81) if PAR.buffer(-.004).contains(Point(q, y))]
    if a and not .365 < y < .505: tubo('disco', [(x, y, zpar(x, y)-.016) for x in np.linspace(a[0], a[-1], 9)], .0034, 4, 1.5)
z0 = zpar(0, .435); rejilla('negro', [[(x, y, zpar(x, .435)-.006) for y in (.364, .435, .506)] for x in [q for q in np.linspace(-.298, .298, 23)]], inv=True); caja('placa', (0, .435, z0+.004), (.520, .110, .006)); caja('azul', (-.240, .435, z0+.0052), (.040, .109, .006))
q, k = sup(0, .735, -1); caja('placa', (0, .732, q[2]+.026), (.520, .110, .006)); caja('azul', (.240, .732, q[2]+.0248), (.040, .109, .006)); caja('cromo', (0, .812, q[2]+.002), (.76, .010, .018)); caja('oscuro', (0, .800, q[2]+.018), (.70, .014, .03))
for sg in (1, -1):
    # --- faro: dos ópticas redondas torneadas, intermitente ámbar, nervio cromado
    for u, v, R, tipo in ((.350, .50, .052, 0), (.560, .53, .064, 1)):
        s = S0+u*(S1-S0); q, k = sup(s, fy(u, v)); e = k*.45+np.array((0, 0, 1))*.55; e /= np.linalg.norm(e); c = ESP(q-k*.016, sg); ee = ESP(e, sg)
        torno('cromo', c-ee*.004, ee, [(-.012, R*1.10), (.004, R*1.10), (.008, R*1.03), (.004, R*.96)], nR); torno('reflector', c, ee, [(.0, R*.96), (-.012, R*.86), (-.026, R*.64), (-.036, R*.34)][::1], nR)
        if tipo: torno('cromo', c, ee, [(-.030, R*.70), (-.004, R*.70), (.0, R*.62), (-.006, R*.58)], nR); elip('niebla', c-ee*.014, (R*.58,)*3, 20, 12)
        else: elip('niebla', c-ee*.018, (R*.26,)*3, 14, 8); caja('cromo', c-ee*.012, (.006, R*1.7, .006))
    uu = np.linspace(.795, .950, 8); vv_ = np.linspace(.34, .77, 7); cel = lambda u, v, h: (lambda q: ESP(q[0]-q[1]*h, sg))(sup(S0+u*(S1-S0), fy(u, v)))
    rejilla('ambar', [[cel(u, v, .012+.016*(abs((u-.872)/.078)**4+abs((v-.555)/.215)**4)*.5) for v in vv_] for u in uu], inv=sg > 0)
    tubo('cromo', [cel(u, v, .012) for u, v in [(.780, a) for a in np.linspace(.30, .84, 6)]+[(a, .84-.3*(a-.78)) for a in np.linspace(.82, .965, 5)]+[(.968, a) for a in np.linspace(.70, .34, 5)]+[(a, .285) for a in np.linspace(.94, .80, 4)]], .0035, 6)
    for vv in ((.10, .86),): tubo('faro_int', [ESP(sup(S0+.752*(S1-S0), fy(.752, v))[0]-sup(S0+.752*(S1-S0), fy(.752, v))[1]*.012, sg) for v in np.linspace(.24, .88, 7)], .006, 6)
    tubo('cromo', [ESP(sup(S0+u*(S1-S0), fy(u, v))[0]-sup(S0+u*(S1-S0), fy(u, v))[1]*.014, sg) for u, v in ((.05,.17),(.16,.13),(.30,.11),(.45,.10),(.57,.13),(.66,.20),(.73,.30))], .004, 6)
    # --- toma inferior: varilla y antiniebla ovalado
    anillo_borde('c_pintura', [(a, .322+.012*(a-.39)) for a in np.linspace(.385, .885, 13)], .0065, 's', 1, sg, -.004, 6)
    q, k = sup(.735, .326); c = ESP(q-k*.012, sg); ee = ESP(k*.6+np.array((0, 0, 1))*.4, sg); torno('cromo', c, ee, [(-.02, .052), (.006, .050), (.012, .044), (.006, .039)], nR); torno('reflector', c, ee, [(.006, .039), (-.01, .030), (-.02, .012)], nR); elip('niebla', c-ee*.012, (.030,)*3, 16, 8)
    # --- molduras: cromo bajo y sobre las ventanillas, listón de puertas, taloneras
    tubo('cromo', [ESP((lat(z, .940)+.004, .9405-.010*(z > .4)*(z-.4), z), sg) for z in np.linspace(-1.80, .845, 24)], .0055, 6, 1.4)
    for z0_, z1_ in ((-.735, -.095), (-.075, .895)):
        zz = np.linspace(z0_, z1_, 12); rejilla('c_pintura', [[ESP((lat(z, y)+o, y, z), sg) for y, o in ((.398,-.002),(.402,.008),(.415,.012),(.430,.012),(.442,.007),(.446,-.002))] for z in zz], inv=sg > 0)
    rejilla('negro', [[ESP((lat(z, .22)+o, y, z), sg) for y, o in ((.165,-.10),(.170,-.02),(.185,.004),(.205,.004),(.212,-.004))] for z in np.linspace(-.89, 1.02, 14)], inv=sg > 0)
    # --- tiradores, espejo con intermitente y pie, barras de techo
    for z in (-.215, -1.115+.02): x = lat(z, .800); elip('oscuro', ESP((x-.012, .800, z), sg), (.016, .030, .072), 14, 8); tubo('c_pintura', [ESP((x+o, .803, z+dz), sg) for dz, o in ((-.100, -.004), (-.085, .016), (-.04, .024), (.04, .024), (.085, .016), (.100, -.004))], .0115, 8, 1.3)
    xe = .985; elip('c_pintura', ESP((xe, 1.008, .700), sg), (.108, .070, .062), 22, 14, .80, 0, -sg*.12); elip('reflector', ESP((xe, 1.008, .667), sg), (.094, .058, .034), 18, 10, .7, 0, -sg*.12); tubo('negro', [ESP(q_, sg) for q_ in ((.845, .950, .715), (.875, .962, .712), (.925, .975, .705))], .019, 8, .7)
    X = lambda z: float(np.interp(z, zs, B[:, -14 if FINO else -14, 0])); rr = [(z, h) for z, h in zip(np.linspace(.12, -1.74, 22), .036*np.sin(np.linspace(.0, math.pi, 22))**.33)]
    tubo('llanta', [ESP((xt, yt, z), sg) for z, h in rr for xt, yt in [(.605, float(TOP(z))-.022+h)]], .0135, 10, .9); caja('llanta', ESP((.605, float(TOP(-.86))-.003, -.86), sg), (.016, .035, .05))
    # --- escapes, limpiaparabrisas
    for xe_ in ((.585, .475) if sg > 0 else ()): torno('cromo', (xe_, .236, -2.215), (0, 0, -1), [(-.02, .040), (.055, .042), (.061, .039), (.0, .035)], 24); elip('oscuro', (xe_, .236, -2.220), (.035, .035, .02), 12, 6)
    # --- rueda de 17": neumático y garganta torneados, 14 radios finos, disco y pinza
    for z in (ZF, ZR):
        c = ESP((.770, RY, z), sg); e = (sg, 0, 0)
        torno('goma', c, e, [(-.105, .215), (-.113, .255), (-.106, .292), (-.088, .311), (-.050, .3175), (.050, .3175), (.088, .311), (.106, .292), (.114, .258), (.108, .232), (.100, .224)], 44 if FINO else 26)
        torno('llanta', c, e, [(.092, .228), (.104, .226), (.108, .220), (.102, .213), (.060, .206), (-.060, .200)], 44 if FINO else 26); torno('oscuro', c, e, [(-.055, .200), (-.050, .10), (-.050, .001)][::-1], 24); torno('disco', c, e, [(-.012, .152), (.0, .152), (.002, .150), (.002, .060)], 30); caja('oscuro', c+np.array((sg*.006, 0, 0))+np.array((0, .02, -.125)), (.05, .12, .06))
        torno('llanta', c, e, [(.030, .062), (.070, .058), (.082, .050), (.086, .036), (.088, .001)], 24)
        for k in range(14):
            a = k*2*math.pi/14+.1; d = np.array((0, math.sin(a), math.cos(a))); t_ = np.array((0, math.cos(a), -math.sin(a))); F = []
            for r_, w_, x_ in ((.045, .0165, .076), (.09, .0115, .090), (.14, .0100, .096), (.185, .0115, .098), (.215, .0150, .094)): m_ = c+d*r_+np.array((sg*x_, 0, 0)); F.append([m_-t_*w_-np.array((sg*.030, 0, 0)), m_-t_*w_-np.array((sg*.004, 0, 0)), m_-t_*w_*.55, m_+t_*w_*.55, m_+t_*w_-np.array((sg*.004, 0, 0)), m_+t_*w_-np.array((sg*.030, 0, 0))])
            F = np.array(F); g = np.cross(np.gradient(F, axis=0), np.gradient(F, axis=1)); g /= np.linalg.norm(g, axis=2, keepdims=True); g = g*(1 if g[2, 2]@np.array((sg, 0, 0)) > 0 else -1); pon('llanta', F.reshape(-1, 3), g.reshape(-1, 3), [t for i in range(4) for j in range(5) for t in ((i*6+j, i*6+6+j, i*6+7+j), (i*6+j, i*6+7+j, i*6+1+j))])
        for k in range(5): a = k*2*math.pi/5; elip('disco', c+np.array((sg*.082, .036*math.sin(a), .036*math.cos(a))), (.005, .007, .007), 8, 5)
        an = np.linspace(-.35, math.pi+.35, 22); rejilla('oscuro', [[ESP((x_, RY+(RA+.004)*math.sin(a), z+(RA+.004)*math.cos(a)), sg) for x_ in (.50, .70, lat(z+RA*math.cos(a)*.99, max(RY+RA*math.sin(a), .22))-.004)] for a in an], inv=sg > 0); caja('oscuro', ESP((.50, .36, z), sg), (.02, .62, .72))
    # --- interior: butacas con reposacabezas
    elip('asiento', ESP((.37, .62, -.02), sg), (.25, .10, .27), 16, 8, .6); elip('asiento', ESP((.37, .88, -.30), sg), (.24, .30, .075), 16, 10, .6, -.22); elip('asiento', ESP((.37, 1.225, -.385), sg), (.125, .075, .045), 14, 8, .7, -.1); elip('asiento', ESP((.37, 1.150, -1.235), sg), (.12, .065, .04), 12, 7, .7)
elip('asiento', (0, .86, -1.13), (.62, .24, .08), 18, 8, .5, -.2); elip('asiento', (0, .60, -.90), (.62, .09, .26), 18, 8, .5); elip('oscuro', (0, .905, .74), (.70, .085, .26), 24, 10, .7); caja('oscuro', (0, .30, -.3), (1.5, .10, 3.3)); caja('oscuro', (0, .72, -1.62), (1.25, .26, .55)); caja('oscuro', (0, .58, .15), (.22, .30, .9))
an = np.linspace(0, 2*math.pi, 25); tubo('oscuro', [(.37+.185*math.cos(a), .955+.165*math.sin(a), .40-.08*math.sin(a)) for a in an], .014, 8); elip('oscuro', (.37, .955, .42), (.07, .055, .03), 12, 7); elip('oscuro', (0, 1.262, .345), (.115, .032, .018), 14, 7)
caja('oscuro', (0, .24, 0), (1.35, .06, 3.9))
# alerón, tercera luz de freno, antena, limpias
zz = np.linspace(-.56, .56, 15); rejilla('c_pintura', [[(x, y-.030*(abs(x)/.56)**3, z) for y, z in ((1.352, -1.72), (1.366, -1.80), (1.362, -1.885), (1.350, -1.905), (1.338, -1.885), (1.330, -1.80))] for x in zz]); caja('rojo', (0, 1.345, -1.902), (.36, .012, .012))
elip('negro', (0, 1.412, -1.50), (.018, .010, .055), 10, 6); tubo('negro', [(0, 1.415, -1.49), (0, 1.455, -1.545), (0, 1.462, -1.565)], [.010, .006, .003], 6)
for x0, x1 in ((.50, -.08), (-.12, -.62)): tubo('oscuro', [(x0, float(TOP(1.03))+.004-.03*abs(x0), 1.035-.16*abs(x0)), ((x0+x1)/2, 1.016, 1.005), (x1, 1.028-.02*abs(x1), .985-.19*abs(x1))], .007, 5)
tubo('oscuro', [(0, 1.005, -2.205), (.17, 1.030, -2.178), (.36, 1.040, -2.150)], [.011, .008, .005], 5)
if NOM == 'taxi': caja('negro', (0, 1.452, -.25), (.36, .06, .15)); caja('ambar', (0, 1.50, -.25), (.30, .075, .13))      # luz de techo
s4 = [(-1.12, .012, -2.55), (1.12, .012, -2.55), (1.12, .012, 2.55), (-1.12, .012, 2.55)]; pon('c_sombra', s4, np.tile((0, 1, 0), (4, 1)), [(0, 1, 2), (0, 2, 3)], [(0, 0), (1, 0), (1, 1), (0, 1)])
d = dict(np.load(npz)); d = {k: v for k, v in d.items() if not k.startswith(NOM+'|')}
for m, g in G.items():
    k = f'{NOM}|prop|x|{m}'; v = np.vstack(g[0]); d[k+'|v'] = v.astype(np.float32); d[k+'|n'] = np.vstack(g[1]).astype(np.float32); d[k+'|t'] = np.vstack(g[2]).astype(np.int32); d[k+'|u'] = np.vstack(g[3]).astype(np.float32); d[k+'|c'] = np.ones((len(v), 3), np.float32)
np.savez(npz, **d); print(NOM, 'triángulos', sum(len(np.vstack(g[2])) for g in G.values()), {m: len(np.vstack(g[2])) for m, g in G.items()}, 'faro s', round(S0, 3), round(S1, 3), 'piloto', round(T1, 3))
