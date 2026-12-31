class_name BcnTobogan
extends Node
## Toboganes de agua y ascensores. El deslizamiento es el SLIDE del propio atleta: dentro del canal se le mantiene tumbado
## y con velocidad; él gira a los lados, salta los troncos y pasa bajo las vigas. Un choque lo tira y cuenta como golpe.

const V := 10.5                        # m/s de crucero
const V_ATAJO := 11.0                 # un poco más que un tobogán normal; más deprisa se va contra las paredes en las curvas (probado a 14)
const LADO := 5.2                      # m/s hacia los lados con la palanca a fondo
signal bajada(nombre: String, seg: float, golpes: int)
signal golpe(con: String)
var p: PlayerController
var run: BcnRun
var T: Array = []                      # {pts, w, nombre, caja}
var asc: Array = []
var pozos: Array = []                  # [x, y de la calle, z, y de la galería]: bocas de alcantarilla de caída libre
var en := -1
var idx := 0
var golpes := 0
var marcas := {}
var _t0 := 0.0
var _cd := 0.0
var _lento := 0
var _quieto := 0.0
var _ant := Vector3.ZERO
var _lab: Label
var _vis := 0.0
var _rebote := 0.0
var _turbo := 0.0                    # acelerador pisado
var _salta := 0.0                    # ha pedido saltar tumbado: se le guarda el salto hasta que se pone de pie
var _ult := -1
var _tsalto := -9.0
var _ult_t := 0.0
var _reloj := 0.0                    # tiempo de juego (no de pared)

func monta(r: BcnRun, man: Dictionary) -> void:
	run = r
	p = r.player
	for d: Dictionary in man.get("toboganes", []):
		var v := PackedVector3Array()
		var c := AABB(Vector3(d.p[0][0], d.p[0][1], d.p[0][2]), Vector3.ZERO)
		for q: Array in d.p:
			v.append(Vector3(q[0], q[1], q[2]))
			c = c.expand(v[-1])
		var rec := PackedFloat32Array([0.0])
		for i in range(1, v.size()):
			rec.append(rec[-1] + v[i].distance_to(v[i - 1]))
		var tb := {"pts": v, "w": float(d.w), "nombre": String(d.nombre), "destino": String(d.get("destino", "")), "salida": d.get("salida", []), "caja": c.grow(float(d.w) + 3.0), "rec": rec, "obst": d.get("obst", []), "f": PackedByteArray(d.get("f", [])), "an": d.get("anillas", []), "mm": null, "cog": 0, "sig": 0, "ya": PackedByteArray()}
		if not (tb.an as Array).is_empty():           # anillas que se recogen al pasar
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _anilla()
			mm.instance_count = tb.an.size()
			for i in tb.an.size():
				var a: Array = tb.an[i]
				var k: int = mini(int(a[3]), v.size() - 2)
				var dir := ObstacleSensor.flat(v[k + 1] - v[k]).normalized()
				mm.set_instance_transform(i, Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(a[0], a[1], a[2])))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 260.0
			add_child(mi)
			tb.mm = mm
		T.append(tb)
	asc = man.get("ascensores", [])
	pozos = man.get("pozos", [])
	var cl := CanvasLayer.new()
	cl.layer = 62
	_lab = Label.new()
	_lab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_lab.offset_top = 64
	_lab.offset_left = -420
	_lab.offset_right = 420
	_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lab.add_theme_font_size_override("font_size", 22)
	_lab.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_lab)
	add_child(cl)

func _anilla() -> Mesh:
	var m := TorusMesh.new()
	m.inner_radius = 0.34
	m.outer_radius = 0.48
	m.rings = 20
	m.ring_segments = 8
	var a := ArrayMesh.new()                 # de pie, mirando a lo largo del canal
	var arr := m.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		vs[i] = Vector3(vs[i].x, vs[i].z, vs[i].y)
		ns[i] = Vector3(ns[i].x, ns[i].z, ns[i].y)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.albedo_color = Color(1.0, 0.78, 0.12)
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	a.surface_set_material(0, s)
	return a

