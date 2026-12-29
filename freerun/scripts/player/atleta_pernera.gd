class_name AtletaPernera
extends SkeletonModifier3D
## Física del pantalón. Cada pernera lleva 8 puntos de tela (4 alrededor del muslo y 4 de la pantorrilla) con peso, inercia y
## freno del aire en coordenadas del mundo. La tela está cosida por arriba y recogida en el tobillo, así que en medio cuelga:
## se queda atrás al arrancar, se va hacia abajo cuando la pierna se pone horizontal, se infla al caer y vibra con la velocidad.
## Nunca se mete en la pierna, y donde la articulación la tensa (rodilla, muslo flexionado) se mueve menos.

const GRAV := 9.8
const FORMA := 230.0         # vuelta a la forma cosida (1/s²): unas 2,4 oscilaciones por segundo
const FRENO := 11.0          # roce de la tela con la pierna (1/s)
const AIRE := 1.5            # freno del aire (1/s)
const VIBRA := 2.6           # temblor con el viento, por m/s
const FUERA := [0.050, 0.055, 0.020, 0.042]      # lo más que se despega: fuera, detrás, entre las piernas, delante (m)
const DENTRO := 0.010
const LADO := 0.030
const ALTO := 0.022

var _b := {}
var _i := PackedInt32Array()
var _r := []                         # reposo del hueso respecto a su padre
var _pad := PackedInt32Array()
var _n := PackedVector3Array()       # hacia fuera, en el marco del padre
var _e := PackedVector3Array()       # a lo largo de la pierna, en el marco del padre
var _dob := PackedVector3Array()     # eje del muslo visto desde la cadera y de la pantorrilla vista desde el muslo, de pie
var _g := PackedVector3Array()       # gravedad en reposo, en el marco del padre
var _d := PackedVector3Array()       # separación de la forma cosida (mundo)
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _t := PackedVector3Array()
var _tiempo := 0.0
var _listo := false
var salida := PackedVector3Array()   # separación aplicada (marco del padre), para las pruebas

static func crear(sk: Skeleton3D) -> AtletaPernera:
	if sk.find_bone("tela_t0_l") < 0:
		return null
	var m := AtletaPernera.new()
	m.name = "Pernera"
	sk.add_child(m)
	m._prepara(sk)
	return m

func _prepara(sk: Skeleton3D) -> void:
	for n in ["pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r"]:
		_b[n] = sk.find_bone(n)
	for l in ["l", "r"]:
		for h in ["thigh", "calf"]:
			var pad: int = _b[h + "_" + l]
			var gp := sk.get_bone_global_rest(pad)
			for k in 4:
				var i := sk.find_bone("tela_%s%d_%s" % [h[0], k, l])
				var g := sk.get_bone_global_rest(i)
				var fin := g.origin + g.basis.y.normalized() * 0.15
				var eje := g.basis.y.normalized()
				var c := Geometry3D.get_closest_point_to_segment_uncapped(fin, gp.origin, gp.origin + (sk.get_bone_global_rest(sk.find_bone(("calf_" if h == "thigh" else "foot_") + l)).origin - gp.origin))
				_i.append(i)
				_pad.append(pad)
				_r.append(gp.affine_inverse() * g)
				_n.append(gp.basis.inverse() * (fin - c).normalized())
				_e.append(gp.basis.inverse() * eje)
				_g.append(gp.basis.inverse() * Vector3(0, -GRAV, 0))
				if k == 0:
					_dob.append(sk.get_bone_global_rest(_b["pelvis" if h == "thigh" else "thigh_" + l]).basis.inverse() * eje)
	for a in [_d, _p, _v, _t, salida]:
		a.resize(16)

