## Textura de la cara anime (proyección frontal): fondo de piel, ojos grandes, cejas, nariz y boca.
from PIL import Image, ImageDraw, ImageFilter
import math, sys
S=1024
SKIN=(226,160,118)
def U(x): return (x*0.5+0.5)*S          # x normalizado de la cabeza [-1,1] -> px
def V(z): return (1-(z*0.5+0.5))*S      # z normalizado [-1,1] -> px (arriba = 0)
def make(out):
    im=Image.new('RGBA',(S,S),SKIN+(255,))
    d=ImageDraw.Draw(im)
    # rubor/sombra suave bajo los ojos y mejillas
    sh=Image.new('RGBA',(S,S),(0,0,0,0)); ds=ImageDraw.Draw(sh)
    for s in (1,-1):
        cx=U(0.46*s); cy=V(-0.30)
        ds.ellipse((cx-60,cy-30,cx+60,cy+30),fill=(230,140,120,70))
    sh=sh.filter(ImageFilter.GaussianBlur(18)); im.alpha_composite(sh)
    d=ImageDraw.Draw(im)
    LINE=(40,22,18,255)
    for s in (1,-1):
        # ojo: forma anime (párpado superior grueso y recto-curvo, inferior fino)
        cx=U(0.40*s); cy=V(-0.17)
        w=98; h=112
        # blanco del ojo
        d.polygon([(cx-w*s*1.0,cy-h*0.15),(cx-w*s*0.4,cy-h*0.55),(cx+w*s*0.5,cy-h*0.55),(cx+w*s*1.0,cy-h*0.05),(cx+w*s*0.75,cy+h*0.45),(cx-w*s*0.6,cy+h*0.5)],fill=(250,248,245,255))
        # iris marrón con degradado y pupila
        ir=Image.new('RGBA',(S,S),(0,0,0,0)); di=ImageDraw.Draw(ir)
        ix=cx+6*s; iy=cy+4
        di.ellipse((ix-46,iy-60,ix+46,iy+58),fill=(92,52,28,255))
        di.ellipse((ix-28,iy-10,ix+28,iy+44),fill=(150,92,48,255))
        di.ellipse((ix-17,iy-30,ix+17,iy+18),fill=(25,14,10,255))
        di.ellipse((ix-24*s-14,iy-40,ix-24*s+10,iy-14),fill=(255,255,255,255))   # brillo
        di.ellipse((ix+14*s-6,iy+18,ix+14*s+6,iy+30),fill=(255,255,255,230))
        # recortar el iris al blanco del ojo
        mask=Image.new('L',(S,S),0); dm=ImageDraw.Draw(mask)
        dm.polygon([(cx-w*s*1.0,cy-h*0.15),(cx-w*s*0.4,cy-h*0.55),(cx+w*s*0.5,cy-h*0.55),(cx+w*s*1.0,cy-h*0.05),(cx+w*s*0.75,cy+h*0.45),(cx-w*s*0.6,cy+h*0.5)],fill=255)
        im.paste(ir,(0,0),Image.composite(ir,Image.new('RGBA',(S,S),(0,0,0,0)),mask))
        d=ImageDraw.Draw(im)
        # párpado superior grueso con pestañas
        d.line([(cx-w*s*1.08,cy-h*0.05),(cx-w*s*0.45,cy-h*0.6),(cx+w*s*0.5,cy-h*0.62),(cx+w*s*1.12,cy-h*0.12)],fill=LINE,width=15,joint='curve')
        d.line([(cx+w*s*0.95,cy-h*0.2),(cx+w*s*1.25,cy-h*0.35)],fill=LINE,width=9)
        # párpado inferior fino
        d.line([(cx-w*s*0.55,cy+h*0.5),(cx+w*s*0.7,cy+h*0.45)],fill=(90,50,40,255),width=5)
        # ceja: gruesa, inclinada hacia el centro (decidida)
        d.polygon([(U(0.14*s),V(0.02)),(U(0.22*s),V(0.08)),(U(0.62*s),V(0.13)),(U(0.66*s),V(0.09)),(U(0.25*s),V(0.0))],fill=(55,32,20,255))
    # nariz: sombra pequeña
    d.line([(U(0.03),V(-0.40)),(U(-0.03),V(-0.47))],fill=(190,120,95,255),width=6)
    # boca: línea corta, algo seria
    d.line([(U(-0.15),V(-0.62)),(U(0.0),V(-0.64)),(U(0.15),V(-0.615))],fill=(120,55,45,255),width=7,joint='curve')
    im.convert('RGB').save(out)
if __name__=="__main__":
    make(sys.argv[1])
