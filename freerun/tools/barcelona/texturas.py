"""Rótulos y hojas: dibujados aquí, sin recursos de nadie. texturas.py salida fuente"""
import sys, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
out, fu = sys.argv[1:3]; random.seed(4)
R = [('FORN DE PA','#7a3b1c','#f6e3bd'),('FARMÀCIA','#0d6b3c','#ffffff'),('BAR · CAFÈ','#1d1a18','#e9c46a'),('FLORS','#3f6b3a','#fbe9ef'),('LLIBRERIA','#23395b','#f3e9d2'),('CELLER','#5b1626','#f0dcb0'),('FRUITES I VERDURES','#2f6d34','#ffe88a'),('QUEVIURES','#a3341f','#fff1d6'),
     ('SABATERIA','#3a2a20','#e8cfa6'),('PERRUQUERIA','#1f6f78','#ffffff'),('XOCOLATERIA','#4a2616','#f7d9a8'),('GELATS','#d9577a','#fff6ef'),('ANTIQUARI','#2b2f2a','#cfae6a'),('CERÀMICA','#1c5d99','#fdf7e8'),('TAPES I VERMUT','#b3261e','#fff3d0'),('GUITARRES','#6b4423','#f4e2c0'),('RESTAURANT','#5a1a14','#f3dfb4'),('RECORDS DE BARCELONA','#1f5fa8','#ffffff'),('ROBA','#26262a','#f1efe9'),('SOUVENIRS','#c8102e','#fff4d6'),("GALERIA D'ART",'#efece4','#222222'),('TORRONS I DOLÇOS','#6d1f3b','#ffe3b0'),('PERFUMERIA','#e9dfe3','#5b2a4a'),('ÒPTICA','#0f4c5c','#ffffff'),('BANC','#123a6b','#ffffff'),('SUPERMERCAT','#1d7a3a','#ffffff'),('JOIERIA','#17171a','#d8b35a'),('PAPERERIA','#d9822b','#fffaf0'),('ESPORTS','#0b0b0d','#7be04b'),('MOBLES','#59402a','#f2e6cf'),('MERCERIA','#7b4b94','#ffffff'),('BODEGA','#4d1020','#f0d9a0')]
