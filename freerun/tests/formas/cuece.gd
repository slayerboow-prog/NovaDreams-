extends Node
## Convierte el cuerpo de energía (tools/formas/cuerpo_energia.py) en una malla del juego. --bin=… --res=…
func _ready() -> void:
	var bin := ""; var res := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bin="): bin = a.trim_prefix("--bin=")
		if a.begins_with("--res="): res = a.trim_prefix("--res=")
	var f := FileAccess.open(bin, FileAccess.READ)
	var n := f.get_32(); var t := f.get_32()
	var lee := func(k: int) -> PackedFloat32Array: return f.get_buffer(n * k * 4).to_float32_array()
	var v: PackedFloat32Array = lee.call(3); var nr: PackedFloat32Array = lee.call(3)
	var c4: PackedFloat32Array = lee.call(4); var co: PackedFloat32Array = lee.call(4); var w: PackedFloat32Array = lee.call(4)
	var b := f.get_buffer(n * 16).to_int32_array(); var ix := f.get_buffer(t * 12).to_int32_array()
	var V: PackedVector3Array = []; var N: PackedVector3Array = []; var C: PackedColorArray = []
	for i in n:
		V.append(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2])); N.append(Vector3(nr[i * 3], nr[i * 3 + 1], nr[i * 3 + 2]))
		C.append(Color(co[i * 4], co[i * 4 + 1], co[i * 4 + 2], co[i * 4 + 3]))
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_CUSTOM0] = c4
	a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = w; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	print("GUARDA ", ResourceSaver.save(m, res, ResourceSaver.FLAG_COMPRESS), " ", n, " ", t)
	get_tree().quit()
