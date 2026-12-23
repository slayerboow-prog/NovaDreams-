class_name CourseDesigns
extends RefCounted
## Los recorridos de la isla además de los dos primeros (Courses: U1 y M1). Cada uno tiene su
## identidad (entorno, materiales, movimientos), su dificultad y su ruta alternativa. Las piezas se
## colocan con CourseLane, que mide las distancias de despegue con el personaje real.
##
## Zonas (huecos comprobados contra edificios, rocas, árboles, calles y agua en t_courses):
##   · franja norte, entre la avenida y el mar: carriles hacia el norte (yaw 0) desde z −213
##   · laderas del sur, entre las dos calles: carriles hacia el oeste (yaw 90) desde x −62
##   · pasillo de U1/M1 (yaw 0 desde z 250), explanadas del oeste (yaw 0) y bajo la autopista (yaw 90)
##   · costa suroeste: carriles hacia el oeste desde x −392

static func all() -> Array:
	return [_u2(), _u3(), _u4(), _u5(),
		_v1(), _v2(), _v3(), _v4(), _v5(),
		_m2(), _m3(), _m4(), _m5(),
		_a1(), _a2(), _a3(), _a4(), _a5(),
		_x1(), _x2(), _x3()] + playground(PG_ORIGIN, PG_YAW, PG_TURN) + cliffside(CS_ORIGIN)

static func _def(id: String, name: String, kind: String, diff: int, env: String, anchor: Vector3, yaw: float, floor_mat: String, desc: String, width := 10.0) -> CourseLane:
	return CourseLane.new({"id": id, "name": name, "kind": kind, "diff": diff, "env": env, "anchor": anchor,
		"yaw": yaw, "width": width, "floor": floor_mat, "desc": desc})

const NORTH_Z := -221.0
const SOUTH_X := -56.0

# ================================================================== URBANO

## U2 · Callejón del Mercado (fácil): vaults básicos entre puestos, subida al muelle de carga y
## precisión corta. Para aprender el ritmo sin soltar el sprint.
static func _u2() -> Dictionary:
	var L := _def("u2", "Callejón del Mercado", "urbano", 0, "Calle comercial", Vector3(-187, 0, NORTH_Z), 0.0, "sidewalk",
		"Entre los puestos del mercado: step vault, speed vault, kong, subida y una precisión corta.")
	L.run(14).wall("1 · Murete de la frutería", 0.46, "brick", "Saltarlo directo o rodearlo", "Step Vault", 3.0, "Step Vault|Speed Vault", 1.0)
	L.run(7).wall("2 · Banco de piedra", 0.9, "concrete", "Kash; pasar por el lado", "Speed Vault", 3.5, "Speed Vault")
	L.gate()
	L.run(7).box("3 · Puesto de fruta", 1.3, "wood", "Dive kong; subirse y bajar")
	L.run(6).block("4 · Muelle de carga", 0.7, 6.0, "concrete_d", "Subida (step up)", "muelle 3 × 6 m a 0,7 m", "Kong up; subir por la rampa lateral")
	L.gate()
	L.precision("5 · Palé", 2.0, 0.7, 2.0, "wood", "Saltar directo al suelo", 1.6)
	L.drop(3.0).run(4.0).rail("6 · Barandilla de la escalera", 0.65, 35.0, "Speed vault de frente; precisión encima")
	L.gate()
	L.side("Ruta alta · cajas", 3.0, 4.5, -32.0, -38.0, 1.0, "wood", "Subida y precisión de caja en caja", "Ruta alta: cajas de 1 m a la derecha del puesto")
	L.side("Ruta alta · cajas", 3.0, 4.5, -40.0, -44.0, 1.0, "wood", "Precisión (2 m)", "Ruta alta")
	return L.run(6).finish()

## U3 · Azoteas del Puerto (difícil): se sube por la escalera de incendios y se corre de azotea en
## azotea: saltos entre edificios, kong sobre un equipo de aire, pretil, bajada a otra azotea y
## precisión a una viga.
static func _u3() -> Dictionary:
	var L := _def("u3", "Azoteas del Puerto", "urbano", 2, "Azoteas", Vector3(-197, 0, 250), 0.0, "concrete_d",
		"De azotea en azotea a 3 m: saltos entre edificios, kong, pretil, bajada y precisión final.")
	L.run(10).stairs("Escalera de incendios", 3.0, 6.0, "metal")
	L.block("1 · Azotea A", 3.0, 10.0, "facade_t", "Correr por la azotea", "azotea 3 × 10 m", "")
	L.gate()
	L.leap(3.0).block("2 · Azotea B", 3.0, 6.0, "facade_b", "Salto entre edificios (3 m)", "azotea B", "Precisión parada al borde; bajar por la fachada")
	L.box("3 · Equipo de aire", 1.3, "metal", "Pasarlo por el lado; dash vault")
	L.block("Azotea B", 3.0, 5.0, "facade_b", "", "azotea B", "")
	L.wall("4 · Pretil", 0.9, "stucco_w", "Step vault", "Speed Vault", 3.0, "")
	L.block("Azotea B", 3.0, 3.0, "facade_b", "", "azotea B", "")
	L.gate()
	L.run(2.0).block("5 · Azotea C (más baja)", 1.8, 8.0, "facade_o", "Bajada corriendo (1,2 m)", "azotea C a 1,8 m", "Mortal adelante a la azotea baja")
	L.precision("6 · Viga del cartel", 2.6, 1.8, 2.4, "steel", "Salto largo en carrera; bajar a la calle rodando")
	L.gate()
	L.drop(4.0)
	L.side("Ruta técnica · cornisa", 3.2, 4.2, -18.0, -30.0, 3.0, "facade_t", "Cornisa estrecha (equilibrio)", "Ruta técnica: cornisa de 1 m a la derecha de la azotea B")
	return L.run(6).finish()

