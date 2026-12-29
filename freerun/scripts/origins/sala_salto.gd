class_name SalaSalto
extends Node3D
## TEMPLO · Sala 1 · LA SALA DEL SALTO. Se entra desde el mapa por EL TAJO DE LOS CANTEROS (TajoCanteros).
## Una nave de columnas gastadas sobre un aljibe seco, a siete metros. Arriba, a la vista desde la puerta, el
## Sello 1 tras una reja con tres luces apagadas. Las tres firmas que las encienden están abajo, en EL LABERINTO.
##   LAS PAREJAS ............ doce columnas unidas de dos en dos: al pisar una sube su pareja; la que dejas se hunde
##   LA ESCALERA QUE OLVIDA . ménsulas que bajan 40 cm cada vez que las pisas · llevan a la galería y a la rueda
##   EL LABERINTO ........... se lee desde lo alto antes de bajar. Rendijas de 50 cm, lanzas, losas falsas
##                            y una esfera que echa a rodar al coger la tercera firma
##   LAS ESPIGAS ............ cinco columnas de un palmo: de pie en pie, sin apoyar el segundo
##   LA LOSA DEL CORK ....... solo despierta si caes en ella con un cork
##   LA CRIPTA ANCESTRAL .. secreta: abajo hay una base sin columna y, detrás, una rendija a ras de arena
##   EL FRISO y EL PALOMAR .. nueve metros colgado por la cornisa del sur, hasta el cuarto de los sellos de barro
##   LA COLUMNA SOLA ........ precisión de 3 m a un capitel de 40 cm, con una moneda encima
##   EL PASO DE VUELTA ...... se abre con el Sello y une la galería con la puerta
## x: este · z: sur · y = 0 el suelo de la puerta.

signal suena(que: String, vol: float, tono: float)
signal logro(id: String)
signal voz(lineas: Array)
signal pista(texto: String)

const AN := 11.0                         # media anchura
const N0 := -17.0
const S1 := 17.0
const HON := -7.0
const TEC := 11.0
const MZ := -0.5                         # borde sur del laberinto
const CEL := 2.75
const GR := 0.45                         # grueso de sus muros
const ALM := 4.6                         # y su alto
const PAR := [[Vector2i(2, 0), Vector2i(0, 0)], [Vector2i(0, 1), Vector2i(3, 2)], [Vector2i(3, 1), Vector2i(2, 2)],
	[Vector2i(3, 0), Vector2i(1, 2)], [Vector2i(1, 1), Vector2i(2, 1)], [Vector2i(0, 2), Vector2i(1, 0)]]
const ARRIBA := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, 2)]
const SOLUCION := [Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(3, 2)]
const BAJA := 4.4                        # lo que se hunde una columna
## Pasos abiertos del laberinto: celda (columna 0-7 de oeste a este, fila 0-5 de sur a norte) → celda
const PASOS := [[7,0,6,0],[6,0,5,0],[5,0,4,0],[3,0,2,0],[2,0,1,0],[1,0,0,0], [0,0,0,1],[0,1,0,2],[1,0,1,1],[1,1,2,1],[2,1,3,1],
	[0,2,1,2],[1,2,2,2],[2,2,3,2], [7,0,7,1],[7,1,6,1],[6,1,5,1],[5,1,4,1],[4,1,4,2],[4,2,5,2],[5,2,6,2],[6,2,7,2],
	[0,3,1,3],[1,3,2,3],[2,3,3,3],[3,3,4,3],[4,3,5,3],[5,3,6,3],
	[7,3,7,4],[7,4,6,4],[6,4,5,4],[4,4,3,4],[3,4,2,4],[2,4,1,4],[1,4,0,4],[0,4,0,5],[7,4,7,5],[7,5,6,5],[6,5,5,5],[5,5,4,5],[3,4,3,5],[3,5,2,5],[2,5,1,5]]
## Rendijas, de todos los tipos: [desde, hasta, alto del canto de abajo, grueso]. Las gruesas crecen hacia el lado por el que
## se llega. A ras de suelo: resbalando. Alta y gruesa: tumbado sobre la piedra. Alta y fina: de cabeza y rodando.
const REND := [[4,0,3,0,0.0,1.6], [3,2,4,2,0.8,GR], [6,3,7,3,0.0,1.6], [5,4,4,4,0.9,1.6]]
const FIRMAS := [Vector2i(0, 2), Vector2i(7, 2), Vector2i(1, 3)]
const LANZAS := [[Vector2i(6, 1), 0.0], [Vector2i(5, 1), 1.3], [Vector2i(2, 5), 0.5]]
const FALSAS := [Vector2i(5, 2), Vector2i(1, 2)]

var player: PlayerController
var k: RuinsKit
var mech: RuinsMech
var cols := {}                           # Vector2i -> {n, k, va, pareja}
var pisada := Vector2i(-1, -1)
var mens: Array[Dictionary] = []
var lanzas: Array[Dictionary] = []
var falsas: Array[Dictionary] = []
var firmas: Array[Dictionary] = []
var espigas: Array[Dictionary] = []
var bola := {}
var subida := {}
var rueda := {}                          # la rueda de la galería: abre el laberinto
var puertas := {}                        # laberinto, corredor, sello, cofre, losa
var losa := {}
var sello := {}
var reloj := 0.0
var hechos := {}
var _golpe := 0.0
var _racha := 0
var _pie_ult := -1

static func celda(c: Vector2i) -> Vector3:
	return Vector3(-AN + CEL * (c.x + 0.5), HON, MZ - CEL * (c.y + 0.5))

static func sitio(c: Vector2i) -> Vector3:
	return Vector3(5.4 - 2.7 * c.x, 0.0, 3.8 + 2.7 * c.y)

func setup(pl: PlayerController) -> void:
	player = pl
	player.landed.connect(_cae)
	k = RuinsKit.new(self, "Geo")
	k.chunk_size = 12.0
	k.vis_end = 170.0
	mech = RuinsMech.new()
	mech.player = pl
	add_child(mech)
	mech.sound.connect(func(a, b, c): suena.emit(a, b, c))
	_nave()
	_plataformas()
	_parejas()
	_olvida()
	_laberinto()
	_galeria()
	_espigas()
	_muro_sur()
	_columna_sola()
	_vuelta()
	k.commit()
	# el sillar pulido del Templo no se trepa (se saltaría la sala entera y saldría por el techo): cornisas y cantos sí se agarran
	for b: Node in find_children("*", "StaticBody3D", true, false):
		b.add_to_group("sin_trepar")
	for c: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):   # lo menudo no hace sombra (iPhone)
		if c.get_aabb().size.length() < 1.6 or String(c.get_parent().name).begins_with("Geo") and c.material_override in [k.material("ru_gold"), k.material("ru_dark")]:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ materiales y luces

