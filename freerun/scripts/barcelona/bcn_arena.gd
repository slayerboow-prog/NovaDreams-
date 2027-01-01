class_name BcnArena
extends Node3D
## Arena con física: cada pie hunde la arena y levanta un borde, arrastrar los pies deja surco, caer abre un hoyo y al correr saltan granos. En la arena se corre algo menos y se cae más blando.
## Dónde hay arena, tierra o sal lo dice mapa_arena.png (rojo, verde, azul). No toca al personaje: lee dónde tiene los pies y dibuja en una textura que lo rodea y que usa arena.gdshader.

const FRENO := 1.1                     # cuánto frena la arena seca (1/s): cuesta correr, pero no atasca
const BLANDURA := {"arena": 1.0, "sal": 0.55, "tierra": 0.30}
var run: BcnRun
var p: PlayerController
var lado := 1024                       # píxeles de la textura de huellas
var ventana := 20.0                    # metros que abarca
var huellas := 0                       # cuántas ha dejado (lo miran las pruebas)
var suelo := ""                        # arena, sal, tierra o nada
var _im: Image
var _red := Vector3.ZERO               # x0, z0, lado del mapa
var _vp: SubViewport
var _pincel: Node2D
var _cola: Array = []                  # [textura, centro en metros, giro, tamaño en metros]
var _borra: Array[Rect2] = []
var _limpia := 3
var _tex := {}
var _pie := {}
var _centro := Vector2(INF, INF)
var _granos: Array[CPUParticles3D] = []
var _g := 0
var _aire := 0.0                       # velocidad de caída antes de tocar
var _hueso := {}
var _zona: Array = []

func monta(r: BcnRun) -> bool:
	run = r
	p = r.player
	var f: String = BcnDistrito.lugar + "mapa_arena.png"
	if not ResourceLoader.exists(f) or not run.distrito.man.has("arena_red"):      # mapa sin arena: no hay nada que hacer
		set_process(false)
		set_physics_process(false)
		return false
	_im = (load(f) as Texture2D).get_image()
	if _im.is_compressed():
		_im.decompress()
	var q: Array = run.distrito.man.arena_red
	_red = Vector3(q[0], q[1], q[2])
	if not Settings.is_mobile():
		lado = 2048
		ventana = 32.0
	_vp = SubViewport.new()
	_vp.size = Vector2i(lado, lado)
	_vp.disable_3d = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_pincel = Node2D.new()
	_pincel.draw.connect(_dibuja)
	_vp.add_child(_pincel)
	add_child(_vp)
	for k: String in ["anda", "corre", "cae"]:
		_tex[k] = _suela({"anda": 0.55, "corre": 0.85, "cae": 1.0}[k])
	_tex["hoyo"] = _hoyo()
	_tex["empuje"] = _empuje()
	_tex["surco"] = _surco()
	for i in 5:
		_granos.append(_chorro())
	process_physics_priority = p.process_physics_priority + 5
	return true

func _process(_dt: float) -> void:
	for m: ShaderMaterial in BcnDistrito.arenas():
		if not m.has_meta("huellas"):
			m.set_meta("huellas", true)
			m.set_shader_parameter("huellas", _vp.get_texture())
			m.set_shader_parameter("ventana", ventana)
		m.set_shader_parameter("centro", Vector3(_centro.x, p.global_position.y, _centro.y))

## Qué hay debajo de un punto
func que_hay(q: Vector3) -> String:
	var i := Vector2i(Vector2(q.x - _red.x, q.z - _red.y) / _red.z * _im.get_width())
	if i.x < 0 or i.y < 0 or i.x >= _im.get_width() or i.y >= _im.get_height():
		return ""
	var c := _im.get_pixelv(i)
	return "arena" if c.r > 0.5 else "sal" if c.b > 0.5 else "tierra" if c.g > 0.5 else ""

