class_name EscenaEspacio
extends Control
## EL METEORITO, EN EL ESPACIO. Tres tomas, rodadas en su propio cielo y puestas sobre la imagen del juego: la roca de
## cerca, girando, con el cubo brillando por el boquete y la Tierra detrás; la Tierra entera, de noche, con España
## encendida, y la roca yendo hacia ella; y ya sobre la Península, la bola de fuego bajando a la costa de Barcelona.
##   var e := EscenaEspacio.abre(capa)   ·   e.toma(0..2)   ·   e.avanza(u)   ·   e.cierra()

const R := 100.0                         # el radio de la Tierra, en las medidas de esta escena
const BCN := Vector2(2.17, 41.39)        # longitud y latitud de Barcelona
var vp: SubViewport
var cam: Camera3D
var met: MeteoroCine
var tierra: MeshInstance3D
var tm: ShaderMaterial
var ciudad: MeshInstance3D                # Barcelona de noche, desde arriba (aparte, lejos de la Tierra de la escena)
var _velo: ColorRect                     # las nubes que se atraviesan al entrar
const LEJOS := Vector3(0.0, -40000.0, 0.0)
var sol: DirectionalLight3D
var cual := -1
var _img: TextureRect
var _b := Vector3.UP                     # hacia Barcelona, desde el centro de la Tierra
var _n := Vector3.FORWARD                # allí, hacia el norte
var _e := Vector3.RIGHT                  # y hacia el este
var _p0 := Vector3.ZERO                  # de dónde viene la roca
var _a := 0.0

static func abre(capa: CanvasLayer, debajo_de: Node = null) -> EscenaEspacio:
	var e := EscenaEspacio.new()
	capa.add_child(e)
	if debajo_de != null and debajo_de.get_parent() == capa:
		capa.move_child(e, debajo_de.get_index())
	return e

## Los cuatro planos de la escena, para que los ruede el director de la misión (Pelicula). `lejos`: adónde mira mientras
## tanto la cámara del juego (no se ve). Al acabar, llamar a `fuera(run)`.
static func planos(run: SaltoRun, lejos: Array) -> Array:
	var caja := {"e": null}
	var sigue := func(u: float, _r: float) -> void:
		if is_instance_valid(caja.e): (caja.e as EscenaEspacio).avanza(u)
	var toma_n := func(i: int) -> void:
		if not is_instance_valid(caja.e):
			caja.e = EscenaEspacio.abre(run._capa, run.pelicula)
		(caja.e as EscenaEspacio).toma(i)
	return [
		# en el espacio: la roca, de cerca, girando; el boquete con el cubo queda de cara, y detrás, la Tierra
		{"dura": 5.4, "de": lejos, "son": "cine_grave", "hace": toma_n.bind(0), "sigue": sigue},
		# la Tierra entera, de noche, con España encendida: la roca va hacia ella y empieza a arder
		{"dura": 5.2, "de": lejos, "hace": toma_n.bind(1), "sigue": sigue},
		# sobre la Península: la bola de fuego baja a la costa de Barcelona
		{"dura": 4.6, "de": lejos, "son": "meteorito_viene", "hace": toma_n.bind(2), "sigue": sigue},
		# y caemos con él: desde detrás, envuelto en fuego, a través de las nubes, con Barcelona encendida viniéndose encima
		{"dura": 5.0, "de": lejos, "corte": true, "hace": func() -> void:
				toma_n.call(3)
				run.tiembla(0.4, 3.8), "sigue": sigue}]

## Quita la escena (si sigue puesta)
static func fuera(run: SaltoRun) -> void:
	if not is_instance_valid(run) or not is_instance_valid(run._capa):
		return
	for n in run._capa.get_children():
		if n is EscenaEspacio:
			n.queue_free()

