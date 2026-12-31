class_name BcnTrafico
extends Node3D
## TRÁFICO por los carriles reales (trafico.json.gz, lo saca tools/barcelona/vials.py de OpenStreetMap): coches, taxis, furgonetas y autobuses que
## guardan distancia, paran en los semáforos y frenan si el atleta está delante. Los que están cerca son sólidos y se mueven con choque: se puede
## saltar encima y viajar en el techo, como en los trenes.

const CERCA := 34.0                      # hasta aquí llevan choque
const LEJOS := 135.0
const NACE := 70.0
## clase -> [largo, ancho, alto, peso en el sorteo, solo carril bus, cajas de choque]
const CLASE := {
	"turismo": [4.1, 1.75, 1.46, 3.0], "a4b": [4.6, 1.8, 1.43, 2.0], "taxi": [4.6, 1.8, 1.43, 3.0], "furgoneta": [4.9, 1.95, 2.05, 1.6], "autobus": [11.9, 2.52, 3.16, 1.0]}
const COLOR := [Color(0.86, 0.87, 0.88), Color(0.08, 0.09, 0.10), Color(0.55, 0.57, 0.60), Color(0.45, 0.07, 0.06), Color(0.10, 0.20, 0.42), Color(0.30, 0.31, 0.33), Color(0.90, 0.88, 0.80)]
const VERDE := 14.0                      # s de cada dirección
const AMBAR := 3.0

var run: BcnRun
var p: PlayerController
var C: Array = []                        # carriles: {p, rec, L, sig, bus, rap, para, eje}
var V: Array[Dictionary] = []
var cuantos := 14
var _mm := {}
var _cuerpos: Array = []                 # AnimatableBody3D listos, por clase
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _nacer := 0.0
var _orden := {}                         # carril -> coches, del primero al último
var frenazos := 0

static func hay() -> bool:
	return FileAccess.file_exists(BcnDistrito.lugar + "trafico.json.gz") or FileAccess.file_exists(BcnDistrito.lugar + "trafico.json")

func monta(r: BcnRun) -> void:
	run = r
	p = r.player
	_rng.seed = 21
	for q: Dictionary in BcnDistrito._json(BcnDistrito.lugar + "trafico.json"):
		var v := PackedVector3Array()
		for a: Array in q.p: v.append(Vector3(a[0], a[1], a[2]))
		var rec := PackedFloat32Array([0.0])
		for k in range(1, v.size()): rec.append(rec[-1] + v[k].distance_to(v[k - 1]))
		C.append({"p": v, "rec": rec, "L": rec[-1], "sig": q.sig, "bus": q.bus, "rap": float(q.rap), "para": q.para, "eje": int(q.eje)})
	var pr := clampi(Settings.graphics_preset, 0, 2)
	cuantos = [8, 11, 14][pr] if Settings.is_mobile() else [16, 26, 38][pr]
	for n: String in CLASE:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = BcnDistrito.pieza(n + "_l" if ResourceLoader.exists(BcnDistrito.DIR + "pieza_%s_l.glb" % n) and Settings.is_mobile() else n)
		mm.instance_count = 40
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-3000, -60, -3000), Vector3(6000, 200, 6000))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if BcnDistrito.sol_fijo else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		_mm[n] = mm

func _cuerpo(n: String) -> AnimatableBody3D:
	var c: Array = CLASE[n]
	var b := AnimatableBody3D.new()
	b.sync_to_physics = true
	b.collision_layer = 1
	b.collision_mask = 0
	var cajas := [[Vector3(0, c[2] * 0.5, 0), Vector3(c[1], c[2], c[0])]]
	if n not in ["autobus", "furgoneta"]:      # capó, techo y maletero: por encima se puede pasar corriendo
		cajas = [[Vector3(0, 0.52, 0), Vector3(c[1], 0.82, c[0])], [Vector3(0, 1.14, -0.35), Vector3(c[1] * 0.78, c[2] - 0.86, c[0] * 0.52)]]
	for q: Array in cajas:
		var s := CollisionShape3D.new()
		var f := BoxShape3D.new()
		f.size = q[1]
		s.shape = f
		s.position = q[0]
		b.add_child(s)
	return b

