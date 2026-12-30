extends Node
## El menú de Entrenamiento de verdad: cinco tarjetas de Barcelona, y pulsar cada una monta su barrio
func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.substr(6)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 30: await get_tree().process_frame
	g.ui.show_main_menu(true); var m = g.ui.main_menu if "main_menu" in g.ui else null
	if m == null: m = g.find_children("*", "KitMenu", true, false)[0]
	m._go("train")
	for i in 30: await get_tree().process_frame
	print("MENU tarjetas ", m.cards.size(), " de ", KitMenu.TRAIN.size(), " · páginas ", m._pages() if m.has_method("_pages") else "?")
	if out != "":
		for pg in 2:
			m.page = pg; m._build_cards(); if m.has_method("_layout"): m._layout()
			for i in 25: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "/menu%d.png" % pg)
	else:
		for w in KitMenu.TRAIN:
			m._world_cb(w).call()
			await get_tree().process_frame
			while is_instance_valid(BcnCarga.viva): await get_tree().process_frame      # la pantalla de carga
			for i in 40: await get_tree().physics_frame
			var r = OriginsRun.active
			print("MENU ", String(w[1]).replace("\n", " · "), " → ", BcnDistrito.lugar, " · en pie ", g.player.is_on_floor(), " · trenes ", r.metro.trenes.size() if r and r.metro else 0)
	get_tree().quit()
