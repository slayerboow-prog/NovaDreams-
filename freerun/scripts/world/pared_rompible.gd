class_name ParedRompible
extends Node3D
## PARED DE TABLAS MEDIO ROTA. Cierra un paso; no se trepa ni se salta por encima con las manos. Se abre de una sola
## manera: un mortal y, antes de caer, la patada (PatadaMortal en el atleta la ve venir y la revienta).
##   var pared := ParedRompible.pon(padre, pos, giro, Vector3(ancho, alto, 0.12))
##   pared.rota.connect(func(p): ...)          # premio, guardado, sonido propio de la misión…
## `pos` es el centro de la base; `giro`, el ángulo en Y (la pared se extiende a lo largo de su X local).

signal rota(pared: ParedRompible)

const GRUPO := &"pared_rompible"
const RESTOS_CAPA := 8                    # las tablas sueltas no hacen tropezar al atleta ni apartan la cámara
const RESTOS_MAX := 14
const RESTOS_VIVEN := 6.0

var tam := Vector3(2.2, 2.7, 0.12)
var esta_rota := false
var semilla := 7
var _cuerpo: StaticBody3D
var _forma: CollisionShape3D
var _tablas: MeshInstance3D
var _lista := []                          # [centro local, tamaño, giro Z, material] de cada tabla
var _restos := []
var _astillas: CPUParticles3D
var _mats := []

static func pon(padre: Node3D, pos: Vector3, giro := 0.0, medida := Vector3(2.2, 2.7, 0.12), op := {}) -> ParedRompible:
	var p := ParedRompible.new()
	p.tam = medida
	p.semilla = int(op.get("semilla", int(absf(pos.x * 13.0 + pos.z * 7.0)) + 7))
	if op.has("materiales"): p._mats = op.materiales
	padre.add_child(p)
	p.position = pos
	p.rotation.y = giro
	p._levanta()
	# el sonido de la madera se prepara al levantar la pared: sintetizarlo en el instante del golpe era un parón
	if p.is_inside_tree():
		var fb := p.get_tree().root.find_child("Feedback", true, false) as Feedback
		if fb and not fb.sounds.has("madera_rota"): fb.add_madera()
	return p

