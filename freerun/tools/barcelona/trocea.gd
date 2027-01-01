extends SceneTree
## Abarata lo lejano (j_*.scn y el contorno) sin que se note:
## - el suelo, que viene en celdas sueltas, se cose y se le preparan niveles de detalle (el motor los usa cuando el cambio no llega a un píxel);
## - las piezas menudas de fachada (menos de MENUDO en su segunda medida: repisas, marcos, junquillos) van aparte, en trozos de 128 m que dejan de dibujarse lejos;
## - lo grande que venía en una sola malla se parte en bloques, para dibujar solo lo que queda delante de la cámara; los interiores no se dibujan desde lejos.
## uso: godot --headless --path . --script res://tools/barcelona/trocea.gd -- zona
const SUELO := ["pavi", "panot", "cesped", "suelo", "vorera", "arena", "gaudi", "llamborda", "ones", "pista", "vista", "roca"]
const MENUDO := 0.50
const TROZO := 128.0
const LADO := 512.0
const RARO := 34000      # un material con menos triángulos que esto en toda la zona va junto en el contorno: una orden de dibujo en vez de una por bloque
const POCO := 700        # y lo menudo de un trozo solo se aparta si compensa la orden de más
func _init() -> void:
	var d := "res://assets/barcelona/%s/" % OS.get_cmdline_user_args()[0]; var A := 0; var M := 0; var C := 0
	var L := Array(DirAccess.get_files_at(d)).filter(func(f): return f.ends_with(".scn") and (f.begins_with("j_") or f.begins_with("s_f_f"))); L.sort()      # el contorno, al final
	var total := {}; var R := {}
	for f: String in L:
		if f.begins_with("j_") and f != "j_base.scn":
			var e: Node = (load(d + f) as PackedScene).instantiate()
			if not e.has_meta("troceada"):
				for m: MeshInstance3D in e.find_children("*", "MeshInstance3D", true, false):
					for i in m.mesh.get_surface_count(): var n := String(m.mesh.surface_get_material(i).resource_name); total[n] = total.get(n, 0) + (m.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
			e.free()
	for f: String in L:
		var raiz: Node = (load(d + f) as PackedScene).instantiate()
		var fondo := f.begins_with("s_f_f"); var ya := raiz.has_meta("troceada")
		if ya and not (fondo and not R.is_empty()): raiz.free(); continue
		if ya:      # el contorno ya estaba partido: solo se renuevan los materiales sueltos
			for q in raiz.find_children("real_base_sueltos*", "", true, false): q.get_parent().remove_child(q); q.free()
		var partir := fondo or f == "j_base.scn"
		for mi: MeshInstance3D in (raiz.find_children("*", "MeshInstance3D", true, false) if not ya else []):
			var me := mi.mesh as ArrayMesh; var x := mi.transform; var padre := mi.get_parent(); var nombre := String(mi.name); var B := {}      # [bloque, clase] -> superficies
			for i in me.get_surface_count():
				var ar := me.surface_get_arrays(i); var mat := me.surface_get_material(i); var nom := String(mat.resource_name) if mat else "piedra"; var idx: PackedInt32Array = ar[Mesh.ARRAY_INDEX]; A += idx.size() / 3
				if not fondo and total.has(nom) and total[nom] < RARO and nom != "interior" and not "parkour" in nombre:
					if not R.has(nom): R[nom] = [mat, []]
					R[nom][1].append([ar, x]); continue
				var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var pos := PackedInt32Array(); pos.resize(v.size()); var de := {}      # vértices iguales de sitio
				for j in v.size():
					var k := Vector3i((v[j] * 200.0).round())
					if not de.has(k): de[k] = de.size()
					pos[j] = de[k]
				var suelo := nom in SUELO; var menudo := PackedByteArray(); var n := idx.size() / 3; var raizc := PackedInt32Array()
				if not suelo and not fondo and nom != "interior":
					var pa := PackedInt32Array(); pa.resize(de.size())
					for j in pa.size(): pa[j] = j
					for t in n:
						var a := pos[idx[t * 3]]; var b := pos[idx[t * 3 + 1]]; var c := pos[idx[t * 3 + 2]]
						while pa[a] != a: pa[a] = pa[pa[a]]; a = pa[a]
						while pa[b] != b: pa[b] = pa[pa[b]]; b = pa[b]
						if a != b: pa[b] = a
						while pa[c] != c: pa[c] = pa[pa[c]]; c = pa[c]
						if a != c: pa[c] = a
					var caja := {}; raizc.resize(v.size())
					for j in v.size():
						var a := pos[j]
						while pa[a] != a: a = pa[a]
						raizc[j] = a
						if caja.has(a): caja[a] = (caja[a] as AABB).expand(v[j])
						else: caja[a] = AABB(v[j], Vector3.ZERO)
					menudo.resize(v.size()); var ch := {}
					for a: int in caja:
						var s: Vector3 = (caja[a] as AABB).size; var m := [s.x, s.y, s.z]; m.sort(); ch[a] = m[1] < MENUDO or (m[2] < 1.3 and m[1] < 1.0)
					for j in v.size(): menudo[j] = int(ch[raizc[j]])
				var por := {}
				for t in n:
					var c := x * ((v[idx[t * 3]] + v[idx[t * 3 + 1]] + v[idx[t * 3 + 2]]) / 3.0); var ho := not menudo.is_empty() and menudo[idx[t * 3]] == 1; var cl := "menudo" if ho else "dentro" if nom == "interior" else ""
					var k := Vector2i(floori(c.x / TROZO), floori(c.z / TROZO)) if ho else Vector2i(floori(c.x / LADO), floori(c.z / LADO)) if partir and n > 6000 else Vector2i(9999, 0); var q := [k, cl]
					if not por.has(q): por[q] = PackedInt32Array()
					por[q].append_array(PackedInt32Array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]]))
				var resto := [Vector2i(9999, 0), ""]
				for q: Array in por.keys():
					if q[1] == "menudo" and por[q].size() / 3 < POCO:
						if not por.has(resto): por[resto] = PackedInt32Array()
						por[resto].append_array(por[q]); por.erase(q)
				for q: Array in por:
					if not B.has(q): B[q] = []
					B[q].append([mat, nom, _trozo(ar, por[q], pos if suelo else PackedInt32Array())]); M += por[q].size() / 3 if q[1] == "menudo" else 0
			for q: Array in B:
				var im := ImporterMesh.new()
				for s: Array in B[q]: im.add_surface(Mesh.PRIMITIVE_TRIANGLES, s[2], [], {}, s[0], s[1])
				if q[1] == "": im.generate_lods(25.0, 60.0, [])
				var o := MeshInstance3D.new(); o.name = nombre + ("" if q[0].x == 9999 else "_%d_%d" % [q[0].x, q[0].y]) + ("_" + String(q[1]) if q[1] != "" else ""); o.mesh = im.get_mesh(); o.transform = x; C += im.get_surface_count()
				if q[1] == "menudo": o.visibility_range_end = 120.0 + TROZO * 0.71
				elif q[1] == "dentro": o.visibility_range_end = 90.0 + LADO * 0.71
				mi.name = nombre + "_viejo"; padre.add_child(o); o.owner = raiz; o.name = String(o.name)
			padre.remove_child(mi); mi.free()
		if fondo and not R.is_empty():
			var im := ImporterMesh.new()
			for nom: String in R:
				var o := []; o.resize(Mesh.ARRAY_MAX); var vv := PackedVector3Array(); var nn := PackedVector3Array(); var cc := PackedColorArray(); var uu := PackedVector2Array(); var ii := PackedInt32Array()
				for z: Array in R[nom][1]:
					var ar: Array = z[0]; var b := vv.size(); var t: Transform3D = z[1]; var k: int = ar[Mesh.ARRAY_VERTEX].size()
					vv.append_array(t * (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array)); nn.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (ar[Mesh.ARRAY_NORMAL] as PackedVector3Array))
					var c := PackedColorArray(); c.resize(k); c.fill(Color.WHITE); cc.append_array(ar[Mesh.ARRAY_COLOR] if ar[Mesh.ARRAY_COLOR] != null and ar[Mesh.ARRAY_COLOR].size() == k else c)
					var u := PackedVector2Array(); u.resize(k); uu.append_array(ar[Mesh.ARRAY_TEX_UV] if ar[Mesh.ARRAY_TEX_UV] != null and ar[Mesh.ARRAY_TEX_UV].size() == k else u)
					for j: int in ar[Mesh.ARRAY_INDEX]: ii.append(j + b)
				o[Mesh.ARRAY_VERTEX] = vv; o[Mesh.ARRAY_NORMAL] = nn; o[Mesh.ARRAY_COLOR] = cc; o[Mesh.ARRAY_TEX_UV] = uu; o[Mesh.ARRAY_INDEX] = ii; im.add_surface(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, R[nom][0], nom)
			var o2 := MeshInstance3D.new(); o2.name = "real_base_sueltos"; o2.mesh = im.get_mesh(); raiz.add_child(o2); o2.owner = raiz; C += R.size()
		raiz.set_meta("troceada", true); var ps := PackedScene.new(); ps.pack(raiz)
		if ResourceSaver.save(ps, d + f, ResourceSaver.FLAG_COMPRESS) != OK: print("TROCEA MAL ", f)
		raiz.free()
	print("TROCEA ", d, " triángulos ", A, " · menudos ", M, " · superficies ", C); quit()
