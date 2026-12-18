class_name ParkVenue
extends RefCounted
## ESCENOGRAFÍA del Parque Extremo (modalidad DESAFÍOS). La jugabilidad (plataformas, obstáculos,
## reglas) la pone ChallengePark; aquí se construye la instalación de competición y su mundo:
##   · cada plataforma con su colchoneta/tablero, bastidor y cimentación (según el tema);
##   · pórticos de celosía con pantalla y cronómetro, paneles numerados de cada obstáculo,
##     cámaras de retransmisión, plaza de salida con jueces, meta con podio y pantalla;
##   · espuma alrededor de cada pilote y boyas que delimitan el campo;
##   · un MUNDO PROPIO por prueba (se reconoce sin leer el nombre):
##       molinos     puerto con dique, tres aerogeneradores gigantes, sala de máquinas y grada
##       deriva      instalaciones oceánicas: plataforma petrolera, islote con faro y pasarela
##                   colgante sobre el campo
##       desafiador  torres monumentales de celosía unidas por puentes sobre el campo, dársena
##                   industrial con grúas, luz de atardecer
##       selva       laguna selvática: árboles gigantes, palmeras, rocas, lianas, miradores de
##                   madera, puente colgante entre copas y cascada
##       muralla     complejo urbano monumental: edificios, torres, pasarelas aéreas y la gran
##                   puerta de la muralla en la meta
##   · ambiente (cielo, sol, niebla, exposición) propio de cada prueba (ZoneAtmosphere.override).
## Lo estático va en un WorldKit (mallas fusionadas por trozo y material, texturas y biseles):
## en el móvil son pocas llamadas de dibujo. El público son dos MultiMesh por grupo.

const THEMES := {
	"molinos": {"run": "mat_blue", "key": "mat_red", "cp": "sport_blue", "alt": "mat_grey", "edge": "sport_yellow",
		"frame": "graphite", "pier": "arena_conc", "truss": "cont_w", "deck": "arena_deck_l", "buoy": "sport_orange",
		"atmo": {"top": Color(0.1, 0.34, 0.76), "hor": Color(0.66, 0.8, 0.95), "ghor": Color(0.5, 0.62, 0.74),
			"sun_e": 1.5, "sun_c": Color(1.0, 0.93, 0.8), "sun_r": Vector3(-40, -130, 0), "amb": 0.6,
			"fog_c": Color(0.66, 0.78, 0.92), "fog_d": 0.0008, "exp": 1.0, "sat": 0.98}},
	"deriva": {"run": "sport_orange", "key": "mat_red", "cp": "sport_blue", "alt": "cont_w", "edge": "graphite",
		"frame": "steel", "pier": "metal_y", "truss": "metal_y", "deck": "grating", "buoy": "sport_yellow",
		"atmo": {"top": Color(0.04, 0.4, 0.78), "hor": Color(0.74, 0.9, 0.97), "ghor": Color(0.55, 0.7, 0.78),
			"sun_e": 1.6, "sun_c": Color(1.0, 0.97, 0.9), "sun_r": Vector3(-58, -100, 0), "amb": 0.62,
			"fog_c": Color(0.72, 0.88, 0.96), "fog_d": 0.0014, "exp": 1.0, "sat": 1.0}},
	"desafiador": {"run": "mat_grey", "key": "sport_yellow", "cp": "sport_orange", "alt": "graphite", "edge": "sport_yellow",
		"frame": "steel", "pier": "brutal_d", "truss": "graphite", "deck": "arena_conc_d", "buoy": "sport_yellow",
		"atmo": {"top": Color(0.2, 0.28, 0.55), "hor": Color(1.0, 0.64, 0.4), "ghor": Color(0.78, 0.58, 0.46),
			"gbot": Color(0.3, 0.26, 0.26), "sun_e": 1.6, "sun_c": Color(1.0, 0.72, 0.46), "sun_r": Vector3(-17, -150, 0),
			"amb": 0.5, "fog_c": Color(0.95, 0.7, 0.52), "fog_d": 0.0018, "exp": 0.98, "sat": 0.98}},
	"selva": {"run": "arena_wood", "key": "mat_red", "cp": "sport_yellow", "alt": "arena_wood_d", "edge": "sport_yellow",
		"frame": "arena_wood_d", "pier": "bark", "truss": "bark", "deck": "arena_wood", "buoy": "sport_orange",
		"atmo": {"top": Color(0.16, 0.42, 0.62), "hor": Color(0.74, 0.86, 0.76), "ghor": Color(0.4, 0.5, 0.4),
			"sun_e": 1.3, "sun_c": Color(1.0, 0.95, 0.78), "sun_r": Vector3(-52, -60, 0), "amb": 0.7,
			"fog_c": Color(0.62, 0.78, 0.66), "fog_d": 0.0042, "exp": 0.98, "sat": 0.98}},
	"muralla": {"run": "arena_conc", "key": "mat_red", "cp": "sport_orange", "alt": "brutal", "edge": "sport_yellow",
		"frame": "graphite", "pier": "brutal", "truss": "graphite", "deck": "arena_deck_l", "buoy": "mat_red",
		"atmo": {"top": Color(0.36, 0.44, 0.56), "hor": Color(0.72, 0.73, 0.76), "ghor": Color(0.62, 0.64, 0.66),
			"gbot": Color(0.3, 0.31, 0.33), "sun_e": 1.0, "sun_c": Color(0.98, 0.95, 0.9), "sun_r": Vector3(-34, -35, 0),
			"amb": 0.66, "fog_c": Color(0.68, 0.71, 0.75), "fog_d": 0.0028, "exp": 0.92, "sat": 0.9}},
}

static var _k: WorldKit
static var _park: Node3D
static var T: Dictionary = THEMES.molinos
static var _foam: Array = []          # posiciones (local) de la espuma alrededor de los pilotes

static func theme_of(id: String) -> Dictionary:
	return THEMES.get(id, THEMES.molinos)

static func _w(x: float, y: float, z: float) -> Vector3:
	return ChallengePark.ORIGIN + Vector3(x, y, z)

