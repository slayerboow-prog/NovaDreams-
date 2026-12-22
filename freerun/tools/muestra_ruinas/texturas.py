"""Empaqueta los materiales CC0: <n>_c (color con sombra de grieta) y <n>_n (normal xy + rugosidad). python3 texturas.py <ph> <cartas> <salida>"""
import sys, os, numpy as np
from PIL import Image
from scipy.ndimage import uniform_filter, gaussian_filter
ph, cards, out = sys.argv[1:4]; os.makedirs(out, exist_ok=True); L = lambda p: Image.open(p).convert('RGB')
T = dict(brick='white_sandstone_bricks_03', plaster='sandstone_blocks_04', rubble='yellow_stone_wall', trim='sandstone_cracks', roof='clay_roof_tiles_02', ground='dry_ground_rocks', wood='weathered_brown_planks', cliff='cliff_side')
def save(n, c, nr, r, ao=None):
    c = np.asarray(c, 'f') / 255; c = c * (np.asarray(ao.resize(nr.size), 'f')[..., :1] / 255) ** .8 if ao else c
    Image.fromarray((c * 255).astype('u1')).save(f'{out}/{n}_c.jpg', quality=90); m = np.array(nr); m[..., 2] = np.asarray(r.resize(nr.size))[..., 0]; Image.fromarray(m).save(f'{out}/{n}_n.png')
for n, t in T.items(): p = f'{ph}/tex/{t}'; save(n, L(p + '_diff.jpg'), L(p + '_nor.jpg'), L(p + '_rough.jpg'), L(p + '_ao.jpg') if os.path.exists(p + '_ao.jpg') else None)
G = dict(m_cliff='mountainside', m_boulder='namaqualand_boulder_03', m_pot='planter_pot_clay', m_vase='ceramic_vase_02', m_basket='wicker_basket_01', m_bucket='wooden_bucket_01', m_barrel='wine_barrel_01', m_trunk='island_tree_01')
for n, g in G.items():
    d = f'{ph}/mod/{g}/textures/'; f = {k: next(x for x in sorted(os.listdir(d)) if x.startswith(g + '_' + k) and 'lea' not in x and 'branch' not in x) for k in ('diff', 'nor')}; r = next((x for x in sorted(os.listdir(d)) if x.startswith(g) and any(t in x for t in ('_arm', '_rough')) and 'lea' not in x and 'branch' not in x), None)
    a = L(d + r); a = Image.merge('RGB', [a.split()[1]] * 3); c = L(d + f['diff']); q = 1024 if n in ('m_cliff',) else 512; save(n, c.resize((q, q)), L(d + f['nor']).resize((q, q)), a)
A = Image.new('RGBA', (2048, 2048)); C = lambda i: Image.open(f'{cards}/c{i:02d}.png').convert('RGBA')
def clean(im): a = np.array(im); a[(a[..., :3].max(2) < 16)] = 0; return Image.fromarray(a)
src = {i: C(i) for i in (0, 1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12)}; src = {i: clean(v) for i, v in src.items()}
def lleno(ids, k, seed):   # ramas densas: varias giradas y encajadas
    rr = np.random.default_rng(seed); o = Image.new('RGBA', (512, 512))
    for i in range(k + 2):   # rama ampliada (hojas legibles) y recortada con borde irregular
        s = int(rr.uniform(230, 330)); im = src[ids[i % len(ids)]].crop((106, 106, 406, 406)).rotate(rr.uniform(0, 360), Image.BICUBIC, expand=False).resize((s, s), Image.LANCZOS); aa = np.array(im); yy, xx = np.mgrid[-1:1:s * 1j, -1:1:s * 1j]; m = gaussian_filter(rr.standard_normal((s, s)), 9); m /= m.std(); aa[..., 3] = np.where(np.hypot(xx, yy) + m * .2 < .72, aa[..., 3], 0) * (m > -.95); aa[..., :3] = (aa[..., :3] * (.65 + .5 * i / (k + 2))).clip(0, 255); im = Image.fromarray(aa); t = (rr.uniform(-.5, .5, 2) + rr.uniform(-.5, .5, 2)) * (512 - s) * .75 + (512 - s) / 2; o.alpha_composite(im, tuple(int(np.clip(v, 0, 512 - s)) for v in t))
    return o
st = src[12].crop((160, 0, 512, 400)); st = st.crop(st.getbbox()); st = st.crop((0, 0, st.width, st.height))
def ivy(seed, k):
    rr = np.random.default_rng(seed); o = Image.new('RGBA', (512, 512))
    for i in range(k): s = rr.uniform(.6, .95); im = st.resize((int(st.width * s), int(st.height * s)), Image.LANCZOS).rotate(180 + rr.uniform(-60, 60), Image.BICUBIC, expand=True); a = np.array(im, 'f'); a[..., :3] *= .6 + .5 * i / k; im = Image.fromarray(a.clip(0, 255).astype('u1')); x, y = rr.uniform(0, max(1, 512 - im.width)), rr.uniform(0, max(1, 512 - im.height)); o.alpha_composite(im, (int(np.clip(x, 0, 511)), int(np.clip(y, 0, 511))))
    return o
cel = {0: lleno([0, 2], 4, 1), 1: lleno([2, 1], 4, 2), 2: lleno([2, 0, 1], 5, 3), 3: lleno([0, 1, 2], 4, 4), 4: src[4], 5: src[5], 6: src[6], 7: src[5], 8: src[8], 9: src[9], 10: src[10], 11: src[11], 12: ivy(1, 11), 13: ivy(2, 11), 14: src[8].transpose(Image.FLIP_LEFT_RIGHT), 15: src[11].transpose(Image.FLIP_LEFT_RIGHT)}
for i, im in cel.items(): A.paste(im, (i % 4 * 512, i // 4 * 512))
a = np.array(A); rgb = a[..., :3].astype('f'); al = a[..., 3:].astype('f') / 255; acc, w = rgb * al, al.copy()   # color bajo lo transparente: sin bordes negros
for r in (2, 6, 16, 40):
    f = lambda z: uniform_filter(z, (2 * r + 1, 2 * r + 1, 1)); b, bw = f(rgb * al), f(al); acc += b * .02 / r; w += bw * .02 / r
a[..., :3] = np.where(al > .9, rgb, acc / np.maximum(w, 1e-5)).clip(0, 255).astype('u1'); Image.fromarray(a).save(f'{out}/veg.png'); Image.fromarray(a).resize((900, 900)).save(f'{out}/../veg_prev.png')

# ruido y ondas que se repiten sin costura
rr = np.random.default_rng(5)
def tile(sig, n=512): z = gaussian_filter(rr.standard_normal((n, n)), sig, mode='wrap'); z -= z.min(); return z / z.max()
fb = lambda s0: (lambda z: (z - np.percentile(z, 1)) / (np.percentile(z, 99) - np.percentile(z, 1)))(tile(s0) + .5 * tile(s0 / 2) + .28 * tile(s0 / 4) + .15 * tile(s0 / 8))
Image.fromarray((np.stack([fb(40), fb(24), fb(14)], 2).clip(0, 1) * 255).astype('u1')).save(f'{out}/ruido.png')
h = fb(16) * 1.0; gx, gy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, -1, 0) - np.roll(h, 1, 0); k = 6; Image.fromarray((np.stack([.5 - gx * k, .5 - gy * k, np.ones_like(h)], 2).clip(0, 1) * 255).astype('u1')).save(f'{out}/ondas.png')
import shutil; shutil.copy(f'{ph}/sky.hdr', f'{out}/cielo.hdr')
