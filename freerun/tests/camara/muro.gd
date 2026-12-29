extends Node
## Cambios de sentido y quiebros en abierto y pegado a un muro: la cámara nunca da un salto de un fotograma a otro, no mira en
## picado y, al acabar un cambio de sentido, queda detrás del atleta.
const RUTAS := {
	"media vuelta": [[66, Vector2(0.1, 1)], [70, Vector2(-0.1, -1)]],
	"quiebros": [[34, Vector2(0, 1)], [16, Vector2(1, 0.1)], [14, Vector2(-1, 0.3)], [14, Vector2(0.9, -0.4)], [18, Vector2(-0.8, 0.6)], [24, Vector2.ZERO]]}
const SITIOS := {"abierto": [0.0, Vector3.ZERO], "muro": [-60.0, Vector3(4, 0, 0)]}
var g: Node
var f := 0
var ruta := []
var fallos := 0

func ok(b: bool, t: String) -> void:
	print(("[OK]   " if b else "[FAIL] ") + t)
	if not b: fallos += 1

func _ready() -> void:
	g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.start_mode("freerun")
	Settings.camera_fx = 1.0
	for i in 20: await get_tree().process_frame
	var p0: Vector3 = g.player.global_position
	for r in RUTAS:
		for s in SITIOS:
			ruta = []
			g.router.scripted = _mando
			g.place_player_at(p0 + SITIOS[s][1], Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(SITIOS[s][0])))
			for i in 40: await get_tree().process_frame
			ruta = RUTAS[r]
			f = 0
			var n := 0
			for q in ruta: n += int(q[0])
			var cam: Camera3D = g.camera.cam
			var ant := cam.global_basis.get_rotation_quaternion()
			var salto := 0.0
			var abajo := 0.0
			while f < n:
				await get_tree().process_frame
				var q := cam.global_basis.get_rotation_quaternion()
				salto = maxf(salto, rad_to_deg(ant.angle_to(q)))
				abajo = maxf(abajo, rad_to_deg(asin(clampf(cam.global_basis.z.y, -1.0, 1.0))))
				ant = q
				f += 1
			ok(salto < 12.0, "%s, %s: sin saltos de cámara (%.1f° como mucho por fotograma)" % [r, s, salto])
			ok(abajo < 54.0, "%s, %s: no mira en picado (%.0f°)" % [r, s, abajo])
			if r == "media vuelta":
				var d := absf(angle_difference(g.camera.yaw, atan2(-g.player.facing.x, -g.player.facing.z)))
				ok(d < 0.45, "%s, %s: la cámara acaba detrás (%.0f°)" % [r, s, rad_to_deg(d)])
	print("FIN: %d fallos" % fallos)
	get_tree().quit(1 if fallos else 0)

func _mando(it: InputIntent, _x: int) -> void:
	it.move = Vector2.ZERO
	it.sprint = false
	var a := 0
	for q in ruta:
		if f < a + int(q[0]):
			it.move = (q[1] as Vector2).normalized() if q[1] != Vector2.ZERO else Vector2.ZERO
			it.sprint = it.move != Vector2.ZERO
			return
		a += int(q[0])
