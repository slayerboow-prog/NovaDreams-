class_name CreatorShowcase
extends RefCounted
## FREERUN CREATOR · mapa de muestra de la portada. Está hecho solo con piezas del catálogo (lo
## mismo que puede construir un jugador): plaza costera con bloques, contenedores, andamios,
## barras, rampas y la meta al fondo. Valida igual que cualquier mapa.

static func make() -> Dictionary:
	var m := CreatorMap.new_map("Parque de muestra", "PROJECT FREERUN")
	m.env.size = 60.0
	m.env.ground = "arena_deck"
	var A := func(t: String, p: Vector3, s = null, ry := 0.0, mat := "") -> void:
		var o := CreatorMap.make_obj(m, t, p)
		if s != null:
			o.s = CreatorMap.vec_arr(CreatorMap.clamp_size(t, s))
		o.r = [0.0, ry, 0.0]
		if mat != "" and mat in (CreatorCatalog.info(t).get("mats", []) as Array):
			o.m = mat
		m.objs.append(o)
	# --- plaza de salida y primer bloque (el atleta de la portada está de pie en el bloque)
	A.call("start", Vector3(0, 0, 20))
	A.call("trick_floor", Vector3(-9, 0, 19), Vector3(8, 0.1, 7), 0.0, "mat_blue")
	A.call("vault_box", Vector3(3.5, 0, 13), null, 0.0, "sport_yellow")
	A.call("kong_box", Vector3(-1, 0, 14.5), null, 0.0, "arena_wood")
	A.call("block", Vector3(4.5, 0, 6), Vector3(2.5, 2.2, 2.5), 0.0, "arena_conc")
	# --- complejo central a tres alturas con tarimas de madera y barandillas
	A.call("stairs", Vector3(-2, 0, 10.5), Vector3(3.2, 1.6, 3), 0.0, "concrete")
	A.call("block", Vector3(-2, 0, 6), Vector3(7, 1.6, 6), 0.0, "arena_conc")
	A.call("platform", Vector3(-3.4, 1.6, 5), Vector3(3.6, 0.2, 3.6), 0.0, "arena_wood")
	A.call("railing", Vector3(-3.4, 1.8, 3.3), Vector3(3.6, 1.0, 0.1), 0.0, "metal_y")
	A.call("block", Vector3(-4, 0, -1), Vector3(6, 3.4, 6), 0.0, "brutal_w")
	A.call("ramp", Vector3(0.6, 1.6, 0.6), Vector3(2.2, 1.8, 4.4), 0.0, "arena_conc")
	A.call("block", Vector3(1, 0, -5), Vector3(7, 3.4, 5), 0.0, "arena_conc")
	A.call("platform", Vector3(1.5, 3.4, -5), Vector3(5, 0.2, 4), 0.0, "arena_wood")
	A.call("railing", Vector3(1.5, 3.6, -6.9), Vector3(5, 1.0, 0.1), 0.0, "metal_y")
	A.call("railing", Vector3(-6.9, 3.4, -1), Vector3(5.6, 1.0, 0.1), 90.0, "metal_y")
	A.call("block", Vector3(-6, 0, -8), Vector3(5, 5.2, 6), 0.0, "arena_conc")
	A.call("wall", Vector3(-6, 5.2, -10.6), Vector3(4.6, 2.2, 0.4), 0.0, "sport_blue")
	A.call("water_tank", Vector3(-7.4, 5.2, -8), Vector3(1.8, 3.2, 1.8), 0.0, "metal_r")
	A.call("bar", Vector3(-1.6, 3.4, -7.8), Vector3(2.4, 2.2, 0.1), 0.0, "metal_r")
	A.call("checkpoint", Vector3(2, 3.6, -5))
	A.call("crates", Vector3(-5.6, 3.4, 0.6), Vector3(1.3, 1.3, 1.3))
	A.call("planter", Vector3(-1.4, 3.4, -2.2), Vector3(0.9, 0.6, 1.8), 0.0, "concrete")
	# --- contenedores apilados a la izquierda
	A.call("container", Vector3(-12.5, 0, 5), Vector3(2.44, 2.6, 6.1), 90.0, "cont_b")
	A.call("container", Vector3(-12.5, 0, 1.6), Vector3(2.44, 2.6, 6.1), 90.0, "cont_r")
	A.call("container", Vector3(-12.5, 2.6, 3.2), Vector3(2.44, 2.6, 6.1), 90.0, "cont_b")
	A.call("container", Vector3(-13.5, 0, -7), Vector3(2.44, 2.6, 6.1), 0.0, "cont_b")
	A.call("ramp", Vector3(-12.6, 0, 9.4), Vector3(2.4, 2.6, 5), 0.0, "arena_wood")
	A.call("scaffold", Vector3(-17, 0, -7), Vector3(3, 6, 3), 0.0, "metal_y")
	A.call("scaffold", Vector3(-17, 0, -11), Vector3(3, 9, 3), 0.0, "metal_y")
	A.call("walkway", Vector3(-11.4, 5.95, -9.6), Vector3(1.4, 0.2, 7.4), 90.0, "grating")
	# --- barras, postes y módulos azules a la derecha
	A.call("container", Vector3(11, 0, 1), Vector3(2.44, 2.6, 6.1), 30.0, "cont_b")
	A.call("bars_double", Vector3(9.5, 0, 7), null, 0.0, "metal_r")
	A.call("step_posts", Vector3(8, 0, -3.5), Vector3(0.6, 2.4, 7), 0.0, "arena_conc")
	A.call("platform", Vector3(8.5, 0, -10), Vector3(4, 2.6, 4), 0.0, "sport_blue")
	A.call("block", Vector3(13, 0, -8), Vector3(4, 4.2, 4), 0.0, "brutal")
	A.call("railing", Vector3(13, 4.2, -9.8), Vector3(4, 1.0, 0.1), 0.0, "metal_y")
	A.call("monkey_bars", Vector3(13, 0, -13.6), Vector3(1.2, 2.6, 6), 0.0, "metal_r")
	A.call("wall_climb", Vector3(15.5, 0, -3), Vector3(4, 4, 0.4), 90.0, "arena_conc")
	A.call("spinner", Vector3(17, 0, 10), Vector3(7, 1.0, 7))
	A.call("quarter_pipe", Vector3(17.5, 0, 1.5), Vector3(4, 2.2, 3), -90.0, "arena_wood")
	# --- tramo final: muro de wall run, plataforma móvil y meta
	A.call("wallrun", Vector3(-1, 0, -13), Vector3(9, 4, 0.5), 0.0, "brutal_w")
	A.call("mover", Vector3(5, 2.2, -14))
	A.call("tumble_track", Vector3(4, 0, -17), Vector3(2, 0.12, 9), 90.0)
	A.call("landing", Vector3(-3, 0, -17), Vector3(3, 0.45, 3))
	A.call("arch_gate", Vector3(-9, 0, -16), Vector3(5, 4.6, 0.9), 0.0, "arena_conc")
	A.call("finish", Vector3(2, 0, -23))
	A.call("rooftop", Vector3(-19, 0, -21), Vector3(9, 6, 8), 0.0, "brutal")
	A.call("billboard", Vector3(14, 0, -21), Vector3(5, 6, 0.3), -20.0, "neon_cyan")
	# --- entorno: palmeras, banderas, vegetación y mobiliario
	for p in [Vector3(-19, 0, 2), Vector3(7.5, 0, -14), Vector3(-7.8, 0, 9.5), Vector3(20.5, 0, -6), Vector3(-11, 0, -22), Vector3(19, 0, -16)]:
		A.call("palm", p, Vector3(4, 7.5, 4), p.x * 20.0)
	A.call("palm", Vector3(-3.4, 3.4, -9.4), Vector3(3, 5, 3), 40.0)
	for p in [Vector3(-9.4, 0, 12.5), Vector3(7.6, 0, 10.6)]:
		A.call("lamp", p)
	for f in [[Vector3(-8.6, 0, -12.6), "sport_blue"], [Vector3(10.4, 0, -13), "sport_blue"], [Vector3(-9.6, 0, -4.2), "sport_orange"]]:
		A.call("flag", f[0], Vector3(1.6, 6.5, 0.1), 0.0, f[1])
	A.call("bush", Vector3(-8.6, 0, 8.4), Vector3(2.2, 1.3, 2))
	A.call("bush", Vector3(7.8, 0, -13.2), Vector3(2.4, 1.2, 1.8), 0.0, "jungle_leaf_l")
	A.call("planter", Vector3(9, 0, 12), Vector3(3, 0.8, 1.4), 90.0, "concrete")
	A.call("bench", Vector3(-5.5, 0, 14))
	A.call("barrier", Vector3(12.6, 0, 13.6), null, 20.0)
	A.call("cones", Vector3(13.4, 0, 6.2), Vector3(2.4, 0.7, 0.4), 40.0)
	A.call("crates", Vector3(7.4, 0, 3.4), Vector3(1.4, 1.4, 1.4), 15.0)
	A.call("crates", Vector3(-15.8, 0, 8.6))
	A.call("dumpster", Vector3(-16.4, 0, -1.2), null, 90.0, "cont_b")
	A.call("ac_unit", Vector3(-20.5, 6, -22))
	A.call("pipes", Vector3(20.5, 0, -11), Vector3(6, 1.6, 1.4), 90.0)
	A.call("rock", Vector3(22, 0, 17), Vector3(5, 2.2, 4))
	A.call("bollards", Vector3(-1, 0, 23), Vector3(8, 0.9, 0.3), 0.0, "metal_y")
	return m