## Triángulos sueltos -> arrays propios. Con `pos` se cosen los vértices del mismo sitio y se promedian normal y color.
func _trozo(ar: Array, idx: PackedInt32Array, pos: PackedInt32Array) -> Array:
	var de := {}; var ni := PackedInt32Array(); ni.resize(idx.size()); var orden := PackedInt32Array(); var coser := not pos.is_empty()
	for i in idx.size():
		var o := pos[idx[i]] if coser else idx[i]
		if not de.has(o): de[o] = orden.size(); orden.append(idx[i])
		ni[i] = de[o]
	var s := []; s.resize(Mesh.ARRAY_MAX); s[Mesh.ARRAY_INDEX] = ni
	for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		if ar[c] == null or ar[c].size() == 0: continue
		var w = ar[c].duplicate(); w.resize(orden.size())
		for j in orden.size(): w[j] = ar[c][orden[j]]
		s[c] = w
	if coser and ar[Mesh.ARRAY_NORMAL] != null:
		var nn := PackedVector3Array(); nn.resize(orden.size())
		for i in idx.size(): nn[ni[i]] += (ar[Mesh.ARRAY_NORMAL] as PackedVector3Array)[idx[i]]
		for j in nn.size(): nn[j] = nn[j].normalized() if nn[j].length() > 0.01 else Vector3.UP
		s[Mesh.ARRAY_NORMAL] = nn
	return s
