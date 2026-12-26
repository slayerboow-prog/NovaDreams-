class_name Vor
extends Node3D
## VOR, la entidad que concede deseos. Escena reutilizable: scenes/vor/vor.tscn
##
## Mide 100 unidades y mira hacia +Z; quien la use la escala al tamaño que toque. No tiene luces, ni
## colisiones, ni lógica de historia: solo existe, respira y se manifiesta.
##   aparece()            manifestación completa (DURA segundos)
##   manipula()           alza una mano, la adelanta hacia quien mira y la energía se concentra en su palma
##   momento(t)           coloca la manifestación en el segundo t (sirve para grabar y para probar)

signal manifestado

const DURA := 21.0
const DURA_GESTO := 14.0
const PALMA := {"der": Vector3(-62.6, 68.7, 32.6), "izq": Vector3(68.0, 63.0, 26.1)}
const HOMBRO := {"der": Vector3(-13, 74, 0), "izq": Vector3(13, 74, 0)}
const CODO := {"der": Vector3(-34, 53, 5), "izq": Vector3(35, 52, 3)}
const MUNECA := {"der": Vector3(-57, 61, 24), "izq": Vector3(60, 57, 18)}
const ADELANTA := Vector3(15.0, 3.0, 15.0)        # del brazo abierto al brazo que se tiende
const ABAJO := {"der": Vector3(17.0, -31.0, 0.0), "izq": Vector3(-19.0, -28.0, 4.0)}
const MANO := preload("res://shaders/vor/mano.gdshader")
const MANO_NACE := preload("res://shaders/vor/mano_nace.gdshader")
const NUCLEO := Vector3(0, 63, 14.6)
const CABEZA := Vector3(0, 100.0, 2.6)

var reloj := 0.0
var energia := 1.0
var t_aparece := -1.0                    # -1: ya está; si no, segundos de manifestación
var t_gesto := -1.0
var ofrece := 0.0                        # 0 recogido, 1 mano adelantada (lo mueve manipula(), o quien quiera)
var ofrece_quieto := 0.0                 # postura de base que se le pide desde fuera
var mats := {}                           # nombre → ShaderMaterial
var piezas := {}
var manos := {}
var _todos: Array[ShaderMaterial] = []
var _heb: Texture2D
var _motas: ShaderMaterial
var _anillos: Array = []
var _der := Vector3.ZERO
var _izq := Vector3.ZERO

