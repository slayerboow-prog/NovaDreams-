"""Fachadas de fuera del Eixample. Dato real: planta, número de pisos, tiendas y color de la azotea. El dibujo de la fachada es una estimación con los tipos de casa
del lugar. CARACTER=poble (pueblo del Vallès: casa entre medianeras, bloques de los sesenta) o costa (casa blanca de una o dos plantas, apartamentos con terraza)."""
import os, json, math, random, numpy as np
P = 3.2; CAR = os.environ.get('CARACTER', '')
COL = {'poble': [(.93,.88,.77),(.90,.80,.62),(.95,.93,.88),(.86,.72,.55),(.88,.84,.76),(.92,.84,.70),(.83,.77,.68),(.90,.76,.64),(.96,.94,.90),(.84,.80,.74)],
       'costa': [(.97,.96,.93),(.96,.94,.88),(.98,.97,.95),(.95,.89,.76),(.97,.95,.91),(.94,.85,.70),(.96,.96,.96),(.92,.80,.68),(.95,.92,.84),(.86,.90,.92)]}
ZOC = [(.74,.69,.62),(.82,.77,.69),(.66,.62,.58),(.84,.72,.60)]; TOL = {'poble': [(.13,.34,.20),(.40,.33,.20),(.45,.16,.12)], 'costa': [(.88,.86,.80),(.16,.32,.50),(.72,.62,.44),(.14,.38,.30)]}
REAL = json.load(open(os.environ['FACH'])) if os.environ.get('FACH') and os.path.exists(os.environ['FACH']) else {}      # color medido en la foto oficial de cada fachada (fachadas_color.py)
BL = None
def real(v):
    t = BL[v[6]][1] if BL is not None and v[6] >= 0 else v[5]
    return REAL.get(str(t.get('ref:catastro', '')).split('.')[-1][:14])
def pisos(v): return max(1, round(v[2]/P))
def clave(v): return (v[6] if v[6] >= 0 else v[7])*7+3
def tipo(v):      # el uso lo dice el Catastro; si no, una planta enorme y baja es una nave
    t = BL[v[6]][1] if BL is not None and v[6] >= 0 else v[5]
    if v[2] < 17 and ('industrial' in str(t.get('uso', ''))+str(t.get('building', '')) or t.get('building') in ('warehouse', 'retail') or v[0].area > 1100 and pisos(v) <= 3): return 'nau'
    return 'casa' if pisos(v) <= 3 else 'bloc'
def aspecto(v):
    h = clave(v); c = COL[CAR][h % 10]; r = real(v)
    if r: return ('rajola', tuple(min(1, q*1.12) for q in r['pared'])) if r['ladrillo'] else ('revoco', tuple(r['pared']))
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
                    if CAR == 'costa' and rn.random() < .35: Q(s, yk+2.05, .10, 1.7, .85, 'tela', TOL['costa'][h % 4], .75); est['toldos'] += 1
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
                    if rn.random() < (.42 if CAR == 'costa' else .30): Q(s, yk+2.10, .12, 2.7, 1.0, 'tela', t_, d*.9); est['toldos'] += 1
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
