// Qué función cumple cada elemento y qué ha sido de cada pieza del diseño maestro v2 en el bloque 1.
const R = require('./region.js'); let L = 0; for (let i = 1; i < R.ALTA.length; i++) L += Math.hypot(R.ALTA[i].x - R.ALTA[i - 1].x, R.ALTA[i].n - R.ALTA[i - 1].n);
const NOM = { R: 'Abre paso', A: 'Atajo', P: 'Enseña un movimiento', D: 'Reto con premio', M: 'Cambia el lugar', S: 'Recompensa por buscar', H: 'Avanza la historia', C: 'Colección' };
const FUN = {}; Object.entries({ A: [1, 3, 9, 12, 18, 29], R: [2, 7, 13, 15, 16, 19, 20, 21, 23, 26, 31, 34, 50, 55, 56, 57, 64, 66, 67, 73, 80, 112, 114], S: [4, 5, 6, 8, 10, 11, 14, 17, 74, 89, 91, 93, 94, 95, 98, 115, 119], M: [22, 32, 33, 44, 46, 70, 71, 76, 77, 78, 79, 81, 82, 84, 111], H: [24, 27, 28, 35, 63, 69, 72, 75, 83, 117, 118], P: [25, 30, 49, 51, 52, 53, 54, 61], C: [85, 86, 87, 88, 90, 96, 97], D: [36, 37, 38, 39, 40, 41, 42, 43, 45, 47, 48, 58, 59, 60, 62, 65, 68, 92, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 113, 116, 120] }).forEach(([k, l]) => l.forEach(n => { if (FUN[n]) throw Error('función repetida ' + n); FUN[n] = k; }));
// pieza del v2, estado (Igual, Adaptado, Cambia), dónde está ahora, qué cambia
const B1 = [
  ['**El puente que cae**', 'Adaptado', '−28 / 0 / −4 · n.º 28', 'Cuatro losas y el centro que se hunde, como en el v2. Salva 14 m de foso en vez de 46 m de cauce'],
  ['**El Foro**', 'Igual', '0 / 0 / −4', 'Plaza de 40 m. Fuente seca y sus tres canales. El centro es ahora el Obelisco de tu imagen'],
  ['**Ciudad antigua**', 'Adaptado', '45 a 130 / −92 a 42', '64 casas en vez de 27, en cuatro bancales. Todas unidas por los tejados'],
  ['**El Disco A**', 'Igual', '116 / 6 / 25', 'En la azotea de la Torre, a cielo abierto, con el centro a 29 m de la calle'],
  ['Torre del Vigía', 'Adaptado', '116 / 6 · n.º 46, 68 y 91', '26,7 m hasta la azotea en vez de 28'],
  ['Las cuatro campanas', 'Igual', 'Campanario de la Torre · n.º 46', 'La quinta campana es el premio de una ruta muda'],
  ['La fachada que cae', 'Igual', `${R.FA.a.slice(0, 2).map(v => Math.round(v)).join(' / ')}, junto a la Torre`, `Mide ${R.FA.al.toFixed(1).replace('.', ',')} m y salva ${R.FA.d.toFixed(1).replace('.', ',')} m: del último tejado a la repisa de la Torre`],
  ['Vigas del mercado', 'Adaptado', 'Tejados · n.º 57', `Son las ${R.PASA.length} pasarelas de madera entre tejados y las barras de los toldos`],
  ['Montacargas del Vigía', 'Igual', '126 / 24', 'Castillete con cabina, contrapeso y salida a los acantilados. Lo ponen en marcha las campanas'],
  ['Pozo a las cámaras', 'Igual', '84 / −11 · n.º 13', 'En el Mercado'],
  ['Casa del toldo azul', 'Igual', '72 / −15 · n.º 4', 'Su sótano guarda la reliquia 2'],
  ['Veletas y calle enterrada', 'Igual', '56 / −37 · n.º 82', 'Se construye en el bloque 6'],
  ['La Urraca', 'Adaptado', 'Sale de la casa del n.º 45', 'Te quita la reliquia 3 y se la persigue por los tejados. Bloque 6'],
  ['Acueducto al Templo', 'Igual', '60 / 60 / 9 a 34 / 84 / 18', 'Ruta alta de los tejados a la segunda terraza'],
  ['Los Obeliscos', 'Adaptado', 'Suroeste del Foro', '16 apoyos a 2,7 m, sobre la propia plaza. Circuito de precisión'],
  ['Anfiteatro', 'Igual', '−78 / 26 · n.º 58', '27 m. Escenario de las acrobacias'],
  ['Campamento de Bruno', 'Igual', '−128 / 23', 'Toldo, mesa y los sillares de su arco'],
  ['El arco de Bruno', 'Igual', 'Sobre el puente caído', 'Aventura secundaria. Al acabar la historia, puente nuevo'],
  ['Mirador de llegada', 'Adaptado', '−146 / 38 · Puerta del Origen', 'Ya no es una orilla aparte: está en la misma isla'],
  ['Boca de las cámaras', 'Cambia', '−12 / −109', 'Pasa del cauce al Paseo del Sur'],
  ['Reliquia 1', 'Cambia', 'Azotea de la Torre · n.º 91', 'Estaba en la columna más alta del Foro'],
  ['Cauce seco', 'Cambia', 'Foso del Foro y los dos ríos', 'Al llegar todo está seco. La maqueta lo enseña con agua, como queda al terminar la historia; el botón Agua la quita']];
module.exports = { NOM, FUN, B1, ALTA: Math.round(L) };
