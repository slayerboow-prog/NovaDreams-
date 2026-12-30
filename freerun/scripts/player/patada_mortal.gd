extends RefCounted
## MORTAL CON PATADA. En pleno mortal, con una pared de tablas (ParedRompible) delante, la última pierna sale estirada
## antes de caer y la revienta: el atleta pasa por el hueco sin perder la carrera. Sin mortal la pared no cede.

const VUELTA_MIN := 0.42                  # parte de la vuelta que tiene que llevar dada para que la pierna pueda salir
const AVISO := 0.30                       # s antes del golpe en que la pierna empieza a buscar la pared
const ALCANCE := 0.84                     # m del eje del cuerpo a la pared en el momento del golpe (una pierna)
const LEJOS := 5.2                        # m a los que ya ve la pared
const GOLPE_EN := 0.70                    # parte de la vuelta con la que quiere llegar el pie
const VEL_MAX := 7.2                      # m/s: más no se estira un mortal
const ALTO := 0.95                        # altura del rayo sobre los pies

var p: PlayerController
var w := 0.0                              # 0..1: cuánto manda la patada en la pierna (lo lee BodyRig)
var lado := "r"
var punto := Vector3.ZERO                 # dónde da el pie (mundo)
var dir := Vector3.FORWARD
var n := 0                                # paredes reventadas (lo leen los efectos)
var _pared: ParedRompible = null
var _dado := -1.0                         # s desde el golpe; <0 = no ha dado

func _init(pl: PlayerController) -> void:
	p = pl

func suelta() -> void:
	w = 0.0
	_pared = null
	_dado = -1.0

## Parte de la vuelta dada (0..1 sobre todas las pedidas).
func vuelta() -> float:
	var tr := p.tricks
	var ax := "pitch" if int(tr.dir.pitch) != 0 else "roll"
	var tot := absf(tr.total_pitch if ax == "pitch" else tr.total_roll)
	return clampf(tot / (float(maxi(int(tr.goal.get(ax, 1)), 1)) * TAU), 0.0, 1.0)

## Cada paso de física en el aire, antes de moverse: así la pared ya no está cuando el cuerpo llega.
func mira(dt: float) -> void:
	if _dado >= 0.0:
		_dado += dt
		if _dado > 0.07: w = move_toward(w, 0.0, dt / 0.2)
		if w <= 0.0: suelta()
		return
	var tr := p.tricks
	if not tr.active or (int(tr.dir.pitch) == 0 and int(tr.dir.roll) == 0):
		w = move_toward(w, 0.0, dt / 0.12)
		_pared = null
		return
	var hv := p.horizontal_velocity()
	var vel := hv.length()
	var d := hv / vel if vel > 0.8 else p.facing
	var desde := p.global_position + Vector3.UP * ALTO
	var h := p.sensor.ray(desde, desde + d * LEJOS)
	var pared: ParedRompible = null
	if not h.is_empty() and h.collider is Node and (h.collider as Node).is_in_group(ParedRompible.GRUPO):
		pared = (h.collider as Node).get_meta("pared", null)
	if pared == null or pared.esta_rota:
		w = move_toward(w, 0.0, dt / 0.12)
		_pared = null
		return
	var dist: float = (h.position - desde).length()
	var v := vuelta()
	# El mortal se acompasa a la pared: el vuelo se alarga o se acorta para que el pie llegue con la vuelta casi dada
	# (antes de caer), venga de un paso o de cuatro metros. Desde más lejos no llega: es un mortal normal.
	if v < GOLPE_EN:
		var ax := "pitch" if int(tr.dir.pitch) != 0 else "roll"
		var queda := (GOLPE_EN - v) * TAU * float(maxi(int(tr.goal.get(ax, 1)), 1)) / maxf(absf(float(tr.rate.get(ax, 9.0))), 7.0)
		var cae := maxf(p.time_to_ground() - 0.07, 0.03)
		queda = minf(queda, cae)
		var hace := maxf(dist - ALCANCE, 0.0) / maxf(queda, 0.03)
		if hace > VEL_MAX: hace = maxf(dist - ALCANCE, 0.0) / cae       # no llega con la vuelta a medias: apura hasta justo antes de caer
		if hace <= VEL_MAX:
			var k := minf(dt * 10.0, 1.0)
			var nv := lerpf(vel, clampf(hace, 0.6, VEL_MAX), k)
			p.velocity.x = d.x * nv
			p.velocity.z = d.z * nv
			vel = nv
	if v < VUELTA_MIN - 0.16 or maxf(dist - ALCANCE, 0.0) / maxf(vel, 1.0) > AVISO: return
	_pared = pared
	dir = d
	punto = h.position
	punto.y = p.global_position.y + clampf(ALTO + 0.1, 0.5, pared.tam.y - 0.2)
	w = move_toward(w, 1.0, dt / 0.11)
	if v >= VUELTA_MIN and dist <= ALCANCE + vel * dt * 1.5:
		_golpea(maxf(vel, 3.0))

func _golpea(fuerza: float) -> void:
	_dado = 0.0
	w = 1.0
	n += 1
	_pared.rompe(dir, punto, fuerza)
	if p.horizontal_velocity().length() < 3.2:          # llegó frenado: el golpe lo lleva al otro lado, no se queda en el marco
		p.velocity.x = dir.x * 3.2
		p.velocity.z = dir.z * 3.2
	p._emit_move("Patada rompemuros", 1.0, {"punto": punto, "dir": dir})
