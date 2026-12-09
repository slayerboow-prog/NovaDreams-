## Texturas de la ropa: camiseta negra con la P blanca (delante y detrás) y franja gris en los costados.
from PIL import Image, ImageDraw, ImageFont
import sys
S=1024
def logo(d, cx, cy, sc, col):
    # P estilizada en itálica con corte diagonal (marca PROFECT)
    k=0.28  # inclinación
    def P(x,y): return (cx+(x+k*(-y))*sc, cy+y*sc)
    stem=[P(-0.55,0.9),P(-0.2,0.9),P(-0.05,-0.95),P(-0.40,-0.95)]
    d.polygon(stem,fill=col)
    bowl_o=[P(-0.40,-0.95),P(0.35,-0.95),P(0.62,-0.7),P(0.6,-0.2),P(0.3,0.08),P(-0.25,0.08),P(-0.22,-0.22),P(0.18,-0.22),P(0.3,-0.35),P(0.3,-0.6),P(0.18,-0.68),P(-0.3,-0.68)]
    d.polygon(bowl_o,fill=col)
    d.polygon([P(-0.1,0.25),P(0.85,-0.45),P(0.9,-0.3),P(0.0,0.45)],fill=(12,12,14))   # corte diagonal
def top(out):
    im=Image.new('RGB',(S,S),(14,14,16)); d=ImageDraw.Draw(im)
    # proyección frontal: u = x de -0.25..0.25 m, v = z de 0.90..1.50 m
    def U(x): return (x/0.5+0.5)*S
    def V(z): return (1-(z-0.90)/0.60)*S
    logo(d, U(0.06), V(1.31), 70, (240,240,240))
    for s in (1,-1):
        d.rectangle((U(0.155*s)-6 if s>0 else U(0.155*s)-6, 0, U(0.155*s)+6, S), fill=(60,60,66))
    im.save(out)
def pants(out):
    # u = 0..1 ~ y de -0.2 a 0.2 m: franja blanca en la costura lateral (y ~ 0.01)
    im=Image.new('RGB',(256,64),(10,10,12)); d=ImageDraw.Draw(im)
    c=(0.01+0.2)/0.4*256
    d.rectangle((c-4,0,c+4,64),fill=(225,225,225))
    im.save(out)
if __name__=="__main__":
    if sys.argv[1].endswith("pants.png"): pants(sys.argv[1])
    else: top(sys.argv[1])
