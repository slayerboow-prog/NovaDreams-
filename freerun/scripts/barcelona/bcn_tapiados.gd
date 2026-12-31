class_name BcnTapiados
extends Node3D
## CÁMARAS TAPIADAS: casetas de obra vieja en plazas, patios y parques, cerradas con tablas medio rotas (ParedRompible: solo ceden con un
## mortal y la patada). Dentro, una pieza de trencadís y una flecha pintada hacia la siguiente. No son reales: están añadidas para jugar.
## Cada vez que se entra en el barrio se sortean A_LA_VEZ sitios entre los posibles: nunca se sabe dónde estarán.
## Los sitios (tapiados.json) los busca tools/barcelona/busca_tapiados.gd: comprueba que cabe la caseta y que hay carrera delante.
## Origen de cada una: centro del hueco, a ras de suelo; +Z mira a la calle.

const CLAVE := "bcn_tapiados"
const FICHERO := "res://assets/barcelona/tapiados.json"
const MEDIDA := Vector3(5.2, 3.5, 4.6)         # por fuera: ancho, alto, fondo
const PUERTA := Vector3(2.2, 2.7, 0.12)
const MURO := 0.2
const PREMIO := 100
const PREMIO_REPETIDO := 20                    # cuando ya se tienen las piezas del barrio
const A_LA_VEZ := 3
const LEJOS_DE_SALIDA := 25.0
static var semilla := -1                        # las pruebas fijan el sorteo; -1 = al azar
static var todas := false                       # las pruebas las ponen todas
const PREMIO_TODAS := 500
const BARRIOS := ["centro", "sagrada_f", "eix", "arc", "mj", "fabra", "forum", "ripollet", "cerdanyola", "montcada"]

var run: BcnRun
var donde := ""
var paredes: Array[ParedRompible] = []
var piezas: Array = []                         # {n: nodo, p: posición, ya: cogida}

static func sitios(barrio: String) -> Array:
	if not FileAccess.file_exists(FICHERO):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FICHERO))
	return d.get(barrio if barrio != "" else "centro", []) if d is Dictionary else []

## Lo guardado: barrio -> piezas que se tienen de él (0…A_LA_VEZ)
static func _guardado() -> Dictionary:
	var g: Variant = SaveData.records.get(CLAVE, {})
	return g if g is Dictionary else {}

static func total() -> int:
	var n := 0
	for b: String in BARRIOS:
		n += mini(sitios(b).size(), A_LA_VEZ)
	return n

static func cogidas() -> int:
	var n := 0
	for v in _guardado().values():
		n += int(v) if v is float or v is int else 0
	return n

func monta(r: BcnRun, barrio: String) -> void:
	run = r
	donde = barrio if barrio != "" else "centro"
	var sal: Vector3 = r.distrito.salida()[0]
	var bo := BcnBocas.sitios(barrio)
	var l := sitios(barrio).filter(func(e): return sal.distance_to(Vector3(e[0], e[1], e[2])) > LEJOS_DE_SALIDA and bo.all(func(b): return Vector2(b[0] - e[0], b[2] - e[2]).length() > 16.0))      # nunca delante de donde se empieza
	if not todas:                              # el sorteo
		var az := RandomNumberGenerator.new()
		if semilla >= 0:
			az.seed = semilla
		else:
			az.randomize()
		for i in range(l.size() - 1, 0, -1):
			var k := az.randi_range(0, i)
			var x: Variant = l[i]
			l[i] = l[k]
			l[k] = x
		l = l.slice(0, A_LA_VEZ)
	for i in l.size():
		var e: Array = l[i]
		var n := Node3D.new()
		n.name = "Tapiada%d" % i
		add_child(n)
		n.position = Vector3(e[0], e[1], e[2])
		n.rotation.y = e[3]
		_caseta(n, i)
		var pared := ParedRompible.pon(n, Vector3.ZERO, 0.0, PUERTA, {"semilla": i * 31 + 5})
		paredes.append(pared)
		_flecha(n, l, i)
		piezas.append(_pieza(n, i, false))

