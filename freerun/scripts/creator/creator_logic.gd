class_name CreatorLogic
extends RefCounted
## FREERUN CREATOR · señales entre piezas y comportamiento de propulsores y trampas.
##
## Cada emisor (pulsador, sensor, temporizador, combinador, estrella, checkpoint) está encendido o
## apagado; c.out dice a qué piezas llega. Una pieza sin conexiones funciona sola. Con conexiones
## funciona mientras alguna esté encendida (o al revés con c.inv). Las señales avanzan un eslabón
## por paso de física: se pueden encadenar, y un bucle de conexiones no bloquea el juego.
## En el editor no hay atleta: las piezas se mueven solas para ver qué hacen.

const S := PlayerController.State
const GREEN := Color("14c850")
const RED := Color("e01818")

var w: CreatorWorld
var on := {}                         # emisor -> encendido
var inputs := {}                     # pieza -> [emisores que le llegan]
var st := {}                         # estado propio de cada pieza
var gems_total := 0
var gems_got := 0
var dirty := true
var _cd := 0.0
var _boost := {}                     # impulso en curso {id, t, power, keep, dir, slow}

func _init(world: CreatorWorld) -> void:
	w = world

## Vuelve todo al principio (empezar o repetir la partida)
func reset() -> void:
	on.clear()
	st.clear()
	_boost = {}
	_cd = 0.0
	gems_got = 0
	dirty = true
	for id in w.movers:
		w.movers[id].tt = 0.0
	if w.player and is_instance_valid(w.player):
		w.player.launch_vmax = 0.0

func _link() -> void:
	dirty = false
	inputs.clear()
	gems_total = 0
	for o in w.map.objs:
		if String(o.t) == "gem":
			gems_total += 1
		if not CreatorCatalog.info(String(o.t)).get("emit", false):
			continue
		for x in (o.get("c", {}) as Dictionary).get("out", []):
			var tid := int(x)
			if not inputs.has(tid):
				inputs[tid] = []
			(inputs[tid] as Array).append(int(o.i))

func linked(id: int) -> bool:
	return not w.editor and inputs.has(id)

func signal_in(id: int) -> bool:
	for src in inputs.get(id, []):
		if on.get(src, false):
			return true
	return false

func powered(id: int, c: Dictionary) -> bool:
	if not linked(id):
		return true
	return signal_in(id) != (int(c.get("inv", 0)) == 1)

func _s(id: int) -> Dictionary:
	if not st.has(id):
		st[id] = {}
	return st[id]

# ================================================================== un paso

func tick(dt: float) -> void:
	if dirty:
		_link()
	var live := not w.editor and w.player != null and is_instance_valid(w.player)
	_cd = maxf(_cd - dt, 0.0)
	if live:
		_emitters(dt)
	for id in w.movers:
		var mv: Dictionary = w.movers[id]
		if not is_instance_valid(mv.node):
			continue
		if powered(id, mv.o.get("c", {})):
			mv.tt += dt
		animate(id, mv, dt)
		if live:
			_affect(id, mv, dt)
	if live:
		_boost_tick(dt)

func _emitters(dt: float) -> void:
	var feet := w.player.global_position
	var before := on.duplicate()
	for o in w.map.objs:
		var d := CreatorCatalog.info(String(o.t))
		if not d.get("emit", false):
			continue
		var id := int(o.i)
		var c: Dictionary = o.get("c", {})
		var s := _s(id)
		var kind := String(d.get("dyn", d.get("fn", "")))
		match kind:
			"switch", "sensor", "gem", "cp":
				var hit := _inside(o, feet, kind)
				var edge := hit and not bool(s.get("was", false))
				s.was = hit
				var mode := String(c.get("mode", "once")) if kind in ["switch", "sensor"] else "once"
				match mode:
					"hold": on[id] = hit
					"toggle":
						if edge:
							on[id] = not bool(on.get(id, false))
					"timed":
						if hit:
							s.t = float(c.get("dur", 4.0))
						else:
							s.t = maxf(float(s.get("t", 0.0)) - dt, 0.0)
						on[id] = float(s.t) > 0.0
					_:
						if edge and not bool(on.get(id, false)):
							on[id] = true
							if kind == "gem":
								gems_got += 1
								w.gem_taken.emit(gems_got, gems_total)
			"timer":
				if not linked(id) or signal_in(id) != (int(c.get("inv", 0)) == 1):
					s.t = float(s.get("t", 0.0)) + dt
				else:
					s.t = 0.0
				var wait := float(c.get("wait", 2.0))
				var cyc := wait + float(c.get("dur", 2.0))
				var tt := float(s.t)
				if int(c.get("loop", 1)) == 1:
					tt = fposmod(tt, cyc)
				on[id] = float(s.t) > 0.0 and tt >= wait and tt < cyc
			"logic":
				var src: Array = inputs.get(id, [])
				var n := 0
				for x in src:
					if before.get(x, false):
						n += 1
				match String(c.get("op", "and")):
					"and": on[id] = n > 0 and n == src.size()
					"or": on[id] = n > 0
					_: on[id] = n == 0
		if bool(on.get(id, false)) != bool(before.get(id, false)) and kind in ["switch", "sensor"]:
			w.signal_changed.emit(id, bool(on[id]))

