class_name CapitulosCiudad
extends Node3D
## LA HISTORIA, DENTRO DE LA CIUDAD. Los capítulos van en orden y se empiezan en la calle: el que toca espera en su sitio
## bajo un haz de luz con su nombre. Al llegar se pregunta; si se acepta, empieza. Al acabar un capítulo se vuelve a la
## ciudad, libre, y aparece el siguiente.
##   CapitulosCiudad.monta(eventos)              # eventos: la gente y los sucesos de esa ciudad (EventosCiudad)

## En su orden. `regs`: los registros que lo dan por hecho. `donde`: lo que se lee bajo el nombre
const LISTA := [
	{"n": 1, "nombre": "LA CAÍDA DE LA TARDE", "regs": ["origins_gotic", "origins_meteorito"], "donde": "Las azoteas del barrio"},
	{"n": 2, "nombre": "EL SALTO ENTRE UNIVERSOS", "regs": ["origins_salto"], "donde": "Tres días después. El piso de Sebas"},
	{"n": 3, "nombre": "NO HAGAS RUIDO", "regs": ["origins_sigilo"], "donde": "Esa misma noche. La terraza de Sebas"}]
const ORO := Color(1.0, 0.76, 0.16)
const CERCA := 3.2                      # a esta distancia se pregunta
const ARMA := 11.0                      # hay que haberse alejado esto antes (se sale de casa con la marca delante)

var ev: EventosCiudad
var cap := {}
var sitio := Vector3.ZERO
var armado := false
var preguntando := false
var empezado := 0                       # el capítulo que se ha aceptado (para las pruebas)
var _haz: MeshInstance3D
var _aro: MeshInstance3D
var _rot: Label3D
var _t := 0.0
var _pausa := 0.0

## ¿Está hecho ese capítulo?
static func hecho(c: Dictionary) -> bool:
	for r: String in c.regs:
		if bool(SaltoRun.hecho_de(r).get("done", false)):
			return true
	return false

## El capítulo que toca: el primero sin hacer. Vacío si están todos
static func siguiente() -> Dictionary:
	for c: Dictionary in LISTA:
		if not hecho(c):
			return c
	return {}

static func monta(e: EventosCiudad) -> CapitulosCiudad:
	if e == null or e.distrito == null:
		return null
	var c := siguiente()
	if c.is_empty():
		return null
	var k := CapitulosCiudad.new()
	k.ev = e
	k.cap = c
	var s: Array = e.distrito.man.salida
	k.sitio = Vector3(float(s[0]), float(s[2]) + 0.05, float(s[1]))
	e.add_child(k)
	k._levanta()
	e.avisa("CAPÍTULO %d DISPONIBLE" % int(c.n), "%s · sigue la luz dorada" % String(c.nombre), ORO)
	return k

func _levanta() -> void:
	global_position = sitio
	# el haz: una columna de luz dorada que se ve por encima de los tejados
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(ORO, 0.34)
	m.disable_receive_shadows = true
	var cil := CylinderMesh.new()
	cil.top_radius = 0.34
	cil.bottom_radius = 0.62
	cil.height = 60.0
	cil.radial_segments = 10
	cil.rings = 1
	cil.cap_top = false
	cil.cap_bottom = false
	_haz = MeshInstance3D.new()
	_haz.mesh = cil
	_haz.material_override = m
	_haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haz.position.y = 30.0
	add_child(_haz)
	# el aro en el suelo, donde hay que ponerse
	var tor := TorusMesh.new()
	tor.inner_radius = CERCA - 0.16
	tor.outer_radius = CERCA
	tor.rings = 40
	tor.ring_segments = 6
	var m2: StandardMaterial3D = m.duplicate()
	m2.albedo_color = Color(ORO, 0.85)
	_aro = MeshInstance3D.new()
	_aro.mesh = tor
	_aro.material_override = m2
	_aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aro.position.y = 0.08
	_aro.scale.y = 0.25
	add_child(_aro)
	# el nombre, flotando: se lee desde lejos y de frente
	_rot = Label3D.new()
	_rot.text = "CAPÍTULO %d\n%s" % [int(cap.n), String(cap.nombre)]
	_rot.font = TituloCine.ancha(false, 700, 110, 2)
	_rot.font_size = 64
	_rot.outline_size = 14
	_rot.modulate = Color(1.0, 0.9, 0.62)
	_rot.outline_modulate = Color(0.04, 0.03, 0.0, 0.9)
	_rot.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rot.no_depth_test = true
	_rot.fixed_size = true
	_rot.pixel_size = 0.00062
	_rot.position.y = 3.4
	add_child(_rot)
	var luz := OmniLight3D.new()
	luz.light_color = ORO
	luz.light_energy = 1.6
	luz.omni_range = 9.0
	luz.shadow_enabled = false
	luz.position.y = 1.6
	add_child(luz)

func _process(dt: float) -> void:
	_t += dt
	_pausa = maxf(_pausa - dt, 0.0)
	if not is_instance_valid(ev) or not is_instance_valid(ev.jugador):
		return
	var p := ev.jugador.global_position
	var d := Vector2(p.x - sitio.x, p.z - sitio.z).length()
	var cerca := d < CERCA and absf(p.y - sitio.y) < 3.0
	(_aro.material_override as StandardMaterial3D).albedo_color.a = 0.6 + 0.3 * sin(_t * 3.0)
	_aro.scale = Vector3(1.0, 0.25, 1.0) * (1.0 + 0.04 * sin(_t * 3.0))
	(_haz.material_override as StandardMaterial3D).albedo_color.a = clampf((d - 2.0) / 10.0, 0.05, 0.34)
	_rot.modulate.a = clampf((d - 1.5) / 4.0, 0.0, 1.0)
	if not armado:
		armado = d > ARMA
		return
	var ocupado: bool = is_instance_valid(ev.ladron) or is_instance_valid(Combate.activo) or is_instance_valid(Combate.cine) or is_instance_valid(CombateLibre.activo) or ev.game.in_menu
	if cerca and not preguntando and _pausa <= 0.0 and not ocupado and ev._preg.is_empty():
		preguntando = true
		ev.pregunta("CAPÍTULO %d · %s" % [int(cap.n), String(cap.nombre)], String(cap.donde) + ". ¿Empezar ahora?", _responde)
	elif preguntando and not cerca:
		preguntando = false                              # se ha ido sin contestar: se retira la pregunta
		ev.cierra_pregunta()

func _responde(si: bool) -> void:
	preguntando = false
	if not si:
		_pausa = 12.0                                    # que no vuelva a preguntar nada más decir que no
		armado = false
		return
	empezado = int(cap.n)
	empieza(ev.game, empezado)

## Arranca ese capítulo
static func empieza(g: Node, n: int) -> void:
	Companero.con_sebas(g.ui, _entra.bind(g, n))

static func _entra(g: Node, n: int) -> void:
	if n == 1:
		GoticRun.entrar(g)
	elif n == 2:
		SaltoRun.entrar(g)
	elif n == 3:
		SigiloRun.entrar(g)

## De vuelta a la ciudad, libre, con su gente y con el capítulo que toca esperando. Devuelve la ciudad (o null)
static func a_la_ciudad(g: Node) -> BcnRun:
	var z := BcnRun.entero("")                       # el centro entero: los barrios sueltos del principio ya no existen
	if not await BcnRun.trae(g.ui, z, "BARCELONA"):
		return null
	var r := await BcnCarga.entra(g, z, "BARCELONA")
	if r == null or r.distrito == null:
		return r
	var e := EventosCiudad.monta(r, r.distrito)
	if e:
		e.capitulos = monta(e)
	return r
