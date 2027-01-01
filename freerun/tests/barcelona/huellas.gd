extends Node
## Arena: andar y correr deja huellas, caer abre un hoyo, y en la arena se corre algo menos pero no se atasca.
## uso: res://tests/barcelona/huellas.tscn -- --lugar=cura --en=x,z[,x2,z2] [--foto=ruta.jpg]   (con --foto hace falta pantalla)
var p: PlayerController
var _dir := Vector2.ZERO
var _rap := false
func _corre(n: int, dir: Vector2, rapido: bool) -> float:
	_dir = dir; _rap = rapido
	var v := 0.0
	for i in n:
		await get_tree().physics_frame
		if i > n / 2: v = maxf(v, Vector2(p.velocity.x, p.velocity.z).length())
	return v
func _ready() -> void:
	var ar := {}
	for a in OS.get_cmdline_user_args(): ar[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var foto := String(ar.get("foto", "")); RenderingServer.render_loop_enabled = foto != ""
	get_viewport().disable_3d = true      # mientras corre solo se dibuja la textura de huellas
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, ar.get("lugar", "cura")); p = g.player; g.ui.visible = false
	g.router.scripted = func(i: InputIntent, _n: int):
		i.move = _dir; i.sprint = _rap; i.jump_held = false; i.tuck = false; i.action_held = false; i.rot = Vector2.ZERO; i.twist = 0.0
	var q := String(ar.get("en", "0,0")).split(","); var o := Vector3(float(q[0]), 0, float(q[1])); var u := Vector3.FORWARD
	if q.size() > 3: u = (Vector3(float(q[2]), 0, float(q[3])) - o).normalized()
	if r.arena == null: print("HUELLAS MAL: no hay arena en este mapa"); get_tree().quit(1); return
	r.distrito.reparte(o, true); g.place_player_at(o + Vector3.UP * 40, u)
	for i in 20: await get_tree().physics_frame
	var h: Dictionary = p.sensor.ray(o + Vector3.UP * 40, o + Vector3.DOWN * 40)
	for i in 120:
		if not h.is_empty(): break
		await get_tree().physics_frame; h = p.sensor.ray(o + Vector3.UP * 40, o + Vector3.DOWN * 40)
	g.place_player_at(h.position + Vector3.UP * 0.1, u)
	for i in 40: await get_tree().physics_frame
	print("HUELLAS pisa: ", r.arena.suelo, " · materiales de arena ", BcnDistrito.arenas().size())
	p.camera_yaw = atan2(-u.x, -u.z); var mal: Array = []
	if r.arena.suelo != "arena": mal.append("no se reconoce la arena")
	var k0: int = r.arena.huellas; var va := await _corre(150, Vector2(0, 1), false); var k1: int = r.arena.huellas; var vc := await _corre(170, Vector2(0, 1), true); var k2: int = r.arena.huellas
	print("HUELLAS paso normal: %d pisadas a %.1f m/s · corriendo: %d pisadas a %.1f m/s" % [k1 - k0, va, k2 - k1, vc])
	if k1 - k0 < 3: mal.append("pocas pisadas al ir normal")
	if k2 - k1 < 4: mal.append("pocas pisadas al correr")
	if vc < 4.0: mal.append("la arena atasca")
	await _corre(40, Vector2.ZERO, false)
	if foto != "":
		var cam := Camera3D.new(); cam.fov = 55; add_child(cam); cam.make_current()
		get_viewport().disable_3d = false
		for i in 2:
			var c: Vector3 = p.global_position - u * 1.6; var l := u.cross(Vector3.UP)
			cam.look_at_from_position(c + l * (1.5 if i == 0 else 2.6) + Vector3.UP * (0.95 if i == 0 else 1.5) - u * (1.2 if i == 0 else 3.0), p.global_position - u * (1.2 if i == 0 else 3.0) + Vector3.UP * (0.0 if i == 0 else 0.5))
			for j in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(foto.replace(".jpg", "_%d.jpg" % i), 0.92)
		r.arena._vp.get_texture().get_image().save_png(foto.replace(".jpg", "_mapa.png"))
	print("HUELLAS ", "BIEN" if mal.is_empty() else "MAL: " + ", ".join(mal)); get_tree().quit(0 if mal.is_empty() else 1)
