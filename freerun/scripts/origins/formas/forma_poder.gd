class_name FormaPoder
extends Node3D
## LAS FORMAS de ORIGINS (idea y láminas de Sebastián): al usar una habilidad escondida el cuerpo se transforma.
##   ANCESTRAL: manos de oro, hilos de luz por los pliegues, cintas doradas alrededor y ojos que dejan rastro dorado.
##   OSCURA: hilos violeta, tinta negra que sale de los hombros, trozos flotando y ojos que dejan rastro negro.
## La ropa es la que lleve puesta, y reacciona: su logo se enciende y echa chispas, y sus costuras y bordes brillan.
##   NOVA (súper nova): la mezcla de las dos, 50 % y 50 %. Obsidiana con filamentos de oro, cresta de fuego y cintas de los dos colores.
## Cada una tiene dos modos: BASE (se le ve la cara y la ropa) y DOMINADO (todo el cuerpo es energía, sin rostro).
## Va por encima del atleta (una capa de material): no cambia su modelo, su ropa ni su física, y al apagarla todo vuelve a como estaba.
##   var f := FormaPoder.pon(game); f.transforma(FormaPoder.ANCESTRAL); … f.domina(); … f.apaga()
enum { NINGUNA, ANCESTRAL, OSCURA, NOVA }
const TRAMOS := [["pelvis", "spine_02"], ["spine_02", "neck_01"], ["neck_01", "Head"], ["upperarm_l", "lowerarm_l"], ["lowerarm_l", "hand_l"],
	["upperarm_r", "lowerarm_r"], ["lowerarm_r", "hand_r"], ["thigh_l", "calf_l"], ["calf_l", "foot_l"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"]]
const DIR := "res://shaders/formas/"
const RASTRO := 0.62                       # s que dura el rastro de los ojos
const ORO := Color(0.95, 0.52, 0.13)      # oro oscuro
const VIOLETA := Color(0.56, 0.13, 1.0)
const HIST := 12                           # puntos del pasado del cuerpo que siguen las cintas
const HIST_S := 0.045                      # s entre punto y punto

## Cuánto se ve cada capa de fuera en el modo dominado: [llama, hilos pegados, hilos medios, hilos lejanos]
const FUERA := {1: [0.26, 0.20, 0.20, 0.16], 2: [0.55, 0.16, 0.22, 0.18], 3: [0.40, 0.14, 0.18, 0.15]}
static var _ruido_t: ImageTexture
var rig: BodyRig
var sk: Skeleton3D
var forma := NINGUNA
var k := 0.0                               # 0..1 cuánto cuerpo está transformado
var meta := 0.0
var dom := 0.0                             # 0 base · 1 dominado
var dom_meta := 0.0
var dura := 0.55                           # lo que tarda en cubrirlo
var _mats: Array[ShaderMaterial] = []
var _mallas: Array[MeshInstance3D] = []
var _llamas: Array[ShaderMaterial] = []
var _cuerpo: MeshInstance3D                # el personaje hecho de energía (modo dominado y súper nova)
var _cabeza: MeshInstance3D                # la cabeza especial de la súper nova: máscara y plumas
var _em: ShaderMaterial
var _tz: ShaderMaterial                    # trazos colocados sobre la anatomía
var _nada: ShaderMaterial
var _lm: ShaderMaterial                    # láminas de la cabeza (solo súper nova)
var _tapados: Array = []                   # [malla, si se veía] mientras la figura la sustituye
var _brote := 9.0
var _logos: Array = []                     # de cada logo: {cpu, base: Transform en spine_03, pts}
var _motas: CPUParticles3D
var _chispas: CPUParticles3D
var _jirones: CPUParticles3D
var _luz: OmniLight3D
var _luz_pie: OmniLight3D
var _onda: MeshInstance3D
var _aura: MeshInstance3D
var _cintas: MeshInstance3D
var _haz: MeshInstance3D
var _cresta: MeshInstance3D
var _nebula: MeshInstance3D                # la cabeza de la materia oscura
var _rendijas: Array[MeshInstance3D] = []  # los ojos encendidos de las fusiones
var _fuente: MeshInstance3D
var _suelo: MeshInstance3D
var _rocas: MultiMeshInstance3D
var _roca_d: Array = []
var _roca_c := Vector3.ZERO
var _am: ShaderMaterial
var _cm: ShaderMaterial
var _hm: ShaderMaterial
var _sm: ShaderMaterial
var _hist: Array = []                      # [[pelvis, eje, lateral], …] del más nuevo al más viejo
var _hist_t := 0.0
var _onda_t := 9.0
var _ojos: Array = []                      # {off | hueso, pts: [[pos, edad]], malla}
var _rast_m: ShaderMaterial
var _brillos: Array[MeshInstance3D] = []
var _t := 0.0
var _piso := Vector3.ZERO
var _piso_n := Vector3.UP
var _piso_d := 9.0
var _estela_antes := true
var _rng := RandomNumberGenerator.new()

static func pon(game: Node) -> FormaPoder:
	var f := FormaPoder.new()
	f.name = "FormaPoder"
	f.rig = game.rig
	game.add_child(f)
	return f

static func ruido() -> ImageTexture:
	if _ruido_t == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.008
		fn.fractal_octaves = 6
		var im := fn.get_seamless_image(512, 512)
		im.generate_mipmaps()
		_ruido_t = ImageTexture.create_from_image(im)
	return _ruido_t

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + n + ".gdshader")
	return m

func _pieza(malla: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

func _ready() -> void:
	top_level = true
	process_priority = 900                                 # después de que el cuerpo se haya movido
	sk = rig.human.skeleton
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n == "cejas" or mi.mesh == null or n.begins_with("@"):
			continue
		var m := _mat("cuerpo")
		m.set_shader_parameter("ruido", ruido())
		m.set_shader_parameter("pieza", {"piel": 0, "camiseta": 1, "pantalon": 2, "zapatillas": 3, "pelo": 4, "ojos": 5}.get(n, 0))
		var fm := "res://assets/formas/%s/%s.png" % ["sebas" if rig.human.pro else "atleta", n]
		if ResourceLoader.exists(fm): m.set_shader_parameter("mapa", load(fm))
		if n == "pelo":
			var om := mi.get_active_material(0) as ShaderMaterial
			if om != null and om.get_shader_parameter("hebras") != null:
				m.set_shader_parameter("hebras", om.get_shader_parameter("hebras"))
				m.set_shader_parameter("con_hebras", 1.0)
		m.set_shader_parameter("delante", {"camiseta": 0.17, "pantalon": 0.05, "pelo": 0.035, "ojos": 0.01}.get(n, 0.004))
		_mats.append(m)
		_mallas.append(mi)
		if n in ["camiseta", "pantalon"]: _lee_prenda(mi, m)
	_monta_cuerpo()
	_motas = _nube(620, 1.35, "mota", 0.024)
	_chispas = _nube(320, 0.8, "chispa", 0.013)
	_jirones = _nube(240, 1.15, "jiron", 0.30)
	_luz = OmniLight3D.new()
	_luz.omni_range = 5.5
	_luz.light_energy = 0.0
	_luz.shadow_enabled = false
	add_child(_luz)
	_luz_pie = _luz.duplicate()
	_luz_pie.omni_range = 3.2
	add_child(_luz_pie)
	var es := SphereMesh.new()
	es.radial_segments = 40; es.rings = 20
	_onda = _pieza(es, _mat("onda"))
	_am = _mat("aura"); _am.set_shader_parameter("ruido", ruido())
	_aura = _pieza(QuadMesh.new(), _am)
	_aura.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	_cm = _mat("cinta"); _cm.set_shader_parameter("ruido", ruido())
	_cintas = _pieza(_malla_cintas(), _cm)
	_cintas.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	_hm = _mat("haz"); _hm.set_shader_parameter("ruido", ruido())
	var qh := PlaneMesh.new(); qh.orientation = PlaneMesh.FACE_Z; qh.subdivide_depth = 20
	_haz = _pieza(qh, _hm)
	_haz.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
	var nm := _mat("nebulosa"); nm.set_shader_parameter("ruido", ruido()); nm.render_priority = 5
	_nebula = _pieza(QuadMesh.new(), nm)
	_nebula.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	for i in 2:
		var om3 := _mat("ojo"); om3.render_priority = 6
		om3.set_shader_parameter("ruido", ruido()); om3.set_shader_parameter("azar", i * 0.43)
		var qo := QuadMesh.new(); qo.subdivide_width = 14
		_rendijas.append(_pieza(qo, om3))
		_rendijas[i].custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	var crm := _mat("cresta"); crm.set_shader_parameter("ruido", ruido())
	_cresta = _pieza(_malla_cresta(), crm)
	_cresta.custom_aabb = AABB(Vector3(-1, 1, -1), Vector3(2, 2, 2))
	var fm2 := _mat("fuente"); fm2.set_shader_parameter("ruido", ruido())
	var qf := PlaneMesh.new(); qf.orientation = PlaneMesh.FACE_Z
	_fuente = _pieza(qf, fm2)
	_fuente.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	_sm = _mat("suelo"); _sm.set_shader_parameter("ruido", ruido())
	var ps := PlaneMesh.new(); ps.size = Vector2.ONE
	_suelo = _pieza(ps, _sm)
	_haz_rocas()
	_rast_m = _mat("rastro")
	var oj := sk.find_child("ojos", true, false) as MeshInstance3D
	var hb := sk.find_bone("Head")
	var c := oj.mesh.get_aabb().get_center() if oj != null else Vector3(0, 1.62, 0.09)
	var ancho := oj.mesh.get_aabb().size.x * 0.5 - 0.016 if oj != null else 0.032
	for lado: float in [-1.0, 1.0]:
		_ojos.append({"off": sk.get_bone_global_rest(hb).affine_inverse() * (c + Vector3(ancho * lado, 0.0, 0.016)), "pts": [], "malla": _tira()})
		_brillos.append(_pieza(QuadMesh.new(), _mat("destello")))
	for n: String in ["hand_l", "hand_r", "foot_l", "foot_r"]:
		_ojos.append({"hueso": n, "pts": [], "malla": _tira()})

func _monta_cuerpo() -> void:
	var piel := sk.find_child("piel", true, false) as MeshInstance3D
	var ruta := "res://assets/formas/%s/cuerpo.res" % ("sebas" if rig.human.pro else "atleta")
	if piel == null or not ResourceLoader.exists(ruta): return
	_cuerpo = MeshInstance3D.new()
	_cuerpo.name = "CuerpoEnergia"
	_cuerpo.mesh = load(ruta)
	_cuerpo.skin = piel.skin
	_cuerpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cuerpo.visible = false
	piel.get_parent().add_child(_cuerpo)
	_cuerpo.transform = piel.transform
	_cuerpo.skeleton = piel.skeleton
	_em = _mat("energia")
	_em.set_shader_parameter("ruido", ruido())
	_cuerpo.set_surface_override_material(0, _em)
	_tz = _mat("trazo"); _tz.set_shader_parameter("ruido", ruido())
	_cuerpo.set_surface_override_material(1, _tz)
	_cuerpo.set_surface_override_material(2, _em)
	_lm = _mat("lamina"); _lm.set_shader_parameter("ruido", ruido())
	var calco: Texture2D = load("res://assets/formas/calco_nova.png")      # las líneas de la cabeza de la súper nova (tools/formas/calco.py)
	_lm.set_shader_parameter("calco", calco); _em.set_shader_parameter("calco", calco)
	_cabeza = _cuerpo.duplicate() as MeshInstance3D
	_cabeza.name = "CabezaNova"
	_cabeza.mesh = load(ruta.replace("cuerpo.res", "cabeza_nova.res"))
	piel.get_parent().add_child(_cabeza)
	_cabeza.skeleton = piel.skeleton
	_cabeza.set_surface_override_material(0, _em)
	_cabeza.set_surface_override_material(1, _lm)
	_nada = _mat("nada")
	# por fuera: llamas pegadas a la silueta y tres marañas de hilos sueltos, cada una más lejos del cuerpo
	var ant := _em
	for q: Array in [["llama", 0.045, 0.0], ["hebras", 0.016, 0.0], ["hebras", 0.040, 0.37], ["hebras", 0.075, 0.71]]:
		var l := _mat(q[0])
		l.set_shader_parameter("ruido", ruido())
		l.set_shader_parameter("grosor" if q[0] == "llama" else "alto", q[1])
		l.set_shader_parameter("capa", q[2])
		_llamas.append(l)
		ant.next_pass = l
		ant = l

## Cambia a la persona por la figura de energía, o la devuelve
func _sustituye(si: bool) -> void:
	if _cuerpo == null or _cuerpo.visible == si: return
	_cuerpo.visible = si
	_cabeza.visible = si and forma == NOVA
	_cuerpo.set_surface_override_material(2, _em if forma == ANCESTRAL else _nada)      # súper nova: otra cabeza · oscura: una nebulosa
	if si:
		_brote = 0.0
		for n: Node in sk.get_children():                       # la boca cuelga de su propio nudo
			if n is Node3D and not (n is MeshInstance3D):
				_tapados.append([n, (n as Node3D).visible]); (n as Node3D).visible = false
		for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
			if mi != _cuerpo and mi != _cabeza and not (String(mi.name) == "pelo" and forma == ANCESTRAL):      # su pelo se queda, encendido
				_tapados.append([mi, mi.visible]); mi.visible = false
	else:
		for q: Array in _tapados:
			if is_instance_valid(q[0]): (q[0] as Node3D).visible = q[1]
		_tapados.clear()

func _exit_tree() -> void:
	_sustituye(false)
	if is_instance_valid(_cuerpo): _cuerpo.queue_free(); _cabeza.queue_free()

## Lo que la prenda ya tiene: logo, dónde va y costuras. Se lee de su propio material, así vale para la que lleve puesta.
func _lee_prenda(mi: MeshInstance3D, m: ShaderMaterial) -> void:
	var t := mi.get_active_material(0) as ShaderMaterial
	if t == null: return
	if t.get_shader_parameter("mapa_m") != null: m.set_shader_parameter("mapa_m", t.get_shader_parameter("mapa_m"))
	var lg := t.get_shader_parameter("logo") as Texture2D
	if lg == null: return
	m.set_shader_parameter("logo", lg)
	var bord := float(t.get_shader_parameter("bordado") if t.get_shader_parameter("bordado") != null else 0.0)
	m.set_shader_parameter("bordado", bord)
	for q: Array in [["pecho", "zona_p"], ["espalda", "zona_e"]]:
		var z: Variant = t.get_shader_parameter(q[0])
		if not (z is Vector4): continue
		m.set_shader_parameter(q[1], z)
		_chispas_logo(mi, lg, z, bord > 0.5)

## Un surtidor de chispas con la forma del logo, pegado al pecho o a la espalda
func _chispas_logo(mi: MeshInstance3D, lg: Texture2D, z: Vector4, bord: bool) -> void:
	var a := mi.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var c := Vector2(z.x, z.y)
	var mejor := -1; var md := INF
	for i in range(0, ix.size(), 3):
		var d := (uv[ix[i]] + uv[ix[i + 1]] + uv[ix[i + 2]]).distance_squared_to(c * 3.0)
		if d < md: md = d; mejor = i
	if mejor < 0 or md > 0.01: return
	var i0 := ix[mejor]; var i1 := ix[mejor + 1]; var i2 := ix[mejor + 2]
	var e1 := uv[i1] - uv[i0]; var e2 := uv[i2] - uv[i0]
	var det := e1.x * e2.y - e1.y * e2.x
	if absf(det) < 1e-12: return
	var p1 := v[i1] - v[i0]; var p2 := v[i2] - v[i0]
	var du := (p1 * e2.y - p2 * e1.y) / det                     # metros por unidad de UV, a lo ancho y a lo alto
	var dv := (p2 * e1.x - p1 * e2.x) / det
	var q := c - uv[i0]
	var o := v[i0] + du * q.x + dv * q.y
	var fuera := Vector3(0, 0, signf(o.z - sk.get_bone_global_rest(sk.find_bone("spine_03")).origin.z))
	var alto := z.z * ((z.w if z.w > 0.0 else 0.43) if bord else 1.0)
	var im := lg.get_image()
	if im.is_compressed(): im.decompress()
	var pts: PackedVector3Array = []
	for i in 900:
		if pts.size() >= 90: break
		var x := _rng.randf(); var y := _rng.randf()
		var px := im.get_pixel(int(x * (im.get_width() - 1)), int(y * (im.get_height() - 1)))
		if (px.a if bord else px.r) > 0.5: pts.append(du * (x - 0.5) * z.z + dv * (y - 0.5) * alto + fuera * 0.015)
	if pts.is_empty(): return
	var cpu := _nube(70, 0.55, "chispa", 0.011)
	cpu.direction = (fuera + Vector3.UP * 0.5).normalized()
	cpu.spread = 48.0
	cpu.initial_velocity_min = 0.35; cpu.initial_velocity_max = 1.5
	cpu.gravity = Vector3(0, -2.6, 0)
	cpu.emission_points = pts
	_logos.append({"cpu": cpu, "base": sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse() * Transform3D(Basis(), o)})

func _tira() -> MeshInstance3D:
	var mi := _pieza(ImmediateMesh.new(), _rast_m)
	mi.extra_cull_margin = 50.0
	mi.visible = true
	return mi

## Las cintas: una sola malla; el sombreado las enrolla y las mueve. fuerza_min dice cuáles salen ya en el modo base.
func _malla_cintas() -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = 11
	# radio, altura 0..1, vueltas (/2), inclinación, desde qué fuerza
	var L := [[0.60, 0.26, 0.55, 0.64, 0.0], [0.70, 0.40, 0.50, 0.40, 0.0], [0.56, 0.13, 0.60, 0.60, 0.0], [0.58, 0.15, 0.42, 0.34, 0.1], [0.52, 0.56, 0.34, 0.80, 0.2],
		[0.60, 0.88, 0.60, 0.55, 1.1], [0.84, 0.62, 0.62, 0.64, 1.1], [0.50, 1.00, 0.55, 0.42, 1.2], [0.90, 0.22, 0.55, 0.36, 1.2], [0.72, 0.78, 0.50, 0.25, 1.3], [0.66, 0.12, 0.60, 0.52, 1.3], [0.98, 0.50, 0.46, 0.75, 1.4]]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 150
	const AN := 5                                          # puntos a lo ancho: en las curvas cerradas la luz no se quiebra
	var b := 0
	for q: Array in L:
		var a := r.randf()
		for i in N + 1:
			for v in AN:
				st.set_color(Color(q[0], q[1], q[2], q[3])); st.set_uv(Vector2(i / float(N), v / float(AN - 1))); st.set_uv2(Vector2(a, q[4]))
				st.add_vertex(Vector3(i * 0.01, v * 0.01, 0))
		for i in N:
			for v in AN - 1:
				for x: int in [0, 1, AN, AN, 1, AN + 1]: st.add_index(b + i * AN + v + x)
		b += (N + 1) * AN
	return st.commit()

## Los cuernos de llama: líneas curvas en el espacio de reposo de la cabeza, que el sombreado ensancha hacia la cámara
func _malla_cresta() -> ArrayMesh:
	# arranque, control, punta (x hacia fuera), ancho
	var L := [[Vector3(0.072, 1.80, 0.02), Vector3(0.19, 1.93, 0.00), Vector3(0.150, 2.30, -0.06), 0.042], [Vector3(0.060, 1.88, 0.00), Vector3(0.13, 2.00, -0.03), Vector3(0.075, 2.40, -0.10), 0.036],
		[Vector3(0.078, 1.76, 0.03), Vector3(0.21, 1.84, 0.01), Vector3(0.235, 2.12, -0.05), 0.032], [Vector3(0.035, 1.92, 0.04), Vector3(0.07, 2.02, 0.01), Vector3(0.020, 2.20, -0.06), 0.028],
		[Vector3(0.050, 1.85, -0.07), Vector3(0.12, 1.96, -0.14), Vector3(0.090, 2.16, -0.24), 0.036]]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 16
	var b := 0
	for q: Array in L:
		for lado: float in [-1.0, 1.0]:
			var m := Vector3(lado, 1, 1)
			for i in N + 1:
				var u := i / float(N)
				var p: Vector3 = (q[0] as Vector3).bezier_interpolate(q[1], ((q[1] as Vector3) + (q[2] as Vector3)) * 0.5 + Vector3(0.02, 0, 0), q[2], u) * m
				var d: Vector3 = (q[0] as Vector3).bezier_derivative(q[1], ((q[1] as Vector3) + (q[2] as Vector3)) * 0.5 + Vector3(0.02, 0, 0), q[2], u) * m
				for v in 2:
					st.set_normal(d.normalized()); st.set_uv(Vector2(u, v)); st.set_uv2(Vector2(fmod(b * 0.137 + 0.3, 1.0), q[3])); st.add_vertex(p)
			for i in N:
				for x: int in [0, 1, 2, 2, 1, 3]: st.add_index(b + i * 2 + x)
			b += (N + 1) * 2
	return st.commit()

func _haz_rocas() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5
	var s := SphereMesh.new(); s.radial_segments = 7; s.rings = 4; s.radius = 0.5; s.height = 1.0
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in ix:
		var p := v[i]
		var h := fmod(absf(sin(p.snappedf(0.01).dot(Vector3(12.9, 78.2, 37.7))) * 437.5), 1.0)
		st.add_vertex(p * Vector3(0.72, 1.15, 0.8) * (0.66 + 0.5 * h))
	st.generate_normals()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = 26
	_rocas = MultiMeshInstance3D.new()
	_rocas.multimesh = mm
	var m := StandardMaterial3D.new()
	m.roughness = 0.7; m.metallic = 0.25; m.rim_enabled = true; m.rim = 0.6; m.rim_tint = 0.2
	_rocas.material_override = m
	_rocas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rocas.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	_rocas.visible = false
	_rocas.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # las mueve _process, no la física
	add_child(_rocas)
	for i in mm.instance_count:
		_roca_d.append({"a": r.randf() * TAU, "r": r.randf_range(0.95, 2.0), "y": r.randf_range(0.05, 2.5), "t": r.randf_range(0.022, 0.060) * (1.6 if r.randf() < 0.2 else 1.0),
			"v": r.randf_range(0.10, 0.38), "e": Vector3(r.randfn(), r.randfn(), r.randfn()).normalized(), "f": r.randf() * TAU})

func _nube(cuantas: int, vida: float, sombreado: String, tam: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = cuantas
	c.lifetime = vida
	c.lifetime_randomness = 0.45
	c.emitting = false
	c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	c.direction = Vector3.UP
	c.spread = 70.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	c.mesh = q
	var m := _mat(sombreado)
	if sombreado == "jiron":
		m.set_shader_parameter("ruido", ruido())
	c.material_override = m
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.scale_amount_min = tam * 0.30
	c.scale_amount_max = tam * 1.35
	if sombreado == "chispa": c.particle_flag_align_y = true
	var cu := Curve.new()
	var g := Gradient.new()
	if sombreado == "jiron":
		c.gravity = Vector3(0, 0.5, 0)
		c.initial_velocity_min = 0.15; c.initial_velocity_max = 0.7
		cu.add_point(Vector2(0, 0.55)); cu.add_point(Vector2(1, 1.1))
		g.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	else:
		c.gravity = Vector3(0, 1.1, 0)
		c.initial_velocity_min = 0.2; c.initial_velocity_max = 1.1
		cu.add_point(Vector2(0, 0.1)); cu.add_point(Vector2(0.15, 1.0)); cu.add_point(Vector2(1, 0.0))
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	c.scale_amount_curve = cu
	c.color_ramp = g
	add_child(c)
	return c

func transforma(cual: int, dominado := false) -> void:
	if forma == NINGUNA:
		if rig.player != null:
			_estela_antes = rig.player.poderes.estela
			rig.player.poderes.estela = false              # las estelas del combo son de otro color: mientras dura, las pone la forma
	_hist.clear()
	forma = cual
	meta = 1.0
	k = 0.0
	dom = 0.0
	dom_meta = 1.0 if dominado or cual == NOVA else 0.0      # la súper nova no tiene modo base
	var nov := 1.0 if cual == NOVA else 0.0
	var osc := 1.0 if cual == OSCURA else 0.0
	var col := VIOLETA if cual == OSCURA else ORO
	for i in _mallas.size():
		_mats[i].set_shader_parameter("oscura", osc)
		_mats[i].set_shader_parameter("nova", nov)
		_mallas[i].material_overlay = _mats[i]
	for m: ShaderMaterial in _llamas + [_rast_m, _cm, _hm, _sm, _am] as Array[ShaderMaterial]:
		m.set_shader_parameter("oscura", osc)
	if _em != null:
		_em.set_shader_parameter("oscura", osc); _em.set_shader_parameter("nova", nov)
		_tz.set_shader_parameter("oscura", osc); _tz.set_shader_parameter("nova", nov)
		_lm.set_shader_parameter("fuerza", nov)
		for l in _llamas:
			l.set_shader_parameter("manos", nov); l.set_shader_parameter("nova", nov)
	_cm.set_shader_parameter("nova", nov); _am.set_shader_parameter("nova", nov)
	for n: Node3D in [_motas, _chispas, _onda, _brillos[0], _brillos[1]]:
		((n as GeometryInstance3D).material_override as ShaderMaterial).set_shader_parameter("tinte", col)
	for l: Dictionary in _logos: ((l.cpu as CPUParticles3D).material_override as ShaderMaterial).set_shader_parameter("tinte", col)
	(_motas.material_override as ShaderMaterial).set_shader_parameter("fuerza", 2.4 if cual != OSCURA else 1.5)
	_motas.emitting = true
	_chispas.emitting = true
	_jirones.emitting = cual == OSCURA
	_luz.light_color = col
	_luz_pie.light_color = col
	var rm := _rocas.material_override as StandardMaterial3D
	rm.albedo_color = Color(0.30, 0.19, 0.09) if cual != OSCURA else Color(0.018, 0.014, 0.026)
	rm.emission_enabled = true
	rm.emission = Color(0.10, 0.045, 0.008) if cual != OSCURA else Color(0.010, 0.002, 0.022)
	_onda_t = 0.0

## Del modo base al dominado (o de vuelta con false)
func domina(si := true) -> void:
	dom_meta = 1.0 if si else 0.0
	if si: _onda_t = 0.0

func apaga() -> void:
	meta = 0.0
	_motas.emitting = false; _chispas.emitting = false; _jirones.emitting = false

func activa() -> bool:
	return forma != NINGUNA

func _hueso(n: String) -> Vector3:
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n))).origin

