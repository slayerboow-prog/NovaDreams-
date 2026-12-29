class_name Arrancada
extends RefCounted
## ARRANCADA EXPLOSIVA DESDE PARADO, sobre una captura real (tools/mocap/arranque.py): el cuerpo se deja caer, empuja y da tres
## zancadas que se alargan. Como Pivote, vive dentro del estado de suelo. El jugador avanza justo lo que avanza el cuerpo de la
## captura, así los pies no patinan; los apoyos (ArrancadaPose) son los de la propia captura.

const ESC := 0.907                # metros del juego por metro de la captura (tamaño del atleta)
const CARGA := 0.06              # s de flexión antes de que el cuerpo avance
const SUELTA_LIBRE := 0.27       # s en que despega cada pie en la captura
const SUELTA_EMPUJA := 0.47
const DESVIO := 0.22

var j: PlayerController
var activo := false
var t := 0.0
var carga := CARGA
var dur := 0.0
var d := Vector3.FORWARD
var cara0 := Vector3.FORWARD
var ang := 0.0
var v0 := 0.0
var origen := Vector3.ZERO
var n := 0
var fin_n := 0
var espera := 0.0
var empuja := 1                  # pie que empuja (lo elige BodyRig, el de delante): 1 derecho, −1 izquierdo
var clip: ClipCuerpo
var pasos := []                  # [[t_apoya, t_suelta, metros por delante del origen], ...] el primero, del pie contrario al que empuja

func _init(jug: PlayerController) -> void:
	j = jug

func suelta() -> void:
	if activo:
		activo = false
		espera = 0.10

func intenta(wish: Vector3, hv: Vector3, corriendo: bool) -> void:
	if activo or espera > 0.0 or not corriendo or hv.length() > 1.3 or wish.length() < 0.6:
		return
	activo = true
	n += 1
	t = 0.0
	v0 = hv.length()
	origen = j.global_position
	cara0 = j.facing
	_apunta(wish.normalized())

func _apunta(hacia: Vector3) -> void:
	d = hacia
	ang = cara0.signed_angle_to(d, Vector3.UP)
	carga = CARGA + 0.06 * maxf(absf(ang) - 0.9, 0.0)            # hacia atrás: primero se gira
	clip = ClipCuerpo.carga("arranca_" + ("izq" if empuja < 0 else "der"))
	pasos = []
	for q: Array in clip.pasos:
		pasos.append([retraso() + float(q[0]), retraso() + float(q[1]), float(q[2]) * ESC])
	pasos[2][1] = INF
	dur = pasos[2][0] + 0.01

func retraso() -> float:
	return carga - CARGA

## Instante de la captura: si sale hacia atrás, primero se gira.
func en_clip(x: float) -> float:
	return maxf(x - retraso(), 0.0)

func metros(x: float) -> float:
	return clip.paso(0.0, en_clip(x)).z * ESC

func vel(x: float) -> float:
	return maxf((metros(x + 0.0167) - metros(maxf(x - 0.0167, 0.0))) / (0.0167 + minf(x, 0.0167)), 0.35)

func sitio(x: float) -> Vector3:
	return origen + d * metros(x)

func giro(x: float) -> float:
	return ang * smoothstep(0.0, 0.12 + 0.07 * absf(ang), x)

func rumbo(x: float) -> Vector3:
	return cara0.rotated(Vector3.UP, giro(x))

func paso(dt: float, wish: Vector3) -> Vector3:
	if t < 0.08 and wish.length() > 0.6 and wish.angle_to(d) > 0.10:      # el pulgar aún está llegando
		_apunta(wish.normalized())
	var f := j.poderes.empuje if j.poderes.lanza else 1.0        # Talón del Trueno: la misma zancada, con más fuerza
	t += dt * f
	var hv := d * vel(t) * f
	var real := j.global_position + hv * dt - sitio(t)
	real.y = 0.0
	if wish.length() < 0.3 or wish.angle_to(d) > 0.5 or real.length() > DESVIO:
		suelta()
	elif t >= dur:
		fin_n = n
		suelta()
	return hv
