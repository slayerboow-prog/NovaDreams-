class_name RuinsMech
extends Node3D
## ORIGINS · mecanismos de las Ruinas. Cada uno es una pieza con su soporte, su movimiento y su
## colisión real (AnimatableBody3D). Los dibuja su sala; aquí se mueven y se comprueban.
##   plate   placa de presión que abre verjas durante unos segundos
##   gate    verja de bronce que sube y vuelve a bajar
##   pend    hoja que oscila colgada de una viga: si te da, te tira
##   lift    losa con contrapeso: sube con tu peso y baja si te vas
##   crumble losa que tiembla y se cae (vuelve a su sitio al rato)
##   column  columna que se desploma y hace de puente
##   ball    esfera de piedra que rueda por un camino y rompe un muro
##   drop    trozo de suelo o techo que cae

signal hit(kind: String)
signal sound(kind: String, vol: float, pitch: float)

var player: PlayerController
var parts: Array = []
var clock := 0.0
var _hit_cd := 0.0
var _dust: Array = []
var _dust_i := 0

func _ready() -> void:
	for i in 4:
		_dust.append(_make_dust())

func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 16
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.0, 0.2, 1.0)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -1.2, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.4
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.9
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.width = 32
	g.height = 32
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.8))
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	m.albedo_texture = g
	q.material = m
	p.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.72, 0.58, 0.42, 0.55))
	ramp.set_color(1, Color(0.72, 0.6, 0.46, 0.0))
	p.color_ramp = ramp
	p.top_level = true
	add_child(p)
	return p

func dust(at: Vector3, ext := Vector3(1, 0.2, 1)) -> void:
	var p: CPUParticles3D = _dust[_dust_i]
	_dust_i = (_dust_i + 1) % _dust.size()
	p.global_position = at
	p.emission_box_extents = ext
	p.restart()
	p.emitting = true

# ------------------------------------------------------------------ construir

## Cuerpo móvil hijo de `parent` con las piezas que dibuje `draw` (coordenadas de la pieza)
static func body(parent: Node3D, pos: Vector3, size: Vector3, draw: Callable, shape_off := Vector3.ZERO) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.sync_to_physics = true
	b.position = pos
	parent.add_child(b)
	var k := RuinsKit.new(b, "Mesh")
	k.chunk_size = 1000000.0
	k.vis_end = 220.0
	draw.call(k)
	k.commit()
	if size != Vector3.ZERO:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = shape_off
		b.add_child(cs)
	return b

func gate(parent: Node3D, pos: Vector3, w: float, h: float) -> Dictionary:
	var b := body(parent, pos + Vector3.UP * h * 0.5, Vector3(w, h, 0.24), func(k: RuinsKit):
		var n := int(w / 0.42)
		for i in n + 1:
			var x := -w * 0.5 + 0.08 + (w - 0.16) * i / n
			k.bevel_box(Vector3(x, 0, 0), Vector3(0.11, h, 0.13), "ru_bronze~", 0.0, false, 0.02)
			k.bevel_box(Vector3(x, -h * 0.5 + 0.02, 0), Vector3(0.07, 0.28, 0.07), "ru_gold~", 45.0, false, 0.02)
		for y: float in [-0.32, 0.0, 0.32]:
			k.bevel_box(Vector3(0, y * h, 0), Vector3(w, 0.16, 0.2), "ru_bronze~", 0.0, false, 0.03)
		k.cyl(Vector3.ZERO, 0.42, 0.26, "ru_gold~", false, Basis(Vector3.RIGHT, PI * 0.5), 18))
	var g := {"kind": "gate", "node": b, "y0": b.position.y, "h": h, "k": 0.0, "until": -1.0, "hold": false}
	parts.append(g)
	return g

