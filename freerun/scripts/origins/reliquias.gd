class_name Reliquias
extends Node3D
## LUGARES CON MEMORIA de las Ruinas: seis piezas que se investigan con AGARRAR (Artefactos.TEXTOS) y los dos altares donde se
## entregan Precursores. Cada pieza mira hacia +Z de su nodo: ahí se pone quien lee.

const CERCA := 2.3
## id -> [pie, hacia dónde mira]
const SITIOS := {
	"paso": [Vector3(-133, 4, -34.9), Vector3(-0.35, 0, -1)], "medidas": [Vector3(-88, 4, -57.0), Vector3(0, 0, 1)],
	"colosos": [Vector3(-29, 4, -45.6), Vector3(-0.4, 0, -1)], "aire": [Vector3(-58, 4.15, -23.2), Vector3(0, 0, -1)],
	"escape": [Vector3(22.4, 0, -8.6), Vector3(0, 0, 1)], "columna": [Vector3(9.6, 0, -58), Vector3(1, 0, 0)],
	"altar_a": [Vector3(-102, 4, -35), Vector3(-0.35, 0, -1)], "altar_b": [Vector3(14, 0, -9), Vector3(-0.5, 0, 1)]}

var run: RuinasRun
var cerca := ""
var ui: AltarUI
var radio: RadioSebas
var _p := {}                              # id -> {n, m: materiales escritos}

func montar(r: RuinasRun) -> void:
	run = r
	for id: String in SITIOS:
		var n := Node3D.new()
		n.name = id
		n.position = SITIOS[id][0]
		var d := (SITIOS[id][1] as Vector3).normalized()
		n.rotation.y = atan2(d.x, d.z)
		add_child(n)
		_p[id] = {"n": n, "m": []}
		var k := RuinsKit.new(n, "Geo")
		k.chunk_size = 6.0
		k.vis_end = 90.0
		match id:
			"paso", "escape": _estela(id, n, k)
			"medidas": _libro(n, k)
			"colosos": _placa(n, k)
			"aire": _santuario(n, k)
			"columna": _plano(n, k)
			_: _altar(id, n, k)
		k.commit()
	_repinta()
	ui = AltarUI.new()
	ui.montar(run.game, self)
	radio = RadioSebas.new()
	add_child(radio)
	radio.montar(run)

func _exit_tree() -> void:
	Artefactos.trae()
	if is_instance_valid(ui):
		ui.fuera()

func etiqueta() -> String:
	return "" if cerca == "" else ("OFRECER" if cerca.begins_with("altar") else "LEER")

func _process(_dt: float) -> void:
	cerca = ""
	if run == null or run.game.in_menu or run._busy or run.tajo.dentro or ui.visible:
		return
	var p: PlayerController = run.player
	if p.state != PlayerController.State.GROUND:
		return
	var mejor := CERCA
	for id: String in _p:
		var d := ((_p[id].n as Node3D).position + (_p[id].n as Node3D).basis.z * 0.9).distance_to(p.global_position)
		if d < mejor:
			mejor = d
			cerca = id
	if cerca == "":
		return
	run.hud.hint("AGARRAR: %s" % ("entregar Precursores" if cerca.begins_with("altar") else String(Artefactos.TEXTOS[cerca].clase).to_lower() + " de los Ancestrales"))
	if p.usa_buffer > 0.0 or p.grab_buffer > 0.0:
		p.usa_buffer = 0.0
		p.grab_buffer = 0.0
		abre(cerca)

func abre(id: String) -> void:
	run._sfx("chime", 0.6, 0.7)
	if id.begins_with("altar"):
		ui.altar()
	else:
		ui.lee(id)
		_repinta()

func _repinta() -> void:
	for id: String in _p:
		for m: ShaderMaterial in _p[id].m:
			m.set_shader_parameter("vivo", 0.0 if Artefactos.leido(id) else 1.0)

# ------------------------------------------------------------------ piezas