func _mat(on: bool, col := Color(0.25, 0.78, 1.0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.2, 0.24)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.4 if on else 0.05
	return m

## Une en una sola malla los dibujos sueltos de una pieza que comparten material (una llamada de dibujo en vez de 33)
func _junta(n: Node3D) -> void:
	var por := {}
	for c in n.get_children():
		if c is MeshInstance3D and c.material_override:
			if not por.has(c.material_override): por[c.material_override] = []
			por[c.material_override].append(c)
	for m: Material in por:
		var st := SurfaceTool.new()
		for c: MeshInstance3D in por[m]:
			st.append_from(c.mesh, 0, c.transform)
			c.free()
		SealTemple.mesh_node(n, st.commit(), m, Vector3.ZERO)

func _enciende(m: StandardMaterial3D, e := 2.4) -> void:
	create_tween().tween_property(m, "emission_energy_multiplier", e, 0.35)

func _fuego(p: Vector3, alcance := 10.0, e := 2.6) -> void:
	k.cyl(p + Vector3.UP * 0.08, 0.16, 0.16, "ru_bronze", false, Basis(), 12)
	k.cyl(p + Vector3.UP * 0.2, 0.28, 0.12, "ru_bronze", false, Basis(), 12)
	TajoCanteros.llama(self, p + Vector3.UP * 0.68, 0.95)
	var l := OmniLight3D.new()
	l.position = p + Vector3.UP * 1.1
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = e
	l.omni_range = alcance
	l.omni_attenuation = 0.9
	l.light_specular = 0.2
	add_child(l)

# ------------------------------------------------------------------ la nave

func _nave() -> void:
	k.block(Vector3(-AN - 1.5, HON - 3.2, N0 - 1.5), Vector3(AN + 1.5, HON - 2.6, S1 + 1.5), "ru_dark")
	k.block(Vector3(-AN, HON - 2.6, MZ), Vector3(AN, HON, S1), "sand")
	for s: float in [-1.0, 1.0]:                      # muros largos con machones, impostas y friso
		var z := S1
		while z > N0 + 0.1:
			var z1 := maxf(z - 4.25, N0)
			var hueco := s > 0.0 and z > 5.0 and z1 < 8.0       # la puerta, al este
			if hueco:
				k.block(Vector3(AN, HON - 0.5, z), Vector3(AN + 1.5, 0, z1), "ru_big")
				k.block(Vector3(AN, 4.4, z), Vector3(AN + 1.5, TEC, z1), "ru_big")
				k.block(Vector3(AN, 0, z), Vector3(AN + 1.5, 4.4, 7.9), "ru_big")
				k.block(Vector3(AN, 0, 5.1), Vector3(AN + 1.5, 4.4, z1), "ru_big")
				k.portal(Vector3(AN + 0.1, 0, 6.5), 2.8, 3.6, 0.7, "ru_stone", false, 90.0)
				k.block(Vector3(AN + 1.5, -0.5, 9), Vector3(AN + 6, 0, 4), "ru_floor")
				k.block(Vector3(AN + 1.5, 0, 9), Vector3(AN + 6, 5, 8.6), "ru_wall")
				k.block(Vector3(AN + 4.2, 0, 4.4), Vector3(AN + 6, 5, 4), "ru_wall")
				k.block(Vector3(AN + 1.5, 2.9, 4.4), Vector3(AN + 4.2, 5, 4), "ru_wall")
				k.block(Vector3(AN + 1.5, 5, 9), Vector3(AN + 6, 5.5, 4), "ru_dark")
			elif s > 0.0 and z1 < N0 + 0.1:                      # arriba, la salida al paso de vuelta
				k.block(Vector3(AN, HON - 0.5, z), Vector3(AN + 1.5, 5.0, z1), "ru_big")
				k.block(Vector3(AN, 7.6, z), Vector3(AN + 1.5, TEC, z1), "ru_big")
				k.block(Vector3(AN, 5.0, z), Vector3(AN + 1.5, 7.6, -14.3), "ru_big")
				k.block(Vector3(AN, 5.0, -16.2), Vector3(AN + 1.5, 7.6, z1), "ru_big")
			else:
				k.block(Vector3(s * AN, HON - 0.5, z), Vector3(s * (AN + 1.5), TEC, z1), "ru_big")
			z = z1
		for q in 9:
			var zp := S1 - 4.25 * q
			if s > 0.0 and absf(zp - 6.5) < 2.4: continue
			k.slab(Vector3(s * AN, HON, zp - 0.38), Vector3(s * (AN - 0.34), 8.2, zp + 0.38), "ru_stone", false, 0.05)
			k.slab(Vector3(s * AN, 8.2, zp - 0.55), Vector3(s * (AN - 0.55), 8.7, zp + 0.55), "ru_stone", false, 0.05)
		k.slab(Vector3(s * AN, 8.7, N0), Vector3(s * (AN - 0.42), 9.5, S1), "ru_glyph", false, 0.05)
		k.slab(Vector3(s * AN, 9.5, N0), Vector3(s * (AN - 0.7), 9.8, S1), "ru_gold", false, 0.05)
		k.slab(Vector3(s * AN, -0.6, N0), Vector3(s * (AN - 0.16), -0.2, S1), "ru_stone", false, 0.04)
	for s: Vector2 in [Vector2(N0, -1.0), Vector2(S1, 1.0)]:
		if s.y < 0.0: k.block(Vector3(-AN - 1.5, HON - 0.5, s.x), Vector3(AN + 1.5, TEC, s.x + s.y * 1.5), "ru_big")
		k.slab(Vector3(-AN, 8.7, s.x), Vector3(AN, 9.5, s.x - s.y * 0.42), "ru_glyph", false, 0.05)
		k.slab(Vector3(-AN, 9.5, s.x), Vector3(AN, 9.8, s.x - s.y * 0.7), "ru_gold", false, 0.05)
	# bóveda plana de casetones con seis óculos: la luz cae a rayas
	var ojos := [Vector2(-5.5, -11.5), Vector2(5.5, -11.5), Vector2(-5.5, 0), Vector2(5.5, 0), Vector2(-5.5, 11.5), Vector2(5.5, 11.5)]
	for i in 8:
		for j in 12:
			var c := Vector2(-AN + 2.75 * (i + 0.5), N0 + 34.0 / 12 * (j + 0.5))
			var ojo := false
			for o: Vector2 in ojos: ojo = ojo or (absf(c.x - o.x) < 1.5 and absf(c.y - o.y) < 1.5)
			if ojo: continue
			k.bevel_box(Vector3(c.x, TEC + 0.35, c.y), Vector3(2.75, 0.5, 2.84), "ru_dark", 0.0, false, 0.2)
	for i in 5:
		k.slab(Vector3(-AN + 5.5 * i - 0.3, TEC - 0.5, N0), Vector3(-AN + 5.5 * i + 0.3, TEC + 0.3, S1), "ru_stone", false, 0.06)
	for j in 5:
		k.slab(Vector3(-AN, TEC - 0.42, N0 + 8.5 * j - 0.3), Vector3(AN, TEC + 0.3, N0 + 8.5 * j + 0.3), "ru_stone", false, 0.06)
	for o: Vector2 in ojos:
		var r := CylinderMesh.new()
		r.top_radius = 0.9; r.bottom_radius = 1.5; r.height = TEC - HON; r.cap_top = false; r.cap_bottom = false; r.radial_segments = 16
		var m := SealTemple.emissive("rayo_salto", Color(1.0, 0.86, 0.62), 0.5, 0.045)
		SealTemple.mesh_node(self, r, m, Vector3(o.x, (TEC + HON) * 0.5, o.y))
		var l := SpotLight3D.new()
		l.position = Vector3(o.x, TEC - 0.2, o.y)
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.light_color = Color(1.0, 0.9, 0.72)
		l.light_energy = 7.0
		l.spot_range = 24.0
		l.spot_angle = 24.0
		l.spot_attenuation = 0.5
		add_child(l)

func _plataformas() -> void:
	# E: la puerta · O: al otro lado de Las Parejas · SO: la losa del cork
	for q: Array in [[8.1, AN, 3.2, 14.8], [-AN, -4.9, 4.4, 9.4], [-AN, -7.0, 11.2, 16.0]]:
		k.slab(Vector3(q[0], -0.5, q[2]), Vector3(q[1], 0, q[3]), "ru_floor", true, 0.05)
		k.slab(Vector3(q[0] + 0.1, -0.72, q[2] + 0.1), Vector3(q[1], -0.5, q[3] - 0.1), "ru_gold", false, 0.03)
		k.slab(Vector3(q[0] + 0.35, HON, q[2] + 0.35), Vector3(q[1], -0.72, q[3] - 0.35), "ru_wall", true, 0.05)
	# por aquí se vuelve arriba desde la arena: sillares caídos contra la plataforma del oeste
	for i in 3:
		k.slab(Vector3(-AN, HON - 0.2, 4.7 - 1.35 * i), Vector3(-8.7, -1.75 - 1.75 * i, 3.4 - 1.35 * i), "ru_dark", true, 0.08)
	k.rubble(Vector3(-7.6, HON, 1.6), 1.0, 9, 11)
	k.rubble(Vector3(9.6, HON, 1.2), 1.1, 9, 12)
	for q: float in [3.8, 14.2]:
		_fuego(Vector3(10.4, 0.0, q), 11.0)
	_fuego(Vector3(-10.4, 0.0, 9.0))
	_fuego(Vector3(-10.4, 0.0, 15.4))

# ------------------------------------------------------------------ LAS PAREJAS

## Dibujo del capitel: 1 a 6 rombos de bronce. Las dos columnas de una pareja llevan el mismo.
func _parejas() -> void:
	for i in PAR.size():
		for j in 2:
			var c: Vector2i = PAR[i][j]
			var m := _mat(false, [Color(0.25, 0.78, 1.0), Color(1.0, 0.6, 0.15), Color(0.5, 1.0, 0.45), Color(1.0, 0.35, 0.3), Color(0.8, 0.5, 1.0), Color(1.0, 0.95, 0.6)][i])
			var n := RuinsMech.body(self, sitio(c), Vector3(1.35, 7.4, 1.35), func(kk: RuinsKit):
				kk.cyl(Vector3(0, -4.0, 0), 0.5, 6.8, "ru_stone~", false, Basis(), 16)
				for y in 4: kk.cyl(Vector3(0, -1.6 - 1.5 * y, 0), 0.53, 0.07, "ru_dark~", false, Basis(), 16)
				kk.cyl(Vector3(0, -0.6, 0), 0.6, 0.16, "ru_gold~", false, Basis(), 16)
				kk.bevel_box(Vector3(0, -0.26, 0), Vector3(1.35, 0.52, 1.35), "ru_stone~", 0.0, false, 0.07), Vector3(0, -3.7, 0))
			for a in i + 1:                    # se leen en la tapa y en las cuatro caras
				var q := Vector2.from_angle(TAU * a / (i + 1) + 0.5) * (0.34 if i else 0.0)
				var b := BoxMesh.new()
				b.size = Vector3(0.15, 0.03, 0.15)
				SealTemple.mesh_node(n, b, m, Vector3(q.x, 0.005, q.y)).rotation.y = PI / 4
				for f in 4:
					var w := SealTemple.mesh_node(n, b, m, Vector3.ZERO)
					w.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * f), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI / 4), Vector3((a - i * 0.5) * 0.2, -0.26, 0.68))
					w.scale = Vector3(0.7, 0.7, 0.7)
			_junta(n)
			var up := c in ARRIBA
			cols[c] = {"n": n, "k": 1.0 if up else 0.0, "va": 1.0 if up else 0.0, "pareja": PAR[i][1 - j], "m": m, "t": 0.0}

