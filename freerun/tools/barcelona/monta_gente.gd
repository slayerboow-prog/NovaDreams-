extends Node
## Personas de gente.py (binario) -> pN.res (malla de cerca, malla de lejos y huesos por fotograma).   -- --de=carpeta
func _ready() -> void:
	var de := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--de="): de = a.substr(5)
	for n in 10:
		var f := StreamPeerBuffer.new()
		f.data_array = FileAccess.get_file_as_bytes("%s/p%d.bin" % [de, n])
		var sal := {}
		for cual: String in ["cerca", "lejos"]:
			var nv := f.get_32()
			var nt := f.get_32()
			var fl := func(c: int) -> PackedFloat32Array: return (f.get_data(c * 4)[1] as PackedByteArray).to_float32_array()
			var v: PackedFloat32Array = fl.call(nv * 3)
			var no: PackedFloat32Array = fl.call(nv * 3)
			var u: PackedFloat32Array = fl.call(nv * 2)
			var bi: PackedByteArray = f.get_data(nv * 4)[1]
			var bw: PackedByteArray = f.get_data(nv * 4)[1]
			var re: PackedFloat32Array = fl.call(nv)
			var t := (f.get_data(nt * 12)[1] as PackedByteArray).to_int32_array()
			var V := PackedVector3Array()
			var N := PackedVector3Array()
			var U := PackedVector2Array()
			var CO := PackedColorArray()
			for i in nv:
				V.append(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]))
				N.append(Vector3(no[i * 3], no[i * 3 + 1], no[i * 3 + 2]).normalized())
				U.append(Vector2(u[i * 2], u[i * 2 + 1]))
				CO.append(Color(1, 1, 1, re[i]))
			for i in range(0, t.size(), 3):          # Godot: caras en el sentido de las agujas del reloj
				var q := t[i + 1]
				t[i + 1] = t[i + 2]
				t[i + 2] = q
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = V
			a[Mesh.ARRAY_NORMAL] = N
			a[Mesh.ARRAY_TEX_UV] = U
			a[Mesh.ARRAY_COLOR] = CO
			a[Mesh.ARRAY_CUSTOM0] = bi
			a[Mesh.ARRAY_CUSTOM1] = bw
			a[Mesh.ARRAY_INDEX] = t
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
			sal[cual] = m
		var nf := f.get_32()
		var nh := f.get_32()
		var im := Image.create_from_data(nh, nf, false, Image.FORMAT_RGBAF, f.get_data(nf * nh * 16)[1])
		var h := Resource.new()
		h.set_meta("cerca", sal.cerca)
		h.set_meta("lejos", sal.lejos)
		h.set_meta("huesos", im)
		var ruta := "res://assets/barcelona/gente/p%d.res" % n
		ResourceSaver.save(h, ruta, ResourceSaver.FLAG_COMPRESS)
		print("GENTE ", n, " ", im.get_size(), " %.0f kB" % (FileAccess.get_file_as_bytes(ruta).size() / 1000.0))
	get_tree().quit()