## Caja por límites locales (x, y, z mínimos y máximos)
static func _bx(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: String, col := false, bevel := 0.0) -> void:
	var c := _w((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var s := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	if bevel > 0.0:
		_k.bevel_box(c, s, mat, 0.0, col, bevel)
	else:
		_k.box(c, s, mat, 0.0, col)

## Barra de sección cuadrada entre dos puntos locales
static func _rod(a: Vector3, b: Vector3, t: float, mat: String) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	if t <= 0.12:
		# tubo redondo (celosías de aluminio, tirantes, barandillas)
		var yy := d.normalized()
		var xx := yy.cross(Vector3.FORWARD if absf(yy.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		_k.cyl(_w((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5), t * 0.5, d.length(), mat, false, Basis(xx, yy, xx.cross(yy)), 6 if t < 0.06 else 8)
		return
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	_k.box_basis(_w((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5), Vector3(t, d.length(), t), Basis(x, y, z), mat, false)

static func _label(text: String, p: Vector3, size: int, px: float, col: Color, yaw := 0.0, range_end := 220.0) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = size
	lb.pixel_size = px
	lb.outline_size = maxi(4, size / 6)
	lb.outline_modulate = Color(0.02, 0.02, 0.05)
	lb.modulate = col
	lb.shaded = false
	lb.double_sided = false
	lb.position = _w(p.x, p.y, p.z)
	lb.rotation.y = yaw
	lb.visibility_range_end = range_end
	_park.add_child(lb)
	return lb

static func build(park: Node3D, kit: WorldKit, far: WorldKit) -> void:
	_k = kit
	_park = park
	var id := String(park.def.id)
	T = theme_of(id)
	_foam = []
	var plats: Array = park.plats
	var z_start: float = float(plats[0].c.z) + float(plats[0].size.z) * 0.5
	var z_end := 1e9
	for e in plats:
		z_end = minf(z_end, float(e.c.z) - float(e.size.z) * 0.5)
	for e in plats:
		if String(e.kind) == "pad":
			_pad(e)
	_plaza(z_start)
	for m in park.marks:
		if String(m.kind) == "sign":
			_sign(float(m.z), int(m.n), String(m.text))
		else:
			_portal(float(m.z), float(m.w), String(m.text), String(m.kind))
	_finish_deck(z_end)
	_buoys(z_start + 6.0, z_end - 10.0)
	_tv_camera(Vector3(6.6, ChallengePark.TOP, z_start + 1.5), PI * 0.85)
	_tv_camera(Vector3(-6.6, ChallengePark.TOP, z_end - 7.5), -PI * 0.15)
	_jib(Vector3(6.2, ChallengePark.TOP, z_end - 5.0))
	match id:
		"molinos":
			_molinos(z_start, z_end)
		"deriva":
			_deriva(z_start, z_end)
		"desafiador":
			_desafiador(z_start, z_end)
		"selva":
			_selva(z_start, z_end)
		"muralla":
			_muralla(z_start, z_end)
	_foam_rings()
	_k = far
	_landscape(id)
	_k = kit

# ------------------------------------------------------------------ plataformas

## Tablero, bastidor y cimentación de una plataforma fija (la colisión ya la tiene ChallengePark).
static func _pad(e: Dictionary) -> void:
	var c: Vector3 = e.c
	var s: Vector3 = e.size
	var role := String(e.get("role", "run"))
	var x0 := c.x - s.x * 0.5
	var x1 := c.x + s.x * 0.5
	var zf := c.z + s.z * 0.5            # borde de llegada (de donde se viene)
	var zb := c.z - s.z * 0.5
	var top := c.y
	var bot := top - s.y
	if role == "beam":
		# Viga de equilibrio: perfil en I con la cara de arriba antideslizante y placas de unión
		_bx(x0, x1, top - 0.06, top, zb, zf, T.edge, false, 0.02)
		_bx(c.x - 0.04, c.x + 0.04, bot + 0.08, top - 0.06, zb, zf, "steel")
		_bx(x0 - 0.06, x1 + 0.06, bot, bot + 0.08, zb, zf, "steel")
		var n := maxi(1, int(s.z / 3.5))
		for i in n + 1:
			var z := lerpf(zf - 0.4, zb + 0.4, float(i) / n)
			_bx(x0 - 0.1, x1 + 0.1, bot - 0.06, bot, z - 0.2, z + 0.2, "graphite")
			_pier(c.x, z, bot - 0.06, 0.3)
		return
	if role == "wall":
		_wall(e)
		return
	var mat: String = T.run
	match role:
		"start", "finish":
			mat = T.key
		"cp":
			mat = T.cp
		"sweep":
			mat = T.alt
	# tablero (sobresale del bastidor, cantos redondeados) y bandas de borde en los cantos de salto
	_bx(x0, x1, top - 0.16, top, zb, zf, mat, false, 0.05)
	for zz: float in [zf, zb]:
		var d := -0.16 if zz == zf else 0.16
		_bx(x0 + 0.04, x1 - 0.04, top - 0.005, top + 0.006, minf(zz, zz + d), maxf(zz, zz + d), T.edge)
	_bx(x0 + 0.04, x1 - 0.04, bot + 0.05, top - 0.16, zb + 0.04, zf - 0.04, T.frame)
	_bx(x0 + 0.02, x1 - 0.02, bot, bot + 0.06, zb + 0.02, zf - 0.02, "steel")
	# tornillería: cartelas en las esquinas del bastidor
	for sx: float in [x0 + 0.02, x1 - 0.02]:
		for sz: float in [zf - 0.2, zb + 0.2]:
			_bx(sx - 0.015, sx + 0.015, bot + 0.08, top - 0.2, sz - 0.1, sz + 0.1, "steel")
	# cimentación: pares de pilotes cada ~5 m con cabezal y largueros
	var n := maxi(1, int(round(s.z / 5.0)))
	for i in n:
		var z := lerpf(zf, zb, (i + 0.5) / n)
		var off := s.x * 0.5 - 0.55
		for sx: float in [-1.0, 1.0]:
			_pier(c.x + sx * off, z, bot - 0.26, 0.34)
		_bx(x0 + 0.2, x1 - 0.2, bot - 0.32, bot, z - 0.17, z + 0.17, "steel")
	for sx: float in [-1.0, 1.0]:
		var lx := c.x + sx * (s.x * 0.5 - 0.55)
		_bx(lx - 0.12, lx + 0.12, bot - 0.26, bot, zb + 0.1, zf - 0.1, "steel")

## Pilote desde el fondo hasta `y1` (hormigón con franja mojada, tubo de acero o tronco según el tema)
static func _pier(x: float, z: float, y1: float, r: float) -> void:
	var y0 := ChallengePark.SEA_Y - 2.0
	var sea := ChallengePark.SEA_Y
	_foam.append(Vector3(x, sea, z))
	var m: String = T.pier
	if m == "metal_y":
		_k.cyl(_w(x, (y0 + y1) * 0.5, z), r * 0.85, y1 - y0, "metal_y", false, Basis(), 12)
		_k.cyl(_w(x, sea + 0.1, z), r * 0.95, 0.8, "graphite", false, Basis(), 12)
		_k.cyl(_w(x, y1 - 0.12, z), r * 1.3, 0.24, "steel", false, Basis(), 12)
		return
	if m == "bark":
		_k.cyl(_w(x, (y0 + y1) * 0.5, z), r * 0.9, y1 - y0, "bark", false, Basis(), 9)
		_k.cyl(_w(x, sea + 0.2, z), r * 0.95, 0.5, "rock_d", false, Basis(), 9)
		_bx(x - r * 1.2, x + r * 1.2, y1 - 0.1, y1, z - r * 1.2, z + r * 1.2, "arena_wood_d")
		return
	_bx(x - r, x + r, y0, y1 - 0.3, z - r, z + r, m, false, 0.03)
	_bx(x - r - 0.015, x + r + 0.015, sea - 0.6, sea + 0.35, z - r - 0.015, z + r + 0.015, "arena_conc_d")
	_bx(x - r - 0.08, x + r + 0.08, y1 - 0.3, y1 - 0.02, z - r - 0.08, z + r + 0.08, m, false, 0.03)

## Muro de velocidad: cara de contrachapado con listones, laterales de acero y cubierta acolchada
static func _wall(e: Dictionary) -> void:
	var c: Vector3 = e.c
	var s: Vector3 = e.size
	var x0 := c.x - s.x * 0.5
	var x1 := c.x + s.x * 0.5
	var zf := c.z + s.z * 0.5
	var zb := c.z - s.z * 0.5
	var top := c.y
	var bot := top - s.y
	_bx(x0, x1, bot, top - 0.16, zf - 0.05, zf, "arena_wood", false, 0.02)
	_bx(x0, x1, top - 0.16, top, zb, zf, T.run, false, 0.05)
	for sx: float in [x0, x1 - 0.12]:
		_bx(sx, sx + 0.12, bot, top - 0.16, zb, zf - 0.05, "graphite")
		_rod(Vector3(sx + 0.06, bot + 0.2, zf - 0.1), Vector3(sx + 0.06, top - 0.3, zb + 0.1), 0.06, "steel")
	_bx(x0 + 0.12, x1 - 0.12, bot, top - 0.16, zb, zb + 0.05, "arena_wood_d")
	var off := s.x * 0.5 - 0.55
	for sx: float in [-1.0, 1.0]:
		_pier(c.x + sx * off, c.z, bot, 0.36)
	for zz: float in [zf - 0.16, zb + 0.16]:
		_bx(x0 + 0.04, x1 - 0.04, top - 0.005, top + 0.006, zz - 0.08, zz + 0.08, T.edge)

# ------------------------------------------------------------------ salida, pórticos, meta

## Plaza de salida sobre pilotes: carril pintado, cabina de jueces, focos, banderolas, accesos
static func _plaza(zf: float) -> void:
	var y := ChallengePark.TOP
	var z0 := zf
	var z1 := zf + 11.0
	_bx(-8.0, 8.0, y - 0.4, y, z0, z1, T.deck, true, 0.04)
	_bx(-8.0, 8.0, y - 0.62, y - 0.4, z0 + 0.05, z1 - 0.05, "steel")
	for x: float in [-7.2, -2.4, 2.4, 7.2]:
		for z: float in [z0 + 0.8, z1 - 0.8]:
			_pier(x, z, y - 0.62, 0.4)
	_bx(-2.0, 2.0, y, y + 0.008, z0, z1 - 1.5, "arena_track")
	for i in 6:
		var zz := z0 + 1.0 + i * 1.5
		_bx(-1.7, 1.7, y + 0.008, y + 0.012, zz, zz + 0.12, "cont_w")
	_label("SALIDA", Vector3(0, y + 0.02, z0 + 0.6), 96, 0.012, Color(1, 1, 1), 0.0, 60.0).rotation = Vector3(-PI * 0.5, 0, 0)
	for sx: float in [-1.0, 1.0]:
		_railing(sx * 7.85, z0 + 0.3, z1 - 0.3, y, 1.05)
	_railing_x(z1 - 0.15, -7.8, -1.0, y, 1.05)
	_railing_x(z1 - 0.15, 1.0, 7.8, y, 1.05)
	# cabina de jueces (vidrio y acero) con mesa y monitores
	_bx(-7.4, -4.0, y, y + 0.25, z0 + 3.0, z0 + 7.0, "arena_conc", true, 0.03)
	_bx(-7.3, -4.1, y + 0.25, y + 2.6, z0 + 3.1, z0 + 6.9, "glass", true)
	for xx: float in [-7.3, -4.15]:
		for zz: float in [z0 + 3.1, z0 + 6.85]:
			_bx(xx, xx + 0.05, y + 0.25, y + 2.6, zz, zz + 0.05, "graphite")
	_bx(-7.6, -3.8, y + 2.6, y + 2.85, z0 + 2.8, z0 + 7.2, "graphite", true, 0.03)
	_bx(-5.8, -5.7, y + 2.85, y + 4.2, z0 + 5.0, z0 + 5.1, "steel")
	_bx(-6.0, -4.4, y + 1.0, y + 1.06, z0 + 3.4, z0 + 4.4, "arena_wood")
	_bx(-5.6, -4.6, y + 1.06, y + 1.6, z0 + 3.45, z0 + 3.5, "glass_w")
	_label("JUECES", Vector3(-5.7, y + 2.72, z0 + 2.79), 48, 0.008, Color(1, 1, 1), 0.0, 80.0)
	_bx(-7.1, -6.3, y + 2.85, y + 3.35, z0 + 5.8, z0 + 6.8, "cont_w", false, 0.04)
	for k in 4:
		_bx(-7.12, -6.28, y + 2.95 + k * 0.09, y + 3.0 + k * 0.09, z0 + 5.78, z0 + 5.8, "graphite")
	_k.cyl(_w(-6.7, y + 3.36, z0 + 6.3), 0.3, 0.04, "graphite", false, Basis(), 12)
	_bx(-7.6, -3.8, y + 2.6, y + 2.66, z0 + 2.4, z0 + 2.8, "graphite")
	for xx: float in [-7.5, -3.9]:
		_rod(Vector3(xx, y + 2.6, z0 + 2.45), Vector3(xx, y + 2.1, z0 + 3.1), 0.04, "steel")
	_bx(-5.95, -5.45, y + 1.06, y + 1.4, z0 + 3.9, z0 + 4.2, "graphite")
	_bx(-4.95, -4.45, y + 1.06, y + 1.4, z0 + 3.9, z0 + 4.2, "graphite")
	for p: Vector2 in [Vector2(-7.4, z0 + 9.8), Vector2(7.4, z0 + 9.8), Vector2(7.4, z0 + 1.0)]:
		_flood(p.x, p.y, y)
	for i in 4:
		_banner(7.4, z0 + 2.6 + i * 1.8, y, [T.key, T.edge, T.cp, "cont_w"][i % 4])
	# escalera de acceso desde el pantalán de lanchas
	_k.stairs(_w(0.0, y, z1 + 0.05), Vector3(0, 0, 1), 3.0, -y - 0.1, 1.8, "grating")
	_bx(-4.0, 4.0, -0.3, -0.05, z1 + 3.0, z1 + 6.0, "arena_wood", true, 0.02)
	for sx: float in [-1.0, 1.0]:
		_k.cyl(_w(sx * 3.8, -0.2, z1 + 3.2), 0.16, 1.6, "arena_wood_d", false, Basis(), 8)
	_boat(5.0, z1 + 8.0, 1.0)
	_boat(-4.0, z1 + 9.5, 0.85)

## Pórtico de celosía con pantalla y cronómetro (SALIDA, CONTROL, META) sobre el borde `z`
static func _portal(z: float, w: float, text: String, kind: String) -> void:
	var y := ChallengePark.TOP
	var h := 4.4 if kind != "finish" else 5.2
	var hx := w * 0.5 + 0.55
	for sx: float in [-1.0, 1.0]:
		_truss_tower(sx * hx, z, y, h)
		_bx(sx * hx - 0.45, sx * hx + 0.45, y, y + 0.35, z - 0.45, z + 0.45, "graphite", false, 0.03)
	_truss_beam(-hx - 0.25, hx + 0.25, z, y + h - 0.5, y + h)
	# focos colgados de la viga (con horquilla) y bandeja de cables por el montante
	for fx: float in [-hx + 0.5, hx - 0.5]:
		_rod(Vector3(fx, y + h - 0.5, z + 0.25), Vector3(fx, y + h - 0.72, z + 0.3), 0.03, "graphite")
		_k.cyl(_w(fx, y + h - 0.82, z + 0.36), 0.13, 0.3, "graphite", false, Basis(Vector3.RIGHT, -1.1), 10)
		_k.cyl(_w(fx, y + h - 0.88, z + 0.49), 0.11, 0.02, "lamp_glow", false, Basis(Vector3.RIGHT, -1.1), 10)
	_bx(hx + 0.28, hx + 0.36, y + 0.35, y + h - 0.5, z - 0.08, z + 0.08, "graphite")
	for sx: float in [-1.0, 1.0]:
		_bx(sx * hx - 0.46, sx * hx + 0.46, y + 0.35, y + 0.42, z - 0.46, z + 0.46, "hazard")
	var pw := w + 0.4
	_bx(-pw * 0.5 - 0.1, pw * 0.5 + 0.1, y + h - 1.55, y + h - 0.45, z - 0.08, z + 0.02, "graphite")
	_bx(-pw * 0.5, pw * 0.5, y + h - 1.47, y + h - 0.53, z + 0.02, z + 0.035, "glass")
	_bx(-pw * 0.5, pw * 0.5, y + h - 1.55, y + h - 1.49, z + 0.02, z + 0.06, "lamp_glow")
	var col := Color("3ef08a") if kind == "cp" else (Color("ffd21f") if kind == "start" else Color("ff5a8a"))
	_label(text, Vector3(0, y + h - 1.0, z + 0.075), 112, 0.0068, col)
	# cronómetro en el montante derecho (lo actualiza ChallengePark)
	_bx(hx - 0.42, hx + 0.42, y + 2.0, y + 2.5, z + 0.3, z + 0.36, "graphite")
	var clk := _label("00:00.00", Vector3(hx, y + 2.25, z + 0.37), 64, 0.006, Color("ff4040"), 0.0, 90.0)
	_park.clocks.append(clk)
	if kind == "finish":
		for i in 10:
			var x := -w * 0.5 + w * i / 10.0
			_bx(x, x + w / 10.0, y + h - 0.45, y + h - 0.25, z - 0.03, z + 0.03, "graphite" if i % 2 == 0 else "cont_w")

## Panel numerado de un obstáculo, en un poste fuera del carril
static func _sign(z: float, n: int, text: String) -> void:
	var y := ChallengePark.TOP
	var x := 2.75
	_k.cyl(_w(x, y + 1.1, z), 0.05, 2.2, "steel", false, Basis(), 6)
	_bx(x - 0.55, x + 0.55, y + 1.65, y + 2.45, z - 0.03, z + 0.03, "graphite")
	_bx(x - 0.55, x - 0.05, y + 1.65, y + 2.45, z + 0.03, z + 0.04, T.key)
	_label(str(n), Vector3(x - 0.3, y + 2.05, z + 0.045), 96, 0.006, Color(1, 1, 1), 0.0, 90.0)
	_label(text, Vector3(x + 0.25, y + 2.05, z + 0.045), 34, 0.0045, Color(1, 1, 1), 0.0, 60.0)

## Torre de celosía (2a x 2a). Las pequeñas (pórticos, anillas) son celosía de escenario: tubos
## redondos, cordones dobles, nudos con placa y zapata atornillada. Las grandes (a >= 1) son torres
## industriales: montantes en perfil H, cartelas en cada nudo, arriostrado en X, escalera de gato con
## jaula, descansillos con barandilla cada ~9 m y basamento con pernos.
static func _truss_tower(x: float, z: float, y0: float, h: float, a := 0.25, mat := "") -> void:
	var m: String = T.truss if mat == "" else mat
	var big := a >= 1.0
	# zapata con pernos
	var bp := a + (0.6 if big else 0.15)
	_bx(x - bp, x + bp, y0, y0 + (0.1 if big else 0.05), z - bp, z + bp, "steel", false, 0.02)
	for dx: float in [-a, a]:
		for dz: float in [-a, a]:
			for k in 4:
				var ox := (0.12 if big else 0.05) * (1.0 if k % 2 == 0 else -1.0)
				var oz := (0.12 if big else 0.05) * (1.0 if k < 2 else -1.0)
				_k.cyl(_w(x + dx + ox, y0 + 0.12, z + dz + oz), 0.025 if big else 0.012, 0.08, "steel", false, Basis(), 6)
	var n := maxi(1, int(h / (a * 2.8 if big else a * 3.2)))
	var seg := (h - 0.4) / n
	if big:
		var fw := 0.34
		for dx: float in [-a, a]:
			for dz: float in [-a, a]:
				# perfil H: alma + dos alas
				_bx(x + dx - 0.03, x + dx + 0.03, y0 + 0.1, y0 + h, z + dz - fw * 0.5, z + dz + fw * 0.5, m)
				_bx(x + dx - fw * 0.5, x + dx + fw * 0.5, y0 + 0.1, y0 + h, z + dz - fw * 0.5, z + dz - fw * 0.5 + 0.04, m)
				_bx(x + dx - fw * 0.5, x + dx + fw * 0.5, y0 + 0.1, y0 + h, z + dz + fw * 0.5 - 0.04, z + dz + fw * 0.5, m)
		for i in n + 1:
			var yy := y0 + 0.35 + i * seg
			for dz: float in [-a, a]:
				_bx(x - a, x + a, yy - 0.1, yy + 0.1, z + dz - 0.05, z + dz + 0.05, m)
			for dx: float in [-a, a]:
				_bx(x + dx - 0.05, x + dx + 0.05, yy - 0.1, yy + 0.1, z - a, z + a, m)
			for dx: float in [-a, a]:     # cartelas en los nudos
				for dz: float in [-a, a]:
					_bx(x + dx - 0.24, x + dx + 0.24, yy - 0.24, yy + 0.24, z + dz - 0.012, z + dz + 0.012, "steel")
			if i == n:
				break
			for dz: float in [-a, a]:     # cruces de San Andrés
				_rod(Vector3(x - a, yy, z + dz), Vector3(x + a, yy + seg, z + dz), 0.11, m)
				_rod(Vector3(x + a, yy, z + dz), Vector3(x - a, yy + seg, z + dz), 0.11, m)
			for dx: float in [-a, a]:
				_rod(Vector3(x + dx, yy, z - a), Vector3(x + dx, yy + seg, z + a), 0.11, m)
				_rod(Vector3(x + dx, yy, z + a), Vector3(x + dx, yy + seg, z - a), 0.11, m)
		# escalera de gato con jaula por la cara exterior (+x lejos del campo: -x si x > 0)
		var sx := -signf(x) if absf(x) > 0.1 else 1.0
		var lx := x - sx * (a + 0.35)
		for dz: float in [-0.25, 0.25]:
			_bx(lx - 0.025, lx + 0.025, y0 + 0.1, y0 + h, z + dz - 0.025, z + dz + 0.025, "steel")
		var r := y0 + 0.4
		while r < y0 + h - 0.2:
			_k.cyl(_w(lx, r, z), 0.016, 0.5, "steel", false, Basis(Vector3.RIGHT, PI * 0.5), 5)
			r += 0.3
		var cg := y0 + 2.6
		while cg < y0 + h:
			_k.cyl(_w(lx - sx * 0.35, cg, z), 0.38, 0.04, "steel", false, Basis(), 10)
			cg += 1.2
		for k in 3:
			var cz: float = z + [-0.33, 0.0, 0.33][k]
			_bx(lx - sx * 0.35 - 0.02 + sx * (0.36 if k == 1 else 0.2), lx - sx * 0.35 + 0.02 + sx * (0.36 if k == 1 else 0.2), y0 + 2.6, y0 + h, cz - 0.02, cz + 0.02, "steel")
		# descansillos con barandilla
		var pl := y0 + 9.0
		while pl < y0 + h - 2.0:
			_bx(x - a - 0.9, x + a + 0.9, pl - 0.06, pl, z - a - 0.9, z + a + 0.9, "grating")
			_bx(x - a - 0.9, x + a + 0.9, pl - 0.2, pl - 0.06, z - a - 0.92, z - a - 0.86, "hazard")
			for dz: float in [-a - 0.88, a + 0.88]:
				_rod(Vector3(x - a - 0.9, pl + 1.05, z + dz), Vector3(x + a + 0.9, pl + 1.05, z + dz), 0.05, "sport_yellow")
				_rod(Vector3(x - a - 0.9, pl + 0.55, z + dz), Vector3(x + a + 0.9, pl + 0.55, z + dz), 0.035, "sport_yellow")
				for px: float in [x - a - 0.88, x, x + a + 0.88]:
					_rod(Vector3(px, pl, z + dz), Vector3(px, pl + 1.05, z + dz), 0.045, "sport_yellow")
			pl += 9.0
		return
	# celosía de escenario: cordones de tubo, travesaños y diagonales alternas, nudos con placa
	var tk := 0.06
	for dx: float in [-a, a]:
		for dz: float in [-a, a]:
			_k.cyl(_w(x + dx, y0 + h * 0.5, z + dz), tk * 0.5, h, m, false, Basis(), 8)
	for i in n + 1:
		var yy := y0 + 0.35 + i * seg
		for dx: float in [-a, a]:
			for dz: float in [-a, a]:
				_k.cyl(_w(x + dx, yy, z + dz), tk * 0.75, 0.1, "steel", false, Basis(), 8)
		if i == n:
			break
		var sgn := 1.0 if i % 2 == 0 else -1.0
		for dz: float in [-a, a]:
			_rod(Vector3(x - a, yy, z + dz), Vector3(x + a, yy, z + dz), 0.035, m)
			_rod(Vector3(x - a * sgn, yy, z + dz), Vector3(x + a * sgn, yy + seg, z + dz), 0.03, m)
		for dx: float in [-a, a]:
			_rod(Vector3(x + dx, yy, z - a), Vector3(x + dx, yy, z + a), 0.035, m)
			_rod(Vector3(x + dx, yy, z - a * sgn), Vector3(x + dx, yy + seg, z + a * sgn), 0.03, m)

## Viga de celosía horizontal a lo largo de x
static func _truss_beam(x0: float, x1: float, z: float, y0: float, y1: float) -> void:
	var m: String = T.truss
	for yy: float in [y0 + 0.03, y1 - 0.03]:
		for dz: float in [-0.22, 0.22]:
			_k.cyl(_w((x0 + x1) * 0.5, yy, z + dz), 0.03, x1 - x0, m, false, Basis(Vector3.BACK, PI * 0.5), 8)
	var n := maxi(1, int((x1 - x0) / 0.55))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		for dz: float in [-0.22, 0.22]:
			_k.cyl(_w(x, (y0 + y1) * 0.5, z + dz), 0.018, y1 - y0, m, false, Basis(), 6)
			if i < n:
				var xn := lerpf(x0, x1, float(i + 1) / n)
				if i % 2 == 0:
					_rod(Vector3(x, y0, z + dz), Vector3(xn, y1, z + dz), 0.03, m)
				else:
					_rod(Vector3(x, y1, z + dz), Vector3(xn, y0, z + dz), 0.03, m)

## Plataforma de meta: podio, pantalla gigante con cronómetro y focos
static func _finish_deck(z_end: float) -> void:
	var y := ChallengePark.TOP
	var z0 := z_end - 9.0
	_bx(-8.0, 8.0, y - 0.4, y, z0, z_end, T.deck, true, 0.04)
	_bx(-8.0, 8.0, y - 0.62, y - 0.4, z0 + 0.05, z_end - 0.05, "steel")
	for x: float in [-7.2, -2.4, 2.4, 7.2]:
		for z: float in [z0 + 0.8, z_end - 0.8]:
			_pier(x, z, y - 0.62, 0.4)
	for sx: float in [-1.0, 1.0]:
		_railing(sx * 7.85, z_end - 0.3, z0 + 0.3, y, 1.05)
	_railing_x(z0 + 0.15, -7.8, 7.8, y, 1.05)
	for k in 3:
		var hx: float = [0.0, -1.3, 1.3][k]
		var hh: float = [0.75, 0.5, 0.32][k]
		_bx(hx - 0.62, hx + 0.62, y, y + hh, z0 + 2.0, z0 + 3.2, ["sport_yellow", "cont_w", "sport_orange"][k], true, 0.03)
		_label(str(k + 1), Vector3(hx, y + hh * 0.5, z0 + 3.21), 64, 0.006, Color(0.1, 0.1, 0.12), 0.0, 40.0)
	for sx: float in [-1.0, 1.0]:
		_bx(sx * 3.6 - 0.25, sx * 3.6 + 0.25, y, y + 6.0, z0 + 0.6, z0 + 1.1, "graphite", true, 0.03)
	_bx(-4.4, 4.4, y + 3.6, y + 8.4, z0 + 0.6, z0 + 1.1, "graphite", true, 0.03)
	_bx(-4.1, 4.1, y + 3.85, y + 8.15, z0 + 1.1, z0 + 1.14, "glass")
	_bx(-4.1, 4.1, y + 3.7, y + 3.8, z0 + 1.1, z0 + 1.16, "lamp_glow")
	_label("PARQUE EXTREMO", Vector3(0, y + 7.4, z0 + 1.16), 120, 0.007, Color(1, 1, 1), 0.0, 300.0)
	_label(String(_park.def.title).replace("\n", " "), Vector3(0, y + 6.3, z0 + 1.16), 140, 0.008, Color("ffd21f"), 0.0, 300.0)
	var clk := _label("00:00.00", Vector3(0, y + 4.8, z0 + 1.16), 150, 0.008, Color("ff4040"), 0.0, 300.0)
	_park.clocks.append(clk)
	for p: Vector2 in [Vector2(-7.4, z0 + 1.0), Vector2(7.4, z0 + 1.0), Vector2(-7.4, z_end - 1.0), Vector2(7.4, z_end - 1.0)]:
		_flood(p.x, p.y, y)

# ------------------------------------------------------------------ equipamiento de competición

static func _buoys(z0: float, z1: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := sx * 6.5
		var z := z0
		var prev := Vector3.ZERO
		var i := 0
		while z > z1:
			var big := i % 3 == 0
			var r := 0.36 if big else 0.22
			_k.cyl(_w(x, ChallengePark.SEA_Y + 0.1, z), r, 0.5 if big else 0.32, T.buoy if big else "cont_w", false, Basis(), 10)
			if big:
				_k.cyl(_w(x, ChallengePark.SEA_Y + 0.55, z), 0.05, 0.6, "graphite", false, Basis(), 6)
				_foam.append(Vector3(x, ChallengePark.SEA_Y, z))
			var p := _w(x, ChallengePark.SEA_Y + 0.22, z)
			if i > 0:
				_k.pipe(prev, p, 0.02, "cont_w", false)
			prev = p
			z -= 2.2
			i += 1

## Cámara de retransmisión en trípode, con operador
static func _tv_camera(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for k in 3:
		var a := TAU * k / 3.0
		_rod(p + Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), p + Vector3(0, 1.3, 0), 0.04, "graphite")
	var head := p + Vector3(0, 1.45, 0)
	_k.box_basis(_w(head.x, head.y, head.z), Vector3(0.32, 0.34, 0.6), b, "graphite", false)
	_k.cyl(_w(head.x, head.y, head.z) + b * Vector3(0, 0.02, -0.42), 0.11, 0.3, "steel", false, b * Basis(Vector3.RIGHT, PI * 0.5), 10)
	_k.box_basis(_w(head.x, head.y + 0.26, head.z) + b * Vector3(0.18, 0, 0.05), Vector3(0.2, 0.14, 0.02), b, "glass", false)
	var op := p + b * Vector3(0, 0, 0.75)
	_k.cyl(_w(op.x, op.y + 0.45, op.z), 0.12, 0.9, "graphite", false, Basis(), 8)
	_k.cyl(_w(op.x, op.y + 1.25, op.z), 0.2, 0.7, "mat_grey", false, Basis(), 8)
	_k.cyl(_w(op.x, op.y + 1.72, op.z), 0.12, 0.24, "stucco_o", false, Basis(), 8)
	_k.cyl(_w(op.x, op.y + 1.86, op.z), 0.13, 0.06, "graphite", false, Basis(), 8)

## Grúa de cámara (jib) en la meta
static func _jib(p: Vector3) -> void:
	_bx(p.x - 0.6, p.x + 0.6, p.y, p.y + 0.2, p.z - 0.6, p.z + 0.6, "graphite")
	_k.cyl(_w(p.x, p.y + 1.1, p.z), 0.12, 1.8, "steel", false, Basis(), 8)
	var a := p + Vector3(0, 2.0, 0)
	var tip := a + Vector3(-3.6, 2.2, -1.5)
	_rod(a + Vector3(1.4, -0.85, 0.6), tip, 0.1, "steel")
	_k.box_basis(_w(a.x + 1.5, a.y - 0.95, a.z + 0.65), Vector3(0.5, 0.4, 0.4), Basis(), "graphite", false)
	_k.box_basis(_w(tip.x, tip.y - 0.25, tip.z), Vector3(0.3, 0.3, 0.5), Basis(Vector3.UP, 0.4), "graphite", false)

## Espuma blanca alrededor de pilotes, boyas y rocas (una MultiMesh: una llamada de dibujo)
static func _foam_rings() -> void:
	if _foam.is_empty():
		return
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = load("res://assets/textures/world/cloud.png")
	m.albedo_color = Color(1, 1, 1, 0.75)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = _foam.size()
	for i in _foam.size():
		var p: Vector3 = _foam[i]
		var s := 0.9 + fmod(i * 0.37, 0.5)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3(s, 1, s)), _w(p.x, p.y + 0.12, p.z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	_park.add_child(mi)

# ------------------------------------------------------------------ público

## Público: dos MultiMesh (cuerpos de colores y cabezas). `pos` = pies (local); sentados o de pie.
static func _crowd(pos: Array, standing := false) -> void:
	if pos.is_empty():
		return
	var body := CapsuleMesh.new()
	body.radius = 0.2
	body.height = 0.78 if not standing else 1.4
	body.radial_segments = 8
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.12
	head.height = 0.24
	head.radial_segments = 8
	head.rings = 4
	var shirts := [Color("b8473f"), Color("3b5f9e"), Color("c9a64a"), Color("dcdad2"), Color("4a7d5c"), Color("26282e"), Color("c07440"), Color("6a5a8a"), Color("8a8f96"), Color("e5e2da")]
	var skins := [Color("f1c7a5"), Color("d9a37a"), Color("a86d45"), Color("6b4226")]
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = body if part == 0 else head
		mm.instance_count = pos.size()
		for i in pos.size():
			var p: Vector3 = pos[i]
			var bh := 0.39 if not standing else 0.7
			var hh := 0.9 if not standing else 1.55
			var off := Vector3(0, bh, 0) if part == 0 else Vector3(0, hh, 0)
			mm.set_instance_transform(i, Transform3D(Basis(), _w(p.x, p.y, p.z) + off))
			mm.set_instance_color(i, shirts[(i * 7 + i / 3) % shirts.size()] if part == 0 else skins[(i * 5) % skins.size()])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 170.0
		_park.add_child(mi)

## Público de pie a lo largo de una línea (barandillas, pasarelas, miradores)
static func _crowd_line(a: Vector3, b: Vector3, step: float, rows := 1, row_dir := Vector3(1, 0, 0)) -> void:
	var pos: Array = []
	var n := int(a.distance_to(b) / step)
	for r in rows:
		for i in n:
			if (i * 7 + r * 3) % 5 == 0:
				continue
			pos.append(a.lerp(b, (i + 0.5) / n) + row_dir * (r * 0.6) + Vector3(fmod(i * 0.31, 0.2) - 0.1, 0, 0))
	_crowd(pos, true)

## Grada cubierta junto al campo: gradas con pasillos, asientos, cubierta con cerchas, focos,
## videomarcador, vallas publicitarias, escalera de acceso y público
static func _grandstand(z0: float, z1: float, x0 := 9.0, x1 := 17.0, floating := true) -> void:
	var y := 0.25
	if floating:
		_bx(x0, x1, ChallengePark.SEA_Y - 0.6, y, z1, z0, "cont_w", true, 0.06)
		_bx(x0 - 0.05, x1 + 0.05, ChallengePark.SEA_Y - 0.6, ChallengePark.SEA_Y + 0.05, z1 - 0.05, z0 + 0.05, "sport_blue")
	else:
		_bx(x0, x1, ChallengePark.SEA_Y - 2.0, y, z1, z0, "arena_conc", true, 0.06)
	var rows := 7
	var seats: Array = []
	for r in rows:
		var xa := x0 + 1.2 + r * 0.85
		var ya := y + r * 0.42
		_bx(xa, x1 - 0.3, ya, ya + 0.42, z1 + 0.6, z0 - 0.6, "arena_conc", true, 0.02)
		var z := z0 - 0.9
		var k := 0
		while z > z1 + 0.9:
			if k % 14 == 6:              # pasillo con peldaños
				_bx(xa - 0.1, xa + 0.85, ya + 0.42, ya + 0.47, z - 0.5, z + 0.05, "steel")
				z -= 0.55
				k += 1
				continue
			var m: String = ["mat_red", "mat_blue", "sport_yellow"][(k / 4 + r) % 3]
			_bx(xa + 0.12, xa + 0.5, ya + 0.42, ya + 0.62, z - 0.42, z, m)
			_bx(xa + 0.45, xa + 0.53, ya + 0.42, ya + 0.95, z - 0.42, z, m)
			if (k * 5 + r * 3) % 10 < 7:
				seats.append(Vector3(xa + 0.32, ya + 0.62, z - 0.21))
			z -= 0.55
			k += 1
	_crowd(seats)
	# cubierta: pilares, cerchas inclinadas, paneles alternos (lona y lucernario) y correas
	var ytop := y + rows * 0.42 + 2.8
	var zz := z0 - 1.0
	while zz > z1:
		_bx(x1 - 0.35, x1 - 0.1, y, ytop, zz - 0.12, zz + 0.12, "steel")
		_rod(Vector3(x1 - 0.2, ytop, zz), Vector3(x0 + 0.6, ytop - 1.3, zz), 0.16, "steel")
		_rod(Vector3(x1 - 0.2, ytop + 0.6, zz), Vector3(x0 + 0.6, ytop - 0.85, zz), 0.1, "steel")
		_rod(Vector3(x1 - 0.2, ytop + 0.6, zz), Vector3(x1 - 0.2, ytop, zz), 0.1, "steel")
		_rod(Vector3(x0 + 3.5, ytop - 0.55, zz), Vector3(x0 + 3.5, ytop + 0.0, zz), 0.08, "steel")
		zz -= 6.0
	var nz := int((z0 - z1) / 3.0)
	for i in nz:
		var za := z0 - 0.2 - i * 3.0
		var mat := "sport_blue" if i % 2 == 0 else "glass_w"
		_k.box_basis(_w((x0 + x1) * 0.5 + 0.6, ytop - 0.5, za - 1.5), Vector3(x1 - x0 + 0.4, 0.06, 2.96), Basis(Vector3.BACK, -0.17), mat, false)
	for xr: float in [x0 + 1.5, x0 + 4.5, x1 - 1.0]:
		var yr := ytop - 0.5 + ((x0 + x1) * 0.5 + 0.6 - xr) * tan(0.17) + 0.06
		_bx(xr - 0.06, xr + 0.06, yr, yr + 0.12, z1 + 0.5, z0 - 0.5, "steel")
	var zl := z0 - 3.0
	while zl > z1 + 2.0:
		_bx(x0 + 0.3, x0 + 0.8, ytop - 1.55, ytop - 1.35, zl - 0.3, zl + 0.3, "graphite")
		_bx(x0 + 0.25, x0 + 0.3, ytop - 1.53, ytop - 1.37, zl - 0.26, zl + 0.26, "lamp_glow")
		zl -= 6.0
	var z := z0 - 0.5
	var k := 0
	while z > z1 + 3.5:
		_bx(x0 + 0.05, x0 + 0.15, y, y + 0.9, z - 3.0, z, "graphite")
		_bx(x0 - 0.01, x0 + 0.05, y + 0.08, y + 0.82, z - 2.9, z - 0.1, ["sport_blue", "sport_yellow", "mat_red", "sport_orange"][k % 4])
		var ad := _label(["FREERUN", "PARQUE EXTREMO", "NOVA DREAMS", "DESAFÍOS"][k % 4], Vector3(x0 - 0.02, y + 0.45, z - 1.5), 64,
			0.0065, Color(0.06, 0.06, 0.1) if k % 4 == 1 else Color(1, 1, 1), -PI * 0.5, 120.0)
		ad.outline_size = 0
		z -= 3.2
		k += 1
	# fachada trasera: pilares, franja de patrocinio, ventanales de los accesos y canalón
	var zc := z0 - 0.5
	while zc > z1 + 0.5:
		_bx(x1 - 0.1, x1 + 0.25, y, ytop, zc - 0.2, zc + 0.2, "graphite", false, 0.02)
		zc -= 4.0
	_bx(x1 - 0.05, x1 + 0.05, y + 0.4, y + 2.2, z1 + 0.6, z0 - 0.6, "glass_w")
	_bx(x1 + 0.0, x1 + 0.12, y + 2.3, y + 3.1, z1 + 0.4, z0 - 0.4, T.key)
	_label("TRIBUNA  ·  PARQUE EXTREMO", Vector3(x1 + 0.13, y + 2.7, (z0 + z1) * 0.5), 96, 0.01, Color(1, 1, 1), PI * 0.5, 200.0)
	_bx(x0 + 0.2, x0 + 0.6, ytop - 1.0, ytop - 0.75, z1 + 0.2, z0 - 0.2, T.key)
	_bx(x0 + 0.18, x0 + 0.22, ytop - 0.98, ytop - 0.92, z1 + 0.2, z0 - 0.2, "lamp_glow")
	_k.cyl(_w(x0 + 0.4, ytop - 0.66, (z0 + z1) * 0.5), 0.09, z0 - z1 - 0.6, "steel", false, Basis(Vector3.RIGHT, PI * 0.5), 8)
	# videomarcador en la cabecera de la grada
	_bx(x0 + 1.5, x1 - 0.5, ytop + 0.2, ytop + 3.4, z1 + 0.2, z1 + 0.5, "graphite", false, 0.04)
	_bx(x0 + 1.7, x1 - 0.7, ytop + 0.4, ytop + 3.2, z1 + 0.5, z1 + 0.53, "glass")
	_label("EN DIRECTO", Vector3((x0 + x1) * 0.5 + 0.5, ytop + 2.6, z1 + 0.55), 72, 0.008, Color("ff4040"), 0.0, 260.0)
	var clk := _label("00:00.00", Vector3((x0 + x1) * 0.5 + 0.5, ytop + 1.4, z1 + 0.55), 120, 0.009, Color(1, 1, 1), 0.0, 260.0)
	_park.clocks.append(clk)
	_k.stairs(_w(x1 - 0.2, y, z0 - 0.3), Vector3(0, 0, 1), 2.4, 1.6, 1.2, "grating")
	_flood(x1 - 0.2, z0 - 0.4, y)
	_flood(x1 - 0.2, z1 + 0.4, y)

# ------------------------------------------------------------------ formas naturales

static var _seed := 0.0

## Roca natural (masa con ruido, normales suaves): `r` semiejes, medio hundida si se quiere
static func _boulder(p: Vector3, r: Vector3, mat := "rock") -> void:
	_seed += 1.37
	_k.blob(_w(p.x, p.y, p.z), r, mat, _seed, 0.3, 7 if maxf(r.x, r.z) < 3.0 else 9, 11 if maxf(r.x, r.z) < 3.0 else 15)

## Grupo de rocas apiladas con musgo arriba (orillas, escollera, acantilados)
static func _rock_cluster(p: Vector3, size: float, mossy := false) -> void:
	_boulder(p, Vector3(size, size * 0.62, size * 0.85), "rock_d" if mossy else "rock")
	_boulder(p + Vector3(size * 0.7, -size * 0.15, size * 0.35), Vector3(size * 0.6, size * 0.45, size * 0.55), "rock_d")
	_boulder(p + Vector3(-size * 0.55, -size * 0.2, -size * 0.4), Vector3(size * 0.5, size * 0.38, size * 0.6), "rock")
	if mossy:
		_k.blob(_w(p.x, p.y + size * 0.42, p.z), Vector3(size * 0.75, size * 0.22, size * 0.65), "moss", _seed + 0.5, 0.35, 6, 12)
	_foam.append(Vector3(p.x, ChallengePark.SEA_Y, p.z))

## Árbol de selva: tronco que se estrecha y se curva, raíces de contrafuerte, ramas que se abren
## hacia arriba, copas en racimos de masas de hojas de dos verdes y lianas que cuelgan.
static func _jungle_tree(x: float, z: float, y0: float, h: float, rng: RandomNumberGenerator) -> void:
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	var pts: Array = []
	var rads: Array = []
	var nseg := 8
	for i in nseg + 1:
		var t := float(i) / nseg
		var bend := lean * (t * t) * h * 0.12 + Vector3(sin(t * 5.0 + x) * 0.25, 0, cos(t * 4.0 + z) * 0.25)
		pts.append(_w(x, y0 - 0.3 + t * h, z) + bend)
		rads.append(lerpf(1.0, 0.32, pow(t, 0.8)) + (0.55 if i == 0 else (0.2 if i == 1 else 0.0)))
	_k.tube(pts, rads, "bark", 8)
	# raíces de contrafuerte (aletas que bajan arqueadas hasta el suelo)
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf()
		var d := Vector3(cos(a), 0, sin(a))
		_k.tube([_w(x, y0 + 2.4, z) + d * 0.5, _w(x, y0 + 1.2, z) + d * 1.6, _w(x, y0 + 0.2, z) + d * 2.6, _w(x, y0 - 0.3, z) + d * 3.2],
			[0.45, 0.4, 0.28, 0.14], "bark", 7)
	# ramas y copas
	var top: Vector3 = pts[nseg]
	var nb := rng.randi_range(4, 6)
	for b in nb:
		var t := lerpf(0.5, 0.88, float(b) / maxf(nb - 1, 1))
		var base: Vector3 = (pts[int(t * nseg)] as Vector3).lerp(pts[mini(int(t * nseg) + 1, nseg)], fmod(t * nseg, 1.0))
		var a := TAU * b / nb + rng.randf_range(-0.4, 0.4)
		var d := Vector3(cos(a), 0, sin(a))
		var L := rng.randf_range(3.2, 5.6) * (1.15 - t * 0.4)
		var p1 := base + d * L * 0.4 + Vector3(0, L * 0.35, 0)
		var p2 := base + d * L * 0.8 + Vector3(0, L * 0.62, 0)
		var p3 := base + d * L + Vector3(0, L * 0.7, 0)
		var r0 := lerpf(0.4, 0.2, t)
		_k.tube([base, p1, p2, p3], [r0, r0 * 0.7, r0 * 0.45, r0 * 0.25], "bark", 7)
		# racimo de hojas en la punta
		var cs := rng.randf_range(2.2, 3.2)
		_seed += 0.9
		_k.blob(p3 + Vector3(0, cs * 0.2, 0), Vector3(cs, cs * 0.55, cs * 0.9), "jungle_leaf", _seed, 0.38, 6, 11)
		_k.blob(p3 + d * cs * 0.5 + Vector3(0, cs * 0.35, 0), Vector3(cs * 0.7, cs * 0.42, cs * 0.65), "jungle_leaf_l", _seed + 3.0, 0.4, 5, 9)
		_k.blob(p2 - d * 0.4 + Vector3(0, cs * 0.05, 0), Vector3(cs * 0.6, cs * 0.35, cs * 0.6), "jungle_leaf", _seed + 7.0, 0.4, 5, 9)
		# liana colgando desde la rama
		if b % 2 == 0:
			var lp := p2
			var drop := rng.randf_range(0.5, 0.8) * (lp.y - _w(0, y0, 0).y)
			_k.tube([lp, lp + d * 0.3 + Vector3(0, -drop * 0.35, 0), lp + d * 0.5 + Vector3(0.2, -drop * 0.7, 0), lp + d * 0.55 + Vector3(0.1, -drop, 0)],
				[0.06, 0.05, 0.045, 0.035], "moss", 5)
	_seed += 1.1
	_k.blob(top + Vector3(0, 1.4, 0), Vector3(4.2, 2.4, 4.0), "jungle_leaf", _seed, 0.35, 8, 15)
	_k.blob(top + Vector3(1.4, 2.4, -0.8), Vector3(2.6, 1.6, 2.4), "jungle_leaf_l", _seed + 2.0, 0.4, 7, 12)

## Planta de sotobosque: helecho / hoja grande (masas aplastadas en abanico) y matas bajas
static func _understory(x: float, z: float, y0: float, s: float, k: int) -> void:
	_seed += 0.7
	if k % 3 == 0:
		for f in 5:
			var a := TAU * f / 5.0 + _seed
			var d := Vector3(cos(a), 0, sin(a))
			_k.tube([_w(x, y0, z), _w(x, y0 + s * 0.5, z) + d * s * 0.5, _w(x, y0 + s * 0.35, z) + d * s * 1.1], [0.03, 0.025, 0.02], "pine", 4)
			_k.blob(_w(x, y0 + s * 0.42, z) + d * s * 0.85, Vector3(s * 0.45, s * 0.07, s * 0.22), "jungle_leaf_l", _seed + f, 0.25, 4, 8)
	else:
		_k.blob(_w(x, y0 + s * 0.3, z), Vector3(s, s * 0.55, s * 0.9), "jungle_leaf" if k % 2 else "foliage", _seed, 0.4, 6, 11)
		_k.blob(_w(x + s * 0.6, y0 + s * 0.2, z - s * 0.3), Vector3(s * 0.6, s * 0.4, s * 0.55), "jungle_leaf_l", _seed + 1.0, 0.4, 5, 10)

# ------------------------------------------------------------------ LOS MOLINOS

## Puerto con dique, tres aerogeneradores gigantes, sala de máquinas con chimenea y grada
static func _molinos(z0: float, z1: float) -> void:
	_breakwater(z0, z1)
	var base := ChallengePark.SEA_Y + 1.6
	var zs := [lerpf(z0, z1, 0.12), lerpf(z0, z1, 0.5), lerpf(z0, z1, 0.88)]
	for i in 3:
		_windmill(-21.5, float(zs[i]), base, 20.0 + i * 2.0, i)
	var zm: float = lerpf(z0, z1, 0.31)
	_bx(-24.5, -17.8, base, base + 5.0, zm - 4.0, zm + 4.0, "brick", false, 0.05)
	_bx(-24.8, -17.5, base + 5.0, base + 5.4, zm - 4.3, zm + 4.3, "graphite", false, 0.04)
	for k in 3:
		_bx(-17.85, -17.75, base + 1.2, base + 4.0, zm - 3.0 + k * 2.2, zm - 1.6 + k * 2.2, "glass_w")
		_bx(-17.78, -17.7, base + 2.55, base + 2.65, zm - 3.0 + k * 2.2, zm - 1.6 + k * 2.2, "graphite")
	_bx(-17.85, -17.7, base, base + 2.4, zm + 2.6, zm + 3.6, "metal_r")
	_label("SALA DE MÁQUINAS", Vector3(-17.68, base + 4.5, zm), 64, 0.008, Color(1, 1, 1), PI * 0.5, 120.0)
	_k.cyl(_w(-22.8, base + 9.0, zm + 2.5), 0.55, 8.0, "brick", false, Basis(), 12)
	_k.cyl(_w(-22.8, base + 13.1, zm + 2.5), 0.65, 0.3, "graphite", false, Basis(), 12)
	for k in 2:
		_k.cyl(_w(-15.6, base + 1.4, zm - 2.0 + k * 3.0), 1.1, 2.8, "metal_y", false, Basis(), 14)
		_k.cyl(_w(-15.6, base + 2.85, zm - 2.0 + k * 3.0), 1.15, 0.1, "graphite", false, Basis(), 14)
	_smoke(_w(-22.8, base + 13.4, zm + 2.5))
	for h in _park.hazards:
		var hz: float = 0.0
		if h.has("z"):
			hz = float(h.z)
		elif h.has("c"):
			hz = h.c.z
		else:
			hz = h.piv.z
		_k.pipe(_w(-17.6, ChallengePark.SEA_Y + 0.15, hz), _w(-3.0, ChallengePark.SEA_Y + 0.15, hz), 0.2, "steel", false)
		for xx: float in [-15.0, -11.0, -7.0, -3.4]:
			_k.cyl(_w(xx, ChallengePark.SEA_Y + 0.15, hz), 0.27, 0.22, "metal_y", false, Basis(Vector3.BACK, PI * 0.5), 10)
	_grandstand(z0 - 6.0, z1 + 8.0)
	_crowd_line(Vector3(-18.2, base, z0 + 6.0), Vector3(-18.2, base, z0 - 4.0), 0.75, 2, Vector3(-1, 0, 0))

## Aerogenerador de puerto: zócalo, torre troncocónica por tramos con bridas, puerta, plataforma
## de servicio, góndola con refrigeración y baliza, buje cónico y tres palas perfiladas (se
## estrechan hacia la punta, con borde de ataque y punta roja). Gira con su propio nodo.
static func _windmill(x: float, z: float, base: float, h: float, i: int) -> void:
	_k.cyl(_w(x, base + 0.4, z), 2.3, 0.8, "arena_conc_d", false, Basis(), 16)
	_k.cyl(_w(x, base + 0.9, z), 2.0, 0.2, "arena_conc", false, Basis(), 16)
	for k in 6:
		var r := 1.45 - k * 0.13
		_k.cyl(_w(x, base + 1.0 + (h - 1.0) * (k + 0.5) / 6.0, z), r, (h - 1.0) / 6.0 + 0.02, "stucco_w", false, Basis(), 16)
		_k.cyl(_w(x, base + 1.0 + (h - 1.0) * (k + 1) / 6.0, z), r + 0.04, 0.08, "graphite", false, Basis(), 16)
	_k.cyl(_w(x, base + (h - 1.0) / 6.0 + 0.7, z), 1.43, 0.35, "cont_r", false, Basis(), 16)
	_bx(x + 1.25, x + 1.45, base + 1.0, base + 3.1, z - 0.5, z + 0.5, "metal")
	_bx(x + 1.3, x + 2.4, base + 0.95, base + 1.05, z - 0.8, z + 0.8, "grating")
	var ym := base + h * 0.55
	_k.cyl(_w(x, ym, z), 1.9, 0.12, "grating", false, Basis(), 16)
	for k in 12:
		var a := TAU * k / 12.0
		_k.cyl(_w(x + cos(a) * 1.85, ym + 0.5, z + sin(a) * 1.85), 0.025, 1.0, "steel", false, Basis(), 4)
	_bx(x - 0.9, x + 1.4, base + h, base + h + 0.5, z - 0.6, z + 0.6, "cont_w", false, 0.12)
	_k.blob(_w(x + 0.25, base + h + 0.7, z), Vector3(1.55, 0.72, 0.8), "cont_w", 21.0 + i, 0.04, 8, 14)
	for k in 4:
		_bx(x - 1.15, x - 0.65, base + h + 0.25 + k * 0.22, base + h + 0.35 + k * 0.22, z - 0.8, z + 0.8, "graphite")
	_bx(x - 0.4, x + 0.4, base + h + 1.3, base + h + 1.45, z - 0.3, z + 0.3, "steel")
	_k.cyl(_w(x + 0.6, base + h + 1.55, z), 0.08, 0.2, "mat_red", false, Basis(), 8)
	var rotor := Node3D.new()
	rotor.position = _w(x + 1.95, base + h + 0.65, z)
	rotor.scale = Vector3.ONE * 1.45
	_park.add_child(rotor)
	_park.spinners.append([rotor, Vector3.RIGHT, 0.32 + i * 0.05, i * 0.7])
	var hub := CylinderMesh.new()
	hub.top_radius = 0.05
	hub.bottom_radius = 0.62
	hub.height = 1.0
	hub.radial_segments = 16
	_park.add_mesh(rotor, hub, Vector3(0.35, 0, 0), "cont_w", Vector3(0, 0, -PI * 0.5))
	for b in 3:
		var arm := Node3D.new()
		arm.rotation.x = TAU * b / 3.0
		rotor.add_child(arm)
		var segs := [[0.9, 2.4, 0.95], [3.3, 2.6, 0.75], [5.8, 2.4, 0.5], [7.9, 1.8, 0.3]]
		for sg in segs:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.14, float(sg[1]), float(sg[2]))
			_park.add_mesh(arm, bm, Vector3(0.0, float(sg[0]), 0.08), "cont_w")
			var le := BoxMesh.new()
			le.size = Vector3(0.16, float(sg[1]), 0.06)
			_park.add_mesh(arm, le, Vector3(0.0, float(sg[0]), -float(sg[2]) * 0.5 + 0.1), "graphite")
		var tip := BoxMesh.new()
		tip.size = Vector3(0.15, 0.9, 0.3)
		_park.add_mesh(arm, tip, Vector3(0.0, 8.95, 0.08), "cont_r")

## Dique de escollera a la izquierda con paseo, bordillo, barandilla, farolas y norays
static func _breakwater(z0: float, z1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var z := z0 + 8.0
	while z > z1 - 12.0:
		var sz := rng.randf_range(0.8, 2.0)
		_rock_cluster(Vector3(-16.2 + rng.randf_range(-0.9, 0.9), ChallengePark.SEA_Y + rng.randf_range(-0.2, 0.5), z), sz)
		if rng.randf() < 0.55:
			_boulder(Vector3(-17.4 + rng.randf_range(-0.5, 0.5), ChallengePark.SEA_Y + 1.2 + sz * 0.3, z + rng.randf_range(-1.0, 1.0)),
				Vector3(sz * 0.7, sz * 0.45, sz * 0.6), "rock" if rng.randf() < 0.6 else "rock_d")
		_rock_cluster(Vector3(-26.6 + rng.randf_range(-0.8, 0.8), ChallengePark.SEA_Y + 0.1, z - 1.2), sz * rng.randf_range(0.7, 1.1))
		z -= rng.randf_range(1.6, 3.2)
	_bx(-25.0, -17.5, ChallengePark.SEA_Y - 0.5, ChallengePark.SEA_Y + 1.6, z1 - 10.0, z0 + 8.0, "arena_conc", false, 0.05)
	_bx(-17.6, -17.4, ChallengePark.SEA_Y + 1.2, ChallengePark.SEA_Y + 1.6, z1 - 10.0, z0 + 8.0, "sport_yellow")
	_railing(-17.6, z0 + 7.8, z1 - 9.8, ChallengePark.SEA_Y + 1.6, 1.0)
	var zz := z0 + 4.0
	while zz > z1 - 8.0:
		_lamp(-17.9, zz, ChallengePark.SEA_Y + 1.6)
		_k.cyl(_w(-18.2, ChallengePark.SEA_Y + 1.85, zz - 6.0), 0.18, 0.5, "graphite", false, Basis(), 8)
		zz -= 12.0

# ------------------------------------------------------------------ ISLAS A LA DERIVA

## Instalaciones oceánicas: plataforma petrolera reconvertida (patas, arriostrados, cubiertas,
## módulos, helipuerto, grúa y antorcha), islote con faro y palmeras, pasarela colgante muy alta
## que cruza el campo y barcazas de espectadores.
static func _deriva(z0: float, z1: float) -> void:
	var zr: float = lerpf(z0, z1, 0.45)
	var x0 := -30.0
	var x1 := -16.0
	var yd := 9.0
	for px: float in [x0 + 1.0, x1 - 1.0]:
		for pz: float in [zr - 9.0, zr + 9.0]:
			_k.cyl(_w(px, (ChallengePark.SEA_Y - 3.0 + yd) * 0.5, pz), 0.9, yd - ChallengePark.SEA_Y + 3.0, "metal_y", false, Basis(), 14)
			_k.cyl(_w(px, ChallengePark.SEA_Y + 0.3, pz), 1.05, 1.2, "graphite", false, Basis(), 14)
			_foam.append(Vector3(px, ChallengePark.SEA_Y, pz))
	for yy: float in [1.5, 5.2]:
		_rod(Vector3(x0 + 1.0, yy, zr - 9.0), Vector3(x0 + 1.0, yy + 3.5, zr + 9.0), 0.3, "metal_y")
		_rod(Vector3(x1 - 1.0, yy, zr - 9.0), Vector3(x1 - 1.0, yy + 3.5, zr + 9.0), 0.3, "metal_y")
		_rod(Vector3(x0 + 1.0, yy, zr + 9.0), Vector3(x1 - 1.0, yy + 3.5, zr + 9.0), 0.3, "metal_y")
		_rod(Vector3(x0 + 1.0, yy, zr - 9.0), Vector3(x1 - 1.0, yy + 3.5, zr - 9.0), 0.3, "metal_y")
	_bx(x0 - 1.0, x1 + 1.0, yd, yd + 0.8, zr - 11.0, zr + 11.0, "graphite", false, 0.06)
	_bx(x0 - 1.0, x1 + 1.0, yd + 0.8, yd + 0.85, zr - 11.0, zr + 11.0, "grating")
	_bx(x0, x0 + 8.0, yd + 0.85, yd + 4.5, zr - 2.0, zr + 9.0, "cont_w", false, 0.05)
	_bx(x0 + 0.5, x0 + 7.5, yd + 4.5, yd + 7.6, zr + 1.0, zr + 8.0, "cont_r", false, 0.05)
	for k in 6:
		_bx(x0 + 7.95, x0 + 8.05, yd + 1.6, yd + 3.2, zr - 1.0 + k * 1.6, zr + k * 1.6, "glass")
	_k.cyl(_w(x1 - 3.5, yd + 1.6, zr - 6.0), 4.6, 0.3, "graphite", false, Basis(), 24)
	_k.cyl(_w(x1 - 3.5, yd + 1.78, zr - 6.0), 4.2, 0.05, "sport_yellow", false, Basis(), 24)
	_k.cyl(_w(x1 - 3.5, yd + 1.8, zr - 6.0), 3.9, 0.05, "graphite", false, Basis(), 24)
	_label("H", Vector3(x1 - 3.5, yd + 1.84, zr - 6.0), 400, 0.012, Color(1, 1, 1), 0.0, 260.0).rotation = Vector3(-PI * 0.5, 0, 0)
	for k in 4:
		_rod(Vector3(x1 - 3.5 + (2.0 if k < 2 else -2.0), yd + 0.85, zr - 6.0 + (2.0 if k % 2 == 0 else -2.0)), Vector3(x1 - 3.5, yd + 1.5, zr - 6.0), 0.18, "metal_y")
	_k.cyl(_w(x0 + 3.0, yd + 10.0, zr - 7.0), 0.5, 19.0, "metal_y", false, Basis(), 10)
	_rod(Vector3(x0 + 3.0, yd + 18.0, zr - 7.0), Vector3(x0 + 18.0, yd + 14.0, zr - 4.0), 0.5, "metal_y")
	_k.pipe(_w(x0 + 17.5, yd + 14.0, zr - 4.1), _w(x0 + 17.5, yd + 5.0, zr - 4.1), 0.03, "graphite", false)
	_bx(x0 + 17.0, x0 + 18.0, yd + 4.2, yd + 5.0, zr - 4.6, zr - 3.6, "sport_orange")
	_flare(_w(x0 + 1.0, yd + 14.0, zr + 10.0))
	_crowd_line(Vector3(x1 + 0.4, yd + 0.85, zr + 10.0), Vector3(x1 + 0.4, yd + 0.85, zr - 1.0), 0.7, 2, Vector3(-1, 0, 0))
	_railing(x1 + 0.9, zr + 10.8, zr - 10.8, yd + 0.85, 1.1)
	# islote natural: macizo rocoso con calas, playa de arena, prado y rocas sueltas en la orilla
	var zi: float = lerpf(z0, z1, 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	var sea := ChallengePark.SEA_Y
	_seed = 40.0
	_k.blob(_w(24.0, sea - 0.6, zi), Vector3(15.5, 1.5, 17.5), "sand", 3.0, 0.18, 7, 20)
	_k.blob(_w(25.0, sea - 1.2, zi + 1.0), Vector3(12.5, 4.6, 14.0), "rock", 8.0, 0.26, 10, 20)
	_k.blob(_w(28.5, sea + 1.0, zi - 4.0), Vector3(6.5, 4.4, 6.0), "rock_d", 12.0, 0.3, 9, 16)
	_k.blob(_w(24.5, sea + 2.2, zi + 1.5), Vector3(9.5, 1.5, 11.0), "grass", 5.0, 0.2, 7, 18)
	for k in 14:
		var a := TAU * k / 14.0 + rng.randf_range(-0.15, 0.15)
		var rr := rng.randf_range(0.9, 1.6)
		_boulder(Vector3(24.0 + cos(a) * 13.6, sea + 0.1, zi + sin(a) * 15.6), Vector3(rr * 1.6, rr, rr * 1.3), "rock" if k % 3 else "rock_d")
		_foam.append(Vector3(24.0 + cos(a) * 14.4, sea, zi + sin(a) * 16.6))
	ArenaBuilder._c = {"anchor": ChallengePark.ORIGIN, "yaw": 0.0}
	ArenaBuilder._kit = _k
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		ArenaBuilder._palm(24.0 + cos(a) * 6.5, zi + sin(a) * 7.5, rng.randf_range(6.0, 9.0), sea + 3.0)
	for k in 6:
		var a := TAU * k / 6.0 + 0.8
		ArenaBuilder._bush(24.0 + cos(a) * 4.0, zi + 1.0 + sin(a) * 5.0, sea + 3.2, rng.randf_range(1.0, 1.6))
	_lighthouse(Vector3(28.5, sea + 5.1, zi - 4.0))
	# pasarela colgante muy alta entre la plataforma y el islote (pasa sobre el campo)
	var zb: float = lerpf(z0, z1, 0.3)
	_suspension_bridge(Vector3(x1 + 1.0, yd + 0.85, zb), Vector3(16.0, ChallengePark.SEA_Y + 8.5, zb), zb)
	_crowd_line(Vector3(-8.0, 8.9, zb + 0.4), Vector3(8.0, 8.9, zb + 0.4), 0.8)
	for k in 2:
		var zz: float = lerpf(z0, z1, 0.25 + k * 0.5)
		_bx(10.0, 15.0, ChallengePark.SEA_Y - 0.4, ChallengePark.SEA_Y + 0.4, zz - 5.0, zz + 5.0, "sport_orange", true, 0.1)
		_bx(10.0, 15.0, ChallengePark.SEA_Y + 0.4, ChallengePark.SEA_Y + 0.45, zz - 5.0, zz + 5.0, "grating")
		_railing(10.1, zz + 4.8, zz - 4.8, ChallengePark.SEA_Y + 0.45, 1.0)
		_crowd_line(Vector3(10.8, ChallengePark.SEA_Y + 0.45, zz + 4.5), Vector3(10.8, ChallengePark.SEA_Y + 0.45, zz - 4.5), 0.7, 4)
		_foam.append(Vector3(10.0, ChallengePark.SEA_Y, zz))
		_foam.append(Vector3(15.0, ChallengePark.SEA_Y, zz))

## Puente colgante entre `a` y `b` (a lo largo de x): pilonos, cables catenaria, péndolas,
## tablero de madera con pasamanos
static func _suspension_bridge(a: Vector3, b: Vector3, z: float) -> void:
	for p: Vector3 in [a, b]:
		for dz: float in [-1.2, 1.2]:
			_bx(p.x - 0.25, p.x + 0.25, p.y - 0.2, p.y + 6.0, z + dz - 0.25, z + dz + 0.25, T.truss, false, 0.04)
		_bx(p.x - 0.3, p.x + 0.3, p.y + 5.6, p.y + 6.0, z - 1.4, z + 1.4, T.truss)
	var n := 28
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(a.x, b.x, t)
		var ydeck := lerpf(a.y, b.y, t) - sin(t * PI) * 0.8
		var ycab := lerpf(a.y, b.y, t) + 6.0 - sin(t * PI) * 5.0
		for dz: float in [-1.2, 1.2]:
			_rod(Vector3(x, ydeck, z + dz), Vector3(x, ycab, z + dz), 0.02, "graphite")
		if i > 0:
			var tp := float(i - 1) / n
			var xp := lerpf(a.x, b.x, tp)
			var yp := lerpf(a.y, b.y, tp) - sin(tp * PI) * 0.8
			var ycp := lerpf(a.y, b.y, tp) + 6.0 - sin(tp * PI) * 5.0
			for dz: float in [-1.2, 1.2]:
				_rod(Vector3(xp, ycp, z + dz), Vector3(x, ycab, z + dz), 0.05, "graphite")
				_rod(Vector3(xp, yp + 1.0, z + dz * 0.96), Vector3(x, ydeck + 1.0, z + dz * 0.96), 0.04, "steel")
			_k.box_basis(_w((x + xp) * 0.5, (ydeck + yp) * 0.5, z), Vector3(absf(x - xp) + 0.05, 0.1, 2.3), Basis(Vector3.BACK, atan2(ydeck - yp, x - xp)), "arena_wood", false)

static func _lighthouse(p: Vector3) -> void:
	for k in 6:
		var r := 1.5 - k * 0.12
		_k.cyl(_w(p.x, p.y + 1.0 + k * 2.0, p.z), r, 2.02, "stucco_w" if k % 2 == 0 else "cont_r", false, Basis(), 16)
	_k.cyl(_w(p.x, p.y + 12.15, p.z), 1.3, 0.3, "graphite", false, Basis(), 16)
	_k.cyl(_w(p.x, p.y + 13.1, p.z), 0.8, 1.6, "glass", false, Basis(), 12)
	_k.cyl(_w(p.x, p.y + 13.1, p.z), 0.4, 1.0, "lamp_glow", false, Basis(), 10)
	_k.cyl(_w(p.x, p.y + 14.1, p.z), 1.0, 0.4, "cont_r", false, Basis(), 12)
	for k in 12:
		var a := TAU * k / 12.0
		_k.cyl(_w(p.x + cos(a) * 1.25, p.y + 12.7, p.z + sin(a) * 1.25), 0.025, 0.8, "steel", false, Basis(), 4)

## Antorcha de la plataforma (llama con partículas)
static func _flare(p: Vector3) -> void:
	_k.cyl(p - Vector3(0, 2.5, 0), 0.2, 5.0, "steel", false, Basis(), 8)
	var cp := CPUParticles3D.new()
	cp.amount = 24
	cp.lifetime = 0.9
	cp.position = p
	cp.direction = Vector3.UP
	cp.spread = 14.0
	cp.initial_velocity_min = 2.0
	cp.initial_velocity_max = 3.4
	cp.gravity = Vector3(0.8, 1.0, 0)
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.3
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1.0, 0.85, 0.3, 0.9), Color(1.0, 0.35, 0.05, 0.0)])
	cp.color_ramp = gr
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://assets/textures/world/cloud.png")
	q.material = m
	cp.mesh = q
	cp.visibility_range_end = 400.0
	_park.add_child(cp)

# ------------------------------------------------------------------ EL DESAFIADOR

## Dársena industrial al atardecer: muelles de hormigón con defensas, norays, contenedores y
## grúas; tres pares de torres monumentales de celosía, cada vez más altas, unidas por puentes
## sobre el campo; estandartes y público en los muelles.
static func _desafiador(z0: float, z1: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var xq := sx * 15.0
		_bx(minf(xq, xq + sx * 14.0), maxf(xq, xq + sx * 14.0), ChallengePark.SEA_Y - 2.0, ChallengePark.SEA_Y + 1.8, z1 - 14.0, z0 + 14.0, "brutal_d", false, 0.06)
		_bx(xq - 0.15, xq + 0.15, ChallengePark.SEA_Y + 1.5, ChallengePark.SEA_Y + 1.8, z1 - 14.0, z0 + 14.0, "sport_yellow")
		var z := z0 + 10.0
		while z > z1 - 10.0:
			_k.cyl(_w(xq + sx * 0.8, ChallengePark.SEA_Y + 2.1, z), 0.3, 0.6, "graphite", false, Basis(), 10)
			_bx(xq - 0.05, xq + 0.05, ChallengePark.SEA_Y - 0.6, ChallengePark.SEA_Y + 1.5, z - 0.5, z + 0.5, "rubber")
			_foam.append(Vector3(xq, ChallengePark.SEA_Y, z))
			z -= 6.0
		_crowd_line(Vector3(xq + sx * 2.0, ChallengePark.SEA_Y + 1.8, z0 + 6.0), Vector3(xq + sx * 2.0, ChallengePark.SEA_Y + 1.8, z1 - 4.0), 0.75, 3, Vector3(sx, 0, 0))
		_railing(xq + sx * 1.0, z0 + 8.0, z1 - 8.0, ChallengePark.SEA_Y + 1.8, 1.05)
	ArenaBuilder._c = {"anchor": ChallengePark.ORIGIN, "yaw": 0.0}
	ArenaBuilder._kit = _k
	ArenaBuilder._crane(34.0, lerpf(z0, z1, 0.2))
	ArenaBuilder._crane(-40.0, lerpf(z0, z1, 0.75))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 10:
		var zc: float = lerpf(z0, z1, 0.1 + k * 0.085)
		for lv in rng.randi_range(1, 3):
			_bx(22.0, 24.4, ChallengePark.SEA_Y + 1.8 + lv * 2.6, ChallengePark.SEA_Y + 4.4 + lv * 2.6, zc - 3.0, zc + 3.0, ["cont_r", "cont_b", "cont_g", "cont_w"][(k + lv) % 4], false, 0.04)
	var ybase := ChallengePark.SEA_Y + 1.8
	for i in 3:
		var zt: float = lerpf(z0, z1, 0.18 + i * 0.32)
		var h := 26.0 + i * 5.0
		for sx: float in [-1.0, 1.0]:
			var xt := sx * 18.5
			_truss_tower(xt, zt, ybase, h, 1.4, "graphite")
			_bx(xt - 2.0, xt + 2.0, ybase, ybase + 1.0, zt - 2.0, zt + 2.0, "brutal_d", false, 0.06)
			_k.cyl(_w(xt, ybase + h + 0.8, zt), 0.25, 1.6, "graphite", false, Basis(), 8)
			_k.cyl(_w(xt, ybase + h + 1.7, zt), 0.18, 0.2, "mat_red", false, Basis(), 8)
			_bx(xt - sx * 1.5 - 0.02, xt - sx * 1.5 + 0.02, ybase + h * 0.45, ybase + h * 0.85, zt - 1.1, zt + 1.1, ["sport_yellow", "mat_red", "sport_orange"][i])
		var yb := ybase + h - 4.0
		_bridge_truss(-17.0, 17.0, zt, yb)
		_label("EL DESAFIADOR" if i == 1 else ("ETAPA %d" % (i + 1)), Vector3(0, yb + 1.3, zt + 1.15), 160, 0.014, Color("ffd21f"), 0.0, 400.0)

## Puente de celosía entre dos torres a la altura `y`, con focos bajo el tablero
static func _bridge_truss(x0: float, x1: float, z: float, y: float) -> void:
	for dz: float in [-1.0, 1.0]:
		for yy: float in [y, y + 2.4]:
			_bx(x0, x1, yy, yy + 0.25, z + dz - 0.12, z + dz + 0.12, "graphite")
		var n := 14
		for i in n + 1:
			var x := lerpf(x0, x1, float(i) / n)
			_bx(x - 0.07, x + 0.07, y, y + 2.6, z + dz - 0.07, z + dz + 0.07, "graphite")
			if i < n:
				var xn := lerpf(x0, x1, float(i + 1) / n)
				_rod(Vector3(x, y + 0.1, z + dz), Vector3(xn, y + 2.5, z + dz), 0.08, "graphite")
	_bx(x0, x1, y - 0.05, y + 0.05, z - 1.05, z + 1.05, "grating")
	_bx(x0, x1, y + 2.6, y + 2.7, z - 1.1, z + 1.1, "steel")
	for k in 6:
		var x := lerpf(x0 + 2.0, x1 - 2.0, k / 5.0)
		_bx(x - 0.2, x + 0.2, y - 0.35, y - 0.05, z - 0.2, z + 0.2, "graphite")
		_bx(x - 0.16, x + 0.16, y - 0.37, y - 0.35, z - 0.16, z + 0.16, "lamp_glow")

# ------------------------------------------------------------------ SELVA DE ANILLAS

## Laguna selvática: orillas de roca con árboles gigantes, palmeras y matorral; lianas,
## miradores de madera con público, puente colgante entre copas y cascada al fondo.
static func _selva(z0: float, z1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	_seed = 90.0
	ArenaBuilder._c = {"anchor": ChallengePark.ORIGIN, "yaw": 0.0}
	ArenaBuilder._kit = _k
	var sea := ChallengePark.SEA_Y
	var gy := sea + 2.4
	for sx: float in [-1.0, 1.0]:
		var xs := sx * 13.0
		# terreno: talud de tierra cubierto de hierba, orilla de rocas con musgo
		_bx(minf(xs + sx * 2.5, xs + sx * 30.0), maxf(xs + sx * 2.5, xs + sx * 30.0), sea, gy, z1 - 16.0, z0 + 14.0, "moss")
		var z := z0 + 14.0
		while z > z1 - 16.0:
			_k.blob(_w(xs + sx * 3.0, sea + 1.0, z), Vector3(3.2, 2.0, 3.0), "dirt" if rng.randf() < 0.5 else "grass", _seed + z, 0.3, 6, 12)
			_rock_cluster(Vector3(xs + sx * rng.randf_range(-0.5, 1.2), sea + 0.3, z + rng.randf_range(-1.0, 1.0)), rng.randf_range(1.2, 2.0), true)
			z -= rng.randf_range(3.2, 4.4)
		# capas de vegetación: sotobosque, árboles gigantes, palmeras al fondo
		var zt := z0 + 8.0
		var k := 0
		while zt > z1 - 12.0:
			var xt := xs + sx * rng.randf_range(5.0, 10.0)
			if k % 3 == 0:
				_jungle_tree(xt, zt, gy, rng.randf_range(15.0, 21.0), rng)
			else:
				ArenaBuilder._palm(xt + sx * 3.0, zt + rng.randf_range(-1.5, 1.5), rng.randf_range(8.0, 12.0), gy)
			for u in 2:
				_understory(xs + sx * rng.randf_range(2.6, 4.5), zt + rng.randf_range(-2.0, 2.0), gy, rng.randf_range(0.9, 1.6), k + u)
			zt -= rng.randf_range(5.5, 8.0)
			k += 1
	# miradores de madera con público, cubierta de hojas de palma
	for sx: float in [-1.0, 1.0]:
		var zm: float = lerpf(z0, z1, 0.35 if sx < 0 else 0.7)
		var xm := sx * 10.5
		_bx(xm - 2.5, xm + 2.5, gy, gy + 0.3, zm - 5.0, zm + 5.0, "arena_wood", true, 0.03)
		for jz in 6:
			_bx(xm - 2.5, xm + 2.5, gy - 0.12, gy, zm - 4.8 + jz * 1.9, zm - 4.6 + jz * 1.9, "arena_wood_d")
		for px: float in [xm - 2.3, xm + 2.3]:
			for pz: float in [zm - 4.8, zm + 4.8]:
				_k.tube([_w(px, sea - 0.5, pz), _w(px + 0.05, gy + 0.3, pz + 0.03)], [0.2, 0.17], "bark", 7)
		_railing(xm - sx * 2.45, zm + 4.9, zm - 4.9, gy + 0.3, 1.0)
		_crowd_line(Vector3(xm - sx * 1.8, gy + 0.3, zm + 4.5), Vector3(xm - sx * 1.8, gy + 0.3, zm - 4.5), 0.7, 3, Vector3(sx, 0, 0))
		for pz: float in [zm - 4.8, zm, zm + 4.8]:
			_k.tube([_w(xm + sx * 2.3, gy + 0.3, pz), _w(xm + sx * 2.3, gy + 3.9, pz)], [0.14, 0.12], "bark", 7)
			_k.tube([_w(xm - sx * 2.0, gy + 0.3, pz), _w(xm - sx * 2.0, gy + 3.2, pz)], [0.12, 0.1], "bark", 7)
		for r in 7:      # tejado de hojas de palma en capas
			var t := float(r) / 6.0
			var xr := lerpf(xm - sx * 2.6, xm + sx * 2.6, t)
			var yr := lerpf(gy + 3.2, gy + 4.0, t) + 0.12
			_k.box_basis(_w(xr, yr, zm), Vector3(0.95, 0.07, 10.8), Basis(Vector3.BACK, sx * 0.25), "jungle_leaf" if r % 2 else "jungle_leaf_l", false)
	var zb: float = lerpf(z0, z1, 0.55)
	_suspension_bridge(Vector3(-11.0, 10.5, zb), Vector3(11.0, 10.5, zb), zb)
	for sx: float in [-1.0, 1.0]:
		_bx(sx * 11.0 - 2.0, sx * 11.0 + 2.0, 10.2, 10.5, zb - 2.0, zb + 2.0, "arena_wood")
		var hh := 10.5 - ChallengePark.SEA_Y - 2.4
		for dz: float in [-1.8, 1.8]:
			_k.cyl(_w(sx * 11.0, ChallengePark.SEA_Y + 2.4 + hh * 0.5, zb + dz), 0.3, hh, "bark", false, Basis(), 8)
	_crowd_line(Vector3(-6.0, 9.75, zb + 0.4), Vector3(6.0, 9.75, zb + 0.4), 0.9)
	# cascada al fondo: acantilado, lámina de agua y niebla
	var zc := z1 - 30.0
	_k.blob(_w(0.0, 4.0, zc - 8.0), Vector3(26.0, 15.0, 9.0), "rock_d", 61.0, 0.22, 10, 18)
	_k.blob(_w(-15.0, 8.0, zc - 7.0), Vector3(10.0, 14.0, 8.0), "rock", 62.0, 0.28, 9, 14)
	_k.blob(_w(15.0, 7.0, zc - 7.0), Vector3(10.0, 13.0, 8.0), "rock", 63.0, 0.28, 9, 14)
	_k.blob(_w(-15.0, 20.0, zc - 7.0), Vector3(9.0, 2.6, 7.0), "moss", 64.0, 0.35, 7, 12)
	_k.blob(_w(15.0, 18.6, zc - 7.0), Vector3(9.0, 2.6, 7.0), "moss", 65.0, 0.35, 7, 12)
	for k in 5:
		_rock_cluster(Vector3(-8.0 + k * 4.0, ChallengePark.SEA_Y + 0.2, zc + 1.5 + (k % 2) * 1.2), 1.4 + (k % 3) * 0.3, true)
	for k in 4:
		_jungle_tree(-20.0 + k * 13.0, zc - 12.0, 16.0, 10.0 + k, RandomNumberGenerator.new())
	var wf := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(9.0, 17.5)
	wf.mesh = qm
	var wsh: Shader = load("res://shaders/waterfall.gdshader")
	if wsh != null:
		var wm := ShaderMaterial.new()
		wm.shader = wsh
		wf.material_override = wm
	wf.position = _w(0.0, 8.0, zc - 0.2)
	_park.add_child(wf)
	_mist(_w(0.0, ChallengePark.SEA_Y + 0.5, zc + 1.0))

static func _mist(p: Vector3) -> void:
	var cp := CPUParticles3D.new()
	cp.amount = 26
	cp.lifetime = 3.0
	cp.position = p
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(4.0, 0.3, 1.0)
	cp.direction = Vector3(0, 1, 0.4)
	cp.spread = 30.0
	cp.initial_velocity_min = 0.8
	cp.initial_velocity_max = 1.6
	cp.gravity = Vector3(0, 0.15, 0)
	cp.scale_amount_min = 2.0
	cp.scale_amount_max = 3.5
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1, 1, 1, 0.35)
	m.albedo_texture = load("res://assets/textures/world/cloud.png")
	q.material = m
	cp.mesh = q
	cp.visibility_range_end = 220.0
	_park.add_child(cp)

# ------------------------------------------------------------------ LA MURALLA

## Complejo urbano monumental: muelle con edificios y murales, torres de esquina unidas por
## pasarelas aéreas que cruzan el campo, grada de hormigón y la gran puerta de la muralla
## (dos torres almenadas con arco y saeteras) sobre la meta.
static func _muralla(z0: float, z1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2468
	ArenaBuilder._c = {"anchor": ChallengePark.ORIGIN, "yaw": 0.0}
	ArenaBuilder._kit = _k
	var ybase := ChallengePark.SEA_Y + 1.8
	_bx(-44.0, -14.0, ChallengePark.SEA_Y - 2.0, ybase, z1 - 20.0, z0 + 16.0, "brutal_d", false, 0.06)
	_bx(-14.2, -13.9, ybase - 0.3, ybase, z1 - 20.0, z0 + 16.0, "sport_yellow")
	_railing(-14.6, z0 + 15.0, z1 - 19.0, ybase, 1.05)
	var z := z0 + 12.0
	var facades := ["brutal", "brutal_w", "facade_t", "brutal", "facade_w"]
	var k := 0
	var tops: Array = []
	while z > z1 - 18.0:
		var d := rng.randf_range(9.0, 13.0)
		var floors := rng.randi_range(5, 9)
		ArenaBuilder._med_building(-34.0, -18.0, z - d, z, floors, facades[k % facades.size()], rng, ybase, 1.0)
		tops.append(z - d * 0.5)
		z -= d + 1.5
		k += 1
	for i in mini(3, tops.size()):
		var tz: float = tops[i]
		_bx(-17.95, -17.85, ybase + 3.0, ybase + 9.0, tz - 3.0, tz + 3.0, ["mat_red", "sport_blue", "sport_orange"][i])
	for i in 2:
		var zp: float = lerpf(z0, z1, 0.3 + i * 0.35)
		var yp := ybase + 9.0 + i * 3.0
		_tower_block(21.0, zp, ybase - 1.6, yp + 6.0, i)
		_bridge_truss(-18.0, 17.0, zp, yp)
		_crowd_line(Vector3(-12.0, yp + 0.05, zp + 0.5), Vector3(12.0, yp + 0.05, zp + 0.5), 0.9)
		_label("LA MURALLA" if i == 0 else "SUBE · SALTA · VUELA", Vector3(0, yp + 1.3, zp + 1.15), 150, 0.012, Color(1, 1, 1), 0.0, 400.0)
	_grandstand(z0 - 6.0, z1 + 8.0, 9.0, 17.0, false)
	var zg := z1 - 10.5
	for sx: float in [-1.0, 1.0]:
		var xg := sx * 11.0
		_bx(xg - 3.5, xg + 3.5, ChallengePark.SEA_Y - 1.0, ybase + 18.0, zg - 3.5, zg + 3.5, "brutal_d", false, 0.1)
		for c in 4:
			var cx := xg - 2.8 + c * 1.87
			_bx(cx - 0.45, cx + 0.45, ybase + 18.0, ybase + 19.4, zg + 2.9, zg + 3.6, "brutal_d", false, 0.05)
			_bx(cx - 0.45, cx + 0.45, ybase + 18.0, ybase + 19.4, zg - 3.6, zg - 2.9, "brutal_d", false, 0.05)
		for lv in 3:
			_bx(xg - sx * 3.55, xg - sx * 3.45, ybase + 5.0 + lv * 4.0, ybase + 6.6 + lv * 4.0, zg - 0.4, zg + 0.4, "graphite")
		_bx(xg - 3.6, xg + 3.6, ybase + 12.0, ybase + 12.5, zg - 3.6, zg + 3.6, "brutal_d")
	_bx(-7.5, 7.5, ybase + 12.5, ybase + 16.0, zg - 2.5, zg + 2.5, "brutal_d", false, 0.08)
	for c in 8:
		var cx := -6.6 + c * 1.9
		_bx(cx - 0.45, cx + 0.45, ybase + 16.0, ybase + 17.2, zg + 1.9, zg + 2.5, "brutal_d", false, 0.05)
	_bx(-6.0, 6.0, ybase + 13.0, ybase + 15.4, zg + 2.5, zg + 2.56, "mat_red")
	_label("META", Vector3(0, ybase + 14.2, zg + 2.58), 220, 0.014, Color(1, 1, 1), 0.0, 400.0)
	for sx: float in [-1.0, 1.0]:
		_bx(sx * 7.5 - 0.6, sx * 7.5 + 0.6, ybase + 3.0, ybase + 12.0, zg + 2.0, zg + 2.6, "sport_yellow")

## Torre de esquina (bloque alto con franjas de ventanas y coronación)
static func _tower_block(x: float, z: float, y0: float, h: float, i: int) -> void:
	_bx(x - 4.0, x + 4.0, y0, y0 + h, z - 4.0, z + 4.0, "brutal" if i == 0 else "brutal_w", false, 0.08)
	var fl := int(h / 3.2)
	for f in fl:
		var yy := y0 + 1.6 + f * 3.2
		_bx(x - 4.05, x - 3.95, yy, yy + 1.4, z - 3.2, z + 3.2, "glass")
		_bx(x - 3.2, x + 3.2, yy, yy + 1.4, z + 3.95, z + 4.05, "glass")
	_bx(x - 4.3, x + 4.3, y0 + h, y0 + h + 0.6, z - 4.3, z + 4.3, "graphite")
	_k.cyl(_w(x + 2.0, y0 + h + 2.0, z + 2.0), 0.08, 3.4, "steel", false, Basis(), 6)

# ------------------------------------------------------------------ piezas

static func _railing(x: float, z0: float, z1: float, y0: float, h: float) -> void:
	var n := maxi(1, int(absf(z1 - z0) / 1.6))
	for i in n + 1:
		var zz := lerpf(z0, z1, float(i) / n)
		_bx(x - 0.03, x + 0.03, y0, y0 + h, zz - 0.03, zz + 0.03, "steel")
	_bx(x - 0.04, x + 0.04, y0 + h - 0.06, y0 + h, minf(z0, z1), maxf(z0, z1), "steel")
	_bx(x - 0.015, x + 0.015, y0 + h * 0.5 - 0.015, y0 + h * 0.5 + 0.015, minf(z0, z1), maxf(z0, z1), "steel")
	_k.collider(_w(x, y0 + h * 0.5, (z0 + z1) * 0.5), Vector3(0.08, h, absf(z1 - z0)))

static func _railing_x(z: float, x0: float, x1: float, y0: float, h: float) -> void:
	var n := maxi(1, int(absf(x1 - x0) / 1.6))
	for i in n + 1:
		var xx := lerpf(x0, x1, float(i) / n)
		_bx(xx - 0.03, xx + 0.03, y0, y0 + h, z - 0.03, z + 0.03, "steel")
	_bx(x0, x1, y0 + h - 0.06, y0 + h, z - 0.04, z + 0.04, "steel")
	_bx(x0, x1, y0 + h * 0.5 - 0.015, y0 + h * 0.5 + 0.015, z - 0.015, z + 0.015, "steel")
	_k.collider(_w((x0 + x1) * 0.5, y0 + h * 0.5, z), Vector3(absf(x1 - x0), h, 0.08))

static func _flood(x: float, z: float, y0: float) -> void:
	_k.cyl(_w(x, y0 + 3.5, z), 0.1, 7.0, "graphite", false, Basis(), 8)
	_bx(x - 0.9, x + 0.9, y0 + 6.9, y0 + 7.0, z - 0.06, z + 0.06, "graphite")
	for sx: float in [-0.6, 0.0, 0.6]:
		_bx(x + sx - 0.24, x + sx + 0.24, y0 + 7.0, y0 + 7.45, z - 0.12, z + 0.16, "graphite")
		_bx(x + sx - 0.2, x + sx + 0.2, y0 + 7.04, y0 + 7.41, z - 0.16, z - 0.12, "lamp_glow")

static func _lamp(x: float, z: float, y0: float) -> void:
	_k.cyl(_w(x, y0 + 2.0, z), 0.06, 4.0, "graphite", false, Basis(), 6)
	_bx(x - 0.05, x + 0.55, y0 + 3.95, y0 + 4.05, z - 0.05, z + 0.05, "graphite")
	_bx(x + 0.3, x + 0.62, y0 + 3.85, y0 + 3.95, z - 0.14, z + 0.14, "lamp_glow")

static func _banner(x: float, z: float, y0: float, mat: String) -> void:
	_k.cyl(_w(x, y0 + 2.2, z), 0.04, 4.4, "steel", false, Basis(), 6)
	_bx(x - 0.03, x + 0.03, y0 + 2.4, y0 + 4.2, z - 0.62, z - 0.05, mat)
	_bx(x - 0.04, x + 0.04, y0 + 4.2, y0 + 4.24, z - 0.68, z, "steel")

static func _boat(x: float, z: float, s: float) -> void:
	var y := ChallengePark.SEA_Y
	_bx(x - 1.0 * s, x + 1.0 * s, y - 0.2, y + 0.5 * s, z - 2.6 * s, z + 2.2 * s, "cont_w", false, 0.15)
	_k.box_basis(_w(x, y + 0.15, z - 3.0 * s), Vector3(1.4 * s, 0.6 * s, 1.0 * s), Basis(Vector3.RIGHT, 0.5), "cont_w", false)
	_bx(x - 1.02 * s, x + 1.02 * s, y + 0.1, y + 0.22, z - 2.6 * s, z + 2.2 * s, "sport_blue")
	_bx(x - 0.6 * s, x + 0.6 * s, y + 0.5 * s, y + 1.3 * s, z - 0.6 * s, z + 0.8 * s, "glass", false)
	_bx(x - 0.65 * s, x + 0.65 * s, y + 1.3 * s, y + 1.38 * s, z - 0.7 * s, z + 0.9 * s, "cont_w")
	_foam.append(Vector3(x, y, z - 2.6 * s))

static func _smoke(p: Vector3) -> void:
	var cp := CPUParticles3D.new()
	cp.amount = 18
	cp.lifetime = 5.0
	cp.position = p
	cp.direction = Vector3(0.3, 1, 0)
	cp.spread = 12.0
	cp.initial_velocity_min = 1.2
	cp.initial_velocity_max = 1.8
	cp.gravity = Vector3(0.25, 0.1, 0)
	cp.scale_amount_min = 1.2
	cp.scale_amount_max = 2.6
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.9, 0.9, 0.92, 0.35)
	m.albedo_texture = load("res://assets/textures/world/cloud.png")
	q.material = m
	cp.mesh = q
	cp.visibility_range_end = 260.0
	_park.add_child(cp)

## Montañas y nubes de fondo, distintas por prueba
static func _landscape(id: String) -> void:
	ArenaBuilder._c = {"anchor": ChallengePark.ORIGIN, "yaw": 0.0}
	ArenaBuilder._kit = _k
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150 + absi(id.hash()) % 1000
	var ranges: Array = []
	match id:
		"deriva":       # mar abierto: solo islas lejanas bajas
			ranges = [[-500.0, -1100.0, 500.0, 160.0, 90.0, 0.9], [600.0, -1000.0, 380.0, 140.0, 70.0, 0.9]]
		"desafiador":
			ranges = [[-200.0, -900.0, 1200.0, 260.0, 260.0, 0.7], [700.0, -600.0, 500.0, 300.0, 200.0, 0.5]]
		"selva":        # sierras cercanas y altas, muy verdes
			ranges = [[-260.0, -420.0, 500.0, 200.0, 200.0, 0.35], [260.0, -480.0, 520.0, 220.0, 230.0, 0.4], [0.0, -900.0, 1200.0, 300.0, 320.0, 0.75]]
		"muralla":
			ranges = [[-300.0, -1000.0, 1100.0, 260.0, 180.0, 0.85]]
		_:
			ranges = [[-120.0, -820.0, 900.0, 220.0, 210.0, 0.55], [-650.0, -1050.0, 900.0, 300.0, 300.0, 0.85],
				[700.0, -950.0, 600.0, 240.0, 150.0, 0.7]]
	ArenaBuilder._mountains(rng, ranges)
	ArenaBuilder._clouds(rng, -200.0)