## Una pieza más de este barrio. Devuelve si era nueva
func _apunta() -> bool:
	var g := _guardado().duplicate(true)
	var v: Variant = g.get(donde, 0)
	var n := int(v) if v is float or v is int else 0
	if n >= mini(sitios(donde if donde != "centro" else "").size(), A_LA_VEZ):
		return false
	g[donde] = n + 1
	SaveData.records[CLAVE] = g
	return true

## Ladrillo visto por fuera y por dentro, dintel de madera y techo de chapa. Una malla y un cuerpo por caseta
func _caseta(n: Node3D, i: int) -> void:
	var a := MEDIDA.x * 0.5
	var h := MEDIDA.y
	var f := MEDIDA.z
	var p := PUERTA.x * 0.5 + 0.14                  # la pared trae sus postes
	var hp := PUERTA.y + 0.12
	var pie := 0.6                                   # los muros bajan bajo el suelo por si hay pendiente
	var muros := [[Vector3(-(a + p) * 0.5, (h - pie) * 0.5, 0), Vector3(a - p, h + pie, MURO)], [Vector3((a + p) * 0.5, (h - pie) * 0.5, 0), Vector3(a - p, h + pie, MURO)],
		[Vector3(0, (h + hp + 0.18) * 0.5, 0), Vector3(p * 2.0, h - hp - 0.18, MURO)],
		[Vector3(-a + MURO * 0.5, (h - pie) * 0.5, -f * 0.5), Vector3(MURO, h + pie, f - MURO)], [Vector3(a - MURO * 0.5, (h - pie) * 0.5, -f * 0.5), Vector3(MURO, h + pie, f - MURO)],
		[Vector3(0, (h - pie) * 0.5, -f + MURO * 0.5), Vector3(MEDIDA.x, h + pie, MURO)]]
	var losa := MURO + 0.08
	obra(n, [[muros, ["ladrillo", "mamposteria", "revoco"][i % 3]], [[[Vector3(0, hp + 0.09, 0), Vector3(p * 2.0 + 0.4, 0.18, losa)], [Vector3(0, h + 0.05, -f * 0.5 + 0.05), Vector3(MEDIDA.x + 0.3, 0.1, f + 0.3)]], "madera_v"]], 130.0)

## Cajas [centro, tamaño] agrupadas por material: una malla por material y un solo cuerpo para todas
static func obra(n: Node3D, grupos: Array, vista: float) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.collision_mask = 0
	n.add_child(cuerpo)
	for q: Array in grupos:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for m: Array in q[0]:
			var bm := BoxMesh.new()
			bm.size = m[1]
			st.append_from(bm, 0, Transform3D(Basis(), m[0]))
			var cs := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = m[1]
			cs.shape = s
			cs.position = m[0]
			cuerpo.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = BcnDistrito.material(q[1])
		mi.visibility_range_end = vista
		n.add_child(mi)

func _rotulo(n: Node3D, t: String, pos: Vector3, tam: int, c: Color, giro := 0.0) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = TituloCine.ancha(false, 700, 100, 0)
	l.font_size = tam
	l.pixel_size = 0.004
	l.modulate = c
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.45)
	l.double_sided = false
	l.visibility_range_end = 30.0
	n.add_child(l)
	l.width = 3.6 / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = pos
	l.rotation.y = giro

## Fuera, el aviso de cómo se abre; dentro, a la derecha, hacia dónde queda la siguiente
func _flecha(n: Node3D, l: Array, i: int) -> void:
	_rotulo(n, "MORTAL + PATADA", Vector3(0, PUERTA.y + 0.5, MURO * 0.5 + 0.02), 56, Color(0.96, 0.92, 0.84))
	if l.size() < 2:
		return
	var o: Array = l[(i + 1) % l.size()]
	var d := Vector3(o[0], 0, o[2]) - Vector3(l[i][0], 0, l[i][2])
	var t := "%s\n%d m · %s" % [(String(o[4]).to_upper() if String(o[4]) != "" else "LA SIGUIENTE"), int(roundf(d.length() / 10.0) * 10.0), rumbo(d)]
	_rotulo(n, t, Vector3(MEDIDA.x * 0.5 - MURO - 0.02, 1.7, -MEDIDA.z * 0.5), 64, Color(1.0, 0.80, 0.30), -PI * 0.5)