func _process_modification() -> void:
	var sk := get_skeleton()
	var dt := get_process_delta_time()
	if sk == null or dt <= 0.0:
		return
	var W := sk.global_transform
	var esc := W.basis.get_scale().x
	W = Transform3D(W.basis.orthonormalized(), W.origin / esc)
	_tiempo += dt
	var M := {}
	for n in _b:
		var g := W * sk.get_bone_global_pose(_b[n])
		M[_b[n]] = Transform3D(g.basis.orthonormalized(), g.origin)
	var suelo := -INF
	var cam := sk.get_node_or_null("Camiseta") as AtletaCamiseta
	if cam:
		suelo = (cam.suelo + 0.015) / esc
	var pasos := clampi(ceili(dt * 90.0), 1, 4)
	var h := minf(dt, 0.05) / pasos
	var frena := exp(-FRENO * h)
	for l in 2:
		var mus: Transform3D = M[_b["thigh_l" if l == 0 else "thigh_r"]]
		var pan: Transform3D = M[_b["calf_l" if l == 0 else "calf_r"]]
		var pel: Transform3D = M[_b.pelvis]
		var rod := (mus.basis * _dob[l * 2 + 1]).angle_to(pan.basis * _e[l * 8 + 4]) / (PI * 0.5)       # 0 estirada · 1 a 90°
		var cad := (pel.basis * _dob[l * 2]).angle_to(mus.basis * _e[l * 8]) / (PI * 0.5)
		for a in 2:
			for k in 4:
				var i := l * 8 + a * 4 + k
				var B: Transform3D = M[_pad[i]]
				var meta: Vector3 = B * ((_r[i] as Transform3D) * Vector3(0, 0.15, 0))
				if not _listo or meta.distance_to(_t[i]) > 1.2:
					_t[i] = meta
					_p[i] = meta
					_v[i] = Vector3.ZERO
				var vm := (meta - _t[i]) / dt
				var n := B.basis * _n[i]
				var e := B.basis * _e[i]
				var peso := (Vector3(0, -GRAV, 0) - B.basis * _g[i]) / esc
				var v_aire := vm.length()
				# el aire hace temblar la tela a contraviento, cada punto a su ritmo
				var temblor := n * sin(_tiempo * (31.0 + 3.0 * k + 5.0 * a) + i * 1.9) * minf(v_aire, 12.0) * VIBRA
				# al doblarse la pierna, detrás de la rodilla se junta tela que sale hacia fuera y delante queda tirante
				var soplo := AtletaCamiseta.brisa(_tiempo, float(k) * 0.9 + l * 1.3 + 0.6) * 2.6 / esc
				var hueco := (0.018 * rod if k == 1 else (-0.004 * rod if k == 3 else 0.006 * rod))
				for s in pasos:
					var u := float(s + 1) / pasos
					var m := _t[i].lerp(meta, u) + n * hueco
					var v := vm + (_v[i] - vm) * frena
					v += (peso - v * AIRE + temblor + soplo + (m - _p[i]) * FORMA) * h
					_p[i] += v * h
					var tirante := 1.0 - 0.55 * clampf(rod if a == 1 else maxf(rod, cad) , 0.0, 1.0) if k == 3 else 1.0
					var d := _p[i] - _t[i].lerp(meta, u)
					var f := d.dot(n)
					var y := d.dot(e)
					var q := d - n * f - e * y
					var lim := Vector3(clampf(f, -DENTRO, float(FUERA[k]) * tirante), clampf(y, -ALTO, ALTO), 0)
					var nd := n * lim.x + e * lim.y + q.limit_length(LADO)
					if not nd.is_equal_approx(d):      # llega al tope: pierde la velocidad que llevaba hacia él
						var c := (nd - d).normalized()
						v -= c * minf((v - vm).dot(c), 0.0)
					_p[i] = _t[i].lerp(meta, u) + nd
					if _p[i].y < suelo:
						_p[i].y = minf(suelo, maxf(_p[i].y, meta.y))
					_v[i] = v.limit_length(40.0)
				_t[i] = meta
	_listo = true
	# la tela alrededor de la pierna es continua: los puntos vecinos se arrastran un poco
	for g in 4:
		var c := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		for k in 4:
			c[k] = _p[g * 4 + k] - _t[g * 4 + k]
		for k in 4:
			var i := g * 4 + k
			var B: Transform3D = M[_pad[i]]
			var d: Vector3 = c[k] * 0.76 + (c[(k + 1) % 4] + c[(k + 3) % 4]) * 0.12
			var n := B.basis * _n[i]
			d += n * maxf(-DENTRO - d.dot(n), 0.0)
			salida[i] = B.basis.inverse() * d
			var r := B * (_r[i] as Transform3D)
			r.origin += d
			sk.set_bone_global_pose(_i[i], W.affine_inverse() * r)
