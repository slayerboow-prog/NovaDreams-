"""Relieve del IGN (MDT02, CC BY 4.0 scne.es) de una zona de fuera de Cataluña, en el GeoTIFF en grados que lee distrito.py. uso: mdt_ign.py salida.tif la0 lo0 la1 lo1"""
import sys,urllib.request,numpy as np
from PIL import Image,TiffImagePlugin
out=sys.argv[1]; la0,lo0,la1,lo1=map(float,sys.argv[2:6]); P=.0025; U='https://servicios.idee.es/wcs-inspire/mdt?SERVICE=WCS&REQUEST=GetCoverage&VERSION=2.0.1&COVERAGEID=Elevacion4258_2&FORMAT=application/asc'
sx=1/54000; W,H=round((lo1-lo0)/sx),round((la1-la0)/sx); Z=np.full((H,W),np.nan); n=round(P/sx)
for y in range(0,H,n):
    for x in range(0,W,n):
        h,w=min(n,H-y),min(n,W-x); u=U+f'&SUBSET=Lat({la1-(y+h)*sx:.7f},{la1-y*sx:.7f})&SUBSET=Long({lo0+x*sx:.7f},{lo0+(x+w)*sx:.7f})'
        for k in range(5):
            try: t=urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'map-tool/1.0'}),timeout=60).read().decode('latin1'); i=t.index('ncols'); break
            except Exception as e: err=e
        else: raise err
        L=t[i:].splitlines(); cab={}; k=0
        while L[k].split() and L[k].split()[0][0].isalpha(): cab[L[k].split()[0].lower()]=float(L[k].split()[1]); k+=1
        c,r=int(cab['ncols']),int(cab['nrows']); v=[]
        for l in L[k:]:
            if l.startswith('--'): break
            v+=l.split()
        a=np.array(v[:c*r],float).reshape(r,c); a[a<-50]=0
        Z[y:y+h,x:x+w]=np.asarray(Image.fromarray(a.astype(np.float32),'F').resize((w,h),Image.BILINEAR))
ifd=TiffImagePlugin.ImageFileDirectory_v2(); ifd[33550]=(sx,sx,0.0); ifd.tagtype[33550]=12; ifd[33922]=(0.,0.,0.,lo0,la1,0.); ifd.tagtype[33922]=12; ifd[34737]='WGS 84|'
Image.fromarray(Z.astype(np.float32),'F').save(out,tiffinfo=ifd); print(out,Z.shape,'cota',Z.min().round(2),Z.max().round(2),'sin dato',int(np.isnan(Z).sum()))