func _physics_process(dt: float) -> void:
	if not is_instance_valid(p) or not is_instance_valid(run.game.rig):
		return
	var q := p.global_position
	_sigue(Vector2(q.x, q.z))
	suelo = que_hay(q)
	var en_suelo := p.is_on_floor()
	if p.sand_zones != _zona and not p.sand_zones.is_empty():
		pass                                 # las zonas de arena de otro modo de juego no se tocan
	else:
		_zona = [AABB(q - Vector3(2, 3, 2), Vector3(4, 5, 4))] if suelo == "arena" else []
		p.sand_zones = _zona
	if suelo == "arena" and en_suelo and p.state == PlayerController.State.GROUND:
		p.velocity.x *= 1.0 - FRENO * dt
		p.velocity.z *= 1.0 - FRENO * dt
	if suelo != "" and en_suelo and _aire > 3.0:
		var fz := clampf((_aire - 3.0) / 9.0, 0.0, 1.0) * float(BLANDURA[suelo])
		_cola.append([_tex.hoyo, Vector2(q.x, q.z), randf() * TAU, Vector2.ONE * lerpf(0.75, 1.7, fz)])
		_salta(q, Vector3.UP, 1.0 + fz * 2.4, lerpf(0.5, 1.0, fz))
	_aire = -p.velocity.y if not en_suelo else 0.0
	var sk: Skeleton3D = run.game.rig.human.skeleton if run.game.rig.human else null
	if sk and suelo != "":
		for l: String in ["l", "r"]:
			_mira_pie(sk, l, dt)
		if en_suelo and p.state in [PlayerController.State.SLIDE, PlayerController.State.ROLL]:      # el cuerpo entero por el suelo
			var v := Vector2(p.velocity.x, p.velocity.z)
			if v.length() > 0.5 and Engine.get_physics_frames() % 2 == 0:
				_cola.append([_tex.surco, Vector2(q.x, q.z), v.angle() + PI * 0.5, Vector2(0.62, 0.50)])
				if Engine.get_physics_frames() % 6 == 0:
					_salta(q, -p.velocity.normalized() * 0.4 + Vector3.UP, 1.5, 0.7)
	if not _cola.is_empty() or not _borra.is_empty() or _limpia > 0:
		_pincel.queue_redraw()
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _mira_pie(sk: Skeleton3D, l: String, dt: float) -> void:
	if not _hueso.has(l):
		_hueso[l] = [sk.find_bone("foot_" + l), sk.find_bone("ball_" + l)]
		_pie[l] = {"abajo": false, "pos": Vector3.ZERO, "antes": Vector3.INF, "min": 9.0}
	if _hueso[l][0] < 0 or _hueso[l][1] < 0:
		return
	var tal := sk.global_transform * sk.get_bone_global_pose(_hueso[l][0]).origin
	var pun := sk.global_transform * sk.get_bone_global_pose(_hueso[l][1]).origin
	var e: Dictionary = _pie[l]
	var h := p.sensor.ray(pun + Vector3.UP * 0.5, pun + Vector3.DOWN * 0.5)
	var va := Vector3.ZERO if e.antes == Vector3.INF else (pun - (e.antes as Vector3)) / maxf(dt, 0.001)
	e.antes = pun
	if h.is_empty():
		e.abajo = false
		return
	var alto: float = pun.y - float(h.position.y)
	var que := que_hay(pun)
	if que == "":
		e.abajo = false
		return
	var b: float = BLANDURA[que]
	var dir := Vector2(pun.x - tal.x, pun.z - tal.z)
	if dir.length() < 0.02:
		dir = Vector2(p.facing.x, p.facing.z)
	var medio := Vector2(pun.x, pun.z) - dir.normalized() * 0.045      # centro de la suela
	if not e.abajo and alto < 0.075:
		e.abajo = true
		e.pos = pun
		huellas += 1
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		if v > 2.6 and b > 0.5:      # a la carrera la arena seca se abre: un hoyo ancho y, detrás, el montón que empuja la punta
			var at := dir.normalized()
			_cola.append([_tex.empuje, medio - at * 0.06, dir.angle() + PI * 0.5, Vector2(0.44, 0.68) * lerpf(0.90, 1.35, clampf((v - 2.6) / 5.0, 0.0, 1.0))])
		_cola.append([_tex["corre" if v > 4.5 else "anda"], medio, dir.angle() + PI * 0.5, Vector2(0.17 if l == "r" else -0.17, 0.37) * lerpf(0.82, 1.0, b)])
		if v > 2.6:
			_salta(pun, -p.velocity.normalized() * 0.7 + Vector3.UP * 0.8, clampf(v * 0.26, 0.7, 2.3), clampf(v / 9.0, 0.3, 1.0) * b)
	elif e.abajo and alto > 0.13:
		e.abajo = false
	elif e.abajo and (pun - (e.pos as Vector3)).length() > 0.07 and alto < 0.075:      # el pie resbala: arrastra la arena
		var des := Vector2(medio.x - float(e.pos.x), medio.y - float(e.pos.z))
		e.pos = pun
		if des.length() < 0.8:
			var n := clampi(ceili(des.length() / 0.05), 1, 12)      # surco seguido, sin cortes entre una imagen y la siguiente
			for i in n:
				_cola.append([_tex.surco, medio - des * (float(i) / n), Vector2(va.x, va.z).angle() + PI * 0.5, Vector2(0.20, 0.24)])

