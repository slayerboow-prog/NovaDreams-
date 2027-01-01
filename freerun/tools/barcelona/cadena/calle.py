# calle.py zona la lo [h] : punto sobre la calle más cercana mirando a lo largo de ella
import sys,json,math
z,la,lo=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); h=sys.argv[4] if len(sys.argv)>4 else '2.2'; b=None
for e in json.load(open(f'/tmp/claude-0/s/230363906054/scratchpad/osm/{z}_l.json'))['elements']:
    t=e.get('tags',{}); g=e.get('geometry') or []
    if t.get('highway') not in('residential','tertiary','living_street','pedestrian','secondary') or len(g)<2 or t.get('area')=='yes': continue
    for p,q in zip(g,g[1:]):
        L=math.hypot((p['lat']-q['lat'])*111200,(p['lon']-q['lon'])*87700)
        if L<35: continue
        m=((p['lat']*.8+q['lat']*.2),(p['lon']*.8+q['lon']*.2)); d=math.hypot((m[0]-la)*111200,(m[1]-lo)*87700)
        if b is None or d<b[0]: b=(d,m,q)
print(f"{b[1][0]:.6f},{b[1][1]:.6f},{h}>{b[2]['lat']:.6f},{b[2]['lon']:.6f},1.6")
