class_name AtletaTiras
extends SkeletonModifier3D
## Tiras de cincha del pantalón (una bajo la solapa de cada bolsillo y otra que cuelga del cinturón). Cada una es una cuerda de
## 9 nudos con peso, inercia, aire y algo de rigidez, en coordenadas del mundo. Los dos primeros nudos van cosidos; el resto
## descansa sobre el bolsillo, el muslo o la pantorrilla y nunca los atraviesa. El dibujo lo dobla atleta_tela.gdshader.
## En la malla, UV2.x = número de tira (1, 2, 3) + 0,9 · altura (0 arriba, 1 en la punta); UV2.y = ancho, +1 en la cara de fuera.

const N := 9
const GRAV := 9.8
const AIRE := 1.7            # freno del aire (1/s): a la carrera la punta se va hacia atrás
const RIGIDEZ := 0.006       # la cincha es tiesa: cada tramo tiende a seguir recto
const ONDEA := 0.55          # aleteo por m/s
const COSIDOS := 2
const DOBLA := 0.40          # lo más que gira un tramo respecto al anterior (rad): la cincha no hace picos
const MUSLO := Vector2(0.100, 0.082)        # radio de la pernera en la cadera y en la rodilla (m, medidas del modelo)
const GEMELO := Vector2(0.084, 0.060)

var tela: ShaderMaterial
var _hueso := PackedInt32Array()
var _cose := []                      # [hueso, peso, reposo]: con qué se mueve la tela a la que va cosida
var _pierna := []                    # [muslo, gemelo, pie] de la pierna que toca
var _q := []                         # reposo de cada nudo en el marco de su hueso
var _fuera := PackedVector3Array()   # hacia fuera y a lo ancho, en ese marco
var _ancho := PackedVector3Array()
var _apoyo := PackedFloat32Array()   # hasta qué nudo hay bolsillo (o cadera) detrás
var _largo := PackedFloat32Array()
var _delante := PackedVector3Array() # hacia fuera de la tira, visto desde el muslo
var _radio := []                     # [muslo, gemelo] medidos en reposo: la tira descansa justo sobre la tela
var _p := []
var _o := []
var _antes := []                     # postura anterior del hueso, para repartir el movimiento entre pasos
var _tiempo := 0.0
var _listo := false
var nudos := PackedVector3Array()    # posición final (marco del esqueleto), para las pruebas

static func crear(sk: Skeleton3D, m: ShaderMaterial) -> AtletaTiras:
	if m == null: return null
	for mi in sk.find_children("pantalon*", "MeshInstance3D", true, false):
		var ar: Array = (mi as MeshInstance3D).mesh.surface_get_arrays(0)
		if ar[Mesh.ARRAY_TEX_UV2] == null: continue
		var t := AtletaTiras.new()
		t.name = "Tiras"
		t.tela = m
		sk.add_child(t)
		if t._prepara(sk, ar, (mi as MeshInstance3D).skin): return t
		t.queue_free()
	return null