# ---------------------------------------------------------------- la textura
## La textura es un mosaico que se repite cada `ventana` metros: lo que entra por delante borra lo que se dejó muy atrás
func _sigue(q: Vector2) -> void:
	var c := (q / 1.0).round()
	if _centro.x == INF or (c - _centro).length() > ventana * 0.5:
		_centro = c
		_limpia = maxi(_limpia, 1)
		_cola.clear()
		return
	if c == _centro:
		return
	var m := ventana * 0.5
	if c.x != _centro.x:
		var a := minf(c.x, _centro.x) + m if c.x > _centro.x else minf(c.x, _centro.x) - m
		_borra.append(Rect2(a, c.y - m, absf(c.x - _centro.x), ventana))
	if c.y != _centro.y:
		var a := minf(c.y, _centro.y) + m if c.y > _centro.y else minf(c.y, _centro.y) - m
		_borra.append(Rect2(c.x - m, a, ventana, absf(c.y - _centro.y)))
	_centro = c

func _dibuja() -> void:
	var k := lado / ventana
	var liso := Color(0.5, 0.5, 0.5, 1.0)
	if _limpia > 0:
		_limpia -= 1
		_pincel.draw_rect(Rect2(0, 0, lado, lado), liso)
	for r in _borra:
		var o := Vector2(fposmod(r.position.x, ventana), fposmod(r.position.y, ventana))
		for dx: float in [0.0, -ventana]:
			for dy: float in [0.0, -ventana]:
				_pincel.draw_rect(Rect2((o + Vector2(dx, dy)) * k, r.size * k), liso)
	_borra.clear()
	for s: Array in _cola:
		var o := Vector2(fposmod(s[1].x, ventana), fposmod(s[1].y, ventana))
		var t: Vector2 = s[3]
		var m := maxf(absf(t.x), absf(t.y))
		for dx: float in [-ventana, 0.0, ventana]:
			for dy: float in [-ventana, 0.0, ventana]:
				var c := o + Vector2(dx, dy)
				if c.x < -m or c.y < -m or c.x > ventana + m or c.y > ventana + m:
					continue
				_pincel.draw_set_transform(c * k, s[2], Vector2(signf(t.x), 1.0))
				_pincel.draw_texture_rect(s[0], Rect2(-t.abs() * 0.5 * k, t.abs() * k), false)
	_pincel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_cola.clear()

## Alturas en centímetros a color: 0,5 = liso, de -8 a +8 cm
static func _cm(h: float, a: float) -> Color:
	var v := clampf(0.5 + h / 16.0, 0.0, 1.0)
	return Color(v, v, v, clampf(a, 0.0, 1.0))

## Suela de zapatilla: talón y planta más hundidos, puente apenas marcado, dibujo de tacos y el borde de arena empujada
static func _suela(f: float) -> ImageTexture:
	var im := Image.create(72, 156, false, Image.FORMAT_RGBA8)
	for y in 156:
		for x in 72:
			var u := (x + 0.5) / 72.0 * 2.0 - 1.0
			var v := (y + 0.5) / 156.0 * 2.0 - 1.0      # -1 = punta
			var w := Vector2(u * 0.085, v * 0.185)      # en metros
			var punta := (w - Vector2(0.004, -0.062)) / Vector2(0.046, 0.074)
			var talon := (w - Vector2(-0.004, 0.090)) / Vector2(0.034, 0.045)
			var puente := (w - Vector2(0.006, 0.022)) / Vector2(0.027, 0.060)
			var d := minf(punta.length(), minf(talon.length(), puente.length()))
			var hon := 0.0
			if d < 1.0:
				var mas := 1.0 if minf(punta.length(), talon.length()) < 1.0 else 0.55
				hon = -3.6 * f * mas * (1.0 - pow(d, 5.0) * 0.45)
				hon += 0.45 * f * (1.0 if fposmod(w.y * 1000.0 + absf(w.x) * 420.0, 17.0) < 6.5 else 0.0) * mas
				if w.y < -0.085: hon -= 0.9 * f                # la punta empuja y se clava
			var bor := 2.9 * f * exp(-pow((d - 1.22) / 0.17, 2.0)) * (1.25 if w.y > 0.06 or w.y < -0.11 else 0.85) if d >= 1.0 else 0.0
			im.set_pixel(x, y, _cm(hon + bor, 1.0 - smoothstep(1.28, 1.62, d)))
	return ImageTexture.create_from_image(im)

