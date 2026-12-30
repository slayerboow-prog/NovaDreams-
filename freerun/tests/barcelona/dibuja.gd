extends Node
## Tiempo de dibujar y foto, con y sin sombreadores a medida: -- --lugar=x --out=dir [--sin]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var lu := ""; var out := ""; var mov := "--movil" in a
	for q in a:
		if q.begins_with("--lugar="): lu = q.substr(8)
		if q.begins_with("--out="): out = q.substr(6)
	RenderingServer.render_loop_enabled = false
	BcnDistrito.a_medida = not "--sin" in a
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	if mov: Settings._mobile = 1; Settings.graphics_preset = 0
	for q in a: if q.begins_with("--calidad="): Settings.graphics_preset = int(q.substr(10))
	var r := BcnRun.entrar(g, lu); g.ui.visible = false; g.player.visible = false; r.distrito.atleta = null; 
	if not "--real" in a: get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = 0 if "--nomsaa" in a else get_viewport().msaa_3d; print("DIBUJA escala ", get_viewport().scaling_3d_scale, " msaa ", get_viewport().msaa_3d, " sombras ", g.sun.shadow_enabled, " sol fijo ", BcnDistrito.sol_fijo)
	r.vida.set_process(false)
	var cam := Camera3D.new(); cam.far = 700; cam.fov = 65; add_child(cam); cam.make_current()
	var m: Dictionary = r.distrito.man; var sa := Vector3(m.salida[0], m.salida[2], m.salida[1]); var di := Vector3(m.salida[3], 0, m.salida[4])
	var P: Array = m.ruta; var V := [[sa + Vector3(0, 1.8, 0) - di * 3.0, di]]
	if P.size() < 20: V.append([sa + di * 40.0 + Vector3(0, 2.2, 0), di]); V.append([sa + di * 25.0 + Vector3(0, 2.2, 0), di.cross(Vector3.UP)])
	else:
		for k in [0.3, 0.6]: var p0: Array = P[int(P.size() * k)]; var p1: Array = P[int(P.size() * k) + 6]; var d := Vector3(p1[0] - p0[0], 0, p1[-1] - p0[-1]).normalized(); V.append([Vector3(p0[0], sa.y + 2.2, p0[-1]), d])
	if "--ablacion" in a:
		var v: Array = V[2 if "--v2" in a else 0]; r.distrito.reparte(v[0], true); r.distrito._acerca(v[0]); cam.look_at_from_position(v[0], v[0] + v[1] * 10.0 + Vector3(0, 1.0, 0))
		for q in 6: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for q in 3: await RenderingServer.frame_post_draw
		var mis: Array = r.distrito.find_children("*", "MeshInstance3D", true, false); var mms: Array = r.distrito.find_children("*", "MultiMeshInstance3D", true, false)
		var con := func(f: Callable) -> Array: return (mis + mms).filter(f)
		var mats := func(mi) -> Array: return range(mi.mesh.get_surface_count()).map(func(k): var mm = mi.get_surface_override_material(k); return "" if mm == null or not (mm is ShaderMaterial) else BcnDistrito._mats.find_key(mm)) if mi is MeshInstance3D else []
		for q in 12: await RenderingServer.frame_post_draw
		var base: Array = await mide()
		print("ABLA todo: ", base)
		var env: Environment = g.env.environment; print("ABLA estado: sombras ", g.sun.shadow_enabled, " resplandor ", env.glow_enabled, " niebla ", env.fog_enabled, " tamaño ", get_viewport().size, " lod ", get_viewport().mesh_lod_threshold)
		var G := {}
		var gl := env.glow_enabled; G["resplandor"] = [func(): env.glow_enabled = false, func(): env.glow_enabled = gl]
		var pon := func(nom: String, L2: Array) -> void: var W: Array = L2.filter(func(q): return q.visible); G[nom] = [func(): for q in W: q.visible = false, func(): for q in W: q.visible = true]
		pon.call("mobiliario", mms); pon.call("mallas detalle", mis.filter(func(q): return "detalle" in q.name)); pon.call("mallas fino", mis.filter(func(q): return "fino" in q.name)); pon.call("mallas base", mis.filter(func(q): return "base" in q.name))
		pon.call("capas 2D", g.find_children("*", "CanvasLayer", true, false))
		if "--piezas" in a:
			G = {}
			for cap in ["base", "detalle", "fino"]:
				var DD := {}
				for q in mis:
					if cap in q.name:
						var kk: String = String(q.name).get_slice("_", 0); if not DD.has(kk): DD[kk] = []
						DD[kk].append(q)
				for kk in DD: pon.call("· malla " + cap + " " + kk, DD[kk])
			for nom in pz_nombres(r): pon.call("· " + nom, mms.filter(func(q): return q.multimesh.mesh == BcnDistrito._piezas.get(nom)))
		for k: String in G:
			G[k][0].call(); var z: Array = await mide(); G[k][1].call(); if base[2] - z[2] > 6000 or base[1] - z[1] > 5 or not k.begins_with("·"): print("ABLA sin ", k, ": ahorra ", snappedf(base[0] - z[0], 0.1), " ms · ", int(base[1] - z[1]), " órdenes · ", int((base[2] - z[2]) / 1000), "k tri")
		get_tree().quit(); return
	var L := []
	for i in V.size():
		if "--una" in a and i > 0: break
		r.distrito.reparte(V[i][0], true); r.distrito._acerca(V[i][0]); cam.look_at_from_position(V[i][0], V[i][0] + V[i][1] * 10.0 + Vector3(0, 1.0, 0))
		for q in 6: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for q in 3: await RenderingServer.frame_post_draw
		var t := Time.get_ticks_usec()
		for q in (1 if "--real" in a else 6): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image()
		L.append(snappedf((Time.get_ticks_usec() - t) / 6000.0, 0.1))
		get_viewport().get_texture().get_image().save_png(out + "/D%d%s.png" % [i, "s" if "--sin" in a else ""])
		RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	print("DIBUJA ", "sin" if "--sin" in a else "a medida", " ms por imagen ", L, " órdenes ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

func pz_nombres(_r) -> Array: return BcnDistrito._piezas.keys()
func mide() -> Array:
	await RenderingServer.frame_post_draw
	var m := 1e9
	for q in 4: var t := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image(); m = minf(m, (Time.get_ticks_usec() - t) / 1000.0)
	return [snappedf(m, 0.1), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
