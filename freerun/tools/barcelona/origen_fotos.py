"""De dónde sale cada foto de fachada del Catastro: las panorámicas (más anchas que 2:1) son capturas de Google y no se pueden usar para hacer mapas. Lee solo la cabecera del JPEG.
uso: origen_fotos.py zona [n]  ->  fach_<zona>/origen.json {ref: [ancho, alto]}"""
import sys,os,json,urllib.request,io,random,concurrent.futures as cf
from PIL import Image,ImageFile
S=os.environ.get('TRABAJO','./'); z=sys.argv[1]; TODAS=sys.argv[2:3]==['todas']; n=int(sys.argv[2]) if len(sys.argv)>2 and not TODAS else 0; f=S+f'fach_{z}/origen.json'; O=json.load(open(f)) if os.path.exists(f) else {}
YA=[l.split('|')[0] for l in open(S+'fichas/torre.txt') if '|' in l]+[l.split('|')[0] for l in open(S+'fichas/torre_mar.txt') if '|' in l]
A=[a[:-4] for a in os.listdir(S+f'fach_{z}') if a.endswith('.jpg')]; F=[a for a in A if a[:7] in YA]; R=(A if TODAS else F if not n else random.Random(1).sample(A,n)); R=[r for r in R if r not in O]; print('fichadas',len(F),'a mirar',len(R))
def mira(r):
    for k in range(3):
        try:
            h=urllib.request.urlopen(urllib.request.Request('http://ovc.catastro.meh.es/OVCServWeb/OVCWcfLibres/OVCFotoFachada.svc/RecuperarFotoFachadaGet?ReferenciaCatastral='+r,headers={'User-Agent':'map-tool/1.0'}),timeout=15); p=ImageFile.Parser()
            while not p.image:
                b=h.read(2048)
                if not b: break
                p.feed(b)
            return r,list(p.image.size) if p.image else None
        except Exception: pass
    return r,None
with cf.ThreadPoolExecutor(6) as ex:
    for r,s in ex.map(mira,R):
        if s: O[r]=s
json.dump(O,open(f,'w')); import collections; print(collections.Counter('%dx%d'%tuple(O[r]) for r in (F if not n else O) if r in O).most_common(12)); print('sin dato',sum(r not in O for r in R))
if TODAS:      # fuera las que no tienen el formato de las fotos propias del Catastro, y las que no se han podido comprobar
    q=[r for r in A if sorted(O.get(r,[0,0]))!=[768,1024]]
    for r in q: os.remove(S+f'fach_{z}/{r}.jpg'); open(S+f'fach_{z}/{r}.no','w').close()
    print(z,'quitadas',len(q),'quedan',len(A)-len(q))
