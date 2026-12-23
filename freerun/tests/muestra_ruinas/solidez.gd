extends Node3D
## Examen de solidez: compara lo que se VE con lo que se TOCA en toda la región.
##   suelo: superficies pisables a la vista con el apoyo real más de TOL por debajo (el personaje se hundiría)
##   muro:  paramentos a la vista a los que les falta colisión detrás (se atravesarían)
##   aire:  apoyo sin nada a la vista (se pisaría el vacío)
const TOL := 0.16
const PASO := 0.3
const FUERA := ["veg", "cloth", "m_cliff", "dark", "iron", "blue", "under"]
var esp: PhysicsDirectSpaceState3D

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var m := MuestraRuinas.new()
	add_child(m)
	m.build(a.get("d", "res://assets/ruinas"))
	var ver := StaticBody3D.new()
	ver.collision_layer = 1 << 9
	ver.collision_mask = 0
	add_child(ver)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var n = m._mat.find_key(mi.material_override)
		if m.derrumbe and m.derrumbe.is_ancestor_of(mi) and not mi.is_visible_in_tree():
			continue
		if n != null and String(n) in FUERA:
			continue
		var cs := CollisionShape3D.new()
		var sh := mi.mesh.create_trimesh_shape()
		if sh == null:
			continue
		sh.backface_collision = true
		cs.shape = sh
		ver.add_child(cs)
		cs.global_transform = mi.global_transform
	for i in 3:
		await get_tree().physics_frame
	esp = get_world_3d().direct_space_state
	var x0 := float(a.get("x0", "-142"))
	var x1 := float(a.get("x1", "72"))
	var cub := {}
	var total := {"suelo": 0, "muro": 0, "aire": 0}
	var mira := func(tipo: String, p: Vector3, d: float):
		total[tipo] += 1
		var k := "%s %d %d %d" % [tipo, roundi(p.x / 3.0) * 3, roundi(p.y / 2.0) * 2, roundi(p.z / 3.0) * 3]
		var c: Array = cub.get(k, [0, 0.0, p])
		cub[k] = [c[0] + 1, maxf(c[1], d), p if d > c[1] else c[2]]
	var x := x0
	while x < x1:
		var z := -92.0
		while z < 56.0:
			_columna(Vector3(x, 0, z), mira)
			z += PASO
		x += PASO
	var l := cub.keys()
	l.sort_custom(func(p, q): return cub[p][0] > cub[q][0])
	for k in l.slice(0, int(a.get("n", "60"))):
		print("CUB %s: %d puntos, hasta %.2f m, p. ej. %s" % [k, cub[k][0], cub[k][1], cub[k][2].snapped(Vector3.ONE * 0.01)])
	print("SOLIDEZ suelo %d muro %d aire %d en %d sitios" % [total.suelo, total.muro, total.aire, cub.size()])
	get_tree().quit()

func _rayo(a: Vector3, b: Vector3, capa: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, capa)
	q.hit_from_inside = capa == 1
	return esp.intersect_ray(q)

## Dentro de los límites que el personaje puede pisar (E.RISCO y los muros invisibles del final)
const RISCO := [[4, 80], [-10, 92], [-34, 99], [-62, 100], [-90, 101], [-113, 97], [-135, 86], [-148, 66], [-151, 44], [-146, 23], [-131, 8], [-111, -4], [-98, -26], [-77, -45], [-52, -55], [79, -55], [79, 55], [-8, 55], [-8, 80]]
var _zona := PackedVector2Array()

func _columna(o: Vector3, mira: Callable) -> void:
	if _zona.is_empty():
		for q in RISCO:
			_zona.append(Vector2(q[0], -q[1]))
	if not Geometry2D.is_point_in_polygon(Vector2(o.x, o.z), _zona) or (o.x > -15.0 and o.z < -55.0):
		return
	var y := 11.8
	for i in 8:
		var h := _rayo(Vector3(o.x, y, o.z), Vector3(o.x, -6.3, o.z), 1 << 9)
		if h.is_empty():
			break
		var p: Vector3 = h.position
		y = p.y - 0.03
		if absf(h.normal.y) < 0.75:
			continue
		# ¿cabe el personaje encima?
		if not _rayo(p + Vector3(0, 0.05, 0), p + Vector3(0, 1.6, 0), 1 << 9).is_empty() or not _rayo(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.02, 0), 1).is_empty():
			continue
		var c := _rayo(p + Vector3(0, 0.5, 0), p - Vector3(0, 4, 0), 1)
		var d: float = 4.0 if c.is_empty() else p.y - (c.position as Vector3).y
		if d > TOL:                                  # un vuelo más estrecho que el cuerpo no cuenta
			for f in [Vector3(0.22, 0, 0), Vector3(-0.22, 0, 0), Vector3(0, 0, 0.22), Vector3(0, 0, -0.22)]:
				var e2 := _rayo(p + f + Vector3(0, 0.5, 0), p + f - Vector3(0, 0.16, 0), 1)
				if not e2.is_empty() and absf((e2.position as Vector3).y - p.y) < TOL:
					d = 0.0
			if o.x > 50.0 and p.y > 7.0:             # tejados de la ciudad: no se llega
				d = 0.0
		if d > TOL:
			mira.call("suelo", p, d)
		elif d < -TOL and d > -0.49:
			mira.call("aire", p, -d)
		for f in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]:      # a media altura, contra los muros
			var e := p + Vector3(0, 0.75, 0)
			var w := _rayo(e, e + f * PASO, 1 << 9)
			if w.is_empty() or absf(w.normal.y) > 0.4 or absf((w.normal as Vector3).dot(f)) < 0.5:
				continue
			if _rayo(e, w.position + f * 0.3, 1).is_empty():
				mira.call("muro", w.position, 0.3)
