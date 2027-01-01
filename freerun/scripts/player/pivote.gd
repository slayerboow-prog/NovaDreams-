class_name Pivote
extends RefCounted
## PIVOTAJE TRAS EL ESPRINT: cambio brusco de dirección corriendo deprisa. No es otro controlador ni otro estado: mientras
## dura, decide la velocidad y la orientación dentro del estado de suelo, y deja planificado dónde pisa cada pie para que
## la pose (PivotePose) los clave en el mundo. El plan sale de la velocidad de entrada y del ángulo pedido, así que un
## recorte de 90° y una media vuelta no se mueven igual, ni a la izquierda igual que a la derecha.
##
##   0 ─ frenada (pie de dentro) ─ apoyo (pie de fuera) ─ tb: ya no queda velocidad vieja ─ dur: primer paso nuevo

const VEL_MIN := 4.9            # por debajo se gira andando o trotando, sin pivotar
const ANG_MIN := 1.13           # ~65°: los ajustes de rumbo siguen siendo una curva
const DESVIO := 0.35            # m: si algo lo aparta del plan, se suelta y manda la carrera normal

var j: PlayerController
var activo := false
var t := 0.0
var dur := 0.0
var tb := 0.0                   # instante en que se acaba la velocidad de entrada
var ts := 0.0                   # instante en que empieza a empujar hacia el rumbo nuevo
var v0 := 0.0
var ve := 0.0
var d0 := Vector3.FORWARD
var d1 := Vector3.FORWARD
var ang := 0.0                  # + izquierda, − derecha
var k := 0.0                    # 0 recorte de 90° · 1 media vuelta
var lado := 1.0                 # + gira a la izquierda (el pie de fuera es el derecho)
var origen := Vector3.ZERO
var n := 0                      # cuántos lleva (la pose sabe que empieza otro)
var fin_n := 0                  # el último que terminó entero
var espera := 0.0
var solape := 0.1               # s con los dos pies en el suelo antes de salir
var uno := false                # recorte de un solo paso (el pie de fuera ya venía delante)
## DERRAPE: en los cambios de sentido el cuerpo da medio giro mientras resbala agachado, con una mano rozando el suelo, se queda
## cargado mirando ya al rumbo nuevo y sale disparado como de unos tacos.
const ANG_DERRAPE := 1.80       # ~103°: por debajo es un recorte de pie, sin mano
var derrape := false
## LA INERCIA MANDA: al clavar apenas pierde velocidad; el medio giro lo da mientras el cuerpo sigue yéndose hacia donde iba, y el final
## lo resbala ya de cara a la salida, de espaldas a la marcha.
const INERCIA := 2.0            # 1 = frena por igual todo el rato · más = aguanta la velocidad y la pierde al final
const GIRA_EN := 0.60           # parte de la frenada en la que completa el giro
var hondo := 1.0                # 0 derrape de pie · 1 cadera a ras de suelo y mano apoyada (según el ángulo y la velocidad)
## DASH: el empujón lo lanza unos tres metros a ras de suelo y cae ya corriendo, sin escalón de velocidad
const DASH := 3.0               # m desde que empuja hasta que pisa
const DASH_T := 0.45
const DASH_SUBE := 0.34         # parte del dash en la que ya lleva la velocidad de carrera; encima va el golpe
var golpe := 0.0                # m/s de más a mitad del dash
var arco := 0.0                 # m/s hacia dentro: el cuerpo no se para en seco, describe la curva
var tarda := 0.0                # s de más: el pie de dentro venía arriba y necesita tiempo para bajar sin pegar un latigazo
var clavado := {}               # el pie que ya pisaba al empezar: {"dentro"|"fuera": dónde}. No se levanta para volver a pisar
var pies := {}                  # "dentro"/"fuera": [[t_apoya, t_suelta, punto, rumbo], ...]

func _init(jug: PlayerController) -> void:
	j = jug

func suelta() -> void:
	if activo:
		activo = false
		espera = 0.12

## EL PULGAR TARDA: para dar media vuelta el joystick cruza el centro en una o dos décimas. Mientras viaja deprisa la carrera sigue como
## iba (antes frenaba, o tomaba por bueno un ángulo de paso, y el derrape no llegaba a saltar); se decide cuando llega.
const VIAJE := 3.5              # radios del joystick por segundo
const VIAJE_MAX := 0.22         # s que se le espera
var _w_ant := Vector3.ZERO
var _viaje := 0.0
func viaja(wish: Vector3, hv: Vector3, dt: float) -> bool:
	var v := (wish - _w_ant).length() / maxf(dt, 0.001)
	_w_ant = wish
	if v < VIAJE:
		_viaje = 0.0
		return false
	if activo or hv.length() < VEL_MIN or _viaje >= VIAJE_MAX: return false
	var a := hv.angle_to(wish) if wish.length() > 0.05 else PI
	if wish.length() > 0.95 and a > ANG_DERRAPE: return false      # ya ha llegado
	if wish.length() > 0.8 and a < 0.5: return false
	_viaje += dt
	return true

