"""Mobiliario urbano: cada pieza una malla con color por vértice (Godot las repite con MultiMesh). props.py salida.npz"""
import sys, math, random, numpy as np
random.seed(9); P = {}
class M:
    def __init__(s, n): s.g = {}; P[n] = s.g
    def add(s, mat, v, t, c, uv=None):
        g = s.g.setdefault(mat, [[], [], [], []]); o = len(g[0]); g[0] += [tuple(q) for q in v]; g[1] += [tuple(i+o for i in q) for q in t]; g[2] += [c]*len(v) if not isinstance(c, list) else c; g[3] += uv or [(0, 0)]*len(v)
    def caja(s, c, t, col, mat='prop', ry=0, rx=0):
        cu = [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]; ci = [(0,2,1),(0,3,2),(4,5,6),(4,6,7),(0,1,5),(0,5,4),(3,6,2),(3,7,6),(0,4,7),(0,7,3),(1,2,6),(1,6,5)]; v = []
        for a in cu:
            x, y, z = (a[i]*t[i]/2 for i in range(3)); y, z = y*math.cos(rx)-z*math.sin(rx), y*math.sin(rx)+z*math.cos(rx); x, z = x*math.cos(ry)+z*math.sin(ry), -x*math.sin(ry)+z*math.cos(ry); v.append((c[0]+x, c[1]+y, c[2]+z))
        s.add(mat, v, [(a, b, d) for a, b, d in ci], col)
    def tubo(s, a, b, r0, r1, col, n=6, mat='prop', tapa=True):
        a, b = np.array(a, float), np.array(b, float); d = (b-a)/np.linalg.norm(b-a); e = np.cross(d, (0,0,1) if abs(d[2]) < .9 else (1,0,0)); e /= np.linalg.norm(e); f = np.cross(d, e); v, t = [], []
        for i in range(n):
            q = 2*math.pi*i/n; k = e*math.cos(q)+f*math.sin(q); v += [a+k*r0, b+k*r1]
        for i in range(n): i0, i1 = 2*i, 2*((i+1)%n); t += [(i0, i1, i0+1), (i1, i1+1, i0+1)]
        if tapa: v += [b]; t += [(2*i+1, 2*((i+1)%n)+1, 2*n) for i in range(n)]
        vv = np.array(v); q = t[0]; nn = np.cross(vv[q[1]]-vv[q[0]], vv[q[2]]-vv[q[0]])
        if nn@(vv[q[0]]-a) < 0: t = [(x, z, y) for x, y, z in t]
        s.add(mat, v, t, col)
    def aro(s, c, r, g, col, n=12, eje='x'):
        for i in range(n):
            a, b = 2*math.pi*i/n, 2*math.pi*(i+1)/n; f = (lambda q: (c[0], c[1]+r*math.sin(q), c[2]+r*math.cos(q))) if eje == 'x' else (lambda q: (c[0]+r*math.cos(q), c[1]+r*math.sin(q), c[2])); s.tubo(f(a), f(b), g, g, col, 3, tapa=False)
    def quad(s, mat, p, col, uv=((0,0),(1,0),(1,1),(0,1))): s.add(mat, p, [(0,1,2),(0,2,3)], col, list(uv))
    def hojas(s, c, r, n, col, q=1.5):
        for _ in range(n):
            a, b = random.uniform(0, 6.28), math.acos(random.uniform(-.75, 1)); k = random.uniform(.55, 1); p = np.array(c)+np.array([r[0]*math.sin(b)*math.cos(a), r[1]*math.cos(b), r[0]*math.sin(b)*math.sin(a)])*k
            u = np.array([math.cos(a*3.1), random.uniform(-.4, .4), math.sin(a*3.1)]); u /= np.linalg.norm(u); w = np.cross(u, [math.sin(a), .35, math.cos(a)]); w /= max(np.linalg.norm(w), .1); h = q*random.uniform(.8, 1.2)/2; g = .62+.38*k*(.5+.5*math.cos(b)); s.quad('hoja', [p-u*h-w*h, p+u*h-w*h, p+u*h+w*h, p-u*h+w*h], (col[0]*g, col[1]*g, col[2]*g))
