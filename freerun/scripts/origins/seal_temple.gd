class_name SealTemple
extends Node3D
## ORIGINS · RUINAS OLVIDADAS · interior del Templo de los Siete Sellos.
##
## Sala central con siete puertas; cada una da a una sala que enseña una acción y guarda un sello. El
## sello encendido manda su luz por el canal del suelo. Con seis se abre la séptima, que termina en la
## cámara del Fragmento. Al coger el Fragmento el Templo se derrumba y se sale por arriba, por un
## camino que antes no existía.
##
## Todo está en coordenadas del Templo: suelo de la sala central en y = 0, entrada hacia +Z.

signal seal_touched(i: int)
signal relic_taken(id: String)
signal fragment_taken
signal escaped
signal escape_checkpoint(i: int)

const HALL := 14.0                       # media anchura de la sala central
const HALL_H := 19.0
const NAMES := ["SALTO", "PESO", "PARED", "PÉNDULO", "VUELO", "ALTURA", "TRAZO"]
const HINTS := [
	"Salta de pilar en pilar",
	"La placa abre la verja solo 6 segundos",
	"Corre por la pared para cruzar los pinchos",
	"Cruza la viga entre los péndulos",
	"De barra en barra; rueda al caer",
	"Sube 18 metros: tu peso mueve los contrapesos",
	"Diez acciones seguidas sin tocar el suelo",
]
## [posición de la puerta, giro]
const DOORS := [
	[Vector3(-15, 0, 6), 90.0], [Vector3(-15, 0, -6), 90.0], [Vector3(15, 0, 6), -90.0], [Vector3(15, 0, -6), -90.0],
	[Vector3(9, 0, -15), 0.0], [Vector3(-9, 0, -15), 0.0], [Vector3(0, 0, -15), 0.0]]
const BLUE := Color(0.25, 0.78, 1.0)

var player: PlayerController
var mech: RuinsMech
var rooms: Array = []                    # {node, seal, beam, spawn, floor_y, done, len}
var seals := [false, false, false, false, false, false, false]
var relics := {}                         # id -> {node, taken}
var fragment: Node3D
var frag_on := false
var escaping := false
var esc_done := false
var esc_i := -1                          # último punto de control de la huida
var _esc := []                           # disparadores de la huida: [posición, radio, acción, hecho]
var _channels: Array = []
var _door_seal: Node3D                   # verja de la séptima sala
var _lights: Array = []                  # [OmniLight3D, energía]
var _hall_floor: Node3D
var _wall_drops: Array = []
var _roof: Array = []
var _col1: Dictionary
var _col2: Dictionary
var _ball: Dictionary
var _t := 0.0
var _beam_cd := 0.0
static var _mats := {}

func setup(pl: PlayerController) -> void:
	player = pl
	mech = RuinsMech.new()
	mech.name = "Mech"
	add_child(mech)
	mech.player = pl
	_build_hall()
	_build_entry()
	_build_hidden()
	var builders := [_room_jump, _room_weight, _room_wall, _room_pend, _room_fly, _room_climb, _room_trace]
	for i in 7:
		var n := Node3D.new()
		n.name = "Sala_%s" % NAMES[i]
		n.position = DOORS[i][0]
		n.rotation.y = deg_to_rad(DOORS[i][1])
		add_child(n)
		rooms.append({"node": n, "done": false, "floor_y": -100.0, "len": 20.0})
		var k := _kit(n)
		(builders[i] as Callable).call(i, n, k)
		k.commit()
	_build_chamber()
	_build_escape()
	refresh()

func _kit(parent: Node3D, name := "Geo") -> RuinsKit:
	var k := RuinsKit.new(parent, name)
	k.chunk_size = 1000000.0
	k.vis_end = 170.0
	return k

# ------------------------------------------------------------------ piezas

