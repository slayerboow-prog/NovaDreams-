// Auditoría de la maqueta: posiciones frente al plano, apoyos de cada ruta, piezas flotantes y casas mal asentadas.
const { P, R, PL, T, M } = require('./region.js'); let bad = 0; const no = t => { bad++; console.log('  ! ' + t); };
// 1. posiciones
const q = { 'Torre del Vigía · Disco A': 'Torre del Vigía', 'Mirador del Origen': 'Mirador', 'Campamento de Bruno': 'Bruno', 'El puente cae': 'Puente roto', 'Foro y fuente seca': 'Foro', 'Cueva (bajo la terraza)': 'Cueva tras el agua' };
for (const m of M) { const p = PL.puntos[q[m[5]] || m[5]]; if (p) { const d = Math.hypot(m[2] - p[0], m[3] - p[1]); console.log(`${m[5]}: a ${d.toFixed(1)} m del plano`); if (d > 9) no('lejos del plano'); } }
// 2. cotas del PDF
const cot = [['Plaza del Templo', 0, 8, 0], ['Foro', 12, -40, 0], ['Cumbre, Disco B', -102, 90, 34], ['Terraza 1', 90, 35, 6], ['Terraza 2', 88, 60, 15], ['Terraza 3', 90, 84, 26], ['Terraza 4', 100, 99, 36], ['Santuario', 4, 148, 48], ['Lago', 103, -6, -9], ['Cauce en el puente', 0, -90, -7]];
for (const [n, x, y, h] of cot) { const t = T(x, y); console.log(`${n}: ${t.toFixed(1)} m (PDF ${h})`); if (Math.abs(t - h) > 0.6) no('cota distinta'); }
// 3. cajas en planta
const pieces = P.filter(p => !['agua'].includes(p.z)), box = p => {
  if (p.k === 'b') { const c = Math.abs(Math.cos(p.r)), s = Math.abs(Math.sin(p.r)), w = (p.w * c + p.d * s) / 2, d = (p.w * s + p.d * c) / 2; return [p.x - w, p.x + w, p.n - d, p.n + d, p.h, p.h + p.t]; }
  if (p.k === 'c') { const r = Math.max(p.r, p.r2); return [p.x - r, p.x + r, p.n - r, p.n + r, p.h, p.h + p.t]; }
  if (p.k === 'd') return [p.x - 2, p.x + 2, p.n - 2, p.n + 2, p.h - 2, p.h + 2];
  const l = p.k === 'v' ? [p.a, p.q] : p.pts, e = p.k === 'v' ? p.w / 2 * 0.7 : p.r; return [Math.min(...l.map(a => a[0])) - e, Math.max(...l.map(a => a[0])) + e, Math.min(...l.map(a => a[1])) - e, Math.max(...l.map(a => a[1])) + e, Math.min(...l.map(a => a[2])) - (p.e || e), Math.max(...l.map(a => a[2])) + (p.k === 't' ? e : 0)];
}, B = pieces.map(box);
const enSuelo = (p, a) => { for (let i = 0; i <= 4; i++) for (let j = 0; j <= 4; j++) if (T(a[0] + (a[1] - a[0]) * i / 4, a[2] + (a[3] - a[2]) * j / 4) >= a[4] - 0.12) return true; return false; };
const ok = pieces.map((p, i) => p.z === 'cam' || enSuelo(p, B[i])); let ch = true; while (ch) { ch = false; for (let i = 0; i < B.length; i++) if (!ok[i]) for (let j = 0; j < B.length; j++) if (ok[j]) { const a = B[i], b = B[j], g = 0.12; if (a[0] < b[1] + g && b[0] < a[1] + g && a[2] < b[3] + g && b[2] < a[3] + g && a[4] < b[5] + g && b[4] < a[5] + g) { ok[i] = ch = true; break; } } }
pieces.forEach((p, i) => { if (!ok[i]) no(`flota: ${p.z} ${p.k} en ${B[i].map(v => v.toFixed(1))}`); }); console.log(`${pieces.length} piezas revisadas, ${ok.filter(v => !v).length} flotan`);
// 4. cada punto de ruta pisa algo a su altura
const dentro = (p, x, n) => { const dx = x - p.x, dn = n - p.n, c = Math.cos(p.r), s = Math.sin(p.r); return Math.abs(dx * c - dn * s) <= p.w / 2 + 0.25 && Math.abs(dx * s + dn * c) <= p.d / 2 + 0.25; };
const alto = (x, n, h) => { let m = [T(x, n)]; for (const p of pieces) { if (p.k === 'b' && dentro(p, x, n)) m.push(p.h + p.t); if (p.k === 'c' && Math.hypot(x - p.x, n - p.n) <= p.r + 0.2) m.push(p.h + p.t); if (p.k === 'v') { const dx = p.q[0] - p.a[0], dn = p.q[1] - p.a[1], L = Math.hypot(dx, dn) || 1, t = ((x - p.a[0]) * dx + (n - p.a[1]) * dn) / L / L, l = Math.abs((x - p.a[0]) * dn - (n - p.a[1]) * dx) / L; if (t > -0.12 && t < 1.12 && l <= p.w / 2 + 0.2) m.push(p.a[2] + (p.q[2] - p.a[2]) * Math.max(0, Math.min(1, t))); } } return m.reduce((a, b) => Math.abs(b - h) < Math.abs(a - h) ? b : a); };
let np = 0; for (const [n, r] of Object.entries(R)) r.p.forEach(([x, y, h, a], i) => { np++; if (a === 'ascensor') return; const t = alto(x, y, h); if (Math.abs(t - h) > 0.6) no(`${n} punto ${i} (${x}, ${y}) a ${h} m: lo más cercano está a ${t.toFixed(1)}`); }); console.log(`${np} puntos de ruta revisados`);
// 4b. pasos entre zonas: pendiente que se pueda andar (menos de 40°) y sin roca que los tape
for (const [n, [a, q]] of Object.entries(require('./region.js').PASOS)) { const L = Math.hypot(q[0] - a[0], q[1] - a[1]), g = Math.atan(Math.abs(q[2] - a[2]) / L) * 180 / Math.PI; let tapa = 0; for (let t = 0; t <= 1; t += 0.05) tapa = Math.max(tapa, T(a[0] + (q[0] - a[0]) * t, a[1] + (q[1] - a[1]) * t) - (a[2] + (q[2] - a[2]) * t)); console.log(`${n}: de ${a[2].toFixed(1)} a ${q[2].toFixed(1)} m, ${g.toFixed(0)}°, roca por encima ${tapa.toFixed(1)} m`); if (g > 40 || tapa > 1) no('paso no andable'); }
// 5. casas que se pisan
const cs = P.filter(p => p.z === 'ciudad' && p.k === 'b' && p.w > 7 && p.d > 7 && p.t > 2); for (let i = 0; i < cs.length; i++) for (let j = i + 1; j < cs.length; j++) { const a = cs[i], b = cs[j]; if (a.x === b.x && a.n === b.n) continue; let hit = false; for (let u = -0.5; u <= 0.5; u += 0.1) for (let v = -0.5; v <= 0.5; v += 0.1) { const x = a.x + u * a.w * Math.cos(a.r) + v * a.d * Math.sin(a.r), n = a.n - u * a.w * Math.sin(a.r) + v * a.d * Math.cos(a.r), dx = x - b.x, dn = n - b.n; if (Math.abs(dx * Math.cos(b.r) - dn * Math.sin(b.r)) < b.w / 2 && Math.abs(dx * Math.sin(b.r) + dn * Math.cos(b.r)) < b.d / 2) hit = true; } if (hit) no(`edificios que se pisan: ${a.x},${a.n} y ${b.x},${b.n}`); }
console.log(bad ? `FALLO: ${bad}` : 'CORRECTO'); process.exit(bad ? 1 : 0);