func _prepara(sk: Skeleton3D, ar: Array, piel: Skin) -> bool:
	var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var U: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV2]
	var por := int(ar[Mesh.ARRAY_BONES].size() / V.size())
	var L := ["l", "r", "l"]
	for k in 3:
		var filas := {}
		var uno := -1
		for i in V.size():
			if int(U[i].x) != k + 1: continue
			uno = i
			var f := roundi((U[i].x - k - 1.0) / 0.9 * 1000.0)
			if not filas.has(f): filas[f] = [Vector3.ZERO, 0, [], []]
			filas[f][0] += V[i]; filas[f][1] += 1; filas[f][2].append(V[i]); filas[f][3].append(U[i].y)
		if filas.size() < 4: return false
		var cl := filas.keys(); cl.sort()
		var h := sk.find_bone("pelvis" if k == 2 else "thigh_" + L[k])
		var inv := sk.get_bone_global_rest(h).affine_inverse()
		var medio := []
		for f in cl: medio.append((filas[f][0] as Vector3) / filas[f][1])
		var q := PackedVector3Array()
		for n in N:
			var x := float(n) / (N - 1) * 1000.0
			var a := 0
			while a < cl.size() - 2 and cl[a + 1] < x: a += 1
			q.append(inv * (medio[a] as Vector3).lerp(medio[a + 1], clampf((x - cl[a]) / float(cl[a + 1] - cl[a]), 0.0, 1.0)))
		var w := Vector3.ZERO
		var g: Array = filas[cl[1]]
		for i in g[2].size():
			var a: float = fposmod(g[3][i] + 0.5, 1.0) - 0.5
			w += (g[2][i] - medio[1]) * signf(a)
		w = (inv.basis * w).normalized()
		var baja := (q[N - 1] - q[0]).normalized()
		w = (w - baja * w.dot(baja)).normalized()
		var th := sk.find_bone("thigh_" + L[k])
		var eje := inv * sk.get_bone_global_rest(th).origin if k == 2 else Vector3.ZERO
		var hacia := (inv.basis * Vector3(0, 0, 1)) if k == 2 else (inv.basis * Vector3(1 if k == 0 else -1, 0, 0))
		var nn := w.cross(baja).normalized()
		if nn.dot(hacia) < 0.0: nn = -nn
		if k < 2:      # bajo la solapa, un pelo más adentro: la solapa es curva y el canto asomaba
			for n in N: q[n] += nn * ([-0.0045, -0.0035, 0.0005, 0.0022][n] if n < 4 else 0.0025)
		var ma := sk.get_bone_global_rest(th).origin
		var ro := sk.get_bone_global_rest(sk.find_bone("calf_" + L[k])).origin
		var pu := inv.affine_inverse() * q[N - 1]
		var dist := pu.distance_to(Geometry3D.get_closest_point_to_segment_uncapped(pu, ma, ro)) - 0.002
		_radio.append([Vector2(minf(MUSLO.x, dist), minf(MUSLO.y, dist)), Vector2(minf(GEMELO.x, dist), minf(GEMELO.y, dist))])
		var cose := []; var suma := 0.0
		for c in por:
			var w1: float = ar[Mesh.ARRAY_WEIGHTS][uno * por + c]
			if w1 < 0.01: continue
			var j: int = ar[Mesh.ARRAY_BONES][uno * por + c]
			var hb := piel.get_bind_bone(j) if piel and piel.get_bind_bone(j) >= 0 else (sk.find_bone(piel.get_bind_name(j)) if piel else j)
			cose.append([hb, w1, sk.get_bone_global_rest(hb).affine_inverse() * sk.get_bone_global_rest(h)])
			suma += w1
		for c in cose: c[1] /= suma
		_cose.append(cose)
		_hueso.append(h); _pierna.append([th, sk.find_bone("calf_" + L[k]), sk.find_bone("foot_" + L[k])])
		_q.append(q); _fuera.append(nn); _ancho.append(w)
		_apoyo.append(5.5 if k < 2 else 3.0)
		var lar := 0.0
		for n in N - 1: lar += q[n].distance_to(q[n + 1])
		_largo.append(lar / (N - 1))
		_delante.append(sk.get_bone_global_rest(th).basis.inverse() * (sk.get_bone_global_rest(h).basis * nn))
		_p.append(PackedVector3Array()); _o.append(PackedVector3Array()); _antes.append(Transform3D())
	nudos.resize(3 * N)
	return true

static func _capsula(p: Vector3, a: Vector3, b: Vector3, r: Vector2, hacia: Vector3) -> Vector3:
	## fuera de un tronco de cono; si está muy dentro sale por la cara de la tira, no por detrás
	var e := b - a
	var u := (p - a).dot(e) / e.length_squared()
	if u < -0.02 or u > 1.02: return p
	var c := a + e * u
	var d := p - c
	var ra := lerpf(r.x, r.y, clampf(u, 0.0, 1.0))
	var l := d.length()
	if l >= ra: return p
	var s := (hacia - e * hacia.dot(e) / e.length_squared()).normalized()
	var dir := (d / maxf(l, 0.001) + s * (1.0 if d.dot(s) < 0.0 else 0.15)).normalized()
	return c + dir * ra

## Marco de la costura: la mezcla de huesos que mueve el bolsillo (o el cinturón), no el hueso pelado.
func _marco(sk: Skeleton3D, k: int) -> Transform3D:
	var x := Vector3.ZERO; var y := Vector3.ZERO; var z := Vector3.ZERO; var o := Vector3.ZERO
	for c in _cose[k]:
		var t: Transform3D = sk.get_bone_global_pose(c[0]) * (c[2] as Transform3D)
		x += t.basis.x * c[1]; y += t.basis.y * c[1]; z += t.basis.z * c[1]; o += t.origin * c[1]
	return Transform3D(Basis(x, y, z).orthonormalized(), o)

