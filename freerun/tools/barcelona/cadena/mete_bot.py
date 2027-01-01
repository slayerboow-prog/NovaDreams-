import json,sys
S='/tmp/claude-0/s/230363906054/scratchpad/'; p=S+'copia/freerun/assets/barcelona/botines.json'; d=json.load(open(p))
for z in sys.argv[1:]:
    b=json.load(open(S+f'bo_{z}.json')); b=b.get(z,b) if isinstance(b,dict) else b; print(z,type(b).__name__,len(b),'antes',len(d.get(z,[]))); d[z]=b
open(p,'w').write(json.dumps(d,separators=(',',':')))
