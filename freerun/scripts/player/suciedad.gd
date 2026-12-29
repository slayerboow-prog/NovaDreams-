class_name Suciedad
extends Node
## Suciedad y desgaste de la ropa. Mancha la parte del cuerpo que toca el suelo (delante, detrás o el costado), poco a poco
## mientras rueda, cae, se desliza o trepa, según la superficie. El roce acumulado acaba abriendo rotos en pantalón y camiseta.
## Se quita quedándose quieto 3 segundos: el atleta se sacude solo la ropa. El agua también limpia.

const QUIETO := 3.0            # segundos sin moverse hasta que empieza a sacudirse
const DURA := 4.6              # lo que tarda en sacudirse entero
## superficie -> [cuánto ensucia una voltereta (1 = un nivel entero), color del polvo]
const SUPERFICIE := {
	"arena": [1.0, Color(0.80, 0.68, 0.46)],          # arena clara
	"tierra": [0.75, Color(0.33, 0.215, 0.125)],      # tierra: marrón oscuro
	"piedra": [0.6, Color(0.56, 0.455, 0.295)],         # piedra y barro seco: amarillo marrón
	"ruina": [0.75, Color(0.60, 0.49, 0.32)],
	"barro": [1.0, Color(0.235, 0.155, 0.095)],       # barro mojado, casi negro
	"hierba": [0.5, Color(0.235, 0.315, 0.115)],      # césped: verdoso y húmedo
	"musgo": [0.55, Color(0.185, 0.27, 0.12)],
	"asfalto": [0.4, Color(0.235, 0.235, 0.245)],     # gris oscuro
	"hormigon": [0.34, Color(0.60, 0.595, 0.585)],    # polvo gris claro
	"ladrillo": [0.45, Color(0.56, 0.285, 0.19)],     # polvo rojizo
	"madera": [0.2, Color(0.50, 0.40, 0.285)],        # serrín
	"oxido": [0.35, Color(0.43, 0.215, 0.095)],       # metal viejo
	"grasa": [0.35, Color(0.085, 0.082, 0.085)],      # rejillas y maquinaria
	"yeso": [0.35, Color(0.82, 0.80, 0.76)],          # cal de las fachadas
	"limpia": [0.0, Color(0.6, 0.6, 0.6)],
}
## lo que moja cada sitio (0..1 por segundo de contacto)
const MOJA := {"hierba": 0.45, "musgo": 0.55, "barro": 0.8}
const MATERIAL := {"sand": "arena", "seabed": "arena", "grass": "hierba", "foliage": "hierba", "jungle_leaf": "hierba", "jungle_leaf_l": "hierba", "moss": "musgo",
	"dirt": "tierra", "bark": "tierra", "pine": "tierra", "rock": "piedra", "rock_d": "piedra", "asphalt": "asfalto", "wet_asphalt": "barro",
	"brick": "ladrillo", "terracotta": "ladrillo", "tile": "ladrillo", "arena_track": "ladrillo",
	"cont_b": "oxido", "cont_g": "oxido", "cont_r": "oxido", "cont_w": "oxido", "metal_r": "oxido", "grating": "grasa", "steel": "grasa", "metal": "grasa",
	"stucco_b": "yeso", "stucco_o": "yeso", "stucco_t": "yeso", "stucco_w": "yeso", "facade_w": "yeso", "facade_coral": "yeso", "facade_lemon": "yeso", "facade_mint": "yeso", "facade_sky": "yeso",
	"wood": "madera", "arena_wood": "madera", "arena_wood_d": "madera", "gym_floor": "limpia", "rubber": "limpia", "mat_blue": "limpia",
	"mat_red": "limpia", "mat_grey": "limpia", "glass": "limpia", "glass_w": "limpia", "metal_y": "limpia",
	"arena_deck": "limpia", "arena_deck_d": "limpia", "arena_deck_l": "limpia",
	"tower_glass": "limpia", "tower_glass_g": "limpia", "tower_glass_c": "limpia"}

