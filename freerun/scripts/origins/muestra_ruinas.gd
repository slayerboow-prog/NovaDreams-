class_name MuestraRuinas
extends Node3D
## MUESTRA DE ACABADO (nivel 2) de Ruinas Olvidadas: una plaza de la ciudad antigua. No forma parte del juego:
## solo sale en la página de prueba (scenes/prueba_ruinas.tscn). Los datos los genera tools/muestra_ruinas;
## tools/muestra_ruinas/cocer.gd los deja ya troceados en assets/ruinas (mallas .res y texturas importadas).

const RAMPAS := [[1.2, 14.5, 13.35, 0.2, 3.4], [1.2, 4.9, 6.05, 0.2, 3.4], [-0.5, -15.5, -21.2, 3.25, 4.2]]
const DIR := "res://shaders/ruinas/"
var man := {}
var dir := ""
var tris := 0
var sun_dir := Vector3.UP
var derrumbe: Derrumbe
var _rotos := {}          # "vano.trozo" -> [[malla, material de la obra]]
var grupos := {}          # vanos que caen: número -> cuerpo con sus mallas y sus cajas
var _mat := {}
var optimo := false       # trozos de CELDA metros con niveles de detalle automáticos
const CELDA := 22.0

func tex(f: String, mip := true) -> Texture2D:
	if dir.begins_with("res://"):
		return RuinasPaquete.trae(dir + "/tex/" + f)
	var im := Image.load_from_file(dir + "/tex/" + f)
	if mip:
		im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func build(d: String) -> void:
	dir = d
	if ResourceLoader.exists(d + "/plaza.res"):
		_montar(RuinasPaquete.trae(d + "/plaza.res"))
		return
	man = JSON.parse_string(FileAccess.get_file_as_string(d + "/plaza.json"))
	sun_dir = Vector3(man.sun[0], man.sun[1], man.sun[2])
	var f := FileAccess.open(d + "/plaza.bin", FileAccess.READ)
	for e in man.mats:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var rd := func(k: String) -> PackedByteArray:
			f.seek(int(e[k][0]))
			return f.get_buffer(int(e[k][1]))
		arr[Mesh.ARRAY_VERTEX] = vecs(rd.call("P"), 3)
		arr[Mesh.ARRAY_NORMAL] = vecs(rd.call("N"), 3)
		arr[Mesh.ARRAY_TEX_UV] = vecs(rd.call("UV"), 2)
		arr[Mesh.ARRAY_INDEX] = rd.call("T").to_int32_array()
		var cb: PackedByteArray = rd.call("C")
		var kb: PackedByteArray = rd.call("K")
		var col := PackedColorArray()
		var u2 := PackedVector2Array()
		col.resize(int(e.nv))
		u2.resize(int(e.nv))
		for i in int(e.nv):                     # máscaras: UV2.x = tono (entero) + revoco, UV2.y = suciedad, COLOR.a = musgo
			var q := i * 4
			col[i] = Color8(cb[q], cb[q + 1], cb[q + 2], kb[q + 3])
			u2[i] = Vector2(kb[q + 2] / 8 + kb[q] / 255.0 * 0.98, kb[q + 1] / 255.0)
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV2] = u2
		var n: String = e.name
		if n != "veg":
			arr[Mesh.ARRAY_TANGENT] = tangents(arr)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if "." in n:
			var id := n.get_slice("#", 1)
			if not _rotos.has(id):
				_rotos[id] = []
			_rotos[id].append([am, n.get_slice("#", 0)])
			continue
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = am
		tris += int(e.nt)
		if "#" in n:
			grupo(int(n.get_slice("#", 1))).add_child(mi)
			n = n.get_slice("#", 0)
		else:
			add_child(mi)
		if n in ["m_cliff", "iron", "ground", "floor"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = material(n)
	if optimo:
		_optimizar()
	_trozos()
	if not man.has("seco"):
		_agua(tex("ruido.png"))
	_colision()

func material(n: String) -> Material:
	if _mat.has(n):
		return _mat[n]
	# nombre: textura, tinte, gris, variación, relieve
	var D := {
		"wall": ["brick", Vector3(1.2, 1.02, 0.79), 0.35, 0.0, 1.0], "rubble": ["rubble", Vector3(1.18, 0.95, 0.68), 0.2, 0.0, 1.2],
		"trim": ["trim", Vector3(0.95, 0.88, 0.76), 0.4, 0.34, 0.8], "floor": ["trim", Vector3(0.95, 0.86, 0.72), 0.45, 0.42, 0.9],
		"ground": ["ground", Vector3(1.25, 1.06, 0.8), 0.2, 0.0, 1.0], "roof": ["roof", Vector3(1.55, 1.15, 0.92), 0.15, 0.75, 0.5],
		"under": ["roof", Vector3(0.5, 0.4, 0.35), 0.0, 0.0, 0.5], "wood": ["wood", Vector3(0.82, 0.70, 0.56), 0.35, 0.6, 1.0],
		"blue": ["wood", Vector3(0.42, 1.0, 1.35), 0.75, 0.5, 1.0], "iron": ["wood", Vector3(0.22, 0.2, 0.2), 0.8, 0.0, 0.5],
		"m_cliff": ["m_cliff", Vector3(1.75, 0.98, 0.62), 0.25, 0.0, 1.3], "m_vase": ["m_vase", Vector3(0.62, 0.42, 0.28), 0.3, 0.3, 1.0], "m_boulder": ["m_boulder", Vector3(1.1, 0.95, 0.78), 0.2, 0.0, 1.0],
	}
	var ruido := tex("ruido.png")
	var m := ShaderMaterial.new()
	if n == "veg":
		m.shader = load(DIR + "hoja.gdshader")
		m.set_shader_parameter("tex", tex("veg.png"))
	elif n == "cloth":
		m.shader = load(DIR + "tela.gdshader")
		m.set_shader_parameter("ruido", ruido)
	elif n == "dark":
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color(0.022, 0.017, 0.013)
		_mat[n] = sm
		return sm
	else:
		var s: Array = D.get(n, [n, Vector3.ONE, 0.0, 0.0, 1.0])
		m.shader = load(DIR + "piedra.gdshader")
		m.set_shader_parameter("ta", tex(s[0] + "_c.jpg"))
		m.set_shader_parameter("na", tex(s[0] + "_n.png"))
		m.set_shader_parameter("tinte", s[1])
		m.set_shader_parameter("gris", s[2])
		m.set_shader_parameter("vari", s[3])
		m.set_shader_parameter("bump", s[4])
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("agua_y", global_position.y + float(man.water))
		m.set_shader_parameter("suave", {"trim": 0.45, "floor": 0.4, "roof": 0.15, "wall": 0.15}.get(n, 0.0))
		if n == "wall":
			m.set_shader_parameter("capa", 1.0)
			m.set_shader_parameter("tb", tex("plaster_c.jpg"))
			m.set_shader_parameter("nb", tex("plaster_n.png"))
	_mat[n] = m
	return m

## Lo ya cocido: mallas troceadas, con versiones ligeras; aquí solo se colocan.
func cocer(ruta: String) -> void:
	var r := Resource.new()
	var pz := []
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if derrumbe and derrumbe.is_ancestor_of(mi):
			continue
		var gr := -1
		for g in grupos:
			if mi.get_parent() == grupos[g]:
				gr = g
		pz.append([_chica(mi.mesh), _mat.find_key(mi.material_override), gr, mi.cast_shadow, mi.visibility_range_begin, mi.visibility_range_end])
		assert(pz[-1][1] != null)
	var ro := {}
	for id in _rotos:
		ro[id] = _rotos[id].map(func(p): return [_chica(p[0]), p[1]])
	r.set_meta("piezas", pz)
	r.set_meta("rotos", ro)
	var mm := man.duplicate()
	mm.erase("mats")
	r.set_meta("man", mm)
	print("cocida ", pz.size(), " piezas, ", ro.size(), " trozos: ", error_string(ResourceSaver.save(r, ruta, ResourceSaver.FLAG_COMPRESS)))

static func _chica(m: Mesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)      # sin comprimir atributos: en muros curvos al sol salían sombras falsas
	if (m as ArrayMesh).surface_get_array_index_len(0) > 300 and a[Mesh.ARRAY_TANGENT] != null:
		im.generate_lods(60.0, 25.0, [])
	return im.get_mesh()

func _montar(r: Resource) -> void:
	man = r.get_meta("man").duplicate(true)      # (copia: la obra se vuelve a levantar desde el mismo recurso)
	sun_dir = Vector3(man.sun[0], man.sun[1], man.sun[2])
	_rotos = r.get_meta("rotos").duplicate(true)
	for p in r.get_meta("piezas"):
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = material(p[1])
		mi.cast_shadow = p[3]
		mi.visibility_range_begin = p[4]
		mi.visibility_range_end = p[5]
		tris += (p[0] as ArrayMesh).surface_get_array_index_len(0) / 3
		(self if int(p[2]) < 0 else grupo(int(p[2]))).add_child(mi)
	_trozos()
	_colision()

## Parte cada malla por celdas, para no dibujar lo que queda fuera de la vista, y le da versiones ligeras para lejos.
func _optimizar() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var a := (mi.mesh as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var veg := String(mi.name).begins_with("veg")
		var celda := CELDA if mi.get_parent() == self else 1000.0
		if String(mi.name).begins_with("m_cliff"):
			celda = 40.0
		var cel := {}
		var paso := 6 if veg else 3                  # una carta son dos triángulos
		for i in range(0, ix.size(), paso):
			var c: Vector3 = v[ix[i]]
			var k := Vector2i(floori(c.x / celda), floori(c.z / celda))
			if not cel.has(k):
				cel[k] = PackedInt32Array()
			for j in paso:
				cel[k].append(ix[i + j])
		for k in cel:
			var o := []
			o.resize(Mesh.ARRAY_MAX)
			var mapa := {}
			var idx := PackedInt32Array()
			var viejos := PackedInt32Array()
			for q in cel[k]:
				if not mapa.has(q):
					mapa[q] = viejos.size()
					viejos.append(q)
				idx.append(mapa[q])
			for t in Mesh.ARRAY_MAX:
				if a[t] == null or t == Mesh.ARRAY_INDEX:
					continue
				var w: int = 4 if t == Mesh.ARRAY_TANGENT else 1
				var d = a[t].duplicate()
				d.resize(viejos.size() * w)
				for q in viejos.size():
					for h in w:
						d[q * w + h] = a[t][viejos[q] * w + h]
				o[t] = d
			o[Mesh.ARRAY_INDEX] = idx
			if veg:
				_hojas(mi, o)
				continue
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, o)
			im.generate_lods(60.0, 25.0, [])
			_pieza(mi, im.get_mesh())
		mi.queue_free()

## Lo que se rompe va aparte: trozos macizos en manos de Derrumbe.
func _trozos() -> void:
	if not man.has("trozos"):
		return
	derrumbe = Derrumbe.new()
	add_child(derrumbe)
	for c in man.get("columnas", []):
		derrumbe.columna(c, float(c.pie[1]) + 0.02)
	var mats := {}
	for t in man.trozos:
		var l := []
		for p in _rotos.get("%d.%d" % [t.v, t.c], []):
			var n: String = p[1]
			if not mats.has(n):
				var m: ShaderMaterial = material("rubble" if n == "core" else n).duplicate()
				m.set_shader_parameter("fijo", 1.0)
				if n == "core":
					m.set_shader_parameter("vari", 0.5)
					m.set_meta("sombra", true)
				mats[n] = m
			l.append([p[0], mats[n]])
		derrumbe.trozo(t, l)
	derrumbe.cerrar()

func _pieza(de: MeshInstance3D, m: Mesh) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = de.material_override
	n.cast_shadow = de.cast_shadow
	de.get_parent().add_child(n)
	return n

## Hojas: cerca, todas; lejos, una de cada tres, más grande, para que la copa siga igual de llena.
func _hojas(de: MeshInstance3D, o: Array) -> void:
	var corte := 24.0
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	var n := _pieza(de, m)
	n.visibility_range_end = corte
	var v: PackedVector3Array = o[Mesh.ARRAY_VERTEX].duplicate()
	var ix: PackedInt32Array = o[Mesh.ARRAY_INDEX]
	var j := PackedInt32Array()
	for c in range(0, ix.size(), 18):
		var p := {}
		for q in 6:
			p[ix[c + q]] = true
			j.append(ix[c + q])
		var med := Vector3.ZERO
		for q in p:
			med += v[q] / p.size()
		for q in p:
			v[q] = med + (v[q] - med) * 1.62
	var l := o.duplicate()
	l[Mesh.ARRAY_VERTEX] = v
	l[Mesh.ARRAY_INDEX] = j
	var m2 := ArrayMesh.new()
	m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l)
	var f := _pieza(de, m2)
	f.visibility_range_begin = corte