FE = (.07,.08,.09); MA = (.42,.26,.13); PI = (.62,.58,.50); TE = (.62,.28,.15); BL = (.85,.83,.78)
m = M('silla')
for x in (-.2, .2):
    for z in (-.2, .2): m.tubo((x, 0, z), (x*.9, .45, z*.9), .014, .014, FE, 4)
    m.tubo((x*.9, .45, -.2), (x*.95, .85, -.27), .014, .014, FE, 4)
m.caja((0, .46, 0), (.42, .035, .42), (.70,.52,.30)); m.caja((0, .74, -.25), (.40, .22, .03), (.70,.52,.30))
m = M('mesa'); m.tubo((0,0,0),(0,.03,0),.24,.22,FE,8); m.tubo((0,0,0),(0,.72,0),.03,.03,FE,5); m.tubo((0,.71,0),(0,.745,0),.36,.36,(.80,.79,.76),12); m.tubo((.1,.745,.06),(.1,.84,.06),.035,.04,(.75,.60,.25),6); m.tubo((-.12,.745,-.05),(-.12,.80,-.05),.045,.05,BL,6)
m = M('sombrilla'); m.tubo((0,0,0),(0,.12,0),.28,.24,(.35,.35,.35),8); m.tubo((0,0,0),(0,2.75,0),.03,.025,BL,5); 
for i in range(8):
    a, b = math.pi*i/4, math.pi*(i+1)/4; c = (1,1,1) if i%2 else (.86,.86,.84); p, q = (1.45*math.cos(a), 2.32, 1.45*math.sin(a)), (1.45*math.cos(b), 2.32, 1.45*math.sin(b)); m.add('tela', [p, q, (0, 2.82, 0)], [(0,1,2)], c); m.add('tela', [p, q, (q[0], 2.14, q[2]), (p[0], 2.14, p[2])], [(0,1,2),(0,2,3)], c, [(0,0),(1,0),(1,.35),(0,.35)])
m = M('platano'); co = (.47,.42,.32); m.tubo((0,-.2,0),(.05,3.5,0),.21,.15,co,9,'corteza',False); m.tubo((.05,3.5,0),(.9,5.6,.4),.12,.05,co,6,'corteza'); m.tubo((.05,3.4,0),(-.8,5.6,-.3),.11,.05,co,6,'corteza'); m.tubo((.05,3.4,0),(0,6.6,.1),.11,.04,co,6,'corteza'); m.hojas((0,6.1,0),(2.5,2.0),64,(1.0,1.05,.9),1.75)
m.tubo((0,.0,0),(0,.02,0),.52,.52,(.16,.11,.07),12)
m = M('naranjo'); m.tubo((0,0,0),(0,.62,0),.42,.52,TE,10); m.tubo((0,.5,0),(0,1.7,0),.07,.05,MA,6); m.hojas((0,2.35,0),(.85,.8),30,(.62,.86,.55),.95)
for i in range(16): a, b = i*2.4, math.acos(1-2*(i+.5)/16); c = (.88*math.sin(b)*math.cos(a), 2.35+.8*math.cos(b), .88*math.sin(b)*math.sin(a)); m.tubo((c[0], c[1]-.055, c[2]), (c[0], c[1], c[2]), .02, .055, (.93,.45,.06), 5, tapa=False); m.tubo((c[0], c[1], c[2]), (c[0], c[1]+.055, c[2]), .055, .02, (.93,.45,.06), 5)
m = M('palmera')
for i in range(8): m.tubo((0,i*.95,0),(0,(i+1)*.95,0),.20,.165,(.40,.31,.21),7)
for i in range(30):
    a = i*2.39996; e = i/29; p = [np.array([math.cos(a)*r, 7.55+h, math.sin(a)*r]) for r, h in ((0,0),(.8,.95*e+.05),(1.6,1.15*e-.25),(2.25,.75*e-.95),(2.6,.1*e-1.7))]; w = np.array([-math.sin(a), 0, math.cos(a)]); W = (.04,.22,.26,.18,.02); g = .75+.45*e
    for j in range(4): l0, l1 = W[j], W[j+1]; m.add('verde', [p[j]-w*l0-[0,l0*.8,0], p[j], p[j+1], p[j+1]-w*l1-[0,l1*.8,0], p[j]+w*l0-[0,l0*.8,0], p[j+1]+w*l1-[0,l1*.8,0]], [(0,1,2),(0,2,3),(1,4,5),(1,5,2)], (.27*g,.40*g,.15*g))
