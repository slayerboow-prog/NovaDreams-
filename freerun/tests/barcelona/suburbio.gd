extends Node
## Bajo tierra: fotos, cámara al deslizarse, y que cada escalerilla y puerta lleve a un sitio donde se está de pie
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, OS.get_cmdline_user_args()[0]); var d := r.distrito; var p: PlayerController = g.player
	for i in 60: await get_tree().physics_frame
	var modo := OS.get_cmdline_user_args()[1]
	var A: Array = d.man.ascensores if modo != "fotos" else []; var mal := 0; var n := 0
	for ia in A.size():
		if ia % 3 != int(modo): continue
		var a: Array = A[ia]
		var q := Vector3(a[3], a[4], a[5]); d.reparte(q, true); g.place_player_at(q, Vector3(a[6], 0, a[7]))
		for i in 24: await get_tree().physics_frame
		n += 1
		if absf(p.global_position.y - q.y) > 1.2 or p.state != PlayerController.State.GROUND: mal += 1; print("SUB MAL destino ", a, " quedó en ", p.global_position, " estado ", p.state)
		var o := Vector3(a[0], a[1], a[2]); var h: Dictionary = p.sensor.ray(o + Vector3.UP * 1.2, o + Vector3.DOWN * 0.6)
		if d.cuerpos.has(Vector2i(floori(o.x / 64.0), floori(o.z / 64.0))) and h.is_empty(): print("SUB MAL placa sin suelo ", a)
	if modo != "fotos":
		print("SUB ascensores ", n, " mal ", mal); get_tree().quit(); return
	var C: Array = d.man.carteles.filter(func(c): return int(c[7]) > 0 and c[5] == "salida")
	var c: Array = C[C.size() / 2]; var q := Vector3(c[0], c[1] - 2.3, c[2]) + Vector3(c[3], 0, c[4]) * 1.8
	d.reparte(q, true); g.place_player_at(q, Vector3(-c[4], 0, c[3]))
	for i in 90: await get_tree().physics_frame
	p.velocity = Vector3(-c[4], 0, c[3]) * 8.0; p._start_slide(); var mx := 0.0; var fr := 0
	for i in 40:
		await get_tree().process_frame
		if p.state == PlayerController.State.SLIDE: fr += 1; mx = maxf(mx, g.camera._cine_e())
	print("SUB deslizando ", fr, " imágenes bajo tierra=", d.bajo_tierra, " plano de cine máximo %.3f (0 = cámara normal)" % mx)
	var cam := Camera3D.new(); cam.fov = 70; cam.far = 400; add_child(cam); g.ui.visible = false; p.visible = false; RenderingServer.render_loop_enabled = true
	var M: Array = d.man.carteles.filter(func(e): return e[5] == "metro" and int(e[7]) == 0)
	var B: Array = d.man.carteles.filter(func(e): return e[5] == "boca")
	var i := 0
	for e in [[q + Vector3.UP * 1.7 - Vector3(-c[4], 0, c[3]) * 5.0, q + Vector3(-c[4], 0, c[3]) * 6.0 + Vector3.UP * 1.4], [q + Vector3.UP * 1.6, Vector3(c[0], c[1] - 0.2, c[2])], [Vector3(M[0][0], M[0][1] - 1.4, M[0][2]) + Vector3(M[0][3], 0, M[0][4]) * 3.6 + Vector3(M[0][4], 0, -M[0][3]) * 1.5, Vector3(M[0][0], M[0][1] - 1.5, M[0][2])], [Vector3(B[1][0] + 7, B[1][1] - 1.4, B[1][2] + 7), Vector3(B[1][0], B[1][1], B[1][2])]]:
		d.reparte(e[0], true); g.place_player_at(e[0] - Vector3.UP * 1.5, Vector3.FORWARD); cam.make_current(); cam.look_at_from_position(e[0], e[1])
		for k in 30: await get_tree().physics_frame
		cam.make_current()
		for k in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("user://su_%d.jpg" % i, 0.9); i += 1
	get_tree().quit()