## ¿El joystick pide un pivotaje? (se mira cada paso de física desde el suelo)
func intenta(wish: Vector3, hv: Vector3, corriendo: bool) -> void:
	if activo or espera > 0.0 or hv.length() < VEL_MIN or wish.length() < 0.6:
		return
	var a := hv.signed_angle_to(wish, Vector3.UP)
	if absf(a) < ANG_MIN or (not corriendo and absf(a) < ANG_DERRAPE):
		return
	activo = true
	n += 1
	t = 0.0
	v0 = minf(hv.length(), 9.0)
	d0 = hv.normalized()
	uno = false
	clavado = {}
	tarda = 0.0
	_apunta(wish.normalized(), a)

func _apunta(hacia: Vector3, a: float) -> void:
	d1 = hacia
	ang = a
	lado = signf(a)
	origen = j.global_position
	_tiempos()
	_planta()

func _tiempos() -> void:
	derrape = absf(ang) > ANG_DERRAPE and v0 > VEL_MIN
	if derrape:
		k = 1.0
		hondo = smoothstep(1.75, 2.45, absf(ang)) * smoothstep(4.4, 5.8, v0)
		tb = v0 / lerpf(10.6, 8.5, hondo)      # resbala más rato: el giro se hace con calma, no de un latigazo
		ts = tb * lerpf(0.80, 0.96, hondo)
		dur = ts + lerpf(0.42, DASH_T, hondo)
		ve = v0 * (j.poderes.empuje if j.poderes.lanza else 0.96)      # Talón del Trueno: sale más rápido de lo que venía; sale con casi todo lo que traía: el impulso es horizontal
		arco = v0 * 0.28 * smoothstep(1.9, PI, absf(ang))
		golpe = maxf(DASH * hondo - ve * (dur - ts) * (1.0 - DASH_SUBE * 0.5), 0.0) * 2.0 / (dur - ts)
		return
	arco = 0.0
	golpe = 0.0
	k = clampf((absf(ang) - 1.75) / 1.05, 0.0, 1.0)
	tb = maxf(v0 / lerpf(36.0 if uno else 27.0, 23.0, k), 0.20 if uno else 0.27) + tarda
	ts = tb * lerpf(0.36, 0.94, k)
	dur = ts + lerpf(0.37, 0.33, k)
	ve = v0 * lerpf(0.80, 0.62, k)

func vel(x: float) -> Vector3:
	var vieja := 1.0 - pow(clampf(x / tb, 0.0, 1.0), _ine())
	var q := clampf((x - ts) / (dur - ts), 0.0, 1.0)
	var nueva := ve * (minf(q / DASH_SUBE, 1.0) if derrape else q) + golpe * pow(sin(PI * q), 2.0)
	return d0 * v0 * vieja + d1 * nueva + _dentro() * arco * pow(sin(PI * _u(x)), 2.0)

func _ine() -> float: return INERCIA if derrape else 1.0
func _dentro() -> Vector3: return Vector3.UP.cross(d0) * lado
func _u(x: float) -> float: return clampf((x - tb * 0.30) / (dur - tb * 0.30), 0.0, 1.0)

func acel(x: float) -> Vector3:
	return (vel(x + 0.03) - vel(maxf(x - 0.03, 0.0))) / (0.06 if x >= 0.03 else 0.03 + x)

## Camino del cuerpo desde el principio (las dos rampas integradas)
func sitio(x: float) -> Vector3:
	var a := clampf(x, 0.0, tb)
	var b := clampf(x - ts, 0.0, dur - ts)
	var l := dur - ts
	var c := b * b / (2.0 * l)
	if derrape: c = b * b / (2.0 * l * DASH_SUBE) if b < l * DASH_SUBE else b - l * DASH_SUBE * 0.5
	return origen + d0 * v0 * (a - pow(a / tb, _ine()) * a / (_ine() + 1.0)) + d1 * (ve * (c + maxf(x - dur, 0.0)) + golpe * (b * 0.5 - l * sin(TAU * b / l) / (4.0 * PI))) \
		+ _dentro() * arco * (dur - tb * 0.30) * (_u(x) * 0.5 - sin(TAU * _u(x)) / (4.0 * PI))

