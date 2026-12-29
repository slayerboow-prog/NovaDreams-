class_name BcnSecretos
extends Node3D
## Tres sitios secretos, cada uno con su acertijo, y un huevo de Pascua.
##  1 · El claustro de las ocas: una reja lo cierra por arriba. Se abre tocando tres campanas de azotea en el orden de la inscripción.
##  2 · La cámara del dragón: una casa tapiada. Tres palancas en azoteas de alrededor, todas en 75 s.
##  3 · La escalera de luz: baldosas que se encienden; hay que repetir la serie pisándolas. Sale una escalera hasta la aguja.
##  Huevo: en el claustro viven trece ocas (como en el de verdad). Si se hace un mortal delante de ellas… lo repiten.

const CLAVE := "bcn_secretos"
const PREMIO := 150
const ORDEN := ["mar", "montana", "ciudad"]
const NOTAS := [1.0, 1.26, 1.5, 1.89]
const COLOR := [Color(1.0, 0.25, 0.2), Color(0.2, 0.75, 1.0), Color(1.0, 0.8, 0.2), Color(0.35, 1.0, 0.45)]
const CRONO := 75.0

var run: BcnRun
var p: PlayerController
var it: BcnInteractivo
var d: Dictionary
var hecho := {"claustro": false, "cambra": false, "aguja": false, "ocas": false}
var _c := Vector3.ZERO               # claustro
var _reja: Node3D
var _toques: Array = []
var _campanas: Array = []             # {p, n, cd}
var _palancas: Array = []             # {p, on, m}
var _crono := 0.0
var _puertas: Array = []
var _bal: Array = []                  # {p, mat}
var _serie: Array = []
var _voy := 0
var _muestra := -1.0
var _pisa := -1
var _simon := false
var _ocas: Array = []                 # {n, h, t, g, y}
var _cartel: Label
var _tc := 0.0
var _aviso := {}

func monta(r: BcnRun) -> void:
	run = r
	p = r.player
	it = r.interactivo
	d = r.distrito.man.secretos
	var g: Dictionary = SaveData.records.get(CLAVE, {}) if SaveData.records.get(CLAVE, null) is Dictionary else {}
	for k in hecho:
		hecho[k] = bool(g.get(k, false))
	_texto()
	_claustro()
	_cambra()
	_luz()
	p.move_performed.connect(_movimiento)

func _exit_tree() -> void:
	if is_instance_valid(p) and p.move_performed.is_connected(_movimiento):
		p.move_performed.disconnect(_movimiento)

func _texto() -> void:
	var c := CanvasLayer.new()
	c.layer = 61
	_cartel = Label.new()
	_cartel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_cartel.offset_top = 96
	_cartel.offset_left = -420
	_cartel.offset_right = 420
	_cartel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cartel.add_theme_font_size_override("font_size", 24)
	_cartel.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_cartel.add_theme_constant_override("shadow_offset_y", 2)
	_cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(_cartel)
	add_child(c)

func dice(t: String, seg := 4.0) -> void:
	_cartel.text = t
	_tc = seg

func _gana(k: String, t: String) -> void:
	if hecho[k]:
		return
	hecho[k] = true
	SaveData.records[CLAVE] = hecho.duplicate()
	SaveData.add_coins(PREMIO)
	it.suena("premio", p.global_position)
	dice(t + "\n+%d MONEDAS" % PREMIO, 7.0)

