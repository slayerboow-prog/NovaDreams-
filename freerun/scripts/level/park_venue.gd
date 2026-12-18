class_name ParkVenue
extends RefCounted
## ESCENOGRAFÍA del Parque Extremo (modalidad DESAFÍOS). La jugabilidad (plataformas, obstáculos,
## reglas) la pone ChallengePark; aquí se construye todo lo que hace que parezca una instalación
## real de competición sobre el mar y no una fila de bloques:
##   · cada plataforma fija con colchoneta acolchada, bastidor de acero, bandas de borde y pilotes
##     de hormigón con la franja mojada, vigas y cabezales;
##   · pórticos de celosía (SALIDA, CONTROL, META) con pantalla LED;
##   · plaza de salida sobre pilotes con cabina de jueces, focos, banderolas y fuentes;
##   · grada flotante con público, toldo y vallas publicitarias;
##   · boyas y cabos que marcan el campo de regatas, montañas y nubes de fondo;
##   · tema propio de cada prueba (Los Molinos: dique de rocas con molinos gigantes que giran,
##     engranajes y motores a la vista).
## Todo lo estático va en un WorldKit (mallas fusionadas, materiales con textura y biselados): en
## el móvil son unas pocas llamadas de dibujo. Lo que gira son unos pocos nodos.


static var _k: WorldKit
static var _park: Node3D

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

static func build(park: Node3D, kit: WorldKit, far: WorldKit) -> void:
	_k = kit
	_park = park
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
		_portal(float(m.z), float(m.w), String(m.text), String(m.kind))
	_buoys(z_start + 6.0, z_end - 10.0)
	_grandstand(z_start - 6.0, z_end + 8.0)
	_finish_deck(z_end)
	if String(park.def.id) == "molinos":
		_molinos(z_start, z_end)
	else:
		_breakwater(z_start, z_end, false)
	_k = far
	_landscape()
	_k = kit

# ------------------------------------------------------------------ plataformas

## Colchoneta, bastidor y pilotes de una plataforma fija (la colisión ya la tiene ChallengePark).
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
		# Viga de equilibrio: perfil en I de acero con la cara de arriba antideslizante amarilla
		_bx(x0, x1, top - 0.06, top, zb, zf, "sport_yellow", false, 0.02)
		_bx(c.x - 0.04, c.x + 0.04, bot + 0.08, top - 0.06, zb, zf, "steel")
		_bx(x0 - 0.06, x1 + 0.06, bot, bot + 0.08, zb, zf, "steel")
		var n := maxi(1, int(s.z / 3.5))
		for i in n + 1:
			var z := lerpf(zf - 0.4, zb + 0.4, float(i) / n)
			_pier(c.x, z, bot, 0.32)
		return
	if role == "wall":
		_wall(e)
		return
	var mat := "mat_blue"
	match role:
		"start", "finish":
			mat = "mat_red"
		"cp":
			mat = "sport_blue"
		"sweep":
			mat = "mat_grey"
	# colchoneta (sobresale 3 cm del bastidor, bordes redondeados) y bandas amarillas de borde
	_bx(x0, x1, top - 0.16, top, zb, zf, mat, false, 0.05)
	for zz: float in [zf, zb]:
		var d := -0.16 if zz == zf else 0.16
		_bx(x0 + 0.04, x1 - 0.04, top - 0.005, top + 0.006, minf(zz, zz + d), maxf(zz, zz + d), "sport_yellow")
	_bx(x0 + 0.04, x1 - 0.04, bot + 0.05, top - 0.16, zb + 0.04, zf - 0.04, "graphite")
	# faldón con rejilla y perfil inferior
	_bx(x0 + 0.02, x1 - 0.02, bot, bot + 0.06, zb + 0.02, zf - 0.02, "steel")
	# pilotes: pares cada ~5 m
	var n := maxi(1, int(round(s.z / 5.0)))
	for i in n:
		var z := lerpf(zf, zb, (i + 0.5) / n)
		var off := s.x * 0.5 - 0.55
		for sx: float in [-1.0, 1.0]:
			_pier(c.x + sx * off, z, bot, 0.34)
		_bx(x0 + 0.2, x1 - 0.2, bot - 0.32, bot, z - 0.17, z + 0.17, "steel")
	# largueros bajo la colchoneta
	for sx: float in [-1.0, 1.0]:
		_bx(c.x + sx * (s.x * 0.5 - 0.55) - 0.12, c.x + sx * (s.x * 0.5 - 0.55) + 0.12, bot - 0.26, bot, zb + 0.1, zf - 0.1, "steel")

