import json,urllib.request,urllib.parse,sys,time
b=sys.argv[1]; q=f'[out:json][timeout:25];(nwr["name"]["building"]({b});nwr["name"]["leisure"]({b});nwr["name"]["amenity"]({b});nwr["name"]["shop"~"mall|supermarket"]({b});nwr["leisure"~"park|pitch|playground|skatepark|sports_centre|track"]({b});nwr["natural"="water"]({b}););out center tags;'
for i in range(6):
    u=('https://overpass.private.coffee/api/interpreter','https://overpass-api.de/api/interpreter')[i%2]
    try: d=json.load(urllib.request.urlopen(urllib.request.Request(u,urllib.parse.urlencode({'data':q}).encode(),{'User-Agent':'map-tool/1.0'}),timeout=22)); break
    except Exception as e: print(str(e)[:50]); time.sleep(2)
else: sys.exit('sin respuesta')
for e in d['elements']:
    t=e['tags']; c=e.get('center') or e; print('%.5f %.5f'%(c['lat'],c['lon']),t.get('name','-'),{k:t[k] for k in('leisure','amenity','shop','building','sport','natural') if k in t})
