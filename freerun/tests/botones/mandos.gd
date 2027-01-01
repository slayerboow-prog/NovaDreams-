extends Node
## Foto de los mandos táctiles reales en la pantalla de un iPhone y dónde está cada zona (para elegir el sitio del botón de atacar)
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var out := "user://m"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	RenderingServer.render_loop_enabled = false
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 30: await get_tree().process_frame
	var tc: Control = null
	for n: Node in game.find_children("*", "Control", true, false):
		if n.get_script() != null and String(n.get_script().resource_path).ends_with("touch_controls.gd"): tc = n
	for c in game.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = c.is_ancestor_of(tc)
	var q: Node = tc
	while q != null and q != game:
		if q.get_parent() != null:
			for h: Node in q.get_parent().get_children():
				if h != q and h is CanvasItem: (h as CanvasItem).visible = false; h.process_mode = Node.PROCESS_MODE_DISABLED
		if q is CanvasItem: (q as CanvasItem).visible = true
		q = q.get_parent()
	tc.visible = true; tc.modulate.a = 1.0
	print("PANTALLA ", tc.size, " modo ", Settings.trick_controls, " escala ", tc._s())
	var r: Dictionary = tc.hit_radii()
	var z: Dictionary = tc.zones()
	z["joy"] = tc._joy_idle()
	for k: String in z: print("ZONA ", k, " ", (z[k] as Vector2).snappedf(1.0), " r ", snappedf(float(r.get(k, r.get("flip_0", 50.0))), 1.0))
	RenderingServer.render_loop_enabled = true
	for i in 6:
		q = tc
		while q != null and q != game:
			if q is CanvasItem: (q as CanvasItem).visible = true
			for h: Node in q.get_parent().get_children():
				if h != q and h is CanvasItem: (h as CanvasItem).visible = false
			q = q.get_parent()
		tc.queue_redraw()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/mandos.png")
	get_tree().quit()
