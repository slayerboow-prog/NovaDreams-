"""Fotos libres de Wikimedia Commons cerca de un punto, solo para mirarlas. uso: commons.py lat lon radio carpeta"""
import sys,json,urllib.request,urllib.parse,os,time
la,lo,r,d=sys.argv[1:5]; H={'User-Agent':'map-tool/1.0'}; A='https://commons.wikimedia.org/w/api.php?'
def j(**k): return json.load(urllib.request.urlopen(urllib.request.Request(A+urllib.parse.urlencode(dict(k,format='json')),headers=H),timeout=30))
g=j(action='query',list='geosearch',gscoord=f'{la}|{lo}',gsradius=r,gslimit=200,gsnamespace=6)['query']['geosearch']; print(len(g)); L=[]
for i in range(0,len(g),40):
    q=j(action='query',pageids='|'.join(str(x['pageid']) for x in g[i:i+40]),prop='imageinfo',iiprop='url|extmetadata',iiurlwidth=640)['query']['pages']
    for x in g[i:i+40]:
        p=q.get(str(x['pageid']),{}).get('imageinfo')
        if p: m=p[0].get('extmetadata',{}); L.append(dict(id=x['pageid'],lat=x['lat'],lon=x['lon'],dist=x['dist'],t=x['title'][5:],u=p[0]['thumburl'],lic=m.get('LicenseShortName',{}).get('value'),f=(m.get('DateTimeOriginal',{}).get('value') or '')[:10],rumbo=(m.get('GPSImgDirection') or {}).get('value')))
json.dump(L,open(d+'/lista.json','w'))
for x in L: print(round(x['dist']),round(x['lat'],5),round(x['lon'],5),x['f'],x['lic'],x['t'][:70])