func _escrito(id: String, n: Node3D, tam: Vector2, t: Transform3D, casillas: Vector2, disco := false, pagina := false) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = tam
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.transform = t
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/escritura.gdshader")
	m.set_shader_parameter("casillas", casillas)
	m.set_shader_parameter("disco", float(disco))
	m.set_shader_parameter("pagina", float(pagina))
	m.set_shader_parameter("semilla", float(SITIOS.keys().find(id)))
	mi.material_override = m
	n.add_child(mi)
	_p[id].m.append(m)
	return mi

func _luz(n: Node3D, p: Vector3, e := 0.9, r := 3.6) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(0.3, 0.68, 1.0)
	l.light_energy = e
	l.omni_range = r
	l.distance_fade_enabled = true
	l.distance_fade_begin = 22.0
	l.distance_fade_length = 8.0
	n.add_child(l)

## Muro escrito: una losa más ancha abajo, partida por arriba, con el disco de la cuenta
func _estela(id: String, n: Node3D, k: RuinsKit) -> void:
	k.slab(Vector3(-1.05, -0.1, -0.5), Vector3(1.05, 0.22, 0.5), "ru_vieja", true, 0.07)
	k.slab(Vector3(-0.88, 0.22, -0.36), Vector3(0.88, 0.42, 0.34), "ru_vieja", true, 0.05)
	k.slab(Vector3(-0.72, 0.42, -0.24), Vector3(0.72, 2.45, 0.2), "ru_vieja", true, 0.06)
	k.slab(Vector3(-0.84, 2.45, -0.32), Vector3(0.30, 2.68, 0.28), "ru_vieja", true, 0.06)
	for x: float in [-0.66, 0.66]:
		k.slab(Vector3(x - 0.025, 0.5, 0.2), Vector3(x + 0.025, 2.36, 0.222), "ru_gold", false, 0.006)
	k.bevel_box(Vector3(0.95, 0.12, 0.75), Vector3(0.5, 0.26, 0.34), "ru_vieja", 0.5, true, 0.05)
	_escrito(id, n, Vector2(1.16, 1.78), Transform3D(Basis(), Vector3(0, 1.44, 0.215)), Vector2(6, 9.2), true)
	_luz(n, Vector3(0, 1.4, 1.0))

## Atril de piedra con el cuaderno abierto
func _libro(n: Node3D, k: RuinsKit) -> void:
	k.slab(Vector3(-0.55, -0.1, -0.45), Vector3(0.55, 0.18, 0.45), "ru_vieja", true, 0.06)
	k.slab(Vector3(-0.24, 0.18, -0.2), Vector3(0.24, 0.86, 0.2), "ru_vieja", true, 0.05)
	var b := Basis(Vector3.RIGHT, 0.42)
	k.box_basis(Vector3(0, 0.95, 0.0), Vector3(0.98, 0.13, 0.68), b, "ru_vieja", true)
	k.box_basis(Vector3(0, 0.95, 0.0) + b * Vector3(0, 0.085, 0.31), Vector3(0.9, 0.05, 0.04), b, "ru_gold", false)
	k.box_basis(Vector3(0, 0.95, 0.0) + b * Vector3(0, 0.077, 0), Vector3(0.78, 0.022, 0.54), b, "ru_dark", false)
	for s: float in [-1.0, 1.0]:                     # cada mitad del cuaderno se comba hacia el lomo
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 10:
			for q: Array in ([[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]] if s > 0.0 else [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]):
				var u := (i + float(q[0])) / 10.0
				st.set_uv(Vector2(u if s > 0.0 else 1.0 - u, q[1]))
				st.add_vertex(Vector3(s * u * 0.36, 0.018 + 0.05 * sin(minf(u * 2.6, PI)), (float(q[1]) - 0.5) * 0.48))
		st.generate_normals()
		var mi := _escrito("medidas", n, Vector2.ONE, Transform3D(b, Vector3(0, 0.95, 0.0) + b * Vector3(0, 0.08, 0)), Vector2(7, 10), false, true)
		mi.mesh = st.commit()
		(mi.material_override as ShaderMaterial).set_shader_parameter("semilla", 3.0 + s)
	_luz(n, Vector3(0, 1.7, 0.5), 0.6, 2.8)

