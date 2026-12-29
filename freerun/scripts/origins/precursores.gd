class_name Precursores
extends Node3D
## PRECURSORES · lo que los Ancestrales dejaron en sus lugares sagrados. Se recogen al pasar; cada diez, su voz
## cuenta un trozo de quiénes fueron. Se guardan en la partida de las Ruinas.
## (Las frases son propuestas pendientes de que Sebastián las apruebe.)

const NOMBRE := "PRECURSOR"
const NOMBRES := "PRECURSORES"
const VOZ := "VOZ ANCESTRAL"
const COGE := 1.3
const ALTO := 1.0                         # del suelo al centro de la pieza
const MONEDAS := 5
const PX := 5
const HITO_MONEDAS := 100
const HITO_PX := 150

## id -> pie del sitio, en el mundo
const FUERA := {
	"llegada": Vector3(-132, 4, -41), "pilar_a": Vector3(-120.85, 5.6, -45.24), "pilar_b": Vector3(-116.9, 6.2, -51.89), "pilar_c": Vector3(-119.21, 6.2, -58.61),
	"campamento": Vector3(-103.4, 4, -20.6), "palacio": Vector3(-83.4, 4, -55.5), "palacio_alto": Vector3(-70.5, 9, -74.5),
	"anfiteatro": Vector3(-58, 4.15, -26), "grada": Vector3(-58, 7.2, -38), "colosos": Vector3(-32, 4, -53),
	"escalinata": Vector3(-80, 0, -2), "puente": Vector3(-36, 0, 0), "guardianes": Vector3(30, 0, -8), "camara": Vector3(32.6, 0, 0.6),
	"clepsidra": Vector3(9.4, 0, -7), "obelisco_a": Vector3(14.32, 2.5, 10.91), "obelisco_b": Vector3(10.34, 2.5, 7.61),
	"brecha": Vector3(58.3, 2.01, 5.4), "patio": Vector3(62, 0, 4), "arca": Vector3(68.45, 3.4, 3.0), "tajo": Vector3(14, 0, -58)}

const VOCES := [
	[[VOZ, "«Precursor: lo que se paga por adelantado. Cada pieza compró el silencio de alguien que vio algo aquella noche.»"],
		[VOZ, "«Entrégala en un altar y el silencio se rompe. Por eso el altar te responde.»"],
		["SEBASTIÁN", "«Entonces no estás recogiendo dinero. Estás recogiendo testigos.»"]],
	[[VOZ, "«Primero pagamos en los templos. Después, en los caminos. Después, en ciudades que aún no existían.»"],
		["TÚ", "«Hay más fuera de aquí, Sebas.»"], ["SEBASTIÁN", "«Mucha gente callada para una sola noche.»"]],
	[[VOZ, "«Se acuñaron para seis culpables. Los tuyos llevan otra marca.»"],
		[VOZ, "«Los tuyos los pagó la séptima.»"],
		["TÚ", "«La séptima es la muerta.»"], ["SEBASTIÁN", "«Lo sé. Dime una cosa: ¿con qué paga una muerta?»"]]]
const HITO := 10

var run: RuinasRun
var cogidos: Array = []
var _n := {}                              # id -> pieza
var _p := {}                              # id -> [centro, dentro de la sala]
var _dentro := Node3D.new()
var _fuera := Node3D.new()

## Los de la Sala del Salto, contados desde la sala
static func de_sala() -> Dictionary:
	return {"s_parejas": Vector3(-8.6, 0, 7.0), "s_galeria": Vector3(-4.0, 5, -15.4), "s_firma": SalaSalto.celda(Vector2i(3, 2)),
		"s_tramo": SalaSalto.celda(Vector2i(7, 4)), "s_losa": SalaSalto.celda(Vector2i(6, 0)) + Vector3(0, 0, 2.6),
		"s_cripta": Vector3(4.35, SalaSalto.HON, 21.4), "s_palomar": Vector3(-1.8, SalaSalto.PAL[2], 19.4),
		"s_entrada": Vector3(12.0, 0, 6.5), "s_espigas": Vector3(-9.0, 0, 13.2)}

static func total() -> int:
	return FUERA.size() + de_sala().size()

func montar(r: RuinasRun, tenia: Array) -> void:
	run = r
	add_child(_fuera)
	add_child(_dentro)
	for q: String in FUERA:
		_pon(q, FUERA[q], _fuera, tenia)
	var s := de_sala()
	for q: String in s:
		_pon(q, TajoCanteros.SALA + (s[q] as Vector3), _dentro, tenia)
	_dentro.visible = false

func _pon(id: String, p: Vector3, en: Node3D, tenia: Array) -> void:
	if id in tenia:
		cogidos.append(id)
		return
	var m := MeshInstance3D.new()
	m.mesh = malla()
	m.position = p + Vector3.UP * ALTO
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 70.0
	en.add_child(m)
	_n[id] = m
	_p[id] = [m.position, en == _dentro]

