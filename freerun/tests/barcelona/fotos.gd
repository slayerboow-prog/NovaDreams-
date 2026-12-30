extends Node
## Vistas del distrito dentro del juego (cámara libre): -- --out=dir [--solo=n]
var out := "user://"
var solo := ""
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a == "--noche": BcnDistrito.noche = true
		if a.begins_with("--solo="): solo = a.substr(7)
	var g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	for i in 5: await get_tree().process_frame
	var t := Time.get_ticks_msec()
	print("¿está el mapa sin paquete? ", ResourceLoader.exists("res://assets/barcelona/s_f_f_base.glb"), " ", ResourceLoader.exists("res://assets/barcelona/forum/s_f_f_base.glb"))
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--pck="): print("paquete cargado: ", ProjectSettings.load_resource_pack(a_.substr(6), false), " · mapa dentro del juego antes de cargarlo: ", "ver línea anterior")
	if "--movil" in OS.get_cmdline_user_args(): Settings._mobile = 1; Settings.graphics_preset = 0      # se comporta como en un móvil en calidad Baja
	var r := BcnRun.entrar(g)
	print("entrar ms ", Time.get_ticks_msec() - t)
	g.ui.visible = false
	var cam := Camera3D.new()
	cam.far = 600; cam.fov = 65
	add_child(cam)
	var s := {}
	for q in r.distrito.man.sitios: s[q.nombre] = Vector3(q.x, q.y, q.z)
	var cat: Vector3 = s["Catedral de la Santa Creu i Santa Eulàlia"]
	var pb: Vector3 = s["Pont del Bisbe"]
	var ch: Array = r.distrito.man.cadenas[r.distrito.man.cadenas.size() / 2]
	var co := Vector3(ch[0], ch[1], ch[2]); var cd := Vector3(ch[3], 0, ch[4])
	var cv: Vector3 = s["Casa Vives"]
	var bar: Array = r.distrito.man.red.filter(func(q): return q[3] == "barra")
	bar.sort_custom(func(a, b): return Vector2(a[0] - cv.x, a[2] - cv.z).length() < Vector2(b[0] - cv.x, b[2] - cv.z).length())
	var b0 := Vector3(bar[0][0], bar[0][1], bar[0][2]); var bw := Vector3(bar[0][4], 0, bar[0][5]).cross(Vector3.UP)
	var V := {"1_aerea": [cat + Vector3(-120, 75, 125), cat + Vector3(-15, 5, 15)], "2_catedral": [cat + Vector3(70, 14, -115), cat + Vector3(8, 24, -20)],
		"3_bisbe": [pb + Vector3(1.0, 5.6, 17), pb + Vector3(0, 4.3, 0)], "4_azoteas": [co + cd * 1.0 + Vector3(0, 5.5, 0) + cd.cross(Vector3.UP) * 9.0, co + cd * 8.0 + Vector3(0, 1.2, 0)],
		"5_calle": [b0 - bw * 3.0 - Vector3(0, 0.9, 0), b0 - bw * 16.0 + Vector3(0, 1.2, 0)]}
	var ab: Array = r.distrito.man.abiertos[0]; var gr: Array = r.distrito.man.grua; var gp := Vector3(gr[0], gr[2], gr[1]); var gd := Vector3(gr[4], 0, gr[5])
	V["6_interior"] = [Vector3(ab[0], ab[1] + 3.2 + 1.7, ab[2]), Vector3(ab[0] + 5.0, ab[1] + 3.2 + 1.0, ab[2] + 5.0)]
	V["7_grua"] = [gp - gd * 7.0 + Vector3(0, 29.5, 0) + gd.cross(Vector3.UP) * 2.5, gp + gd * 40.0 + Vector3(0, 20, 0)]
	V["8_plaza"] = [gp - gd * 22.0 + Vector3(0, 1.8, 0), gp + Vector3(0, 6.0, 0)]
	V["2_catedral"] = [cat + Vector3(-34, 6.5, -98), cat + Vector3(6, 19, -35)]
	var ts: Array = r.distrito.man.tiendas.filter(func(z): return z[5] > 5.0 and Geometry2D.is_point_in_polygon(Vector2(z[0], z[1]), PackedVector2Array(r.distrito.man.contorno.map(func(c): return Vector2(c[0], c[1])))))
	var kk := 0
	for z in ts:
		var c := Vector3(z[0], 0, z[1]); var n := Vector3(z[2], 0, z[3]); var t2 := n.cross(Vector3.UP)
		r.distrito.reparte(c, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var sp: PhysicsDirectSpaceState3D = g.player.get_world_3d().direct_space_state
		var o := c + n * 5.5 + t2 * 6.0
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * 2.5, o - Vector3.UP * 14.0, 1))
		if h.is_empty(): continue
		o = h.position + Vector3.UP * 1.65
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, Vector3(c.x, o.y + 0.6, c.z) + n * 0.8, 1)).is_empty(): continue
		if kk == 0: V["a_tienda"] = [o, Vector3(c.x, o.y + 0.5, c.z) - t2 * 3.0]
		if kk == 9: V["b_tienda"] = [o, Vector3(c.x, o.y + 1.4, c.z) - t2 * 6.0]
		if kk == 16: V["c_ventanas"] = [o + Vector3.UP * 3.6, Vector3(c.x, o.y + 4.6, c.z) - t2 * 2.0]
		kk += 1
		if kk > 16 or not (solo.contains("a") or solo.contains("b") or solo.contains("c")): break
	var ob: Array = r.distrito.man.obras[1]; var pq: Array = r.distrito.man.parques[0]; var cu: Array = r.distrito.man.secretos.claustro
	V["e_obra"] = [Vector3(ob[0] - 19.0, ob[1] + 11.0, ob[2] - 15.0), Vector3(ob[0], ob[1] + 5.0, ob[2])]
	V["f_parque"] = [Vector3(pq[0] - pq[3] - 3.0, pq[1] + 5.0, pq[2] + pq[4] + 3.0), Vector3(pq[0] + 1.0, pq[1] + 0.6, pq[2])]
	if r.distrito.man.has("toboganes") and r.distrito.man.toboganes.size() > 0 and r.distrito.man.toboganes[0].has("entrada"):
		var td: Dictionary = r.distrito.man.toboganes[0]; var tp: Array = td.p; var en: Array = td.entrada; var e0 := Vector3(en[0], en[1], en[2])
		V["w_atajo"] = [e0 + Vector3(6.5, 2.6, 5.5), e0 + Vector3(0, 0.2, 0)]
		var pt := func(k: int) -> Vector3: return Vector3(tp[clampi(k, 0, tp.size() - 1)][0], tp[clampi(k, 0, tp.size() - 1)][1], tp[clampi(k, 0, tp.size() - 1)][2])
		var ks := -1; var kt := -1
		for o in td.obst:
			if o[1] == "salto" and ks < 0: ks = int(float(o[0]) / 2.0)
			if o[1] == "turbo" and kt < 0: kt = int(float(o[0]) / 2.0)
		if ks >= 0: V["x_atajo"] = [pt.call(ks - 5) + Vector3(0, 1.5, 0), pt.call(ks + 5) + Vector3(0, 0.9, 0)]
		if kt >= 0: V["y_atajo"] = [pt.call(kt - 4) + Vector3(0, 1.4, 0), pt.call(kt + 8) + Vector3(0, 0.8, 0)]
		var sa: Array = td.salida; V["z_atajo"] = [Vector3(sa[0] + 5.0, sa[1] + 2.4, sa[2] + 4.0), Vector3(sa[0], sa[1] + 0.3, sa[2])]
	if r.distrito.man.has("pozos") and r.distrito.man.pozos.size() > 2:
		var z0: Array = r.distrito.man.pozos[2]; var pz := Vector3(z0[0], z0[1], z0[2])
		V["p_boca"] = [pz + Vector3(5.5, 3.2, 5.0), pz + Vector3(0, -0.5, 0)]
		V["q_pozo"] = [pz + Vector3(0.9, 1.5, 0.9), Vector3(z0[0] - 0.2, z0[3], z0[2] - 0.2)]
		V["r_galeria"] = [Vector3(z0[0] - 0.8, z0[3] + 1.6, z0[2] + 0.6), Vector3(z0[0] - 6.0, z0[3] + 1.3, z0[2] + 0.2)]
		V["t_arriba"] = [Vector3(z0[0], z0[3] + 1.2, z0[2]), Vector3(z0[0] + 0.6, z0[1], z0[2] + 0.4)]
		V["u_lado"] = [Vector3(z0[0], z0[3] + 1.6, z0[2]), Vector3(z0[0] + 0.3, z0[3] + 3.6, z0[2] + 6.0)]
		V["v_lado"] = [Vector3(z0[0], z0[3] + 1.6, z0[2]), Vector3(z0[0] + 6.0, z0[3] + 3.6, z0[2] + 0.3)]
		if r.distrito.man.cisternas.size() > 0:
			var ci: Array = r.distrito.man.cisternas[0]
			V["s_cisterna"] = [Vector3(ci[0] + 6.5, ci[1] + 2.2, ci[2] + 3.0), Vector3(ci[0], ci[1] + 1.4, ci[2])]
	V["g_claustro"] = [Vector3(cu[0] + 7.5, cu[2] + 2.4, cu[1] + 5.5), Vector3(cu[0], cu[2] + 0.8, cu[1])]
	for k in r.distrito.sectores:
		for e in range(r.distrito._lee(k).piezas.get("taxi", [PackedFloat32Array()])[0].size() / 8).map(func(i): return Array(r.distrito._lee(k).piezas["taxi"][0].slice(i * 8, i * 8 + 8))):
			V["h_coches"] = [Vector3(e[0], e[1] + 1.7, e[2]) + Basis(Vector3.UP, e[3]) * Vector3(-3.4, 0.2, 5.0), Vector3(e[0], e[1] + 0.7, e[2])]
		for e in range(r.distrito._lee(k).piezas.get("drac", [PackedFloat32Array()])[0].size() / 8).map(func(i): return Array(r.distrito._lee(k).piezas["drac"][0].slice(i * 8, i * 8 + 8))):
			if e[4] > 1.0: V["i_drac"] = [Vector3(e[0], e[1] + 1.8, e[2]) + Basis(Vector3.UP, e[3]) * Vector3(4.2, 0, 5.5), Vector3(e[0], e[1] + 0.8, e[2])]
	V["2_catedral"] = [Vector3(43, 0, -45) + Vector3(-4, -1.6, -46), Vector3(43, 17, -45)]
	V["d_horizonte"] = [cat + Vector3(-60, 34, 40), cat + Vector3(-60, 34, 40) + (Vector3(sin(deg_to_rad(330)) , 0.02, -cos(deg_to_rad(330)))).rotated(Vector3.UP, deg_to_rad(-float(r.distrito.man.giro_grados))) * 50.0]
	r.distrito.atleta = null
	g.player.visible = false
	for k in V:
		if solo != "" and not k.substr(0, 1) in solo: continue
		RenderingServer.render_loop_enabled = false       # requiere --fixed-fps
		r.distrito.reparte(V[k][0], true)
		cam.look_at_from_position(V[k][0], V[k][1])
		cam.make_current()
		for i in 3: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + ("n_" if BcnDistrito.noche else "") + k + ".png")
		print(k, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	print(r.distrito.tiempos)
	get_tree().quit()
