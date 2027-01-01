extends Node3D
## Un personaje en las Ruinas, para mirarlo de cerca. -- --out=<dir> [--quien=nyra] [--gesto=idle_listening] [--v=cara,medio,entero] [--animo=atenta] [--t=2] [--video=N]
func _ready() -> void:
	var a := {"quien": "nyra", "gesto": "idle_listening", "v": "cara,tres,entero", "animo": "atenta", "t": "2"}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else ""
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	var m := MuestraRuinas.new()
	add_child(m)
	m.optimo = true
	m.dir = "res://assets/ruinas"
	if not a.has("solo"): m.build("res://assets/ruinas")
	m.ambiente(we.environment, sun)
	var p := Persona.nueva(a.quien)
	add_child(p)
	var sitio := Vector3.ZERO
	if a.has("sitio"):
		var x: PackedStringArray = (a.sitio as String).split(",")
		sitio = Vector3(float(x[0]), float(x[1]), float(x[2]))
	p.position = sitio
	p.rotation.y = float(a.get("giro", "0"))
	p.act.pon(a.gesto, p.global_position, p.global_basis.z, 0.01)
	p.siente(a.animo)
	if a.has("solo"):
		var s := MeshInstance3D.new()
		s.mesh = PlaneMesh.new()
		(s.mesh as PlaneMesh).size = Vector2(30, 30)
		add_child(s)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var V := {"cara": [Vector3(0.80, 1.90, 0.95), Vector3(0, 1.90, -0.02), 30.0], "frente": [Vector3(0, 1.88, 1.25), Vector3(0, 1.90, 0), 30.0], "perfil": [Vector3(-1.25, 1.92, 0.1), Vector3(0, 1.90, -0.03), 30.0],
		"tres": [Vector3(1.7, 1.6, 2.5), Vector3(0, 1.35, 0), 38.0], "entero": [Vector3(-1.7, 1.4, 3.7), Vector3(0, 1.08, 0), 38.0], "pies": [Vector3(-1.3, 0.7, 1.6), Vector3(0, 0.35, 0), 40.0], "detras": [Vector3(1.4, 1.6, -3.2), Vector3(0, 1.0, 0), 38.0]}
	var b := p.global_transform
	if a.has("mira"): p.mira(b * Vector3(float(a.mira), 1.6, 2.5))
	if a.has("habla"): p.habla(60.0)
	RenderingServer.render_loop_enabled = false      # mientras espera no dibuja (exige --fixed-fps)
	for i in int(float(a.t) * 60): await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for k: String in (a.v as String).split(","):
		cam.fov = V[k][2]
		cam.look_at_from_position(b * (V[k][0] as Vector3), b * (V[k][1] as Vector3))
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/p_%s.jpg" % [a.out, k], 0.94)
	get_tree().quit()
