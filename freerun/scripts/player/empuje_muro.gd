extends RefCounted
## SIDEFLIP CON EMPUJE: a esprint y con un muro delante, el mortal pasa rozando por encima; antes de cerrar la vuelta la mano que queda
## abajo se planta en la tapa y empuja, y el cuerpo sale disparado hacia delante. Al caer sigue corriendo a tope, con la estela del nitro.

const VEL := 1.12                        # salida: tanto por encima del esprint
const SUBE := 0.9                        # m/s hacia arriba con los que sale del brazo: el cuerpo cedía y se ve cómo la mano lo levanta
const CARGA := 0.07                      # s que el brazo cede antes, y otros tantos que se estira
const BAJO := 0.52                       # la raíz pasa tan por debajo de la tapa: hecho una bola, el hombro queda a un brazo de ella
const HUECO := 0.78                      # lo que se encoge por abajo el cuerpo para el choque mientras va hecho una bola
const BATIDA := 0.27                     # s de carrera que se van en flexionar y batir
const ANTES := 0.12                      # s que la mano tarda en buscar la tapa
const DESPUES := 0.08

var p: PlayerController
var activo := false
var hecho := false
var n := 0                               # cuántas veces ha salido disparado (lo lee Nitro)
var t := 0.0
var th := 0.6                            # s de vuelo hasta el empuje
var punto := Vector3.ZERO                # dónde se planta la mano
var dir := Vector3.FORWARD
var _v0 := Vector3.ZERO
var fin := 0.0                           # m desde el despegue hasta dejar atrás el muro
var desde := Vector3.ZERO
var cerca := -1                          # la pierna que queda del lado del muro: baja y pisa primero (1 derecha, -1 izquierda)
var pie := false                         # el empujón lo ha dado el pie (mortal adelante o webster desde el muro), no la mano
var sale := 7.0                          # m/s con los que sigue corriendo
const BRINCO := 2.3                      # m/s del saltito con el que se gira al frente
const PISA := 0.13                       # s entre que cae de perfil y el saltito: pisa un pie y luego el otro
var brinco_t := 0.0
var brinco := false
var perfil := Vector3.FORWARD
var _gira_t := 0.0
var corre_t := 0.0                       # recién caído: la carrera sigue a tope

func _init(pl: PlayerController) -> void:
	p = pl

## Mortal de frente que ha salido de un pie en el muro: solo se guarda cómo tiene que caer (un pie, el otro por delante, y a correr).
func desde_pie(q: Vector3, d: Vector3, carrera: float) -> void:
	pie = true
	activo = true
	hecho = true
	punto = q
	dir = d
	desde = p.global_position
	t = 0.0
	th = 0.0
	fin = 0.0
	cerca = -1                               # la que pateó arriba da la vuelta la primera y es la que pisa
	sale = minf(carrera * 1.3, p.t.sprint_speed * VEL)

## ¿Da la carrera para pasar así? Pone la trayectoria (altura justa y avance justo para llegar con la mano).
func prepara(info: Dictionary, d: Vector3, carrera: float, g: float) -> float:
	activo = false
	pie = false
	var h: float = float(info.top_y) - p.global_position.y
	if carrera < 3.6 or carrera >= p.t.sprint_speed * PlayerController.A_TOPE or h < 0.45 or h > 1.25 or float(info.depth) > 1.4: return 0.0
	var a := _vuelo(h, g)
	var vy: float = a[0]
	th = a[1]
	var x := float(info.dist) + _mano_en(float(info.depth))
	var v := (x + 0.12) / th
	if v > minf(carrera * 1.08, p.t.sprint_speed): return 0.0      # desde tan lejos no llega con la mano: mortal normal
	sale = minf(carrera * 1.35, p.t.sprint_speed * VEL)
	desde = p.global_position
	dir = d
	punto = desde + d * x
	punto.y = float(info.top_y)
	fin = float(info.dist) + float(info.depth) + PlayerController.CAPSULE_RADIUS + 0.05
	t = 0.0
	hecho = false
	activo = true
	p.velocity = d * maxf(v, 2.4) + Vector3.UP * vy
	return maxf(v, 2.4)

