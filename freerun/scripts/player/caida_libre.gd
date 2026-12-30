extends RefCounted
## CAÍDA LIBRE: cayendo desde muy alto el atleta se echa de pecho, brazos y piernas abiertos, como un paracaidista.
## Con el joystick se va hacia los lados (el cuerpo se ladea), se lanza de cabeza (adelante: cae más rápido) o intenta frenarse
## (atrás: se abre todo lo que puede y cae más despacio). En plena caída se hacen todos los mortales y tirabuzones que se quiera:
## cada uno que se completa cuenta (señal `truco_en_el_aire`) y, si no se pide otro, el cuerpo vuelve a la postura de pecho.
## Cerca del suelo sale solo un mortal y cae como un héroe: una rodilla y una mano en el suelo (skill «heroe»).
##   player.caida_libre = true     → de pecho ya, sin esperar
##   player.entrada_heroe()        → el mortal de entrada ahora mismo (p. ej. justo antes de un portal)

const DESDE_VY := 12.0                   # m/s bajando para echarse de pecho solo
const ALTO := 14.0                       # m de aire por debajo
const ESPERA := 0.5                      # s cayendo así
const HEROE_T := 0.78                    # s antes del suelo sale el mortal de entrada
const VEL := 22.0                        # m/s de pecho; frenándose y de cabeza:
const VEL_FRENO := 15.0
const VEL_CABEZA := 28.0
const ABIERTO := 0.72                     # cuánto de la postura de caída conserva en un tirabuzón sin mortal
const PLANEO := 7.5                      # m/s hacia los lados

var p: PlayerController
var w := 0.0                             # 0..1 cuánto va echado de pecho (también mientras da mortales)
var wp := 0.0                            # 0..1 brazos y piernas abiertos (0 mientras gira agrupado)
var activa := false
var heroe := false                       # va a caer como un héroe
var vino := false                        # en este vuelo ha ido en caída libre
var planea := true                       # el joystick lo lleva hacia los lados (apágalo si el nivel ya lo hace)
var freno := 0.0                         # 0..1 se abre para frenarse
var cabeza := 0.0                        # 0..1 se lanza de cabeza
var lado := 0.0                          # -1..1 hacia dónde se ladea
var trucos := 0                          # completados en este vuelo
var _t := 0.0
var _hecho := 0.0

func _init(pl: PlayerController) -> void:
	p = pl

func _alto() -> float:
	var gy: float = p.sensor.ground_below(p.global_position)
	return 999.0 if gy == -INF else p.global_position.y - gy

