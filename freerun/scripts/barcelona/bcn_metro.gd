class_name BcnMetro
extends Node3D
## Metro, Rodalies y tranvía. Los trenes siguen el trazado real, paran en la estación y vuelven a salir. Se puede ir dentro (las
## puertas y ventanas van abiertas) o encima del techo: cada coche es un AnimatableBody3D y arrastra al atleta como cualquier plataforma móvil.

const LARGO := 14.0
const PASO := 14.5                     # de coche a coche
const ACEL := 1.4                      # m/s²
const VMAX := {"subway": 13.0, "rail": 15.0, "tram": 9.0}
const PIEZA := {"subway": "vagon_metro", "rail": "vagon_tren", "tram": "vagon_tram"}
const PARADA := 11.0                   # s con las puertas en el andén
const COLA := 9.0                      # s hasta que entra el siguiente
var run: BcnRun
var p: PlayerController
var trenes: Array[Dictionary] = []
var _cd := 0.0
var _en_tren := {}                    # el tren que lleva al atleta (aunque ahora esté en el aire sobre él)
var _aire := 0.0
## barrios con estación, en el orden en que los recorre el tren
const RED := ["rambla", "fabra"]
var viaja := true                     # las pruebas lo apagan para quedarse en el mismo mapa
signal atropello
signal trayecto

func monta(r: BcnRun, man: Dictionary) -> void:
	run = r
	p = r.player
	for l: Dictionary in man.get("metro", []):
		for i in (l.vias as Array).size():
			var v := PackedVector3Array()
			for q: Array in l.vias[i]:
				v.append(Vector3(q[0], q[1], q[2]))
			var rec := PackedFloat32Array([0.0])
			for k in range(1, v.size()):
				rec.append(rec[-1] + v[k].distance_to(v[k - 1]))
			var t := {"v": v, "rec": rec, "L": rec[-1], "para": float(l.para[i]), "tipo": String(l.tipo), "nombre": String(l.nombre), "bajo": bool(l.get("bajo", true)), "s": 0.0, "vel": 0.0, "fase": "viene", "t": 0.0, "coches": []}
			for c in int(l.coches):
				var b := _coche(String(l.tipo))
				add_child(b)
				t.coches.append(b)
			t.fin = float(t.L) + float(l.coches) * PASO
			t.s = maxf(float(t.para) - 25.0 - 12.0 * i, 0.0)           # a punto de entrar los dos en la estación
			t.vel = 6.0
			trenes.append(t)
			_pon(t)
		if bool(l.get("bajo", true)):
			_rotulos(l)

## Coche hueco: suelo, techo, costados con dos puertas y las ventanas libres, y testeros.
func _coche(tipo: String) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = true
	b.collision_layer = 1
	b.collision_mask = 0
	var mi := MeshInstance3D.new()
	mi.mesh = BcnDistrito.pieza(PIEZA[tipo])
	b.add_child(mi)
	var cajas := [[Vector3(0, 0.62, 0), Vector3(2.6, 0.86, LARGO)], [Vector3(0, 3.45, 0), Vector3(2.7, 0.24, LARGO)]]
	for x: float in [-1.32, 1.32]:
		for z: Array in [[-6.15, 1.7], [0.0, 7.4], [6.15, 1.7]]:
			cajas.append([Vector3(x, 1.45, z[0]), Vector3(0.1, 0.92, z[1])])
	for z: float in [-6.96, 6.96]:
		cajas.append([Vector3(0, 1.45, z), Vector3(2.66, 0.92, 0.1)])
	for c: Array in cajas:
		var s := CollisionShape3D.new()
		var f := BoxShape3D.new()
		f.size = c[1]
		s.shape = f
		s.position = c[0]
		b.add_child(s)
	return b