static func _hoyo() -> ImageTexture:
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var ru := FastNoiseLite.new()
	ru.seed = 4
	ru.frequency = 0.05
	for y in 128:
		for x in 128:
			var w := Vector2(x - 63.5, y - 63.5) / 64.0
			var r := w.length() * (1.0 + 0.16 * ru.get_noise_2d(x, y))
			im.set_pixel(x, y, _cm(-5.2 * (1.0 - smoothstep(0.0, 0.52, r)) + 3.0 * exp(-pow((r - 0.62) / 0.13, 2.0)) + 0.5 * ru.get_noise_2d(x * 3.0, y * 3.0), 1.0 - smoothstep(0.74, 0.96, r)))
	return ImageTexture.create_from_image(im)

## Arena apartada por una zancada: hundida bajo el pie, con labio a los lados y un montón detrás
static func _empuje() -> ImageTexture:
	var im := Image.create(96, 150, false, Image.FORMAT_RGBA8)
	var ru := FastNoiseLite.new()
	ru.seed = 9
	ru.frequency = 0.07
	for y in 150:
		for x in 96:
			var w := Vector2((x + 0.5) / 48.0 - 1.0, (y + 0.5) / 75.0 - 1.0)
			var z := ru.get_noise_2d(x, y)
			var r := (w * Vector2(1.0, 1.12)).length() * (1.0 + 0.22 * z)
			var h := -2.6 * (1.0 - smoothstep(0.10, 0.55, r)) + 2.3 * exp(-pow((r - 0.64) / 0.13, 2.0)) * (0.75 + 0.9 * smoothstep(0.0, 0.8, w.y)) + 0.9 * ru.get_noise_2d(x * 2.6, y * 2.6) * (1.0 - smoothstep(0.5, 0.9, r))
			im.set_pixel(x, y, _cm(h, 1.0 - smoothstep(0.72, 0.97, r)))
	return ImageTexture.create_from_image(im)

static func _surco() -> ImageTexture:
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var u := absf((x + 0.5) / 32.0 - 1.0)
			var v := absf((y + 0.5) / 32.0 - 1.0)
			im.set_pixel(x, y, _cm(-3.4 * (1.0 - smoothstep(0.25, 0.62, u)) + 2.0 * exp(-pow((u - 0.74) / 0.11, 2.0)), (1.0 - smoothstep(0.84, 1.0, u)) * (1.0 - smoothstep(0.35, 1.0, v))))
	return ImageTexture.create_from_image(im)

# ---------------------------------------------------------------- los granos que saltan
func _chorro() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.011
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.80, 0.70, 0.54)
	mt.roughness = 1.0
	bm.material = mt
	c.mesh = bm
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.92
	c.amount = 14 if Settings.is_mobile() else 34
	c.lifetime = 0.62
	c.local_coords = false
	c.spread = 34.0
	c.gravity = Vector3(0, -9.8, 0)
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.5
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.06
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c)
	return c

func _salta(q: Vector3, dir: Vector3, v: float, _cuanto: float) -> void:
	var c := _granos[_g]
	_g = (_g + 1) % _granos.size()
	c.global_position = q + Vector3.UP * 0.02
	c.direction = dir.normalized()
	c.initial_velocity_min = v * 0.45
	c.initial_velocity_max = v
	(c.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.93, 0.92, 0.92) if suelo == "sal" else Color(0.62, 0.52, 0.38) if suelo == "tierra" else Color(0.80, 0.70, 0.54)
	c.restart()

func _exit_tree() -> void:
	if is_instance_valid(p) and p.sand_zones == _zona:
		p.sand_zones = []