func _physics_process(_dt: float) -> void:
	if forma == NINGUNA: return
	var d := _hueso("pelvis")
	var q := PhysicsRayQueryParameters3D.create(d, d + Vector3.DOWN * 4.0, 1)
	if rig.player is CollisionObject3D: q.exclude = [(rig.player as CollisionObject3D).get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty(): _piso_d = 9.0
	else:
		_piso = r.position; _piso_n = r.normal; _piso_d = d.y - _piso.y

func _process(dt: float) -> void:
	if forma == NINGUNA:
		return
	_t += dt
	k = move_toward(k, meta, dt / dura)
	dom = move_toward(dom, dom_meta, dt / 0.9)
	if meta <= 0.0 and k <= 0.0 and _ojos.all(func(o: Dictionary) -> bool: return (o.pts as Array).is_empty()):
		_termina()
		return
	var anc := forma != OSCURA
	var pecho := _hueso("spine_03")
	var pelvis := _hueso("pelvis")
	var cab := _hueso("Head")
	var pulso := 0.5 + 0.5 * sin(_t * 5.2)
	var golpe := exp(-_onda_t * 6.0)
	for m in _mats:
		m.set_shader_parameter("k", k)
		m.set_shader_parameter("dominado", dom)
		m.set_shader_parameter("pulso", pulso)
		m.set_shader_parameter("pecho", pecho)
		m.set_shader_parameter("cabeza", cab + (cab - _hueso("neck_01")).normalized() * 0.07)
	for l: String in ["l", "r"]:
		var mu := _hueso("hand_" + l)
		_mats[_mallas.find_custom(func(x: MeshInstance3D) -> bool: return String(x.name) == "piel")].set_shader_parameter("mano_" + l, mu + (mu - _hueso("lowerarm_" + l)).normalized() * 0.09)
	# a mitad de camino la ropa ya es todo luz: ahí se cambia por la figura de energía
	_sustituye(dom >= 0.5 and k > 0.0)
	for q: Array in _tapados:                                  # la boca se enciende sola cada fotograma: se vuelve a apagar
		if is_instance_valid(q[0]): (q[0] as Node3D).visible = false
	_brote += dt
	if _cuerpo != null and _cuerpo.visible:
		_em.set_shader_parameter("brote", exp(-_brote * 3.2))
		_em.set_shader_parameter("pulso", pulso)
		_tz.set_shader_parameter("fuerza", k * ({1: 0.62, 2: 0.62, 3: 1.0}[forma] as float) * (1.0 + 1.2 * exp(-_brote * 2.5)))
		_em.set_shader_parameter("pecho", pecho)
		for l: String in ["l", "r"]:
			var mu := _hueso("hand_" + l)
			_em.set_shader_parameter("mano_" + l, mu + (mu - _hueso("lowerarm_" + l)).normalized() * 0.09)
		for j in _llamas.size():
			_llamas[j].set_shader_parameter("suelo_y", _piso.y if _piso_d < 1.6 else -99.0)
			_llamas[j].set_shader_parameter("fuerza", k * (FUERA[forma][j] as float) * (1.0 + 1.5 * exp(-_brote * 2.5)))
	for l: Dictionary in _logos:
		var c := l.cpu as CPUParticles3D
		c.global_transform = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("spine_03")) * (l.base as Transform3D)
		c.emitting = meta > 0.0 and k > 0.5 and dom < 0.5
	# partículas: nacen por todo el cuerpo, a lo largo de cada miembro
	var pts: PackedVector3Array = []
	var extremos: Array = []
	for tr: Array in TRAMOS:
		extremos.append([_hueso(tr[0]), _hueso(tr[1])])
	for i in 66:
		var e: Array = extremos[i % extremos.size()]
		var r := 0.15 if i % extremos.size() < 2 else 0.09
		pts.append((e[0] as Vector3).lerp(e[1], _rng.randf()) + Vector3(_rng.randf_range(-r, r), _rng.randf_range(-r, r), _rng.randf_range(-r, r)) - pecho)
	for c: CPUParticles3D in [_motas, _chispas]:
		c.global_position = pecho
		c.emission_points = pts
	if not anc:                                                # la tinta sale de los hombros y la espalda
		var at := -(sk.global_transform.basis.z).normalized()
		var h: PackedVector3Array = []
		for i in 24:
			var ho: Vector3 = [_hueso("upperarm_l"), _hueso("upperarm_r"), pecho, _hueso("lowerarm_r")][i % 4]
			h.append(ho + at * _rng.randf_range(0.02, 0.18) + Vector3(_rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.05, 0.16), _rng.randf_range(-0.1, 0.1)) - pecho)
		_jirones.global_position = pecho
		_jirones.emission_points = h
		(_jirones.material_override as ShaderMaterial).set_shader_parameter("cabeza", cab + (cab - _hueso("neck_01")).normalized() * 0.07)
	_luz.global_position = pecho + Vector3.UP * 0.1
	_luz.light_energy = k * (0.35 + 0.1 * pulso + 0.9 * dom) + golpe * (4.0 if anc else 6.0)
	_luz_pie.global_position = pelvis + Vector3.DOWN * 0.75
	_luz_pie.light_energy = k * (0.9 + 0.3 * pulso + 1.1 * dom)
	_aura.visible = true
	_aura.global_position = pelvis
	_am.set_shader_parameter("dominado", dom)
	_am.set_shader_parameter("fuerza", k * (0.9 + 0.12 * pulso) + golpe * 1.2)
	_onda_t += dt
	_onda.visible = _onda_t < 0.6
	if _onda.visible:
		_onda.global_position = pecho
		_onda.scale = Vector3.ONE * (0.4 + 7.0 * (1.0 - exp(-_onda_t * 4.2)))
		(_onda.material_override as ShaderMaterial).set_shader_parameter("vida", pow(1.0 - _onda_t / 0.6, 2.0))
	_alrededor(dt, pelvis, cab)
	_rastros(dt)

