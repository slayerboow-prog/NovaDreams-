extends Node
## ACTUACIÓN: el catálogo entero carga, las tomas de dos casan, y un personaje real actúa, encadena y vuelve a su
## postura sin saltos.   godot --headless --fixed-fps 60 res://tests/actuacion/actua.tscn
var _ok := 0
var _n := 0

func check(que: String, bien: bool, nota := "") -> void:
	_n += 1
	if bien: _ok += 1
	print("[%s] Actuación: %s %s" % ["OK" if bien else "FAIL", que, "" if bien else "(%s)" % nota])

func _pelvis(h: HumanModel) -> Vector3:
	var sk := h.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin

func _frente(h: HumanModel) -> Vector3:
	var sk := h.skeleton
	var izq := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("thigh_l")).origin - sk.global_transform * sk.get_bone_global_pose(sk.find_bone("thigh_r")).origin
	izq.y = 0.0
	return izq.normalized().cross(Vector3.UP)

func _ready() -> void:
	var mal := []
	var sin_pareja := []
	for id: String in Actuacion.catalogo():
		var c := ClipCuerpo.carga(Actuacion.DIR + id)
		if c == null or c.dur < 0.05 or c.huesos.size() != 22: mal.append(id)
		var p := Actuacion.pareja(id)
		if p != "":
			var d := ClipCuerpo.carga(Actuacion.DIR + p)
			if d == null or c == null or absf(d.dur - c.dur) > 0.11 or Actuacion.pareja(p) != id or c.ini_izq == Vector2.ZERO: sin_pareja.append(id)
	check("los %d clips del catálogo cargan" % Actuacion.catalogo().size(), mal.is_empty() and Actuacion.catalogo().size() >= 280, str(mal))
	check("las tomas de dos actores casan (misma duración, colocación grabada)", sin_pareja.is_empty(), str(sin_pareja))
	check("hay de todas las clases", Actuacion.categorias().size() >= 9, str(Actuacion.categorias()))
	var cp := Actuacion.coloca_pareja("consuela", "consolado", Vector3.ZERO, Vector3.RIGHT)
	var sep := (cp[0] as Vector3).length()
	check("el otro actor de una toma doble queda cerca, donde se grabó", sep > 0.3 and sep < 3.0, str(sep))
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	for i in 60: await get_tree().physics_frame
	var h: HumanModel = game.rig.human
	var a := Actuacion.new()
	h.acto = a
	var sitio: Vector3 = game.player.global_position + Vector3(0, 0, 0)
	var reposo := _pelvis(h)
	check("empieza a actuar", a.pon("saluda", sitio, Vector3.RIGHT) and a.activa())
	for i in 45: await get_tree().process_frame
	check("a los 0,7 s manda la captura", a.w > 0.99, str(a.w))
	var manda := h.skeleton.global_transform * h.skeleton.get_bone_global_pose(h.skeleton.find_bone("hand_r")).origin
	check("levanta la mano para saludar", manda.y - sitio.y > 1.2, str(manda.y - sitio.y))
	check("mira hacia donde se le pidió", _frente(h).dot(Vector3.RIGHT) > 0.8, str(_frente(h)))
	# encadena otro: sin tirón (la cadera no salta de un cuadro al siguiente)
	var antes := _pelvis(h)
	var salto := 0.0
	a.pon("agacha")
	for i in 120:
		await get_tree().process_frame
		var p := _pelvis(h)
		salto = maxf(salto, p.distance_to(antes))
		antes = p
	check("encadena otra captura sin tirones", salto < 0.06, "%.3f m en un cuadro" % salto)
	check("se agacha de verdad", _pelvis(h).y - sitio.y < 0.75, str(_pelvis(h).y - sitio.y))
	# una que anda y gira: el sitio y el rumbo que dice son los que tiene
	a.pon("sorpresa", sitio, Vector3.RIGHT, 0.01)
	while not a.acabada(): await get_tree().process_frame
	await get_tree().process_frame
	var pie := _pelvis(h)
	pie.y = sitio.y
	check("sabe dónde acaba (para encadenar o mover al personaje)", pie.distance_to(a.sitio_ahora()) < 0.35 and a.sitio_ahora().distance_to(sitio) > 1.0, "%s frente a %s" % [pie, a.sitio_ahora()])
	check("sabe hacia dónde acaba mirando", _frente(h).dot(a.rumbo_ahora()) > 0.8, "%s frente a %s" % [_frente(h), a.rumbo_ahora()])
	# una que se repite no se acaba y sigue en su sitio
	a.pon("habla_explica", sitio, Vector3.RIGHT, 0.2)
	var dur := a.dura()
	var t := 0.0
	salto = 0.0
	antes = Vector3.INF
	while t < dur + 2.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		var p := _pelvis(h)
		if antes != Vector3.INF and t > 0.5: salto = maxf(salto, p.distance_to(antes))
		antes = p
	check("las que se repiten siguen sin corte al volver a empezar", a.activa() and not a.acabada() and salto < 0.06, "%.3f" % salto)
	a.para(0.3)
	for i in 40: await get_tree().process_frame
	check("al parar vuelve a su postura", not a.activa() and _pelvis(h).distance_to(reposo) < 0.25, str(_pelvis(h).distance_to(reposo)))
	print("%d/%d pruebas superadas" % [_ok, _n])
	get_tree().quit(0 if _ok == _n else 1)
