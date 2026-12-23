class_name AtletaVaiven
extends SkeletonModifier3D
## Física del pelo. La cabeza arrastra dos muelles (mechones sueltos y mechones firmes) con peso, inercia y freno del aire, más
## el retraso al girar la cabeza. El resultado llega al sombreador, que mueve cada mechón según su largo: la raíz no se mueve,
## la punta sí, y ninguno se mete en la cabeza. Corto como es, se agita y se levanta boca abajo, pero no ondea como una melena.

const MUELLE := [[230.0, 9.0], [420.0, 13.0]]      # [fuerza (1/s²), freno (1/s)]: suelto y firme
const PESO := 0.5
const AIRE := 1.6
const TOPE := 0.026          # lo más que se desplaza la punta de un mechón de 6 cm (m)
const GIRO := 0.030          # segundos de retraso al girar

var mat: ShaderMaterial
var _hueso := -1
var _centro := Vector3.ZERO          # centro de la cabeza, en el marco del hueso
var _g0 := Vector3.ZERO
var _p := [Vector3.ZERO, Vector3.ZERO]
var _v := [Vector3.ZERO, Vector3.ZERO]
var _t := Vector3.ZERO
var _q := Quaternion.IDENTITY
var _w := Vector3.ZERO
var _listo := false
var _tiempo := 0.0
var salida := [Vector3.ZERO, Vector3.ZERO]        # para las pruebas (marco del esqueleto)

static func crear(sk: Skeleton3D, m: ShaderMaterial) -> AtletaVaiven:
	var h := sk.find_bone("Head")
	if h < 0 or m == null:
		return null
	var x := AtletaVaiven.new()
	x.name = "Vaiven"
	x.mat = m
	x._hueso = h
	var r := sk.get_bone_global_rest(h)
	x._centro = r.affine_inverse() * Vector3(0, 1.815, 0.018)
	x._g0 = r.basis.orthonormalized().inverse() * Vector3(0, -9.8, 0)
	sk.add_child(x)
	return x

func _process_modification() -> void:
	var sk := get_skeleton()
	var dt := get_process_delta_time()
	if sk == null or dt <= 0.0:
		return
	var W := sk.global_transform
	var esc := W.basis.get_scale().x
	W = Transform3D(W.basis.orthonormalized(), W.origin / esc)
	var pose := sk.get_bone_global_pose(_hueso)
	var H := W * pose
	var B := H.basis.orthonormalized()
	var c := H * _centro
	var q := B.get_rotation_quaternion()
	_tiempo += dt
	if not _listo or c.distance_to(_t) > 1.2:
		_listo = true
		_t = c
		_q = q
		_p = [c, c]
		_v = [Vector3.ZERO, Vector3.ZERO]
	var vc := (c - _t) / dt
	var dq := (q * _q.inverse()).normalized()
	if dq.w < 0.0:
		dq = -dq
	var w := dq.get_axis() * dq.get_angle() / dt if dq.get_angle() > 0.0001 else Vector3.ZERO
	_w = _w.lerp(w.limit_length(20.0), 1.0 - exp(-dt * 22.0))
	var peso := (Vector3(0, -9.8, 0) - B * _g0) * PESO / esc
	var pasos := clampi(ceili(dt * 90.0), 1, 4)
	var h := minf(dt, 0.05) / pasos
	var inv := W.basis.inverse()
	for i in 2:
		var viento := Vector3(sin(_tiempo * (23.0 + 9.0 * i)), sin(_tiempo * (17.0 + 7.0 * i) + 1.3), sin(_tiempo * (27.0 + 5.0 * i) + 2.1)) * minf(vc.length(), 12.0) * 0.55
		for s in pasos:
			var m := _t.lerp(c, float(s + 1) / pasos)
			var v: Vector3 = vc + (_v[i] - vc) * exp(-float(MUELLE[i][1]) * h)
			v += (peso - v * AIRE + viento + (m - _p[i]) * float(MUELLE[i][0])) * h
			_p[i] += v * h
			var d: Vector3 = _p[i] - m
			if d.length() > TOPE * 1.5:
				_p[i] = m + d.limit_length(TOPE * 1.5)
				v = v.lerp(vc, 0.5)
			_v[i] = v
		var d: Vector3 = _p[i] - c
		salida[i] = inv * (d / sqrt(1.0 + d.length_squared() / (TOPE * TOPE)))
	_t = c
	_q = q
	mat.set_shader_parameter("suelto", salida[0])
	mat.set_shader_parameter("firme", salida[1])
	mat.set_shader_parameter("giro", inv * (-_w * GIRO).limit_length(0.22))
	mat.set_shader_parameter("centro", pose * _centro)