## Pilote de hormigón desde el fondo hasta `y1`: fuste, franja mojada, cabezal y rejilla de algas.
static func _pier(x: float, z: float, y1: float, r: float) -> void:
	var y0 := ChallengePark.SEA_Y - 2.0
	_bx(x - r, x + r, y0, y1 - 0.3, z - r, z + r, "arena_conc", false, 0.03)
	_bx(x - r - 0.015, x + r + 0.015, ChallengePark.SEA_Y - 0.6, ChallengePark.SEA_Y + 0.35, z - r - 0.015, z + r + 0.015, "arena_conc_d")
	_bx(x - r - 0.08, x + r + 0.08, y1 - 0.3, y1 - 0.02, z - r - 0.08, z + r + 0.08, "arena_conc", false, 0.03)

## Muro de velocidad: cara de contrachapado con listones, laterales de acero arriostrados y labio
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
	_bx(x0, x1, top - 0.16, top, zb, zf, "mat_blue", false, 0.05)
	for sx: float in [x0, x1 - 0.12]:
		_bx(sx, sx + 0.12, bot, top - 0.16, zb, zf - 0.05, "graphite")
	_bx(x0 + 0.12, x1 - 0.12, bot, top - 0.16, zb, zb + 0.05, "arena_wood_d")
	var off := s.x * 0.5 - 0.55
	for sx: float in [-1.0, 1.0]:
		_pier(c.x + sx * off, c.z, bot, 0.36)
	for zz: float in [zf - 0.16, zb + 0.16]:
		_bx(x0 + 0.04, x1 - 0.04, top - 0.005, top + 0.006, zz - 0.08, zz + 0.08, "sport_yellow")

# ------------------------------------------------------------------ salida, pórticos y meta

## Plaza de salida sobre pilotes (detrás de la plataforma de salida, a la misma altura)
static func _plaza(zf: float) -> void:
	var y := ChallengePark.TOP
	var z0 := zf
	var z1 := zf + 11.0
	_bx(-8.0, 8.0, y - 0.4, y, z0, z1, "arena_deck_l", true, 0.04)
	_bx(-8.0, 8.0, y - 0.62, y - 0.4, z0 + 0.05, z1 - 0.05, "steel")
	for x: float in [-7.2, -2.4, 2.4, 7.2]:
		for z: float in [z0 + 0.8, z1 - 0.8]:
			_pier(x, z, y - 0.62, 0.4)
	# carril de salida pintado y rejilla
	_bx(-2.0, 2.0, y, y + 0.008, z0, z1 - 1.5, "arena_track")
	for i in 6:
		var zz := z0 + 1.0 + i * 1.5
		_bx(-1.7, 1.7, y + 0.008, y + 0.012, zz, zz + 0.12, "cont_w")
	# barandillas de los lados y del fondo (fuera del carril)
	for sx: float in [-1.0, 1.0]:
		_railing(sx * 7.85, z0 + 0.3, z1 - 0.3, y, 1.05)
	_railing_x(z1 - 0.15, -7.8, 7.8, y, 1.05)
	# cabina de jueces (vidrio y acero) a la izquierda, con cubierta y antena
	_bx(-7.4, -4.0, y, y + 0.25, z0 + 3.0, z0 + 7.0, "arena_conc", true, 0.03)
	_bx(-7.3, -4.1, y + 0.25, y + 2.6, z0 + 3.1, z0 + 6.9, "glass", true)
	for xx: float in [-7.3, -4.15]:
		for zz: float in [z0 + 3.1, z0 + 6.85]:
			_bx(xx, xx + 0.05, y + 0.25, y + 2.6, zz, zz + 0.05, "graphite")
	_bx(-7.6, -3.8, y + 2.6, y + 2.85, z0 + 2.8, z0 + 7.2, "graphite", true, 0.03)
	_bx(-5.8, -5.7, y + 2.85, y + 4.2, z0 + 5.0, z0 + 5.1, "steel")
	# focos y banderolas
	for p in [Vector2(-7.4, z0 + 9.8), Vector2(7.4, z0 + 9.8), Vector2(7.4, z0 + 1.0)]:
		_flood(p.x, p.y, y)
	for i in 4:
		_banner(7.4, z0 + 2.6 + i * 1.8, y, ["mat_red", "sport_yellow", "sport_blue", "cont_w"][i % 4])
	# escalera al pantalán de las lanchas (lado derecho)
	_k.stairs(_w(6.0, y, z1 + 0.05), Vector3(0, 0, 1), 3.0, -y - 0.1, 1.4, "grating")
	_bx(3.0, 9.0, -0.3, -0.05, z1 + 3.0, z1 + 6.0, "arena_wood", true, 0.02)
	_boat(5.0, z1 + 8.0, 1.0)
	_boat(-4.0, z1 + 4.5, 0.85)
	# fuentes: dos chorros de agua a los lados de la salida

