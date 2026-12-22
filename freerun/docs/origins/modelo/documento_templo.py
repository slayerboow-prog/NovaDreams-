"""Escribe ../TEMPLO_AMPLIADO.md con los mismos datos que se dibujan y se comprueban."""
import comprobar_templo as K
from templo_datos import *
o = []; w = lambda *t: [o.extend([x, ""]) for x in t]
def tab(c, f): w("\n".join(["| " + " | ".join(c) + " |", "|" + "---|" * len(c)] + ["| " + " | ".join(str(v) for v in r) + " |" for r in f]))
n = lambda v: ("%.0f" % v).replace("-", "−"); mn = lambda v: "%d:%02d" % (round(v) // 60, round(v) % 60)
TX = {"ag": ("Agua", dict(B="Balanza", R="Reloj", T="Torre")), "ej": ("Eje", {"-17": "−17", "0": "0", "12": "+12"}), "gi": ("Anillo", {"0": "Altura", "1": "Vuelo"}), "lu": ("Luz", dict(G="Garganta", V="Vuelo", T="Trazo"))}
def cond(c):
    r = []
    for q in filter(None, c.split(",")):
        if q[0] == "s": r.append("tras el sello " + q[1])
        elif q[:2] == "cu": r.append("sin las 4 cuñas")
        else: t, d = TX[q[:2]]; r.append("%s %s%s" % (t, "no " if "!" in q else "", d[q.split("=")[1]]))
    return " + ".join(r) or "—"
E = {e["id"]: e for e in EL}; est, dec = K.maquina(); assert not K.mal, K.mal
h, p, t = K.tiempos(); H, P, T = (sum(v.values()) for v in (h, p, t)); lo, hi = sum(K.tiempos(.7)[1].values()), sum(K.tiempos(1.35)[1].values()); hlo, hhi = sum(K.tiempos(.7)[0].values()), sum(K.tiempos(1.35)[0].values())
EST = {"L": "Funciona ya", "A": "Empezada, sin probar", "N": "Por crear"}; peor = lambda e: max((MEC[m][1] for m in e["mec"]), key="LAN".index)
cn = K.Counter(peor(e) for e in EL); me = K.Counter(v[1] for v in MEC.values())
w("# TEMPLO DE LOS SIETE SELLOS", "**Diseño ampliado** · Ruinas Olvidadas · PROJECT FREERUN",
  "> **Esto es un plano, no un juego.** No hay nada de este documento construido. Los dibujos enseñan dónde va cada cosa; el acabado es el de la muestra de la plaza, que sigue pendiente de tu visto bueno.",
  "Las siete salas y los cuatro mandos se quedan como estaban. Lo que cambia es la escala: cada sala pasa a tener cuatro alturas, tres rutas y entre %d y %d actividades, y los mandos dejan de servir una sola vez." % (min(len(K.S[s]) for s in K.S if s[0] == "S"), max(len(K.S[s]) for s in K.S if s[0] == "S")))
C = K.C
tab(["Contenido", "Pediste", "Hay"], [[CLASE[k] + ("s" if k not in "ZXFD" else ""), "%d–%d" % META[k], C[k]] for k in META] + [["**Total**", "", "**%d**" % len(EL)]])
w("## 1. Respuesta a tus correcciones", "### La octava ruta muda")
w("Tenías razón: el plan no lo explicaba. Queda así.",
  "- **Siete Marcas, siete Trazadores.** Cada una de las siete primeras rutas guarda la Marca de uno de ellos. Cinco abren el Santuario.\n- **La octava ruta no da Marca, y es a propósito.** «Los que miran hacia abajo» lleva a un mural con las siete Marcas y un hueco sin firma. Las que ya tienes se encienden; las que te faltan quedan apagadas.\n- **Con las siete encendidas, el hueco es para ti.** Pones tu propia Marca, con la forma que elijas, y ese dibujo pasa a ser tu firma en todo el juego.\n- **En la progresión:** no cierra nunca el paso. Se puede encontrar antes o después del Santuario. Su premio en la historia es saber que hay otras seis regiones y que tú eres quien las une.",
  "### Mecánicas nuevas, primero con el personaje real",
  "Ninguna entra en el mapa sin pasar antes por una prueba aislada. La sección 9 dice qué tiene que demostrar cada una. Si una falla, se rediseñan los elementos que la usan antes de construirlos.",
  "### Medidas",
  "He comprobado por cálculo las distancias, alturas y saltos de %d rutas (%d pasos). Falta lo importante: hacerlos en Godot con el personaje. Cada sala se recorre entera antes de darle el acabado, y las medidas que no salgan se corrigen en este mismo plano." % (len(K.CAM), sum(len(c[4]) - 1 for c in K.CAM)),
  "### Ciudad antigua: 64 casas que no se repitan")
w("Reglas para el bloque 1. Un programa las comprobará antes de enseñarte nada:",
  "- **Ocho familias** de edificio: casa de patio, casa-torre, taller con soportal, posada con galería, granero, casa en esquina, casa sobre arco y ruina abierta.\n- **Doce edificios únicos**, uno cada pocas calles: baños, horno, casa del relojero, capilla, escuela de escribas, palomar mayor, tintorería, teatro pequeño, casa del puente, cárcel, casa inclinada y mercado cubierto.\n- **Nunca dos iguales a la vista.** Entre casas a menos de 40 m cambian al menos cuatro cosas de seis: planta, altura, tejado, huecos, color y desgaste.\n- **Seis plazas y nueve callejones con nombre**, cada uno con algo propio que hacer.\n- **Tejados con personalidad:** a dos aguas, cuatro aguas, azotea con pretil, cúpula baja, terraza con parra y tejado hundido. Cada tipo se corre de una manera distinta.")
w("### Acantilados y cascadas: más variedad vertical")
tab(["Dónde", "Qué se añade", "Alturas"], [["Barranco", "Dos paredes enfrentadas a 3 m: subida en tic-tac con tres salidas a distinta altura", "0 a +14"], ["Cornisa del Viento", "Tres cornisas paralelas; se cambia de una a otra dejándose caer o corriendo por la pared", "+9 a +24"], ["Cumbre", "Aguja de roca suelta que se rodea en espiral y se deja con un salto a la Atalaya", "+18 a +31"], ["Primera cascada", "Repisas detrás del agua: subir oculto por la cortina", "−18 a −6"], ["Segunda cascada", "Troncos encajados en la garganta: barras y precisión sobre el vacío", "−14 a −2"], ["Lago", "Descenso por cinco pozas, con zambullidas de 3 a 9 m", "−6 a −25"]])
w("Entran en los bloques 1 y 2 con la misma condición: primero medidas con el personaje, luego acabado.")
w("## 2. Distribución de las siete salas", "El exterior no cambia: 74 × 74 m de base, de −32 a +53. Lo que hago es usar todo su volumen. Las salas se apilan dos a dos alrededor del Pozo, que es por donde se pasa de unas a otras.", "![Sección del Templo](img/templo/seccion.jpg)", "![Plantas del Templo](img/templo/reparto.jpg)")
tab(["Sector", "Tamaño y alturas", "Idea", "Actividades"], [["**%s**" % v[0], " · ".join("%s × %s m, de %s a %s" % (n(b[1]-b[0]), n(b[3]-b[2]), n(b[4]), n(b[5])) for b in v[1][:2]), LEMA[k], len(K.S[k])] for k, v in SEC.items()])
w("Las medidas de las cubiertas incluyen las terrazas exteriores y las cuatro torres de las esquinas.")
w("## 3. La aventura en cinco actos")
tab(["Acto", "Qué pasa", "Qué cambia para el jugador"], [
 ["**1 · Despertar**", "Vestíbulo, Salto y Balanza. Termina con La Arena se Vacía", "Aprendes que el edificio nota tu peso. El suelo del Pozo baja 17 m y aparece la mitad enterrada"],
 ["**2 · Contrapesos**", "Garganta y Péndulos, en el orden que quieras. Termina subiendo el Eje en marcha", "Descubres que las salas dependen de mandos que están fuera de ellas"],
 ["**3 · Luz**", "Vuelo y Altura. Termina con Amanece", "La luz llena el Pozo y ves de golpe todo lo que no habías podido alcanzar"],
 ["**4 · Las cuatro cuñas**", "El Arquitecto frenó la máquina con cuatro cuñas, una en cada sala baja", "Vuelves a las cuatro primeras salas, que ya no son las mismas: cada cuña pide **dos mandos a la vez**. Hasta quitar las cuatro no hay Trazo"],
 ["**5 · El Trazo**", "Trazo, Corazón y Derrumbe", "Todo lo aprendido, seguido, y la salida por el Canal"]])
w("El acto 4 es el cambio grande. Obliga a entender la máquina entera en vez de usar cada mando como una llave.", "### Dificultad del camino obligatorio", "![Curva de dificultad](img/templo/curva.jpg)", "Lo obligatorio nunca pasa de 3 sobre 5, salvo las tres últimas grandes pruebas, que llegan a 4. Ningún paso obligatorio exige acrobacias: son caminos más cortos, medallas y cofres de maestría.")
tab(["Dificultad", "Actividades", "Para quién"], [[i, sum(e["dif"] == i for e in EL), q] for i, q in ((1, "Cualquiera"), (2, "Primera hora de juego"), (3, "Quien ya encadena movimientos"), (4, "Quien repite hasta que sale"), (5, "Maestría"))])
w("## 4. Los cuatro mandos", "Cada mando toca al menos seis sectores. La tabla dice qué cambia en cada uno.")
for g, l in (("Agua: una sola corriente, va a un sitio cada vez", ["Agua en la Balanza", "Agua en el Reloj", "Agua en la Torre"]), ("Eje: tres alturas", ["Eje a −17", "Eje a 0", "Eje a +12"]), ("Anillos: dos posiciones", ["Anillo hacia Altura", "Anillo hacia Vuelo"]), ("Luz: tres destinos", ["Luz en la Garganta", "Luz en Vuelo", "Luz en el Trazo"])):
    w("#### " + g); ss = [s for s in SEC if any(s in MANDO[m] for m in l)]; assert len(ss) >= 5, g; tab(["Sector"] + l, [[SEC[s][0]] + [MANDO[m].get(s, "—") for m in l] for s in ss])
o[:] = [x.replace("al menos seis sectores", "al menos %d sectores" % min(len({s for m in l for s in MANDO[m]}) for l in (["Agua en la Balanza", "Agua en el Reloj", "Agua en la Torre"], ["Eje a −17", "Eje a 0", "Eje a +12"], ["Anillo hacia Altura", "Anillo hacia Vuelo"], ["Luz en la Garganta", "Luz en Vuelo", "Luz en el Trazo"]))) for x in o]
dos = [e for e in EL if K.combo(e) >= 2]
w("### Lo que solo se consigue combinando mandos", "![Combinaciones de mandos](img/templo/mandos.jpg)", "%d actividades piden dos mandos o más, %d piden tres y una pide los cuatro. Seis cofres solo salen así." % (len(dos), sum(K.combo(e) == 3 for e in EL)),
  "**La Cámara del Origen.** Los mandos tienen 54 posiciones posibles y solo una la abre. No hay que probarlas: cada mando tiene su símbolo escondido en una sala (1, 3, 5 y 6) y «Los Cuatro Punteros» enseña cómo leerlos. Dentro está quién fue el Arquitecto y por qué frenó su propia máquina.",
  "**Un cambio respecto al diseño anterior:** los espejos se podían girar solo en lo alto de la Torre. Con tantas combinaciones sería un paseo continuo, así que tras el sello 6 hay un mando de luz en cada planta del Pozo, como los otros tres.",
  "### Comprobado con un programa")
tab(["Pregunta", "Resultado"], [["¿Puede el jugador quedarse atascado?", "No. %s estados posibles y desde todos se puede terminar" % format(est, ",").replace(",", ".")], ["¿Sobra algún mando?", "No. Quitando cualquiera de los cuatro, no se acaba"], ["¿Se alcanzan las 54 posiciones?", "Sí, todas"], ["¿Hay alguna actividad imposible?", "No. Las %d tienen al menos un estado en el que se llega a su sitio" % len(EL)], ["¿Cuántas decisiones tiene el camino más corto?", "%d; antes eran 31" % dec]])
w("## 5. Las salas, una a una", "Cada lámina enseña los cuatro niveles y el alzado. Los cuadros blancos son los apoyos de cada ruta y las franjas marrones, los muros por los que se corre. El número de cada marca es el del catálogo que va debajo.")
LET = {"D": "Desafíos principales", "F": "Gran prueba", "Z": "Puzles y mecanismos", "M": "Microdesafíos", "X": "Habitaciones secretas", "K": "Cofres", "R": "Coleccionables"}
NV = ["Recorrido principal", "Dos rutas alternativas", "Prueba de precisión", "Mecanismo secundario", "Zona elevada", "Cofre escondido", "Reliquia", "Secreto que se ve en la arquitectura", "Conexión que cambia"]
for k, v in SEC.items():
    w("### %s" % (("Sala %s · " % k[1] if k[0] == "S" else "") + v[0]), "*%s.* %s." % (LEMA[k], IDEN[k]), "![%s](img/templo/%s.jpg)" % (v[0], k.lower()))
    if k[0] == "S": tab(["Lo que pediste en cada sala", "Aquí"], [[a, b if isinstance(b, str) else "%s · %s. %s" % (b["id"], b["nom"], b["pista"] or b["que"])] for a, b in zip(NV, K.NUEVE[k])])
    for c in "DFZXKMR":
        L = [e for e in K.S[k] if e["cl"] == c]
        if not L: continue
        w("#### " + (LET[c] if len(L) > 1 or c == "F" else {"D": "Desafío principal", "X": "Habitación secreta"}.get(c, LET[c])))
        if c in "MR": tab(["N.º", "Qué es", "Estado", "Dif.", "Para qué sirve"], [[e["id"], "**%s.** %s" % (e["nom"], e["que"]), cond(e["cond"]), e["dif"], e["pre"]] for e in L])
        else: tab(["N.º", "Qué se hace", "Estado de los mandos", "Dif.", "Min", "Premio", "Pista"], [[e["id"] + (" ●" if "!" in e["m"] else ""), "**%s.** %s" % (e["nom"], e["que"]), cond(e["cond"]), e["dif"], ("%.1f" % K.dura(e)).replace(".", ","), e["pre"], e["pista"]] for e in L])
w("● obligatorio para terminar la historia. **Dif.** es la dificultad, de 1 a 5. **Min** es la duración estimada con los fallos normales de una primera vez.")
w("### Conexiones que se abren jugando"); NM = {"1 Salto": "Salto", "2 Peso": "Balanza", "3 Pared": "Garganta", "4 Pendulo": "Péndulos", "5 Vuelo": "Vuelo", "6 Altura": "Altura", "Vestibulo": "Vestíbulo", "Anillo III": "Pozo, anillo alto"}
tab(["Une", "Atajo", "Se abre"], [["%s ↔ %s" % (NM.get(a, a), NM.get(b, b)), d, "Tras el sello " + c[1]] for a, b, c, d in ATAJOS])
w("## 6. Secretos y recompensas", "![Plano de secretos y recompensas](img/templo/secretos.jpg)")
tab(["Recompensa", "Cuántas", "Para qué sirve"], [["Reliquias", 8, "Cada tres completan un mural. Las cinco que ya había, más tres nuevas: la región pasa de 12 a 15 y de cuatro murales a cinco"], ["Monedas antiguas", 20, "Cada una lleva un grabado de quien vivió aquí. Con las 20, el juego dorado de tintes"], ["Planos del Arquitecto", 10, "Son las piezas que faltan en su mesa. La mesa enseña qué combinación abre cada cofre"], ["Voces de los Trazadores", 7, "Una por sala. Juntas cuentan qué pasó"], ["Cofres a la vista", sum(1 for e in EL if e["cl"] == "K" and "o" not in e["m"] and "maestría" not in e["nom"]), "Monedas del juego"], ["Cofres escondidos", sum(1 for e in EL if e["cl"] == "K" and "o" in e["m"]), "Ropa y accesorios que no se venden"], ["Cofres de maestría", sum(1 for e in EL if e["cl"] == "K" and "maestría" in e["nom"]), "Uno por sala, tras su prueba más difícil"], ["Habitaciones secretas", C["X"], "Historia, cofres y la Cámara del Origen"], ["Atajos", len(ATAJOS), "Volver a cualquier sala sin repetir el camino"]])
w("**Terminar no es descubrirlo todo.** Al acabar la historia, el Compás del Arquitecto dice cuántas cosas faltan por sala, nunca dónde. La máquina sigue funcionando para volver.", "**Dos premios cambian de sitio en el plan de niveles:** el hueco del estandarte (n.º 93) y Los Aros (n.º 113) daban reliquias que ya estaban en los Péndulos y en el Vuelo. Ahora dan otra cosa.")
w("## 7. Cuánto dura")
G = [("Exploración y descubrimiento", 60, ("ver",)), ("Parkour y desafíos físicos", 90, "DM"), ("Puzles y mecanismos", 60, "Z"), ("Secretos y recompensas", 45, "XKR"), ("Grandes pruebas y desenlace", 45, "F")]
tab(["", "Tu objetivo", "Solo la historia", "Primera partida normal", "Todo al 100 %"], [[a, "%d min" % b] + ["%d min" % round(sum(q[c] for c in cs)) for q in (h, p, t)] for a, b, cs in G] + [["**Total**", "**5:00**", "**%s**" % mn(H), "**%s**" % mn(P), "**%s**" % mn(T)]])
w("**No está demostrado.** Es una cuenta mía: tiempo sin fallos por los intentos que espero en cada dificultad, más el tiempo de pensar y de mirar. Si me equivoco en un 30 %% hacia cualquier lado, la primera partida va de **%s a %s**." % (mn(lo), mn(hi)),
  "**Lo que tienes que saber antes de aprobarlo:** quien vaya directo al final, sin buscar nada, tardará unas **%s** (entre %s y %s). Las cinco horas salen de quien explora como un jugador normal: hace seis de cada diez desafíos opcionales, tres de cada cuatro microdesafíos y un tercio de los secretos." % (mn(H), mn(hlo), mn(hhi)),
  "No recomiendo cerrar puertas para obligar a llegar a cinco horas: sería el relleno que no quieres. Si prefieres una historia más larga, lo honrado es convertir en obligatorios algunos desafíos que ya están aquí.",
  "**Cómo se corrige.** La primera sala terminada se cronometra con personas que no la conozcan. Con ese dato se recalculan todas las demás antes de construirlas. Este objetivo sustituye a los 40–50 minutos del diseño anterior.")
w("## 8. Los enfrentamientos", "El juego no tiene combate y no propongo añadirlo: sería otro juego entero. Los cinco enfrentamientos son contra el edificio y contra el Eco, que compite contigo con tus mismos movimientos.")
tab(["", "Prueba", "Contra qué"], [[e["id"], "**%s.** %s" % (e["nom"], e["que"]), c] for e, c in zip([E["F%d" % i] for i in range(1, 6)], ("El suelo que se va", "La máquina que arranca", "El Eco y la sombra", "Todo lo aprendido", "El agua que sube"))])
w("## 9. Qué funciona ya y qué hay que crear", "De las %d mecánicas del Templo, %d funcionan en el juego, %d están empezadas y sin probar aquí, y %d hay que crearlas. Contando por actividades: %d usan solo lo que ya funciona, %d dependen de algo empezado y %d necesitan algo nuevo." % (len(MEC), me["L"], me["A"], me["N"], cn["L"], cn["A"], cn["N"]))
PR = dict(losa="Pisar cinco en orden, fallar y que se reinicie sola", brazo="Salir con el personaje encima y al lado sin atravesarlo", pendulo="Montarse, viajar tres vaivenes y bajarse 20 veces seguidas sin resbalar", eco="Seguirlo 30 segundos sin que se atasque", estilo="Reconocer seis trucos y no confundirlos", giro="Andar y saltar encima mientras gira",
 agua="Cambiar de destino, guardar la partida, volver y que todo siga igual", eje="Subir y bajar 29 m con el personaje encima, sin temblor ni caídas", anillo="Girar con el personaje encima y a medio salto", luz="Que la piedra salga solo donde llega el rayo y avise antes de esconderse", pareja="Subir y bajar con saltos seguidos en las doce", balanza="Equilibrarla andando y que no oscile sola", panel="Correr por un panel que se está moviendo", contra="Agarrar, bajar y soltarse sin perder el agarre", arena="Bajar con el suelo sin hundirse ni flotar", sube="Nadar, salir y trepar mientras sube el nivel", canal="Deslizarse 60 m sin engancharse", carga="Empujar, soltar y no poder encerrarse", son="Encontrar de dónde viene un sonido solo con el altavoz del móvil")
tab(["Mecánica", "Situación", "La usan", "Qué tiene que demostrar con el personaje real"], [[v[0], EST[v[1]], sum(k in e["mec"] for e in EL), PR.get(k, "Ya se usa en el juego; se comprueba en su sitio")] for k, v in sorted(MEC.items(), key=lambda q: "NAL".index(q[1][1]))])
w("## 10. Problemas que veo venir")
tab(["Riesgo", "Por qué", "Qué haré"], [
 ["**Rendimiento en el iPhone**", "La muestra de la plaza tiene unos 650.000 triángulos y no la he medido en tu móvil. Diez sectores así no caben a la vez", "Solo se cargan el Pozo y la sala en la que estás; las puertas tapan la carga. Medir en tu iPhone con la primera sala, antes de hacer la segunda"],
 ["**Muchas cosas en movimiento**", "Eje, anillos, péndulos, agua y engranajes a la vez en el Pozo", "Lo que no se ve no se calcula. Tope de piezas móviles por sala, fijado con la primera medición"],
 ["**Tamaño de la descarga**", "Siete identidades distintas pesan más que una", "Las mismas piedras y bronces para todas; cambian luz, color, forma y desgaste"],
 ["**La cámara en sitios estrechos**", "En la muestra ya se acercaba demasiado al pasar una valla. La Garganta y la Chimenea son más estrechas", "Probar la cámara en la Garganta antes de decorarla"],
 ["**Perderse**", "Cuatro mandos y 54 posiciones pueden agobiar", "Los punteros del Pozo enseñan siempre el estado, y desde cada mando se ve lo que mueve. Si alguien pasa mucho rato parado, el Eco mira hacia la salida"],
 ["**Ir y venir**", "El acto 4 obliga a volver a cuatro salas", "Siete atajos, mandos repetidos en cada planta y rutas distintas a la vuelta"],
 ["**Partida guardada**", "Son muchas cosas que recordar", "Guardar al coger cada cosa y al mover cada mando. Se prueba cerrando el juego en mitad de una sala"],
 ["**Saltos en el móvil**", "La precisión con el dedo cuesta más que en un cálculo", "Lo obligatorio usa apoyos de 1,3 m o más. Los de 40–50 cm son siempre opcionales"],
 ["**Es mucho trabajo**", "%d actividades y %d mecánicas nuevas" % (len(EL), me["N"]), "Entregas pequeñas, cada una terminada y jugable, con tu revisión en medio"]])
w("## 11. Cómo lo construiría, cuando lo apruebes")
tab(["Entrega", "Qué recibes", "No se sigue si…"], [
 ["**1 · Pruebas sueltas**", "Vídeos del personaje real usando la corriente de agua, el Eje, las columnas por parejas, la balanza y la arena", "alguna no resulta natural o divertida"],
 ["**2 · Vestíbulo y Sala del Salto**", "La sala completa, jugable y **con el acabado final**, no en bloques", "no va fluida en tu iPhone, o las medidas y la duración no cuadran"],
 ["**3 · Pozo y Balanza**", "Primer acto entero, con La Arena se Vacía", "se puede romper o perder la partida guardada"],
 ["**4 · Garganta y Péndulos**", "Segundo acto y Cimientos", "la cámara molesta"],
 ["**5 · Vuelo y Altura**", "Tercer acto y luz", "alguien se pierde más de unos minutos"],
 ["**6 · Cuñas, Trazo y Derrumbe**", "Historia completa de principio a fin", "la primera partida queda lejos del objetivo"],
 ["**7 · Secretos y maestría**", "El 100 %, Cubiertas y Linterna", "—"]])
w("Las entregas intermedias de trabajo en bloques son herramientas mías. No te las presentaré como acabado.")
w("## 12. Qué está comprobado y qué no",
  "**Comprobado por programa sobre estos datos** (`modelo/comprobar_templo.py`):",
  "- Las cantidades pedidas, sin nombres ni actividades repetidas.\n- Las nueve cosas que pediste están en cada una de las siete salas.\n- Todo cabe dentro del edificio, cada cosa en su sector y sin cortarse entre salas.\n- Los %d pasos de las rutas caben en los límites medidos del personaje, y cada carrera por la pared tiene su pared.\n- Las siete rutas principales pasan por sus desafíos obligatorios y acaban en su sello.\n- La máquina no deja atascado a nadie y todo se puede alcanzar." % sum(len(c[4]) - 1 for c in K.CAM),
  "**Sin comprobar:** que sea divertido, la duración, los saltos con el personaje real, el rendimiento, la cámara y los recorridos de los microdesafíos, que solo tienen su sitio y sus movimientos. Los desafíos opcionales y los puzles tampoco tienen aún su trazado pieza a pieza.")
open("../TEMPLO_AMPLIADO.md", "w").write("\n".join(o)); print(len(o), H, P, T, me, cn)
