"""Fachadas del Eixample. No hay dato oficial de cada fachada: se levantan con los tipos de casa que de verdad hay en el barrio, elegidos por edificio, y los
edificios conocidos llevan sus rasgos propios (a mano, simplificados)."""
import math, random, numpy as np
P = 3.2
def tipo(v): h = v[6] if v[6] >= 0 else v[7]; return ('clasica', 'clasica', 'tribuna', 'clasica', 'modernista', 'tribuna', 'racional')[(h*5+2) % 7]
def fachada(A, v, a, b, u, n, L, y0, yb, top, col, mat, libre, nom=''):
    y = v[8]; m = lambda s, d=0.0: (a[0]+u[0]*s+n[0]*d, a[1]+u[1]*s+n[1]*d); est = A.est; rn = random.Random(v[7]*131+int(L*10))
    def C(s, yy, d, t, mt='piedra', cl=(1, 1, 1), ch=False, niv='detalle', ver=True, sin=()): c = m(s, d); A.caja0('estimado', niv, mt, (c[0], yy, c[1]), t, u, cl, choca=ch, ver=ver, n=n if niv != 'fino' else None, sin=sin)
    Q = lambda s, yy, d, w, h, mt, cl, inc=0.0: A.cuadro('estimado', 'detalleuv', mt, (m(s, d)[0], yy, m(s, d)[1]), w, h, u, n, cl, inc=inc)
    ks = [k for k in range(max(1, math.ceil((yb-y+.3)/P)), 40) if y+k*P+2.7 < top]; tp = tipo(v)
    if A.MODERNO: tp = 'racional' if v[7] % 7 else tp      # barrio de bloques de los sesenta: ventana apaisada y balcón de losa
    if 'batlló' in nom and 'casa batlló' == nom: tp = 'batllo'
    if nom == 'casa amatller': tp = 'amatller'
    cl = tuple(min(1, q*1.06) for q in col); est['fachadas del Eixample: '+tp] += 1
    # coronación: cornisa con ménsulas y, según la casa, balaustrada, remate curvo o escalonado
    C(L/2, top-.12, .24, (L+.1, .26, .50), ch=True, cl=cl); C(L/2, top-.34, .12, (L, .16, .26), cl=cl)
    if L > 2.5 and tp != 'racional':
        for s in np.arange(.5, L-.2, 1.5): C(s, top-.55, .15, (.20, .34, .30), cl=cl, sin=(1,))
    if not ks: return
    if tp == 'racional':      # años treinta a sesenta: ventanas apaisadas y balcones de losa
        nb = max(1, int(L//3.6))
        for k in ks:
            yk = y+k*P
            for i in range(nb):
                s = L*(i+.5)/nb
                if (i+v[7]) % 3 == 0 and libre > 3 and L > 4: C(s, yk+.02, .5, (3.1, .14, 1.0), ch=True); Q(s, yk+.56, 1.0, 3.1, .95, 'reixa', (.10, .10, .11)); C(s, yk+1.05, 1.0, (3.1, .05, .06), 'hierro', ch=True); C(s, yk+.55, 1.0, (3.1, .9, .05), 'hierro', ch=True, ver=False); Q(s, yk+1.2, .03, 2.4, 2.2, 'ventana', (rn.random(), rn.random(), 1.0)); est['balcones'] += 1
                else: Q(s, yk+1.6, .03, 2.1, 1.35, 'ventana', (rn.random(), rn.random(), .6)); C(s, yk+.87, .11, (2.4, .09, .24), ch=True); est['ventanas'] += 1
        return
    # planta baja de sillería con pilastras, y faja sobre los comercios
    if yb-y < 1.0 and top-y > 9:
        C(L/2, y+P+.02, .16, (L, .22, .34), cl=cl, ch=True)
        for s in ((.28, L-.28) if L > 5 else ()): C(s, y+P/2, .08, (.5, P, .16), cl=cl)
    nv = max(1, int(L//2.95)); pas = L/nv; tri = []
    if tp in ('tribuna', 'modernista') and L > 6 and libre > 5: tri = [nv//2] if nv % 2 else ([0, nv-1] if nv > 3 else [0])
    if tp == 'batllo' and L > 6: tri = list(range(nv))
    if tp == 'amatller' and L > 6: tri = [nv-1]
    ult = ks[-1]; kt = [k for k in ks if k <= (1 if tp == 'batllo' else 3) and k < ult]
    for i in tri:      # tribuna: cuerpo acristalado en voladizo
        if not kt: continue
        s = pas*(i+.5); w = min(pas*(.98 if tp == 'batllo' else .86), 3.0); D = 1.0; yt0, yt1 = y+kt[0]*P-.1, y+(kt[-1]+1)*P-.1
        C(s, yt0-.12, D/2, (w+.2, .24, D+.12), cl=cl, ch=True); C(s, yt0-.42, D*.3, (w*.6, .4, D*.6), cl=cl); C(s, yt1+.04, D/2, (w+.24, .20, D+.2), cl=cl, ch=True); C(s, (yt0+yt1)/2, D/2, (w-.05, yt1-yt0, D-.05), 'piedra', cl, ch=True, ver=False)
        for k in kt:
            yk = y+k*P-.1; C(s, yk+.36, D-.05, (w, .72, .10), cl=cl); Q(s, yk+1.86, D-.02, w-.16, 2.2, 'ventana', (rn.random(), rn.random(), 1.0)); C(s, yk+P-.10, D-.04, (w, .22, .12), cl=cl)
            for q in (-w/2+.05, 0, w/2-.05): C(s+q, yk+P/2, D-.02, (.10, P, .12), cl=cl, sin=(1, -1))
            for q in (-w/2, w/2): c = m(s+q, D/2); A.caja0('estimado', 'detalle', 'piedra', (c[0], yk+P/2, c[1]), (.08, P-.1, D), u, cl)
        est['tribunas'] += 1
        Q(s, yt1+.58, D+.02, w+.1, .92, 'reixa', (.10, .10, .11)); C(s, yt1+1.05, D+.02, (w+.15, .05, .07), 'hierro', ch=True)
    for k in ks:
        yk = y+k*P; f = ks.index(k); pr = k == 1; d = max(.34, .78-.12*f)
        corr = pr and tp == 'clasica' and L > 5 and libre > 4
        if corr: C(L/2, yk+.02, d/2, (L-.5, .16, d), cl=cl, ch=True); Q(L/2, yk+.60, d-.03, L-.5, .95, 'reixa', (.09, .09, .10)); C(L/2, yk+1.08, d-.03, (L-.5, .05, .08), 'hierro', ch=True); C(L/2, yk+.6, d-.03, (L-.5, .95, .05), 'hierro', ch=True, ver=False); est['balcones corridos'] += 1
        for i in range(nv):
            if i in tri and k in kt: continue
            s = pas*(i+.5); alta = k == ult and len(ks) > 3
            if tp == 'batllo' and not alta:      # las barandillas-máscara
                Q(s, yk+1.3, .03, 1.15, 2.2, 'ventana', (rn.random(), rn.random(), 1.0)); C(s, yk+.04, .34, (1.5, .12, .66), cl=(1, .98, .92), ch=True); C(s, yk+.50, .60, (1.5, .82, .10), 'piedra', (1, .98, .90), ch=True)
                for q in (-.36, .36): C(s+q, yk+.58, .66, (.42, .34, .04), 'hierro')
                C(s, yk+.94, .56, (1.62, .10, .24), 'piedra', (1, .98, .90), ch=True); continue
            w = min(1.10, pas*.5)
            if alta: Q(s, yk+1.65, .03, .95, 1.35, 'ventana', (rn.random(), rn.random(), .6)); C(s, yk+.92, .10, (1.2, .10, .22), cl=cl, ch=True); hv, y1 = 1.35, yk+.97
            else:
                Q(s, yk+1.31, .03, w, 2.42, 'ventana', (rn.random(), rn.random(), 1.0)); hv, y1 = 2.42, yk+.10
                if not corr and libre > 2.4: C(s, yk+.03, d/2, (w+.75, .12, d), cl=cl, ch=True); Q(s, yk+.60, d-.03, w+.72, .95, 'reixa', (.09, .09, .10)); C(s, yk+1.08, d-.03, (w+.75, .05, .07), 'hierro', ch=True); C(s, yk+.6, d-.03, (w+.75, .95, .05), 'hierro', ch=True, ver=False); [C(s+q*(w/2-.05), yk-.16, d*.4, (.14, .26, d*.7), cl=cl, sin=(1,)) for q in ((-1, 1) if f < 3 else ())]; est['balcones'] += 1
            if f >= 3: C(s, y1+hv/2+.08, .005, (w+.42, hv+.30, .03), cl=tuple(q*.93 for q in cl)); C(s, y1+hv+.28, .07, (w+.5, .10, .16), cl=cl, sin=(1,)); continue      # pisos altos: marco plano y una moldura
            for q in (-w/2-.10, w/2+.10): C(s+q, y1+hv/2, .05, (.18, hv, .12), cl=cl, sin=(1, -1))      # jambas y dintel de piedra
            C(s, y1+hv+.13, .08, (w+.44, .24, .18), cl=cl)
            if f < 2 and tp != 'modernista': C(s, y1+hv+.32, .16, (w+.62, .10, .32), cl=cl); f % 2 == 0 and C(s, y1+hv+.44, .10, (w*.55, .16, .16), cl=cl)      # guardapolvo
            if tp == 'modernista': C(s, y1+hv+.36, .09, (w*.8, .26, .16), cl=cl); C(s, y1+hv+.56, .09, (w*.42, .20, .16), cl=cl)      # remate floral, en escalones
            if rn.random() < .42 and not alta: Q(s, y1+hv-.42*rn.random()-.35, .08, w, .85, 'persianeta', (.22, .36, .27) if v[7] % 3 else (.40, .28, .18))
    if tp in ('modernista', 'amatller', 'batllo') and L > 6 and yb-y < 1.5:      # remate por encima de la cornisa
        N = 9 if tp == 'amatller' else 14
        for j in range(N):
            t = (j+.5)/N; h = {'amatller': 4.6*(1-abs(2*t-1)), 'batllo': 3.4*math.sin(math.pi*min(t*1.12, 1))+.3, 'modernista': 1.9*math.sin(math.pi*t)**1.5+.25}[tp]; h = round(h/.55)*.55 if tp == 'amatller' else h
            if h > .2: C(L*t, top+.8+h/2, .02, (L/N+.02, h, .34), 'trencadis' if tp == 'batllo' else 'revoco', (.45, .62, .55) if tp == 'batllo' else cl, ch=True); C(L*t, top+.8+h+.05, .02, (L/N+.04, .12, .46), 'piedra', cl)
        est['remates modernistas'] += 1
        if tp == 'batllo': c = m(L*.24, -1.0); A.prisma('estimado', 'detalle', 'piedra', (c[0], top, c[1]), .75, .62, 5.6, 12, (1, .98, .92), choca=True); A.prisma('estimado', 'detalle', 'trencadis', (c[0], top+5.6, c[1]), .85, .10, 1.7, 12, (.55, .66, .55)); C(L*.24, top+8.0, -1.0, (1.0, .22, .22)); C(L*.24, top+8.0, -1.0, (.22, 1.1, .22))

def patio(A, v, a, b, u, n, L, y0, yb, top, col, mat, libre):
    """Fachada de patio de manzana: ventanas con alféizar, algún balcón de losa y una faja por planta para trepar. Sin molduras."""
    y = v[8]; m = lambda s, d=0.0: (a[0]+u[0]*s+n[0]*d, a[1]+u[1]*s+n[1]*d); rn = random.Random(v[7]*17+int(L*10)); est = A.est; cl = tuple(min(1, q*1.04) for q in col); nv = max(1, int(L//2.95)); pas = L/nv
    def C(s, yy, d, t, mt='piedra', ver=True, ch=True): c = m(s, d); A.caja0('estimado', 'detalle', mt, (c[0], yy, c[1]), t, u, cl if mt == 'piedra' else (1, 1, 1), choca=ch, ver=ver, n=n)
    def Q(s, yy, d, w, h, mt, c_): A.cuadro('estimado', 'detalleuv', mt, (m(s, d)[0], yy, m(s, d)[1]), w, h, u, n, c_)
    C(L/2, top-.12, .24, (L+.1, .26, .50))      # la cornisa: hace falta para agarrarse y subir a la azotea
    for k in range(max(1, math.ceil((yb-y+.3)/P)), 40):
        yk = y+k*P
        if yk+2.7 >= top: break
        if k == 1 and tipo(v) == 'clasica' and L > 5 and libre > 4: C(L/2, yk+.02, .36, (L-.5, .16, .72)); Q(L/2, yk+.60, .69, L-.5, .95, 'reixa', (.09, .09, .10)); C(L/2, yk+1.08, .69, (L-.5, .05, .08), 'hierro'); C(L/2, yk+.6, .69, (L-.5, .95, .05), 'hierro', ver=False); est['balcones corridos'] += 1; [Q(pas*(i+.5), yk+1.31, .03, 1.05, 2.42, 'ventana', (rn.random(), rn.random(), 1.0)) for i in range(nv)]; continue
        for i in range(nv):
            s = pas*(i+.5)
            if libre > 2.4 and not (yk+P+2.7 >= top and k > 3): bw = min(1.10, pas*.5)+.75; C(s, yk+.03, .3, (bw, .12, .6)); Q(s, yk+.6, .57, bw, .95, 'reixa', (.12, .12, .13)); C(s, yk+1.08, .57, (bw, .05, .06), 'hierro'); C(s, yk+.6, .57, (bw, .95, .05), 'hierro', ver=False); Q(s, yk+1.25, .03, 1.1, 2.3, 'ventana', (rn.random(), rn.random(), 1.0)); est['balcones'] += 1
            else: Q(s, yk+1.6, .03, 1.05, 1.35, 'ventana', (rn.random(), rn.random(), .6)); C(s, yk+.88, .10, (1.35, .09, .22)); est['ventanas'] += 1
    est['fachadas de patio'] += 1
