class_name AtletaTela
extends RefCounted
## Física de la ropa y el pelo del atleta. El modelo trae huesos de tela (tools/atleta/montar.py): 8 tiras en la camiseta, 4 por
## manga y 8 por pernera. Aquí se montan los tres módulos: AtletaCamiseta, AtletaPernera y AtletaVaiven (pelo).

static func montar(sk: Skeleton3D, tejido: ShaderMaterial = null, pelo: ShaderMaterial = null) -> SkeletonModifier3D:
	AtletaCamiseta.crear(sk)
	var s := AtletaPernera.crear(sk)
	AtletaVaiven.crear(sk, pelo)
	if tejido and s:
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
	# Entra poco a poco: con las rodillas aún subiendo la tela no debe tapar el pantalón por delante
	var ag: float = m.get_meta("agrupa", 0.0)
	var quiere := smoothstep(0.35, 0.65, pierna)
	ag = move_toward(ag, quiere, sk.get_process_delta_time() * (5.0 if quiere > ag else 12.0))
	m.set_meta("agrupa", ag)
	m.set_shader_parameter("agrupa", ag * ag)
	m.set_shader_parameter("brazos", smoothstep(-0.55, 0.45, brazo))
