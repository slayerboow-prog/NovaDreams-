extends SceneTree
## Muestra de acabado de Ruinas Olvidadas: dos rincones hechos con el motor y los materiales del juego.
## No es el mapa ni se incluye en el juego. Uso: OUT=carpeta godot --rendering-driver opengl3 --script muestra.gd
var root3: Node3D
var cam: Camera3D
var n := 0
var shots := [["calle", Vector3(0.4, 2.3, 9.5), Vector3(-0.5, 4.3, -14), 62.0], ["pozo", Vector3(9.5, 6.4, 11.4), Vector3(-2.5, 3.6, -7), 72.0]]
var i := -1

func _process(_d: float) -> bool:
	n += 1
	if n % 45 == 2:
		i += 1
		if i >= shots.size():
			quit()
			return false
		if root3 != null:
			root3.free()
		root3 = Node3D.new()
		root.add_child(root3)
		if i == 0:
			calle()
		else:
			pozo()
		cam = Camera3D.new()
		cam.fov = shots[i][3]
		cam.far = 600.0
		root3.add_child(cam)
		cam.look_at_from_position(shots[i][1], shots[i][2])
		cam.make_current()
	if n % 45 == 0 and i >= 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("OUT"), shots[i][0]])
		print(shots[i][0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	return false

func env(top: Color, hor: Color, amb: Color, ae: float, fog: Color, fd: float, sun: Color, se: float, rot: Vector3) -> void:
	var e := Environment.new()
	var s := ProceduralSkyMaterial.new()
	s.sky_top_color = top
	s.sky_horizon_color = hor
	s.ground_horizon_color = hor
	s.ground_bottom_color = hor.darkened(0.3)
	var sk := Sky.new()
	sk.sky_material = s
	e.sky = sk
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = amb
	e.ambient_light_energy = ae
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.6
	e.fog_enabled = true
	e.fog_light_color = fog
	e.fog_density = fd
	e.fog_sky_affect = 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.08
	var w := WorldEnvironment.new()
	w.environment = e
	root3.add_child(w)
	var d := DirectionalLight3D.new()
	d.light_color = sun
	d.light_energy = se
	d.rotation_degrees = rot
	d.shadow_enabled = true
	d.directional_shadow_max_distance = 90.0
	d.shadow_blur = 1.2
	root3.add_child(d)

func omni(p: Vector3, c: Color, e: float, r: float) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = c
	o.light_energy = e
	o.omni_range = r
	root3.add_child(o)

func flat(c: Color, em := 0.0, a := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, a)
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if em > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em
	if a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func mesh(ms: Mesh, m: Material, p: Vector3, r := Vector3.ZERO) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = ms
	o.material_override = m
	o.position = p
	o.rotation = r
	root3.add_child(o)
	return o

## Toldo: tela a rayas que hace bolsa y cae por los bordes
func awning(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, sag := 0.7) -> void:
	for band in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nn := 14
		for u in nn:
			if u % 4 / 2 != band:
				continue
			for v in 8:
				for t: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var x := (u + t.x) / nn
					var y := (v + t.y) / 8.0
					var p := a.lerp(b, x).lerp(d.lerp(c, x), y)
					p.y -= sag * sin(PI * x) * sin(PI * y) + 0.05 * sin(x * 19.0 + y * 7.0)
					st.add_vertex(p)
		st.generate_normals()
		mesh(st.commit(), flat(col if band == 0 else Color(0.93, 0.85, 0.7)), Vector3.ZERO)

func window(k: RuinsKit, p: Vector3, s: float, lit := false) -> void:
	k.bevel_box(p + Vector3(s * 0.02, 0, 0), Vector3(0.24, 1.5, 1.05), "ru_dark", 0, false, 0.02)
	mesh(box(Vector3(0.06, 1.25, 0.8)), flat(Color(0.95, 0.55, 0.22), 0.5) if lit else flat(Color(0.1, 0.07, 0.05)), p + Vector3(s * 0.13, 0, 0))
	k.bevel_box(p + Vector3(s * 0.12, -0.84, 0), Vector3(0.42, 0.16, 1.4), "ru_stone", 0, false, 0.03)
	k.bevel_box(p + Vector3(s * 0.1, 0.86, 0), Vector3(0.36, 0.22, 1.4), "ru_stone", 0, false, 0.03)
	for q in 3:
		k.cyl(p + Vector3(s * 0.18, 0, -0.26 + q * 0.26), 0.028, 1.3, "bark", false, Basis(), 6)

func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func pot(k: RuinsKit, p: Vector3, s: float, plant: bool) -> void:
	k.cyl(p + Vector3.UP * 0.05 * s, 0.24 * s, 0.1 * s, "ru_red", false, Basis(), 14)
	k.blob(p + Vector3.UP * 0.4 * s, Vector3(0.36, 0.38, 0.36) * s, "ru_red", s, 0.02, 9, 14)
	k.cyl(p + Vector3.UP * 0.8 * s, 0.2 * s, 0.16 * s, "ru_red", false, Basis(), 14)
	if plant:
		k.bush(p + Vector3.UP * 0.75 * s, 0.7 * s, s * 7.0)

## Casa a un lado de la calle: s = -1 izquierda, 1 derecha
func house(k: RuinsKit, s: float, z0: float, z1: float, h: float, m: String, door: float) -> void:
	var x := 2.9 * s
	k.slab(Vector3(x, 0, z0), Vector3(x + 7.0 * s, h, z1), m, false, 0.1)
	k.slab(Vector3(x - 0.14 * s, 0, z0 + 0.05), Vector3(x + 1.0 * s, 0.75, z1 - 0.05), "ru_big", false, 0.08)
	k.slab(Vector3(x - 0.18 * s, h - 0.1, z0 - 0.08), Vector3(x + 0.4 * s, h + 0.2, z1 + 0.08), "ru_stone", false, 0.05)
	k.slab(Vector3(x, h + 0.2, z0 + 0.1), Vector3(x + 0.35 * s, h + 0.85, z1 - 0.1), m, false, 0.06)
	var zz := z0 + 0.7
	while zz < z1 - 0.3:
		k.cyl(Vector3(x - 0.3 * s, h - 0.55, zz), 0.1, 0.9, "bark", false, Basis(Vector3.BACK, PI * 0.5), 8)
		zz += 0.95
	if door != 0.0:
		var p := Vector3(x, 0, door)
		k.slab(p + Vector3(-0.1 * s, 0, -0.75), p + Vector3(0.1 * s, 2.0, 0.75), "ru_dark", false, 0.02)
		k.arch(p + Vector3(-0.08 * s, 2.0, 0), 0.75, 0.5, "ru_stone", 0.34, 90.0, 9)
		var ds := CylinderMesh.new()
		ds.top_radius = 0.75
		ds.bottom_radius = 0.75
		ds.height = 0.24
		mesh(ds, flat(Color(0.13, 0.08, 0.05)), p + Vector3(0, 2.0, 0), Vector3(0, 0, PI * 0.5))
		for q in 5:
			k.bevel_box(p + Vector3(-0.13 * s, 1.0, -0.56 + q * 0.28), Vector3(0.08, 1.95, 0.25), "bark", 0, false, 0.02)
		k.slab(p + Vector3(-0.7 * s, 0, -1.0), p + Vector3(0, 0.18, 1.0), "ru_floor", false, 0.05)

func calle() -> void:
	env(Color(0.2, 0.44, 0.78), Color(0.98, 0.83, 0.62), Color(0.7, 0.7, 0.8), 0.8, Color(0.98, 0.82, 0.6), 0.0035, Color(1.0, 0.85, 0.62), 1.55, Vector3(-50, 124, 0))
	var k := RuinsKit.new(root3, "G")
	k.chunk_size = 500.0
	k.slab(Vector3(-40, -0.5, -60), Vector3(40, 0, 20), "ru_floor", false, 0.0)
	house(k, -1, -1, 6.5, 6.2, "ru_red", 3.6)
	house(k, -1, -8.4, -1.2, 4.6, "ru_wall", -5.4)
	house(k, -1, -17, -8.6, 7.8, "ru_red", -12.5)
	house(k, 1, -4.6, 7.5, 5.0, "ru_wall", 0.0)
	house(k, 1, -11.5, -4.8, 7.4, "ru_red", -8.4)
	house(k, 1, -20, -11.7, 5.4, "ru_wall", -15.0)
	house(k, -1, -27, -17.2, 5.6, "ru_wall", -21.0)
	house(k, 1, -29, -20.2, 8.2, "ru_red", -24.0)
	for q: Array in [[-2.9, 4.4, 5.3, 1, true], [-2.9, 4.4, 1.0, 1, false], [-2.9, 3.3, -3.0, 1, false], [-2.9, 5.6, -10.4, 1, true], [-2.9, 5.6, -14.6, 1, false], [2.9, 3.4, 3.4, -1, false], [2.9, 3.4, -2.6, -1, true], [2.9, 5.4, -6.4, -1, false], [2.9, 5.4, -10.0, -1, true], [2.9, 3.7, -13.4, -1, false], [2.9, 6.0, -22.0, -1, true]]:
		window(k, Vector3(q[0], q[1], q[2]), q[3], q[4])
	# vigas de lado a lado y arco de contrafuerte: la ruta alta
	for q: Array in [[4.1, -1.9], [4.1, -7.0], [4.9, -16.0]]:
		k.pipe(Vector3(-3.1, q[0], q[1]), Vector3(3.1, q[0], q[1]), 0.13, "bark", false)
	k.arch(Vector3(0, 3.1, -18.4), 2.5, 1.5, "ru_stone", 0.75, 0.0, 13)
	k.slab(Vector3(-2.9, 5.95, -19.2), Vector3(2.9, 6.5, -17.6), "ru_wall", false, 0.08)
	awning(Vector3(-2.9, 4.3, -2.0), Vector3(2.9, 4.2, -2.0), Vector3(2.9, 4.0, -6.9), Vector3(-2.9, 4.2, -6.9), Color(0.7, 0.18, 0.1))
	awning(Vector3(-2.9, 5.2, -11.5), Vector3(2.9, 5.0, -11.5), Vector3(2.9, 5.0, -15.9), Vector3(-2.9, 5.2, -15.9), Color(0.13, 0.36, 0.55))
	awning(Vector3(2.85, 2.9, 4.9), Vector3(2.85, 2.9, 1.7), Vector3(1.2, 2.2, 1.7), Vector3(1.2, 2.2, 4.9), Color(0.82, 0.52, 0.12), 0.12)
	for z: float in [4.8, 1.8]:
		k.pipe(Vector3(1.24, 0, z), Vector3(1.24, 2.2, z), 0.045, "bark", false)
	k.slab(Vector3(1.4, 0, 2.0), Vector3(2.6, 0.95, 4.6), "bark", false, 0.05)
	for q in 7:
		k.blob(Vector3(1.75 + (q % 2) * 0.45, 1.05, 2.3 + q * 0.33), Vector3(0.17, 0.15, 0.17), "ru_gold" if q % 3 else "ru_red", q, 0.08, 6, 10)
	pot(k, Vector3(-2.35, 0, 1.9), 1.2, true)
	pot(k, Vector3(-2.1, 0, 0.9), 0.85, false)
	pot(k, Vector3(2.3, 0, -3.4), 1.3, true)
	pot(k, Vector3(-2.4, 0, -7.2), 1.0, false)
	pot(k, Vector3(2.35, 0, -10.9), 1.1, true)
	k.bevel_box(Vector3(-2.1, 0.45, -1.9), Vector3(1.0, 0.9, 1.0), "bark", 12, false, 0.05)
	k.bevel_box(Vector3(-2.2, 0.35, -3.1), Vector3(0.8, 0.7, 0.8), "bark", -20, false, 0.05)
	k.rubble(Vector3(2.0, 0, -13.0), 1.3, 9, 4, "ru_wall")
	k.palm(Vector3(-4.2, 0, -30.5), 11.0, 2.0)
	k.palm(Vector3(5.6, 0, -33.0), 9.0, 5.0)
	# Torre del Vigía al fondo
	k.slab(Vector3(-6.5, 0, -52), Vector3(4.5, 14, -42), "ru_big", false, 0.2)
	k.slab(Vector3(-7.0, 14, -52.5), Vector3(5.0, 14.7, -41.5), "ru_stone", false, 0.15)
	k.slab(Vector3(-5.3, 14.7, -51), Vector3(3.3, 22, -43), "ru_red", false, 0.15)
	k.slab(Vector3(-5.8, 22, -51.5), Vector3(3.8, 22.6, -42.5), "ru_stone", false, 0.15)
	for a: Array in [[-4.6, -44.0], [2.6, -44.0], [-4.6, -50.0], [2.6, -50.0]]:
		k.column(Vector3(a[0], 22.6, a[1]), 4.4, 0.42)
	k.slab(Vector3(-5.8, 27, -51.5), Vector3(3.8, 27.9, -42.5), "ru_gold", false, 0.2)
	var sun := CylinderMesh.new()
	sun.top_radius = 1.9
	sun.bottom_radius = 1.9
	sun.height = 0.25
	mesh(sun, flat(Color(1.0, 0.8, 0.35), 2.2), Vector3(-1, 24.8, -46), Vector3(PI * 0.5, 0, 0))
	for h: float in [4.5, 9.0, 17.6]:
		k.arch(Vector3(-1, h, -41.9 if h < 14.0 else -42.9), 0.8, 0.5, "ru_stone", 0.4)
	k.commit()
	omni(Vector3(-2.0, 4.3, 5.2), Color(1.0, 0.62, 0.3), 0.5, 4.0)
	# arena arrastrada contra los muros
	for q: Array in [[-3.0, 5.0, 1.6], [3.0, -1.0, 2.0], [-3.0, -9.5, 2.4], [3.0, -17.0, 2.2]]:
		var sp := SphereMesh.new()
		sp.radius = 1.0
		sp.height = 2.0
		var o := mesh(sp, flat(Color(0.66, 0.5, 0.32)), Vector3(q[0], -0.02, q[1]))
		o.scale = Vector3(0.8, 0.22, q[2])
	npc(Vector3(-0.6, 0.0, 2.6), PI + 0.15)

func npc(p: Vector3, r: float) -> void:
	var a := NpcActor.new()
	a.position = p
	root3.add_child(a)
	var g := RandomNumberGenerator.new()
	g.seed = 5
	if a.build(g):
		a.rotation.y = r
		for q in 12:
			a.animate(1.4, 0.05)

func pozo() -> void:
	env(Color(0.05, 0.05, 0.08), Color(0.12, 0.09, 0.07), Color(0.62, 0.56, 0.6), 0.5, Color(0.5, 0.36, 0.22), 0.006, Color(1.0, 0.86, 0.6), 1.7, Vector3(-62, 38, 0))
	var k := RuinsKit.new(root3, "G")
	k.chunk_size = 500.0
	for s: float in [-1.0, 1.0]:
		# fondo y laterales por plantas con cornisa, friso y pilastras
		for f in 2:
			var y := f * 12.0
			for part: Array in [[-13.0, -2.6], [2.6, 13.0]]:
				if s < 0:
					k.slab(Vector3(part[0], y, -14.5), Vector3(part[1], y + 9.6, -13), "ru_wall", false, 0.05)
					k.slab(Vector3(-14.5, y, part[0]), Vector3(-13, y + 9.6, part[1]), "ru_wall", false, 0.05)
			if s < 0:
				k.slab(Vector3(-13, y + 5.6, -14.5), Vector3(13, y + 9.6, -13.05), "ru_wall", false, 0.05)
				k.slab(Vector3(-14.5, y + 5.6, -13), Vector3(-13.05, y + 9.6, 13), "ru_wall", false, 0.05)
				k.slab(Vector3(-13.2, y + 9.6, -13.6), Vector3(13, y + 10.6, -12.7), "ru_glyph_on" if f == 0 else "ru_glyph", false, 0.04)
				k.slab(Vector3(-13.6, y + 9.6, -13.2), Vector3(-12.7, y + 10.6, 13), "ru_glyph", false, 0.04)
				k.portal(Vector3(0, y, -12.9), 3.4, 4.6, 0.9, "ru_stone", f == 0)
				k.portal(Vector3(-12.9, y, 0), 3.4, 4.6, 0.9, "ru_stone", f == 0, 90.0)
				for q: float in [-9.4, -5.6, 5.6, 9.4]:
					k.column(Vector3(q, y, -12.2), 9.6, 0.55)
					k.column(Vector3(-12.2, y, q), 9.6, 0.55)
			if s < 0:
				k.slab(Vector3(-14.5, y + 10.6, -14.5), Vector3(13, y + 12, -13), "ru_wall", false, 0.05)
				k.slab(Vector3(-14.5, y + 10.6, -13), Vector3(-13, y + 12, 13), "ru_wall", false, 0.05)
			# galería: losa con ménsulas y canto dorado
			k.slab(Vector3(-13, y - 0.55, -13), Vector3(13, y, -9.6), "ru_floor", false, 0.05)
			k.slab(Vector3(-13, y - 0.55, -9.6), Vector3(-9.6, y, 13), "ru_floor", false, 0.05)
			k.slab(Vector3(-9.7, y - 0.42, -9.72), Vector3(13, y - 0.14, -9.5), "ru_gold", false, 0.02)
			k.slab(Vector3(-9.72, y - 0.42, -9.7), Vector3(-9.5, y - 0.14, 13), "ru_gold", false, 0.02)
			for q in 7:
				k.slab(Vector3(-8 + q * 3.4, y - 1.5, -12.9), Vector3(-7.4 + q * 3.4, y - 0.55, -10.2), "ru_stone", false, 0.1)
				k.slab(Vector3(-12.9, y - 1.5, -8 + q * 3.4), Vector3(-10.2, y - 0.55, -7.4 + q * 3.4), "ru_stone", false, 0.1)
	k.slab(Vector3(13, -30, -14.5), Vector3(14.5, 34, 13), "ru_wall", false, 0.05)
	k.slab(Vector3(8.4, -0.55, -9.6), Vector3(13, 0, 13), "ru_floor", false, 0.05)
	k.slab(Vector3(8.3, -0.42, -9.6), Vector3(8.5, -0.14, 13), "ru_gold", false, 0.02)
	k.slab(Vector3(9.6, 11.45, -9.6), Vector3(13, 12, 2), "ru_floor", false, 0.05)
	k.slab(Vector3(9.5, 11.58, -9.6), Vector3(9.7, 11.86, 2), "ru_gold", false, 0.02)
	for q: float in [-7.0, -2.6, 1.8]:
		k.column(Vector3(12.2, 0, q), 11.4, 0.55)
	k.slab(Vector3(-14.5, -30, -14.5), Vector3(13, -0.5, -13), "ru_big", false, 0.05)
	k.slab(Vector3(-14.5, -30, -13), Vector3(-13, -0.5, 13), "ru_big", false, 0.05)
	k.slab(Vector3(-14.5, -31, -14.5), Vector3(14.5, -30, 13), "ru_dark", false, 0.05)
	k.slab(Vector3(-14.5, 22, -14.5), Vector3(13, 34, -13), "ru_wall", false, 0.05)
	k.slab(Vector3(-14.5, 22, -13), Vector3(-13, 34, 13), "ru_wall", false, 0.05)
	for y: float in [0.0, 12.0]:
		k.slab(Vector3(-3, y - 0.5, -20), Vector3(3, y + 6, -19), "ru_dark", false, 0.05)
		k.slab(Vector3(-20, y - 0.5, -3), Vector3(-19, y + 6, 3), "ru_dark", false, 0.05)
		for q: float in [-2.7, 2.2]:
			k.slab(Vector3(q, y - 0.5, -19), Vector3(q + 0.5, y + 6, -14.4), "ru_dark", false, 0.05)
			k.slab(Vector3(-19, y - 0.5, q), Vector3(-14.4, y + 6, q + 0.5), "ru_dark", false, 0.05)
		k.slab(Vector3(-2.7, y - 0.5, -19), Vector3(2.7, y, -14.4), "ru_floor", false, 0.05)
		k.slab(Vector3(-19, y - 0.5, -2.7), Vector3(-14.4, y, 2.7), "ru_floor", false, 0.05)
		k.slab(Vector3(-2.7, y + 5.6, -19), Vector3(2.7, y + 6, -14.4), "ru_dark", false, 0.05)
		k.slab(Vector3(-19, y + 5.6, -2.7), Vector3(-14.4, y + 6, 2.7), "ru_dark", false, 0.05)
	# el Eje: tambores tallados y plataforma
	for q in 9:
		k.cyl(Vector3(0, -13 + q * 4.4, 0), 1.75 if q % 2 else 1.68, 4.3, "ru_glyph_on" if q == 4 or q == 6 else "ru_stone", false, Basis(), 24)
		k.cyl(Vector3(0, -10.85 + q * 4.4, 0), 1.95, 0.28, "ru_gold", false, Basis(), 24)
	k.cyl(Vector3(0, -0.3, 0), 6.6, 0.6, "ru_floor", false, Basis(), 40)
	k.cyl(Vector3(0, -0.36, 0), 6.75, 0.3, "ru_gold", false, Basis(), 40)
	k.cyl(Vector3(0, -1.5, 0), 4.4, 1.9, "ru_big", false, Basis(), 28)
	for a in 8:
		var d := Vector3(sin(a * PI / 4), 0, cos(a * PI / 4))
		k.pipe(d * 6.2 + Vector3.DOWN * 0.7, d * 1.9 + Vector3.DOWN * 5.2, 0.2, "ru_bronze", false)
	# anillos con dientes, rodillos y cadenas: se ve qué los mueve
	for y: float in [0.0, 12.0]:
		for a in 40:
			var t := a * TAU / 40
			var d := Vector3(sin(t), 0, cos(t))
			k.box_basis(d * 8.3 + Vector3.UP * (y - 0.3), Vector3(1.36, 0.5, 0.8), Basis(Vector3.UP, t), "ru_bronze", false)
			k.box_basis(d * 8.3 + Vector3.UP * (y - 0.02), Vector3(1.36, 0.08, 0.5), Basis(Vector3.UP, t), "ru_gold", false)
			if a % 2 == 0:
				k.box_basis(d * 8.85 + Vector3.UP * (y - 0.3), Vector3(0.5, 0.36, 0.5), Basis(Vector3.UP, t), "ru_gold", false)
		for d: Vector3 in [Vector3.LEFT, Vector3.FORWARD]:
			var side := d.cross(Vector3.UP)
			k.slab(d * 7.0 + side * 1.0 + Vector3.UP * (y - 0.32), d * 10.2 - side * 1.0 + Vector3.UP * (y + 0.02), "ru_floor", false, 0.04)
	for q: Array in [[-6.4, -6.4], [6.4, -6.4], [-6.4, 6.4]]:
		for l in 34:
			k.box_basis(Vector3(q[0], -7 + l * 0.95, q[1]), Vector3(0.36, 0.8, 0.12), Basis(Vector3.UP, (l % 2) * PI * 0.5), "ru_bronze", false)
	# canal del agua con pilastras y caída
	k.slab(Vector3(-13, 7.5, -12.0), Vector3(6.5, 7.8, -10.6), "ru_stone", false, 0.05)
	k.slab(Vector3(-13, 7.8, -10.8), Vector3(6.5, 8.35, -10.6), "ru_stone", false, 0.04)
	for q: float in [-7.6, -1.9, 3.8]:
		k.arch(Vector3(q, 5.4, -11.3), 1.7, 1.2, "ru_stone", 0.5)
		k.slab(Vector3(q - 2.95, 0, -11.9), Vector3(q - 2.15, 7.5, -10.7), "ru_stone", false, 0.05)
	k.commit()
	var wm := flat(Color(0.35, 0.78, 1.0), 0.35, 0.72)
	wm.roughness = 0.08
	mesh(box(Vector3(19.4, 0.1, 0.9)), wm, Vector3(-3.2, 8.12, -11.3))
	for q in 5:
		var o := mesh(box(Vector3(0.12, 21, 0.24 + 0.1 * (q % 2))), flat(Color(0.45, 0.78, 1.0), 0.25, 0.55), Vector3(6.6 + q * 0.05, -2.4, -11.75 + q * 0.23))
		o.rotation.z = 0.004 * q
	# fuego en las galerías y haz que entra por el óculo
	for p: Vector3 in [Vector3(-9.4, 0, -11.3), Vector3(-11.3, 0, -9.0), Vector3(-11.3, 0, 6.0), Vector3(9.6, 0, -11.0), Vector3(-11.3, 12, -9.0), Vector3(8.0, 12, -11.3)]:
		var kk := RuinsKit.new(root3, "b")
		kk.cyl(p + Vector3.UP * 0.55, 0.12, 1.1, "ru_bronze", false)
		kk.cyl(p + Vector3.UP * 1.2, 0.42, 0.24, "ru_gold", false, Basis(), 16)
		kk.commit()
		for q in 3:
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 0.22 - q * 0.05
			c.height = 0.6 + q * 0.25
			mesh(c, flat(Color(1.0, 0.45 + q * 0.18, 0.1 + q * 0.1), 2.6), p + Vector3(sin(q * 2.2) * 0.08, 1.55 + q * 0.06, cos(q * 2.2) * 0.08))
		omni(p + Vector3(0.6, 2.0, 0.6), Color(1.0, 0.55, 0.22), 2.4, 9.0)
	for q: float in [0.0, 60.0, 120.0]:
		var qm := QuadMesh.new()
		qm.size = Vector2(7.0, 44.0)
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0))
		g.set_color(1, Color(0, 0, 0))
		g.add_point(0.5, Color(0.2, 0.165, 0.1))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		var m := flat(Color.WHITE)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = gt
		m.disable_fog = true
		var o := mesh(qm, m, Vector3(-4.6, 18, -2.0))
		o.basis = Basis(Vector3.BACK, 0.3) * Basis(Vector3.UP, deg_to_rad(q))
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	omni(Vector3(0, -2.5, -16.5), Color(1.0, 0.5, 0.2), 0.1, 3.0)
	for y: float in [0.0, 12.0]:
		omni(Vector3(0, y + 3.0, -17), Color(1.0, 0.58, 0.26), 1.6, 5.0)
		omni(Vector3(-17, y + 3.0, 0), Color(1.0, 0.58, 0.26), 1.6, 5.0)
	omni(Vector3(4, -9, -8), Color(0.25, 0.6, 1.0), 2.4, 16.0)
	omni(Vector3(0, 10, 4), Color(1.0, 0.84, 0.6), 1.6, 20.0)
	npc(Vector3(2.6, 0.0, 3.6), 2.6)