func _encima(p: Vector3, medio: Vector2, alto: float) -> bool:
	var q := to_local(player.global_position)
	return absf(q.x - p.x) < medio.x + 0.2 and absf(q.z - p.z) < medio.y + 0.2 and q.y > alto - 0.15 and q.y < alto + 0.3 and player.is_on_floor()

func recoloca() -> void:
	for c: Vector2i in cols: cols[c].va = 1.0 if c in ARRIBA else 0.0
	pisada = Vector2i(-1, -1)

func _tick_parejas(dt: float) -> void:
	var ahora := Vector2i(-1, -1)
	for c: Vector2i in cols:
		var e: Dictionary = cols[c]
		if _encima(sitio(c), Vector2(0.68, 0.68), (e.n as Node3D).position.y) and float(e.k) > 0.5: ahora = c
	if ahora.x >= 0 and ahora != pisada:
		if pisada.x >= 0:
			cols[pisada].va = 0.0
		pisada = ahora
		cols[ahora].va = 1.0
		cols[cols[ahora].pareja].va = 1.0
		if cols[ahora].pareja in [pisada]: pass
		_enciende(cols[ahora].m)
		suena.emit("stone", 0.7, 0.8)
	var q := to_local(player.global_position)
	if player.is_on_floor() and (q.x > 8.0 and q.y > -0.4 or q.y < HON + 1.0) and pisada.x >= 0:
		recoloca()                              # de vuelta en la puerta o caído a la arena: el puzle empieza otra vez
	if q.x < -4.9 and q.y > -0.3 and q.z > 4.0 and player.is_on_floor() and pisada.x == 3:
		_hecho("parejas")
	for c: Vector2i in cols:
		var e: Dictionary = cols[c]
		if e.k != e.va:
			var baja: bool = e.va < e.k
			e.k = move_toward(float(e.k), float(e.va), dt / (1.6 if baja else 0.8))
		(e.n as Node3D).position.y = -BAJA * (1.0 - smoothstep(0.0, 1.0, float(e.k))) - (0.05 if c == pisada else 0.0)

# ------------------------------------------------------------------ LA ESCALERA QUE OLVIDA

func _olvida() -> void:
	for i in 7:
		var p := Vector3(-AN + 0.95, 0.75 + 0.66 * i, 2.4 - 2.25 * i)
		var n := RuinsMech.body(self, p, Vector3(1.9, 0.5, 1.5), func(kk: RuinsKit):
			kk.bevel_box(Vector3.ZERO, Vector3(1.9, 0.5, 1.5), "ru_stone~", 0.0, false, 0.07)
			kk.bevel_box(Vector3(0.93, 0, 0), Vector3(0.1, 0.3, 1.2), "ru_gold~", 0.0, false, 0.03)
			kk.bevel_box(Vector3(-0.5, -0.45, 0), Vector3(0.9, 0.5, 0.8), "ru_stone~", 0.0, false, 0.12), Vector3(0, 0, 0))
		n.position.y -= 0.25
		k.slab(Vector3(-AN, p.y - 2.6, p.z - 0.55), Vector3(-AN + 0.12, p.y + 0.3, p.z + 0.55), "ru_dark", false, 0.03)     # la corredera gastada
		mens.append({"n": n, "p": p, "baja": 0.0, "va": 0.0, "en": false, "t": 0.0})

func _tick_olvida(dt: float) -> void:
	for e in mens:
		var y: float = e.p.y - float(e.baja)
		var en := _encima(Vector3(e.p.x, 0, e.p.z), Vector2(0.95, 0.75), y)
		if en and not e.en:
			e.va = minf(float(e.va) + 0.4, 1.6)
			e.t = 0.0
			suena.emit("stone", 0.5, 1.1)
		e.en = en
		e.t = float(e.t) + dt
		if not en and float(e.t) > 14.0: e.va = 0.0          # con el rato, vuelve
		e.baja = move_toward(float(e.baja), float(e.va), dt * (0.9 if float(e.va) > float(e.baja) else 0.3))
		(e.n as Node3D).position.y = e.p.y - 0.25 - float(e.baja)

# ------------------------------------------------------------------ EL LABERINTO

func _entre(a: Vector2i, b: Vector2i) -> bool:
	for q: Array in PASOS:
		if (Vector2i(q[0], q[1]) == a and Vector2i(q[2], q[3]) == b) or (Vector2i(q[0], q[1]) == b and Vector2i(q[2], q[3]) == a): return true
	return false

func _rend(a: Vector2i, b: Vector2i) -> float:
	for q: Array in REND:
		if (Vector2i(q[0], q[1]) == a and Vector2i(q[2], q[3]) == b) or (Vector2i(q[0], q[1]) == b and Vector2i(q[2], q[3]) == a): return q[4]
	return -1.0

## Lienzo de muro en el lado este (dx 1) o norte (dx 0) de una celda, con su albardilla
func _muro(c: Vector3, este: bool, y0: float, y1: float, remate := true, caras := []) -> void:
	var h := CEL * 0.5
	var g := GR * 0.5
	var a := c + (Vector3(h - g, y0, h + g) if este else Vector3(-h - g, y0, -h + g))
	var b := c + (Vector3(h + g, y1, -h - g) if este else Vector3(h + g, y1, -h - g))
	if not caras.is_empty():
		a.x = caras[0]; b.x = caras[1]
	k.slab(a, b, "ru_wall", true, 0.04)
	if remate:
		var o := Vector3(0.07, 0, 0.07)
		var lo := Vector3(minf(a.x, b.x), b.y, minf(a.z, b.z)); var hi := Vector3(maxf(a.x, b.x), b.y + 0.16, maxf(a.z, b.z))
		k.slab(lo - o, hi + o, "ru_stone", true, 0.05)

func _laberinto() -> void:
	for x in 8:                                 # suelo por celdas: donde hay losa falsa, un pozo
		for y in 6:
			var c := celda(Vector2i(x, y))
			if Vector2i(x, y) in FALSAS:
				k.block(c + Vector3(-CEL * 0.5, -2.6, CEL * 0.5), c + Vector3(CEL * 0.5, -2.4, -CEL * 0.5), "sand")
				continue
			k.block(c + Vector3(-CEL * 0.5, -2.6, CEL * 0.5), c + Vector3(CEL * 0.5, 0, -CEL * 0.5), "ru_floor")
	for x in 8:
		for y in 6:
			var c := celda(Vector2i(x, y))
			if x < 7 and not _entre(Vector2i(x, y), Vector2i(x + 1, y)): _tabique(c, Vector2i(x, y), Vector2i(x + 1, y), true)
			if y < 5 and not _entre(Vector2i(x, y), Vector2i(x, y + 1)): _tabique(c, Vector2i(x, y), Vector2i(x, y + 1), false)
			if y == 0:                              # fachada sur, con la entrada en la celda 6
				var f := c + Vector3(0, 0, CEL)
				if x != 6: _muro(f, false, 0.0, ALM)
				else:
					_muro(f, false, 3.0, ALM)
					k.slab(f + Vector3(-CEL * 0.5, 3.0, -CEL * 0.5 + 0.32), f + Vector3(CEL * 0.5, 3.5, -CEL * 0.5 - 0.32), "ru_glyph_on", false, 0.05)
					puertas["laberinto"] = mech.gate(self, f + Vector3(0, 0, -CEL * 0.5), CEL - GR, 3.0)
	# el corredor de la esfera se abre con las dos primeras firmas
	var d := celda(Vector2i(3, 2)) + Vector3(0, 0, -CEL * 0.5)
	puertas["corredor"] = mech.gate(self, d, CEL - GR, 3.0)
	for i in FIRMAS.size(): _firma(i, celda(FIRMAS[i]) + Vector3([-0.7, 0.7, 1.15][i], 0, 0))
	for q: Array in LANZAS: _lanza(celda(q[0]), float(q[1]))
	for q: Vector2i in FALSAS: _falsa(celda(q))
	# la esfera espera sobre su rampa, a la vista, al fondo del corredor
	var e := celda(Vector2i(0, 3))
	k.slab(e + Vector3(-CEL * 0.5, 0, CEL * 0.5 - 0.2), e + Vector3(0.2, 2.2, -CEL * 0.5 + 0.2), "ru_big", true, 0.06)
	k.ramp(e + Vector3(0.2, 2.2, 0), e + Vector3(CEL * 0.95, 0.0, 0), CEL - GR, "ru_stone", 0.3)
	bola = mech.ball(self, [e + Vector3(-0.1, 3.2, 0), e + Vector3(0.5, 3.0, 0), e + Vector3(CEL + 0.1, 1.0, 0), celda(Vector2i(6, 3)) + Vector3(CEL * 0.5 - 2.42, 1.0, 0)], 1.0, 6.4)
	(bola.node as Node3D).visible = true
	var cb := CollisionShape3D.new()         # parada es una piedra maciza; rodando, golpea (RuinsMech._strike)
	var eb := SphereShape3D.new()
	eb.radius = 1.0
	cb.shape = eb
	(bola.node as Node3D).add_child(cb)
	bola.cs = cb
	bola.on_reach.append([float(bola.len) - 0.1, func():
		suena.emit("stone", 1.0, 0.45)
		mech.dust(celda(Vector2i(6, 3)) + Vector3(CEL * 0.5 - 1.4, 1.0, 0), Vector3(0.4, 1.0, 1.0)), false])
	# salida: la losa de contrapeso sube a la galería
	var s := celda(Vector2i(1, 5))
	subida = mech.lift(self, s + Vector3.UP * 0.4, Vector2(2.1, 2.1), 5.0 - HON - 0.4, 7.0, Vector3(-CEL * 0.98, 0, 0))
	for q: Vector2i in [Vector2i(5, 0), Vector2i(1, 1), Vector2i(4, 2), Vector2i(4, 3), Vector2i(7, 4), Vector2i(3, 4), Vector2i(6, 5)]:
		_antorcha(q)
	_cofre("K02", celda(Vector2i(0, 5)) + Vector3(0, 0, -0.5))
	_cofre("K05", celda(Vector2i(4, 5)))