## cuánto desgasta la tela (1 = hormigón)
const ASPERO := {"hormigon": 1.0, "ruina": 1.0, "tierra": 0.7, "madera": 0.6, "piedra": 0.9, "asfalto": 1.1, "ladrillo": 1.0, "barro": 0.25, "musgo": 0.4, "oxido": 0.8, "grasa": 0.6, "yeso": 0.9, "hierba": 0.35, "arena": 0.3, "limpia": 0.0}

var player: PlayerController
var z_top := Vector3.ZERO      # tierra en la camiseta: delante, detrás, costados (0..1)
var z_bot := Vector3.ZERO      # tierra en el pantalón
var c_top := [Color(0.6, 0.6, 0.6), Color(0.6, 0.6, 0.6), Color(0.6, 0.6, 0.6)]      # de qué color se manchó cada zona
var c_bot := [Color(0.6, 0.6, 0.6), Color(0.6, 0.6, 0.6), Color(0.6, 0.6, 0.6)]
var mojado := 0.0              # 0 seco … 1 empapado: la tela se oscurece y brilla, y se seca sola
const SECA := 45.0             # segundos que tarda en secarse del todo
var roto_top := 0.0            # 0 nueva … 1 destrozada
var roto_bot := 0.0
var _v_top := Vector3.ZERO     # lo que se ve ahora mismo: va llegando con calma
var _v_bot := Vector3.ZERO
var _v_roto := Vector2.ZERO
var _sup := "hormigon"
var _sup_t := 0.0
var rig: BodyRig
var cantidad := 0.0            # 0 limpio … 3 muy sucio
var color := Color(0.66, 0.645, 0.62)
var quieto := 0.0              # segundos seguidos parado estando sucio
var sacude := -1.0             # segundos dentro de la animación de sacudirse (-1: no)
var _ver := Vector2.ZERO       # suciedad a la vista: camiseta, pantalón
var _dicho := Vector4(-1, 0, 0, 0)
var _polvo: CPUParticles3D
var _mat: StandardMaterial3D
var _palmada := -1
var fb: Feedback

func setup(p: PlayerController, r: BodyRig, f: Feedback) -> void:
	player = p
	rig = r
	fb = f
	p.state_changed.connect(_estado)
	_polvo = f._make_particles(Color.WHITE, 16, 1.1, 0.7, 0.03)
	_polvo.gravity = Vector3(0, -0.5, 0)
	# nubecilla suave: tarjeta con degradado que crece y se desvanece
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.17)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	gt.width = 64; gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	gr.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gt.gradient = gr
	_mat.albedo_texture = gt
	q.material = _mat
	_polvo.mesh = q
	var fin := Gradient.new()
	fin.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_polvo.color_ramp = fin
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.35)); cr.add_point(Vector2(1, 1.0))
	_polvo.scale_amount_curve = cr

func nivel() -> int:
	return clampi(ceili(cantidad - 0.001), 0, 3)

func limpiar() -> void:
	cantidad = 0.0
	z_top = Vector3.ZERO
	z_bot = Vector3.ZERO
	sacude = -1.0
	quieto = 0.0

## Ropa recién puesta: sin tierra y sin rotos.
func ropa_nueva() -> void:
	limpiar()
	mojado = 0.0
	roto_top = 0.0; roto_bot = 0.0; _trepado = 0.0
	_v_top = Vector3.ZERO; _v_bot = Vector3.ZERO; _v_roto = Vector2.ZERO

## Pone los rotos que tenga guardados la equipación puesta (o `id`, en la vista previa del vestuario).
func viste(id := "") -> void:
	var puesta := Shop.equipped()
	var v := Shop.desgaste(puesta if id == "" else id)
	if id == "" or id == puesta:
		_ropa = puesta
	else:
		_ropa = ""                  # solo se está mirando: no se guarda
	roto_top = v.x; roto_bot = v.y; _v_roto = v; _guardado = v

var _ropa := ""
var _guardado := Vector2.ZERO
func _guarda_ropa() -> void:
	var v := Vector2(roto_top, roto_bot)
	if _ropa != "" and rig.human.pro and v.distance_to(_guardado) > 0.01:
		_guardado = v
		Shop.gasta(_ropa, v)

## Qué cara de un hueso mira al suelo: delante, detrás, costado (0..1 cada una).
func _cara(j: String) -> Vector3:
	var b: Basis = (rig.joints[j] as Node3D).global_basis.orthonormalized()
	var fr := (-b.z).dot(Vector3.DOWN)
	return Vector3(maxf(fr, 0.0), maxf(-fr, 0.0), absf(b.x.dot(Vector3.DOWN)))

