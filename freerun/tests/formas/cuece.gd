extends Node
## Convierte el cuerpo de energía (tools/formas/cuerpo_energia.py) en mallas del juego. --bin=… --dir=res://assets/formas/atleta
##   cuerpo.res: 0 el personaje · 1 trazos · 2 su cabeza      cabeza_nova.res: 0 máscara · 1 plumas
var f: FileAccess
func _ready() -> void:
	var bin := ""; var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bin="): bin = a.trim_prefix("--bin=")
		if a.begins_with("--dir="): dir = a.trim_prefix("--dir=")
	f = FileAccess.open(bin, FileAccess.READ)
	var m := ArrayMesh.new()
	_pieza(m, true); _pieza(m, false); _pieza(m, true)
	var c := ArrayMesh.new()
	_pieza(c, true); _pieza(c, false)
	print("GUARDA ", ResourceSaver.save(m, dir + "/cuerpo.res", ResourceSaver.FLAG_COMPRESS), ResourceSaver.save(c, dir + "/cabeza_nova.res", ResourceSaver.FLAG_COMPRESS), " ", m.get_surface_count(), " ", c.get_surface_count())
	get_tree().quit()
func _lee(k: int, n: int) -> PackedFloat32Array: return f.get_buffer(n * k * 4).to_float32_array()
func _pieza(m: ArrayMesh, campos: bool) -> void:
	var n := f.get_32(); var t := f.get_32()
	var v := _lee(3, n); var nr := _lee(3, n); var d := _lee(4 if campos else 2, n); var co := _lee(4, n); var w := _lee(4, n)
	var b := f.get_buffer(n * 16).to_int32_array(); var ix := f.get_buffer(t * 12).to_int32_array()
	var V: PackedVector3Array = []; var N: PackedVector3Array = []; var C: PackedColorArray = []; var U: PackedVector2Array = []
	for i in n:
		V.append(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2])); N.append(Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2])); C.append(Color(co[i * 4], co[i * 4 + 1], co[i * 4 + 2], co[i * 4 + 3]))
		if not campos: U.append(Vector2(d[i * 2], d[i * 2 + 1]))
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = w; a[Mesh.ARRAY_INDEX] = ix
	if campos: a[Mesh.ARRAY_CUSTOM0] = d
	else: a[Mesh.ARRAY_TEX_UV] = U
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if campos else 0)
