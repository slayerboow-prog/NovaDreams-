import urllib.request,urllib.parse,re,numpy as np,concurrent.futures as cf
from PIL import Image
S='/tmp/claude-0/s/230363906054/scratchpad/';U="https://geoserveis.icgc.cat/servei/catalunya/elevacions-territorial/wms?"
rn=np.random.default_rng(3)
for f,l,o in(('e1.tif','model-elevacions-terreny-catalunya-lidar-1m-2021-2023','fterreny'),('e2.tif','model-alcaries-catalunya-lidar-1m-2021-2023','falcaria')):
    a=np.array(Image.open(S+f).convert('RGB'))[...,0].astype(int); P=[]
    gr=np.hypot(*np.gradient(a.astype(float)))
    for t in np.linspace(2,250,15):
        c=np.argwhere((abs(a-t)<6)&(gr<2.5)&(a<254))
        if len(c): P.append(c[rn.integers(len(c))])
    def q(p):
        i,j=map(int,p);u=U+urllib.parse.urlencode(dict(SERVICE='WMS',VERSION='1.3.0',REQUEST='GetFeatureInfo',LAYERS=l,QUERY_LAYERS=l,STYLES='',CRS='EPSG:4326',BBOX='41.4075,2.2190,41.4150,2.2290',WIDTH=835,HEIGHT=833,FORMAT='image/png',I=j,J=i,INFO_FORMAT='text/plain'))
        try: r=urllib.request.urlopen(u,timeout=20).read().decode();m=re.search(r"value_0 = '([-\d.]+)'",r);return a[i,j],float(m[1]) if m else None
        except Exception as e:return a[i,j],None
    with cf.ThreadPoolExecutor(3) as x:R=[r for r in x.map(q,P) if r[1] is not None]
    R=np.array(R,float);k=np.polyfit(R[:,0],R[:,1],1);print(o,k,'residuo máx',abs(np.polyval(k,R[:,0])-R[:,1]).max().round(3),R.tolist())
    h=np.polyval(k,a);h[a>=255]=np.nan;np.save(S+o+'.npy',h.astype(np.float32));print(np.nanmin(h),np.nanmax(h))