func plate(parent: Node3D, pos: Vector3, s: float, gates: Array, secs: float) -> Dictionary:
	var b := body(parent, pos + Vector3.UP * 0.05, Vector3(s, 0.16, s), func(k: RuinsKit):
		k.bevel_box(Vector3.ZERO, Vector3(s, 0.16, s), "ru_gold~", 0.0, false, 0.04)
		k.bevel_box(Vector3.UP * 0.06, Vector3(s * 0.72, 0.09, s * 0.72), "ru_glyph_on~", 0.0, false, 0.02))
	var p := {"kind": "plate", "node": b, "y0": b.position.y, "s": s, "gates": gates, "secs": secs, "on": false, "left": 0.0}
	parts.append(p)
	return p

## Hoja colgada de `pos` (pivote) que barre en el eje X de la sala
func pend(parent: Node3D, pos: Vector3, length: float, period: float, phase: float, angle := 58.0) -> void:
	var b := body(parent, pos, Vector3.ZERO, func(k: RuinsKit):
		k.cyl(Vector3.ZERO, 0.2, 1.0, "ru_bronze~", false, Basis(Vector3.RIGHT, PI * 0.5), 14)
		k.bevel_box(Vector3(0, -length * 0.5, 0), Vector3(0.14, length, 0.14), "ru_bronze~", 0.0, false, 0.02)
		k.bevel_box(Vector3(0, -length + 0.62, 0), Vector3(0.5, 0.3, 0.42), "ru_gold~", 0.0, false, 0.05)
		# hoja en media luna
		for i in 9:
			var a := lerpf(-1.05, 1.05, i / 8.0)
			k.box_basis(Vector3(sin(a) * 0.78, -length + 0.55 - cos(a) * 0.62, 0), Vector3(0.27, 0.42, 0.1), Basis(Vector3.BACK, a), "ru_bronze~", false)
			k.box_basis(Vector3(sin(a) * 1.0, -length + 0.55 - cos(a) * 0.82, 0), Vector3(0.3, 0.12, 0.045), Basis(Vector3.BACK, a), "steel", false))
	parts.append({"kind": "pend", "node": b, "len": length, "period": period, "phase": phase, "ang": deg_to_rad(angle), "side": 0.0})

## Losa de contrapeso: sube `rise` metros. El contrapeso y las cadenas van al lado, a `cw` de la losa.
func lift(parent: Node3D, pos: Vector3, size: Vector2, rise: float, secs: float, cw: Vector3) -> Dictionary:
	var b := body(parent, pos - Vector3.UP * 0.2, Vector3(size.x, 0.4, size.y), func(k: RuinsKit):
		k.bevel_box(Vector3.ZERO, Vector3(size.x, 0.4, size.y), "ru_stone~", 0.0, false, 0.05)
		k.bevel_box(Vector3.UP * 0.16, Vector3(size.x * 0.6, 0.1, size.y * 0.6), "ru_glyph_on~", 0.0, false, 0.02)
		k.bevel_box(Vector3.DOWN * 0.05, Vector3(size.x + 0.1, 0.1, size.y + 0.1), "ru_gold~", 0.0, false, 0.02))
	var c := body(parent, pos + cw + Vector3.UP * (rise + 0.8), Vector3(0.9, 1.3, 0.9), func(k: RuinsKit):
		k.bevel_box(Vector3.ZERO, Vector3(0.9, 1.3, 0.9), "ru_big~", 0.0, false, 0.08)
		k.bevel_box(Vector3.UP * 0.5, Vector3(0.98, 0.12, 0.98), "ru_bronze~", 0.0, false, 0.02)
		k.cyl(Vector3(0, 4.6, 0), 0.05, 8.0, "ru_bronze~", false))
	var l := {"kind": "lift", "node": b, "cw": c, "y0": b.position.y, "c0": c.position.y, "size": size, "rise": rise, "secs": secs, "k": 0.0, "off": 0.0}
	parts.append(l)
	return l

