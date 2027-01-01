class_name Pisoton
extends Node3D
## IMPACTO de una salida disparada, con ritmo de anime: antes, piedras que levitan alrededor del pie; en el golpe, un chorro de
## chispas de soldadura, onda de choque por el suelo, el suelo reventado con sus losas levantadas, rocas lanzadas que se quedan un instante
## colgadas y un muro de polvo hacia atrás. Todo se crea una vez y se reutiliza: sin tirones ni basura.

const RADIO := 2.3
const DURA := 3.0
const ROCAS := 26
const NUBES := 30
const LEVITAN := 11
const CHISPAS := 200

var t := 9.0
var carga := 0.0                          # 0..1 antes del golpe
var _hoyo: MeshInstance3D
var _m: ShaderMaterial
var _losas: MeshInstance3D
var _lm: StandardMaterial3D
var _rm: StandardMaterial3D
var _rocas: MultiMeshInstance3D
var _nubes: MultiMeshInstance3D
var _nm: ShaderMaterial
var _r := []                              # por roca: {p, v, tam, eje, gira, lev}
var _n := []                              # por nube: {p, v, tam, sube, vida, az}
var _ondas: Array[MeshInstance3D] = []
var _fogon: MeshInstance3D
var _luz: OmniLight3D
var _chispas: MultiMeshInstance3D
var _cm: ShaderMaterial
var _tam := 1.0
var _calienta := 12

func _ready() -> void:
	top_level = true
	_m = _mat("pisoton")
	_hoyo = _plano(PlaneMesh.new(), RADIO * 2.0, _m)
	_lm = _piedra(true, 0.55)
	_lm.vertex_color_use_as_albedo = true
	_losas = MeshInstance3D.new()
	_losas.material_override = _lm
	add_child(_losas)
	_losas.mesh = _placas(1.0)
	_rocas = _muchos(_roca(), ROCAS, false)
	_rm = _piedra(false, 1.1)
	_rocas.material_override = _rm
	_nm = _mat("polvareda")
	var q := QuadMesh.new()
	_nubes = _muchos(q, NUBES, true)
	_nubes.material_override = _nm
	_nubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cm = _mat("chispa")
	_chispas = _muchos(QuadMesh.new(), CHISPAS, true, true)
	_chispas.material_override = _cm
	_cm.render_priority = 2               # por delante de su propio polvo
	_chispas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 1:
		_ondas.append(_plano(PlaneMesh.new(), 1.0, _mat("onda")))
	_fogon = _plano(QuadMesh.new(), 1.0, _mat("destello"))
	_luz = OmniLight3D.new()
	_luz.omni_range = 7.0
	_luz.shadow_enabled = false
	add_child(_luz)
	for i in ROCAS: _r.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "tam": 0.05, "eje": Vector3.UP, "gira": 1.0, "lev": 0.0})
	for i in NUBES: _n.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "tam": 0.5, "sube": 0.2, "vida": 1.0, "az": randf()})
	visible = false

