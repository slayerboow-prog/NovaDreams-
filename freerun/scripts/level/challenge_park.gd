class_name ChallengePark
extends Node3D
## PARQUE EXTREMO (modalidad DESAFÍOS): pruebas de obstáculos sobre el mar con elementos que se
## mueven. Cada prueba tiene identidad (nombre, mecánica principal), salida, puntos de control,
## meta, cronómetro, estrellas y récord. Caer al agua = volver al último punto de control.
##
## Elementos:
##   pad      plataforma fija (con pilote hasta el agua)
##   slide    plataforma que se desliza de lado a lado (te lleva encima)
##   lift     plataforma que sube y baja
##   vanish   fila de baldosas que avisan (parpadean en rojo) y desaparecen, una detrás de otra
##   roller   rodillo giratorio que cruza la pasarela: hay que saltarlo o te tira
##   sweeper  aspa que barre la plataforma alrededor de un poste: saltarla o esperar a que pase
##   pendulum bola que cruza la pasarela de lado a lado: pasar cuando se aleja
## Todo se mueve con el reloj del parque (determinista) y la física del personaje es la de siempre:
## las plataformas móviles son AnimatableBody3D (move_and_slide arrastra al atleta) y los golpes
## usan la caída que ya existía (PlayerController.knock).

const ORIGIN := Vector3(226.0, 0.0, 190.0)   # salida; se avanza hacia -z (mar abierto del este)
const TOP := 1.2                              # altura de las plataformas sobre el nivel 0
const SEA_Y := -0.5
const FALL_Y := 0.0                           # por debajo = al agua

## Las pruebas. par = [3 estrellas (y sin caídas), 2 estrellas] en segundos.
const LIST := [
	{"id": "deriva", "title": "ISLAS A LA\nDERIVA", "color": "27c8ff", "tag": "PLATAFORMAS MÓVILES", "diff": 1, "par": [30.0, 45.0],
		"desc": "Plataformas que van y vienen, un ascensor y baldosas que se hunden. Lee el ritmo y salta en el momento justo.",
		"segs": [["pad", 6.0], ["slide", 3.2, 1.7, 1.5, 4.0, 0.0], ["pad", 2.6, 1.7], ["slide", 3.2, 1.7, 1.5, 4.0, 0.3], ["pad", 4.0, 1.7, "cp"],
			["lift", 3.2, 1.7, 0.7, 5.0, 0.0], ["pad", 3.6, 1.7], ["vanish", 4, 2.4, 1.6, 3.6], ["pad", 6.0, 1.7, "finish"]]},
	{"id": "molinos", "title": "LOS\nMOLINOS", "color": "ffd21f", "tag": "OBSTÁCULOS GIRATORIOS", "diff": 2, "par": [28.0, 42.0],
		"desc": "Rodillos que cruzan la pasarela y aspas que barren las plataformas. Salta en el momento exacto o al agua.",
		"segs": [["pad", 6.0], ["roll", 14.0, [-4.0, -8.0, -11.5], 3.0], ["pad", 4.0, 1.7, "cp"],
			["sweep", 9.0, 1.7, 1.1], ["pad", 3.6, 1.7], ["sweep", 9.0, 1.7, -1.4], ["pad", 6.0, 1.7, "finish"]]},
	{"id": "desafiador", "title": "EL\nDESAFIADOR", "color": "ff3c6e", "tag": "PRUEBA COMBINADA", "diff": 3, "par": [50.0, 75.0],
		"desc": "Péndulos, plataformas a la deriva, baldosas que caen y rodillos: todas las mecánicas en una sola prueba.",
		"segs": [["pad", 6.0], ["pend", 13.0, [-5.0, -9.5], 3.2], ["slide", 3.2, 1.7, 1.5, 4.4, 0.25], ["pad", 4.0, 1.7, "cp"],
			["vanish", 5, 2.4, 1.5, 3.2], ["pad", 3.6, 1.7], ["roll", 10.0, [-3.5, -7.0], 3.0], ["pad", 4.0, 1.7, "cp"],
			["lift", 3.2, 1.7, 0.8, 4.4, 0.3], ["sweep", 9.0, 1.7, 1.6], ["pad", 6.0, 1.7, "finish"]]},
]

static var current: ChallengePark

