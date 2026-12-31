class_name EfectosCombate
extends Node3D
## LO QUE SE VE Y SE OYE DE LOS GOLPES en la cinemática de combate: la estela del puño o del pie, las chispas y el polvo
## del impacto, la onda en el suelo de los golpes grandes, y dos luces que solo iluminan a los que pelean (una desde
## la cámara y otra de contra, por detrás) para que se recorten del fondo como en una película.
var _estelas: Array = []                # {de: Callable, malla, puntos: [[pos, t]], hasta, color, ancho}
var _chispas: Array[CPUParticles3D] = []
var _polvos: Array[CPUParticles3D] = []
var _onda: MeshInstance3D
var _onda_t := 9.0
var _frente: OmniLight3D
var _contra: OmniLight3D
var _k := 0
var _p := 0
var _reloj := 0.0

func _ready() -> void:
	for i in 3:
		var c := CPUParticles3D.new()
		c.emitting = false
		c.one_shot = true
		c.amount = 22
		c.lifetime = 0.34
		c.explosiveness = 1.0
		c.direction = Vector3.FORWARD
		c.spread = 55.0
		c.initial_velocity_min = 2.5
		c.initial_velocity_max = 6.5
		c.gravity = Vector3(0, -9.0, 0)
		c.scale_amount_min = 0.5
		c.scale_amount_max = 1.0
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.07)
		c.mesh = q
		c.material_override = _suma(Color(1.0, 0.86, 0.55, 0.95))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		_chispas.append(c)
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.amount = 12
		p.lifetime = 0.7
		p.explosiveness = 0.9
		p.direction = Vector3.UP
		p.spread = 80.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.6
		p.gravity = Vector3(0, 0.4, 0)
		p.scale_amount_min = 1.0
		p.scale_amount_max = 2.2
		var qp := QuadMesh.new()
		qp.size = Vector2(0.4, 0.4)
		p.mesh = qp
		var mp := StandardMaterial3D.new()
		mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mp.albedo_texture = DimObra.mota()
		mp.albedo_color = Color(0.75, 0.72, 0.7, 0.22)
		mp.disable_fog = true
		p.material_override = mp
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_polvos.append(p)
	_onda = MeshInstance3D.new()
	var qo := QuadMesh.new()
	qo.size = Vector2(1, 1)
	qo.orientation = PlaneMesh.FACE_Y
	_onda.mesh = qo
	var mo := _suma(Color(1.0, 0.9, 0.75, 0.0))
	mo.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mo.albedo_texture = DimObra.mota()
	_onda.material_override = mo
	_onda.visible = false
	add_child(_onda)
	_frente = _luz(Color(1.0, 0.95, 0.88), 1.25, 11.0)
	_contra = _luz(Color(0.55, 0.7, 1.0), 2.1, 9.0)

func _suma(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = DimObra.mota()
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m

func _luz(c: Color, fuerza: float, alcance: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = fuerza
	l.omni_range = alcance
	l.omni_attenuation = 0.6
	l.shadow_enabled = false
	l.light_specular = 0.3
	l.light_cull_mask = 2 | Luchador.CAPA         # solo los cuerpos: el decorado se queda como está
	add_child(l)
	return l

## Las dos luces siguen a la cámara y a los que pelean
func ilumina(cam: Camera3D, a: Vector3, b: Vector3) -> void:
	var medio := a.lerp(b, 0.5)
	_frente.global_position = cam.global_position + Vector3.UP * 0.6
	var d := medio - cam.global_position
	d.y = 0.0
	_contra.global_position = medio + (d.normalized() * 2.6 if d.length() > 0.1 else Vector3.ZERO) + Vector3.UP * 2.3

## La estela de un puño o de un pie durante `dura` segundos de juego. `de`: dónde está ahora ese miembro
func estela(de: Callable, color: Color, dura: float, ancho := 0.06) -> void:
	var m := MeshInstance3D.new()
	m.mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_transform = Transform3D.IDENTITY
	_estelas.append({"de": de, "malla": m, "puntos": [], "hasta": _reloj + dura, "color": color, "ancho": ancho})

func chispas(punto: Vector3, hacia: Vector3, fuerza: float) -> void:
	var c := _chispas[_k % _chispas.size()]
	_k += 1
	c.global_position = punto
	if hacia.length() > 0.01:
		c.look_at(punto + hacia, Vector3.UP if absf(hacia.normalized().y) < 0.95 else Vector3.RIGHT)
	c.amount = int(10 + 22 * fuerza)
	c.initial_velocity_max = 4.0 + 5.0 * fuerza
	c.restart()
	c.emitting = true

func polvo(punto: Vector3) -> void:
	var p := _polvos[_p % _polvos.size()]
	_p += 1
	p.global_position = punto + Vector3.UP * 0.05
	p.restart()
	p.emitting = true

func onda(punto: Vector3) -> void:
	_onda.global_position = punto + Vector3.UP * 0.04
	_onda.visible = true
	_onda_t = 0.0

func vive(dt: float, cam: Camera3D) -> void:
	_reloj += dt
	_onda_t += dt
	if _onda.visible:
		var u := _onda_t / 0.45
		_onda.visible = u < 1.0
		_onda.scale = Vector3.ONE * (0.6 + 5.0 * u)
		(_onda.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - u)
	var vista := -cam.global_transform.basis.z
	for i in range(_estelas.size() - 1, -1, -1):
		var e: Dictionary = _estelas[i]
		var pts: Array = e.puntos
		if _reloj < float(e.hasta):
			pts.append([(e.de as Callable).call(), _reloj])
		while not pts.is_empty() and _reloj - float(pts[0][1]) > 0.16:
			pts.pop_front()
		var im := (e.malla as MeshInstance3D).mesh as ImmediateMesh
		im.clear_surfaces()
		if pts.size() >= 2:
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			var col: Color = e.color
			for k in pts.size():
				var p: Vector3 = pts[k][0]
				var sig: Vector3 = pts[mini(k + 1, pts.size() - 1)][0]
				var ant: Vector3 = pts[maxi(k - 1, 0)][0]
				var lado := (sig - ant).cross(vista)
				lado = lado.normalized() if lado.length() > 0.0001 else Vector3.UP
				var edad := 1.0 - (_reloj - float(pts[k][1])) / 0.16
				var w := float(e.ancho) * (0.25 + 0.75 * edad)
				var alfa := col.a * edad * edad                      # fina y que se apague pronto: un trazo, no una sábana
				im.surface_set_color(Color(col.r, col.g, col.b, 0.0))
				im.surface_add_vertex(p + lado * w)
				im.surface_set_color(Color(col.r, col.g, col.b, alfa))
				im.surface_add_vertex(p - lado * w * 0.2)
			im.surface_end()
		elif _reloj >= float(e.hasta):
			(e.malla as MeshInstance3D).queue_free()
			_estelas.remove_at(i)
