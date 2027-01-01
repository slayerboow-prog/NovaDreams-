"""Fachadas de fuera del Eixample. Dato real: planta, número de pisos, tiendas y color de la azotea. El dibujo de la fachada es una estimación con los tipos de casa
del lugar. CARACTER=poble (pueblo del Vallès: casa entre medianeras, bloques de los sesenta) o costa (casa blanca de una o dos plantas, apartamentos con terraza)."""
import os, json, math, random, numpy as np
from shapely.geometry import Point
P = 3.2; CAR = os.environ.get('CARACTER', '')
COL = {'poble': [(.93,.88,.77),(.90,.80,.62),(.95,.93,.88),(.86,.72,.55),(.88,.84,.76),(.92,.84,.70),(.83,.77,.68),(.90,.76,.64),(.96,.94,.90),(.84,.80,.74)],
       'costa': [(.97,.96,.93),(.96,.94,.88),(.98,.97,.95),(.95,.89,.76),(.97,.95,.91),(.94,.85,.70),(.96,.96,.96),(.92,.80,.68),(.95,.92,.84),(.86,.90,.92)]}
ZOC = [(.74,.69,.62),(.82,.77,.69),(.66,.62,.58),(.84,.72,.60)]; TOL = {'poble': [(.13,.34,.20),(.40,.33,.20),(.45,.16,.12)], 'costa': [(.88,.86,.80),(.16,.32,.50),(.72,.62,.44),(.14,.38,.30)]}
REAL = json.load(open(os.environ['FACH'])) if os.environ.get('FACH') and os.path.exists(os.environ['FACH']) else {}      # color medido en la foto oficial de cada fachada (fachadas_color.py)
BL = None
def real(v):
    t = BL[v[6]][1] if BL is not None and v[6] >= 0 else v[5]
    return REAL.get(str(t.get('ref:catastro', '')).split('.')[-1][:14])
def _hex(h, o=None): return o if h == '-' else tuple(int(h[i:i+2], 16)/255 for i in (0, 2, 4))
FICHA = {}
if os.environ.get('FICHAS') and os.path.exists(os.environ['FICHAS']):      # fichas hechas mirando la foto de cada edificio
    for l in open(os.environ['FICHAS']):
        q = l.strip().split('|')
        if len(q) == 9: c = _hex(q[3]); FICHA[q[0]] = dict(vanos=q[1], bar=q[2], pared=c, acento=_hex(q[4], c), mat=q[5], bajos=q[6], bajo=_hex(q[7], c), zoc=_hex(q[8]))
MAR = None      # lo que cuenta como mar o playa (lo pone distrito.py)
MARF = {}
if os.environ.get('FICHAS'):
    _fm = os.environ['FICHAS'].replace('.txt', '_mar.txt')
    for l in open(_fm) if os.path.exists(_fm) else []:
        q = l.strip().split('|')
        if len(q) == 10: c = _hex(q[3]); MARF[q[0]] = dict(vanos=q[1], bar=q[2], pared=c, acento=_hex(q[4], c), mat=q[5], bajos=q[6], bajo=_hex(q[7], c), zoc=_hex(q[8]), tol=_hex(q[9]))
def al_mar(v, A, m, L, n):
    """La foto del Catastro enseña la calle; en primera línea la otra cara mira a la playa: terraza corrida de lado a lado, como se ve en las fotos del paseo."""
    if MAR is None or MAR.is_empty or pisos(v) < 3: return None
    from shapely.geometry import LineString
    c = m(L/2, .5); f = next((d for d in range(6, 75, 4) if MAR.contains(Point(m(L/2, d)))), None)
    if f is None or A.tope(np.array([m(L/2, d) for d in np.arange(3, f, 2.5)])).max() > -50: return None
    t = BL[v[6]][1] if BL is not None and v[6] >= 0 else v[5]; r = str(t.get('ref:catastro', '')).split('.')[-1][:7]
    if r in MARF: return MARF[r]
    b = ficha(v) or {}; h = clave(v); re_ = real(v); c = b.get('pared') or (tuple(re_['pared']) if re_ else COL['costa'][h % 10])
    return dict(vanos='C', bar='hhmhv'[h % 5], pared=c, acento=(.93,.92,.90), mat=b.get('mat', 'r'), bajos='T', bajo=(.90,.88,.84), zoc=None, tol=[(.16,.42,.32),(.93,.90,.82),(.93,.80,.45),None][h % 4])
