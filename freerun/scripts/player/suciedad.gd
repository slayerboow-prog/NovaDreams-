class_name Suciedad
extends Node
## Suciedad de la ropa: cada voltereta (o caída al suelo) mancha según la superficie. Tres niveles.
## Se quita quedándose quieto 3 segundos: el atleta se sacude solo la ropa. El agua también limpia.

const QUIETO := 3.0            # segundos sin moverse hasta que empieza a sacudirse
const DURA := 3.4              # lo que tarda en sacudirse entero
## superficie -> [cuánto ensucia una voltereta (1 = un nivel entero), color del polvo]
const SUPERFICIE := {
	"arena": [1.0, Color(0.80, 0.68, 0.46)],
	"tierra": [0.75, Color(0.47, 0.34, 0.21)],
	"ruina": [0.75, Color(0.74, 0.62, 0.44)],
	"hierba": [0.5, Color(0.36, 0.36, 0.17)],
	"hormigon": [0.34, Color(0.66, 0.645, 0.62)],
	"madera": [0.2, Color(0.60, 0.51, 0.40)],
	"limpia": [0.0, Color(0.6, 0.6, 0.6)],
}
const MATERIAL := {"sand": "arena", "seabed": "arena", "grass": "hierba", "foliage": "hierba", "rock": "tierra", "rock_d": "tierra", "bark": "tierra",
	"wood": "madera", "arena_wood": "madera", "arena_wood_d": "madera", "gym_floor": "limpia", "rubber": "limpia", "mat_blue": "limpia",
	"mat_red": "limpia", "mat_grey": "limpia", "glass": "limpia", "glass_w": "limpia", "metal": "limpia", "metal_r": "limpia", "metal_y": "limpia",
	"steel": "limpia", "arena_deck": "limpia", "arena_deck_d": "limpia", "arena_deck_l": "limpia", "arena_track": "limpia",
	"tower_glass": "limpia", "tower_glass_g": "limpia", "tower_glass_c": "limpia"}

var player: PlayerController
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
	sacude = -1.0
	quieto = 0.0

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
	var S := PlayerController.State
	if player.state == S.SWIM:
		cantidad = maxf(cantidad - dt * 1.5, 0.0)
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
		if u > 0.96:
			cantidad = 0.0
	else:
		_ini = float(nivel())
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

func _pintar() -> void:
	var v := Vector4(_ver.x, _ver.y, color.r, color.g)
	if v.is_equal_approx(_dicho):
		return
	_dicho = v
	var h := rig.human
	for par in [["top", _ver.x], ["bottom", _ver.y], ["piel", _ver.x]]:
		if h._outfit_mats.has(par[0]) or par[0] == "piel":
			var m = h.mat_piel if par[0] == "piel" else h._outfit_mats[par[0]][0]
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("sucio", float(par[1]) / 3.0)
				(m as ShaderMaterial).set_shader_parameter("polvo", color)
