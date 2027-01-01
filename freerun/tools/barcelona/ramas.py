"""Ramas con hojas para los árboles, dibujadas aquí mismo (sin recursos de nadie). Atlas de 2x2: hoja ancha, hoja pequeña, pino y hoja de palmera. uso: ramas.py salida.png"""
import sys, math, random, numpy as np
from PIL import Image, ImageDraw, ImageFilter
R = random.Random(3); N = 512; K = 3; W = N*K
def hoja(d, x, y, a, l, w, c):      # limbo con dos mitades de distinto tono, nervio y punta
    ca, sa = math.cos(a), math.sin(a); f = lambda t, s: (x+ca*l*t-sa*w*s, y+sa*l*t+ca*w*s); T = [0, .12, .3, .5, .7, .87, 1]; A = [0, .62, .98, 1, .72, .34, 0]
    for s, k in ((1, 1.0), (-1, .80)): d.polygon([f(t, 0) for t in T]+[f(t, s*q) for t, q in zip(T[::-1], A[::-1])], fill=tuple(int(v*k) for v in c)+(255,))
    d.line([f(0, 0), f(.95, 0)], fill=tuple(int(min(255, v*1.25)) for v in c)+(255,), width=max(1, int(l*.03)))
def tono(b, v=.22): k = R.uniform(1-v, 1+v); return tuple(min(255, int(q*k*R.uniform(.93, 1.07))) for q in b)
def nueva(): im = Image.new('RGBA', (W, W), (0, 0, 0, 0)); return im, ImageDraw.Draw(im)
def ancha(base, nh, lar, an, ram):
    im, d = nueva(); H = []; tr = (78, 66, 50, 255)
    def rama(x, y, a, l, w, n):
        px, py = x, y; m = 9
        for i in range(m):
            a += R.uniform(-.13, .13); qx, qy = px+math.cos(a)*l/m, py+math.sin(a)*l/m; d.line([(px, py), (qx, qy)], fill=tr, width=max(2, int(w*(1-i/m*.7)))); px, py = qx, qy
            if n and i > 0: rama(px, py, a+R.choice((-1, 1))*R.uniform(.5, 1.05), l*R.uniform(.42, .62)*(1-.35*i/m), w*.55, n-1)
            for _ in range(nh if not n else 1): H.append((px+R.uniform(-9, 9), py+R.uniform(-9, 9), a+R.uniform(-1.25, 1.25), i))
        H.append((px, py, a, 9))
    rama(W*.5, W*.985, -math.pi/2, W*.60, 15*K/3, ram); R.shuffle(H)
    for i, (x, y, a, _) in enumerate(H): k = .52+.62*i/len(H); hoja(d, x, y, a, lar*K*R.uniform(.7, 1.15), lar*K*an*R.uniform(.8, 1.1), tuple(min(255, int(q*k)) for q in tono(base)))      # las de detrás, más oscuras
    return im
def pino():
    im, d = nueva(); T = []
    def rama(x, y, a, l, n):
        m = 7
        for i in range(m):
            a += R.uniform(-.12, .12); q = (x+math.cos(a)*l/m, y+math.sin(a)*l/m); d.line([(x, y), q], fill=(84, 66, 48, 255), width=max(2, int(5*K*(1-i/m)*(.4+.6*n)/2))); x, y = q; T.append((x, y, a))
            if n and i > 0: rama(x, y, a+R.choice((-1, 1))*R.uniform(.45, .95), l*R.uniform(.38, .55), n-1)
    rama(W*.5, W*.985, -math.pi/2, W*.56, 2); R.shuffle(T)
    for i, (x, y, a) in enumerate(T):
        k = .5+.6*i/len(T)
        for _ in range(34): b = a+R.uniform(-1.35, 1.35); l = R.uniform(22, 40)*K; d.line([(x, y), (x+math.cos(b)*l, y+math.sin(b)*l)], fill=tuple(min(255, int(q*k)) for q in tono((92, 116, 62), .18))+(255,), width=max(2, K-1))
    return im
def palma():      # una hoja entera de datilera: raquis y folíolos en V, de abajo (base) a arriba (punta)
    im, d = nueva(); L = []
    for i in range(74):
        t = i/73; y = W*(.985-.86*t); l = W*.47*(math.sin(math.pi*min(1, .10+t*.89))**.75)*(.62 if t < .06 else 1)
        for s in (-1, 1): L.append((t, y, s, l*R.uniform(.86, 1.05), R.uniform(-.07, .07)))
    R.shuffle(L)
    for i, (t, y, s, l, j) in enumerate(L):
        a = -math.pi/2+s*(1.12-.62*t+j); k = .6+.5*i/len(L); x = W/2; e = (x+math.cos(a)*l, y+math.sin(a)*l+l*.10); w = 6.4*K*(1-.35*t); c = tuple(min(255, int(q*k)) for q in tono((112, 132, 82), .14)); mx, my = (x*.55+e[0]*.45, y*.55+e[1]*.45-l*.02)
        d.polygon([(x, y-w*.3), (mx, my-w*.5), e, (mx, my+w*.5), (x, y+w*.3)], fill=c+(255,)); d.line([(x, y), (mx, my), e], fill=tuple(int(q*1.18) if q*1.18 < 255 else 255 for q in c)+(255,), width=2)
    d.polygon([(W*.5-7*K, W), (W*.5+7*K, W), (W*.5+1.2*K, W*.11), (W*.5-1.2*K, W*.11)], fill=(150, 142, 92, 255)); return im
def cierra(im):      # el color sigue más allá del borde de la hoja, para que de lejos no salga un halo oscuro
    im = im.resize((N, N), Image.LANCZOS); a = np.asarray(im).astype(float); al = a[..., 3:]/255; c = a[..., :3]*1.0; fo = (c*al).sum((0, 1))/al.sum(); p = Image.fromarray((c*al).clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)); q = Image.fromarray((al[..., 0]*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)); q = np.asarray(q).astype(float)[..., None]/255; e = np.where(q > .02, np.asarray(p)/np.maximum(q, .02), fo)
    return np.dstack([np.where(al > .5, c, e).clip(0, 255), a[..., 3]]).astype(np.uint8)
A = [cierra(q) for q in (ancha((96, 122, 58), 3, 34, .30, 2), ancha((84, 104, 60), 4, 23, .26, 2), pino(), palma())]
Image.fromarray(np.vstack([np.hstack(A[:2]), np.hstack(A[2:])]), 'RGBA').save(sys.argv[1]); print('ok', [round(float((q[..., 3] > 127).mean()), 2) for q in A])
