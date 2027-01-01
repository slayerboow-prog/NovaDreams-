class_name Acrobata
extends RefCounted
## Hace trucos como los haría un jugador: con los mismos botones. Se le da una lista de actos y los va haciendo, uno tras
## otro, sobre el atleta (para las escenas de película y la presentación del juego).
##   var a := Acrobata.new(player); a.rumbo = Vector3.FORWARD; a.haz(["corre:1.2", "webster", "corre:0.6", "gainer"])
##   game.router.scripted = a.mando
## Actos: corre:s · anda:s · quieto:s · salta · webster · gainer · lateral · atras · adelante · doble_atras · doble_adelante
##        · cadena:roundoff,bhs,flip_back (o double_back, o full_back = plancha con tirabuzón) · cork · mariposa · rueda · macaco · rondada
const S := PlayerController.State
var pl: PlayerController
var rumbo := Vector3.FORWARD
var cola: Array = []
var hechos: Array = []                  # lo que ha ido clavando: "nombre:calidad"
var caidas := 0
var _acto := ""
var _t := 0.0
var _f := 0
var _st := {}

func _init(p: PlayerController) -> void:
	pl = p
	pl.landed.connect(func(r: Dictionary) -> void:
		var tr: Dictionary = r.get("trick", {})
		if not tr.is_empty():
			hechos.append(String(tr.get("name", "?")) + ":" + String(r.get("quality", ""))))
	pl.move_performed.connect(func(n: String, _q: float, _i: Dictionary) -> void: hechos.append(n))
	pl.bailed.connect(func(_r: String) -> void: caidas += 1)

func haz(lista: Array) -> void:
	cola.append_array(lista)

func libre() -> bool:
	return _acto == "" and cola.is_empty()

func _sig() -> void:
	_acto = ""
	_st = {}
	_t = 0.0
	_f = 0

func mando(i: InputIntent, _x: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = false
	i.jump_pressed = false
	i.jump_held = false
	pl.camera_yaw = 0.0
	if _acto == "":
		if cola.is_empty():
			return
		_acto = String(cola.pop_front())
		_t = 0.0
		_f = 0
		_st = {"aire": false, "giro": 0.0}
	_t += 1.0 / 60.0
	_f += 1
	var adelante := Vector2(rumbo.x, -rumbo.z).normalized()
	var que := _acto.get_slice(":", 0)
	var arg := _acto.get_slice(":", 1) if _acto.contains(":") else ""
	var en_aire: bool = pl.state == S.AIR
	if en_aire:
		_st.aire = true
	var posado: bool = bool(_st.aire) and pl.state in [S.GROUND, S.ROLL, S.CRASH]
	match que:
		"corre", "anda", "quieto":
			if que != "quieto":
				i.move = adelante * (1.0 if que == "corre" else 0.45)
				i.sprint = que == "corre"
			if _t >= float(arg):
				_sig()
		"salta":
			i.move = adelante
			i.sprint = true
			if _f == 1:
				i.jump_pressed = true
			i.jump_held = _f < 16
			if posado or _t > 3.0:
				_sig()
		"webster", "gainer", "lateral":
			# con carrera: SALTO y, ya en el aire, el gesto del mortal (adelante, atrás o a un lado)
			i.move = adelante
			i.sprint = true
			if _f == 1:
				i.jump_pressed = true
			i.jump_held = _f < 16
			if en_aire:
				_st["en_aire"] = int(_st.get("en_aire", 0)) + 1
			# el gesto, una sola vez (dos seguidos piden el doble), con el cuerpo ya en el aire
			if en_aire and not _st.has("pedido") and int(_st.en_aire) >= (3 if que == "webster" else 1):
				_st["pedido"] = true
				i.flick = Vector2(0, 1) if que == "webster" else (Vector2(0, -1) if que == "gainer" else Vector2(1, 0))
			if en_aire:
				i.tuck = true
			if posado or _t > 3.5:
				_sig()
		"atras", "adelante", "doble_atras", "doble_adelante":
			# parado: el botón del mortal; mantenido mientras gira
			var sec := -2 if que.ends_with("atras") else 2
			if _f == 1:
				i.flip_press = sec
			if que.begins_with("doble") and _f == 5:
				i.flip_press = sec
			var meta := TAU * (2.0 if que.begins_with("doble") else 1.0)
			if en_aire:
				_st.giro = maxf(float(_st.giro), absf(pl.tricks.total_pitch))
				i.flip_held = float(_st.giro) < meta - 0.9
				i.tuck = i.flip_held
			elif not bool(_st.aire):
				i.flip_held = true
				i.tuck = true
			if posado or _t > 4.0:
				_sig()
		"cadena":
			# en el suelo: cada botón se pulsa a mitad de la habilidad anterior y queda esperando a la recepción
			if not _st.has("q"):
				var ids := arg.split(",")
				i.skill_request = ids[0]
				_st["q"] = Array(ids).slice(1)
				_st["serie"] = -1
				_st["meta"] = TAU
				_st["doble"] = false
			else:
				var q: Array = _st.q
				if en_aire:
					_st.giro = maxf(float(_st.giro), absf(pl.tricks.total_pitch))
					i.flip_held = float(_st.giro) < float(_st.meta) - 0.9
					i.tuck = i.flip_held
					if int(_st.get("tirabuzon", 0)) > 0:         # el tirabuzón se pide ya en el aire
						_st["f_aire"] = int(_st.get("f_aire", 0)) + 1
						i.tuck = false
						if int(_st.f_aire) == 5:
							i.kick = true                        # el mismo toque de SALTO en el aire que da el jugador para el giro
							_st.tirabuzon = 0
				elif posado and q.is_empty():
					_sig()
					return
				elif not q.is_empty() and pl.state == S.SKILL and pl.skill_serial != int(_st.serie) and float(pl.skill.s) > 0.5:
					var nx := String(q.pop_front())
					_st.serie = pl.skill_serial
					if nx.begins_with("full_"):
						_st["tirabuzon"] = 1
					if nx.begins_with("flip_") or nx.begins_with("double_") or nx.begins_with("full_"):
						i.flip_press = -2 if nx.ends_with("back") else 2
						_st.meta = TAU * (2.0 if nx.begins_with("double") else 1.0)
						_st.doble = nx.begins_with("double")
						_st["doble_f"] = _f + 4
					else:
						i.skill_request = nx
					if q.is_empty():
						_st.aire = false                 # lo último acaba de pedirse: falta que vuele y caiga
				elif bool(_st.doble) and _f == int(_st.get("doble_f", -1)) and pl.state == S.SKILL:
					i.flip_press = -2
					_st.doble = false
				elif q.is_empty() and not bool(_st.aire) and pl.state == S.GROUND and _t > 2.6:
					_sig()                               # la cadena no tenía mortal final: acabó en el suelo
					return
			if _t > 7.0:
				_sig()
		"cork", "mariposa":
			i.move = adelante
			i.sprint = true
			i.stick_twist = true
			if _f == 1:
				if que == "cork":                        # CORK + SALTO con el gesto atrás
					i.cork_request = true
					i.jump_pressed = true
					i.flick = Vector2(0, -1)
				else:
					i.butterfly_request = true
			if posado or _t > 3.5:
				_sig()
		"rueda", "macaco", "rondada":
			if _f == 1:
				i.skill_request = {"rueda": "cartwheel", "macaco": "macaco", "rondada": "roundoff"}[que]
			if (_t > 0.4 and pl.state == S.GROUND) or _t > 3.0:
				_sig()
		_:
			_sig()
