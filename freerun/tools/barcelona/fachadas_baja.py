"""Foto oficial de fachada de cada edificio (Dirección General del Catastro, servicio libre), solo para medir de ella color y tipo. No se suben al proyecto: salen personas y matrículas.
uso: fachadas_baja.py zona lat lon   (primero lo más cercano a ese punto; de una en una y sin prisa)"""
import sys,json,urllib.request,time,os,io,math
from PIL import Image
S=os.environ.get('TRABAJO','./'); z,la,lo=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); D=S+f'fach_{z}/'; os.makedirs(D,exist_ok=True)
B=[e for e in json.load(open(S+f'osm/{z}_catastro.json'))['elements'] if 'building' in e['tags']]
def c(e): g=e.get('geometry') or e['members'][0]['geometry']; return math.hypot((g[0]['lat']-la)*111,(g[0]['lon']-lo)*88)
R=[]; [R.append(r) for e in sorted(B,key=c) if (r:=e['tags']['ref:catastro'].split('.')[-1]) not in R]
n=no=0; esp=.35
for r in R:
    f=D+r+'.jpg'
    if os.path.exists(f) or os.path.exists(D+r+'.no'): continue
    for k in range(6):
        try:
            b=urllib.request.urlopen(urllib.request.Request('http://ovc.catastro.meh.es/OVCServWeb/OVCWcfLibres/OVCFotoFachada.svc/RecuperarFotoFachadaGet?ReferenciaCatastral='+r,headers={'User-Agent':'map-tool/1.0'}),timeout=30).read()
            if b[:2]!=b'\xff\xd8': open(D+r+'.no','w').close(); no+=1; break
            Image.open(io.BytesIO(b)).convert('RGB').resize((640,480),Image.LANCZOS).save(f,quality=82); n+=1; esp=max(.3,esp*.98); break
        except urllib.error.HTTPError as e:
            if e.code in(404,400): open(D+r+'.no','w').close(); no+=1; break
            time.sleep(1+2*k)      # el servicio corta conexiones sueltas: se espera un poco más cada vez
        except Exception: time.sleep(1+2*k)
    time.sleep(esp)
    if (n+no)%50==0: print(time.strftime('%H:%M:%S'),n,'fotos',no,'sin foto de',len(R),'pausa %.2f'%esp,flush=True)
print('FIN',n,no,len(R))