static func _mat(c: Color, brillo := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.5
	if brillo > 0.0:
		m.emission_enabled = true
		m.emission = c * brillo
	return m

func _caja(pos: Vector3, t: Vector3, m: Material, padre: Node3D = self, choca := true) -> Node3D:
	var b := StaticBody3D.new() if choca else Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = t
	bm.material = m
	mi.mesh = bm
	b.add_child(mi)
	if choca:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = t
		cs.shape = s
		b.add_child(cs)
		(b as StaticBody3D).collision_mask = 0
	padre.add_child(b)
	b.position = pos
	return b

func _letrero(t: String, pos: Vector3, tam := 0.006) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = tam
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.modulate = Color(1.0, 0.9, 0.65)
	l.outline_size = 14
	l.visibility_range_end = 22.0
	add_child(l)
	l.position = pos

# ------------------------------------------------------------------ 1 · claustro

func _claustro() -> void:
	if not d.has("claustro"):
		return
	var q: Array = d.claustro
	_c = Vector3(q[0], q[2], q[1])
	for e: Array in d.campanas:
		_campanas.append({"p": Vector3(e[0], e[2], e[1]), "n": e[3], "cd": -1.0})
		_letrero({"mar": "LA CAMPANA DEL MAR", "montana": "LA CAMPANA DE LA MONTAÑA", "ciudad": "LA CAMPANA DE LA CIUDAD"}[e[3]], Vector3(e[0], e[2] + 3.9, e[1]))
	var s: Array = run.salida
	_letrero("«Primero despierta el mar,\nluego responde la montaña\ny al final canta la ciudad.»", (s[0] as Vector3) + (s[1] as Vector3) * 23.0 + Vector3.UP * 2.2, 0.005)
	_reja = Node3D.new()
	add_child(_reja)
	_reja.position = Vector3(q[8], q[3] - 0.5, q[9])
	_reja.rotation.y = atan2(-q[5], q[4])
	var h := _mat(Color(0.09, 0.09, 0.10))
	var lx: float = q[6]
	var lz: float = q[7]
	# la reja se ve a barrotes pero cierra entera: un solo choque
	var b := StaticBody3D.new()
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(lx, 0.12, lz)
	cs.shape = bs
	b.add_child(cs)
	_reja.add_child(b)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.material = h
	mm.mesh = bm
	var nx := int(lx / 0.6)
	var nz := int(lz / 0.6)
	mm.instance_count = nx + nz
	for i in nx:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.05, 0.05, lz)), Vector3(-lx * 0.5 + (i + 0.5) * lx / nx, 0, 0)))
	for i in nz:
		mm.set_instance_transform(nx + i, Transform3D(Basis.from_scale(Vector3(lx, 0.05, 0.05)), Vector3(0, 0.02, -lz * 0.5 + (i + 0.5) * lz / nz)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	_reja.add_child(mi)
	if hecho.claustro:
		_abre_reja(true)
	var malla := BcnDistrito.pieza("oca")
	for i in 13:
		var o := MeshInstance3D.new()
		o.mesh = malla
		o.visibility_range_end = 70.0
		add_child(o)
		var a := TAU * i / 13.0
		var pos := _c + Vector3(cos(a), 0, sin(a)) * (3.4 + 0.5 * (i % 3))
		o.position = pos
		_ocas.append({"n": o, "h": pos, "t": randf() * 4.0, "g": a, "salto": -1.0})

func _abre_reja(ya := false) -> void:
	for c in _reja.get_children():
		if c is StaticBody3D:
			c.queue_free()
	if ya:
		_reja.visible = false
		return
	it.suena("piedra", _reja.global_position)
	var t := create_tween()
	t.tween_property(_reja, "position:y", _reja.position.y + 0.4, 0.5)
	t.parallel().tween_property(_reja, "scale", Vector3(0.02, 1, 1), 2.4)
	t.tween_callback(func(): _reja.visible = false)

func toca_campana(n: String) -> void:
	_toques.append(n)
	var k := _toques.size() - 1
	if _toques[k] != ORDEN[k]:
		_toques = [n] if n == ORDEN[0] else []
		it.suena("mal", p.global_position)
		dice("La campana calla. Ese no era el orden…")
	elif _toques.size() == 3:
		_toques = []
		_abre_reja()
		_gana("claustro", "LA REJA DEL CLAUSTRO SE ABRE")
	else:
		dice("Responde un eco… (%d de 3)" % _toques.size())

# ------------------------------------------------------------------ 2 · cámara del dragón

func _cambra() -> void:
	if not d.has("cambra") or d.get("palancas", []).size() < 3:
		return
	if not hecho.cambra:
		var m := _mat(Color(0.30, 0.20, 0.12))
		for a: Array in d.cambra.puertas:
			var b := _caja(Vector3(a[0], a[1] + 1.22, a[2]), Vector3(0.24, 2.46, 1.62), m)
			b.rotation.y = atan2(-a[4], a[3])
			b.add_to_group("sin_trepar")
			_puertas.append(b)
	for e: Array in d.palancas:
		var pos := Vector3(e[0], e[2], e[1])
		_caja(pos + Vector3.UP * 0.55, Vector3(0.5, 1.1, 0.5), _mat(Color(0.35, 0.34, 0.32)))
		var mt := _mat(COLOR[0], 0.8)
		var br := _caja(pos + Vector3(0, 1.3, 0), Vector3(0.09, 0.5, 0.09), mt, self, false)
		br.rotation.z = 0.6
		_letrero("PALANCA DEL DRAGÓN", pos + Vector3.UP * 2.3)
		_palancas.append({"p": pos, "on": hecho.cambra, "m": mt, "b": br})

func tira_palanca(i: int) -> void:
	var e: Dictionary = _palancas[i]
	e.on = true
	e.b.rotation.z = -0.6
	e.m.albedo_color = COLOR[3]
	e.m.emission = COLOR[3] * 0.8
	it.suena("metal", e.p)
	var n := _palancas.filter(func(z): return z.on).size()
	if n == 1:
		_crono = CRONO
	if n == 3:
		_crono = 0.0
		for b in _puertas:
			var t := create_tween()
			t.tween_property(b, "position:y", b.position.y - 2.7, 1.6)
			t.tween_callback(b.queue_free)
		if not _puertas.is_empty():
			it.suena("piedra", _puertas[0].global_position)
		_puertas = []
		_gana("cambra", "LA CÁMARA DEL DRAGÓN ESTÁ ABIERTA")
	else:
		dice("Palanca %d de 3 · quedan %d s" % [n, ceili(_crono)])

func _suelta_palancas() -> void:
	for e in _palancas:
		e.on = false
		e.b.rotation.z = 0.6
		e.m.albedo_color = COLOR[0]
		e.m.emission = COLOR[0] * 0.8
	it.suena("mal", p.global_position)
	dice("Las palancas vuelven a su sitio. ¡Más rápido!")

# ------------------------------------------------------------------ 3 · escalera de luz

func _luz() -> void:
	if not d.has("simon"):
		return
	var c := Vector3(d.simon[0], d.simon[2], d.simon[1])
	for i in 4:
		var o := Vector3([-1.1, 1.1, 1.1, -1.1][i], 0, [-1.1, -1.1, 1.1, 1.1][i])
		var mt := _mat(COLOR[i] * 0.45, 0.25)
		_caja(c + o + Vector3.UP * 0.06, Vector3(1.8, 0.14, 1.8), mt)
		_bal.append({"p": c + o + Vector3.UP * 0.13, "m": mt, "c": COLOR[i]})
	_letrero("Mira, recuerda y repite", c + Vector3.UP * 2.4, 0.005)
	if hecho.aguja:
		_escalera(true)

func _enciende(i: int, seg := 0.42) -> void:
	var e: Dictionary = _bal[i]
	e.m.emission = e.c * 2.6
	it.suena("campanita", e.p, 0.9, NOTAS[i])
	var t := create_tween()
	t.tween_interval(seg)
	t.tween_callback(func(): e.m.emission = e.c * 0.25 * 0.45)

func _empieza_serie(n: int) -> void:
	while _serie.size() < n:
		_serie.append(randi() % 4)
	_voy = 0
	_muestra = 0.0

func pisa(i: int) -> void:
	_enciende(i, 0.3)
	if _muestra >= 0.0 or not _simon:
		return
	if i != _serie[_voy]:
		it.suena("mal", _bal[i].p)
		dice("No era esa. Vuelve a mirar.")
		_serie = []
		_empieza_serie(3)
		return
	_voy += 1
	if _voy == _serie.size():
		if _serie.size() >= 5:
			_simon = false
			_escalera()
			_gana("aguja", "UNA ESCALERA DE LUZ SUBE A LA AGUJA DE LA CATEDRAL")
		else:
			dice("Bien. Una más…")
			_empieza_serie(_serie.size() + 1)

## Peldaños de luz en espiral alrededor de la aguja: de la terraza de la torre a la punta
func _escalera(ya := false) -> void:
	var a: Array = d.aguja
	var n := int(maxf(float(a[3]), 26.0) / 0.85) + 4
	var mt := _mat(Color(0.55, 0.85, 1.0), 0.9)
	for i in n:
		var f := float(i) / n
		var an := i * 0.42
		var r := lerpf(float(a[4]) + 1.6, 1.5, f)
		var b := _caja(Vector3(a[0] + cos(an) * r, float(a[2]) - 0.2 + i * 0.85, a[1] + sin(an) * r), Vector3(1.5, 0.16, 1.2), mt)
		b.rotation.y = -an
		if not ya:
			b.scale = Vector3.ONE * 0.01
			create_tween().tween_property(b, "scale", Vector3.ONE, 0.4).set_delay(i * 0.06)

# ------------------------------------------------------------------ huevo de Pascua

func _movimiento(m: String, _q: float, _i: Dictionary) -> void:
	if _c == Vector3.ZERO or p.global_position.distance_to(_c) > 16.0:
		return
	var l := m.to_lower()
	if "flip" in l or "gainer" in l or "cork" in l or "mortal" in l:
		mortal_de_ocas()

func mortal_de_ocas() -> void:
	if _ocas.any(func(o): return o.salto >= 0.0):
		return
	for i in 13:
		_ocas[i].salto = 0.0001 - 0.13 * i
		_ocas[i]["ya"] = true
	_gana("ocas", "TRECE OCAS, TRECE MORTALES")

func _process(dt: float) -> void:
	if _tc > 0.0:
		_tc -= dt
		if _tc <= 0.0:
			_cartel.text = ""
	if not is_instance_valid(p):
		return
	var pp := p.global_position
	for c in _campanas:
		if c.cd > 0.0:
			c.cd = maxf(c.cd - dt, 0.0)
		var junto: bool = pp.distance_to(c.p + Vector3.UP * 1.0) < 2.1
		if not junto and c.cd <= 0.0:
			c.cd = -1.0                       # hay que apartarse para volver a tocarla
		if junto and c.cd < 0.0:
			c.cd = 1.0
			it.suena("campana", c.p, 1.0, {"mar": 0.8, "montana": 1.0, "ciudad": 1.25}[c.n])
			if not hecho.claustro:
				toca_campana(c.n)
	for i in _palancas.size():
		if not _palancas[i].on and pp.distance_to(_palancas[i].p) < 1.5:
			tira_palanca(i)
	if _crono > 0.0:
		_crono -= dt
		if _crono <= 0.0:
			_suelta_palancas()
		elif ceili(_crono) % 10 == 0 and ceili(_crono) != ceili(_crono + dt):
			dice("Quedan %d s" % ceili(_crono), 1.6)
	if not _bal.is_empty() and not hecho.aguja:
		var cerca: bool = pp.distance_to(Vector3(d.simon[0], d.simon[2], d.simon[1])) < 5.0
		if cerca and not _simon:
			_simon = true
			_serie = []
			_empieza_serie(3)
			dice("Mira la serie y písala")
		elif not cerca and _simon and pp.distance_to(Vector3(d.simon[0], d.simon[2], d.simon[1])) > 9.0:
			_simon = false
			_muestra = -1.0
		if _muestra >= 0.0:
			var a := int(_muestra / 0.65)
			_muestra += dt
			var b := int(_muestra / 0.65)
			if b != a and b >= 1 and b <= _serie.size():
				_enciende(_serie[b - 1])
			if b > _serie.size():
				_muestra = -1.0
		var i := -1
		for k in 4:
			if absf(pp.x - _bal[k].p.x) < 0.85 and absf(pp.z - _bal[k].p.z) < 0.85 and absf(pp.y - _bal[k].p.y) < 0.25:
				i = k
		if i != _pisa:
			_pisa = i
			if i >= 0:
				pisa(i)
	_mueve_ocas(dt, pp)

func _mueve_ocas(dt: float, pp: Vector3) -> void:
	if _ocas.is_empty() or pp.distance_to(_c) > 80.0:
		return
	for o in _ocas:
		var n: MeshInstance3D = o.n
		if o.get("ya", false):
			o.salto += dt
			if o.salto >= 0.0:
				if not o.get("graznó", false):
					o["graznó"] = true
					it.suena("oca", n.global_position, 0.8, randf_range(0.9, 1.3))
				var t := clampf(o.salto / 0.75, 0.0, 1.0)
				n.position = o.h + Vector3.UP * (sin(PI * t) * 1.5)
				n.rotation = Vector3(-TAU * t, o.g, 0)
				if t >= 1.0:
					o.ya = false
					o["graznó"] = false
					o.salto = -1.0
					n.rotation.x = 0.0
			continue
		o.t -= dt
		var huye := Vector3(o.h.x - pp.x, 0, o.h.z - pp.z)
		if huye.length() < 1.6:
			o.h += huye.normalized() * dt * 2.4
			o.g = atan2(huye.x, huye.z)
			if o.t < 0.0:
				o.t = 2.0
				it.suena("oca", n.global_position, 0.7, randf_range(0.9, 1.25))
		elif o.t < 0.0:
			o.t = randf_range(1.0, 4.5)
			o.g += randf_range(-1.2, 1.2)
		elif o.t < 0.8:
			var q: Vector3 = o.h + Vector3(sin(o.g), 0, cos(o.g)) * dt * 0.5
			if q.distance_to(_c) < 6.0 and q.distance_to(_c) > 2.4:
				o.h = q
			else:
				o.g += PI * 0.7
		n.position = o.h
		n.rotation = Vector3(0, lerp_angle(n.rotation.y, o.g, 0.1), sin(Time.get_ticks_msec() * 0.012 + o.g) * (0.07 if o.t < 0.8 else 0.0))