## ¿El atleta está pisando / cruzando el emisor?
func _inside(o: Dictionary, feet: Vector3, kind: String) -> bool:
	var s := CreatorMap.obj_size(o)
	var lp := _local(o, feet)
	match kind:
		"switch":
			return absf(lp.x) < s.x * 0.5 + 0.12 and absf(lp.z) < s.z * 0.5 + 0.12 and lp.y > -0.1 and lp.y < s.y + 0.2
		"sensor":
			return absf(lp.x) < s.x * 0.5 and absf(lp.z) < 0.3 and lp.y > -1.6 and lp.y < s.y
		"gem":
			return Vector2(lp.x, lp.z).length() < 0.85 and lp.y > -1.5 and lp.y < 1.7
	return w.inside(o, feet + Vector3.UP * 0.9, 0.15)

func _local(o: Dictionary, p: Vector3) -> Vector3:
	return (w.global_transform * CreatorMap.obj_xf(o)).affine_inverse() * p

# ================================================================== movimiento de las piezas

## Encendido de las piezas de ciclo: con señal, mientras llega; sin conexiones, a su ritmo
func _cycle(id: int, mv: Dictionary) -> bool:
	var c: Dictionary = mv.o.get("c", {})
	if linked(id):
		return powered(id, c)
	var a := float(c.get("on", 1.5))
	var cyc := a + float(c.get("off", 1.5))
	return fposmod(float(mv.tt) + float(c.get("phase", 0.0)) * cyc, cyc) < a

