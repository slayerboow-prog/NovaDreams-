class_name ClipCuerpo
extends RefCounted
## Captura real de CUERPO ENTERO (todos los huesos del atleta, no solo las articulaciones del BodyRig).
## La prepara tools/mocap/cuerpo_entero.py. El avance por el suelo va aparte (`paso`): lo anda el jugador.

static var _cache := {}

var fps := 60.0
var n := 0
var huesos: PackedStringArray
var dur := 0.0
var de_pie := INF                 # desde cuándo está otra vez sobre los pies
var rumbo_fin := 0.0              # hacia dónde acaba mirando respecto al principio (rad)
var _q: Array[PackedFloat32Array] = []
var _pel := PackedVector3Array()
var _cam := PackedVector2Array()
var _pal := PackedVector2Array()      # palma apoyada (izquierda, derecha)
var _ded := PackedVector2Array()      # cierre de los dedos de cada mano: 0 estirados, 1 puño
var _ids := PackedInt32Array()

static func carga(id: String) -> ClipCuerpo:
	if _cache.has(id):
		return _cache[id]
	var c := lee("res://assets/mocap/cuerpo/%s.json" % id)
	_cache[id] = c
	return c

static func lee(ruta: String) -> ClipCuerpo:
	var c: ClipCuerpo = null
	if FileAccess.file_exists(ruta):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ruta))
		c = ClipCuerpo.new()
		c.fps = d.fps
		c.huesos = PackedStringArray(d.huesos)
		for f in d.q:
			c._q.append(PackedFloat32Array(f))
		for p in d.pelvis:
			c._pel.append(Vector3(p[0], p[1], p[2]))
		for p in d.camino:
			c._cam.append(Vector2(p[0], p[1]))
		for p in d.get("palma", []):
			c._pal.append(Vector2(p[0], p[1]))
		for p in d.get("dedos", []):
			c._ded.append(Vector2(p[0], p[1]))
		c.n = c._q.size()
		c.dur = (c.n - 1) / c.fps
		c.rumbo_fin = d.rumbo_fin
		c.de_pie = d.get("de_pie", INF)
	return c

## Lo que avanza entre dos instantes, en metros del modelo (x = su izquierda, z = delante).
func paso(t0: float, t1: float) -> Vector3:
	var a := _camino(t0)
	var b := _camino(t1)
	return Vector3(b.x - a.x, 0, b.y - a.y)

func palma(t: float) -> Vector2:
	return Vector2.ZERO if _pal.is_empty() else _pal[clampi(roundi(t * fps), 0, n - 1)]

## Cierre de los dedos en el instante t (sin datos: `si_no`).
func dedos(t: float, si_no: Vector2) -> Vector2:
	if _ded.is_empty():
		return si_no
	var x := clampf(t * fps, 0.0, n - 1.001)
	return _ded[int(x)].lerp(_ded[int(x) + 1], x - int(x))

func _camino(t: float) -> Vector2:
	var x := clampf(t * fps, 0.0, n - 1.001)
	return _cam[int(x)].lerp(_cam[int(x) + 1], x - int(x))

## Pone el esqueleto en el instante t con peso w. `suelo` = punto del suelo bajo el atleta;
## `rumbo` = hacia dónde miraba al empezar.
func aplica(sk: Skeleton3D, t: float, w: float, suelo: Vector3, rumbo: Vector3) -> void:
	if _ids.is_empty():
		for h in huesos:
			_ids.append(sk.find_bone(h))
	var x := clampf(t * fps, 0.0, n - 1.001)
	var i := int(x)
	var u := x - i
	var a := _q[i]
	var b := _q[i + 1]
	var W := sk.global_transform
	var esc := W.basis.get_scale().x
	var z := rumbo.normalized()
	var F := Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z)      # el modelo mira a +z
	for k in _ids.size():
		var o := k * 4
		var q := Quaternion(a[o], a[o + 1], a[o + 2], a[o + 3]).normalized().slerp(Quaternion(b[o], b[o + 1], b[o + 2], b[o + 3]).normalized(), u)
		var bi := _ids[k]
		if k == 0:      # pelvis: en el mundo
			var raiz := sk.get_bone_global_rest(sk.get_bone_parent(bi)).basis.orthonormalized()
			var meta := Transform3D(F * raiz * Basis(q), suelo + F * (_pel[i].lerp(_pel[i + 1], u) * esc))
			var act := W * sk.get_bone_global_pose(bi)
			act.basis = act.basis.orthonormalized()
			var m := act.interpolate_with(meta, w)
			sk.set_bone_global_pose(bi, Transform3D(W.basis.orthonormalized().inverse() * m.basis, W.affine_inverse() * m.origin))
		else:
			sk.set_bone_pose_rotation(bi, sk.get_bone_pose_rotation(bi).slerp(q, w))
