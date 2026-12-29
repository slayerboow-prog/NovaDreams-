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
##   rings    anillas colgadas sobre el agua: agarre, balanceo y lache de una a otra (son barras
##            finas: usan el balanceo de barras del personaje tal cual)
##   beam     viga de equilibrio de 30 cm (postura de equilibrio de superficies estrechas)
##   wall     muro de velocidad: carrera, trepada (wall climb + subida) y bajada a la plataforma
## Todo se mueve con el reloj del parque (determinista) y la física del personaje es la de siempre:
## las plataformas móviles son AnimatableBody3D (move_and_slide arrastra al atleta) y los golpes
## usan la caída que ya existía (PlayerController.knock).

const ORIGIN := Vector3(226.0, 0.0, 190.0)   # salida; se avanza hacia -z (mar abierto del este)
const TOP := 1.2                              # altura de las plataformas sobre el nivel 0
const SEA_Y := -0.5
## Los mecanismos van al ritmo del atleta: el sprint es de 6,4 m/s (antes 8) y sale desde parado con más calma.
const RITMO := 0.78
const FALL_Y := 0.0                           # por debajo = al agua

## Las pruebas. par = [3 estrellas (y sin caídas), 2 estrellas] en segundos.
const LIST := [
	{"id": "deriva", "title": "ISLAS A LA\nDERIVA", "color": "27c8ff", "tag": "PLATAFORMAS MÓVILES", "diff": 1, "par": [30.0, 45.0],
		"desc": "Plataformas que van y vienen, un ascensor y baldosas que se hunden. Lee el ritmo y salta en el momento justo.",
		"segs": [["pad", 6.0], ["slide", 3.2, 1.7, 1.5, 4.0, 0.0], ["pad", 2.6, 1.7], ["slide", 3.2, 1.7, 1.5, 4.0, 0.3], ["pad", 4.0, 1.7, "cp"],
			["lift", 3.2, 1.7, 0.7, 5.0, 0.0], ["pad", 3.6, 1.7], ["vanish", 4, 2.4, 1.6, 3.6], ["pad", 6.0, 1.7, "finish"]]},
	{"id": "molinos", "title": "LOS\nMOLINOS", "color": "ffd21f", "tag": "OBSTÁCULOS GIRATORIOS", "diff": 2, "par": [38.0, 56.0],
		"desc": "Rodillos que cruzan la pasarela, aspas que barren las plataformas, una viga y una plataforma móvil. Salta en el momento exacto o al agua.",
		"segs": [["pad", 6.0], ["roll", 15.5, [-4.0, -8.8, -13.0], 3.0], ["pad", 4.0, 1.7, "cp"],
			["sweep", 9.0, 1.7, 1.1], ["pad", 3.6, 1.7], ["beam", 5.0], ["pad", 3.6, 0.0], ["sweep", 9.0, 1.7, -1.4],
			["pad", 4.0, 1.7, "cp"], ["slide", 3.2, 1.7, 1.4, 4.2, 0.0], ["pad", 6.0, 1.7, "finish"]]},
	{"id": "desafiador", "title": "EL\nDESAFIADOR", "color": "ff3c6e", "tag": "PRUEBA COMBINADA", "diff": 3, "par": [50.0, 75.0],
		"desc": "Péndulos, plataformas a la deriva, baldosas que caen y rodillos: todas las mecánicas en una sola prueba.",
		"segs": [["pad", 6.0], ["pend", 13.0, [-5.0, -9.5], 3.2], ["slide", 3.2, 1.7, 1.5, 4.4, 0.25], ["pad", 4.0, 1.7, "cp"],
			["vanish", 5, 2.4, 1.5, 3.2], ["pad", 3.6, 1.7], ["roll", 11.5, [-3.5, -8.0], 3.0], ["pad", 4.0, 1.7, "cp"],
			["lift", 3.2, 1.7, 0.8, 4.4, 0.3], ["sweep", 9.0, 1.7, 1.6], ["pad", 6.0, 1.7, "finish"]]},
	{"id": "selva", "title": "SELVA DE\nANILLAS", "color": "3ef08a", "tag": "BALANCEO Y EQUILIBRIO", "diff": 2, "par": [40.0, 60.0],
		"desc": "Cuélgate, balancéate y suéltate de anilla en anilla sobre el agua; en medio, una viga de 30 cm.",
		"segs": [["pad", 6.0], ["rings", 4, 2.4], ["pad", 4.0, 1.0, "cp"], ["beam", 7.0], ["pad", 3.6, 0.0],
			["rings", 3, 2.4], ["pad", 6.0, 1.0, "finish"]]},
	{"id": "muralla", "title": "LA\nMURALLA", "color": "ff9d3c", "tag": "MUROS Y VIGAS", "diff": 3, "par": [45.0, 70.0],
		"desc": "Muros de velocidad que hay que subir corriendo y vigas estrechas entre ellos. Fuerza, técnica y equilibrio.",
		"segs": [["pad", 9.0], ["wall", 2.4, 3.0], ["pad", 4.0, 1.2, "cp"], ["beam", 6.0], ["pad", 7.0, 0.0],
			["wall", 2.7, 3.0], ["pad", 4.0, 1.2], ["slide", 3.2, 1.7, 1.4, 4.2, 0.0], ["pad", 6.0, 1.7, "finish"]]},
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
var kit: WorldKit              # escenografía y piezas fijas (mallas fusionadas con textura)
var far: WorldKit              # paisaje lejano
var marks: Array = []          # pórticos: {kind, z, w, text}
var spinners: Array = []       # [nodo, eje, vueltas/s, fase] decorados que giran (molinos)
var clocks: Array = []         # Label3D de cronómetros de la instalación (pórticos, pantallas)
const SIGN_NAMES := {"slide": "PLATAFORMA\nMÓVIL", "lift": "ASCENSOR", "vanish": "BALDOSAS", "roll": "RODILLOS",
	"pend": "PÉNDULOS", "sweep": "ASPAS", "beam": "VIGA", "wall": "MURO", "rings": "ANILLAS"}
var _lmats := {}
var _fx_fall: CPUParticles3D
var _fx_finish: CPUParticles3D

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
	# Móvil: las piezas sueltas de cada plataforma, aspa o mecanismo se juntan por material
	# (misma geometría y materiales; las partes que se mueven siguen moviéndose)
	MeshMerge.merge_tree(p, p.moving_nodes())
	current = p
	ZoneAtmosphere.override = ParkVenue.theme_of(id).atmo
	CameraRig.far_dist = 1700.0
	p.restart()
	return p

## Nodos que se mueven, giran o se ocultan durante la prueba (no se fusionan con su padre).
func moving_nodes() -> Array:
	var out: Array = []
	for e in plats:
		out.append(e.body)
		out.append(e.vis)
	for sp in spinners:
		out.append(sp[0])
	for h in hazards:
		out.append(h.node)
	return out

static func clear(g: Node) -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
		if current.get_parent():
			current.get_parent().remove_child(current)
		CameraRig.far_dist = 400.0
	ZoneAtmosphere.override = {}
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

## Material del mundo con la textura pegada a la pieza (para lo que se mueve o gira)
func _lmat(name: String) -> ShaderMaterial:
	if not _lmats.has(name):
		var m: ShaderMaterial = WorldKit.make_material(name).duplicate()
		m.set_shader_parameter("local_space", 1.0)
		_lmats[name] = m
	return _lmats[name]

func add_mesh(parent: Node3D, m: Mesh, pos: Vector3, mat_name: String, rot := Vector3.ZERO) -> MeshInstance3D:
	return _mesh(parent, m, pos, _lmat(mat_name), rot)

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
	if kind != "pad":
		_moving_visual(kind, vis, c, size, extra)
	var e := {"kind": kind, "body": body, "shape": sh, "vis": vis, "c": c, "size": size, "col": col, "amp": 0.0, "T": 1.0, "ph": 0.0}
	e.merge(extra, true)
	plats.append(e)
	return plats.size() - 1

## Aspecto de las plataformas que se mueven (la textura va pegada a la pieza)
func _moving_visual(kind: String, vis: Node3D, c: Vector3, size: Vector3, extra: Dictionary) -> void:
	var hy := size.y * 0.5
	var T := ParkVenue.theme_of(String(def.id))
	var top: String = T.key if kind == "slide" else ("sport_orange" if kind == "lift" else "grating")
	add_mesh(vis, _box_mesh(Vector3(size.x, 0.16, size.z)), Vector3(0, hy - 0.08, 0), top)
	add_mesh(vis, _box_mesh(Vector3(size.x - 0.08, size.y - 0.16, size.z - 0.08)), Vector3(0, -0.08, 0), String(T.frame))
	for sz: float in [-1.0, 1.0]:
		add_mesh(vis, _box_mesh(Vector3(size.x - 0.08, 0.012, 0.16)), Vector3(0, hy + 0.004, sz * (size.z * 0.5 - 0.1)), String(T.edge))
	var V := ParkVenue
	var bot := c.y - size.y
	match kind:
		"slide":
			# carro sobre dos raíles fijos que cruzan el campo, con topes en los extremos
			var reach := float(extra.get("amp", 1.5)) + size.x * 0.5 + 0.7
			for sz: float in [-1.0, 1.0]:
				var zr := c.z + sz * (size.z * 0.5 - 0.45)
				add_mesh(vis, _box_mesh(Vector3(size.x * 0.8, 0.24, 0.34)), Vector3(0, -hy - 0.12, sz * (size.z * 0.5 - 0.45)), "steel")
				for sx: float in [-1.0, 1.0]:
					add_mesh(vis, _cyl_mesh(0.13, 0.12), Vector3(sx * size.x * 0.3, -hy - 0.3, sz * (size.z * 0.5 - 0.45)), "metal_y", Vector3(PI * 0.5, 0, 0))
				V._bx(-reach, reach, bot - 0.6, bot - 0.42, zr - 0.09, zr + 0.09, "steel")
				V._bx(-reach, reach, bot - 0.44, bot - 0.4, zr - 0.13, zr + 0.13, "steel")
				for sx: float in [-1.0, 1.0]:
					V._pier(sx * (reach + 0.1), zr, bot - 0.6, 0.3)
					V._bx(sx * reach - 0.2, sx * reach + 0.2, bot - 0.4, bot - 0.05, zr - 0.2, zr + 0.2, "hazard", false, 0.03)
					V._k.cyl(world(Vector3(sx * (reach - 0.25), bot - 0.22, zr)), 0.1, 0.12, "rubber", false, Basis(Vector3.BACK, PI * 0.5), 10)
		"lift":
			# ascensor hidráulico: vástago bajo la plataforma, camisa fija y cuatro guías
			add_mesh(vis, _cyl_mesh(0.16, 2.4), Vector3(0, -hy - 1.2, 0), "metal")
			V._k.cyl(world(Vector3(c.x, (SEA_Y - 1.0 + bot - 0.25) * 0.5, c.z)), 0.32, bot - 0.25 - SEA_Y + 1.0, "metal_y", false, Basis(), 14)
			V._k.cyl(world(Vector3(c.x, bot - 0.22, c.z)), 0.4, 0.1, "graphite", false, Basis(), 14)
			V._k.cyl(world(Vector3(c.x, bot - 0.45, c.z)), 0.34, 0.2, "hazard", false, Basis(), 14)
			V._k.tube([world(Vector3(c.x + 0.3, bot - 0.6, c.z)), world(Vector3(c.x + 0.7, bot - 0.9, c.z + 0.2)), world(Vector3(c.x + 1.0, SEA_Y + 0.3, c.z + 0.5))], [0.04, 0.04, 0.04], "rubber", 6)
			var amp := float(extra.get("amp", 0.7))
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var gx := c.x + sx * (size.x * 0.5 + 0.18)
					var gz := c.z + sz * (size.z * 0.5 - 0.3)
					V._bx(gx - 0.07, gx + 0.07, SEA_Y - 1.0, c.y + amp * 2.0 + 0.4, gz - 0.07, gz + 0.07, "steel")
					add_mesh(vis, _box_mesh(Vector3(0.22, 0.3, 0.26)), Vector3(sx * (size.x * 0.5 + 0.06), -0.1, sz * (size.z * 0.5 - 0.3)), "metal_y")
				V._bx(c.x + sx * (size.x * 0.5 + 0.18) - 0.09, c.x + sx * (size.x * 0.5 + 0.18) + 0.09, c.y + amp * 2.0 + 0.4, c.y + amp * 2.0 + 0.55, c.z - size.z * 0.5 + 0.2, c.z + size.z * 0.5 - 0.2, "steel")
		"vanish":
			# baldosa trampilla: borde LED y marco fijo debajo (queda a la vista cuando se hunde)
			for sz: float in [-1.0, 1.0]:
				add_mesh(vis, _box_mesh(Vector3(size.x, 0.05, 0.05)), Vector3(0, hy - 0.02, sz * (size.z * 0.5 - 0.02)), "sport_orange")
			for sx: float in [-1.0, 1.0]:
				add_mesh(vis, _box_mesh(Vector3(0.05, 0.05, size.z)), Vector3(sx * (size.x * 0.5 - 0.02), hy - 0.02, 0), "sport_orange")
				V._bx(c.x + sx * (size.x * 0.5 + 0.02) - 0.08, c.x + sx * (size.x * 0.5 + 0.02) + 0.08, bot - 0.35, bot - 0.15, c.z - size.z * 0.5, c.z + size.z * 0.5, "steel")
				V._pier(c.x + sx * (size.x * 0.5 + 0.02), c.z, bot - 0.35, 0.22)

func _mark(kind: String, z: float, w: float, text: String) -> void:
	marks.append({"kind": kind, "z": z, "w": w, "text": text})

func _build() -> void:
	kit = WorldKit.new(self, "ParkKit")
	far = WorldKit.new(self, "ParkFar")
	ParkVenue._k = kit
	ParkVenue._park = self
	var z := 0.0               # borde delantero de la última plataforma (local, hacia -z)
	var col := Color(def.color)
	var palette := [Color("27c8ff"), Color("ffd21f"), Color("ff3c6e"), Color("3ef08a"), Color("d43cff")]
	var pi := 0
	var first := true
	var ytop := TOP            # altura de la última plataforma (sube tras un muro)
	var sign_n := 0
	var last_sign := ""
	ParkVenue.T = ParkVenue.theme_of(String(def.id))
	for s: Array in def.segs:
		var kind := String(s[0])
		if kind != "pad" and kind != last_sign:
			sign_n += 1
			marks.append({"kind": "sign", "z": z + 0.6, "w": 0.0, "n": sign_n, "text": SIGN_NAMES.get(kind, kind.to_upper())})
		last_sign = kind if kind != "pad" else ""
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
				var role := "start" if first else ("cp" if tag == "cp" else ("finish" if tag == "finish" else "run"))
				var k := _platform("pad", c, size, col, {"role": role})
				if not first:
					if not route.is_empty() and route[-1].a == "rings" and not route[-1].has("to"):
						route[-1].to = k                     # recepción de la última anilla
					elif ytop > TOP + 0.5:
						route.append({"a": "drop", "z": z, "to": k, "h": ytop - TOP})
					elif gap < 0.05:
						route.append({"a": "walk", "z": z, "to": k})
					else:
						route.append({"a": "jump", "z": z, "to": k})
				ytop = TOP
				if first:
					cps.append({"pos": Vector3(0, TOP, c.z + l * 0.5 - 1.2), "plat": k})
					_mark("start", c.z - l * 0.5 + 0.8, size.x, "SALIDA")
					first = false
				elif tag == "cp":
					cps.append({"pos": Vector3(0, TOP, c.z + l * 0.5 - 0.6), "plat": k})
					_mark("cp", c.z + l * 0.5 - 0.3, size.x, "CONTROL")
				elif tag == "finish":
					finish_plat = k
					_mark("finish", c.z - l * 0.5 + 1.5, size.x, "META")
				z = c.z - l * 0.5
			"slide", "lift":
				var l := float(s[1])
				var gap := float(s[2])
				var c := Vector3(0, TOP, z - gap - l * 0.5)
				var k := _platform(kind, c, Vector3(3.2, 0.45, l), palette[pi % palette.size()],
					{"amp": float(s[3]), "T": float(s[4]) / RITMO, "ph": float(s[5])})
				pi += 1
				route.append({"a": "jump", "z": z, "to": k})
				z = c.z - l * 0.5
			"vanish":
				var n := int(s[1])
				var l := float(s[2])
				var gap := float(s[3])
				var T := float(s[4]) / RITMO
				for i in n:
					var c := Vector3(0, TOP, z - gap - l * 0.5)
					var k := _platform("vanish", c, Vector3(2.8, 0.4, l), Color("ff9d3c"), {"T": T, "ph": -i * 0.95 / RITMO / T})
					route.append({"a": "jump", "z": z, "to": k})
					z = c.z - l * 0.5
			"roll", "pend":
				# Pasarela larga con rodillos (saltarlos) o péndulos (pasar cuando se alejan)
				var l := float(s[1])
				var c := Vector3(0, TOP, z - 1.7 - l * 0.5)
				var k := _platform("pad", c, Vector3(3.2, 0.5, l), col, {"role": "run"})
				route.append({"a": "jump", "z": z, "to": k})
				var z0 := c.z + l * 0.5
				for off in s[2]:
					var hz := z0 + float(off)
					if kind == "roll":
						_roller(hz, 3.2, float(s[3]))
						route.append({"a": "hop", "z": hz + 1.6, "hz": hazards.size() - 1})
					else:
						_pendulum(hz, float(s[3]) / RITMO, hazards.size() * 0.37)
						route.append({"a": "pass", "z": hz + 2.2, "z_end": hz - 1.2, "hz": hazards.size() - 1})
				z = c.z - l * 0.5
			"sweep":
				# Plataforma ancha con un poste a un lado y un aspa que barre el paso
				var l := float(s[1])
				var c := Vector3(0, TOP, z - float(s[2]) - l * 0.5)
				var k := _platform("pad", c, Vector3(5.0, 0.5, l), col, {"role": "sweep"})
				route.append({"a": "jump", "z": z, "to": k})
				# Aspa de 2,8 m desde un poste a 1,9 m del carril: barre el paso en ±2,1 m alrededor
				# del centro y deja libres la zona de recepción y la de salida (se espera fuera).
				_sweeper(Vector3(-1.9, TOP, c.z), 2.8, float(s[3]) * RITMO)
				route.append({"a": "pass", "z": c.z + l * 0.5 - 0.9, "z_end": c.z - 2.7, "hz": hazards.size() - 1})
				z = c.z - l * 0.5
			"beam":
				# Viga de equilibrio pegada a la plataforma anterior (y a la siguiente)
				var l := float(s[1])
				var c := Vector3(0, TOP, z - l * 0.5)
				var k := _platform("pad", c, Vector3(0.3, 0.5, l), col, {"role": "beam"})
				route.append({"a": "walk", "z": z, "to": k})
				z = c.z - l * 0.5
			"wall":
				# Muro de velocidad en el borde de la plataforma: cara vertical de h m, cubierta de
				# `d` m arriba (desde donde se baja a la siguiente) y labio curvo naranja.
				var h := float(s[1])
				var d := float(s[2])
				var c := Vector3(0, TOP + h, z - d * 0.5)
				var k := _platform("pad", c, Vector3(4.0, h + 0.5, d), col, {"role": "wall"})
				kit.cyl(world(Vector3(0, TOP + h - 0.3, z + 0.05)), 0.35, 4.0, "sport_orange", false, Basis(Vector3.BACK, PI * 0.5), 14)
				for i in 4:     # listones de agarre en la cara
					ParkVenue._bx(-2.0, 2.0, TOP + 0.46 + i * (h - 0.8) / 3.0, TOP + 0.54 + i * (h - 0.8) / 3.0, z, z + 0.06, "cont_w")
				route.append({"a": "climb", "z": z, "to": k, "h": h})
				ytop = TOP + h
				z = c.z - d * 0.5
			"rings":
				# Anillas: asidero fino a 2,35 m (barra de 1,2 m con dos anillas y cuerdas). La
				# primera queda encima del final de la plataforma; las demás, sobre el agua.
				var n := int(s[1])
				var sp := float(s[2])
				var grips := []
				for i in n:
					var gz := z + 0.6 - i * sp
					grips.append(gz)
					_ring(gz)
				for sx: float in [-1.0, 1.0]:
					ParkVenue._bx(sx * 1.7 - 0.12, sx * 1.7 + 0.12, TOP + 4.0, TOP + 4.24, z + 0.6 - (n - 1) * sp - 0.7, z + 1.3, "metal_y")
				route.append({"a": "rings", "z": z, "grips": grips})
				z = float(grips[-1])
	ParkVenue.build(self, kit, far)
	kit.commit()
	far.commit()
	_fx_fall = _burst(Color(0.9, 0.97, 1.0, 0.8), 60, 6.0, 1.1)
	_fx_finish = _burst(Color(1, 1, 1, 1), 120, 9.0, 2.6, true)
	_tick_mechanics()

func _ring(gz: float) -> void:
	var gy := TOP + 2.35 - 0.03
	var b := StaticBody3D.new()
	b.position = world(Vector3(0, gy, gz))
	add_child(b)
	var sh := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.2, 0.06, 0.06)
	sh.shape = bs
	b.add_child(sh)
	add_mesh(b, _cyl_mesh(0.035, 1.2), Vector3.ZERO, "steel", Vector3(0, 0, PI * 0.5))
	for sx: float in [-1, 1]:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.1
		tor.outer_radius = 0.14
		add_mesh(b, tor, Vector3(sx * 0.5, -0.12, 0), "sport_yellow", Vector3(PI * 0.5, 0, 0))
		kit.cyl(world(Vector3(sx * 0.55, gy + 0.85, gz)), 0.022, 1.65, "cont_w", false, Basis(), 6)
	ParkVenue._bx(-1.7, 1.7, TOP + 3.96, TOP + 4.16, gz - 0.1, gz + 0.1, "steel")
	for sx: float in [-1.0, 1.0]:      # pórtico de celosía desde el agua (fuera del carril, sin colisión)
		ParkVenue._truss_tower(sx * 1.95, gz, SEA_Y - 0.5, TOP + 4.3 - SEA_Y + 0.5)

