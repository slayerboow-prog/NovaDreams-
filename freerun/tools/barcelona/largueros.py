"""Los dos largueros de cada pasarela de barras entre azoteas se dibujaban pero no chocaban: se añade su choque a los sectores ya generados.
(El generador ya los hace sólidos.)  uso: largueros.py carpeta_del_barrio ..."""
import sys, json, gzip, math, collections
for A in sys.argv[1:]:
    A = A.rstrip('/')+'/'; m = json.load(gzip.open(A+'distrito.json.gz')); S = m['sector_m']; N = collections.defaultdict(list)
    for x, t, z, nx, nz, g, d, Y, nb in m.get('cadenas', []):
        ux, uz = -nz, nx; k = math.hypot(nx, nz); nx, nz, ux, uz = nx/k, nz/k, ux/k, uz/k; L = g+1.1; np_ = max(1, math.ceil(L/14))
        for sg in (-1.35, 1.35):
            for i in range(np_):
                q = -.55+L*(i+.5)/np_; cx, cz = x+ux*sg+nx*q, z+uz*sg+nz*q
                N[(math.floor(cx/S), math.floor(cz/S))].append(['parkour', round(cx, 3), round(Y, 3), round(cz, 3), round(L/np_+.02, 3), .044, .044, round(math.atan2(-nz, nx), 4)])
    n = 0
    for (i, j), l in N.items():
        f = A+f's_{i}_{j}.json'; e = json.load(gzip.open(f+'.gz')); ya = {tuple(q) for q in map(tuple, e['cajas'])}; l = [q for q in l if tuple(q) not in ya]; n += len(l)
        if l: e['cajas'] += l; t = json.dumps(e, separators=(',', ':')); open(f, 'w').write(t); open(f+'.gz', 'wb').write(gzip.compress(t.encode(), 9, mtime=0))
    print(A, 'tramos añadidos', n)
