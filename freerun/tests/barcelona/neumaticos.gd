extends Node
## Neumáticos del colegio y tobogán del dragón: el rebote tiene que subir más que un salto normal, y al dragón hay que poder subirse sin atravesarlo.
## uso: res://tests/barcelona/neumaticos.tscn -- --lugar=europa --en=x,z   |   --lugar=nac --dragon=x,z
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var ar := {}
	for a in OS.get_cmdline_user_args(): ar[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, ar.get("lugar", "europa")); var d = r.distrito; var p = g.player
	var q := String(ar.get("en", ar.get("dragon", "0,0"))).split(","); var o := Vector3(float(q[0]), 0, float(q[1]))
	d.reparte(o, true); g.place_player_at(o + Vector3.UP * 60, Vector3.FORWARD)
	for i in 120: await get_tree().physics_frame
	if ar.has("dragon"):
		var n := 0; var mx := -INF; var mi := INF
		for x in range(-7, 8):
			for z in range(-7, 8):
				var h: Dictionary = p.sensor.ray(o + Vector3(x * 0.8, 60, z * 0.8), o + Vector3(x * 0.8, -40, z * 0.8))
				if not h.is_empty(): mx = maxf(mx, h.position.y); mi = minf(mi, h.position.y); n += int(h.position.y > mi + 1.0)
		print("DRAGON alto de choque %.1f m · puntos pisables por encima de 1 m: %d" % [mx - mi, n]); get_tree().quit(); return
	var tol: Array = []
	for k in r.interactivo._tol if r.get("interactivo") else {}:
		for t: Array in r.interactivo._tol[k]:
			if Vector2(t[0] - o.x, t[1] - o.z).length() < 25.0 and float(t[3]) < 1.3: tol.append(t)
	var alt: Array = []
	for t: Array in tol.slice(0, 6):
		g.place_player_at(Vector3(t[0], float(t[2]) + 1.3, t[1]), Vector3.FORWARD); var base := float(t[2]); var top := -INF; var toca := false
		for i in 150:
			await get_tree().physics_frame
			if p.global_position.y < base + 0.35: toca = true
			if toca: top = maxf(top, p.global_position.y - base)
		alt.append(snappedf(top, 0.01))
	print("NEUMATICOS ", tol.size(), " cerca · altura del rebote dejándose caer desde 1,3 m: ", alt)
	get_tree().quit()