## Pórtico de celosía con pantalla LED (SALIDA, CONTROL, META) sobre el borde `z`
static func _portal(z: float, w: float, text: String, kind: String) -> void:
	var y := ChallengePark.TOP
	var h := 4.4 if kind != "finish" else 5.2
	var hx := w * 0.5 + 0.55
	for sx: float in [-1.0, 1.0]:
		_truss_tower(sx * hx, z, y, h)
	_truss_beam(-hx - 0.25, hx + 0.25, z, y + h - 0.5, y + h)
	var pw := w + 0.4
	_bx(-pw * 0.5 - 0.1, pw * 0.5 + 0.1, y + h - 1.55, y + h - 0.45, z - 0.08, z + 0.02, "graphite")
	_bx(-pw * 0.5, pw * 0.5, y + h - 1.47, y + h - 0.53, z + 0.02, z + 0.035, "glass")
	_bx(-pw * 0.5, pw * 0.5, y + h - 1.55, y + h - 1.49, z + 0.02, z + 0.06, "lamp_glow")
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 112
	lb.pixel_size = 0.0068
	lb.outline_size = 22
	lb.outline_modulate = Color(0.02, 0.02, 0.05)
	lb.modulate = Color("3ef08a") if kind == "cp" else (Color("ffd21f") if kind == "start" else Color("ff5a8a"))
	lb.shaded = false
	lb.double_sided = false
	lb.position = _w(0, y + h - 1.0, z + 0.075)
	lb.visibility_range_end = 220.0
	_park.add_child(lb)
	if kind == "finish":
		# cuadros de meta en la colchoneta y bajo la pantalla
		for i in 10:
			var x := -w * 0.5 + w * i / 10.0
			_bx(x, x + w / 10.0, y + h - 0.45, y + h - 0.25, z - 0.03, z + 0.03, "graphite" if i % 2 == 0 else "cont_w")

## Torre de celosía 0,5 x 0,5 m: cuatro montantes, cruces de San Andrés y placa de base
static func _truss_tower(x: float, z: float, y0: float, h: float) -> void:
	var a := 0.25
	_bx(x - 0.4, x + 0.4, y0, y0 + 0.06, z - 0.4, z + 0.4, "steel")
	for dx: float in [-a, a]:
		for dz: float in [-a, a]:
			_bx(x + dx - 0.035, x + dx + 0.035, y0, y0 + h, z + dz - 0.035, z + dz + 0.035, "cont_w")
	var n := int(h / 0.7)
	for i in n:
		var yy := y0 + 0.35 + i * (h - 0.4) / n
		for dz: float in [-a, a]:
			_bx(x - a, x + a, yy - 0.02, yy + 0.02, z + dz - 0.02, z + dz + 0.02, "cont_w")
		for dx: float in [-a, a]:
			_bx(x + dx - 0.02, x + dx + 0.02, yy - 0.02, yy + 0.02, z - a, z + a, "cont_w")
		# diagonales (cajas giradas)
		for dz: float in [-a, a]:
			var p := _w(x, yy + (h - 0.4) / n * 0.5, z + dz)
			var len := Vector2(a * 2.0, (h - 0.4) / n).length()
			var ang := atan2((h - 0.4) / n, a * 2.0) * (1.0 if i % 2 == 0 else -1.0)
			_k.box_basis(p, Vector3(len, 0.03, 0.03), Basis(Vector3.BACK, ang), "cont_w", false)

