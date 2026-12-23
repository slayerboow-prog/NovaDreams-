class_name MallaMedida
extends RefCounted
## Mide la MALLA que se ve, no el esqueleto de control: aplica los huesos a una muestra de vértices de cada
## pieza (zapatilla, pantalón, piel, camiseta) y devuelve sus posiciones reales en el mundo.

var sk: Skeleton3D
var piezas := {}                 # nombre -> Array de [vértice, huesos, pesos]
var _binds := {}                 # nombre -> Array de Transform3D por bind y su hueso

func _init(h: HumanModel, por_pieza := 260, con_tela := false) -> void:
	sk = h.skeleton
	for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var n := String(src.resource_name).trim_prefix("fr_") if src else "?"
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			if b.is_empty():
				continue
			var k := b.size() / v.size()
			var l: Array = piezas.get(n, [])
			var paso := maxi(1, v.size() / por_pieza)
			for i in range(0, v.size(), paso):
				var hu := []
				var tela := 0.0
				for j in k:
					if w[i * k + j] > 0.01:
						var bi := b[i * k + j]
						var bo := mi.skin.get_bind_bone(bi)
						if bo < 0:
							bo = sk.find_bone(mi.skin.get_bind_name(bi))
						if sk.get_bone_name(bo).begins_with("tela_"): tela += w[i * k + j]
						hu.append([bo, mi.skin.get_bind_pose(bi) * v[i], w[i * k + j]])
				var suma := 0.0                 # sin esto, un 1 % de peso perdido son 30 cm a 30 m del origen
				for e in hu: suma += e[2]
				for e in hu: e[2] /= suma
				if con_tela or tela < 0.3:                 # la tela suelta la mueve su simulación después de esta lectura: se juzga en imagen
					l.append(hu)
			piezas[n] = l

func puntos(n: String, filtro := Callable()) -> PackedVector3Array:
	var out := PackedVector3Array()
	var g := sk.global_transform
	var pose := {}
	for hu in piezas.get(n, []):
		var p := Vector3.ZERO
		for e in hu:
			if not pose.has(e[0]):
				pose[e[0]] = g * sk.get_bone_global_pose(e[0])
			p += ((pose[e[0]] as Transform3D) * (e[1] as Vector3)) * float(e[2])
		out.append(p)
	return out

## Vértice más bajo de cada pie: [izquierdo, derecho] (se separan por el hueso que más pesa).
func suelas() -> Array:
	var r := [Vector3.INF, Vector3.INF]
	var pts := puntos("zapatilla")
	var i := 0
	for hu in piezas.get("zapatilla", []):
		var mejor := -1
		var w := 0.0
		for e in hu:
			if e[2] > w:
				w = e[2]
				mejor = e[0]
		var lado := 0 if sk.get_bone_name(mejor).ends_with("_l") else 1
		if pts[i].y < r[lado].y:
			r[lado] = pts[i]
		i += 1
	return r

func minimo(ns: Array) -> Vector3:
	var m := Vector3.INF
	for n in ns:
		for p in puntos(n):
			if p.y < m.y:
				m = p
	return m

## Pieza y hueso del vértice más bajo (diagnóstico): [altura, pieza, hueso]
func culpable(ns: Array) -> Array:
	var r := [INF, "", ""]
	for n in ns:
		var pts := puntos(n)
		for i in pts.size():
			if pts[i].y < r[0]:
				var m := [0.0, 0]
				for e in piezas[n][i]:
					if e[2] > m[0]: m = [e[2], e[0]]
				r = [pts[i].y, n, sk.get_bone_name(m[1])]
	return r

# ------------------------------------------------------------------ brazos contra piernas

const PIERNA := ["thigh_l", "calf_l", "thigh_r", "calf_r"]
const HIJO := {"thigh": "calf_", "calf": "foot_"}
const NT := 10
const NA := 16
var _perfil := {}                # hueso de la pierna -> [largo, eje, radio del pantalón por tramo y ángulo]
var _brazo := []                 # vértices de piel de brazo, antebrazo y mano: [pesos, lado, parte]

