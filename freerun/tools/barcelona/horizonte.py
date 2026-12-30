"""Perfil real del horizonte visto desde la Catedral (Terrarium/AWS, datos abiertos): ángulo de elevación por rumbo y capa"""
import math,io,urllib.request,json,numpy as np
from PIL import Image
LA,LO,H0=41.3838,2.1762,35.0; z=11
def t(la,lo): n=2**z; return (lo+180)/360*n,(1-math.asinh(math.tan(math.radians(la)))/math.pi)/2*n
C={}
def alt(la,lo):
    x,y=t(la,lo); k=(int(x),int(y))
    if k not in C: C[k]=np.array(Image.open(io.BytesIO(urllib.request.urlopen(f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{k[0]}/{k[1]}.png",timeout=30).read())).convert('RGB')).astype(float)
    a=C[k][min(int((y%1)*256),255),min(int((x%1)*256),255)]; return a[0]*256+a[1]+a[2]/256-32768
R=[]
for r0,r1 in ((1300,4500),(4500,9500),(9500,45000)):
    f=[]
    for b in np.arange(0,360,1.0):
        m=0
        for r in np.geomspace(r0,r1,26):
            la=LA+r*math.cos(math.radians(b))/111060; lo=LO+r*math.sin(math.radians(b))/83600; m=max(m,(alt(la,lo)-H0-r*r/1.7e7)/r)
        f.append(round(max(m,0),4))
    R.append(f); print(r0,'máx grados',round(math.degrees(math.atan(max(f))),1),'rumbo',int(np.argmax(f)))
json.dump(R,open('/tmp/claude-0/s/230363906054/scratchpad/osm/horizonte.json','w'))