func _roller(z: float, w: float, spin: float) -> void:
	var r := 0.18
	var n := Node3D.new()
	n.position = world(Vector3(0, TOP + r + 0.04, z))
	add_child(n)
	var m := add_mesh(n, _cyl_mesh(r, w), Vector3.ZERO, "rubber", Vector3(0, 0, PI * 0.5))
	for i in 3:      # bandas para que se vea girar
		add_mesh(m, _cyl_mesh(r + 0.015, 0.16), Vector3(0, -w * 0.3 + i * w * 0.3, 0), "sport_yellow")
	for sx: float in [-1.0, 1.0]:
		add_mesh(m, _cyl_mesh(0.06, 0.5), Vector3(0, sx * (w * 0.5 + 0.2), 0), "steel")
		# carcasa del motor a cada lado, colgada del canto de la pasarela
		var hx := sx * (w * 0.5 + 0.42)
		ParkVenue._bx(hx - 0.24, hx + 0.24, TOP - 0.45, TOP + 0.55, z - 0.36, z + 0.36, "metal_y", false, 0.05)
		ParkVenue._bx(hx - 0.26, hx + 0.26, TOP + 0.55, TOP + 0.62, z - 0.38, z + 0.38, "graphite")
		ParkVenue._bx(hx - 0.25, hx + 0.25, TOP + 0.3, TOP + 0.42, z - 0.37, z + 0.37, "hazard")
		kit.cyl(world(Vector3(hx - sx * 0.25, TOP + 0.22, z)), 0.11, 0.06, "steel", false, Basis(Vector3.BACK, PI * 0.5), 10)
		for k in 4:
			ParkVenue._bx(hx + sx * 0.24, hx + sx * 0.29, TOP - 0.3 + k * 0.2, TOP - 0.22 + k * 0.2, z - 0.3, z + 0.3, "graphite")
		kit.cyl(world(Vector3(hx, TOP + 0.72, z)), 0.07, 0.18, "sport_orange", false, Basis(), 8)
		ParkVenue._bx(hx - 0.3, hx + 0.3, TOP - 0.6, TOP - 0.45, z - 0.3, z + 0.3, "steel")
	hazards.append({"kind": "roller", "node": n, "z": z, "r": r, "w": w, "spin": spin})

