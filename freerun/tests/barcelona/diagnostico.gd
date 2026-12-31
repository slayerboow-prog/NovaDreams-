extends Node
## El diagnóstico recorre todas sus pruebas y lo deja todo como estaba.   -- --lugar=   [--foto=ruta]
var ok := 0
var n := 0

func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("DIAG [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func _estado(g, r) -> Dictionary:
	var vis := 0
	for m in r.root.find_children("*", "GeometryInstance3D", true, false):
		if m.visible: vis += 1
	var e: Environment = g.env.environment
	return {"ciudad": r.root.visible, "piezas": vis, "atleta": g.rig.visible, "rig": g.rig.process_mode, "jugador": g.player.process_mode,
		"interfaz": g.ui.visible, "sombras": g.sun.shadow_enabled, "msaa": get_viewport().msaa_3d, "nitidez": snappedf(get_viewport().scaling_3d_scale, 0.001),
		"resplandor": e.glow_enabled, "ajuste": e.adjustment_enabled, "tope": Engine.max_fps, "proceso": g.is_processing()}

func _ready() -> void:
	var lu := ""
	var foto := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--foto="): foto = a.substr(7)
	if foto != "":
		RenderingServer.render_loop_enabled = false      # aquí no hay gráfica: solo se dibuja la foto del final
	var g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	for k in 5: await get_tree().process_frame
	check("fuera de Barcelona no arranca", not BcnDiagnostico.lanza(g))
	var r := BcnRun.entrar(g, lu)
	for k in 240: await get_tree().physics_frame
	var a := _estado(g, r)
	var y0: float = g.player.global_position.y
	check("arranca", BcnDiagnostico.lanza(g))
	check("no se lanza dos veces", not BcnDiagnostico.lanza(g))
	var d := BcnDiagnostico.vivo
	while not d._fin: await get_tree().process_frame
	check("17 medidas", d.filas.size() == 17, str(d.filas.size()))
	if foto != "":
		RenderingServer.render_loop_enabled = true
		for k in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(foto)
	var b := _estado(g, r)
	for k in a: check("queda igual: " + k, a[k] == b[k], "%s → %s" % [a[k], b[k]])
	d.cierra()
	for k in 60: await get_tree().physics_frame
	check("el atleta sigue en el suelo", absf(g.player.global_position.y - y0) < 0.3, "%.2f → %.2f" % [y0, g.player.global_position.y])
	check("vuelven los mandos", g.router.enabled)
	print("DIAG %d/%d" % [ok, n])
	get_tree().quit(0 if ok == n else 1)