im = Image.new('RGB', (1024, 2048)); d = ImageDraw.Draw(im)
for i, (t, c, f) in enumerate(R):
    x, y = (i%2)*512, (i//2)*128; d.rectangle((x, y, x+511, y+127), fill=c); d.rectangle((x+10, y+10, x+501, y+117), outline=f, width=3); s = 74
    while ImageFont.truetype(fu, s).getlength(t) > 450: s -= 2
    d.text((x+256, y+62), t, font=ImageFont.truetype(fu, s), fill=f, anchor='mm')
im.save(out+'/rotulos.png')
N = 256; im = Image.new('RGBA', (N, N), (70, 105, 40, 0)); d = ImageDraw.Draw(im)
for k in range(150):
    a = random.uniform(0, 6.28); r = random.uniform(0, 100)*random.uniform(.6, 1); x, y = N/2+r*math.cos(a), N/2+r*math.sin(a); b = random.uniform(0, 6.28); l = random.uniform(13, 21); g = random.uniform(.65, 1.2); c = (int(92*g), int(134*g), int(48*g), 255)
    d.polygon([(x+l*q*math.cos(b+w), y+l*q*math.sin(b+w)) for q, w in ((1.1,0),(.5,.5),(.8,1.0),(.35,1.6),(.5,2.6),(.2,3.14),(.5,-2.6),(.35,-1.6),(.8,-1.0),(.5,-.5))], fill=c)
im.save(out+'/hojas.png')
# --- neones (fondo negro: solo suma luz), pintadas y hojas de plátano
def brillo(im, r): return Image.blend(im, im, 0) if r == 0 else im.filter(ImageFilter.GaussianBlur(r))
from PIL import ImageChops
N = [('HOTEL',(255,60,70)),('BAR',(70,220,255)),('CINE',(255,190,60)),('TEATRE',(255,70,190)),('24 H',(90,255,170)),('TAPES',(255,120,40)),('JAZZ',(150,110,255)),('CAFÈ',(255,220,140))]
at = Image.new('RGB', (1024, 1024))
for i, (t, c) in enumerate(N):
    w, h = 128, 512; im = Image.new('RGB', (w*2, h*2)); d = ImageDraw.Draw(im); n = len(t.replace(' ', '')); d.rounded_rectangle((14, 14, w*2-15, h*2-15), 34, outline=c, width=9); s = min(170, int((h*2-120)/n*1.02))
    for k, ch in enumerate(t.replace(' ', '')): f = ImageFont.truetype(fu, s); y = 60+(h*2-120)*(k+.5)/n; d.text((w, y), ch, font=f, fill=(255, 250, 240), anchor='mm', stroke_width=0)
    e_ = Image.new('RGB', im.size); ImageDraw.Draw(e_).rounded_rectangle((14, 14, w*2-15, h*2-15), 34, outline=c, width=9); tl = ImageDraw.Draw(e_)
    for k, ch in enumerate(t.replace(' ', '')): tl.text((w, 60+(h*2-120)*(k+.5)/n), ch, font=f, fill=c, anchor='mm', stroke_width=5, stroke_fill=c)
    g = ImageChops.add(Image.blend(e_, im, .45), ImageChops.multiply(e_.filter(ImageFilter.GaussianBlur(16)), Image.new('RGB', im.size, (120,120,120)))).resize((w, h), Image.LANCZOS); at.paste(g, (i*128, 0))
for i, (t, c) in enumerate((('CELLER',(255,70,90)),('XURRERIA',(255,170,60)),('LA RAMBLA',(80,210,255)),('FLAMENC',(255,60,140)))):
    im = Image.new('RGB', (1024, 384)); d = ImageDraw.Draw(im); s = 300
    while ImageFont.truetype(fu, s).getlength(t) > 900: s -= 6
    d.text((512, 180), t, font=ImageFont.truetype(fu, s), fill=(255,250,240), anchor='mm', stroke_width=8, stroke_fill=c); d.line((80, 350, 944, 350), fill=c, width=10)
    at.paste(ImageChops.add(im, ImageChops.add(im.filter(ImageFilter.GaussianBlur(11)), im.filter(ImageFilter.GaussianBlur(30)))).resize((512, 192), Image.LANCZOS), ((i%2)*512, 512+(i//2)*192))
im = Image.new('RGB', (256, 256)); d = ImageDraw.Draw(im)
for k, w in ((0, 100), (1, 74), (2, 48)): a, b = 128-w, 128+w; q = w*.36; d.line([(128-q, a), (128+q, a), (128+q, 128-q), (b, 128-q), (b, 128+q), (128+q, 128+q), (128+q, b), (128-q, b), (128-q, 128+q), (a, 128+q), (a, 128-q), (128-q, 128-q), (128-q, a)], fill=(90,255,130), width=9)
at.paste(ImageChops.add(im, im.filter(ImageFilter.GaussianBlur(9))).resize((128, 128), Image.LANCZOS), (0, 896)); at.save(out+'/neones.png')
G = Image.new('RGBA', (1024, 512), (0,0,0,0))
for i, (t, a, b) in enumerate((('SALTA','#ff4fa3','#ffd23f'),('VOLA','#28d7ff','#f7f7ff'),('BCN','#ffb000','#e6392e'),('LLIURE','#7dff6b','#1f8a70'),('CORRE','#b46bff','#ffffff'),('AIRE','#ff6b35','#fff3b0'))):
    im = Image.new('RGBA', (1024, 512), (0,0,0,0)); d = ImageDraw.Draw(im); s = 330
    while ImageFont.truetype(fu, s).getlength(t) > 760: s -= 8
    x = 512-ImageFont.truetype(fu, s).getlength(t)/2
    for k, ch in enumerate(t):
        L = Image.new('RGBA', (1024, 512), (0,0,0,0)); e = ImageDraw.Draw(L); f = ImageFont.truetype(fu, s); y = 250+22*math.sin(k*1.9+i)
        e.text((x+14, y+16), ch, font=f, fill='#111111', anchor='lm', stroke_width=34, stroke_fill='#111111'); e.text((x, y), ch, font=f, fill=a, anchor='lm', stroke_width=24, stroke_fill=b); e.text((x, y), ch, font=f, fill=a, anchor='lm', stroke_width=9, stroke_fill='#151515')
        im.alpha_composite(L.rotate(random.uniform(-8, 8), center=(x+60, y), resample=Image.BICUBIC)); x += f.getlength(ch)*.93
    G.alpha_composite(im.resize((341, 170), Image.LANCZOS), ((i%3)*341, 40+(i//3)*230))
G.save(out+'/pintadas.png')
# copa de plátano: dibujada a 4096 y reducida a 1024 (bordes limpios), hojas pequeñas, las de abajo en sombra y las de arriba al sol
N_ = 4096; im = Image.new('RGBA', (N_, N_), (62, 88, 36, 0)); d = ImageDraw.Draw(im); H_ = N_/2
def hoja(x, y, l, b, g, tono):
    P = []
    for q, w in ((1.0,0),(.62,.22),(.70,.42),(.40,.52),(.86,.88),(.55,1.12),(.60,1.32),(.34,1.52),(.52,1.95),(.22,2.5),(.10,3.14)): P.append((q, w))
    P = P+[(q, -w) for q, w in P[-2:0:-1]]; pts = [(x+l*q*math.cos(b+w), y+l*q*math.sin(b+w)) for q, w in P]
    d.polygon([(px+l*.10, py+l*.14) for px, py in pts], fill=(int(tono[0]*g*.38), int(tono[1]*g*.42), int(tono[2]*g*.40), 255))       # sombra sobre las de debajo
    d.polygon(pts, fill=(int(tono[0]*g), int(tono[1]*g), int(tono[2]*g), 255))
    d.polygon([(x+l*q*.55*math.cos(b+w+.1), y+l*q*.55*math.sin(b+w+.1)) for q, w in P], fill=(int(tono[0]*g*1.10), int(tono[1]*g*1.10), int(tono[2]*g*1.04), 255))
    for w in (0, .88, -.88, .44, -.44): d.line((x, y, x+l*(.78 if abs(w) != .44 else .5)*math.cos(b+w), y+l*(.78 if abs(w) != .44 else .5)*math.sin(b+w)), fill=(int(tono[0]*g*1.32), int(tono[1]*g*1.24), int(tono[2]*g*1.15), 255), width=max(3, int(l*.035)))
for k in range(14):
    a = random.uniform(0, 6.28); x, y = H_, H_
    for t in range(9): a += random.uniform(-.35, .35); x2, y2 = x+175*math.cos(a), y+175*math.sin(a); d.line((x, y, x2, y2), fill=(58, 44, 30, 255), width=30-3*t); x, y = x2, y2
for k in range(1150): a = random.uniform(0, 6.28); r = H_*.80*math.sqrt(random.random())*random.uniform(.82, 1.0); hoja(H_+r*math.cos(a), H_+r*math.sin(a), random.uniform(105, 175), random.uniform(0, 6.28), .42+.74*k/1150, random.choice(((86,120,44),(98,128,48),(112,130,48),(80,110,42),(132,132,46),(74,104,40))))
im = im.resize((1024, 1024), Image.LANCZOS)
im.save(out+'/hojas.png')

# --- carteles propios (8 columnas)
A = Image.new('RGB', (2048, 512))
for i, (a, b, c1, c2, f_) in enumerate((('FESTA','MAJOR','#f2b705','#c1272d',0),('SALTA','VOLA','#1b3a5b','#f7a440',1),('GÒTIC','DE NIT','#1a1230','#e85d9e',2),('MERCAT','D\'ARTESANS','#e8e0cc','#2f6b4f',3),('PARC DE','PARKOUR','#e4572e','#fff4e0',1),('MAR I','MUNTANYA','#bfe3ea','#0f5e7d',4),('CONCERT','A LA PLAÇA','#0d0d10','#58d6c0',2),('CIRCUIT','URBÀ 1,4 KM','#f7f4ea','#d1342f',5))):
    im = Image.new('RGB', (512, 1024), c1); d = ImageDraw.Draw(im)
    if f_ == 0: [d.pieslice((-200, 150, 712, 1062), k*30, k*30+15, fill=c2) for k in range(12)]; d.ellipse((156, 506, 356, 706), fill=c1)
    elif f_ == 1:
        for k in range(5): x, y = 70+k*92, 820-150*math.sin(math.pi*k/4)-k*30; d.ellipse((x-24, y-120, x+24, y-72), fill=c2); d.line((x, y-72, x+18, y-10), fill=c2, width=26); d.line((x+18, y-10, x+60, y+30), fill=c2, width=18); d.line((x+18, y-10, x-40, y+34), fill=c2, width=18); d.line((x+4, y-56, x+62, y-80), fill=c2, width=14)
    elif f_ == 2: [d.arc((256-60*k, 560-60*k, 256+60*k, 560+60*k), 0, 360, fill=c2, width=12) for k in range(1, 6)]
    elif f_ == 3: [d.polygon([(k*64, 420), (k*64+64, 420), (k*64+50, 560), (k*64+14, 560)], fill=c2 if k % 2 else '#c9b88f') for k in range(8)]; d.rectangle((0, 560, 512, 900), fill=c2)
    elif f_ == 4: d.polygon([(0, 700), (170, 430), (300, 620), (400, 500), (512, 690), (512, 1024), (0, 1024)], fill=c2); [d.arc((k*90-60, 800, k*90+60, 860), 0, 180, fill=c1, width=10) for k in range(7)]
    else: d.line([(60, 860), (160, 560), (300, 760), (380, 470), (460, 620)], fill=c2, width=30, joint='curve'); [d.ellipse((x-26, y-26, x+26, y+26), fill='#222222') for x, y in ((60, 860), (300, 760), (460, 620))]
    for tx, y in ((a, 110), (b, 245)):
        s = 170
        while ImageFont.truetype(fu, s).getlength(tx) > 450: s -= 4
        d.text((256, y), tx, font=ImageFont.truetype(fu, s), fill=c2 if f_ not in (0,) else '#1c1c1c', anchor='mm')
    d.text((256, 980), 'BARCELONA', font=ImageFont.truetype(fu, 54), fill='#ffffff' if f_ in (1, 2, 4) else '#1c1c1c', anchor='mm'); A.paste(im.resize((256, 512), Image.LANCZOS), (i*256, 0))
A.save(out+'/carteles.png')
