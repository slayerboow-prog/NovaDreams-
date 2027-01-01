"""Foto oficial de fachada de cada edificio (Dirección General del Catastro, servicio libre), solo para medir de ella color y tipo. No se suben al proyecto: salen personas y matrículas.
uso: fachadas_baja.py zona lat lon   (primero lo más cercano a ese punto; de una en una y sin prisa)"""
import sys,json,urllib.request,time,os,io,math
from PIL import Image
S=os.environ.get('TRABAJO','./'); z,la,lo=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); D=S+f'fach_{z}/'; os.makedirs(D,exist_ok=True)
B=[e for e in json.load(open(S+f'osm/{z}_catastro.json'))['elements'] if 'building' in e['tags']]
def c(e): g=e.get('geometry') or e['members'][0]['geometry']; return math.hypot((g[0]['lat']-la)*111,(g[0]['lon']-lo)*88)
R=[]; [R.append(r) for e in sorted(B,key=c) if (r:=e['tags']['ref:catastro'].split('.')[-1]) not in R]
n=no=0; falta=[r for r in R if not os.path.exists(D+r+'.jpg') and not os.path.exists(D+r+'.no')]
for vuelta in range(4):      # el servicio corta alguna conexión suelta: las que fallan se dejan para la vuelta siguiente
    luego=[]
    for r in falta:
        try:
            b=urllib.request.urlopen(urllib.request.Request('http://ovc.catastro.meh.es/OVCServWeb/OVCWcfLibres/OVCFotoFachada.svc/RecuperarFotoFachadaGet?ReferenciaCatastral='+r,headers={'User-Agent':'map-tool/1.0'}),timeout=25).read()
            if b[:2]!=b'\xff\xd8': open(D+r+'.no','w').close(); no+=1
            elif sorted(Image.open(io.BytesIO(b)).size)!=[768,1024]: open(D+r+'.no','w').close(); no+=1      # panorámicas y recortes: suelen ser capturas de Google, que no dejan usarse para hacer mapas
            else: Image.open(io.BytesIO(b)).convert('RGB').resize((640,480),Image.LANCZOS).save(D+r+'.jpg',quality=82); n+=1
        except Exception: luego.append(r); time.sleep(1.0)
        time.sleep(.3)
        if (n+no)%50==0: print(time.strftime('%H:%M:%S'),n,'fotos',no,'sin foto,',len(luego),'para luego, de',len(falta),flush=True)
    falta=luego; time.sleep(20)
print('FIN',n,no,'sin bajar',falta)