func crumble(parent: Node3D, pos: Vector3, size: Vector3, delay := 0.55, back := 4.0) -> Dictionary:
	var b := body(parent, pos - Vector3.UP * size.y * 0.5, size, func(k: RuinsKit):
		k.bevel_box(Vector3.ZERO, size, "ru_wall~", 0.0, false, 0.07)
		k.bevel_box(Vector3(size.x * 0.18, -size.y * 0.55, 0), Vector3(size.x * 0.5, size.y * 0.5, size.z * 0.6), "ru_dark~", 8.0, false, 0.08))
	var c := {"kind": "crumble", "node": b, "p0": b.position, "size": size, "delay": delay, "back": back, "t": -1.0, "vy": 0.0, "gone": false}
	parts.append(c)
	return c

## Columna en pie en `base` que cae hacia `dir` (horizontal) y queda tumbada como puente a la altura `top_y`
func column(parent: Node3D, base: Vector3, length: float, r: float, dir: Vector3, secs := 1.5) -> Dictionary:
	var piv := Node3D.new()
	piv.position = base
	piv.rotation.y = atan2(-dir.x, -dir.z)
	parent.add_child(piv)
	var b := body(piv, Vector3.ZERO, Vector3(r * 1.7, length, r * 1.7), func(k: RuinsKit):
		var n := int(round(length / 1.6))
		for i in n:
			k.cyl(Vector3(0, length * (i + 0.5) / n, 0), r * (1.0 if i % 2 == 0 else 0.95), length / n - 0.03, "ru_stone~", false, Basis(Vector3.UP, i * 0.6), 16)
		k.bevel_box(Vector3(0, length - 0.2, 0), Vector3(r * 2.1, 0.4, r * 2.1), "ru_gold~", 0.0, false, 0.05), Vector3(0, length * 0.5, 0))
	var c := {"kind": "column", "node": b, "piv": piv, "len": length, "r": r, "secs": secs, "t": -1.0, "done": false}
	parts.append(c)
	return c

func ball(parent: Node3D, path: Array, r: float, speed: float) -> Dictionary:
	var b := body(parent, path[0], Vector3.ZERO, func(k: RuinsKit):
		k.blob(Vector3.ZERO, Vector3.ONE * r, "ru_big~", 1.0, 0.02, 14, 22)
		k.tube(_ring(r * 1.0), _same(0.13, 25), "ru_gold~", 6))
	b.visible = false
	var l := 0.0
	for i in path.size() - 1:
		l += (path[i + 1] as Vector3).distance_to(path[i])
	var d := {"kind": "ball", "node": b, "path": path, "r": r, "speed": speed, "s": -1.0, "len": l, "on_reach": [], "stay": false}
	parts.append(d)
	return d