func animate(id: int, mv: Dictionary, dt: float) -> void:
	var o: Dictionary = mv.o
	var c: Dictionary = o.get("c", {})
	var s: Vector3 = mv.s
	var body: Node3D = mv.node
	var pw := powered(id, c)
	var t := _s(id)
	match String(mv.kind):
		"booster":
			_flow(body, float(mv.tt) * float(c.get("power", 12.0)) * 0.35, 0.45 if pw else 0.02)
		"belt":
			_flow(body, float(mv.tt) * float(c.get("speed", 3.0)), 0.0)
		"launcher":
			t.k = move_toward(float(t.get("k", 0.0)), 0.0, dt * 3.0)
			body.position.y = sin(float(t.k) * PI) * 0.45
		"fan":
			t.v = move_toward(float(t.get("v", 1.0 if pw else 0.0)), 1.0 if pw else 0.0, dt * 1.6)
			body.position.y = s.y * 0.72
			body.rotation.y += float(t.v) * dt * (8.0 + float(c.get("force", 7.0)))
			var air := body.get_parent().get_node_or_null("Air") as MeshInstance3D
			if air:
				air.visible = float(t.v) > 0.05
				(air.material_override as ShaderMaterial).set_shader_parameter("power", float(t.v))
		"door":
			var open := _cycle(id, mv)
			t.k = move_toward(float(t.get("k", 1.0 if open else 0.0)), 1.0 if open else 0.0, dt / maxf(float(c.get("time", 0.6)), 0.05))
			body.position.y = smoothstep(0.0, 1.0, float(t.k)) * (s.y + 0.02)
		"spikes":
			var out := _cycle(id, mv) or w.editor
			t.k = move_toward(float(t.get("k", 1.0 if out else 0.0)), 1.0 if out else 0.0, dt * (9.0 if out else 4.0))
			# avisan: asoman un poco antes de salir del todo
			var c2 := float(c.get("on", 1.5)) + float(c.get("off", 1.5))
			var left := c2 - fposmod(float(mv.tt) + float(c.get("phase", 0.0)) * c2, c2)
			var peek := 0.18 if not linked(id) and not out and left < 0.45 else 0.0
			body.position.y = s.y - 0.62 + 0.62 * maxf(float(t.k), peek)
			body.visible = float(t.k) > 0.01 or peek > 0.0
		"flame":
			var fire := _cycle(id, mv) or w.editor
			t.k = move_toward(float(t.get("k", 1.0 if fire else 0.0)), 1.0 if fire else 0.0, dt * 6.0)
			var pilot := maxf(float(t.k), 0.16)
			body.scale = Vector3(lerpf(0.6, 1.0, pilot), pilot, lerpf(0.6, 1.0, pilot))
			body.position.y = 0.38 * (1.0 - pilot)
		"crush":
			var up := s.y - CreatorParts.crush_h(s) - 0.02
			var y := up
			t.fall = false
			if pw:
				var f := fposmod(float(mv.tt) / maxf(float(c.get("period", 3.0)), 0.5) + float(c.get("phase", 0.0)), 1.0)
				if f < 0.5:
					y = up - (absf(sin(f * 160.0)) * 0.04 if f > 0.38 else 0.0)      # tiembla antes de caer
				elif f < 0.58:
					y = up * (1.0 - pow((f - 0.5) / 0.08, 2.0))
					t.fall = true
				elif f < 0.7:
					y = 0.0
				else:
					y = up * smoothstep(0.7, 1.0, f)
			else:
				mv.tt = 0.0
				y = move_toward(body.position.y, up, dt * 2.0)
			body.position.y = y + 0.04
		"crumble":
			_crumble(t, mv, c, body, dt)
		"switch":
			var down := bool(t.get("was", false))
			body.position.y = move_toward(body.position.y, -0.05 if down else 0.0, dt * 0.6)
			CreatorParts.set_glow(body.get_node_or_null("Lamp"), GREEN if on.get(id, false) else RED)
		"sensor":
			for ch in body.get_children():
				if String(ch.name).begins_with("Beam"):
					CreatorParts.set_glow(ch, GREEN if on.get(id, false) else RED)
		"timer":
			var cyc := float(c.get("wait", 2.0)) + float(c.get("dur", 2.0))
			var tt := float(mv.tt) if w.editor else float(t.get("t", 0.0))
			var k := fposmod(tt, cyc) / cyc if int(c.get("loop", 1)) == 1 else minf(tt / cyc, 1.0)
			body.position = Vector3(0, 0.9, s.z * 0.5 + 0.05)
			body.rotation.z = -TAU * k
			CreatorParts.set_glow(body.get_parent().get_node_or_null("Lamp"), GREEN if on.get(id, false) else RED)
		"logic":
			CreatorParts.set_glow(body.get_node_or_null("Lamp"), GREEN if on.get(id, false) else RED)
		"gem":
			var got := bool(on.get(id, false))
			body.position.y = 0.95 + sin(float(mv.tt) * 2.2 + float(id)) * 0.08
			body.rotation.y = float(mv.tt) * 1.8 + (0.35 if w.editor else 0.0)
			body.visible = not got
			var halo := body.get_parent().get_node_or_null("Halo") as Node3D
			if halo:
				halo.visible = not got

func _flow(body: Node3D, run: float, glow: float) -> void:
	var fl := body.get_node_or_null("Flow") as MeshInstance3D
	if fl:
		var m := fl.material_override as ShaderMaterial
		m.set_shader_parameter("run", fposmod(run, 88.0))
		if glow > 0.0:
			m.set_shader_parameter("glow", glow)

func _crumble(t: Dictionary, mv: Dictionary, c: Dictionary, body: Node3D, dt: float) -> void:
	var ph := String(t.get("ph", ""))
	match ph:
		"":
			body.position = Vector3.ZERO
		"shake":
			t.t = float(t.t) - dt
			body.position = Vector3(sin(float(t.t) * 71.0), 0, cos(float(t.t) * 83.0)) * 0.02
			if float(t.t) <= 0.0:
				t.ph = "fall"
				t.t = float(c.get("back", 3.0))
				t.v = 0.0
				_solid(body, false)
		"fall":
			t.t = float(t.t) - dt
			t.v = float(t.v) + 12.0 * dt
			body.position = Vector3(0, body.position.y - float(t.v) * dt, 0)
			body.visible = body.position.y > -12.0
			if float(t.t) <= 0.0:
				t.ph = ""
				body.position = Vector3.ZERO
				body.visible = true
				_solid(body, true)

