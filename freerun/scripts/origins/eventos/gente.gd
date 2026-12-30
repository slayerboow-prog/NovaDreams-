class_name Gente
extends Node3D
## UNA PERSONA DE LA CIUDAD para las misiones y los sucesos: el mismo cuerpo realista de los peatones (NpcActor), que
## anda, corre, se gira hacia quien le interesa, lleva algo en la mano (cámara, bolso, móvil, mochila), hace un gesto
## (sacar una foto, levantar los brazos, señalar) y dice una frase corta sobre la cabeza.
##   var g := Gente.crea(padre, sitio, azar, "camara")
##   g.ve_a(punto, 1.4) · g.mira_a(punto) · g.gesto("foto", 1.5) · g.dice("¡Socorro!", 3.0)
var actor: NpcActor
var destino: Variant = null             # hacia dónde va (o null: quieta)
var paso := 1.4                         # m/s cuando va a algún sitio
var hacia: Variant = null               # a qué mira cuando está quieta
var lleva := ""
var _vel := 0.0
var _gesto := ""
var _gesto_t := 0.0
var _rumbo := 0.0
var _rotulo: Label3D
var _rot_t := 0.0
var _cosa: MeshInstance3D

static func crea(padre: Node, sitio: Vector3, azar: RandomNumberGenerator, con := "") -> Gente:
	var g := Gente.new()
	padre.add_child(g)
	g.global_position = sitio
	g.actor = NpcActor.new()
	g.add_child(g.actor)
	if not g.actor.build(azar):
		g.queue_free()
		return null
	g.actor.phase = azar.randf() * TAU
	g._rumbo = azar.randf() * TAU
	g.lleva = con
	if con != "":
		g._pon_cosa(con)
	g._rotulo = Label3D.new()
	g._rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	g._rotulo.no_depth_test = true
	g._rotulo.fixed_size = true
	g._rotulo.pixel_size = 0.0009
	g._rotulo.font_size = 34
	g._rotulo.outline_size = 10
	g._rotulo.modulate = Color(1, 1, 1)
	g._rotulo.outline_modulate = Color(0, 0, 0, 0.85)
	g._rotulo.position = Vector3(0, 2.05, 0)
	g._rotulo.visible = false
	g.add_child(g._rotulo)
	g.vive(0.0)
	return g

## Lo que lleva en la mano derecha (cajas pequeñas: se leen de lejos y no pesan)
func _pon_cosa(que: String) -> void:
	var medidas := {"camara": Vector3(0.15, 0.1, 0.09), "bolso": Vector3(0.3, 0.22, 0.1), "movil": Vector3(0.075, 0.15, 0.012), "mochila": Vector3(0.3, 0.42, 0.16)}
	var tonos := {"camara": Color(0.08, 0.08, 0.09), "bolso": Color(0.55, 0.16, 0.14), "movil": Color(0.05, 0.05, 0.06), "mochila": Color(0.16, 0.3, 0.5)}
	_cosa = MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = medidas.get(que, Vector3(0.15, 0.1, 0.1))
	_cosa.mesh = caja
	var m := StandardMaterial3D.new()
	m.albedo_color = tonos.get(que, Color(0.2, 0.2, 0.2))
	m.roughness = 0.6
	_cosa.material_override = m
	_cosa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if que == "mochila":
		(actor.joints["spine"] as Node3D).add_child(_cosa)
		_cosa.position = Vector3(0, 0.3, -0.2)
	else:
		(actor.joints["elbow_r"] as Node3D).add_child(_cosa)
		_cosa.position = Vector3(0, -0.31, 0.04)

func suelta_cosa() -> void:
	if is_instance_valid(_cosa):
		_cosa.queue_free()
	lleva = ""

func ve_a(punto: Vector3, a_que_paso := 1.4) -> void:
	destino = punto
	paso = a_que_paso

func para() -> void:
	destino = null

func mira_a(punto: Variant) -> void:
	hacia = punto

func gesto(cual: String, dura: float) -> void:
	_gesto = cual
	_gesto_t = dura

func dice(texto: String, dura: float) -> void:
	_rotulo.text = texto
	_rotulo.visible = true
	_rot_t = dura

func velocidad() -> float:
	return _vel

func vive(dt: float) -> void:
	var quiere := 0.0
	var a_donde: Variant = hacia
	if destino != null:
		var d: Vector3 = (destino as Vector3) - global_position
		d.y = 0.0
		if d.length() < 0.25:
			destino = null
		else:
			quiere = paso
			a_donde = global_position + d
			global_position += d.normalized() * minf(_vel * dt, d.length())
			global_position.y = lerpf(global_position.y, (destino as Vector3).y, clampf(dt * 6.0, 0.0, 1.0))
	_vel = move_toward(_vel, quiere, dt * 9.0)
	if a_donde != null:
		var v: Vector3 = (a_donde as Vector3) - global_position
		if Vector2(v.x, v.z).length() > 0.05:
			_rumbo = lerp_angle(_rumbo, atan2(v.x, v.z), clampf(dt * (9.0 if destino != null else 4.0), 0.0, 1.0))
	rotation.y = _rumbo
	actor.animate(_vel, dt)
	# el gesto, por encima del andar
	_gesto_t -= dt
	if _gesto_t > 0.0:
		var w := clampf(_gesto_t / 0.25, 0.0, 1.0)
		match _gesto:
			"foto":          # las dos manos a la cara, con la cámara
				_brazo("r", Vector3(-1.25, 0.0, -0.35), Vector3(-1.75, 0.0, 0.0), w)
				_brazo("l", Vector3(-1.2, 0.0, 0.4), Vector3(-1.8, 0.0, 0.0), w)
			"arriba":        # los dos brazos arriba: aplauden, celebran
				var b := sin(Time.get_ticks_msec() * 0.012) * 0.18
				_brazo("r", Vector3(-2.7 + b, 0.0, -0.25), Vector3(-0.35, 0.0, 0.0), w)
				_brazo("l", Vector3(-2.7 - b, 0.0, 0.25), Vector3(-0.35, 0.0, 0.0), w)
			"senala":        # un brazo estirado al frente
				_brazo("r", Vector3(-1.5, 0.0, 0.0), Vector3(-0.08, 0.0, 0.0), w)
			"manos":         # las manos a la cabeza
				_brazo("r", Vector3(-2.3, 0.0, -0.5), Vector3(-2.0, 0.0, 0.0), w)
				_brazo("l", Vector3(-2.3, 0.0, 0.5), Vector3(-2.0, 0.0, 0.0), w)
		actor.human.sync(0.0)
	if _rot_t > 0.0:
		_rot_t -= dt
		if _rot_t <= 0.0:
			_rotulo.visible = false

func _brazo(lado: String, hombro: Vector3, codo: Vector3, w: float) -> void:
	var h := actor.joints["shoulder_" + lado] as Node3D
	var c := actor.joints["elbow_" + lado] as Node3D
	h.quaternion = h.quaternion.slerp(Quaternion.from_euler(hombro), w)
	c.quaternion = c.quaternion.slerp(Quaternion.from_euler(codo), w)

## Dónde lleva la cámara (para el destello)
func mano() -> Vector3:
	return (actor.joints["elbow_r"] as Node3D).global_position + Vector3.UP * 0.1
