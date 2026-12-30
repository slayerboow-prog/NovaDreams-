class_name BcnSombra
extends MeshInstance3D
## Sombra del atleta en el móvil, donde el motor no calcula sombras: una mancha suave a sus pies, alargada hacia donde manda el sol.
## Se aclara y se ensancha al despegarse del suelo, así que también dice dónde se va a caer.

const ALTO := 9.0                        # m por encima del suelo hasta donde se ve
var quien: CharacterBody3D
var _rayo := PhysicsRayQueryParameters3D.new()
var _mat := StandardMaterial3D.new()

static func pon(raiz: Node3D, p: CharacterBody3D, sol: Vector3) -> BcnSombra:
	var s := BcnSombra.new()
	s.quien = p
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gr.colors = PackedColorArray([Color(0.02, 0.02, 0.04, 1.0), Color(0.02, 0.02, 0.04, 0.62), Color(0.02, 0.02, 0.04, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	s._mat.albedo_texture = gt
	s._mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s._mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s._mat.disable_fog = true
	s._mat.render_priority = 1
	var q := PlaneMesh.new()
	q.size = Vector2(1.0, 1.7)
	q.center_offset = Vector3(0, 0, -0.35)
	q.material = s._mat
	s.mesh = q
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.top_level = true
	s.set_meta("sol", -Vector3(sol.x, 0, sol.z).normalized())
	raiz.add_child(s)
	return s

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(quien):
		return
	var o := quien.global_position
	_rayo.from = o + Vector3.UP * 0.4
	_rayo.to = o + Vector3.DOWN * ALTO
	_rayo.exclude = [quien.get_rid()]
	_rayo.collision_mask = quien.collision_mask
	var r := get_world_3d().direct_space_state.intersect_ray(_rayo)
	visible = not r.is_empty() and quien.visible and (r.normal as Vector3).y > 0.35
	if not visible:
		return
	var n: Vector3 = r.normal
	var h := clampf((o.y - (r.position as Vector3).y) / ALTO, 0.0, 1.0)
	var f := (get_meta("sol") as Vector3).slide(n).normalized()
	global_transform = Transform3D(Basis(f.cross(n), n, -f).scaled_local(Vector3.ONE * (1.0 + h * 0.8)), r.position + n * 0.025)
	_mat.albedo_color.a = 0.72 * (1.0 - h) * (1.0 - h)