func _solid(body: Node3D, v: bool) -> void:
	for ch in body.get_children():
		if ch is CollisionShape3D:
			ch.set_deferred("disabled", not v)

# ================================================================== efecto en el atleta

func _on_top(mv: Dictionary, lp: Vector3, extra := 0.2) -> bool:
	var s: Vector3 = mv.s
	return absf(lp.x) < s.x * 0.5 + 0.1 and absf(lp.z) < s.z * 0.5 + 0.1 and lp.y > s.y - 0.2 and lp.y < s.y + extra

func _affect(id: int, mv: Dictionary, dt: float) -> void:
	var kind := String(mv.kind)
	if not kind in ["booster", "launcher", "fan", "belt", "spikes", "flame", "crush", "crumble"]:
		return
	var p := w.player
	var o: Dictionary = mv.o
	var c: Dictionary = o.get("c", {})
	var s: Vector3 = mv.s
	var xf := w.global_transform * CreatorMap.obj_xf(o)
	var lp := xf.affine_inverse() * p.global_position
	var free := p.state in [S.GROUND, S.AIR, S.ROLL, S.SKILL, S.SLIDE]
	var fwd := xf.basis * Vector3.FORWARD
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	match kind:
		"booster":
			if p.state in [S.GROUND, S.ROLL, S.SLIDE] and _on_top(mv, lp) and powered(id, c):
				if _boost.get("id", -1) != id or not bool(_boost.get("touch", false)):
					w.pushed.emit("boost")
				_boost = {"id": id, "t": float(c.get("dur", 1.0)), "power": float(c.get("power", 12.0)),
					"keep": int(c.get("keep", 1)) == 1, "dir": fwd, "touch": true, "slow": 0.0}
			elif _boost.get("id", -1) == id:
				_boost.touch = false
		"launcher":
			var reach := 0.12 if p.state != S.AIR else maxf(0.12, -p.velocity.y * dt * 1.6)
			# también corriendo contra el borde: no hace falta subirse de un salto
			var to := Vector3(clampf(lp.x, -s.x * 0.5, s.x * 0.5) - lp.x, 0, clampf(lp.z, -s.z * 0.5, s.z * 0.5) - lp.z)
			var edge := p.state == S.GROUND and to.length() < 0.5 and lp.y > -0.1 and lp.y < s.y and p.wish_dir().dot((xf.basis * to).normalized()) > 0.5
			if free and p.velocity.y <= 0.5 and (edge or _on_top(mv, lp, reach)) and powered(id, c) and float(_s(id).get("k", 0.0)) < 0.5:
				_launch(id, xf, s, float(c.get("h", 3.0)), float(c.get("dist", 6.0)), fwd)
		"fan":
			var reach2 := float(c.get("dist", 6.0))
			if not powered(id, c) or not p.state in [S.GROUND, S.AIR]:
				return
			var mid := lp + xf.basis.inverse() * Vector3(0, 0.9, 0)
			var y := mid.y - s.y
			if absf(mid.x) < s.x * 0.5 and absf(mid.z) < s.z * 0.5 and y > -0.3 and y < reach2 + 0.9:
				var dir := xf.basis.y.normalized()
				# el viento pierde fuerza con la distancia: hacia arriba, el atleta flota cerca del final
				var want := float(c.get("force", 7.0)) * clampf(1.15 - y / (reach2 + 0.9), 0.0, 1.0)
				var v := p.velocity.dot(dir)
				if v < want:
					var add := minf(want - v, 42.0 * dt)
					if dir.y > 0.5 and p.state == S.GROUND:
						p._enter_air("fall")
						p.velocity.y = 0.0
						p.global_position.y += 0.03
					p.velocity += dir * add
					if dir.y > 0.5:
						p.buoy_air = true
						p.launch_vmax = maxf(p.launch_vmax, float(c.get("force", 7.0)))
		"belt":
			if p.state in [S.GROUND, S.ROLL, S.SLIDE] and _on_top(mv, lp) and powered(id, c):
				p.move_and_collide(xf.basis * Vector3.FORWARD * float(c.get("speed", 3.0)) * dt)
		"spikes":
			if float(_s(id).get("k", 0.0)) > 0.5 and absf(lp.x) < s.x * 0.5 and absf(lp.z) < s.z * 0.5 and lp.y > -0.2 and lp.y < s.y + 0.5:
				_hurt(c, (p.global_position - xf.origin).slide(Vector3.UP).normalized() * 4.0 + Vector3.UP * 4.0)
		"flame":
			var body2 := lp + xf.basis.inverse() * Vector3(0, 0.9, 0)
			var rr := s.x * 0.5 + 0.28
			if float(_s(id).get("k", 0.0)) > 0.6 and body2.y > -0.9 and body2.y < s.y + 0.6 and Vector2(body2.x, body2.z).length() < rr:
				_hurt(c, (p.global_position - xf.origin).slide(Vector3.UP).normalized() * 5.0 + Vector3.UP * 3.0)
		"crush":
			var b: Node3D = mv.node
			if bool(_s(id).get("fall", false)) and absf(lp.x) < s.x * 0.5 + 0.1 and absf(lp.z) < s.z * 0.5 + 0.1 and lp.y > -0.3 and b.position.y < lp.y + 1.85 and lp.y < b.position.y + 0.2:
				var side := signf(lp.z) if lp.z != 0.0 else 1.0
				_hurt(c, xf.basis.z * side * 7.0 + Vector3.UP * 2.0)
		"crumble":
			if String(_s(id).get("ph", "")) == "" and _on_top(mv, lp) and p.state != S.AIR:
				_s(id).ph = "shake"
				_s(id).t = float(c.get("delay", 0.7))