## U4 · Polígono Industrial (normal): barandillas, palés, cajas largas de carga y contenedores.
static func _u4() -> Dictionary:
	var L := _def("u4", "Polígono Industrial", "urbano", 1, "Polígono industrial", Vector3(SOUTH_X, 0, 173), 90.0, "asphalt",
		"Entre naves y contenedores: thief, kash, double kong, trepada a un contenedor y precisión.")
	L.run(14).rail("1 · Barandilla del muelle", 0.85, 0.0, "Speed vault; lazy de lado", "Thief Vault", "Thief Vault|Speed Vault|Lazy Vault")
	L.run(7).box("2 · Caja de carga", 1.6, "cont_b", "Kong largo; subirse y saltar", "Kash Vault", "Kash Vault|Kong Vault|Double Kong")
	L.gate()
	L.run(8).box("3 · Caja larga", 2.0, "cont_r", "Kong y paso encima", "Double Kong", "Double Kong|Kong Vault|Kash Vault")
	L.run(7).wall("4 · Palés apilados", 0.46, "wood", "Saltarlos", "Step Vault", 3.0, "Step Vault|Speed Vault", 1.0)
	L.gate()
	L.run(7).climb("5 · Contenedor", 2.6, 6.0, "cont_g", "Rodear por la rampa de la nave")
	L.precision("6 · Contenedor 2", 2.0, 2.6, 6.0, "cont_w", "Bajar y subir por la escalera lateral", 3.0)
	L.gate()
	L.drop(4.0)
	L.side("Ruta alta · contenedor lateral", -4.6, -3.0, -40.0, -52.0, 2.6, "cont_r", "Trepada lateral", "Ruta alta: otro contenedor a la izquierda")
	return L.run(6).finish()

## U5 · Paseo Marítimo (normal): bancos, barandillas y jardineras del paseo, wall run en el
## quiosco y salida por el muelle con salto al mar.
static func _u5() -> Dictionary:
	var L := _def("u5", "Paseo Marítimo", "urbano", 1, "Costa", Vector3(-133, 0, NORTH_Z), 0.0, "plaza",
		"Por el paseo hacia el mar: bancos, barandilla, jardinera, wall run en el quiosco y salto al agua desde el muelle.")
	L.c.water = true
	L.run(14).wall("1 · Banco del paseo", 0.9, "wood", "Kash; saltar al banco y bajar", "Speed Vault", 3.5, "Speed Vault")
	L.run(7).rail("2 · Barandilla del mirador", 0.65, -35.0, "Speed vault de frente")
	L.gate()
	L.run(7).box("3 · Jardinera", 1.3, "terracotta", "Saltar a la jardinera")
	L.run(6).block("4 · Tarima", 0.7, 7.0, "wood", "Subida", "tarima 3 × 7 m", "Kong up")
	L.wallrun("5 · Quiosco", 12.0, "facade_coral", "Seguir por la tarima y saltar", 3.0)
	L.gate()
	L.run(12.0).stairs("Rampa del muelle", 1.6, 4.0, "wood")
	L.c.land = -L.z + 2.0
	L.block("6 · Muelle", 1.6, 14.0, "wood", "Correr por el muelle", "muelle de madera a 1,6 m sobre el mar", "", 1.1, 4.0)
	L.trick("jump", 0.5, "")
	L.gate()
	return L.finish(1.5)

# ================================================================== VERTICAL

## V1 · Muro de Escalada (fácil): dos muros para trepar, bajada a la espuma, barra y último muro.
static func _v1() -> Dictionary:
	var L := _def("v1", "Muro de Escalada", "vertical", 0, "Zona deportiva", Vector3(-203, 0, NORTH_Z), 0.0, "rubber",
		"Trepar, subir, colgarse: muro de 2,2 m, segundo muro hasta 4 m, caída a la espuma, barra y muro final.")
	L.run(12).climb("1 · Muro 2,2 m", 2.2, 4.0, "brick", "Escalera lateral")
	L.climb("2 · Muro hasta 4 m", 4.0, 4.0, "brick", "Bajar y rodear")
	L.gate()
	L.flip("jump", 2.0, 10.0, "", true)
	L.run(4.0).bar("3 · Barra", "Pasar por debajo")
	L.gate()
	L.run(6.0).climb("4 · Muro final 2,6 m", 2.6, 4.0, "brick", "Rodear por la derecha")
	L.drop(3.0)
	L.gate()
	L.side("Ruta fácil · escalones", 3.0, 4.5, -12.0, -14.0, 1.1, "concrete", "Subida por escalones", "Ruta fácil: escalones de 1,1 y 2,2 m a la derecha")
	L.side("Ruta fácil · escalones", 3.0, 4.5, -14.0, -16.0, 2.2, "concrete", "Subida", "Ruta fácil")
	return L.run(5).finish()

## V2 · Torre de Andamios (normal): tres trepadas seguidas hasta 7,2 m, precisión a otra torre y
## bajada por niveles.
static func _v2() -> Dictionary:
	var L := _def("v2", "Torre de Andamios", "vertical", 1, "Obra industrial", Vector3(-174, 0, -108), 0.0, "concrete_d",
		"Andamios: 2,4, 4,8 y 7,2 m trepando, precisión entre torres y bajada nivel a nivel.")
	L.run(12).climb("1 · Andamio 2,4 m", 2.4, 3.0, "metal_y", "Escalera de mano lateral")
	L.climb("2 · Andamio 4,8 m", 4.8, 3.0, "metal_y", "Escalera de mano lateral")
	L.gate()
	L.climb("3 · Andamio 7,2 m", 7.2, 4.0, "metal_y", "Escalera de mano lateral")
	L.precision("4 · Torre 2", 2.0, 7.2, 3.0, "metal", "Bajar y volver a subir")
	L.gate()
	L.run(1.5).block("5 · Nivel 4,8", 4.8, 3.0, "metal_y", "Bajada (2,4 m)", "plataforma 4,8 m", "")
	L.run(1.5).block("6 · Nivel 2,4", 2.4, 3.0, "metal_y", "Bajada (2,4 m)", "plataforma 2,4 m", "")
	L.drop(3.0)
	L.gate()
	return L.run(6).finish()

## V3 · Barras del Parque (normal): tres barras seguidas con lache y muro para terminar.
static func _v3() -> Dictionary:
	var L := _def("v3", "Barras del Parque", "vertical", 1, "Parque deportivo", Vector3(SOUTH_X, 0, 192), 90.0, "rubber",
		"Balanceo puro: tres barras con lache, kong up y muro de 2,8 m.")
	L.run(12).bar("1 · Barra", "Pasar por debajo")
	L.run(6).bar("2 · Barra", "Pasar por debajo")
	L.gate()
	L.run(6).bar("3 · Barra", "Pasar por debajo")
	L.run(7).block("4 · Bloque", 1.3, 3.0, "concrete", "Kong Up", "bloque a 1,3 m", "Trepar", 1.1)
	L.gate()
	L.drop(4.0).run(4.0).climb("5 · Muro 2,8 m", 2.8, 4.0, "brick", "Rodear")
	L.drop(3.0)
	L.gate()
	return L.run(6).finish()

