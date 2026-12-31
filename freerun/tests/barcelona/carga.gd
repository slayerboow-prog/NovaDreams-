extends Node
## Corre en línea recta por la calle y luego baja al subsuelo: qué hay cargado, qué se dibuja y si algún tramo se pisa sin su choque o sin su detalle
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var z := OS.get_cmdline_user_args()[0]; var r := BcnRun.entrar(g, z); var d := r.distrito; g.ui.visible = false
	var L: Array = d.man.limites; var a: Vector3 = d.salida()[0]
	for i in 240: await get_tree().physics_frame
	var total: int = d.sectores.size(); var maxi := 0; var sin_det := 0; var sin_cho := 0; var n := 0; var peor := 0.0
	var dir := Vector3(0.0, 0, 1.0); var q := a; var ida := 0.0
	d.atleta = Falso.new(); add_child(d.atleta); d.atleta.global_position = q
	while ida < 260.0:
		ida += 9.0 / 60.0; q += dir * 9.0 / 60.0
		if q.z > L[3] - 30.0: dir = Vector3(0, 0, -1)
		d.atleta.global_position = q; d.atleta.velocity = dir * 9.0
		var t := Time.get_ticks_usec(); await get_tree().physics_frame; peor = maxf(peor, (Time.get_ticks_usec() - t) / 1000.0)
		var k := Vector2i(floori(q.x / 64.0), floori(q.z / 64.0)); n += 1
		if d._son.has(k):
			sin_det += int(not d.detalle.has(k)); sin_cho += int(not d.cuerpos.has(k))
		maxi = maxi(maxi, d.detalle.size())
	print("CARGA ", z, " sectores ", total, " · con detalle a la vez (máx) ", maxi, " · pasos ", n, " sin detalle debajo ", sin_det, " sin choque debajo ", sin_cho, " · peor paso %.1f ms" % peor)
	var cam := Camera3D.new(); cam.far = 1500; add_child(cam); cam.make_current(); RenderingServer.render_loop_enabled = true
	var pz: Array = d._lee_pozo() if d.has_method("_lee_pozo") else d.man.pozos[0]
	for e in [["calle", a + Vector3.UP * 1.7, 0.5], ["subsuelo", Vector3(pz[0], pz[3] + 1.6, pz[2]), -7.0]]:
		d.reparte(e[1], true)
		for i in 20: await get_tree().physics_frame
		for pl in [0, 1]:
			d._huecos = PackedVector2Array([Vector2(1e6, 1e6)]) if pl else PackedVector2Array([Vector2(e[1].x, e[1].z)])
			d.plantas(e[1], e[2]); cam.look_at_from_position(e[1], e[1] + Vector3(0.3, 0, 1))
			for i in 4: await RenderingServer.frame_post_draw
			print("CARGA ", e[0], [" todo", " por plantas"][pl], " planta ", d.planta, " triangulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " llamadas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			get_viewport().get_texture().get_image().save_jpg("user://ca_%s%d.jpg" % [e[0], pl], 0.9)
	get_tree().quit()
class Falso extends CharacterBody3D:
	pass