func _sweeper(c: Vector3, L: float, w: float) -> void:
	var n := Node3D.new()
	n.position = world(c)
	add_child(n)
	# motor: tambor con colisión (fuera del paso), banda de peligro y baliza
	kit.cyl(world(c + Vector3(0, 0.28, 0)), 0.42, 0.56, "metal_y", true, Basis(), 18)
	kit.cyl(world(c + Vector3(0, 0.6, 0)), 0.44, 0.08, "graphite", false, Basis(), 18)
	kit.cyl(world(c + Vector3(0, 0.14, 0)), 0.43, 0.12, "hazard", false, Basis(), 18)
	for f in 8:
		var a := TAU * f / 8.0
		ParkVenue._bx(c.x + cos(a) * 0.42 - 0.03, c.x + cos(a) * 0.42 + 0.03, TOP + 0.2, TOP + 0.52, c.z + sin(a) * 0.42 - 0.03, c.z + sin(a) * 0.42 + 0.03, "graphite")
	kit.cyl(world(c + Vector3(0, 0.03, 0)), 0.6, 0.06, "steel", false, Basis(), 18)
	kit.cyl(world(c + Vector3(0, 1.05, 0)), 0.09, 0.9, "steel", false, Basis(), 8)
	kit.cyl(world(c + Vector3(0, 1.55, 0)), 0.12, 0.16, "sport_orange", false, Basis(), 10)
	# brazo: buje, celosía de acero y rodillo de espuma roja con punta amarilla
	add_mesh(n, _cyl_mesh(0.3, 0.3), Vector3(0, 0.36, 0), "steel")
	for dy: float in [0.24, 0.48]:
		add_mesh(n, _box_mesh(Vector3(L, 0.05, 0.05)), Vector3(L * 0.5, dy, 0), "steel")
	for i in 6:
		add_mesh(n, _box_mesh(Vector3(0.04, 0.26, 0.04)), Vector3(0.3 + i * (L - 0.4) / 5.0, 0.36, 0), "steel")
	add_mesh(n, _cyl_mesh(0.15, L - 0.45), Vector3(L * 0.5 + 0.15, 0.36, 0), "mat_red", Vector3(0, 0, PI * 0.5))
	add_mesh(n, _cyl_mesh(0.17, 0.22), Vector3(L - 0.05, 0.36, 0), "sport_yellow", Vector3(0, 0, PI * 0.5))
	hazards.append({"kind": "sweeper", "node": n, "c": c, "L": L, "w": w, "ph": 0.0})
	if String(def.get("id", "")) == "molinos":
		# engranaje a la vista en el costado de la plataforma, girando con el aspa
		var g := Node3D.new()
		g.position = world(c + Vector3(-0.65, -0.85, 0))
		add_child(g)
		spinners.append([g, Vector3.RIGHT, -w / TAU])
		add_mesh(g, _cyl_mesh(0.75, 0.16), Vector3.ZERO, "metal_y", Vector3(0, 0, PI * 0.5))
		add_mesh(g, _cyl_mesh(0.2, 0.3), Vector3.ZERO, "graphite", Vector3(0, 0, PI * 0.5))
		for t in 12:
			var a := TAU * t / 12.0
			add_mesh(g, _box_mesh(Vector3(0.16, 0.2, 0.22)), Vector3(0, cos(a) * 0.82, sin(a) * 0.82), "metal_y", Vector3(a, 0, 0))

