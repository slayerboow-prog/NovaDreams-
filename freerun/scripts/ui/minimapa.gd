class_name Minimapa
extends Control
## Minimapa: redondo, semitransparente y sin borde (se desvanece), arriba a la derecha. Gira con la
## cámara (arriba = hacia donde miras). El atleta es la flecha blanca del centro y la flecha
## amarilla guía hacia el objetivo, con la distancia.
##
## No dibuja la escena otra vez: explora el terreno con unos pocos rayos por paso y guarda la altura
## de cada celda en una textura pequeña que se reutiliza al avanzar (rejilla circular). Así vale para
## la ciudad, las Ruinas y los interiores, donde enseña la planta en la que estás y no el tejado.

const N := 80                    # celdas por lado
const CELDA := 1.0               # m por celda
const ALCANCE := 34.0            # m del centro al borde visible
const RAYOS := 36                # por paso de física mientras se rellena (de dentro afuera: lo cercano sale al momento)
const MIRADAS := 700             # celdas que se repasan por paso buscando las que faltan (al cambiar de celda casi todas valen)
const REPASO := 6                # por paso cuando ya está lleno (puertas, puentes que caen)
const NADA := -9999.0
const AMARILLO := HudEstilo.ORO

var game: Node
var img: Image
var tex: ImageTexture
var mat: ShaderMaterial
var fondo: ColorRect
var bajo_techo := false
var objetivo: Variant = null     # Vector3 o null
var _de := PackedInt32Array()    # qué celda del mundo guarda cada hueco (para saber si es vieja)
var _orden: Array[Vector2i] = [] # celdas de dentro afuera
var _i := 0
var _llena := false
var _centro := Vector2i(999999, 0)
var _sucia := false
var _t_techo := 0.0
var _t := 0.0
var _q := PhysicsRayQueryParameters3D.new()

func setup(g: Node) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img = Image.create(N, N, false, Image.FORMAT_RGH)
	img.fill(Color(0, 0, 0))
	tex = ImageTexture.create_from_image(img)
	_de.resize(N * N)
	_de.fill(-1)
	var r := int(ALCANCE / CELDA) + 2
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			if x * x + z * z <= r * r:
				_orden.append(Vector2i(x, z))
	_orden.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	fondo = ColorRect.new()
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/minimapa.gdshader")
	mat.set_shader_parameter("alturas", tex)
	mat.set_shader_parameter("lado", N * CELDA)
	mat.set_shader_parameter("alcance", ALCANCE)
	mat.set_shader_parameter("celdas", float(N))
	fondo.material = mat
	fondo.show_behind_parent = true
	add_child(fondo)

func _activo() -> bool:
	if game == null or game.in_menu or game.player == null or not game.ui.hud.visible:
		return false
	# en una partida competitiva el marcador ocupa ese sitio
	return game.mode == null or not game.mode.is_comp()

func borra() -> void:
	_de.fill(-1)
	img.fill(Color(0, 0, 0))
	_i = 0
	_llena = false
	_sucia = true

func _physics_process(dt: float) -> void:
	if not _activo():
		return
	var p: Vector3 = game.player.global_position
	var esp: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	_t_techo -= dt
	if _t_techo <= 0.0:
		_t_techo = 0.4
		_q.from = p + Vector3.UP * 1.9
		_q.to = p + Vector3.UP * 16.0
		_q.hit_from_inside = false
		_q.collision_mask = game.player.collision_mask
		_q.exclude = [game.player.get_rid()]
		var techo := not esp.intersect_ray(_q).is_empty()
		if techo != bajo_techo:
			bajo_techo = techo
			_i = 0                           # se vuelve a explorar encima de lo que había, sin apagón
			_de.fill(-1)
			_llena = false
	var c := Vector2i(floori(p.x / CELDA), floori(p.z / CELDA))
	if c != _centro:
		if Vector2(c - _centro).length() > 20.0:
			borra()                          # reaparición o cambio de mundo
		_centro = c
		_i = 0
		_llena = false
	var quedan := REPASO if _llena else RAYOS
	var mirar := MIRADAS if not _llena else REPASO
	while quedan > 0 and mirar > 0:
		mirar -= 1
		if _i >= _orden.size():
			_i = 0
			_llena = true
			break
		var w := c + _orden[_i]
		_i += 1
		var k := posmod(w.y, N) * N + posmod(w.x, N)
		var id := (w.x + 8192) * 16384 + (w.y + 8192)
		if _de[k] == id and not _llena:
			continue
		_de[k] = id
		quedan -= 1
		_explora(esp, w, p.y)

func _explora(esp: PhysicsDirectSpaceState3D, w: Vector2i, y: float) -> void:
	var x := (w.x + 0.5) * CELDA
	var z := (w.y + 0.5) * CELDA
	var arriba := y + (2.1 if bajo_techo else 45.0)
	_q.from = Vector3(x, arriba, z)
	_q.to = Vector3(x, y - 30.0, z)
	_q.hit_from_inside = bajo_techo
	var h := esp.intersect_ray(_q)
	var alto := NADA if h.is_empty() else float(h.position.y)
	var tipo := 0.0 if h.is_empty() else 1.0
	for b: AABB in game.player.water_volumes:
		if x > b.position.x and x < b.end.x and z > b.position.z and z < b.end.z and b.end.y > alto and b.end.y < arriba:
			alto = b.end.y
			tipo = 0.5                       # agua
	# 1 = suelo · 0,5 = agua · 0,25 = vacío · 0 = sin explorar
	img.set_pixel(posmod(w.x, N), posmod(w.y, N), Color(alto if tipo > 0.0 else y - 30.0, tipo if tipo > 0.0 else 0.25, 0))
	_sucia = true

