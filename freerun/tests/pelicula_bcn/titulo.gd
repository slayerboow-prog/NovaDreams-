extends Node
## El título del tráiler, con sus letras de siempre (TituloCine), fotograma a fotograma y con el fondo transparente,
## para ponerlo encima del último plano en el montaje.
##   godot --fixed-fps 60 --resolution 1920x1080 res://tests/pelicula_bcn/titulo.tscn -- --out=<carpeta> [--texto=...]
func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out := String(a.get("out", ""))
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().transparent_bg = true
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	var capa := CanvasLayer.new()
	add_child(capa)
	var caja := Control.new()
	caja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(caja)
	var t := TituloCine.new()
	caja.add_child(t)
	var tam := Vector2(get_viewport().get_visible_rect().size)
	caja.pivot_offset = tam * 0.5
	caja.scale = Vector2.ONE * float(a.get("escala", "1.7"))
	caja.position.y = tam.y * float(a.get("baja", "0.30"))
	await get_tree().process_frame
	t.muestra(String(a.get("arriba", "")), String(a.get("texto", "PROJECT FREERUN")), "", 9.0)
	var paso := 1 if String(a.get("fps", "30")) == "60" else 2       # --fps=60: un PNG por fotograma
	for k in int(float(a.get("dura", "6.0")) * 60.0):
		await get_tree().process_frame
		if k % paso == paso - 1:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/t_%04d.png" % [out, k / paso])
	get_tree().quit()
