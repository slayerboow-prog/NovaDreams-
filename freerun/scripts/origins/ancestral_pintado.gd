class_name AncestralPintado
extends Node3D
## El Ancestral como fondo pintado y vivo. Hace su gesto despacio, sin cortes: de cada postura a la siguiente la imagen se
## deforma (las manos, los codos y el pecho viajan de un sitio al otro) y a mitad de camino, cuando la tormenta más lo
## tapa, una se funde con la otra. Entre postura y postura se queda un rato quieto; en la de reposo, más.
## Mira hacia +Z. `ancho`: metros de lado a lado.   AncestralPintado.crea(ancho)

const ASPECTO := 1158.0 / 798.0
const DIR := "res://assets/historia/ancestral/"
const PASOS := 12
## De cada paso al siguiente, lo más que se desplaza algo (en fracción del lienzo): la escala de su textura de flujo
const FLUJO_MAX := [0.19599, 0.49346, 0.14449, 0.37229, 0.08271, 0.19974, 0.18578, 0.47683, 0.39694, 0.24244, 0.27966, 0.11898]
## En cada paso, dónde están la gema del pecho y las dos manos (para que su luz vaya con ellas)
const PUNTOS := [
	[Vector2(.555, .47), Vector2(.13, .70), Vector2(.90, .61)], [Vector2(.565, .47), Vector2(.13, .725), Vector2(.81, .41)],
	[Vector2(.57, .43), Vector2(.23, .24), Vector2(.84, .30)], [Vector2(.60, .42), Vector2(.28, .10), Vector2(.80, .22)],
	[Vector2(.56, .48), Vector2(.14, .48), Vector2(.82, .31)], [Vector2(.585, .43), Vector2(.22, .52), Vector2(.82, .31)],
	[Vector2(.57, .46), Vector2(.21, .68), Vector2(.88, .42)], [Vector2(.585, .49), Vector2(.25, .51), Vector2(.875, .47)],
	[Vector2(.53, .525), Vector2(.06, .23), Vector2(.83, .92)], [Vector2(.60, .48), Vector2(.45, .71), Vector2(.88, .80)],
	[Vector2(.53, .54), Vector2(.22, .95), Vector2(.82, .95)], [Vector2(.59, .47), Vector2(.145, .765), Vector2(.93, .67)]]
var mat: ShaderMaterial
var ancho := 800.0
var azar := RandomNumberGenerator.new()
var _nubes: Array = []                  # los materiales de los bancos de nubes
var _rayos: Array = []                  # los materiales de los rayos
var _rayo_t := 2.0
var _fogonazo := 0.0
var _cual := 0
var _telones: Array = []                # los grandes bancos que lo cubren casi entero y se abren
var _reloj := 0.0
var paso := 0                           # en qué postura está (0..11); va hacia la siguiente
var _u := 0.0                           # cuánto lleva del movimiento (0..1)
var _quieto := 3.0                      # lo que le queda de estar quieto antes de moverse
var _dura := 8.0
var _sig_pedida := -1                   # la postura de después, que se va trayendo mientras tanto

static func crea(ancho_m: float, semilla := 0) -> AncestralPintado:
	var a := AncestralPintado.new()
	a.ancho = ancho_m
	if semilla == 0:
		a.azar.randomize()
	else:
		a.azar.seed = semilla
	var alto := ancho_m / ASPECTO
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(ancho_m, alto)
	mi.mesh = q
	a.mat = ShaderMaterial.new()
	a.mat.shader = load("res://shaders/salto/ancestral_pintado.gdshader")
	a.mat.set_shader_parameter("ruido", load(DimObra.RUIDO))
	a.mat.render_priority = -20
	mi.material_override = a.mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = alto * 0.5
	a.add_child(mi)
	a.empieza_en(a.azar.randi() % PASOS)
	a._tormenta(ancho_m, alto)
	return a

static func _imagen(i: int) -> String:
	return DIR + "sec_%02d.jpg" % (posmod(i, PASOS) + 1)

