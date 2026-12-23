class_name AtletaTela
extends RefCounted
## Física de la ropa del atleta. El modelo trae huesos de tela (tools/atleta/montar.py): 8 tiras en el bajo de la camiseta,
## 4 por manga y 8 por pernera. Cada tira es un péndulo con inercia, gravedad y rozamiento del aire que choca con el cuerpo:
## la tela se queda atrás al arrancar, sigue al frenar, vuela en los saltos y cae hacia la cabeza en los mortales.

## tipo -> [rigidez, freno del aire, gravedad, radio, largo de la punta]
const TIPOS := {
	"c": [1.6, 0.34, 2.4, 0.018, 0.09],
	"m": [2.4, 0.36, 1.8, 0.014, 0.05],
	"t": [3.2, 0.42, 1.6, 0.012, 0.08],
	"p": [2.8, 0.40, 1.8, 0.012, 0.08],
}
## Cuerpo contra el que choca: hueso, hueso final, radio
const CUERPO := [["pelvis", "spine_02", 0.125], ["thigh_l", "calf_l", 0.128, 0.45], ["thigh_r", "calf_r", 0.128, 0.45], ["thigh_l", "calf_l", 0.08], ["thigh_r", "calf_r", 0.08],
	["upperarm_l", "lowerarm_l", 0.05], ["upperarm_r", "lowerarm_r", 0.05], ["calf_l", "foot_l", 0.052], ["calf_r", "foot_r", 0.052]]

static func montar(sk: Skeleton3D, tejido: ShaderMaterial = null) -> SpringBoneSimulator3D:
	var cad := []
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if not (n.begins_with("tela_t") or (n.begins_with("tela_c") and not n.ends_with("_a") and not n.ends_with("_b"))):
			continue
		var fin := n.trim_suffix("_a") + "_b" if n.ends_with("_a") else n
		cad.append([n, fin, "p" if n.begins_with("tela_c") and not n.ends_with("_a") else n.substr(5, 1)])
	AtletaCamiseta.crear(sk)      # la camiseta lleva su propia física
	if cad.is_empty():
		return null
	var s := SpringBoneSimulator3D.new()
	s.name = "Tela"
	sk.add_child(s)
	# puntas de tela en reposo: ningún volumen de choque puede tocarlas de pie (si no, abomba la prenda)
	var puntas := []
	for c in cad:
		var t: Array = TIPOS[c[2]]
		var fin := sk.get_bone_global_rest(sk.find_bone(c[1]))
		puntas.append([fin.origin + fin.basis.y.normalized() * float(t[4]), float(t[3])])
		if c[0] != c[1]:
			puntas.append([fin.origin, float(t[3])])
	for c in CUERPO:
		var a := sk.find_bone(c[0])
		var b := sk.find_bone(c[1])
		if a < 0 or b < 0:
			continue
		var ga := sk.get_bone_global_rest(a)
		var gb := sk.get_bone_global_rest(b)
		var eje := (gb.origin - ga.origin) * (float(c[3]) if c.size() > 3 else 1.0)      # 4.º valor: sólo ese tramo del hueso
		var k := SpringBoneCollisionCapsule3D.new()
		var radio := float(c[2])
		for q in puntas:
			var cerca := Geometry3D.get_closest_point_to_segment(q[0], ga.origin, ga.origin + eje)
			radio = minf(radio, cerca.distance_to(q[0]) - float(q[1]) - 0.004)
		k.radius = maxf(radio, 0.03)
		k.height = eje.length() + 2.0 * k.radius
		s.add_child(k)
		k.bone_name = c[0]
		var y := eje.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var local := ga.affine_inverse() * Transform3D(Basis(x, y, x.cross(y)), ga.origin + eje * 0.5)
		k.position_offset = local.origin
		k.rotation_offset = local.basis.get_rotation_quaternion()
	s.setting_count = cad.size()
	for i in cad.size():
		var t: Array = TIPOS[cad[i][2]]
		s.set_root_bone_name(i, cad[i][0])
		s.set_end_bone_name(i, cad[i][1])
		s.set_extend_end_bone(i, true)
		s.set_end_bone_direction(i, SpringBoneSimulator3D.BONE_DIRECTION_PLUS_Y)
		s.set_end_bone_length(i, t[4])
		s.set_stiffness(i, t[0])
		s.set_drag(i, t[1])
		s.set_gravity(i, t[2])
		s.set_gravity_direction(i, Vector3.DOWN)
		s.set_radius(i, t[3])
		s.set_enable_all_child_collisions(i, true)
	if tejido:
		var b := {}
		for n in ["spine_03", "pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r", "upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r", "neck_01"]:
			b[n] = sk.find_bone(n)
		s.modification_processed.connect(func() -> void: _postura(sk, tejido, b))
	return s

## Pliegues según la postura: cuánto se acercan los muslos al pecho y cuánto suben los brazos.
static func _postura(sk: Skeleton3D, m: ShaderMaterial, b: Dictionary) -> void:
	var p := func(n: String) -> Vector3: return sk.get_bone_global_pose(b[n]).origin
	var tronco: Vector3 = (p.call("neck_01") - p.call("pelvis")).normalized()
	var pierna := maxf(tronco.dot((p.call("calf_l") - p.call("thigh_l")).normalized()), tronco.dot((p.call("calf_r") - p.call("thigh_r")).normalized()))
	var curva: float = 1.0 - tronco.dot((p.call("spine_03") - p.call("pelvis")).normalized())
	var brazo := maxf(tronco.dot((p.call("lowerarm_l") - p.call("upperarm_l")).normalized()), tronco.dot((p.call("lowerarm_r") - p.call("upperarm_r")).normalized()))
	m.set_shader_parameter("encoge", clampf(smoothstep(-0.75, 0.35, pierna) + curva * 3.0, 0.0, 1.0))
	m.set_shader_parameter("brazos", smoothstep(-0.55, 0.45, brazo))
