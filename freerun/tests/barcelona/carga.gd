extends Node
## Pantalla de carga de verdad (desde el menú) y tirones después: -- --lugar=rambla --movil [--directo] [--out=dir]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var lu := ""; var out := ""
	for q in a:
		if q.begins_with("--lugar="): lu = q.substr(8)
		if q.begins_with("--out="): out = q.substr(6)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 8: await get_tree().process_frame
	if "--movil" in a: Settings._mobile = 1; Settings.graphics_preset = 0
	var t0 := Time.get_ticks_msec(); var fases := {}
	if "--directo" in a: BcnRun.entrar(g, lu)
	else:
		var foto: Texture2D = load("res://assets/ui/thumbs/bcn_%s.jpg" % (lu if lu != "" else "gotic"))
		BcnCarga.entra(g, lu, "BARCELONA · " + (lu if lu != "" else "EL GÒTIC").to_upper(), foto)
		var c := BcnCarga.viva; var ant := 0.0; var foto_ok := false; var bien := true
		while is_instance_valid(c) and BcnCarga.viva == c:
			fases = c.fases; bien = bien and c.hecho >= ant; ant = c.hecho
			if OriginsRun.active and c.hecho < 1.0 and g.router.enabled: bien = false
			if out != "" and c.hecho > 0.6 and not foto_ok:
				foto_ok = true; c._visto = c.hecho; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/carga.png")
			await get_tree().process_frame
		print("CARGA avance sin retrocesos y mandos quietos ", bien, " · mandos al salir ", g.router.enabled, " · fases ms ", fases)
	print("CARGA total ms ", Time.get_ticks_msec() - t0)
	var r = OriginsRun.active
	print("CARGA escala ", snappedf(get_viewport().scaling_3d_scale, 0.01), " msaa ", get_viewport().msaa_3d, " guardados ", r.distrito._guardados.size(), " de ", r.distrito.sectores.size(), " memoria MB ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), " en pie ", g.player.is_on_floor())
	# paseo de 200 m por la ruta del barrio, con la cámara delante: cuánto duran los pasos malos
	if out == "":
		g.ui.visible = false; r.distrito.atleta = null; r.vida.set_process(false)
		var p0: Vector3 = r.cp[0]; var cam := Camera3D.new(); cam.far = 700; add_child(cam); cam.make_current()
		var T := []
		for i in 90:
			var pos: Vector3 = p0 + (r.cp[1] as Vector3) * i * 1.2 + Vector3(0, 2.2, 0); cam.look_at_from_position(pos, pos + Vector3(sin(i * 0.12), 0.1, cos(i * 0.12)) * 8.0)
			var t := Time.get_ticks_usec(); r.distrito.reparte(pos); r.distrito._acerca(pos); r.distrito.apura(1200)
			await RenderingServer.frame_post_draw; T.append((Time.get_ticks_usec() - t) / 1000.0)
		T.sort(); print("CARGA paseo ms: mediana ", int(T[45]), " · peores ", T.slice(-6).map(func(x): return int(x)))
	get_tree().quit()
