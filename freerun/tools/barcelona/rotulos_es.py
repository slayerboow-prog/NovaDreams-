"""Rótulos y hojas: dibujados aquí, sin recursos de nadie. texturas.py salida fuente"""
import sys, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
out, fu = sys.argv[1:3]; random.seed(4)
R = [('PANADERÍA','#7a3b1c','#f6e3bd'),('FARMACIA','#0d6b3c','#ffffff'),('BAR · CAFÉ','#1d1a18','#e9c46a'),('FLORES','#3f6b3a','#fbe9ef'),('LIBRERÍA','#23395b','#f3e9d2'),('BODEGA','#5b1626','#f0dcb0'),('FRUTAS Y VERDURAS','#2f6d34','#ffe88a'),('ALIMENTACIÓN','#a3341f','#fff1d6'),
     ('ZAPATERÍA','#3a2a20','#e8cfa6'),('PELUQUERÍA','#1f6f78','#ffffff'),('CHOCOLATERÍA','#4a2616','#f7d9a8'),('HELADOS','#d9577a','#fff6ef'),('ANTIGÜEDADES','#2b2f2a','#cfae6a'),('CERÁMICA','#1c5d99','#fdf7e8'),('TAPAS Y VERMUT','#b3261e','#fff3d0'),('GUITARRAS','#6b4423','#f4e2c0'),('RESTAURANTE','#5a1a14','#f3dfb4'),('RECUERDOS','#1f5fa8','#ffffff'),('ROPA','#26262a','#f1efe9'),('SOUVENIRS','#c8102e','#fff4d6'),("GALERÍA DE ARTE",'#efece4','#222222'),('TURRONES Y DULCES','#6d1f3b','#ffe3b0'),('PERFUMERÍA','#e9dfe3','#5b2a4a'),('ÓPTICA','#0f4c5c','#ffffff'),('BANCO','#123a6b','#ffffff'),('SUPERMERCADO','#1d7a3a','#ffffff'),('JOYERÍA','#17171a','#d8b35a'),('PAPELERÍA','#d9822b','#fffaf0'),('DEPORTES','#0b0b0d','#7be04b'),('MUEBLES','#59402a','#f2e6cf'),('MERCERÍA','#7b4b94','#ffffff'),('BODEGA','#4d1020','#f0d9a0')]
im = Image.new('RGB', (1024, 2048)); d = ImageDraw.Draw(im)
for i, (t, c, f) in enumerate(R):
    x, y = (i%2)*512, (i//2)*128; d.rectangle((x, y, x+511, y+127), fill=c); d.rectangle((x+10, y+10, x+501, y+117), outline=f, width=3); s = 74
    while ImageFont.truetype(fu, s).getlength(t) > 450: s -= 2
    d.text((x+256, y+62), t, font=ImageFont.truetype(fu, s), fill=f, anchor='mm')
im.save(out+'/rotulos_es.png')
