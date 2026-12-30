class_name AncestralPintado
extends Node3D
## El Ancestral como fondo pintado y vivo: la ilustración sobre un plano enorme, con relieve (cada plano de la pintura
## se mueve según su profundidad cuando quien juega se desplaza o se acerca) y con sus luces, galaxias y velos en marcha.
## Mira hacia +Z. `ancho`: metros de lado a lado.   AncestralPintado.crea(ancho)

const ASPECTO := 1672.0 / 941.0
var mat: ShaderMaterial
var ancho := 800.0
var _lejos := -1.0
var _giran := []

static func crea(ancho_m: float) -> AncestralPintado:
	var a := AncestralPintado.new()
	a.ancho = ancho_m
	var alto := ancho_m / ASPECTO
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(ancho_m, alto)
	mi.mesh = q
	a.mat = ShaderMaterial.new()
	a.mat.shader = load("res://shaders/salto/ancestral_pintado.gdshader")
	a.mat.set_shader_parameter("pintura", load("res://assets/historia/ancestral/pintura.jpg"))
	a.mat.set_shader_parameter("fondo", load("res://assets/historia/ancestral/fondo.png"))
	a.mat.set_shader_parameter("ruido", load(DimObra.RUIDO))
	a.mat.render_priority = -20
	mi.material_override = a.mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = alto * 0.5
	a.add_child(mi)
	# delante, de verdad en tres dimensiones: las órbitas del astro y de la galaxia, con sus cuentas de luz
	for o: Array in [[Vector2(0.818, 0.340), 0.060, 0.5, 0.3, 0.22, 2], [Vector2(0.818, 0.340), 0.085, -0.3, -0.5, -0.15, 1], [Vector2(0.205, 0.202), 0.105, 1.15, 0.12, 0.12, 2]]:
		var uv: Vector2 = o[0]
		var s := Ancestral.Sup.new()
		var radio := float(o[1]) * ancho_m
		Ancestral._aro(s, Vector3.ZERO, Basis(), radio, radio * 0.004, Ancestral.LUZ, 72, 4)
		for i in int(o[5]):
			var al := TAU * float(i) / float(o[5]) + radio
			Ancestral._bola(s, Vector3(cos(al), 0, sin(al)) * radio, Vector3.ONE * radio * 0.022, Color(1.0, 0.88, 0.62), Basis(), 6, 8)
		var m := ArrayMesh.new()
		s.pon(m, Ancestral._mat("luz"))
		var n := MeshInstance3D.new()
		n.mesh = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.transform = Transform3D(Basis(Vector3.RIGHT, float(o[2])) * Basis(Vector3.BACK, float(o[3])), Vector3((uv.x - 0.5) * ancho_m, (1.0 - uv.y) * alto, radio * 0.15))
		a.add_child(n)
		a._giran.append([n, float(o[4])])
	return a

func _process(dt: float) -> void:
	for g: Array in _giran:
		(g[0] as Node3D).rotate_object_local(Vector3.UP, float(g[1]) * dt)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var l := to_local(cam.global_position)
	var dist := maxf(l.z, 1.0)
	if _lejos < 0.0:
		_lejos = dist
	_lejos = maxf(_lejos, dist)
	mat.set_shader_parameter("mira", Vector2(clampf(l.x / dist * 55.0, -1.6, 1.6), clampf((l.y - ancho / ASPECTO * 0.3) / dist * 20.0, -1.0, 1.0)))
	mat.set_shader_parameter("avance", clampf((_lejos - dist) / (_lejos * 0.35), 0.0, 1.0))
