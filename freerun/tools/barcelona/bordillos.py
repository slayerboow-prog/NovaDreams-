"""Bordillos reales (ICGC, topografia territorial, CC BY 4.0): líneas de acera, medianas e isletas, en grados. uso: bordillos.py salida.json la0 lo0 la1 lo1"""
# en EPSG:3857: en grados el servidor deforma la escala vertical del SVG
import sys, re, json, math, urllib.request, urllib.parse, time
out = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); PX = 1600; D = .0032
MX = lambda lo: math.radians(lo)*6378137.0
MY = lambda la: math.log(math.tan(math.pi/4+math.radians(la)/2))*6378137.0
LO = lambda x: math.degrees(x/6378137.0)
LA = lambda y: math.degrees(2*math.atan(math.exp(y/6378137.0))-math.pi/2)
def pide(capa, a0, o0, a1, o1, W, H):
    u = 'https://geoserveis.icgc.cat/servei/catalunya/topografia-territorial/wms?'+urllib.parse.urlencode(dict(SERVICE='WMS', VERSION='1.3.0', REQUEST='GetMap', LAYERS=capa, STYLES='', CRS='EPSG:3857', BBOX=f'{MX(o0)},{MY(a0)},{MX(o1)},{MY(a1)}', WIDTH=W, HEIGHT=H, FORMAT='image/svg+xml'))
    for k in range(5):
        try: return urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'map-tool/1.0'}), timeout=90).read().decode('utf8', 'ignore')
        except Exception as e: print(str(e)[:80]); time.sleep(3)
    return ''
def lee(s, a0, o0, a1, o1, W, H):
    """Trazos del SVG -> listas de (lat, lon), recortados a su recuadro para que dos recuadros vecinos no repitan línea."""
    from shapely.geometry import LineString, box
    R = []; caja = box(o0, a0, o1, a1)
    for m, d in re.findall(r'<g transform="matrix\(([^)]*)\)">\s*<path d="([^"]*)"\s+stroke="#', s):
        a, b, c, e, f, g = map(float, m.split())
        for tr in d.split('M')[1:]:
            q = [float(v) for v in re.findall(r'-?\d+\.?\d*(?:e-?\d+)?', tr)]; P = [(LO(MX(o0)+(a*x+f)/W*(MX(o1)-MX(o0))), LA(MY(a1)-(e*y+g)/H*(MY(a1)-MY(a0)))) for x, y in zip(q[::2], q[1::2])]
            if len(P) < 2: continue
            l = LineString(P).intersection(caja)
            for t in getattr(l, 'geoms', [l]):
                if t.geom_type == 'LineString' and not t.is_empty: R.append([[round(y, 8), round(x, 8)] for x, y in t.coords])
    return R
if __name__ == '__main__':
    R = []; nl, no = math.ceil((la1-la0)/D), math.ceil((lo1-lo0)/(D*1.33))
    for i in range(nl):
        for j in range(no):
            a0, o0 = la0+i*(la1-la0)/nl, lo0+j*(lo1-lo0)/no; a1, o1 = la0+(i+1)*(la1-la0)/nl, lo0+(j+1)*(lo1-lo0)/no; W, H = PX, round(PX*(MY(a1)-MY(a0))/(MX(o1)-MX(o0))); R += lee(pide('280_construccions_l', a0, o0, a1, o1, W, H), a0, o0, a1, o1, W, H)
    json.dump(R, open(out, 'w')); print(out, 'trazos', len(R), 'km', round(sum(math.hypot((q[0]-p[0])*111.07, (q[1]-p[1])*83.4) for l in R for p, q in zip(l[:-1], l[1:])), 1))