static func emissive(key: String, c: Color, e: float, alpha := 1.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	m.roughness = 0.5
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mats[key] = m
	return m

static func mesh_node(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _light(parent: Node3D, pos: Vector3, c: Color, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.omni_attenuation = 0.8
	l.light_specular = 0.2
	l.shadow_enabled = false
	parent.add_child(l)
	_lights.append([l, e])
	return l

static var _flame_mesh: Mesh

## Brasero de bronce con llama y, si toca, su luz
func brazier(parent: Node3D, k: RuinsKit, pos: Vector3, light := 0.0, reach := 13.0) -> void:
	k.bevel_box(pos + Vector3.UP * 0.12, Vector3(0.7, 0.24, 0.7), "ru_stone", 0.0, false, 0.04)
	k.cyl(pos + Vector3.UP * 0.6, 0.11, 0.8, "ru_bronze", false)
	k.cyl(pos + Vector3.UP * 1.02, 0.3, 0.1, "ru_bronze", false, Basis(), 14)
	k.cyl(pos + Vector3.UP * 1.14, 0.42, 0.16, "ru_bronze", false, Basis(), 14)
	if _flame_mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.24
		s.height = 0.9
		s.radial_segments = 8
		s.rings = 5
		_flame_mesh = s
	mesh_node(parent, _flame_mesh, emissive("flame", Color(1.0, 0.55, 0.16), 4.5), pos + Vector3.UP * 1.52)
	if light > 0.0:
		_light(parent, pos + Vector3.UP * 2.1, Color(1.0, 0.72, 0.42), light, reach)

## Envoltorio de una sala: paredes con pilastras y friso, techo con vigas, foso y pasarela de vuelta.
##   l largo · hw media anchura · h alto · pit cota del foso (0 = suelo corrido)
func _shell(k: RuinsKit, l: float, hw: float, h: float, pit: float, opt := {}) -> void:
	var y0 := pit - 0.6
	var wall: String = opt.get("mat", "ru_wall")
	for s: float in [-1.0, 1.0]:
		k.block(Vector3(s * hw, y0, 0), Vector3(s * (hw + 0.6), h, -l), wall)
		# zócalo y friso corridos
		k.slab(Vector3(s * hw, h - 1.5, 0), Vector3(s * (hw - 0.14), h - 0.5, -l), "ru_glyph", false, 0.02)
		k.slab(Vector3(s * hw, h - 0.5, 0), Vector3(s * (hw - 0.3), h - 0.28, -l), "ru_gold", false, 0.02)
		if opt.get("pilasters", true):
			var n := maxi(int(l / 5.0), 1)
			for i in n + 1:
				var z := -l * i / n
				k.slab(Vector3(s * hw, y0, clampf(z - 0.45, -l, 0.0)), Vector3(s * (hw - 0.26), h - 1.5, clampf(z + 0.45, -l, 0.0)), "ru_stone", false, 0.05)
	if not opt.get("open", false):
		k.block(Vector3(-hw - 0.6, y0, -l), Vector3(hw + 0.6, h, -l - 0.6), "ru_red")
	k.block(Vector3(-hw - 0.6, h, 0), Vector3(hw + 0.6, h + 0.5, -l - 0.6), "ru_dark")
	var nb := maxi(int(l / 4.0), 1)
	for i in range(1, nb + 1):
		k.slab(Vector3(-hw, h - 0.45, -l * (i - 0.5) / nb - 0.3), Vector3(hw, h + 0.02, -l * (i - 0.5) / nb + 0.3), "ru_stone", false, 0.05)
	k.block(Vector3(-hw, y0, 0), Vector3(hw, pit, -l), "ru_floor" if pit == 0.0 else "sand")
	if pit < 0.0:
		k.rubble(Vector3(hw * 0.5, pit, -l * 0.6), hw * 0.6, 9, int(l * 10.0))

func _platform(k: RuinsKit, z0: float, z1: float, hw: float, y: float, pit: float, x := 0.0) -> void:
	k.slab(Vector3(x - hw, pit - 0.1, z0), Vector3(x + hw, y - 0.3, z1), "ru_dark", true, 0.02)
	k.slab(Vector3(x - hw, y - 0.3, z0), Vector3(x + hw, y, z1), "ru_floor", true, 0.05)
	k.slab(Vector3(x - hw, y - 0.42, z1 - 0.05), Vector3(x + hw, y - 0.28, z1 + 0.06), "ru_gold", false, 0.02)

## Sello en su pedestal al fondo de la sala, con el rayo que devuelve a la sala central
func _seal(i: int, n: Node3D, k: RuinsKit, p: Vector3, spawn: Vector3, floor_y := -100.0) -> void:
	k.bevel_box(p + Vector3(0, 0.15, 0), Vector3(1.9, 0.3, 1.9), "ru_stone", 0.0, true, 0.06)
	k.bevel_box(p + Vector3(0, 0.75, -0.55), Vector3(1.1, 1.0, 0.5), "ru_stone", 0.0, false, 0.06)
	var piv := Node3D.new()
	piv.position = p + Vector3(0, 2.15, -0.55)
	n.add_child(piv)
	var kk := _kit(piv, "Sello")
	kk.tube(RuinsMech._ring(0.82).map(func(v: Vector3): return Vector3(v.z, v.y, 0)), RuinsMech._same(0.11, 25), "ru_gold~", 7)
	kk.cyl(Vector3.ZERO, 0.7, 0.14, "ru_bronze~", false, Basis(Vector3.RIGHT, PI * 0.5), 22)
	kk.commit()
	# marca del sello: tantos rayos como su número
	var core := SphereMesh.new()
	core.radius = 0.2
	core.height = 0.4
	var marks: Array = [mesh_node(piv, core, emissive("seal_off", Color(0.16, 0.2, 0.26), 0.0), Vector3(0, 0, 0.08))]
	var ray := BoxMesh.new()
	ray.size = Vector3(0.07, 0.24, 0.06)
	for a in i + 1:
		var m := mesh_node(piv, ray, marks[0].material_override, Vector3.ZERO)
		m.transform = Transform3D(Basis(Vector3.BACK, TAU * a / (i + 1)), Vector3(0, 0, 0.1)) * Transform3D(Basis(), Vector3(0, 0.44, 0))
		marks.append(m)
	var beam := Node3D.new()
	beam.position = p + Vector3(-1.9 if i != 5 else 1.9, 0.0, 0.6)
	n.add_child(beam)
	var cy := CylinderMesh.new()
	cy.top_radius = 0.75
	cy.bottom_radius = 0.75
	cy.height = 7.0
	cy.cap_top = false
	cy.cap_bottom = false
	mesh_node(beam, cy, emissive("beam", BLUE, 1.0, 0.28), Vector3(0, 3.5, 0))
	var ringm := TorusMesh.new()
	ringm.inner_radius = 0.72
	ringm.outer_radius = 0.86
	mesh_node(beam, ringm, emissive("seal_on", BLUE, 3.0), Vector3(0, 0.05, 0))
	beam.visible = false
	var r: Dictionary = rooms[i]
	r.seal = p + Vector3(0, 0.3, 0.2)
	r.marks = marks
	r.piv = piv
	r.beam = beam
	r.spawn = spawn
	r.floor_y = floor_y

func _relic(id: String, parent: Node3D, k: RuinsKit, p: Vector3) -> void:
	k.bevel_box(p + Vector3.UP * 0.35, Vector3(0.6, 0.7, 0.6), "ru_stone", 0.0, true, 0.05)
	var n := Node3D.new()
	n.position = p + Vector3.UP * 1.15
	parent.add_child(n)
	var kk := _kit(n, "Reliquia")
	kk.cyl(Vector3.ZERO, 0.2, 0.07, "ru_gold~", false, Basis(Vector3.RIGHT, PI * 0.5), 16)
	kk.tube(RuinsMech._ring(0.29).map(func(v: Vector3): return Vector3(v.z, v.y, 0)), RuinsMech._same(0.045, 25), "ru_gold~", 6)
	kk.commit()
	var g := SphereMesh.new()
	g.radius = 0.1
	g.height = 0.2
	mesh_node(n, g, emissive("seal_on", BLUE, 3.0), Vector3(0, 0, 0.05))
	relics[id] = {"node": n, "taken": false}

# ------------------------------------------------------------------ sala central

func _build_hall() -> void:
	var k := _kit(self, "Hall")
	var H := HALL
	# muros con las puertas recortadas (hueco de 3,2 × 3,8)
	var dw := 1.6
	var dh := 3.8
	var side_doors := [6.0, -6.0]
	for s: float in [-1.0, 1.0]:
		var a := H
		for d: float in side_doors:
			k.block(Vector3(s * H, -0.6, a), Vector3(s * (H + 1.0), HALL_H, d + dw), "ru_big")
			k.block(Vector3(s * H, dh, d + dw), Vector3(s * (H + 1.0), HALL_H, d - dw), "ru_big")
			k.portal(Vector3(s * (H - 0.1), 0, d), dw * 2.0, dh, 0.7, "ru_stone", false, 90.0)
			a = d - dw
		k.block(Vector3(s * H, -0.6, a), Vector3(s * (H + 1.0), HALL_H, -H), "ru_big")
	# muro norte: tres puertas abajo y, arriba, la galería por la que se sale (x 10,6..15)
	var xs := [-9.0, 0.0, 9.0]
	var a2 := -H - 1.0
	for d: float in xs:
		k.block(Vector3(a2, -0.6, -H), Vector3(d - dw, 9.6, -H - 1.0), "ru_big")
		k.block(Vector3(d - dw, dh, -H), Vector3(d + dw, 9.6, -H - 1.0), "ru_big")
		k.portal(Vector3(d, 0, -H + 0.1), dw * 2.0, dh, 0.7, "ru_stone", d == 0.0)
		a2 = d + dw
	k.block(Vector3(a2, -0.6, -H), Vector3(H + 1.0, 9.6, -H - 1.0), "ru_big")
	k.block(Vector3(-H - 1.0, 9.6, -H), Vector3(10.6, HALL_H, -H - 1.0), "ru_big")
	k.block(Vector3(10.6, 13.2, -H), Vector3(H + 1.0, HALL_H, -H - 1.0), "ru_big")
	# muro sur: entrada (x 0), pasadizo oculto (x -9) y salida alta (x 6, y 12)
	k.block(Vector3(-H - 1.0, -0.6, H), Vector3(-9.0 - 1.3, 12.0, H + 1.0), "ru_big")
	k.block(Vector3(-10.3, 2.9, H), Vector3(-7.7, 12.0, H + 1.0), "ru_big")
	k.block(Vector3(-7.7, -0.6, H), Vector3(-dw, 12.0, H + 1.0), "ru_big")
	k.block(Vector3(-dw, dh, H), Vector3(dw, 12.0, H + 1.0), "ru_big")
	k.block(Vector3(dw, -0.6, H), Vector3(H + 1.0, 12.0, H + 1.0), "ru_big")
	k.block(Vector3(-H - 1.0, 12.0, H), Vector3(4.6, HALL_H, H + 1.0), "ru_big")
	k.block(Vector3(7.4, 12.0, H), Vector3(H + 1.0, HALL_H, H + 1.0), "ru_big")
	k.block(Vector3(4.6, 15.4, H), Vector3(7.4, HALL_H, H + 1.0), "ru_big")
	k.portal(Vector3(0, 0, H - 0.1), dw * 2.0, dh, 0.7, "ru_stone")
	# friso, cornisa y zócalo
	for q in 4:
		var b := Basis(Vector3.UP, PI * 0.5 * q)
		var yaw := 90.0 * q
		k.bevel_box(b * Vector3(0, 6.6, -H + 0.12), Vector3(H * 2.0, 1.0, 0.24), "ru_glyph", yaw, false, 0.03)
		k.bevel_box(b * Vector3(0, 7.25, -H + 0.25), Vector3(H * 2.0, 0.3, 0.5), "ru_gold", yaw, false, 0.03)
		k.bevel_box(b * Vector3(0, 5.95, -H + 0.2), Vector3(H * 2.0, 0.3, 0.4), "ru_stone", yaw, false, 0.03)
		# techo escalonado hacia el óculo
		for r in 3:
			var w := H - r * 3.0
			k.block(b * Vector3(-w, HALL_H - 1.2 + r * 0.8, -w), b * Vector3(w, HALL_H - 0.4 + r * 0.8, -w + 3.2), "ru_stone" if r % 2 == 0 else "ru_red", false)
	k.block(Vector3(-H, HALL_H + 1.2, -H), Vector3(H, HALL_H + 1.8, -5), "ru_dark", false)
	k.block(Vector3(-H, HALL_H + 1.2, 5), Vector3(H, HALL_H + 1.8, H), "ru_dark", false)
	k.block(Vector3(-H, HALL_H + 1.2, -5), Vector3(-5, HALL_H + 1.8, 5), "ru_dark", false)
	k.block(Vector3(5, HALL_H + 1.2, -5), Vector3(H, HALL_H + 1.8, 5), "ru_dark", false)
	# ocho columnas
	for x: float in [-7.4, 7.4]:
		for z: float in [-9.4, -3.1, 3.1, 9.4]:
			k.column(Vector3(x, 0, z), HALL_H - 1.2, 0.85)
	# galería alta rota: arranque (norte), pilar intermedio y tramo sur
	k.slab(Vector3(9.0, 9.0, -14.0), Vector3(14.0, 9.6, -11.0), "ru_floor")
	k.slab(Vector3(10.0, 9.0, -3.4), Vector3(14.0, 9.6, 0.0), "ru_floor")
	k.slab(Vector3(9.0, 9.0, 8.0), Vector3(14.0, 9.6, 14.0), "ru_floor")
	k.slab(Vector3(4.2, 9.0, 11.0), Vector3(9.0, 12.0, 14.0), "ru_wall")
	for z: float in [-12.5, -1.7, 9.5, 12.8]:
		k.slab(Vector3(12.2, 7.6, z - 0.4), Vector3(14.0, 9.0, z + 0.4), "ru_stone", false)
		k.slab(Vector3(13.0, 6.6, z - 0.4), Vector3(14.0, 7.6, z + 0.4), "ru_stone", false)
	# sima bajo la sala: se ve cuando el suelo se hunde
	for q in 4:
		var bb := Basis(Vector3.UP, PI * 0.5 * q)
		k.block(bb * Vector3(-H - 1.0, -18.0, -H), bb * Vector3(H + 1.0, -0.6, -H - 1.0), "ru_dark", false)
	k.block(Vector3(-H - 1.0, -18.6, -H - 1.0), Vector3(H + 1.0, -18.0, H + 1.0), "ru_dark", false)
	for v in 7:
		k.vine(Vector3(-13.6, 13.0 - v % 3, -11.0 + v * 3.6), 4.0 + v % 3, v * 1.3)
	for q: Vector3 in [Vector3(-12.2, 0, 11.8), Vector3(12.2, 0, 11.8), Vector3(-12.2, 0, -11.8), Vector3(4.6, 0, -12.4)]:
		brazier(self, k, q, 3.0 if q.z > 0.0 or q.x < 0.0 else 0.0, 17.0)
	k.commit()
	# suelo: una sola pieza hasta que se hunde
	_hall_floor = Node3D.new()
	_hall_floor.name = "HallFloor"
	add_child(_hall_floor)
	var f := _kit(_hall_floor)
	f.block(Vector3(-H - 1.0, -0.6, -H - 1.0), Vector3(H + 1.0, 0, H + 1.0), "ru_floor")
	f.cyl(Vector3(0, 0.03, 0), 3.0, 0.1, "ru_stone", false, Basis(), 40)
	f.cyl(Vector3(0, 0.05, 0), 2.5, 0.1, "ru_red", false, Basis(), 40)
	f.cyl(Vector3(0, 0.07, 0), 1.0, 0.1, "ru_gold", false, Basis(), 28)
	f.commit()
	# canales de luz: de cada puerta al centro
	for i in 7:
		var d: Vector3 = DOORS[i][0]
		var start := Vector3(clampf(d.x, -12.6, 12.6), 0.02, clampf(d.z, -12.6, 12.6))
		var end := start.normalized() * 2.6
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.05, start.distance_to(end))
		var mi := mesh_node(self, bm, null, (start + end) * 0.5 + Vector3.UP * 0.02)
		mi.look_at_from_position(mi.position, end + Vector3.UP * 0.02 + Vector3.UP * (mi.position.y - 0.04), Vector3.UP)
		_channels.append(mi)
	# rayo de sol del óculo
	var cy := CylinderMesh.new()
	cy.top_radius = 3.6
	cy.bottom_radius = 4.8
	cy.height = HALL_H
	cy.cap_top = false
	cy.cap_bottom = false
	mesh_node(self, cy, emissive("sunray", Color(1.0, 0.88, 0.62), 0.5, 0.07), Vector3(0, HALL_H * 0.5, 0))
	_light(self, Vector3(0, 7.5, 0), Color(1.0, 0.9, 0.7), 3.0, 20.0)
	# verja de la séptima puerta
	var g := mech.gate(self, Vector3(0, 0, -14.6), 3.2, 3.8)
	_door_seal = g.node
	g.id = "seven"

func _build_entry() -> void:
	var n := Node3D.new()
	n.position = Vector3(0, 0, 29)
	add_child(n)
	var k := _kit(n)
	_shell(k, 14.0, 2.4, 6.0, 0.0, {"open": true})
	k.block(Vector3(-3, -0.6, 0.0), Vector3(3, 6.5, 0.6), "ru_red")
	k.portal(Vector3(0, 0, -0.3), 2.4, 3.2, 0.5, "ru_stone", true)
	brazier(n, k, Vector3(-1.8, 0, -5), 2.0, 11.0)
	k.commit()

func _build_hidden() -> void:
	var n := Node3D.new()
	n.position = Vector3(-9, 0, 39)
	n.name = "Pasadizo"
	add_child(n)
	var k := _kit(n)
	var hw := 1.9
	for s: float in [-1.0, 1.0]:
		if s < 0.0:
			k.block(Vector3(s * hw, -0.6, 0), Vector3(s * (hw + 0.6), 4.4, -11.0), "ru_dark")
			k.block(Vector3(s * hw, -0.6, -13.4), Vector3(s * (hw + 0.6), 4.4, -24), "ru_dark")
			k.block(Vector3(s * hw, 2.6, -11.0), Vector3(s * (hw + 0.6), 4.4, -13.4), "ru_dark")
		else:
			k.block(Vector3(s * hw, -0.6, 0), Vector3(s * (hw + 0.6), 4.4, -24), "ru_dark")
	k.block(Vector3(-hw, -0.6, 0), Vector3(hw, 0, -25), "ru_floor")
	k.block(Vector3(-hw - 0.6, 4.4, 0), Vector3(hw + 0.6, 4.9, -24), "ru_dark")
	k.block(Vector3(-hw - 0.6, -0.6, 0), Vector3(hw + 0.6, 4.4, 0.6), "ru_dark")
	# losa caída: se pasa deslizándose por debajo
	k.slab(Vector3(-hw, 1.15, -5.0), Vector3(hw, 4.4, -5.8), "ru_red")
	k.slab(Vector3(-hw, 0.0, -8.2), Vector3(hw, 0.95, -8.9), "ru_wall")
	k.slab(Vector3(-hw, 0.0, -17.0), Vector3(hw, 1.05, -17.8), "ru_wall")
	for z: float in [-3.0, -10.0, -15.0, -21.0]:
		k.vine(Vector3(sin(z) * 1.2, 4.4, z), 1.6, z)
	# hornacina de la reliquia
	k.block(Vector3(-4.6, -0.6, -11.0), Vector3(-1.9, 0, -13.4), "ru_floor")
	k.block(Vector3(-5.2, -0.6, -10.4), Vector3(-4.6, 3.2, -14.0), "ru_dark")
	k.block(Vector3(-4.6, -0.6, -10.4), Vector3(-2.5, 3.2, -11.0), "ru_dark")
	k.block(Vector3(-4.6, -0.6, -13.4), Vector3(-2.5, 3.2, -14.0), "ru_dark")
	k.block(Vector3(-5.2, 2.6, -11.0), Vector3(-1.9, 3.2, -13.4), "ru_dark")
	_relic("pasadizo", n, k, Vector3(-3.7, 0, -12.2))
	_light(n, Vector3(-2.8, 1.9, -12.2), BLUE, 1.6, 7.0)
	_light(n, Vector3(0, 3.6, -5), Color(1, 0.75, 0.5), 1.2, 10.0)
	_light(n, Vector3(0, 3.6, -20), Color(1, 0.75, 0.5), 1.4, 10.0)
	k.commit()

# ------------------------------------------------------------------ las siete salas

func _common(n: Node3D, k: RuinsKit, l: float, hw: float, pit := 0.0) -> void:
	brazier(n, k, Vector3(-hw + 0.7, 0, -1.0), 2.4, 14.0)
	brazier(n, k, Vector3(hw - 0.7, 0, -1.0))
	_light(n, Vector3(0, 3.6, -l + 3.0), Color(1.0, 0.8, 0.55), 2.6, 15.0)
	if pit < 0.0:
		_light(n, Vector3(0, 1.6, -l * 0.5), Color(1.0, 0.7, 0.45), 1.6, 12.0)

func _ramp_back(k: RuinsKit, hw: float, pit: float, z_edge: float) -> void:
	k.ramp(Vector3(-hw + 0.9, pit, z_edge - 6.2), Vector3(-hw + 0.9, 0.0, z_edge + 0.05), 1.7, "ru_floor", 0.4)

func _room_jump(i: int, n: Node3D, k: RuinsKit) -> void:
	_shell(k, 21.0, 4.4, 7.6, -3.0)
	_platform(k, 0.6, -3.5, 4.4, 0, -3.0)
	for q: Array in [[0.5, -5.9], [-0.6, -8.3], [0.5, -10.8], [-0.4, -13.3]]:
		k.post(Vector3(q[0], -3.0, q[1]), 3.0, 0.95)
	# ruta avanzada: repisa a la que solo se llega corriendo por la pared derecha
	k.slab(Vector3(2.6, -0.35, -8.8), Vector3(4.4, 0, -10.8), "ru_stone")
	k.slab(Vector3(3.2, -1.2, -9.3), Vector3(4.4, -0.35, -10.3), "ru_stone")
	_platform(k, -15.6, -21.0, 4.4, 0, -3.0)
	_ramp_back(k, 4.4, -3.0, -3.5)
	_common(n, k, 21.0, 4.4, -3.0)
	_seal(i, n, k, Vector3(0, 0, -19.4), Vector3(0, 0.1, -1.6))

func _room_weight(i: int, n: Node3D, k: RuinsKit) -> void:
	_shell(k, 31.0, 4.4, 7.6, 0.0)
	var g1 := mech.gate(n, Vector3(0, 0, -13.0), 3.2, 3.6)
	var g2 := mech.gate(n, Vector3(0, 0, -26.0), 3.2, 3.6)
	var g3 := mech.gate(n, Vector3(3.0, 0, -20.0), 2.4, 2.8)
	for z: float in [-13.0, -26.0]:
		k.block(Vector3(-4.4, 0, z + 0.4), Vector3(-1.6, 7.6, z - 0.4), "ru_red")
		k.block(Vector3(1.6, 0, z + 0.4), Vector3(4.4, 7.6, z - 0.4), "ru_red")
		k.block(Vector3(-1.6, 3.6, z + 0.4), Vector3(1.6, 7.6, z - 0.4), "ru_red")
	mech.plate(n, Vector3(0, 0, -2.4), 1.7, [g1], 6.0)
	mech.plate(n, Vector3(0, 0, -15.4), 1.7, [g2, g3], 6.0)
	k.slab(Vector3(-2.2, 0, -5.8), Vector3(2.2, 1.0, -6.5), "ru_wall")
	k.slab(Vector3(-2.2, 0, -9.4), Vector3(2.2, 0.85, -10.1), "ru_wall")
	k.slab(Vector3(-3.0, 0, -19.4), Vector3(0.9, 1.0, -20.1), "ru_wall")
	k.slab(Vector3(-2.4, 0, -22.8), Vector3(1.4, 0.8, -23.5), "ru_wall")
	# cámara lateral de la reliquia: se abre con la misma placa (y por dentro, con la suya)
	k.block(Vector3(1.8, 0, -19.6), Vector3(1.4, 3.4, -25.6), "ru_dark")
	k.block(Vector3(1.4, 2.8, -19.6), Vector3(4.4, 3.4, -25.6), "ru_dark")
	k.block(Vector3(1.4, 0, -19.6), Vector3(1.8, 2.8, -20.4), "ru_stone")
	k.block(Vector3(4.2, 0, -19.6), Vector3(4.4, 2.8, -20.4), "ru_stone")
	mech.plate(n, Vector3(3.1, 0, -22.0), 1.3, [g3], 6.0)
	_relic("peso", n, k, Vector3(3.1, 0, -24.6))
	_light(n, Vector3(3.1, 2.2, -23.6), BLUE, 1.4, 5.0)
	_common(n, k, 31.0, 4.4)
	_light(n, Vector3(0, 4.6, -14.6), Color(1.0, 0.78, 0.52), 2.0, 13.0)
	_seal(i, n, k, Vector3(0, 0, -29.4), Vector3(0, 0.1, -0.8))

func _spikes(k: RuinsKit, a: Vector3, b: Vector3) -> void:
	var x := a.x + 0.4
	var row := 0
	while x < b.x:
		var z := a.z - 0.4 - (0.35 if row % 2 else 0.0)
		while z > b.z + 0.3:
			var h := 1.1 + 0.4 * absf(sin(x * 7.0 + z * 3.0))
			k.cyl(Vector3(x, a.y + 0.05, z), 0.17, 0.1, "ru_bronze", false)
			for s in 3:
				k.cyl(Vector3(x, a.y + h * (s + 0.5) / 3.0, z), 0.085 - s * 0.027, h / 3.0, "ru_bronze" if s < 2 else "steel", false)
			z -= 0.85
		x += 0.85
		row += 1

func _room_wall(i: int, n: Node3D, k: RuinsKit) -> void:
	var hw := 3.0
	_shell(k, 26.0, hw, 7.6, -3.2, {"pilasters": false})
	_platform(k, 0.6, -5.0, hw, 0, -3.2)
	_platform(k, -10.6, -15.4, hw, 0, -3.2)
	_platform(k, -21.0, -26.0, hw, 0, -3.2)
	_spikes(k, Vector3(-hw, -3.2, -5.0), Vector3(hw, -3.2, -10.6))
	_spikes(k, Vector3(-hw, -3.2, -15.4), Vector3(hw, -3.2, -21.0))
	# franja roja pulida: por dónde se corre
	k.slab(Vector3(hw - 0.05, 0.5, -4.4), Vector3(hw + 0.1, 2.3, -11.2), "ru_red", false, 0.02)
	k.slab(Vector3(-hw + 0.05, 0.5, -14.8), Vector3(-hw - 0.1, 2.3, -21.6), "ru_red", false, 0.02)
	_common(n, k, 26.0, hw, -3.2)
	_seal(i, n, k, Vector3(0.6, 0, -24.4), Vector3(0, 0.1, -1.4), -1.7)

func _room_pend(i: int, n: Node3D, k: RuinsKit) -> void:
	_shell(k, 23.5, 4.4, 7.8, -3.0)
	_platform(k, 0.6, -3.5, 4.4, 0, -3.0)
	k.slab(Vector3(-0.6, -0.45, -3.5), Vector3(0.6, 0, -17.5), "ru_floor")
	for z: float in [-7.0, -14.0]:
		k.slab(Vector3(-0.5, -3.0, z + 0.5), Vector3(0.5, -0.45, z - 0.5), "ru_stone")
		k.slab(Vector3(-0.75, -0.9, z + 0.75), Vector3(0.75, -0.45, z - 0.75), "ru_gold", false)
	_platform(k, -17.5, -23.5, 4.4, 0, -3.0)
	var j := 0
	for z: float in [-6.4, -10.5, -14.6]:
		k.slab(Vector3(-4.4, 6.5, z + 0.7), Vector3(4.4, 7.0, z + 0.45), "arena_wood_d", false)
		k.slab(Vector3(-4.4, 6.5, z - 0.45), Vector3(4.4, 7.0, z - 0.7), "arena_wood_d", false)
		mech.pend(n, Vector3(0, 6.6, z), 5.5, [2.9, 2.9, 2.5][j], [0.0, 0.33, 0.6][j])
		j += 1
	_relic("pendulo", n, k, Vector3(2.4, -3.0, -15.6))
	_light(n, Vector3(2.4, -1.2, -14.6), BLUE, 1.2, 6.0)
	_ramp_back(k, 4.4, -3.0, -3.5)
	_common(n, k, 23.5, 4.4, -3.0)
	_seal(i, n, k, Vector3(0, 0, -21.9), Vector3(0, 0.1, -1.6))

func _bar(k: RuinsKit, y: float, z: float, hw: float, foot: float) -> void:
	k.pipe(Vector3(-hw, y - 0.045, z), Vector3(hw, y - 0.045, z), 0.045, "ru_gold")
	for s: float in [-1.0, 1.0]:
		k.slab(Vector3(s * hw - 0.14, foot, z + 0.14), Vector3(s * hw + 0.14, y + 0.35, z - 0.14), "ru_bronze", true, 0.03)
		k.bevel_box(Vector3(s * hw, y + 0.45, z), Vector3(0.4, 0.2, 0.4), "ru_gold", 0.0, false, 0.04)

func _room_fly(i: int, n: Node3D, k: RuinsKit) -> void:
	_shell(k, 26.0, 4.4, 8.0, -4.2)
	_platform(k, 0.6, -4.4, 4.4, 0, -4.2)
	_bar(k, 2.5, -5.6, 1.9, -4.2)
	_bar(k, 2.75, -8.7, 1.9, -4.2)
	_bar(k, 2.4, -11.8, 1.9, -4.2)
	_platform(k, -14.6, -26.0, 4.4, -1.4, -4.2)
	k.stairs(Vector3(-3.5, -1.4, -14.7), Vector3(0, 0, 1), 0.01, 0.01, 0.1, "ru_floor")
	k.ramp(Vector3(-3.4, -4.2, -11.2), Vector3(-3.4, 0.0, -4.35), 1.7, "ru_floor", 0.4)
	_common(n, k, 26.0, 4.4, -4.2)
	_seal(i, n, k, Vector3(0, -1.4, -24.4), Vector3(0, 0.1, -1.6))

func _room_climb(i: int, n: Node3D, k: RuinsKit) -> void:
	var L := 14.0
	_shell(k, L, 4.4, 25.0, 0.0)
	k.slab(Vector3(-4.4, 0, -5.4), Vector3(4.4, 2.4, -L), "ru_wall")
	k.slab(Vector3(-4.4, 2.4, -8.4), Vector3(4.4, 4.8, -L), "ru_wall")
	mech.lift(n, Vector3(2.8, 4.8, -11.9), Vector2(2.4, 2.4), 4.2, 2.6, Vector3(0.9, 0, -1.55))
	k.slab(Vector3(-4.4, 8.3, -10.6), Vector3(1.3, 9.0, -L), "ru_floor")
	k.slab(Vector3(-4.4, 4.8, -13.2), Vector3(-3.4, 8.3, -L), "ru_stone")
	k.slab(Vector3(-4.4, 9.0, -12.4), Vector3(-1.4, 11.4, -L), "ru_wall")
	k.slab(Vector3(-4.4, 12.6, -7.0), Vector3(-1.6, 13.8, -11.8), "ru_wall")
	k.slab(Vector3(-4.4, 11.2, -7.6), Vector3(-3.2, 12.6, -8.8), "ru_stone", false)
	mech.lift(n, Vector3(-0.2, 13.8, -8.6), Vector2(2.4, 2.4), 4.2, 2.6, Vector3(0, 0, 1.75))
	k.slab(Vector3(1.3, 17.3, -4.2), Vector3(4.4, 18.0, -L), "ru_floor")
	k.slab(Vector3(-4.4, 17.3, -10.2), Vector3(1.3, 18.0, -L), "ru_floor")
	for y: float in [6.5, 14.0, 20.5]:
		_light(n, Vector3(0.6, y, -4.4), Color(1.0, 0.78, 0.5), 2.2, 13.0)
	for y: float in [9.2, 17.0]:
		for s: float in [-1.0, 1.0]:
			k.slab(Vector3(s * 4.4, y, 0), Vector3(s * 4.12, y + 0.9, -L), "ru_glyph", false, 0.02)
	for v in 5:
		k.vine(Vector3(-4.2, 24.0 - v * 3.7, -1.2 - v * 0.6), 3.0, v * 2.0)
	brazier(n, k, Vector3(-3.6, 0, -1.0), 2.2, 13.0)
	_seal(i, n, k, Vector3(2.9, 18.0, -12.6), Vector3(0, 0.1, -1.6))
	rooms[i].beam.position = Vector3(-1.6, 18.0, -12.2)

func _room_trace(i: int, n: Node3D, k: RuinsKit) -> void:
	var hw := 3.3
	var pit := -3.4
	_shell(k, 48.0, hw, 8.6, pit, {"pilasters": false, "open": true})
	_platform(k, 0.6, -3.2, hw, 0, pit)
	_platform(k, -5.8, -8.8, hw, 0, pit)
	k.post(Vector3(0.4, pit, -10.9), -pit, 0.95)
	k.post(Vector3(-0.4, pit, -13.2), -pit, 0.95)
	_platform(k, -15.2, -20.4, hw, 0, pit)
	k.slab(Vector3(-hw, 0, -17.6), Vector3(hw, 0.95, -18.2), "ru_wall")
	k.slab(Vector3(hw - 0.05, 0.5, -19.8), Vector3(hw + 0.1, 2.3, -26.2), "ru_red", false, 0.02)
	_platform(k, -25.8, -29.0, hw, 0, pit)
	_platform(k, -29.0, -32.0, hw, 2.4, pit)
	_bar(k, 4.85, -33.3, 1.9, pit)
	_platform(k, -36.0, -39.0, hw, 1.2, pit)
	mech.crumble(n, Vector3(0.3, 1.2, -41.2), Vector3(1.9, 0.5, 1.8))
	mech.crumble(n, Vector3(-0.3, 1.2, -44.3), Vector3(1.9, 0.5, 1.8))
	_platform(k, -47.0, -48.6, hw, 0, pit)
	_spikes(k, Vector3(-hw, pit, -20.6), Vector3(hw, pit, -25.6))
	for z: float in [-8.0, -18.0, -28.0, -38.0, -46.0]:
		_light(n, Vector3(0, 5.6, z), Color(1.0, 0.74, 0.46), 2.2, 13.0)
	brazier(n, k, Vector3(-hw + 0.6, 0, -0.9))
	brazier(n, k, Vector3(hw - 0.6, 0, -0.9))
	_seal(i, n, k, Vector3(0, 0, -50.4), Vector3(0, 0.1, -1.2), pit + 1.5)

# ------------------------------------------------------------------ cámara del Fragmento

const CH := Vector3(0, 0, -63)

func _build_chamber() -> void:
	var n := Node3D.new()
	n.name = "Camara"
	n.position = CH
	add_child(n)
	var k := _kit(n)
	var H := 13.0
	k.block(Vector3(-8, -0.6, 0.6), Vector3(8, 0, -16), "ru_floor")
	# muro sur alrededor de la sala del Trazo
	k.block(Vector3(-8.8, -0.6, 0), Vector3(-3.3, H, 0.8), "ru_big")
	k.block(Vector3(3.3, -0.6, 0), Vector3(8.8, H, 0.8), "ru_big")
	k.block(Vector3(-3.3, 8.6, 0), Vector3(3.3, H, 0.8), "ru_big")
	# oeste con la boca por la que entra la esfera; este con el paño que rompe
	k.block(Vector3(-8.8, -0.6, 0), Vector3(-8, H, -10.4), "ru_big")
	k.block(Vector3(-8.8, -0.6, -14.6), Vector3(-8, H, -16), "ru_big")
	k.block(Vector3(-8.8, -0.6, -10.4), Vector3(-8, 4.0, -14.6), "ru_big")
	k.block(Vector3(-8.8, 8.4, -10.4), Vector3(-8, H, -14.6), "ru_big")
	k.block(Vector3(8, -0.6, 0), Vector3(8.8, H, -10.4), "ru_big")
	k.block(Vector3(8, -0.6, -14.6), Vector3(8.8, H, -16), "ru_big")
	k.block(Vector3(8, 4.2, -10.4), Vector3(8.8, H, -14.6), "ru_big")
	k.block(Vector3(-8.8, -0.6, -16), Vector3(8.8, H, -16.8), "ru_red")
	k.block(Vector3(-8.8, H, 0.8), Vector3(8.8, H + 0.6, -16.8), "ru_dark")
	# relieve de los Ancestrales: gran disco con siete rayos
	k.cyl(Vector3(0, 6.6, -15.9), 3.4, 0.5, "ru_stone", false, Basis(Vector3.RIGHT, PI * 0.5), 36)
	k.cyl(Vector3(0, 6.6, -15.7), 1.4, 0.5, "ru_gold", false, Basis(Vector3.RIGHT, PI * 0.5), 28)
	for i in 7:
		var b := Basis(Vector3.BACK, TAU * i / 7.0)
		k.box_basis(Vector3(0, 6.6, -15.75) + b * Vector3(0, 4.4, 0), Vector3(0.5, 1.7, 0.4), b, "ru_gold", false)
		k.box_basis(Vector3(0, 6.6, -15.6) + b * Vector3(0, 2.4, 0), Vector3(0.24, 1.3, 0.3), b, "ru_glyph_on", false)
	for x: float in [-6.2, 6.2]:
		for z: float in [-2.6, -8.0]:
			k.column(Vector3(x, 0, z), H, 0.7)
	k.bevel_box(Vector3(0, 0.15, -6.5), Vector3(4.2, 0.3, 4.2), "ru_stone", 0.0, true, 0.06)
	k.bevel_box(Vector3(0, 0.75, -6.5), Vector3(1.0, 0.9, 1.0), "ru_stone", 0.0, true, 0.08)
	k.bevel_box(Vector3(0, 1.24, -6.5), Vector3(1.25, 0.14, 1.25), "ru_gold", 0.0, false, 0.03)
	for z: float in [-1.6, -14.6]:
		brazier(n, k, Vector3(-4.8, 0, z), 2.6 if z < -5.0 else 0.0, 15.0)
		brazier(n, k, Vector3(4.8, 0, z))
	k.commit()
	# el Fragmento del Pulso: cristal que gira
	fragment = Node3D.new()
	fragment.position = Vector3(0, 2.5, -6.5)
	n.add_child(fragment)
	for q: Array in [[Vector3.ZERO, 1.0, 0.0], [Vector3(0.3, -0.1, 0.1), 0.55, 0.5], [Vector3(-0.26, 0.06, -0.12), 0.5, -0.45]]:
		var pm := CylinderMesh.new()
		pm.top_radius = 0.0
		pm.bottom_radius = 0.26 * q[1]
		pm.height = 0.8 * q[1]
		pm.radial_segments = 6
		pm.rings = 1
		var up := mesh_node(fragment, pm, emissive("crystal", Color(0.3, 0.8, 1.0), 2.2), q[0] + Vector3(0, 0.4 * q[1], 0))
		up.rotation.z = q[2]
		var dn := mesh_node(fragment, pm, up.material_override, q[0] - Vector3(0, 0.2 * q[1], 0))
		dn.rotation.z = PI + q[2]
		dn.scale = Vector3(1, 0.5, 1)
	_light(fragment, Vector3(0, 0.6, 0.6), BLUE, 3.5, 13.0)

# ------------------------------------------------------------------ el derrumbe

const ESC_CP := [
	[Vector3(12.9, 0.1, -73.2), Vector3(0, 0, 1)],
	[Vector3(13.0, 9.7, -38.6), Vector3(0, 0, 1)],
	[Vector3(12.0, 9.7, -2.8), Vector3(0, 0, 1)]]
const EXIT := Vector3(6.0, 12.0, 13.6)

func _build_escape() -> void:
	var n := Node3D.new()
	n.name = "Huida"
	add_child(n)
	var k := _kit(n)
	var x0 := 10.6
	var x1 := 15.4
	var pit := -4.0
	# codo desde la cámara
	k.block(Vector3(8.0, -0.6, -78.6), Vector3(x1, 0, -72.0), "ru_floor")
	k.block(Vector3(8.8, -0.6, -78.6), Vector3(x1 + 0.6, 6.0, -79.2), "ru_dark")
	k.block(Vector3(8.8, -0.6, -72.0), Vector3(x0, 6.0, -72.6), "ru_dark")
	# corredor recto hacia la sala central
	k.block(Vector3(x1, pit - 0.6, -79.2), Vector3(x1 + 0.6, 15.0, -15.0), "ru_dark")
	k.block(Vector3(x0 - 0.6, pit - 0.6, -72.6), Vector3(x0, 15.0, -15.0), "ru_dark")
	k.block(Vector3(8.0, 6.0, -79.2), Vector3(x1 + 0.6, 6.5, -62.0), "ru_dark", false)
	k.block(Vector3(x0 - 0.6, 15.0, -62.0), Vector3(x1 + 0.6, 15.5, -15.0), "ru_dark", false)
	k.block(Vector3(x0 - 0.6, 6.0, -62.0), Vector3(x1 + 0.6, 15.0, -62.5), "ru_dark", false)
	k.block(Vector3(x0, -0.6, -72.0), Vector3(x1, 0, -64.0), "ru_floor")
	k.slab(Vector3(x0, 0, -70.6), Vector3(x1, 0.95, -70.0), "ru_stone")
	k.slab(Vector3(x0, 0, -67.2), Vector3(x1, 0.8, -66.6), "ru_wall")
	k.block(Vector3(x0, pit, -64.0), Vector3(x1, 2.4, -61.0), "ru_wall")
	# foso: aquí cae la primera columna y hace de puente
	k.block(Vector3(x0, pit - 0.6, -61.0), Vector3(x1, pit, -53.0), "sand")
	k.ramp(Vector3(x0 + 0.9, pit, -53.1), Vector3(x0 + 0.9, 2.4, -61.0), 1.6, "ru_floor", 0.4)
	k.block(Vector3(x0, pit, -53.0), Vector3(x1, 2.4, -49.8), "ru_wall")
	k.block(Vector3(x0, pit, -49.8), Vector3(x1, 4.8, -46.8), "ru_wall")
	k.block(Vector3(x0, pit, -46.8), Vector3(x1, 7.2, -44.4), "ru_wall")
	k.stairs(Vector3(13.0, 7.2, -44.4), Vector3(0, 0, 1), 4.8, 2.4, 4.8, "ru_floor")
	k.block(Vector3(x0, 9.0, -39.6), Vector3(x1, 9.6, -14.0), "ru_floor")
	k.slab(Vector3(x0, 9.6, -33.6), Vector3(x1, 10.55, -33.0), "ru_stone")
	k.slab(Vector3(x0, 10.75, -27.2), Vector3(x1, 15.0, -26.4), "ru_red")
	k.slab(Vector3(x0, 9.6, -21.4), Vector3(x1, 10.45, -20.8), "ru_wall")
	for z: float in [-68.0, -57.0, -48.0, -37.0, -25.0]:
		_light(n, Vector3(13.0, 4.6 if z < -60 else (6.2 if z < -50 else 12.6), z), Color(1.0, 0.6, 0.34), 2.4, 13.0)
	# salida alta
	k.block(Vector3(4.6, 11.4, 14.0), Vector3(7.4, 12.0, 19.0), "ru_floor")
	k.block(Vector3(4.0, 11.4, 14.0), Vector3(4.6, 16.0, 19.0), "ru_big")
	k.block(Vector3(7.4, 11.4, 14.0), Vector3(8.0, 16.0, 19.0), "ru_big")
	k.block(Vector3(4.0, 15.4, 14.0), Vector3(8.0, 16.0, 19.0), "ru_big")
	var pm := QuadMesh.new()
	pm.size = Vector2(2.8, 3.4)
	var wq := mesh_node(n, pm, emissive("daylight", Color(1.0, 0.95, 0.82), 2.0), Vector3(6.0, 13.7, 18.6))
	wq.rotation.y = PI
	_light(n, Vector3(6.0, 13.6, 13.0), Color(1.0, 0.94, 0.8), 2.5, 10.0)
	k.commit()
	# columnas que se desploman
	_col1 = mech.column(n, Vector3(13.4, 2.4 - 0.55, -61.6), 9.4, 0.65, Vector3(0, 0, 1), 1.5)
	_col2 = mech.column(n, Vector3(12.0, 9.6 - 0.55, -0.4), 9.2, 0.65, Vector3(0, 0, 1), 1.4)
	# losas que aguantan un segundo
	mech.crumble(n, Vector3(12.0, 9.6, -8.9), Vector3(2.4, 0.5, 2.0), 1.0, 0.0)
	mech.crumble(n, Vector3(12.0, 9.6, -5.6), Vector3(2.4, 0.5, 2.0), 1.0, 0.0)
	# esfera y paño que rompe
	_ball = mech.ball(self, [Vector3(-12, 6.4, -75.5), Vector3(-7.6, 5.7, -75.5), Vector3(-4.6, 1.7, -75.5), Vector3(8.0, 1.7, -75.5), Vector3(13.4, 1.7, -76.9)], 1.7, 8.0)
	_ball.on_reach = [[17.0, func(): _break_wall(), false]]
	for yy in 2:
		for zz in 2:
			_wall_drops.append(mech.drop(self, Vector3(8.4, 1.05 + yy * 2.1, -74.45 - zz * 2.1), Vector3(0.8, 2.1, 2.1), "ru_big~", 0.0, Vector3(5.0 + yy, 2.5 + zz, (zz - 0.5) * 2.0)))
	# techos que caen detrás (no cortan el paso: avisan)
	for q: Array in [[Vector3(11.6, 5.5, -69.0), 0.1], [Vector3(14.6, 5.5, -65.4), 0.3], [Vector3(11.4, 14.4, -51.0), 0.2], [Vector3(14.8, 14.4, -42.0), 0.2], [Vector3(11.5, 14.4, -30.0), 0.2], [Vector3(14.7, 14.4, -23.5), 0.3], [Vector3(4.0, 18.0, -4.0), 0.4], [Vector3(-3.0, 18.0, 3.0), 0.9], [Vector3(2.0, 18.0, 8.0), 1.6]]:
		_roof.append(mech.drop(n, q[0], Vector3(1.3, 0.9, 1.5), "ru_dark~", q[1]))
	_esc = [
		[Vector3(12.6, 0, -74.5), 3.4, func(): _esc_cp(0), false],
		[Vector3(13, 0, -69.0), 2.8, func(): _fall([0, 1]), false],
		[Vector3(13, 2.4, -63.2), 2.6, func(): RuinsMech.trigger(_col1); _boom(0.7), false],
		[Vector3(13, 2.4, -51.6), 2.6, func(): _fall([2]), false],
		[Vector3(13, 9.6, -38.6), 2.8, func(): _esc_cp(1); _fall([3]), false],
		[Vector3(13, 9.6, -28.6), 2.8, func(): _fall([4, 5]), false],
		[Vector3(12, 9.6, -12.6), 3.2, func(): _fall([6, 7, 8]), false],
		[Vector3(12, 9.6, -2.6), 2.4, func(): _esc_cp(2); RuinsMech.trigger(_col2); _boom(0.8), false]]

func _boom(v: float) -> void:
	mech.sound.emit("quake", v, 0.8)

func _fall(ids: Array) -> void:
	for i: int in ids:
		RuinsMech.trigger(_roof[i])
	_boom(0.6)

func _break_wall() -> void:
	for d in _wall_drops:
		RuinsMech.trigger(d)
	mech.dust(global_transform * Vector3(9.5, 1.5, -75.5), Vector3(1.5, 1.5, 2.0))
	_boom(1.0)

func _esc_cp(i: int) -> void:
	if i > esc_i:
		esc_i = i
		escape_checkpoint.emit(i)

## Empieza el derrumbe: el suelo de la sala central se hunde y la esfera abre la única salida
func start_escape() -> void:
	escaping = true
	esc_done = false
	esc_i = -1
	RuinsMech.trigger(_ball)
	_sink_floor()
	_boom(1.0)
	_reset_escape_parts()

func _sink_floor() -> void:
	if _hall_floor == null:
		return
	_hall_floor.queue_free()
	_hall_floor = null
	for m: MeshInstance3D in _channels:
		m.visible = false

## Vuelve a dejar listo el tramo de huida desde el último punto de control
func _reset_escape_parts() -> void:
	RuinsMech.reset(_col1)
	RuinsMech.reset(_col2)
	for r in _roof:
		RuinsMech.reset(r)
	for p in mech.parts:
		if p.kind == "crumble" and float(p.back) == 0.0:
			RuinsMech.reset(p)
	var from: int = [0, 1, 5, 8][esc_i + 1] if esc_i < 2 else 7
	for i in _esc.size():
		_esc[i][3] = i < from
	if esc_i >= 1:
		RuinsMech.trigger(_col1)

func escape_spawn() -> Array:
	if esc_i < 0:
		return [global_transform * Vector3(0, 0.1, -65.5), Vector3.FORWARD]
	return [global_transform * (ESC_CP[esc_i][0] as Vector3), ESC_CP[esc_i][1]]

func on_escape_respawn() -> void:
	_reset_escape_parts()

# ------------------------------------------------------------------ estado

func set_seal(i: int, on: bool) -> void:
	seals[i] = on
	rooms[i].done = on

func count() -> int:
	return seals.count(true)

func refresh() -> void:
	for i in 7:
		var on: bool = seals[i]
		(_channels[i] as MeshInstance3D).material_override = emissive("seal_on", BLUE, 3.0) if on else emissive("seal_off", Color(0.16, 0.2, 0.26), 0.0)
		for m: MeshInstance3D in rooms[i].marks:
			m.material_override = emissive("seal_on", BLUE, 3.0) if on else emissive("seal_off", Color(0.16, 0.2, 0.26), 0.0)
		(rooms[i].beam as Node3D).visible = on and i != 6
	for p in mech.parts:
		if p.get("id", "") == "seven":
			p.hold = count() >= 6

## Sala en la que está un punto (coordenadas del mundo): -1 = sala central u otra parte
func room_of(world_p: Vector3) -> int:
	for i in 7:
		var l := (rooms[i].node as Node3D).to_local(world_p)
		if absf(l.x) < 5.0 and l.z < 0.6 and l.z > (-49.0 if i == 6 else -31.6) and l.y > -7.0 and l.y < 26.0:
			return i
	return -1

func room_spawn(i: int) -> Array:
	var n: Node3D = rooms[i].node
	return [n.global_transform * (rooms[i].spawn as Vector3), n.global_transform.basis * Vector3.FORWARD]

func hall_spawn() -> Array:
	return [global_transform * Vector3(0, 0.15, 6.0), Vector3.FORWARD]

func _physics_process(dt: float) -> void:
	if player == null or not visible:
		return
	_t += dt
	_beam_cd = maxf(_beam_cd - dt, 0.0)
	var pp := player.global_position
	var lp := to_local(pp)
	for i in 7:
		var r: Dictionary = rooms[i]
		(r.piv as Node3D).rotation.y = sin(_t * 0.8 + i) * 0.25
		if not r.done and not escaping:
			var s := (r.node as Node3D).to_local(pp) - (r.seal as Vector3)
			if Vector2(s.x, s.z).length() < 1.35 and absf(s.y) < 1.6:
				set_seal(i, true)
				refresh()
				_beam_cd = 1.2
				seal_touched.emit(i)
	for id: String in relics:
		var q: Dictionary = relics[id]
		if q.taken:
			continue
		(q.node as Node3D).rotation.y = _t * 1.4
		if (q.node as Node3D).global_position.distance_to(pp + Vector3.UP) < 1.4:
			q.taken = true
			(q.node as Node3D).visible = false
			relic_taken.emit(id)
	if fragment.visible:
		fragment.rotation.y = _t * 0.7
		fragment.position.y = 2.5 + sin(_t * 1.6) * 0.08
		if frag_on and fragment.global_position.distance_to(pp + Vector3.UP * 1.2) < 2.0:
			fragment.visible = false
			fragment_taken.emit()
	if escaping and not esc_done:
		for e in _esc:
			if not e[3] and (e[0] as Vector3).distance_to(lp) < float(e[1]):
				e[3] = true
				(e[2] as Callable).call()
		if lp.distance_to(EXIT + Vector3(0, 0, 2.6)) < 2.0:
			esc_done = true
			escaped.emit()

func _process(_dt: float) -> void:
	if player == null or not visible:
		return
	# solo alumbran las luces cercanas (el móvil no puede con todas a la vez)
	var pp := player.global_position
	for l in _lights:
		var o: OmniLight3D = l[0]
		var d := o.global_position.distance_to(pp)
		o.visible = d < 30.0
		o.light_energy = float(l[1]) * (1.0 - smoothstep(20.0, 30.0, d)) * (0.94 + 0.06 * sin(_t * 9.0 + o.position.x))
	for i in 7:
		var n: Node3D = rooms[i].node
		var ctr := n.global_transform * Vector3(0, 0, -11.0)
		n.visible = escaping == false and (ctr.distance_to(pp) < 40.0 or room_of(pp) == i)

## Rayo de vuelta: ¿está el atleta dentro del de su sala?
func in_beam() -> bool:
	if _beam_cd > 0.0 or escaping:
		return false
	for r in rooms:
		var b: Node3D = r.beam
		if b.visible and (r.node as Node3D).visible:
			var d := b.global_position - player.global_position
			if Vector2(d.x, d.z).length() < 0.8 and absf(d.y) < 1.5:
				return true
	return false