## Suma tierra a cada zona y mezcla su color con el que ya tenía, según cuánto hay de cada uno.
func _mancha(z: Vector3, mas: Vector3, cs: Array, c: Color) -> Vector3:
	for i in 3:
		if mas[i] > 0.0:
			cs[i] = (cs[i] as Color).lerp(c, clampf(mas[i] * 1.6 / (z[i] + mas[i] * 1.6), 0.0, 1.0))
	return (z + mas).clamp(Vector3.ZERO, Vector3.ONE)

func _toca(j: String, alto: float) -> float:
	return 1.0 - smoothstep(alto * 0.75, alto, (rig.joints[j] as Node3D).global_position.y - player.global_position.y)

var _trepado := 0.0
## La tela se engancha y se rasga de golpe (saliente de la pared, tirón en una cinemática). fuerza 0..1.
func enganchon(fuerza: float, camiseta := true) -> void:
	if camiseta:
		roto_top = minf(maxf(roto_top, 0.20) + fuerza, 1.0)
	else:
		roto_bot = minf(maxf(roto_bot, 0.25) + fuerza, 1.0)
	_trepado = 0.0
	if fb: fb.play("step", 0.5, 2.3)

## Lo que ensucia y desgasta este instante de contacto.
func _roza(dt: float) -> void:
	var S := PlayerController.State
	var st: int = player.state
	if not st in [S.ROLL, S.CRASH, S.SLIDE, S.WALLCLIMB, S.HANG, S.CLIMB_UP]:
		_sup_t = 0.0
		return
	if st in [S.WALLCLIMB, S.HANG, S.CLIMB_UP]:           # el pecho y las rodillas rozan la pared
		var k := dt * (0.10 if st == S.CLIMB_UP else 0.035)
		var cp: Color = SUPERFICIE.piedra[1] if OriginsRun.active != null else SUPERFICIE.hormigon[1]
		if z_top.x < 0.45: z_top = _mancha(z_top, Vector3(k, 0, 0), c_top, cp)
		if z_bot.x < 0.45: z_bot = _mancha(z_bot, Vector3(k, 0, 0), c_bot, cp)
		if player.velocity.length() > 0.25:           # trepando de verdad: cuanto más rato, más fácil engancharse en un saliente
			_trepado += dt
			if randf() < dt * clampf((_trepado - 6.0) * 0.004, 0.0, 0.06):
				enganchon(randf_range(0.10, 0.20), randf() < 0.75)
		return
	_sup_t -= dt
	if _sup_t <= 0.0:
		_sup = superficie(); _sup_t = 0.2
	var s: Array = SUPERFICIE[_sup]
	var g := float(s[0])
	var a := float(ASPERO[_sup])
	if g <= 0.0:
		return
	var v := player.speed()
	var ritmo := g * dt * clampf(0.35 + v * 0.16, 0.35, 1.3)
	var ct := _cara("spine") * _toca("spine", 0.75)
	var cb := _cara("pelvis") * _toca("pelvis", 0.70)
	if st == S.ROLL:                    # se rueda sobre los trapecios, toda la espalda y el culo
		ct = Vector3(ct.x * 0.4, maxf(ct.y, 1.5 * _toca("spine", 0.85)), maxf(ct.z, 0.5 * _toca("spine", 0.85)))
		cb = Vector3(cb.x * 0.4, maxf(cb.y, 1.3 * _toca("pelvis", 0.75)), maxf(cb.z, 0.35 * _toca("pelvis", 0.75)))
	elif st == S.SLIDE:
		cb = Vector3(maxf(cb.x, 0.30), maxf(cb.y, 0.7), maxf(cb.z, 1.15))      # costado de la pierna entera, nalga y la espinilla doblada
	if st == S.SLIDE:
		roto_bot = minf(roto_bot + a * v * dt * 0.050, 1.0)
		if _cara("spine").y > 0.6: roto_top = minf(roto_top + a * v * dt * 0.012, 1.0)
	elif st == S.CRASH:
		roto_bot = minf(roto_bot + a * v * dt * 0.030, 1.0)
		roto_top = minf(roto_top + a * v * dt * 0.040, 1.0)
	else:
		roto_top = minf(roto_top + a * v * dt * 0.012 * _toca("spine", 0.75), 1.0)
		roto_bot = minf(roto_bot + a * v * dt * 0.006, 1.0)
	z_top = _mancha(z_top, ct * ritmo * 1.1, c_top, s[1])
	z_bot = _mancha(z_bot, cb * ritmo * 1.1, c_bot, s[1])
	mojado = minf(mojado + float(MOJA.get(_sup, 0.0)) * dt, maxf(mojado, 0.55))
	if st == S.SLIDE:
		cantidad = minf(cantidad + ritmo * 0.6, 3.0)
	color = color.lerp(s[1], 1.0 - exp(-1.6 * dt)) if z_top.length() + z_bot.length() > 0.05 else (s[1] as Color)

