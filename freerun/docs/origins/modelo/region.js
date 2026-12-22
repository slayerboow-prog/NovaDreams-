// RUINAS OLVIDADAS v3 · geografía de la imagen de referencia (metros). x = este, n = norte, h = altura sobre la explanada del Templo.
// Lo usan el visor, comprobar_maqueta.js, comprobar_elementos.js y el documento de niveles.
(function (root) {
  const P = [], C = { sand: '#dcc190', stone: '#e6d3a6', gold: '#e8b62a', red: '#b5562f', teja: '#c4623a', adobe: '#d8bd8c', white: '#efe3c8', rock: '#a4634a', rock2: '#7a4a38', wood: '#8a5c34', dark: '#4a3527', bronze: '#a8763a', blue: '#4fb6e8', cloth: '#a92f28' };
  const b = (z, x, n, h, w, d, t, c, r, o) => P.push(Object.assign({ z, k: 'b', x, n, h, w, d, t, c: C[c] || c, r: r || 0 }, o));
  const c = (z, x, n, h, r, t, col, r2) => P.push({ z, k: 'c', x, n, h, r, t, c: C[col] || col, r2: r2 === undefined ? r : r2 });
  const tube = (z, pts, r, col) => P.push({ z, k: 't', pts, r, c: C[col] || col });
  const plank = (z, a, q, w, e, col) => P.push({ z, k: 'v', a, q, w, e, c: C[col] || col });
  const roof = (z, x, n, h, w, d, t, col, r) => P.push({ z, k: 'r', x, n, h, w, d, t, c: C[col] || col, r: r || 0 });   // tejado a cuatro aguas
  // vano de arco de medio punto: alturas del tablero en a y q, base g, ancho w, grueso del pilar pil
  const arco = (z, a, q, g, w, pil, col) => P.push({ z, k: 'a', a, q, g, w, pil, c: C[col] || col });
  const E = 'ext', F = 'foro', CI = 'ciudad', AC = 'acant', CA = 'casc', SU = 'cam', SA = 'sant', TE = 'cuerpo';

  // ================= PLANO
  const PL = {
    isla: [[-166, 8], [-160, 52], [-122, 92], [-72, 122], [-32, 146], [30, 150], [82, 150], [124, 146], [158, 112], [170, 52], [166, -10], [150, -72], [112, -114], [60, -134], [0, -140], [-60, -136], [-112, -118], [-150, -72]],
    acant: [[132, -76], [152, -72], [172, -12], [176, 52], [162, 112], [134, 100], [130, 40], [131, -20]],
    puntos: { 'Puerta del Origen': [-146, 38], 'Campamento de Bruno': [-128, 26], 'Colosos': [-54, 54], 'Anfiteatro': [-78, 26], 'Puente roto': [-28, 0], 'Foro': [0, 0], 'Mercado': [80, -6], 'Torre del Vigía': [116, 6], 'Cumbre del Viento': [148, 62], 'Lago de las cascadas': [-84, -99], 'Templo': [0, 90], 'Santuario': [112, 112] },
    calles: [[5.5, [[36, 0], [52, -2], [66, -7], [80, -7], [96, -2], [108, -2]]], [4.5, [[80, -7], [76, -24], [66, -40], [62, -56], [58, -76], [44, -96]]], [4, [[80, -7], [76, 12], [66, 30], [56, 46], [44, 50]]],
      [3, [[108, -2], [112, -20], [106, -40], [96, -56], [92, -78]]], [3, [[52, -2], [50, -22], [48, -40], [62, -56]]], [3, [[96, -2], [100, 18], [110, 34], [122, 42]]], [3, [[66, -40], [84, -44], [106, -40]]], [3, [[76, 12], [100, 18]]], [3, [[62, -56], [96, -56]]]],
    vias: [[7, [[-146, 38], [-122, 40], [-90, 46], [-60, 52], [-30, 48], [0, 47]]], [5, [[-90, 46], [-60, 24], [-44, 4], [-34, 0]]], [6, [[0, -34], [2, -50], [10, -72], [30, -92], [44, -96]]]],
    plazas: [[0, 48, 14], [80, -7, 11], [44, -98, 14], [-128, 34, 11], [-90, 48, 12], [118, 6, 8]]
  };
  const smooth = (ps, close, m = 8) => { const N = ps.length, o = []; for (let i = 0; i < (close ? N : N - 1); i++) { const p = j => close ? ps[(j + N) % N] : ps[Math.max(0, Math.min(N - 1, j))], a = p(i - 1), q = p(i), r = p(i + 1), s = p(i + 2); for (let k = 0; k < m; k++) { const t = k / m, f = (u, v, w, z) => 0.5 * (2 * v + (w - u) * t + (2 * u - 5 * v + 4 * w - z) * t * t + (3 * v - u - 3 * w + z) * t * t * t); o.push(q.map((_, d) => f(a[d], q[d], r[d], s[d]))); } } if (!close) o.push(ps[N - 1]); return o; };
  const seg = (x, n, a, q) => { const dx = q[0] - a[0], dn = q[1] - a[1], t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (n - a[1]) * dn) / (dx * dx + dn * dn || 1))); return [Math.hypot(x - a[0] - dx * t, n - a[1] - dn * t), t]; };
  const lin = (x, n, l) => { let d = 1e9; for (let i = 1; i < l.length; i++) d = Math.min(d, seg(x, n, l[i - 1], l[i])[0]); return d; };
  const inD = (pl, x, n) => { let d = 1e9, s = -1; for (let i = 0, j = pl.length - 1; i < pl.length; j = i++) { const a = pl[i], q = pl[j]; d = Math.min(d, seg(x, n, a, q)[0]); if (a[1] > n !== q[1] > n && x < (q[0] - a[0]) * (n - a[1]) / (q[1] - a[1]) + a[0]) s = -s; } return d * s; };
  const ss = (a, z, v) => { v = Math.max(0, Math.min(1, (v - a) / (z - a))); return v * v * (3 - 2 * v); }, mix = (a, z, t) => a + (z - a) * t;
  const hs = (a, z) => { const s = Math.sin(a * 127.1 + z * 311.7) * 43758.5453; return s - Math.floor(s); };
  const nz = (x, z) => { const i = Math.floor(x), j = Math.floor(z), u = ss(0, 1, x - i), v = ss(0, 1, z - j); return mix(mix(hs(i, j), hs(i + 1, j), u), mix(hs(i, j + 1), hs(i + 1, j + 1), u), v) * 2 - 1; };
  const G = { isla: smooth(PL.isla, 1), acant: smooth(PL.acant, 1) };

  // ================= AGUA: tramos a nivel (ancho medio a, lámina l) unidos por saltos
  const LG = { x: -84, n: -100, a: 36, d: 15, l: -25 };                              // lago
  const RIOS = [
    { p: [[-25, -20], [-38, -30], [-50, -37.6]], a: 4.6, l: -7 }, { p: [[-50, -38.6], [-60, -50], [-66, -61.6]], a: 5.4, l: -13 }, { p: [[-66, -62.6], [-70, -72], [-73, -81.6]], a: 6.4, l: -19 },
    { p: [[-120, 7], [-119, -14], [-114, -37.6]], a: 4.2, l: -7 }, { p: [[-114, -38.6], [-112, -50], [-106, -61.6]], a: 5, l: -13 }, { p: [[-106, -62.6], [-103, -72], [-99, -81.6]], a: 5.6, l: -19 },
    { p: [[10, -28], [18, -40], [24, -51]], a: 4, l: -7 }, { p: [[24.5, -53.5], [30, -61]], a: 4.4, l: -10 }, { p: [[31, -64.5], [48, -82], [70, -94], [96, -99]], a: 4.4, l: -13.4 },
    { p: [[-34, 43], [-28, 30], [-20, 24]], a: 3.6, l: -7 }];
  const SALTOS = [[-50, -38, 4.6, -7, -13, 0.6], [-66, -62, 5.4, -13, -19, 0.35], [-73, -82, 6.4, -19, -25, 0.2], [-120, 8, 4, -0.6, -7, 0], [-114, -38, 4.2, -7, -13, 0.1], [-106, -62, 5, -13, -19, 0.2], [-99, -82, 5.6, -19, -25, 0.3], [24.2, -52.4, 4, -7, -10, 0.4], [30.5, -63, 4.4, -10, -13.4, 0.5], [-34.2, 44.2, 3.4, -0.4, -7, -0.4]];
  const POZAS = [[-60, -49, 9, -13], [-112, -50, 8, -13], [-70, -72, 9, -19], [-119, -10, 8, -7], [98, -99, 13, -13.4]];
  const bordes = [16, -20, -52], onda = x => 4 * Math.sin(x / 17) + 2 * Math.sin(x / 7);
  // pasos tallados en la roca o en los muros: [de, a], con su altura
  const PASOS = { 'Escalinata del Templo': [[0, 35, -4], [0, 45, 0], 15], 'Escalinata sur del Foro': [[4, -46, -4], [8, -72, -12], 5], 'Cuesta de Bruno al anfiteatro bajo': [[-92, 14, 0], [-92, -3, -6], 4], 'Senda de las terrazas, alta': [[-82, -30, -6], [-82, -47, -12], 3], 'Senda de las terrazas, media': [[-88, -55, -12], [-88, -71, -18], 3], 'Bajada al lago': [[-54, -76, -18], [-49, -92, -23.5], 3],
    'Calle Mayor, tramo alto': [[66, 28, 0], [76, 11, -4], 4], 'Cuesta del Mercado': [[78, -13, -4], [72, -31, -8], 4.4], 'Cuesta del Sur': [[63, -45, -8], [61, -64, -12], 4.4], 'Escalera del Vigía': [[122, 8, -4], [137, 28, 13.6], 2.6], 'Rampa del Barranco': [[124, -36, -8], [136, -52, 3.8], 2.6], 'Subida al Viento': [[142, 26, 14], [144, 45, 24], 2.6], 'Escalera del Santuario': [[70, 82, 0], [101, 107, 30], 5] };
  const nivelO = (x, n) => { const w = nz(x / 9, n / 9) * 2; return n + w > 8 ? 0 : n + w * 0.3 > -38 ? -6 : n + w * 0.3 > -62 ? -12 : n + w * 0.3 > -82 ? -18 : -23.5; };
  const nivelE = (x, n) => { const m = n - onda(x); return m > 16 ? 0 : m > -20 ? -4 : m > -52 ? -8 : -12; };
  const esc = (v, l, w) => l.reduce((h, [y, a, z]) => h + (z - a) * (1 - ss(y - w, y + w, v)), 0);

  function T(x, n) {
    const di = inD(G.isla, x, n); if (di < -12) return -46;
    const w1 = nz(x / 13, n / 13), w2 = nz(x / 5 + 9, n / 5), r0 = Math.hypot(x, n);
    // oeste: ruinas y terrazas de las cascadas; este: Foro y ciudad en bancales
    const nw = n + w2 * 1.1, O = esc(nw, [[8, 0, -6], [-38, -6, -12], [-62, -12, -18], [-82, -18, -23.5]], 0.9), m = n - onda(x), Es = esc(m, [[16, 0, -4], [-20, -4, -8], [-52, -8, -12]], 0.8);
    let h = mix(O, Es, ss(-1, 1, x + 43 + w2 * 0.8 - (n < -44 ? 5 * Math.abs(Math.sin((n + 44) / 12)) : 0)));
    const calma = Math.max(1 - ss(40, 46, r0), (1 - ss(60, 70, Math.abs(x))) * ss(38, 44, n), (1 - ss(120, 126, x)) * ss(38, 44, x) * ss(-94, -84, n), 1 - ss(16, 22, Math.hypot(x + 78, n - 26)));
    h += w1 * 0.7 * (1 - calma);
    // acantilados: tres cumbres
    const dA = inD(G.acant, x, n) + w2 * 0.8; if (dA > -2) h = mix(h, 4 + esc(-(n + w2), [[12, 0, 10], [-34, 10, 20]], 0.9), ss(-0.8, 1.2, dA));
    // peñón del Santuario
    const rS = Math.hypot(x - 112, n - 112) - w2 * 1.4 - w1 * 1.6; if (rS < 36) h = mix(h, Math.max(h, 30), 0.34 * (1 - ss(31, 33.5, rS)) + 0.33 * (1 - ss(26.5, 28.5, rS)) + 0.33 * (1 - ss(22, 24, rS)));
    // Foro: isla redonda, foso y orilla
    if (r0 < 41) { h = mix(h, -4, 1 - ss(38, 40, r0)); if (r0 > 19) h = mix(h, -10, ss(20, 21, r0) * (1 - ss(32.5, 34.5, r0))); }
    for (const q of RIOS) { const d = lin(x, n, q.p); if (d < q.a + 3) h = Math.min(h, mix(q.l - 2.4, h, ss(q.a - 0.6, q.a + 2, d + w2 * 0.4))); }
    for (const [px, pn, pr, l] of POZAS) { const d = Math.hypot(x - px, n - pn) + w2 * 0.8; if (d < pr + 2) h = Math.min(h, mix(l - 2.8, h, ss(pr - 1, pr + 1.6, d))); }
    { const d = (Math.hypot((x - LG.x) / LG.a, (n - LG.n) / LG.d) - 1) * LG.d + w2 * 0.8; if (d < 3) h = Math.min(h, mix(-30, h, ss(-3, 2.2, d))); }
    for (const k in PASOS) { const [a, z, w] = PASOS[k], [d, t] = seg(x, n, a, z); if (d < w / 2 + 2) { const y = mix(a[2], z[2], t) - 0.3; h = mix(y, h, ss(w / 2 + 0.3, w / 2 + 2, d)); } }
    // canto de la isla: roca cortada; al sur, la Cornisa del Vacío a -20
    const q = di + w2 * 0.8 * ss(4, 12, Math.abs(x)), cor = ss(-56, -66, n), rep = mix(-46, -20, cor);
    if (q < 0.6) h = q > -2.2 ? mix(Math.min(h, rep), h, ss(-1.4, 0.6, q)) : mix(-46, Math.min(h, rep), ss(-6.6, -5, q) * cor);
    return h;
  }
  const llano = (x, n, w) => { let a = 1e9, z = -1e9; for (const u of [-1, 0, 1]) for (const v of [-1, 0, 1]) { const t = T(x + u * w, n + v * w); a = Math.min(a, t); z = Math.max(z, t); } return [a, z]; };

  // arcada: tablero sobre pilares con arcos
  const arcada = (z, pts, w, col = 'stone', paso = 7) => { for (let i = 1; i < pts.length; i++) { const a = pts[i - 1], q = pts[i], L = Math.hypot(q[0] - a[0], q[1] - a[1]), k = Math.max(1, Math.round(L / paso)), pt = t => [mix(a[0], q[0], t), mix(a[1], q[1], t), mix(a[2], q[2], t)]; plank(z, a, q, w, 0.5, col);
      for (let j = 0; j < k; j++) { const u = pt(j / k), v = pt((j + 1) / k), g = Math.min(T(u[0], u[1]), T(v[0], v[1]), T((u[0] + v[0]) / 2, (u[1] + v[1]) / 2)) - 0.5; arco(z, [u[0], u[1], u[2] - 0.45], [v[0], v[1], v[2] - 0.45], g, w * 0.84, Math.min(0.9, L / k * 0.16), 'adobe'); } } };

  // ================= 1 · RUINAS EXTERIORES (explanada a 0)
  [-5.4, 5.4].forEach(d => { b(E, -146, 38 + d, -0.6, 5, 4.2, 2, 'adobe'); b(E, -146, 38 + d, 1.4, 4.2, 3.4, 9, 'stone'); b(E, -146, 38 + d, 10.4, 5, 4.2, 0.7, 'white'); roof(E, -146, 38 + d, 11.1, 4.2, 3.4, 2.2, 'teja'); }); arco(E, [-146, 33.4, 9], [-146, 42.6, 9], -0.5, 3, 0.7, 'stone'); b(E, -146, 38, 9, 3.6, 7.4, 0.6, 'white');                    // Puerta del Origen
  [-2.8, 2.8].forEach(u => [-1.9, 1.9].forEach(v => b(E, -128 + u, 23 + v, -0.5, 0.22, 0.22, 2.9, 'wood'))); roof(E, -128, 23, 2.3, 6.8, 5, 1.7, 'cloth'); b(E, -128, 21.2, -0.4, 5.4, 0.12, 2.8, 'cloth'); b(E, -129.6, 23.4, -0.3, 1.9, 0.9, 0.9, 'wood'); [0, 1, 2].forEach(i => b(E, -124 + i * 0.4, 25.6 + i * 0.2, -0.3 + i * 0.7, 2.2 - i * 0.6, 1.1, 0.7, 'stone'));   // toldo, mesa y sillares del arco de Bruno
   b(E, -123, 21, -0.5, 1.2, 1.2, 1.7, 'wood');
  // Patio de los Muros Caídos 34 × 28: laberinto de ruinas en tres alturas
  { const mu = [[-16, 0, 1, 28, 3], [16, 0, 1, 28, 3], [0, 13.5, 33, 1, 3], [-9, -13.5, 14, 1, 3], [10, -13.5, 13, 1, 3], [-10, 4, 1, 14, 2.4], [-4, -4, 1, 14, 3], [-7, -4, 6, 1, 2.4], [2, 6, 12, 1, 5], [2, -2, 1, 10, 3], [8, -4, 1, 14, 2.4], [5, -9, 6, 1, 3], [12, 3, 8, 1, 5]]; mu.forEach(([x, n, w, d, t], i) => { const X = -104 + x, N = 72 + n, l = w > d; b(E, X, N, -0.5, w, d, t + 0.5, 'stone'); b(E, X, N, -0.5, w + 0.5, d + 0.5, 0.9, 'adobe'); if (t < 5) { b(E, X, N, t, l ? w : w + 0.4, l ? d + 0.4 : d, 0.25, 'white'); const e = (l ? w : d) * 0.5 - 1.4, k = i % 2 ? 1 : -1; b(E, X + (l ? e * k : 0), N + (l ? 0 : e * k), t + 0.25, l ? 2.6 : 1, l ? 1 : 2.6, 0.9, 'stone'); } }); [[-15.6, 13], [15.6, 13], [-15.6, -13], [15.6, -13]].forEach(([x, n]) => { b(E, -104 + x, 72 + n, -0.6, 3, 3, 5.2, 'stone'); b(E, -104 + x, 72 + n, 4.6, 3.6, 3.6, 0.5, 'white'); }); [[-5.8, 74], [-106 + 104, 74], [8.7, 74.6]].forEach(([x, n]) => c(E, -104 + x, n, -0.4, 0.45, 4.8, 'white', 0.38)); b(E, -102, 76, 4.4, 8, 5, 0.6, 'adobe'); b(E, -93, 76, 4.4, 5, 3, 0.6, 'adobe'); }
  // Campo de Pilares: apoyos cada 2,6–3 m
  const PIL = []; for (let i = 0; i < 14; i++) { const x = -146 + i * 2.7, n = 60 + 3.4 * Math.sin(i * 0.9) - i * 0.5, t = 1.2 + (i % 5) * 0.5; if (i < 11) { PIL.push([x, n, t]); c(E, x, n, -0.5, 0.7, t + 0.5, i % 4 ? 'stone' : 'gold'); } }
  // colosos: guardianes encapuchados de 18 m con lanza, uno a cada lado de la vía
  [[-62, 66, 2.5], [-46, 40, -0.55]].forEach(([x, n, r]) => { const R = (u, v) => [x + u * Math.cos(r) + v * Math.sin(r), n - u * Math.sin(r) + v * Math.cos(r)], pc = (u, v, y, w, d, t, k) => { const e = R(u, v); b(E, e[0], e[1], y, w, d, t, k, r); }, cc = (u, v, y, a, t, k, z) => { const e = R(u, v); c(E, e[0], e[1], y, a, t, k, z); }, br = (p, q, w, k) => plank(E, [...R(p[0], p[1]), p[2]], [...R(q[0], q[1]), q[2]], w, w, k);
    b(E, x, n, -0.6, 9, 9, 3.6, 'stone', r); b(E, x, n, 2.6, 9.4, 9.4, 0.4, 'white', r); b(E, x, n, 3, 7, 7, 1, 'adobe', r);
    cc(0, 0, 4, 2.7, 9.4, 'stone', 1.9); cc(0, 0, 13.2, 2.3, 2, 'stone', 1.3); cc(0, 0, 15, 1.35, 1.7, 'adobe', 1.15); cc(0, 0, 16.7, 1.15, 1.4, 'adobe', 0.15); pc(0, 1.02, 15.3, 1.2, 0.6, 1.3, 'dark'); cc(0, 0, 4, 3, 0.7, 'adobe', 2.85);
    for (const u of [-1.5, -0.5, 0.5, 1.5]) br([u, 2.75, 4.4], [u * 0.55, 1.95, 13.2], 0.32, 'adobe'); for (const u of [-1, 1]) pc(u, 2.7, 4, 1.1, 1.6, 0.7, 'adobe');
    br([2, 0, 14.6], [2.7, 1.5, 11.6], 1, 'stone'); br([2.7, 1.5, 11.7], [2.95, 2.9, 11.4], 0.8, 'adobe'); br([-2, 0, 14.6], [-2.4, 1.3, 11.8], 1, 'stone'); br([-2.4, 1.3, 11.8], [-0.6, 2.5, 11.2], 0.8, 'adobe');
    cc(3, 3, 3.9, 0.2, 14.4, 'bronze'); cc(3, 3, 18.3, 0.5, 1.9, 'gold', 0.05); });
  for (let i = 0; i < 5; i++) for (let s = 0; s < 11; s++) { const a = -Math.PI / 2 + (s + 0.5) * Math.PI / 11, r = 7.8 + i * 1.6; b(E, -78 + r * Math.sin(a), 26 + r * Math.cos(a), -0.5, 2 * r * Math.tan(Math.PI / 22) + 0.1, 1.6, 0.5 + 0.8 * (i + 1), i % 2 ? 'stone' : 'adobe', a); } c(E, -78, 26, -0.4, 6.6, 0.55, 'stone');
  [[-112, 30, 6], [-104, 24, 2.4], [-116, 48, 7], [-74, 52, 6.4], [-74, 40, 3]].forEach(([x, n, t]) => { b(E, x, n, -0.5, 3, 3, t + 0.5, 'adobe'); b(E, x, n, t, 3.6, 3.6, 0.5, 'stone'); });
  // acueducto que alimenta la cascada del oeste
  arcada(E, [[-140, 78, 6], [-128, 60, 6]], 2.6); 

  // ================= 2 · FORO: isla de 40 m de diámetro con foso
  c(F, 0, 0, -4.4, 20, 0.6, 'stone'); c(F, 0, 0, -3.85, 15, 0.1, 'red'); c(F, 0, 0, -3.8, 14, 0.12, 'stone'); c(F, 0, 0, -4, 6.5, 1.1, 'adobe'); c(F, 0, 0, -3, 3.4, 3, 'stone', 2.8); c(F, 0, 0, 0, 2.2, 15, 'stone', 1.7); c(F, 0, 0, 15, 2.6, 0.8, 'gold'); c(F, 0, 0, 15.8, 1.6, 3, 'stone', 0.4); c(F, 0, 0, -3, 5.8, 0.15, 'dark'); [0.4, 2.5, 4.6].forEach(a => plank(F, [6.4 * Math.sin(a), 6.4 * Math.cos(a), -3.6], [19.4 * Math.sin(a), 19.4 * Math.cos(a), -3.6], 1, 0.2, 'bronze'));   // fuente seca y sus tres canales
         // obelisco hueco, 19 m sobre la plaza
  // tres pórticos a la salida de los puentes, el Círculo de cuatro columnas al norte y los 16 obeliscos al suroeste
  [0, 1, 2, 3].forEach(k => { const a = k * Math.PI / 2, q = u => [18 * Math.sin(a) + u * Math.cos(a), 18 * Math.cos(a) - u * Math.sin(a)]; [-3.6, 3.6].forEach(u => { const e = q(u); b(F, e[0], e[1], -4, 1.8, 1.8, 0.7, 'adobe', a); c(F, e[0], e[1], -3.4, 0.62, 5.4, 'white', 0.52); b(F, e[0], e[1], 2, 1.6, 1.6, 0.4, 'white', a); }); if (k !== 3) { const e = q(0); b(F, e[0], e[1], 2.4, 9, 1.4, 0.9, 'stone', a); } });
  [[-4, 11], [4, 11], [-4, 14.6], [4, 14.6]].forEach(([x, n]) => { b(F, x, n, -4, 1.5, 1.5, 0.6, 'bronze'); c(F, x, n, -3.4, 0.6, 3.4, 'gold', 0.52); });
  const OB = []; for (let i = 0; i < 16; i++) { const r = i % 2 ? 16.9 : 14.7, a = 3.5 + i * 0.0985, t = [1.2, 1.6, 2.1, 2.5, 2.1, 1.7][i % 6]; OB.push([r * Math.sin(a), r * Math.cos(a), t - 3.8]); c(F, OB[i][0], OB[i][1], -4.3, 0.6, t + 0.5, 'stone', 0.45); }
  [[1, 0], [0, 1], [0, -1]].forEach(([u, v]) => arcada(F, [[u * 19, v * 19, -3.9], [u * 37, v * 37, -3.9]], 5, 'stone', 6));
  // el puente que cae: cuatro losas sobre pilares agrietados; las dos del centro, ya vencidas
  [-33.2, -29.5, -25.8, -22.1].forEach((x, i) => { const y = [0, -0.35, -0.5, 0][i]; b(F, x, 0, -4.9 + y, 2.6, 5, 1, 'stone'); b(F, x, 0, -5.4 + y, 2, 4.4, 0.6, 'adobe'); b(F, x, 0, -10.6, 1.4, 3.4, 5.4 + y, 'adobe'); b(F, x, 0, -10.6, 2.2, 4.4, 1.6, 'stone'); if (i % 3 === 0) b(F, x, i ? 2.3 : -2.3, -3.9, 2.6, 0.4, 0.9, 'stone'); }); [-36, -19.4].forEach((x, i) => [-2.9, 2.9].forEach(n => b(F, x, n, -5, 1.4, 1, i ? 2.4 : 3.2, 'adobe')));
  [[27, 27], [-27, 27], [27, -27], [-30, -13]].forEach(([x, n]) => { const g = T(x, n) - 0.5; b(F, x, n, g, 4, 4, 2 - g, 'adobe'); b(F, x, n, 2, 4.8, 4.8, 0.6, 'stone'); roof(F, x, n, 2.6, 4, 4, 2.4, 'teja'); });   // torrecillas del foso

  // ================= 3 · CIUDAD ANTIGUA: casas apoyadas en las calles y los bancales
  let sem = 7; const rnd = () => (sem = (sem * 16807) % 2147483647) / 2147483647;
  // dos casas giradas dejan al menos m metros de callejón (ejes separadores)
  const separadas = (a, z, m) => { for (const q of [a, z]) for (const [ux, un] of [[Math.cos(q.r), -Math.sin(q.r)], [Math.sin(q.r), Math.cos(q.r)]]) { const e = o => (Math.abs(ux * Math.cos(o.r) - un * Math.sin(o.r)) * o.w + Math.abs(ux * Math.sin(o.r) + un * Math.cos(o.r)) * o.d) / 2; if (Math.abs((a.x - z.x) * ux + (a.n - z.n) * un) > e(a) + e(z) + m) return true; } return false; };
  const CASAS = [], ciudad = [[46, 40], [70, 42], [122, 44], [127, 10], [127, -60], [112, -92], [60, -92], [47, -52]];
  const TX = 116, TN = 6;
  for (let i = 0; i < 90000 && CASAS.length < 64; i++) {
    const x = 44 + rnd() * 86, n = -92 + rnd() * 134, gr = CASAS.length < 9, w = (gr ? 8 : 4.8) + rnd() * (gr ? 3 : 2.8), d = (gr ? 7.6 : 4.8) + rnd() * (gr ? 3 : 2.8), R = Math.hypot(w, d) / 2, pis = rnd(), col = rnd(), jit = (rnd() - 0.5) * 0.24, tj = rnd();
    if (inD(ciudad, x, n) < Math.min(w, d) / 2) continue; if (Math.hypot(x - TX, n - TN) < 8.5 + R * 0.8 || Math.hypot(x - 80, n + 7) < 9 + Math.min(w, d) / 2) continue;
    let best = 1e9, an = 0, sob = false; PL.calles.forEach(([an2, l]) => { for (let k = 1; k < l.length; k++) { const s = seg(x, n, l[k - 1], l[k])[0]; if (s < an2 / 2 + Math.min(w, d) / 2 + 0.5) sob = true; if (s < best) { best = s; an = Math.atan2(l[k][0] - l[k - 1][0], l[k][1] - l[k - 1][1]); } } }); if (sob) continue;
    if (Object.values(PASOS).some(([a, z, an2]) => seg(x, n, a, z)[0] < an2 / 2 + R * 0.85) || RIOS.some(q => lin(x, n, q.p) < q.a + R + 1) || POZAS.some(q => Math.hypot(x - q[0], n - q[1]) < q[2] + R + 1)) continue;
    const [lo, hi] = llano(x, n, Math.min(w, d) * 0.42); if (hi - lo > 1.2) continue;
    { const e = []; for (const u of [-0.5, 0, 0.5]) for (const v of [-0.5, 0, 0.5]) e.push(T(x + u * w * Math.cos(an + jit) + v * d * Math.sin(an + jit), n - u * w * Math.sin(an + jit) + v * d * Math.cos(an + jit))); if (Math.min(...e) < lo - 0.9 || Math.max(...e) > lo + 1.5) continue; }   // las cuatro esquinas, en firme
    if (CASAS.some(q => !separadas(q, { x, n, w, d, r: an + jit }, 1.5))) continue;
    CASAS.push({ x, n, w, d, r: an + jit, g: lo, t: pis < 0.34 ? 4 : pis < 0.8 ? 6.6 : 9.2, c: ['stone', 'adobe', 'white', 'sand'][Math.floor(col * 4)], teja: tj < 0.62 });
  }
  const cerca = (a, z) => { let m = [1e9]; const pt = (p, u, v) => [p.x + u * p.w / 2 * Math.cos(p.r) + v * p.d / 2 * Math.sin(p.r), p.n - u * p.w / 2 * Math.sin(p.r) + v * p.d / 2 * Math.cos(p.r)], B = []; for (let u = -0.8; u <= 0.81; u += 0.2) B.push([u, 1], [u, -1], [1, u], [-1, u]); for (const p of B) { const e = pt(a, ...p); for (const q of B) { const f = pt(z, ...q), d = Math.hypot(e[0] - f[0], e[1] - f[1]); if (d < m[0]) m = [d, e, f]; } } return m; };
  const salta = (d, h) => (h = -Math.abs(h), h > -0.6 ? d <= 3.1 : h > -2.8 ? d <= 2.3 : false), PASA = [];
  // alturas elegidas para que las pasarelas queden casi a nivel (18° como mucho) y ninguna atraviese otra casa
  const en = (o, x, n, m) => { const dx = x - o.x, dn = n - o.n, k = Math.cos(o.r), s = Math.sin(o.r); return Math.abs(dx * k - dn * s) < o.w / 2 + m && Math.abs(dx * s + dn * k) < o.d / 2 + m; }, PAR = [], tapa = p => p.tr.some(([k, t]) => CASAS[k].h + 1.4 > mix(CASAS[p.i].h, CASAS[p.j].h, t) - 0.4), DZ = p => Math.abs(CASAS[p.i].h - CASAS[p.j].h);
  CASAS.forEach(q => { q.h = q.g + q.t + 0.3; });
  CASAS.forEach((a, i) => CASAS.forEach((z, j) => { if (j <= i || Math.hypot(a.x - z.x, a.n - z.n) > 24) return; const q = cerca(a, z); if (q[0] > 12) return; const tr = []; CASAS.forEach((o, k) => { if (k !== i && k !== j) for (let t = 0; t <= 1; t += 0.1) if (en(o, mix(q[1][0], q[2][0], t), mix(q[1][1], q[2][1], t), 1.2)) { tr.push([k, t]); break; } }); PAR.push({ i, j, q, d: q[0], tr }); }));
  const vale = p => salta(p.d, DZ(p)) ? 0 : p.d > 1.2 && DZ(p) / p.d < 0.325 && !tapa(p) ? 1 : 2, grupos = () => { const g = CASAS.map((_, i) => i), z = i => g[i] === i ? i : (g[i] = z(g[i])); let n = CASAS.length; PAR.forEach(p => { if (vale(p) < 2) { const a = z(p.i), b2 = z(p.j); if (a !== b2) { g[a] = b2; n--; } } }); return n; };
  { let m = grupos(); for (let v = 0; v < 4 && m > 1; v++) CASAS.forEach(q => { const t0 = q.t; let mt = t0; [4, 6.6, 9.2, 5.3].forEach(t => { q.t = t; q.h = q.g + t + 0.3; const n = grupos(); if (n < m) { m = n; mt = t; } }); q.t = mt; q.h = q.g + mt + 0.3; }); }
  CASAS.forEach((q, i) => { const h = q.g + q.t, R2 = (u, v) => [q.x + u * Math.cos(q.r) + v * Math.sin(q.r), q.n - u * Math.sin(q.r) + v * Math.cos(q.r)], pc = (u, v, y, w, d, t, k) => { const e = R2(u, v); b(CI, e[0], e[1], y, w, d, t, k, q.r); };
    b(CI, q.x, q.n, q.g - 1, q.w, q.d, q.t + 1, q.c, q.r); pc(0, 0, q.g - 1, q.w + 0.4, q.d + 0.4, 1.7, 'adobe'); pc(0, 0, h, q.w + 0.9, q.d + 0.9, 0.3, 'white'); if (q.t > 6) pc(0, 0, q.g + 3.3, q.w + 0.2, q.d + 0.2, 0.25, 'adobe');
    // teja: cubierta a cuatro aguas con un paso llano de casi un metro alrededor; terraza: pretil bajo y caseta de la escalera
    if (q.teja) roof(CI, q.x, q.n, h + 0.3, q.w - 1, q.d - 1, 1.3, 'teja', q.r); else { const e = R2(-q.w * 0.16, q.d * 0.12); pc(-q.w * 0.16, q.d * 0.12, h + 0.3, 2.2, 2.2, 2, q.c); roof(CI, e[0], e[1], h + 2.3, 2.8, 2.8, 0.9, 'teja', q.r); }
    pc(q.w * 0.18, -q.d / 2, q.g + 0.7, 1.7, 0.36, 2.5, 'stone'); pc(q.w * 0.18, -q.d / 2, q.g + 0.7, 1.2, 0.5, 2.2, 'dark'); pc(q.w * 0.18, -q.d / 2 - 0.5, q.g - 0.5, 1.9, 1, 1.2, 'stone');
    const v = (u, w, y, f) => { pc(u, w, y - 0.15, f ? 1.2 : 0.4, f ? 0.4 : 1.2, 0.15, 'white'); pc(u, w, y, f ? 0.8 : 0.24, f ? 0.24 : 0.8, 1.2, 'dark'); }; for (let y = 1.7; y + 1.6 < q.t; y += 2.6) for (const s of [-1, 1]) for (const u of [-0.28, 0.28]) { if (y > 3 || s > 0) v(u * q.w, q.d / 2 * s, q.g + y, 1); v(q.w / 2 * s, u * q.d, q.g + y, 0); }
    // balcón sobre ménsulas en una de cada cuatro casas altas
    if (q.t > 6 && i % 4 === 0) { pc(0, q.d / 2 + 0.6, q.g + 3.3, 2.8, 1.2, 0.25, 'wood'); [-1.1, 1.1].forEach(u => pc(u, q.d / 2 + 0.35, q.g + 2.7, 0.25, 0.7, 0.6, 'wood')); pc(0, q.d / 2 + 1.15, q.g + 3.55, 2.8, 0.1, 0.9, 'blue'); } });
  // pasarelas: unen los grupos de tejados que no quedan a un salto y se apoyan en las dos cornisas
  { const g = CASAS.map((_, i) => i), z = i => g[i] === i ? i : (g[i] = z(g[i])), cr = (p, q) => { const o = (a, b2, e) => Math.sign((b2[0] - a[0]) * (e[1] - a[1]) - (b2[1] - a[1]) * (e[0] - a[0])); return o(p[1], p[2], q[1]) !== o(p[1], p[2], q[2]) && o(q[1], q[2], p[1]) !== o(q[1], q[2], p[2]); }, ya = [];
    for (const vuelta of [0, 1]) PAR.map(p => [vale(p), p]).filter(p => p[0] < 2).sort((a, e) => a[0] - e[0] || a[1].d - e[1].d).forEach(([k, p]) => { const a = z(p.i), e = z(p.j); if (a === e || (k && !vuelta && ya.some(o => cr(o, p.q)))) return; g[a] = e; if (!k) return; PASA.push([p.i, p.j]); ya.push(p.q); const [d, u, v] = p.q, x = (v[0] - u[0]) / d * 0.35, n = (v[1] - u[1]) / d * 0.35, A = [u[0] - x, u[1] - n, CASAS[p.i].h + 0.3], B = [v[0] + x, v[1] + n, CASAS[p.j].h + 0.3]; plank(CI, A, B, 1.4, 0.3, 'wood'); }); }
  { const g = T(80, -7); c(CI, 80, -7, g - 0.3, 3, 1, 'adobe'); c(CI, 80, -7, g, 0.7, 3.4, 'stone'); [[72, -15, 0.3], [88, 1, 0.3], [89, -14, -0.4]].forEach(([x, n, r], i) => { const g2 = T(x, n); [-1.6, 1.6].forEach(u => b(CI, x + u, n, g2 - 0.4, 0.25, 0.25, 3, 'wood')); b(CI, x, n, g2 + 2.6, 4.4, 3.2, 0.18, i ? 'cloth' : 'blue'); }); }
  // Torre del Vigía: base de 10 m, cuerpo, campanario abierto y azotea con el Disco A a cielo abierto
  { const g = T(TX, TN); b(CI, TX, TN, g - 1, 11.4, 11.4, 2.4, 'stone'); b(CI, TX, TN, g + 1.4, 10, 10, 10.6, 'adobe'); for (const u of [-1, 1]) for (const v of [-1, 1]) b(CI, TX + u * 4.6, TN + v * 4.6, g + 1, 1.6, 1.6, 11, 'stone'); b(CI, TX, TN, g + 6.4, 10.3, 10.3, 0.4, 'white'); b(CI, TX, TN, g + 12, 11.4, 11.4, 0.6, 'white');
    b(CI, TX, TN, g + 12.6, 7.6, 7.6, 9, 'white'); b(CI, TX, TN, g + 21.6, 8.6, 8.6, 0.6, 'stone'); [[-3, -3], [3, -3], [-3, 3], [3, 3]].forEach(([u, v]) => b(CI, TX + u, TN + v, g + 22.2, 1.3, 1.3, 3.8, 'stone')); [[-1.4, 0], [1.4, 0], [0, 1.4], [0, -1.4]].forEach(([u, v]) => { c(CI, TX + u, TN + v, g + 24, 0.62, 1.1, 'gold', 0.3); c(CI, TX + u, TN + v, g + 25, 0.08, 1.1, 'bronze'); });
    b(CI, TX, TN, g + 26, 8.8, 8.8, 0.7, 'white'); for (const u of [-1, 0, 1]) for (const v of [-1, 0, 1]) if (u && v) b(CI, TX + u * 3.8, TN + v * 3.8, g + 26.7, 1.2, 1.2, 1.3, 'stone');
    b(CI, TX, TN - 5.05, g, 2.6, 0.4, 3.6, 'stone'); b(CI, TX, TN - 5.2, g, 1.8, 0.4, 3, 'dark'); [3, 7.8].forEach(y => [[-1, 0], [0, 1], [1, 0]].forEach(([u, v]) => b(CI, TX + u * 5, TN + v * 5, g + y, u ? 0.24 : 0.9, u ? 0.9 : 0.24, 1.8, 'dark'))); [14.6, 18.2].forEach(y => [[0, -1], [-1, 0], [0, 1], [1, 0]].forEach(([u, v]) => b(CI, TX + u * 3.8, TN + v * 3.8, g + y, u ? 0.24 : 0.9, u ? 0.9 : 0.24, 1.8, 'dark'))); }
  // acueducto alto: de los tejados al segundo cuerpo del Templo
  arcada(CI, [[60, 60, 9], [52, 72, 13], [44, 80, 16], [39, 84, 18]], 2.8); b(CI, 34.4, 84, 17.1, 9.4, 3, 0.9, 'stone');

  // ================= 4 · ACANTILADOS: repisas de la cara este, sobre el vacío
  const REP = [[-40, 1], [-32, 2.2], [-24, 3.4], [-16, 3.6], [-8, 5.8], [0, 8], [8, 10], [16, 12], [24, 13.4], [31, 13.6], [38, 16], [46, 18.4], [54, 20.8], [61, 23]];
  [138.2, 142].forEach(x => b(AC, x, -36, 3.6, 0.7, 15, 4.8, 'stone')); REP.forEach(([n, h]) => { let x = 178; while (T(x, n) < h && x > 130) x -= 0.4; b(AC, x + 0.4, n, h - 0.5, 4.4, 3.4, 0.5, 'stone'); });
  // montacargas del Vigía (norte) y grúa del Barranco (sur): castillete arriostrado, cabina, cuerda, contrapeso y pasarela a la roca
  [[124, -22, 11.8], [126, 24, 14.6]].forEach(([x, n, t], i) => { const g = T(x, n), H = g + t; [-1.4, 1.4].forEach(u => [-1.4, 1.4].forEach(v => b(AC, x + u, n + v, g - 0.5, 0.3, 0.3, t + 3.4, 'wood'))); for (let y = 0; y + 3 < t; y += 3.6) for (const v of [-1.4, 1.4]) { plank(AC, [x - 1.4, n + v, g + y], [x + 1.4, n + v, g + y + 3.4], 0.18, 0.18, 'wood'); b(AC, x, n + v, g + y + 3.4, 3, 0.2, 0.2, 'wood'); }
    b(AC, x, n, H + 2.8, 3.4, 3.4, 0.3, 'wood'); b(AC, x, n, g + 3, 2.3, 2.3, 0.3, 'bronze'); c(AC, x, n, g + 3.2, 0.07, H - g - 0.2, 'dark'); b(AC, x - 2, n, H + 2.4, 1.6, 0.3, 0.3, 'wood'); c(AC, x - 2.5, n, H - 4, 0.07, 6.5, 'dark'); c(AC, x - 2.5, n, H - 5, 0.5, 1.2, 'cloth');
    let e = x + 1.4; while (e < x + 16 && T(e, n) < H - 1.5) e += 0.3; plank(AC, [x - 1.2, n, H], [e + 0.8, n, Math.max(H, T(e + 0.8, n) + 0.3)], 2.2, 0.3, 'wood'); });
  b(AC, 146, -48, 3.6, 6, 6, 3.4, 'stone'); b(AC, 150, 8, 13.6, 6, 6, 4.4, 'stone'); roof(AC, 150, 8, 18, 6.6, 6.6, 2, 'teja'); { const g = T(134, 76); b(AC, 134, 76, g - 0.5, 7, 7, 9.5, 'stone'); b(AC, 133, 75, g + 9, 5, 5, 5, 'adobe'); b(AC, 135.6, 78, g + 9, 1, 1, 3, 'stone'); }

  // ================= 5 · CASCADAS
  [[-92, -26, 0.4], [-100, -46, -0.3], [-86, -66, 0.2]].forEach(([x, n, r]) => { const g = T(x, n); b(CA, x, n, g - 0.5, 9, 7, 1.4, 'stone', r); b(CA, x - 3, n + 2, g + 0.8, 2.4, 2.4, 2.2, 'adobe', r); });
  c(CA, -122, -96, T(-122, -96) - 0.6, 7, 1.6, 'stone'); c(CA, -122, -96, T(-122, -96) + 0.6, 4.6, 1.4, 'adobe');
  [[-92, -98], [-84, -102], [-77, -97], [-69, -101], [-62, -97], [-101, -103]].forEach(([x, n], i) => c(CA, x, n, -31, 1.7, i % 2 ? 6.6 : 7.2, 'rock', 1.3));                               // piedras del lago
  arcada(CA, [[-46, -46, -6.2], [-52, -53, -6.2], [-58, -60, -6.2]], 2.6, 'stone', 9);

  // ================= PASEO SUR y la Cornisa del Vacío
  arcada('ext2', [[44, -40, -4], [30, -46, -4], [14, -44, -4]], 3.4, 'stone', 6); [[8, -94], [-14, -86], [26, -104], [-24, -112]].forEach(([x, n], i) => { const g = T(x, n); b('ext2', x, n, g - 0.6, 6, 5, [4, 3, 3.6, 3][i], 'adobe', i * 0.4); });

  // ================= 6 · CÁMARAS: suelos entre -20 y -36, bajo el paseo sur, la ciudad y el Foro
  const SALAS = { 'Galería de los Nombres': [-20, 10, -118, -112, -20, 4], 'La Prensa': [14, 40, -117, -112, -26, 5], 'El Reloj de Arena': [44, 58, -121, -107, -30, 13], 'La Cisterna': [-8, 16, -100, -82, -28, 11], 'El Lago ciego': [26, 60, -100, -74, -36, 10], 'Laberinto inundado': [-42, -18, -104, -84, -33, 5], 'Laberinto de los Pozos': [64, 84, -98, -78, -38, 18], 'Pasillo de las Siete Trampas': [20, 60, -68, -62, -23, 5], 'Laberinto de las Raíces': [-17, 17, -14, 18, -22, 4], 'Sala del Río': [-36, -24, -32, -22, -17, 4], 'Cámara del Vapor': [66, 82, -72, -60, -25, 6], 'Cueva tras el agua': [-85, -76, -60, -53, -18, 3.4] };
  Object.entries(SALAS).forEach(([k, [x0, x1, n0, n1, h, t]]) => { const x = (x0 + x1) / 2, n = (n0 + n1) / 2, w = x1 - x0, d = n1 - n0, q = Math.min(t, 5); b(SU, x, n, h - 0.5, w, d, 0.5, 'sand'); b(SU, x, n1, h, w, 0.6, t, 'rock2'); b(SU, x0, n, h, 0.6, d, q, 'rock2'); b(SU, x1, n, h, 0.6, d, q, 'rock2'); });
  const muros = (x, n, h, t, l) => l.forEach(([u, v, w, d]) => b(SU, x + u, n + v, h, w, d, t, 'rock'));
  muros(0, 2, -22, 3, [[-11, 4, 1, 16], [-5, -4, 1, 18], [1, 6, 1, 16], [7, -5, 1, 18], [12, 5, 1, 14], [-8, -9, 6, 1], [4, 12, 6, 1], [9.5, -1, 5, 1]]); muros(-30, -94, -33, 3.4, [[-6, 2, 1, 12], [0, -3, 1, 13], [6, 3, 1, 12]]); muros(74, -88, -38, 14, [[-3.4, 0, 1, 20], [3.4, 0, 1, 20], [-6.6, 3, 6, 1], [6.6, -3, 6, 1]]);
  [[0, -92, 3], [9, -88, 5], [3, -96, 6.4]].forEach(([x, n, t]) => b(SU, x, n, -28 + t, 3, 3, 0.4, 'wood')); [[34, -92], [40, -84], [47, -90], [53, -81]].forEach(([x, n], i) => c(SU, x, n, -36, 1.4, 1.6 + i * 0.5, 'blue')); for (let i = 0; i < 6; i++) b(SU, 47 + (i % 3) * 4, -118 + Math.floor(i / 3) * 7, -30, 2.4, 2.4, 1.6 + i * 1.8, 'bronze');
  const TUN = { 'Tras la cascada': [[-66, -61.4, -16.6], [-71, -59, -16.9], [-77, -57, -16.6]], 'Trampas-Vapor': [[59, -65, -21.6], [67, -66, -23.6]], 'Tunel del lago': [[-54, -98, -27], [-46, -96, -31.6], [-41, -95, -31.6]], 'Galeria-Cisterna': [[4, -111, -18.6], [4, -104, -24], [4, -99, -26.6]], 'Inundado-Cisterna': [[-19, -92, -31.6], [-13, -91, -28], [-7, -91, -26.6]], 'Galeria-Prensa': [[9, -115, -18.6], [15, -115, -24.6]], 'Prensa-Reloj': [[39, -115, -24.6], [45, -115, -28.6]], 'Reloj-Lago ciego': [[51, -108, -28.6], [48, -99, -34.6]], 'Cisterna-Lago ciego': [[15, -90, -26.6], [27, -88, -34.6]], 'Lago ciego-Pozos': [[59, -88, -34.6], [65, -88, -36.6]], 'Lago ciego-Trampas': [[44, -75, -34.6], [42, -67, -21.6]], 'Pozos-Vapor': [[74, -79, -28], [74, -71, -23.6]], 'Vapor-pozo del mercado': [[74, -61, -23.6], [80, -34, -20], [84, -12, -16], [85, -11, -5]], 'Conducto al Templo': [[4, -83, -26.6], [2, -50, -23], [0, -15, -20.6]], 'Raices-Pozo del Templo': [[0, 17, -20.6], [0, 50, -20.5], [0, 78, -18]], 'Raices-coloso': [[-16, 6, -20.6], [-36, 26, -16], [-46, 38, -6], [-46, 40, 0.4]], 'Raices-Sala del Rio': [[-16, -10, -20.6], [-26, -23, -15.6]], 'Boca del paseo': [[-10, -113, -18.6], [-12, -109, -12.4]] };
  Object.values(TUN).forEach(p => tube(SU, p, 1.5, 'rock2'));

  // ================= 7 · TEMPLO: cuerpo de 74 × 74 m; por dentro conserva la máquina del diseño v2
  const Q = 90; [[37, 0, 12], [30, 12, 12], [26, 24, 10], [16, 34, 8]].forEach(([r, h, t], i) => { const co = i > 2 ? 'gold' : i % 2 ? 'adobe' : 'stone'; b(TE, 0, Q, h - (i ? 0 : 0.8), r * 2, r * 2, t + (i ? 0 : 0.8), co); b(TE, 0, Q, h + t - 1, r * 2 + 1.2, r * 2 + 1.2, 0.8, i > 1 ? 'gold' : 'white'); b(TE, 0, Q, h - (i ? 0 : 0.8), r * 2 + 0.9, r * 2 + 0.9, i ? 1 : 2, 'adobe');
    const m = Math.round(r / 4.4), st = (2 * r - 2) / m; for (let q = 0; q <= m; q++) for (const s of [-1, 1]) { const u = -r + 1 + q * st; if (!(i === 0 && s < 0 && Math.abs(u) < 8)) b(TE, u, Q + s * r, h, 1.7, 0.8, t - 1, 'white'); b(TE, s * r, Q + u, h, 0.8, 1.7, t - 1, 'white'); } });
  for (const u of [-1, 1]) for (const v of [-1, 1]) { b(TE, u * 34, Q + v * 34, -0.8, 11, 11, 20.8, 'stone'); b(TE, u * 34, Q + v * 34, 20, 12.4, 12.4, 1, 'white'); [[-4.6, -4.6], [4.6, -4.6], [-4.6, 4.6], [4.6, 4.6]].forEach(([a, z]) => b(TE, u * 34 + a, Q + v * 34 + z, 21, 1.6, 1.6, 1.4, 'stone')); b(TE, u * 34, Q + v * 34 - 5.6, 7, 3, 0.3, 11, 'cloth'); c(TE, u * 20, Q + v * 20, 33.6, 1.5, 13, 'stone', 1.2); c(TE, u * 20, Q + v * 20, 46.6, 1.9, 0.8, 'gold'); }
  b(TE, 0, Q, 42, 14, 14, 1, 'gold'); for (const u of [-1, 1]) for (const v of [-1, 1]) b(TE, u * 5.4, Q + v * 5.4, 43, 2, 2, 7, 'gold'); b(TE, 0, Q, 50, 14, 14, 1.4, 'gold'); b(TE, 0, Q, 51.4, 9, 9, 1.6, 'gold');                                    // linterna: cima a +53
  b(TE, 0, 52.6, 0, 7, 1, 8.4, 'dark'); [-9, -5.2, 5.2, 9].forEach(x => { c(TE, x, 49.6, -0.3, 1.1, 9.6, 'white', 0.95); }); b(TE, 0, 50.6, 9.3, 22, 5, 1.6, 'gold'); [-14, 14].forEach(x => b(TE, x, 52.7, 1.6, 3.4, 0.9, 8.6, 'cloth'));                        // pórtico
  [-8.4, 8.4].forEach(x => { b('foro', x, 40.4, -5, 1.6, 10.4, 5.6, 'adobe'); b('foro', x, 35.6, -5, 2.4, 2.4, 5, 'stone'); b('foro', x, 35.6, 0, 2.8, 2.8, 0.4, 'white'); }); for (let i = 0; i < 7; i++) b('foro', 0, 36.4 + i * 1.3, -4.4, 15.4, 1.4, 1 + (i + 0) * 0.55, i % 2 ? 'adobe' : 'stone');
  // galerías bajas a ambos lados de la explanada
  arcada('gal', [[42, 58, 5], [56, 58, 5], [64, 50, 5]], 4, 'stone', 5); arcada('gal', [[44, 104, 5], [62, 98, 5], [74.6, 87.6, 5]], 4, 'stone', 6); arcada('gal', [[-42, 72, 5], [-54, 78, 5]], 4, 'stone', 5);
  for (let i = 0; i < 4; i++) b(TE, -37.8, 100 + (i % 2) * 1.8, 2 + i * 2.4, 1.9, 1.5, 0.4, 'white');
  // ruinas menores: suelo, dos muros y columnas caídas; sirven de cobertura, vault y apoyo
  [['ext', -138, 74, 0.3], ['ext', -118, 88, 0], ['ext', -92, 95, 0.4], ['ext', -70, 82, -0.3], ['ext', -58, 100, 0.2], ['ext', -148, 20, 0.5], ['ext', -100, 14, 0], ['casc', -138, -10, 0.3], ['casc', -140, -46, -0.2], ['casc', -128, -72, 0.4], ['casc', -78, -8, 0.2], ['casc', -56, -20, -0.4], ['casc', -86, -86, 0.1], ['ext2', -30, -78, 0.2], ['ext2', -22, -98, -0.3], ['ext2', 4, -112, 0.1], ['ext2', 22, -118, 0.4], ['ext2', -8, -126, 0], ['ext2', 52, -112, -0.2], ['ext2', 72, -114, 0.3], ['ext2', -34, -122, 0.4], ['ext2', 34, -76, -0.5], ['ext2', -12, -64, 0.2], ['acant', 150, -62, 0.2], ['acant', 158, 22, 0.1], ['acant', 146, 92, -0.3], ['sant', 78, 128, 0.2], ['sant', 60, 130, -0.2], ['sant', 146, 126, 0.5]].forEach(([z, x, n, r], i) => { const [lo, hi] = llano(x, n, 4); if (hi - lo > 1.3 || inD(G.isla, x, n) < 7) return; const q = (u, v, y, w, d, t, k) => b(z, x + u * Math.cos(r) + v * Math.sin(r), n - u * Math.sin(r) + v * Math.cos(r), lo + y, w, d, t, k, r); q(0, 0, -0.5, 9, 7.4, 0.9, 'stone'); q(0, 3.3, 0.4, 9, 0.8, [3.2, 2.4, 4][i % 3], 'adobe'); q(-4.1, 0.6, 0.4, 0.8, 5, [1.1, 2.4, 1.1][i % 3], 'adobe'); q(2.6, -2.6, 0.4, 0.9, 0.9, [3.6, 1, 2.2][i % 3], 'white'); q(-1.2, -2.6, 0.4, 0.9, 0.9, [1, 3.6, 2.2][i % 3], 'white'); if (i % 2) q(1.4, 0.2, 0.4, 2.6, 1.4, 1, 'stone'); });
  // El Canal: tobogán de agua del derrumbe, hasta el foso
  const CN = smooth([[-22, 82, 33], [-30, 78, 27], [-42.4, 68, 18], [-46, 58, 12.4], [-41, 47, 7], [-36, 36, 2], [-26, 23, -4.6]], 0, 3); { let ac = 0; for (let i = 1; i < CN.length; i++) { const a = CN[i - 1], q = CN[i], L = Math.hypot(q[0] - a[0], q[1] - a[1]), u = -(q[1] - a[1]) / L * 1.9, v = (q[0] - a[0]) / L * 1.9; plank('canal', a, q, 4.2, 0.6, 'stone'); [-1, 1].forEach(s => plank('canal', [a[0] + u * s, a[1] + v * s, a[2] + 0.8], [q[0] + u * s, q[1] + v * s, q[2] + 0.8], 0.4, 1.2, 'white')); ac += L; const g = T(q[0], q[1]); if (ac > 6 && q[2] - g > 2.4 && q[0] < -37.5) { ac = 0; const r = Math.atan2(q[0] - a[0], q[1] - a[1]); b('canal', q[0], q[1], g - 0.5, 3, 1.8, q[2] - g - 0.2, 'adobe', r); b('canal', q[0], q[1], g - 0.5, 4, 2.8, 1.6, 'stone', r); b('canal', q[0], q[1], q[2] - 1.5, 4.4, 2.4, 0.9, 'stone', r); } } }

  // ================= 8 · SANTUARIO: rotonda de 22 m sobre el peñón, a +30
  const SX = 112, SN = 112; c(SA, SX, SN, 29.2, 15, 1, 'stone'); c(SA, SX, SN, 30.1, 11, 0.7, 'white'); for (let i = 0; i < 12; i++) { const a = i * Math.PI / 6; c(SA, SX + 9 * Math.sin(a), SN + 9 * Math.cos(a), 30.7, 0.75, 7.4, 'white', 0.62); } c(SA, SX, SN, 38, 10.4, 1.3, 'stone'); c(SA, SX, SN, 39.2, 8.6, 1.6, 'white', 7.9); c(SA, SX, SN, 40.8, 7.9, 1.8, 'white', 5.6); c(SA, SX, SN, 42.6, 5.6, 1.2, 'white', 2); c(SA, SX, SN, 43.7, 1, 1.6, 'gold', 0.3);
  c(SA, SX, SN, 30.7, 1.5, 7.4, 'gold', 1.1); [[-14, 6], [-10, -12], [15, 3], [6, 15]].forEach(([u, v], i) => { c(SA, SX + u * 1.12, SN + v * 1.12, 28.8, 1, [11, 12, 9, 12][i], 'stone', 0.8); });
  // Acueducto del Alba: del Templo al Santuario, con tres vanos rotos
  arcada('alba', [[30, 98, 24], [44, 103, 25]], 3, 'white', 7); arcada('alba', [[47, 104, 25], [62, 108, 27]], 3, 'white', 7); arcada('alba', [[65, 108.6, 27], [80, 111, 29]], 3, 'white', 7); arcada('alba', [[83, 111.4, 29], [98, 112, 30]], 3, 'white', 8);
  // Discos del Sol: espejos de 4 m
  const disco = (z, x, n, h, g) => { c(z, x, n, h - 0.3, 2.3, 0.5, 'gold'); [-2.2, 2.2].forEach(u => b(z, x + u * Math.cos(g), n - u * Math.sin(g), h, 0.35, 0.35, 2.6, 'bronze', g)); P.push({ z, k: 'd', x, n, h: h + 2.4, r: 2, giro: g, c: '#ffd45a' }); };
  const HT = T(TX, TN); disco(CI, TX, TN, HT + 27, -0.9); disco(AC, 148, 62, T(148, 62) + 0.2, -1.3); disco(CA, -122, -96, T(-122, -96) + 2.2, 0.6);

  // ================= RUTAS MUDAS: no salen en ningún mapa. Cada punto es [x, n, h, movimiento para llegar]
  const MUDAS = [];
  const busca = (x, n, h, u, v) => { for (let i = 0; i < 240 && T(x, n) < h + 0.15; i++) { x += u * 0.2; n += v * 0.2; } return [x - u * 0.35, n - v * 0.35, h]; };
  const muda = (z, nom, desde, pista, ves, premio, dif, blo, ps) => { MUDAS.push({ z, nom, desde, pista, ves, premio, dif, blo, p: ps }); ps.forEach(q => { if (q[4] !== 0) b(z, q[0], q[1], q[2] - 0.4, q[5] || 1.5, q[5] || 1.5, 0.4, 'rock', q[4] || 0); }); };
  { const X = -62, N = 66, w = (h, a) => { const r = (h > 13 ? 1.9 : 2.7 - (h - 4) * 0.085) + 0.55; return [X + r * Math.sin(a), N + r * Math.cos(a), h]; };
    b(E, X + 2.8, N - 5.6, -0.5, 1.6, 1.4, 1.8, 'adobe');
    muda(E, 'El corazón del coloso', 'Pedestal del coloso norte', 'Los pliegues de la capa están gastados en un solo lado', 'Un guardián de 18 m al que parece imposible subirse', 'Cámara del pecho: Marca 1 e inscripción 7', 'Difícil', 1, [[X + 3.2, N - 7, 0, 'salida', 0], [X + 2.8, N - 5.6, 1.3, 'vault', 0], [X + 2.2, N - 4, 3, 'trepar', 0], [X + 1.65, N - 2.8, 4, 'vault', 0], [...w(6.2, 2.1), 'trepar'], [...w(8.4, 1.55), 'trepar'], [...w(10.6, 0.95), 'trepar'], [...w(12.8, 0.3), 'trepar'], [X + 0.6, N + 0.7, 15.2, 'trepar', 0]]); }
  muda(TE, 'La torre ciega', 'Esquina noroeste del Templo', 'Una hilera de nidos que sube en línea recta y se corta', 'Una torre lisa de 20 m sin ventanas', 'Cuarto del Relojero: Marca 2 y pieza de la máquina', 'Difícil', 3, [[-40.4, 129.8, T(-40.4, 129.8), 'salida', 0], [-40.1, 128.4, 2.3, 'trepar'], [-40.1, 126.8, 4.7, 'trepar'], [-40.1, 120.4, 4.4, 'pared'], [-40.1, 122, 7, 'trepar'], [-40.1, 120.4, 9.6, 'trepar'], [-38.2, 117.9, 9.8, 'salto'], [-36.8, 117.2, 12, 'trepar', 0]]);
  { const r = h => n => busca(182, n, h, -1, 0), g = (n, h, m) => [...r(h)(n), m];
    muda(AC, 'Donde duerme el viento', 'Undécima repisa de la Cornisa', 'El polvo entra en la roca y no sale', 'La cornisa sigue hacia arriba; hacia abajo solo hay vacío', 'Gruta de las cometas: Marca 3 y cometa de Sela', 'Extrema', 2, [[...g(38, 16, 'salida'), 0], g(41, 12.6, 'caer'), g(48, 12.4, 'pared'), g(51, 12.2, 'salto'), g(53.8, 11.8, 'salto'), g(55.4, 14.2, 'trepar')]); }
  { const g = (a, h, m, z) => [20.75 * Math.sin(a), 20.75 * Math.cos(a), h, m, z === undefined ? a : z];
    muda(F, 'Bajo la plaza', 'Borde noreste del Foro', 'De noche sale luz por debajo de la plaza', 'Un muro redondo que cae al agua', 'Cámara de los Fundadores: Marca 4', 'Media', 1, [[19.4 * Math.sin(0.62), 19.4 * Math.cos(0.62), -3.8, 'salida', 0], g(0.62, -6.2, 'caer'), g(0.75, -6.2, 'salto'), g(0.88, -6, 'salto'), g(1.2, -6, 'pared'), g(1.33, -6.2, 'salto')]); }
  { const g = T(TX, TN), k = TN - 4.35; muda(CI, 'La campana que falta', 'Balcón de la Torre, a 12 m', 'Hay cuatro ventanas por fuera y solo tres por dentro', 'Una pared de 9 m sin agarres', 'Campanario secreto: Marca 5 y quinta campana', 'Difícil', 1, [[TX + 1.4, TN - 4.7, g + 12.6, 'salida', 0], [TX + 3, k, g + 14.8, 'trepar'], [TX - 2.6, k, g + 14.8, 'pared'], [TX - 1, k, g + 17, 'trepar'], [TX - 2.6, k, g + 19.6, 'trepar'], [TX - 1, TN - 3.8, g + 22.2, 'trepar', 0]]); }
  { const g = (x, h, m) => [...busca(x, -6, h, 0, 1), m]; muda(CA, 'El umbral de agua', 'Pie de la cascada del oeste', 'La cascada suena a hueco en un lado', 'Un escalón de roca de 6 m con agua cayendo', 'Capilla del agua: Marca 6 y eco de luz', 'Media', 2, [[...busca(-106.4, -6, -5.6, 0, 1).slice(0, 2), T(...busca(-106.4, -6, -5.6, 0, 1).slice(0, 2)), 'salida', 0], g(-108, -3.6, 'trepar'), g(-110.8, -3.6, 'salto'), g(-116.6, -3.4, 'pared'), g(-119.4, -3.4, 'salto')]); }
  { const A = 2.86, e = 0.062, f = 0.27, g = (a, h, m, q) => [...busca(SX + (q || 42) * Math.sin(a), SN + (q || 42) * Math.cos(a), h, -Math.sin(a), -Math.cos(a)), m, a], s0 = g(A - 0.045, 0.6, 'salida'), dn = (q, k, h, m) => { const a = q[4]; return [q[0] - k * Math.sin(a), q[1] - k * Math.cos(a), h, m, 0]; }, w = g(A + f, 9.4, 'pared'), v = g(A + f, 12.2, 'trepar'); muda(SA, 'La espalda del Santuario', 'Pie sur del Peñón', 'Flores blancas que solo crecen en una línea de la roca', 'Treinta metros de roca, lejos de la escalera', 'Ermita del Alba: Marca 7', 'Extrema', 7, [[s0[0], s0[1], T(s0[0], s0[1]), 'salida', 0], g(A, 2.2, 'trepar'), g(A + e, 4.6, 'trepar'), g(A, 7, 'trepar'), g(A + e, 9.4, 'trepar'), w, dn(w, 1.6, 10, 'vault'), dn(v, -0.6, 10, 'andar'), g(A + f - e, 12.2, 'trepar'), g(A + f, 14.6, 'trepar'), g(A + f - e, 17, 'trepar')]); }
  { const g = (x, h, m) => [...busca(x, -172, h, 0, 1), m]; muda('ext2', 'Los que miran hacia abajo', 'Cornisa del Vacío, extremo sur', 'Una barandilla tallada donde no hay camino', 'El borde del mundo', 'Mirador invertido: el mural de las siete regiones', 'Extrema', 6, [[6, busca(6, -172, -20.4, 0, 1)[1] + 1.6, -20, 'salida', 0], g(6, -23.2, 'caer'), g(3.2, -23.4, 'salto'), g(-3.4, -23.6, 'pared'), g(-6.2, -23.8, 'salto'), g(-8.4, -26.6, 'caer')]); }
  // ================= medidas de la maqueta (la imagen no trae cotas)
  const MD = [['todo', 'l', [-166, -146, 2], [170, -146, 2], '336 m de este a oeste'], ['todo', 'v', [24, 90, 0], [24, 90, 53], 'Templo +53 m'], ['ext', 'v', [-46, 34, 0], [-46, 34, 18.1], 'Coloso 18 m'], ['ext', 'l', [-121, 56, 1], [-87, 56, 1], 'Palacio 34 m'], ['ext', 'l', [-91, 20, 1], [-64, 20, 1], 'Anfiteatro 27 m'], ['foro', 'l', [-20, -3, -3], [20, -3, -3], 'Plaza 40 m'], ['foro', 'l', [20, 6, -3], [38, 6, -3], 'Foso y orilla 18 m'], ['foro', 'v', [4, 0, -4], [4, 0, 18.8], 'Obelisco 22,8 m'],
    ['ciudad', 'v', [TX + 6, TN, HT], [TX + 6, TN, HT + 26.7], 'Torre 26,7 m'], ['ciudad', 'l', [48, -104, -11], [124, -104, -11], '76 m'], ['acant', 'v', [170, -40, 1], [170, -40, 24], 'Repisas: 23 m de subida'], ['acant', 'v', [150, 66, 0], [150, 66, 24], 'Cumbre +24 m'], ['casc', 'v', [-64, -84, -25], [-64, -84, -6], 'Desnivel 19 m'], ['casc', 'l', [-120, -112, -24], [-48, -112, -24], 'Lago 72 m'], ['templo', 'l', [-37, 52, 1], [37, 52, 1], 'Base 74 m'], ['templo', 'v', [40, 90, 0], [40, 90, 53], '+53 m'], ['sant', 'l', [30, 96, 26], [98, 110, 31], 'Acueducto 70 m'], ['sant', 'v', [128, 112, 30], [128, 112, 45.3], 'Rotonda 15 m']];
  // ================= árboles: en tierra blanda, lejos de calles y edificios
  const ARB = []; sem = 99; const duro = (x, n) => PL.calles.concat(PL.vias).some(([w, l]) => lin(x, n, l) < w / 2 + 2) || PL.plazas.some(z => Math.hypot(x - z[0], n - z[1]) < z[2] + 1.5);
  for (let i = 0; i < 6000 && ARB.length < 330; i++) { const x = -166 + rnd() * 336, n = -138 + rnd() * 288, e = 0.7 + rnd() * 0.7; if (inD(G.isla, x, n) < 4 || nz(x / 16 + 4, n / 16) < 0.02 || duro(x, n)) continue; const [lo, hi] = llano(x, n, 1.6); if (hi - lo > 1.1 || lo < -24) continue; if (Math.hypot(x, n) < 40 || (Math.abs(x) < 46 && Math.abs(n - 90) < 46) || CASAS.some(q => Math.hypot(q.x - x, q.n - n) < Math.hypot(q.w, q.d) / 2 + 1.6)) continue;
    if (RIOS.some(q => lin(x, n, q.p) < q.a + 2) || POZAS.some(q => Math.hypot(x - q[0], n - q[1]) < q[2] + 2) || Object.values(PASOS).some(([a, z, w]) => seg(x, n, a, z)[0] < w / 2 + 2)) continue; if (P.some(p => p.x !== undefined && p.z !== SU && Math.hypot(p.x - x, p.n - n) < Math.max(p.w || 0, p.d || 0, (p.r2 !== undefined ? p.r * 2 : 0)) / 2 + 2)) continue; ARB.push([+x.toFixed(1), +n.toFixed(1), +lo.toFixed(2), +e.toFixed(2)]); }

  // Cornisa del Vacío: sigue el canto sur a -20
  const COR = G.isla.filter(p => p[1] < -70).map(([x, n]) => { const l = Math.hypot(x, n), q = [x + x / l * 3.4, n + n / l * 3.4]; return [...q, T(...q)]; });
  // ruta alta: de la Torre al acueducto por tejados que de verdad se enlazan
  const ALTA = (() => { const N = CASAS.length, D = (i, x, n) => Math.hypot(CASAS[i].x - x, CASAS[i].n - n), mn = (x, n) => CASAS.reduce((m, _, i) => D(i, x, n) < D(m, x, n) ? i : m, 0), a = mn(106, 6), z = mn(60, 50), d = Array(N).fill(1e9), pr = [], ok = new Set(); d[a] = 0; const une = (i, j) => PASA.some(p => p.includes(i) && p.includes(j)) || (Math.hypot(CASAS[i].x - CASAS[j].x, CASAS[i].n - CASAS[j].n) < 26 && salta(cerca(CASAS[i], CASAS[j])[0], CASAS[i].h - CASAS[j].h)); for (;;) { let i = -1; for (let k = 0; k < N; k++) if (!ok.has(k) && d[k] < 1e9 && (i < 0 || d[k] < d[i])) i = k; if (i < 0 || i === z) break; ok.add(i); for (let j = 0; j < N; j++) if (!ok.has(j)) { const e = d[i] + Math.hypot(CASAS[i].x - CASAS[j].x, CASAS[i].n - CASAS[j].n); if (e < d[j] && une(i, j)) { d[j] = e; pr[j] = i; } } } const l = []; for (let k = z; k !== undefined; k = pr[k]) l.unshift(CASAS[k]); return l; })();
  { const q = ALTA[ALTA.length - 1], a = [60, 60, 9], e = Math.hypot(a[0] - q.x, a[1] - q.n), u = Math.min(q.w, q.d) / 2; arcada(CI, [[q.x + (a[0] - q.x) / e * u, q.n + (a[1] - q.n) / e * u, q.h + 0.3], a], 2.2, 'stone', 6); }
  // la fachada que cae: muro-espadaña en la cornisa del último tejado; al volcar hace de puente hasta la repisa de la Torre
  const FA = (() => { const q = ALTA[0], t = { x: TX, n: TN, w: 10, d: 10, r: 0 }, [d, a, z] = cerca(q, t), r = Math.atan2(z[0] - a[0], z[1] - a[1]), al = d + 0.5, A = u => [a[0] + u * Math.cos(r), a[1] - u * Math.sin(r)]; [-1.7, 0, 1.7].forEach(u => { const e = A(u); b(CI, e[0], e[1], q.h, 0.9, 0.5, al, 'white', r); }); [0.0, al * 0.45, al - 0.7].forEach(y => { const e = A(0); b(CI, e[0], e[1], q.h + y, 4.3, 0.5, 0.7, 'white', r); }); [-1.2, 1.2].forEach(u => { const e = A(u), k = 2.2; plank(CI, [e[0] - Math.sin(r) * k, e[1] - Math.cos(r) * k, q.h + 0.2], [e[0], e[1], q.h + al * 0.75], 0.25, 0.25, 'wood'); }); const z2 = [z[0] - Math.sin(r) * 0.5, z[1] - Math.cos(r) * 0.5]; b(CI, z[0], z[1], q.h - 0.6, 5, 1.8, 0.6, 'stone', r); return { a: [...a, q.h], z: [...z2, q.h], d, al }; })();
  // ================= rutas del plano: [nombre, color, discontinua, puntos (x, n o x, n, h)]
  PL.rutas = [
    ['Principal', '#ffd21f', 0, [[-146, 38], [-120, 40], [-90, 46], [-62, 25], [-46, 5], [-37, 0], [-20, 0], [0, 8], [0, 34], [0, 48]]],
    ['A los tres Discos', '#ffd21f', 1, [[20, 0], [52, -2], [80, -8], [108, -2], [122, 8], [134, 24], [143, 28], [145, 46], [148, 60]]], ['A los tres Discos', '#ffd21f', 1, [[-90, 40], [-92, 12], [-92, -4], [-82, -30], [-82, -48], [-88, -56], [-88, -72], [-54, -77], [-49, -92]]],
    ['Ruta alta', '#3ec6ff', 1, [...ALTA.map(q => [q.x, q.n, q.h + 0.6]), [60, 60, 9.4], [52, 72, 13.4], [44, 80, 16.4], [39, 84, 18.4], [32, 84, 18.4]]],
    ['Ruta baja', '#c07bff', 1, [[-54, -98, -26], [-30, -94, -31], [4, -90, -26], [2, -50, -22], [0, 0, -20], [0, 50, -20], [0, 78, -17]]],
    ['Cornisa del Vacío', '#ff8a3c', 1, COR],
    ['El Canal', '#ff4d3a', 0, CN.map(p => [p[0], p[1], p[2] + 0.4])],
    ['Al Santuario', '#7dffb0', 1, [[30, 98, 24.6], [62, 108, 27.6], [98, 112, 30.6]]]];
  root.REGION = { MUDAS, MD, SX, SN, P, PASA, cerca, salta, PL, G, T, C, smooth, mix, inD, seg, lin, nz, RIOS, SALTOS, POZAS, LG, PASOS, SALAS, TUN, CASAS, OB, FA, PAR, ALTA, ARB, COR, REP, PIL, CN, TX, TN, HT };
  if (typeof module !== 'undefined') module.exports = root.REGION;
})(typeof window !== 'undefined' ? window : globalThis);
