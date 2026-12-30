"""Baja de OpenStreetMap todo lo de una zona (con geometría) y sus comercios. uso: baja_zona.py nombre lat0 lon0 lat1 lon1 [margen en grados]"""
import json, urllib.request, urllib.parse, time, sys
n = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); m = float(sys.argv[6]) if len(sys.argv) > 6 else .0012; S = '/tmp/claude-0/s/230363906054/scratchpad/osm/'
b = f'{la0-m},{lo0-m*1.33},{la1+m},{lo1+m*1.33}'
def pide(q, f):
    for k in range(6):
        for u in ('https://overpass.private.coffee/api/interpreter', 'https://overpass-api.de/api/interpreter', 'https://overpass.kumi.systems/api/interpreter'):
            try:
                r = urllib.request.urlopen(urllib.request.Request(u, data=urllib.parse.urlencode({'data': q}).encode(), headers={'User-Agent': 'map-tool/1.0'}), timeout=60).read(); d = json.loads(r); open(S+f, 'wb').write(r); print(f, len(r), len(d['elements']), d['osm3s']['timestamp_osm_base']); return
            except Exception as e: print(str(e)[:70]); time.sleep(3)
pide(f'[out:json][timeout:90];(nwr({b}););out body geom;', n+'.json')
pide(f'[out:json][timeout:60];(node[shop]({b});node[amenity~"restaurant|cafe|bar|pub|fast_food|pharmacy|bank|theatre|cinema|library"]({b});node[tourism]({b}););out body;', n+'_comercios.json')