func _estado(_old: int, nuevo: int) -> void:
	if nuevo in [PlayerController.State.ROLL, PlayerController.State.CRASH]:
		manchar(superficie())

func manchar(sup: String, veces := 1.0) -> void:
	var s: Array = SUPERFICIE[sup]
	var g := float(s[0]) * veces
	if g <= 0.0:
		return
	color = (s[1] as Color) if cantidad <= 0.01 else color.lerp(s[1], clampf(g / (cantidad + g) + 0.15, 0.0, 1.0))
	cantidad = minf(cantidad + g, 3.0)
	z_top = _mancha(z_top, Vector3.ONE * g * 0.05, c_top, s[1])
	z_bot = _mancha(z_bot, Vector3.ONE * g * 0.05, c_bot, s[1])

## Sobre qué está el atleta.
func superficie() -> String:
	for z in player.foam_zones:
		if (z as AABB).has_point(player.global_position):
			return "limpia"
	if player._on_sand():
		return "arena"
	var p := player.global_position
	var h := player.sensor.ray(p + Vector3.UP * 0.6, p - Vector3.UP * 1.0)
	if h.is_empty() or not h.collider is Node:
		return "hormigon"
	var c: Node = h.collider
	if c.name.begins_with("IslandTerrain"):
		return "arena" if (h.position as Vector3).y < 0.9 else "hierba"
	if OriginsRun.active != null:
		return "ruina"
	if ChallengePark.current != null and is_instance_valid(ChallengePark.current) and ChallengePark.current.is_ancestor_of(c):
		return "limpia"            # colchonetas y goma
	if c is CollisionObject3D:
		var co := c as CollisionObject3D
		var sh = co.shape_owner_get_owner(co.shape_find_owner(int(h.shape)))
		if sh is Node and (sh as Node).has_meta("mat"):
			return MATERIAL.get(String((sh as Node).get_meta("mat")), "hormigon")
	for k in c.get_children():
		var m: Material = (k as MeshInstance3D).material_override if k is MeshInstance3D else null
		if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_color.s > 0.55:
			return "limpia"        # superficies pintadas de color vivo: colchonetas, goma
	return "hormigon"

