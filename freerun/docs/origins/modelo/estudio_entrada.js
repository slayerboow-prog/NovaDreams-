// ¿Se puede llegar al Templo y al Foro sin cruzar el puente? Relleno por el terreno con los límites medidos del personaje,
// y qué piezas toca un foso más ancho. node estudio_entrada.js [salida.json]
const { T, P, PL, RIOS, lin } = require('./region.js'), { EL } = require('./elementos.js');
const X0 = -170, N0 = -145, W = 350, H = 300, SUBE = 2.8, CAE = 3.6;           // celdas de 1 m; trepar 2,8 y caída sin daño 3,6
const A = new Float32Array(W * H); for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) A[j * W + i] = T(X0 + i + 0.5, N0 + j + 0.5);
const id = (x, n) => Math.floor(n - N0) * W + Math.floor(x - X0);
// tableros por los que se cruza el foso: norte, este y sur, y el puente del oeste mientras aguanta
const cinta = (B, x0, x1, n0, n1, h) => { for (let x = x0; x <= x1; x++) for (let n = n0; n <= n1; n++) B[id(x, n)] = Math.max(B[id(x, n)], h); };
const mapa = (oeste, puerta) => { const B = Float32Array.from(A);
  // el foso con muros verticales de 6 m, como en la muestra: el terreno de la maqueta los suaviza y parecería que se suben andando
  for (let q = 0; q < W * H; q++) { const x = X0 + q % W + 0.5, n = N0 + Math.floor(q / W) + 0.5, r = Math.hypot(x, n), d = Math.min(...RIOS.map(v => lin(x, n, v.p) - v.a)); if (r > 19.5 && r < 34.5) B[q] = -10; else if (r >= 34.5 && r < 37 && d > 0.5 && !(Math.abs(x) < 7.5 && n > 0)) B[q] = Math.max(B[q], -4); else if (r <= 19.5) B[q] = -4; } cinta(B, -2, 2, 18, 38, -4); cinta(B, 18, 38, -2, 2, -4); cinta(B, -2, 2, -38, -18, -4); if (oeste) cinta(B, -38, -18, -2, 2, -4);
  // Muralla de los Colosos: de la surgencia del foso al coloso sur, la puerta, el coloso norte y el flanco del Templo hasta el canto de la isla; una reja tapa el barranco de la surgencia
  if (puerta) for (let k = 1; k < MU.length; k++) { const [a, b] = [MU[k - 1], MU[k]], L = Math.hypot(b[0] - a[0], b[1] - a[1]); for (let t = 0; t <= L; t += 0.4) for (let q = -1; q <= 1; q++) { const x = a[0] + (b[0] - a[0]) * t / L - (b[1] - a[1]) / L * q, n = a[1] + (b[1] - a[1]) * t / L + (b[0] - a[0]) / L * q; B[id(x, n)] = 9; } }
  return B; };
const MU = [[-24, 21], [-30, 27], [-37, 36], [-46, 40], [-54, 53], [-62, 66], [-66, 90], [-74, 114], [-78, 126]];
// camino más corto (metros en planta) desde un punto; subir cuesta el doble y trepar, cuatro veces más
const llena = (B, x, n) => { const D = new Float64Array(W * H).fill(Infinity), de = new Int32Array(W * H).fill(-1), Q = []; const s0 = id(x, n); D[s0] = 0; const mete = (r, k) => { (Q[k | 0] = Q[k | 0] || []).push(r); }; mete(s0, 0);
  for (let k = 0; k < Q.length; k++) for (const q of Q[k] || []) { if ((D[q] | 0) !== k) continue; const i = q % W, j = (q - i) / W; for (let u = -1; u <= 1; u++) for (let w = -1; w <= 1; w++) { if (!u && !w) continue; const a = i + u, b = j + w; if (a < 0 || b < 0 || a >= W || b >= H) continue; const r = b * W + a, d = B[r] - B[q]; if (B[r] < -40 || d > SUBE || d < -CAE) continue; if (u && w && (B[j * W + a] - B[q] > SUBE || B[b * W + i] - B[q] > SUBE)) continue; const c = D[q] + Math.hypot(u, w) * (d > 1.2 ? 4 : d > 0.5 ? 2 : 1) + 1e-3; if (c < D[r]) { D[r] = c; de[r] = q; if ((c | 0) === k) Q[k].push(r); else mete(r, c); } } }
  return { D, de }; };
