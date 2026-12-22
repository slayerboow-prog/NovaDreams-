// RUINAS OLVIDADAS · los 120 elementos, repartidos en lugares reales de la maqueta. Lo leen el visor, comprobar_elementos.js y documento_niveles.js.
(function (root) {
  // LUGARES: id, zona, nombre, x, n, h, identidad, punto de control
  const LUG = {}; const l = (id, z, nom, x, n, h, que, pc) => LUG[id] = { id, z, nom, x, n, h, que, pc };
  l('A1', 'ext', 'Puerta del Origen', -146, 38, 0, 'La llegada. Enseña a mirar: todo lo que se ve desde aquí se puede alcanzar.', 1);
  l('A2', 'ext', 'Patio de los Muros Caídos', -104, 72, 0, 'Un palacio sin techo. Se recorre por el suelo, por los muros o por encima.', 1);
  l('A3', 'ext', 'Campo de Pilares', -132, 59, 2, 'Lo que queda de una sala de columnas, junto al acueducto.', 1);
  l('A4', 'ext', 'Los dos Colosos', -54, 54, 0, 'Dos guardianes de 18 m. Uno guarda un túnel; el otro, una cámara en el pecho.', 1);
  l('A5', 'ext', 'Anfiteatro de Bruno', -78, 26, 0.5, 'El escenario de las acrobacias.', 1);
  l('B1', 'foro', 'Plaza del Foro', 0, 0, -4, 'El cruce de toda la región: cuatro puentes, un obelisco y agua alrededor.', 1);
  l('B2', 'foro', 'Obelisco hueco', 0, 0, 0, 'Parece macizo. No lo es.', 0);
  l('B3', 'foro', 'Puente roto', -28, 0, -4, 'El puente del oeste, que ya no aguanta.', 1);
  l('B4', 'foro', 'El Foso', 0, -27, -7, 'Agua, pilares y lo que hay detrás de ellos.', 0);
  l('C1', 'ciudad', 'Mercado de los Toldos', 80, -7, -4, 'Puestos, telas y un pozo que baja más de lo que debería.', 1);
  l('C2', 'ciudad', 'Los Tejados', 64, -28, -2, 'La segunda ciudad: 64 casas que se cruzan sin pisar la calle.', 1);
  l('C3', 'ciudad', 'Barrio de los Escribas', 56, -42, -8, 'Patios cerrados. Sus puertas obedecen a los símbolos.', 1);
  l('C4', 'ciudad', 'Casa de los Espejos', 106, -44, -8, 'Una mansión que engaña: la mitad de sus puertas no llevan a ningún sitio.', 1);
  l('C5', 'ciudad', 'Torre del Vigía', 116, 6, -4, '26,7 m y el Disco A en la azotea. Por fuera es una escalada; por dentro, un laberinto que sube.', 1);
  l('C6', 'ciudad', 'Plaza del Sur', 44, -98, -12, 'Un bosque de columnas que nunca está igual.', 1);
  l('D1', 'acant', 'El Barranco', 140, -44, 4, 'Grietas, grúas de madera y viento.', 1);
  l('D2', 'acant', 'Cornisa del Viento', 163, 6, 11, 'Catorce repisas en la cara que da al vacío.', 1);
  l('D3', 'acant', 'Cumbre del Viento', 148, 62, 24, 'El punto más alto al que se llega sin entrar en el Templo.', 1);
  l('D4', 'acant', 'Atalaya que se cae', 134, 76, 24, 'Una torre herida: solo se sube una vez en cada intento.', 1);
  l('E1', 'casc', 'Terrazas de piedra', -90, -26, -6, 'Bancales, rocas y árboles viejos sobre el agua.', 1);
  l('E2', 'casc', 'Lago de las cascadas', -84, -100, -25, 'Donde caen los dos ríos.', 1);
  l('E3', 'casc', 'Cueva tras el agua', -80.5, -56.5, -18, 'Lo que la cascada tapa.', 1);
  l('E4', 'casc', 'Patio de las Norias', -98, -48, -12, 'El taller que movía el agua de toda la región.', 1);
  l('E5', 'casc', 'Observatorio del Lago', -122, -96, -22, 'El tercer Disco del Sol y las sombras que proyecta.', 1);
  l('F1', 'cam', 'Galería de los Nombres', -5, -115, -20, 'Paredes escritas que giran sobre sí mismas.', 1);
  l('F2', 'cam', 'La Prensa', 27, -114.5, -26, 'Una máquina de aplastar piedra que sigue en marcha.', 1);
  l('F3', 'cam', 'El Reloj de Arena', 51, -114, -30, 'La sala se llena y se vacía. Tú decides cuándo.', 1);
  l('F4', 'cam', 'La Cisterna', 4, -91, -28, 'El depósito de la ciudad. Su nivel lo cambia todo.', 1);
  l('F5', 'cam', 'El Lago ciego', 43, -87, -36, 'Agua que brilla en el punto más hondo.', 1);
  l('F6', 'cam', 'Laberinto inundado', -30, -94, -33, 'Pasillos con aire en unos sitios y agua en otros.', 1);
  l('F7', 'cam', 'Laberinto de los Pozos', 74, -88, -38, 'Nueve cámaras unidas por agujeros.', 1);
  l('F8', 'cam', 'Pasillo de las Siete Trampas', 40, -65, -23, '40 m. Siete trampas y ningún descanso.', 1);
  l('F9', 'cam', 'Laberinto de las Raíces', 0, 2, -22, 'Bajo el Foro. Las raíces siempre crecen hacia la salida.', 1);
  l('F10', 'cam', 'Sala del Río', -30, -27, -17, 'El río pasa por encima; se oye y gotea.', 0);
  l('F11', 'cam', 'Cámara del Vapor', 74, -66, -25, 'Bajo la ciudad, el calor busca salida.', 1);
  l('G1', 'sur', 'Paseo del Sur', 0, -100, -12, 'El camino bajo, entre pabellones hundidos.', 1);
  l('G2', 'sur', 'Cornisa del Vacío', 0, -143, -20, 'Un saliente que rodea la isla por fuera. No sale en el mapa.', 1);
  l('H1', 'templo', 'Pórtico y Vestíbulo', 0, 54, 0, 'La entrada: el edificio responde a tus pasos.', 1);
  l('H2', 'templo', 'El Pozo del Templo', 0, 90, 0, 'La cámara central: 26 × 26 m, 58 m de alto y el Eje en medio.', 1);
  l('H3', 'templo', 'Salas de los Sellos', -25, 90, 13, 'Las siete salas que cuelgan del Pozo.', 1);
  l('H4', 'templo', 'Contorno del Templo', -40, 90, 0, 'Cuatro fachadas de 74 m y dos galerías.', 1);
  l('H5', 'templo', 'Fachadas altas', 0, 60, 24, 'De terraza en terraza, por fuera.', 1);
  l('H6', 'templo', 'La Linterna', 0, 90, 43, 'El remate dorado: la cima monumental, a 53 m.', 1);
  l('I1', 'sant', 'Peñón del Santuario', 112, 95, 30, 'Tres anillos de roca hasta la rotonda.', 1);
  l('I2', 'sant', 'Acueducto del Alba', 64, 108, 27, 'Cuatro tramos rotos entre el Templo y el Santuario.', 1);
  l('I3', 'sant', 'Rotonda del Alba', 112, 112, 31, 'El final de la región.', 1);

  // ELEMENTOS: número, lugar, [dx, dn, dh], capa, dificultad, mecánica, qué lo activa o qué pista da, premio, estado (L lista, E empezada, C por crear), bloque
  const EL = []; const e = (num, lug, o, capa, dif, nom, mec, act, pre, est, blo) => { const q = LUG[lug]; EL.push({ num, lug, z: q.z, x: q.x + o[0], n: q.n + o[1], h: q.h + o[2], capa, dif, nom, mec, act, pre, est, blo: blo === 6 ? 7 : blo === 5 && q.z !== 'cam' ? 6 : blo }); };
  const F = 'Fácil', M = 'Media', D = 'Difícil', X = 'Extrema';
  // 1 · recovecos
  e(1, 'E3', [0, 0, 0], 2, F, 'Pasadizo tras la segunda cascada', 'Cruzar la cortina de agua y seguir un pasillo de 14 m', 'El agua cae partida en dos: hay hueco detrás', 'Atajo de la terraza media a la baja', 'L', 2);
  e(2, 'D1', [-2, 14, 0], 2, M, 'La Grieta del Barranco', 'Avanzar de lado entre dos paredes a 80 cm y subir en tic-tac', 'Sale aire y mueve la hierba', 'Entrada al laberinto vertical', 'C', 2);
  e(3, 'A4', [8, -14, 0], 2, F, 'Túnel del coloso sur', 'Slide bajo el pedestal, detrás de la estatua', 'La lanza señala el hueco al atardecer', 'Bajada secreta a las Raíces', 'L', 5);
  e(4, 'C1', [10, -14, -3], 2, F, 'Sótano del vendedor', 'Trampilla bajo un puesto: bajar, cruzar la bodega y salir en otra calle', 'El único puesto con la alfombra movida', 'Reliquia 2', 'L', 1);
  e(5, 'B2', [0, 0, 1], 2, M, 'Pasillo dentro del Obelisco', 'Subir por dentro en tic-tac, 15 m', 'Se oye el viento dentro de la piedra', 'Mirador a 19 m y eco de luz', 'L', 1);
  e(6, 'E1', [-14, 8, 0], 2, M, 'La Pared Hueca', 'Romper una pared agrietada con un kong o una patada en carrera', 'Grietas con luz detrás', 'Cueva con cofre y 3 monedas antiguas', 'C', 2);
  e(7, 'F9', [0, -12, 0], 2, M, 'El Conducto', 'Galería de 68 m que une las Cámaras con el Templo', 'Arena que cae del techo de la Cisterna', 'Entrar en el Templo por abajo', 'L', 5);
  e(8, 'C2', [22, -10, 4], 2, M, 'La casa sin puerta', 'Se entra solo por el patio, desde el tejado vecino', 'Humo que sale de una casa cerrada', 'Fragmento de mapa 2', 'L', 1);
  e(9, 'C3', [6, 4, -4], 2, F, 'Alcantarilla de los Escribas', 'Slide y paso agachado por un conducto de 30 m', 'Rejilla rota en la calle del sur', 'Salta tres patios sin abrir puertas', 'L', 1);
  e(10, 'F10', [0, 0, 0], 2, M, 'Cámara bajo el río', 'Llegar buceando desde el Foso o a pie por las Raíces', 'Burbujas en el Foso', 'Reliquia 6 y mural del agua', 'L', 5);
  e(11, 'D2', [1, 24, 5], 2, D, 'Los Balcones del Eremita', 'Bajar de una repisa a un balcón que solo se ve desde el vacío', 'Ropa tendida que ondea por debajo del borde', 'Reliquia 5', 'L', 2);
  e(12, 'C3', [-4, -6, 0], 2, M, 'El mural de la barca', 'Empujar el mural; detrás hay una escalera', 'En el mural, la barca navega hacia una puerta', 'Inscripción 4 y atajo a la Plaza del Sur', 'E', 5);
  e(13, 'C1', [4, -4, -1], 2, M, 'El Pozo del Mercado', 'Bajar 12 m de repisa en repisa y salir por la Cámara del Vapor', 'El cubo sube solo cuando hay vapor', 'Entrada a las Cámaras desde la ciudad', 'L', 5);
  e(14, 'D3', [15, -10, -4], 2, D, 'Las Celdas Colgantes', 'Tres habitaciones colgadas de cadenas; se balancean al pisarlas', 'Cadenas que cruzan el borde de la cumbre', 'Fragmento de mapa 4', 'C', 2);
  e(15, 'H4', [2.4, 14, 5], 2, M, 'Las repisas del Templo', 'Piezas de 60 cm que salen de la fachada oeste', 'Sombras cortas donde la pared debería ser lisa', 'Acceso a la primera terraza sin puerta', 'L', 3);
  e(16, 'G1', [-14, 14, 4], 2, M, 'El dibujo del suelo', 'Las losas del Paseo forman una flecha que solo se lee desde el puente del sur', 'Desde el suelo parecen losas sueltas', 'Boca oculta de la Galería', 'L', 5);
  e(17, 'F1', [-10, 0, 0], 2, M, 'La sala del torno', 'Girar una pared con el hombro hasta alinear el hueco', 'Marcas curvas de roce en el suelo', 'Cofre y glifo 1', 'C', 5);
  e(18, 'F9', [0, 15, 0], 2, D, 'La subida de servicio', 'Túnel vertical que termina dentro del Pozo del Templo', 'Luz dorada que baja por una raíz', 'Reliquia 8 y puerta de vuelta', 'L', 5);
  // 2 · trampas
  e(19, 'B4', [-20, 6, 0], 3, F, 'Las losas del Foso', 'Se hunden 40 cm por segundo mientras las pisas', 'Tu peso', 'Camino seco a los pilares del Foso', 'E', 1);
  e(20, 'I2', [-26, -7, -2], 3, M, 'Baldosas de aire', 'Se apagan una a una detrás de ti, cada 0,6 s', 'Pisar la primera', 'Eco de luz y entrada al Acueducto', 'L', 6);
  e(21, 'F2', [-8, 0, 0], 3, M, 'Muros de la Prensa', 'Dos muros se cierran en 6 s; hay nichos donde parar', 'Ciclo continuo, con golpe de aviso', 'Paso a la Prensa', 'E', 5);
  e(22, 'C6', [-6, 6, 0], 3, M, 'La columna que hace de puente', 'Un mecanismo la vuelca y queda como rampa', 'Palanca en el zócalo', 'Nueva ruta de la plaza al Paseo', 'E', 1);
  e(23, 'F3', [-3, 3, 8], 3, M, 'Engranajes que giran', 'Seis ruedas de bronce que dan vueltas a distinto ritmo', 'La arena al caer', 'Subida al techo del Reloj', 'E', 5);
  e(24, 'H3', [50, -8, -22], 3, D, 'Los Péndulos del Templo', 'Cinco brazos de 9,4 m: se esquivan o se montan', 'Dar agua al Reloj', 'Sello 4', 'E', 3);
  e(25, 'F8', [-14, 0, 0], 3, M, 'Cuchillas de vaivén', 'Dos hojas cruzan el paso cada 1,8 s', 'Ciclo continuo; silban antes', 'Tramo 1 del Pasillo', 'E', 5);
  e(26, 'E4', [6, -8, 0], 3, M, 'Chorros de la noria', 'Empujan de lado o te dan altura según la compuerta', 'Las compuertas del patio', 'Cruzar el patio sin tocar el suelo', 'E', 2);
  e(27, 'H3', [50, 0, -13], 3, M, 'La Balanza', 'El suelo se inclina ±12° según dónde estés', 'Agua, arena y tu peso', 'Sello 2', 'C', 3);
  e(28, 'B3', [0, 0, 0], 1, F, 'El puente que se cae', 'Cuatro losas ceden 0,5 s después de pisarlas; el centro baja y la vuelta queda cortada', 'Correr sobre él', 'Primer acontecimiento de la región', 'E', 1);
  e(29, 'E1', [8, -12, -3], 3, D, 'La Cuesta de las Bolas', 'Rocas que bajan por la senda; hay huecos para apartarse', 'Pasar entre dos hitos', 'Atajo subiendo a contracorriente', 'E', 2);
  e(30, 'F8', [-4, 0, 0], 3, M, 'Pinchos en compás', 'Salen y se esconden en tres filas que no coinciden', 'Ciclo con sonido', 'Tramo 3 del Pasillo', 'L', 5);
  e(31, 'E2', [10, 2, 1], 3, F, 'Las Barcazas', 'Plataformas de madera que cruzan el lago de lado a lado', 'La corriente', 'Isla central del lago', 'L', 2);
  e(32, 'C4', [-8, 4, 0], 3, M, 'Losas de presión', 'Una losa mal pisada cierra la puerta y abre otra', 'Losas sin polvo encima', 'Lleva a la zona falsa de la casa', 'L', 5);
  e(33, 'C3', [8, -4, 0], 3, M, 'La puerta de los doce segundos', 'Se abre arriba y se cierra sola: hay que llegar antes', 'Rueda en una azotea', 'Pieza de llave de la ciudad', 'E', 1);
  e(34, 'F11', [0, 0, 0], 3, M, 'Géiseres', 'El vapor te lanza 6 m; el orden cambia el camino', 'Ciclo de 4 s; el suelo tiembla antes', 'Salida al Pozo del Mercado', 'L', 5);
  e(35, 'H3', [0, 0, -13], 3, M, 'Columnas por parejas', 'Al subir a una, baja la otra', 'Tu peso', 'Sello 1', 'C', 3);
  e(36, 'F8', [14, 0, 0], 3, D, 'El Latido', 'Última trampa: suelo, hoja y pared con un solo hueco de 0,7 s', 'Un golpe de tambor marca el ritmo', 'Medalla del Pasillo', 'E', 5);
  // 3 · laberintos
  e(37, 'A2', [0, 0, 0], 3, F, 'Laberinto del Palacio Caído', 'Tres alturas: pasillos, muros de 3 m y dos pasarelas. Cambiar de altura es la solución', 'Desde arriba se ve la salida', 'Fragmento de mapa 1', 'L', 1);
  e(38, 'F9', [0, 0, 0], 3, M, 'Laberinto de las Raíces', 'Seis bifurcaciones a oscuras', 'Las raíces apuntan siempre a la salida', 'Glifo 3 y capa de raíz (cosmético)', 'L', 5);
  e(39, 'C6', [0, 0, 0], 3, M, 'El Bosque de Piedra', '25 columnas que cambian de casilla cada 8 s', 'Un gong avisa 2 s antes', 'Medalla del Bosque y reliquia 4', 'C', 5);
  e(40, 'F1', [6, 0, 0], 3, D, 'Laberinto de los Nombres', 'Las paredes giran 90° cuando lees un nombre', 'El orden de los nombres está en el mural', 'La historia del primer Trazador', 'C', 5);
  e(41, 'D1', [2, 30, 2], 3, D, 'La Pared de las Mil Bocas', 'Laberinto en vertical: 10 m de huecos que suben, bajan o no llevan a nada', 'Las bocas buenas tienen nidos', 'Gancho del Vigía (cosmético)', 'L', 2);
  e(42, 'D1', [4, -12, 1], 3, D, 'La Red de Puentes', 'Nueve puentes de cuerda; tres se sueltan', 'Los que se sueltan no tienen pájaros', 'Atajo a la Cornisa del Vacío', 'E', 2);
  e(43, 'F6', [0, 0, 0], 3, D, 'Laberinto inundado', 'Se bucea de bolsa de aire en bolsa de aire, 12 s como máximo entre dos', 'Las burbujas marcan el aire', 'Aletas de bronce (nada más rápido en la región)', 'L', 5);
  e(44, 'C3', [0, 0, 0], 3, M, 'Los Patios Cerrados', 'Siete patios; cada interruptor abre uno y cierra otro', 'Los símbolos de las puertas', 'Llave de los Escribas', 'L', 1);
  e(45, 'C4', [0, 0, 0], 3, D, 'La Casa que Miente', 'Puertas pintadas, pasillos sin salida y tres pasos secretos', 'Las puertas falsas no dan sombra', 'Reliquia 3; la Urraca te la quita al salir y empieza la persecución por los tejados', 'L', 5);
  e(46, 'C5', [0, 0, 6], 3, M, 'Dentro de la Torre', 'Cuatro plantas con escaleras rotas; se sube por barras y paredes', 'Las cuerdas de las campanas', 'Campanas y montacargas', 'L', 1);
  e(47, 'F7', [0, 0, 0], 3, X, 'Laberinto de los Pozos', 'Nueve cámaras en tres pisos; elegir mal el pozo te devuelve abajo', 'El eco de una piedra dice la profundidad', 'Título «Hijo del Pozo»', 'L', 5);
  e(48, 'I1', [-8, -14, -8], 3, X, 'El Jardín que se Desvanece', 'Plataformas que aparecen y se van en olas de 3 s', 'Una nota musical por ola', 'Estela blanca (cosmético)', 'L', 6);
  // 4 · parkour
  e(49, 'A3', [0, 0, 0], 1, F, 'Salto de pilares', 'Once pilares a 2,7 m entre centros', 'A la vista', 'Eco de luz y vista del Templo', 'L', 1);
  e(50, 'A3', [-2, 10, 4], 1, M, 'La Viga del Acueducto', '12 m de equilibrio sobre el canal roto', 'A la vista', 'Acceso alto al Patio', 'L', 1);
  e(51, 'B4', [14, 40.5, 3], 1, M, 'El Salto del Foso', 'Salto de longitud de 4,8 m cayendo 2 m', 'Una marca antigua en el borde', 'Marca personal guardada', 'L', 1);
  e(52, 'C1', [-8, 4, 0], 1, F, 'La Fila de los Puestos', 'Cinco puestos en línea: vault, kong, slide bajo el toldo, vault y salto al poste', 'A la vista', 'Impulso y 50 monedas la primera vez', 'L', 1);
  e(53, 'E1', [6, 6, 0], 1, F, 'Paso de gato en las Terrazas', 'Saltar, quedarse colgado del borde y subir, tres veces', 'A la vista', 'Terraza alta', 'L', 2);
  e(54, 'D1', [0, 8, 0], 1, M, 'El Corredor de Paredes', 'Dos carreras por la pared encadenadas, de 6 m', 'Huellas gastadas en la piedra', 'Eco de luz', 'L', 2);
  e(55, 'C2', [-10, 12, 3], 1, F, 'Los Balcones Azules', 'Trepar 2,6 m para alcanzar el balcón y de ahí el tejado', 'Balcones con tela azul', 'Primer acceso a los tejados', 'L', 1);
  e(56, 'C5', [-8, 8, 2], 1, M, 'El Callejón del Vigía', 'De pared a pared, cinco apoyos', 'A la vista', 'Entrada alta a la Torre', 'L', 1);
  e(57, 'C1', [6, 8, 2], 1, F, 'Los Toldos', 'Balanceo en tres barras de toldo', 'A la vista', 'Paso del mercado a los tejados', 'L', 1);
  e(58, 'A5', [0, 0, 2], 1, M, 'Escenario de los Mortales', 'Mortales entre plataformas del graderío; repetir puntúa menos', 'Hablar con Bruno', 'Medallas de acrobacias', 'L', 1);
  e(59, 'D2', [-2, -10, 3], 4, X, 'Vuelo del Águila', 'Salto de 5,3 m cayendo 3 m con un tirabuzón completo', 'Una pluma clavada en el borde', 'Celebración especial (cosmético)', 'L', 2);
  e(60, 'E2', [16, 12, 6], 4, D, 'La Zambullida', 'Caída de 12 m al lago; hay que entrar recto', 'Piedra saliente sobre el agua', 'Cofre del fondo a tu alcance', 'L', 2);
  e(61, 'C2', [-9, 0, 0.6], 1, F, 'Tejas Sueltas', 'Tejados inclinados: resbalan si te paras', 'A la vista', 'Línea rápida de tejados', 'L', 1);
  e(62, 'G1', [20, 0, 2], 4, D, 'Columnas que se Despiden', 'Seis columnas que caen al segundo de pisarlas', 'La primera ya está inclinada', 'Eco de luz y ruta de velocidad', 'E', 5);
  e(63, 'H3', [2, 0, 4], 3, D, 'La Sala del Vuelo', 'Seis barras con contrapeso, sin suelo', 'Girar el anillo hacia la sala', 'Sello 5', 'C', 3);
  e(64, 'E2', [-6, 0, 1], 1, M, 'Las Piedras del Lago', 'Apoyos pequeños con agua alrededor', 'A la vista', 'Llegar al Observatorio sin mojarse', 'L', 2);
  e(65, 'C2', [6, 6, 3], 4, D, 'Tejados de Arenisca', 'Circuito de velocidad: carrera, salto, giro y slide en tres líneas', 'Banderín rojo', 'Medallas de Arenisca y su fantasma', 'L', 5);
  e(66, 'H5', [0, 0, -6], 4, D, 'Fachada del Mediodía', 'Subir 24 m por columnas, molduras y estandartes', 'A la vista', 'Segunda terraza', 'L', 3);
  e(67, 'E1', [-4, 0, 1], 1, F, 'La Senda Viva', 'De roca a tronco y de tronco a ruina', 'A la vista', 'Bajada natural a las cascadas', 'L', 2);
  e(68, 'C5', [0, -7, 0], 4, D, 'La Pared del Vigía', 'Contrarreloj de escalada: 26 m por fuera', 'Banderín rojo', 'Medallas de la Torre y su fantasma', 'L', 5);
  // 5 · puzles
  e(69, 'H1', [0, 4, 0], 3, F, 'Las seis losas del Vestíbulo', 'Pisar los cuatro símbolos en el orden del techo; dos losas sobran', 'El orden está en el techo', 'Abre el Pozo', 'L', 3);
  e(70, 'B1', [0, 12.8, 0], 3, M, 'El Círculo del Foro', 'Girar cuatro columnas hasta unir el dibujo del suelo', 'La mitad del dibujo está en cada columna', 'Se abre el Obelisco por abajo', 'C', 1);
  e(71, 'E4', [-6, 2, 0], 3, M, 'Los Contrapesos', 'Empujar tres bloques; cada uno abre una compuerta', 'Surcos en el suelo', 'Mueve la primera noria', 'C', 2);
  e(72, 'H3', [44, 0, 6], 3, D, 'La Luz de la Torre', 'Orientar tres espejos desde donde pisas', 'El rayo del óculo', 'Sello 6', 'C', 3);
  e(73, 'F2', [6, 0, 0], 3, M, 'El Peso Justo', 'La puerta pide tu peso en movimiento: caer sobre la losa, no pisarla', 'La losa cede un poco al andar', 'Sala de engranajes', 'C', 5);
  e(74, 'B1', [12, 6, 0], 3, M, 'La Llave de los Cuatro', 'Reunir cuatro piezas: ciudad, cumbre, lago y Cisterna', 'La cerradura del puente este tiene cuatro huecos', 'Cámara de los Fundadores', 'C', 5);
  e(75, 'F1', [0, 0, 0], 3, M, 'La Frase', 'Repetir la secuencia de símbolos corriendo por la pared', 'Se iluminan al pasar', 'Glifo 2', 'C', 5);
  e(76, 'D3', [-6, -6, 0], 3, M, 'La Grúa de la Cumbre', 'Tres palancas: altura, giro y freno', 'Los dibujos del cuadro de mandos', 'Puente a las Celdas y pieza de llave de la cumbre', 'E', 2);
  e(77, 'F4', [0, 0, 0], 3, M, 'La Cisterna', 'Subir o bajar el agua en tres niveles para alcanzar tres puertas', 'Marcas de agua en la pared', 'Pieza de llave de la Cisterna y paso al Conducto', 'C', 5);
  e(78, 'E4', [0, 0, 0], 3, M, 'El Reparto del Agua', 'Decidir a qué canal va el río; cada canal cambia una zona', 'Los tres canales llevan color', 'Enciende las cascadas y mueve las norias', 'C', 2);
  e(79, 'H2', [8, 0, -8], 3, M, 'El Orden de la Arena', 'Pisar los salientes en orden para que el suelo siga bajando', 'Cada saliente suena más grave', 'Bajar 17 m con el suelo', 'C', 3);
  e(80, 'C6', [8, -4, 0], 3, M, 'Los Cinco Escribas', 'Girar cinco estatuas hasta que se miren como en el mural', 'El mural de la barca', 'Bajada a la Prensa', 'C', 5);
  e(81, 'D1', [-10, 2, -6], 3, M, 'El Puente de Ruedas', 'Correr dentro de un engranaje para girar el puente', 'La rueda se mueve al apoyarte', 'Une el barranco con la ciudad', 'E', 2);
  e(82, 'C2', [-7.7, -9, 3.2], 3, M, 'El Código de las Veletas', 'Cuatro murales esconden la posición de cuatro veletas', 'Cada mural tiene un pájaro', 'Se destapa la calle enterrada', 'C', 5);
  e(83, 'E5', [0, 0, 1], 3, M, 'La Sombra que Encaja', 'Colocarte tú: tu sombra completa la figura', 'Falta una silueta en la pared', 'Enciende el Disco C', 'C', 2);
  e(84, 'H2', [0, 8, 12], 3, D, 'Las Tres Palancas del Eje', 'A 0, +12 y +24 m; hay que ir de una a otra antes de que vuelvan', 'Suben tres notas distintas', 'Gobiernas el Eje', 'C', 3);
  // 6 · secretos
  e(85, 'E5', [3, 3, 1], 2, M, 'Las doce reliquias', 'Una cada cierto tramo de la región; esta es la 7', 'Cada una tiene su pista propia', 'Cada tres completan un mural', 'E', 5);
  e(86, 'A2', [12, -8, 0], 2, F, 'Monedas de los Trazadores', '60 monedas de tres pueblos, en 20 grupos de tres; aquí está el primero', 'Brillo corto al pasar cerca', 'Cambio por cosméticos con Bruno', 'E', 5);
  e(87, 'D3', [4, 5, 0], 2, M, 'Fragmentos del mapa de Sela', 'Cinco trozos; este es el 5', 'Un cuaderno abandonado cerca de cada uno', 'Al juntarlos se dibujan los lugares, nunca las rutas mudas', 'C', 5);
  e(88, 'A1', [4, 4, 0], 2, F, 'Inscripciones', 'Doce textos cortos que cuentan qué pasó; aquí está el primero', 'Piedra pulida entre piedra rota', 'Diario de las Ruinas', 'C', 5);
  e(89, 'E3', [-3, -4, 0], 2, M, 'El tesoro de la tercera cascada', 'Entrar por debajo, buceando a contracorriente', 'El agua brilla distinta', 'Cofre grande', 'L', 5);
  e(90, 'F5', [8, 6, 0], 2, M, 'Cofres de las Cámaras', 'Seis cofres; se abren con la Llave de los Escribas. Este es el mayor', 'Cadenas que salen del agua', 'Piezas del traje Trazador', 'E', 5);
  e(91, 'C5', [3, 3, 30.7], 2, M, 'El nido de la Torre', 'Trepar por fuera del campanario hasta la azotea del Disco A', 'Un brillo detrás del Disco', 'Reliquia 1', 'L', 1);
  e(92, 'F3', [4, -4, 10], 4, D, 'La reliquia del Reloj', 'Solo se alcanza en los 5 s en que la sala se vacía', 'Una campanilla enterrada', 'Reliquia 9', 'C', 5);
  e(93, 'H4', [4, -16, 0], 2, M, 'El hueco del estandarte', 'Detrás de la tela hay una hornacina a la que se llega por la pared', 'La tela no se mueve donde hay hueco', 'Moneda antigua del estandarte', 'L', 3);
  e(94, 'E2', [-14, 0, -4], 2, M, 'El barco hundido', 'Bucear hasta la bodega, 9 s de ida', 'El mástil asoma con el agua baja', 'Pieza de llave del lago', 'L', 5);
  e(95, 'F5', [-8, -4, 0], 2, M, 'La mesa de los Fundadores', 'Sale del agua cuando resuelves la Cisterna', 'Un círculo de piedra bajo el agua', 'Dos puntos de habilidad', 'C', 5);
  e(96, 'A5', [9, -6, 1], 4, D, 'El Muro de Medallas', 'Un hueco por circuito; solo cuenta terminarlo sin fallar', 'Los huecos vacíos se ven', 'Color dorado para el traje', 'E', 5);
  e(97, 'B1', [10, -9, 0], 2, M, 'Las Manos Grabadas', 'Una mano en la piedra apunta a un pasadizo secreto a menos de 15 m. Las rutas mudas nunca la llevan', 'Se ven mejor de noche', 'El diario dibuja cada pasadizo encontrado', 'C', 5);
  e(98, 'H6', [0, 0, -4], 2, D, 'La Cámara de los Trazadores', 'Sala bajo la Linterna con tus logros en piedra', 'Un suelo que suena a hueco', 'Traje completo del Trazador', 'C', 6);
  // 7 · desafíos
  e(99, 'F4', [6, 4, 0], 4, D, 'La Crecida', 'La Cisterna se llena: 45 s para salir trepando', 'Coger la pieza de llave', 'Medalla de la Crecida y 200 monedas', 'C', 5);
  e(100, 'D4', [0, 0, 0], 4, D, 'La Atalaya', 'Subir 14 m mientras los pisos se caen por debajo', 'Tocar el primer escalón', 'Fragmento de mapa 3', 'E', 2);
  e(101, 'I2', [0, 0, 0], 4, D, 'El Puente en la Tormenta', 'Viento a rachas y agua en el suelo; los arcos resguardan', 'Entrar con las cascadas encendidas', 'Llegar al Santuario', 'C', 6);
  e(102, 'E4', [4, 6, 0], 4, M, 'La Vuelta de la Noria', 'Doce cangilones con campana: hacerlos sonar todos en los 30 s que tarda la noria en dar la vuelta', 'Tirar de la cuerda', '100 monedas y atajo', 'L', 5);
  e(103, 'A2', [-6, 6, 3], 4, D, 'El Palacio se Cierra', 'El mismo laberinto al revés, con las puertas bajando', 'Volver con el fragmento 1', 'Medalla del Palacio', 'E', 5);
  e(104, 'A3', [8, -2, 0], 4, D, 'Sin Tocar el Suelo', 'De la Puerta del Origen al Foro sin pisar tierra', 'Subir al primer pilar con la bandera', 'Zapatillas de arenisca (cosmético)', 'L', 5);
  e(105, 'D2', [0, 12, 3], 4, D, 'Solo Manos y Paredes', 'Barras, cornisas y wall run; el suelo te devuelve al principio', 'Repisa pintada de rojo', 'Guantes del Viento (cosmético)', 'L', 5);
  e(106, 'D2', [-1, 46, 11], 4, X, 'La Directa', 'De la primera repisa a la Cumbre sin caminos', 'Ninguna: se ve la cima', 'Capa del Viento (cosmético)', 'L', 5);
  e(107, 'F8', [0, 0, 0], 4, X, 'Las Siete Trampas', 'Las siete seguidas, sin punto de control', 'Entrar por la puerta negra', 'Título «Intocable»', 'E', 5);
  e(108, 'F3', [0, 0, 0], 4, D, 'La Maquinaria', 'Cruzar el Reloj entero sin tocar nada quieto', 'Con la sala vacía', 'Medalla del Reloj', 'E', 5);
  e(109, 'F7', [6, 6, 10], 4, D, 'Descenso Limpio', 'Bajar los 18 m de pozos sin hacerte daño', 'Asomarse al pozo norte', 'Voltereta dorada (cosmético)', 'L', 5);
  e(110, 'A5', [0, -8, 1], 4, X, 'La Línea de Bruno', 'Del anfiteatro al lago con seis trucos distintos', 'Ganar oro en el Escenario', 'Rival Bruno desbloqueado', 'L', 5);
  // 8 · templo
  e(111, 'H2', [0, 0, 0], 3, D, 'Los Anillos del Pozo', 'Tres anillos de 17 m que giran media vuelta y cambian de puerta', 'Trinquete, con agua en el Reloj', 'Acceso a las salas altas', 'C', 3);
  e(112, 'H2', [2, -2, 10], 3, D, 'La Espiral del Eje', 'Subir 29 m alrededor de la columna mientras se mueve', 'Con el Eje en marcha', 'Atajo del fondo a la Linterna', 'C', 3);
  e(113, 'H2', [-6, 6, 18], 4, X, 'Los Aros', 'Seis aros colgados: balanceo y giro en el aire', 'Con el óculo abierto', 'Medalla de los Aros', 'L', 4);
  e(114, 'H2', [10, 0, 12], 3, M, 'Los Brazos', 'Pasarelas que salen del muro al bajar el Eje', 'La posición del Eje', 'Puente a la sala del Vuelo', 'E', 3);
  e(115, 'H3', [-6, -18, -28], 2, D, 'Las Hornacinas', 'Cuatro cuartos en las paredes; cada uno se abre en un estado de la máquina', 'Relieves sin acabar', 'Reliquia 11 y dos cofres', 'C', 4);
  e(116, 'H4', [0, 0, 0], 4, M, 'La Vuelta al Templo', 'Circuito de 300 m por galerías, torres y molduras', 'Banderín rojo', 'Medallas del Templo y su fantasma', 'L', 5);
  e(117, 'H3', [0, -10, -30], 3, D, 'La Garganta', 'Sala de cuatro niveles que se cruza por paredes que salen y entran', 'La posición del Eje', 'Sello 3', 'C', 3);
  e(118, 'H3', [5, 0, 12], 3, D, 'El Trazo', 'Todo lo aprendido en 90 m, detrás del Eco', 'Los seis sellos anteriores', 'Sello 7 y Fragmento del Pulso', 'C', 4);
  e(119, 'H5', [0, 30, 14], 2, D, 'La sala del Arquitecto', 'Bajo la cubierta dorada, sin puerta por dentro', 'Una ventana que no corresponde a ninguna sala', 'Los planos: modo Maestría', 'L', 6);
  e(120, 'H6', [0, 0, 10], 4, X, 'La Cima', 'Del suelo a los 53 m por fuera, sin puntos de control', 'Con los siete sellos', 'Estela del Alba y título «Voz de las Ruinas»', 'L', 6);

  // CONEXIONES: [de, a, tipo, por dónde, prueba en la maqueta]
  const CON = [
    ['C2', 'B1', 'pedida', 'Ciudad → Foro: de los últimos tejados al puente este; por abajo, la alcantarilla'], ['C3', 'B4', 'pedida', 'Ciudad → Foro: alcantarilla de los Escribas y salida al Foso'],
    ['B1', 'H1', 'pedida', 'Foro → Templo: puente norte y escalinata'], ['B4', 'H4', 'oculta', 'Foro → Templo: cornisa del foso norte y muros de la escalinata'], ['C2', 'H5', 'pedida', 'Ruta alta: acueducto de los tejados a la segunda terraza (+18)'],
    ['H5', 'I2', 'pedida', 'Templo → Santuario: Acueducto del Alba, con tres vanos rotos'], ['H4', 'I1', 'pedida', 'Templo → Santuario: galería este y escalera del Peñón'],
    ['D1', 'G2', 'pedida', 'Acantilados → Cascadas: la Red de Puentes baja a la Cornisa del Vacío'], ['G2', 'E2', 'pedida', 'Acantilados → Cascadas: la Cornisa llega al lago por fuera'],
    ['E2', 'F6', 'pedida', 'Cascadas → Cámaras: túnel inundado bajo el lago', 'Tunel del lago'], ['F9', 'A4', 'pedida', 'Cámaras → Ruinas exteriores: salida tras el coloso sur', 'Raices-coloso'],
    ['A1', 'A4', 'principal', 'Vía principal'], ['A4', 'B3', 'principal', 'Bajada al puente roto'], ['A5', 'B3', 'principal', 'Senda del anfiteatro'], ['A4', 'H1', 'pedida', 'Ruinas exteriores → Templo y Ciudad: vía del norte'], ['H1', 'C2', 'pedida', 'Ruinas exteriores → Ciudad: galerías del norte y Calle Mayor, sin pasar por el Foro', 'Calle Mayor, tramo alto'],
    ['B3', 'B1', 'principal', 'Puente que se cae'], ['B1', 'C1', 'principal', 'Puente este'], ['B1', 'G1', 'principal', 'Escalinata sur', 'Escalinata sur del Foro'], ['A1', 'A3', 'secundaria', 'Restos del acueducto'], ['A3', 'A2', 'secundaria', 'Viga del acueducto'], ['A2', 'A4', 'secundaria', 'Puerta este del palacio'],
    ['A5', 'E1', 'principal', 'Cuesta de Bruno', 'Cuesta de Bruno al anfiteatro bajo'], ['E1', 'E4', 'principal', 'Senda alta', 'Senda de las terrazas, alta'], ['E4', 'E3', 'principal', 'Senda media', 'Senda de las terrazas, media'], ['E3', 'E2', 'principal', 'Bajada al lago', 'Bajada al lago'], ['E2', 'E5', 'secundaria', 'Piedras del lago'],
    ['C1', 'C2', 'principal', 'Toldos y balcones'], ['C1', 'C3', 'principal', 'Cuesta del Mercado', 'Cuesta del Mercado'], ['C3', 'C6', 'principal', 'Cuesta del Sur', 'Cuesta del Sur'], ['C3', 'C4', 'secundaria', 'Calle de las sombras'], ['C1', 'C5', 'principal', 'Calle Mayor'], ['C6', 'G1', 'principal', 'Paseo del Sur'], ['C4', 'D1', 'secundaria', 'Rampa del Barranco', 'Rampa del Barranco'],
    ['C5', 'D2', 'principal', 'Escalera del Vigía y repisas', 'Escalera del Vigía'], ['C5', 'D3', 'principal', 'Escalera del Vigía y Subida al Viento', 'Subida al Viento'], ['D3', 'D4', 'secundaria', 'Collado del norte'], ['D4', 'I1', 'oculta', 'Las rocas del collado: del último piso de la Atalaya a los anillos del Peñón'], ['G2', 'E5', 'oculta', 'Grieta que sube de la Cornisa al Observatorio'], ['F8', 'F11', 'camara', 'Salida del Pasillo', 'Trampas-Vapor'], ['E4', 'E3', 'oculta', 'Tras la segunda cascada', 'Tras la cascada'], ['D1', 'D2', 'secundaria', 'Primera repisa'], ['D2', 'D3', 'secundaria', 'Última repisa'],
    ['G1', 'F1', 'oculta', 'La boca que se ve desde el puente', 'Boca del paseo'], ['F1', 'F4', 'camara', 'Rampa', 'Galeria-Cisterna'], ['F6', 'F4', 'camara', 'Paso medio inundado', 'Inundado-Cisterna'], ['F1', 'F2', 'camara', 'Puerta del torno', 'Galeria-Prensa'], ['F2', 'F3', 'camara', 'Rampa de engranajes', 'Prensa-Reloj'], ['F3', 'F5', 'camara', 'Desagüe de la arena', 'Reloj-Lago ciego'], ['F4', 'F5', 'camara', 'Aliviadero', 'Cisterna-Lago ciego'], ['F5', 'F7', 'camara', 'Paso bajo', 'Lago ciego-Pozos'], ['F5', 'F8', 'camara', 'La puerta negra', 'Lago ciego-Trampas'], ['F7', 'F11', 'camara', 'Chimenea', 'Pozos-Vapor'],
    ['F11', 'C1', 'oculta', 'Pozo del Mercado', 'Vapor-pozo del mercado'], ['F4', 'F9', 'oculta', 'El Conducto', 'Conducto al Templo'], ['F9', 'H2', 'oculta', 'Subida de servicio', 'Raices-Pozo del Templo'], ['F9', 'F10', 'oculta', 'Raíz hueca', 'Raices-Sala del Rio'], ['F10', 'B4', 'oculta', 'Buceando desde el Foso'], ['B4', 'B1', 'secundaria', 'Losas que se hunden'], ['B1', 'B2', 'secundaria', 'Puerta del Círculo'], ['C6', 'F2', 'oculta', 'Escalera de los Cinco Escribas'],
    ['H1', 'H2', 'principal', 'Vestíbulo'], ['H2', 'H3', 'principal', 'Anillos y brazos'], ['H1', 'H4', 'secundaria', 'Galerías'], ['H4', 'H5', 'secundaria', 'Repisas de la fachada'], ['H5', 'H6', 'secundaria', 'Terraza dorada'], ['H3', 'H6', 'oculta', 'Ventana del Trazo'], ['H2', 'B1', 'oculta', 'El Canal: tobogán del derrumbe hasta el Foso'], ['I2', 'I3', 'principal', 'Último arco'], ['I1', 'I3', 'principal', 'Escalera del Peñón', 'Escalera del Santuario'], ['H4', 'A2', 'secundaria', 'Galería oeste']];
  root.ELEM = { LUG, EL, CON };
  if (typeof module !== 'undefined') module.exports = root.ELEM;
})(typeof window !== 'undefined' ? window : globalThis);