def ficha(v):
    t = BL[v[6]][1] if BL is not None and v[6] >= 0 else v[5]
    return FICHA.get(str(t.get('ref:catastro', '')).split('.')[-1][:7])
def _suau(c, k=.18): g = .3*c[0]+.6*c[1]+.1*c[2]; return tuple(q*(1-k)+g*k for q in c)      # el tono final del juego satura: se descuenta
def _mao(c): return tuple(min(1.0, q/w*.66) for q, w in zip(_suau(c, .10), (.66, .47, .39)))      # la textura ya es de ladrillo: el color de la foto, respecto al suyo
def pisos(v): return max(1, round(v[2]/P))
def clave(v): return (v[6] if v[6] >= 0 else v[7])*7+3
def tipo(v):      # el uso lo dice el Catastro; si no, una planta enorme y baja es una nave
    t = BL[v[6]][1] if BL is not None and v[6] >= 0 else v[5]
    if v[2] < 17 and ('industrial' in str(t.get('uso', ''))+str(t.get('building', '')) or t.get('building') in ('warehouse', 'retail') or v[0].area > 1100 and pisos(v) <= 3): return 'nau'
    return 'casa' if pisos(v) <= 3 else 'bloc'
def aspecto(v):
    h = clave(v); c = COL[CAR][h % 10]; r = real(v); k = ficha(v)
    if k: return ('rajola', _mao(k['pared'])) if k['mat'] == 'b' else ('revoco', _suau(k['pared']))
    if r: return ('rajola', _mao(r['pared'])) if r['ladrillo'] else ('revoco', _suau(r['pared']))
    if tipo(v) == 'nau': return 'revoco', [(.86,.87,.86),(.78,.81,.83),(.90,.88,.82),(.70,.74,.76)][h % 4]
    return ('rajola', (.93,.80,.70)) if CAR == 'poble' and tipo(v) == 'bloc' and h % 3 == 0 else ('revoco', c)
def teulada(v, color):
    """Tejado de teja a dos aguas con el caballete paralelo a la calle, si la casa es baja, compacta y en la foto aérea se ve del color de la teja."""
    p = v[0]
    if CAR != 'poble' or v[3] > 0 or v[9] or pisos(v) > 4 or not 24 < p.area < 320 or color is None: return
    r = p.minimum_rotated_rectangle
    if p.area < .84*r.area or not (color[0] > color[1]*1.45 and color[0] > color[2]*1.75): return
    q = np.array(r.exterior.coords); a, b = sorted((math.dist(q[0], q[1]), math.dist(q[1], q[2]))); larga = b/max(a, .1) > 1.35      # casa estrecha y honda: el caballete va cruzado
    if min(a, b) < 4: return
    v[3] = min(2.4, (b if larga else a)/2*.32); v[4] = 'gabled_t' if larga else 'gabled'