## Al pie de los colosos: la base de uno, con la medida grabada en una cara inclinada y su mano de bronce caída
func _placa(n: Node3D, k: RuinsKit) -> void:
	k.slab(Vector3(-1.2, -0.1, -0.75), Vector3(1.2, 0.3, 0.75), "ru_vieja", true, 0.08)
	k.slab(Vector3(-1.0, 0.3, -0.62), Vector3(1.0, 0.72, 0.3), "ru_vieja", true, 0.06)
	var b := Basis(Vector3.RIGHT, -0.62)
	k.box_basis(Vector3(0, 0.98, -0.12), Vector3(1.7, 0.95, 0.26), b, "ru_vieja", true)
	k.box_basis(Vector3(0, 0.98, -0.12) + b * Vector3(0, 0.44, 0.135), Vector3(1.56, 0.03, 0.02), b, "ru_gold", false)
	k.box_basis(Vector3(0, 0.98, -0.12) + b * Vector3(0, -0.44, 0.135), Vector3(1.56, 0.03, 0.02), b, "ru_gold", false)
	_escrito("colosos", n, Vector2(1.5, 0.8), Transform3D(b, Vector3(0, 0.98, -0.12) + b * Vector3(0, 0, 0.134)), Vector2(9, 4.8))
	# dos pies de bronce, partidos por el tobillo: lo que queda de quien estaba encima
	for x: float in [-0.42, 0.42]:
		k.bevel_box(Vector3(x, 1.40, -0.60), Vector3(0.26, 0.16, 0.50), "ru_bronze", 0.12 * signf(x), false, 0.05)
		k.cyl(Vector3(x, 1.56, -0.74), 0.11, 0.26, "ru_bronze", false, Basis(), 14)
		k.cyl(Vector3(x, 1.62, -0.74), 0.135, 0.07, "ru_gold", false, Basis(), 18)
	k.slab(Vector3(-0.72, 0.72, -1.05), Vector3(0.72, 1.32, -0.42), "ru_vieja", true, 0.05)
	_luz(n, Vector3(0, 1.7, 0.9))

## Santuario: cuatro pilares, un aro y, en el aire, lo que se venía a aprender
func _santuario(n: Node3D, k: RuinsKit) -> void:
	k.cyl(Vector3(0, 0.02, 0), 1.25, 0.24, "ru_vieja", true, Basis(), 28)
	k.cyl(Vector3(0, 0.18, 0), 1.02, 0.12, "ru_vieja", true, Basis(), 28)
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * i
		var q := Vector3(cos(a), 0, sin(a)) * 0.82
		k.cyl(q + Vector3.UP * 1.2, 0.085, 1.95, "ru_vieja", true, Basis(), 14)
		k.cyl(q + Vector3.UP * 0.30, 0.115, 0.12, "ru_gold", false, Basis(), 14)
		k.cyl(q + Vector3.UP * 2.12, 0.125, 0.12, "ru_gold", false, Basis(), 14)
	for i in 12:                                    # el aro de arriba, por piezas
		var a := TAU * (i + 0.5) / 12.0
		k.bevel_box(Vector3(cos(a) * 0.82, 2.28, sin(a) * 0.82), Vector3(0.45, 0.2, 0.24), "ru_vieja", -a - PI * 0.5, false, 0.03)
	k.slab(Vector3(-0.27, 0.22, -0.27), Vector3(0.27, 0.92, 0.27), "ru_vieja", true, 0.05)
	_escrito("aire", n, Vector2(0.44, 0.58), Transform3D(Basis(), Vector3(0, 0.57, 0.276)), Vector2(4, 5.2))
	for s: float in [-1.0, 1.0]:
		var al := MeshInstance3D.new()
		al.mesh = Adornos.ala()
		al.scale = Vector3(s, 1, 1) * 3.4
		al.position = Vector3(s * 0.10, 1.25, 0)
		n.add_child(al)
	_luz(n, Vector3(0, 1.5, 0.5), 1.1, 3.8)

