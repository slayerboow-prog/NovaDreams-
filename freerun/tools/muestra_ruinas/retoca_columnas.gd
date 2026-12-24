extends SceneTree
## Repasa las columnas de assets/ruinas/plaza.res ya cocida, sin rehornear la plaza:
##  1. las tumbadas no tenían tapa en la base (se veía el hueco por dentro): se la pone;
##  2. las tapas heredaban la luz horneada de cada estría y salían con una estrella de sombra: luz pareja.
##   godot --headless --path . -s tools/muestra_ruinas/retoca_columnas.gd
const RUTA := "res://assets/ruinas/plaza.res"
const N := 32

func _init() -> void:
	var r: Resource = load(RUTA)
	var man: Dictionary = r.get_meta("man")
	if man.get("columnas_repasadas", false):
		print("ya estaba")
		quit()
		return
	var pz: Array = r.get_meta("piezas")
	var estrellas := 0
	var tapas := 0
	var bases := _bases(man)
	for p in pz:
		if p[1] != "trim":
			continue
		var a: Array = (p[0] as Mesh).surface_get_arrays(0)
		var n := _alisa(a)
		estrellas += n
		var t := 0
		for b in bases:
			if not b.hecha and _tapa(a, b):
				b.hecha = true
				t += 1
		tapas += t
		if n + t > 0:
			p[0] = MuestraRuinas._chica(_malla(a))
	var ro: Dictionary = r.get_meta("rotos")
	for id in ro:
		for q in ro[id]:
			if q[1] == "trim":
				var a: Array = (q[0] as Mesh).surface_get_arrays(0)
				var n := _alisa(a)
				estrellas += n
				if n > 0:
					q[0] = MuestraRuinas._chica(_malla(a))
	man["columnas_repasadas"] = true
	r.set_meta("man", man)
	r.set_meta("piezas", pz)
	r.set_meta("rotos", ro)
	print("tapas nuevas ", tapas, " de ", bases.size(), " · tapas alisadas ", estrellas, " · ", error_string(ResourceSaver.save(r, RUTA, ResourceSaver.FLAG_COMPRESS)))
	quit()

func _malla(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Base de cada fuste tumbado, sacada de su colisión: centro, eje hacia fuera y radio.
func _bases(man: Dictionary) -> Array:
	var o := []
	for m in man.macizos:
		if m.size() != 20:
			continue
		var c := [Vector3.ZERO, Vector3.ZERO]
		for i in 20:
			c[i / 10] += Vector3(m[i][0], m[i][1], m[i][2]) / 10.0
		var e: Vector3 = c[1] - c[0]
		if e.length() < 1.5 or absf(e.normalized().y) > 0.2:
			continue
		o.append({"c": c[0], "eje": -e.normalized(), "r": Vector3(m[0][0], m[0][1], m[0][2]).distance_to(c[0]), "hecha": false})
	return o

## Abanicos de 32 triángulos (tapas de tambor): la luz del borde pasa a ser la media de sus vecinas.
func _alisa(a: Array) -> int:
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var co: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var cuenta := PackedInt32Array()
	cuenta.resize(v.size())
	for i in ix:
		cuenta[i] += 1
	var ab := {}
	for i in range(0, ix.size(), 3):
		for k in 3:
			var c := ix[i + k]
			if cuenta[c] == N:
				if not ab.has(c):
					ab[c] = {}
				ab[c][ix[i + (k + 1) % 3]] = true
				ab[c][ix[i + (k + 2) % 3]] = true
	var n := 0
	for c in ab:
		var b: Array = ab[c].keys()
		if b.size() != N + 1:
			continue
		var viejo := {}
		for q in b:
			viejo[q] = co[q]
		var rad := v[b[0]].distance_to(v[c])
		for q in b:
			var s := Color(0, 0, 0, 0)
			var w := 0.0
			for u in b:
				var p := exp(-pow(v[q].distance_to(v[u]) / (rad * 0.6), 2.0))
				s += viejo[u] * p
				w += p
			co[q] = (s / w).lerp(co[c], 0.35)
		n += 1
	a[Mesh.ARRAY_COLOR] = co
	return n

## Cierra la base con su contorno estriado, la luz de su canto y el dibujo a la escala de la otra punta.
func _tapa(a: Array, b: Dictionary) -> bool:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ring := {}
	for i in v.size():
		var d: Vector3 = v[i] - b.c
		if absf(d.dot(b.eje)) < 0.006 and (d - b.eje * d.dot(b.eje)).length() > b.r * 0.75 and d.length() < b.r * 1.08:
			var k := Vector3i((v[i] * 400.0).round())
			if not ring.has(k):
				ring[k] = i
	if ring.size() < N - 2:
		return false
	var ux: Vector3 = b.eje.cross(Vector3.UP).normalized()
	var uy: Vector3 = ux.cross(b.eje)
	var L: Array = ring.values()
	L.sort_custom(func(p, q): return atan2((v[p] - b.c).dot(uy), (v[p] - b.c).dot(ux)) < atan2((v[q] - b.c).dot(uy), (v[q] - b.c).dot(ux)))
	var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var co: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var n0 := v.size()
	var cen := Vector3.ZERO
	var med := Color(0, 0, 0, 0)
	for i in L:
		cen += v[i] / L.size()
		med += co[i] / float(L.size())
	# el orden de los triángulos sigue al resto de la malla (las caras de Godot van en sentido horario)
	var pt: Array = [cen]
	for i in L:
		pt.append(v[i])
	for j in pt.size():
		var d: Vector3 = pt[j] - cen
		v.append(pt[j])
		no.append(b.eje)
		uv.append(Vector2(d.dot(ux), -d.dot(uy)) / 1.7 + Vector2(0.37, 0.61))
		u2.append(u2[L[0]])
		co.append(med if j == 0 else co[L[j - 1]])
		tg.append_array([ux.x, ux.y, ux.z, 1.0])
	for j in L.size():
		ix.append_array([n0, n0 + 1 + j, n0 + 1 + (j + 1) % L.size()])
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = no; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_COLOR] = co; a[Mesh.ARRAY_TANGENT] = tg; a[Mesh.ARRAY_INDEX] = ix
	return true