func _alrededor(dt: float, pelvis: Vector3, cab: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var anc := forma != OSCURA
	# el pasado reciente del cuerpo: las cintas lo persiguen
	var recto := (cab - pelvis).normalized()
	var eje := (Vector3.UP + recto * 0.30).normalized()       # casi de pie aunque el cuerpo dé vueltas: las cintas no se enredan
	var lat: Vector3 = _hist[0][2] if not _hist.is_empty() else Vector3.RIGHT
	lat = (lat - eje * lat.dot(eje))
	lat = lat.normalized() if lat.length() > 0.05 else eje.cross(Vector3.FORWARD).normalized()
	if _hist.is_empty():
		for i in HIST + 1: _hist.append([pelvis, eje, lat])
	_hist_t += dt
	while _hist_t >= HIST_S:
		_hist_t -= HIST_S
		_hist.push_front([pelvis, eje, lat]); _hist.pop_back()
	_hist[0] = [pelvis, eje, lat]
	var fr := _hist_t / HIST_S
	for c: Array in [["pos", 0], ["eje", 1], ["lat", 2]]:
		var v: PackedVector3Array = [_hist[0][c[1]]]
		for i in range(1, HIST): v.append((_hist[i + 1][c[1]] as Vector3).lerp(_hist[i][c[1]], fr))
		_cm.set_shader_parameter(c[0], v)
	_cm.set_shader_parameter("camara", cam.global_position)
	_cm.set_shader_parameter("cabeza", cab + recto * 0.07)
	_cm.set_shader_parameter("torso", pelvis + recto * 0.34)
	_cm.set_shader_parameter("fuerza", k * (0.55 + 1.35 * dom))
	_cm.set_shader_parameter("dominado", dom)
	_cintas.visible = true
	_cintas.global_position = pelvis
	# cabeza
	var nova := forma == NOVA
	_cresta.visible = false
	_fuente.visible = nova and dom > 0.2 and _piso_d < 3.0
	if nova:
		var hb := sk.find_bone("Head")
		_cresta.global_transform = sk.global_transform * sk.get_bone_global_pose(hb) * sk.get_bone_global_rest(hb).affine_inverse()
		(_cresta.material_override as ShaderMaterial).set_shader_parameter("fuerza", k * smoothstep(0.3, 0.9, dom))
		var fu := _fuente.material_override as ShaderMaterial
		_fuente.global_position = _piso
		fu.set_shader_parameter("pie", Vector3(pelvis.x, _piso.y, pelvis.z)); fu.set_shader_parameter("camara", cam.global_position)
		fu.set_shader_parameter("fuerza", k * smoothstep(0.2, 1.0, dom) * clampf(1.9 - _piso_d * 0.55, 0.0, 1.0))
	_haz.visible = dom > 0.3 and forma == ANCESTRAL
	_nebula.visible = forma == OSCURA and dom > 0.15
	if _nebula.visible:
		var cn := cab + recto * 0.075
		var nm := _nebula.material_override as ShaderMaterial
		_nebula.global_position = cn
		nm.set_shader_parameter("centro", cn)
		nm.set_shader_parameter("camara", cam.global_position)
		nm.set_shader_parameter("deriva", (pelvis - (_hist[4][0] as Vector3)).limit_length(0.9))
		nm.set_shader_parameter("fuerza", k * smoothstep(0.15, 0.5, dom))
	if _haz.visible:
		_haz.global_position = cab
		_hm.set_shader_parameter("pie", cab + recto * (0.10 if anc else 0.02))
		_hm.set_shader_parameter("camara", cam.global_position)
		_hm.set_shader_parameter("deriva", (pelvis - (_hist[5][0] as Vector3)).limit_length(1.2))
		_hm.set_shader_parameter("fuerza", k * smoothstep(0.3, 1.0, dom))
	# suelo
	var cerca := clampf(1.0 - (_piso_d - 1.15) / 1.3, 0.0, 1.0) * k
	_suelo.visible = cerca > 0.01
	if _suelo.visible:
		var x := _piso_n.cross(Vector3.FORWARD).normalized()
		_suelo.global_transform = Transform3D(Basis(x, _piso_n, x.cross(_piso_n)) * Basis.from_scale(Vector3(1, 1, 1) * lerpf(2.6, 4.6, dom)), _piso + _piso_n * 0.02)
		_sm.set_shader_parameter("fuerza", cerca)
		_sm.set_shader_parameter("dominado", dom)
	# rocas: flotan alrededor y lo siguen con calma
	_rocas.visible = k > 0.05
	var pie := pelvis + Vector3.DOWN * 1.0
	_roca_c = pie if _roca_c.distance_to(pie) > 6.0 else _roca_c.lerp(pie, 1.0 - exp(-dt * 7.0))
	_rocas.global_position = _roca_c
	for i in _roca_d.size():
		var d: Dictionary = _roca_d[i]
		var a: float = d.a + _t * d.v
		var s: float = d.t * clampf(k * 3.0 - fmod(i * 0.37, 1.0) * 1.5, 0.0, 1.0) * (1.0 if anc else 1.35)
		var o := Vector3(cos(a) * d.r, d.y + 0.10 * sin(_t * 0.9 + d.f), sin(a) * d.r)
		var w := _roca_c + o                                        # la que pasa entre la cámara y el cuerpo se encoge: nunca lo tapa
		var vp := pelvis + Vector3.UP * 0.1 - cam.global_position
		var av := (w - cam.global_position).dot(vp) / vp.length_squared()
		if av < 1.05 and av > 0.0:
			var l := (w - cam.global_position - vp * av) / maxf(av, 0.2)
			s *= smoothstep(0.55, 0.95, Vector2(Vector2(l.x, l.z).length(), l.y * 0.55).length())
		if av < 0.45: s *= 0.4
		_rocas.multimesh.set_instance_transform(i, Transform3D(Basis(d.e, _t * (0.4 + d.v) + d.f) * Basis.from_scale(Vector3.ONE * maxf(s, 0.0001)), o))

func _termina() -> void:
	_sustituye(false)
	for i in _mallas.size():
		_mallas[i].material_overlay = null
	for l: Dictionary in _logos: (l.cpu as CPUParticles3D).emitting = false
	for n: Node3D in [_brillos[0], _brillos[1], _aura, _cintas, _haz, _nebula, _rendijas[0], _rendijas[1], _cresta, _fuente, _suelo, _rocas, _onda]: n.visible = false
	_luz.light_energy = 0.0
	_luz_pie.light_energy = 0.0
	if rig.player != null: rig.player.poderes.estela = _estela_antes
	dom = 0.0
	forma = NINGUNA

func _rastros(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
	var mira := (sk.global_transform.basis * (sk.get_bone_global_pose(sk.find_bone("Head")).basis * sk.get_bone_global_rest(sk.find_bone("Head")).basis.inverse()) * Vector3.BACK).normalized()
	for j in _ojos.size():
		var o: Dictionary = _ojos[j]
		var ojo := o.has("off")
		var p: Vector3 = head * (o.off as Vector3) if ojo else _hueso(o.hueso)
		if ojo and cam != null:
			var br := _brillos[j]
			var ve := smoothstep(0.05, 0.45, mira.dot((cam.global_position - p).normalized()))
			br.visible = k > 0.5 and ve > 0.0
			br.global_position = p
			var bm := br.material_override as ShaderMaterial
			bm.set_shader_parameter("fuerza", ve * smoothstep(0.5, 1.0, k) * (1.0 - 0.8 * dom) * (1.25 + 0.15 * sin(_t * 9.0)))
			var de := cam.global_transform.basis.inverse() * (sk.global_transform.basis * sk.get_bone_global_pose(sk.find_bone("Head")).basis * sk.get_bone_global_rest(sk.find_bone("Head")).basis.inverse() * Vector3.RIGHT)
			bm.set_shader_parameter("giro", atan2(de.y, de.x))
			# el ojo encendido, puesto en la cara (en la ancestral dominada la cabeza ya es toda luz)
			br.visible = false
			var re := _rendijas[j]
			var fz := k * smoothstep(0.5, 1.0, k) * (1.0 if forma == OSCURA else 1.0 - smoothstep(0.1, 0.5, dom))
			re.visible = forma != NOVA and ve > 0.0 and fz > 0.01
			if re.visible:
				var ba := sk.global_transform.basis * sk.get_bone_global_pose(sk.find_bone("Head")).basis * sk.get_bone_global_rest(sk.find_bone("Head")).basis.inverse()
				re.global_position = p + (ba * Vector3(0.012 * (1.0 if j == 1 else -1.0), 0, 0)) * dom      # en la nebulosa, algo más separados
				var rm := re.material_override as ShaderMaterial
				rm.set_shader_parameter("oscura", 1.0 if forma == OSCURA else 0.0)
				rm.set_shader_parameter("fuera", (ba * (Vector3.RIGHT if j == 1 else Vector3.LEFT)).normalized())
				rm.set_shader_parameter("arriba", (ba * Vector3.UP).normalized())
				rm.set_shader_parameter("frente", (ba * Vector3.BACK).normalized())
				rm.set_shader_parameter("acerca", lerpf(0.05, 0.34, dom if forma == OSCURA else 0.0))
				var osd := dom if forma == OSCURA else 0.0
				rm.set_shader_parameter("relleno", osd)                 # sin cara debajo, el ojo entero lo pone el sombreado
				rm.set_shader_parameter("escala", lerpf(1.0, 1.30 + 0.65 * smoothstep(1.2, 2.6, cam.global_position.distance_to(p)), osd))
				rm.set_shader_parameter("fuerza", ve * fz * (1.0 + 0.5 * osd * smoothstep(1.2, 2.6, cam.global_position.distance_to(p))))
		var ps: Array = o.pts
		for q: Array in ps: q[1] += dt if ojo else dt * 1.9      # manos y pies, más corto: mandan los ojos
		while not ps.is_empty() and float(ps[-1][1]) > RASTRO: ps.pop_back()
		if k > 0.6 and meta > 0.0 and (ps.is_empty() or (ps[0][0] as Vector3).distance_to(p) > 0.02): ps.push_front([p, 0.0])
		var im := (o.malla as MeshInstance3D).mesh as ImmediateMesh
		im.clear_surfaces()
		if ps.size() < 3 or cam == null:
			continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := (ps.size() - 1) * 3                        # curva suave que pasa por todos los puntos
		for i in n + 1:
			var x := i / 3.0
			var j0 := mini(int(x), ps.size() - 2)
			var fr := x - j0
			var q0: Vector3 = ps[maxi(j0 - 1, 0)][0]
			var q1: Vector3 = ps[j0][0]
			var q2: Vector3 = ps[j0 + 1][0]
			var q3: Vector3 = ps[mini(j0 + 2, ps.size() - 1)][0]
			var c := q1.cubic_interpolate(q2, q0, q3, fr)
			var tg := q1.cubic_interpolate(q2, q0, q3, minf(fr + 0.05, 1.05)) - q1.cubic_interpolate(q2, q0, q3, fr - 0.05)
			var u := clampf(lerpf(float(ps[j0][1]), float(ps[j0 + 1][1]), fr) / RASTRO, 0.0, 1.0)
			var lado := tg.cross(cam.global_position - c).normalized()
			var an := (0.022 if forma != OSCURA else 0.034) * (1.0 if ojo else 0.95) * (1.0 - u * 0.8) * smoothstep(0.0, 0.06, u + 0.02)
			var col := Color(1, 1, 1, pow(1.0 - u, 1.3))
			im.surface_set_color(col); im.surface_set_uv(Vector2(u, 0.0)); im.surface_add_vertex(c + lado * an)
			im.surface_set_color(col); im.surface_set_uv(Vector2(u, 1.0)); im.surface_add_vertex(c - lado * an)
		im.surface_end()
