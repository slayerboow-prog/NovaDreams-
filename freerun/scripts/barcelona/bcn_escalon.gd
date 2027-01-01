class_name BcnEscalon
extends Node
## Bordillos, peldaños y resaltos bajos: se suben andando, sin pulsar nada. La cápsula del atleta es redonda por abajo y un canto de 13 cm ya le sale
## más empinado que el suelo que admite, así que lo tomaba por una pared. Va justo antes que él: si lo que tiene delante es bajo y arriba cabe, lo pone encima.

const ALTO := 0.31                     # m; desde aquí ya es un obstáculo de parkour (apoyo, salto)
const MINIMO := 0.025
var p: PlayerController
var subidos := 0
var resbala := true                    # las pruebas lo apagan para comparar
var _hacia := Vector3.ZERO             # por dónde se cae del canto en el que ha quedado tumbado

func monta(r: BcnRun) -> void:
	p = r.player
	process_physics_priority = p.process_physics_priority - 10

func _physics_process(dt: float) -> void:
	if not is_instance_valid(p):
		return
	if p.state == PlayerController.State.CRASH and resbala:
		_del_canto(dt)
		return
	_hacia = Vector3.ZERO
	if p.state != PlayerController.State.GROUND or not p.is_on_floor():
		return
	var d := ObstacleSensor.flat(p.wish_dir())
	if d.length() < 0.15:
		return
	d = d.normalized()
	var t := p.global_transform
	var paso := d * (ObstacleSensor.flat(p.velocity).length() * dt + 0.05)
	var c := KinematicCollision3D.new()
	if not p.test_move(t, paso, c) or c.get_normal().y > 0.71:      # nada delante, o una rampa que ya sube sola (con margen: el atleta admite hasta 48°)
		return
	if p.test_move(t, Vector3.UP * ALTO):
		return
	var alto := t.translated(Vector3.UP * ALTO)
	var pisa := d * 0.34                                             # el pie entero tiene que caber arriba
	if p.test_move(alto, pisa):
		return
	if not p.test_move(alto.translated(pisa), Vector3.DOWN * ALTO, c) or c.get_normal().y < 0.75:
		return
	var h := ALTO - c.get_travel().length()
	if h < MINIMO:
		return
	p.global_position += Vector3.UP * (h + 0.004) + d * 0.08
	subidos += 1

## Tumbado encima de algo estrecho (el travesaño de una valla, una barra): de pie se guarda el equilibrio, tendido no. Se escurre hacia el lado con suelo
## más cerca en vez de quedarse flotando. En el borde de un tejado no actúa: ahí un lado sí sostiene.
func _del_canto(dt: float) -> void:
	if not p.is_on_floor():
		return
	if _hacia == Vector3.ZERO:
		var w := p.get_world_3d().direct_space_state
		var mejor := INF
		for i in 4:
			var u := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4.0)
			var a := _hondo(w, u)
			var b := _hondo(w, -u)
			if minf(a, b) > 0.45 and minf(a, b) < mejor:
				mejor = minf(a, b)
				_hacia = u if a <= b else -u
		if _hacia == Vector3.ZERO:
			return
	for i in p.get_slide_collision_count():      # si ya se está escurriendo por un lado, por ahí
		var nr := p.get_slide_collision(i).get_normal()
		if nr.y > 0.3 and nr.y < 0.97 and _hondo(p.get_world_3d().direct_space_state, ObstacleSensor.flat(nr).normalized()) > 0.45:
			_hacia = ObstacleSensor.flat(nr).normalized()
			break
	var paso := _hacia * 1.7 * dt
	if not p.test_move(p.global_transform, paso):
		p.global_position += paso
	elif not p.test_move(p.global_transform, Vector3.UP * 0.07) and not p.test_move(p.global_transform.translated(Vector3.UP * 0.07), paso * 3.0):      # enganchado en el propio canto: se libra por encima
		p.global_position += paso * 3.0 + Vector3.UP * 0.07
	else:
		_hacia = -_hacia                       # por ese lado hay algo: se prueba el otro

## Cuánto baja el suelo a 40 cm del cuerpo en esa dirección
func _hondo(w: PhysicsDirectSpaceState3D, u: Vector3) -> float:
	var a := p.global_position + u * 0.4 + Vector3.UP * 0.3
	var c := w.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * 4.0, 1, [p.get_rid()]))
	return a.y - 0.3 - (c.position as Vector3).y if not c.is_empty() else 4.0