## Rumbo como en el minimapa (el norte es -Z)
static func rumbo(d: Vector3) -> String:
	return ["NORTE", "NORESTE", "ESTE", "SURESTE", "SUR", "SUROESTE", "OESTE", "NOROESTE"][posmod(int(roundf(atan2(d.x, -d.z) / (PI * 0.25))), 8)]

## La pieza: una salamandra de cristal roto sería otra obra; esto es un sol de trencadís propio, girando sobre un pedestal
func _pieza(n: Node3D, i: int, ya: bool) -> Dictionary:
	var pos := Vector3(0, 0, -MEDIDA.z + 0.95)
	var pe := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.7, 0.6)
	pe.mesh = bm
	pe.material_override = BcnDistrito.material("piedra")
	n.add_child(pe)
	pe.position = pos + Vector3.UP * 0.35
	var g := Node3D.new()
	n.add_child(g)
	g.position = pos + Vector3.UP * 1.35
	var colores := [Color(0.95, 0.70, 0.12), Color(0.10, 0.55, 0.75), Color(0.85, 0.25, 0.15), Color(0.16, 0.62, 0.38)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 12:
		var an := TAU * k / 12.0
		var largo := 0.42 if k % 2 == 0 else 0.32
		for cara: float in [1.0, -1.0]:
			st.set_color(colores[(k + i) % 4])
			var v := [Vector3(0, 0, 0.09 * cara), Vector3(cos(an - 0.24), sin(an - 0.24), 0) * largo * 0.62, Vector3(cos(an), sin(an), 0) * largo, Vector3(cos(an + 0.24), sin(an + 0.24), 0) * largo * 0.62]
			for q: int in ([0, 2, 1, 0, 3, 2] if cara > 0.0 else [0, 1, 2, 0, 2, 3]):
				st.add_vertex(v[q])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.35)
	m.emission_energy_multiplier = 0.35
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.visibility_range_end = 40.0
	g.add_child(mi)
	g.visible = not ya
	return {"n": g, "ya": ya}

func _process(dt: float) -> void:
	if not is_instance_valid(run) or not is_instance_valid(run.player):
		return
	var o := run.player.global_position + Vector3.UP * 0.9
	for i in piezas.size():
		var e: Dictionary = piezas[i]
		if e.ya:
			continue
		var g: Node3D = e.n
		var d := g.global_position.distance_to(o)
		if d > 45.0:
			continue
		g.rotate_y(dt * 1.6)
		if d < 1.35 and paredes[i].esta_rota:
			_coge(i)

func _coge(i: int) -> void:
	piezas[i].ya = true
	var nueva := _apunta()
	SaveData.add_coins(PREMIO if nueva else PREMIO_REPETIDO)
	SaveData.save()
	var g: Node3D = piezas[i].n
	run.interactivo.suena("premio", g.global_position)
	var t := create_tween()
	t.tween_property(g, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): g.visible = false)
	if not nueva:
		run.game.ui.popup("Botín · +%d monedas" % PREMIO_REPETIDO, KitUI.YEL)
		return
	var n := cogidas()
	var todas := total()
	run.game.ui.popup("Pieza de trencadís %d de %d · +%d monedas" % [n, todas, PREMIO], KitUI.YEL)
	if n == todas:
		SaveData.add_coins(PREMIO_TODAS)
		run.game.ui.popup("Mosaico de Barcelona completo · +%d monedas" % PREMIO_TODAS, KitUI.YEL)
