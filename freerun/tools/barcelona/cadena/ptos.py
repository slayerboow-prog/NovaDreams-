# ptos.py zona "la,lo,h>la,lo,h" ... : cámara y objetivo por coordenadas, con h sobre el suelo (del relieve de la zona)
import sys, json, math, numpy as np
from PIL import Image
S='/tmp/claude-0/s/230363906054/scratchpad/'; z=sys.argv[1]; m=json.load(open(S+f'salida_{z}/distrito.json')); la0,lo0,la1,lo1=m['zona']; g=math.radians(m['giro_grados']); A,B=(la0+la1)/2,(lo0+lo1)/2; KX=111320*math.cos(math.radians(A))
T=Image.open(S+f'mdt_{z}.tif'); H=np.array(T).astype(float); sc,tp=T.tag_v2[33550],T.tag_v2[33922]
def p(s):
    la,lo,h=map(float,s.split(',')); e=(lo-B)*KX; n=(la-A)*111132.; i=int(np.clip((tp[4]-la)/sc[1],0,H.shape[0]-1)); j=int(np.clip((lo-tp[3])/sc[0],0,H.shape[1]-1)); return '%.1f,%.1f,%.1f'%(e*math.cos(g)-n*math.sin(g),H[i,j]-m['cota_msnm']+h,-(e*math.sin(g)+n*math.cos(g)))
for a in sys.argv[2:]: q=a.split('>'); print(p(q[0])+','+p(q[1]))