## Vuelven todas las anillas de un tobogán (al empezar otra bajada)
func _repone(tb: Dictionary) -> void:
	tb.cog = 0
	tb.sig = 0
	var ya := PackedByteArray()
	ya.resize((tb.an as Array).size())
	tb.ya = ya
	if tb.mm:
		for i in (tb.an as Array).size():
			var a: Array = tb.an[i]
			var x: Transform3D = (tb.mm as MultiMesh).get_instance_transform(i)
			(tb.mm as MultiMesh).set_instance_transform(i, Transform3D(x.basis.orthonormalized(), Vector3(a[0], a[1], a[2])))

func dice(t: String, seg := 3.5) -> void:
	_lab.text = t
	_vis = seg

## Tobogán bajo el punto q: [cuál, índice del tramo, desvío lateral] o []
func cerca(q: Vector3) -> Array:
	var orden: Array = range(T.size())
	if en > 0:                             # donde se cruzan dos canales manda aquel por el que ya se va
		orden.erase(en)
		orden.push_front(en)
	for k: int in orden:
		var tb: Dictionary = T[k]
		if not (tb.caja as AABB).has_point(q):
			continue
		var v: PackedVector3Array = tb.pts
		var bi := 0
		var bd := INF
		for i in v.size():
			var d := v[i].distance_squared_to(q)
			if d < bd:
				bd = d
				bi = i
		var a := maxi(bi - 1, 0) if bi == v.size() - 1 or (bi > 0 and v[bi - 1].distance_squared_to(q) < v[bi + 1].distance_squared_to(q)) else bi
		var s := v[a + 1] - v[a]
		var f0 := (q - v[a]).dot(s) / s.length_squared()
		if a == 0 and f0 < 0.0:
			continue                         # aún no ha entrado
		var f := clampf(f0, 0.0, 1.0)
		var m := v[a] + s * f
		var d2 := ObstacleSensor.flat(s).normalized()
		var lat := (q - m).dot(d2.cross(Vector3.UP))
		if absf(lat) < float(tb.w) + 0.45 and q.y - m.y > -0.9 and q.y - m.y < 1.5:
			return [k, a, lat, d2, f]
	return []

## Bajo tierra y en los toboganes hay que ver lo que viene: sin el plano de cine del deslizamiento, la cámara de siempre
func _process(_dt: float) -> void:
	if is_instance_valid(p) and (en >= 0 or run.distrito.bajo_tierra):
		run.game.camera._cine = 0.0