func en(c: int, s: float) -> Vector3:
	var q: Dictionary = C[c]
	var rec: PackedFloat32Array = q.rec
	var v: PackedVector3Array = q.p
	var k := clampi(rec.bsearch(s) - 1, 0, v.size() - 2)
	return v[k].lerp(v[k + 1], (s - rec[k]) / maxf(rec[k + 1] - rec[k], 0.001))

## Verde para los que van de este a oeste y luego para los de norte a sur, con un ámbar entre medias
func verde(eje: int) -> bool:
	var f := fmod(_t, (VERDE + AMBAR) * 2.0)
	return f < VERDE if eje == 1 else f >= VERDE + AMBAR and f < VERDE * 2.0 + AMBAR

func _nace(ya := false) -> void:
	var o := p.global_position
	for i in 14:
		var c := _rng.randi() % C.size()
		var q: Dictionary = C[c]
		if float(q.L) < 14.0: continue
		var s := _rng.randf_range(3.0, float(q.L) - 3.0)
		var x := en(c, s)
		var d := x.distance_to(o)
		if d > LEJOS - 15.0 or d < (12.0 if ya else NACE): continue
		var cam := get_viewport().get_camera_3d()
		if not ya and d < 95.0 and cam and cam.is_position_in_frustum(x + Vector3.UP): continue
		if V.any(func(w): return (w.x as Vector3).distance_squared_to(x) < 190.0): continue
		var n := ""
		if q.bus: n = "autobus" if _rng.randf() < 0.55 else "taxi"
		else:
			var t := _rng.randf() * 9.6
			for k: String in ["turismo", "a4b", "taxi", "furgoneta"]:
				t -= CLASE[k][3]
				n = k
				if t <= 0.0: break
		V.append({"n": n, "c": c, "s": s, "v": float(q.rap) * 0.6, "x": x, "g": x, "luego": -1, "cu": null, "col": Color(0.93, 0.93, 0.92) if n == "autobus" else Color(0.95, 0.72, 0.05) if n == "taxi" else COLOR[_rng.randi() % COLOR.size()]})
		_elige(V[-1])
		return

func _elige(a: Dictionary) -> void:
	var s: Array = C[a.c].sig
	a.luego = -1
	if s.is_empty(): return
	var buenas := s.filter(func(j): return bool(C[int(j)].bus) == (a.n == "autobus")) if a.n == "autobus" else s.filter(func(j): return not C[int(j)].bus or a.n == "taxi")
	if buenas.is_empty(): buenas = s
	a.luego = int(buenas[0] if _rng.randf() < 0.72 else buenas[_rng.randi() % buenas.size()])

func _quita(i: int) -> void:
	if V[i].cu:
		(V[i].cu as Node).queue_free()
	V.remove_at(i)

func puebla() -> void:
	for i in cuantos * 2:
		if V.size() >= cuantos: break
		_nace(true)