## V4 · Fachada del Hotel (difícil): trepar por la fachada hasta 7,8 m con wall run en la
## segunda planta y bajada por las terrazas.
static func _v4() -> Dictionary:
	var L := _def("v4", "Fachada del Hotel", "vertical", 2, "Azoteas", Vector3(-410, 0, -124), 0.0, "plaza",
		"Por la fachada: trepar a 2,6, 5,2 y 7,8 m, wall run en la terraza y bajada por las terrazas.")
	L.run(12).climb("1 · Planta 1 (2,6 m)", 2.6, 6.0, "facade_w", "Escalera de servicio")
	L.climb("2 · Planta 2 (5,2 m)", 5.2, 12.0, "facade_w", "Escalera de servicio")
	L.gate()
	L.climb("3 · Azotea (7,8 m)", 7.8, 5.0, "facade_w", "Bajar por la terraza")
	L.run(2.0).block("4 · Terraza 5,2", 5.2, 4.0, "facade_w", "Bajada (2,6 m)", "terraza", "")
	L.run(2.0).block("5 · Terraza 2,6", 2.6, 4.0, "facade_w", "Bajada (2,6 m)", "terraza", "")
	L.gate()
	L.drop(4.0)
	return L.run(6).finish()

## V5 · Acantilado (difícil): bloques de roca para trepar junto a la costa hasta 7,5 m y salto al
## mar desde la punta.
static func _v5() -> Dictionary:
	var L := _def("v5", "Acantilado", "vertical", 2, "Costa", Vector3(-79, 0, NORTH_Z), 0.0, "sand",
		"Roca a roca hasta 7,5 m sobre la arena y salto al mar desde la punta del acantilado.")
	L.c.water = true
	L.run(40).climb("1 · Roca 2,5 m", 2.5, 4.0, "rock", "Rodear por la arena")
	L.climb("2 · Roca 5 m", 5.0, 4.0, "rock", "Rodear")
	L.gate()
	L.precision("3 · Roca suelta", 2.0, 5.0, 3.0, "rock", "Bajar y trepar de nuevo", 3.0)
	L.climb("4 · Punta 7,5 m", 7.5, 4.0, "rock", "Saltar al mar desde 5 m")
	L.c.land = -L.z + 6.0
	L.block("5 · Punta del acantilado", 7.5, 22.0, "rock", "Correr hasta la punta", "roca a 7,5 m sobre el mar", "")
	L.trick("jump", 0.5, "")
	L.gate()
	return L.finish(1.5)

# ================================================================== MORTALES

## M2 · Foso de Espuma (fácil): los tres mortales básicos desde 1 m sobre espuma.
static func _m2() -> Dictionary:
	var L := _def("m2", "Foso de Espuma", "mortales", 0, "Zona deportiva", Vector3(-169, 0, NORTH_Z), 0.0, "rubber",
		"Primeros mortales: adelante, atrás y lateral desde 1 m con caída en espuma.")
	L.run(6).stairs("Subida 1", 1.0, 3.0).block("1 · Plataforma 1 m", 1.0, 4.0, "concrete", "Frontflip", "foso de espuma", "Mortal lateral")
	L.flip("flip_front", 2.5, 7.0, "Frontflip|Webster", true)
	L.gate()
	L.run(3).stairs("Subida 2", 1.0, 3.0).block("2 · Plataforma 1 m", 1.0, 4.0, "concrete", "Backflip / gainer", "foso de espuma", "Backflip parado")
	L.flip("flip_back", 2.0, 7.0, "Backflip|Gainer|Kong Gainer", true, "mat_blue", 1.1)
	L.gate()
	L.run(3).block("3 · Bloque 0,8 m", 0.8, 4.0, "brutal_w", "Sideflip", "foso de espuma", "Aerial", 1.0)
	L.flip("flip_side", 1.5, 7.0, "Sideflip", true)
	L.gate()
	return L.run(2).finish(3.0)

## M3 · Dunas de la Playa (normal): mortales sobre la arena desde las pasarelas de madera.
static func _m3() -> Dictionary:
	var L := _def("m3", "Dunas de la Playa", "mortales", 1, "Costa", Vector3(-115, 0, NORTH_Z), 0.0, "sand",
		"Pasarelas de madera entre las dunas: frontflip y gainer a la arena, aerial y webster en la arena lisa.")
	L.run(6).stairs("Pasarela 1", 1.2, 3.0, "wood").block("1 · Mirador 1,2 m", 1.2, 4.0, "wood", "Frontflip", "arena", "Backflip parado")
	L.flip("flip_front", 2.5, 7.0, "Frontflip|Webster", false, "sand")
	L.gate()
	L.run(3).stairs("Pasarela 2", 1.2, 3.0, "wood").block("2 · Mirador 1,2 m", 1.2, 4.0, "wood", "Gainer", "arena", "Backflip parado")
	L.flip("flip_back", 2.0, 7.0, "Backflip|Gainer|Kong Gainer", false, "sand", 1.1)
	L.gate()
	L.run(2).mats("3 · Arena lisa (aerial y webster)", 16.0, "sand")
	L.trick("pat:aerial", 13.0, "Aerial")
	L.trick("pat:webster", 5.0, "Webster|Frontflip")
	L.gate()
	return L.run(2).finish(3.0)

