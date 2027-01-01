class_name Poderes
extends RefCounted
## Lo que dan los artefactos de los Ancestrales (Artefactos.aplica). Sin ninguno, el atleta se mueve exactamente igual que siempre.

const PLANEA_VY := 1.2                    # m/s a los que baja planeando

var p: PlayerController
var arranque := false                     # la salida explosiva desde parado: apagada, el suelo solo se rompe al cambiar de dirección (y así se puede saltar enseguida)
var estela := true                        # Nitro: rayas, estela y luz
var pisada := true                        # Nitro: el suelo se quiebra
var huella := 1.0                         # cuánto se abre
var brasa := 1.0                          # veces lo que dura la estela
var lanza := false                        # del cambio de sentido sale a toda velocidad
var empuje := 1.28                        # con cuánta fuerza
var trepa := 1.0
var salto := 1.0
var caida := false
var blanda := 0.55                        # parte del golpe fuerte que nota el cuerpo
var alas := false
var vuela := 2.6                          # s de planeo por vuelo
var planea := false
var abre := 0.0                           # 0..1 lo abiertas que están las alas
var evolucion := false                    # estado evolucionado (por diseñar): solo entonces el cambio de sentido enfoca la cara a cámara lenta
var golpes := 0                           # caídas de las que rompen el suelo (Nitro las dibuja)
var planeos := 0
var _lista := false
var _gasta := 0.0

func _init(j: PlayerController) -> void:
	p = j

func tick(dt: float) -> void:
	if p.state != PlayerController.State.AIR:
		planea = false
	abre = move_toward(abre, 1.0 if planea else 0.0, dt * (7.0 if planea else 4.0))

## Al despegar. Solo los saltos normales suben más: los mortales y los que van apuntados a un sitio quedan como son.
func despega(kind: String) -> void:
	_lista = false
	_gasta = 0.0
	if salto <= 1.0 or not kind in ["run", "stand", "long", "precision"] or p.jump_target != Vector3.INF or p.buoy_aimed or not p.rail_hop.is_empty() \
			or p.flick_timer > 0.0 or p.kick_timer > 0.0 or p.cork_buffer > 0.0 or p.mad_stage > 0 or p.butterfly_buffer > 0.0 or p.intent.rot.length() > 0.55:
		return
	p.velocity.y *= salto

## SALTO otra vez en el aire, y mantenido: planea.
func en_aire(vy: float, dt: float) -> float:
	planea = false
	if not alas:
		return vy
	var pide: bool = p.intent.jump_held or p.intent.salto_dedo
	if not pide:
		_lista = true
	if pide and _lista and vy < 0.0 and _gasta < vuela and not p.tricks.active and p.jump_target == Vector3.INF and p.rail_hop.is_empty():
		planea = true
		planeos += int(_gasta == 0.0)
		_gasta += dt
		return minf(move_toward(vy, -PLANEA_VY, 30.0 * dt), vy) if vy > -PLANEA_VY else move_toward(vy, -PLANEA_VY, 30.0 * dt)
	return vy

## Impacto que nota el cuerpo. Con el Peso de la Montaña lo recibe el suelo.
func impacto(v: float) -> float:
	if not caida or v < 6.5:
		return v
	golpes += 1
	return minf(v, p.t.hard_impact * blanda)