## Se coloca en una postura (0..11), quieto, con la siguiente ya preparada
func empieza_en(i: int, espera := 3.0) -> void:
	paso = posmod(i, PASOS)
	_u = 0.0
	_quieto = espera
	_sig_pedida = -1
	mat.set_shader_parameter("imagen_a", load(_imagen(paso)))
	mat.set_shader_parameter("imagen_b", load(_imagen(paso + 1)))
	_pon_flujo()

func _pon_flujo() -> void:
	mat.set_shader_parameter("flujo", load(DIR + "flujo_%02d.png" % (paso + 1)))
	mat.set_shader_parameter("flujo_max", float(FLUJO_MAX[paso]))
	_dura = 6.5 + 9.0 * float(FLUJO_MAX[paso])                  # cuanto más recorrido, más tarda: nunca va deprisa
	mat.set_shader_parameter("paso", 0.0)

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
		_rayo_t = azar.randf_range(2.6, 7.0)
		_fogonazo = 1.0
		_cual = azar.randi() % maxi(_rayos.size(), 1)
		for i in _rayos.size():
			(_rayos[i] as ShaderMaterial).set_shader_parameter("semilla", azar.randf() * 5.0)
	# el gesto: quieto un rato, y luego va de esta postura a la siguiente, arrancando y frenando despacio
	var e := 0.0
	if _quieto > 0.0:
		_quieto -= dt
		if _sig_pedida < 0:                              # mientras está quieto se trae la postura de después de la siguiente
			_sig_pedida = posmod(paso + 2, PASOS)
			ResourceLoader.load_threaded_request(_imagen(_sig_pedida))
	else:
		_u = minf(_u + dt / _dura, 1.0)
		e = _u * _u * _u * (_u * (_u * 6.0 - 15.0) + 10.0)
		if _u >= 1.0:                                    # ha llegado: la segunda pasa a ser la primera, sin que se note
			var b: Texture2D = mat.get_shader_parameter("imagen_b")
			var c := ResourceLoader.load_threaded_get(_imagen(_sig_pedida)) as Texture2D if _sig_pedida >= 0 else load(_imagen(paso + 2)) as Texture2D
			paso = posmod(paso + 1, PASOS)
			mat.set_shader_parameter("imagen_a", b)
			mat.set_shader_parameter("imagen_b", c)
			_pon_flujo()
			_u = 0.0
			e = 0.0
			_sig_pedida = -1
			# en las posturas de reposo (la primera y la última) se queda más; en mitad del gesto, poco
			_quieto = azar.randf_range(7.0, 15.0) if paso == 0 else (azar.randf_range(2.5, 5.0) if paso == PASOS - 1 else azar.randf_range(0.6, 2.2))
	mat.set_shader_parameter("paso", e)
	var pa: Array = PUNTOS[paso]
	var pb: Array = PUNTOS[posmod(paso + 1, PASOS)]
	mat.set_shader_parameter("gema", (pa[0] as Vector2).lerp(pb[0], e))
	mat.set_shader_parameter("mano_i", (pa[1] as Vector2).lerp(pb[1], e))
	mat.set_shader_parameter("mano_d", (pa[2] as Vector2).lerp(pb[2], e))
	# las nubes: van y vienen por su cuenta y, además, se espesan justo cuando una postura se funde con la otra
	_reloj += dt
	var vaiven := 0.5 + 0.5 * sin(TAU * _reloj / 19.0 - 1.2)
	var funde := exp(-pow((e - 0.5) / 0.20, 2.0))
	var cubre := maxf(vaiven * 0.62, funde * 0.92)
	for m: ShaderMaterial in _telones:
		m.set_shader_parameter("espesa", lerpf(0.10, 1.75, cubre * cubre))
	_fogonazo = maxf(_fogonazo - dt * 3.2, 0.0)
	var f := _fogonazo * (0.55 + 0.45 * sin(_fogonazo * 38.0))
	for i in _rayos.size():
		(_rayos[i] as ShaderMaterial).set_shader_parameter("rayo", f if i == _cual else 0.0)
	for m: ShaderMaterial in _nubes:
		m.set_shader_parameter("rayo", f * 0.8)
	mat.set_shader_parameter("brillo", 0.92 + f * 0.9)
