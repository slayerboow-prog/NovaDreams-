class_name Candado
extends RefCounted
## CANDADO de animaciones aprobadas. Cada movimiento de LISTA tiene guardada su postura, hueso a hueso, en tests/candado/<nombre>.json.
## La prueba lo repite y falla si algo lo ha movido: así, al tocar otra cosa, lo aprobado no cambia sin que nadie se entere.
## Solo se vuelve a grabar a propósito, cuando el usuario aprueba una versión nueva:  GRABA_CANDADO=nombre (o "todo")

const HUESOS := ["pelvis", "spine_02", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
const CADA := 3                       # un fotograma de cada tres
const MEDIA := 5.0                    # grados que puede cambiar de media un movimiento
const PEOR := 22.0                    # y una articulación suelta en un fotograma
## "desde": en los mortales no se mira el gesto de reposo con el que le pilla el salto (es al azar).
const LISTA := {
	"arrancada_y_carrera": {"dura": 130, "mueve": Vector2(0, 1)},
	"media_vuelta": {"dura": 170, "desde": 26, "mueve": Vector2(0, 1), "vuelve": 84},      # corre, se da la vuelta con la inercia y sale
	"giro_90_izq": {"dura": 140, "desde": 26, "mueve": Vector2(0, 1), "vuelve": 84, "hacia": Vector2(-1, 0)},
	"giro_90_der": {"dura": 140, "desde": 26, "mueve": Vector2(0, 1), "vuelve": 84, "hacia": Vector2(1, 0)},
	"mortal_atras": {"dura": 75, "desde": 6, "mortal": -2, "hace": "Backflip"},
	"mortal_adelante": {"dura": 75, "desde": 6, "mortal": 2, "hace": "Frontflip"},
	"mortal_lateral": {"dura": 75, "desde": 6, "mortal": 0},
	"mortal_tras_rondada_y_salida": {"dura": 120, "desde": 2, "rondada": "-2"},      # desde que despega: cae de espaldas, gira y sale corriendo
}
## La carrera que entra en la rondada, de frente y en diagonal: hasta que apoya las manos. Dura poco: se guarda cada fotograma.
const ENTRADAS := {
	"entrada_rondada": {"dura": 24, "cada": 1, "en": 74, "entra": Vector2(0, 1)},
	"entrada_rondada_diagonal": {"dura": 24, "cada": 1, "en": 59, "entra": Vector2(-1, 1)},
}
## Lo que suben los mortales después de una rondada, en centímetros: [qué mortal, tirabuzones, cuánto sube]
const ALTO_MARGEN := 4.0
const ALTOS := {
	"mortal simple": ["-2", 0.0, 54.0], "mortal con SALTO": ["s-2", 0.0, 63.0], "mortal con tirabuzón": ["-2", 1.0, 72.0],
	"mortal con 3 tirabuzones": ["-2", 3.0, 72.0], "cork": ["cork", 0.0, 72.0], "doble mortal": ["doble", 0.0, 99.0],
}

var t: Node
func _init(pruebas: Node) -> void:
	t = pruebas

func pasa() -> void:
	var graba := OS.get_environment("GRABA_CANDADO")
	var mandos := Settings.trick_controls
	Settings.trick_controls = 5
	var lista := LISTA.merged(ENTRADAS)
	for n: String in lista:
		var hoy: Array = await _mide(lista[n])
		var f := "res://tests/candado/%s.json" % n
		if graba == n or graba == "todo":
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_string(JSON.stringify(hoy))
			fa.close()
		var ant = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
		if ant == null:
			t.check("Candado: %s está guardado" % n, false, "falta " + f)
			continue
		var r := _compara(hoy, ant, lista[n])
		t.check("Candado: %s sigue como se aprobó (media %.1f°, peor %.0f° en %s)" % [n, r.media, r.peor, r.donde], r.media < MEDIA and r.peor < PEOR and hoy.size() == ant.size() and hoy.size() > int(lista[n].get("desde", 0)) + 5, "")
	for n: String in ALTOS:
		var a: Array = ALTOS[n]
		subida = 0.0
		await _mide({"dura": 45, "rondada": a[0], "gira": a[1]})
		t.check("Candado: tras la rondada, %s sube lo aprobado (%.0f cm, aprobado %.0f)" % [n, subida, a[2]], absf(subida - float(a[2])) <= ALTO_MARGEN, "")
	Settings.trick_controls = mandos

var subida := 0.0                      # cm que ha subido el último mortal medido tras la rondada

func _mide(c: Dictionary) -> Array:
	seed(7)
	var rig: BodyRig = t.game.rig
	# el balanceo de estar quieto decide con qué pierna arranca, y el azar del cuerpo elige entre dos formas de agarrarse
	# en el mortal: los dos empiezan siempre igual, o el resultado dependería de las pruebas de antes (o de la suerte)
	rig._nat_t = 0.0
	rig._peso = 0.0
	rig._peso_w = 0.0
	rig._quieto = 0.0
	rig.idle_t = 0.0
	rig._var_rng.seed = 7
	rig.fija_captura = 0
	t.player.zancada = Zancada.new(t.player)
	t.game.flow.reset()                # con el FLOW de otros trucos correría más deprisa
	if rig.gestos == null: await t.run(func(i, f): pass, 5)      # recién arrancado el juego aún no existen
	rig.gestos.rasca = -1.0            # ni se está rascando cuando salta
	rig.gestos._pronto = -1.0
	rig.gestos._espera = 60.0
	await t.place(Vector3(-35, 0.1, 45), Vector3.FORWARD)
	await t.run(func(i, f): pass, 40)
	var res := []
	# siempre desde el mismo punto del paso y con la misma pierna: si no, según lo que se hubiera ejecutado antes
	# arrancaba con la otra y la misma animación salía reflejada
	rig.phase = 0.0
	rig._nat_t = 0.0
	t.player.zancada.pierna = 1
	seed(7)                            # y el mismo azar desde aquí (los 60 fotogramas de espera lo gastan distinto según el estado)
	var gira := func() -> void:
		var sk: Skeleton3D = rig.human.skeleton
		var cara := Basis(Vector3.UP, atan2(-t.player.facing.x, -t.player.facing.z)).inverse()
		var fila := [snappedf((sk.global_transform * sk.get_bone_global_pose(0)).origin.y - t.player.global_position.y, 0.001)]
		for h: String in HUESOS:
			var q := (cara * (sk.global_basis * sk.get_bone_global_pose(sk.find_bone(h)).basis).orthonormalized()).get_rotation_quaternion()
			for v: float in [q.x, q.y, q.z, q.w]: fila.append(snappedf(v, 0.001))
		res.append(fila)
	t.moves.clear()
	if c.has("rondada"):
		await _tras_rondada(c, gira)
		rig.fija_captura = -1
		return res
	if c.has("entra"):
		await _entra_en_rondada(c, gira)
		rig.fija_captura = -1
		return res
	await t.run(func(i, f):
		if c.has("mueve"): i.move = c.mueve
		if c.has("vuelve"):
			i.sprint = true
			t.player.camera_yaw = 0.0
			if f >= int(c.vuelve): i.move = c.get("hacia", -i.move)
		if c.has("mortal"):
			i.jump_pressed = f == 2
			i.jump_held = f >= 2 and f < 12
			if f == 4: i.flip_press = int(c.mortal)
		if f % CADA == 0: gira.call(), int(c.dura))
	rig.fija_captura = -1
	if c.has("hace"): t.check("Candado: hace el movimiento (%s)" % c.hace, c.hace in t.moves, str(t.moves))
	return res

func _entra_en_rondada(c: Dictionary, gira: Callable) -> void:
	var p: PlayerController = t.player
	var st := {"va": -1, "pasa": ""}
	await t.run(func(i, f):
		p.camera_yaw = 0.0
		i.move = c.entra
		i.sprint = true
		if f == int(c.en): i.giro = {"id": "rondada", "side": 1}
		if st.va < 0 and p.state == p.State.SKILL and p.skill.get("id", "") == "roundoff": st.va = 0
		if st.va >= 0:
			if t.game.rig.human._une_pasa != "": st.pasa = t.game.rig.human._une_pasa
			gira.call()
			st.va += 1, 200,
		func(): return st.va >= int(c.dura))
	t.check("Candado: entra en la rondada dando un paso de carrera", st.pasa != "", str(st))

## Corre, hace la rondada, pide el mortal dentro de ella y sigue corriendo. Se guarda desde que despega el mortal.
func _tras_rondada(c: Dictionary, gira: Callable) -> void:
	var p: PlayerController = t.player
	var st := {"paso": 0, "va": -1, "y": 0.0, "top": 0.0, "fin": false}
	await t.run(func(i, f):
		p.camera_yaw = 0.0
		i.move = Vector2(0, 1)
		i.sprint = true
		if st.paso == 0 and f == 55:
			st.paso = 1
			i.giro = {"id": "rondada", "side": 1}
		elif st.paso == 1 and p.state == p.State.SKILL and float(p.skill.get("s", 0.0)) > 0.45:
			st.paso = 2
			match str(c.rondada):
				"cork": i.jump_pressed = true; i.cork_request = true
				"doble": i.jump_pressed = true; i.jump_held = true; i.flick = Vector2(0, -1); i.double_flip = true
				"s-2": i.jump_pressed = true; i.jump_held = true; i.flip_press = -2
				_: i.flip_press = int(c.rondada)
		elif st.paso == 2 and p.state == p.State.AIR:
			if st.va < 0: st.va = 0; st.y = p.global_position.y; st.top = st.y
			if not st.fin: st.top = maxf(st.top, p.global_position.y)
			if float(c.get("gira", 0.0)) > 0.0 and p.tricks.active and absf(p.tricks.total.twist) / TAU < float(c.gira) - 0.02: i.twist = 1.0
		elif st.va > 0: st.fin = true
		if st.va >= 0:
			if st.va % CADA == 0: gira.call()
			st.va += 1, 400,
		func(): return st.va >= int(c.dura))
	subida = (float(st.top) - float(st.y)) * 100.0

func _compara(a: Array, b: Array, c: Dictionary) -> Dictionary:
	var r := {"media": 0.0, "peor": 0.0, "donde": "-"}
	var n := 0
	var todos := []
	for k in range(int(c.get("desde", 0)), mini(a.size(), b.size())):
		for h in HUESOS.size():
			var o := 1 + h * 4
			var g := 999.0
			for j in range(maxi(k - 1, 0), mini(k + 2, b.size())):      # un fotograma antes o después no es otra animación
				var q := Quaternion(a[k][o], a[k][o + 1], a[k][o + 2], a[k][o + 3]).normalized()
				var p := Quaternion(b[j][o], b[j][o + 1], b[j][o + 2], b[j][o + 3]).normalized()
				g = minf(g, rad_to_deg(2.0 * acos(clampf(absf(q.dot(p)), 0.0, 1.0))))
			r.media += g
			n += 1
			todos.append([g, "%s, fotograma %d" % [HUESOS[h], k * int(c.get("cada", CADA))]])
	r.media /= maxi(n, 1)
	todos.sort_custom(func(x, y): return x[0] < y[0])
	if n > 0: r.peor = todos[int(n * 0.97)][0]; r.donde = todos[int(n * 0.97)][1]      # sin contar algún fotograma suelto de un despegue
	return r
