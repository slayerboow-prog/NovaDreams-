import sys,json,math
z,la,lo=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); b=None
for e in json.load(open(f'/tmp/claude-0/s/230363906054/scratchpad/osm/{z}_l.json'))['elements']:
    t=e.get('tags',{}); g=e.get('geometry') or []
    if t.get('highway') not in('pedestrian','footway','living_street') or t.get('area')=='yes' or len(g)<2 or 'tunnel' in t: continue
    for p,q in zip(g,g[1:]):
        L=math.hypot((p['lat']-q['lat'])*111200,(p['lon']-q['lon'])*83000)
        if L<30: continue
        m=(p['lat']*.8+q['lat']*.2,p['lon']*.8+q['lon']*.2); d=math.hypot((m[0]-la)*111200,(m[1]-lo)*83000)
        if b is None or d<b[0]: b=(d,m,q,t.get('name'),t.get('surface'))
print(f"{b[1][0]:.6f},{b[1][1]:.6f},1.9>{b[2]['lat']:.6f},{b[2]['lon']:.6f},1.2"); print(b[3:],file=sys.stderr)
