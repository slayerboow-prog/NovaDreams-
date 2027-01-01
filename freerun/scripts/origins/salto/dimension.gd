class_name Dimension
extends Node3D
## Un mundo del salto entre universos: su obra, su cielo, sus soles y lo que pasa en él. Todo va en sus propias medidas;
## `llegada` es el punto donde cae el centro del portal por el que se entra y `salida`, el centro del portal por el que se sale.

var o: DimObra
var env: Environment
var soles: Array[DirectionalLight3D] = []
var titulo := ""
var meta := ""
var llegada := Vector3.ZERO
var salida := Vector3.ZERO
var llegada_pie := Vector3.INF        # por dónde se llega si el portal anterior estaba de pie (a nivel) y no tumbado (cayendo)
var suelo_de := "losa"                # de qué es el suelo donde se llega (los cascotes del aterrizaje)
var polvo := Color(0.85, 0.72, 0.58)   # y de qué color es su polvo
var suelo_brilla := false             # las grietas del aterrizaje se encienden (hielo, cristal)
var ruta: Array = []                 # por dónde va el camino (x, z): lo usa el piloto de las pruebas
var suelo := -INF                     # altura del suelo donde se llega: nunca se aparece por debajo
var portal_escala := 2.0
var portal_giro := Basis()            # cómo está puesto el portal de salida (de pie, o tumbado si se cae dentro)
var portal_suelo := -1.0             # metros del centro del portal al suelo (negativo: flota)
var abre_a := 46.0                    # distancia a la que el portal se abre
var caida := -30.0                    # por debajo de esta altura se ha caído
var controles: Array = []            # puntos de control: [pie, hacia dónde mira]
var tris := 0
var _cielo: ShaderMaterial

func levanta() -> void:
	pass

## Cruza el cielo una estrella fugaz (los cielos que la tienen), de una dirección a otra, en `dura` segundos
func estrella_fugaz(de: Vector3, a: Vector3, dura := 1.3) -> void:
	if _cielo == null:
		return
	_cielo.set_shader_parameter("fugaz_de", de.normalized())
	_cielo.set_shader_parameter("fugaz_a", a.normalized())
	var t := create_tween()
	t.tween_method(func(x: float) -> void: _cielo.set_shader_parameter("fugaz", x), 0.001, 1.0, dura)
	t.tween_callback(func() -> void: _cielo.set_shader_parameter("fugaz", -1.0))

## Cada fotograma, con el atleta ya dentro. `p` es su posición en las medidas de este mundo.
func vive(_dt: float, _p: Vector3, _run: SaltoRun) -> void:
	pass

## Hacia dónde debe ir el piloto de las pruebas ahora mismo (x, z), si este mundo lo dice
func piloto(_p: Vector3) -> Vector2:
	return Vector2.INF

## Adónde apunta la flecha del objetivo, si no es al portal
func marca() -> Variant:
	return null

## El atleta ha clavado un movimiento
func truco(_nombre: String, _calidad: float) -> void:
	pass

## Vuelve a dejarlo como al entrar (tras una caída)
func rehace() -> void:
	pass

## Cielo, niebla y luz de relleno. Todos los mundos revelan igual (misma curva y exposición): así lo que se ve por el portal
## es exactamente lo que se ve al cruzarlo.
func ambiente(cielo: Dictionary, relleno: Color, fuerza: float, niebla: Color, densidad: float, sombreado := "cielo") -> void:
	_cielo = ShaderMaterial.new()
	_cielo.shader = load("res://shaders/salto/%s.gdshader" % sombreado)
	_cielo.set_shader_parameter("ruido", load("res://assets/historia/cosmos/ruido.png"))
	for k: String in cielo:
		_cielo.set_shader_parameter(k, cielo[k])
	var sk := Sky.new()
	sk.sky_material = _cielo
	sk.radiance_size = Sky.RADIANCE_SIZE_32 if Settings.is_mobile() else Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = relleno
	env.ambient_light_energy = fuerza
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = niebla
	env.fog_density = densidad
	env.fog_sky_affect = 0.0
	env.glow_enabled = not Settings.is_mobile()
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.1

## Sol: `hacia` apunta al sol. Solo el primero da sombra, y solo cuando el mundo es el que se pisa.
func sol(hacia: Vector3, color: Color, fuerza: float) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.light_color = color
	l.light_energy = fuerza
	l.shadow_enabled = false
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = 26.0 if Settings.is_mobile() else 60.0
	l.shadow_bias = 0.04
	l.shadow_normal_bias = 0.8
	l.shadow_blur = 1.0
	add_child(l)
	l.look_at_from_position(Vector3.ZERO, -hacia.normalized(), Vector3.UP if absf(hacia.normalized().y) < 0.99 else Vector3.RIGHT)
	soles.append(l)
	return l

## El mundo pasa a ser el que se pisa (o deja de serlo)
func pisado(si: bool) -> void:
	if not soles.is_empty():
		soles[0].shadow_enabled = si and Settings.graphics_preset > 0

func luz(p: Vector3, c: Color, f: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = f
	l.omni_range = r
	add_child(l)
	return l

func plano(tam: Vector2, y: float, sombreado: String, pone := {}) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = tam
	m.mesh = pl
	m.position.y = y
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/salto/%s.gdshader" % sombreado)
	s.set_shader_parameter("ruido", load(DimObra.RUIDO))
	for k: String in pone:
		s.set_shader_parameter(k, pone[k])
	m.material_override = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m
