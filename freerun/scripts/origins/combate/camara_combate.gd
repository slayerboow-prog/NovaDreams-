class_name CamaraCombate
extends Camera3D
## LA CÁMARA DEL COMBATE. Encuadra siempre a los dos: se coloca detrás y a un lado del jugador, se aleja cuando se
## separan, se sacude (poco) con los golpes fuertes y nunca se mete en una pared. El rumbo de la palanca sale de ella.
var _eje := Vector3.FORWARD
var _lado := 1.0
var _sacude := 0.0
var _hay := false

func coloca(a: Vector3, b: Vector3) -> void:
	_eje = _hacia(a, b, Vector3.FORWARD)
	# el lado con más sitio
	var esp := get_world_3d().direct_space_state
	var medio := a.lerp(b, 0.5) + Vector3.UP * 1.4
	var l := _eje.cross(Vector3.UP)
	var libre := [0.0, 0.0]
	for k in 2:
		var hasta := medio + l * (4.0 if k == 0 else -4.0)
		var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(medio, hasta, 1))
		libre[k] = 4.0 if r.is_empty() else medio.distance_to(r.position)
	_lado = 1.0 if libre[0] >= libre[1] else -1.0
	_hay = false
	sigue(a, b, 1.0)

func _hacia(a: Vector3, b: Vector3, si_no: Vector3) -> Vector3:
	var d := b - a
	d.y = 0.0
	return d.normalized() if d.length() > 0.25 else si_no

func sacude(f: float) -> void:
	_sacude = maxf(_sacude, f)
	_golpe_fov = maxf(_golpe_fov, f)

## LOS PLANOS DE CINE. Cortes de montaje encima del seguimiento normal, durante `dura` segundos reales:
##   presenta  rodea a los dos al empezar y acaba detrás del jugador
##   impacto   de lado y cerca, para el golpe fuerte
##   gira      la cámara da la vuelta alrededor de los dos mientras dura (la patada giratoria, el remate)
##   hombro    por encima del hombro del jugador, cuando el rival ataca
##   esquiva   abierto y bajo, de lado, para la finta
##   bajo      contrapicado desde detrás del rival
##   heroe     rodea al jugador de frente (la victoria)
var _toma := ""
var _toma_t := 0.0
var _toma_dura := 0.0
var _toma_ang := 0.0
var _rumbo := 0.0

var _ladeo := 0.0                        # el plano torcido (unos grados) de algunos planos de acción
var _ladeo_ya := 0.0
var _golpe_fov := 0.0                    # el tirón de la óptica en el impacto

func toma(cual: String, dura: float, eje: Variant = null) -> void:
	if eje != null:
		_eje = (eje as Vector3).normalized()
	_ladeo = (0.11 if (Time.get_ticks_msec() / 7) % 2 == 0 else -0.11) if cual in ["bajo_jugador", "esquiva_frente", "puno", "detras_rival", "vuelo", "vuelo_yo", "forcejeo"] else 0.0
	_toma = cual
	_toma_t = 0.0
	_toma_dura = dura
	_toma_ang = 0.0

func en_toma() -> bool:
	return _toma != ""

