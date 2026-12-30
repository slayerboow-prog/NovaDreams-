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

## `dt` real (sin la cámara lenta de los golpes)
func sigue(a: Vector3, b: Vector3, dt: float) -> void:
	var quiere := _hacia(a, b, _eje)
	_eje = _eje.slerp(quiere, clampf(dt * 3.0, 0.0, 1.0)).normalized() if _eje.dot(quiere) > -0.98 else quiere
	var dist := Vector2(b.x - a.x, b.z - a.z).length()
	var lado := _eje.cross(Vector3.UP) * _lado
	var medio := a.lerp(b, 0.5)
	var mira := a.lerp(b, 0.55) + Vector3.UP * 1.08
	var pos := medio - _eje * (1.75 + dist * 0.5) + lado * 1.95 + Vector3.UP * 1.62
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mira, pos, 1))
	if not r.is_empty():
		pos = (r.position as Vector3).lerp(mira, 0.14)
	if not _hay:
		_hay = true
		global_position = pos
	else:
		global_position = global_position.lerp(pos, 1.0 - exp(-dt * 6.0))
	_sacude = move_toward(_sacude, 0.0, dt * 3.4)
	var t := Time.get_ticks_msec() * 0.001
	var tiembla := Vector3(sin(t * 71.0), sin(t * 93.0 + 1.3), 0.0) * 0.045 * _sacude
	look_at_from_position(global_position, mira + tiembla, Vector3.UP)
	fov = lerpf(50.0, 47.0, _sacude)

## El rumbo para la palanca: «adelante» es hacia donde mira la cámara
func lado_libre() -> Vector3:
	return -_eje.cross(Vector3.UP) * _lado          # el lado contrario al de la cámara

func rumbo() -> float:
	var f := -global_transform.basis.z
	return atan2(-f.x, -f.z)