## Salto justo: sube lo necesario para pasar hecho una bola y la mano llega a la tapa nada más empezar a bajar.
## Devuelve [velocidad vertical, s hasta el empuje].
func _vuelo(h: float, g: float) -> Array:
	var yh := h - lerpf(0.42, BAJO, clampf((h - 0.7) / 0.3, 0.0, 1.0))      # con un muro bajo llega con menos vuelta dada: las piernas aún cuelgan
	var vy := maxf(PlayerController.MORTAL_VY, sqrt(2.0 * g * (yh + 0.06)))
	return [vy, (vy + sqrt(maxf(vy * vy - 2.0 * g * yh, 0.0))) / g]

func _mano_en(fondo: float) -> float:
	return clampf(fondo * 0.5, 0.08, 0.3)

## Pedido con el muro aún lejos: la carrera sigue y despega a la distancia a la que un atleta lo haría (a un paso largo del muro).
func aun_lejos(info: Dictionary, carrera: float, g: float) -> bool:
	var h: float = float(info.top_y) - p.global_position.y
	if carrera < 3.6 or carrera >= p.t.sprint_speed * PlayerController.A_TOPE or h < 0.45 or h > 1.25 or float(info.depth) > 1.4: return false
	var a := _vuelo(h, g)
	# (la flexión y el último paso aún avanzan lo suyo antes de despegar)
	return float(info.dist) + _mano_en(float(info.depth)) + 0.12 > carrera * 0.9 * float(a[1]) + carrera * BATIDA

func tick(dt: float) -> void:
	corre_t = maxf(corre_t - dt, 0.0)
	# Sideflip recién caído, aún de perfil: un pie, el otro, y un saltito corto en el que se gira al frente para seguir corriendo
	if brinco_t > 0.0:
		brinco_t -= dt
		if p.state != PlayerController.State.GROUND:
			brinco_t = 0.0
		else:
			p.velocity.x = dir.x * sale * 0.8
			p.velocity.z = dir.z * sale * 0.8
			p.land_impact = 0.0
			p.facing = perfil
			if brinco_t <= 0.0:
				p.velocity.y = BRINCO
				p.takeoff_y = p.global_position.y
				p.tricks.reset("run")
				p._set_state(PlayerController.State.AIR)
				p.air_kind = "run"
				_gira_t = 0.0
				brinco = true
		return
	if brinco:
		if p.state == PlayerController.State.AIR:
			_gira_t += dt
			p.facing = perfil.slerp(dir, smoothstep(0.0, 0.34, _gira_t)).normalized() if perfil.dot(dir) > -0.95 else dir
			return
		p.facing = dir
		brinco = false
		if p.state == PlayerController.State.GROUND: _corre()
		return
	if not activo: return
	t += dt
	var pasado := (p.global_position - desde).dot(dir)
	if p.state != PlayerController.State.AIR or not p.tricks.active and t > 0.15:
		_acaba()
		if hecho and p.state == PlayerController.State.GROUND and p.land_quality in ["perfect", "clean"]:
			if pie: _corre()
			else:
				brinco_t = PISA
				perfil = ObstacleSensor.flat(p.facing).normalized()
		return
	if pie: return
	p._cap_sube(HUECO if pasado < fin and t > 0.06 else 0.0)
	if t < th - CARGA:
		_v0 = p.velocity
		return
	if t > th + CARGA + 0.08: return
	# el brazo recoge la caída, se estira y lanza: primero hacia arriba y, al soltar, hacia delante
	p.velocity.y = lerpf(_v0.y, SUBE, smoothstep(th - CARGA, th + CARGA, t)) if t < th + CARGA else p.velocity.y
	var h := lerpf(ObstacleSensor.flat(_v0).length(), sale, smoothstep(th, th + CARGA + 0.08, t))
	p.velocity.x = dir.x * h
	p.velocity.z = dir.z * h
	p.flip_air_cap = maxf(sale, h)
	if t >= th: hecho = true

func _acaba() -> void:
	activo = false
	p._cap_sube(0.0)

func _corre() -> void:
	n += 1
	corre_t = 0.35
	p.zancada.pasa(cerca, 3.0)
	p.land_impact = 0.0                      # la recoge el primer paso, no una sentadilla
	p.momentum = 1.0
	p.velocity.x = dir.x * sale
	p.velocity.z = dir.z * sale

## 0..1: peso de la mano en la tapa
func mano() -> float:
	if not activo or pie: return 0.0
	return smoothstep(th - ANTES - 0.06, th - CARGA, t) * (1.0 - smoothstep(th + CARGA, th + CARGA + DESPUES, t))