m = M('banco')
for x in (-.75, .75): m.caja((x,.22,0),(.06,.44,.5),FE); m.tubo((x,.44,-.2),(x,.9,-.32),.02,.02,FE,4)
for z in (-.18,-.05,.08,.21): m.caja((0,.45,z),(1.9,.035,.10),MA)
for i, y in enumerate((.62,.75,.88)): m.caja((0,y,-.26-.03*i),(1.9,.09,.03),MA)
m = M('papelera'); m.tubo((0,0,0),(0,.8,0),.19,.23,(.20,.30,.24),10); m.tubo((0,.8,0),(0,.86,0),.25,.25,(.10,.16,.13),10)
m = M('buzon'); m.tubo((0,0,0),(0,1.15,0),.23,.23,(.93,.70,.05),12); m.tubo((0,1.15,0),(0,1.33,0),.25,.06,(.93,.70,.05),12); m.caja((0,1.0,.22),(.26,.05,.05),FE)
m = M('bici')
for z in (-.52,.52): m.aro((0,.34,z),.33,.016,FE); m.caja((0,.34,z),(.015,.62,.015),(.6,.6,.6)); m.caja((0,.34,z),(.015,.015,.62),(.6,.6,.6))
B1 = (1,1,1)
for a, b in (((0,.34,.52),(0,.88,.36)),((0,.34,-.52),(0,.80,-.18)),((0,.80,-.18),(0,.82,.36)),((0,.30,-.08),(0,.80,.36)),((0,.30,-.08),(0,.80,-.18)),((0,.34,-.52),(0,.30,-.08))): m.tubo(a, b, .02, .02, B1, 4)
m.tubo((0,.88,.36),(0,1.0,.33),.015,.015,FE,4); m.tubo((-.28,1.0,.30),(.28,1.0,.30),.014,.014,FE,4); m.caja((0,.90,-.20),(.14,.05,.26),FE); m.caja((0,.86,.60),(.32,.22,.26),MA)
m.aro((.0,.0,0),.0,.0,FE,3) if 0 else None
m = M('aparcabici')
for x in (-.9,0,.9): m.tubo((x,0,-.35),(x,.78,-.35),.024,.024,(.55,.56,.58),5); m.tubo((x,0,.35),(x,.78,.35),.024,.024,(.55,.56,.58),5); m.tubo((x,.78,-.36),(x,.78,.36),.024,.024,(.55,.56,.58),5)
m = M('quiosco'); G_ = (.10,.27,.22)
m.caja((0,.5,0),(2.6,1.0,1.8),G_); m.caja((0,1.65,-.8),(2.6,1.3,.12),G_)
for x in (-1.27,1.27): m.caja((x,1.65,0),(.08,1.3,1.8),G_)
m.caja((0,2.38,.1),(3.3,.16,2.5),(.14,.33,.27)); m.tubo((0,2.46,0),(0,3.05,0),1.25,.12,G_,8); m.tubo((0,3.05,0),(0,3.4,0),.05,.01,(.75,.6,.25),5)
RV = [(.8,.2,.15),(.95,.8,.25),(.15,.4,.65),(.9,.9,.88),(.25,.55,.35),(.85,.45,.6),(.1,.1,.12),(.95,.55,.2)]
for i in range(9):
    for j in range(2): m.caja((-1.12+i*.28,1.18+j*.42,.62-j*.35),(.23,.32,.02),RV[(i*3+j*5)%8],rx=-.35)