func _antorcha(q: Vector2i) -> void:
	# en el primer lado que tenga muro
	for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
		if _entre(q, q + d) or _rend(q, q + d) >= 0.0 or q == Vector2i(3, 2): continue
		var w := celda(q) + Vector3(d.x, 0, -d.y) * (CEL * 0.5 - GR * 0.5 - 0.2)
		k.bevel_box(w + Vector3(d.x, 0, -d.y) * 0.1 + Vector3.UP * 2.7, Vector3(0.3, 0.2, 0.3), "ru_bronze", 0.0, false, 0.03)
		_fuego(w + Vector3.UP * 2.8, 7.5, 2.2)
		return

func _tabique(c: Vector3, a: Vector2i, b: Vector2i, este: bool) -> void:
	if a == Vector2i(3, 2) and b == Vector2i(3, 3):
		_muro(c, este, 3.0, ALM)               # encima de la verja del corredor
		return
	var bajo := _rend(a, b)
	if bajo < 0.0:
		_muro(c, este, 0.0, ALM)
		return
	var x := c.x + CEL * 0.5
	var ca := [x - GR * 0.5, x + GR * 0.5]     # las dos caras del muro
	for q: Array in REND:
		if Vector2i(mini(q[0], q[2]), q[1]) == a:
			if int(q[0]) == a.x: ca[0] = ca[1] - float(q[5])
			else: ca[1] = ca[0] + float(q[5])
	if bajo > 0.0: _muro(c, este, 0.0, bajo, false, ca)
	_muro(c, este, bajo + 0.5, ALM, true, ca)
	                                           # canto de bronce: así se reconoce una rendija desde lejos
	for s: float in [ca[0] - 0.02, ca[1] + 0.02]:
		k.bevel_box(Vector3(s, c.y + bajo + 0.62, c.z), Vector3(0.05, 0.2, CEL - GR - 0.1), "ru_gold", 0.0, false, 0.015)
		if bajo > 0.0: k.bevel_box(Vector3(s, c.y + bajo - 0.12, c.z), Vector3(0.05, 0.2, CEL - GR - 0.1), "ru_gold", 0.0, false, 0.015)

## Firma del cantero: placa de bronce en el suelo que se queda encendida
func _firma(i: int, p: Vector3) -> void:
	var m := _mat(false)
	var n := RuinsMech.body(self, p + Vector3.UP * -0.03, Vector3(1.2, 0.14, 1.2), func(kk: RuinsKit):
		kk.bevel_box(Vector3.ZERO, Vector3(1.2, 0.14, 1.2), "ru_gold~", 0.0, false, 0.04))
	for a in i + 1:
		var b := BoxMesh.new()
		b.size = Vector3(0.12, 0.04, 0.6)
		SealTemple.mesh_node(n, b, m, Vector3((a - i * 0.5) * 0.26, 0.07, 0))
	firmas.append({"n": n, "p": p, "m": m, "on": false, "luz": null})

func _lanza(c: Vector3, fase: float) -> void:
	var n := Node3D.new()
	n.position = c
	add_child(n)
	var kk := RuinsKit.new(n, "Mesh")
	kk.chunk_size = 1000000.0
	kk.vis_end = 60.0
	for i in 4:
		for j in 4:
			var q := Vector3(-0.84 + 0.56 * i, 0, -0.84 + 0.56 * j)
			kk.cyl(q + Vector3.UP * -0.85, 0.035, 1.5, "ru_bronze~", false, Basis(), 8)
			kk.bevel_box(q + Vector3.UP * -0.06, Vector3(0.1, 0.24, 0.1), "ru_gold~", 45.0, false, 0.045)
			k.cyl(c + q + Vector3.UP * 0.008, 0.1, 0.03, "ru_dark", false, Basis(), 10)
	kk.commit()
	var b := StaticBody3D.new()
	b.position = c + Vector3.UP * 0.75
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.9, 1.5, 1.9)
	cs.shape = sh
	cs.disabled = true
	b.add_child(cs)
	add_child(b)
	lanzas.append({"n": n, "c": c, "fase": fase, "cs": cs, "k": 0.0, "avisa": false})

const L_CICLO := 3.6                     # s: 2,1 abajo · 0,6 avisando con las puntas · 0,9 arriba
func _tick_lanzas(dt: float) -> void:
	var q := to_local(player.global_position)
	for e in lanzas:
		var t := fposmod(reloj + float(e.fase), L_CICLO)
		var va := 0.0
		if t > 2.1: va = 0.1
		if t > 2.7: va = 1.0
		if va == 0.1 and not e.avisa and q.distance_to(e.c) < 9.0: suena.emit("plate", 0.4, 1.5)
		e.avisa = va == 0.1
		e.k = move_toward(float(e.k), va, dt * (11.0 if va > float(e.k) else 4.0))
		(e.n as Node3D).position.y = e.c.y + 1.5 * float(e.k)
		var dentro := absf(q.x - e.c.x) < 1.15 and absf(q.z - e.c.z) < 1.15
		if va == 1.0 and dentro and q.y < e.c.y + 1.3 and _golpe <= 0.0 and player.state != PlayerController.State.CRASH:
			_golpe = 1.4
			var fuera := Vector3(signf(q.x - e.c.x) if absf(q.x - e.c.x) > 0.1 else 1.0, 0, 0)
			player.knock(global_basis * (fuera * 4.5 + Vector3.UP * 2.6))
			suena.emit("bail", 0.8, 1.0)
		(e.cs as CollisionShape3D).disabled = float(e.k) < 0.8 or dentro

## Losa falsa: hueca y agrietada. Aguanta seis décimas; corriendo se pasa.
func _falsa(c: Vector3) -> void:
	for i in 2:
		falsas.append(mech.crumble(self, c + Vector3((i - 0.5) * CEL * 0.5, 0.0, 0), Vector3(CEL * 0.5 - 0.03, 0.3, CEL - GR), 0.62, 6.0))
	k.slab(c + Vector3(-CEL * 0.5, -2.4, CEL * 0.5), c + Vector3(-CEL * 0.5 + 0.7, -1.2, CEL * 0.5 - 1.0), "ru_dark", true, 0.06)      # por aquí se sale del pozo
	k.slab(c + Vector3(CEL * 0.5, -2.4, CEL * 0.5), c + Vector3(CEL * 0.5 - 0.7, -1.2, CEL * 0.5 - 1.0), "ru_dark", true, 0.06)