func _pendulum(z: float, T: float, ph: float) -> void:
	var piv := Vector3(0, TOP + 5.2, z)
	for sx: float in [-1.0, 1.0]:
		ParkVenue._truss_tower(sx * 2.6, z, TOP, 5.5)
	ParkVenue._truss_beam(-2.9, 2.9, z, TOP + 5.0, TOP + 5.55)
	# soporte del eje: chumaceras, eje y motorreductor con franjas de peligro
	ParkVenue._bx(-0.5, 0.5, TOP + 4.9, TOP + 5.02, z - 0.35, z + 0.35, "steel")
	for sz: float in [-0.3, 0.3]:
		ParkVenue._bx(-0.16, 0.16, TOP + 5.02 - 0.42, TOP + 5.02, z + sz - 0.06, z + sz + 0.06, "metal_y", false, 0.02)
	kit.cyl(world(Vector3(0, TOP + 5.2, z + 0.55)), 0.2, 0.4, "graphite", false, Basis(Vector3.RIGHT, PI * 0.5), 12)
	kit.cyl(world(Vector3(0, TOP + 5.2, z + 0.78)), 0.21, 0.06, "hazard", false, Basis(Vector3.RIGHT, PI * 0.5), 12)
	var n := Node3D.new()
	n.position = world(piv)
	add_child(n)
	add_mesh(n, _cyl_mesh(0.18, 0.5), Vector3.ZERO, "graphite", Vector3(PI * 0.5, 0, 0))
	for i in 10:
		var tor := TorusMesh.new()
		tor.inner_radius = 0.05
		tor.outer_radius = 0.09
		add_mesh(n, tor, Vector3(0, -0.3 - i * 0.37, 0), "steel", Vector3(0, 0, PI * 0.5) if i % 2 == 0 else Vector3(PI * 0.5, 0, PI * 0.5))
	var sp := SphereMesh.new()
	sp.radius = 0.55
	sp.height = 1.1
	add_mesh(n, sp, Vector3(0, -4.4, 0), "mat_red")
	var band := TorusMesh.new()
	band.inner_radius = 0.52
	band.outer_radius = 0.6
	add_mesh(n, band, Vector3(0, -4.4, 0), "sport_yellow", Vector3(PI * 0.5, 0, 0))
	add_mesh(n, _cyl_mesh(0.14, 0.2), Vector3(0, -3.82, 0), "steel")
	hazards.append({"kind": "pendulum", "node": n, "piv": piv, "len": 4.4, "rad": 0.55, "T": T, "ph": ph, "amp": 1.0})

