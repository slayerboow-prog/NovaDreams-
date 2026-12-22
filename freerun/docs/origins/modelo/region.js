// RUINAS OLVIDADAS · datos de diseño de la región (metros). x = este, n = norte, h = altura sobre la plaza del Templo.
// Contorno, tierras altas, río, casas, rutas y puntos salen de img/planos.py (plano oficial). Lo que el PDF no fija
// lleva la nota «est.». Lo usan el visor, comprobar_rutas.js y comprobar_maqueta.js.
(function (root) {
  const P = [], C = { sand: '#d9b67c', stone: '#ead2a0', gold: '#e8b62a', red: '#b5562f', adobe: '#dfc08a', white: '#f1e4c6', rock: '#94683f', rock2: '#7a5432', wood: '#8a5c34', dark: '#4a3527', water: '#2f86b0', bronze: '#a8763a', blue: '#4fb6e8', green: '#6f8f4a' };
  const b = (z, x, n, h, w, d, t, c, r, o) => P.push(Object.assign({ z, k: 'b', x, n, h, w, d, t, c: C[c] || c, r: r || 0 }, o));
  const c = (z, x, n, h, r, t, col, r2, o) => P.push(Object.assign({ z, k: 'c', x, n, h, r, t, c: C[col] || col, r2: r2 === undefined ? r : r2 }, o));
  const tube = (z, pts, r, col, o) => P.push(Object.assign({ z, k: 't', pts, r, c: C[col] || col }, o));
  // tablón recto de un punto a otro (vigas, rampas, arcos): ancho w, canto e
  const plank = (z, a, q, w, e, col, o) => P.push(Object.assign({ z, k: 'v', a, q, w, e, c: C[col] || col }, o));
  const E = 'ext', CI = 'ciudad', AC = 'acant', CA = 'casc', SU = 'cam', SA = 'sant';

  // ================= PLANO OFICIAL
  const PL = {
    isla: [[0, -172], [48, -160], [92, -128], [128, -96], [146, -40], [148, 20], [138, 78], [104, 118], [60, 132], [34, 166], [0, 176], [-34, 162], [-62, 128], [-108, 112], [-140, 66], [-148, 10], [-142, -50], [-150, -98], [-112, -122], [-60, -148]],
    acant: [[-144, 30], [-96, 44], [-62, 70], [-54, 120], [-104, 108], [-138, 66]],
    colina: [[58, -36], [96, -52], [142, -34], [144, 20], [134, 76], [100, 114], [62, 96], [56, 30]],
    casc: [[84, 0], [134, -10], [138, 40], [126, 80], [98, 106], [76, 76]],
    sant: [[-26, 128], [0, 122], [28, 128], [32, 158], [0, 172], [-30, 158]],
    lago: [[84, -20], [112, -22], [122, 0], [108, 16], [88, 10]],
    rio: [[104, 96], [100, 70], [106, 44], [98, 20], [102, -14], [92, -44], [74, -70], [40, -86], [0, -90], [-44, -86], [-92, -98], [-150, -104]],
    caidas: [24, 46, 72],
    canal: [[37, 56], [58, 40], [76, 22], [88, 8]], acueducto: [[-60, 34], [-46, 50], [-36, 62]], alba: [[96, 94], [66, 120], [34, 140], [10, 148]],
    puente: [-106, -97, -84, -74],
    puntos: { 'Mirador': [0, -150], 'Bruno': [10, -119], 'Puente roto': [0, -90], 'Foro': [0, -48], 'Anfiteatro': [46, -26], 'Mercado': [-86, -8], 'Torre del Vigía': [-112, 18], 'Cornisa del Viento': [-124, 60], 'El Nido': [-88, 104], 'Lago': [103, -6], 'Cueva tras el agua': [112, 62], 'Boca de las cámaras': [-18, -72], 'Templo': [0, 62], 'Santuario': [0, 148], 'Disco A': [-112, 34], 'Disco B': [-104, 90], 'Disco C': [94, 82] },
    // casas del plano: [col, fila, x, n, ancho, fondo, giro°, color]
    casas: [[0, 0, -124.79, -43.19, 9.58, 8.77, -8.6, 0],[0, 1, -123.85, -25.63, 11.96, 8.29, -4.0, 2],[0, 2, -124.98, -9.18, 8.86, 12.64, 5.4, 2],[0, 3, -124.92, 8.43, 10.51, 11.66, -7.4, 2],[0, 4, -123.68, 26.52, 10.02, 8.89, -4.0, 3],[1, 0, -107.67, -41.05, 11.77, 12.2, 7.4, 0],[1, 1, -108.78, -23.85, 11.39, 10.54, -1.4, 3],[1, 2, -109.64, -8.15, 8.93, 9.3, -7.5, 0],[1, 3, -109.11, 10.49, 10.08, 11.24, -6.4, 2],[1, 4, -108.48, 24.7, 11.65, 11.18, -4.0, 3],[2, 0, -94.43, -41.26, 9.28, 10.79, -7.2, 2],[2, 1, -95.32, -25.81, 11.06, 11.08, -6.8, 1],[2, 3, -95.42, 8.57, 8.33, 12.82, 4.2, 2],[2, 4, -92.62, 24.55, 9.16, 12.83, 6.5, 3],[3, 0, -77.89, -41.46, 8.31, 11.09, -3.7, 3],[3, 1, -79.75, -24.7, 8.64, 10.87, -8.2, 2],[3, 3, -79.41, 8.37, 8.39, 12.91, 7.5, 3],[3, 4, -80.16, 24.69, 10.95, 10.98, 1.9, 1],[4, 0, -63.86, -41.75, 9.29, 8.18, 4.9, 2],[4, 1, -64.27, -23.54, 9.91, 9.21, -0.1, 3],[4, 2, -64.84, -8.17, 10.59, 10.14, -0.0, 1],[4, 3, -65.41, 8.26, 8.97, 9.04, -1.5, 1],[4, 4, -64.71, 25.48, 11.56, 9.57, 8.8, 0],[5, 0, -49.29, -40.8, 10.62, 11.95, -0.1, 0],[5, 1, -50.22, -25.87, 11.5, 12.5, -2.9, 1],[5, 2, -48.53, -7.1, 10.57, 12.07, 2.8, 1],[5, 3, -48.44, 8.3, 11.69, 12.78, 6.5, 0]],
    rutas: [
      ['Camino principal', '#ffd21f', 0, [[0, -150], [2, -118], [0, -90], [0, -60], [0, -20], [0, 22]]],
      ['Discos A y B', '#ffd21f', 1, [[-22, -46], [-52, -40], [-86, -14], [-112, 16], [-122, 48], [-112, 84], [-82, 104], [-48, 92]]],
      ['Disco C', '#ffd21f', 1, [[24, -44], [56, -36], [82, -20], [86, 24], [90, 62], [70, 88], [42, 82]]],
      ['Ruta alta', '#3ec6ff', 1, [[-60, -50], [-100, -34], [-110, 6], [-76, 24], [-56, 36], [-36, 62]]],
      ['Ruta baja', '#c07bff', 1, [[-86, -10], [-60, -62], [-20, -72], [6, -80], [30, -50], [30, 14], [62, 8], [98, 30]]],
      ['Salida: el Canal', '#ff4d3a', 1, [[37, 56], [58, 40], [76, 22], [88, 8]]]]
  };
  // calles: huecos que deja el plano entre las casas. [ancho, puntos]; la primera es la calle mayor. Jerarquía est.
  PL.calles = [[5, [[-24, -36], [-34, -20], [-42, -16.4], [-101, -16.6], [-101.5, 2], [-101.8, 17.4]]],
    [3, [[-131, -33.6], [-44, -32.9]]], [3, [[-131, -15.8], [-101, -16.6]]], [3, [[-131, 0.6], [-101, 0.2], [-60, 0.4], [-42, 0.2]]], [3, [[-119, 17.4], [-101.8, 17.4], [-70, 16.6], [-42, 16.8]]],
    [3, [[-116.3, -48], [-116.6, 18]]], [3, [[-71.2, -48], [-71.6, 30]]], [3, [[-56.6, -48], [-56.8, 32]]], [3, [[-86.2, -48], [-86.8, -18]]], [3, [[-86.6, 0], [-86.4, 32]]]];
  PL.plazas = [[-49, 26, 7.5]];                                                      // hueco del plano, al pie del acueducto
  const smooth = (ps, close, m = 8) => { const N = ps.length, o = []; for (let i = 0; i < (close ? N : N - 1); i++) { const p = j => close ? ps[(j + N) % N] : ps[Math.max(0, Math.min(N - 1, j))], a = p(i - 1), q = p(i), r = p(i + 1), s = p(i + 2); for (let k = 0; k < m; k++) { const t = k / m, f = (u, v, w, z) => 0.5 * (2 * v + (w - u) * t + (2 * u - 5 * v + 4 * w - z) * t * t + (3 * v - u - 3 * w + z) * t * t * t); o.push(q.map((_, d) => f(a[d], q[d], r[d], s[d]))); } } if (!close) o.push(ps[N - 1]); return o; };
  const seg = (x, n, a, q) => { const dx = q[0] - a[0], dn = q[1] - a[1], t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (n - a[1]) * dn) / (dx * dx + dn * dn || 1))); return [Math.hypot(x - a[0] - dx * t, n - a[1] - dn * t), t]; };
  const inD = (pl, x, n) => { let d = 1e9, s = -1; for (let i = 0, j = pl.length - 1; i < pl.length; j = i++) { const a = pl[i], q = pl[j]; d = Math.min(d, seg(x, n, a, q)[0]); if (a[1] > n !== q[1] > n && x < (q[0] - a[0]) * (n - a[1]) / (q[1] - a[1]) + a[0]) s = -s; } return d * s; }; // + dentro
  const ss = (a, z, v) => { v = Math.max(0, Math.min(1, (v - a) / (z - a))); return v * v * (3 - 2 * v); }, mix = (a, z, t) => a + (z - a) * t;
  const hs = (a, z) => { const s = Math.sin(a * 127.1 + z * 311.7) * 43758.5453; return s - Math.floor(s); };
  const nz = (x, z) => { const i = Math.floor(x), j = Math.floor(z), u = ss(0, 1, x - i), v = ss(0, 1, z - j); return mix(mix(hs(i, j), hs(i + 1, j), u), mix(hs(i, j + 1), hs(i + 1, j + 1), u), v) * 2 - 1; };
  const G = { isla: smooth(PL.isla, 1), acant: smooth(PL.acant, 1), colina: smooth(PL.colina, 1), casc: smooth(PL.casc, 1), sant: smooth(PL.sant, 1), lago: smooth(PL.lago, 1), rio: smooth(PL.rio) };
  // escalones del acantilado: la pared (+24) y la cumbre (+34) dentro de la zona alta del plano. Trazado est.
  const PARED = [[-128, 45], [-122.3, 60], [-116, 73], [-113.6, 80], [-111, 88], [-106, 98], [-93, 106.5], [-66, 122], [-68, 104], [-76, 84], [-88, 72], [-104, 58]];
  const CUMBRE = [[-107.2, 95], [-106.6, 86], [-105, 78], [-98, 70], [-86, 78], [-78, 96], [-84, 103], [-98, 101]];
  const POZA = [[85, -4], [110, -4], [110, 23.6], [85, 23.6]];
  const RL = G.rio.reduce((a, p, i) => { a.push(i ? a[i - 1] + Math.hypot(p[0] - G.rio[i - 1][0], p[1] - G.rio[i - 1][1]) : 0); return a; }, []), RT = RL[RL.length - 1];
  const rio = (x, n) => { let d = 1e9, s = 0; for (let i = 1; i < G.rio.length; i++) { const q = seg(x, n, G.rio[i - 1], G.rio[i]); if (q[0] < d) { d = q[0]; s = RL[i - 1] + q[1] * (RL[i] - RL[i - 1]); } } return [d, s]; };
  const borde4 = x => 92 + (x - 96) * 0.6;                                          // canto de la cuarta terraza: la fuente queda en (104, 96)
  const nivel = (x, n) => n < 24 ? 3.2 : n < 46 ? 6 : n < 72 ? 15 : n < borde4(x) ? 26 : 36;
  const S0 = 92;                                                                    // metros de río antes de salir del lago
  const agua = s => mix(-3, -4, ss(S0, RT, s));                                     // lámina del cauce, est.
  const fondo = s => s < 160 ? mix(-9, -6.4, ss(S0, S0 + 40, s)) : s < 235 ? mix(-6.4, -7, ss(160, 235, s)) : mix(-7, -9, ss(235, RT, s));
  const ancho = s => 6.7 + 1.5 * Math.sin(s / 23 + 1.1) * ss(S0, S0 + 30, s) * (1 - Math.exp(-(((s - 226) / 22) ** 2)));

  // pasos entre zonas que nombra la tabla 2.2 del PDF, tallados en el terreno. Trazado est.
  const PASOS = { 'Laderas del cauce, sur': [[-36, -100.5, 0], [-19, -92.5, -7]], 'Laderas del cauce, norte': [[31, -75, 0.1], [13, -85, -6.7]], 'Escalera del Vigía': [[-100.8, 33, 0.5], [-100.8, 48, 9.4]], 'Senda del anfiteatro': [[70, -25, 3], [92, -13, -8.8]] };
  function T(x, n) {
    const di = inD(G.isla, x, n); if (di < -9) return -34;
    const w1 = nz(x / 13, n / 13), w2 = nz(x / 5 + 9, n / 5);
    const calma = Math.max(1 - ss(26, 40, Math.hypot(x, n + 48)), 1 - ss(16, 26, Math.hypot(x - 46, n + 30)), (1 - ss(41, 50, Math.abs(x))) * ss(4, 12, n) * (1 - ss(101, 108, n)), 1 - ss(5, 14, Math.abs(x)), 1 - ss(14, 22, Math.hypot(x + 20, n + 15)));
    let h = (w1 * 0.7 + w2 * 0.2) * (1 - calma);
    h += -2.5 * ss(10, -45, n) * ss(-50, -128, x) * ss(-80, -60, n);                 // la ciudad baja hacia el suroeste, est.
    // acantilados
    const suave = x > -92 && n < 88 ? 5 : 1.1, dA = inD(G.acant, x, n) + w2 * 0.8; h = mix(h, 9 + w1 * 0.4, ss(-0.6, suave * 2, dA));
    if (x < -50 && n > 30) { const dP = inD(PARED, x, n), jun = x < -100 && n < 99 ? 0 : 1; if (jun) h = mix(h, Math.max(h, 16), ss(-7.5, -5.5, dP + w2)); h = mix(h, 24, ss(-1, 0.7, dP + w2 * 0.8 * jun)); h = mix(h, 34, ss(-0.8, 0.8, inD(CUMBRE, x, n) + (x > -98 ? w2 : 0))); }
    // cascadas: colina exterior y terrazas
    if (x > 40) {
      h = mix(h, 3 + w1 * 0.8, ss(0, 14, inD(G.colina, x, n)));
      const dI = inD(G.casc, x, n), ruta = x > 74 && x < 110 ? 0 : 1, m = n + w2 * 1.2 * ruta, e = 0.9, L = nivel(x, 0) + (6 - 3.2) * ss(24 - e, 24 + e, m) + 9 * ss(46 - e, 46 + e, m) + 11 * ss(72 - e, 72 + e, m) + 10 * ss(borde4(x) - e, borde4(x) + e, m);
      h = mix(h, Math.max(h, 3 + (L - 3) * 0.5), ss(-8, -6, dI + w2 * 1.5)); h = mix(h, L, ss(-1, 0.8, dI + w2 * ruta));
    }
    // santuario: aguja de roca en tres saltos
    if (n > 116 && Math.abs(x) < 40) { const dR = inD(G.sant, x, n) + w2 * 0.8, r = Math.hypot(x, n - 148); h = mix(h, 48, 0.42 * ss(0, 2.4, dR) + 0.3 * ss(4, 6.4, dR) + 0.28 * ss(8.4, 11, dR)); if (r < 14) h = mix(h, 48, 1 - ss(11.4, 13.4, r)); }
    // cauce, terrazas mojadas, poza y lago
    const [dr, s] = rio(x, n), alto = n > 24 && x > 80;
    if (alto) { if (n < borde4(x) + 1) h = Math.min(h, mix(nivel(x, n) - 1.4, h, ss(4.2, 6.2, dr))); }
    else if (s > S0 - 34) { const a = ancho(s); h = Math.min(h, mix(fondo(s), h, ss(a - 1.4, a + 4.3, dr + w2 * 0.5 * ss(6, 14, Math.abs(x))))); }
    if (x > 70 && n < 30) { h = Math.min(h, mix(h, -9, ss(-2.6, 2.6, inD(G.lago, x, n)))); if (n < 24.6) h = Math.min(h, mix(h, -9, ss(-1.5, 1, inD(POZA, x, n)))); }
    for (const k in PASOS) { const [a, z] = PASOS[k], [d, t] = seg(x, n, a, z); if (d < 3.4) h = Math.min(h, mix(mix(a[2], z[2], t) - 0.35, h, ss(1.7, 3.4, d))); }
    // canto de la isla: roca cortada con una repisa
    const q = di + w2 * 0.8 * ss(4, 12, Math.abs(x)); if (q < 0.6) h = q > -2 ? mix(Math.min(h, -13), h, ss(-2, 0.6, q)) : mix(-34, Math.min(h, -13), ss(-8, -5.4, q));
    return h;
  }

  // ================= RUINAS EXTERIORES
  c(E, 0, -150, -0.3, 6, 0.6, 'stone'); b(E, -4, -156, -0.5, 1.4, 1.4, 6.5, 'stone'); b(E, 4, -156, -0.5, 1.4, 1.4, 6.5, 'stone'); b(E, 0, -156, 6, 10.5, 1.6, 1.2, 'red');
  b(E, 11, -119, -0.5, 6, 4, 3.1, 'red'); b(E, 6, -122, -0.5, 2, 2, 1.5, 'wood'); b(E, -7, -112, -0.6, 0.6, 0.6, 7.6, 'wood');
  // puente: cuatro losas en las posiciones del plano, arco hundido 2 m en el centro
  b(E, 0, -106, -1.4, 7, 7, 1.4, 'stone'); b(E, 0, -74, -1.4, 7, 7, 1.4, 'stone'); [-97, -84].forEach(n => { b(E, 0, n, -1, 7, 7, 1, 'stone'); b(E, 0, n, -8.6, 5, 2.6, 7.6, 'adobe'); });
  plank(E, [0, -91.1, -2], [0, -89.6, -2], 6, 0.7, 'stone'); plank(E, [0, -89.7, -2], [0, -86.6, 0], 6, 0.7, 'stone');
  c(E, 0, -48, -0.4, 20, 0.65, 'stone'); c(E, 0, -48, 0.25, 15, 0.08, 'red'); c(E, 0, -48, 0.25, 14, 0.14, 'stone'); c(E, 0, -48, 0.2, 5, 0.9, 'adobe'); c(E, 0, -48, 1.1, 1, 2.9, 'stone');
  for (let i = 0; i < 14; i++) { const a = i * Math.PI / 7, t = [6, 6, 2.4, 6, 4.2, 6, 1.4][i % 7]; c(E, 24 * Math.sin(a), -48 + 24 * Math.cos(a), -0.5, 0.8, t + 0.5, 'stone'); }
  for (let i = 0; i < 5; i++) for (let s = 0; s < 11; s++) { const a = -Math.PI / 2 + (s + 0.5) * Math.PI / 11, r = 7.8 + i * 1.6; b(E, 46 + r * Math.sin(a), -30 + r * Math.cos(a), -0.3, 2 * r * Math.tan(Math.PI / 22) + 0.1, 1.6, 0.3 + 0.9 * (i + 1), i % 2 ? 'stone' : 'adobe', a); }
  c(E, 46, -30, -0.3, 6.6, 0.5, 'stone');
  const OB = [[-12, -19], [-14.2, -18], [-16.6, -18.6], [-18.8, -17.4], [-21, -18.4], [-23.4, -17.6], [-25.4, -16], [-27.8, -15.2], [-27.2, -12.8], [-25, -11.6], [-22.8, -12.6], [-20.4, -11.6], [-18.2, -10.4], [-15.8, -11], [-13.6, -10], [-11.4, -11]];
  const OH = [1, 1.3, 1.6, 2, 2.2, 2.6, 2.8, 3, 3.2, 3, 2.8, 2.6, 2.2, 2, 1.6, 1.2];
  OB.forEach(([x, n], i) => c(E, x, n, -0.5, 0.5, OH[i] + 0.5, i % 4 ? 'stone' : 'gold'));

  // ================= CIUDAD ANTIGUA: casas del plano (posición, planta y giro). Alturas est.
  const RO = [[3, 4.5, 6, 4.5, 3, 3], [6, 4.5, 6, 4.6, 2.6, 3], [6, 7.5, 0, 0, 6, 4.5], [9, 9.6, 7.5, 6, 6, 4.5], [9, 0, 9, 8, 9, 0]], casaH = (i, j) => RO[j][i];
  const pie = (x, n, w, d) => { let m = 1e9; for (const u of [-0.5, 0, 0.5]) for (const v of [-0.5, 0, 0.5]) m = Math.min(m, T(x + u * w, n + v * d)); return m - 0.5; };
  PL.casas.forEach(([i, j, x, n, w, d, g, col]) => {
    if (i === 1 && j === 4) return;                                                 // el plano dibuja aquí el pie de la torre
    const h = casaH(i, j), r = g * Math.PI / 180, f = pie(x, n, w, d), cl = ['white', 'adobe', 'red', 'stone'][col], R2 = (u, v) => [x + u * Math.cos(r) + v * Math.sin(r), n - u * Math.sin(r) + v * Math.cos(r)], pc = (u, v, y, ww, dd, t, k) => { const q = R2(u, v); b(CI, q[0], q[1], y, ww, dd, t, k, r); };
    b(CI, x, n, f, w, d, h - f, cl, r); pc(0, 0, h - 0.55, w + 0.3, d + 0.3, 0.3, 'stone');                                  // volumen y cornisa
    const g0 = T(...R2(0, -d / 2 - 0.5)), lado = (i + j) % 2 ? 1 : -1; pc(lado * w * 0.22, -d / 2, g0 - 0.3, 1.3, 0.3, 2.4, 'dark'); for (const u of [-0.32, 0.32]) if (h - g0 > 4) pc(u * w, -d / 2, h - 2.1, 0.8, 0.24, 1.1, 'dark');
    for (const u of [-0.3, 0.05, 0.36]) pc(w / 2, u * d, Math.max(g0 + 1.4, h - 2.1), 0.24, 0.8, 1, 'dark');
  });
  [[0, 0], [3, 0], [0, 3], [2, 4], [5, 2], [4, 2]].forEach(([i, j]) => { const q = PL.casas.find(a => a[0] === i && a[1] === j); b(CI, q[2] - 2, q[3] + 2, casaH(i, j) - 0.05, 3, 3, 2.2, 'white', q[6] * Math.PI / 180); });   // palomares
  b(CI, -86, -8, pie(-86, -8, 25, 12), 25, 12, 6 - pie(-86, -8, 25, 12), 'red'); b(CI, -86, -8, 5.5, 25.4, 12.4, 0.3, 'stone');                                   // mercado 25 × 12
  b(CI, -80, -15.4, 3.2, 8, 2.8, 0.3, 'wood'); [-83.6, -76.4].forEach(x => b(CI, x, -16.4, -1.4, 0.4, 0.4, 4.7, 'wood')); [-94, -90].forEach(x => b(CI, x, -14.05, -0.8, 1.6, 0.3, 2.8, 'dark'));
  b(CI, -91.5, -16, 3, 5, 4, 0.14, 'blue'); [-93.8, -89.2].forEach(x => b(CI, x, -17.8, -1.4, 0.2, 0.2, 4.5, 'wood'));                                                            // toldo azul
  b(CI, -73, -5, 2.9, 1.8, 5, 0.14, 'red'); [-7.3, -2.7].forEach(n => b(CI, -72.2, n, -1, 0.2, 0.2, 4, 'wood'));
  c(CI, -71, -14.4, -1, 1.7, 1.9, 'stone');                                                                                                                                       // pozo del mercado, est.
  b(CI, -43.2, -28.6, -0.7, 1.7, 1.6, 1.7, 'wood'); plank(CI, [-68.8, -23.6, 2.6], [-75.9, -24.2, 4.6], 0.9, 0.35, 'wood'); plank(CI, [-92.4, -2.4, 6], [-95, 3, 7.5], 0.9, 0.35, 'wood'); plank(CI, [-88.6, -2.4, 6], [-91.4, 3.4, 7.5], 0.4, 0.3, 'wood');
  plank(CI, [-98.6, 9.6, 7.5], [-104.6, 10.6, 9.6], 4.6, 0.4, 'white');                                                                                                          // la fachada, ya caída
  [-3, 3].forEach(d => b(CI, -41.5, -16.4 + d, -0.6, 1.2, 1.2, 5.2, 'stone')); b(CI, -41.5, -16.4, 4.6, 1.4, 7.6, 0.8, 'red');                                                          // Puerta de los Toldos, est.
  // Torre del Vigía: 28 m
  const TX = -110, TN = 26; b(CI, TX, TN, -0.8, 11, 11, 14.8, 'adobe'); b(CI, TX, TN, 14, 9, 9, 9, 'white'); b(CI, TX, TN, 23, 7, 7, 5, 'red'); [[11.4, 13.6], [9.4, 22.6], [7.4, 27.6]].forEach(([w, h]) => b(CI, TX, TN, h - 0.05, w, w, 0.4, 'stone')); [2, 6, 10, 17, 24.6].forEach((h, i) => b(CI, TX + 1, i < 3 ? 31.5 : i < 4 ? 30.5 : 29.5, h, 1, 0.3, 1.8, 'dark'));
  // acueducto: pilares sobre el trazado del plano
  const AQ = [[-58.3, 36, 10.2], [-53.6, 41.4, 12], [-48.8, 46.9, 14], [-44, 52.7, 16.2]]; AQ.forEach(([x, n, h]) => { b(CI, x, n, h - 1.2, 3, 5.6, 1.2, 'stone', 0.71); b(CI, x, n, -0.6, 2, 2.4, h - 0.6, 'adobe', 0.71); });
  plank(CI, [-39.4, 58.4, 18], [-36, 62, 18], 3, 1, 'stone'); b(CI, -33.2, 62, 17, 6.6, 3, 1, 'stone'); [-36.4, -32].forEach(x => b(CI, x, 62, 12, 1.8, 2.4, 5, 'adobe'));

  // ================= ACANTILADOS
  b(AC, -127, 32.6, -0.8, 3.4, 3.4, 0.9, 'wood'); [-1.5, 1.5].forEach(u => [-1.5, 1.5].forEach(v => b(AC, -127 + u, 32.6 + v, 0, 0.3, 0.3, 11.6, 'wood'))); b(AC, -127, 32.6, 11.4, 3.6, 3.6, 0.3, 'wood'); b(AC, -127, 35.6, 8.7, 2.6, 3.2, 0.3, 'wood');
  b(AC, -91.8, 109, 18.6, 4, 4, 0.4, 'stone', -0.55); b(AC, -91, 107.2, 19, 2.6, 2, 2.6, 'dark', -0.55);                                                                          // boca del Nido
  b(AC, -56.4, 98, -0.4, 3, 3.4, 4, 'dark');                                                                                                                                    // salida tras el Templo

  // ================= CASCADAS
  c(CA, 87, 68.4, 14.6, 2.2, 0.6, 'bronze'); b(CA, 87, 70.4, 14.7, 3.6, 2.6, 0.5, 'stone'); b(CA, 105, 45.6, 7, 6, 1.6, 4, 'dark'); plank(CA, [89, 33.5, 6], [89, 42.6, 10], 1.1, 0.4, 'stone');
  b(CA, 89, 42.6, 5.6, 1, 1, 4.1, 'stone');
  // Canal: 70 m por el trazado del plano, sobre pilares
  const CN = [[26, 58.4, 29], [31.5, 57.6, 25], [37, 56, 18.5], [47, 49, 11.5], [58, 40, 6.6], [67, 31, 3.4], [76, 22, 0.8], [88, 8, -1.6]]; for (let i = 1; i < CN.length; i++) { plank('canal', CN[i - 1], CN[i], 4, 0.5, 'bronze'); if (i > 2 && i < 6) b('canal', CN[i][0], CN[i][1], T(CN[i][0], CN[i][1]) - 0.5, 1.6, 1.6, CN[i][2] - T(CN[i][0], CN[i][1]) + 0.1, 'adobe', 0.7); }
  // Acueducto del Alba: del canto de la cuarta terraza al Santuario
  const ALB = smooth(PL.alba, 0, 5), alH = i => mix(36, 48, i / (ALB.length - 1)); for (let i = 1; i < ALB.length; i++) { const a = ALB[i - 1], q = ALB[i]; plank('alba', [...a, alH(i - 1)], [...q, alH(i)], 3.6, 1.2, 'white'); if (i % 2 === 0) { const g = T(q[0], q[1]); if (alH(i) - g > 2) b('alba', q[0], q[1], g - 0.5, 2, 2, alH(i) - g - 0.4, 'stone', 0.6); } }

  // ================= CÁMARAS
  const room = (x, n, h, w, d, t, name) => { b(SU, x, n, h - 0.6, w, d, 0.6, 'adobe', 0, { sala: name }); [[0, d / 2, w, 0.5], [0, -d / 2, w, 0.5], [w / 2, 0, 0.5, d], [-w / 2, 0, 0.5, d]].forEach(q => b(SU, x + q[0], n + q[1], h, q[2], q[3], Math.min(t, 3), 'rock')); };
  room(-32, -70, -8, 30, 6, 5); room(-64, -56, -14, 26, 5, 5); room(-84, -36, -18, 14, 14, 14); room(18, -22, -12, 24, 18, 12); room(56, 6, -24, 34, 26, 9);
  tube(SU, [[-19, -73, -6.6], [-18, -77.5, -6.4]], 1.4, 'rock2'); tube(SU, [[-47, -68, -8], [-52, -60, -13]], 1.4, 'rock2'); tube(SU, [[-77, -54, -14], [-83, -44, -17]], 1.4, 'rock2'); tube(SU, [[-84, -30, -5], [-83, -9, 0]], 1.4, 'rock2');
  tube(SU, [[-17, -68, -8], [2, -40, -10], [7, -24, -11]], 1.4, 'rock2'); tube(SU, [[24, -13, -10.6], [16, 10, -19], [4, 48, -20.5], [0, 53, -18]], 1.4, 'gold'); tube(SU, [[30, -20, -12], [40, -8, -20], [44, 0, -23]], 1.4, 'rock2'); tube(SU, [[72, 12, -22.6], [84, 20, -12], [92, 27, 0], [94, 30, 6]], 1.4, 'rock2');
  [[12, -26], [20, -18], [25, -27]].forEach(([x, n], i) => b(SU, x, n, -12 + i * 1.8, 3.4, 3.4, 0.5, 'wood')); for (let i = 0; i < 5; i++) { b(SU, -74 + i * 5, -54.6 + (i % 2) * -2.8, -14, 1.6, 1.2, 3, 'bronze'); } for (let i = 0; i < 5; i++) b(SU, -88 + (i % 2) * 7, -40 + i * 2, -18 + i * 2.3, 3, 3, 0.5, 'stone');
  [[48, 0], [54, 8], [62, 2], [66, 12]].forEach(([x, n]) => { c(SU, x, n, -24, 0.4, 1.2, 'white'); c(SU, x, n, -22.8, 1.3, 0.5, 'blue', 0.5); });

  // ================= SANTUARIO: 22 m de diámetro, de +48 a +62
  c(SA, 0, 148, 47, 11, 1, 'white'); c(SA, 0, 148, 47.95, 10.4, 0.1, 'gold'); c(SA, 0, 148, 48, 1.8, 14, 'gold', 1.1);
  for (let i = 0; i < 36; i++) { const a = i * Math.PI / 6 + 1.2, h = 48.4 + i * 13 / 35, v = Math.floor(i / 12), r = 8.7; b(SA, r * Math.sin(a), 148 + r * Math.cos(a), h - 0.4, 2.5, 2, 0.4, ['stone', 'gold', 'blue'][v], a); plank(SA, [1.2 * Math.sin(a), 148 + 1.2 * Math.cos(a), h - 0.5], [8.4 * Math.sin(a), 148 + 8.4 * Math.cos(a), h - 0.3], 0.35, 0.3, 'bronze'); }

  // ================= TEMPLO: cuerpo exterior con las medidas de la sección
  [[37, 0, 12], [30, 12, 12], [26, 24, 10], [16, 34, 8]].forEach(([r, h, t], i) => {
    b('cuerpo', 0, 62, h - (i ? 0 : 0.6), r * 2, r * 2, t + (i ? 0 : 0.6), i % 2 ? 'adobe' : 'stone'); b('cuerpo', 0, 62, h + t - 1, r * 2 + 1, r * 2 + 1, 0.85, 'gold'); b('cuerpo', 0, 62, h - (i ? 0 : 0.6), r * 2 + 0.8, r * 2 + 0.8, i ? 1 : 1.6, 'adobe');
    const m = Math.round(r / 5), st = 2 * r / m; for (let q = 0; q <= m; q++) for (const s of [-1, 1]) { const u = -r + 1 + q * (2 * r - 2) / m; if (!(i === 0 && s < 0 && Math.abs(u) < 7)) b('cuerpo', u, 62 + s * r, h, 1.6, 0.7, t - 0.9, 'white'); b('cuerpo', s * r, 62 + u, h, 0.7, 1.6, t - 0.9, 'white'); }
  });
  b('cuerpo', 0, 24.6, 0, 7, 0.9, 8.4, 'dark'); [-4.6, 4.6].forEach(x => b('cuerpo', x, 24, 0, 2.2, 2.6, 9.4, 'red')); b('cuerpo', 0, 24, 9.4, 12.6, 3, 1.4, 'gold');                       // Puerta de los Discos
  for (let i = 0; i < 14; i++) b('cuerpo', 0, 13.5 + i * 0.75 + (10.5 - i * 0.75) / 2, i * 0.09 - 0.3, 14, 10.5 - i * 0.75, 0.39, i % 2 ? 'adobe' : 'stone');                                 // 14 peldaños, est. altura
  [-9, 9].forEach(x => { b('cuerpo', x, 16, -0.5, 5, 6, 2, 'red'); b('cuerpo', x, 16.4, 1.5, 3.4, 3.6, 1.8, 'stone'); b('cuerpo', x, 16.8, 3.3, 2.8, 2, 3.2, 'stone'); [-1.8, 1.8].forEach(u => b('cuerpo', x + u, 16.4, 3.2, 0.9, 1.2, 3.1, 'adobe')); c('cuerpo', x, 16.8, 6.5, 1, 2.1, 'stone', 1.15); b('cuerpo', x, 16.8, 8.5, 2.6, 2.4, 0.5, 'gold'); });                                              // colosos, 9 m

  // ================= pasos entre zonas
  Object.values(PASOS).forEach(([a, q]) => { plank('pasos', a, q, 2.6, 0.5, 'stone'); [0.3, 0.6].forEach(t => { const x = mix(a[0], q[0], t), n = mix(a[1], q[1], t), h = mix(a[2], q[2], t), g = T(x, n); if (h - g > 0.5) b('pasos', x, n, g - 0.4, 1.6, 1.6, h - g, 'adobe', Math.atan2(q[0] - a[0], q[1] - a[1])); }); });

  // ================= rutas de detalle: [x, n, h, acción, {g hueco, l repisa}]
  const R = {
    'Puente roto': { z: E, c: '#ffd21f', p: [[0, -113, 0, 'inicio'], [0, -103, 0, 'andar'], [0, -100, 0, 'salto', { g: 2 }], [0, -94, 0, 'andar'], [0, -90.7, -2, 'salto', { g: 2.4 }], [0, -87, 0, 'viga'], [0, -81, 0, 'andar'], [0, -77, 0, 'salto', { g: 3 }], [0, -67.4, 0.25, 'andar']] },
    'Tejados a la torre': { z: CI, c: '#ffd21f', p: [[-42.4, -33.4, 0, 'inicio'], [-43.2, -28.6, 1, 'vault'], [-45.8, -28.4, 3, 'trepar'], [-55, -25.8, 3, 'andar'], [-60.2, -24.4, 2.6, 'salto', { g: 3.4 }], [-68.6, -23.6, 2.6, 'andar'], [-76.2, -24.2, 4.6, 'viga'], [-79.6, -20.2, 4.6, 'andar'], [-79.6, -16.1, 3.5, 'salto', { g: 2.6 }], [-79.6, -13.2, 6, 'trepar'], [-92.4, -2.9, 6, 'andar'], [-95, 3.4, 7.5, 'viga'], [-98.4, 9.5, 7.5, 'andar'], [-105, 10.7, 9.6, 'viga'], [-107.5, 15.2, 9.6, 'andar'], [-107.5, 19.6, 9.6, 'salto', { g: 2.8, l: 1 }], [-112, 19.6, 11.8, 'trepar', { l: 1 }], [-116.4, 24, 11.8, 'pared', { g: 5, l: 1 }], [-116.4, 26.4, 14, 'trepar', { l: 1 }], [-112, 21, 14, 'andar'], [-112, 20.7, 16.2, 'trepar', { l: 1 }], [-107, 20.7, 16.2, 'lateral', { l: 1 }], [-107.4, 20.7, 18.6, 'trepar', { l: 1 }], [-110.2, 20.7, 18.6, 'barra', { l: 1 }], [-112, 20.7, 20.8, 'trepar', { l: 1 }], [-110, 21.9, 23, 'trepar'], [-105.9, 23.2, 23, 'andar'], [-105.7, 26, 25.4, 'trepar', { l: 1 }], [-107.4, 26, 28, 'trepar']] },
    'Cornisa del Viento': { z: AC, c: '#ffd21f', p: [[-127, 37, 9, 'inicio'], [-128.8, 45.4, 11.2, 'trepar', { l: 1 }], [-126.8, 50.6, 11.2, 'lateral', { l: 1 }], [-126, 52.6, 13.4, 'trepar', { l: 1 }], [-124.8, 56.2, 13.4, 'salto', { g: 2, l: 1 }], [-124, 58, 15.6, 'trepar', { l: 1 }], [-121.2, 64.4, 15.6, 'pared', { g: 5.2, l: 1 }], [-118.4, 70.4, 17.8, 'trepar', { l: 1 }], [-115.8, 75.8, 17.8, 'salto', { g: 3, l: 1, hoy: 'La pasarela, ya descolgada' }], [-114.2, 81.4, 20, 'trepar', { l: 1 }], [-112.4, 87.6, 20, 'pared', { g: 4.6, l: 1 }], [-111.4, 90.4, 22, 'trepar', { l: 1 }], [-108.6, 91.4, 24, 'trepar'], [-108.4, 87, 24, 'andar'], [-107.8, 84.6, 26.4, 'trepar', { l: 1 }], [-106.4, 79, 26.4, 'pared', { g: 4, l: 1 }], [-105.8, 77.4, 28.8, 'trepar', { l: 1 }], [-106.6, 80.4, 28.8, 'barra', { l: 1 }], [-107, 81.8, 31.2, 'trepar', { l: 1 }], [-107.6, 84.8, 31.2, 'salto', { g: 1.4, l: 1 }], [-107.4, 86.2, 33.4, 'trepar', { l: 1 }], [-104.6, 89, 34, 'andar']] },
    'Terrazas': { z: CA, c: '#ffd21f', p: [[96, -5, -9, 'inicio'], [92, 6, -8, 'vault', { l: 1 }], [91, 10, -8, 'andar', { l: 1 }], [91.6, 12, -7.5, 'poste', { l: 1 }], [91.4, 14.2, -7, 'poste', { l: 1 }], [91.6, 16.6, -6.6, 'poste', { l: 1 }], [92.6, 22, -4.4, 'trepar', { l: 1 }], [87.4, 22.2, -4.4, 'pared', { g: 3.2, l: 1 }], [87.2, 22.4, -2, 'trepar', { l: 1 }], [91.6, 22.4, -2, 'lateral', { l: 1 }], [91.8, 22.5, 0.4, 'trepar', { l: 1 }], [88.4, 22.5, 0.4, 'salto', { g: 1.4, l: 1 }], [88.2, 22.6, 2.8, 'trepar', { l: 1 }], [88.4, 22.8, 5, 'trepar', { l: 1 }], [88.6, 25.6, 6, 'trepar'], [89, 33.6, 6, 'andar'], [89, 42.4, 10, 'viga'], [85.6, 43.4, 10, 'salto', { g: 2.2, l: 1 }], [85.4, 44.6, 12.4, 'trepar', { l: 1 }], [90.6, 44.6, 12.4, 'lateral', { l: 1 }], [90.6, 45, 14.6, 'trepar', { l: 1 }], [87, 68, 15, 'andar'], [87, 70.2, 20, 'ascensor'], [83.6, 70.3, 20, 'salto', { g: 1.4, l: 1 }], [78.6, 70.4, 20.6, 'pared', { g: 3, l: 1 }], [78.6, 70.6, 22.8, 'trepar', { l: 1 }], [81.4, 70.6, 22.8, 'barra', { l: 1 }], [81.6, 71, 25, 'trepar', { l: 1 }], [82, 74, 26, 'trepar'], [92, 81, 26, 'andar']] },
    'Acueducto al Templo': { z: CI, c: '#3ec6ff', p: [[-62, 28.6, 9, 'inicio'], [-59.6, 34.4, 10.2, 'trepar'], [-56.6, 38, 10.2, 'andar'], [-55, 39.8, 12, 'trepar'], [-52, 43.2, 12, 'andar'], [-50.4, 45, 14, 'trepar'], [-47.4, 48.6, 14, 'andar'], [-45.8, 50.6, 16.2, 'trepar'], [-42.6, 54.4, 16.2, 'andar'], [-38.8, 59, 18, 'pared', { g: 4.4 }], [-30.6, 62, 18, 'andar']] },
    'Obeliscos': { z: E, c: '#c07bff', p: OB.map(([x, n], i) => [x, n, OH[i], i ? 'poste' : 'inicio']) }
  };
  // repisas de ruta: cada una entra en la pared que tiene detrás (nunca queda en el aire)
  Object.values(R).forEach(q => q.p.forEach(([x, n, h, a, o]) => {
    if (!o || !o.l) return; const col = a === 'barra' ? 'gold' : 'stone';
    if (q.z === CI) { b(CI, x, n, h - 0.4, 2, 1.8, 0.4, col); return; }
    const y = h - 0.4, g = T(x, n); if (h - g < 3 && g < h) { b(q.z, x, n, g - 0.6, 1.9, 1.9, h - g + 0.6, col); return; }
    let best = 1e9, dir = 0; for (let k = 0; k < 24; k++) { const an = k * Math.PI / 12; for (let t = 0; t < 9; t += 0.3) if (T(x + t * Math.sin(an), n + t * Math.cos(an)) > h) { if (t < best) { best = t; dir = an; } break; } }
    best = Math.min(best, 8); const L = best + 1.8; b(q.z, x + (L / 2 - 0.9) * Math.sin(dir), n + (L / 2 - 0.9) * Math.cos(dir), y, 2, L, 0.4, col, dir);
  }));
  // Discos del Sol: espejo de 4 m en su bastidor
  const disco = (z, x, n, h, giro) => { c(z, x, n, h - 0.3, 2.3, 0.5, 'gold'); [-2.2, 2.2].forEach(u => b(z, x + u * Math.cos(giro), n - u * Math.sin(giro), h, 0.35, 0.35, 2.6, 'bronze', giro)); P.push({ z, k: 'd', x, n, h: h + 2.4, r: 2, giro, c: '#ffd45a' }); };
  disco(CI, -110, 26.6, 28, 1.3); disco(AC, -104, 90, 34, 1.8); disco(CA, 94, 82, 26, 4.5);

  // ================= puntos: [zona, letra, x, n, h, nombre, tipo, ubicación]   tipo p lugar · s secreto · e acontecimiento · m mecanismo   ubicación: P plano, E estimada
  const M = [
    [E, 'A', 0, -150, 1, 'Mirador del Origen', 'p', 'P'], [E, 'B', 10, -119, 2.6, 'Campamento de Bruno', 'p', 'P'], [E, 'C', 0, -90, -1.5, 'El puente cae', 'e', 'P'], [E, 'D', 0, -48, 4, 'Foro y fuente seca', 'p', 'P'], [E, 'E', -20, -15, 3, 'Los Obeliscos', 'p', 'E'], [E, 'F', 46, -26, 2, 'Anfiteatro', 'p', 'P'], [E, 'G', -18, -76, -4, 'Boca de las cámaras', 'p', 'P'], [E, 'H', 23.4, -53.3, 6, 'Reliquia en la columna', 's', 'E'],
    [CI, 'A', -90.5, 0.4, 6.8, 'Vigas del mercado', 'p', 'E'], [CI, 'B', -110, 26, 31, 'Torre del Vigía · Disco A', 'm', 'P'], [CI, 'C', -101.6, 10, 8.6, 'La fachada que cae', 'e', 'E'], [CI, 'D', -71, -14.4, 1, 'Pozo a las cámaras', 'p', 'E'], [CI, 'E', -91.5, -16, 3.2, 'Casa del toldo azul', 's', 'E'], [CI, 'F', -58.3, 36, 10.2, 'Acueducto al Templo', 'p', 'P'], [CI, 'G', -79.7, -25, 4.8, 'Veletas', 'm', 'E'], [CI, 'H', -123.8, -25.6, 6, 'Huida de la Urraca', 'p', 'E'], [CI, 'I', -41.5, -16.4, 5.4, 'Puerta de los Toldos', 'p', 'E'], [CI, 'J', -86, -8, 6, 'Mercado', 'p', 'P'], [CI, 'K', -100.8, 41, 5, 'Escalera del Vigía', 'p', 'E'],
    [AC, 'A', -127, 33, 11, 'Montacargas', 'm', 'E'], [AC, 'B', -122.4, 61.4, 16, 'Cornisa del Viento', 'p', 'P'], [AC, 'C', -117, 73, 18, 'La pasarela se suelta', 'e', 'E'], [AC, 'D', -104, 90, 38, 'Disco B', 'm', 'P'], [AC, 'E', -91.4, 108.4, 20.5, 'El Nido', 's', 'P'], [AC, 'F', -56, 98, 3, 'Salida tras el Templo', 'p', 'P'],
    [CA, 'A', 103, -6, -3, 'Lago', 'p', 'P'], [CA, 'B', 88.6, 26, 6, 'Primera terraza', 'p', 'E'], [CA, 'C', 87, 69.4, 15.5, 'Rueda y losa que sube', 'm', 'E'], [CA, 'D', 112, 62, 15, 'Cueva (bajo la terraza)', 's', 'P'], [CA, 'E', 94, 82, 30, 'Disco C', 'm', 'P'], [CA, 'F', 81, 107.6, 40, 'Acueducto del Alba', 'p', 'P'], [CA, 'G', 104, 96, 27, 'Fuente del río', 'p', 'P'], [CA, 'H', 58, 40, 6.8, 'El Canal', 'e', 'P'], [CA, 'I', 80, -19.5, -3, 'Senda del anfiteatro', 'p', 'E'],
    [SU, 'A', -32, -70, -4, 'Galería de los Nombres', 'p', 'E'], [SU, 'B', -64, -56, -10, 'La Prensa', 'm', 'E'], [SU, 'C', -84, -36, -7, 'El Reloj de Arena', 'm', 'E'], [SU, 'D', 18, -22, -7, 'La Cisterna', 'm', 'E'], [SU, 'E', 56, 6, -19, 'El Lago ciego', 'p', 'E'], [SU, 'F', 9, 32, -19, 'Conducto al Templo', 's', 'E'], [SU, 'G', -18, -77, -5.5, 'Boca del cauce', 'p', 'P'], [SU, 'H', 94, 30, 6, 'Gruta de las cascadas', 'p', 'P'],
    [SA, 'A', 10, 148, 48.3, 'Llegada', 'p', 'P'], [SA, 'B', -8.4, 146, 50.4, 'Vuelta 1 · precisión y peso', 'p', 'E'], [SA, 'C', 8.6, 146, 54.6, 'Vuelta 2 · pared y vuelo', 'p', 'E'], [SA, 'D', -7, 143, 59.4, 'Vuelta 3 · todo a la vez', 'p', 'E'], [SA, 'E', 0, 148, 62, 'Corona del Alba', 'm', 'P']];

  // ================= medidas: [zona, tipo, a, b, texto, origen]   origen: 1 escrita en el PDF · 2 medida en el plano a escala · 0 estimada
  const cota = (z, x, n, h0, h1, t, o) => [z, 'v', [x, n, h0], [x, n, h1], t, o], largo = (z, a, q, t, o) => [z, 'l', a, q, t, o];
  const MD = [
    largo('todo', [-150, -184, 2], [150, -184, 2], '300 m', 1), largo('todo', [160, -172, 2], [160, 176, 2], '350 m', 1), cota('todo', 0, 148, 0, 62, '+62', 1), cota('todo', -104, 90, 0, 34, '+34', 1), cota('todo', 0, 62, 0, 42, '+42', 1), cota('todo', 116, 100, 0, 36, '+36', 1), cota('todo', -110, 26, 0, 28, '+28', 1),
    largo('todo', [0, -48, 5], [-86, -8, 7], 'Foro–Mercado 95 m', 2), largo('todo', [0, -48, 5], [103, -6, 1], 'Foro–Lago 111 m', 2), largo('todo', [0, -48, 5], [0, 25, 5], 'Foro–Templo 73 m', 2), largo('todo', [0, -150, 4], [0, -48, 5], 'Mirador–Foro 102 m', 2),
    largo('ext', [5, -113, 1.5], [5, -67, 1.5], 'Puente 46 m', 1), largo('ext', [-20, -48, 1.6], [20, -48, 1.6], 'Foro Ø 40 m', 2), largo('ext', [-14, -101, 1], [-14, -79, 1], 'Cauce 22 m', 2), cota('ext', 9, 16.8, 0, 9, 'Coloso 9 m', 1), cota('ext', -8, -90, -7, 0, '−7', 1), largo('ext', [31, -45.6, 1], [61, -45.6, 1], 'Anfiteatro 30 m', 2),
    cota('ciudad', -118, 34, 0, 28, 'Torre 28 m', 1), largo('ciudad', [-131, -52, 1], [-43, -52, 1], '88 m', 2), largo('ciudad', [-37, -47, 1], [-37, 34, 1], '81 m', 2), largo('ciudad', [-98.5, -1.4, 7], [-73.5, -1.4, 7], 'Mercado 25 m', 2), cota('ciudad', -42.6, -20, 0, 3, 'Tejado ≈3 m', 0), cota('ciudad', -131, 26, 0, 9, 'Tejado ≈9 m', 0),
    cota('acant', -133, 50, 0, 9, 'Repisa +9', 0), cota('acant', -114, 98, 0, 24, 'Pared +24', 0), cota('acant', -99, 104, 0, 34, 'Disco B +34', 1), largo('acant', [-131, 44, 12], [-108, 92, 25], 'Cornisa ≈53 m', 0), cota('acant', -146, 60, -30, 0, 'Vacío −30', 1),
    cota('casc', 80, -2, -9, 0, 'Fondo −9', 1), cota('casc', 126, 34, 0, 6, 'Terraza +6', 0), cota('casc', 126, 58, 0, 15, 'Terraza +15', 0), cota('casc', 124, 78, 0, 26, 'Terraza +26', 0), cota('casc', 116, 101, 0, 36, 'Terraza +36', 1), largo('casc', [84, -27, 1], [122, -27, 1], 'Lago 38 m', 2), largo('casc', [40, 58, 20], [88, 11, 1], 'Canal 70 m', 2),
    cota('cam', -48.5, -73.5, -8, 0, '−8', 1), cota('cam', -78, -59.5, -14, 0, '−14', 1), cota('cam', -92, -44, -18, 0, '−18', 1), cota('cam', 31, -32, -12, 0, '−12', 1), cota('cam', 74, -8, -24, 0, '−24', 1), largo('cam', [39, 20.5, -24], [73, 20.5, -24], '34 m', 1), largo('cam', [6, -32.6, -12], [30, -32.6, -12], '24 m', 1),
    largo('templo', [-37, 24, -34], [37, 24, -34], '74 m', 1), cota('templo', 39, 24, 0, 12, '+12', 2), cota('templo', 32, 31, 12, 24, '+24', 2), cota('templo', 27.5, 35, 24, 34, '+34', 2), cota('templo', 17.5, 45, 34, 42, '+42', 1), cota('templo', -40, 24, -17, 0, '−17', 1), cota('templo', -42, 24, -32, 0, '−32', 1),
    largo('sant', [-11, 136, 48.4], [11, 136, 48.4], 'Ø 22 m', 1), cota('sant', 12.6, 142, 48, 62, '+48 a +62', 1), cota('sant', -17, 140, 0, 48, 'Aguja 48 m', 1)
  ];
  root.REGION = { PASOS, P, M, R, C, PL, G, T, MD, smooth, mix, agua, ancho, nivel, borde4, RL, RT, S0, inD };
  if (typeof module !== 'undefined') module.exports = root.REGION;
})(typeof window !== 'undefined' ? window : globalThis);