## Bytes crudos a PackedVector2/3Array sin recorrerlos: se les pone la cabecera de Variant.
func vecs(b: PackedByteArray, n: int) -> Variant:
	var h := PackedByteArray()
	h.resize(8)
	h.encode_u32(0, TYPE_PACKED_VECTOR3_ARRAY if n == 3 else TYPE_PACKED_VECTOR2_ARRAY)
	h.encode_u32(4, b.size() / (4 * n))
	h.append_array(b)
	return bytes_to_var(h)

func tangents(arr: Array) -> PackedFloat32Array:
	var st := SurfaceTool.new()
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		a2[k] = arr[k]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	st.create_from(am, 0)
	st.generate_tangents()
	return st.commit_to_arrays()[Mesh.ARRAY_TANGENT]

func _agua(ruido: Texture2D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := float(man.water)
	var xs := range(-50, 51)
	var zs := [6.55, 6.8, 7.1, 7.6, 8.4, 9.7, 11.0, 11.8, 12.3, 12.6, 12.85]
	for x in xs:
		for z in zs:
			var d: float = minf(z - 6.55, 12.85 - z) / 3.2
			var esp := 0.0
			for cx in [-13.6, 13.5]:
				esp = maxf(esp, 1.0 - Vector2(x - cx, (z - 7.0) * 0.9).length() / 2.2)
			st.set_color(Color(d, maxf(esp, 0.0), 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, y, z))
	var w := zs.size()
	for i in xs.size() - 1:
		for j in w - 1:
			var a := i * w + j
			for k in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "agua.gdshader")
	m.set_shader_parameter("ondas", tex("ondas.png"))
	m.set_shader_parameter("ruido", ruido)
	mi.material_override = m
	add_child(mi)
	# caños que caen al canal desde las bocas del muelle
	for cx in [-13.6, 13.5]:
		var s2 := SurfaceTool.new()
		s2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 9:
			var t := i / 8.0
			for u in 2:
				s2.set_uv(Vector2(u, t))
				s2.set_normal(Vector3(0, 0.3, 1).normalized())
				s2.add_vertex(Vector3(cx + (u - 0.5) * (1.45 - 0.15 * t), lerpf(-1.05, y - 0.02, t * t), 6.55 + 0.75 * t))
		for i in 8:
			for k in [0, 1, 2, 2, 1, 3]:
				s2.add_index(i * 2 + k)
		var c := MeshInstance3D.new()
		c.mesh = s2.commit()
		var cm := ShaderMaterial.new()
		cm.shader = load(DIR + "chorro.gdshader")
		cm.set_shader_parameter("ruido", ruido)
		c.material_override = cm
		add_child(c)

