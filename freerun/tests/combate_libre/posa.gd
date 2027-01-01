extends Node
## Fotos de la espada en la mano en momentos concretos de las tomas:  -- --out=carpeta --fotos=sword_regular_a:0.24:f,idle_sword:0.5:c
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("="); a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RenderingServer.render_loop_enabled = false
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	for i in 40: await get_tree().process_frame
	for c in game.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var h = game.rig.human
	if h.acto == null: h.acto = Actuacion.new()
	var es := EspadaMaterias.pon(game)
	es.saca(); es.fuera = 1.0
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 38
	var aqui: Vector3 = game.player.global_position
	var mira: Vector3 = game.player.facing
	var k := 0
	for f: String in String(a.get("fotos", "idle_sword:0.4:c")).split(","):
		var p := f.split(":")
		h.acto.pon(p[0], aqui, mira, 0.01, false)
		es.corta = true; es._pts.clear()
		es.aire_meta = 1.0 if p.size() > 3 and p[3] == "a" else 0.0
		while h.acto.t < float(p[1]) - 0.001: await get_tree().process_frame
		var der := mira.cross(Vector3.UP)
		var c := aqui + Vector3.UP * 1.0
		match p[2]:
			"f": cam.look_at_from_position(c + mira * 4.2 + der * 2.2 + Vector3.UP * 0.5, c)
			"b": cam.look_at_from_position(c - mira * 4.2 + der * 1.6 + Vector3.UP * 0.9, c)
			"l": cam.look_at_from_position(c + der * 4.6 + Vector3.UP * 0.3, c)
			"c": cam.look_at_from_position(es.mano + mira * 0.9 + der * 0.5 + Vector3.UP * 0.25, es.mano)
			"m": cam.look_at_from_position(es.mano + (es.mano - c).normalized() * 0.55 + Vector3.UP * 0.35 + der * 0.15, es.mano)
			"n": cam.look_at_from_position(es.mano + es._m.global_basis.z * 0.8 + Vector3.UP * 0.15, es.mano)
			"h": cam.look_at_from_position((es.mano + es.punta) * 0.5 + es._m.global_basis.z * 1.5 + es._m.global_basis.x * 0.5, (es.mano + es.punta) * 0.5, es._m.global_basis.x)
			"g": cam.look_at_from_position(es.mano + es._m.global_basis.z * 0.75 + es._m.global_basis.y * 0.15, es.mano + es._m.global_basis.y * 0.08, es._m.global_basis.x)
		RenderingServer.render_loop_enabled = true
		for q in 2:
			es._pts = es._pts.duplicate(true); await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/posa_%02d.jpg" % [a.get("out", "user://"), k], 0.92)
		RenderingServer.render_loop_enabled = false
		k += 1
	get_tree().quit()
