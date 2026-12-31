extends Node
## Saltos al agua: el atleta corre y salta desde puntos altos de la roca hacia el mar. Tiene que entrar en el agua, quedarse a flote y poder volver a tierra; nunca acabar bajo el mapa.
## uso: res://tests/barcelona/saltos.tscn -- --lugar=salto [--n=24]
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var lu := "salto"; var n := 24
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.get_slice("=", 1)
		if a.begins_with("--n="): n = int(a.get_slice("=", 1))
	seed(7)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, lu); var d = r.distrito; var p = g.player; var man: Dictionary = d.man
	if not man.has("mar"): print("SALTOS ", lu, ": sin mar"); get_tree().quit(); return
	var niv := float(man.mar); var red: Array = man.mar_red; var im: Image = d._mar; var c: Array = []
	for y in range(3, im.get_height() - 3):
		for x in range(3, im.get_width() - 3):
			if im.get_pixel(x, y).r > 0.5: continue
			for k: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + k
				if im.get_pixelv(q).r > 0.5 and im.get_pixelv(q + k).r > 0.5 and im.get_pixelv(q + k * 2).r > 0.5: c.append([Vector3(red[0] + (x + 0.5) * red[2], 0, red[1] + (y + 0.5) * red[2]), Vector3(k.x, 0, k.y)]); break
	c.shuffle(); var hechos := 0; var bien := 0; var malos: Array = []; var alturas: Array = []; var salen := 0
	for q: Array in c:
		if hechos >= n: break
		var o: Vector3 = q[0]; var u: Vector3 = q[1]
		d.reparte(o, true); g.place_player_at(o + Vector3.UP * 60, u)
		for i in 6: await get_tree().physics_frame
		var mejor := {}; var y0 := -INF
		for t: float in [0.0, 1.0, 2.0, 3.0, 4.5]:      # el borde: el punto más alto a menos de 4,5 m del agua
			var h: Dictionary = p.sensor.ray(o - u * t + Vector3.UP * 60, o - u * t + Vector3.DOWN * 40)
			if not h.is_empty() and (h.position as Vector3).y > y0 + 0.4: y0 = h.position.y; mejor = {"p": h.position}
		if mejor.is_empty() or y0 - niv < 1.8 or y0 - niv > 14.0: continue
		var al: float = y0 - niv; var vuelo: float = 5.2 * (0.37 + sqrt(2.0 * (al + 0.66) / 9.8)); var libre := true      # hasta dónde llega el salto: ahí, y un metro antes y después, tiene que haber agua
		for t: float in [-1.0, 0.0, 1.0]:
			var w: Vector3 = mejor.p + u * (vuelo + t); var f: Dictionary = p.sensor.ray(Vector3(w.x, y0 + 6.0, w.z), Vector3(w.x, niv - 8.0, w.z))
			if not f.is_empty() and (f.position as Vector3).y > niv - 1.6: libre = false
		if not libre: continue
		hechos += 1
		var s: Vector3 = mejor.p + Vector3.UP * 0.05
		g.place_player_at(s, u); await get_tree().physics_frame
		p.velocity = u * 5.2 + Vector3.UP * 3.6; p._set_state(PlayerController.State.AIR)
		var nada := false; var bajo := 99.0
		for i in 300:
			await get_tree().physics_frame
			bajo = minf(bajo, p.global_position.y)
			if p.state == PlayerController.State.SWIM: nada = true
			if nada and i > 200: break
		var ok: bool = nada and bajo > niv - 4.6 and p.global_position.y > niv - 3.0
		alturas.append(snappedf(y0 - niv, 0.1))
		if ok: bien += 1
		else: malos.append([s.snapped(Vector3.ONE * 0.1), "alto", snappedf(y0 - niv, 0.1), "acaba", p.global_position.snapped(Vector3.ONE * 0.1), PlayerController.STATE_NAMES[p.state], "nado" if nada else "sin tocar agua"])
	alturas.sort()
	print("SALTOS ", lu, ": ", bien, " de ", hechos, " al agua; alturas ", alturas); for m in malos: print("SALTOS   mal ", m)
	get_tree().quit()
