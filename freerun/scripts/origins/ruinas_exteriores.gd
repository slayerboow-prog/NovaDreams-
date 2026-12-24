class_name RuinasExteriores
extends Node3D
## RUINAS EXTERIORES · lo que se juega en la explanada del oeste y en los obeliscos de la plaza:
##   Campo de Pilares (sin tocar el suelo) → la Viga del acueducto → Palacio Caído, con el Fragmento de mapa 1 arriba
##   · el Escenario de los Mortales en el anfiteatro · los 16 obeliscos contra el reloj · Bruno en su campamento.
## Todo es optativo: el camino de la historia baja por la escalinata hasta el puente.

signal logro(id: String, titulo: String, detalle: String, monedas: int, xp: int)
signal nota(texto: String)
signal charla(lineas: Array)
signal marcador(titulo: String, texto: String)        # texto vacío: vuelve el objetivo normal
signal sonido(cual: String, vol: float, tono: float)

const Z0 := 4.0
const LLEGADA := Vector3(-139.0, Z0 + 0.1, -38.2)
const ESCALERA := Vector3(-80.0, Z0, -13.0)
const BRUNO := Vector3(-103.4, Z0, -20.6)
const ESCENARIO := Vector3(-58.0, Z0 + 0.15, -26.0)
const FRAGMENTO := Vector3(-72.4, Z0 + 5.0, -76.4)
const PUERTA := Vector3(-17.2, Z0, -50.6)
## Puntos de control: nombre, sitio, hacia dónde se mira
const PUNTOS := [["CAMPO DE PILARES", Vector3(-124.5, Z0 + 0.1, -45.0), Vector3(0.4, 0, -1)],
	["PALACIO CAÍDO", Vector3(-83.4, Z0 + 0.1, -55.5), Vector3(0, 0, -1)],
	["ANFITEATRO", Vector3(-58.0, Z0 + 0.25, -21.0), Vector3(0, 0, -1)],
	["LOS COLOSOS", Vector3(-38.0, Z0 + 0.1, -53.0), Vector3(1, 0, 0)],
	["LA ESCALINATA", Vector3(-80.0, Z0 + 0.1, -15.5), Vector3(0, 0, 1)],
	["EL PUENTE", Vector3(-41.0, 0.1, 0.3), Vector3(1, 0, 0)]]
const DUR := 45.0
const MEDALLAS := [["BRONCE", 250], ["PLATA", 450], ["ORO", 700]]
const TALK := [["BRUNO", "¡Una cara nueva! Ojo con el puente: se cae a trozos."],
	["BRUNO", "Los antiguos cruzaban ese campo de pilares sin tocar el suelo. Yo ni lo intento."],
	["BRUNO", "Dicen que en lo alto del palacio quedó un trozo de mapa."]]
const TALK2 := [["BRUNO", "La Puerta del Norte está atrancada por dentro. Nadie la ha abierto desde que se secó el río."],
	["BRUNO", "Y en el anfiteatro, el que repite acrobacia aburre al público."]]

var player: PlayerController
var hechos := {}                                     # id -> marca guardada
var bruno: NpcActor
var pil: Array = []
var obe: Array = []
var _k := -1                                         # hasta qué pilar se ha llegado sin pisar tierra
var _o := -1
var _ot := 0.0
var _haz := {}
var _frag: Node3D
var _t := 0.0
var _hablado := 0
var _cerca := false
var acto := -1.0                                     # segundos que quedan del número; -1 = parado
var puntos := 0
var _vistos := {}
var _puerta_t := 0.0

func montar(man: Dictionary, j: PlayerController, marcas: Dictionary) -> void:
	player = j
	hechos = marcas
	pil = man.get("pilares", []).map(func(p): return Vector3(p[0], p[2], -p[1]))
	obe = man.get("obeliscos", []).map(func(p): return Vector3(p[0], p[2], -p[1]))
	player.landed.connect(_aterriza)
	if not hechos.has("pilares"):
		_haz.pilares = _luz(pil[-1], 3.2)
	if not hechos.has("obeliscos"):
		_haz.obeliscos = _luz(obe[-1], 3.2)
	if not hechos.has("fragmento1"):
		_frag = _pergamino()
		_haz.fragmento1 = _luz(FRAGMENTO, 5.0)
	bruno = NpcActor.new()
	bruno.position = BRUNO
	add_child(bruno)
	var g := RandomNumberGenerator.new()
	g.seed = 31
	if not bruno.build(g):
		bruno.queue_free()
		bruno = null

func _exit_tree() -> void:
	if player and player.landed.is_connected(_aterriza):
		player.landed.disconnect(_aterriza)

