class_name MeteoroCine
extends Node3D
## EL METEORITO, DE CERCA. La roca que trae el cubo: fría en el espacio, girando despacio, con el cubo brillando por el
## boquete; y entrando, envuelta en fuego. Es para las escenas de película: se pone, se rueda y se quita.
##   var m := MeteoroCine.crea(padre)

const RUIDO := "res://assets/historia/cosmos/ruido.png"
var roca: MeshInstance3D
var mat: ShaderMaterial
var cubo: Node3D
var fuego: MeshInstance3D
var fuego_mat: ShaderMaterial
var cola: MeshInstance3D
var brillo: MeshInstance3D
var luz: OmniLight3D
var _gira := Vector3(0.11, 0.23, 0.05)        # vueltas por segundo en cada eje, despacio
var quieta := false

static func crea(padre: Node3D) -> MeteoroCine:
	var m := MeteoroCine.new()
	padre.add_child(m)
	m._levanta()
	return m

func _levanta() -> void:
	var ruido: Texture2D = load(RUIDO)
	# la roca
	var esf := SphereMesh.new()
	esf.radius = 1.0
	esf.height = 2.0
	esf.radial_segments = 72
	esf.rings = 36
	roca = MeshInstance3D.new()
	roca.mesh = esf
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/cine/meteoro_roca.gdshader")
	mat.set_shader_parameter("ruido", ruido)
	roca.material_override = mat
	roca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roca.extra_cull_margin = 2.0
	add_child(roca)
	# el cubo, dentro, asomando por el boquete: el mismo que luego hay en el cráter
	cubo = Node3D.new()
	roca.add_child(cubo)
	cubo.position = Vector3(0.35, 0.22, 0.91).normalized() * 0.30
	cubo.scale = Vector3.ONE * 1.45            # en la roca se le ve más grande: es lo que hay que mirar
	var k := DimObra.new(cubo)
	k.caja(Vector3.ZERO, Vector3.ONE * 0.24, "basalto", false, Color(0.9, 0.9, 1.0), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.3))
	for s in 3:
		var t := Vector3.ONE * 0.246
		t[s] = 0.02
		k.caja(Vector3.ZERO, t, "signo", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 1.15), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.3))
	k.acaba()
	luz = OmniLight3D.new()
	luz.light_color = Color(0.60, 0.36, 1.0)
	luz.light_energy = 3.4
	luz.omni_range = 3.6
	luz.shadow_enabled = false
	cubo.add_child(luz)
	# la funda de fuego (apagada hasta que entra)
	var cap := SphereMesh.new()
	cap.radius = 1.0
	cap.height = 2.0
	cap.radial_segments = 28
	cap.rings = 14
	fuego = MeshInstance3D.new()
	fuego.mesh = cap
	fuego_mat = ShaderMaterial.new()
	fuego_mat.shader = load("res://shaders/cine/meteoro_fuego.gdshader")
	fuego_mat.set_shader_parameter("ruido", ruido)
	fuego.material_override = fuego_mat
	fuego.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fuego.visible = false
	add_child(fuego)
	# la cola larga, más tenue
	cola = MeshInstance3D.new()
	cola.mesh = cap
	var cm: ShaderMaterial = fuego_mat.duplicate()
	cm.set_shader_parameter("largo", 2.6)
	cola.material_override = cm
	cola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cola.visible = false
	add_child(cola)
	# y el resplandor de la cabeza
	brillo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(7.0, 7.0)
	brillo.mesh = q
	var bm := ShaderMaterial.new()
	bm.shader = _halo()
	brillo.material_override = bm
	brillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brillo.visible = false
	add_child(brillo)

## Entrando: el fuego la envuelve por la cara que mira hacia donde cae
static func _halo() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform float fuerza = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz), MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(1.0 - d, 0.0), 2.6);
	ALBEDO = mix(vec3(1.0, 0.55, 0.18), vec3(1.0, 0.96, 0.85), a) * a * fuerza * 1.6;
}
"""
	return sh

func calor(cuanto: float, hacia: Vector3) -> void:
	mat.set_shader_parameter("calor", cuanto)
	mat.set_shader_parameter("frente", hacia.normalized())
	fuego.visible = cuanto > 0.02
	if fuego.visible:
		fuego_mat.set_shader_parameter("fuerza", cuanto)
		var arriba := Vector3.UP if absf(hacia.normalized().y) < 0.95 else Vector3.FORWARD
		var k := global_transform.basis.get_scale().x
		fuego.global_transform = Transform3D(Basis.looking_at(hacia.normalized(), arriba).scaled(Vector3(1.35, 1.35, 4.2) * k), global_position - hacia.normalized() * 2.9 * k)
		cola.global_transform = Transform3D(Basis.looking_at(hacia.normalized(), arriba).scaled(Vector3(1.1, 1.1, 15.0) * k), global_position - hacia.normalized() * 13.2 * k)
		(cola.material_override as ShaderMaterial).set_shader_parameter("fuerza", cuanto * 0.55)
		brillo.global_position = global_position + hacia.normalized() * 0.5 * k
		(brillo.material_override as ShaderMaterial).set_shader_parameter("fuerza", cuanto)
	cola.visible = fuego.visible
	brillo.visible = fuego.visible


func _process(dt: float) -> void:
	if not quieta:
		roca.rotate_x(_gira.x * dt)
		roca.rotate_y(_gira.y * dt)
		roca.rotate_z(_gira.z * dt)
