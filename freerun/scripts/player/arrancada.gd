class_name Arrancada
extends RefCounted
## ARRANCADA EXPLOSIVA DESDE PARADO: carga, empuje y tres primeras zancadas cortas que se van alargando. Como Pivote, vive
## dentro del estado de suelo: da la velocidad de cada instante y deja planificados los apoyos; la pose es ArrancadaPose.
## La velocidad crece como la de un velocista (mucho al principio y cada vez menos): v = VMAX·(1 − e^(−t/TAU)).

const VMAX := 6.7
const TAU_V := 0.30
const CARGA := 0.06              # s de flexión antes de que el cuerpo avance
const EMPUJE := 0.30            # s empujando con el primer pie: hasta que la pierna queda estirada del todo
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
var empuja := 1                  # pie que empuja: 1 derecho, −1 izquierdo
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
	pasos = [[carga + 0.30, carga + 0.455, 0.0], [carga + 0.485, carga + 0.615, 0.0], [carga + 0.66, INF, 0.0]]
	var delante := [0.10, 0.17, 0.26]                            # pisa casi debajo del cuerpo, cada vez algo más delante
	for i in 3:
		pasos[i][2] = metros(pasos[i][0]) + delante[i]
	dur = pasos[2][0] + 0.01

func vel(x: float) -> float:
	if x <= carga:
		return lerpf(v0, 0.35, x / carga)
	return maxf(VMAX * (1.0 - exp(-(x - carga) / TAU_V)), 0.35)

func metros(x: float) -> float:
	var y := maxf(x - carga, 0.0)
	return minf(x, carga) * (v0 + 0.35) * 0.5 + VMAX * (y - TAU_V * (1.0 - exp(-y / TAU_V)))

func sitio(x: float) -> Vector3:
	return origen + d * metros(x)

func giro(x: float) -> float:
	return ang * smoothstep(0.0, 0.12 + 0.07 * absf(ang), x)

func rumbo(x: float) -> Vector3:
	return cara0.rotated(Vector3.UP, giro(x))

func paso(dt: float, wish: Vector3) -> Vector3:
	if t < 0.08 and wish.length() > 0.6 and wish.angle_to(d) > 0.10:      # el pulgar aún está llegando
		_apunta(wish.normalized())
	t += dt
	var hv := d * vel(t)
	var real := j.global_position + hv * dt - sitio(t)
	real.y = 0.0
	if wish.length() < 0.3 or wish.angle_to(d) > 0.5 or real.length() > DESVIO:
		suelta()
	elif t >= dur:
		fin_n = n
		suelta()
	return hv