## M4 · Plataformas del Puerto (difícil): contenedores apilados con full, doble adelante y doble
## atrás a la espuma.
static func _m4() -> Dictionary:
	var L := _def("m4", "Plataformas del Puerto", "mortales", 2, "Puerto industrial", Vector3(-227, 0, 250), 0.0, "asphalt",
		"Contenedores de 2,6, 4 y 5,2 m: mortal atrás con tirabuzón, doble adelante y doble atrás.", 9.0)
	L.run(8).stairs("Escalera 1", 2.6, 5.5, "metal").block("1 · Contenedor 2,6 m", 2.6, 6.0, "cont_b", "Mortal atrás con tirabuzón (Full)", "colchonetas", "Backflip simple")
	L.flip("flip_back_full", 2.0, 10.0, "Full|Piru|Backflip|Gainer", false, "mat_blue", 1.1)
	L.gate()
	L.run(2).stairs("Escalera 2", 4.0, 8.0, "metal").block("2 · Contenedores 4 m", 4.0, 3.0, "cont_r", "Double Front", "colchonetas grandes", "Front full")
	L.flip("double_front", 2.0, 14.0, "Double")
	L.gate()
	L.run(2).stairs("Escalera 3", 5.2, 10.0, "metal").block("3 · Torre 5,2 m", 5.2, 3.0, "cont_g", "Double Back", "foso de espuma", "Doble con tirabuzón")
	L.flip("double_back", 2.0, 14.0, "Double", true)
	L.gate()
	return L.run(4).finish()

## M5 · Tejados en Mortal (difícil): desde tejados de 3 y 4 m a las colchonetas: front full,
## doble atrás y cork.
static func _m5() -> Dictionary:
	var L := _def("m5", "Tejados en Mortal", "mortales", 2, "Azoteas", Vector3(-385, 0, 135), 90.0, "concrete",
		"Tejados de 3, 4 y 2 m: mortal adelante con tirabuzón, doble atrás y cork.")
	L.run(8).stairs("Escalera 1", 3.0, 6.0, "terracotta").block("1 · Tejado 3 m", 3.0, 4.0, "facade_coral", "Front Full (adelante con tirabuzón)", "colchonetas", "Frontflip")
	L.flip("flip_front_full", 2.0, 10.0, "Front Full|Rudi|Frontflip|Webster")
	L.gate()
	L.run(2).stairs("Escalera 2", 4.0, 8.0, "terracotta").block("2 · Tejado 4 m", 4.0, 3.0, "facade_sky", "Double Back", "colchonetas grandes", "Backflip")
	L.flip("double_back", 2.0, 12.0, "Double")
	L.gate()
	return L.run(4).finish()

# ================================================================== ACROBACIAS

## A1 · Pared de Palm (normal): palm flip y wall flip en paredes de 3 m, webster y gainer.
static func _a1() -> Dictionary:
	var L := _def("a1", "Pared de Palm", "acro", 1, "Zona deportiva", Vector3(SOUTH_X, 0, 211), 90.0, "rubber",
		"Acrobacias de pared: palm flip, wall flip y, en las colchonetas, webster y gainer.")
	L.run(10).wall_trick("1 · Pared de palm (3 m)", "palm", "Palm Flip", 3.0, 1.0, "brick", "Wall flip; tic-tac por el lado", 1.0)
	L.run(4).gate().wall_trick("2 · Pared de wall flip (3 m)", "wall_flip", "Wall Flip", 3.0, 1.0, "brick", "Palm flip", -1.0)
	L.run(4).gate()
	L.mats("3 · Pista (webster y gainer)", 20.0)
	L.trick("pat:webster", 17.0, "Webster|Frontflip")
	L.trick("pat:gainer", 8.0, "Gainer|Backflip")
	L.gate()
	return L.run(4).finish()

## A2 · Pista de Tricking (fácil): en llano y sobre colchonetas, cinco trucos seguidos.
static func _a2() -> Dictionary:
	var L := _def("a2", "Pista de Tricking", "acro", 0, "Zona deportiva", Vector3(-151, 0, NORTH_Z), 0.0, "gym_floor",
		"Tricking en llano: aerial, webster, gainer, cork y mortal lateral sobre colchonetas.")
	L.run(8).mats("Pista de colchonetas", 50.0)
	L.trick("pat:aerial", 46.0, "Aerial")
	L.trick("pat:webster", 37.0, "Webster|Frontflip")
	L.trick("pat:gainer", 28.0, "Gainer|Backflip")
	L.trick("pat:cork", 19.0, "Cork")
	L.trick("flip_side", 10.0, "Sideflip")
	L.c.gates = [-20.0, -38.0, -54.0]
	return L.run(3).finish(3.0)

## A3 · Pasarela de Giros (normal): mortales con tirabuzón desde plataformas de 2,5 m y cork.
static func _a3() -> Dictionary:
	var L := _def("a3", "Pasarela de Giros", "acro", 1, "Azoteas", Vector3(-426, 0, -124), 0.0, "plaza",
		"Tirabuzones: back full y front full desde 2,5 m y cork en llano.")
	L.run(8).stairs("Subida 1", 2.5, 5.0).block("1 · Pasarela 2,5 m", 2.5, 4.0, "facade_sky", "Back Full", "colchonetas", "Backflip")
	L.flip("flip_back_full", 2.0, 10.0, "Full|Piru|Backflip|Gainer", false, "mat_blue", 1.1)
	L.gate()
	L.run(2).stairs("Subida 2", 2.5, 5.0).block("2 · Pasarela 2,5 m", 2.5, 4.0, "facade_sky", "Front Full", "colchonetas", "Frontflip")
	L.flip("flip_front_full", 2.0, 10.0, "Front Full|Rudi|Frontflip|Webster")
	L.gate()
	L.run(2).mats("3 · Colchonetas (cork)", 12.0)
	L.trick("pat:cork", 9.0, "Cork")
	L.gate()
	return L.run(4).finish()

## A4 · Muelle de Mortales (difícil): aerial en la arena, gainer desde el muelle y doble atrás al mar.
static func _a4() -> Dictionary:
	var L := _def("a4", "Muelle de Mortales", "acro", 2, "Costa", Vector3(-97, 0, NORTH_Z), 0.0, "sand",
		"Aerial en la arena, gainer desde el embarcadero y doble mortal atrás al mar desde la punta del muelle.")
	L.c.water = true
	L.run(14).mats("Arena (aerial)", 10.0, "sand")
	L.trick("pat:aerial", 7.0, "Aerial")
	L.gate()
	L.run(2).stairs("Embarcadero", 1.2, 3.0, "wood").block("1 · Embarcadero 1,2 m", 1.2, 5.0, "wood", "Gainer", "arena", "Backflip")
	L.flip("flip_back", 2.0, 8.0, "Backflip|Gainer|Kong Gainer", false, "sand", 1.1)
	L.gate()
	L.run(2).stairs("Muelle", 3.0, 6.0, "wood")
	L.c.land = -L.z + 6.0
	L.block("2 · Muelle a 3 m", 3.0, 27.0, "wood", "Double Back al mar", "mar", "Mortal simple al mar")
	L.trick("double_back", 1.1, "Double")
	L.gate()
	return L.finish(1.5)