## Lanza al atleta: sube `h` metros y cae `dist` metros más allá, a la misma altura
func _launch(id: int, xf: Transform3D, s: Vector3, h: float, dist: float, fwd: Vector3) -> void:
	var p := w.player
	var g: float = p.t.gravity
	var vy := sqrt(2.0 * g * h)
	_boost = {}
	p.global_position = Vector3(p.global_position.x, (xf * Vector3(0, s.y, 0)).y + 0.04, p.global_position.z)
	p.velocity = Vector3.UP * vy + fwd * (dist / (2.0 * vy / g))
	p.jump_buffer = 0.0
	p._enter_air("run")
	p.buoy_air = true                  # sin salto corto al soltar SALTO
	p.launch_vmax = vy
	_s(id).k = 1.0
	w.pushed.emit("launch")

func _boost_tick(dt: float) -> void:
	if _boost.is_empty():
		return
	var p := w.player
	_boost.t = float(_boost.t) - dt
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	if p.state in [S.GROUND, S.ROLL, S.SLIDE]:
		# sobre la placa manda la flecha; después, el jugador dirige sin perder velocidad
		var dir: Vector3 = _boost.dir if bool(_boost.touch) or hv.length() < 1.0 else hv.normalized()
		var real := p.get_real_velocity()
		_boost.slow = float(_boost.slow) + dt if Vector3(real.x, 0, real.z).length() < float(_boost.power) * 0.25 else 0.0
		var v := dir * maxf(hv.length(), float(_boost.power))
		p.velocity.x = v.x
		p.velocity.z = v.z
		p.momentum = 1.0
		_boost.v = v
	elif p.state == S.AIR:
		# la batida de un salto frena la carrera: con el acelerador en marcha no
		if _boost.has("v") and p.velocity.y > 1.0:
			var bv: Vector3 = _boost.v
			if hv.length() < bv.length():
				p.velocity.x = bv.x
				p.velocity.z = bv.z
			_boost.erase("v")
	else:
		_boost = {}                      # se agarró a algo, chocó o se cayó
		return
	if float(_boost.slow) > 0.15:
		_boost = {}                      # contra un muro
	elif float(_boost.t) <= 0.0:
		if not bool(_boost.keep) and p.state != S.AIR:
			var cap := hv.limit_length(p.t.sprint_speed)
			p.velocity.x = cap.x
			p.velocity.z = cap.z
		_boost = {}

func _hurt(c: Dictionary, push: Vector3) -> void:
	if _cd > 0.0:
		return
	_cd = 1.0
	_boost = {}
	if String(c.get("hit", "respawn")) == "knock":
		w.player.knock(push)
	else:
		w.trapped.emit()