for i in range(8): m.caja((-1.0+i*.285,.55,.915),(.23,.32,.02),RV[(i*5+1)%8])
m = M('flores'); m.caja((0,.18,0),(1.8,.36,.9),MA); m.caja((0,.5,-.2),(1.8,.3,.5),MA); FL = [(.9,.15,.2),(.98,.75,.15),(.95,.95,.92),(.85,.35,.65),(.55,.3,.75),(.98,.5,.15)]
for i in range(14):
    x, z, y = -.78+(i%7)*.26, .24-(i//7)*.45, .36+(i//7)*.29; m.tubo((x,y,z),(x,y+.2,z),.075,.1,TE if i%3 else (.3,.42,.45),6); c = FL[(i*5)%6]
    for k in range(5): a = k*1.26; m.tubo((x+.07*math.cos(a),y+.2,z+.07*math.sin(a)),(x+.09*math.cos(a),y+.36+.04*(k%2),z+.09*math.sin(a)),.035,.06,c if k%5 else (.25,.45,.18),4)
m = M('fruta')
FR = [((.92,.45,.08),),((.80,.12,.10),),((.45,.62,.15),),((.95,.80,.20),),((.45,.15,.35),),((.75,.35,.15),)]
for i in range(6):
    x, z, y = -.62+(i%3)*.62, .25-(i//3)*.5, .55+(i//3)*.22; m.caja((x,y,z),(.56,.18,.44),(.66,.48,.28),rx=.3); m.caja((x,y+.09,z+.02),(.48,.07,.36),FR[i][0],rx=.3)
    for k in range(6): m.tubo((x-.18+.12*(k%4),y+.10,z-.1+.12*(k//2)),(x-.18+.12*(k%4),y+.18,z-.08+.12*(k//2)),.06,.03,FR[i][0],5)
for x in (-.85,.85): m.caja((x,.35,0),(.05,.7,.9),MA)
m = M('puesto')
for x in (-1.4,1.4):
    for z in (-.9,.9): m.tubo((x,0,z),(x,2.35,z),.03,.03,BL,4)
m.caja((0,.85,.1),(2.8,.06,1.3),MA); m.add('tela', [(-1.4,.84,.76),(1.4,.84,.76),(1.4,.12,.78),(-1.4,.12,.78)], [(0,1,2),(0,2,3)], (.93,.90,.82), [(0,0),(1,0),(1,.4),(0,.4)])
for z0, z1, y0, y1 in ((-1.05,0,2.3,2.75),(0,1.05,2.75,2.3)):
    for i in range(8): x = -1.6+i*.4; m.add('tela', [(x,y0,z0),(x+.4,y0,z0),(x+.4,y1,z1),(x,y1,z1)], [(0,1,2),(0,2,3)], (1,1,1) if i%2 else (.94,.92,.86))
for i in range(12): m.caja((-1.2+(i%6)*.48,.97+.05*(i%3),-.15+(i//6)*.5),(.22,.18+.1*(i%3),.2),RV[(i*3)%8],ry=i*.7)
m = M('fuente'); m.tubo((0,0,0),(0,.18,0),1.5,1.45,PI,12); m.tubo((0,.18,0),(0,.62,0),1.2,1.32,PI,12); m.tubo((0,.55,0),(0,.60,0),1.15,1.15,(.25,.42,.46),12,mat='agua'); m.tubo((0,.5,0),(0,2.1,0),.30,.22,PI,8); m.tubo((0,2.1,0),(0,2.25,0),.45,.5,PI,8); m.tubo((0,2.25,0),(0,2.9,0),.26,.05,PI,8)
for i in range(4):
    a = i*math.pi/2; c, s_ = math.cos(a), math.sin(a); m.tubo((c*.25,1.35,s_*.25),(c*.48,1.33,s_*.48),.03,.025,(.55,.42,.18),5)
    for k in range(4): t0, t1 = k/4, (k+1)/4; f = lambda t: (c*(.48+.32*t), 1.32-.72*t*t, s_*(.48+.32*t)); m.tubo(f(t0), f(t1), .022, .026, (.75,.88,.93), 4, mat='agua', tapa=False)
m = M('contenedor'); 
m.caja((0,.72,0),(1.5,1.2,1.0),(1,1,1)); m.caja((0,1.38,-.02),(1.54,.14,1.04),(.6,.6,.6)); m.caja((0,.06,0),(1.3,.12,.8),FE); m.caja((0,1.1,.51),(.7,.16,.03),FE)
m = M('jardinera'); m.caja((0,.26,0),(1.5,.52,.5),PI); m.hojas((0,.75,0),(.55,.3),14,(.75,1.0,.6),.62)
for i in range(12): m.tubo((-.62+i*.113,.62,.12*math.sin(i*2)),(-.62+i*.113,.80+.08*(i%3),.14*math.sin(i*2)),.03,.06,FL[(i*5)%6],4)
m = M('maceta'); m.tubo((0,0,0),(0,.2,0),.09,.13,TE,6)
for i in range(7): a = i*.9; m.tubo((.04*math.cos(a),.18,.04*math.sin(a)),(.15*math.cos(a),.38-.03*(i%4),.15*math.sin(a)),.03,.055,(.22,.42,.15) if i%2 else (1,1,1),4)
m = M('colgante')     # planta que cae del balcón
for i in range(9): x = -.55+i*.137; l = .35+.25*((i*7)%5)/4; m.add('verde', [(x-.09,.12,.03),(x+.09,.12,.03),(x+.07,-l,.09),(x-.05,-l*.9,.09)], [(0,1,2),(0,2,3)], (.20+.05*(i%3),.42,.14)); m.tubo((x,.05-l*.4,.08),(x,.05-l*.4,.14),.05,.03,(1,1,1),4)
m = M('ropa'); m.tubo((-.85,0,0),(.85,0,0),.006,.006,BL,3)
CO = [(.90,.90,.92),(.35,.50,.72),(.86,.36,.30),(.95,.86,.60),(.45,.62,.50)]; x = -.8
for i, (w, h) in enumerate(((.42,.62),(.26,.5),(.5,.72),(.2,.3))):
    m.quad('tela', [(x,0,0),(x+w,0,0),(x+w,-h,0),(x,-h,0)], CO[i%5]); x += w+.05
m = M('pizarra'); m.caja((0,.5,.10),(.6,.95,.03),(.09,.10,.10),rx=-.18); m.caja((0,.5,-.10),(.6,.95,.03),(.09,.10,.10),rx=.18); m.caja((0,.98,0),(.64,.05,.08),MA)
for i in range(5): m.caja((-.03*(i%2),.78-i*.12,.135+.022*i),(.34+.05*(i%3),.022,.01),BL,rx=-.18)
m = M('paloma'); GR = (.42,.45,.52); m.tubo((0,.08,-.13),(0,.11,.04),.03,.065,GR,6); m.tubo((0,.11,.04),(0,.16,.12),.06,.03,(.30,.42,.42),6); m.tubo((0,.16,.11),(0,.2,.15),.032,.02,(.30,.33,.40),5); m.tubo((0,.185,.16),(0,.18,.195),.008,.003,(.25,.2,.18),3)
for sg in (-1, 1): m.add('ala', [(sg*.04,.13,.06),(sg*.04,.13,-.09),(sg*.27,.13,-.07),(sg*.22,.13,.05)], [(0,1,2),(0,2,3)], (.55,.58,.64), [(0,0),(0,0),(sg,0),(sg,0)])
out = {}
for n, g in P.items():
    for mat, (v, t, c, u) in g.items():
        k = f'{n}|prop|x|{mat}'; out[k+'|v'] = np.array(v, np.float32); out[k+'|t'] = np.array(t, np.int32); out[k+'|c'] = np.array(c, np.float32); out[k+'|u'] = np.array(u, np.float32)
np.savez(sys.argv[1], **out); print('piezas', len(P), {n: sum(len(g[1]) for g in q.values()) for n, q in P.items()})
