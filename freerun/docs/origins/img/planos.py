import math,sys,random
out=sys.argv[1]
F='font-family="Barlow Condensed, Noto Sans, sans-serif"'
def T(x,y,t,s=15,c='#fff',a='middle',w=600,extra=''): return f'<text x="{x}" y="{y}" font-size="{s}" fill="{c}" text-anchor="{a}" font-weight="{w}" {F} {extra}>{t}</text>'
def smooth(ps,close=True):
    n=len(ps); d=f'M{ps[0][0]:.1f},{ps[0][1]:.1f}'
    for i in range(n if close else n-1):
        p0=ps[(i-1)%n] if close or i>0 else ps[i]; p1=ps[i]; p2=ps[(i+1)%n]; p3=ps[(i+2)%n] if close or i+2<n else p2
        c1=(p1[0]+(p2[0]-p0[0])/6,p1[1]+(p2[1]-p0[1])/6); c2=(p2[0]-(p3[0]-p1[0])/6,p2[1]-(p3[1]-p1[1])/6)
        d+=f'C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p2[0]:.1f},{p2[1]:.1f}'
    return d+('Z' if close else '')
S=3.0; W,H=1440,1240
X=lambda x:470+x*S; Y=lambda n:600-n*S
P=lambda l:[(X(a),Y(b)) for a,b in l]
o=[f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#0c1626"/>']
isl=[(0,-172),(48,-160),(92,-128),(128,-96),(146,-40),(148,20),(138,78),(104,118),(60,132),(34,166),(0,176),(-34,162),(-62,128),(-108,112),(-140,66),(-148,10),(-142,-50),(-150,-98),(-112,-122),(-60,-148)]
o.append(f'<path d="{smooth(P(isl))}" transform="translate(10,14)" fill="#050a14"/><path d="{smooth(P(isl))}" fill="#d9b67c" stroke="#8a6438" stroke-width="7"/>')
# tierras altas
def blob(l,c,op=1,st='none',sw=0): o.append(f'<path d="{smooth(P(l))}" fill="{c}" opacity="{op}" stroke="{st}" stroke-width="{sw}"/>')
blob([(-138,-46),(-40,-58),(-34,20),(-60,44),(-132,40)],'#caa063')
blob([(-144,30),(-96,44),(-62,70),(-54,120),(-104,108),(-138,66)],'#a97c4c')
blob([(-140,44),(-104,58),(-76,84),(-66,122),(-102,106),(-134,66)],'#8f6239')
blob([(58,-36),(96,-52),(142,-34),(144,20),(134,76),(100,114),(62,96),(56,30)],'#b98d56')
blob([(84,0),(134,-10),(138,40),(126,80),(98,106),(76,76)],'#95683d')
blob([(-26,128),(0,122),(28,128),(32,158),(0,172),(-30,158)],'#8f6239')
# cauce
o.append(f'<defs><clipPath id="i"><path d="{smooth(P(isl))}"/></clipPath></defs><g clip-path="url(#i)">')
riv=[(104,96),(100,70),(106,44),(98,20),(102,-14),(92,-44),(74,-70),(40,-86),(0,-90),(-44,-86),(-92,-98),(-150,-104)]
o.append(f'<path d="{smooth(P(riv),False)}" fill="none" stroke="#6d4a2b" stroke-width="66" stroke-linecap="round"/><path d="{smooth(P(riv),False)}" fill="none" stroke="#2f7fa8" stroke-width="40" stroke-linecap="round"/><path d="{smooth(P(riv),False)}" fill="none" stroke="#79c6dc" stroke-width="3" stroke-dasharray="16 14" opacity=".8"/>')
blob([(84,-20),(112,-22),(122,0),(108,16),(88,10)],'#2f7fa8',1,'#6d4a2b',7)
for y in (24,46,72): o.append(f'<path d="M{X(88)},{Y(y)} h{30*S}" stroke="#eafaff" stroke-width="9" stroke-dasharray="5 4"/>')
o.append('</g>')
def rect(x,n,w,h,c,st='#5b3a1c',r=0,sw=2): o.append(f'<rect x="{X(x-w/2):.1f}" y="{Y(n+h/2):.1f}" width="{w*S:.1f}" height="{h*S:.1f}" fill="{c}" stroke="{st}" stroke-width="{sw}" transform="rotate({r} {X(x):.1f} {Y(n):.1f})"/>')
# ciudad
random.seed(4)
for i in range(6):
    for j in range(5):
        x=-124+i*15+random.uniform(-1.5,1.5); n=-42+j*17+random.uniform(-1.5,1.5)
        if (i,j) in((2,2),(3,2),(5,4)): continue
        w=random.uniform(8,12);h=random.uniform(8,13); rect(x,n,w,h,random.choice(['#e8cf9c','#dfc08a','#c98b5a','#eedbb0']),r=random.uniform(-9,9))
rect(-86,-8,25,12,'#b5562f'); 
# foro
o.append(f'<circle cx="{X(0)}" cy="{Y(-48)}" r="{20*S}" fill="#e6cd9b" stroke="#b5562f" stroke-width="8"/><circle cx="{X(0)}" cy="{Y(-48)}" r="{5*S}" fill="#2f7fa8" stroke="#5b3a1c" stroke-width="3"/>')
for i in range(14):
    a=i*math.tau/14; o.append(f'<circle cx="{X(24*math.sin(a)):.0f}" cy="{Y(-48+24*math.cos(a)):.0f}" r="5" fill="#fff3d8" stroke="#5b3a1c" stroke-width="2"/>')
# anfiteatro y obeliscos
for r in (15,11,7): o.append(f'<path d="M{X(46-r)},{Y(-30)} A{r*S},{r*S} 0 0 1 {X(46+r)},{Y(-30)}" fill="none" stroke="#7c5128" stroke-width="7"/>')
# templo
for s,c in ((74,'#b98d56'),(60,'#d3aa6c'),(46,'#e2c288'),(32,'#efd8a6')): rect(0,62,s,s,c)
rect(0,62,26,26,'#1d2a40','#f4c21b',0,5)
rect(0,20,14,14,'#e2c288')
for x in(-9,9): rect(x,16,5,6,'#b5562f')
# puente
for n in(-74,-84,-97,-106): rect(0,n,7,6,'#efd8a6')
# santuario
o.append(f'<circle cx="{X(0)}" cy="{Y(148)}" r="{11*S}" fill="#efd8a6" stroke="#f4c21b" stroke-width="7"/>')
# acueducto
o.append(f'<path d="{smooth(P([(37,56),(58,40),(76,22),(88,8)]),False)}" fill="none" stroke="#5b3a1c" stroke-width="17"/><path d="{smooth(P([(37,56),(58,40),(76,22),(88,8)]),False)}" fill="none" stroke="#ff4d3a" stroke-width="8" stroke-dasharray="16 9"/>')
o.append(f'<path d="{smooth(P([(-60,34),(-46,50),(-36,62)]),False)}" fill="none" stroke="#efd8a6" stroke-width="10" stroke-dasharray="20 7"/><path d="{smooth(P([(96,94),(66,120),(34,140),(10,148)]),False)}" fill="none" stroke="#efd8a6" stroke-width="10" stroke-dasharray="20 7"/>')
def route(l,c,d='',w=7): o.append(f'<path d="{smooth(P(l),False)}" fill="none" stroke="#0c1626" stroke-width="{w+4}" opacity=".55" stroke-linecap="round" {"stroke-dasharray="+chr(34)+d+chr(34) if d else ""}/><path d="{smooth(P(l),False)}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" {"stroke-dasharray="+chr(34)+d+chr(34) if d else ""}/>')
route([(0,-150),(2,-118),(0,-90),(0,-60),(0,-20),(0,22)],'#ffd21f')
route([(-22,-46),(-52,-40),(-86,-14),(-112,16),(-122,48),(-112,84),(-82,104),(-48,92)],'#ffd21f','18 10',5)
route([(24,-44),(56,-36),(82,-20),(86,24),(90,62),(70,88),(42,82)],'#ffd21f','18 10',5)
route([(-60,-50),(-100,-34),(-110,6),(-76,24),(-56,36),(-36,62)],'#3ec6ff','4 11',7)
route([(-86,-10),(-60,-62),(-20,-72),(6,-80),(30,-50),(30,14),(62,8),(98,30)],'#c07bff','12 9',6)
pts=[(0,-150,'1'),(10,-119,'2'),(0,-90,'3'),(0,-48,'4'),(46,-26,'5'),(-86,-8,'6'),(-112,18,'7'),(-124,60,'8'),(-88,104,'9'),(103,-6,'10'),(112,62,'11'),(-18,-72,'12'),(0,62,'13'),(0,148,'14')]
for x,n,t in pts: o.append(f'<circle cx="{X(x)}" cy="{Y(n)}" r="17" fill="#0c1626" stroke="#ffd21f" stroke-width="3.5"/>'+T(X(x),Y(n)+7,t,21,'#fff','middle',800))
for x,n,c in ((-112,34,'A'),(-104,90,'B'),(94,82,'C')): o.append(f'<path d="M{X(x)},{Y(n)-17} l17,17 l-17,17 l-17,-17 z" fill="#ff7a2f" stroke="#fff" stroke-width="3"/>'+T(X(x),Y(n)+7,c,20,'#fff','middle',800))
# leyenda
lx=960
o.append(T(lx,60,'RUINAS OLVIDADAS',44,'#ffd21f','start',800)+T(lx,90,'Plano de la región · 300 × 350 m · alturas −30 a +62 m',18,'#c8d6ea','start'))
L=['Mirador del Origen (llegada)','Campamento de Bruno','Puente roto','El Foro','Anfiteatro','Mercado de la ciudad antigua','Torre del Vigía','Cornisa del Viento','El Nido (cueva)','Lago de las cascadas','Cueva tras el agua','Boca de las cámaras subterráneas','Templo de los Siete Sellos','Santuario del Alba']
for i,t in enumerate(L):
    y=132+i*33; o.append(f'<circle cx="{lx+13}" cy="{y}" r="13" fill="#16243c" stroke="#ffd21f" stroke-width="2.5"/>'+T(lx+13,y+6,str(i+1),16)+T(lx+38,y+6,t,19,'#eef4ff','start'))
y=132+14*33+6
o.append(f'<path d="M{lx+13},{y-13} l13,13 l-13,13 l-13,-13 z" fill="#ff7a2f" stroke="#fff" stroke-width="2"/>'+T(lx+38,y+6,'Discos del Sol (A ciudad · B acantilado · C cascada)',18,'#eef4ff','start'))
for i,(c,d,t) in enumerate((('#ffd21f','','Camino principal'),('#ffd21f','18 10','A por los discos, en el orden que quieras'),('#3ec6ff','4 11','Ruta alta: tejados y acueducto'),('#c07bff','12 9','Ruta baja: cámaras y túneles'),('#ff4d3a','16 9','Salida del derrumbe: el Canal, hasta el lago'))):
    yy=y+44+i*32; o.append(f'<path d="M{lx},{yy} h70" stroke="{c}" stroke-width="7" stroke-linecap="round" stroke-dasharray="{d}"/>'+T(lx+86,yy+6,t,18,'#eef4ff','start'))
o.append(f'<path d="M{lx+20},1130 v-60 m-12,16 l12,-18 l12,18" stroke="#fff" stroke-width="4" fill="none"/>'+T(lx+20,1156,'N',20)+f'<path d="M{lx+70},1130 h{50*S}" stroke="#fff" stroke-width="5"/>'+T(lx+70+25*S,1156,'50 m',18)+T(lx,1190,'El agua se dibuja ya devuelta: al empezar, cauce y lago están secos.',15,'#9fb4d2','start'))
o.append('</svg>'); open(out+'/ruinas_plano.svg','w').write(''.join(o))

# ---------- sección del templo
W,H=1500,1150; K=12.5; X=lambda x:640+x*K; Y=lambda h:690-h*K
o=[f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#0c1626"/>']
def R(x0,x1,h0,h1,c,st='none',sw=0,rx=0,op=1): o.append(f'<rect x="{X(x0):.0f}" y="{Y(h1):.0f}" width="{(x1-x0)*K:.0f}" height="{(h1-h0)*K:.0f}" fill="{c}" stroke="{st}" stroke-width="{sw}" rx="{rx}" opacity="{op}"/>')
R(-38,38,-34,0,'#5a3d24')
for h,a,b in ((37,0,12),(30,12,24),(26,24,34),(16,34,42)): R(-h,h,a,b,'#c79a5c','#e9cf97',3)
R(-13,13,-18,40,'#16233a','#f4c21b',3)
def room(x0,x1,h0,h1,t,s,c): R(x0,x1,h0,h1,c,'#fff',2.5,4); o.append(T(X((x0+x1)/2),Y((h0+h1)/2)+(-2 if s else 7),t,21,'#fff','middle',800)+(T(X((x0+x1)/2),Y((h0+h1)/2)+20,s,15,'#ffe9b8') if s else ''))
A,B,C='#9b5a26','#2f6f8f','#7a4fa3'
room(-34,-14,0,9,'1 · SALTO','El Bosque de Columnas',A); room(14,34,0,11,'2 · PESO','La Balanza',A)
room(-36,-14,-17,-6,'3 · PARED','La Garganta',B); room(14,36,-17,-3,'4 · PÉNDULO','La Nave del Reloj',B)
room(-28,-14,13,23,'5 · VUELO','Pozo de Cables',B)
room(14,25,13,33,'6 · ALTURA','de Espejos',C)
room(-25,-14,25,33,'7 · TRAZO','rodea el Pozo',C)
R(-13,13,26,32,'none','#c07bff',4,6)
room(-9,9,-32,-22,'EL CORAZÓN','cámara del Fragmento','#176a8c')
# eje y anillos
R(-2.2,2.2,-18,36,'#e2c288','#7c5128',3)
for h,t in ((0,'Anillo I · 0'),(12,'Anillo II · +12'),(24,'Anillo III · +24')):
    R(-9,9,h-0.8,h,'#f4c21b','#5b3a1c',2); o.append(T(X(5.6),Y(h)+30,t,16,'#fff'))
o.append(f'<path d="M{X(-2.2)},{Y(-18)} V{Y(-22)} M{X(2.2)},{Y(-18)} V{Y(-22)}" stroke="#fff" stroke-dasharray="5 5" stroke-width="2.5"/>')
o.append(T(X(-7.6),Y(-15.5),'GRAN POZO',19,'#ffd21f','middle',800))
# huida
esc=[(6,-27),(11,-20),(10,-10),(-8,-4),(9,6),(-7,13),(9,19),(-8,27),(9,31),(27,28),(36,20),(46,8)]
o.append(f'<path d="{smooth([(X(a),Y(b)) for a,b in esc],False)}" fill="none" stroke="#ff4d3a" stroke-width="6" stroke-dasharray="16 9"/>'+T(X(46),Y(5),'por el Canal, al lago',17,'#ff8d7e','middle'))
for x,h,t,c in ((-52,2,'Puerta de los Discos','#ffd21f'),(-52,13,'Acueducto (ruta alta)','#3ec6ff'),(-52,-13,'Cámaras (ruta baja)','#c07bff')):
    pass
for h,t,c,x in ((18,'Ruta alta: acueducto','#3ec6ff',-28),(-20.5,'Ruta baja: cámaras','#c07bff',-13)):
    o.append(f'<path d="M{16},{Y(h)} H{X(x)}" stroke="{c}" stroke-width="5"/>'+T(18,Y(h)+24,t,17,c,'start',700))
lx=1190
o.append(T(30,52,'EL TEMPLO POR DENTRO',42,'#ffd21f','start',800)+T(30,82,'Sección de oeste a este · alturas en metros desde la plaza',18,'#c8d6ea','start'))
for i,(c,a,b) in enumerate(((A,'ACTO I · LA ARENA','Sellos 1 y 2'),(B,'ACTO II · LOS CONTRAPESOS','Sellos 3, 4 y 5'),(C,'ACTO III · LA LUZ','Sellos 6 y 7'),('#176a8c','EL CORAZÓN','Se baja con el Eje'),('#ff4d3a','EL DERRUMBE','58 m hacia arriba con el agua detrás'))):
    y=140+i*62; o.append(f'<rect x="{lx}" y="{y}" width="22" height="22" rx="4" fill="{c}" stroke="#fff" stroke-width="1.5"/>'+T(lx+34,y+16,a,19,'#fff','start',800)+T(lx+34,y+38,b,16,'#c8d6ea','start'))
for h in range(-30,50,10): o.append(f'<path d="M{X(-50)+8},{Y(h)} h10" stroke="#9fb4d2" stroke-width="2"/>'+T(X(-50)+24,Y(h)+5,f'{h:+d}' if h else '0',14,'#9fb4d2','start'))
o.append('</svg>'); open(out+'/templo_seccion.svg','w').write(''.join(o))

# ---------- plantas
W,H=1640,640; K=5.0
o=[f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="#0c1626"/>',T(30,50,'EL TEMPLO EN PLANTA',38,'#ffd21f','start',800),T(30,78,'El Pozo cambia en cada acto: al girar los anillos, sus brazos llevan a puertas distintas.',18,'#c8d6ea','start')]
def plan(cx,cy,title,sub,half,rooms,arms,extra=''):
    o.append(f'<rect x="{cx-half*K}" y="{cy-half*K}" width="{2*half*K}" height="{2*half*K}" fill="#5a3d24" stroke="#e9cf97" stroke-width="4"/>')
    for x0,x1,n0,n1,c,t,s in rooms:
        o.append(f'<rect x="{cx+x0*K}" y="{cy-n1*K}" width="{(x1-x0)*K}" height="{(n1-n0)*K}" fill="{c}" stroke="#fff" stroke-width="2" rx="4"/>')
        o.append(T(cx+(x0+x1)/2*K,cy-(n0+n1)/2*K+(-1 if s else 6),t,18,'#fff','middle',800)+T(cx+(x0+x1)/2*K,cy-(n0+n1)/2*K+17,s,13,'#ffe9b8'))
    o.append(f'<rect x="{cx-13*K}" y="{cy-13*K}" width="{26*K}" height="{26*K}" fill="#16233a" stroke="#f4c21b" stroke-width="3"/><circle cx="{cx}" cy="{cy}" r="{9*K}" fill="none" stroke="#f4c21b" stroke-width="6"/>')
    for a in arms:
        r=math.radians(a); o.append(f'<path d="M{cx+math.sin(r)*2*K},{cy-math.cos(r)*2*K} L{cx+math.sin(r)*13*K},{cy-math.cos(r)*13*K}" stroke="#f4c21b" stroke-width="13"/>')
    o.append(f'<circle cx="{cx}" cy="{cy}" r="{2.4*K}" fill="#e2c288" stroke="#7c5128" stroke-width="3"/>'+extra+T(cx,cy+half*K+34,title,22,'#fff','middle',800)+T(cx,cy+half*K+58,sub,16,'#c8d6ea'))
plan(215,330,'ACTO I · nivel 0','Entrada por el sur',37,[(-36,-14,-11,11,A,'1 SALTO','22 × 22 m'),(14,36,-10,10,A,'2 PESO','22 × 20 m'),(-12,12,-36,-24,'#7c5128','VESTÍBULO','24 × 12 m'),(-3,3,-24,-13,'#7c5128','','')],[90,180,270])
plan(620,330,'ACTO II · nivel −17','Aparece al vaciarse la arena',37,[(-36,-14,-34,14,B,'3 PARED','galería, 48 m'),(14,36,-34,6,B,'4 PÉNDULO','40 × 22 m')],[90,270])
plan(1025,330,'ACTO II · nivel +12','Se llega subiendo con el Eje',30,[(-28,-14,-10,10,B,'5 VUELO','14 × 20 m')],[270])
plan(1420,330,'ACTO III · de +12 a +33','Se sube con la luz',30,[(14,25,-8,8,C,'6 ALT.','11 × 16 m'),(-25,-14,-6,6,C,'7 TRAZO','sello')],[90],f'<rect x="{1420-11.3*K}" y="{330-11.3*K}" width="{22.6*K}" height="{22.6*K}" fill="none" stroke="#c07bff" stroke-width="6" stroke-dasharray="14 8"/>')
o.append('</svg>'); open(out+'/templo_plantas.svg','w').write(''.join(o))
