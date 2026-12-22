extends Node
## Miniaturas de la biblioteca de FREERUN CREATOR a partir de los modelos reales del catálogo.
##   xvfb-run -a godot --rendering-driver opengl3 res://tools/creator_thumbs.tscn [-- pieza1 pieza2…]
## Volver a lanzarlo cuando cambie el aspecto de una pieza (después: godot --headless --import).

const PX := 256

func _ready() -> void:
	var only := OS.get_cmdline_user_args()
	var pv := CreatorPreview.new(Vector2i(PX * 2, PX * 2))
	add_child(pv)
	var n := 0
	for t: String in CreatorCatalog.ITEMS:
		if not only.is_empty() and not t in only:
			continue
		var m := CreatorMap.new_map("mini", "-")
		pv.show_piece(CreatorMap.make_obj(m, t, Vector3.ZERO))
		pv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		pv._frame()                       # los rótulos ya tienen su tamaño real
		for i in 2:
			await RenderingServer.frame_post_draw
		var img := pv.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.fix_alpha_edges()
		img.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path("res://assets/ui/creator/%s.png" % t))
		if img.get_used_rect().size.x < 20:
			push_error("miniatura vacía: %s %s" % [t, pv.cam.position])
		n += 1
	print("miniaturas: %d" % n)
	get_tree().quit()
