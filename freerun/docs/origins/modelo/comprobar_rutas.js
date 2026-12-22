// Comprueba las rutas del diseño contra los límites medidos del atleta. Uso: node comprobar_rutas.js
const { R } = require('./region.js'); let bad = 0;
for (const [n, r] of Object.entries(R)) {
  let len = 0, acts = {}, sal = 0;
  for (let i = 1; i < r.p.length; i++) {
    const a = r.p[i - 1], b = r.p[i], d = Math.hypot(b[0] - a[0], b[1] - a[1]), h = b[2] - a[2], act = b[3], gap = b[5] || d; let e = '';
    len += Math.hypot(d, h); acts[act] = (acts[act] || 0) + 1; if (act !== 'andar') sal++;
    if (act === 'salto') { const m = h >= 0.61 ? 0 : 3.2 + Math.max(0, -h) * 0.8; if (gap > m && !b[6]) e = `hueco ${gap.toFixed(1)} m`; if (b[6] && h > 2.8) e = 'alto'; }
    if (act === 'poste') { const g = d - 1; if (g > 3 || h > 0.6) e = `poste ${d.toFixed(1)} / ${h.toFixed(1)}`; }
    if (act === 'trepar' && (h < 0.3 || h > 2.8)) e = `trepar ${h.toFixed(1)} m`;
    if (act === 'pared' && (gap > 8 || h > 1.9)) e = `pared ${gap.toFixed(1)} m`;
    if (act === 'vault' && (h < 0.3 || h > 1.35)) e = `vault ${h}`;
    if (act === 'lateral' && (Math.abs(h) > 0.1 || d > 6.2)) e = `lateral ${d.toFixed(1)}`;
    if (act === 'barra' && gap > 3.2) e = `barra ${gap}`;
    if (act === 'viga' && Math.abs(h) / d > 0.55) e = `pendiente`;
    if (act === 'andar' && Math.abs(h) > 1.5) e = `desnivel ${h.toFixed(1)} m`;
    if (act === 'bajar' && -h > 7.2) e = `caida ${-h}`;
    if (e) { bad++; console.log(`  ! ${n} paso ${i}: ${e}`); }
  }
  let run = 0, mx = 0; for (const q of r.p) { run = q[3] === 'trepar' ? run + 1 : 0; mx = Math.max(mx, run); }
  if (mx > 4 && n !== 'Tejados a la torre') { bad++; console.log(`  ! ${n}: ${mx} trepadas seguidas`); }
  console.log(`${n}: ${len.toFixed(0)} m, ${sal} acciones ${JSON.stringify(acts)}`);
}
console.log(bad ? `FALLO: ${bad}` : 'CORRECTO'); process.exit(bad ? 1 : 0);