## Viga de celosía horizontal a lo largo de x
static func _truss_beam(x0: float, x1: float, z: float, y0: float, y1: float) -> void:
	for yy: float in [y0, y1 - 0.06]:
		for dz: float in [-0.22, 0.22]:
			_bx(x0, x1, yy, yy + 0.06, z + dz - 0.03, z + dz + 0.03, "cont_w")
	var n := int((x1 - x0) / 0.55)
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		for dz: float in [-0.22, 0.22]:
			_bx(x - 0.02, x + 0.02, y0, y1, z + dz - 0.02, z + dz + 0.02, "cont_w")
			if i < n:
				var len := Vector2((x1 - x0) / n, y1 - y0).length()
				var ang := atan2(y1 - y0, (x1 - x0) / n) * (1.0 if i % 2 == 0 else -1.0)
				_k.box_basis(_w(x + (x1 - x0) / n * 0.5, (y0 + y1) * 0.5, z + dz), Vector3(len, 0.03, 0.03), Basis(Vector3.BACK, ang), "cont_w", false)

## Plataforma de meta: podio, pantalla grande y focos
static func _finish_deck(z_end: float) -> void:
	var y := ChallengePark.TOP
	var z0 := z_end - 9.0
	_bx(-8.0, 8.0, y - 0.4, y, z0, z_end, "arena_deck_l", true, 0.04)
	_bx(-8.0, 8.0, y - 0.62, y - 0.4, z0 + 0.05, z_end - 0.05, "steel")
	for x: float in [-7.2, -2.4, 2.4, 7.2]:
		for z: float in [z0 + 0.8, z_end - 0.8]:
			_pier(x, z, y - 0.62, 0.4)
	for sx: float in [-1.0, 1.0]:
		_railing(sx * 7.85, z_end - 0.3, z0 + 0.3, y, 1.05)
	_railing_x(z0 + 0.15, -7.8, 7.8, y, 1.05)
	# podio 1-2-3
	for k in 3:
		var hx: float = [0.0, -1.3, 1.3][k]
		var hh: float = [0.75, 0.5, 0.32][k]
		_bx(hx - 0.62, hx + 0.62, y, y + hh, z0 + 2.0, z0 + 3.2, ["sport_yellow", "cont_w", "sport_orange"][k], true, 0.03)
	# pantalla gigante sobre dos pilares, mirando a la prueba
	for sx: float in [-1.0, 1.0]:
		_bx(sx * 3.6 - 0.25, sx * 3.6 + 0.25, y, y + 6.0, z0 + 0.6, z0 + 1.1, "graphite", true, 0.03)
	_bx(-4.4, 4.4, y + 3.6, y + 8.4, z0 + 0.6, z0 + 1.1, "graphite", true, 0.03)
	_bx(-4.1, 4.1, y + 3.85, y + 8.15, z0 + 1.1, z0 + 1.14, "glass")
	_bx(-4.1, 4.1, y + 3.7, y + 3.8, z0 + 1.1, z0 + 1.16, "lamp_glow")
	var lb := Label3D.new()
	lb.text = "PARQUE EXTREMO\n" + String(_park.def.title).replace("\n", " ")
	lb.font_size = 120
	lb.pixel_size = 0.009
	lb.outline_size = 20
	lb.outline_modulate = Color(0.05, 0.0, 0.12)
	lb.modulate = Color("ffd21f")
	lb.shaded = false
	lb.position = _w(0, y + 6.0, z0 + 1.16)
	lb.visibility_range_end = 300.0
	_park.add_child(lb)
	for p in [Vector2(-7.4, z0 + 1.0), Vector2(7.4, z0 + 1.0), Vector2(-7.4, z_end - 1.0), Vector2(7.4, z_end - 1.0)]:
		_flood(p.x, p.y, y)

# ------------------------------------------------------------------ alrededores