func _rotulos(l: Dictionary) -> void:
	var v: Array = l.vias[0]
	var w: Array = l.vias[1]
	var s := 0.0
	for i in v.size() - 1:
		var a := Vector3(v[i][0], v[i][1], v[i][2])
		var b := Vector3(v[i + 1][0], v[i + 1][1], v[i + 1][2])
		s += a.distance_to(b)
		if absf(s - float(l.para[0])) > 30.0 or i % 5 != 0:
			continue
		var o := w.size() - 1 - i
		var h := Vector3(w[o][0], w[o][1], w[o][2])
		var f := ObstacleSensor.flat(a - h).normalized()       # del eje hacia el andén de esta vía
		for g: float in [1.0, -1.0]:
			var t := Label3D.new()
			t.text = String(l.nombre)
			t.font_size = 96
			t.pixel_size = 0.0042
			t.outline_size = 0
			t.modulate = Color(1, 1, 1)
			t.position = (a + h) * 0.5 + f * g * 7.33 + Vector3.UP * 2.18
			t.basis = Basis.looking_at(f * g, Vector3.UP)
			t.visibility_range_end = 60.0
			add_child(t)

func _en(t: Dictionary, s: float) -> Vector3:
	var rec: PackedFloat32Array = t.rec
	var v: PackedVector3Array = t.v
	var k := clampi(rec.bsearch(s) - 1, 0, v.size() - 2)
	return v[k].lerp(v[k + 1], (s - rec[k]) / maxf(rec[k + 1] - rec[k], 0.001))      # fuera del trazado sigue recto

func _pon(t: Dictionary) -> void:
	for c in (t.coches as Array).size():
		var b: AnimatableBody3D = t.coches[c]
		var s: float = float(t.s) - c * PASO                 # centro del coche
		var hay := s > 1.0 and s < float(t.L) - 1.0
		if b.visible != hay:
			b.visible = hay
			for f in b.get_children():
				if f is CollisionShape3D:
					(f as CollisionShape3D).set_deferred("disabled", not hay)
		var a := _en(t, s - 4.9)
		var d := _en(t, s + 4.9)
		b.transform = Transform3D(Basis.looking_at((d - a).normalized(), Vector3.UP), (a + d) * 0.5)

func _physics_process(dt: float) -> void:
	_cd -= dt
	for t in trenes:
		_mueve(t, dt)
		_lleva(t, dt)
		_pon(t)
		_atleta(t)

## Quien salta desde un tren conserva su velocidad: mientras está en el aire dentro del gálibo del tren, se mueve con él.
## (En el suelo del vagón o en el techo ya lo arrastra el propio AnimatableBody3D.)
func _lleva(t: Dictionary, dt: float) -> void:
	var c := _coche_de(t, p.global_position)
	if c < 0:
		if is_same(_en_tren, t):
			_en_tren = {}
		return
	if p.is_on_floor():
		_en_tren = t
		_aire = 0.0
		return
	if not is_same(_en_tren, t):
		return
	_aire += dt
	if _aire > 2.5 or p.state != PlayerController.State.AIR and p.state != PlayerController.State.GROUND:
		return
	var s: float = float(t.s) - c * PASO
	p.move_and_collide(_en(t, s) - _en(t, s - float(t.vel) * dt), false, 0.001, true)

func _coche_de(t: Dictionary, q: Vector3) -> int:
	for c in (t.coches as Array).size():
		var b: AnimatableBody3D = t.coches[c]
		if b.visible:
			var l := b.global_transform.affine_inverse() * q
			if absf(l.x) < 1.6 and absf(l.z) < PASO * 0.5 + 0.6 and l.y > 0.95 and l.y < 6.5:
				return c
	return -1

