"""TEMPLO DE RUINAS OLVIDADAS · contenido ampliado. Coordenadas del Templo: x = este, n = norte, h = altura (metros),
con el Eje en 0/0. En la región hay que sumar 90 al norte. Lo comprueba comprobar_templo.py."""

# ------------------------------------------------------------------ sectores: cajas (x0,x1,n0,n1,h0,h1) y niveles
import math
SEC = {
 "S1": ("Sala del Salto", [(-36,-14,-14,20,-7,11)], [-7,0,5,9]),
 "S2": ("Sala de la Balanza", [(14,36,-14,20,-7,11)], [-7,0,5,9]),
 "S3": ("La Garganta", [(-30,-14,-34,20,-30,-9)], [-28,-22,-16,-11]),
 "S4": ("Nave de los Péndulos", [(14,36,-34,20,-30,-9)], [-28,-22,-16,-11]),
 "S5": ("Sala del Vuelo", [(-25,-14,-25,13,13,33)], [13,18,23,28]),
 "S6": ("Torre de la Altura", [(14,25,-25,13,13,33)], [13,18,23,28]),
 "S7": ("Galería del Trazo", [(-25,25,14,25,13,33)], [13,19,25,30]),
 "P":  ("El Pozo y el Vestíbulo", [(-13,13,-13,13,-17,34),(-13,13,-36,-14,0,11)], [-17,0,12,24]),
 "C":  ("Cimientos y Taller", [(-13,13,-36,-14,-30,-8),(-13,13,14,36,-30,-8),(-9,9,-9,9,-32,-20),(-13,13,14,36,0,11)], [-30,-22,-14,2]),
 "T":  ("Cubiertas y Linterna", [(-38,38,-38,38,12,20),(-31,31,-31,31,18,30),(-25,25,-25,-14,13,33),(-15,15,-15,15,34,42),(-7,7,-7,7,42,53)], [12,24,34,43]),
}
LEMA = {
 "S1": "Aprender a mirar antes de saltar", "S2": "Tu cuerpo también pesa", "S3": "La pared es el suelo", "S4": "El tiempo se puede montar",
 "S5": "Soltarse", "S6": "La luz dibuja el camino", "S7": "Todo, sin pararse", "P": "El corazón de la máquina", "C": "Quien movía todo esto", "T": "La cima que se ve desde la llegada"}
IDEN = {
 "S1": "Veintiséis columnas de arenisca gastadas por los pies, sobre un aljibe de arena. Luz a rayas desde los óculos",
 "S2": "Una balanza de bronce de 16 m que ocupa la sala entera, con cadenas como troncos y platillos donde cabe una casa",
 "S3": "Un cañón de piedra negra de 54 m, estrecho y altísimo. Paneles de bronce que asoman y se esconden en las paredes",
 "S4": "Una nave de catedral puesta del revés: del techo cuelgan cinco pesas de 9,4 m, y el suelo está muy abajo",
 "S5": "Un pozo de luz con estandartes azules, barras de bronce colgadas de cadenas y golondrinas",
 "S6": "Una torre a oscuras con tres espejos. Donde da el rayo, la piedra saca cornisas",
 "S7": "Un anillo de mármol blanco y oro, roto en tramos, por donde corre el Eco",
 "P": "Pozo de 26 × 26 m y 51 de alto con el Eje en medio, tres anillos dentados y los canales del agua a la vista",
 "C": "Engranajes de seis metros, aljibes con arcos y el taller donde se dibujó todo",
 "T": "Terrazas al aire libre, viento, cúpula dorada y toda la región debajo"}

# ------------------------------------------------------------------ mecánicas: L funciona en el juego · A hay algo empezado, sin probar en el Templo · N por crear
MEC = {
 "salto": ("Salto, precisión y caída con rodada","L"), "trepar": ("Trepar, colgarse y avanzar de lado","L"), "pared": ("Wallrun, wallclimb y tic-tac","L"),
 "vault": ("Kong, doble kong, kong inverso y pasavallas","L"), "barra": ("Barras: balanceo y vuelo","L"), "acro": ("Mortales, rondada, macaco, hook y TD Raíz","L"),
 "movil": ("Plataforma móvil y ascensor","L"), "aire": ("Corriente de aire que empuja","L"), "nado": ("Nadar y zambullirse","L"),
 "losa": ("Losas que se pisan en orden","A"), "brazo": ("Pasarelas y repisas que salen del muro","A"), "pendulo": ("Péndulos que se montan","A"), "eco": ("El Eco: rival que corre delante","A"), "estilo": ("Losas que reconocen un truco","A"), "giro": ("Discos y engranajes que giran contigo encima","A"),
 "agua": ("La corriente única, con sus tres destinos","N"), "eje": ("El Eje: columna de 29 m que sube y baja","N"), "anillo": ("Anillos que cambian de puerta","N"), "luz": ("Espejos y piedras que salen con la luz","N"),
 "pareja": ("Columnas por parejas","N"), "balanza": ("Balanza que nota tu peso","N"), "panel": ("Paneles que siguen al Eje","N"), "contra": ("Barras con contrapeso","N"), "arena": ("Arena que baja y sube","N"),
 "sube": ("Agua que sube de nivel","N"), "canal": ("Deslizarse por un canal","N"), "carga": ("Empujar y llevar piezas","N"), "son": ("Pistas de sonido con posición","N")}

# ------------------------------------------------------------------ qué hace cada mando en cada sector
MANDO = {
 "Agua en la Balanza": {"S1":"Suben las tres columnas pesadas: camino a la galería","S2":"Platillo cargado: se puede equilibrar","S7":"Camino corto y duro","P":"La palanca del Eje obedece","C":"La noria se para: se trepa por ella"},
 "Agua en el Reloj": {"S2":"El platillo se vacía y sube: ascensor","S4":"Los péndulos se mueven","S7":"Camino con péndulos","P":"El trinquete de los anillos obedece","C":"Giran los engranajes"},
 "Agua en la Torre": {"S1":"El aljibe se vacía: aparece el fondo","S5":"Cortinas de agua: la corriente de aire sube","S6":"Ascensor en marcha","S7":"Camino por las cascadas","T":"Las gárgolas echan agua: se abre el canalón"},
 "Eje a −17": {"S3":"Paneles bajos","S5":"Barras altas","P":"Puente en el fondo","T":"La cúpula queda cerrada"},
 "Eje a 0": {"S3":"Paneles altos","S4":"Las cadenas quedan tensas: se puede ir de viga en viga","S5":"Barras altas","P":"Puente en el primer anillo","C":"El Taller se abre"},
 "Eje a +12": {"S1":"El arco del fondo queda al alcance","S2":"El brazo se inclina: rampa a la galería alta","S5":"Barras bajas: camino pegado al suelo","P":"Puente en el segundo anillo","T":"El Eje levanta la cúpula: se entra por debajo","C":"Queda libre el hueco bajo el Eje"},
 "Anillo hacia Altura": {"S6":"Puente a la Torre","S2":"La galería alta da al Pozo","T":"Escalera del este"},
 "Anillo hacia Vuelo": {"S5":"Puente a la Sala del Vuelo","S1":"La galería alta da al Pozo","S4":"El contrapeso del anillo baja: queda una viga nueva","T":"Escalera del oeste"},
 "Luz en la Garganta": {"S3":"Pasarela de piedra bajo el rayo","C":"Un reflejo enciende los relieves del aljibe"},
 "Luz en Vuelo": {"S5":"La barra que faltaba","S1":"Por el óculo cae un rayo sobre el suelo de arena"},
 "Luz en el Trazo": {"S7":"Se enciende el camino","S6":"La torre queda a oscuras: se ven las marcas pintadas","T":"La Linterna brilla y enseña su puerta"}}