func _ready() -> void:
	_heb = load("res://assets/vor/hebras.png")
	var g: Node3D = (load("res://assets/vor/vor.glb") as PackedScene).instantiate()
	add_child(g)
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name)
		piezas[n] = m
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 40.0
		if n.begins_with("anillo") or n.begins_with("pecho"):
			var i := int(n.right(1))
			var a := _mat("anillo", n)
			a.set_shader_parameter("brillo", 1.0 if n.begins_with("anillo") else 1.35)
			a.set_shader_parameter("fase", i * 0.23)
			_anillos.append([m, a, i, n.begins_with("pecho")])
			m.material_override = a
		elif n.begins_with("mano_"):
			var a := _mat("mano", n)
			var l := n.right(3)
			a.set_shader_parameter("palma", PALMA[l] + Vector3(0, 7, 0))
			a.set_shader_parameter("muneca", MUNECA[l])
			a.set_shader_parameter("codo", CODO[l])
			m.material_override = a
			manos[l] = m
		elif n == "cabeza":
			m.material_override = _mat("cabeza", n)
		else:
			var a := _mat("manto", n)
			a.set_shader_parameter("deshilado", {"velo": 1.15, "tunica": 0.75, "manto": 1.0, "manga_der": 0.95, "manga_izq": 0.95, "jirones": 0.9}.get(n, 0.0))
			a.set_shader_parameter("claro", {"velo": 0.55, "esclavina_0": 0.4, "esclavina_1": 0.6, "jirones": 0.45, "manga_der": 0.35, "manga_izq": 0.35, "manto": 0.18}.get(n, 0.0))
			a.set_shader_parameter("caida", 1.0 if n in ["tunica", "manto"] else 0.0)
			m.material_override = a
	var f := MeshInstance3D.new()
	f.mesh = load("res://assets/vor/filamentos.res")
	f.material_override = _mat("filamento", "filamentos")
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(f)
	piezas["filamentos"] = f
	_luz("corona", CABEZA + Vector3(0, 1, -5), 62.0, Color(1.0, 0.64, 0.30), 0.42, 0.0, 3.0)
	_luz("aura", Vector3(0, 66, -16), 210.0, Color(1.0, 0.56, 0.26), 0.30, 0.55, 1.7)
	_luz("rayos", CABEZA + Vector3(0, 1, -6), 120.0, Color(1.0, 0.62, 0.28), 0.42, 1.0, 2.0)
	_luz("nucleo", NUCLEO + Vector3(0, 0, 1.0), 30.0, Color(1.0, 0.74, 0.40), 1.0, 0.0, 4.5)
	_luz("nucleo_c", NUCLEO + Vector3(0, 0, 1.6), 9.0, Color(1.0, 0.93, 0.78), 2.6, 0.0, 3.0)
	_luz("palma_der", PALMA.der + Vector3(0, 5, 0), 26.0, Color(1.0, 0.66, 0.30), 0.45, 0.0, 3.0)
	_luz("palma_izq", PALMA.izq + Vector3(0, 5, 0), 26.0, Color(1.0, 0.66, 0.30), 0.40, 0.0, 3.0)
	# niebla encendida que lo envuelve: detrás del cuerpo, bajo los brazos y entre los pliegues
	for h in [["h0", Vector3(0, 74, -20), 150.0, 0.55], ["h1", Vector3(-38, 38, -12), 104.0, 0.80], ["h2", Vector3(40, 36, -12), 104.0, 0.80],
			["h3", Vector3(-48, -14, -30), 130.0, 0.38], ["h4", Vector3(50, -18, -30), 130.0, 0.38], ["h5", Vector3(-84, 48, -34), 120.0, 0.32], ["h6", Vector3(88, 44, -34), 120.0, 0.32],
			["h7", Vector3(-34, 22, 34), 78.0, 0.20], ["h8", Vector3(30, 6, 36), 86.0, 0.22], ["h9", Vector3(-4, -26, 38), 100.0, 0.26]]:      # nebulosas que le cruzan por delante
		var i := int(String(h[0]).substr(1))
		_luz(h[0], h[1], h[2], Color(1.0, 0.60 + 0.03 * (i % 3), 0.28 + 0.04 * (i % 2)), h[3], 0.0, 1.35)
		if i >= 7:
			(mats[h[0]] as ShaderMaterial).set_shader_parameter("color", [Color(0.62, 0.42, 0.95), Color(0.35, 0.50, 0.95), Color(0.70, 0.48, 0.80)][i - 7])
		(mats[h[0]] as ShaderMaterial).set_shader_parameter("humo", 1.0)
	_polvo()
	momento(-1.0)

func _mat(sh: String, n: String) -> ShaderMaterial:
	var a := ShaderMaterial.new()
	a.shader = load("res://shaders/vor/%s.gdshader" % sh)
	a.set_shader_parameter("hebras", _heb)
	mats[n] = a
	_todos.append(a)
	return a

