extends Node
## Vistas de un distrito cualquiera: -- --lugar=macba --out=dir [--solo=letras] [--movil]
var out := "user://"; var solo := ""; var lugar := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--solo="): solo = a.substr(7)
		if a.begins_with("--lugar="): lugar = a.substr(8)
	RenderingServer.render_loop_enabled = false
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	if "--movil" in OS.get_cmdline_user_args(): Settings._mobile = 1; Settings.graphics_preset = 0
	var r := BcnRun.entrar(g, lugar); g.ui.visible = false; g.player.visible = false; r.distrito.atleta = null
	var cam := Camera3D.new(); cam.far = 700; cam.fov = 65; add_child(cam); cam.make_current()
	var m: Dictionary = r.distrito.man; var s := {}
	for q in m.sitios: s[q.nombre] = Vector3(q.x, q.y, q.z)
	var c: Vector3 = s.get(m.get("hito", ""), s.values()[0]); var sa := Vector3(m.salida[0], m.salida[2], m.salida[1]); var di := Vector3(m.salida[3], 0, m.salida[4])
	var V := {"1_aerea": [c + Vector3(-110, 80, 110), c + Vector3(0, 0, 0)], "2_salida": [sa + Vector3(0, 1.7, 0) - di * 3.0, sa + di * 30.0 + Vector3(0, 6, 0)],
		"3_plaza": [sa + Vector3(0, 7, 0) - di * 16.0 + di.cross(Vector3.UP) * 14.0, sa + di * 14.0 + Vector3(0, 3, 0)], "4_hito": [sa + Vector3(0, 2.2, 0) + di.cross(Vector3.UP) * 22.0, c + Vector3(0, 9, 0)],
		"5_atras": [sa + Vector3(0, 1.7, 0) + di * 6.0, sa - di * 30.0 + Vector3(0, 5, 0)], "6_alto": [c + Vector3(70, 38, -60), c + Vector3(0, 4, 0)]}
	V["0_monumento"] = [sa + Vector3(0, 1.7, 0) - di * 4.0, sa + di * 40.0 + Vector3(0, 24, 0)]; V["a_cerca"] = [sa + Vector3(0, 9, 0) + di * 22.0 + di.cross(Vector3.UP) * 20.0, sa + di * 70.0 + Vector3(0, 14, 0)]
	if r.metro and not (m.metro as Array).is_empty():
		r.metro.set_physics_process(false); var tr: Array = r.metro.trenes.filter(func(q): return q.nombre == m.metro[0].nombre)
		for q in tr: q.s = q.para + 14.5; q.vel = 0.0; r.metro._pon(q)
		for i in 4: await get_tree().physics_frame
		var t: Dictionary = tr[0]; var b: Node3D = t.coches[1]; var af: Vector3 = r.metro._afuera(t, b.global_position); var ad: Vector3 = -b.global_transform.basis.z; var alt := 2.9 if t.bajo else 2.2
		V["7_anden"] = [b.global_position + af * 4.6 - ad * 19.0 + Vector3.UP * alt, b.global_position + af * 1.6 + ad * 6.0 + Vector3.UP * 2.0]
		V["8_dentro"] = [b.global_transform * Vector3(0.35, 2.75, 5.6), b.global_transform * Vector3(-0.2, 2.1, -6.0)]
		V["9_techo"] = [b.global_transform * Vector3(0.0, 5.9, 12.0), b.global_transform * Vector3(0.6, 3.4, -12.0)]
	for k in V:
		if solo != "" and not solo.contains(k.substr(0, 1)): continue
		r.distrito.reparte(V[k][0], true); cam.look_at_from_position(V[k][0], V[k][1])
		RenderingServer.render_loop_enabled = false      # con --fixed-fps 60: solo se dibujan los últimos fotogramas
		for i in 18: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/M" + k + ".png")
		print(k, " dibujos ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