func _tick_firmas() -> void:
	for i in firmas.size():
		var e: Dictionary = firmas[i]
		if e.on or not _encima(e.p, Vector2(0.6, 0.6), float(e.p.y) + 0.04): continue
		e.on = true
		_enciende(e.m)
		if e.luz: _enciende(e.luz, 3.0)
		suena.emit("plate", 0.9, 0.9)
		if i == 2:
			RuinsMech.trigger(bola)
			suena.emit("stone", 1.0, 0.6)
		_hecho("firma%d" % (i + 1))
	puertas.laberinto.hold = hechos.has("rueda")
	puertas.corredor.hold = firmas[0].on and firmas[1].on
	puertas.sello.hold = firmas[0].on and firmas[1].on and firmas[2].on and hechos.has("huida") or hechos.has("sello")
	puertas.vuelta.hold = hechos.has("sello")

# ------------------------------------------------------------------ LA GALERÍA Y EL SELLO

func _galeria() -> void:
	var z0 := N0
	var z1 := N0 + CEL + 0.25
	var s := celda(Vector2i(1, 5))
	for q: Array in [[-AN, s.x - 1.15], [s.x + 1.15, AN]]:          # hueco de la losa que sube
		k.slab(Vector3(q[0], 4.5, z0), Vector3(q[1], 5.0, z1), "ru_floor", true, 0.05)
		k.slab(Vector3(q[0], 4.2, z1 - 0.5), Vector3(q[1], 4.5, z1 - 0.1), "ru_stone", false, 0.05)
	for x: float in [-3.4, 0.6, 4.6]:               # (delante del Sello y del paso de vuelta, ninguna: taparía los dos)
		k.column(Vector3(x, 5.0, z1 - 0.45), 5.6, 0.3)
	for x: float in [-10.0, -4.6, -0.6, 3.4, 7.4, 10.4]:
		k.bevel_box(Vector3(x, 4.1, z1 - 0.35), Vector3(0.5, 0.8, 0.5), "ru_stone", 0.0, false, 0.1)
	# la rueda: al llegar por la escalera
	var r := Node3D.new()
	r.position = Vector3(-9.3, 6.1, z0 + 0.45)
	add_child(r)
	var kk := RuinsKit.new(r, "Rueda")
	kk.chunk_size = 1000000.0
	kk.tube(RuinsMech._ring(0.62).map(func(v: Vector3): return Vector3(v.z, v.y, 0)), RuinsMech._same(0.07, 25), "ru_gold~", 7)
	for a in 4: kk.box_basis(Vector3.ZERO, Vector3(1.2, 0.09, 0.07), Basis(Vector3.BACK, PI * a / 4), "ru_bronze~", false)
	kk.cyl(Vector3.ZERO, 0.14, 0.24, "ru_gold~", false, Basis(Vector3.RIGHT, PI * 0.5), 12)
	kk.commit()
	k.bevel_box(Vector3(-9.3, 6.1, z0 + 0.15), Vector3(0.5, 0.5, 0.4), "ru_bronze", 0.0, false, 0.05)
	rueda = {"n": r, "p": Vector3(-9.3, 5.0, z0 + 1.1), "t": -1.0}
	# el camarín del sello, tras la reja de las tres luces
	k.slab(Vector3(3.0, 5.0, z0), Vector3(3.5, 9.6, z0 + 0.35), "ru_wall", true, 0.05)
	k.slab(Vector3(3.0, 8.0, z0), Vector3(3.5, 9.6, z1), "ru_wall", true, 0.05)
	k.slab(Vector3(2.9, 8.0, z0 + 0.3), Vector3(3.6, 8.5, z1), "ru_glyph", false, 0.05)
	var giro := Node3D.new()
	giro.position = Vector3(3.25, 5.0, (z0 + 0.35 + z1) * 0.5)
	giro.rotation.y = PI * 0.5
	add_child(giro)
	puertas["sello"] = mech.gate(giro, Vector3.ZERO, z1 - z0 - 0.35, 3.0)
	for i in 3:
		var m := _mat(false)
		var b := SphereMesh.new()
		b.radius = 0.16; b.height = 0.32
		SealTemple.mesh_node(self, b, m, Vector3(2.88, 8.95, z0 + 0.8 + 0.75 * i))
		firmas[i].luz = m
	k.slab(Vector3(3.5, 5.0, z1 - 0.12), Vector3(AN, 6.1, z1), "ru_stone", true, 0.04)
	var ps := Vector3(8.6, 5.0, z0 + 1.35)
	k.bevel_box(ps + Vector3.UP * 0.15, Vector3(1.9, 0.3, 1.9), "ru_stone", 0.0, true, 0.06)
	var piv := Node3D.new()
	piv.position = ps + Vector3(0, 1.9, -0.5)
	add_child(piv)
	var k2 := RuinsKit.new(piv, "Sello")
	k2.chunk_size = 1000000.0
	k2.tube(RuinsMech._ring(0.82).map(func(v: Vector3): return Vector3(v.z, v.y, 0)), RuinsMech._same(0.11, 25), "ru_gold~", 7)
	k2.cyl(Vector3.ZERO, 0.7, 0.14, "ru_bronze~", false, Basis(Vector3.RIGHT, PI * 0.5), 22)
	k2.commit()
	var ms := _mat(false)
	var bs := SphereMesh.new()
	bs.radius = 0.2; bs.height = 0.4
	SealTemple.mesh_node(piv, bs, ms, Vector3(0, 0, 0.08))
	var ray := BoxMesh.new()
	ray.size = Vector3(0.07, 0.3, 0.06)
	SealTemple.mesh_node(piv, ray, ms, Vector3(0, 0.44, 0.1))
	sello = {"p": ps + Vector3.UP * 0.3, "m": ms, "n": piv}
	_fuego(Vector3(6.2, 5.0, z0 + 0.5), 8.0)
	_fuego(Vector3(-3.2, 5.0, z0 + 0.5), 9.0)

# ------------------------------------------------------------------ LAS ESPIGAS Y LA LOSA DEL CORK

func _espigas() -> void:
	for i in 5:
		var p := Vector3(5.6 - 2.5 * i, 0.0, 13.0 + (0.15 if i % 2 else -0.15))
		k.cyl(p + Vector3.UP * (HON - 0.4) * 0.5, 0.17, -HON - 0.4, "ru_stone", false, Basis(), 12)
		k.cyl(p + Vector3.UP * -0.3, 0.27, 0.3, "ru_gold", false, Basis(), 14)
		k.bevel_box(p + Vector3.UP * -0.08, Vector3(0.5, 0.16, 0.5), "ru_stone", 0.0, false, 0.03)
		k.collider(p + Vector3.UP * -0.08, Vector3(0.5, 0.16, 0.5))
		k.collider(p + Vector3.UP * (HON - 0.16) * 0.5, Vector3(0.34, -HON - 0.16, 0.34))
		var m := _mat(false, Color(1.0, 0.8, 0.2))
		var t := TorusMesh.new()
		t.inner_radius = 0.13; t.outer_radius = 0.18
		SealTemple.mesh_node(self, t, m, p + Vector3.UP * 0.0)
		espigas.append({"p": p, "m": m})
	# al llegar, el medallón: un cork que caiga en él abre la hornacina
	var c := Vector3(-8.7, 0, 13.6)
	var m2 := _mat(false, Color(1.0, 0.8, 0.2))
	k.cyl(c + Vector3.UP * 0.02, 1.25, 0.06, "ru_bronze", false, Basis(), 28)
	for r: float in [0.55, 1.1]:
		var t2 := TorusMesh.new()
		t2.inner_radius = r - 0.05; t2.outer_radius = r + 0.05
		SealTemple.mesh_node(self, t2, m2, c + Vector3.UP * 0.05)
	for i in 3:                                   # la espiral del cork, tallada
		var b := BoxMesh.new()
		b.size = Vector3(0.07, 0.03, 0.55)
		var w := SealTemple.mesh_node(self, b, m2, c + Vector3(cos(TAU * i / 3) * 0.82, 0.06, sin(TAU * i / 3) * 0.82))
		w.rotation.y = -TAU * i / 3 + 0.6
	losa = {"p": c, "m": m2}
	k.slab(Vector3(-AN, 0, 16.0), Vector3(-10.0, 3.0, 15.7), "ru_stone", false, 0.05)
	_cofre("K01", Vector3(-10.2, 0, 11.9))
	_cofre("K03", Vector3(-10.2, 0, 14.6))

var cofres := {}
## Cofre: se abre al acercarse si se ha ganado
func _cofre(id: String, p: Vector3) -> void:
	k.bevel_box(p + Vector3.UP * 0.25, Vector3(0.9, 0.5, 0.6), "ru_bronze", 0.0, true, 0.05)
	for s: float in [-0.3, 0.3]: k.bevel_box(p + Vector3(s, 0.26, 0), Vector3(0.09, 0.53, 0.63), "ru_gold", 0.0, false, 0.02)
	var t := Node3D.new()
	t.position = p + Vector3(0, 0.5, -0.3)
	add_child(t)
	var kk := RuinsKit.new(t, "Tapa")
	kk.chunk_size = 1000000.0
	kk.bevel_box(Vector3(0, 0.1, 0.3), Vector3(0.92, 0.2, 0.62), "ru_bronze~", 0.0, false, 0.07)
	kk.bevel_box(Vector3(0, 0.08, 0.61), Vector3(0.16, 0.2, 0.05), "ru_gold~", 0.0, false, 0.02)
	kk.commit()
	cofres[id] = {"p": p, "t": t, "on": false}

