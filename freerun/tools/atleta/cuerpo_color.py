"""PROJECT FREERUN · color de piel del cuerpo base. Uso: python3 tools/atleta/cuerpo_color.py
Tronco y brazos salen de piel.jpg; piernas y pies, de la piel de MakeHuman (dominio público) llevada al mismo tono."""
import numpy as np
from PIL import Image, ImageFilter
R = 'assets/characters/'; A = np.asarray(Image.open(R + 'atleta/piel.jpg').convert('RGB')).astype('f4'); B_ = Image.open(R + 'athlete_real_skin_diffuse.png').convert('RGB')
B = np.asarray(B_.filter(ImageFilter.GaussianBlur(1.2))).astype('f4'); n = 2048
v, u = np.mgrid[0:n, 0:n] / n
z = (v > .30) & (v < .44) & (u > .20) & (u < .56); M = B[z].mean(0); m = A[z].mean(0); g = B[z].std(0)
C = m + (B - M) / M * m * .85; C = np.clip(C, m * .45, m * 1.25)
w = np.clip((v - .44) / .05, 0, 1); w = (w * w * (3 - 2 * w))[..., None]
O = A * (1 - w) + C * w
Image.fromarray(O.clip(0, 255).astype('u1')).save(R + 'atleta/cuerpo.jpg', quality=90); print(m, M, g)
