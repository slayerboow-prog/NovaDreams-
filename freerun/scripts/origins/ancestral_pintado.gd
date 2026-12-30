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
var _nubes: Array = []                  # los materiales de los bancos de nubes
var _rayos: Array = []                  # los materiales de los rayos
var _rayo_t := 2.0
var _fogonazo := 0.0
var _cual := 0
var _telones: Array = []                # los grandes bancos que lo cubren casi entero y se abren
## Las posturas: la ilustración grande y, de las dos láminas del autor, los doce pasos de su gesto (`sec_NN`) y diez posturas
## sueltas (`pose_NN`). Solo cambia de una a otra cuando la tormenta lo tiene tapado: al abrirse, se ha movido.
## De vez en cuando encadena varios pasos seguidos del gesto, con las nubes cerrándose más deprisa entre uno y otro.
const DIR := "res://assets/historia/ancestral/"
const PRINCIPAL := "pintura.jpg"
const PASOS := 12
const POSES := 10
var azar := RandomNumberGenerator.new()
var repertorio: Array = []              # las posturas sueltas que salen en este mapa (no todas en todos)
var _fase := 0                          # 0 a la vista · 1 se cierra · 2 tapado · 3 se abre
var _t_fase := 5.0
var _dura := 2.6
var _cubre := 0.0
var _cola: Array = []                   # las posturas que vienen
var _pedida := ""                       # la que se está trayendo
var _vista := PRINCIPAL
var _en_b := false                      # cuál de las dos imágenes del material es la que se ve
var _mezcla := 0.0

static func crea(ancho_m: float, semilla := 0) -> AncestralPintado:
	var a := AncestralPintado.new()
	a.ancho = ancho_m
	if semilla == 0:
		a.azar.randomize()
	else:
		a.azar.seed = semilla
	var todas := range(1, POSES + 1)
	for i in 5:                                              # cinco de las diez, distintas en cada mapa
		a.repertorio.append(todas.pop_at(a.azar.randi() % todas.size()))
	var alto := ancho_m / ASPECTO
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(ancho_m, alto)
	mi.mesh = q
	a.mat = ShaderMaterial.new()
	a.mat.shader = load("res://shaders/salto/ancestral_pintado.gdshader")
	a.mat.set_shader_parameter("pintura", load(DIR + PRINCIPAL))
	a.mat.set_shader_parameter("pintura_b", load(DIR + PRINCIPAL))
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
	a._tormenta(ancho_m, alto)
	return a

## La tormenta delante de él: bancos de nubes a tres profundidades que avanzan y lo tapan a medias, y rayos que lo encienden
func _tormenta(an: float, al: float) -> void:
	var sh: Shader = load("res://shaders/salto/ancestral_nube.gdshader")
	var ruido: Texture2D = load(DimObra.RUIDO)
	# [centro x, centro y (0 abajo..1 arriba), delante (m), ancho, alto, velocidad, espesor]
	for q: Array in [
			# abajo: bancos grandes y cerrados que le tapan de la cintura para abajo
			[0.0, 0.12, 20.0, 1.55, 0.44, 0.016, 1.3], [-0.20, 0.20, 44.0, 1.15, 0.40, -0.024, 1.2], [0.24, 0.18, 70.0, 1.15, 0.40, 0.028, 1.2],
			# a media altura: masas que cruzan por delante del pecho y de los brazos, con claros entre ellas
			[-0.30, 0.40, 30.0, 0.72, 0.40, 0.034, 1.0], [0.30, 0.42, 56.0, 0.72, 0.40, -0.040, 1.0], [0.02, 0.34, 86.0, 0.80, 0.34, 0.026, 0.9],
			# arriba: jirones que pasan por delante de los hombros y las manos; la cabeza asoma entre ellos
			[-0.36, 0.62, 38.0, 0.58, 0.30, 0.050, 0.8], [0.36, 0.66, 62.0, 0.58, 0.30, -0.044, 0.8], [0.06, 0.80, 96.0, 0.50, 0.22, 0.060, 0.6]]:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(an * float(q[3]), al * float(q[4]))
		mi.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("corre", float(q[5]))
		m.set_shader_parameter("semilla", float(_nubes.size()) * 1.37)
		m.set_shader_parameter("espesa", float(q[6]))
		m.render_priority = -19 + _nubes.size()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(an * float(q[0]), al * float(q[1]), float(q[2]) * an / 720.0)        # (las distancias están pensadas para 720 m de ancho)
		add_child(mi)
		_nubes.append(m)
	# los telones: tres bancos enormes que, cuando se cierran, solo dejan fuera la cabeza
	for q: Array in [[0.0, 0.34, 14.0, 1.75, 0.84, 0.030], [-0.20, 0.42, 36.0, 1.35, 0.74, -0.042], [0.22, 0.40, 60.0, 1.35, 0.74, 0.036]]:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(an * float(q[3]), al * float(q[4]))
		mi.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("corre", float(q[5]))
		m.set_shader_parameter("semilla", 7.0 + float(_telones.size()) * 2.3)
		m.set_shader_parameter("espesa", 0.2)
		m.render_priority = -8 + _telones.size()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(an * float(q[0]), al * float(q[1]), float(q[2]) * an / 720.0)
		add_child(mi)
		_telones.append(m)
	for k in 3:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(al * 0.5, al * 0.62)
		mi.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("modo", 1)
		m.set_shader_parameter("semilla", 0.23 + float(k) * 0.41)
		m.render_priority = -12
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(an * [-0.30, 0.27, 0.04][k], al * [0.50, 0.56, 0.66][k], (34.0 + 22.0 * float(k)) * an / 720.0)
		add_child(mi)
		_rayos.append(m)