# ------------------------------------------------------------------ conexiones que cambian y atajos (origen, destino, condición, texto)
ATAJOS = [
 ("3 Pared","1 Salto","s3","La Chimenea: un tiro vertical con cornisas que une la Garganta con el Salto"),
 ("4 Pendulo","2 Peso","s4","La Cadena Mayor: la pesa del centro sube hasta la Balanza"),
 ("5 Vuelo","1 Salto","s5","El Hueco de las Golondrinas: caída por tramos del Vuelo al Salto, con repisas para volver"),
 ("5 Vuelo","Anillo III","s5","La Ventana Azul: del Vuelo al anillo alto"),
 ("6 Altura","2 Peso","s6","El Tiro del Ascensor: baja hasta la galería de la Balanza"),
 ("6 Altura","Cubiertas","s6","La Puerta del Alba: de la Torre a la segunda terraza"),
 ("Cimientos","Vestibulo","s2","El Montacargas del Taller: de los cimientos al Vestíbulo")]
CONEX = {
 "S1":"Con el anillo hacia Vuelo, su galería alta sale directa al Pozo. Con el Eje a +12 se alcanza el arco que lleva a la Chimenea",
 "S2":"Con el anillo hacia Altura, su galería alta sale al Pozo. Con el Reloj en marcha, el platillo hace de ascensor hacia la Cadena Mayor",
 "S3":"Con el Eje abajo se sale por el fondo; con el Eje a 0, por el primer anillo; con luz, por la Chimenea hacia el Salto",
 "S4":"Parada, comunica por abajo con los Cimientos. En marcha, la pesa central lleva a la Balanza",
 "S5":"Su puente existe solo con el anillo hacia Vuelo. Después, la Ventana Azul y el Hueco de las Golondrinas la unen con el Trazo y el Salto",
 "S6":"Su puente existe solo con el anillo hacia Altura. Después baja a la Balanza y sale a las terrazas",
 "S7":"Tres entradas distintas según dónde esté el agua; la salida es siempre el Eje, que baja al Corazón"}

# ------------------------------------------------------------------ rutas: movimiento, rumbo (grados desde el norte), metros, desnivel
# x pared exenta, que se construye para esa carrera · =D01 aquí está ese desafío
# a andar · s salto · p precisión · t trepar · w pared · v vault · c caer · b barra a barra · m lo lleva un mecanismo
RUTAS = [
 ("S1","P","Las Parejas","",(-15,0,0),"a270,2,0 p270,2.6,0 p300,2.7,.3 =D01 p250,2.7,0 s290,3,0 s270,3,0 p300,2.7,.3 t0,1.7,2.4 =D02 t330,1.7,2.3 s300,1.7,0 w0,6.2,.3 s60,2.8,0 t60,1.7,2.2 v90,1.4,.9 s90,2.8,.3 s100,2.8,0 =D03"),
 ("S1","A1","El Fondo del Aljibe","agua en la Torre",(-16,-8,0),"c270,1.6,-3.4 c280,2.6,-3 a300,7,0 v320,1.6,1 p330,2.6,0 t0,1.8,2.3 t20,1.7,2.4 s0,2.6,0"),
 ("S1","A2","La Viga de los Canteros","",(-15,8,0),"t0,1.7,2.4 t330,1.7,2.5 a270,4,0 v270,1.6,.8 x270,6,.1 s225,2.6,-.4 p240,2.4,0"),
 ("S2","P","El Brazo","agua en la Balanza",(15,0,0),"a90,3,0 v90,1.5,.9 s90,2.8,0 =D05 a90,7,.8 =D06 m90,2,1.5 a0,4,.3 t0,1.7,2.3 s350,2.8,.2 s330,2.9,0 t340,1.7,2.2 s0,2.6,.3 =D07"),
 ("S2","A1","Los Sacos","",(16,-8,0),"v90,1.4,1.2 t70,1.8,2 s80,3,-.4 s60,2.9,.2 t20,1.7,2.2 x10,6.4,.2 s330,2.6,0"),
 ("S2","A2","Por Debajo de las Cadenas","",(16,10,0),"c90,2.4,-3.2 c100,2.6,-3.4 a120,8,0 t90,1.7,2.3 t60,1.7,2.4 b0,2.6,0 b0,2.6,0 s350,2.6,-.5 t20,1.7,2.4"),
 ("S3","P","Los Paneles Bajos","Eje a −17",(-15,-2,-17),"a180,3,0 w180,7,-.4 s215,3,0 s225,2.8,0 s250,2.6,0 w180,6.8,-.2 =D09 t170,1.7,2.4 t160,1.7,2.4 t150,1.7,2.3 =D10 s60,2.8,0 s45,2.9,0 w0,7.2,-.2 s0,2.8,0 w0,7,-.2 v0,1.4,.6 w0,7,-.2 s330,2.8,0 s310,2.8,0 s300,3,0 w0,7,0 =D11"),
 ("S3","A1","Los Paneles Altos","Eje a 0",(-15,2,-11),"s280,3,0 s275,3,0 w180,7,-.3 s180,2.8,0 w180,7,-.2 s180,2.8,-.3 w180,6.6,-.3 c170,2,-2.8 s170,2.8,0"),
 ("S3","A2","El Lecho Seco","",(-16,-6,-16),"c270,1.8,-3.4 c200,2.2,-3.3 c200,2.2,-3.2 a190,9,0 v180,1.5,1.2 t170,1.7,2.4 t160,1.7,2.4 s170,2.6,0"),
 ("S4","P","A Lomos de las Pesas","agua en el Reloj",(15,0,-17),"a110,4.5,0 s120,2.8,0 =D13 m150,6,0 s170,2.8,-.3 =D14 m180,6.5,0 s150,2.8,-.3 s130,3,0 s100,3,0 s95,3.2,.2 w180,6.4,.2 s280,3,0 t290,1.7,2.3 =D15"),
 ("S4","A1","De Viga en Viga","Eje a 0",(15,6,-11),"a90,3,0 p100,2.6,0 p130,2.6,.3 a180,7,0 s170,3,-.4 a180,6,0 p190,2.6,0 c180,2,-2.6"),
 ("S4","A2","Entre las Pesas Paradas","péndulos parados",(16,-4,-16),"c100,2.6,-3.2 c120,2.4,-3.2 c140,2.4,-3.2 a170,9,0 v180,1.5,1.1 t180,1.7,2.4 t170,1.7,2.5 t190,1.7,2.4 s180,2.6,0"),
 ("S5","P","Seis Barras","Eje a −17 o 0",(-15,0,13),"a240,3,0 t180,1.7,2.4 s190,2.6,0 =D17 b180,2.8,.2 b180,2.8,.2 b180,2.8,.2 s180,2.8,-.4 t270,1.7,2.4 s270,2.8,0 s270,1.5,0 w0,7,.2 =D18 s10,2.8,.2 t20,1.7,2.4 b0,2.8,.2 b0,2.8,.2 s0,2.8,0 t0,1.7,2.4 t20,1.7,2.4 =D19"),
 ("S5","A1","La Corriente","agua en la Torre",(-15,4,13),"a270,4,0 m0,2,5 s300,2.6,0 m180,3,5 s180,2.8,0 v180,1.4,.9 s190,3,-.3"),
 ("S5","A2","A Ras de Suelo","Eje a +12",(-15.2,-3,13),"b180,2.6,0 b180,2.6,0 s180,2.8,-.2 v180,1.5,1 w180,6,.2 t0,1.7,2.4 t340,1.7,2.4 s0,2.6,0"),
 ("S6","P","Las Cornisas de Luz","rayo del óculo",(15,0,13),"a90,3,0 t60,1.7,2.4 =D21 s10,2.6,0 t330,1.7,2.4 s0,2.6,.2 t10,1.7,2.4 =D22 s90,3,0 s100,1.7,0 w180,7,.2 s180,2.8,0 w180,7,.2 t200,1.7,2.4 s200,2.8,0 t190,1.7,2.4 s190,2.6,.2 t270,1.7,2.2 =D23"),
 ("S6","A1","El Ascensor por Fuera","agua en la Torre",(15,-4,13),"a90,4,0 m90,1,5 s100,2.6,0 m180,1,5 s170,2.8,.2 t180,1.7,2.4 v180,1.4,.9"),
 ("S6","A2","Contra la Luz","luz en el Trazo",(16,6,13),"t0,1.7,2.4 t90,1.7,2.4 t0,1.7,2.4 p110,2.4,0 t200,1.7,2.4 t160,1.7,2.4 s180,2.8,-.4"),
 ("S7","P","El Camino Corto","agua en la Balanza",(-23,14.7,25),"s80,2.8,0 =D25 v90,1.5,1 s90,3.1,-.4 w90,7,.2 s90,2.8,0 p90,2.6,.3 =D26 t90,1.7,2.3 s90,3,0 v90,1.4,.9 s90,2.8,-.3 w90,7,-.2 s90,2.8,0 s70,2.8,-.4 s0,2.8,0 s0,2.8,0 s350,2.8,0 w270,7,.2 s270,2.8,0 w270,7,.2 v270,1.4,.9 s270,3,-.2 w270,7,0 s270,3,0 =F4"),
 ("S7","A1","El Camino de las Pesas","agua en el Reloj",(-23,15,19),"a90,3,0 s90,2.8,0 m90,6.5,0 s90,2.8,.2 m90,6.5,0 s90,2.8,0 t90,1.7,2.4 w90,6.6,0 t90,1.7,2.4 s90,2.8,0"),
 ("S7","A2","El Camino del Agua","agua en la Torre",(-23,24,13),"p90,2.6,0 p90,2.6,.3 v90,1.5,1 s90,3,0 w90,6.4,.2 b90,2.8,0 b90,2.8,0 s90,2.8,-.3 t100,1.7,2.4 t80,1.7,2.4 w90,6.6,.2 t100,1.7,2.4"),
 ("P","P","La Espiral del Eje","Eje en marcha",(4,-4,-16),"t0,1.7,2.4 t340,1.7,2.4 s300,2.8,0 t270,1.7,2.4 t220,1.7,2.4 s200,2.8,.2 t180,1.7,2.4 t120,1.7,2.4 s90,2.8,0 t60,1.7,2.4 t0,1.7,2.4"),
 ("P","A1","La Losa Hundida","",(-12,-10,0),"p0,2.6,0 p0,2.7,0 v0,1.5,.8 s0,2.8,-.3 w0,6.2,.2 t90,1.7,2.4 p90,2.4,0"),
 ("C","P","Los Dientes","agua en el Reloj",(0,16,-22),"a0,2,0 p20,2.4,.4 m0,4,2.2 s340,2.6,0 m0,4,2.2 v0,1.4,.9 t90,1.7,2.4 s120,2.6,0"),
 ("C","A1","El Aljibe Gemelo","",(0,-16,-14),"c180,2.2,-3.4 p180,2.6,0 p200,2.6,0 s170,2.8,-.4 x180,6.4,0 t90,1.7,2.4 p80,2.4,0"),
 ("T","P","La Fachada del Mediodía","",(12,-34,12.5),"v0,1.5,1 t0,1.8,2.4 t270,1.7,2.4 w270,6.4,.2 t270,1.7,2.4 s270,2.8,0 t270,1.7,2.4 t0,1.6,1.6"),
 ("T","A1","El Costillar de la Cúpula","",(-10,-13,34),"t0,1.7,2.2 p20,2.6,.4 p30,2.6,.4 t0,1.7,2.2 s20,2.8,.2 t40,1.7,2"),
]

