class_name CreatorShowcase
extends RefCounted
## FREERUN CREATOR · mapa de muestra de la portada. Está hecho solo con piezas del catálogo (lo
## mismo que puede construir un jugador): plaza costera con bloques, contenedores, andamios,
## barras, rampas y la meta al fondo. Valida igual que cualquier mapa.

static func make() -> Dictionary:
	var m := CreatorMap.new_map("Parque de muestra", "PROJECT FREERUN")
	m.env.size = 120.0
	m.env.ground = "arena_deck"
	var A := func(t: String, p: Vector3, s = null, ry := 0.0, mat := "") -> void:
		var o := CreatorMap.make_obj(m, t, p)
		if s != null:
			o.s = CreatorMap.vec_arr(CreatorMap.clamp_size(t, s))
		o.r = [0.0, ry, 0.0]
		if mat != "" and mat in (CreatorCatalog.info(t).get("mats", []) as Array):
			o.m = mat
		m.objs.append(o)
	# --- tramo central: bloques de alturas distintas
	A.call("start", Vector3(0, 0, 18))
	A.call("platform", Vector3(-1, 0, 8), Vector3(6, 1.2, 5), 0.0, "arena_conc")
	A.call("stairs", Vector3(-1, 0, 11.6), Vector3(3, 1.2, 2.2), 180.0, "concrete")
	A.call("block", Vector3(4.5, 0, 6), Vector3(2.5, 2.2, 2.5), 0.0, "brutal")
	A.call("block", Vector3(-6.5, 0, 6), Vector3(3, 2.8, 3), 0.0, "concrete_d")
	A.call("platform", Vector3(-1, 0, 0), Vector3(5, 2.4, 4), 0.0, "brutal_w")
	A.call("bar", Vector3(-1, 2.4, -2.6), Vector3(2.6, 2.2, 0.1))
	A.call("platform", Vector3(-1, 0, -7), Vector3(6, 3.2, 5), 0.0, "arena_conc")
	A.call("railing", Vector3(-1, 3.2, -9.3), Vector3(5, 1.0, 0.1), 0.0, "metal_y")
	A.call("kong_box", Vector3(-1, 0, 3.6), null, 0.0, "sport_blue")
	A.call("vault_box", Vector3(3, 0, 12), null, 0.0, "sport_yellow")
	# --- contenedores apilados a la izquierda
	A.call("container", Vector3(-11, 0, -2), Vector3(2.44, 2.6, 6.1), 90.0, "cont_b")
	A.call("container", Vector3(-11, 2.6, -2), Vector3(2.44, 2.6, 6.1), 90.0, "cont_r")
	A.call("container", Vector3(-11, 0, 4), Vector3(2.44, 2.6, 6.1), 0.0, "cont_b")
	A.call("container", Vector3(-15, 0, -9), Vector3(2.44, 2.6, 6.1), 0.0, "cont_g")
	A.call("ramp", Vector3(-11, 0, 9.2), Vector3(2.4, 2.6, 4), 180.0, "arena_wood")
	# --- andamios y barras a la derecha
	A.call("scaffold", Vector3(9, 0, -4), Vector3(3, 4, 3), 0.0, "metal_y")
	A.call("scaffold", Vector3(9, 0, -9), Vector3(3, 6, 3), 0.0, "metal_y")
	A.call("bars_double", Vector3(9, 0, 2), null, 0.0, "graphite")
	A.call("walkway", Vector3(5, 4, -9), Vector3(1.2, 0.2, 5), 90.0, "grating")
	A.call("post", Vector3(5, 0, 0), Vector3(0.4, 1.4, 0.4), 0.0, "arena_conc")
	A.call("post", Vector3(6.6, 0, -1.4), Vector3(0.4, 1.8, 0.4), 0.0, "arena_conc")
	A.call("post", Vector3(5.2, 0, -2.8), Vector3(0.4, 2.2, 0.4), 0.0, "arena_conc")
	# --- muro de wall run y meta al fondo
	A.call("wallrun", Vector3(-6, 0, -15), Vector3(10, 4, 0.5), 0.0, "brutal")
	A.call("checkpoint", Vector3(-1, 3.2, -6.5))
	A.call("tumble_track", Vector3(4, 0, -16), Vector3(2, 0.12, 10), 90.0)
	A.call("landing", Vector3(10.5, 0, -16), Vector3(3, 0.45, 3))
	A.call("finish", Vector3(2, 0, -24))
	A.call("spinner", Vector3(15, 0, 9), Vector3(7, 1.0, 7), 0.0)
	A.call("mover", Vector3(-4, 1.5, -19.5), null)
	# --- entorno
	A.call("building", Vector3(-24, 0, -22), Vector3(10, 16, 10), 0.0, "facade_coral")
	A.call("building", Vector3(22, 0, -26), Vector3(9, 22, 12), 0.0, "facade_sky")
	A.call("building", Vector3(-4, 0, -40), Vector3(14, 12, 8), 0.0, "facade_w")
	A.call("building", Vector3(30, 0, -6), Vector3(8, 12, 8), 0.0, "facade_mint")
	A.call("billboard", Vector3(14, 0, -20), Vector3(5, 6, 0.3), -20.0)
	for p in [Vector3(-18, 0, 12), Vector3(16, 0, 18), Vector3(-22, 0, -4), Vector3(20, 0, -12), Vector3(-9, 0, -28), Vector3(12, 0, -34)]:
		A.call("tree", p, Vector3(4, 6.5, 4))
	for p in [Vector3(6, 0, 16), Vector3(-7, 0, 16), Vector3(14, 0, -2)]:
		A.call("lamp", p)
	A.call("planter", Vector3(7, 0, 9), null, 90.0)
	A.call("bench", Vector3(-4.5, 0, 15))
	A.call("barrier", Vector3(14, 0, 4), null, 90.0)
	A.call("crates", Vector3(-14, 0, 6))
	A.call("pipes", Vector3(17, 0, -16), null, 90.0)
	A.call("rock", Vector3(24, 0, 14), Vector3(5, 2.5, 4))
	A.call("rock", Vector3(-26, 0, 8), Vector3(6, 3, 5))
	return m