func grupo(i: int) -> AnimatableBody3D:
	if not grupos.has(i):
		grupos[i] = AnimatableBody3D.new()
		grupos[i].sync_to_physics = false
		add_child(grupos[i])
	return grupos[i]

## El vano cede: se vence por un lado y se hunde en el foso.
func caer(i: int) -> void:
	var g := grupo(i)
	for c in g.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", true)
	var x := float(man.vanos[i][0])
	var s := 1.0 if i % 2 else -1.0
	var giro := func(k: float):
		var t := 1.15 * k
		var y: float = -minf(4.9 * t * t, 4.35 + 0.25 * (i % 3))
		var a: float = minf(t * t * 0.5, 0.42) * s
		g.transform = Transform3D(Basis(Vector3.RIGHT, a * 0.6) * Basis(Vector3.BACK, a), Vector3(0, y, 0)) * Transform3D.IDENTITY
		var piv := Vector3(x, -1, 0)
		g.transform.origin += piv - g.transform.basis * piv
	create_tween().tween_method(giro, 0.0, 1.0, 1.15)

func _colision() -> void:
	var b := StaticBody3D.new()
	add_child(b)
	var rampas: Array = man.get("rampas", RAMPAS)
	for c in man.col:
		if rampas.any(func(r): return absf(c[0] - r[0]) < 0.3 and c[3] <= r[4] + 0.3 and -c[1] > minf(r[1], r[2]) - 0.3 and -c[1] < maxf(r[1], r[2]) + 0.3):
			continue              # los peldaños los sustituye la rampa
		var s := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(absf(c[3]), absf(c[5]), absf(c[4]))
		s.shape = bx
		s.position = Vector3(c[0], c[2], -c[1])
		s.rotation.y = c[6]
		if c.size() > 8 and derrumbe and derrumbe.vanos.has(int(c[7])):
			var sb := StaticBody3D.new()
			sb.add_child(s)
			add_child(sb)
			derrumbe.pisar(int(c[7]), int(c[8]), sb)
		elif c.size() > 7:
			grupo(int(c[7])).add_child(s)
		else:
			b.add_child(s)
	for p in man.get("macizos", []):                # fustes, escalones redondos y estatuas: con su forma, no en caja
		var mc := CollisionShape3D.new()
		var mp := ConvexPolygonShape3D.new()
		var mq := PackedVector3Array()
		for q in p:
			mq.append(Vector3(q[0], q[1], q[2]))
		mp.points = mq
		mc.shape = mp
		b.add_child(mc)
	# rampas invisibles en los escalones: (x, z del pie, z de arriba, alto, ancho)
	for r in rampas:
		var cs := CollisionShape3D.new()
		var cp := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for sx in [-0.5, 0.5]:
			pts.append_array([Vector3(r[0] + sx * r[4], 0, r[1]), Vector3(r[0] + sx * r[4], 0, r[2]), Vector3(r[0] + sx * r[4], r[3], r[2])])
		cp.points = pts
		cs.shape = cp
		b.add_child(cs)