func _levanta() -> void:
	add_to_group("repetible")
	if _mats.is_empty():
		_mats = _madera_vieja()
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	# el paso cerrado: una sola caja. Los postes de los lados son otro cuerpo y se quedan.
	_cuerpo = StaticBody3D.new()
	_cuerpo.collision_layer = 1
	_cuerpo.collision_mask = 0
	_cuerpo.add_to_group(GRUPO)
	_cuerpo.add_to_group("sin_trepar")
	_cuerpo.add_to_group("sin_agarre")
	_cuerpo.set_meta("pared", self)
	add_child(_cuerpo)
	_forma = CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(tam.x, tam.y, tam.z)
	_forma.shape = caja
	_forma.position = Vector3(0, tam.y * 0.5, 0)
	_cuerpo.add_child(_forma)
	var postes := StaticBody3D.new()
	postes.collision_layer = 1
	postes.collision_mask = 0
	postes.add_to_group("sin_trepar")
	postes.add_to_group("sin_agarre")
	add_child(postes)
	var st := [SurfaceTool.new(), SurfaceTool.new()]
	for s: SurfaceTool in st: s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lado in [-1.0, 1.0]:
		var c := Vector3(lado * (tam.x * 0.5 + 0.07), (tam.y + 0.12) * 0.5, 0)
		var t := Vector3(0.14, tam.y + 0.12, 0.16)
		_caja(st[0], c, t, 0.0, 0.0)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = t
		cs.shape = b
		cs.position = c
		postes.add_child(cs)
	var pm := MeshInstance3D.new()
	pm.mesh = _cierra(st)
	postes.add_child(pm)
	# las tablas: verticales, cada una de su ancho, torcidas un pelo, alguna partida por arriba y dos travesaños clavados
	_lista.clear()
	var x := -tam.x * 0.5
	var i := 0
	while x < tam.x * 0.5 - 0.02:
		var ancho := minf(rng.randf_range(0.15, 0.23), tam.x * 0.5 - x)
		var alto := tam.y * (1.0 if rng.randf() > 0.42 else rng.randf_range(0.55, 0.93))
		var hueco := rng.randf_range(0.006, 0.02)
		_lista.append([Vector3(x + ancho * 0.5, alto * 0.5, rng.randf_range(-0.008, 0.008)), Vector3(ancho - hueco, alto, 0.028), rng.randf_range(-0.022, 0.022), i % 2])
		x += ancho
		i += 1
	for h: float in [tam.y * 0.27, tam.y * 0.68]:
		_lista.append([Vector3(rng.randf_range(-0.03, 0.03), h, 0.034), Vector3(tam.x + 0.1, 0.13, 0.03), rng.randf_range(-0.06, 0.06), 1])
	_lista.append([Vector3(0, tam.y * 0.47, 0.066), Vector3(Vector2(tam.x, tam.y * 0.41).length() + 0.05, 0.11, 0.026), atan2(tam.y * 0.41, tam.x) * (1.0 if rng.randf() > 0.5 else -1.0), 0])
	var sw := [SurfaceTool.new(), SurfaceTool.new()]
	for s: SurfaceTool in sw: s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in _lista:
		_caja(sw[e[3]], e[0], e[1], e[2], float(_lista.find(e)) * 0.37)
	_tablas = MeshInstance3D.new()
	_tablas.mesh = _cierra(sw)
	add_child(_tablas)
	_astillas = CPUParticles3D.new()
	_astillas.emitting = false
	_astillas.one_shot = true
	_astillas.explosiveness = 0.95
	_astillas.amount = 42
	_astillas.lifetime = 1.1
	_astillas.spread = 38.0
	_astillas.initial_velocity_min = 2.5
	_astillas.initial_velocity_max = 7.5
	_astillas.angular_velocity_min = -520.0
	_astillas.angular_velocity_max = 520.0
	_astillas.gravity = Vector3(0, -11.0, 0)
	_astillas.scale_amount_min = 0.5
	_astillas.scale_amount_max = 1.5
	var am := BoxMesh.new()
	am.size = Vector3(0.012, 0.09, 0.02)
	am.material = _mats[1]
	_astillas.mesh = am
	add_child(_astillas)

## Madera a la intemperie: gris parda, mate, con la veta marcada. Dos tonos para que no parezca un panel.
static var _vieja := []
static func _madera_vieja() -> Array:
	if _vieja.is_empty():
		for c: Array in [[Color(0.36, 0.29, 0.22), Color(0.22, 0.17, 0.13)], [Color(0.46, 0.38, 0.29), Color(0.29, 0.23, 0.17)]]:
			var m: ShaderMaterial = WorldKit.make_material("arena_wood_d").duplicate()
			m.set_shader_parameter("albedo", c[0])
			m.set_shader_parameter("albedo2", c[1])
			m.set_shader_parameter("roughness_value", 0.93)
			_vieja.append(m)
	return _vieja