func _process(dt: float) -> void:
	if player == null or rig == null or rig.human == null:
		return
	_levanta()
	var S := PlayerController.State
	if player.state == S.SWIM:
		cantidad = maxf(cantidad - dt * 1.5, 0.0)
		z_top = z_top.move_toward(Vector3.ZERO, dt * 0.6)
		z_bot = z_bot.move_toward(Vector3.ZERO, dt * 0.6)
		mojado = minf(mojado + dt * 2.0, 1.0)
	else:
		mojado = maxf(mojado - dt / SECA * (1.0 + 0.12 * player.speed()), 0.0)      # corriendo se seca antes
	_roza(dt)
	_guarda_ropa()
	var parado: bool = player.state == S.GROUND and player.speed() < 0.3 and player.wish_dir().length() < 0.1 and player.rail.is_empty() and rig._manos_w < 0.05
	if not parado:
		quieto = 0.0
		sacude = -1.0
	elif sacude >= 0.0:
		sacude += dt
		_sacudir(dt)
		if sacude >= DURA:
			sacude = -1.0
			quieto = 0.0
	elif cantidad > 0.0:
		quieto += dt
		if quieto >= QUIETO:
			sacude = 0.0
			_palmada = -1
	rig.sacude = sacude / DURA if sacude >= 0.0 else -1.0
	# lo que se ve va al nivel (1, 2 o 3) con un fundido corto; al sacudirse se va antes de la camiseta
	var meta := Vector2.ONE * nivel()
	if sacude >= 0.0:
		var u := sacude / DURA
		meta.x = _ini * (1.0 - smoothstep(0.08, 0.6, u))
		meta.y = _ini * (1.0 - smoothstep(0.62, 0.95, u))
		_v_top = z_top * (1.0 - smoothstep(0.08, 0.6, u))
		_v_bot = z_bot * (1.0 - smoothstep(0.62, 0.95, u))
		if u > 0.96:
			cantidad = 0.0
			z_top = Vector3.ZERO
			z_bot = Vector3.ZERO
	else:
		_ini = float(nivel())
		_v_top = _v_top.lerp(z_top, 1.0 - exp(-3.0 * dt))
		_v_bot = _v_bot.lerp(z_bot, 1.0 - exp(-3.0 * dt))
	_v_roto = _v_roto.lerp(Vector2(roto_top, roto_bot), 1.0 - exp(-5.0 * dt))
	_ver = _ver.lerp(meta, 1.0 - exp(-9.0 * dt))
	if _ver.length() < 0.02:
		_ver = Vector2.ZERO
	_pintar()

var _ini := 0.0

func _sacudir(_dt: float) -> void:
	var n := int(sacude / DURA * BodyRig.SACUDE_PALMADAS - 0.35)     # a mitad del barrido
	if n == _palmada or n >= BodyRig.SACUDE_PALMADAS:
		return
	_palmada = n
	var m: Vector3 = rig.sacude_punto
	if m == Vector3.INF:
		return
	_mat.albedo_color = Color(color, 0.16 + 0.09 * _ini)
	fb._burst(_polvo, m, 4 + int(_ini) * 3)
	fb.play("step", 0.22, 1.5 + 0.12 * (n % 3))

var _dicho2 := [Vector3.ZERO, Vector3.ZERO, Vector2.ZERO, 0.0]

func _pintar() -> void:
	var v := Vector4(_ver.x, _ver.y, color.r, color.g)
	if v.is_equal_approx(_dicho) and _v_top.is_equal_approx(_dicho2[0]) and _v_bot.is_equal_approx(_dicho2[1]) and _v_roto.is_equal_approx(_dicho2[2]) and absf(mojado - float(_dicho2[3])) < 0.004:
		return
	_dicho2 = [_v_top, _v_bot, _v_roto, mojado]
	_dicho = v
	var h := rig.human
	for k in h.mat_hilos:             # hilos, jirones y el cuerpo de debajo
		var hm := h.mat_hilos[k] as ShaderMaterial
		var arriba: bool = String(k).ends_with("_c")
		hm.set_shader_parameter("roto", _v_roto.x if arriba else _v_roto.y)
		if String(k).begins_with("jirones"):
			hm.set_shader_parameter("mancha", _v_top if arriba else _v_bot)
			hm.set_shader_parameter("polvos", PackedColorArray(c_top if arriba else c_bot))
			hm.set_shader_parameter("mojado", mojado)
	for par in [["top", _ver.x], ["bottom", _ver.y], ["piel", _ver.x]]:
		if h._outfit_mats.has(par[0]) or par[0] == "piel":
			var m = h.mat_piel if par[0] == "piel" else h._outfit_mats[par[0]][0]
			if m is ShaderMaterial:
				if par[0] == "piel":
					(m as ShaderMaterial).set_shader_parameter("sucio", float(par[1]) / 3.0)
					(m as ShaderMaterial).set_shader_parameter("polvo", color)
				else:
					(m as ShaderMaterial).set_shader_parameter("sucio", float(par[1]) / 3.0)      # el atleta de todos lleva la suciedad de una pieza
					(m as ShaderMaterial).set_shader_parameter("polvo", color)
					(m as ShaderMaterial).set_shader_parameter("mancha", _v_top if par[0] == "top" else _v_bot)
					(m as ShaderMaterial).set_shader_parameter("polvos", PackedColorArray(c_top if par[0] == "top" else c_bot))
					(m as ShaderMaterial).set_shader_parameter("mojado", mojado)
					(m as ShaderMaterial).set_shader_parameter("roto", _v_roto.x if par[0] == "top" else _v_roto.y)

