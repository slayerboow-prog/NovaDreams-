extends Node
## Dos vueltas por toda la zona en modo móvil: en la segunda la memoria no puede crecer (en un teléfono, una fuga acaba cerrando la página). Necesita ventana.
## uso: res://tests/barcelona/memoria.tscn -- --lugar=eix
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; Settings._mobile = 1; Settings.graphics_preset = 0
	var z := "eix"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): z = a.get_slice("=", 1)
	var fin := []; var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	print("MEM ", z, " menu ", _m()); var r := BcnRun.entrar(g, z); var d = r.distrito
	for i in 120: await get_tree().physics_frame
	print("MEM ", z, " entra ", _m()); var L: Array = d.man.limites; var c := Camera3D.new(); add_child(c); c.make_current()
	for k in 2:
		for q: Vector2 in [Vector2(-.7, -.7), Vector2(.7, -.7), Vector2(.7, .7), Vector2(-.7, .7), Vector2(0, 0)]:
			var e := Vector3(L[2] * q.x, 20, L[3] * q.y); d.reparte(e, true); g.place_player_at(e, Vector3.FORWARD)
			for i in 150: await get_tree().physics_frame
			c.look_at_from_position(e, e + Vector3(1, -.2, .3)); RenderingServer.render_loop_enabled = true
			for i in 3: await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			print("MEM ", z, " ", q, " ", _m(), " bloques ", (d.bloques.listos.size() if d.bloques else -1))
		fin.append(_n())
	print("MEMORIA %s crece %d MB en la segunda vuelta · %s" % [z, fin[1] - fin[0], "BIEN" if fin[1] - fin[0] <= 6 else "MAL"]); get_tree().quit()
func _n() -> int: return (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) + OS.get_static_memory_usage()) / 1048576
func _m() -> String: return "tex %d mallas %d MB · memoria %d MB · objetos %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.OBJECT_COUNT)]
