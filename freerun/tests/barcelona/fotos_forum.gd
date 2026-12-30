extends Node
## Vistas del Fòrum: -- --out=dir [--solo=claves]
func _ready() -> void:
	var out := "/tmp"; var solo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--solo="): solo = a.substr(7)
		if a == "--noche": BcnDistrito.noche = true
	RenderingServer.render_loop_enabled = false       # requiere --fixed-fps
	var g: Node = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 10: await get_tree().process_frame
	print("¿está el mapa sin paquete? ", ResourceLoader.exists("res://assets/barcelona/s_f_f_base.glb"), " ", ResourceLoader.exists("res://assets/barcelona/forum/s_f_f_base.glb"))
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--pck="): print("paquete cargado: ", ProjectSettings.load_resource_pack(a_.substr(6), false), " · mapa dentro del juego antes de cargarlo: ", "ver línea anterior")
	if "--movil" in OS.get_cmdline_user_args(): Settings._mobile = 1; Settings.graphics_preset = 0      # se comporta como en un móvil en calidad Baja
	var r := BcnRun.entrar(g, "forum"); g.ui.visible = false; g.player.visible = false; r.distrito.atleta = null
	var cam := Camera3D.new(); cam.fov = 68; cam.far = 2000; add_child(cam)
	var m: Dictionary = r.distrito.man; var S := {}
	for q in m.sitios:
		if not S.has(q.nombre): S[q.nombre] = Vector3(q.x, q.y, q.z)
	var s := Vector3(m.salida[0], m.salida[2], m.salida[1]); var d := Vector3(m.salida[3], 0, m.salida[4]); var pe: Vector3 = S["Pèrgola fotovoltaica"]; var mu: Vector3 = S["Edifici Fòrum"]; var bo: Vector3 = S["Bosc de columnes"]; var po: Vector3 = S["Port Fòrum"]
	var V := {"1_aerea": [Vector3(-260, 130, 330), Vector3(120, 0, -20)], "2_salida": [s + Vector3.UP * 1.7, s + d * 40.0 + Vector3.UP * 3.0], "3_pergola": [pe + Vector3(-85, 6, 45), pe + Vector3(0, 16, 0)], "4_museo": [mu + Vector3(-95, 4, 62), mu + Vector3(0, 8, 0)], "5_bosc": [bo + Vector3(-6, 1.7, 4), bo + Vector3(20, 3.0, -8)], "6_port": [po + Vector3(-60, 24, 40), po + Vector3(30, 0, -20)], "7_rampas": [Vector3(pe.x - 130, 16, pe.z - 40), Vector3(pe.x + 40, -2, pe.z - 110)]}
	for q in m.parques:
		if not V.has("p_" + q[5]): V["p_" + q[5]] = [Vector3(q[0] - 13, q[1] + 5.5, q[2] + 13), Vector3(q[0], q[1] + 1.0, q[2])]
	if m.has("toboganes") and not m.toboganes.is_empty():
		var tq: Array = m.toboganes[0].p; var t0 := Vector3(tq[0][0], tq[0][1], tq[0][2]); var t9 := Vector3(tq[12][0], tq[12][1], tq[12][2]); var tm := Vector3(tq[tq.size() / 2][0], tq[tq.size() / 2][1], tq[tq.size() / 2][2])
		var fl: Array = m.toboganes[0].get("f", []); var P3 := func(k: int) -> Vector3: return Vector3(tq[clampi(k, 0, tq.size() - 1)][0], tq[clampi(k, 0, tq.size() - 1)][1], tq[clampi(k, 0, tq.size() - 1)][2])
		var js: int = fl.find(2.0); var tu: int = fl.find(1.0, 60)
		if js > 0: V["x_salto"] = [P3.call(js - 9) + Vector3.UP * 2.2, P3.call(js + 6) + Vector3.UP * 1.0]; V["y_salto"] = [P3.call(js + 4) + Vector3(14, 7, 10), P3.call(js + 3)]
		if tu > 0: V["z_tunel"] = [P3.call(tu - 2) + Vector3.UP * 1.6, P3.call(tu + 7) + Vector3.UP * 0.8]
		V["h_helice"] = [P3.call(30) + Vector3(0, 26, 0) + (P3.call(30) - P3.call(0)).normalized() * 70.0, P3.call(40) - Vector3.UP * 20.0]
		V["t_torre"] = [t0 + Vector3.UP * 2.6 - (t9 - t0).normalized() * 3.0, t9]; V["u_tobogan"] = [tm + Vector3(26, 9, 30), tm]; V["v_dentro"] = [tm + Vector3.UP * 1.5, Vector3(tq[tq.size() / 2 + 6][0], tq[tq.size() / 2 + 6][1] + 0.6, tq[tq.size() / 2 + 6][2])]
	if m.has("cisternas") and not m.cisternas.is_empty():
		var ci := Vector3(m.cisternas[0][0], m.cisternas[0][1], m.cisternas[0][2]); V["s_cisterna"] = [ci + Vector3(6.5, 2.0, 2.5), ci + Vector3(-2, 1.6, -1)]
		var pz: Array = m.pozos[m.pozos.size() / 2]; V["g_galeria"] = [Vector3(pz[0] + 1.6, pz[3] + 1.7, pz[2] + 0.4), Vector3(pz[0] - 6, pz[3] + 1.2, pz[2] - 5)]; V["w_boca"] = [Vector3(pz[0] + 5, pz[1] + 3.2, pz[2] + 5), Vector3(pz[0], pz[1], pz[2])]
	V["8_mar"] = [pe + Vector3(20, 34, 10), Vector3(pe.x + 260, -9, pe.z - 60)]
	var kk := {"escenario": "e", "contenedores": "c", "bloques": "b", "barras": "k"}
	for k: String in V:
		var c: String = kk[k.substr(2)] if k.begins_with("p_") else k.substr(0, 1)
		if solo != "" and not c in solo: continue
		RenderingServer.render_loop_enabled = false
		r.distrito.reparte(V[k][0], true); cam.look_at_from_position(V[k][0], V[k][1]); cam.make_current()
		for n in 3: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for n in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/F" + k + ".png")
		print(k, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print(r.distrito.tiempos.choque_ms.max()); get_tree().quit()