## Partículas de un disparo (salpicadura al caer, confeti en la meta)
func _burst(col: Color, amount: int, speed: float, life: float, confetti := false) -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.emitting = false
	cp.one_shot = true
	cp.explosiveness = 0.9
	cp.amount = amount
	cp.lifetime = life
	cp.direction = Vector3.UP
	cp.spread = 35.0 if not confetti else 60.0
	cp.initial_velocity_min = speed * 0.6
	cp.initial_velocity_max = speed
	cp.gravity = Vector3(0, -9.8 if not confetti else -3.0, 0)
	cp.scale_amount_min = 0.5
	cp.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35) if not confetti else Vector2(0.12, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if not confetti else BaseMaterial3D.BILLBOARD_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	if not confetti:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = load("res://assets/textures/world/cloud.png")
		cp.color = col
	else:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
		gr.colors = PackedColorArray([Color("ff3c6e"), Color("ffd21f"), Color("27c8ff"), Color("3ef08a"), Color("ffffff")])
		cp.color_initial_ramp = gr
		cp.angular_velocity_min = -400.0
		cp.angular_velocity_max = 400.0
	q.material = m
	cp.mesh = q
	add_child(cp)
	return cp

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
	for sp in spinners:
		var sn: Node3D = sp[0]
		sn.basis = Basis(sp[1], clock * TAU * float(sp[2]) + (float(sp[3]) if sp.size() > 3 else 0.0))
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
	if Engine.get_physics_frames() % 6 == 0 and not clocks.is_empty():
		var txt := "%02d:%05.2f" % [int(time) / 60, fmod(time, 60.0)]
		for lb in clocks:
			if is_instance_valid(lb):
				(lb as Label3D).text = txt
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
		if _fx_fall:
			_fx_fall.global_position = Vector3(pl.global_position.x, ORIGIN.y + SEA_Y + 0.2, pl.global_position.z)
			_fx_fall.restart()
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
	if _fx_finish:
		_fx_finish.global_position = game.player.global_position + Vector3.UP * 1.0
		_fx_finish.restart()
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
		"stars": st, "record": rec, "time_txt": fmt(time), "retry": restart})
	Tesoro.prueba(game, id, st)

static func stars_of(id: String) -> int:
	return int(SaveData.get_record("park_stars_" + id, 0))