## Hueso de verdad al que sigue un vértice (los huesos de tela cuelgan de su muslo o pantorrilla).
func _dueno(n: String) -> String:
	if n.begins_with("tela_t") or n.begins_with("tela_c"):
		return ("thigh_" if n[5] == "t" else "calf_") + n.right(1)
	return n

func prepara_brazos(h: HumanModel) -> void:
	var todo := MallaMedida.new(h, 100000, true)
	for b in PIERNA:
		var gi := sk.get_bone_global_rest(sk.find_bone(b)).affine_inverse()
		var fin: Vector3 = gi * sk.get_bone_global_rest(sk.find_bone(HIJO[b.left(-2)] + b.right(1))).origin
		var r := []
		for i in NT * NA: r.append(0.0)
		_perfil[b] = [fin.length(), fin.normalized(), r]
	for hu in todo.piezas["pantalon"]:
		var m := {}
		var v := Vector3.ZERO
		for e in hu:
			var d := _dueno(sk.get_bone_name(e[0]))
			m[d] = m.get(d, 0.0) + e[2]
			v += (sk.get_bone_global_rest(e[0]) * (e[1] as Vector3)) * float(e[2])
		for b in PIERNA:
			if m.get(b, 0.0) > 0.55:
				var c := _cil(b, sk.get_bone_global_rest(sk.find_bone(b)).affine_inverse() * v)
				if c.x >= 0.0 and c.x < 1.0:
					var k := int(c.x * NT) * NA + int(c.y)
					_perfil[b][2][k] = maxf(_perfil[b][2][k], c.z)
	var cada := 0
	for hu in todo.piezas["piel"]:
		var mejor := ""
		var w := 0.0
		for e in hu:
			if e[2] > w:
				w = e[2]
				mejor = sk.get_bone_name(e[0])
		var parte := "brazo" if mejor.begins_with("upperarm") else ("antebrazo" if mejor.begins_with("lowerarm") else ("mano" if mejor.begins_with("hand") or mejor.contains("_0") and not mejor.begins_with("neck") and not mejor.begins_with("spine") else ""))
		cada += 1
		if parte != "" and cada % (10 if parte == "mano" else 6) == 0:
			_brazo.append([hu, mejor if parte == "mano" else mejor.right(1), parte])

## [tramo 0..1, ángulo 0..NA, radio] de un punto en el espacio del hueso.
func _cil(b: String, l: Vector3) -> Vector3:
	var e: Vector3 = _perfil[b][1]
	var x := l.dot(e)
	var q := l - e * x
	var u := e.cross(Vector3(0, 0, 1) if absf(e.z) < 0.7 else Vector3(1, 0, 0)).normalized()
	return Vector3(x / _perfil[b][0], fposmod(atan2(q.dot(e.cross(u)), q.dot(u)), TAU) / TAU * NA * 0.99999, q.length())

## Lo más que se mete la piel de cada parte del brazo en el pantalón: {parte: [m, lado, hueso, tramo]}
func brazos_en_piernas() -> Dictionary:
	var out := {}
	var g := sk.global_transform
	var pose := {}
	var inv := {}
	for b in PIERNA:
		inv[b] = (g * sk.get_bone_global_pose(sk.find_bone(b))).affine_inverse()
	for v in _brazo:
		var p := Vector3.ZERO
		for e in v[0]:
			if not pose.has(e[0]):
				pose[e[0]] = g * sk.get_bone_global_pose(e[0])
			p += ((pose[e[0]] as Transform3D) * (e[1] as Vector3)) * float(e[2])
		for b in PIERNA:
			var c := _cil(b, (inv[b] as Transform3D) * p)
			if c.z > 0.16 or c.x < (0.2 if b.begins_with("thigh") else 0.0) or c.x >= 0.95:
				continue
			var r: float = _perfil[b][2][int(c.x * NT) * NA + int(c.y)]
			if r - c.z > out.get(v[2], [0.0])[0]:
				out[v[2]] = [r - c.z, v[1], b, c.x]
	return out