## Mesa con el plano del Templo: veintiséis columnas de piedra y un hueco con luz
func _plano(n: Node3D, k: RuinsKit) -> void:
	k.slab(Vector3(-0.85, -0.1, -0.6), Vector3(0.85, 0.16, 0.6), "ru_vieja", true, 0.06)
	k.slab(Vector3(-0.62, 0.16, -0.38), Vector3(0.62, 0.74, 0.38), "ru_vieja", true, 0.05)
	k.slab(Vector3(-0.95, 0.74, -0.62), Vector3(0.95, 0.90, 0.62), "ru_vieja", true, 0.05)
	k.slab(Vector3(-0.86, 0.90, -0.53), Vector3(0.86, 0.915, 0.53), "ru_dark", false, 0.005)
	for i in 27:
		var q := Vector3((i % 9 - 4) * 0.185, 0.915, (i / 9 - 1) * 0.30)
		if i == 13:
			var d := MeshInstance3D.new()
			d.mesh = Precursores.malla()
			d.scale = Vector3.ONE * 0.24
			d.position = q + Vector3.UP * 0.16
			n.add_child(d)
			k.cyl(q + Vector3.UP * 0.01, 0.062, 0.02, "ru_gold", false, Basis(), 16)
			continue
		k.cyl(q + Vector3.UP * 0.12, 0.036, 0.24, "ru_vieja", false, Basis(), 10)
		k.cyl(q + Vector3.UP * 0.25, 0.05, 0.025, "ru_gold", false, Basis(), 10)
	_escrito("columna", n, Vector2(1.1, 0.44), Transform3D(Basis(), Vector3(0, 0.45, 0.386)), Vector2(9, 3.6))
	_luz(n, Vector3(0, 1.5, 0.3), 0.9, 3.2)

## Altar: gradas redondas, seis pilones (uno por artefacto) y un Precursor enorme encima del ara
func _altar(id: String, n: Node3D, k: RuinsKit) -> void:
	k.cyl(Vector3(0, 0.02, 0), 1.55, 0.24, "ru_vieja", true, Basis(), 32)
	k.cyl(Vector3(0, 0.20, 0), 1.25, 0.16, "ru_vieja", true, Basis(), 32)
	k.cyl(Vector3(0, 0.292, 0), 1.10, 0.02, "ru_gold", false, Basis(), 32)
	k.cyl(Vector3(0, 0.297, 0), 1.03, 0.02, "ru_dark", false, Basis(), 32)
	k.cyl(Vector3(0, 0.62, 0), 0.36, 0.68, "ru_vieja", true, Basis(), 6)
	k.cyl(Vector3(0, 1.00, 0), 0.50, 0.12, "ru_vieja", true, Basis(), 6)
	k.cyl(Vector3(0, 1.065, 0), 0.40, 0.03, "ru_gold", false, Basis(), 24)
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.1: continue         # delante queda libre para acercarse
		var q := Vector3(cos(a), 0, sin(a)) * 1.24
		k.cyl(q + Vector3.UP * 0.52, 0.085, 0.72, "ru_vieja", true, Basis(), 6)
		k.cyl(q + Vector3.UP * 0.90, 0.115, 0.05, "ru_gold", false, Basis(), 6)
	var g := MeshInstance3D.new()
	g.mesh = Precursores.malla()
	g.scale = Vector3.ONE * 1.7
	g.position = Vector3(0, 1.82, 0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 110.0
	n.add_child(g)
	_escrito(id, n, Vector2(0.34, 0.44), Transform3D(Basis(), Vector3(0, 0.62, 0.366)), Vector2(3, 4))
	_luz(n, Vector3(0, 1.9, 0.4), 1.6, 5.5)