func _process_modification() -> void:
	var sk := get_skeleton()
	var dt := get_process_delta_time()
	if sk == null or dt <= 0.0: return
	var W := sk.global_transform
	var esc := W.basis.get_scale().x
	W = Transform3D(W.basis.orthonormalized(), W.origin / esc)      # mundo en metros del modelo: los huesos no llevan escala
	_tiempo += dt
	var suelo := -INF
	var cam := sk.get_node_or_null("Camiseta") as AtletaCamiseta
	if cam: suelo = (cam.suelo + 0.004) / esc
	var pasos := clampi(ceili(dt * 120.0), 1, 5)
	var h := minf(dt, 0.05) / pasos
	var g := GRAV / esc
	var frena := exp(-AIRE * h)
	for k in 3:
		var B := W * _marco(sk, k)
		var q: PackedVector3Array = _q[k]
		var p: PackedVector3Array = _p[k]
		var o: PackedVector3Array = _o[k]
		var A: Transform3D = _antes[k]
		if not _listo or A.origin.distance_to(B.origin) > 1.2:      # recién puesto o teletransporte
			A = B
			p = PackedVector3Array(); o = PackedVector3Array()
			for n in N: p.append(B * q[n]); o.append(B * q[n])
		var M: Vector3 = W * sk.get_bone_global_pose(_pierna[k][0]).origin
		var R: Vector3 = W * sk.get_bone_global_pose(_pierna[k][1]).origin
		var T: Vector3 = W * sk.get_bone_global_pose(_pierna[k][2]).origin
		var cara := (W.basis * sk.get_bone_global_pose(_pierna[k][0]).basis.orthonormalized()) * _delante[k]
		var lar := _largo[k]
		for s in pasos:
			var u := float(s + 1) / pasos
			var C := A.interpolate_with(B, u)
			var fu := C.basis * _fuera[k]
			var an := C.basis * _ancho[k]
			for n in range(COSIDOS, N):
				var v := (p[n] - o[n]).limit_length(18.0 * h) * frena
				var rap := v.length() / h
				var f := float(n) / (N - 1)
				# aleteo: ráfagas a través de la tira, más vivas en la punta y con la velocidad
				var al := fu * sin(_tiempo * 23.0 + n * 0.9 + k * 2.1) + an * 0.5 * sin(_tiempo * 14.0 + n * 0.7 + k * 1.3)
				o[n] = p[n]
				p[n] += v + (Vector3(0, -g, 0) + al * minf(rap, 9.0) * ONDEA * f * 2.0) * h * h
			for n in COSIDOS: p[n] = C * q[n]; o[n] = p[n]
			var libre := p.duplicate()
			for it in 5:
				for n in range(COSIDOS, N):      # largo fijo: tira el nudo de arriba
					var d := p[n] - p[n - 1]
					var c := d * (1.0 - lar / maxf(d.length(), 0.0001))
					if n == COSIDOS: p[n] -= c
					else: p[n] -= c * 0.55; p[n - 1] += c * 0.45
				for n in range(COSIDOS, N):
					p[n] += (p[n - 1] * 2.0 - p[n - 2] - p[n]) * RIGIDEZ
					# a lo ancho la cincha casi no se dobla: sigue en el plano en que está cosida
					var lat := (p[n] - C * q[n]).dot(an)
					p[n] -= an * lat * 0.03
				for n in range(COSIDOS, N):
					var hondo := (p[n] - C * q[n]).dot(fu)
					var alto := (C.affine_inverse() * p[n] - q[0]).dot((q[N - 1] - q[0]).normalized()) / lar
					if alto < _apoyo[k] and hondo < 0.0: p[n] -= fu * hondo      # bolsillo o cadera detrás
					p[n] = _capsula(p[n], M, R, _radio[k][0], cara)
					p[n] = _capsula(p[n], R, T, _radio[k][1], cara)
					if p[n].y < suelo: p[n].y = suelo
			# lo último: largo exacto y sin picos, de arriba abajo
			var ant := (p[1] - p[0]).normalized()
			for n in range(COSIDOS, N):
				var d := p[n] - p[n - 1]
				d = d.normalized() if d.length() > 0.0001 else ant
				var ang := ant.angle_to(d)
				if ang > DOBLA: d = ant.slerp(d, DOBLA / ang).normalized() if ang < 3.1 else (ant + fu * 0.4).normalized()
				p[n] = p[n - 1] + d * lar
				for vez in 3:      # se tumba sobre el bolsillo, no lo cruza
					var den := (p[n] - C * q[n]).dot(fu)
					if den >= 0.0 or (C.affine_inverse() * p[n] - q[0]).dot((q[N - 1] - q[0]).normalized()) / lar >= _apoyo[k]: break
					d = (p[n] - fu * den * 1.3 - p[n - 1]).normalized()
					p[n] = p[n - 1] + d * lar
				ant = d
			# Las correcciones quitan velocidad pero nunca la dan: si no, la tira se levantaba sola. Lo que el tirón de la costura
			# mueve de verdad entra por los nudos cosidos, que sí arrastran.
			for n in range(COSIDOS, N):
				var antes: Vector3 = libre[n] - o[n]
				var tras := p[n] - o[n]
				var tope := maxf(antes.length(), (p[n - 1] - o[n - 1]).length() * 1.05)
				if tras.length() > tope: o[n] = p[n] - tras.normalized() * tope
			# roce: apoyada en la tela pierde parte del vaivén
			for n in range(COSIDOS, N):
				if absf((p[n] - C * q[n]).dot(fu)) < 0.004: o[n] = o[n].lerp(p[n] - (C * q[n] - A.interpolate_with(B, u - 1.0 / pasos) * q[n]), 0.10)
		_p[k] = p; _o[k] = o; _antes[k] = B
		var iW := W.affine_inverse()
		for n in N: nudos[k * N + n] = iW * p[n]
	_listo = true
	var a := PackedVector3Array()
	for k in 3: a.append((_marco(sk, k).basis * _ancho[k]).normalized())
	var ff := PackedVector3Array()
	for k in 3: ff.append((_marco(sk, k).basis * _fuera[k]).normalized())
	tela.set_shader_parameter("tira_p", nudos)
	tela.set_shader_parameter("tira_a", a)
	tela.set_shader_parameter("tira_f", ff)
	tela.set_shader_parameter("tiras", 1.0)