func _cierra(st: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for k in st.size():
		(st[k] as SurfaceTool).generate_normals()
		(st[k] as SurfaceTool).commit(m)
		if m.get_surface_count() > 0:
			m.surface_set_material(m.get_surface_count() - 1, _mats[k])
	return m

## Una tabla: caja con el canto ligeramente achaflanado por el dibujo (las vetas corren a lo largo).
static func _caja(st: SurfaceTool, c: Vector3, t: Vector3, giro: float, corre: float) -> void:
	var b := Basis(Vector3.BACK, giro)
	var h := t * 0.5
	var caras := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]
	var largo_x := t.x > t.y                 # travesaño: la veta va a lo ancho
	for f: Array in caras:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := n * (h * n.abs()).length()
		var hu := (h * u.abs()).length()
		var hv := (h * v.abs()).length()
		var q := [o - u * hu - v * hv, o + u * hu - v * hv, o + u * hu + v * hv, o - u * hu + v * hv]
		var uv := [Vector2(-hu, -hv), Vector2(hu, -hv), Vector2(hu, hv), Vector2(-hu, hv)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			var w: Vector2 = uv[k]
			st.set_uv(Vector2(w.y, w.x) + Vector2(corre, corre) if largo_x else w + Vector2(corre, corre * 0.5))
			st.add_vertex(c + b * (q[k] as Vector3))

## La patada: `dir` hacia dónde va el golpe (mundo), `punto` dónde da el pie, `fuerza` la velocidad con la que llega.
func rompe(dir: Vector3, punto: Vector3, fuerza := 6.0) -> void:
	if esta_rota: return
	esta_rota = true
	_forma.set_deferred("disabled", true)
	_cuerpo.collision_layer = 0             # desde ya: el atleta no se frena en lo que queda de fotograma
	_tablas.visible = false
	var d := dir
	d.y = 0.0
	d = d.normalized() if d.length() > 0.01 else -global_basis.z
	var pl := to_local(punto)
	var orden := range(_lista.size())
	orden.sort_custom(func(a, b): return ((_lista[a][0] as Vector3) - pl).length() < ((_lista[b][0] as Vector3) - pl).length())
	var n := 0
	for i: int in orden:
		if n >= RESTOS_MAX: break
		n += 1
		var e: Array = _lista[i]
		var t: Vector3 = e[1]
		var r := RigidBody3D.new()
		r.collision_layer = RESTOS_CAPA
		r.collision_mask = 1 | RESTOS_CAPA
		r.mass = 2.5
		r.angular_damp = 0.6
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = t
		cs.shape = b
		r.add_child(cs)
		var mi := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_caja(st, Vector3.ZERO, t, 0.0, float(i) * 0.37)
		st.generate_normals()
		var am := st.commit()
		am.surface_set_material(0, _mats[e[3]])
		mi.mesh = am
		r.add_child(mi)
		add_child(r)
		r.position = e[0]
		r.rotation.z = e[2]
		var lejos := ((e[0] as Vector3) - pl)
		var cerca := clampf(1.0 - lejos.length() / maxf(tam.x, tam.y), 0.15, 1.0)
		var sale := d * (2.2 + fuerza * 0.75 * cerca) + global_basis * Vector3(lejos.x * 1.6, 1.2 + lejos.y * 0.9 + cerca * 1.6, 0.0)
		r.linear_velocity = sale
		r.angular_velocity = global_basis * Vector3(-7.0 * cerca - 2.0, lejos.x * 5.0, lejos.x * -3.0 + sin(float(i) * 2.1) * 3.0)
		_restos.append(r)
	_astillas.global_position = punto
	_astillas.direction = global_basis.inverse() * d + Vector3(0, 0.35, 0)
	_astillas.restart()
	_astillas.emitting = true
	_limpia_t = RESTOS_VIVEN
	rota.emit(self)

var _limpia_t := 0.0

func _process(dt: float) -> void:
	if _limpia_t <= 0.0: return
	_limpia_t -= dt
	if _limpia_t < 1.0:                      # se encogen y se van: no quedan tablas para siempre en un móvil
		for r: RigidBody3D in _restos:
			if is_instance_valid(r): (r.get_child(1) as Node3D).scale = Vector3.ONE * maxf(_limpia_t, 0.01)
	if _limpia_t <= 0.0: _quita_restos()

func _quita_restos() -> void:
	for r: RigidBody3D in _restos:
		if is_instance_valid(r): r.queue_free()
	_restos.clear()
	_limpia_t = 0.0

## Vuelve a estar entera (reinicio de la misión).
func rehace() -> void:
	_quita_restos()
	esta_rota = false
	_cuerpo.collision_layer = 1
	_forma.set_deferred("disabled", false)
	_tablas.visible = true

## Abierta sin espectáculo (la partida guardada dice que ya se rompió).
func abre() -> void:
	esta_rota = true
	_cuerpo.collision_layer = 0
	_forma.set_deferred("disabled", true)
	_tablas.visible = false

func graba() -> Array:
	return [esta_rota]

func repite(l: Array) -> void:
	if l.is_empty(): return
	var r: bool = l[0]
	if r and _tablas.visible: abre()
	elif not r and not _tablas.visible: rehace()
