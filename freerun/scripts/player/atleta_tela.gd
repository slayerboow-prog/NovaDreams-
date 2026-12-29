class_name AtletaTela
extends RefCounted
## Física de la ropa y el pelo del atleta. El modelo trae huesos de tela (tools/atleta/montar.py): 8 tiras en la camiseta, 4 por
## manga y 8 por pernera. Aquí se montan los tres módulos: AtletaCamiseta, AtletaPernera y AtletaVaiven (pelo).

static func montar(sk: Skeleton3D, tejido: ShaderMaterial = null, pelo: ShaderMaterial = null) -> SkeletonModifier3D:
	var c := AtletaCamiseta.crear(sk)
	if c: c.tela = tejido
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
	# Viento: el que hace el propio atleta al moverse (y una brisa siempre), con rachas; riza la tela por delante y por detrás
	var dt := sk.get_process_delta_time()
	var aqui := sk.global_position
	var vel: float = minf(aqui.distance_to(m.get_meta("sitio", aqui)) / maxf(dt, 0.001), 14.0)
	m.set_meta("sitio", aqui)
	var ola: float = m.get_meta("ola", 0.0)
	var racha := 0.75 + 0.25 * sin(ola * 0.23) * sin(ola * 0.071 + 1.0)
	var vi: float = lerpf(m.get_meta("viento", 0.0), (0.22 + 0.78 * smoothstep(0.5, 8.0, vel)) * racha, 1.0 - exp(-5.0 * dt))
	m.set_meta("viento", vi)
	m.set_meta("ola", fposmod(ola + dt * lerpf(2.2, 15.0, vi), TAU * 500.0))
	# Jirones e hilos: un muelle flojo que se queda atrás cuando el pecho acelera y rebota al parar
	var pe: Vector3 = sk.global_transform * (p.call("spine_03") as Vector3)
	var tir: Vector3 = m.get_meta("tiron", Vector3.ZERO)
	var tv: Vector3 = m.get_meta("tiron_v", Vector3.ZERO)
	if dt > 0.0001:
		var va: Vector3 = (pe - (m.get_meta("pecho_en", pe) as Vector3)) / dt
		if va.length() > 40.0: va = Vector3.ZERO      # teletransporte
		var ac: Vector3 = (va - (m.get_meta("pecho_v", va) as Vector3)) / dt
		var h := minf(dt, 0.033)
		tv += (-ac.limit_length(60.0) * 1.6 - va * 7.0 - tir * 90.0 - tv * 6.0) * h
		tir = (tir + tv * h).limit_length(1.6)
		m.set_meta("pecho_en", pe); m.set_meta("pecho_v", va); m.set_meta("tiron", tir); m.set_meta("tiron_v", tv)
	for q in [m] + (m.get_meta("tambien", []) as Array):      # pantalón e hilos sueltos llevan el mismo aire
		q.set_shader_parameter("viento", vi)
		q.set_shader_parameter("ola", ola)
		q.set_shader_parameter("tiron", tir)
	m.set_shader_parameter("brazos", smoothstep(-0.55, 0.45, brazo))