## Cielo escaneado, sol y tono. La luz indirecta ya va horneada con este mismo cielo.
func ambiente(e: Environment, sun: DirectionalLight3D) -> void:
	var sky := Sky.new()
	var pm := ShaderMaterial.new()
	var s := Shader.new()
	s.code = "shader_type sky;\nuniform sampler2D t : filter_linear, repeat_enable;\nuniform float g = 0.0;\nvoid sky() { vec2 u = SKY_COORDS; vec3 c = texture(t, vec2(u.x + g, min(u.y, 0.497))).rgb; c = min(c, vec3(6.0)); float h = 1.0 - smoothstep(0.0, 0.16, EYEDIR.y); c = pow(c, vec3(0.78)) * vec3(1.0, 1.12, 1.12); c = mix(c, vec3(dot(c, vec3(0.2, 0.7, 0.1))), 0.12); COLOR = mix(c, vec3(0.72, 0.78, 0.82), max(h * 0.5, 1.0 - smoothstep(-0.03, 0.03, EYEDIR.y))); }"
	pm.shader = s
	var im := (load(dir + "/tex/cielo.hdr") as Texture2D).get_image() if dir.begins_with("res://") else Image.load_from_file(dir + "/tex/cielo.exr") if FileAccess.file_exists(dir + "/tex/cielo.exr") else Image.load_from_file(dir + "/tex/cielo.hdr")
	pm.set_shader_parameter("t", ImageTexture.create_from_image(im))
	pm.set_shader_parameter("g", 0.5 - float(man.sky_az) / TAU - (0.5 + atan2(sun_dir.x, -sun_dir.z) / TAU))
	sky.sky_material = pm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	# Luz contenida: la piedra al sol no se quema y las sombras pesan (relleno de cielo bajo también en
	# piedra, hoja y tela: cielo_e, cielo y la EMISSION de cada shader)
	e.ambient_light_energy = 0.75
	e.background_energy_multiplier = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.tonemap_exposure = 0.59
	e.fog_enabled = true
	e.fog_light_color = Color(0.72, 0.76, 0.78)
	e.fog_density = 0.0022
	e.fog_aerial_perspective = 0.3
	e.fog_sky_affect = 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_hdr_threshold = 1.3
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.03
	e.adjustment_saturation = 0.93
	sun.look_at_from_position(sun_dir * 50.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.89, 0.74)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 48.0
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 1.4
	sun.shadow_bias = 0.09
