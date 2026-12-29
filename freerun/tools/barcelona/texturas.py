"""Rótulos y hojas: dibujados aquí, sin recursos de nadie. texturas.py salida fuente"""
import sys, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
out, fu = sys.argv[1:3]; random.seed(4)
R = [('FORN DE PA','#7a3b1c','#f6e3bd'),('FARMÀCIA','#0d6b3c','#ffffff'),('BAR · CAFÈ','#1d1a18','#e9c46a'),('FLORS','#3f6b3a','#fbe9ef'),('LLIBRERIA','#23395b','#f3e9d2'),('CELLER','#5b1626','#f0dcb0'),('FRUITES I VERDURES','#2f6d34','#ffe88a'),('QUEVIURES','#a3341f','#fff1d6'),
     ('SABATERIA','#3a2a20','#e8cfa6'),('PERRUQUERIA','#1f6f78','#ffffff'),('XOCOLATERIA','#4a2616','#f7d9a8'),('GELATS','#d9577a','#fff6ef'),('ANTIQUARI','#2b2f2a','#cfae6a'),('CERÀMICA','#1c5d99','#fdf7e8'),('TAPES I VERMUT','#b3261e','#fff3d0'),('GUITARRES','#6b4423','#f4e2c0')]
im = Image.new('RGB', (1024, 1024)); d = ImageDraw.Draw(im)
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
N_ = 512; im = Image.new('RGBA', (N_, N_), (58, 82, 34, 0)); d = ImageDraw.Draw(im)
def hoja(x, y, l, b, g, tono):
    P = [];
    for q, w in ((1.0,0),(.62,.22),(.70,.42),(.40,.52),(.86,.88),(.55,1.12),(.60,1.32),(.34,1.52),(.52,1.95),(.22,2.5),(.10,3.14)): P.append((q, w))
    P = P+[(q, -w) for q, w in P[-2:0:-1]]; d.polygon([(x+l*q*math.cos(b+w), y+l*q*math.sin(b+w)) for q, w in P], fill=(int(tono[0]*g), int(tono[1]*g), int(tono[2]*g), 255))
    for w in (0, .88, -.88): d.line((x, y, x+l*.75*math.cos(b+w), y+l*.75*math.sin(b+w)), fill=(int(tono[0]*g*1.28), int(tono[1]*g*1.2), int(tono[2]*g*1.15), 255), width=2)
for k in range(9): a = random.uniform(0, 6.28); d.line((256, 256, 256+200*math.cos(a), 256+200*math.sin(a)), fill=(60, 46, 32, 255), width=4)
for k in range(210): a = random.uniform(0, 6.28); r = 205*math.sqrt(random.random()); hoja(256+r*math.cos(a), 256+r*math.sin(a), random.uniform(24, 40), random.uniform(0, 6.28), .5+.62*k/210, random.choice(((92,122,46),(104,130,50),(120,128,48),(84,112,44),(150,124,44))))
im.save(out+'/hojas.png')