var game: Node
var def: Dictionary = {}
var clock := 0.0               # reloj de los mecanismos (avanza siempre)
var time := 0.0                # cronómetro de la prueba
var running := false
var done := false
var falls := 0
var last_cp := 0               # índice en `cps`
var plats: Array = []          # {kind, body, shape, mesh, c, size, amp, T, ph}
var hazards: Array = []        # {kind, node, ...}
var cps: Array = []            # puntos de control: {pos (local, encima), plat}
var finish_plat := -1
var route: Array = []          # guion para el bot de pruebas: {a, z, to/hz}
var result: Dictionary = {}
var hits: Array = []           # [reloj, obstáculo, posición local] (para depurar y estadísticas)
var _mats := {}

static func by_id(id: String) -> Dictionary:
	for d in LIST:
		if String(d.id) == id:
			return d
	return {}

static func fmt(t: float) -> String:
	return "%02d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

## Construye la prueba, lleva al atleta a la salida y lanza la cuenta atrás.
static func start(g: Node, id: String) -> ChallengePark:
	var d := by_id(id)
	if d.is_empty():
		return null
	clear(g)
	ProcCourseHost.clear(g)
	if g.has_method("start_mode"):
		g.ui.mode_selected.emit("freerun")
	var p := ChallengePark.new()
	p.name = "ChallengePark"
	p.game = g
	p.def = d
	g.add_child(p)
	p._build()
	current = p
	p.restart()
	return p

static func clear(g: Node) -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
		if current.get_parent():
			current.get_parent().remove_child(current)
	current = null

func restart() -> void:
	time = 0.0
	falls = 0
	last_cp = 0
	done = false
	running = false
	result = {}
	_place_at(0)
	if game.has_method("start_countdown"):
		game.start_countdown()
		var cd = game.ui.get("countdown")
		if cd != null and not cd.go.is_connected(_on_go):
			cd.go.connect(_on_go, CONNECT_ONE_SHOT)
	else:
		running = true
	game.ui.popup("%s · %s" % [String(def.title).replace("\n", " "), String(def.tag)], Color(def.color))

func _on_go() -> void:
	if current == self:
		running = true

func world(l: Vector3) -> Vector3:
	return ORIGIN + l

func local(w: Vector3) -> Vector3:
	return w - ORIGIN

# ------------------------------------------------------------------ construcción

func _mat(c: Color, rough := 0.45, emit := 0.0) -> StandardMaterial3D:
	var k := "%s_%.2f_%.2f" % [c.to_html(), rough, emit]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = emit
		_mats[k] = m
	return _mats[k]