const traza = ({ D, de }, x, n) => { let q = id(x, n); if (D[q] === Infinity) return null; const l = []; let m = 0; while (q >= 0) { const c = [X0 + q % W + 0.5, N0 + Math.floor(q / W) + 0.5]; if (l.length) m += Math.hypot(c[0] - l[l.length - 1][0], c[1] - l[l.length - 1][1]); l.push(c); q = de[q]; } return { m: Math.round(m), l: l.reverse().filter((_, i) => i % 4 === 0) }; };
const S = [['Foro', 8, 0], ['Plaza del Templo', 0, 48], ['Mercado', 80, -4], ['Paseo del Sur', 0, -100], ['Lago', -84, -84]], o = { casos: {} };
for (const [k, oe, pu] of [['Hoy, puente en pie', 1, 0], ['Hoy, puente caído', 0, 0], ['Muralla cerrada, puente en pie', 1, 1], ['Muralla cerrada, puente caído', 0, 1]]) { const v = llena(mapa(oe, pu), -140, 38); o.casos[k] = Object.fromEntries(S.map(([m, x, n]) => [m, traza(v, x, n)])); }
for (const [k, pu] of [['cerrada', 1], ['abierta', 0]]) { const w = llena(mapa(0, pu), 8, 0); o['vuelta_' + k] = { 'Foro → Plaza del Templo': traza(w, 0, 48), 'Foro → Puerta del Origen': traza(w, -140, 38) }; }
// foso ensanchado: mismo contorno que puentes.py
const ro = (x, n, L) => { const d = Math.abs(((Math.atan2(n, x) * 180 / Math.PI) + 360) % 360 - 180), t = Math.min(1, Math.max(0, (d - 20) / 32)); return 34 + (L - 14) * (1 - t * t * (3 - 2 * t)); };
const NO = { 'Coloso sur': [-46, 40, 6.4], 'Anfiteatro': [-78, 26, 15.4], 'Arco del camino': [-74, 40, 1.8], 'Torrecilla del foso': [-30, -13, 2.4], 'Coloso norte': [-62, 66, 6.4], 'Torrecilla noroeste': [-27, 27, 2.4] };
o.foso = {}; for (const L of [14, 22, 26, 30, 34, 38, 46]) { let m2 = 0, vol = 0; for (let x = -90; x < 0; x++) for (let n = -60; n < 60; n++) { const r = Math.hypot(x, n); if (r > 34 && r < ro(x, n, L)) { m2++; vol += Math.max(0, T(x, n) + 10); } } o.foso[L] = { toca: Object.entries(NO).filter(([k, [x, n, r]]) => k !== 'Torrecilla del foso' && k !== 'Torrecilla noroeste' && Math.hypot(x, n) - r < ro(x, n, L) + 3).map(e => e[0]), elementos: EL.filter(e => e.h > -9 && Math.hypot(e.x, e.n) > 33 && Math.hypot(e.x, e.n) < ro(e.x, e.n, L)).map(e => e.num + ' ' + e.nom), m2, tierra_m3: Math.round(vol) }; }
console.log(JSON.stringify(o, (k, v) => v && v.l ? v.m + ' m' : v, 1)); if (process.argv[2]) require('fs').writeFileSync(process.argv[2], JSON.stringify({ ...o, X0, N0, W, H, A: Array.from(A, v => +v.toFixed(1)), MU, vias: PL.vias, calles: PL.calles }));