## Dónde y cuándo pisa cada pie
func _planta() -> void:
	var fuera := d0.cross(Vector3.UP) * lado                     # hacia el lado contrario al giro

	var t1 := maxf(tb * 0.24, 0.07) + tarda    # frena el de dentro, por delante del cuerpo
	var t2 := maxf(tb * lerpf(0.55, 0.58, k), t1 + 0.07)         # se clava el de fuera, más allá de donde se para el cuerpo
	solape = lerpf(0.16, 0.10, k)
	var t3 := maxf(dur - solape, t2 + 0.11)                      # el de dentro pisa ya hacia el rumbo nuevo con el de fuera aún clavado
	solape = dur - t3
	var para := origen + d0 * v0 * tb * 0.5
	var p1 := sitio(t1) + d0 * 0.36 - fuera * 0.10
	var p2 := (para + d0 * 0.46 - d1 * 0.06).lerp(sitio(tb) + d0 * 0.27 + fuera * 0.05, k)
	var p3 := sitio(t3) + d1 * lerpf(0.36, 0.30, k) + d1.cross(Vector3.UP) * -lado * 0.09
	if uno:
		t2 = 0.085
		p2 = sitio(t2) + d0 * lerpf(0.54, 0.42, k) + fuera * 0.04 * k
	pies = {
		"dentro": [[t1, maxf(ts + 0.02, t2 + 0.02), p1, ang * 0.16], [t3, INF, p3, ang * 0.97]],
		"fuera": [[t2, dur - lerpf(0.12, 0.095, k), p2, ang * lerpf(0.42, 0.5, k)]]}
	if uno:
		pies.dentro.pop_front()
	if clavado.has("dentro") and not uno:
		pies.dentro[0][0] = 0.0
		pies.dentro[0][1] = minf(pies.dentro[0][1], maxf(t2 - 0.02, 0.08))      # empuja y pasa; el que frena es el otro
		pies.dentro[0][2] = clavado.dentro
		pies.dentro[0][3] = 0.0
	elif clavado.has("fuera") and uno:
		pies.fuera[0][0] = 0.0
		pies.fuera[0][2] = clavado.fuera

## La pose avisa de con qué pie venía corriendo. Si el de fuera va delante, un recorte se clava directamente con él, de un
## solo paso y frenando más; en la media vuelta se gira hacia el lado que ese pie pide.
func venia(atras: bool) -> void:
	if derrape:
		if atras:                                 # el pie de fuera viene detrás: gira hacia el otro lado y ese pie frena
			ang -= TAU * lado
			lado = -lado
			_tiempos()
			_planta()
		return
	if atras and absf(ang) > 2.6:
		ang -= TAU * lado
		lado = -lado
	elif atras != uno:
		uno = atras
	else:
		return
	_tiempos()
	_planta()

func _s(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x / dur)

## La mirada va primero, luego la cadera y al final los hombros
func cadera(x: float) -> float: return ang * (smoothstep(0.0, tb * GIRA_EN, x) if derrape else _s(x, lerpf(0.0, 0.08, k), lerpf(0.60, 0.90, k)))      # en el recorte la cadera gira pronto: la pierna que frena queda al costado y no por delante, como sentado
func hombros(x: float) -> float: return ang * (smoothstep(-0.02, tb * (GIRA_EN - 0.04), x) if derrape else _s(x, lerpf(0.08, 0.24, k), lerpf(0.72, 1.04, k)))
func mirada(x: float) -> float: return ang * (smoothstep(-0.05, tb * (GIRA_EN - 0.18), x) if derrape else _s(x, -0.10, lerpf(0.46, 0.62, k)))

func rumbo(x: float) -> Vector3:
	return d0.rotated(Vector3.UP, cadera(x))

## Un paso de física: velocidad horizontal que lleva el cuerpo
func paso(dt: float, wish: Vector3) -> Vector3:
	if t < 0.07 and wish.length() > 0.6 and wish.angle_to(d1) > 0.12:       # el pulgar aún está llegando: apunta al sitio final
		var a := d0.signed_angle_to(wish, Vector3.UP)
		if signf(a) != lado and absf(a) > 2.6:
			a += TAU * lado
		if absf(a) > ANG_MIN and signf(a) == lado:
			var o := origen
			_apunta(wish.normalized(), a)
			origen = o
			_planta()
	t += dt
	var hv := vel(t)
	var real := j.global_position + hv * dt - sitio(t)
	real.y = 0.0
	if wish.length() < 0.3 or wish.angle_to(d1) > 0.9 or real.length() > DESVIO:
		suelta()
	elif t >= dur:
		fin_n = n
		suelta()
	return hv
