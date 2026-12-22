// Calcula la rejilla de alturas del terreno (T de region.js) y la escribe como window.HM para el visor.
const { T } = require('./region.js'), s = 0.8, x = -184, n = -164, w = 461, h = 406, a = new Int16Array(w * h);
for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) a[j * w + i] = Math.round(T(x + i * s, n + j * s) * 100);
process.stdout.write('window.HM=' + JSON.stringify({ s, x, n, w, h, d: Buffer.from(a.buffer).toString('base64') }) + ';');
