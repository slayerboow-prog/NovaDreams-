extends Node
## Fotos de las pantallas del menú (--out=carpeta)
func _ready() -> void:
	var out := ""; var cu := "main,modes,train,origins,challenges,comp,gen"
	RenderingServer.render_loop_enabled = false      # se dibujan solo los últimos fotogramas de cada foto (con --fixed-fps 60)
	for a in OS.get_cmdline_user_args(): 
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--p="): cu = a.substr(4)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 30: await get_tree().process_frame
	g.ui.show_main_menu(true); var m = g.find_children("*", "KitMenu", true, false)[0]
	for s in cu.split(","):
		match s:
			"ajustes": g.ui.open_settings()
			"tienda": g.ui.shop_panel.open()
			"logros": g.ui.achievements_panel.open()
			"pausa": g.ui.show_main_menu(false); g.ui.show_pause(true)
			"mapa": g.ui.show_pause(false); g.ui.open_map()
			"juego": g.ui.show_main_menu(false); g.ui.show_hud(true)
			"m1", "m2", "m3", "m4": m._go("modes"); m.hub.show_page(int(s.substr(1)), false)
			_: m._go(s)
		for i in 40: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/L_%s.png" % s); RenderingServer.render_loop_enabled = false
		if s in ["tienda", "logros"]: g.ui.shop_panel.hide(); g.ui.achievements_panel.hide()
	get_tree().quit()