func _physics_process(dt: float) -> void:
	if not is_instance_valid(p):
		return
	_cd -= dt
	_reloj += dt
	if _vis > 0.0:
		_vis -= dt
		_lab.modulate.a = clampf(_vis * 2.0, 0.0, 1.0)
	var S := PlayerController.State
	var q := p.global_position
	var parado := false
	for a: Array in asc:                   # ascensor: quieto un momento sobre la plataforma
		if p.state == S.GROUND and q.distance_to(Vector3(a[0], a[1], a[2])) < 1.5 and p.horizontal_velocity().length() < 2.0:
			parado = true
			_quieto += dt
			if _quieto > 0.7:
				_quieto = 0.0
				var arriba := Vector3(a[3], a[4], a[5])
				run.distrito.reparte(arriba, true)
				run.game.place_player_at(arriba, Vector3(a[6], 0, a[7]))
				run.game.camera.snap()
				dice("Arriba")
				return
	for z: Array in pozos:                 # colchón de aire del pozo: la caída se frena y se aterriza de pie
		if absf(q.x - z[0]) < 1.5 and absf(q.z - z[2]) < 1.5 and q.y < z[1] + 0.4 and q.y > z[3] + 0.25 and p.state == S.AIR:
			var lim := -8.0 if q.y - z[3] > 4.5 else -3.2
			if p.velocity.y < lim:
				p.velocity.y = lerpf(p.velocity.y, lim, 0.35)
			p.peak_y = minf(p.peak_y, q.y + 1.0)
			if q.y - z[3] > 4.5 and _vis <= 0.0:
				dice("Alcantarilla")
	if not parado:
		_quieto = 0.0
	if p.state != S.SLIDE:
		_salta = 0.0
	var c := cerca(q)
	if c.is_empty():
		if en >= 0 and idx >= (T[en].pts as PackedVector3Array).size() - 6:
			_llega(T[en])                     # salió por el final (o voló al mar)
		elif en >= 0 and p.state != S.AIR:
			_ult = en                       # un golpe puede sacarlo un instante del canal: se recuerda en cuál iba
			_ult_t = _reloj
			en = -1
		_ant = q
		return
	var tb: Dictionary = T[c[0]]
	var n: int = (tb.pts as PackedVector3Array).size()
	if int(c[1]) >= n - 3:
		if en == int(c[0]) or (_ult == int(c[0]) and _reloj - _ult_t < 5.0):
			_ult = -1
			_llega(tb)
		_ant = q
		return
	if en != int(c[0]) and _ult == int(c[0]) and _reloj - _ult_t < 5.0:
		en = int(c[0])                   # vuelve al mismo canal tras un golpe: sigue la misma bajada
	if en != int(c[0]):
		en = int(c[0])
		_t0 = _reloj
		golpes = 0
		_repone(tb)
		if int(c[1]) < 3:
			dice(("ATAJO a %s — esquiva, coge anillas y salta las rejas" % tb.destino) if String(tb.destino) != "" else ("TOBOGÁN · %s — gira para esquivar, salta los troncos" % tb.nombre))
	idx = int(c[1])
	var marca: int = (tb.f as PackedByteArray)[idx] if idx < (tb.f as PackedByteArray).size() else 0
	if tb.mm:                                  # anillas cerca
		var an: Array = tb.an
		while int(tb.sig) < an.size() and int(an[tb.sig][3]) < idx - 2:
			tb.sig += 1
		for i in range(int(tb.sig), mini(int(tb.sig) + 6, an.size())):
			var a: Array = an[i]
			var x: Transform3D = (tb.mm as MultiMesh).get_instance_transform(i)
			if (tb.ya as PackedByteArray).size() > i and tb.ya[i] == 0 and (q + Vector3.UP * 0.6).distance_to(Vector3(a[0], a[1], a[2])) < 1.25:
				tb.ya[i] = 1
				(tb.mm as MultiMesh).set_instance_transform(i, Transform3D(x.basis.scaled(Vector3.ONE * 0.001), x.origin))
				tb.cog += 1
				dice("Anillas %d / %d" % [tb.cog, an.size()], 1.0)
	if marca == 3:
		_turbo = 1.8
	_turbo -= dt
	var d: Vector3 = c[3]
	var side := d.cross(Vector3.UP)
	if marca == 2 and float(c[4]) > 0.35 and _reloj - _tsalto > 1.5 and p.state in [S.GROUND, S.AIR] and p.horizontal_velocity().dot(d) > 3.0:
		_lanza(d, q)
		return
	if p.state == S.GROUND and p.is_on_floor() and _cd <= 0.0:
		var hv := d * maxf(p.horizontal_velocity().dot(d), 6.0)
		p.velocity.x = hv.x
		p.velocity.z = hv.z
		p._start_slide()
		_lento = 0
	elif p.state == S.SLIDE:
		if p.jump_buffer > 0.0 and _salta <= 0.0 and _rebote <= 0.0:
			_salta = 0.5
		if _salta > 0.0:
			_salta -= dt
			p.jump_buffer = maxf(p.jump_buffer, 0.12)        # levantarse tarda más que la memoria del botón
			p.state_time = maxf(p.state_time, 0.46)
		elif p.slide_exit_t < 0.0:
			p.state_time = minf(p.state_time, 0.40)        # sigue tumbado mientras dure el canal
		if _rebote > 0.0:                                    # acaba de chocar: rebota hacia atrás, sin perder la postura
			_rebote -= dt
			var hb := -d * 3.4 * clampf(_rebote / 0.45, 0.0, 1.0) + side * clampf(p.wish_dir().dot(side), -1.0, 1.0) * LADO * 0.6
			p.velocity.x = hb.x
			p.velocity.z = hb.z
			_ant = q
			return
		if marca == 2 and float(c[4]) > 0.35:                # labio del salto: sale volando (en el aire puede hacer trucos)
			_lanza(d, q)
			return
		var sp := move_toward(p.horizontal_velocity().dot(d), (V_ATAJO if String(tb.destino) != "" else V) + (5.5 if _turbo > 0.0 else 0.0), (16.0 if _turbo > 0.0 else 9.0) * dt)
		var lat := clampf(p.wish_dir().dot(side), -1.0, 1.0) * LADO
		var hv := d * sp + side * lat
		p.velocity.x = hv.x
		p.velocity.z = hv.z
		_lento = _lento + 1 if (q - _ant).dot(d) < 2.0 * dt and p.state_time > 0.25 else 0
		if _lento >= 5 and _cd <= 0.0 and _hay_salto(tb, idx):      # se ha quedado delante de las rejas de un salto: sale lanzado igualmente, nadie se queda atrapado
			_lento = 0
			golpes += 1
			_cd = 0.9
			_lanza(d, q)
			return
		if _lento >= 5 and _cd <= 0.0:                       # se ha comido un obstáculo
			golpes += 1
			_cd = 0.9
			_lento = 0
			_rebote = 0.45
			dice("¡Golpe! (%d)" % golpes, 1.2)
			var aqui: float = (tb.rec as PackedFloat32Array)[idx] + float(c[4]) * ((tb.rec as PackedFloat32Array)[idx + 1] - (tb.rec as PackedFloat32Array)[idx])
			var con := "pared"
			for o: Array in tb.obst:
				if float(o[0]) > aqui - 2.0 and float(o[0]) < aqui + 12.0:
					con = String(o[1])
					break
			golpe.emit(con)
	_ant = q

