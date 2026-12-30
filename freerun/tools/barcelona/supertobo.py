"""Súper tobogán: baja en espiral alrededor de una torre y sigue con curvas peraltadas, túneles, caídas, saltos, aceleradores y anillas.
Añadido (capa 'parkour'): no es geometría real. haz(A, ctx) devuelve lo que necesita bcn_tobogan.gd"""
import math, numpy as np
from shapely.geometry import Point
from scipy.spatial import cKDTree
DS, HW, G = 2.0, 3.4, 9.81
import collections
MOT = collections.Counter()
def compone(rn, C, Rt, y0, c):
    """Un intento de recorrido: lista de [x, y, z, rumbo, curvatura, marca] o None. marca: 1 túnel, 2 labio de salto, 3 acelerador, 4 zona limpia"""
    Rh = Rt+7.5; sg = rn.choice((-1, 1)); phi = rn.uniform(0, 6.283); vueltas = rn.choice(c.get('vueltas', (1.25, 1.75, 2.25, 2.75))); cae = rn.uniform(9.5, 12.5)*c.get('pend_helice', 1.0); PF = c.get('pend', 1.0); P = []; y = y0; n = int(vueltas*6.283*Rh/DS); sl = cae/(6.283*Rh); tun = False
    for i in range(n+1):
        a = phi+sg*i*DS/Rh; q = (C[0]+Rh*math.cos(a), C[1]+Rh*math.sin(a)); P.append([q[0], y, q[1], a+sg*math.pi/2, sg/Rh, 1 if (i*DS) % 70 > 46 else 0]); y -= sl*DS
        if not c['ZC'].contains(Point(q)): MOT['la espiral sale de la zona'] += 1; return None
        for l in (-HW-.5, 0, HW+.5):
            qq = (C[0]+(Rh+l)*math.cos(a), C[1]+(Rh+l)*math.sin(a)); su = c['SUP'](*qq)
            if su-c['S1'](*qq) > 1.2 and y < su+2.8: MOT['la espiral choca con un vecino'] += 1; return None
    x, _, z, th, _, _ = P[-1]; res = {'saltos': 0, 'tuneles': int(n*DS/70), 'caidas': 0, 'mar': False, 'piscina': False}; ult = 'helice'
    def paso(k, slope, f):
        nonlocal x, z, th, y
        th += k*DS; x += math.cos(th)*DS; z += math.sin(th)*DS; y -= slope*DS; P.append([x, y, z, th, k, f]); return valido()
    def valido():
        q = (x, z)
        if not c['ZC'].contains(Point(q)): MOT['sale de la zona'] += 1; return 0
        if c['torre'].contains(Point(q)): MOT['vuelve a la torre'] += 1; return 0
        w = (-math.sin(th), math.cos(th)); g = max(c['S1'](x+w[0]*l+math.cos(th)*a_, z+w[1]*l+math.sin(th)*a_) for l in (-HW-.3, 0, HW+.3) for a_ in (-1, 0, 1))      # el suelo más alto bajo todo el ancho
        for l in (-HW, 0, HW):
            qq = (x+w[0]*l, z+w[1]*l); su = c['SUP'](*qq); gg = c['S1'](*qq)
            if su-gg > 1.2 and y < su+2.8: MOT['choca a %d m de altura' % (int((y-gg)//20)*20)] += 1; return 0
        if y-g < 8 and any(math.dist(q, o) < r+HW+1 for o, r in c['OCU']): MOT['algo en el suelo'] += 1; return 0
        if c['esmar'](q): return 2 if y-c['MAR'] < 5.5 else 1
        return 3 if y <= g+.5 else 1
    def elemento(t):
        nonlocal y
        v = 1
        if t == 'curva':
            R = rn.uniform(17, 32); ang = rn.uniform(.9, 2.4); m = c['meta']; lado = 1 if (math.cos(th)*(m[1]-z)-math.sin(th)*(m[0]-x)) > 0 else -1      # tira hacia el centro del mapa
            k = (lado if rn.random() < .75 else -lado)/R; s_ = rn.uniform(.14, .24)*PF; f = 1 if rn.random() < .35 else 0; res['tuneles'] += f
            for i in range(int(ang*R/DS)):
                v = paso(k, s_, f)
                if v != 1: break
        elif t == 'recta':
            for i in range(rn.randint(6, 12)):
                v = paso(0, .2*PF, 0)
                if v != 1: break
        elif t == 'turbo':
            for i in range(11):
                v = paso(0, .16*PF, 3 if i < 4 else 0)
                if v != 1: break
        elif t == 'ese':                                  # eses cerradas: tres curvas seguidas a un lado y a otro
            res['eses'] = res.get('eses', 0)+1
            R = rn.uniform(13, 17); lado = rn.choice((-1, 1))
            for j in range(3):
                for i in range(int(rn.uniform(.75, 1.05)*R/DS)):
                    if v == 1: v = paso(lado/R, .15*PF, 0)
                lado = -lado
        elif t == 'olas':                                 # montaña rusa: tres lomas seguidas
            res['olas'] = res.get('olas', 0)+1
            for j in range(3):
                for s_ in (-.10, -.16, -.06, .12, .34, .34, .20, .06):
                    if v == 1: v = paso(0, s_, 0)
        elif t == 'caida':
            res['caidas'] += 1
            for i in range(rn.randint(6, 9)):
                v = paso(0, .55, 0)
                if v != 1: break
            for i in range(5):
                if v != 1: break
                v = paso(0, .08, 0)
        else:
            res['saltos'] += 1
            for i, s_ in enumerate([.12]*3+[-.05, -.20, -.30]):
                v = paso(0, s_, 4)
                if v != 1: break
            if v == 1:
                P[-1][5] = 2; y -= 2.0
                for i in range(18):
                    v = paso(0, .16*max(PF, .7), 4)
                    if v != 1: break
        return v
    for _ in range(70):
        h = y-c['S1'](x, z); op = ['curva', 'curva', 'ese', 'olas', 'caida', 'salto', 'salto', 'turbo', 'recta'] if h > 14 else ['curva', 'recta', 'ese']; v = 0
        for prueba in range(9):                         # si un tramo choca, se deshace y se prueba otro
            t = rn.choice([o for o in op if o != ult or o == 'curva']); g0 = (x, z, th, y, len(P), dict(res)); v = elemento(t)
            if v: ult = t; break
            x, z, th, y = g0[:4]; del P[g0[4]:]; res.update(g0[5])
        if v == 0: return None
        h = y-c['S1'](x, z)
        if v == 1 and 6.5 < h < 11.5:                   # piscina de llegada en alto: plataforma libre de edificios
            ok = True; w = (-math.sin(th), math.cos(th))
            for a_ in range(0, 22, 3):
                for l in (-HW-1, 0, HW+1):
                    q = (x+math.cos(th)*a_+w[0]*l, z+math.sin(th)*a_+w[1]*l)
                    if not c['ZC'].contains(Point(q)) or c['esmar'](q) or c.get('SUPP', c['SUP'])(*q)-c['S1'](*q) > 1.2: ok = False
            if ok:
                for i in range(9): x += math.cos(th)*DS; z += math.sin(th)*DS; P.append([x, y, z, th, 0, 4])
                res['piscina'] = True; break
        if v == 3:                                      # llega al suelo: frenada
            for i in range(9):
                x += math.cos(th)*DS; z += math.sin(th)*DS; w = (-math.sin(th), math.cos(th)); g = max(c['S1'](x+w[0]*l+math.cos(th)*a_, z+w[1]*l+math.sin(th)*a_) for l in (-HW-.3, 0, HW+.3) for a_ in (-1, 0, 1))+.06
                if not c['ZC'].contains(Point(x, z)) or c['esmar']((x, z)) or c['SUP'](x, z)-g > 1.2 or abs(g+.08-P[-1][1]) > .55 or any(math.dist((x, z), o) < r+HW+1 for o, r in c['OCU']): MOT['sin sitio para frenar'] += 1; return None
                P.append([x, g+.08, z, th, 0, 4])
            break
        if v == 2: res['mar'] = True; P.append([x+math.cos(th)*DS, y, z+math.sin(th)*DS, th, 0, 4]); break
    else: MOT['no llega abajo'] += 1; return None
    A = np.array([p[:3] for p in P]); T = cKDTree(A)
    for i, j in T.query_pairs(8.6):
        if abs(i-j)*DS > 44: MOT['se cruza consigo'] += 1; return None
    res['largo'] = len(P)*DS; res['nota'] = res['largo']+300*min(res['saltos'], 5)+90*res.get('eses', 0)+90*res.get('olas', 0)+30*res['tuneles']+40*res['caidas']+(120 if res['mar'] else 0)+60*vueltas; res['vueltas'] = vueltas; res['sg'] = sg; res['phi'] = phi; res['Rh'] = Rh
    return P, res
def haz(A, c, nombre, col, intentos=260):
    rn, C, Rt, y0 = c['rn'], c['C'], c['Rt'], c['y0']; mejor = None
    for _ in range(intentos):
        r = compone(rn, C, Rt, y0, c)
        if r and r[1]['largo'] < 900 and (mejor is None or r[1]['nota'] > mejor[1]['nota']): mejor = r
    if not mejor: print('   motivos', MOT.most_common(8)); MOT.clear(); return None
    MOT.clear()
    P, res = mejor; n = len(P); X = np.array([p[:3] for p in P]); TH = np.array([p[3] for p in P]); KK = np.array([p[4] for p in P]); F = [p[5] for p in P]
    KS = np.convolve(np.pad(KK, 4, 'edge'), np.ones(9)/9, 'valid'); TB = np.tan(np.clip(np.arctan(KS*11.0**2/G), -.40, .40)); D = np.c_[np.cos(TH), np.sin(TH)]; W = np.c_[-np.sin(TH), np.cos(TH)]; S = np.arange(n)*DS
    TXZ = cKDTree(X[:, [0, 2]])
    pt = lambda i, l, dy=0.0: (X[i, 0]+W[i, 0]*l, X[i, 1]-l*TB[i]+dy, X[i, 2]+W[i, 1]*l)
    def cara(i, mat, q, hacia, cl, uv=None, niv='detalle'):
        f = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); A.add((A.sec(X[i, 0], X[i, 2]), 'parkour', niv, mat), q, [(0,1,2),(0,2,3)] if f@np.array(hacia) > 0 else [(0,2,1),(0,3,2)], cl, uv)
    def choca(i, pts): A.COL[A.sec(X[i, 0], X[i, 2])]['convexos'].append(['parkour']+[round(float(v), 3) for u in pts for v in u])
    osc = tuple(k*.62 for k in col)
    for i in range(n-1):
        j = i+1; salto = X[i, 1]-X[j, 1] > 1.5
        if salto:                                       # escalón tras el labio: el suelo sigue 2 m más abajo
            q = [pt(i, -HW), pt(i, HW), (pt(i, HW)[0], X[j, 1]-.3, pt(i, HW)[2]), (pt(i, -HW)[0], X[j, 1]-.3, pt(i, -HW)[2])]; cara(i, 'cl_tobo', q, (D[i, 0], 0, D[i, 1]), osc); k0 = [pt(i, -HW, -2.3), pt(i, HW, -2.3), pt(j, HW), pt(j, -HW)]; cara(i, 'cl_tobo', k0, (0, 1, 0), col); choca(i, k0+[(a, b-.3, d) for a, b, d in k0])
        else:
            q = [pt(i, -HW), pt(i, HW), pt(j, HW), pt(j, -HW)]; qb = [(a, b-.3, d) for a, b, d in q]; cara(i, 'cl_tobo', q, (0, 1, 0), col if F[i] != 3 else (.5,.42,.10)); cara(i, 'cl_tobo', qb, (0, -1, 0), osc); choca(i, q+qb)
            a_ = [pt(i, -HW, .07), pt(i, HW, .07), pt(j, HW, .07), pt(j, -HW, .07)]; cara(i, 'corrent', a_, (0, 1, 0), (1,1,1), [(0, S[i]/4), (1, S[i]/4), (1, S[j]/4), (0, S[j]/4)], 'detalleuv')
            if F[i] == 3:                               # acelerador: flechas de luz
                for l in (-1.6, 0, 1.6): v_ = [pt(i, l-.5, .10), pt(i, l+.5, .10), pt(j, l, .10)]; A.add((A.sec(X[i, 0], X[i, 2]), 'parkour', 'detalle', 'cl_luz'), v_+v_, [(0,1,2),(3,5,4)], (.5,.42,.05))
        for sg in (-1, 1):
            alto = 1.15+(1.0 if sg*KS[i] < -.02 else 0); l0, l1 = sg*HW, sg*(HW+.18); y0i = min(X[i, 1], X[j, 1]) if salto else None
            i0 = [pt(i, l0, -.3 if not salto else -2.3), pt(j, l0, -.3), pt(j, l0, alto), pt(i, l0, alto)]; i1 = [pt(i, l1, -.3 if not salto else -2.3), pt(j, l1, -.3), pt(j, l1, alto), pt(i, l1, alto)]; nn = (W[i, 0]*sg, 0, W[i, 1]*sg)
            cara(i, 'cl_tobo', i0, tuple(-k for k in nn), col); cara(i, 'cl_tobo', i1, nn, osc); cara(i, 'cl_tobo', [i0[3], i0[2], i1[2], i1[3]], (0, 1, 0), (.5,.5,.5)); choca(i, i0+i1)
        if F[i] == 1 and F[j] == 1 and i % 5 != 4:     # túnel: bóveda con ventanas
            arc = lambda k, t: pt(k, HW*math.cos(t), 1.15+HW*.82*math.sin(t)-HW*math.cos(t)*0+0)
            for a in range(7): t0, t1 = math.pi*a/7, math.pi*(a+1)/7; q = [arc(i, t0), arc(i, t1), arc(j, t1), arc(j, t0)]; A.add((A.sec(X[i, 0], X[i, 2]), 'parkour', 'detalle', 'cl_tobo'), q, [(0,1,2),(0,2,3)], tuple(k*(.45+.25*math.sin(t0)) for k in col))
        if i % 9 == 4 and not salto and not any(abs(j_-i) > 8 and X[j_, 1] < X[i, 1]-1 for j_ in TXZ.query_ball_point(X[i, [0, 2]], HW+1.6)):      # sin pilares que atraviesen el propio tobogán
            g = c['S1'](X[i, 0], X[i, 2]); g = g if not c['esmar']((X[i, 0], X[i, 2])) else c['MAR']-2
            if X[i, 1]-c['SUP'](X[i, 0], X[i, 2]) > 2.5 and X[i, 1]-g > 3: c['pilar']('parkour', 'hormigon', (X[i, 0], g-.5, X[i, 2]), (X[i, 0], X[i, 1]-.4, X[i, 2]), .6, .42, 8, (.80,.79,.77), choca=X[i, 1]-g < 30); A.est['pilares de tobogán'] += 1
    # obstáculos: nunca en la salida, los saltos, sus caídas ni el final
    libre = np.array([f in (0, 1) for f in F]); 
    for i in range(n):
        if F[i] in (2, 4, 3): libre[max(0, i-6):i+3] = False
    libre[:16] = False; libre[-12:] = False; ob = []; pasos = [(0.0, 0.0)]; s = 34.0; prev = None; lado = 1
    while s < S[-1]-24:
        i = int(s/DS)
        if not libre[max(0, i-2):i+6].all(): s += DS; continue
        plano = abs(TB[i]) < .10; t = rn.choice([o for o in (('pilar', 'media', 'doble', 'viga', 'puerta', 'zigzag') if plano else ('pilar', 'media', 'doble')) if o != prev]); prev = t; lado = -lado if rn.random() < .7 else lado; u = tuple(W[i]); kc = (.5,.5,.5)
        at = lambda l, d=0: (X[min(i+d, n-1), 0]+W[min(i+d, n-1), 0]*l, X[min(i+d, n-1), 1]-l*TB[min(i+d, n-1)], X[min(i+d, n-1), 2]+W[min(i+d, n-1), 1]*l)
        if t == 'pilar':
            for l, d in ((lado*HW*.45, 0), (-lado*HW*.5, 2)): q = at(l, d); A.prisma('parkour', 'detalle', 'cl_aviso', (q[0], q[1]-.2, q[2]), .42, .42, 2.3, 10, kc, True)
            pa = -lado*HW*.1
        elif t == 'media': q = at(lado*HW*.52); A.caja('parkour', 'detalle', 'cl_aviso', (q[0], q[1]+.5, q[2]), (HW*.98, 1.7, .34), u, kc, True); pa = -lado*HW*.5
        elif t == 'doble':
            for l in (-HW*.62, HW*.62): q = at(l); A.prisma('parkour', 'detalle', 'cl_aviso', (q[0], q[1]-.2, q[2]), .55, .55, 2.3, 10, kc, True)
            pa = 0.0
        elif t == 'viga': q = at(0); A.caja('parkour', 'detalle', 'cl_aviso', (q[0], q[1]+1.34, q[2]), (HW*2+.3, .30, .34), u, kc, True); pa = lado*HW*.4
        elif t == 'puerta':
            ce = lado*HW*.3; g = 1.1
            for a, b in ((-HW, ce-g), (ce+g, HW)): q = at((a+b)/2); A.caja('parkour', 'detalle', 'cl_aviso', (q[0], q[1]+.55, q[2]), (b-a, 1.3, .32), u, kc, True)
            pa = ce
        else:
            for l, d in ((lado*HW*.58, 0), (-lado*HW*.58, 3), (lado*HW*.58, 6)): q = at(l, d); A.caja('parkour', 'detalle', 'cl_aviso', (q[0], q[1]+.5, q[2]), (HW*.8, 1.2, .30), tuple(W[min(i+d, n-1)]), kc, True)
            pa = 0.0
        ob.append([round(s, 1), t]); pasos.append((s, pa)); s += {'zigzag': 26, 'pilar': 18}.get(t, 14)+rn.uniform(0, 6)
    pasos.append((S[-1], 0.0)); ps, pl = np.array(pasos).T; an = []
    for i in range(8, n-6):                               # anillas: marcan por dónde se pasa cada obstáculo
        if i % 3 or F[i] == 2: continue
        l = float(np.interp(S[i], ps, pl))+.9*math.sin(S[i]/11.0)*(1 if F[i] != 4 else 0); l = max(-HW+.9, min(HW-.9, l)); q = pt(i, l, .62 if F[i] != 4 else 1.6); an.append([round(float(v), 2) for v in q]+[i])
    A.est['metros de súper tobogán'] += S[-1]; A.est['anillas'] += len(an); A.est['saltos de tobogán'] += res['saltos']
    return {'p': [[round(float(v), 2) for v in p] for p in X], 'w': HW-.3, 'obst': ob, 'largo': round(float(S[-1]), 1), 'nombre': nombre, 'f': [int(f) for f in F], 'anillas': an, 'datos': {k: (round(v, 2) if isinstance(v, float) else v) for k, v in res.items()}}, P, res