def fachada(A, v, a, b, u, n, L, y0, yb, top, col, mat, libre, tienda=False):
    y = v[8]; m = lambda s, d=0.0: (a[0]+u[0]*s+n[0]*d, a[1]+u[1]*s+n[1]*d); est = A.est; h = clave(v); rn = random.Random(v[7]*131+int(L*10)); cl = tuple(min(1, q*1.05) for q in col); tp = tipo(v); re_ = real(v); c2 = tuple(re_['segundo']) if re_ and re_['segundo'] else cl; est['fachadas con su color medido'] += bool(re_)
    def C(s, yy, d, t, mt='piedra', c_=(1, 1, 1), ch=False, niv='detalle', ver=True): c = m(s, d); A.caja0('estimado', niv, mt, (c[0], yy, c[1]), t, u, c_, choca=ch, ver=ver, n=n if niv != 'fino' else None)
    Q = lambda s, yy, d, w, hh, mt, c_, inc=0.0, uv=(0, 0, 1, 1): A.cuadro('estimado', 'detalleuv', mt, (m(s, d)[0], yy, m(s, d)[1]), w, hh, u, n, c_, uv, inc)
    def toldo(s, yy, d, w, hh, c_, inc):
        """Toldo de brazos: cofre arriba, lona, barra de carga, faldón que cuelga y los dos brazos."""
        Q(s, yy, d, w, hh, 'tela', c_, inc); f = d+inc; yf = yy-hh/2; Q(s, yf-.12, f, w, .24, 'tela', tuple(q*.9 for q in c_)); C(s, yf, f, (w+.04, .05, .05), 'pintada', (.9, .9, .88)); C(s, yy+hh/2+.05, d+.05, (w+.08, .13, .13), 'pintada', (.9, .9, .88))
        for q in (-w*.42, w*.42): C(s+q, yf+.03, d+inc/2, (.035, .035, inc), 'pintada', (.9, .9, .88), niv='fino')
    Q.toldo = toldo
    ks = [k for k in range(max(1, math.ceil((yb-y+.3)/P)), 40) if y+k*P+2.6 < top+.2]; est['fachadas de '+CAR+': '+tp] += 1; bajo = yb-y0 < .8 and top-y0 > 2.4
    pers = [(.86,.85,.82),(.44,.30,.20),(.72,.70,.64),(.30,.38,.30)][h % 4]; per = [(.36,.55,.45),(.66,.42,.26),(.46,.58,.62),(.72,.52,.32),(.80,.78,.72)][v[7] % 5]
    def ventana(s, yv, w, hv, caida):
        Q(s, yv+hv/2, .03, w, hv, 'ventana', (rn.random(), rn.random(), hv/2.2))
        if caida > .05: Q(s, yv+hv-hv*caida/2, .06, w, hv*caida, 'persianeta', pers, uv=(0, 0, 1, hv*caida))
        for q in (-w/2-.03, w/2+.03): C(s+q, yv+hv/2, .035, (.06, hv, .07), 'pintada', (.9,.9,.88))
    def reja(s, yk, w, d, alto=.95):      # barandilla de hierro que se agarra
        C(s, yk+alto+.07, d, (w, .05, .08), 'hierro'); Q(s, yk+alto/2+.08, d, w, alto, 'reixa', (.10, .10, .11)); C(s, yk+alto/2+.08, d, (w, alto, .05), 'hierro', ch=True, ver=False)
        for q in (-w/2+.02, w/2-.02): c = m(s+q, d/2); A.caja0('estimado', 'detalle', 'hierro', (c[0], yk+alto+.07, c[1]), (.05, .05, d), u); A.caja0('estimado', 'detalle', 'hierro', (c[0], yk+alto/2+.08, c[1]), (.04, alto, d), u, choca=True, ver=False)
    if v[3] > 0: C(L/2, top-.05, .20, (L+.05, .12, .42), 'teja' if CAR == 'poble' else 'piedra', ch=True)      # alero
    else: C(L/2, top-.10, .11, (L+.05, .18, .24), c_=cl, ch=True)
    k_ = al_mar(v, A, m, L, n) or ficha(v)
    if k_: return _segun_ficha(A, v, k_, C, Q, ventana, reja, y, y0, yb, top, L, ks, bajo, libre, rn, est, per, m, n, u)
    if tp == 'nau':      # chapa con nervios, portones, franja de luz arriba y zócalo de hormigón; los nervios y los marquesinas dan agarre
        H = top-y0; C(L/2, y0+.55, .05, (L, 1.1, .10), 'piedra', (.74,.73,.70))
        for s in np.arange(.6, L-.3, 1.2): C(s, (y0+1.1+top)/2, .03, (.10, top-y0-1.1, .06), 'pintada', cl)
        if H > 5 and L > 4: Q(L/2, top-1.25, .06, L-.8, .85, 'ventana', (rn.random(), rn.random(), .5)); C(L/2, top-1.75, .12, (L-.6, .10, .26), 'pintada', cl, ch=True)
        for yy in np.arange(y0+3.9, top-2.2, 2.0): C(L/2, yy, .10, (L-.2, .12, .22), 'pintada', cl, ch=True)
        if bajo and libre > 3:
            np_ = max(1, int(L//11)); pc = [(.20,.34,.52),(.62,.16,.13),(.45,.47,.48),(.16,.40,.30)][h % 4]
            for i in range(np_):
                s = L*(i+.5)/np_
                if L > 6: hh = min(3.8, H-1.6); Q(s, y0+hh/2, .11, 4.0, hh, 'persianeta', (.72,.73,.74) if h % 3 else pc, uv=(0, 0, 2, hh)); C(s, y0+hh+.10, .40, (4.6, .14, .80), 'pintada', pc, ch=True); est['portones de nave'] += 1
                if L > 9: C(s+3.1, y0+1.1, .10, (1.0, 2.2, .08), 'pintada', pc); Q(s-3.4, y0+2.0, .11, 1.8, 1.0, 'ventana', (rn.random(), rn.random(), .45)); C(s-3.4, y0+1.42, .16, (2.0, .08, .22), 'pintada', cl, ch=True)
        return
    if tp == 'casa':
        nv = max(1, int(L//3.0)); pas = L/nv; bal = {nv//2} if h % 2 and libre > 3 else set()
        for k in ks:
            yk = y+k*P
            for i in range(nv):
                s = pas*(i+.5); caida = rn.choice((0, .3, .5, .75, 1.0))
                if i in bal and k == ks[0] and yk-y0 > 3.3:      # nunca a la altura de un camión
                    C(s, yk+.02, .32, (1.7, .12, .64), c_=cl, ch=True); reja(s, yk+.05, 1.7, .60); ventana(s, yk+.10, 1.05, 2.15, min(caida, .6)); est['balcones'] += 1
                    if rn.random() < .3:
                        c = m(s+.5, .4); A.pon('maceta', c[0], c[1], n, yk+.08, .9, rn.choice([(.9,.2,.2),(.95,.7,.2),(.85,.4,.8)]))
                else:
                    ventana(s, yk+.95, 1.05, 1.25, caida); C(s, yk+.88, .12, (1.35, .09, .26), c_=(.93,.92,.88), ch=True); est['ventanas'] += 1
                    if h % 4 == 0: C(s, yk+2.28, .04, (1.35, .16, .10), c_=cl)
                    if CAR == 'costa' and rn.random() < .35: toldo(s, yk+2.05, .10, 1.7, .85, TOL['costa'][h % 4], .75); est['toldos'] += 1
                    elif rn.random() < .08: c = m(s+.2, 0); A.pon('clima', c[0], c[1], n, yk-.15, .8)
    else:
        nb = max(1, int(L//3.7)); pas = L/nb; corrida = CAR == 'costa' and h % 3 and L > 5 and libre > 4; macizo = h % 2
        for k in ks:
            yk = y+k*P; C(L/2, yk-.06, .05, (L, .14, .08), 'revoco', c2)
            if corrida and yk-y0 > 3.1:
                C(L/2, yk, .65, (L-.4, .16, 1.3), c_=cl, ch=True)
                if macizo: C(L/2, yk+.55, 1.25, (L-.4, .94, .09), 'revoco', c2, ch=True)
                else: reja(L/2, yk+.08, L-.4, 1.24)
                for i in range(1, nb): C(pas*i, yk+1.4, .6, (.10, 2.6, 1.15), 'revoco', cl, ch=True)
            for i in range(nb):
                s = pas*(i+.5); caida = rn.choice((0, .25, .4, .6)); t_ = TOL[CAR][h % len(TOL[CAR])]
                if yk-y0 > 3.1 and (corrida or ((i+h) % 2 == 0 and libre > 3 and L > 4)):
                    d = 1.25 if corrida else 1.0
                    if not corrida:
                        C(s, yk, d/2, (2.9, .15, d), c_=cl, ch=True); est['balcones'] += 1
                        if macizo: C(s, yk+.55, d-.04, (2.9, .92, .08), 'revoco', c2, ch=True); [C(s+q, yk+.55, d/2, (.07, .92, d-.1), 'revoco', c2, ch=True) for q in (-1.41, 1.41)]
                        else: reja(s, yk+.08, 2.9, d-.05)
                    ventana(s, yk+.12, 2.1, 2.15, caida)
                    if rn.random() < (.42 if CAR == 'costa' else .30): toldo(s, yk+2.10, .12, 2.7, 1.0, t_, d*.9); est['toldos'] += 1
                    if rn.random() < .10: c = m(s, d+.05); A.pon('ropa', c[0], c[1], n, yk+1.0, .8)
                else:
                    ventana(s, yk+.95, 1.5, 1.25, caida); C(s, yk+.88, .12, (1.8, .09, .26), c_=(.93,.92,.88), ch=True); est['ventanas'] += 1
                    if rn.random() < .10: c = m(s, 0); A.pon('clima', c[0], c[1], n, yk-.12, .8)
    if not bajo or tienda: return
    # planta baja sin tienda: puerta de casa, garaje y ventana con reja, sobre un zócalo
    nv = max(1, int(L//3.3)); pas = L/nv; gar = h % 5 < 3 and nv > 1 and libre > 4; pt = (h//3) % nv; x0 = 0.0; hu = []
    for i in range(nv):
        s = pas*(i+.5)
        if i == pt:
            w = 1.0 if tp == 'casa' else 1.5; C(s, y0+1.12, .04, (w, 2.24, .08), 'madera_v' if tp == 'casa' or h % 2 else 'hierro', per); C(s, y0+2.36, .06, (w+.35, .20, .16), c_=cl, ch=True); hu.append((s-w/2-.05, s+w/2+.05)); est['portales'] += 1
            [C(s+q, y0+1.12, .05, (.12, 2.24, .12), c_=cl) for q in (-w/2-.07, w/2+.07)]
        elif gar and i == (pt+1) % nv: Q(s, y0+1.15, .04, 2.5, 2.3, 'persianeta', (.62,.63,.64) if h % 2 else (.40,.27,.18), uv=(0, 0, 2, 2.3)); C(s, y0+2.40, .07, (2.7, .18, .18), c_=cl, ch=True); hu.append((s-1.3, s+1.3)); est['garajes'] += 1
        elif pas > 2: ventana(s, y0+1.05, 1.0, 1.15, rn.choice((0, .3, .6))); C(s, y0+.98, .12, (1.3, .09, .24), c_=(.93,.92,.88), ch=True); Q(s, y0+1.62, .14, 1.06, 1.2, 'reixa', (.12,.12,.13)); est['ventanas'] += 1
    for q0, q1 in sorted(hu)+[(L, L)]:
        if q0-x0 > .15: C((x0+q0)/2, y0+.38, .03, (q0-x0, .80, .06), 'piedra', ZOC[h % 4])
        x0 = max(x0, q1)

def _reparte(p, L, paso):
    """Los vanos de la ficha son los de la fachada principal: en un paño más corto caben menos, y en uno mucho más largo se repiten."""
    nn = max(1, round(L/paso)); k = len(p)
    if nn >= k*.55 and nn <= k*1.7: return p
    return ''.join(p[int((i+.5)*k/nn) % k] for i in range(nn)) if nn < k else (p*(nn//k+1))[:nn]
def _segun_ficha(A, v, f, C, Q, ventana, reja, y, y0, yb, top, L, ks, bajo, libre, rn, est, per, m, n, u):
    est['fachadas con ficha propia'] += 1; ac = f['acento']; cl = f['pared']; d = 1.15 if libre > 4 else .55; mw = 'rajola' if f['mat'] == 'b' else 'revoco'
    def ante(s, yk, w, dd):      # antepecho según la foto
        if f['bar'] == 'h': return reja(s, yk+.06, w, dd)
        if f['bar'] == 'v': C(s, yk+1.0, dd, (w, .05, .06), 'hierro', (.75,.76,.78)); Q(s, yk+.55, dd, w, .82, 'ventana', (.2, .4, .35)); C(s, yk+.55, dd, (w, .85, .05), 'hierro', ch=True, ver=False)
        elif f['bar'] == 'l':
            C(s, yk+1.0, dd, (w, .12, .20), 'blanco', ac, ch=True); C(s, yk+.16, dd, (w, .12, .18), 'blanco', ac); C(s, yk+.55, dd, (w, .85, .06), 'blanco', ac, ch=True, ver=False)
            for q in np.arange(-w/2+.12, w/2-.05, .24): C(s+q, yk+.58, dd, (.11, .74, .11), 'blanco', ac, niv='fino')
        else: C(s, yk+.55, dd, (w, .95, .10), mw if ac == cl else 'revoco', ac, ch=True)
        for q in (-w/2+.04, w/2-.04): c = m(s+q, dd/2); A.caja0('estimado', 'detalle', 'revoco' if f['bar'] in 'ml' else 'hierro', (c[0], yk+.55, c[1]), (.07, .9, dd-.05), u, ac if f['bar'] in 'ml' else (.6,.6,.62), choca=True)
    van = f['vanos'] if f['vanos'] != '-' else 'V'
    for k in ks:
        yk = y+k*P; alto_ok = yk-y0 > 3.0
        if van == 'C' and libre > 2.4 and L > 3.2 and alto_ok:
            C(L/2, yk, d/2, (L-.12, .18, d), c_=ac, ch=True); ante(L/2, yk, L-.2, d-.05); nb = max(1, round(L/3.9))
            for i in range(nb):
                s = L*(i+.5)/nb; ventana(s, yk+.10, 2.3, 2.2, rn.choice((0, 0, .25, .5))); (Q.toldo(s, yk+2.35, .16, 3.0, .9, f['tol'], d*.95) if f.get('tol') and rn.random() < .38 else None)
                if i: C(L*i/nb, yk+1.45, d/2-.03, (.12, 2.75, d-.1), 'revoco', cl, ch=True)
            est['balcones'] += 1; continue
        p = _reparte('V' if van == 'C' else van, L, 3.1); w = L/len(p)
        for i, q in enumerate(p):
            s = w*(i+.5); wv = min(w-.35, 2.5); cai = rn.choice((0, .25, .45, .8))
            if q in 'BA' and libre > 2.4 and alto_ok and wv > 1.1:
                C(s, yk, d/2, (wv+.2, .17, d), c_=ac, ch=True); ante(s, yk, wv+.16, d-.04); ventana(s, yk+.10, min(wv-.2, 2.1), 2.15, min(cai, .45)); est['balcones'] += 1
                if q == 'A':
                    for j in range(7): a0 = math.pi*(j+.5)/7; C(s+math.cos(a0)*wv/2, yk+2.15+math.sin(a0)*.55, d-.06, (.42, .30, .14), 'revoco', ac)
            elif q == 'M' and alto_ok: C(s, yk+.02, .30, (w-.08, .16, .60), c_=ac, ch=True); C(s, yk+.50, .52, (w-.1, .86, .10), 'revoco', ac, ch=True); Q(s, yk+1.85, .56, w-.2, 1.85, 'ventana', (rn.random(), rn.random(), .8)); C(s, yk+2.88, .30, (w-.08, .16, .62), c_=ac, ch=True); [C(s+g*(w/2-.09), yk+1.85, .5, (.10, 1.9, .14), 'pintada', (.92,.92,.90)) for g in (-1, 1)]; est['miradores'] += 1
            elif q == 'L':
                C(s, yk+1.45, .05, (w-.2, 2.5, .08), 'pintada', (.30,.28,.27))
                for g in np.arange(.35, 2.7, .42): C(s, yk+g, .12, (w-.15, .08, .12), 'revoco', ac, ch=True)
                for g in np.arange(-w/2+.2, w/2-.1, .42): C(s+g, yk+1.45, .12, (.08, 2.5, .10), 'revoco', ac)
            else: ventana(s, yk+.95, min(w-.7, 1.45), 1.25, cai); C(s, yk+.88, .12, (min(w-.4, 1.75), .09, .26), c_=(.93,.92,.88), ch=True); est['ventanas'] += 1
        if f['mat'] == 'z':      # azulejo a cuadros: hiladas alternas en relieve corto
            for g in np.arange(.2, P-.1, .55): C(L/2, yk+g, .012, (L-.05, .06, .02), 'pintada', (.93,.93,.95))
    if not bajo: return
    H = min(P-.05, top-y0-.1); C(L/2, y0+H/2, .02, (L, H, .05), 'revoco', f['bajo'])
    p = _reparte(f['bajos'], L, 2.7); w = L/len(p)
    if f['zoc']: C(L/2, y0+.45, .05, (L, .90, .05), 'piedra', f['zoc'])
    for i, q in enumerate(p):
        s = w*(i+.5); wv = min(w-.3, 3.0)
        if q == 'P': g = min(1.15, wv); C(s, y0+1.12, .08, (g, 2.24, .06), 'madera_v' if rn.random() < .5 else 'pintada', per); C(s, y0+2.36, .09, (g+.3, .16, .14), c_=(.93,.92,.88), ch=True); est['portales'] += 1
        elif q == 'G': Q(s, y0+1.22, .08, wv, 2.42, 'persianeta', (.70,.71,.72) if rn.random() < .7 else (.50,.42,.36), uv=(0, 0, 2, 2.4)); C(s, y0+2.52, .10, (wv+.15, .16, .18), c_=(.93,.92,.88), ch=True); est['garajes'] += 1
        elif q == 'T':
            Q(s, y0+1.28, .08, wv, 2.2, 'aparador', ((2+4*rn.randrange(9)+.5)/40, rn.random(), wv/3.2)); C(s, y0+2.66, .13, (wv+.2, .50, .16), 'pintada', per, ch=True); ti = 16; c = m(s, .22); near = A.COMT.query_nearest(Point(m(s, 1)), max_distance=14) if A.COMT is not None else []
            if len(near): ti = A.COMK[near[0]]; A.cuadro('estimado', 'detalleuv', 'rotulo', (c[0], y0+2.66, c[1]), min(wv, 2.0), min(wv, 2.0)/4, u, n, (1, 1, 1), ((ti % 2)*.5, (ti//2)*.0625, (ti % 2)*.5+.5, (ti//2)*.0625+.0625)); est['tiendas con tipo real'] += 1
            est['tiendas'] += 1
        else: ventana(s, y0+1.0, min(wv, 1.5), 1.25, rn.choice((0, .4, .8))); Q(s, y0+1.62, .16, min(wv, 1.5)+.1, 1.35, 'reixa', (.12,.12,.13)); C(s, y0+.94, .14, (min(wv, 1.5)+.25, .09, .26), c_=(.93,.92,.88), ch=True)