func _physics_process(_dt: float) -> void:
	if run == null or run.game.in_menu or run._busy:
		return
	var d := run.tajo.dentro
	_dentro.visible = d
	_fuera.visible = not d
	var p: Vector3 = run.player.global_position + Vector3.UP * 0.9
	for id: String in _p.keys():
		if _p[id][1] == d and p.distance_squared_to(_p[id][0]) < COGE * COGE:
			_coge(id)

func _coge(id: String) -> void:
	var m: MeshInstance3D = _n[id]
	_n.erase(id)
	_p.erase(id)
	cogidos.append(id)
	recoge(m)
	var n := cogidos.size()
	run._sfx("chime", 0.7, 1.1 + 0.05 * ((n - 1) % HITO))
	SaveData.add_coins(MONEDAS)
	SaveData.add_xp(PX)
	run.hud.precursor(Artefactos.saldo() + 1, total())
	if n % HITO == 0 and n / HITO <= VOCES.size():
		SaveData.add_coins(HITO_MONEDAS)
		SaveData.add_xp(HITO_PX)
		run.hud.title_card("%d %s" % [n, NOMBRES], "Los Ancestrales te hablan   +%d MONEDAS   +%d XP" % [HITO_MONEDAS, HITO_PX])
		run.hud.talk(VOCES[n / HITO - 1])
	run._guarda()

static func recoge(m: MeshInstance3D) -> void:
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * 1.6, 0.1)
	t.tween_property(m, "scale", Vector3.ONE * 0.02, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(m, "position:y", m.position.y + 0.9, 0.22)
	t.tween_callback(m.queue_free)

# ------------------------------------------------------------------ la pieza

static var _malla: ArrayMesh
## Dos aros biselados y un cristal de ocho caras, en una sola malla.
static func malla() -> ArrayMesh:
	if _malla:
		return _malla
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_aro(st, 0.31, 0.026, 0.05, 0.0, Basis(Vector3.RIGHT, PI * 0.5))
	_aro(st, 0.225, 0.018, 0.034, 0.5, Basis(Vector3.RIGHT, 0.35))
	var r := 0.105
	for i in 6:
		var a := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6)) * r
		var b := Vector3(cos(TAU * (i + 1) / 6), 0, sin(TAU * (i + 1) / 6)) * r
		var up := Vector3.UP * 0.05
		_tri(st, a + up, b + up, Vector3.UP * 0.19, 1.0)
		_tri(st, b - up, a - up, Vector3.DOWN * 0.19, 1.0)
		_tri(st, a + up, a - up, b - up, 1.0)
		_tri(st, a + up, b - up, b + up, 1.0)
	_malla = st.commit()
	var h := QuadMesh.new()
	h.size = Vector2.ONE * 1.25
	_malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h.get_mesh_arrays())
	var mh := ShaderMaterial.new()
	mh.shader = load("res://shaders/precursor_halo.gdshader")
	_malla.surface_set_material(1, mh)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/precursor.gdshader")
	_malla.surface_set_material(0, mat)
	return _malla

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, u: float) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot(a + b + c) < 0.0:
		n = -n
		var q := b
		b = c
		c = q
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(u, 0))
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(v)

## Aro de sección plana por fuera, con los cantos matados: `g` de grueso hacia fuera, `h` de ancho
static func _aro(st: SurfaceTool, r: float, g: float, h: float, u: float, b: Basis) -> void:
	var sec := [Vector2(g, -h * 0.8), Vector2(g, h * 0.8), Vector2(g * 0.4, h), Vector2(-g, h * 0.7), Vector2(-g, -h * 0.7), Vector2(g * 0.4, -h)]
	var n := 48
	var signos := 24.0 if u == 0.0 else 22.0
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		for k in sec.size():
			var s0: Vector2 = sec[k]
			var s1: Vector2 = sec[(k + 1) % sec.size()]
			var sn := Vector2(s1.y - s0.y, s0.x - s1.x).normalized()
			if sn.dot(s0 + s1) < 0.0:
				sn = -sn
			var v := []
			for q in [[a0, s0], [a1, s0], [a1, s1], [a0, s1]]:
				var c: float = q[0]
				var s: Vector2 = q[1]
				v.append([b * Vector3(cos(c) * (r + s.x), s.y, sin(c) * (r + s.x)), b * Vector3(cos(c) * sn.x, sn.y, sin(c) * sn.x)])
			var cara := ((v[2][0] - v[0][0]) as Vector3).cross(v[1][0] - v[0][0])
			var runas := 1.0 if k == 0 else 0.0                  # la cara de fuera
			var cu := [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]]
			for j in ([0, 1, 2, 0, 2, 3] if cara.dot(v[0][1]) > 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_normal(v[j][1])
				st.set_uv(Vector2(u, cu[j][1]))
				st.set_uv2(Vector2((i + cu[j][0]) * signos / n, runas))
				st.add_vertex(v[j][0])
