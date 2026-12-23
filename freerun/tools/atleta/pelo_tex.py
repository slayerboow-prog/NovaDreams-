"""Textura del pelo: 8 cintas de hebras finas (R luz de cada hebra · G alfa · B largo).   python3 pelo_tex.py assets/characters/atleta/pelo.png"""
import sys, numpy as np, cv2
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
N, COL, X = 1024, 8, 4; an = N // COL; at = np.zeros((N, N, 3), np.float32); f = np.linspace(0, 1, N)[:, None]
for m in range(COL):
    r = np.random.default_rng(90 + m); H, W = N * 2, an * X; a = np.zeros((H, W), np.float32); lu = np.full((H, W), .5, np.float32); fila = np.arange(H)[:, None]; cx = np.arange(W)[None]
    for k in range([46, 40, 50, 36, 44, 30, 24, 14][m]):       # las últimas cintas, más ralas: contorno y pelos sueltos
        x0 = r.uniform(.07, .93); xf = .5 + (x0 - .5) * r.uniform(.45, .95); fin = r.uniform(.60, .97); t = np.linspace(0, 1, H)[:, None]
        x = x0 + (xf - x0) * t ** 1.5 + r.uniform(.004, .022) * np.sin(t * r.uniform(2, 7) + r.uniform(0, 6)); an_h = r.uniform(4.0, 8.0) * (1 - .75 * st(fin * .45, fin, t)) * (t < fin)
        c = np.clip(an_h / 2 + .5 - np.abs(cx - x * W), 0, 1); redonda = 1 - .35 * np.clip(np.abs(cx - x * W) / np.maximum(an_h / 2, .5), 0, 1) ** 2; lz = r.uniform(.22, 1.0) ** .8
        lu = lu * (1 - c) + lz * redonda * c; a = np.maximum(a, c)
    a = cv2.resize(a, (an, N), interpolation=cv2.INTER_AREA); lu = cv2.resize(lu, (an, N), interpolation=cv2.INTER_AREA)
    if m < 6: a = np.maximum(a, (1 - st(.0, .22, f)) * (np.abs(np.linspace(-1, 1, an))[None] < .72))      # cerca de la raíz, tupido
    a *= (np.abs(np.linspace(-1, 1, an))[None] < .97); at[:, m * an:(m + 1) * an] = np.dstack([lu, a, np.broadcast_to(1 - f, (N, an))])
at[-14:, :, 1] = 0      # la punta acaba vacía
cv2.imwrite(sys.argv[1], (np.clip(at, 0, 1) * 255 + .5).astype(np.uint8)[..., ::-1])