func _process(dt: float) -> void:
	# relámpagos: cada pocos segundos uno, que parpadea dos o tres veces y enciende las nubes y la figura
	_rayo_t -= dt
	if _rayo_t <= 0.0:
		_rayo_t = randf_range(2.2, 6.5)
		_fogonazo = 1.0
		_cual = randi() % maxi(_rayos.size(), 1)
		for i in _rayos.size():
			(_rayos[i] as ShaderMaterial).set_shader_parameter("semilla", randf() * 5.0)
	# las nubes se cierran y se abren: a ratos se le ve casi entero y a ratos solo la cabeza. Tapado del todo, cambia de
	# postura; al abrirse parece que se ha movido
	_t_fase -= dt
	match _fase:
		0:
			if _t_fase <= 0.0:
				_prepara()
				_fase = 1
				_dura = 1.5 if not _cola.is_empty() else 2.6
				_t_fase = _dura
		1:
			_cubre = smoothstep(0.0, 1.0, 1.0 - _t_fase / _dura)
			if _t_fase <= 0.0:
				_cambia()
				_fase = 2
				_t_fase = 0.9
		2:
			_cubre = 1.0
			if _t_fase <= 0.0:
				_fase = 3
				_t_fase = _dura
		3:
			_cubre = smoothstep(0.0, 1.0, _t_fase / _dura)
			if _t_fase <= 0.0:
				_fase = 0
				# en mitad de un gesto, poco rato a la vista: el siguiente paso llega enseguida
				_t_fase = 1.9 if not _cola.is_empty() else azar.randf_range(4.5, 8.5)
	for m: ShaderMaterial in _telones:
		m.set_shader_parameter("espesa", lerpf(0.10, 1.75, _cubre * _cubre))
	_mezcla = move_toward(_mezcla, 1.0 if _en_b else 0.0, dt / 0.7)
	mat.set_shader_parameter("mezcla", _mezcla)
	_fogonazo = maxf(_fogonazo - dt * 3.2, 0.0)
	var f := _fogonazo * (0.55 + 0.45 * sin(_fogonazo * 38.0))
	for i in _rayos.size():
		(_rayos[i] as ShaderMaterial).set_shader_parameter("rayo", f if i == _cual else 0.0)
	for m: ShaderMaterial in _nubes:
		m.set_shader_parameter("rayo", f * 0.8)
	if mat != null:
		mat.set_shader_parameter("brillo", 0.92 + f * 0.9)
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

## Qué postura viene: si no hay un gesto en marcha, elige — unos pasos seguidos del gesto, una postura suelta o la grande
func _prepara() -> void:
	if _cola.is_empty():
		var r := azar.randf()
		if r < 0.38:
			var n := azar.randi_range(3, 5)
			var de := azar.randi_range(1, PASOS - n + 1)
			for k in n:
				_cola.append("sec_%02d.jpg" % (de + k))
		elif r < 0.80 or _vista == PRINCIPAL:
			var c := "pose_%02d.jpg" % int(repertorio[azar.randi() % repertorio.size()])
			if c == _vista:
				c = PRINCIPAL
			_cola.append(c)
		else:
			_cola.append(PRINCIPAL)
	_pedida = String(_cola.pop_front())
	ResourceLoader.load_threaded_request(DIR + _pedida)

## Tapado del todo: la postura nueva entra en la imagen que no se ve y las dos se funden
func _cambia() -> void:
	if _pedida == "":
		return
	var t := ResourceLoader.load_threaded_get(DIR + _pedida) as Texture2D
	if t == null:
		_pedida = ""
		return
	var prin := _pedida == PRINCIPAL
	var hueco := "a" if _en_b else "b"
	mat.set_shader_parameter("pintura" if _en_b else "pintura_b", t)
	mat.set_shader_parameter("rel_" + hueco, 1.0 if prin else clampf(float(t.get_width()) / float(t.get_height()) / ASPECTO, 0.4, 1.0))
	mat.set_shader_parameter("principal_" + hueco, 1.0 if prin else 0.0)
	_en_b = not _en_b
	_vista = _pedida
	_pedida = ""
	for g: Array in _giran:                              # las órbitas de las manos son de la postura grande
		(g[0] as Node3D).visible = prin
	_fogonazo = 1.0                                      # y un relámpago, que lo disimula

## Para verlo: las posturas que vienen, a mano ("sec_03.jpg", "pose_08.jpg", "pintura.jpg")
func ensaya(posturas: Array, espera := 1.0) -> void:
	_cola = posturas.duplicate()
	_fase = 0
	_t_fase = espera
