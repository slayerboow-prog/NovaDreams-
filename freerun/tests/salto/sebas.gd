extends Node
## Sebas lleva su propio modelo (el de Sebastián, publicado con su permiso) sin el archivo privado de nadie, y el jugador sigue
## siendo el atleta de todos.   godot --headless --fixed-fps 60 res://tests/salto/sebas.tscn
var _ok := 0
var _n := 0

func check(que: String, bien: bool, nota := "") -> void:
	_n += 1
	if bien: _ok += 1
	print("[%s] Sebas: %s %s" % ["OK" if bien else "FAIL", que, "" if bien else "(%s)" % nota])

func _ready() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	check("su modelo va en el juego", Companero.listo(), HumanModel.SEBAS)
	for f: String in Companero.PIEZAS:
		if not ResourceLoader.exists(HumanModel.SEBAS.get_base_dir() + "/" + f):
			check("pieza " + f, false, "no está")
	check("su voz no va en el juego", not ResourceLoader.exists(HumanModel.SEBAS.get_base_dir() + "/grito.ogg"))
	var antes := HumanModel.modelo
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	var run := SaltoRun.entrar(game)
	for i in 30: await get_tree().physics_frame
	check("el compañero está en la misión", is_instance_valid(run.sebas) and run.sebas.rig != null and run.sebas.rig.human != null)
	var h: HumanModel = run.sebas.rig.human
	check("lleva el modelo de Sebastián con su ropa y sus gestos", h.mio and h.pro and h.dir == HumanModel.SEBAS.get_base_dir() + "/", "%s %s %s" % [h.mio, h.pro, h.dir])
	var sin := []
	for m: ShaderMaterial in [h.mat_piel, h.mat_pelo, h.mat_ojos, h.mat_pestanas]:
		if m == null or m.shader == null or not m.shader.resource_path.begins_with(h.dir): sin.append(m.shader.resource_path if m and m.shader else "nulo")
	check("piel, pelo, ojos y pestañas con sus sombreados", sin.is_empty(), str(sin))
	var jy: Joyas = run.sebas.rig.joyas
	check("lleva su collar y su pulsera", jy != null and jy.cadenas.size() == 2, str(jy.cadenas.size() if jy else -1))
	var cu: Vector3 = h.skeleton.global_transform * h.skeleton.get_bone_global_pose(h.skeleton.find_bone("neck_01")).origin
	var mu: Vector3 = h.skeleton.global_transform * h.skeleton.get_bone_global_pose(h.skeleton.find_bone("hand_r")).origin
	if jy and jy.cadenas.size() == 2:
		var dc: float = jy.cadenas[0].malla.global_position.distance_to(cu)
		var dp: float = jy.cadenas[1].malla.global_position.distance_to(mu)
		check("el collar va en su cuello y la pulsera en su muñeca", dc < 0.25 and dp < 0.2, "collar a %.2f m del cuello, pulsera a %.2f m de la mano" % [dc, dp])
	check("tiene cara que habla", is_instance_valid(run.sebas.mirada) and run.sebas.mirada.dir == h.dir)
	var j: HumanModel = game.rig.human
	check("el jugador sigue siendo el atleta de todos", not j.mio and HumanModel.modelo == antes and AtletaMirada.mio == j.mirada, "%s %s" % [j.mio, HumanModel.modelo])
	var sk: Skeleton3D = h.skeleton
	check("tiene los mismos huesos que el jugador", sk.get_bone_count() == j.skeleton.get_bone_count(), "%d %d" % [sk.get_bone_count(), j.skeleton.get_bone_count()])
	# copia los giros del jugador pero con sus propias medidas: ni el cuello estirado ni los hombros abiertos
	var mal := []
	for b: String in ["neck_01", "Head", "upperarm_l", "upperarm_r", "clavicle_l", "clavicle_r"]:
		var i := sk.find_bone(b)
		var suyo: Vector3 = sk.get_bone_rest(i).origin
		if h.pro and HumanModel.CUELLO.has(b): suyo -= suyo.normalized() * float(HumanModel.CUELLO[b])
		if sk.get_bone_pose_position(i).distance_to(suyo) > 0.001: mal.append("%s %.3f" % [b, sk.get_bone_pose_position(i).distance_to(suyo)])
	check("cuello y hombros con sus propias medidas", mal.is_empty(), str(mal))
	var quieto := 0
	for i in sk.get_bone_count():
		if sk.get_bone_pose_rotation(i).is_equal_approx(sk.get_bone_rest(i).basis.get_rotation_quaternion()): quieto += 1
	check("no está en la postura de reposo: sigue al jugador", quieto < sk.get_bone_count() / 2, "%d de %d huesos sin girar" % [quieto, sk.get_bone_count()])
	print("%d/%d pruebas superadas" % [_ok, _n])
	get_tree().quit(0 if _ok == _n else 1)