func _mueve(t: Dictionary, dt: float) -> void:
	var vm: float = VMAX[t.tipo]
	var centro: float = float(t.para) + PASO * ((t.coches as Array).size() - 1) * 0.5       # la cabeza cuando el tren queda centrado en el andén
	match String(t.fase):
		"viene":
			var falta := centro - float(t.s)
			var tope := minf(vm, sqrt(maxf(2.0 * ACEL * 0.8 * falta, 0.0)) + 0.12)
			t.vel = minf(float(t.vel) + ACEL * dt, tope)
			t.s = float(t.s) + float(t.vel) * dt
			if falta < 0.06:
				t.fase = "para"
				t.t = PARADA
				t.vel = 0.0
		"para":
			t.t = float(t.t) - dt
			if t.t <= 0.0:
				t.fase = "sale"
		"sale":
			t.vel = minf(float(t.vel) + ACEL * dt, vm)
			t.s = float(t.s) + float(t.vel) * dt
			if float(t.s) > float(t.fin):
				t.fase = "cola"
				t.t = COLA
		"cola":
			t.t = float(t.t) - dt
			if t.t <= 0.0:
				t.fase = "viene"
				t.s = 0.0
				t.vel = vm

func _siguiente() -> String:
	var aqui := BcnDistrito.lugar.trim_prefix(BcnDistrito.DIR).trim_suffix("/")
	var yo := RED.find("rambla" if aqui == "centro" else aqui)
	if yo < 0:
		return ""
	var d := BcnRun.entero(RED[(yo + 1) % RED.size()])
	return d if OS.has_feature("web") or BcnRun.hay(d) else ""

## Dentro o encima al final del trazado: baja en la estación. En la vía delante de un tren: lo aparta a la acera.
func _atleta(t: Dictionary) -> void:
	if _cd > 0.0 or float(t.vel) < 1.5:
		return
	var q := p.global_position
	for c in (t.coches as Array).size():
		var b: AnimatableBody3D = t.coches[c]
		if not b.visible:
			continue
		var l := b.global_transform.affine_inverse() * q
		if absf(l.x) > 1.7 or l.y < -0.6 or l.y > 5.2:
			continue
		if absf(l.z) < LARGO * 0.5 + 0.3 and l.y > 0.95:
			if float(t.s) - c * PASO > float(t.L) - 16.0:
				_cd = 2.0
				_a_anden(t)
				trayecto.emit()
				var otro := _siguiente()
				if otro == "" or not viaja:
					_dice("Fin del trayecto · %s" % t.nombre)
				else:
					BcnRun.viajar.call_deferred(run.game, otro, String(t.tipo))
			return
		if c == 0 and l.y < 0.95 and l.z < 0.0 and l.z > -LARGO * 0.5 - 1.2 - float(t.vel) * 0.12:
			_cd = 1.5
			var lado := _afuera(t, b.global_position)
			var fuera := b.global_position + lado * (2.3 if bool(t.bajo) else 2.6) + Vector3.UP * (1.15 if bool(t.bajo) else 0.3)
			run.game.place_player_at(fuera, -lado)
			_dice("¡Cuidado con las vías!")
			atropello.emit()
			return

## Hacia el andén o la acera: el lado contrario a la otra vía
func _afuera(t: Dictionary, q: Vector3) -> Vector3:
	var mejor := Vector3.RIGHT
	var md := INF
	for o in trenes:
		if o == t or o.nombre != t.nombre or o.tipo != t.tipo:
			continue
		for v: Vector3 in o.v:
			var w := ObstacleSensor.flat(q - v)
			if w.length() < md:
				md = w.length()
				mejor = w
	return mejor.normalized()

## Andén de la primera línea de ese tipo (o de la que haya): ahí se llega viajando desde otro barrio
func llega(tipo: String) -> void:
	var c := trenes.filter(func(t): return t.tipo == tipo)
	_a_anden((c if not c.is_empty() else trenes)[0])

func _a_anden(t: Dictionary) -> void:
	var a := _en(t, float(t.para))
	var r := _afuera(t, a)
	var fin := a + r * (3.4 if bool(t.bajo) else 2.8) + Vector3.UP * (1.15 if bool(t.bajo) else 0.3)
	run.distrito.reparte(fin, true)
	run.game.place_player_at(fin, -r)
	run.game.camera.snap()

func _dice(s: String) -> void:
	if run.tobogan:
		run.tobogan.dice(s)