static func hacia(lon: float, lat: float) -> Vector3:
	var lo := deg_to_rad(lon)
	var la := deg_to_rad(lat)
	return Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	vp = SubViewport.new()
	vp.own_world_3d = true
	var tam := get_viewport_rect().size
	# en un móvil, la escena entera cabe en poca memoria: imagen más pequeña, sin suavizado y el mapa de la Tierra reducido
	var ligero := Settings.is_mobile()
	var k := minf(1.0, (854.0 if ligero else 1280.0) / maxf(tam.x, 1.0))
	vp.size = Vector2i(maxi(int(tam.x * k), 320), maxi(int(tam.y * k), 180))
	vp.msaa_3d = Viewport.MSAA_DISABLED if ligero else Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var ruido: Texture2D = load(MeteoroCine.RUIDO)
	var we := WorldEnvironment.new()
	var en := Environment.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/cine/espacio.gdshader")
	sm.set_shader_parameter("ruido", ruido)
	var sk := Sky.new()
	sk.sky_material = sm
	sk.radiance_size = Sky.RADIANCE_SIZE_32
	en.background_mode = Environment.BG_SKY
	en.sky = sk
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.20, 0.24, 0.36)
	en.ambient_light_energy = 0.9
	en.tonemap_mode = Environment.TONE_MAPPER_ACES
	en.tonemap_white = 6.0
	we.environment = en
	vp.add_child(we)
	# la Tierra
	var bola := SphereMesh.new()
	bola.radius = R
	bola.height = R * 2.0
	bola.radial_segments = 64 if ligero else 128
	bola.rings = 32 if ligero else 64
	tierra = MeshInstance3D.new()
	tierra.mesh = bola
	tm = ShaderMaterial.new()
	tm.shader = load("res://shaders/cine/tierra.gdshader")
	var sufijo := "_m" if ligero else ""
	tm.set_shader_parameter("noche", load("res://assets/historia/tierra/tierra_noche%s.jpg" % sufijo))
	tm.set_shader_parameter("dia", load("res://assets/historia/tierra/tierra_dia%s.jpg" % sufijo))
	tm.set_shader_parameter("ruido", ruido)
	var al_sol := hacia(-98.0, -23.0)
	tm.set_shader_parameter("sol", al_sol)
	tierra.material_override = tm
	tierra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(tierra)
	_b = hacia(BCN.x, BCN.y)
	_n = (Vector3.UP - _b * Vector3.UP.dot(_b)).normalized()
	_e = _n.cross(_b).normalized()
	tm.set_shader_parameter("destello_en", _b)
	# el sol, que le da a la roca de lado
	sol = DirectionalLight3D.new()
	sol.light_color = Color(1.0, 0.96, 0.9)
	sol.light_energy = 2.6
	sol.shadow_enabled = false
	vp.add_child(sol)
	sol.look_at_from_position(al_sol * 10.0, Vector3.ZERO, Vector3.UP)
	var mundo := Node3D.new()
	vp.add_child(mundo)
	met = MeteoroCine.crea(mundo)
	# Barcelona de noche, desde arriba: para la toma en que se cae con él
	var plano := PlaneMesh.new()
	plano.size = Vector2(14000.0, 14000.0)
	ciudad = MeshInstance3D.new()
	ciudad.mesh = plano
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/cine/barcelona_noche.gdshader")
	cm.set_shader_parameter("ruido", ruido)
	ciudad.material_override = cm
	ciudad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ciudad.position = LEJOS
	ciudad.visible = false
	vp.add_child(ciudad)
	_velo = ColorRect.new()
	_velo.color = Color(0.72, 0.78, 0.9, 0.0)
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 2500.0
	vp.add_child(cam)
	cam.current = true
	_img = TextureRect.new()
	_img.texture = vp.get_texture()
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_img.modulate.a = 0.0
	add_child(_img)
	add_child(_velo)
	_p0 = _b * (R * 3.1) + _e * 60.0 - _n * 40.0

func _process(dt: float) -> void:
	_a = move_toward(_a, 1.0, dt * 1.6)
	_img.modulate.a = _a

## Empieza una toma (0: la roca de cerca · 1: la Tierra entera · 2: sobre la Península · 3: cayendo con él sobre Barcelona)
func toma(i: int) -> void:
	cual = i
	match i:
		0:
			met.quieta = true
			met.scale = Vector3.ONE
		1:
			met.quieta = false
			met._gira = Vector3(0.6, 1.0, 0.3)
		2:
			met._gira = Vector3(1.6, 2.4, 0.7)
			met.scale = Vector3.ONE * 1.6
		3:
			met._gira = Vector3(1.4, 2.2, 0.6)
			met.scale = Vector3.ONE
			tierra.visible = false
			ciudad.visible = true
			cam.near = 0.3
			cam.far = 9000.0
			tm.set_shader_parameter("destello", 0.0)
	avanza(0.0)