func _luz(p: Vector3, alto: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.42
	c.bottom_radius = 0.2
	c.height = alto
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 16
	m.mesh = c
	m.position = p + Vector3.UP * alto * 0.5
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/ruinas/haz.gdshader")
	m.material_override = s
	add_child(m)
	return m

## El fragmento: una lasca de piedra tallada, rota por dos lados, con el camino grabado en luz.
func _pergamino() -> Node3D:
	var n := Node3D.new()
	n.position = FRAGMENTO + Vector3.UP * 1.0
	add_child(n)
	var borde := [Vector2(-0.26, -0.2), Vector2(0.02, -0.23), Vector2(0.1, -0.14), Vector2(0.25, -0.17), Vector2(0.2, 0.0), Vector2(0.28, 0.13), Vector2(0.09, 0.21), Vector2(-0.24, 0.2)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cara in [1.0, -1.0]:
		for i in range(1, borde.size() - 1):
			for q in ([0, i + 1, i] if cara > 0.0 else [0, i, i + 1]):
				st.set_normal(Vector3(0, 0, cara))
				st.set_uv(borde[q] * 1.4)
				st.add_vertex(Vector3(borde[q].x, borde[q].y, 0.028 * cara))
	for i in borde.size():
		var a: Vector2 = borde[i]
		var b: Vector2 = borde[(i + 1) % borde.size()]
		var nn := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		for q in [[a, 1.0], [b, 1.0], [a, -1.0], [b, 1.0], [b, -1.0], [a, -1.0]]:
			st.set_normal(nn)
			st.set_uv(q[0] * 1.4 + Vector2(q[1] * 0.04, 0))
			st.add_vertex(Vector3(q[0].x, q[0].y, 0.028 * q[1]))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = RuinasPaquete.trae("res://assets/ruinas/tex/trim_c.jpg")
	mat.albedo_color = Color(0.95, 0.85, 0.7)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.8
	m.material_override = mat
	n.add_child(m)
	var l := SurfaceTool.new()
	l.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ruta := [Vector2(-0.2, -0.13), Vector2(-0.08, -0.02), Vector2(-0.12, 0.1), Vector2(0.05, 0.12), Vector2(0.09, -0.03), Vector2(0.19, 0.05)]
	for z in [0.031, -0.031]:
		for i in ruta.size() - 1:
			var d: Vector2 = (ruta[i + 1] - ruta[i]).normalized().orthogonal() * 0.009
			for q in [ruta[i] - d, ruta[i + 1] - d, ruta[i + 1] + d, ruta[i] - d, ruta[i + 1] + d, ruta[i] + d]:
				l.add_vertex(Vector3(q.x, q.y, z))
	var g := MeshInstance3D.new()
	g.mesh = l.commit()
	var e := StandardMaterial3D.new()
	e.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	e.albedo_color = Color(1.0, 0.86, 0.35)
	e.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.material_override = e
	n.add_child(g)
	return n

func _gana(id: String, titulo: String, detalle: String, monedas: int, xp: int, marca = true) -> void:
	hechos[id] = marca
	if _haz.has(id):
		_haz[id].queue_free()
		_haz.erase(id)
	logro.emit(id, titulo, detalle, monedas, xp)

static func _sobre(l: Array, p: Vector3) -> int:
	for i in l.size():
		if absf(p.y - l[i].y) < 0.25 and Vector2(p.x - l[i].x, p.z - l[i].z).length() < 0.95:
			return i
	return -1

func _physics_process(dt: float) -> void:
	if player == null:
		return
	_t += dt
	var p := player.global_position
	var suelo := player.state == PlayerController.State.GROUND
	if _frag:
		_frag.rotation.y += dt * 1.1
		_frag.position.y = FRAGMENTO.y + 1.0 + 0.06 * sin(_t * 2.0)
		if p.distance_to(FRAGMENTO) < 1.3:
			_frag.queue_free()
			_frag = null
			_gana("fragmento1", "FRAGMENTO DE MAPA 1", "Palacio Caído", 100, 150)
	if suelo:
		_pilares(p)
		_obeliscos(p)
	if _o >= 0:
		_ot += dt
		marcador.emit("LOS OBELISCOS", "%d/16 · %.1f s" % [_o + 1, _ot])
	_acto(dt, p)
	if bruno:
		var d := p - bruno.global_position
		if d.length() < 30.0:
			bruno.animate(0.0, dt)
		if d.length() < 9.0:
			bruno.rotation.y = lerp_angle(bruno.rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 4.0))
		var cerca := d.length() < 3.0
		if cerca and not _cerca:
			charla.emit(TALK if _hablado % 2 == 0 else TALK2)
			_hablado += 1
		_cerca = cerca
	_puerta_t = maxf(_puerta_t - dt, 0.0)
	if p.distance_to(PUERTA) < 3.2 and _puerta_t == 0.0:
		nota.emit("Atrancada por dentro. Tiene que haber otro camino")
		_puerta_t = 12.0

func _pilares(p: Vector3) -> void:
	var i := _sobre(pil, p)
	if i == 0 and _k < 1:
		if _k < 0:
			nota.emit("Llega al último pilar sin tocar el suelo")
		_k = 0
	elif i > 0 and _k >= 0 and i > _k:
		_k = i
		sonido.emit("tic", 0.7, 0.9 + 0.06 * i)
		if i == pil.size() - 1:
			_k = -1
			if hechos.has("pilares"):
				nota.emit("Arriba empieza el acueducto")
			else:
				_gana("pilares", "ECO DE LUZ", "Campo de Pilares sin tocar el suelo", 50, 80)
	elif i < 0 and _k >= 0 and p.y < Z0 + 0.7:
		if _k > 0:
			nota.emit("Has tocado el suelo: vuelve al primer pilar")
		_k = -1

func _obeliscos(p: Vector3) -> void:
	var i := _sobre(obe, p)
	if i == 0:
		if _o != 0:
			nota.emit("16 obeliscos sin caer: el reloj corre")
		_o = 0
		_ot = 0.0
	elif i > 0 and _o >= 0 and i > _o:
		if i > _o + 2:
			return                                   # sin atajos: como mucho se salta uno
		_o = i
		sonido.emit("tic", 0.7, 0.8 + 0.05 * i)
		if i == obe.size() - 1:
			var antes := float(hechos.get("obeliscos", INF))
			_o = -1
			marcador.emit("", "")
			if antes == INF:
				_gana("obeliscos", "LOS 16 OBELISCOS", "%.1f s" % _ot, 75, 100, _ot)
			else:
				nota.emit("%.1f s%s" % [_ot, " · ¡RÉCORD!" if _ot < antes else " · tu mejor marca: %.1f s" % antes])
				if _ot < antes:
					hechos.obeliscos = _ot
					logro.emit("", "", "", 0, 0)
	elif i < 0 and _o >= 0 and p.y < 0.7:
		_o = -1
		marcador.emit("", "")
		nota.emit("Has tocado el suelo")

# ------------------------------------------------------------------ el Escenario de los Mortales

func _en_escena(p: Vector3) -> bool:
	return Vector2(p.x - ESCENARIO.x, p.z - ESCENARIO.z).length() < 16.5 and p.y > Z0 - 0.3

func _aterriza(r: Dictionary) -> void:
	var tr: Dictionary = r.get("trick", {})
	if tr.is_empty() or String(r.quality) == "crash" or not _en_escena(player.global_position):
		return
	if acto < 0.0:
		acto = DUR
		puntos = 0
		_vistos.clear()
		nota.emit("¡Empieza el número! 45 segundos: cada acrobacia nueva vale más")
	var n := String(tr.name)
	var veces: int = _vistos.get(n, 0)
	_vistos[n] = veces + 1
	var base: float = 100.0 * clampf(float(tr.get("difficulty", 1.0)), 0.6, 3.0) * {"perfect": 1.25, "clean": 1.0, "sloppy": 0.5}.get(r.quality, 1.0)
	if player.global_position.y > ESCENARIO.y + 0.6:
		base *= 1.25                                 # caer en una grada tiene premio
	puntos += roundi(base / float(1 << mini(veces * 2, 6)))
	sonido.emit("tic", 0.8, 1.0 + 0.05 * _vistos.size())

func _acto(dt: float, p: Vector3) -> void:
	if acto < 0.0:
		return
	acto -= dt
	if acto <= 0.0 or not _en_escena(p):
		acto = -1.0
		marcador.emit("", "")
		var m := -1
		for i in MEDALLAS.size():
			if puntos >= int(MEDALLAS[i][1]):
				m = i
		var antes := int(hechos.get("escenario", -1))
		if m > antes:
			_gana("escenario", "MEDALLA DE " + String(MEDALLAS[m][0]), "%d puntos · %d acrobacias distintas" % [puntos, _vistos.size()], 40 * (m - antes), 60 * (m - antes), m)
		else:
			nota.emit("%d puntos. %s" % [puntos, "Para %s: %d" % [String(MEDALLAS[m + 1][0]).to_lower(), MEDALLAS[m + 1][1]] if m < 2 else "¡Bravo!"])
		return
	marcador.emit("ESCENARIO DE LOS MORTALES", "%d puntos · %d s" % [puntos, ceili(acto)])
