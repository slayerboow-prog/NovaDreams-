// RUINAS OLVIDADAS · datos de diseño de la región (metros). x = este, n = norte, h = altura.
// Los usan el visor 3D, los planos de zona y la comprobación de rutas (comprobar_rutas.js).
(function (root) {
  const P = [], C = { sand: '#d9b67c', stone: '#ead2a0', gold: '#e8b62a', red: '#b5562f', adobe: '#dfc08a', white: '#f1e4c6', rock: '#94683f', rock2: '#7a5432', wood: '#8a5c34', dark: '#4a3527', water: '#2f86b0', bronze: '#a8763a', blue: '#4fb6e8', green: '#6f8f4a' };
  const b = (z, x, n, h, w, d, t, c, r, o) => P.push(Object.assign({ z, k: 'b', x, n, h, w, d, t, c: C[c] || c, r: r || 0 }, o));      // caja: base en h, altura t
  const c = (z, x, n, h, r, t, col, r2, o) => P.push(Object.assign({ z, k: 'c', x, n, h, r, t, c: C[col] || col, r2: r2 === undefined ? r : r2 }, o)); // cilindro
  const poly = (z, pts, h, t, col, o) => P.push(Object.assign({ z, k: 'p', pts, h, t, c: C[col] || col }, o));
  const tube = (z, pts, r, col, o) => P.push(Object.assign({ z, k: 't', pts, r, c: C[col] || col }, o));
  const E = 'ext', CI = 'ciudad', AC = 'acant', CA = 'casc', SU = 'cam', SA = 'sant', T = 'templo';

  // ---------- isla (la orilla sur y la norte, separadas por el cauce)
  const sur = [[-150, -112], [-112, -124], [-60, -148], [0, -172], [48, -160], [92, -128], [122, -100], [112, -72], [88, -78], [44, -97], [0, -100.5], [-44, -96.5], [-92, -108]];
  const nor = [[-150, -92], [-92, -88], [-44, -76], [0, -79.5], [38, -75.5], [66, -60], [82, -40], [84, 4], [84, 98], [104, 118], [60, 132], [34, 166], [0, 176], [-34, 162], [-62, 128], [-108, 112], [-140, 66], [-148, 10], [-142, -50]];
  const este = [[104, 118], [84, 98], [84, 104], [104, 104], [122, 84], [122, -30], [100, -52], [100, -62], [112, -72], [122, -100], [146, -40], [148, 20], [138, 78]];
  poly('base', sur, -34, 34, 'sand'); poly('base', nor, -34, 34, 'sand'); poly('base', este, -34, 36, 'rock');
  tube('base', [[-150, -100, -8.6], [-92, -98, -8.6], [-44, -86, -8.6], [0, -90, -8.6], [40, -86, -8.6], [74, -70, -8.6], [92, -44, -8.6]], 11, 'rock2', { flat: 1 });
  tube('agua', [[-150, -100, -3], [-92, -98, -3], [-44, -86, -3], [0, -90, -3], [40, -86, -3], [74, -70, -3], [92, -44, -3]], 11.5, 'water', { flat: 1, w: 1 });

  // ---------- ruinas exteriores
  c(E, 0, -150, 0, 6, 0.3, 'stone'); b(E, -4, -156, 0, 1.4, 1.4, 6, 'stone'); b(E, 4, -156, 0, 1.4, 1.4, 6, 'stone'); b(E, 0, -156, 6, 10.5, 1.6, 1.2, 'red');
  b(E, 12, -118, 0, 6, 4, 2.6, 'red'); b(E, 7, -124, 0, 2, 2, 1, 'wood'); b(E, -7, -112, 0, 0.6, 0.6, 7, 'wood');
  [[-108.5, 7], [-98.2, 6.2], [-89.4, 5.6], [-81.6, 5.6]].forEach(([n, d], i) => { b(E, 0, n, -1, 4.6, d, 1, 'stone'); if (i) b(E, 0, n, -8.6, 3.6, 2.2, 7.6, 'adobe'); });
  c(E, 0, -48, 0, 20, 0.25, 'stone'); c(E, 0, -48, 0.25, 15, 0.1, 'red'); c(E, 0, -48, 0.3, 14, 0.1, 'stone'); c(E, 0, -48, 0, 4.4, 1, 'adobe'); c(E, 0, -48, 1, 1, 3, 'stone');
  for (let i = 0; i < 14; i++) { const a = i * Math.PI / 7 + 0.22, t = [6, 6, 2.4, 6, 4.2, 6, 1.4][i % 7]; c(E, 24 * Math.sin(a), -48 + 24 * Math.cos(a), 0, 0.7, t, 'stone'); }
  for (let i = 0; i < 6; i++) for (let s = 0; s < 11; s++) { const a = -Math.PI / 2 + (s + 0.5) * Math.PI / 11, r = 8 + i * 1.7; b(E, 46 + r * Math.sin(a), -30 + r * Math.cos(a), 0, 2 * r * Math.tan(Math.PI / 22) + 0.1, 1.7, 0.75 * (i + 1), i % 2 ? 'stone' : 'adobe', -a); }
  c(E, 46, -30, 0, 6.4, 0.3, 'stone');
  const OB = [[-12, -19], [-14.2, -18], [-16.6, -18.6], [-18.8, -17.4], [-21, -18.4], [-23.4, -17.6], [-25.4, -16], [-27.8, -15.2], [-27.2, -12.8], [-25, -11.6], [-22.8, -12.6], [-20.4, -11.6], [-18.2, -10.4], [-15.8, -11], [-13.6, -10], [-11.4, -11]];
  OB.forEach(([x, n], i) => c(E, x, n, 0, 0.5, [1, 1.3, 1.6, 2, 2.2, 2.6, 2.8, 3, 3.2, 3, 2.8, 2.6, 2.2, 2, 1.6, 1.2][i], i % 4 ? 'stone' : 'gold'));

  // ---------- ciudad antigua: 6 × 5 manzanas; calles de 3 m
  const RO = [[3, 4.5, 6, 4.5, 3, 3], [6, 4.5, 6, 6, 4.5, 3], [6, 7.5, 0, 0, 6, 4.5], [9, 8, 7.5, 6, 6, 4.5], [9, 0, 9, 8, 7.5, 9]];
  const cx = i => -126 + i * 15, cn = j => -42 + j * 17;
  RO.forEach((r, j) => r.forEach((h, i) => { if (!h) return; const col = ['white', 'adobe', 'red', 'white', 'adobe'][(i * 2 + j) % 5]; b(CI, cx(i), cn(j), 0, 12, 14, h, col); b(CI, cx(i), cn(j) + 6.8, h, 12, 0.4, 0.5, col); b(CI, cx(i) + (i % 2 ? 3 : -3), cn(j) - 7.2, 0, 1.4, 0.4, 2.2, 'dark'); if ((i + j) % 3 === 0) b(CI, cx(i) - 3.2, cn(j) + 3.6, h, 3.6, 4, 2.3, 'white'); }));
  for (let i = 0; i < 5; i++) b(CI, cx(2) - 4 + i * 5.6, cn(2) + (i % 2 ? 3 : -3), 2.9, 4.6, 4.6, 0.15, i === 2 ? 'blue' : 'red');
  [-3, 3].forEach(d => { b(CI, cx(2) + 7.5, cn(2) + d, 5.4, 27, 0.5, 0.4, 'wood'); });
  c(CI, cx(3) - 2, cn(2), 0, 1.7, 1, 'stone');                                  // pozo del mercado
  b(CI, cx(1), cn(4), 0, 11, 11, 14, 'adobe'); b(CI, cx(1), cn(4), 14, 9, 9, 9, 'white'); b(CI, cx(1), cn(4), 23, 7, 7, 5, 'red'); [-1, 1].forEach(s => [-1, 1].forEach(u => b(CI, cx(1) + s * 2.7, cn(4) + u * 2.7, 28, 0.6, 0.6, 3, 'stone'))); b(CI, cx(1), cn(4), 31, 7.4, 7.4, 0.6, 'gold');
  [2.4, 4.8, 7.2, 9.6, 11.8].forEach((h, i) => b(CI, cx(1) + (i % 2 ? 3 : -2), cn(4) - 6, h - 0.3, 4, 1.2, 0.3, 'stone')); [16.2, 18.6, 20.8].forEach((h, i) => b(CI, cx(1) + (i % 2 ? 2.4 : -2), cn(4) - 5, h - 0.3, 3.6, 1.1, 0.3, 'stone')); b(CI, cx(1), cn(4) - 4, 24.9, 3, 1.1, 0.3, 'stone'); b(CI, cx(1), cn(4) - 3.7, 26.5, 7.4, 0.5, 0.3, 'gold'); b(CI, -51, -34.7, 0, 1.4, 1, 1, 'wood');
  [[-46.4, 38.5, 10.2], [-43.4, 43.2, 12], [-40.4, 47.9, 14], [-38.4, 53, 16.2]].forEach(([x, n, h]) => { b(CI, x, n, h - 1.2, 3, 4, 1.2, 'stone', -0.55); b(CI, x, n, 0, 1.8, 2, h - 1.2, 'adobe', -0.55); });

  // ---------- acantilados: la pared mira al oeste
  poly(AC, [[-146, 40], [-128, 44], [-118, 62], [-108, 84], [-92, 106], [-108, 112], [-140, 66]], 0, 9, 'rock');
  poly(AC, [[-128, 44], [-104, 42], [-78, 62], [-66, 88], [-64, 122], [-92, 106], [-108, 84], [-118, 62]], 0, 24, 'rock2');
  poly(AC, [[-112, 58], [-96, 58], [-80, 78], [-74, 108], [-88, 100], [-102, 82]], 24, 10, 'rock');
  c(AC, -104, 90, 34, 2.6, 0.5, 'gold'); c(AC, -98, 96, 17.5, 3, 5, 'dark'); b(AC, -52, 98, 0, 6, 6, 5, 'dark');
  b(AC, -127, 40, 0, 4, 4, 9, 'wood');

  // ---------- cascadas: tres terrazas y el lago
  poly(CA, [[84, 12], [122, 12], [126, 104], [84, 104]], -34, 40, 'rock'); poly(CA, [[84, 36], [122, 36], [126, 104], [84, 104]], 6, 9, 'rock2'); poly(CA, [[84, 60], [122, 60], [124, 104], [84, 104]], 15, 11, 'rock'); poly(CA, [[86, 84], [120, 84], [122, 104], [86, 104]], 26, 10, 'rock2');
  tube(CA, [[96, 20, 5.4], [96, 31, 10]], 0.9, 'stone');
  poly('agua', [[86, -22], [112, -26], [121, -4], [120, 11.5], [86, 11.5]], -3.2, 0.3, 'water', { w: 1 });
  poly('base', [[70, -78], [112, -76], [122, -28], [122, 12], [84, 12], [82, -40]], -34, 24.2, 'rock2'); poly('agua', [[80, -62], [104, -58], [112, -26], [86, -22]], -3.3, 0.3, 'water');
  poly(CA, [[84, -24], [112, -28], [122, -4], [122, 12], [84, 12]], -9.6, 0.5, 'rock2');
  [[11.4, -3, 9], [35.4, 6, 9], [59.4, 15, 11], [83.4, 26, 10]].forEach(([n, h, t]) => b('agua', 109, n, h, 13, 0.5, t, '#d8f3ff', 0, { w: 1 }));
  [[24, 6], [48, 15], [72, 26], [95, 36]].forEach(([n, h]) => b('agua', 109, n, h, 13, 23, 0.15, 'water', 0, { w: 1 }));
  c(CA, 94, 76, 26, 2.6, 0.5, 'gold'); b(CA, 113, 60.2, 15, 6, 1.2, 4, 'dark'); c(CA, 103, 60, 15, 2.4, 0.4, 'bronze');
  for (let i = 0; i < 9; i++) { const u = i / 8, x = 96 - 84 * u, n = 100 + 46 * u + 8 * Math.sin(u * Math.PI), h = 36 + 12 * u; b(CA, x, n, h - 1.4, 8.4, 3.4, 1.4, 'white', 0.45); b(CA, x, n, -20, 1.8, 1.8, h + 18.6, 'stone', 0.45); }

  // ---------- cámaras subterráneas (se ven al quitar el terreno)
  const room = (x, n, h, w, d, t, name) => { b(SU, x, n, h - 0.6, w, d, 0.6, 'adobe', 0, { sala: name }); [[0, d / 2, w, 0.5], [0, -d / 2, w, 0.5], [w / 2, 0, 0.5, d], [-w / 2, 0, 0.5, d]].forEach(q => b(SU, x + q[0], n + q[1], h, q[2], q[3], Math.min(t, 3), 'rock')); };
  room(-32, -70, -8, 30, 6, 5); room(-64, -56, -14, 26, 5, 5); room(-84, -36, -18, 14, 14, 14); room(18, -22, -12, 24, 18, 12); room(56, 6, -24, 34, 26, 9);
  tube(SU, [[-18, -73, -6], [-8, -78, -7.4]], 1.4, 'rock2'); tube(SU, [[-47, -68, -8], [-52, -60, -13]], 1.4, 'rock2'); tube(SU, [[-77, -54, -14], [-83, -44, -17]], 1.4, 'rock2'); tube(SU, [[-84, -30, -5], [-83, -9, 0]], 1.4, 'rock2');
  tube(SU, [[-17, -68, -8], [2, -40, -10], [7, -24, -11]], 1.4, 'rock2'); tube(SU, [[24, -13, -12], [16, 10, -18], [4, 44, -18]], 1.4, 'gold'); tube(SU, [[30, -20, -12], [40, -8, -20], [44, 0, -23]], 1.4, 'rock2'); tube(SU, [[72, 12, -23], [84, 18, -14], [90, 22, 5]], 1.4, 'rock2');
  [[12, -26], [20, -18], [25, -27]].forEach(([x, n], i) => b(SU, x, n, -12 + i * 1.8, 3.4, 3.4, 0.5, 'wood')); for (let i = 0; i < 5; i++) { b(SU, -74 + i * 5, -54.6 + (i % 2) * -2.8, -14, 1.6, 1.2, 3, 'bronze'); } for (let i = 0; i < 5; i++) b(SU, -88 + (i % 2) * 7, -40 + i * 2, -18 + i * 2.3, 3, 3, 0.5, 'stone');
  [[48, 0], [54, 8], [62, 2], [66, 12]].forEach(([x, n]) => { c(SU, x, n, -24, 0.4, 1.2, 'white'); c(SU, x, n, -22.8, 1.3, 0.5, 'blue', 0.5); });

  // ---------- santuario del Alba
  c(SA, 0, 148, -20, 26, 58, 'rock', 12); c(SA, 0, 148, 38, 12, 9.6, 'white'); c(SA, 0, 148, 47.6, 11, 0.4, 'stone'); c(SA, 0, 148, 48, 2, 14, 'gold', 1);
  for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4; c(SA, 9 * Math.sin(a), 148 + 9 * Math.cos(a), 48, 0.6, 6, 'white'); }
  for (let v = 0; v < 3; v++) { c(SA, 0, 148, 46.6 + v * 5, v ? 2.6 : 11.4, 0.7, 'bronze'); for (let i = 0; i < 12; i++) { const a = (i + v * 0.4) * Math.PI / 6, r = 15 + v * 0.6, h = 47.6 + v * 5 + (i % 3) * 0.5; b(SA, r * Math.sin(a), 148 + r * Math.cos(a), h, 3, 2.4, 0.5, ['stone', 'gold', 'blue'][v], a); tube(SA, [[2 * Math.sin(a), 148 + 2 * Math.cos(a), 46.9 + v * 5], [r * 0.55 * Math.sin(a), 148 + r * 0.55 * Math.cos(a), 46.9 + v * 5], [r * Math.sin(a), 148 + r * Math.cos(a), h]], 0.22, 'bronze'); } }

  // ---------- templo: cuerpo exterior (se corta para ver dentro)
  const TX = 0, TN = 62;
  [[37, 0, 12], [30, 12, 12], [26, 24, 10], [16, 34, 8]].forEach(([r, h, t], i) => { b('cuerpo', TX, TN, h, r * 2, r * 2, t, i % 2 ? 'adobe' : 'stone'); b('cuerpo', TX, TN, h + t - 0.6, r * 2 + 0.8, r * 2 + 0.8, 0.6, 'gold'); });
  b('cuerpo', 0, 22, 0, 10, 8, 3, 'stone'); [-9, 9].forEach(x => { b('cuerpo', x, 19, 0, 4, 5, 2, 'red'); b('cuerpo', x, 19.6, 2, 2.6, 2.4, 5, 'stone'); c('cuerpo', x, 19.4, 7, 1.1, 2, 'stone'); });
  tube('cuerpo', [[37, 56, 14], [58, 40, 8], [76, 22, 2], [88, 8, -1]], 2.4, 'bronze', { flat: 1 });

  // ---------- marcas: [zona, letra, x, n, h, nombre, tipo]  tipo: p punto · s secreto · e acontecimiento · m mecanismo
  const M = [
    [E, 'A', 0, -150, 1, 'Mirador del Origen', 'p'], [E, 'B', 12, -118, 3, 'Campamento de Bruno', 'p'], [E, 'C', 0, -90, 1, 'El puente cae: 4 apoyos', 'e'], [E, 'D', 0, -48, 4, 'Foro y fuente seca', 'p'], [E, 'E', -20, -15, 3.4, 'Circuito Los Obeliscos', 'p'], [E, 'F', 46, -28, 3, 'Anfiteatro: acrobacias', 'p'], [E, 'G', -20, -74, 0, 'Boca de las cámaras', 'p'], [E, 'H', 23.6, -53.5, 6, 'Reliquia sobre la columna', 's'],
    [CI, 'A', -66, -3, 6, 'Mercado y vigas', 'p'], [CI, 'B', -111, 26, 32, 'Torre del Vigía · Disco A', 'm'], [CI, 'C', -96, 9, 8, 'La fachada que cae', 'e'], [CI, 'D', -83, -8, 1.5, 'Pozo a las cámaras', 'p'], [CI, 'E', -88, -4, 4.5, 'Casa del toldo azul', 's'], [CI, 'F', -51, 26, 9.6, 'Arranque del acueducto', 'p'], [CI, 'G', -81, -25, 6.6, 'Veleta: barrer la arena', 'm'], [CI, 'H', -126, -42, 3.6, 'Reliquia robada: salida', 'p'],
    [AC, 'A', -127, 40, 9.5, 'Montacargas del Vigía', 'm'], [AC, 'B', -120.6, 64, 16.5, 'Carrera por la pared', 'p'], [AC, 'C', -114.5, 76.5, 18.5, 'La pasarela se suelta', 'e'], [AC, 'D', -104, 90, 35, 'Disco B', 'm'], [AC, 'E', -96, 98, 18, 'El Nido (caída oculta)', 's'], [AC, 'F', -52, 98, 9, 'Salida tras el Templo', 'p'],
    [CA, 'A', 102, -8, -2, 'Lago (seco al principio)', 'p'], [CA, 'B', 93, 11, 0, 'Primera terraza', 'p'], [CA, 'C', 103, 60, 16, 'Rueda y losa giratoria', 'm'], [CA, 'D', 113, 59, 18, 'Cueva tras el agua', 's'], [CA, 'E', 94, 76, 27, 'Disco C', 'm'], [CA, 'F', 54, 131, 43, 'Acueducto del Alba', 'p'],
    [SU, 'A', -32, -70, -4, 'Galería de los Nombres', 'p'], [SU, 'B', -64, -56, -10, 'La Prensa', 'm'], [SU, 'C', -84, -36, -7, 'El Reloj de Arena', 'm'], [SU, 'D', 18, -22, -7, 'La Cisterna', 'm'], [SU, 'E', 56, 6, -19, 'El Lago ciego', 'p'], [SU, 'F', 6, 34, -16, 'Conducto al Templo', 's'],
    [SA, 'A', 12, 146, 49, 'Llegada', 'p'], [SA, 'B', 15, 148, 50, 'Vuelta 1 · precisión y peso', 'p'], [SA, 'C', -15.6, 148, 55, 'Vuelta 2 · pared y vuelo', 'p'], [SA, 'D', 0, 164, 60, 'Vuelta 3 · todo a la vez', 'p'], [SA, 'E', 0, 148, 62, 'Corona del Alba', 'm']];

  // ---------- rutas: [x, n, h, acción para LLEGAR a este punto]. Se comprueban contra los límites del atleta.
  // andar · salto (hueco) · trepar · bajar · pared · barra · vault
  const R = {
    'Puente roto': { z: E, c: '#ffd21f', p: [[0, -112, 0, 'inicio'], [0, -105, 0, 'andar'], [0, -101.3, 0, 'salto', 3.7 - 0.0, 3.0], [0, -95.1, 0, 'andar'], [0, -92.2, 0, 'salto', 0, 2.9], [0, -86.6, 0, 'andar'], [0, -84.4, 0, 'salto', 0, 2.2], [0, -78, 0, 'andar'], [0, -66, 0, 'andar']] },
    'Tejados a la torre': { z: CI, c: '#ffd21f', p: [[-51, -34, 0, 'inicio'], [-51, -34.6, 1, 'vault'], [-51, -35.5, 3, 'trepar'], [-57, -40, 3, 'andar'], [-60, -40, 3, 'salto', 0, 3], [-72, -40, 3, 'andar'], [-75, -40, 4.5, 'trepar'], [-81, -35, 4.5, 'andar'], [-81, -32, 6, 'trepar'], [-81, -18, 6, 'andar'], [-81, -14.4, 5.8, 'salto', 0, 2.8], [-81, -5, 5.8, 'andar'], [-88, -5, 5.8, 'andar'], [-90, 2, 7.5, 'trepar'], [-96, 16, 7.5, 'andar'], [-96, 19, 9, 'trepar'], [-102, 24, 9, 'andar'], [-105.6, 22, 9.6, 'salto', 0, 2.6], [-108, 20, 9.6, 'andar'], [-113, 20, 11.8, 'trepar'], [-117, 24, 11.8, 'pared', 0, 5], [-116, 26, 14, 'trepar'], [-113, 21.4, 14, 'andar'], [-113, 21, 16.2, 'trepar'], [-108, 21, 16.2, 'lateral'], [-108.6, 21, 18.6, 'trepar'], [-111, 21, 18.6, 'barra', 0, 2.4], [-113, 21, 20.8, 'trepar'], [-111, 22, 23, 'trepar'], [-108, 26, 23, 'andar'], [-111, 22, 25.2, 'trepar'], [-111, 22.6, 26.8, 'trepar'], [-111, 23.4, 28, 'trepar']] },
    'Cornisa del Viento': { z: AC, c: '#ffd21f', auto: 1, p: [[-127, 40, 9, 'inicio'], [-129.4, 45, 11.2, 'trepar'], [-127, 50, 11.2, 'lateral'], [-126, 52, 13.4, 'trepar'], [-124.4, 55.6, 13.4, 'salto', 0, 2.6], [-123.5, 57, 15.6, 'trepar'], [-120.6, 63, 15.6, 'pared', 0, 6], [-117.4, 70.5, 17.8, 'trepar'], [-114.5, 76.5, 17.8, 'salto', 0, 2.6], [-111.8, 82, 20, 'trepar'], [-107, 88, 20, 'pared', 0, 6.4], [-105, 91, 21.8, 'trepar'], [-103, 93, 24, 'trepar'], [-98, 90, 24, 'andar'], [-97, 88, 26.4, 'trepar'], [-97, 82, 26.4, 'pared', 0, 5.4], [-97.4, 82, 28.8, 'trepar'], [-99.4, 84, 28.8, 'barra', 0, 2.8], [-99.6, 84.6, 31.2, 'trepar'], [-101.6, 86.6, 31.2, 'salto', 0, 2.4], [-102, 87.6, 33.4, 'trepar'], [-104, 90, 34, 'andar']] },
    'Terrazas': { z: CA, c: '#ffd21f', auto: 1, p: [[92, -10, -9, 'inicio'], [95, -3, -8, 'vault'], [95, 0, -8, 'andar'], [97.4, 1.6, -7.5, 'poste'], [99.6, 3.2, -7, 'poste'], [100, 6, -6.6, 'poste'], [100, 10.6, -4.4, 'trepar'], [93.6, 10.8, -4.4, 'pared', 0, 5], [93.4, 11, -2, 'trepar'], [97.6, 11, -2, 'lateral'], [97.6, 11.2, 0.4, 'trepar'], [94.6, 11.2, 0.4, 'salto', 0, 2.4], [94.4, 11.4, 2.8, 'trepar'], [94.4, 12, 5.2, 'trepar'], [94.4, 13, 6, 'trepar'], [96, 21, 6, 'andar'], [96, 30.4, 10, 'viga'], [92.6, 31, 10, 'salto', 0, 2.6], [92.6, 35, 12.4, 'trepar'], [98.4, 35, 12.4, 'lateral'], [98.4, 36.4, 14.8, 'trepar'], [103, 57, 15, 'andar'], [103, 58.4, 20, 'ascensor'], [99.6, 58.8, 20, 'salto', 0, 2.6], [93.4, 58.8, 20.6, 'pared', 0, 5.4], [93, 59, 22.8, 'trepar'], [90, 59, 22.8, 'barra', 0, 2.8], [90, 59.6, 25, 'trepar'], [90, 60.6, 26, 'trepar'], [94, 76, 26, 'andar']] },
    'Acueducto al Templo': { z: CI, c: '#3ec6ff', p: [[-51, 26, 9, 'inicio'], [-47, 36.5, 10.2, 'trepar'], [-45.4, 40.2, 10.2, 'andar'], [-44.4, 41.4, 12, 'salto', 0, 1.6, 'trepar'], [-42.4, 45, 12, 'andar'], [-41.4, 46.2, 14, 'trepar'], [-39.6, 49.6, 14, 'andar'], [-39, 51.2, 16.2, 'trepar'], [-37.6, 54.8, 16.2, 'andar'], [-30, 58, 18, 'pared', 0, 7.4]] },
    'Obeliscos': { z: E, c: '#c07bff', p: OB.map(([x, n], i) => [x, n, [1, 1.3, 1.6, 2, 2.2, 2.6, 2.8, 3, 3.2, 3, 2.8, 2.6, 2.2, 2, 1.6, 1.2][i], i ? 'poste' : 'inicio']) }
  };
  // apoyos de las rutas marcadas con auto: una losa bajo cada punto
  Object.values(R).forEach(q => q.auto && q.p.forEach(([x, n, h, a], i) => { if (i && a !== 'andar') b(q.z, x, n, h - 0.4, a === 'pared' ? 2.6 : 2, 1.8, 0.4, a === 'barra' ? 'gold' : 'stone', q.z === AC ? -0.42 : 0); }));
  root.REGION = { P, M, R, C };
  if (typeof module !== 'undefined') module.exports = root.REGION;
})(typeof window !== 'undefined' ? window : globalThis);