## Boyas y cabos que delimitan el campo a ambos lados
static func _buoys(z0: float, z1: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := sx * 6.5
		var z := z0
		var prev := Vector3.ZERO
		var i := 0
		while z > z1:
			var big := i % 3 == 0
			var r := 0.36 if big else 0.22
			_k.cyl(_w(x, ChallengePark.SEA_Y + 0.1, z), r, 0.5 if big else 0.32, "sport_orange" if big else "cont_w", false, Basis(), 10)
			if big:
				_k.cyl(_w(x, ChallengePark.SEA_Y + 0.55, z), 0.05, 0.6, "graphite", false, Basis(), 6)
			var p := _w(x, ChallengePark.SEA_Y + 0.22, z)
			if i > 0:
				_k.pipe(prev, p, 0.02, "cont_w", false)
			prev = p
			z -= 2.2
			i += 1

## Grada flotante a la derecha del campo: pontón, gradas, asientos, toldo, público y vallas
static func _grandstand(z0: float, z1: float) -> void:
	var x0 := 9.0
	var x1 := 17.0
	var y := 0.25
	_bx(x0, x1, ChallengePark.SEA_Y - 0.6, y, z1, z0, "cont_w", true, 0.06)
	_bx(x0 - 0.05, x1 + 0.05, ChallengePark.SEA_Y - 0.6, ChallengePark.SEA_Y + 0.05, z1 - 0.05, z0 + 0.05, "sport_blue")
	var rows := 7
	for r in rows:
		var xa := x0 + 1.2 + r * 0.85
		var ya := y + r * 0.42
		_bx(xa, x1 - 0.3, ya, ya + 0.42, z1 + 0.6, z0 - 0.6, "arena_conc", true, 0.02)
		# asientos por tramos de colores
		var z := z0 - 0.9
		var k := 0
		while z > z1 + 0.9:
			var m: String = ["mat_red", "mat_blue", "sport_yellow"][(k / 4 + r) % 3]
			_bx(xa + 0.12, xa + 0.5, ya + 0.42, ya + 0.62, z - 0.42, z, m)
			_bx(xa + 0.45, xa + 0.53, ya + 0.42, ya + 0.95, z - 0.42, z, m)
			z -= 0.55
			k += 1
	# toldo sobre pilares
	var ytop := y + rows * 0.42 + 2.8
	for z in range(int(z0 - 1.0), int(z1), -6):
		_bx(x1 - 0.35, x1 - 0.1, y, ytop, z - 0.12, z + 0.12, "steel")
		_k.box_basis(_w((x0 + x1) * 0.5 + 0.6, ytop - 0.6, z), Vector3(x1 - x0 - 0.4, 0.12, 0.16), Basis(Vector3.BACK, -0.17), "steel", false)
	_k.box_basis(_w((x0 + x1) * 0.5 + 0.6, ytop - 0.45, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.6, 0.06, z0 - z1 - 0.4), Basis(Vector3.BACK, -0.17), "sport_blue", false)
	# vallas publicitarias en el borde del pontón
	var z := z0 - 0.5
	var k := 0
	while z > z1 + 3.5:
		_bx(x0 + 0.05, x0 + 0.15, y, y + 0.9, z - 3.0, z, "graphite")
		_bx(x0 - 0.01, x0 + 0.05, y + 0.08, y + 0.82, z - 2.9, z - 0.1, ["sport_blue", "sport_yellow", "mat_red", "sport_orange"][k % 4])
		var ad := Label3D.new()
		ad.text = ["FREERUN", "PARQUE EXTREMO", "NOVA DREAMS", "DESAFÍOS"][k % 4]
		ad.font_size = 64
		ad.pixel_size = 0.0065
		ad.outline_size = 0
		ad.modulate = Color(0.06, 0.06, 0.1) if k % 4 == 1 else Color(1, 1, 1)
		ad.shaded = true
		ad.position = _w(x0 - 0.02, y + 0.45, z - 1.5)
		ad.rotation.y = -PI * 0.5
		ad.visibility_range_end = 120.0
		_park.add_child(ad)
		z -= 3.2
		k += 1
	_crowd(x0, x1, y, z0, z1, rows)
	_flood(x1 - 0.2, z0 - 0.4, y)
	_flood(x1 - 0.2, z1 + 0.4, y)

## Público sentado: dos MultiMesh (cuerpos de colores y cabezas), una llamada de dibujo cada uno
static func _crowd(x0: float, x1: float, y: float, z0: float, z1: float, rows: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var pos: Array = []
	for r in rows:
		var xa := x0 + 1.2 + r * 0.85 + 0.32
		var ya := y + r * 0.42 + 0.62
		var z := z0 - 1.1
		while z > z1 + 1.0:
			if rng.randf() < 0.72:
				pos.append(Vector3(xa + rng.randf_range(-0.04, 0.04), ya, z))
			z -= 0.55
	var body := CapsuleMesh.new()
	body.radius = 0.2
	body.height = 0.78
	body.radial_segments = 8
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.12
	head.height = 0.24
	head.radial_segments = 8
	head.rings = 4
	var shirts := [Color("e8413a"), Color("2f6fe0"), Color("f2c230"), Color("f2f2ee"), Color("27b36a"), Color("1d1f26"), Color("ff8a2a"), Color("8a4fe0")]
	var skins := [Color("f1c7a5"), Color("d9a37a"), Color("a86d45"), Color("6b4226")]
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = body if part == 0 else head
		mm.instance_count = pos.size()
		for i in pos.size():
			var p: Vector3 = pos[i]
			var off := Vector3(0, 0.39, 0) if part == 0 else Vector3(-0.03, 0.9, 0)
			mm.set_instance_transform(i, Transform3D(Basis(), _w(p.x, p.y, p.z) + off))
			mm.set_instance_color(i, shirts[(i * 7 + i / 3) % shirts.size()] if part == 0 else skins[(i * 5) % skins.size()])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.8
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 160.0
		_park.add_child(mi)

## Dique de escollera a la izquierda (todas las pruebas); con `mills`, molinos encima
static func _breakwater(z0: float, z1: float, mills: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var z := z0 + 8.0
	while z > z1 - 12.0:
		var s := Vector3(rng.randf_range(2.2, 3.6), rng.randf_range(1.4, 2.6), rng.randf_range(2.2, 3.4))
		_k.rock(_w(-19.0 + rng.randf_range(-1.5, 1.5), ChallengePark.SEA_Y + s.y * 0.3, z), s, "rock", rng.randf_range(0, 360), false, 0.22, false)
		_k.rock(_w(-22.5 + rng.randf_range(-1.0, 1.0), ChallengePark.SEA_Y + s.y * 0.15, z - 1.2), s * 0.9, "rock_d", rng.randf_range(0, 360), false, 0.22, false)
		z -= rng.randf_range(2.0, 2.8)
	# paseo de hormigón sobre la escollera
	_bx(-22.0, -17.5, ChallengePark.SEA_Y + 1.2, ChallengePark.SEA_Y + 1.6, z1 - 10.0, z0 + 8.0, "arena_conc", false, 0.05)
	_railing(-17.6, z0 + 7.8, z1 - 9.8, ChallengePark.SEA_Y + 1.6, 1.0)
	var zz := z0 + 4.0
	while zz > z1 - 8.0:
		_lamp(-17.9, zz, ChallengePark.SEA_Y + 1.6)
		zz -= 12.0

# ------------------------------------------------------------------ tema: LOS MOLINOS

## Dique con tres molinos gigantes que giran, sala de máquinas y engranajes a la vista
static func _molinos(z0: float, z1: float) -> void:
	_breakwater(z0, z1, true)
	var base := ChallengePark.SEA_Y + 1.6
	var zs := [lerpf(z0, z1, 0.12), lerpf(z0, z1, 0.5), lerpf(z0, z1, 0.88)]
	for i in 3:
		var z: float = zs[i]
		var h := 15.0 + i * 1.5
		# torre troncocónica por tramos (hormigón blanco), anillos y nacelle
		for k in 5:
			var r := 1.5 - k * 0.16
			_k.cyl(_w(-20.0, base + h * (k + 0.5) / 5.0, z), r, h / 5.0 + 0.02, "stucco_w", false, Basis(), 14)
			_k.cyl(_w(-20.0, base + h * (k + 1) / 5.0, z), r + 0.06, 0.14, "cont_r" if k % 2 == 0 else "graphite", false, Basis(), 14)
		_k.cyl(_w(-20.0, base + 0.4, z), 2.1, 0.8, "arena_conc_d", false, Basis(), 14)
		_bx(-21.0, -18.6, base + h, base + h + 1.3, z - 0.75, z + 0.75, "cont_w", false, 0.12)
		_bx(-18.6, -18.4, base + h + 0.1, base + h + 1.2, z - 0.6, z + 0.6, "graphite")
		# rotor (gira: nodo propio)
		var rotor := Node3D.new()
		rotor.position = _w(-18.0, base + h + 0.65, z)
		rotor.name = "Rotor%d" % i
		_park.add_child(rotor)
		_park.spinners.append([rotor, Vector3.RIGHT, 0.55 + i * 0.12])
		var hub := CylinderMesh.new()
		hub.top_radius = 0.2
		hub.bottom_radius = 0.55
		hub.height = 0.8
		_park.add_mesh(rotor, hub, Vector3.ZERO, "cont_w", Vector3(0, 0, -PI * 0.5))
		for b in 3:
			var arm := Node3D.new()
			arm.rotation.x = TAU * b / 3.0
			rotor.add_child(arm)
			var blade := BoxMesh.new()
			blade.size = Vector3(0.12, 8.0, 0.7)
			_park.add_mesh(arm, blade, Vector3(0.1, 4.3, 0.1), "cont_w")
			var tip := BoxMesh.new()
			tip.size = Vector3(0.13, 1.2, 0.5)
			_park.add_mesh(arm, tip, Vector3(0.1, 7.8, 0.1), "cont_r")
	# sala de máquinas en el dique: nave con chimenea, depósitos y tuberías hasta el campo
	var zm: float = lerpf(z0, z1, 0.31)
	_bx(-24.5, -17.8, base, base + 5.0, zm - 4.0, zm + 4.0, "brick", false, 0.05)
	_bx(-24.8, -17.5, base + 5.0, base + 5.4, zm - 4.3, zm + 4.3, "graphite", false, 0.04)
	for k in 3:
		_bx(-17.85, -17.75, base + 1.2, base + 4.0, zm - 3.0 + k * 2.2, zm - 1.6 + k * 2.2, "glass_w")
	_k.cyl(_w(-22.8, base + 9.0, zm + 2.5), 0.55, 8.0, "brick", false, Basis(), 12)
	_k.cyl(_w(-22.8, base + 13.1, zm + 2.5), 0.65, 0.3, "graphite", false, Basis(), 12)
	for k in 2:
		_k.cyl(_w(-15.6, base + 1.4, zm - 2.0 + k * 3.0), 1.1, 2.8, "metal_y", false, Basis(), 14)
		_k.cyl(_w(-15.6, base + 2.85, zm - 2.0 + k * 3.0), 1.15, 0.1, "graphite", false, Basis(), 14)
	_smoke(_w(-22.8, base + 13.4, zm + 2.5))
	# Tuberías desde la sala de máquinas a los mecanismos (por debajo de las plataformas)
	for h in _park.hazards:
		var hz: float = 0.0
		if h.has("z"):
			hz = float(h.z)
		elif h.has("c"):
			hz = h.c.z
		else:
			hz = h.piv.z
		_k.pipe(_w(-17.6, ChallengePark.SEA_Y + 0.15, hz), _w(-3.0, ChallengePark.SEA_Y + 0.15, hz), 0.2, "steel", false)
		for xx in [-15.0, -11.0, -7.0, -3.4]:
			_k.cyl(_w(xx, ChallengePark.SEA_Y + 0.15, hz), 0.27, 0.22, "metal_y", false, Basis(Vector3.BACK, PI * 0.5), 10)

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

## Fuente de agua (partículas): chorro vertical con espuma
static func _fountain(p: Vector3) -> void:
	var cp := CPUParticles3D.new()
	cp.amount = 48
	cp.lifetime = 1.6
	cp.position = p
	cp.direction = Vector3.UP
	cp.spread = 7.0
	cp.initial_velocity_min = 8.0
	cp.initial_velocity_max = 9.5
	cp.gravity = Vector3(0, -9.8, 0)
	cp.scale_amount_min = 0.25
	cp.scale_amount_max = 0.5
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.92, 0.97, 1.0, 0.55)
	m.albedo_texture = load("res://assets/textures/world/cloud.png")
	q.material = m
	cp.mesh = q
	cp.visibility_range_end = 180.0
	_park.add_child(cp)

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

## Montañas al fondo de la bahía y nubes (las mismas piezas que la arena costera)
static func _landscape() -> void:
	ArenaBuilder._c = {"anchor": ChallengePark.ORIGIN, "yaw": 0.0}
	ArenaBuilder._kit = _k
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	ArenaBuilder._mountains(rng, [
		[-120.0, -820.0, 900.0, 220.0, 210.0, 0.55],
		[520.0, -700.0, 700.0, 240.0, 170.0, 0.4],
		[-650.0, -1050.0, 900.0, 300.0, 300.0, 0.85],
		[820.0, -150.0, 300.0, 700.0, 160.0, 0.6],
	])
	ArenaBuilder._clouds(rng, -200.0)
