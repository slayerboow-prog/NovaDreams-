class_name CompArena
extends RefCounted
## ARENA COMPETITIVA (prado del noroeste, x −164..−50, z −164..−86). Forma parte del mundo:
## también se puede usar en juego libre.
##   · FLIP PARK: tres pares de torres gemelas de 4 m (playa, césped y asfalto) con escalera
##     detrás y zona de recepción de 16 × 15 m de esa superficie
##   · FOSO DE FREESTYLE: césped de 28 × 20 m con líneas blancas
##   · ZONA DE CARRERAS: pista de hormigón de 114 × 38 m con muros bajos, cajas y la "línea alta"
##     (7 plataformas de 1,2 / 1,6 m con huecos de 2 m). Los arcos de los checkpoints solo aparecen
##     durante la carrera.

static func build(w: WorldBuilder) -> void:
	var kit := w.kit
	# --- FLIP PARK
	for s in CompData.SURFACES:
		var x: float = s.x
		var z0 := CompData.FLIP_Z + 2.0             # frente de las torres (z −153)
		# zona de recepción de la superficie
		match String(s.mat):
			"sand":
				kit.block(Vector3(x - 8.0, -0.4, z0 + 0.2), Vector3(x + 8.0, 0.02, z0 + 15.0), "sand")
				w.info.sand.append(AABB(Vector3(x - 8.0, -1.0, z0 + 0.2), Vector3(16.0, 2.0, 14.8)))
			"asphalt":
				kit.block(Vector3(x - 8.0, -0.2, z0 + 0.2), Vector3(x + 8.0, 0.02, z0 + 15.0), "asphalt")
			_:
				kit.block(Vector3(x - 8.0, -0.2, z0 + 0.2), Vector3(x + 8.0, 0.02, z0 + 15.0), "grass")
		# bordes blancos de la zona
		for e in [[Vector3(x - 8.2, 0.0, z0 + 0.2), Vector3(x - 8.0, 0.04, z0 + 15.0)],
				[Vector3(x + 8.0, 0.0, z0 + 0.2), Vector3(x + 8.2, 0.04, z0 + 15.0)],
				[Vector3(x - 8.2, 0.0, z0 + 15.0), Vector3(x + 8.2, 0.04, z0 + 15.2)]]:
			kit.block(e[0], e[1], "stucco_w", false)
		for side in 2:
			var tx := CompData.tower_x(s, side)
			kit.block(Vector3(tx - 1.5, 0, CompData.FLIP_Z - 2.0), Vector3(tx + 1.5, CompData.TOWER_H, CompData.FLIP_Z + 2.0), "concrete")
			w.purple_edge(Vector3(tx - 1.5, CompData.TOWER_H - 0.2, z0 - 0.02), Vector3(tx + 1.5, CompData.TOWER_H, z0 + 0.02))
			kit.stairs(Vector3(tx, 0, CompData.FLIP_Z - 7.6), Vector3(0, 0, 1), 5.6, CompData.TOWER_H, 2.0, "metal")
		# poste con el color de la superficie entre las dos torres (se ve desde lejos)
		kit.box(Vector3(x, 2.5, CompData.FLIP_Z), Vector3(0.3, 5.0, 0.3), "metal_y")
		w.launch_points["Flip %s A" % String(s.name)] = {"pos": Vector3(CompData.tower_x(s, 0), CompData.TOWER_H, z0), "h": CompData.TOWER_H, "land": true}
	# --- FOSO DE FREESTYLE
	var c := CompData.FS_CENTER
	kit.block(Vector3(c.x - 14, -0.2, c.z - 10), Vector3(c.x + 14, 0.02, c.z + 10), "grass")
	for e in [[Vector3(c.x - 14.2, 0, c.z - 10.2), Vector3(c.x + 14.2, 0.04, c.z - 10)],
			[Vector3(c.x - 14.2, 0, c.z + 10), Vector3(c.x + 14.2, 0.04, c.z + 10.2)],
			[Vector3(c.x - 14.2, 0, c.z - 10), Vector3(c.x - 14, 0.04, c.z + 10)],
			[Vector3(c.x + 14, 0, c.z - 10), Vector3(c.x + 14.2, 0.04, c.z + 10)],
			[Vector3(c.x - 0.1, 0, c.z - 10), Vector3(c.x + 0.1, 0.04, c.z + 10)]]:
		kit.block(e[0], e[1], "stucco_w", false)
	# --- ZONA DE CARRERAS
	kit.block(Vector3(-164, -0.2, -124), Vector3(-50, 0.02, -86), "plaza")
	for b in CompData.chain_blocks():
		kit.block(Vector3(b[0], 0, -106), Vector3(b[1], b[2], -102), "concrete")
		w.purple_edge(Vector3(b[0], b[2] - 0.04, -106.02), Vector3(b[1], b[2], -105.98))
		w.purple_edge(Vector3(b[0], b[2] - 0.04, -102.02), Vector3(b[1], b[2], -101.98))
	# escalones de subida a la línea alta por los dos extremos
	kit.block(Vector3(-141.6, 0, -105.5), Vector3(-140, 0.6, -102.5), "obstacle")
	kit.block(Vector3(-86, 0, -105.5), Vector3(-84.4, 0.6, -102.5), "obstacle")
	for wl in CompData.RACE_WALLS:
		var pos: Vector3 = wl[0]
		var sz: Vector3 = wl[1]
		kit.box(pos, sz, "obstacle")
		w.purple_edge(pos + Vector3(-sz.x * 0.5, sz.y * 0.5 - 0.04, -sz.z * 0.5), pos + Vector3(sz.x * 0.5, sz.y * 0.5, sz.z * 0.5))
	w.info.spawns["arena"] = [Vector3(-56, 0.1, -105), Vector3.LEFT]
	# Vestido de la arena (pórticos, marcadores, focos, vallas, rótulos)
	var decor := ArenaDecor.new()
	w.kit.root.add_child(decor)
	decor.build(w)