const GANA := {"K01": "espigas", "K03": "cork", "K02": "", "K05": ""}
func _tick_cofres() -> void:
	var q := to_local(player.global_position)
	for id: String in cofres:
		var e: Dictionary = cofres[id]
		if e.on or q.distance_to(e.p) > 1.5 or GANA[id] != "" and not hechos.has(GANA[id]): continue
		e.on = true
		create_tween().tween_property(e.t, "rotation:x", -1.7, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		suena.emit("plate", 0.8, 1.3)
		_hecho(id)

func _cae(r: Dictionary) -> void:
	var tr = r.get("trick", {})
	var q := to_local(player.global_position)
	if tr is Dictionary and String(tr.get("name", "")).contains("Cork") and r.get("quality", "") != "crash" and Vector2(q.x - losa.p.x, q.z - losa.p.z).length() < 1.7 and absf(q.y) < 0.4:
		_enciende(losa.m)
		_hecho("cork")

func _tick_espigas() -> void:
	if not player.is_on_floor(): return
	var q := to_local(player.global_position)
	for i in 5:
		var p: Vector3 = espigas[i].p
		if Vector2(q.x - p.x, q.z - p.z).length() < 0.5 and absf(q.y) < 0.3:
			if i == _pie_ult: return
			_racha = _racha + 1 if i == _pie_ult + 1 and player.one_foot_q else (1 if i == 0 and player.one_foot_q else 0)
			_pie_ult = i
			if _racha == i + 1: _enciende(espigas[i].m)
			if _racha == 5: _hecho("espigas")
			return
	if _racha < 5 and _pie_ult >= 0:
		for e in espigas: _enciende(e.m, 0.05)
	_racha = 0 if _racha < 5 else 5
	_pie_ult = -1

func _hecho(que: String) -> void:
	if hechos.has(que): return
	hechos[que] = true
	logro.emit(que)

# ------------------------------------------------------------------ EL MURO DEL SUR: cripta, friso y palomar

const REN_S := [3.0, 5.7]                # rendija de la cripta, de oeste a este
const PAL := [-3.4, -0.2, 2.6]           # boca del palomar: x, x, suelo
const FRISO := [[7.7, 5.0], [4.3, 1.4], [0.7, -0.2]]
var piezas := {}                         # lo que se recoge: id -> {n, p}

func _muro_sur() -> void:
	var z := S1
	k.block(Vector3(-AN - 1.5, HON - 0.5, z), Vector3(PAL[0], TEC, z + 1.5), "ru_big")
	k.block(Vector3(PAL[0], HON - 0.5, z), Vector3(PAL[1], PAL[2] - 0.5, z + 1.5), "ru_big")
	k.block(Vector3(PAL[0], PAL[2] + 2.5, z), Vector3(PAL[1], TEC, z + 1.5), "ru_big")
	k.block(Vector3(PAL[1], HON - 0.5, z), Vector3(REN_S[0], TEC, z + 1.5), "ru_big")
	k.block(Vector3(REN_S[0], HON - 0.5, z), Vector3(REN_S[1], HON, z + 1.5), "ru_floor")
	k.block(Vector3(REN_S[0], HON + 0.5, z), Vector3(REN_S[1], HON + 3.0, z + 1.5), "ru_big")
	k.block(Vector3(REN_S[0], HON + 3.0, z), Vector3(REN_S[1], TEC, z + 1.5), "ru_big")
	k.block(Vector3(REN_S[1], HON - 0.5, z), Vector3(AN + 1.5, TEC, z + 1.5), "ru_big")
	# el friso: cornisa de una mano, con dos huecos. Debajo, canes que la sujetan
	for q: Array in FRISO:
		k.slab(Vector3(q[1], PAL[2] - 0.55, z - 0.42), Vector3(q[0], PAL[2], z + 0.02), "ru_stone", true, 0.03)
		k.slab(Vector3(q[1] + 0.04, PAL[2] - 0.42, z - 0.46), Vector3(q[0] - 0.04, PAL[2] - 0.24, z - 0.4), "ru_gold", false, 0.015)
		var n := maxi(int((float(q[0]) - float(q[1])) / 1.1), 1)
		for i in n:
			k.bevel_box(Vector3(lerpf(q[1], q[0], (i + 0.5) / n), PAL[2] - 0.72, z - 0.14), Vector3(0.26, 0.34, 0.28), "ru_stone", 0.0, false, 0.07)
	_palomar()
	_cripta()

func _palomar() -> void:
	var a := Vector3(PAL[0] - 0.9, PAL[2], S1 + 1.5)
	var b := Vector3(PAL[1] + 0.9, PAL[2] + 2.9, S1 + 5.0)
	k.block(Vector3(PAL[0], PAL[2] - 0.5, S1), Vector3(PAL[1], PAL[2], S1 + 1.5), "ru_floor")
	k.block(Vector3(a.x, a.y - 0.5, a.z), Vector3(b.x, a.y, b.z), "ru_floor")
	k.block(Vector3(a.x - 0.4, a.y - 0.5, a.z), Vector3(a.x, b.y, b.z), "ru_wall")
	k.block(Vector3(b.x, a.y - 0.5, a.z), Vector3(b.x + 0.4, b.y, b.z), "ru_wall")
	k.block(Vector3(a.x - 0.4, a.y - 0.5, b.z), Vector3(b.x + 0.4, b.y, b.z + 0.4), "ru_dark")
	k.block(Vector3(a.x - 0.4, b.y, a.z), Vector3(b.x + 0.4, b.y + 0.4, b.z + 0.4), "ru_dark")
	# nidales de barro: donde guardaban los sellos. En cada uno, un tapón con su marca; tres se han caído
	var r := RandomNumberGenerator.new()
	r.seed = 13
	for y in 4:
		k.slab(Vector3(a.x, a.y + 0.42 + 0.56 * y, b.z - 0.42), Vector3(b.x, a.y + 0.48 + 0.56 * y, b.z), "ru_stone", false, 0.02)
		for x in 8:
			var px := lerpf(a.x, b.x, (x + 0.5) / 8)
			k.slab(Vector3(px - 0.33, a.y + 0.48 + 0.56 * y, b.z - 0.4), Vector3(px - 0.27, a.y + 0.98 + 0.56 * y, b.z), "ru_stone", false, 0.02)
			if r.randf() < 0.72:
				k.cyl(Vector3(px + 0.03, a.y + 0.68 + 0.56 * y, b.z - 0.2), 0.17, 0.12, "ru_red", false, Basis(Vector3.RIGHT, PI * 0.5), 12)
				k.bevel_box(Vector3(px + 0.03, a.y + 0.68 + 0.56 * y, b.z - 0.27), Vector3(0.05, 0.2, 0.03), "ru_dark", r.randf() * 60.0 - 30.0, false, 0.01)
	for i in 3:
		k.cyl(Vector3(a.x + 0.7 + 0.9 * i, a.y + 0.06, b.z - 0.8 - 0.3 * (i % 2)), 0.17, 0.12, "ru_red", false, Basis(Vector3.UP, i * 1.1), 12)
	k.slab(Vector3(b.x - 1.0, a.y, a.z + 0.4), Vector3(b.x, a.y + 0.8, a.z + 1.7), "ru_stone", true, 0.05)      # el banco del que sellaba
	_moneda("M2", Vector3(b.x - 0.72, a.y + 1.15, a.z + 1.05))
	_fuego(Vector3(a.x + 0.4, a.y, a.z + 0.5), 7.0, 2.0)

## La base 27: la única sin columna. Detrás, una rendija a ras de arena; dentro, la mano de los Ancestrales.
func _cripta() -> void:
	var zc := S1 + GR
	var a := Vector3(REN_S[0] - 2.2, HON, S1 + 1.5)
	var b := Vector3(REN_S[1] + 0.5, HON + 3.0, S1 + 8.6)
	k.cyl(Vector3(7.0, HON + 0.1, 14.9), 0.85, 0.2, "ru_stone", true, Basis(), 20)
	k.cyl(Vector3(7.0, HON + 0.26, 14.9), 0.68, 0.14, "ru_gold", false, Basis(), 20)
	k.cyl(Vector3(7.0, HON + 0.34, 14.9), 0.56, 0.06, "ru_dark", false, Basis(), 20)
	for y: float in [0.62]:                     # el mismo canto de bronce de las otras rendijas
		k.bevel_box(Vector3((REN_S[0] + REN_S[1]) * 0.5, HON + y, S1 - 0.02), Vector3(REN_S[1] - REN_S[0] - 0.1, 0.2, 0.05), "ru_gold", 0.0, false, 0.015)
	k.block(Vector3(a.x - 0.4, HON - 0.5, a.z), Vector3(b.x + 0.4, HON, b.z + 0.4), "ru_floor")
	k.block(Vector3(a.x - 0.4, HON, a.z), Vector3(a.x, b.y, b.z + 0.4), "ru_dark")
	k.block(Vector3(b.x, HON, a.z), Vector3(b.x + 0.4, b.y, b.z + 0.4), "ru_dark")
	k.block(Vector3(a.x, HON, b.z), Vector3(b.x, b.y, b.z + 0.4), "ru_wall")
	k.block(Vector3(a.x - 0.4, b.y, a.z), Vector3(b.x + 0.4, b.y + 0.4, b.z + 0.4), "ru_dark")
	# el sepulcro, a un lado para no cortar la salida, con el primer plano del Templo tallado en la tapa
	var t := Vector3(a.x + 0.85, HON, b.z - 2.6)
	k.slab(t + Vector3(-0.6, 0, -1.2), t + Vector3(0.6, 0.72, 1.2), "ru_stone", true, 0.06)
	k.slab(t + Vector3(-0.72, 0.72, -1.32), t + Vector3(0.72, 0.92, 1.32), "ru_stone", true, 0.06)
	for q: Array in [[0.0, 0.0, 0.5, 0.5], [-0.38, -0.7, 0.3, 0.4], [0.38, -0.7, 0.3, 0.4], [-0.4, 0.0, 0.2, 0.44], [0.4, 0.0, 0.2, 0.44], [-0.36, 0.72, 0.34, 0.4], [0.36, 0.72, 0.34, 0.4], [0.0, 1.05, 0.26, 0.26]]:
		k.slab(t + Vector3(float(q[0]) - float(q[2]) * 0.5, 0.92, float(q[1]) - float(q[3]) * 0.5), t + Vector3(float(q[0]) + float(q[2]) * 0.5, 0.945, float(q[1]) + float(q[3]) * 0.5), "ru_gold", false, 0.01)
	# en la pared, sus herramientas y la huella de su mano: la reliquia
	var m := Vector3((a.x + b.x) * 0.5 + 0.7, HON + 1.5, b.z)
	k.slab(m + Vector3(-0.6, -0.65, -0.16), m + Vector3(0.6, 0.65, 0.0), "ru_stone", false, 0.06)
	k.slab(m + Vector3(-0.75, -0.85, -0.3), m + Vector3(0.75, -0.65, 0.0), "ru_stone", true, 0.05)
	var h := Node3D.new()
	h.position = m + Vector3(0, -0.05, -0.17)
	add_child(h)
	var mm := _mat(false, Color(1.0, 0.78, 0.35))
	mm.albedo_color = Color(0.3, 0.2, 0.12)
	var palma := BoxMesh.new()
	palma.size = Vector3(0.19, 0.2, 0.03)
	SealTemple.mesh_node(h, palma, mm, Vector3(0, -0.06, 0))
	for i in 5:
		var d := CapsuleMesh.new()
		d.radius = 0.021; d.height = [0.15, 0.17, 0.19, 0.17, 0.14][i]
		var w := SealTemple.mesh_node(h, d, mm, Vector3(-0.076 + 0.05 * (i - 1), 0.1 + [0, 0.02, 0.04, 0.02, 0][i], 0) if i else Vector3(-0.14, -0.03, 0))
		w.rotation.z = 0.75 if i == 0 else (2.5 - i) * 0.07
		w.scale.z = 0.6
	piezas["R13"] = {"n": h, "p": m + Vector3(0, -0.9, -0.9), "m": mm, "queda": true}
	for i in 3:
		k.box_basis(Vector3(b.x - 0.08, HON + 1.2 + 0.05 * i, a.z + 3.0 + 0.45 * i), Vector3(0.05, 0.9 - 0.12 * i, 0.08), Basis(Vector3.RIGHT, 0.12 * (i - 1)), "ru_bronze", false)
	_fuego(Vector3(b.x - 0.45, HON, b.z - 0.5), 8.5, 2.3)
	_fuego(Vector3(a.x + 0.45, HON, a.z + 0.6), 7.0, 1.6)

func _columna_sola() -> void:
	var p := Vector3(9.55, 0.0, 0.5)
	k.cyl(p + Vector3.UP * (HON - 0.5) * 0.5, 0.2, -HON - 0.5, "ru_stone", false, Basis(), 14)
	for y in 4: k.cyl(p + Vector3.UP * (-1.4 - 1.5 * y), 0.23, 0.07, "ru_dark", false, Basis(), 14)
	k.cyl(p + Vector3.UP * -0.4, 0.25, 0.14, "ru_gold", false, Basis(), 14)
	k.bevel_box(p + Vector3.UP * -0.16, Vector3(0.42, 0.32, 0.42), "ru_stone", 0.0, true, 0.03)
	k.collider(p + Vector3.UP * (HON - 0.32) * 0.5, Vector3(0.4, -HON - 0.32, 0.4))
	_moneda("M1", p + Vector3.UP * 1.05)

## Moneda de los Ancestrales: disco de bronce con su línea, que gira despacio
func _moneda(id: String, p: Vector3) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	var kk := RuinsKit.new(n, "Moneda")
	kk.chunk_size = 1000000.0
	kk.cyl(Vector3.ZERO, 0.2, 0.04, "ru_gold~", false, Basis(Vector3.RIGHT, PI * 0.5), 20)
	kk.cyl(Vector3.ZERO, 0.15, 0.055, "ru_bronze~", false, Basis(Vector3.RIGHT, PI * 0.5), 20)
	kk.box_basis(Vector3.ZERO, Vector3(0.035, 0.24, 0.07), Basis(Vector3.BACK, 0.5), "ru_gold~", false)
	kk.commit()
	piezas[id] = {"n": n, "p": p - Vector3.UP * 0.9, "m": null, "queda": false}

const VOZ_ANCESTRAL := [["VOZ ANCESTRAL", "«Antes de la primera estrella, esta mano ya estaba abierta. De ella salió todo lo que pisas.»"],
	["VOZ ANCESTRAL", "«Veintiséis columnas sostienen la piedra de este Templo. La que falta no es de piedra.»"]]
func _tick_piezas(dt: float) -> void:
	var q := to_local(player.global_position)
	for id: String in piezas:
		var e: Dictionary = piezas[id]
		if hechos.has(id): continue
		if not e.queda: (e.n as Node3D).rotation.y += dt * 1.6
		if q.distance_to(e.p) > (1.35 if e.queda else 1.2): continue
		_coge(id)
		suena.emit("chime", 0.8, 1.1)
		_hecho(id)
		if id == "R13": voz.emit(VOZ_ANCESTRAL)

func _coge(id: String) -> void:
	var e: Dictionary = piezas[id]
	if e.queda: _enciende(e.m, 1.8)
	else: (e.n as Node3D).visible = false

# ------------------------------------------------------------------ EL PASO DE VUELTA

## Galería de servicio por fuera del muro este: baja de la galería a la puerta. La abre el Sello.
func _vuelta() -> void:
	var x0 := AN + 1.5
	var x1 := AN + 4.2
	var zp := 4.0                            # pie de la rampa, en el pasillo de la puerta
	var za := -11.6
	k.ramp(Vector3((x0 + x1) * 0.5, 5.0, za), Vector3((x0 + x1) * 0.5, 0.0, zp - 0.6), x1 - x0, "ru_floor", 0.4)
	k.block(Vector3(x0, -0.5, zp), Vector3(x1, 0.0, zp - 0.7), "ru_floor")
	k.block(Vector3(x0, 4.5, za), Vector3(x1, 5.0, N0), "ru_floor")
	k.block(Vector3(AN, 4.5, -14.3), Vector3(x0, 5.0, -16.2), "ru_floor")
	k.block(Vector3(x1, -0.5, zp), Vector3(x1 + 0.5, 8.2, N0), "ru_wall")
	k.block(Vector3(x0, 4.0, N0), Vector3(x1 + 0.5, 8.2, N0 - 0.5), "ru_dark")
	var n := 6
	for i in n:                              # techo a escalones, siguiendo la bajada
		var a := lerpf(zp - 0.6, za, float(i) / n)
		var b := lerpf(zp - 0.6, za, float(i + 1) / n)
		var y := 5.0 * (i + 1) / n + 2.7
		k.block(Vector3(x0, y, a), Vector3(x1, y + 0.4, b), "ru_dark")
		if i: k.block(Vector3(x0, y - 5.0 / n, a - 0.01), Vector3(x1, y + 0.1, a - 0.25), "ru_stone")
	k.block(Vector3(x0, 7.7, za), Vector3(x1, 8.2, N0), "ru_dark")
	k.block(Vector3(x0, 2.7, zp), Vector3(x1, 3.1, zp - 0.7), "ru_dark")
	k.portal(Vector3(AN - 0.05, 5.0, -15.25), 1.7, 2.4, 0.4, "ru_stone", false, 90.0)
	var g := Node3D.new()
	g.position = Vector3((x0 + x1) * 0.5, 0.0, zp + 0.18)
	add_child(g)
	puertas["vuelta"] = mech.gate(g, Vector3.ZERO, x1 - x0, 2.85)
	_fuego(Vector3(x1 - 0.4, 5.0, -14.0), 9.0, 2.2)
	# el portal del pasillo: al fondo, la luz del día
	var p := Vector3(AN + 6.0, 0, 6.5)
	k.portal(p + Vector3(-0.2, 0, 0), 2.6, 3.4, 0.6, "ru_stone", false, 90.0)
	k.block(p + Vector3(0, 0, 2.5), p + Vector3(0.5, 5, 1.3), "ru_wall")
	k.block(p + Vector3(0, 0, -1.3), p + Vector3(0.5, 5, -2.5), "ru_wall")
	k.block(p + Vector3(0, 3.4, 1.3), p + Vector3(0.5, 5, -1.3), "ru_wall")
	k.block(p + Vector3(0, -0.5, 1.3), p + Vector3(1.6, 0, -1.3), "ru_floor")
	k.collider(p + Vector3(1.7, 2, 0), Vector3(0.3, 4, 2.6))
	var d := QuadMesh.new()
	d.size = Vector2(6.0, 7.0)
	var md := StandardMaterial3D.new()
	md.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	md.albedo_color = Color(1.0, 0.9, 0.72)
	var w := SealTemple.mesh_node(self, d, md, p + Vector3(1.5, 1.7, 0))
	w.rotation.y = -PI * 0.5
	var l := OmniLight3D.new()
	l.position = p + Vector3(0.3, 1.9, 0)
	l.light_color = Color(1.0, 0.9, 0.72)
	l.light_energy = 2.2
	l.omni_range = 7.0
	add_child(l)

# ------------------------------------------------------------------ partida guardada y puntos de vuelta

## Deja la sala como quedó: sin repetir premios ni carteles.
func recuerda(marcas: Dictionary) -> void:
	hechos = marcas
	for id: String in cofres:
		if hechos.has(id):
			cofres[id].on = true
			(cofres[id].t as Node3D).rotation.x = -1.7
	for i in 3:
		var on := hechos.has("firma%d" % (i + 1)) and (i < 2 or hechos.has("huida"))
		firmas[i].on = on
		if on:
			_enciende(firmas[i].m)
			_enciende(firmas[i].luz, 3.0)
	if hechos.has("huida"):                  # la esfera sigue contra el muro donde se paró
		bola.stay = true
		bola.s = bola.len
		(bola.node as Node3D).position = (bola.path as Array)[-1]
	if hechos.has("cork"): _enciende(losa.m)
	if hechos.has("espigas"):
		for e in espigas: _enciende(e.m)
	if hechos.has("sello"): _enciende(sello.m, 4.0)
	for id: String in piezas:
		if hechos.has(id): _coge(id)

## Sitios a los que se vuelve: [desde qué logro vale, dónde, radio, vuelta, mirada, nombre]
func puntos() -> Array:
	return [["", Vector3(14.6, 0, 6.5), 2.2, Vector3(14.6, 0, 6.5), Vector3.LEFT, ""],
		["parejas", Vector3(-8.6, 0, 7.0), 2.2, Vector3(-8.6, 0, 7.0), Vector3.FORWARD, "LA ESCALERA QUE OLVIDA"],
		["rueda", Vector3(-9.3, 5, -15.6), 2.0, Vector3(-8.6, 5, -15.4), Vector3.RIGHT, "LA GALERÍA"],
		["rueda", celda(Vector2i(6, 0)) + Vector3(0, 0, 2.6), 1.6, celda(Vector2i(6, 0)) + Vector3(0, 0, 2.8), Vector3.FORWARD, "EL LABERINTO"],
		["firma2", celda(Vector2i(3, 2)), 1.2, celda(Vector2i(3, 2)), Vector3.FORWARD, "EL CORREDOR DE LA ESFERA"],
		["huida", celda(Vector2i(7, 4)), 1.2, celda(Vector2i(7, 4)), Vector3.LEFT, "EL ÚLTIMO TRAMO"],
		["", Vector3(1.9, HON, 21.0), 2.2, Vector3(1.9, HON, 21.0), Vector3.RIGHT, "LA CRIPTA ANCESTRAL"],
		["", Vector3(-1.8, PAL[2], 19.6), 1.4, Vector3(-1.8, PAL[2], 19.6), Vector3.FORWARD, "EL PALOMAR DEL SELLO"]]

## Adónde ir ahora (para el rombo) y qué se pide.
func objetivo() -> Array:
	if not hechos.has("rueda"):
		if not hechos.has("parejas"): return ["LAS PAREJAS", "Cruza al otro lado: cada columna sube a su pareja", Vector3(-6.0, 1.4, 7.0)]
		return ["LA ESCALERA QUE OLVIDA", "Sube a la galería y gira la rueda", rueda.p + Vector3.UP * 1.2]
	var n := firmas.filter(func(e): return e.on).size()
	if n < 3:
		var q := to_local(player.global_position)
		return ["EL LABERINTO", "Enciende las tres firmas ancestrales  (%d/3)" % n, celda(Vector2i(6, 0)) + Vector3(0, 1.6, 2.2) if q.z > MZ or q.y > HON + 3.0 else null]
	if not hechos.has("sello"):
		return ["EL SELLO DEL SALTO", "La losa de contrapeso sube a la galería", sello.p + Vector3.UP * 1.6 if to_local(player.global_position).y > 4.0 else celda(Vector2i(1, 5)) + Vector3.UP * 1.8]
	return ["SELLO 1 DE 7", "El paso de la galería baja a la salida. Quedan secretos: %d/9" % secretos(), null]

const SECRETOS := ["K01", "K02", "K03", "K05", "M1", "M2", "R13", "espigas", "cork"]
func secretos() -> int:
	return SECRETOS.filter(func(s): return hechos.has(s)).size()

func fuera(p: Vector3) -> bool: return p.x > AN + 6.3 and absf(p.z - 6.5) < 1.5 and p.y < 3.0

## Si la esfera te alcanza (o te quedas a este lado) y tapa la rendija, vuelve a su rampa y la firma se apaga.
var _esf_t := 0.0
func _tick_esfera(dt: float) -> void:
	(bola.cs as CollisionShape3D).disabled = float(bola.s) >= 0.0 and not bola.stay
	if hechos.has("huida"): return
	var q := to_local(player.global_position)
	if q.y < HON + 2.5 and q.distance_to(celda(Vector2i(7, 3))) < 1.0 and firmas[2].on:
		_hecho("huida")
		return
	if float(bola.s) >= 0.0 and not bola.stay:
		_rueda_t -= dt
		if _rueda_t <= 0.0:
			_rueda_t = 0.42
			suena.emit("roll", clampf(1.3 - q.distance_to((bola.node as Node3D).position) / 16.0, 0.15, 1.0), 0.4)
	if not bola.stay:
		_esf_t = 0.0
		return
	_esf_t += dt
	if _esf_t > 2.6:
		_esf_t = 0.0
		mech.reset(bola)
		bola.stay = false
		(bola.node as Node3D).position = (bola.path as Array)[0]
		(bola.node as Node3D).visible = true
		firmas[2].on = false
		_enciende(firmas[2].m, 0.05)
		_enciende(firmas[2].luz, 0.05)
		hechos.erase("firma3")
		suena.emit("stone", 0.9, 0.6)
		pista.emit("La esfera vuelve a su rampa: pisa la firma y corre hasta la rendija")
var _rueda_t := 0.0

func _physics_process(dt: float) -> void:
	if player == null or sello.is_empty(): return
	reloj += dt
	_golpe = maxf(0.0, _golpe - dt)
	_tick_parejas(dt)
	_tick_olvida(dt)
	_tick_lanzas(dt)
	_tick_firmas()
	_tick_espigas()
	_tick_cofres()
	_tick_piezas(dt)
	_tick_esfera(dt)
	var q := to_local(player.global_position)
	if not hechos.has("rueda") and q.distance_to(rueda.p) < 1.1:
		_hecho("rueda")
		create_tween().tween_property(rueda.n, "rotation:z", TAU * 1.25, 2.2).set_trans(Tween.TRANS_SINE)
		suena.emit("stone", 0.9, 0.7)
	if not hechos.has("sello") and puertas.sello.k > 0.9 and q.distance_to(sello.p) < 1.6:
		_enciende(sello.m, 4.0)
		create_tween().tween_property(sello.n, "rotation:z", TAU, 2.0).set_trans(Tween.TRANS_SINE)
		_hecho("sello")
