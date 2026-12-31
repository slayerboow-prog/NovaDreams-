class_name BcnEscalon
extends Node
## Bordillos, peldaños y resaltos bajos: se suben andando, sin pulsar nada. La cápsula del atleta es redonda por abajo y un canto de 13 cm ya le sale
## más empinado que el suelo que admite, así que lo tomaba por una pared. Va justo antes que él: si lo que tiene delante es bajo y arriba cabe, lo pone encima.

const ALTO := 0.31                     # m; desde aquí ya es un obstáculo de parkour (apoyo, salto)
const MINIMO := 0.025
var p: PlayerController
var subidos := 0

func monta(r: BcnRun) -> void:
	p = r.player
	process_physics_priority = p.process_physics_priority - 10

func _physics_process(dt: float) -> void:
	if not is_instance_valid(p) or p.state != PlayerController.State.GROUND or not p.is_on_floor():
		return
	var d := ObstacleSensor.flat(p.wish_dir())
	if d.length() < 0.15:
		return
	d = d.normalized()
	var t := p.global_transform
	var paso := d * (ObstacleSensor.flat(p.velocity).length() * dt + 0.05)
	var c := KinematicCollision3D.new()
	if not p.test_move(t, paso, c) or c.get_normal().y > 0.67:      # nada delante, o una rampa que ya sube sola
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