func _lanza(d: Vector3, q: Vector3) -> void:
	p.velocity = d * maxf(p.horizontal_velocity().dot(d), 13.0) + Vector3.UP * 6.2
	p._enter_air("jump")
	_tsalto = _reloj
	dice("¡SALTO!", 1.2)
	_ant = q

func _hay_salto(tb: Dictionary, i: int) -> bool:
	var f: PackedByteArray = tb.f
	for k in range(maxi(i - 7, 0), mini(i + 5, f.size())):
		if f[k] == 2:
			return true
	return false

func _llega(tb: Dictionary) -> void:
	var seg := _reloj - _t0
	en = -1
	if seg < 4.0:
		return
	var mejor: float = minf(seg, float(marcas.get(tb.nombre, INF)))
	marcas[tb.nombre] = mejor
	var an: int = (tb.an as Array).size()
	var est := 1 + (1 if golpes == 0 else 0) + (1 if an > 0 and float(tb.cog) / an >= 0.7 else 0)
	dice("%s · %.1f s · %s%s · %s · mejor %.1f s" % [tb.nombre, seg, "limpio" if golpes == 0 else "%d golpes" % golpes, " · anillas %d/%d" % [tb.cog, an] if an > 0 else "", "★".repeat(est), mejor], 6.0)
	bajada.emit(tb.nombre, seg, golpes)
	var sa: Array = tb.get("salida", [])
	if sa.size() >= 3:                     # atajo: al llegar sales a la calle en el destino, por la reja
		var arriba := Vector3(sa[0], float(sa[1]) + 0.25, sa[2])
		var mira: Vector3 = ObstacleSensor.flat((tb.pts as PackedVector3Array)[-1] - (tb.pts as PackedVector3Array)[-3]).normalized()
		await get_tree().create_timer(0.9, false).timeout
		if not is_instance_valid(run) or not is_instance_valid(p):
			return
		run.distrito.reparte(arriba, true)
		run.game.place_player_at(arriba, mira)
		run.game.camera.snap()
		dice("ATAJO · %s · %.1f s · %s" % [String(tb.destino) if String(tb.destino) != "" else String(tb.nombre), seg, "★".repeat(est)], 5.0)