## Cada paso en el aire, antes de girar los trucos. Devuelve el tiempo de vuelo que ve el mortal.
func tick(dt: float, ttg: float) -> float:
	var alto := _alto()
	_t = _t + dt if p.velocity.y < -DESDE_VY and alto > ALTO else 0.0
	var quiere: bool = p.caida_libre or _t > ESPERA or (activa and alto > 6.0)
	activa = quiere and not heroe and p.rail_hop.is_empty() and not p.poderes.planea
	if activa:
		vino = true
	var tr := p.tricks
	var gira: bool = tr.active and tr.has_rotation()
	# los mortales se dan desde la postura de pecho y acaban en ella, mirando hacia la caída: el cuerpo no se pone de pie para girar
	w = move_toward(w, 1.0 if activa else 0.0, dt * ((14.0 if p.caida_libre else 2.6) if activa else 4.5))      # si se lanza al vacío, ya sale echado: no se queda de pie en el aire
	# para girar se hace una bola; según completa la última vuelta se va abriendo ya a la postura de caída: enlazan sin pose intermedia
	var abre := 1.0
	if gira:
		var ax := "pitch" if int(tr.dir.pitch) != 0 else ("roll" if int(tr.dir.roll) != 0 else "")
		if ax == "":
			abre = ABIERTO                    # solo tirabuzón: gira abierto
		else:
			var pedidas := maxf(float(tr.goal[ax]), 1.0)
			abre = smoothstep(pedidas - 0.40, pedidas - 0.05, absf(float(tr.total[ax])) / TAU)
	wp = move_toward(wp, abre if activa else 0.0, dt * (9.0 if gira and abre < wp else 5.0))
	if not activa:
		freno = move_toward(freno, 0.0, dt * 4.0)
		cabeza = move_toward(cabeza, 0.0, dt * 4.0)
		lado = move_toward(lado, 0.0, dt * 4.0)
		if vino and not heroe and p.velocity.y < 0.0 and alto < 900.0 and alto / maxf(-p.velocity.y, 1.0) < HEROE_T:
			entrada()
		return ttg
	# el joystick, visto desde la cámara: a los lados se ladea, adelante de cabeza, atrás se frena
	var m: Vector2 = p.intent.move
	var mv := 0.0 if gira else clampf(m.y, -1.0, 1.0)
	lado = move_toward(lado, 0.0 if m.length() < 0.15 else clampf(m.x, -1.0, 1.0), dt * 3.5)
	freno = move_toward(freno, clampf(-mv, 0.0, 1.0), dt * 3.0)
	cabeza = move_toward(cabeza, clampf(mv, 0.0, 1.0), dt * 3.0)
	var tope := lerpf(lerpf(VEL, VEL_FRENO, freno), VEL_CABEZA, cabeza)
	if p.velocity.y < -tope:
		p.velocity.y = move_toward(p.velocity.y, -tope, 26.0 * dt)
	if planea:
		var wd := p.wish_dir()
		var hv := p.horizontal_velocity().move_toward(wd * PLANEO * (1.0 - 0.5 * freno), 9.0 * dt)
		p.velocity.x = hv.x
		p.velocity.z = hv.z
	# truco terminado en pleno aire: cuenta y vuelve a la postura de pecho (salvo que ya se esté pidiendo otro)
	var quieto: bool = absf(float(tr.rate.pitch)) + absf(float(tr.rate.roll)) + absf(float(tr.rate.twist)) < 0.6
	if gira and tr.all_settled() and quieto and not p.intent.flip_held and absf(p.intent.twist) < 0.3 and tr.upright_error() < 0.45:
		_hecho += dt
		if _hecho > 0.1:
			var truco: Dictionary = tr.evaluate()
			p.facing = p.facing.rotated(Vector3.UP, tr.landing_yaw()).normalized()
			tr.reset("fall")
			p.mad_stage = 0
			p.mad_twisted = false
			p.pending_twists.clear()
			if not truco.is_empty():
				trucos += 1
				p._emit_move(truco.name, 1.0, truco)
				p.truco_en_el_aire.emit(String(truco.name), truco)
	else:
		_hecho = 0.0
	if alto < 900.0 and alto / maxf(-p.velocity.y, 1.0) < HEROE_T:
		entrada()
	return minf(ttg, 0.86)               # cada mortal gira a su ritmo de siempre, como si cayera de un salto

## El mortal de entrada: sale de la postura de pecho con una vuelta adelante y busca el suelo para caer como un héroe.
func entrada() -> void:
	if heroe or p.state != PlayerController.State.AIR:
		return
	heroe = true
	activa = false
	vino = true
	var tr := p.tricks
	if not (tr.active and tr.has_rotation() and not tr.all_settled()):
		tr.reset("fall")
		p.mad_stage = 0
		p._apply_jump_flick(Vector2(0, 1), false)

## Al tocar suelo: ¿cae como un héroe? (viniendo de caída libre nunca es una mala caída)
func aterriza() -> bool:
	var si := heroe or vino
	heroe = false
	vino = false
	activa = false
	trucos = 0
	_t = 0.0
	return si

func suelta() -> void:
	heroe = false
	vino = false
	activa = false
	w = 0.0
	wp = 0.0
	_t = 0.0
