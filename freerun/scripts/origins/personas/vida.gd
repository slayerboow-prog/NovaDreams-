class_name VidaPersona
extends Node3D
## LO QUE HACE UN PERSONAJE CUANDO NADIE LE HABLA. Va de una tarea a otra andando, te oye llegar, se vuelve, se aparta si le corres encima
## y, si te acercas, se puede hablar con él. Lo que se le contesta queda guardado en la partida de las Ruinas.

const DIR := "res://scripts/origins/personas/charlas/"
const OYE := 8.0                            # a esta distancia levanta la cabeza
const HABLA := 3.2
const LEJOS := 45.0                         # más allá solo sigue con lo suyo, sin gestos finos

var run
var quien := ""
var p: Persona
var tareas := []                            # [sitio, hacia dónde mira, gesto, segundos]
var textos: GDScript                        # charlas/<quien>.gd: NOMBRE, GUION y toca(memoria, run)
var estado := "trabaja"
var _i := 0
var _t := 0.0
var _v := 0.0
var _sale := 0.0
var _visto := false
var _cerca := false
var charla: CharlaPersona

static func nueva(r, id: String, donde: Array) -> VidaPersona:
	var v := VidaPersona.new()
	v.run = r
	v.quien = id
	v.tareas = donde
	v.name = "Vida_" + id
	return v

func _ready() -> void:
	p = Persona.nueva(quien)
	p.position = tareas[0][0]
	p.rotation.y = atan2(tareas[0][1].x - tareas[0][0].x, tareas[0][1].z - tareas[0][0].z)
	add_child(p)
	if ResourceLoader.exists(DIR + quien + ".gd"): textos = load(DIR + quien + ".gd")
	p.haz(tareas[0][2], 0.1)
	_v = tareas[0][3]

func _exit_tree() -> void:
	if is_instance_valid(charla): charla.cierra()

func memoria() -> Dictionary:
	return (Artefactos.partida().get("personas", {}) as Dictionary).get(quien, {})

func recuerda(k: String, v: Variant) -> void:
	var t: Dictionary = (Artefactos.partida().get("personas", {}) as Dictionary).duplicate(true)
	var m: Dictionary = t.get(quien, {})
	m[k] = v
	t[quien] = m
	Artefactos._pon("personas", t)

func etiqueta() -> String:
	return "HABLAR" if _cerca and charla == null else ""

func habla() -> void:
	if textos == null or charla != null: return
	var k: String = textos.toca(memoria(), run)
	if k == "": return
	estado = "habla"
	p.haz("idle_listening", 0.5)
	charla = CharlaPersona.abre(run.game, p, textos.GUION, k, textos.NOMBRE)
	charla.contesta.connect(func(id: String, r: String) -> void: if r != "": recuerda(id, r))
	charla.acaba.connect(func() -> void:
		recuerda("oidas", (memoria().get("oidas", []) as Array) + [k])
		charla = null
		estado = "mira"
		_t = 0.0)

func _process(dt: float) -> void:
	if run == null or not is_instance_valid(run.game) or run.game.in_menu: return
	var pl: PlayerController = run.player
	var a: Vector3 = pl.global_position
	var s := p.sitio()
	var d := s.distance_to(a)
	p.vivo = d < LEJOS
	_t += dt
	_cerca = d < HABLA and estado in ["mira", "habla", "trabaja"] and pl.state == PlayerController.State.GROUND and textos != null and textos.toca(memoria(), run) != ""
	match estado:
		"trabaja":
			if d < OYE and not _visto: _oye(pl)
			elif _t > _v:
				_i = (_i + 1) % tareas.size()
				estado = "anda"
				p.mira(tareas[_i][0] + Vector3(0, 1.2, 0))
				p.siente("calma")
		"anda":
			if d < OYE and not _visto: _oye(pl)
			elif p.camina(tareas[_i][0], dt, tareas[_i][4]) < 0.35:
				estado = "llega"
				p.haz("idle_subtle", 0.4)
				_t = 0.0
		"llega":
			if p.encara(tareas[_i][1], dt) < 0.12 or _t > 2.5:
				estado = "trabaja"
				p.haz(tareas[_i][2], 0.6)
				p.mira(tareas[_i][1])
				_v = tareas[_i][3]
				_t = 0.0
		"mira":
			p.encara(a, dt, 1.9)
			if d > OYE * 1.25 or (_t > 7.0 and d > HABLA):
				estado = "trabaja"
				_t = _v                   # sigue con la tarea siguiente
				_sale = 12.0
				p.siente("calma")
		"habla":
			p.encara(a, dt, 2.2)
		"aparta":
			if p.act.acabada():
				estado = "mira"
				p.haz("idle_listening", 0.4)
				_t = 0.0
	if estado != "habla" and estado != "aparta" and d < 2.4 and pl.horizontal_velocity().length() > 4.5 and pl.horizontal_velocity().normalized().dot((s - a).normalized()) > 0.8:
		estado = "aparta"
		p.siente("miedo")
		p.haz("dodge_right_rm", 0.10, false)
	_sale = maxf(_sale - dt, 0.0)
	if _visto and d > OYE * 1.6 and _sale <= 0.0: _visto = false
	if _cerca and (pl.usa_buffer > 0.0 or pl.grab_buffer > 0.0) and charla == null:
		pl.usa_buffer = 0.0
		pl.grab_buffer = 0.0
		habla()

func _oye(pl: PlayerController) -> void:
	_visto = true
	estado = "mira"
	_t = 0.0
	p.mira(pl, 1.68)
	p.siente("alerta" if memoria().is_empty() or String(memoria().get("quien", "")) == "mentira" else "atenta")
	p.haz("idle_listening", 0.6)