## A5 · Nave de Combos (difícil): wall flip y palm flip en la nave y cork desde un contenedor.
static func _a5() -> Dictionary:
	var L := _def("a5", "Nave de Combos", "acro", 2, "Nave industrial", Vector3(-385, 0, 155), 90.0, "concrete_d",
		"En la nave: wall flip en un contenedor, palm flip y cork desde 2,6 m.")
	L.run(8).wall_trick("1 · Contenedor de pie (wall flip)", "wall_flip", "Wall Flip", 3.0, 1.0, "cont_b", "Palm flip", 1.0)
	L.run(4).gate().wall_trick("2 · Pared (palm flip)", "palm", "Palm Flip", 3.0, 1.0, "cont_r", "Wall flip", -1.0)
	L.run(4).gate()
	L.stairs("Escalera", 2.6, 5.0, "metal").block("3 · Contenedor 2,6 m", 2.6, 3.0, "cont_g", "Cork", "colchonetas", "Backflip")
	L.flip("pat:cork", 2.0, 10.0, "Cork", false, "mat_blue", 1.2)
	L.gate()
	return L.run(4).finish()

# ================================================================== MIXTOS

## X1 · Ruta de la Corona (normal): vaults, frontflip, wall run y gainer en una calle.
static func _x1() -> Dictionary:
	var L := _def("x1", "Ruta de la Corona", "mixto", 1, "Calle", Vector3(-46.5, 0, 155), 90.0, "sidewalk",
		"Parkour y mortales en la misma línea: speed, kong, frontflip, wall run y gainer.")
	L.run(11).wall("1 · Murete", 0.9, "stucco_o", "Kash", "Speed Vault", 3.5, "Speed Vault")
	L.run(6).box("2 · Jardinera", 1.3, "concrete", "Dive kong")
	L.gate()
	L.run(4).stairs("Escalinata", 1.0, 3.0).block("3 · Plataforma 1 m", 1.0, 4.0, "plaza", "Frontflip", "colchonetas", "Bajar rodando")
	L.flip("flip_front", 2.5, 7.0, "Frontflip|Webster")
	L.gate()
	L.run(2).block("4 · Tarima", 0.7, 6.0, "wood", "Subida", "tarima", "Kong up")
	L.wallrun("5 · Medianera", 12.0, "brick", "Seguir por la tarima", 3.0)
	L.gate()
	L.run(10).stairs("Escalinata 2", 1.2, 3.0).block("6 · Plataforma 1,2 m", 1.2, 4.0, "plaza", "Gainer", "colchonetas", "Backflip parado")
	L.flip("flip_back", 2.0, 6.0, "Backflip|Gainer|Kong Gainer", false, "mat_blue", 1.1)
	return L.finish(1.0)

## X2 · Puerto Abierto (difícil): trepada a contenedor, precisión, doble atrás a la espuma y
## salida por el muelle al mar.
static func _x2() -> Dictionary:
	var L := _def("x2", "Puerto Abierto", "mixto", 2, "Puerto", Vector3(-61, 0, NORTH_Z), 0.0, "asphalt",
		"Contenedor, precisión, doble atrás a la espuma y salto al mar desde el muelle.")
	L.c.water = true
	L.run(10).climb("1 · Contenedor 2,6 m", 2.6, 5.0, "cont_r", "Escalera lateral")
	L.precision("2 · Contenedor 2", 2.0, 2.6, 4.0, "cont_b", "Bajar y trepar", 3.0)
	L.gate()
	L.stairs("Escalera", 4.0, 3.0, "metal").block("3 · Torre de la grúa 4 m", 4.0, 3.0, "metal_y", "Double Back", "foso de espuma", "Mortal simple")
	L.flip("double_back", 2.0, 9.0, "Double", true)
	L.gate()
	L.run(1).stairs("Muelle", 1.6, 3.0, "wood")
	L.c.land = -L.z + 6.0
	L.block("4 · Muelle", 1.6, 16.0, "wood", "Salto al mar", "mar", "")
	L.trick("jump", 0.5, "")
	L.gate()
	return L.finish(1.5)

## X3 · Circuito Libre (difícil): kong up, precisión, barra, palm flip y doble adelante.
static func _x3() -> Dictionary:
	var L := _def("x3", "Circuito Libre", "mixto", 2, "Zona deportiva", Vector3(-390, 0, -142), 0.0, "rubber",
		"Todo junto: barra con lache, kong up, precisión, palm flip y doble mortal adelante.")
	L.run(12).bar("1 · Barra", "Por debajo")
	L.run(7).block("2 · Bloque 1,3 m", 1.3, 4.0, "concrete", "Kong Up", "bloque", "Trepar", 1.1)
	L.precision("3 · Poste", 2.4, 1.3, 2.0, "steel", "Bajar")
	L.gate()
	L.drop(4.0).wall_trick("4 · Pared (palm flip)", "palm", "Palm Flip", 3.0, 1.0, "brick", "Wall flip", 1.0)
	L.run(4).gate()
	L.stairs("Escalera", 4.0, 8.0).block("5 · Torre 4 m", 4.0, 3.0, "brutal", "Double Front", "colchonetas grandes", "Front full")
	L.flip("double_front", 2.0, 14.0, "Double")
	L.gate()
	return L.run(4).finish()


# ================================================================== CIRCUITOS (FASE 1)