func _mesh(parent: Node3D, m: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

func _cyl_mesh(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	return c

## Plataforma: tapa de color (top en c.y), costado oscuro, franja de borde y pilote/pontón.
func _platform(kind: String, c: Vector3, size: Vector3, col: Color, extra := {}) -> int:
	var body: CollisionObject3D
	if kind == "pad":
		body = StaticBody3D.new()
	else:
		var ab := AnimatableBody3D.new()
		ab.sync_to_physics = true
		body = ab
	body.position = world(c) + Vector3.DOWN * size.y * 0.5
	add_child(body)
	var sh := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	sh.shape = bs
	body.add_child(sh)
	var vis := Node3D.new()
	body.add_child(vis)
	_mesh(vis, _box_mesh(size - Vector3(0.04, 0.0, 0.04)), Vector3.ZERO, _mat(Color(0.16, 0.17, 0.22), 0.7))
	_mesh(vis, _box_mesh(Vector3(size.x, 0.08, size.z)), Vector3(0, size.y * 0.5 - 0.02, 0), _mat(col, 0.5))
	for sx in [-1, 1]:      # franjas de borde blancas en los cantos de salto
		_mesh(vis, _box_mesh(Vector3(size.x, 0.085, 0.16)), Vector3(0, size.y * 0.5 - 0.015, sx * (size.z * 0.5 - 0.08)), _mat(Color(0.97, 0.97, 0.95), 0.4))
	if kind == "pad":
		var ph := c.y - size.y - SEA_Y + 0.3
		_mesh(vis, _cyl_mesh(0.28, ph), Vector3(0, -size.y * 0.5 - ph * 0.5, 0), _mat(Color(0.3, 0.32, 0.36), 0.8))
	else:
		_mesh(vis, _box_mesh(Vector3(size.x * 0.7, 0.35, size.z * 0.7)), Vector3(0, -size.y * 0.5 - 0.17, 0), _mat(Color(0.95, 0.45, 0.1), 0.5))
	var e := {"kind": kind, "body": body, "shape": sh, "vis": vis, "c": c, "size": size, "col": col, "amp": 0.0, "T": 1.0, "ph": 0.0}
	e.merge(extra, true)
	plats.append(e)
	return plats.size() - 1

func _flag(c: Vector3, col: Color, text: String) -> void:
	_mesh(self, _cyl_mesh(0.06, 3.0), world(c + Vector3(1.9, 1.5, 0)), _mat(Color(0.9, 0.9, 0.9), 0.4))
	_mesh(self, _box_mesh(Vector3(1.1, 0.7, 0.04)), world(c + Vector3(1.35, 2.6, 0)), _mat(col, 0.4, 0.6))
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 64
	lb.pixel_size = 0.01
	lb.outline_size = 12
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.position = world(c + Vector3(0, 3.4, 0))
	add_child(lb)

func _arch(c: Vector3, w: float, col: Color, text: String) -> void:
	for sx in [-1, 1]:
		_mesh(self, _box_mesh(Vector3(0.35, 3.6, 0.35)), world(c + Vector3(sx * (w * 0.5 + 0.2), 1.8, 0)), _mat(Color(0.1, 0.1, 0.14), 0.6))
	_mesh(self, _box_mesh(Vector3(w + 0.8, 0.7, 0.4)), world(c + Vector3(0, 3.85, 0)), _mat(col, 0.4, 0.8))
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 96
	lb.pixel_size = 0.008
	lb.outline_size = 16
	lb.position = world(c + Vector3(0, 3.85, 0.22))
	lb.rotation.y = 0.0
	add_child(lb)

func _build() -> void:
	var z := 0.0               # borde delantero de la última plataforma (local, hacia -z)
	var col := Color(def.color)
	var palette := [Color("27c8ff"), Color("ffd21f"), Color("ff3c6e"), Color("3ef08a"), Color("d43cff")]
	var pi := 0
	var first := true
	for s: Array in def.segs:
		var kind := String(s[0])
		match kind:
			"pad":
				var l := float(s[1])
				var gap := 0.0 if first else float(s[2])
				var tag := String(s[3]) if s.size() > 3 else ""
				var zc := z - gap - l * 0.5
				var c := Vector3(0, TOP, zc + (l * 0.5 - 1.5 if first else 0.0))
				var size := Vector3(4.0 if tag != "" or first else 3.2, 0.5, l)
				if first:
					c = Vector3(0, TOP, -l * 0.5 + 2.0)       # la salida empieza 2 m detrás
				var k := _platform("pad", c, size, Color(0.96, 0.96, 0.94) if tag == "" and not first else col)
				if not first:
					route.append({"a": "jump", "z": z, "to": k})
				if first:
					cps.append({"pos": Vector3(0, TOP, c.z + l * 0.5 - 1.2), "plat": k})
					_arch(Vector3(0, TOP, c.z - l * 0.5 + 0.8), size.x, col, "SALIDA")
					first = false
				elif tag == "cp":
					cps.append({"pos": Vector3(0, TOP, c.z + l * 0.5 - 0.6), "plat": k})
					_flag(c, Color("3ef08a"), "PUNTO DE CONTROL")
				elif tag == "finish":
					finish_plat = k
					_arch(Vector3(0, TOP, c.z - l * 0.5 + 1.5), size.x, col, "META")
				z = c.z - l * 0.5
			"slide", "lift":
				var l := float(s[1])
				var gap := float(s[2])
				var c := Vector3(0, TOP, z - gap - l * 0.5)
				var k := _platform(kind, c, Vector3(3.2, 0.45, l), palette[pi % palette.size()],
					{"amp": float(s[3]), "T": float(s[4]), "ph": float(s[5])})
				pi += 1
				route.append({"a": "jump", "z": z, "to": k})
				z = c.z - l * 0.5
			"vanish":
				var n := int(s[1])
				var l := float(s[2])
				var gap := float(s[3])
				var T := float(s[4])
				for i in n:
					var c := Vector3(0, TOP, z - gap - l * 0.5)
					var k := _platform("vanish", c, Vector3(2.8, 0.4, l), Color("ff9d3c"), {"T": T, "ph": -i * 0.95 / T})
					route.append({"a": "jump", "z": z, "to": k})
					z = c.z - l * 0.5
			"roll", "pend":
				# Pasarela larga con rodillos (saltarlos) o péndulos (pasar cuando se alejan)
				var l := float(s[1])
				var c := Vector3(0, TOP, z - 1.7 - l * 0.5)
				var k := _platform("pad", c, Vector3(3.2, 0.5, l), Color(0.96, 0.96, 0.94))
				route.append({"a": "jump", "z": z, "to": k})
				var z0 := c.z + l * 0.5
				for off in s[2]:
					var hz := z0 + float(off)
					if kind == "roll":
						_roller(hz, 3.2, float(s[3]))
						route.append({"a": "hop", "z": hz + 1.6, "hz": hazards.size() - 1})
					else:
						_pendulum(hz, float(s[3]), hazards.size() * 0.37)
						route.append({"a": "pass", "z": hz + 2.2, "z_end": hz - 1.2, "hz": hazards.size() - 1})
				z = c.z - l * 0.5
			"sweep":
				# Plataforma ancha con un poste a un lado y un aspa que barre el paso
				var l := float(s[1])
				var c := Vector3(0, TOP, z - float(s[2]) - l * 0.5)
				var k := _platform("pad", c, Vector3(5.0, 0.5, l), Color("d43cff"))
				route.append({"a": "jump", "z": z, "to": k})
				# Aspa de 2,8 m desde un poste a 1,9 m del carril: barre el paso en ±2,1 m alrededor
				# del centro y deja libres la zona de recepción y la de salida (se espera fuera).
				_sweeper(Vector3(-1.9, TOP, c.z), 2.8, float(s[3]))
				route.append({"a": "pass", "z": c.z + l * 0.5 - 0.9, "z_end": c.z - 2.7, "hz": hazards.size() - 1})
				z = c.z - l * 0.5
	# Cartel del parque sobre la salida
	var lb := Label3D.new()
	lb.text = "PARQUE EXTREMO"
	lb.font_size = 96
	lb.pixel_size = 0.007
	lb.outline_size = 18
	lb.modulate = Color("ffd21f")
	lb.position = world(Vector3(0, TOP + 4.75, float(plats[0].c.z) - float(plats[0].size.z) * 0.5 + 0.8))
	add_child(lb)
	_tick_mechanics()

func _roller(z: float, w: float, spin: float) -> void:
	var r := 0.18
	var n := Node3D.new()
	n.position = world(Vector3(0, TOP + r + 0.04, z))
	add_child(n)
	var m := _mesh(n, _cyl_mesh(r, w), Vector3.ZERO, _mat(Color("ff3c6e"), 0.5), Vector3(0, 0, PI * 0.5))
	for i in 3:      # bandas para que se vea girar
		_mesh(m, _cyl_mesh(r + 0.015, 0.18), Vector3(0, -w * 0.3 + i * w * 0.3, 0), _mat(Color("ffd21f"), 0.4))
	for sx in [-1, 1]:
		_mesh(self, _box_mesh(Vector3(0.25, 0.9, 0.5)), world(Vector3(sx * (w * 0.5 + 0.15), TOP + 0.2, z)), _mat(Color(0.12, 0.12, 0.16), 0.6))
	hazards.append({"kind": "roller", "node": n, "z": z, "r": r, "w": w, "spin": spin})

func _sweeper(c: Vector3, L: float, w: float) -> void:
	var n := Node3D.new()
	n.position = world(c)
	add_child(n)
	_mesh(self, _cyl_mesh(0.3, 1.4), world(c + Vector3(0, 0.7, 0)), _mat(Color(0.12, 0.12, 0.16), 0.6))
	var arm := _mesh(n, _box_mesh(Vector3(L, 0.22, 0.26)), Vector3(L * 0.5, 0.36, 0), _mat(Color("ffd21f"), 0.4, 0.3))
	_mesh(arm, _box_mesh(Vector3(0.3, 0.3, 0.34)), Vector3(L * 0.5, 0, 0), _mat(Color("ff3c6e"), 0.4))
	hazards.append({"kind": "sweeper", "node": n, "c": c, "L": L, "w": w, "ph": 0.0})

func _pendulum(z: float, T: float, ph: float) -> void:
	var piv := Vector3(0, TOP + 5.2, z)
	for sx in [-1, 1]:
		_mesh(self, _box_mesh(Vector3(0.25, 5.4, 0.25)), world(Vector3(sx * 2.6, TOP + 2.7, z)), _mat(Color(0.12, 0.12, 0.16), 0.6))
	_mesh(self, _box_mesh(Vector3(5.5, 0.3, 0.3)), world(piv + Vector3(0, 0.15, 0)), _mat(Color(0.12, 0.12, 0.16), 0.6))
	var n := Node3D.new()
	n.position = world(piv)
	add_child(n)
	_mesh(n, _cyl_mesh(0.04, 4.2), Vector3(0, -2.1, 0), _mat(Color(0.8, 0.8, 0.8), 0.3))
	var sp := SphereMesh.new()
	sp.radius = 0.55
	sp.height = 1.1
	_mesh(n, sp, Vector3(0, -4.4, 0), _mat(Color("d43cff"), 0.35, 0.2))
	hazards.append({"kind": "pendulum", "node": n, "piv": piv, "len": 4.4, "rad": 0.55, "T": T, "ph": ph, "amp": 1.0})

# ------------------------------------------------------------------ mecanismos (reloj del parque)

## Centro (encima) de una plataforma en el instante t
func plat_pos(i: int, t: float) -> Vector3:
	var e: Dictionary = plats[i]
	var c: Vector3 = e.c
	var s := sin(TAU * (t / float(e.T) + float(e.ph)))
	match String(e.kind):
		"slide":
			return c + Vector3(float(e.amp) * s, 0, 0)
		"lift":
			return c + Vector3(0, float(e.amp) * (s + 1.0), 0)
	return c

## Baldosa: 0 firme · 1 aviso (parpadea) · 2 hundida (sin suelo)
func vanish_state(i: int, t: float) -> int:
	var e: Dictionary = plats[i]
	var f := fposmod(t / float(e.T) + float(e.ph), 1.0)
	return 0 if f < 0.55 else (1 if f < 0.72 else 2)

func solid(i: int, t: float) -> bool:
	return String(plats[i].kind) != "vanish" or vanish_state(i, t) < 2

func _tick_mechanics() -> void:
	for i in plats.size():
		var e: Dictionary = plats[i]
		match String(e.kind):
			"slide", "lift":
				var b: AnimatableBody3D = e.body
				b.global_position = world(plat_pos(i, clock)) + Vector3.DOWN * float(e.size.y) * 0.5
			"vanish":
				var st := vanish_state(i, clock)
				var sh: CollisionShape3D = e.shape
				if sh.disabled != (st == 2):
					sh.set_deferred("disabled", st == 2)
				var v: Node3D = e.vis
				v.visible = st == 0 or (st == 1 and int(clock * 9.0) % 2 == 0)
	for h in hazards:
		var n: Node3D = h.node
		match String(h.kind):
			"roller":
				n.rotation.x = -clock * float(h.spin) * 3.0
			"sweeper":
				n.rotation.y = sweep_angle(h, clock)
			"pendulum":
				n.rotation.z = pend_angle(h, clock)

func sweep_angle(h: Dictionary, t: float) -> float:
	return float(h.w) * t + float(h.ph)

func pend_angle(h: Dictionary, t: float) -> float:
	return float(h.amp) * sin(TAU * t / float(h.T) + float(h.ph))

## ¿Golpea el obstáculo `h` a un atleta con los pies en `p` (local) en el instante t?
## Devuelve el empujón (local) o Vector3.ZERO. margin agranda el obstáculo (previsiones con margen).
func hazard_hit(h: Dictionary, p: Vector3, t: float, margin := 0.0) -> Vector3:
	match String(h.kind):
		"roller":
			var r := float(h.r)
			if absf(p.x) < float(h.w) * 0.5 and absf(p.z - float(h.z)) < r + 0.18 + margin and p.y < TOP + 2.0 * r - 0.04 and p.y > TOP - 0.6:
				return Vector3(0, 3.0, 6.5)       # te devuelve hacia atrás, fuera del rodillo
		"sweeper":
			var c: Vector3 = h.c
			var a := sweep_angle(h, t)
			var dir := Vector3(cos(a), 0, -sin(a))
			var rel := Vector3(p.x - c.x, 0, p.z - c.z)
			var along := clampf(rel.dot(dir), 0.0, float(h.L))
			var d := (rel - dir * along).length()
			if d < 0.36 + margin and p.y < TOP + 0.5 and p.y > TOP - 0.6:
				var tang := Vector3(-dir.z, 0, dir.x) * signf(float(h.w))
				return tang * -5.5 + Vector3(0, 3.0, 0)
		"pendulum":
			var a := pend_angle(h, t)
			var bob: Vector3 = h.piv + Vector3(sin(a), -cos(a), 0) * float(h.len)
			if (p + Vector3.UP * 0.9).distance_to(bob) < float(h.rad) + 0.38 + margin:
				var vx := cos(TAU * t / float(h.T) + float(h.ph))
				return Vector3(signf(vx) * 7.0 if vx != 0.0 else 7.0, 3.0, 0)
	return Vector3.ZERO

# ------------------------------------------------------------------ reglas

func _physics_process(dt: float) -> void:
	clock += dt
	_tick_mechanics()
	if game == null or game.player == null:
		return
	if game.in_menu:
		running = false
		return
	var pl: PlayerController = game.player
	var lp := local(pl.global_position)
	if running and not done:
		time += dt
	if done:
		return
	# Golpes de los obstáculos
	if pl.state != PlayerController.State.CRASH:
		for h in hazards:
			var push := hazard_hit(h, lp, clock)
			if push != Vector3.ZERO:
				hits.append([snappedf(clock, 0.01), hazards.find(h), lp.snapped(Vector3.ONE * 0.01), pl.state])
				pl.knock(push)
				game.ui.popup("¡GOLPE!", Color("ff3c6e"))
				break
	# Al agua (o más abajo): último punto de control
	if lp.y < FALL_Y or pl.state == PlayerController.State.SWIM:
		falls += 1
		_place_at(last_cp)
		game.ui.popup("¡AL AGUA!  Caídas: %d" % falls, Color("27c8ff"))
		return
	if not pl.is_on_floor():
		return
	for i in range(last_cp + 1, cps.size()):
		if _on_plat(int(cps[i].plat), lp):
			last_cp = i
			game.ui.popup("PUNTO DE CONTROL  ·  %s" % fmt(time), Color("3ef08a"))
	if finish_plat >= 0 and _on_plat(finish_plat, lp) and running:
		_finish()

func _on_plat(i: int, lp: Vector3) -> bool:
	var e: Dictionary = plats[i]
	var c := plat_pos(i, clock)
	var s: Vector3 = e.size
	return absf(lp.x - c.x) < s.x * 0.5 + 0.1 and absf(lp.z - c.z) < s.z * 0.5 + 0.1 and absf(lp.y - c.y) < 0.4

func _place_at(i: int) -> void:
	var p: Vector3 = cps[i].pos
	game.place_player_at(world(p) + Vector3.UP * 0.05, Vector3(0, 0, -1))

func stars_for(t: float, f: int) -> int:
	var par: Array = def.par
	return 1 + (1 if t <= float(par[1]) else 0) + (1 if t <= float(par[0]) and f == 0 else 0)

func _finish() -> void:
	done = true
	running = false
	var id := String(def.id)
	var st := stars_for(time, falls)
	var rec := SaveData.submit_record("park_" + id, time, false)
	var best_st := int(SaveData.get_record("park_stars_" + id, 0))
	if st > best_st:
		SaveData.records["park_stars_" + id] = st
	var coins := 40 + 30 * st
	SaveData.add_coins(coins)
	SaveData.save()
	var rpg = game.get("rpg")
	if rpg != null and rpg.has_method("add_xp"):
		rpg.add_xp(60 * int(def.diff) + 40 * st, "desafío")
	result = {"id": id, "time": time, "falls": falls, "stars": st, "record": rec, "coins": coins}
	game.ui.result_panel.show_result("level", {"name": String(def.title).replace("\n", " "), "points": 0, "coins": coins,
		"stars": st, "record": rec, "time_txt": fmt(time)})

static func stars_of(id: String) -> int:
	return int(SaveData.get_record("park_stars_" + id, 0))