## Hormigón de verdad: grano, poros y relieve de textura, sin costuras
func _piedra(mundo: bool, esc: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.96
	m.metallic_specular = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = mundo
	m.uv1_scale = Vector3.ONE * esc
	m.albedo_texture = preload("res://assets/textures/world/rock.png")
	m.normal_enabled = true
	m.normal_scale = 1.3
	m.normal_texture = preload("res://assets/textures/world/roca_n.png")
	return m

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m

func _plano(q: Mesh, lado: float, m: Material) -> MeshInstance3D:
	q.size = Vector2.ONE * lado
	var x := MeshInstance3D.new()
	x.mesh = q
	x.material_override = m
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(x)
	return x

func _muchos(me: Mesh, n: int, datos: bool, colores := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = datos
	mm.use_colors = colores
	mm.mesh = me
	mm.instance_count = n
	var x := MultiMeshInstance3D.new()
	x.multimesh = mm
	x.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	add_child(x)
	return x

func _cara(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p)

## Cascote: una bola tallada a golpes de plano, como se parte de verdad el hormigón (caras de fractura grandes y aristas vivas)
func _roca() -> ArrayMesh:
	var az := RandomNumberGenerator.new()
	az.seed = 11
	var cortes := []
	for i in 13:
		cortes.append([Vector3(az.randf_range(-1, 1), az.randf_range(-1, 1), az.randf_range(-1, 1)).normalized(), az.randf_range(0.26, 0.46)])
	var bola := SphereMesh.new()
	bola.radius = 1.0; bola.height = 2.0
	bola.radial_segments = 14; bola.rings = 8
	var ar := bola.get_mesh_arrays()
	var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
	for i in v.size():
		var u := v[i].normalized()
		var r := 0.60
		for c: Array in cortes:
			var k := u.dot(c[0])
			if k > 0.01: r = minf(r, float(c[1]) / k)
		v[i] = u * r * Vector3(1.0, 0.78, 0.92)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, ix.size(), 3):
		var a := v[ix[i]]
		var b := v[ix[i + 1]]
		var c := v[ix[i + 2]]
		if (c - a).cross(b - a).length() < 0.00001: continue
		_cara(st, a, b, c, Color.WHITE)
	return st.commit()

## Dos coronas de losas rotas, con el borde de fuera levantado: el suelo cede en el centro y se alza alrededor. Hacia delante (−Z)
## son más bajas: el pie empuja hacia atrás.
func _placas(luz: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for an: Array in [[0.24, 0.56, 7, 0.10, 0.17], [0.60, 1.06, 10, 0.15, 0.30]]:
		var n: int = an[2]
		var g := randf()
		for i in n:
			if randf() < 0.14: continue
			var a0 := (i + g + randf_range(0.02, 0.10)) / n * TAU
			var a1 := (i + g + randf_range(0.86, 0.97)) / n * TAU
			var am := (a0 + a1) * 0.5
			var atras := 0.55 + 0.45 * sin(am)                      # +Z = atrás
			var alto := randf_range(an[3], an[4]) * lerpf(0.22, 1.25, atras)
			var r0: float = an[0] * randf_range(0.9, 1.1)
			var r1: float = an[1] * randf_range(0.88, 1.14)
			var tor := randf_range(-0.35, 0.35) * alto
			var p := [Vector3(cos(a0) * r0, 0.005, sin(a0) * r0), Vector3(cos(a1) * r0, 0.005, sin(a1) * r0),
				Vector3(cos(a1) * r1 * randf_range(0.92, 1.08), alto + tor, sin(a1) * r1), Vector3(cos(am) * r1 * randf_range(1.02, 1.16), alto * randf_range(0.9, 1.1), sin(am) * r1 * 1.08),
				Vector3(cos(a0) * r1 * randf_range(0.92, 1.08), alto - tor, sin(a0) * r1)]
			var top := Color.WHITE * randf_range(0.82, 1.0) * luz
			for k in [1, 2, 3]: _cara(st, p[0], p[k], p[k + 1], top)
			for k in 5:
				var a: Vector3 = p[k]
				var b: Vector3 = p[(k + 1) % 5]
				var gr := Vector3.DOWN * 0.09
				var co := Color.WHITE * randf_range(0.42, 0.60)
				_cara(st, a, a + gr, b, co)
				_cara(st, b, a + gr, b + gr, co)
	return st.commit()

func _planta(sitio: Vector3, n: Vector3, d: Vector3) -> void:
	var x := d.cross(n)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	global_transform = Transform3D(Basis(x, n, x.cross(n)).orthonormalized(), sitio)

## Cogiendo impulso: las piedras sueltas se despegan del suelo. `w` 0..1
func prepara(sitio: Vector3, n: Vector3, d: Vector3, suelo: Color, w: float) -> void:
	if t < 1.2: return
	if carga <= 0.0:
		t = 9.0
		for i in ROCAS:
			var a := randf() * TAU
			var q: Dictionary = _r[i]
			q.p = Vector3(cos(a), 0.0, sin(a)) * randf_range(0.35, 1.1)
			q.tam = randf_range(0.025, 0.075)
			q.eje = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
			q.gira = randf_range(-3.0, 3.0)
			q.lev = randf_range(0.10, 0.42)
	carga = w
	visible = true
	_planta(sitio, n, d)
	_pinta_piedra(suelo)
	_hoyo.visible = false
	_losas.visible = false
	_nubes.visible = false
	_fogon.visible = false
	_chispas.visible = false
	_luz.visible = false
	for o in _ondas: o.visible = false
	_rocas.visible = true
	for i in ROCAS:
		var q: Dictionary = _r[i]
		var s: float = q.tam * smoothstep(0.0, 0.35, w) if i < LEVITAN else 0.0
		_pon_roca(i, q.p + Vector3.UP * float(q.lev) * w * w, s, w * float(q.gira))

func _pon_roca(i: int, p: Vector3, s: float, g: float) -> void:
	_rocas.multimesh.set_instance_transform(i, Transform3D(Basis(_r[i].eje, g) * Basis.from_scale(Vector3.ONE * maxf(s, 0.0001)), p))

## `sitio`: punto del suelo donde empuja; `n`: hacia dónde mira ese suelo; `d`: hacia dónde sale el atleta; `suelo`: color del suelo
func _pinta_piedra(suelo: Color) -> void:
	_lm.albedo_color = suelo.lerp(Color(0.66, 0.62, 0.56), 0.6) if suelo.get_luminance() > 0.35 else Color(suelo.r * 1.25, suelo.g * 1.25, suelo.b * 1.28)
	_lm.emission_enabled = true                    # luz rebotada: los cantos no quedan negros
	_lm.emission = _lm.albedo_color * Color(0.62, 0.66, 0.78)
	_lm.emission_energy_multiplier = 0.45
	_rm.albedo_color = _lm.albedo_color

## cuánto se levantan las losas (1 = lo normal). La entrada de héroe las deja bajas: el suelo se parte pero no tapa al atleta
var chato := 1.0
func golpe(sitio: Vector3, n: Vector3, d: Vector3, c: Color, suelo: Color, fuerza: float, ancho := 1.0) -> void:
	var colgadas := carga > 0.0
	t = 0.0
	carga = 0.0
	visible = true
	_calienta = 0
	_planta(sitio, n, d)
	_tam = lerpf(0.8, 1.0, fuerza) * lerpf(1.0, ancho, 0.55)
	_hoyo.position = Vector3(0, 0.012, 0)
	_hoyo.scale = Vector3.ONE * _tam
	_m.set_shader_parameter("semilla", randf() * 6.0)
	_m.set_shader_parameter("tinte", c)
	_m.set_shader_parameter("suelo", suelo)
	_nm.set_shader_parameter("suelo", suelo.lerp(Color(0.86, 0.80, 0.72), 0.55))
	_nm.set_shader_parameter("tinte", c)
	_pinta_piedra(suelo)
	_losas.mesh = _placas(1.0)
	_luz.light_color = Color(1.0, 0.66, 0.34)
	_luz.position = Vector3(0, 0.35, 0.2)
	_suelta_chispas(fuerza)
	for o in _ondas + [_fogon]:
		(o.material_override as ShaderMaterial).set_shader_parameter("tinte", c)
		(o.material_override as ShaderMaterial).set_shader_parameter("semilla", randf() * 9.0)
	_ondas[0].position = Vector3(0, 0.06, 0)
	_fogon.position = Vector3(0, 0.05, 0.10)
	for i in ROCAS:
		var q: Dictionary = _r[i]
		var a := randf() * TAU
		if not colgadas or i >= LEVITAN:
			q.p = Vector3(cos(a), 0.0, sin(a)) * randf_range(0.15, 0.7)
			q.tam = randf_range(0.03, 0.13) if i % 4 else randf_range(0.14, 0.22)
			q.eje = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
			q.lev = 0.0
		q.p.y = q.lev
		q.gira = randf_range(-9.0, 9.0)
		var fu := Vector3(q.p.x, 0, q.p.z).normalized() * randf_range(0.5, 2.0)
		q.v = (fu + Vector3(0, randf_range(2.4, 5.6), randf_range(0.4, 3.2))) * lerpf(0.8, 1.0, fuerza)
		if chato < 1.0:                       # entrada de héroe: saltan por detrás y por los lados, nunca entre la cámara y él
			var an := randf_range(-0.15, PI + 0.15)
			var ra := randf_range(1.0, 1.7)
			q.p = Vector3(cos(an) * ra, q.p.y, sin(an) * ra * 0.8 + 0.25)
			q.v = Vector3(cos(an) * randf_range(0.6, 2.0), q.v.y, maxf(sin(an), 0.25) * randf_range(0.8, 2.6)) * lerpf(0.8, 1.0, fuerza)
	for i in NUBES:                                                       # dos alas de polvo hacia atrás y una corona baja
		var q: Dictionary = _n[i]
		var a := randf() * TAU
		var ala := i < 19
		var lado := 1.0 if i % 2 else -1.0
		q.p = Vector3(randf_range(-0.2, 0.2), 0.10, 0.1)
		q.v = Vector3(lado * randf_range(0.35, 1.15), randf_range(0.1, 0.55), randf_range(0.9, 3.1)) if ala else Vector3(cos(a) * 1.5, 0.08, sin(a) * 1.3)
		q.tam = randf_range(1.2, 2.5) if ala else randf_range(0.8, 1.4)
		q.sube = randf_range(0.15, 0.55)
		q.vida = randf_range(0.9, 1.9)
		q.az = randf()
	_pon()

## El chorro sale del pie hacia atrás, en abanico bajo como el de una amoladora, y sigue saliendo un cuarto de segundo
func _suelta_chispas(fuerza: float) -> void:
	var mm := _chispas.multimesh
	for i in CHISPAS:
		var suelta := i % 5 == 0                                          # una de cada cinco salta por libre
		var az := randfn(0.0, 0.42) if not suelta else randf() * TAU
		var el := absf(randfn(0.30, 0.26)) if not suelta else randf_range(0.3, 1.2)
		var r := (randf_range(3.0, 9.5) if not suelta else randf_range(1.5, 4.5)) * lerpf(0.75, 1.0, fuerza)
		var v := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * r
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf_range(-0.06, 0.06), 0.02, randf_range(0.0, 0.14))))
		mm.set_instance_custom_data(i, Color(v.x, v.y, v.z, randf_range(0.30, 0.95)))
		mm.set_instance_color(i, Color(maxf(randf_range(-0.10, 0.26), 0.0), pow(randf(), 3.0), 0.0))