# ------------------------------------------------------------------ contenido
# clase|sector|x,n,h|marcas|nombre|qué se hace|mecánicas|condición|dificultad|segundos sin fallos|premio o para qué sirve|pista
# marcas: ! obligatorio · p prueba de precisión · a zona elevada · o escondido · v secreto que se ve en la arquitectura
_T = """
D|S1|-22,2,0|!|Las Parejas|Doce columnas unidas de dos en dos: al pisar una, su pareja sube. Se cruza leyendo qué columna te hará falta después|pareja,salto||1|70|Llegar a la galería baja|Cada pareja lleva el mismo dibujo en el capitel
D|S1|-33,8,3|!|La Escalera que Olvida|Siete columnas que bajan 40 cm cada vez que las pisas. Repetir camino te deja sin él|pareja,trepar||2|60|Abre la rueda del aljibe|El borde de cada columna está gastado según lo que baja
D|S1|-27,14,9|!|El Dibujo del Cantero|Tres líneas pintadas sobre las mismas columnas. Hay que recorrer la que no se cruza a sí misma|salto,losa||2|80|Sello 1 · Salto|El cantero firmó solo una de las tres
D|S1|-30,-8,9||Veintiséis de Veintiséis|Pisar todas las columnas de la sala una sola vez y salir por donde entraste|pareja,salto||4|120|Cofre de maestría del Salto|Una columna del friso está tallada con las 26 marcas
D|S2|22,2,0|!|El Fiel|Cargar el platillo con agua y repartir arena y tu propio peso hasta que el brazo de 16 m quede a nivel|balanza,agua|ag=B|2|110|El brazo se convierte en puente|El suelo tiene grabada la sombra del brazo nivelado
D|S2|31,-4,1|!|Correr contra el Brazo|El brazo cede hacia donde estás: hay que cruzarlo antes de que toque fondo, con dos muretes por medio|balanza,vault|ag=B|2|45|Llegar al platillo del este|El polvo resbala hacia el lado que baja
D|S2|28,14,5|!|Los Tres Cestos|Tres cestos cuelgan de una misma cuerda. Lo que sube uno lo bajan los otros dos: hay que elegir en cuál saltar|balanza,trepar||3|90|Sello 2 · Peso y la palanca del Eje|Las poleas tienen uno, dos y tres surcos
D|S2|20,-10,9||Sin Romper el Equilibrio|Cruzar la sala por arriba sin que el brazo se incline más de cuatro grados|balanza,salto|ag=B|4|75|Cofre de maestría de la Balanza|Una campanilla suena cuando te pasas
D|S3|-22,-10,-17|!|La Garganta Respira|Los paneles salen y entran de dos en dos. Cuatro carreras por la pared siguiendo su compás|panel,pared|ej=-17|2|60|Llegar al rellano del eco|Se oye el aire antes de que asome cada panel
D|S3|-20,-28,-20|!|Pared contra Pared|El cañón se estrecha a tres metros: se sube con tic-tac de lado a lado, 8 m|pared|ej=-17|3|40|Salida al nivel alto|Dos hileras de huellas, una en cada pared
D|S3|-24,14,-13|!|El Panel que Vuelve|El último panel regresa a su hueco contigo dentro. Hay que quedarse, no saltar|panel,brazo|ej=-17|3|45|Sello 3 · Pared|El único panel sin marcas de pies en el borde
D|S3|-21,-20,-11||Un Solo Aliento|Recorrer los 54 m del cañón sin tocar ninguna repisa de descanso|pared,panel|ej=0|5|35|Cofre de maestría de la Garganta|Una línea de latón sin interrupciones a la altura de la cadera
D|S4|24,-6,-16|!|La Primera Pesa|Subirse a un péndulo en marcha, esperar en lo alto y bajarse en la repisa de enfrente|pendulo,salto|ag=R|2|40|Entrar en la nave|La repisa está gastada solo en el lado donde llega la pesa
D|S4|26,-16,-17|!|El Desfase|Dos péndulos que no van a la vez. Solo coinciden cada cuatro vaivenes|pendulo|ag=R|3|70|Llegar a la viga maestra|Cada uno golpea una nota; juntas forman un acorde
D|S4|30,-28,-15|!|El Corazón del Reloj|Tres hojas que se esquivan y una pesa que se monta, en una sola tirada de 40 m|pendulo,pared|ag=R|3|60|Sello 4 · Péndulo|Un reloj de pared parado marca el orden de las hojas
D|S4|20,8,-11||Los Cinco Vaivenes|Montar las cinco pesas seguidas sin pisar piedra|pendulo,barra|ag=R|5|60|Cofre de maestría de los Péndulos|Las cinco pesas llevan una huella cada una
D|S5|-20,-6,17|!|Lo que Baja al Agarrarlo|Al colgarte de una barra, esa baja y la siguiente sube. Hay que soltarse en el momento justo|contra,barra|ej!=12|2|55|Llegar al nido alto|Las cadenas de cada barra pasan por la polea de la siguiente
D|S5|-18,-18,20|!|La Barra que Espera|Barras sueltas y estandartes por los que se corre: tres maneras de cruzar el mismo vacío de 14 m|contra,pared|ej!=12|3|50|Subir a la planta del óculo|Los estandartes rasgados señalan por dónde se corrió
D|S5|-22,8,26|!|El Óculo|Cuatro contrapesos cierran el óculo. Hay que colgarse de cada uno en el orden en que chirría|contra,son|ej!=12|3|100|Sello 5 · Vuelo y la luz entra en la Torre|El más oxidado suena primero
D|S5|-16,-22,28||Mortal con Destino|Seis barras seguidas saliendo de cada una con un mortal distinto|barra,acro|ej!=12|5|45|Cofre de maestría del Vuelo|Un mosaico enseña seis figuras del revés
D|S6|19,-4,15|!|Donde Da la Luz|Al girar el primer espejo salen unas cornisas y se esconden otras. Hay que dejar puesto el camino antes de subir|luz,trepar||2|80|Llegar al segundo espejo|Las cornisas guardadas dejan una rendija oscura
D|S6|17,8,21|!|La Sombra del Pilar|Tu propio cuerpo tapa el rayo: si te paras en medio, desaparece la piedra que ibas a pisar|luz,salto||3|60|Llegar al tercer espejo|Se ve tu sombra crecer sobre la pared
D|S6|22,-16,27|!|Tres Espejos|Llevar un rayo por tres rebotes hasta la lente, moviéndose por las cornisas que cada giro deja|luz,trepar||3|130|Sello 6 · Altura y los espejos|La lente está empañada menos en el punto exacto
D|S6|23,4,32||Solo Manos|Subir los 20 m de la Torre sin apoyar los pies en ninguna cornisa|trepar|lu=T|5|70|Cofre de maestría de la Altura|A oscuras se ven marcas de tiza blanca
D|S7|-20,20,13|!|Ensayo General|El Eco enseña cada tramo una vez, despacio. Hay que repetirlo antes de que se borre|eco,salto|lu=T|2|80|Aprender las doce acciones del Trazo|Su estela tarda en apagarse
D|S7|4,20,25|!|El Relevo|El Eco corre por arriba y tú por abajo. Cada uno pisa la losa que abre el camino del otro|eco,losa|lu=T|3|75|Abre la puerta del Trazo|Tus losas son azules y las suyas doradas
D|S7|20,18,30||Tres Caminos, un Final|Completar el Trazo por el camino corto, el de las pesas y el del agua, uno detrás de otro|eco,agua|lu=T|5|200|Cofre de maestría del Trazo|El suelo dibuja una trenza de tres hilos
D|P|0,-26,0|!|Las Seis Losas del Vestíbulo|Pisar cuatro símbolos en el orden del techo; dos sobran|losa||1|60|Abre el Pozo|El techo se ve entero solo desde la puerta
D|P|4,4,12|!|Las Tres Palancas|Bajar tres palancas a tres alturas antes de que vuelva la primera, con el Eje en marcha|eje,trepar|ag=B|3|70|El Eje obedece desde todas las plantas|Cada palanca zumba en su nota mientras aguanta
D|P|-8,6,24||Los Anillos en Marcha|Dar la vuelta al Pozo pasando de un anillo a otro mientras giran en sentidos contrarios|anillo,salto|ag=R|4|80|Atajo entre las dos alas altas|Los dientes gastados señalan dónde se cruzan
D|C|0,24,-20|!|La Escalera de Engranajes|Subir por seis ruedas que giran, cada una más pequeña y más rápida|giro,salto|ag=R|3|70|Llegar a la sala de los frenos|La grasa brilla en los dientes que se pisan
D|C|0,-26,-20||El Aljibe Gemelo|Dos aljibes unidos: el agua que sacas de uno sube en el otro. Hay que cruzar por los dos|sube,salto||3|110|Entrada al Conducto|Las marcas de agua de los muros no están a la misma altura
D|T|0,-31,18||La Fachada del Mediodía|Subir por fuera 24 m entre columnas, molduras y estandartes, con viento|trepar,pared,aire||4|70|Entrar en el Templo por la segunda terraza|Desde la escalinata se ven los huecos entre molduras
M|S1|-18,-4,0||Dos y Dos|Precisión de ida y vuelta entre dos columnas iguales|salto||1|15|Calienta para Las Parejas|
M|S1|-34,-2,0|p|La Columna Sola|Precisión de 3 m a un capitel de 40 cm|salto||3|12|Pasa por encima de la moneda 1|
M|S1|-26,-12,-3||Kong sobre la Tapa|Kong largo por encima de un sarcófago de 1,2 m y caída a un capitel|vault,salto||2|10|Lleva al Fondo del Aljibe|
M|S1|-35,18,5|a|El Friso|Avanzar colgado por 9 m de friso con dos huecos|trepar||2|25|Lleva a la cornisa del rincón noroeste|
M|S1|-20,18,5||La Vuelta del Cantero|Wallrun, tic-tac y agarre en una esquina|pared,trepar||3|12|Atajo a la galería alta|
M|S1|-24,6,9||Caer Bien|Caída de 6 m rodando entre dos columnas|salto||2|8|Vuelta rápida al suelo de la sala|
M|S2|18,-6,2||Muretes de Plomo|Tres vallas seguidas de alturas distintas: pasavallas, kong y kong inverso|vault||2|12|Coge velocidad para el brazo|
M|S2|34,-10,3|p|Sobre el Fiel|Tres precisiones por los clavos de bronce de 50 cm del eje de la balanza|salto||3|15|Lleva a la hornacina de la reliquia 9|
M|S2|34,16,9|a|La Cadena Tensa|Cruzar 7 m colgado bajo la cadena mayor|trepar,barra||3|20|Lleva al palco del Contable|
M|S2|26,-12,-6||El Contrapeso Hueco|Pasar deslizándose por dentro de una pesa que oscila poco|salto,movil||2|10|Sale al foso de los platillos|
M|S2|16,18,5||Tic-tac de los Sacos|Subir entre dos pilas de sacos separadas 1,6 m|pared||2|12|Atajo a la galería|
M|S2|30,6,9||Doble Kong en el Palco|Dos barandas separadas 2,4 m: se pasan con un solo doble kong|vault||4|8|Medalla del palco|
M|S3|-16,-14,-16||La Primera Carrera|Wallrun de 6 m sobre una red|pared||1|10|Aprender el gesto sin riesgo|
M|S3|-21,-2,-16|p|El Clavo|Salir de la pared a un perno de 45 cm|pared,salto||4|8|Pasa por la moneda 5|
M|S3|-16,-32,-28||El Lecho de Cantos|Seis piedras redondas en el fondo del cañón|salto||1|18|Lleva a la voz de la Garganta|
M|S3|-21,9,-12|a|El Balcón Negro|Wallclimb de 2,8 m desde una carrera corta|pared,trepar||3|10|Subir a la zona alta del oeste|
M|S3|-18,16,-22||Bajada en Zigzag|Bajar 10 m rebotando de pared a pared|pared||3|14|Atajo al lecho seco|
M|S3|-19,-28,-23||Side entre Paredes|Cruzar el estrecho con un side flip de pared a repisa|acro,pared||4|8|Atajo de un solo salto al rellano del eco|
M|S4|18,-12,-16||Bajo la Hoja|Pasar deslizándose bajo una hoja lenta|salto,pendulo||2|8|Lleva a la escalera del relojero|
M|S4|34,-10,-16|p|El Tope|Bajarse de la pesa a una ménsula de 50 cm|pendulo,salto|ag=R|4|10|Pasa por la moneda 7|
M|S4|32,14,-11|a|La Viga Maestra|Equilibrio de 12 m a 17 m de altura con dos vigas que cruzar por encima|salto,vault||3|22|Camino a los telares de cadenas|
M|S4|16,-30,-28||Los Cepos|Precisión entre los topes del suelo mientras pasan las sombras de las pesas|salto,pendulo|ag=R|3|14|Llegar al pie de la pesa quinta|
M|S4|34,-32,-22||Colgado de la Pesa|Balanceo desde el borde inferior de una pesa parada|barra,trepar|ag!=R|3|12|Alcanza la repisa del aprendiz|
M|S4|22,18,-22||La Rampa de Virutas|Carrera, kong y mortal hacia delante para salvar un foso de 4 m con caída|vault,acro||3|10|Atajo desde la entrada al fondo|
M|S5|-24,2,13||Primer Balanceo|Dos barras sobre una lona|barra||1|12|Aprender el gesto sin riesgo|
M|S5|-24,-12,18|p|El Alféizar|Soltarse de la barra y caer en un alféizar de 40 cm|barra,salto||4|8|Pasa por la moneda 9|
M|S5|-15,10,28|a|El Travesaño del Óculo|Dar la vuelta al óculo colgado de las manos|trepar||4|30|Llega al nido vacío|
M|S5|-20,-24,13||Estandarte Corrido|Wallrun de 8 m a sprint por un estandarte tenso|pared||3|10|Atajo al ala sur|
M|S5|-18,4,23||Vuelta y Media|Barra, giro en el aire y agarre de la barra que queda a tu espalda|barra,acro||4|8|Volver atrás sin bajar al suelo|
M|S5|-23,-20,23||Plancha y Fuera|Plancha en un muro bajo con mortal atrás a la terraza inferior|acro,vault||3|8|Bajada rápida|
M|S6|24,-8,13||Tres Agarres|Trepar tres cornisas fijas con descanso|trepar||1|15|Aprender el ritmo de la Torre|
M|S6|15,-22,18|p|La Repisa de Luz|Precisión a una piedra que solo está mientras la alumbras|luz,salto||3|12|Pasa por la moneda 11|
M|S6|24,12,31|a|El Alero del Alba|Volada sobre el vacío: colgarse de 1,2 m de alero y subir|trepar||4|14|Mirador de la Torre|
M|S6|16,2,26||La Rendija|Subir 5 m entre dos muros a un metro, con tic-tac cortos|pared||3|14|Une el segundo y el tercer espejo|
M|S6|23,-24,23||Caída a Tres Tiempos|Dejarse caer y agarrarse tres veces|trepar||2|10|Volver al primer espejo sin repetir la subida|
M|S6|20,-12,18||Kong al Vacío|Kong en el pretil y agarre a la cornisa de enfrente|vault,trepar||4|8|Se salta el segundo espejo|
M|S7|-12,17,19||Tres en Línea|Vault, salto y pared: tres acciones en línea|vault,pared||1|10|Entrar en el Trazo con velocidad|
M|S7|14,24,19|p|Cinco Capiteles|Cinco precisiones de 2,8 m sin parar entre ellas|salto||4|14|Pasa por la moneda 13|
M|S7|-24,24,30|a|El Hombro de Mármol|Subir por una estatua del Trazador hasta el hombro|trepar,vault||3|25|Cámara de la voz|
M|S7|8,15,30||Rondada en el Borde|Rondada y mortal atrás para bajar a la galería inferior|acro||4|8|Bajada con más puntos de estilo|
M|S7|-6,24,25||Macaco del Arco|Macaco para pasar un arco de 1,1 m sin perder la línea|acro||3|8|Mantiene viva la cadena|
M|S7|24,22,25||La Curva Imposible|Dos wallruns en esquina unidos por un tic-tac|pared||5|10|Atajo que ahorra medio anillo|
M|P|-11,-11,0||Borde del Pozo|Cinco precisiones por el brocal, sin caída peligrosa|salto||1|15|Ver el Pozo entero al llegar|
M|P|11,8,-10||Los Clavos del Muro|Bajar 7 m por clavos en zigzag|trepar,salto||2|15|Atajo al fondo|
M|P|-10,2,12|p|El Diente|Precisión a un diente del anillo|salto,anillo||3|10|Pasar de anillo con el trinquete parado|
M|P|10,-8,24||Los Aros|Seis aros colgados: balanceo y giro en el aire|barra,acro|s5|5|25|Medalla de los Aros|
M|P|0,-18,8|a|El Techo del Vestíbulo|Trepar a las vigas y ver el dibujo del techo al revés|trepar||2|20|Enseña las dos losas que sobran|
M|C|10,30,-28||Rueda Pequeña|Andar sobre un engranaje sin que te descabalgue|giro|ag=R|2|12|Aprender el gesto|
M|C|-8,-20,-12|p|Pilares Ahogados|Precisión sobre pilares que el agua tapa y destapa|sube,salto||3|15|Cruzar el aljibe sin bajar|
M|C|10,20,8||El Altillo del Taller|Mesa, armario y viga: subir por los muebles|vault,trepar||1|15|Llega a los planos colgados|
M|C|-10,34,-14||Entre Dos Ruedas|Saltar de una rueda a otra que gira al revés|giro,salto|ag=R|4|10|Atajo a los frenos|
M|T|35,-10,12||Pretiles del Este|Cuatro pretiles seguidos con pasavallas|vault||2|14|Recorrer la terraza deprisa|
M|T|-29,20,24|p|De Gárgola en Gárgola|Cuatro precisiones de 2,7 m sobre gárgolas|salto,aire||4|16|Lleva al canalón|
M|T|12,10,37|a|Las Costillas|Subir por las costillas de la cúpula|trepar,salto||4|30|Llegar al pie de la Linterna|
M|T|0,-22,24||Terraza de los Trucos|Losas que reconocen seis trucos: front, back, side, macaco, hook y TD Raíz|estilo,acro||4|60|Medalla de estilo del Templo|
M|T|-30,-28,24||Viento a Favor|Salto de 5 m que solo sale cuando sopla la racha|aire,salto||4|10|Pasa a la torre del suroeste|
Z|S1|-28,18,-7|o|El Dibujo del Rayo|Un rayo cae sobre la arena. Rastrillarla con los pies siguiendo su borde descubre una trampilla|luz,arena|lu=V,s5|3|90|Abre la cripta del cantero|La arena está más clara donde da el sol
Z|S1|-16,12,5|!|La Cuña del Salto|Freno del Arquitecto. Vaciar el aljibe deja ver la cuña, pero el arco solo se alcanza con el Eje arriba|agua,eje,pareja|ag=T,ej=12,s6|3|120|Cuña 1 de 4|Un eje de bronce cruza la sala y no gira
Z|S2|35,2,-7||Los Pesos del Mercado|Cinco pesas de forma distinta. Colocar tres para que un cofre suba exactamente un metro|balanza,carga||2|110|Levanta el cofre del foso|Cada pesa lleva grabado el pan que valía
Z|S2|24,-13,5|!|La Cuña de la Balanza|Freno del Arquitecto. Con el Eje arriba el brazo es rampa; con el anillo hacia Vuelo su cadena se afloja|eje,anillo,balanza|ej=12,gi=1,s6|3|120|Cuña 2 de 4|Una cadena tensa que no sostiene nada
Z|S3|-22,-32,-26||El Coro de Piedra|Cuatro bocas en el muro soplan notas. Taparlas con el cuerpo en el orden de la melodía que canta la Garganta|son,pared||3|120|Baja la reja del lecho seco|La melodía suena sola cada poco rato
Z|S3|-15,18,-9|!|La Cuña de la Garganta|Freno del Arquitecto. Los paneles altos llevan hasta media pared; el resto solo existe bajo la luz|panel,luz|ej=0,lu=G,s6|3|120|Cuña 3 de 4|Un panel que lleva siglos a medio salir
Z|S4|35,18,-28||El Reloj Parado|Poner las agujas de un reloj a la hora que marcan las sombras de las pesas|losa,pendulo|ag!=R|3|120|Abre el cuarto del aprendiz|Las sombras forman una esfera en el suelo
Z|S4|15,-22,-11|!|La Cuña del Reloj|Freno del Arquitecto. Con el anillo hacia Vuelo baja un contrapeso: sirve de escalón, pero solo pasa por delante con las pesas en marcha|pendulo,anillo|ag=R,gi=1,s6|3|120|Cuña 4 de 4|Una pesa que golpea algo que no debería estar ahí
Z|S5|-25,-24,18||Los Colores del Viento|Orientar cuatro mangas de tela para que la corriente suba por un solo sitio|aire,agua|ag=T|3|110|Corriente hasta el nido vacío|Cada manga tiene el color de una ventana
Z|S5|-14,-8,28||La Polea Loca|Una barra sin pareja gira en vacío. Buscar qué cadena le falta y engancharla|contra,carga|ej!=12|3|100|Séptima barra: camino al alero|Un gancho vacío en la polea del techo
Z|S6|16,12,13||La Lente Partida|Tres trozos de cristal en tres alturas. Montados, el rayo se divide en dos|luz,carga|ag=T|3|140|Dos cornisas a la vez: atajo de la Torre|Un arco de colores en la pared equivocada
Z|S6|25,-20,28||El Mapa de Sombras|Girar los espejos hasta que las sombras de tres estatuas dibujen el perfil del Templo|luz||4|130|Enseña dónde está la sala que falta|El suelo tiene un perfil con un hueco
Z|S7|-2,16,13||Doce Huellas|Ordenar doce losas para que el Eco pueda terminar su carrera|eco,losa|lu=T|3|140|El Eco abre su cámara|El Eco siempre tropieza en el mismo sitio
Z|S7|24,16,19||La Trenza|Tres canales de agua, tres colores de luz: hacer que lleguen juntos a la misma fuente|agua,luz|ag=T,lu=T|4|130|Abre la cámara de los tres hilos|El dibujo del suelo se trenza y se separa
Z|P|-12,0,0||Una Sola Corriente|Aprender con una maqueta de la fuente que el agua solo va a un sitio cada vez|agua|s1|1|60|Enseña la Llave del Agua|La maqueta es idéntica al Pozo
Z|P|12,-4,12||El Trinquete|El anillo gira media vuelta cada vez. Hay que montar antes el puente que quieres dejar|anillo|ag=R,s3,s4|2|80|Gobernar los anillos|Una flecha en la corona dentada
Z|P|6,12,-17||El Suelo que Fue Techo|Con la arena fuera, el fondo enseña un plano del Templo. Hay que colocarse donde está cada mando|losa|s2|2|90|Abre la hornacina del fondo|El plano está dibujado del revés
Z|P|-6,-12,24||Los Cuatro Punteros|Cuatro agujas de bronce enseñan el estado de los mandos. Alguien dejó marcada una posición con cuatro muescas|agua,eje,anillo,luz|s6|3|100|Pista mayor de la Cámara del Origen|Las muescas solo se leen a contraluz
Z|C|10,16,-26||Los Frenos|Cuatro cepos sujetan la rueda mayor. Cada cuña que quitas arriba suelta uno abajo|giro|s6|2|90|Se ve cuánto falta para el Trazo|Cada cepo lleva el símbolo de una sala
Z|C|-10,-32,-26||El Sifón|Llevar el agua de un aljibe al otro por encima del muro, sin bombas|sube,agua||3|140|Vacía el Conducto|Un tubo que sube y vuelve a bajar
Z|C|-6,26,2||La Mesa del Arquitecto|Una maqueta del Templo con piezas que faltan. Al ponerlas, se mueve como la de verdad|carga,eje|ej=0|3|150|Enseña qué combinación abre cada cofre|Los huecos tienen la forma de lo que has encontrado
Z|T|30,-20,24||Las Veletas de Bronce|Tres veletas mandan el viento a tres torres|aire,son||3|110|Abre la escalera del suroeste|Los cascabeles de cada torre suenan distinto
Z|T|-12,-20,28||El Órgano de Lluvia|Con agua en las gárgolas, tapar canalones para tocar la melodía de la Garganta|agua,son|ag=T|4|130|Abre el canalón hasta el foso|Es la misma melodía, más lenta
X|S1|-34,-12,-7|ov|La Cripta del Cantero|Tumba con el primer plano del Templo, dibujado por quien talló las columnas|agua,salto|ag=T|2|60|Voz 1 y el primer secreto de la obra|Se cuentan 26 columnas arriba y 27 bases en el fondo
X|S1|-15,19,9||El Palomar del Sello|Cuarto tras la cornisa donde guardaban los sellos de barro|trepar||3|50|Moneda y vista de toda la sala|Plumas en una cornisa sin ventana
X|S2|36,18,-3|ov|El Cuarto del Contable|Miles de marcas en la pared: cada persona que entró fue pesada|balanza|ag=R|3|70|Voz 2|Hay tres poleas en el techo y solo dos cuerdas
X|S2|14,-14,9||El Palco Tapiado|Un palco cerrado desde el que se vigilaba la balanza|eje,trepar|ej=12|2|45|Cofre del palco|El friso se interrumpe un metro
X|S3|-30,-30,-24|ov|La Habitación sin Suelo|Una cámara con la puerta en el techo de la de abajo. Se entra corriendo por la pared|pared||4|60|Voz 3|Hay un umbral tallado en mitad de la pared
X|S3|-30,18,-16||El Eco Guardado|Hueco redondo donde lo que suena se repite tres veces|son,luz|lu=G|3|60|Media melodía del Órgano|El eco vuelve desde un lado que es pared
X|S4|36,-34,-28|ov|El Cuarto del Aprendiz|La cama de quien daba cuerda al reloj, con un calendario de rayas|pendulo|ag!=R|2|60|Voz 4|Cuatro pesas gastaron el suelo y la quinta no
X|S4|14,14,-18||Los Telares de Cadenas|Sala donde se tejían las cadenas, llena de barras y tensores|barra,eje|ej=0|3|80|Cofre de los telares|Cadenas que entran en la pared y no salen
X|S5|-14,-24,32|ov|El Nido Vacío|Cámara bajo el tejado donde anidan las golondrinas, llena de objetos perdidos|aire,agua|ag=T|3|60|Voz 5|Las golondrinas entran por un sitio y salen por otro
X|S5|-24,12,20||La Cámara de los Tres Vientos|Solo se llega con la corriente en marcha, las barras altas y la barra de luz puesta|agua,eje,luz|ag=T,ej=-17,lu=V|4|120|Cofre de los Tres Vientos|Un mural con agua, columna y sol, y una puerta sin camino
X|S6|14,12,28|ov|La Sala que Falta|Habitación entera entre dos plantas, amueblada, sin puerta|luz,trepar|lu=T|3|70|Voz 6|Por fuera hay cinco ventanas; por dentro, cuatro
X|S6|25,-2,18||El Pasadizo de los Espejeros|Corredor de mantenimiento detrás de los espejos|movil,trepar|ag=T|2|50|Atajo entre los tres espejos|Un espejo refleja una puerta que no está
X|S7|0,25,30|ov|La Cámara del Eco|El sitio donde el Eco se detiene cuando nadie mira|eco|lu=T,s7|3|80|Voz 7: quién fue el Eco|Todas las estatuas miran a la misma pared
X|S7|-8,14,19||La Cámara de los Tres Hilos|Agua, luz y anillo a la vez|agua,luz,anillo|ag=T,lu=T,gi=0|4|100|Cofre de los Tres Hilos|La fuente tiene tres caños
X|P|0,12,30|v|La Cámara del Origen|Una única posición de los cuatro mandos, de 54, saca a la vez cuatro tramos de escalera|agua,eje,anillo,luz|ag=B,ej=12,gi=1,lu=G|4|180|Traje y estela del Arquitecto, y el final verdadero de su historia|Cuatro muescas en los punteros, cuatro símbolos en las salas 1, 3, 5 y 6
X|C|8,-34,-24|v|La Capilla del Agua Quieta|Un nicho bajo el nivel del aljibe|nado,sube||3|70|Moneda y plano|El agua refleja una luz que no está arriba
X|C|0,4,-29||El Hueco bajo el Eje|Donde descansa la columna cuando está arriba|eje|ej=12|3|90|Cofre bajo el Eje|El Eje deja un cerco de polvo al subir
X|T|-10,8,38|v|La Sala del Arquitecto|Bajo la cubierta dorada, sin puerta por dentro|trepar,salto||4|100|Los planos completos: modo Maestría|Una ventana que no corresponde a ninguna sala
K|S1|-30,4,5||Cofre de la galería|Abrir el primer cofre del Templo, a la vista desde la puerta|salto||1|15|60 monedas y un tinte arena|Brilla desde la entrada
K|S1|-22,-13,-7|o|Cofre de la base 27|Llegar al fondo del aljibe y contar las bases|agua|ag=T|3|40|Fragmento de estela dorada|La base que no tiene columna
K|S1|-36,14,9||Cofre de maestría del Salto|Superar Veintiséis de Veintiséis|pareja||4|5|Zapatillas del Cantero|Se ve tras una reja
K|S2|28,-6,-7||Cofre del foso|Resolver Los Pesos del Mercado|balanza||2|15|80 monedas|Cuelga de una cadena
K|S2|15,-12,8|o|Cofre del palco|Entrar en el Palco Tapiado|eje|ej=12|3|20|Muñequeras de bronce|Un agujero para mirar
K|S2|36,-13,5||Cofre de maestría de la Balanza|Superar Sin Romper el Equilibrio|balanza|ag=B|4|5|Gesto «Equilibrio»|En el otro extremo del fiel
K|S3|-14,-20,-28||Cofre del lecho|Bajar al lecho seco|salto||2|20|70 monedas|Asoma entre los cantos
K|S3|-29,2,-20|o|Cofre bajo el rayo|Combinar luz y paneles altos|luz,panel|ej=0,lu=G|4|60|Cinta de luz para el brazo|Un panel que solo brilla con el rayo
K|S3|-15,-26,-11||Cofre de maestría de la Garganta|Superar Un Solo Aliento|pared|ej=0|5|5|Estela de bronce|Al final de la línea de latón
K|S4|28,4,-28||Cofre entre las sombras|Cruzar por abajo con las pesas paradas|salto|ag!=R|2|25|70 monedas|Se ve desde arriba, entre las pesas
K|S4|16,16,-22|o|Cofre de los telares|Abrir los Telares de Cadenas|barra,eje|ej=0|3|20|Cinturón de cadena|Suena a hueco
K|S4|32,-20,-11||Cofre de maestría de los Péndulos|Superar Los Cinco Vaivenes|pendulo|ag=R|5|5|Gesto «Relojero»|Encima de la quinta pesa
K|S5|-22,-16,13||Cofre de la lona|Dejarse caer donde nadie cae|salto||1|15|60 monedas|Un bulto bajo la lona
K|S5|-25,6,23|o|Cofre de los Tres Vientos|Entrar en la Cámara de los Tres Vientos|agua,eje,luz|ag=T,ej=-17,lu=V|4|20|Capa corta de golondrina|Una puerta sin camino
K|S5|-14,2,30||Cofre de maestría del Vuelo|Superar Mortal con Destino|barra|ej!=12|5|5|Estela de plumas|Cuelga sobre el óculo
K|S6|20,10,18||Cofre del segundo espejo|Dejar una cornisa puesta para la vuelta|luz||2|30|80 monedas|Está donde da la sombra
K|S6|15,-14,31|o|Cofre de la sala que falta|Entrar en la Sala que Falta|luz|lu=T|3|20|Gafas de espejero|Entre dos plantas
K|S6|25,8,25||Cofre de maestría de la Altura|Superar Solo Manos|trepar|lu=T|5|5|Guantes de tiza|Junto a la lente
K|S7|-18,23,25||Cofre del desvío|Salirse del camino del Eco en la mitad|salto||3|20|90 monedas|El Eco mira hacia allí
K|S7|-10,19,13|o|Cofre de los Tres Hilos|Entrar en la Cámara de los Tres Hilos|agua,luz,anillo|ag=T,lu=T,gi=0|4|20|Cinta de tres colores|Tres surcos en el suelo
K|S7|16,15,25||Cofre de maestría del Trazo|Superar Tres Caminos, un Final|eco|s7|5|5|Traje «Tres Hilos»|Donde se juntan los tres caminos
K|P|-12,10,-17||Cofre de la hornacina|Resolver El Suelo que Fue Techo|losa|s2|2|15|80 monedas|En el plano hay un cuadrado de más
K|P|12,-12,18|o|Cofre del anillo|Con agua en la Balanza y el anillo hacia Altura queda una muesca a la altura justa|agua,anillo|ag=B,gi=0|4|60|Broche dentado|Falta un diente en la corona
K|C|-12,22,-20||Cofre de la grasa|Meter la mano donde giran las ruedas, con la noria parada|agua|ag!=R|2|25|70 monedas|Un hueco limpio en una rueda sucia
K|C|-6,-6,-30|o|Cofre bajo el Eje|Entrar en el Hueco bajo el Eje y salir trepando por la noria, que tiene que estar parada|eje,agua|ag=B,ej=12|3|40|Hebilla del Eje|El cerco de polvo
K|C|12,28,6||Cofre del Taller|Terminar la Mesa del Arquitecto|carga|ej=0|3|15|Compás del Arquitecto: enseña cuántos cofres faltan por sala|Está bajo la maqueta
K|T|28,28,24||Cofre de las veletas|Resolver Las Veletas de Bronce|aire||3|20|90 monedas|En la torre que no suena
K|T|-6,4,44|o|Cofre de la Linterna|La luz enseña la puerta y el Eje, arriba del todo, levanta la cúpula|luz,eje,trepar|lu=T,ej=12,s6|4|60|Farol del Alba|La puerta solo se ve encendida
F|P|0,6,-9|!|La Arena se Vacía|Fin del primer acto. El suelo del Pozo se hunde 17 m contigo encima: hay que pisar los salientes en orden para que siga bajando y esquivar lo que la arena sostenía|arena,losa,salto|s2|3|150|El Pozo entero queda abierto|Cada saliente suena más grave
F|P|2,-2,10|!|El Despertar de las Pesas|Fin del segundo acto. Con todas las cadenas en marcha, subir 29 m por el Eje mientras el edificio arranca|eje,trepar,salto|ag=B,s3,s4|3|150|El anillo alto y la entrada al Vuelo|Las tres notas de las palancas suenan juntas
F|S6|20,0,29|!|Amanece|Fin del tercer acto. La luz entra en la Torre y el Eco sale a correr delante de ella: hay que seguirlo cornisa a cornisa mientras el rayo apaga las de atrás|luz,eco,trepar|s6|4|120|Los espejos quedan en tus manos|El Eco deja luz donde pisa
F|S7|0,20,19|!|El Trazo|Prueba final de los siete sellos. Noventa metros que mezclan todo lo aprendido, por el camino que hayas elegido con el agua|eco,pared,vault,barra|lu=T,cu=4|4|110|Sello 7 · Trazo|El suelo se enciende delante del Eco
F|C|0,0,-31|!|El Corazón y el Derrumbe|Bajar viendo todo lo que has cambiado, coger el Fragmento y subir 63 m con el agua detrás, hasta deslizarse por el Canal|sube,canal,trepar|s7|4|260|Fragmento del Pulso y el agua de toda la región|El suelo tiembla antes de cada tramo
R|S1|-36,-6,3||Reliquia 13 · La mano del cantero|Molde de una mano, en el hueco más alto de la pared oeste|salto||3|15|Mural 5|La pared tiene una huella que no es tuya
R|S1|-33,-11,-6||Voz 1 · Quien talló|En la cripta del cantero|agua|ag=T|2|5|Historia del Templo|
R|S1|-31,-2,1||Moneda 1 · El salto|En el aire, junto a La Columna Sola|salto||3|3|Colección de monedas|
R|S1|-14,16,10||Moneda 2 · El barro|En el Palomar del Sello|trepar||3|3|Colección de monedas|
R|S2|36,-7,7||Reliquia 9 · El platillo de oro|Hornacina de la Balanza: solo con el Eje arriba|eje|ej=12|3|20|Mural 3|Se ve, pero queda alta
R|S2|35,15,-2||Voz 2 · Quien contaba|En el cuarto del Contable|balanza|ag=R|3|5|Historia del Templo|
R|S2|29,-3,-1||Moneda 3 · La pesa|Bajo el brazo, cuando se inclina|balanza|ag=B|2|5|Colección de monedas|
R|S2|22,20,9||Moneda 4 · El pan|Encima de la Cadena Tensa|trepar||3|3|Colección de monedas|
R|S3|-14,-6,-22||Reliquia 11 · El relieve sin acabar|Al final de la pasarela de luz|luz|lu=G|3|25|Mural 4|Un relieve sin acabar
R|S3|-29,-33,-23||Voz 3 · Quien cayó|En la Habitación sin Suelo|pared||4|5|Historia del Templo|
R|S3|-21,-6,-14||Moneda 5 · El aire|Junto a El Clavo|pared||4|3|Colección de monedas|
R|S3|-20,-22,-12||Moneda 6 · El latón|Entre dos paneles altos|panel|ej=0|3|5|Colección de monedas|
R|S4|24,-24,-28||Reliquia 10 · La cuerda del reloj|Entre las pesas, con la nave parada|salto|ag!=R|3|25|Mural 4|Cadenas que suenan abajo
R|S4|34,-30,-26||Voz 4 · Quien esperaba|En el cuarto del Aprendiz|pendulo|ag!=R|2|5|Historia del Templo|
R|S4|36,-14,-14||Moneda 7 · La pesa quinta|Junto a El Tope|pendulo|ag=R|4|3|Colección de monedas|
R|S4|28,16,-10||Moneda 8 · La viga|En el extremo de la Viga Maestra|salto||3|3|Colección de monedas|
R|S5|-19,-14,24||Reliquia 12 · La pluma de bronce|Tras la barra que solo existe con luz|luz,barra|lu=V|4|25|Mural 4|Falta una barra
R|S5|-16,-25,31||Voz 5 · Quien volaba|En el Nido Vacío|aire|ag=T|3|5|Historia del Templo|
R|S5|-25,-15,19||Moneda 9 · La golondrina|Junto a El Alféizar|barra||4|3|Colección de monedas|
R|S5|-17,12,14||Moneda 10 · La lona|En el rincón que solo se alcanza con las barras bajas|contra|ej=12|2|8|Colección de monedas|
R|S6|18,-25,33||Reliquia 14 · El ojo del espejo|En la viga más alta, donde rebota el último rayo|luz,trepar||4|25|Mural 5|Un destello que se mueve
R|S6|15,10,30||Voz 6 · Quien dibujaba|En la Sala que Falta|luz|lu=T|3|5|Historia del Templo|
R|S6|14,-20,20||Moneda 11 · El rayo|Junto a La Repisa de Luz|luz||3|3|Colección de monedas|
R|S6|24,0,20||Moneda 12 · El reverso|En el Pasadizo de los Espejeros|movil|ag=T|2|3|Colección de monedas|
R|S7|-21,15,31||Reliquia 15 · El primer paso|Huella del primer Trazador, fuera del camino del Eco|pared,salto||4|25|Mural 5|Una huella mira al revés
R|S7|3,24,32||Voz 7 · Quien corre delante|En la Cámara del Eco|eco|s7|3|5|Historia del Templo|
R|S7|11,22,20||Moneda 13 · El mármol|Junto a Cinco Capiteles|salto||4|3|Colección de monedas|
R|S7|-22,15,25||Moneda 14 · El hombro|Detrás de la estatua del Trazador|trepar||3|5|Colección de monedas|
R|P|-13,-13,4||Moneda 15 · El brocal|En una cornisa del primer anillo|trepar||1|5|Colección de monedas|
R|P|13,12,-12||Moneda 16 · El fondo|A media bajada de Los Clavos del Muro|trepar||2|5|Colección de monedas|
R|P|-13,4,20||Moneda 17 · La corona|Entre dos dientes, con el anillo girado hacia Vuelo|anillo|gi=1|3|10|Colección de monedas|
R|P|8,-30,1||Plano 1 · La entrada|En la mesa volcada del Vestíbulo|salto||1|5|Una página de la Mesa del Arquitecto|
R|P|-8,-34,7||Plano 2 · Las losas|Sobre las vigas del techo|trepar||2|5|Una página de la Mesa del Arquitecto|
R|P|10,6,24||Plano 3 · Los anillos|En la garita del tercer anillo|trepar||2|5|Una página de la Mesa del Arquitecto|
R|C|2,-34,-18||Reliquia 8 · La llave del Conducto|En la boca del Conducto|sube||3|25|Mural 3|Arena que cae en la Cisterna
R|C|-12,18,-28||Plano 4 · La rueda mayor|Pegado a un engranaje: hay que pararlo para leerlo|agua|ag!=R|2|10|Una página de la Mesa del Arquitecto|
R|C|12,-22,-14||Plano 5 · Los aljibes|En lo alto de un pilar|sube||3|10|Una página de la Mesa del Arquitecto|
R|C|6,34,2||Plano 6 · El Eje|Bajo un banco del Taller|salto|ej=0|1|5|Una página de la Mesa del Arquitecto|
R|C|-12,32,7||Plano 7 · Los espejos|Colgado de la viga del Taller|trepar|ej=0|2|8|Una página de la Mesa del Arquitecto|
R|T|36,34,20||Moneda 18 · La torre|En la torre del noreste|trepar||3|10|Colección de monedas|
R|T|-31,-18,25||Moneda 19 · La gárgola|En la boca de una gárgola, solo sin agua|salto|ag!=T|3|8|Colección de monedas|
R|T|2,0,52||Moneda 20 · La cima|En lo más alto|trepar||5|10|Colección de monedas|
R|T|-20,-16,20||Plano 8 · Las terrazas|Tras una celosía|trepar||2|8|Una página de la Mesa del Arquitecto|
R|T|14,-8,34||Plano 9 · La cúpula|Entre dos costillas|trepar||3|8|Una página de la Mesa del Arquitecto|
R|T|34,-36,15||Plano 10 · El viento|En la torre del sureste, sujeto por una piedra|trepar||2|8|Una página de la Mesa del Arquitecto|
"""
CLASE = {"D":"Desafío principal","M":"Microdesafío","Z":"Puzle o mecanismo","X":"Habitación secreta","K":"Cofre","R":"Coleccionable","F":"Gran prueba"}
META = {"D":(30,35),"M":(50,60),"Z":(20,25),"X":(15,20),"K":(25,30),"R":(40,50),"F":(4,6)}
EL = []; _n = {}
for l in _T.strip().splitlines():
    c = l.split("|"); assert len(c) == 12, l
    _n[c[0]] = _n.get(c[0], 0) + 1
    x, n, h = map(float, c[2].split(","))
    EL.append(dict(id="%s%02d" % (c[0], _n[c[0]]) if c[0] != "F" else "F%d" % _n["F"], cl=c[0], sec=c[1], x=x, n=n, h=h, m=c[3], nom=c[4], que=c[5], mec=c[6].split(","), cond=c[7], dif=int(c[8]), t=float(c[9]), pre=c[10], pista=c[11]))
ANCLA = {}
for q in RUTAS:                                                     # los desafíos obligatorios están en su ruta
    x, n, h = q[4]
    for w in q[5].split():
        if w[0] == "=": e = next(e for e in EL if e["id"] == w[1:]); e["x"], e["n"], e["h"] = round(x, 1), round(n, 1), round(h, 1); ANCLA[w[1:]] = q[:2]; continue
        g, d, z = map(float, w[1:].split(",")); x += d*math.sin(math.radians(g)); n += d*math.cos(math.radians(g)); h += z