func _luz(n: String, p: Vector3, d: float, c: Color, f: float, r: float, dur: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = QuadMesh.new()
	m.position = p
	m.scale = Vector3.ONE * d
	m.extra_cull_margin = 200.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := _mat("resplandor", n)
	a.set_shader_parameter("color", c)
	a.set_shader_parameter("rayos", r)
	a.set_shader_parameter("dureza", dur)
	a.set_meta("f", f)
	m.material_override = a
	add_child(m)
	piezas[n] = m

func _polvo() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 900
	mm.custom_aabb = AABB(Vector3(-130, -30, -130), Vector3(260, 180, 260))
	var r := RandomNumberGenerator.new()
	r.seed = 417
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		var alto := r.randf_range(-10, 118)
		mm.set_instance_custom_data(i, Color(r.randf(), 14.0 + pow(r.randf(), 1.4) * 86.0, alto, 0.05 + pow(r.randf(), 6.0) * 0.34))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	_motas = _mat("mota", "motas")
	m.material_override = _motas
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	piezas["motas"] = m

func aparece() -> void:
	t_gesto = -1.0
	ofrece = 0.0
	momento(0.0)

func manipula() -> void:
	if t_aparece < 0.0:
		t_gesto = 0.0

func ocupado() -> bool:
	return t_aparece >= 0.0 or t_gesto >= 0.0

func _process(dt: float) -> void:
	reloj += dt
	if t_aparece >= 0.0:
		t_aparece += dt
		if t_aparece >= DURA:
			t_aparece = -1.0
			manifestado.emit()
	if t_gesto >= 0.0:
		t_gesto += dt
		if t_gesto >= DURA_GESTO:
			t_gesto = -1.0
	_pinta()

func momento(t: float) -> void:
	t_aparece = t if t < DURA else -1.0
	_pinta()

## Hombro, codo y muñeca con huesos de longitud fija. Devuelve [cuánto se mueve el codo, la muñeca, y el giro del antebrazo].
func _brazo(l: String, d: Vector3) -> Array:
	var h: Vector3 = HOMBRO[l]
	var c: Vector3 = CODO[l]
	var w: Vector3 = MUNECA[l]
	var l1 := h.distance_to(c)
	var l2 := c.distance_to(w)
	var v := w + d - h
	var n := clampf(v.length(), absf(l1 - l2) + 1.0, (l1 + l2) * 0.985)
	v = v.normalized()
	var a := (l1 * l1 - l2 * l2 + n * n) / (2.0 * n)
	# el codo cuelga: hacia abajo y un poco hacia fuera, como en reposo
	var eje := (w - h).normalized()
	var polo := (c - h) - eje * (c - h).dot(eje)
	polo = polo - v * polo.dot(v)
	var c1 := h + v * a + polo.normalized() * sqrt(maxf(l1 * l1 - a * a, 0.0))
	var w1 := h + v * n
	var b := Basis(Quaternion((w - c).normalized(), (w1 - c1).normalized()))
	return [c1 - c, w1 - w, Transform3D(b, c1 - b * c)]

static func _s(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

## Todo sale del reloj y de dos tiempos: nada se acumula, así que se puede saltar a cualquier instante.
func _pinta() -> void:
	var t := t_aparece if t_aparece >= 0.0 else DURA
	var vivo := t_aparece < 0.0
	# late despacio, nunca igual dos veces
	var lat := pow(0.5 + 0.5 * sin(reloj * 0.9), 3.0) * 0.6 + 0.4 * pow(0.5 + 0.5 * sin(reloj * 0.37 + 1.0), 2.0)
	energia = 0.86 + 0.26 * lat
	var g := 0.0
	var car := 0.0
	if t_gesto >= 0.0:
		g = _s(0.0, 5.5, t_gesto) * (1.0 - _s(9.8, DURA_GESTO, t_gesto))
		car = _s(4.0, 7.0, t_gesto) * (1.0 - _s(8.6, 10.6, t_gesto))
	ofrece = maxf(g, ofrece_quieto)
	# 1 anillos · 2 energía · 3 silueta · 4 núcleo · 5 cuerpo · 6 manos
	var cuerpo := _s(7.0, 15.0, t)
	var fil := _s(9.5, 17.0, t)
	var fm := _s(10.2, 15.2, t)          # las manos nacen con el cuerpo, antes de que el brazo se alce
	var sube := _s(13.4, 20.8, t)
	var des := _s(11.2, 11.7, t) * (1.0 - _s(11.7, 14.5, t))          # el núcleo se enciende de golpe
	var resp := Vector3(0.5 * sin(reloj * 0.31), 1.2 * sin(reloj * 0.23), 0.6 * cos(reloj * 0.27))
	_der = ABAJO.der * (1.0 - sube) + ADELANTA * ofrece + resp
	_izq = ABAJO.izq * (1.0 - sube) + Vector3(-resp.x, resp.y * 0.8 + 0.7 * sin(reloj * 0.19 + 2.0), resp.z) + Vector3(2.0, 3.5, -2.0) * g
	var bd := _brazo("der", _der)
	var bi := _brazo("izq", _izq)
	_der = bd[1]
	_izq = bi[1]
	for a in _todos:
		a.set_shader_parameter("reloj", reloj)
		a.set_shader_parameter("energia", energia * (1.0 + des * 0.8 + car * 0.12))
	for n in ["tunica", "manto", "manga_der", "manga_izq", "esclavina_0", "esclavina_1", "velo", "jirones", "filamentos", "cabeza"]:
		var a: ShaderMaterial = mats[n]
		a.set_shader_parameter("brazo_der", _der)
		a.set_shader_parameter("brazo_izq", _izq)
		a.set_shader_parameter("codo_der", bd[0])
		a.set_shader_parameter("codo_izq", bi[0])
		a.set_shader_parameter("forma", fil if n == "filamentos" else cuerpo)
		(piezas[n] as Node3D).visible = cuerpo > 0.001
	mats["filamentos"].set_shader_parameter("fuerza", 0.85)
	for l: String in manos:
		var m: MeshInstance3D = manos[l]
		var s := -1.0 if l == "der" else 1.0
		# mano y antebrazo son un solo hueso: gira con el antebrazo, alrededor del codo
		m.transform = (bd if l == "der" else bi)[2]
		m.visible = fm > 0.001
		mats["mano_" + l].set_shader_parameter("forma", fm)
		var sh: Shader = MANO if fm >= 1.0 else MANO_NACE
		if (mats["mano_" + l] as ShaderMaterial).shader != sh:
			(mats["mano_" + l] as ShaderMaterial).shader = sh
		# gesto lento y contenido: muñeca y dedos acompañan, nunca a la vez
		_dedo(m, "cierra", clampf((1.0 - sube) * 0.75 + 0.12 + 0.10 * sin(reloj * 0.33 + s) + (0.50 * car if l == "der" else 0.12 * g), 0.0, 1.0))
		_dedo(m, "onda", 0.5 + 0.5 * sin(reloj * 0.41 + s * 1.7))
		_dedo(m, "abre", (0.6 * _s(1.0, 4.5, t_gesto) * (1.0 - car) if l == "der" and t_gesto >= 0.0 else 0.0))
		_dedo(m, "dobla", clampf(0.35 + 0.30 * sin(reloj * 0.27 + s * 2.0) - (1.0 - sube) * 1.0 + (0.3 * car if l == "der" else 0.0), -1.0, 1.0))
		var pl: Vector3 = PALMA[l]
		var lz: Node3D = piezas["palma_" + l]
		lz.position = m.transform * (pl + Vector3(0, 5, 0))
		lz.scale = Vector3.ONE * (26.0 + (16.0 * car if l == "der" else 0.0))
		_fuerza("palma_" + l, fm * (1.0 + (2.2 * car if l == "der" else 0.0)) * energia)
	for e in _anillos:
		var m: MeshInstance3D = e[0]
		var i: int = e[2]
		var pecho: bool = e[3]
		var ini := 9.8 + i * 0.7 if pecho else 2.0 + (3 - i) * 1.3
		var f := _s(ini, ini + 3.2, t)
		(e[1] as ShaderMaterial).set_shader_parameter("forma", f)
		m.visible = f > 0.001
		var vel: float = [0.10, -0.06, 0.035, -0.022][i] * (1.6 if pecho else 1.0)
		var giro := reloj * vel + (1.0 - f) * 1.4
		var inc := Vector3(sin(reloj * 0.11 + i) * 0.035 * (i + 1), cos(reloj * 0.09 + i * 1.3) * 0.045 * (i + 1), 0.0) * (0.25 if pecho else 1.0)
		m.basis = Basis.from_euler(inc) * Basis(Vector3(0, 0, 1), giro)
	var foco := _s(3.0, 8.5, t) * (1.0 - _s(11.2, 12.4, t))           # la energía acude al pecho antes de que haya cuerpo
	_fuerza("corona", _s(8.5, 13.5, t) * energia + 0.35 * _s(2.5, 6.0, t) * (1.0 - _s(8.5, 13.5, t)))
	_fuerza("aura", _s(7.0, 14.0, t) * (0.9 + 0.1 * energia) + 0.4 * foco)
	for i in 10:
		_fuerza("h%d" % i, _s(6.0 + i * 0.7, 13.0 + i * 0.5, t) * (0.88 + 0.12 * energia) + 0.25 * foco)
	_fuerza("rayos", _s(9.5, 15.0, t) * (0.75 + 0.5 * lat) + des * 0.9)
	_fuerza("nucleo", foco * 0.55 + _s(11.2, 11.7, t) * energia + des * 2.4)
	_fuerza("nucleo_c", foco * 0.45 + _s(11.2, 11.7, t) * energia + des * 1.5)
	_motas.set_shader_parameter("concentra", foco * 0.9)
	_motas.set_shader_parameter("fuerza", 0.25 + 0.95 * _s(2.0, 7.0, t))
	position_y_flota(vivo)

var _y0 := NAN
func position_y_flota(_vivo: bool) -> void:
	# flotación extremadamente lenta, sobre la altura a la que la hayan colocado
	if is_nan(_y0):
		_y0 = position.y
	position.y = _y0 + 1.1 * sin(reloj * 0.17) * scale.y

func _fuerza(n: String, f: float) -> void:
	var a: ShaderMaterial = mats[n]
	a.set_shader_parameter("fuerza", f * float(a.get_meta("f")))
	(piezas[n] as Node3D).visible = f > 0.002

func _dedo(m: MeshInstance3D, k: String, v: float) -> void:
	var i := m.find_blend_shape_by_name(k)
	if i >= 0:
		m.set_blend_shape_value(i, v)

## Dónde está ahora la palma, en el mundo.
func palma(l := "der") -> Vector3:
	return global_transform * ((manos[l] as MeshInstance3D).transform * (PALMA[l] as Vector3))