func _process(dt: float) -> void:
	if _calienta > 0:                     # al cargar se dibuja un momento, invisible, para que la primera vez no haya tirón
		_calienta -= 1
		visible = _calienta > 0
		_m.set_shader_parameter("ver", 0.0)
		for i in ROCAS: _pon_roca(i, Vector3.ZERO, 0.0, 0.0)
		for i in NUBES: _nubes.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO))
		for o in _ondas + [_fogon]: (o.material_override as ShaderMaterial).set_shader_parameter("u", 1.0)
		_losas.scale = Vector3.ONE * 0.001
		return
	if carga > 0.0 and t >= 9.0:          # se quedó en un amago: las piedras vuelven al suelo
		carga = move_toward(carga, 0.0, dt * 3.0)
		for i in LEVITAN: _pon_roca(i, _r[i].p + Vector3.UP * float(_r[i].lev) * carga * carga, float(_r[i].tam) * smoothstep(0.0, 0.35, carga), carga * float(_r[i].gira))
		if carga <= 0.0: visible = false
		return
	if not visible: return
	t += dt
	if t > DURA:
		visible = false
		return
	_pon()

func _pon() -> void:
	var va := 1.0 - smoothstep(DURA * 0.72, DURA, t)
	_hoyo.visible = true
	_m.set_shader_parameter("hondo", 1.0 - pow(1.0 - clampf(t / 0.20, 0.0, 1.0), 2.5))
	_m.set_shader_parameter("luz", smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.06, 0.95, t)))
	_m.set_shader_parameter("ver", va)
	_losas.visible = true
	var h := smoothstep(0.0, 0.15, t) * (1.0 + 0.16 * exp(-t * 9.0) * cos(t * 30.0)) * va          # saltan, se pasan y asientan
	var ab := _tam * lerpf(0.30, 1.0, 1.0 - pow(1.0 - clampf(t / 0.10, 0.0, 1.0), 2.0))      # el suelo se abre desde el pie, no aparece entero de golpe
	_losas.scale = Vector3(ab, maxf(h * _tam * chato, 0.001), ab)
	_losas.position = Vector3.DOWN * 0.05 * (1.0 - va)
	_fogon.visible = t < 0.30
	_fogon.scale = Vector3.ONE * 0.55
	_chispas.visible = t < 1.4
	_cm.set_shader_parameter("t", t)
	(_fogon.material_override as ShaderMaterial).set_shader_parameter("u", clampf(t / 0.30, 0.0, 1.0))
	for i in _ondas.size():
		var u := clampf((t - 0.02 * i) / (0.42 if i == 0 else 0.24), 0.0, 1.0)
		_ondas[i].visible = u < 1.0
		_ondas[i].scale = Vector3.ONE * (6.4 if i == 0 else 3.6) * _tam
		(_ondas[i].material_override as ShaderMaterial).set_shader_parameter("u", u)
	_luz.visible = t < 0.5
	_luz.light_energy = 4.0 * exp(-t * 7.0) * (0.6 + 0.4 * absf(sin(t * 97.0)))      # chisporrotea
	_rocas.visible = true
	# el tiempo de las rocas se frena arriba: se quedan colgadas un instante y luego caen
	var tr := t if t < 0.16 else 0.16 + (t - 0.16) * lerpf(0.42, 1.0, smoothstep(0.30, 0.75, t))
	for i in ROCAS:
		var q: Dictionary = _r[i]
		var v: Vector3 = q.v
		var y: float = q.p.y + v.y * tr - 4.9 * tr * tr
		var ta := tr
		if y < 0.0:                                                     # ya ha caído: ahí se queda
			ta = (v.y + sqrt(v.y * v.y + 19.6 * float(q.p.y))) / 9.8
			y = 0.0
		_pon_roca(i, Vector3(q.p.x + v.x * ta, y + float(q.tam) * 0.25, q.p.z + v.z * ta), float(q.tam) * _tam * va, float(q.gira) * ta)
	_nubes.visible = t < 1.9
	_nm.set_shader_parameter("luz", exp(-t * 4.0))
	if _nubes.visible:
		for i in NUBES:
			var q: Dictionary = _n[i]
			var u := clampf(t / float(q.vida), 0.0, 1.0)
			var av := 1.0 - exp(-t * 4.2)                                # sale disparada y se frena
			var s: float = q.tam * _tam * lerpf(0.35, 1.25, 1.0 - pow(1.0 - u, 2.2))
			var p: Vector3 = q.p + q.v * av * 0.95 * _tam + Vector3.UP * (float(q.sube) * t + s * 0.30)
			_nubes.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), p))
			_nubes.multimesh.set_instance_custom_data(i, Color(q.az, u, 0.0 if u >= 1.0 else 0.62 * smoothstep(0.0, 0.05, t)))
