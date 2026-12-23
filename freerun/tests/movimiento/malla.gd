class_name MallaMedida
extends RefCounted
## Mide la MALLA que se ve, no el esqueleto de control: aplica los huesos a una muestra de vértices de cada
## pieza (zapatilla, pantalón, piel, camiseta) y devuelve sus posiciones reales en el mundo.

var sk: Skeleton3D
var piezas := {}                 # nombre -> Array de [vértice, huesos, pesos]
var _binds := {}                 # nombre -> Array de Transform3D por bind y su hueso

func _init(h: HumanModel, por_pieza := 260) -> void:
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
				if tela < 0.3:                 # la tela suelta la mueve su simulación después de esta lectura: se juzga en imagen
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