## `dt` real (sin la cámara lenta de los golpes)
func sigue(a: Vector3, b: Vector3, dt: float) -> void:
	var quiere := _hacia(a, b, _eje)
	_eje = _eje.slerp(quiere, clampf(dt * 3.0, 0.0, 1.0)).normalized() if _eje.dot(quiere) > -0.98 else quiere
	var dist := Vector2(b.x - a.x, b.z - a.z).length()
	var lado := _eje.cross(Vector3.UP) * _lado
	var medio := a.lerp(b, 0.5)
	var mira := a.lerp(b, 0.55) + Vector3.UP * 1.08
	var pos := medio - _eje * (1.75 + dist * 0.5) + lado * 1.95 + Vector3.UP * 1.62
	var quiero_fov := 50.0
	# el rumbo de la palanca sale siempre del plano de seguimiento, aunque haya un corte: el mando no se tuerce
	var f0 := mira - pos
	_rumbo = atan2(-f0.x, -f0.z)
	var corte := false
	if _toma != "":
		_toma_t += dt
		var u := clampf(_toma_t / maxf(_toma_dura, 0.01), 0.0, 1.0)
		corte = _toma_t <= dt * 1.5
		match _toma:
			"presenta":
				var ang := lerpf(2.2, 0.0, u * u * (3.0 - 2.0 * u)) * _lado
				var d := (pos - medio)
				d.y = 0.0
				pos = medio + d.rotated(Vector3.UP, ang) * lerpf(1.25, 1.0, u) + Vector3.UP * lerpf(1.2, 1.62, u)
				mira = b.lerp(mira, u) + Vector3.UP * (1.35 * (1.0 - u))
				quiero_fov = lerpf(40.0, 50.0, u)
			"impacto":
				pos = medio + lado * (2.05 - 0.3 * u) + Vector3.UP * 1.25
				mira = medio + Vector3.UP * 1.2
				quiero_fov = 40.0
			"gira":
				_toma_ang += dt * 2.6 * _lado
				var r := 2.7 + dist * 0.35
				pos = medio + (lado * cos(_toma_ang) - _eje * sin(_toma_ang)).normalized() * r + Vector3.UP * (1.05 + 0.35 * u)
				mira = medio + Vector3.UP * 1.15
				quiero_fov = 44.0
			"hombro":        # por encima del hombro del jugador: se ve venir el golpe
				pos = a - _eje * (1.45 - 0.25 * u) + lado * 0.72 + Vector3.UP * 1.62
				mira = b + Vector3.UP * 1.38
				quiero_fov = lerpf(44.0, 38.0, u)
			"esquiva":       # abierto y bajo, de lado: la finta entera
				pos = medio - _eje * 0.5 + lado * (3.3 - 0.3 * u) + Vector3.UP * 0.72
				mira = a + Vector3.UP * 0.98
				quiero_fov = 48.0
			"hombro_rival":  # por encima del hombro del rival: la cara del jugador cuando le viene el golpe
				pos = b + _eje * (1.35 - 0.2 * u) - lado * 0.7 + Vector3.UP * 1.66
				mira = a + Vector3.UP * 1.36
				quiero_fov = lerpf(42.0, 36.0, u)
			"bajo_jugador":  # a ras de suelo, junto al jugador: el rival se le viene encima
				pos = a - _eje * 1.15 - lado * 0.95 + Vector3.UP * (0.32 + 0.1 * u)
				mira = b + Vector3.UP * 1.45
				quiero_fov = 56.0
			"lateral":       # de lado, los dos de cuerpo entero, acercándose
				pos = medio + lado * (3.6 - 0.9 * u) + Vector3.UP * 1.05
				mira = medio + Vector3.UP * 1.05
				quiero_fov = 42.0
			"cenital":       # desde arriba
				pos = medio + Vector3.UP * (4.4 - 0.5 * u) + lado * 0.9 - _eje * 0.3
				mira = medio + Vector3.UP * 0.7
				quiero_fov = 50.0
			"esquiva_frente":  # delante del jugador, bajo: la finta viene hacia cámara
				pos = a + _eje * 0.4 + lado * (2.4 + 0.5 * u) + Vector3.UP * 0.55
				mira = a + Vector3.UP * 1.05 + _eje * 0.5
				quiero_fov = 50.0
			"detras_rival":  # desde detrás del rival: se ve llegar el golpe y cómo lo empuja
				pos = b + _eje * (2.3 + 0.4 * u) + lado * 0.85 + Vector3.UP * 1.15
				mira = a.lerp(b, 0.6) + Vector3.UP * 1.2
				quiero_fov = 44.0
			"puno":          # cerrado sobre el rival, de lado: el golpe en la cara
				pos = b - _eje * 0.25 + lado * (1.35 - 0.15 * u) + Vector3.UP * 1.5
				mira = b + Vector3.UP * 1.42
				quiero_fov = 34.0
			"lejos":         # abierto, de lado y alto: cuando se separan (la carga, lo que se lanza)
				pos = medio + lado * (5.0 - 0.6 * u) + Vector3.UP * 1.9
				mira = medio + Vector3.UP * 1.0
				quiero_fov = 48.0
			"vuelo":         # sigue al rival que sale despedido y cae
				pos = b - _eje * 1.2 + lado * 3.1 + Vector3.UP * 0.7
				mira = b + Vector3.UP * 0.55
				quiero_fov = 46.0
			"vuelo_yo":      # sigue al jugador cuando es él quien sale despedido
				pos = a + _eje * 1.2 + lado * 3.1 + Vector3.UP * 0.7
				mira = a + Vector3.UP * 0.55
				quiero_fov = 46.0
			"forcejeo":      # los dos empujándose, muy cerca, la cámara dando la vuelta despacio
				_toma_ang += dt * 0.7 * _lado
				pos = medio + (lado * cos(_toma_ang) - _eje * sin(_toma_ang)).normalized() * 1.9 + Vector3.UP * 1.35
				mira = medio + Vector3.UP * 1.3
				quiero_fov = 40.0
			"se_levanta":    # a ras de suelo, el rival incorporándose
				pos = b - _eje * 2.0 + lado * 1.1 + Vector3.UP * 0.35
				mira = b + Vector3.UP * (0.5 + 0.7 * u)
				quiero_fov = 50.0
			"bajo":
				pos = b + _eje * 1.35 + lado * 1.9 + Vector3.UP * 0.5
				mira = medio + Vector3.UP * 1.25
				quiero_fov = 52.0
			"heroe":
				var th := -0.6 + u * 1.3
				pos = a + (-_eje * cos(th) + lado * sin(th)) * -2.5 + Vector3.UP * 0.75
				mira = a + Vector3.UP * 1.25
				quiero_fov = 44.0
		if _toma_t >= _toma_dura:
			_toma = ""
			_hay = false                                 # al volver, corte limpio al plano de seguimiento
	var rr := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mira, pos, 1))
	if not rr.is_empty():
		pos = (rr.position as Vector3).lerp(mira, 0.14)
	if not _hay or corte or _toma != "":
		_hay = _toma == ""
		global_position = pos
	else:
		global_position = global_position.lerp(pos, 1.0 - exp(-dt * 6.0))
	_sacude = move_toward(_sacude, 0.0, dt * 3.4)
	var t := Time.get_ticks_msec() * 0.001
	var tiembla := Vector3(sin(t * 71.0), sin(t * 93.0 + 1.3), 0.0) * 0.045 * _sacude + Vector3(sin(t * 2.3) + sin(t * 5.1) * 0.5, sin(t * 3.1 + 0.7) + sin(t * 6.3) * 0.4, 0.0) * (0.012 if _toma != "" else 0.004)
	look_at_from_position(global_position, mira + tiembla, Vector3.UP)
	_ladeo_ya = (_ladeo if _toma != "" else 0.0) if corte else lerpf(_ladeo_ya, _ladeo if _toma != "" else 0.0, clampf(dt * 5.0, 0.0, 1.0))
	if absf(_ladeo_ya) > 0.001:
		rotate_object_local(Vector3(0, 0, 1), _ladeo_ya)
	_golpe_fov = move_toward(_golpe_fov, 0.0, dt * 4.5)
	fov = (lerpf(fov, quiero_fov, clampf(dt * 10.0, 0.0, 1.0)) if not corte else quiero_fov) - 5.0 * _golpe_fov * dt * 30.0 * 0.2

func lado_libre() -> Vector3:
	return -_eje.cross(Vector3.UP) * _lado          # el lado contrario al de la cámara

## El rumbo para la palanca: «adelante» es hacia donde mira el plano de seguimiento
func rumbo() -> float:
	return _rumbo
