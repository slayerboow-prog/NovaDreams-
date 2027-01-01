extends Node
## Lo verde y el paisaje de las Ruinas: que estén, que no tapen nada que haya que ver y que no estorben al correr.
##   godot --headless --fixed-fps 60 res://tests/muestra_ruinas/verde.tscn
var bien := 0
var mal := 0
func check(n: String, ok: bool, q := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + q)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var r := RuinasRun.entrar(game)
	for i in 10: await get_tree().physics_frame
	var ver: RuinasVerde = r.root.find_children("*", "RuinasVerde", true, false)[0] if r.root.find_children("*", "RuinasVerde", true, false).size() > 0 else null
	check("Hay hierba y helechos", ver != null and ver.find_children("*", "MultiMeshInstance3D", true, false).size() > 50)
	check("Nada de lo verde choca", ver.find_children("*", "CollisionObject3D", true, false).is_empty())
	var res: Resource = load("res://assets/ruinas/hierba.res")
	var pts: Array[Vector3] = []
	for k: String in ["hierba", "mata"]:
		var p: PackedFloat32Array = res.get_meta(k)
		for i in range(0, p.size(), 5): pts.append(Vector3(p[i], p[i + 1], p[i + 2]))
	# ni en los textos, ni en las piezas, ni donde se llega
	var clave: Array[Vector3] = []
	for n: Node in [r.pre, r.rel]:
		for q in n.find_children("*", "Node3D", true, false): clave.append((q as Node3D).global_position)
	for l: Array in RuinasExteriores.PUNTOS: clave.append(l[1])
	var tapa := clave.filter(func(c: Vector3) -> bool: return pts.any(func(p: Vector3) -> bool: return p.distance_squared_to(c) < 1.2))
	check("No tapa textos, piezas ni puntos de control", clave.size() > 40 and tapa.is_empty(), "%d sitios mirados, tapados %s" % [clave.size(), tapa])
	# el sol del paisaje y el de las sombras, el mismo: el Templo queda donde dice el mapa, al nordeste
	var m: ShaderMaterial = game.env.environment.sky.sky_material
	check("Alrededor está la isla, con el Templo al nordeste", (m.get_shader_parameter("frente") as Texture2D).get_width() >= 3000 and absf(float(m.get_shader_parameter("giro")) - MuestraRuinas.TEMPLO) < 0.001)
	print("bien, %d · mal, %d" % [bien, mal])
	get_tree().quit()