static func _ring(r: float) -> Array:
	var a := []
	for i in 25:
		a.append(Vector3(0, cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * r)
	return a

static func _same(v: float, n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(v)
	return a

## Trozo que cae al activarlo (suelo de la sala central, techos, muro roto)
func drop(parent: Node3D, pos: Vector3, size: Vector3, mat: String, delay := 0.0, push := Vector3.ZERO) -> Dictionary:
	var b := body(parent, pos, size, func(k: RuinsKit): k.bevel_box(Vector3.ZERO, size, mat, 0.0, false, 0.06))
	var d := {"kind": "drop", "node": b, "p0": pos, "delay": delay, "push": push, "t": -1.0, "v": Vector3.ZERO, "spin": Vector3(sin(pos.x * 3.1), cos(pos.z * 2.7), sin(pos.z + pos.x)) * 1.1}
	parts.append(d)
	return d

# ------------------------------------------------------------------ mover

static func trigger(p: Dictionary) -> void:
	if float(p.get("t", 0.0)) < 0.0:
		p.t = 0.0
	if p.kind == "ball" and p.s < 0.0:
		p.s = 0.0

static func reset(p: Dictionary) -> void:
	var b: AnimatableBody3D = p.node
	match String(p.kind):
		"crumble":
			p.t = -1.0
			p.vy = 0.0
			p.gone = false
			b.position = p.p0
			b.visible = true
		"column":
			p.t = -1.0
			p.done = false
			b.rotation.x = 0.0
		"drop":
			p.t = -1.0
			p.v = Vector3.ZERO
			b.transform = Transform3D(Basis(), p.p0)
			b.visible = true
			_solid(b, true)
		"ball":
			p.s = -1.0
			b.visible = false
			for r in p.on_reach:
				r[2] = false
		"gate":
			p.until = -1.0
			p.hold = false

static func _solid(b: Node, on: bool) -> void:
	for c in b.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)

## ¿Está el atleta de pie encima? (caja de la pieza, con margen de los pies)
func _on_top(b: Node3D, half: Vector2, top: float, m := 0.22) -> bool:
	if player == null:
		return false
	var l := b.global_transform.affine_inverse() * player.global_position
	return absf(l.x) < half.x + m and absf(l.z) < half.y + m and l.y > top - 0.12 and l.y < top + 0.28

func _physics_process(dt: float) -> void:
	if not is_visible_in_tree() or player == null:
		return
	clock += dt
	_hit_cd = maxf(_hit_cd - dt, 0.0)
	var pp := player.global_position
	for p: Dictionary in parts:
		var b: AnimatableBody3D = p.node
		if p.kind != "ball" and b.global_position.distance_squared_to(pp) > 3600.0:
			continue                          # solo se mueve lo que está cerca (60 m)
		match String(p.kind):
			"gate":
				var want := 1.0 if p.hold or clock < float(p.until) else 0.0
				# sube deprisa y baja frenando, sin aplastar: si estás debajo se espera
				if want < float(p.k):
					var l := (b.get_parent() as Node3D).to_local(pp) - b.position
					if absf(l.z) < 0.7 and absf(l.x) < 4.0 and float(p.k) < 1.01:
						want = float(p.k)
				p.k = move_toward(float(p.k), want, dt * (2.6 if want > float(p.k) else 1.3))
				var e := smoothstep(0.0, 1.0, float(p.k))
				b.position.y = float(p.y0) + e * (float(p.h) - 0.25)
			"plate":
				var on := _on_top(b, Vector2(p.s, p.s) * 0.5, 0.08)
				if on:
					if not p.on:
						sound.emit("plate", 0.9, 0.8)
					for g: Dictionary in p.gates:
						g.until = clock + float(p.secs)
				p.on = on
				p.left = maxf(float(p.gates[0].until) - clock, 0.0) if not p.gates.is_empty() else 0.0
				b.position.y = move_toward(b.position.y, float(p.y0) - (0.09 if on else 0.0), dt * 0.8)
			"pend":
				var a := sin(TAU * (clock / float(p.period) + float(p.phase))) * float(p.ang)
				b.rotation.z = a
				var side := signf(a)
				if side != p.side:
					p.side = side
					if b.global_position.distance_to(pp) < 14.0:
						sound.emit("whoosh", 0.5, 0.7)
				var tip := b.global_transform * Vector3(0, -float(p.len) + 0.1, 0)
				var d := (pp + Vector3.UP * 0.95) - tip
				var ax := b.global_transform.basis.z.normalized()
				if absf(d.dot(ax)) < 0.42 and (d - ax * d.dot(ax)).length() < 1.05 and _hit_cd <= 0.0 and player.state != PlayerController.State.CRASH:
					var dirx := b.global_transform.basis.x.normalized() * signf(cos(TAU * (clock / float(p.period) + float(p.phase))))
					_strike(dirx * 6.0 + Vector3.UP * 3.0, "pend")
			"lift":
				var sz: Vector2 = p.size
				if _on_top(b, sz * 0.5, 0.2):
					p.off = 1.6
				else:
					p.off = maxf(float(p.off) - dt, 0.0)
				var go := 1.0 if float(p.off) > 0.0 else 0.0
				var was := float(p.k)
				p.k = move_toward(was, go, dt / float(p.secs))
				if was == 0.0 and float(p.k) > 0.0:
					sound.emit("stone", 0.7, 0.7)
				var y := smoothstep(0.0, 1.0, float(p.k)) * float(p.rise)
				b.position.y = float(p.y0) + y
				(p.cw as Node3D).position.y = float(p.c0) - y
			"crumble":
				_tick_crumble(p, b, dt)
			"column":
				if float(p.t) >= 0.0 and not p.done:
					p.t = float(p.t) + dt
					var k := clampf(float(p.t) / float(p.secs), 0.0, 1.0)
					b.rotation.x = -PI * 0.5 * k * k * k
					if k >= 1.0:
						p.done = true
						sound.emit("stone", 1.0, 0.5)
						dust(b.global_transform * Vector3(0, float(p.len) * 0.7, 0), Vector3(1.6, 0.3, 1.6))
			"ball":
				if float(p.s) >= 0.0 and not p.stay:
					_tick_ball(p, b, dt)
			"drop":
				if float(p.t) >= 0.0 and b.visible:
					p.t = float(p.t) + dt
					if float(p.t) > float(p.delay):
						if p.v == Vector3.ZERO:
							p.v = p.push + Vector3.DOWN * 0.01
							_solid(b, false)
						p.v += Vector3.DOWN * 16.0 * dt
						b.position += p.v * dt
						b.rotation += p.spin * dt
						if b.position.y < float(p.p0.y) - 30.0:
							b.visible = false
					elif float(p.t) > float(p.delay) - 0.35:
						b.position = p.p0 + Vector3(sin(clock * 70.0), cos(clock * 83.0), 0) * 0.02

func _tick_crumble(p: Dictionary, b: AnimatableBody3D, dt: float) -> void:
	var sz: Vector3 = p.size
	if float(p.t) < 0.0:
		if _on_top(b, Vector2(sz.x, sz.z) * 0.5, sz.y * 0.5):
			p.t = 0.0
			sound.emit("stone", 0.6, 1.1)
		return
	p.t = float(p.t) + dt
	var t := float(p.t)
	if t < float(p.delay):
		b.position = p.p0 + Vector3(sin(clock * 75.0), 0, cos(clock * 91.0)) * 0.018
	elif not p.gone:
		p.vy = float(p.vy) - 17.0 * dt
		b.position.y += float(p.vy) * dt
		if b.position.y < float(p.p0.y) - 14.0:
			p.gone = true
			b.visible = false
	elif float(p.back) > 0.0 and t > float(p.back) and (player.global_position - (b.get_parent() as Node3D).to_global(p.p0)).length() > 1.6:
		reset(p)
		b.reset_physics_interpolation()

func _tick_ball(p: Dictionary, b: AnimatableBody3D, dt: float) -> void:
	b.visible = true
	p.s = float(p.s) + float(p.speed) * dt * clampf(0.35 + float(p.s) * 0.12, 0.35, 1.0)
	var s := float(p.s)
	var path: Array = p.path
	var left := s
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var c: Vector3 = path[i + 1]
		var l := a.distance_to(c)
		if left <= l:
			var dir := (c - a) / l
			b.position = a + dir * left
			var ax := Vector3.UP.cross(Vector3(dir.x, 0, dir.z)).normalized()
			if ax.length() > 0.5:
				b.basis = (Basis(ax, float(p.speed) * dt / float(p.r)) * b.basis).orthonormalized()
			break
		left -= l
	for r in p.on_reach:                      # [distancia, acción, hecho]
		if not r[2] and s >= float(r[0]):
			r[2] = true
			(r[1] as Callable).call()
	if s >= float(p.len):
		p.stay = true
	var d := player.global_position + Vector3.UP * 0.9 - b.global_position
	if d.length() < float(p.r) + 0.4 and _hit_cd <= 0.0 and player.state != PlayerController.State.CRASH:
		_strike(Vector3(d.x, 0, d.z).normalized() * 7.0 + Vector3.UP * 3.5, "ball")

func _strike(push: Vector3, kind: String) -> void:
	_hit_cd = 1.2
	sound.emit("bail", 0.9, 0.9)
	player.knock(push)
	hit.emit(kind)