func _physics_process(dt: float) -> void:
	if not is_instance_valid(p) or C.is_empty(): return
	_t += dt
	_nacer -= dt
	if _nacer <= 0.0:
		_nacer = 0.35
		if V.size() < cuantos: _nace()
	_orden.clear()
	for a in V:
		if not _orden.has(a.c): _orden[a.c] = []
		_orden[a.c].append(a)
	var o := p.global_position
	for i in range(V.size() - 1, -1, -1):
		var a := V[i]
		var q: Dictionary = C[a.c]
		var l: float = CLASE[a.n][0]
		var hueco := 60.0                       # metros libres por delante del morro
		for w: Dictionary in _orden[a.c]:
			if not is_same(w, a) and float(w.s) > float(a.s): hueco = minf(hueco, float(w.s) - float(a.s) - (l + float(CLASE[w.n][0])) * 0.5)
		if a.luego >= 0:
			for w: Dictionary in _orden.get(a.luego, []):
				hueco = minf(hueco, float(q.L) - float(a.s) + float(w.s) - (l + float(CLASE[w.n][0])) * 0.5)
		if not verde(q.eje):
			for z in q.para:
				var h := float(z) - float(a.s) - l * 0.5
				if h > -0.6 and h < hueco and (float(a.v) ** 2 / 9.0 < h + 1.0): hueco = maxf(h, 0.0)
		# el atleta delante, en la calzada: se frena (y si está encima, no cuenta)
		var dir: Vector3 = a.dir if a.has("dir") else Vector3.FORWARD
		var ap := o - (a.x as Vector3)
		var de := ap.dot(dir)
		if de > 0.0 and de < 24.0 and absf(ap.dot(dir.cross(Vector3.UP))) < 1.7 and ap.y < 1.0 and ap.y > -1.5:
			if de - l * 0.5 - 1.6 < hueco:
				hueco = de - l * 0.5 - 1.6
				if float(a.v) > 4.0 and hueco < 8.0 and not a.get("pita", false):
					a.pita = true
					frenazos += 1
					if run.sonido: run.sonido.claxon(a.x)
		else: a.pita = false
		var quiere := minf(float(q.rap), sqrt(maxf(2.0 * 4.0 * maxf(hueco - 1.4, 0.0), 0.0)))
		if a.luego >= 0 and float(q.L) - float(a.s) < 16.0 and absf(float((C[a.luego].p[1] - C[a.luego].p[0]).normalized().dot((q.p[-1] - q.p[-2]).normalized()))) < 0.7: quiere = minf(quiere, 5.0)
		a.v = move_toward(float(a.v), quiere, dt * (9.0 if quiere < float(a.v) else 2.6))
		a.s = float(a.s) + float(a.v) * dt
		if float(a.s) >= float(q.L):
			if a.luego < 0:
				_quita(i)
				continue
			a.s = float(a.s) - float(q.L)
			a.c = a.luego
			_elige(a)
		var x := en(a.c, float(a.s))
		# al cambiar de carril la posición se suaviza: gira en curva, no en esquina
		a.x = (a.x as Vector3).lerp(x, minf(dt * (3.0 + float(a.v) * 0.45), 1.0))
		var m := x + (en(a.c, minf(float(a.s) + 3.5, float(C[a.c].L))) - x)
		var f := ObstacleSensor.flat(m - (a.x as Vector3))
		if f.length() > 0.4: a.dir = (a.get("dir", f.normalized()) as Vector3).slerp(f.normalized(), minf(dt * 5.0, 1.0)).normalized()
		elif not a.has("dir"): a.dir = Vector3.FORWARD
		var d := (a.x as Vector3).distance_to(o)
		if d > LEJOS:
			_quita(i)
			continue
		var tr := Transform3D(Basis.looking_at(-(a.dir as Vector3), Vector3.UP), a.x)      # las piezas miran a +z
		if d < CERCA and a.cu == null:
			a.cu = _cuerpo(a.n)
			add_child(a.cu)
			(a.cu as Node3D).global_transform = tr
		elif d > CERCA + 8.0 and a.cu != null:
			(a.cu as Node).queue_free()
			a.cu = null
		if a.cu: (a.cu as Node3D).global_transform = tr
		a.tr = tr

func _process(_dt: float) -> void:
	var n := {}
	for a in V:
		if not a.has("tr"): continue
		var k: int = n.get(a.n, 0)
		if k >= 40: continue
		(_mm[a.n] as MultiMesh).set_instance_transform(k, a.tr)
		(_mm[a.n] as MultiMesh).set_instance_color(k, a.col)
		n[a.n] = k + 1
	for c: String in _mm: (_mm[c] as MultiMesh).visible_instance_count = n.get(c, 0)