static func _suave(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

## Lleva la toma a `u` (0..1)
func avanza(u: float) -> void:
	var cae := -_b
	match cual:
		0:
			# la roca en el vacío; la cámara se le acerca rodeándola mientras gira, y el boquete con el cubo acaba de cara. Detrás, la Tierra
			var p := _p0
			met.global_position = p
			met.calor(0.0, cae)
			var lado := (_e * 0.75 + _n * 0.35).normalized()
			var g := lerpf(0.62, 0.20, _suave(u))
			var donde := p + (_b * cos(g) + lado * sin(g)) * lerpf(3.4, 2.15, _suave(u)) + _n * 0.3
			var al_final := (p + (_b * cos(0.20) + lado * sin(0.20)) * 2.15 + _n * 0.3 - p).normalized()
			met.quieta = true
			met.roca.basis = Basis(_n, (1.0 - _suave(u)) * -1.25) * Basis(Quaternion(Vector3(0.35, 0.22, 0.91).normalized(), al_final))
			cam.fov = lerpf(36.0, 30.0, u)
			cam.look_at_from_position(donde, p + lado * lerpf(0.75, 0.42, u), _n)
		1:
			# la Tierra entera, de noche: Europa encendida, España en el centro. La roca pasa junto a la cámara y se va hacia ella, ardiendo ya
			var donde := _b * (R * lerpf(5.6, 4.9, u)) - _n * (R * 1.15) - _e * (R * 0.5)
			var mira := _b * R * 0.55 + _n * 8.0
			var v := (mira - donde).normalized()
			var der := v.cross(_n).normalized()
			var cerca := _b * (R * 5.6) - _n * (R * 1.15) - _e * (R * 0.5) + v * 9.0 + der * 4.2 - _n * 1.6
			var p := cerca.lerp(_b * (R * 1.45), pow(u, 1.7))
			met.global_position = p
			met.scale = Vector3.ONE * lerpf(1.0, 2.4, u)
			met.calor(smoothstep(0.12, 0.7, u), (_b * R - p).normalized())
			cam.fov = lerpf(27.0, 23.0, u)
			cam.look_at_from_position(donde, mira, _n)
		2:
			# sobre la Península: la bola de fuego baja a la costa, donde brilla Barcelona, y al tocar el aire, el fogonazo
			var desde := _b * (R * 1.62) - _n * 26.0 - _e * 30.0
			var p := desde.lerp(_b * (R * 1.012), pow(u, 0.8))
			met.global_position = p
			met.scale = Vector3.ONE * lerpf(1.6, 0.5, u)
			met.calor(1.0, (_b * R - p).normalized())
			var donde := _b * (R * lerpf(1.80, 1.50, _suave(u))) - _n * lerpf(40.0, 30.0, u) - _e * 8.0
			cam.fov = lerpf(40.0, 34.0, u)
			cam.look_at_from_position(donde, _b * R + _n * 3.0 - _e * 3.0, _n)
			tm.set_shader_parameter("destello", smoothstep(0.86, 1.0, u))

		3:
			# se cae con él: la cámara va detrás y un poco por encima, se atraviesan las nubes y debajo se abre Barcelona encendida
			var o := LEJOS
			var de := o + Vector3(-760.0, 1500.0, -1150.0)
			var a := o + Vector3(-150.0, 250.0, -240.0)
			var rumbo := (a - de).normalized()
			var p := de.lerp(a, u)
			met.global_position = p
			met.calor(1.0, rumbo)
			var lado := rumbo.cross(Vector3.UP).normalized()
			var arriba := lado.cross(rumbo).normalized()
			var tiembla := Vector3(sin(u * 190.0) + sin(u * 71.0) * 0.6, sin(u * 233.0 + 1.0), 0.0) * 0.07
			var donde := p - rumbo * lerpf(11.0, 8.0, u) + arriba * 2.6 + lado * (1.2 + tiembla.x) + arriba * tiembla.y
			cam.fov = lerpf(58.0, 66.0, u)
			cam.look_at_from_position(donde, p + rumbo * 70.0 - arriba * 3.0, arriba)
			_velo.color.a = smoothstep(0.30, 0.0, u) * 0.92 + smoothstep(0.93, 1.0, u) * 0.9

func cierra() -> void:
	queue_free()