## URBAN PLAYGROUND (30-40 s): plaza urbana de entrenamiento en cuadrado (48 × 48 m), cuatro tramos
## encadenados con giros a la izquierda; la meta queda junto a la salida. En el centro, un jardín.
## Hormigón, madera, barras, grafiti, jardineras, farolas y contenedores.
##   A: carrera · kong sobre muro de hormigón · escalera a la plataforma de madera · frontflip
##   B: wall run en el muro de grafiti · barra (balanceo y lache)
##   C: backflip desde la plataforma · precisión
##   D: escalera a la azotea · precisión entre tejados · bajada rodando · sprint a la meta
## Alrededor, una manzana de edificios de hormigón de 2-3 plantas (con callejones para salir),
## remates amarillos de seguridad, depósitos de agua, el grafiti «RUN», la torre con la pancarta
## del corredor, líneas de luz a lo largo de la ruta y arcos de neón azul en INICIO y META.
const PG_ORIGIN := Vector3(-120, 0, 68)         # salida del tramo A: campo entre la Corona y el encuentro
const PG_YAW := 90.0                        # rumbo del tramo A (0 = norte, 90 = oeste…)
const PG_TURN := 1.0                        # 1: los giros son a la izquierda · -1: a la derecha
const PG_W := 12.0                          # carril con decoración a los lados
const PG_PAD := 12.0                        # esquina al final de cada tramo (extra 10 + 2)
const PG_OUTER := 8.0                       # banda exterior con los edificios de la manzana

static func playground(o: Vector3, r := 0.0, s := 1.0) -> Array:
	var hw := PG_W * 0.5
	# --- Tramo A: kong · escalera y plataforma de madera · frontflip
	var A := _def("pg1", "Urban Playground · 1", "urbano", 1, "Plaza de entrenamiento", o, r, "plaza",
		"Plaza de parkour urbano en cuadrado: kong, frontflip, wall run, barras, backflip, precisión y rodada.", PG_W)
	A.leg_of("pg", "Urban Playground", 0, 4)
	A.c.corner = PG_PAD
	_pg_style(A)
	A.run(9).box("1 · Muro de hormigón", 1.3, "concrete", "Rodearlo por los lados", "Kong Vault", "Kong Vault")
	A.run(4.5).stairs("Escalera de madera", 1.5, 3.0, "wood")
	A.block("2 · Plataforma de madera", 1.5, 4.5, "wood", "Correr hasta el borde", "plataforma 3 × 4,5 m a 1,5 m", "Bajar por la escalera")
	A.flip("flip_front", 1.8, 6.0, "Frontflip|Webster", false, "rubber")
	A.gate()
	A.run(1.9)
	_pg_side_dressing(A, 0.0, -30.0, hw, true)
	_pg_garden(A, Vector2(-19.0, -19.0))
	var a: Dictionary = A.finish(10.0)
	# --- Tramo B: wall run en el muro de grafiti · barras
	var B := _def("pg2", "Urban Playground · 2", "urbano", 1, "Plaza de entrenamiento", _pg_next(a, s), r + 90.0 * s, "plaza", "", PG_W)
	B.leg_of("pg", "Urban Playground", 1, 4)
	B.c.corner = PG_PAD
	_pg_style(B, 6.5)                        # (al oeste pasa una calle: manzana menos honda)
	B.run(7).wallrun("3 · Muro de grafiti (wall run)", 8.0, "brutal_w", "Correr por el suelo junto al muro", 0.0, hw - 1.6)
	B.scenery("paint", hw - 1.6, 4.0, Vector3(7.6, 3.8, 0.0), "brutal_w", false, 90.0)
	# Bloque de 2 m pegado al final del muro: desde él se trepa a lo alto del muro (4 m)
	B.scenery("box", hw - 1.3, -0.6, Vector3(1.2, 2.0, 1.2), "concrete", true)
	B.run(7).bar("4 · Barras metálicas", "Pasar por debajo")
	B.gate()
	B.run(4)
	_pg_side_dressing(B, -1.0, -24.0, hw, false, -1.0)
	var bb: Dictionary = B.finish(10.0)
	# --- Tramo C: backflip desde la plataforma · precisión
	var C := _def("pg3", "Urban Playground · 3", "urbano", 1, "Plaza de entrenamiento", _pg_next(bb, s), r + 180.0 * s, "plaza", "", PG_W)
	C.leg_of("pg", "Urban Playground", 2, 4)
	C.c.corner = PG_PAD
	_pg_style(C)
	C.run(8).block("5 · Plataforma del backflip", 1.2, 3.0, "wood", "Subida", "plataforma a 1,2 m", "Rodearla", 1.1, 4.0, 3.0)
	C.flip("flip_back", 1.2, 5.0, "Backflip|Gainer|Kong Gainer", false, "rubber", 1.1)
	C.gate()
	C.run(2).precision("6 · Bloque de precisión", 2.2, 0.6, 1.4, "concrete", "Saltar al suelo")
	C.drop(2.0).run(1.0)
	_pg_side_dressing(C, 0.0, -24.0, hw, true)
	var cc: Dictionary = C.finish(10.0)
	# --- Tramo D: torre y bajada rodando · sprint a la meta (junto a la salida)
	var D := _def("pg4", "Urban Playground · 4", "urbano", 1, "Plaza de entrenamiento", _pg_next(cc, s), r + 270.0 * s, "plaza", "", PG_W)
	D.leg_of("pg", "Urban Playground", 3, 4)
	_pg_style(D)
	D.run(4.0).stairs("Escalera de la azotea", 3.0, 5.5, "metal")
	D.block("7 · Azotea", 3.0, 3.0, "brutal", "Correr hasta el borde", "azotea 4,5 × 3 m a 3 m", "Bajar por la escalera", 1.1, 4.5)
	D.precision("8 · Tejado de enfrente", 1.8, 3.0, 2.5, "brutal", "Volver a la azotea", 3.5)
	D.roll_drop(3.0)
	D.run(3.0)
	_pg_side_dressing(D, -1.0, -14.0, hw, false)
	var dd: Dictionary = D.finish(1.5)
	_pg_block(A, a, hw, "A")
	_pg_block(B, bb, hw, "B")
	_pg_block(C, cc, hw, "C")
	_pg_block(D, dd, hw, "D")
	return [a, bb, cc, dd]

## Estilo común de los tramos del playground: banda exterior con edificios y bordes amarillos.
static func _pg_style(L: CourseLane, outer := PG_OUTER) -> void:
	L.c.outer = outer
	L.c.edge = "metal_y"