## A dónde lleva la flecha: destino marcado en el mapa, objetivo de la misión o siguiente puerta.
func _busca_objetivo() -> Variant:
	if game.waypoint and game.waypoint.target != null:
		return game.waypoint.target
	if game.mode and game.mode.has_method("marker"):
		return game.mode.marker()
	var ct = game.course_tracker
	if ct and ct.active >= 0 and ct.active < ct.courses.size():
		var c: Dictionary = ct.courses[ct.active]
		var g: Array = c.get("gates", [])
		return g[ct.next_gate] if ct.next_gate < g.size() else c.get("finish")
	return null

func _process(dt: float) -> void:
	visible = _activo()
	if not visible:
		return
	_t += dt
	if _sucia and Engine.get_process_frames() % 3 == 0:
		tex.update(img)
		_sucia = false
	objetivo = _busca_objetivo()
	var r := radio()
	fondo.position = centro() - Vector2(r, r)
	fondo.size = Vector2(r, r) * 2.0
	var p: Vector3 = game.player.global_position
	mat.set_shader_parameter("jugador", p)
	mat.set_shader_parameter("giro", _rumbo())
	if not Settings.is_mobile() or Engine.get_process_frames() % 4 == 0:      # las marcas, quince veces por segundo: rehacerlas en cada imagen cuesta
		queue_redraw()

func _s() -> float:
	return clampf(size.y / 720.0, 0.55, 2.4)

func radio() -> float:
	return 78.0 * _s()

func centro() -> Vector2:
	var s := _s()
	if not game.ui.touch.visible:
		return Vector2(size.x - 112.0 * s, 330.0 * s)      # teclado: bajo la barra de energía y el aro del truco
	if Settings.left_handed:
		return Vector2(size.x - 100.0 * s, 96.0 * s)       # los botones de arriba están al otro lado
	return Vector2(size.x - 178.0 * s, 170.0 * s)          # móvil: el hueco entre la fila de botones, MULTI y AGARRAR

## Ángulo de la cámara sobre el suelo.
func _rumbo() -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 0.0
	var f := -cam.global_basis.z
	return atan2(-f.x, -f.z)

func _a_pantalla(d: Vector3) -> Vector2:
	return Vector2(d.x, d.z).rotated(_rumbo())

func _draw() -> void:
	if game == null or game.player == null:
		return
	var s := _s()
	var c := centro()
	var r := radio()
	var pl: PlayerController = game.player
	# aro fino con el norte
	draw_arc(c, r, 0.0, TAU, 72, HudEstilo.LINEA, maxf(1.3 * s, 1.0), true)
	var no := _a_pantalla(Vector3(0, 0, -1))
	draw_arc(c, r, no.angle() - 0.5, no.angle() + 0.5, 20, HudEstilo.BLANCO, 3.5 * s, true)
	var fn := int(13 * s)
	HudEstilo.centro(self, c + no * (r - 14.0 * s) + Vector2(0, fn * 0.36), "N", fn, HudEstilo.BLANCO, 0.0, 700, false)
	# atleta: flecha blanca hacia donde mira
	var f := _a_pantalla(pl.facing)
	_flecha(c, f.angle() + PI * 0.5, 8.5 * s, Color.WHITE)
	if objetivo == null:
		return
	var d: Vector3 = (objetivo as Vector3) - pl.global_position
	var v := _a_pantalla(d)
	var m := Vector2(d.x, d.z).length()
	var px := v / ALCANCE * r
	var lat := 0.5 + 0.5 * sin(_t * 4.0)
	if m < ALCANCE * 0.78:
		# ya está dentro del mapa: el punto exacto, con un latido
		draw_circle(c + px, (7.0 + 5.0 * lat) * s, Color(AMARILLO, 0.25 * (1.0 - lat) + 0.1))
		draw_circle(c + px, 6.0 * s, Color(0, 0, 0, 0.55))
		draw_circle(c + px, 4.5 * s, AMARILLO)
	if m > 4.0:
		var u := v.normalized()
		_flecha(c + u * (r * 0.9 + 2.0 * lat * s), u.angle() + PI * 0.5, 12.0 * s, AMARILLO)
	var t := HudEstilo.metros(m)
	var fs := int(18 * s)
	var w := HudEstilo.mide(t, fs)
	var y := c.y + r + 20.0 * s
	HudEstilo.rombo(self, Vector2(c.x - w * 0.5 - 13.0 * s, y - 6.0 * s), 7.5 * s)
	HudEstilo.txt(self, Vector2(c.x - w * 0.5, y), t, fs, HudEstilo.BLANCO)
	if absf(d.y) > 3.0:
		HudEstilo.flecha(self, Vector2(c.x + w * 0.5 + 13.0 * s, y - 6.0 * s), 6.0 * s, d.y < 0.0, AMARILLO)

func _flecha(c: Vector2, ang: float, t: float, col: Color) -> void:
	var forma := [Vector2(0, -1.15), Vector2(0.8, 0.85), Vector2(0, 0.4), Vector2(-0.8, 0.85)]
	for paso in [[1.35, Color(0, 0, 0, 0.5)], [1.0, col]]:
		var pts := PackedVector2Array()
		for q: Vector2 in forma:
			pts.append(c + (q * t * float(paso[0])).rotated(ang))
		draw_colored_polygon(pts, paso[1])