## POLVO Y PIEDRECITAS del derrape y de la salida: salen de cada pie y de la mano mientras rozan el suelo, hacia donde resbalan y
## del color del suelo. En suelos limpios (gomaespuma, cristal, tarima de gimnasio) no levanta nada.
var _humo := {}          # "fl"/"fr"/"h" -> [polvo, piedrecitas]
var _humo_sup := ""
func _nuevo_humo() -> Array:
	var p: CPUParticles3D = fb._make_particles(Color.WHITE, 16, 0.85, 1.3, 0.03)
	var q0 := _polvo.mesh.duplicate() as QuadMesh
	var m0 := _mat.duplicate() as StandardMaterial3D
	m0.billboard_keep_scale = true          # sin esto las motas aún sin usar (tamaño cero) se ven como bolas negras
	q0.material = m0
	p.mesh = q0
	p.color_ramp = _polvo.color_ramp
	var cr := Curve.new()
	cr.max_value = 4.0
	cr.add_point(Vector2(0, 0.9)); cr.add_point(Vector2(1, 3.6))
	p.scale_amount_curve = cr
	p.gravity = Vector3(0, 0.35, 0)
	p.spread = 34.0
	var g: CPUParticles3D = fb._make_particles(Color.WHITE, 12, 0.55, 3.4, 0.014)
	var m := (g.mesh as SphereMesh)
	m.radial_segments = 5; m.rings = 2; m.height = 0.021
	var mt := m.material as StandardMaterial3D
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	g.scale_amount_min = 0.5; g.scale_amount_max = 1.9
	g.damping_min = 0.0; g.damping_max = 0.6
	g.spread = 26.0
	for q: CPUParticles3D in [p, g]:
		q.one_shot = false
		q.explosiveness = 0.0
	return [p, g]

func _levanta() -> void:
	var pi := player.pivote
	var ar := player.arrancada
	var en := {}                        # quién roza -> hacia dónde salta
	if player.state == PlayerController.State.GROUND and player.jump_load <= 0.0:
		if pi.activo and pi.derrape:
			if pi.t > 0.10 and pi.t < pi.ts:
				en = {"fl": pi.d0, "fr": pi.d0}
				if pi.t > pi.tb * 0.40: en["h"] = pi.d0
			elif pi.t < pi.ts + 0.14 and pi.t >= pi.ts:       # el pie que empuja, hacia atrás
				en["fl" if pi.lado > 0.0 else "fr"] = -pi.d1
		elif ar.activo and ar.t > 0.30 + ar.retraso() and ar.t < 0.50 + ar.retraso():
			en["fr" if ar.empuja > 0 else "fl"] = -ar.d
	if en.is_empty() and _humo.is_empty():
		return
	if _humo.is_empty():
		for k in ["fl", "fr", "h"]: _humo[k] = _nuevo_humo()
	if _humo_sup == "" and not en.is_empty():
		_humo_sup = superficie()
	elif en.is_empty():
		_humo_sup = ""
	var limpio := _humo_sup == "" or float(SUPERFICIE[_humo_sup][0]) <= 0.0
	for k: String in _humo:
		var on: bool = en.has(k) and not limpio
		for i in 2:
			var q: CPUParticles3D = _humo[k][i]
			if on:
				var c: Color = SUPERFICIE[_humo_sup][1]
				q.color = Color(c.lightened(0.15), 0.34) if i == 0 else c.darkened(0.18)
				var pto := rig.limb_end(k) if k != "h" else rig.human.skeleton.to_global(rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone("hand_" + ("l" if pi.lado > 0.0 else "r"))).origin)
				q.global_position = Vector3(pto.x, player.global_position.y + (0.04 if i == 0 else 0.02), pto.z)
				q.direction = ((en[k] as Vector3) + Vector3.UP * (0.45 if i == 0 else 0.75)).normalized()
			if q.emitting != on: q.emitting = on