## Manzana de edificios en el lado exterior (+x) de un tramo, con callejones entre ellos (por
## donde se sale de la plaza) y árboles en los huecos. En el tramo A, el grafiti «RUN» y la torre
## con la pancarta del corredor; las fachadas miran a la plaza.
static func _pg_block(L: CourseLane, c: Dictionary, hw: float, which: String) -> void:
	var zc := L.z
	L.z = 0.0
	var x := hw + 1.0                              # plano de las fachadas
	var d := float(c.outer) - 2.0                  # fondo de los edificios (1 m de acera delante y detrás)
	var len_m := float(c.length)
	var z := 3.5 if which == "A" else 0.5
	var i := 0
	var mats := ["brutal_w", "concrete", "brutal", "stucco_w"]
	while z - 6.0 > -len_m:
		var w := 11.0 if i % 2 == 0 else 9.0
		w = minf(w, z + len_m - 0.5)
		if w < 6.0:
			break
		var zm := z - w * 0.5
		if which == "A" and i == 1:
			# Muro con el grafiti «RUN» y su corona (3,3 m: se puede trepar)
			L.scenery("box", x + 0.3, zm, Vector3(0.6, 3.3, w), "brutal_w", true)
			L.scenery("sign", x - 0.02, zm, Vector3(w, 2.6, 0.1), "RUN", false, 90.0, 0.25)
		elif which == "B" and i == 0:
			L.scenery("banner", x + d * 0.5, zm, Vector3(w, 9.0, d), "brutal", true, 90.0)
		else:
			var h := 6.0 if (i + which.unicode_at(0)) % 3 != 0 else 5.4
			L.scenery("building", x + d * 0.5, zm, Vector3(w, h, d), mats[(i + which.unicode_at(0)) % mats.size()], true, 90.0)
		# Callejón de 3 m con un árbol y una farola
		var za := z - w - 1.5
		if za > -len_m + 1.0:
			L.scenery("tree", x + 2.5, za, Vector3(2.4, 5.5, 2.4), "foliage", true)
		z -= w + 3.0
		i += 1
	L.z = zc

## Jardín en el centro del cuadrado (coordenadas locales del tramo A): fuente, árboles,
## jardineras, bancos y farolas. Solo los troncos y bancos tienen colisión (fuera del recorrido).
static func _pg_garden(L: CourseLane, c: Vector2) -> void:
	var zc := L.z
	L.z = 0.0
	L.scenery("cyl", c.x, c.y, Vector3(2.4, 0.55, 0.0), "concrete_d", true)
	L.scenery("cyl", c.x, c.y, Vector3(2.1, 0.04, 0.0), "glass", false, 0.0, 0.53)
	L.scenery("cyl", c.x, c.y, Vector3(0.35, 1.6, 0.0), "concrete", true)
	L.scenery("cyl", c.x, c.y, Vector3(0.7, 0.12, 0.0), "neon_cyan", false, 0.0, 1.6)
	for k in 4:
		var ang := PI * 0.25 + k * PI * 0.5
		var d := Vector2(cos(ang), sin(ang))
		var t := c + d * 8.5
		L.scenery("tree", t.x, t.y, Vector3(3.0, 6.0, 3.0), "foliage", true)
		var pl := c + Vector2(cos(ang + PI * 0.25), sin(ang + PI * 0.25)) * 6.0
		L.scenery("planter", pl.x, pl.y, Vector3(3.2, 0.5, 1.4), "concrete_d", true, rad_to_deg(-(ang + PI * 0.25)) + 90.0)
		var bn := c + Vector2(cos(ang + PI * 0.25), sin(ang + PI * 0.25)) * 3.8
		L.scenery("box", bn.x, bn.y, Vector3(1.8, 0.45, 0.5), "wood", true, rad_to_deg(-(ang + PI * 0.25)) + 90.0)
		var lp := c + d * 11.5
		L.scenery("lamp", lp.x, lp.y, Vector3(0.2, 4.6, 0.2), "steel")
	L.z = zc

## Salida del tramo siguiente: en el borde (lado del giro) de la esquina del tramo anterior.
static func _pg_next(prev: Dictionary, s: float) -> Vector3:
	return Courses.to_world(prev, Vector3(-s * PG_W * 0.5, 0, -float(prev.length) + PG_PAD * 0.5))

## Decoración de los lados de un tramo del playground (fuera del carril central, dentro de la plaza):
## murales de grafiti, jardineras con árboles, farolas, contenedores y bancos. Se coloca desde la
## salida del tramo (z0 a z1, coordenadas locales absolutas).
static func _pg_side_dressing(L: CourseLane, z0: float, z1: float, hw: float, long: bool, only := 0.0) -> void:
	var zc := L.z
	L.z = 0.0
	var x := hw - 1.2
	var z := z0 - 3.0
	var i := 0
	while z > z1:
		var sd := 1.0 if i % 2 == 0 else -1.0
		if only != 0.0:
			sd = only                     # un solo lado (el otro lo ocupa el muro de wall run)
		match i % 4:
			0:
				L.scenery("mural", sd * x, z, Vector3(6.0, 2.6, 0.4), "concrete", true, 90.0)
			1:
				L.scenery("planter", sd * x, z, Vector3(2.0, 0.5, 4.5), "concrete_d", true, 90.0)
				L.scenery("tree", sd * (x - 0.1), z - 1.0, Vector3(2.4, 5.0, 2.4), "foliage")
			2:
				L.scenery("box", sd * (x + 0.1), z, Vector3(2.0, 2.6, 5.0), "cont_r" if sd > 0 else "cont_b", true)
			3:
				L.scenery("planter", sd * x, z, Vector3(1.6, 0.5, 3.0), "concrete_d", true, 90.0)
		if long or i % 2 == 0:
			L.scenery("lamp", -sd * (hw - 0.4), z - 2.0, Vector3(0.2, 4.6, 0.2), "steel")
		z -= 9.5 if long else 7.0
		i += 1
	L.z = zc

## CLIFFSIDE ADVENTURE (45-60 s): circuito en U por la costa oeste, junto al mar. Rocas, madera,
## palmeras, una cascada y el horizonte. Tres tramos:
##   A (hacia el sur): carrera por la roca · salto de longitud · kong sobre una estructura de
##     madera · wall run en el muro de piedra · escalera a la plataforma · frontflip
##   B (hacia el este): kong (monkey) sobre el bloque de roca · barras entre dos estructuras
##   C (hacia el norte): rampa a la plataforma elevada · salto y rodada · wall flip en el muro de
##     piedra · sprint final por el puente de madera
const CS_ORIGIN := Vector3(-468, 0, 174)
const CS_YAW := 180.0
const CS_W := 10.0
const CS_PAD := 12.0

static func cliffside(o: Vector3, r := CS_YAW) -> Array:
	var hw := CS_W * 0.5
	var A := _def("cs1", "Cliffside Adventure · 1", "mixto", 1, "Costa", o, r, "rock",
		"Circuito por la costa: salto largo, kong, wall run, frontflip, barras, salto con rodada, wall flip y puente.", CS_W)
	A.leg_of("cs", "Cliffside Adventure", 0, 3)
	A.c.corner = CS_PAD
	A.run(5).block("1 · Plataforma de roca", 1.0, 6.0, "rock", "Subir corriendo", "roca a 1 m", "Rodearla")
	A.leap(3.0).block("2 · Roca del salto largo", 1.0, 5.0, "rock_d", "Salto de longitud (3 m)", "roca a 1 m", "Bajar y volver a subir")
	A.drop(3.0)
	A.run(5).box("3 · Estructura de madera", 1.3, "wood", "Rodearla", "Kong Vault", "Kong Vault")
	A.run(4.0).stairs("Escalera de madera", 1.5, 3.0, "wood")
	A.block("4 · Plataforma de madera", 1.5, 4.5, "wood", "Correr hasta el borde", "plataforma a 1,5 m", "Bajar por la escalera")
	A.flip("flip_front", 1.8, 6.0, "Frontflip|Webster", false, "sand")
	A.gate()
	A.run(1.9)
	_cs_dressing(A, -2.0, -50.0, hw, 1.0)
	_cs_terrace(A, A.z - 10.0)
	var a: Dictionary = A.finish(10.0)
	var B := _def("cs2", "Cliffside Adventure · 2", "mixto", 1, "Costa", _cs_next(a), r + 90.0, "rock", "", CS_W)
	B.leg_of("cs", "Cliffside Adventure", 1, 3)
	B.c.corner = CS_PAD
	B.run(7).wallrun("5 · Muro de piedra (wall run)", 8.0, "rock_d", "Correr por el suelo junto al muro", 0.0, hw - 1.6)
	# Roca de 2 m al final del muro: desde ella se trepa a lo alto del muro (4 m)
	B.scenery("box", hw - 1.3, -0.6, Vector3(1.2, 2.0, 1.2), "rock", true)
	B.run(7).bar("6 · Barras entre estructuras", "Pasar por debajo")
	B.scenery("box", -2.4, 0.0, Vector3(1.2, 3.0, 1.2), "wood", true)
	B.scenery("box", 2.4, 0.0, Vector3(1.2, 3.0, 1.2), "wood", true)
	B.gate()
	B.run(4)
	_cs_terrace(B, B.z - 10.0)
	var bb: Dictionary = B.finish(10.0)
	var C := _def("cs3", "Cliffside Adventure · 3", "mixto", 1, "Costa", _cs_next(bb), r + 180.0, "rock", "", CS_W)
	C.leg_of("cs", "Cliffside Adventure", 2, 3)
	C.run(6).box("7 · Bloque de roca (monkey)", 1.2, "rock", "Rodearlo", "Kong Vault", "Kong Vault")
	C.run(6).stairs("Rampa de roca", 3.0, 6.0, "rock")
	C.block("8 · Plataforma elevada", 3.0, 3.0, "rock_d", "Correr hasta el borde", "plataforma a 3 m", "Bajar por la rampa")
	C.roll_drop(3.0)
	C.run(6).wall_trick("9 · Muro de piedra (wall flip)", "wall_flip", "Wall Flip", 3.0, 1.0, "rock_d", "Palm flip; rodearlo", 1.0)
	C.gate()
	C.run(6).block("10 · Puente de madera", 0.5, 12.0, "wood", "Sprint final", "puente de 12 m", "Por el lado")
	C.drop(2.0).run(2.0)
	_cs_dressing(C, -2.0, -80.0, hw, -1.0)
	_cs_falls(C)
	var cc: Dictionary = C.finish(2.0)
	return [a, bb, cc]

## Salida del tramo siguiente (giro a la izquierda en la esquina del anterior).
static func _cs_next(prev: Dictionary) -> Vector3:
	return Courses.to_world(prev, Vector3(-CS_W * 0.5, 0, -float(prev.length) + CS_PAD * 0.5))

## Decoración costera a los lados: palmeras, rocas, vegetación y faroles de madera.
static func _cs_dressing(L: CourseLane, z0: float, z1: float, hw: float, sea: float) -> void:
	var zc := L.z
	L.z = 0.0
	var z := z0 - 2.0
	var i := 0
	while z > z1:
		var sd := sea if i % 2 == 0 else -sea
		match i % 3:
			0:
				L.scenery("palm", sd * (hw + 0.8), z, Vector3(3.2, 7.0 + float(i % 2) * 1.5, 0.0), "bark")
			1:
				L.scenery("rocks", sd * (hw + 1.0), z, Vector3(2.6, 1.2, 2.2), "rock")
				L.scenery("planter", sd * (hw + 1.0), z - 3.0, Vector3(1.6, 0.5, 2.4), "rock_d", false, 90.0)
			2:
				L.scenery("palm", sd * (hw + 1.2), z, Vector3(3.0, 6.0, 0.0), "bark")
				L.scenery("rocks", sd * (hw + 2.0), z + 2.0, Vector3(1.6, 0.8, 1.4), "rock_d")
		z -= 7.5
		i += 1
	L.z = zc

## Cascada pequeña sobre una pared de roca, con su poza, en el lado de tierra del tramo C.
static func _cs_falls(L: CourseLane) -> void:
	var zc := L.z
	L.z = 0.0
	L.scenery("falls", CS_W * 0.5 + 3.5, -40.0, Vector3(4.0, 2.0, 0.0), "rock_d", true, 90.0)
	L.z = zc

## Terraza de roca más allá de la esquina (el suelo de la costa baja hacia la playa): al girar
## hacia el tramo siguiente el atleta no cae por el desnivel aunque se pase un par de metros.
static func _cs_terrace(L: CourseLane, z_end: float) -> void:
	var zc := L.z
	L.z = 0.0
	L.scenery("box", 0.0, z_end - 2.0, Vector3(CS_W + 8.0, 3.0, 10.0), "rock", true, 0.0, -3.0)
	L.z = zc
