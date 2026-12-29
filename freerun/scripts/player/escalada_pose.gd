class_name EscaladaPose
## Postura de la escalada rápida: cadera en su camino, tronco inclinado y cada mano y pie en su apoyo (IK), sin saltos entre movimientos.

const SUELTA := 0.22                   # s: lo que tarda en olvidarse la postura con la que se llegaba

static func base(target: Dictionary, r: BodyRig) -> void:
	var z: Escalada = r.player.escalada
	var c := z.cadera(z.fase())
	var inc: float = c[1]
	target.spine.x = -0.10 - 0.22 * inc             # se redondea un poco sobre el borde
	target.neck.x = 0.28 + 0.30 * inc               # la mirada va al agarre siguiente
	for sd in ["l", "r"]:
		var s := 1.0 if sd == "r" else -1.0
		target["shoulder_" + sd] = Vector3(1.6, 0, s * 0.2)
		target["elbow_" + sd] = Vector3(1.0, 0, 0)
		target["hip_" + sd] = Vector3(0.7, 0, s * 0.1)
		target["knee_" + sd] = Vector3(-1.0, 0, 0)

static func apoya(r: BodyRig) -> void:
	var z: Escalada = r.player.escalada
	var s := z.fase()
	var c := z.cadera(s)
	var pel: Node3D = r.joints.pelvis
	if z.ini.is_empty() or int(z.ini.get("n", -1)) != z.ultima:
		z.ini = {"n": z.ultima, "cad": pel.global_position - (c[0] as Vector3) if not r.esc_ult.has("hl") else (r.esc_ult.cad as Vector3) - (c[0] as Vector3), "inc": r.esc_ult.get("inc", 0.0)}
		for k in ["hl", "hr", "fl", "fr"]:
			z.ini[k] = r.esc_ult[k] if r.esc_ult.has(k) else r.limb_end(k)
			# Lo que ya estaba agarrado sigue agarrado (y mirando a su cara de la pared) hasta que le toca moverse
			if z.m.tipo in ["trepa", "lado"] and r.esc_ult.has("c" + k):
				z.ini["c" + k] = r.esc_ult["c" + k]
				z.ini["n" + k] = r.esc_ult["n" + k]
	var olvido := 1.0 - smoothstep(0.0, SUELTA, z.t) if not z.m.has("fijo") else 0.0
	# Si el cuerpo rozaba algo se aparta poco a poco, y las manos y los pies no se mueven de su apoyo
	r.esc_aparta += (r.esc_roza * 0.35).limit_length(0.02)
	if r.esc_roza.length() < 0.002: r.esc_aparta *= 0.95
	r.esc_aparta = r.esc_aparta.limit_length(0.3)
	r.esc_roza = Vector3.ZERO
	var cad: Vector3 = (c[0] as Vector3) + (z.ini.cad as Vector3) * olvido + r.esc_aparta
	var inc: float = lerpf(c[1], z.ini.inc, olvido)
	var frente := r.player.facing
	var der := frente.cross(Vector3.UP).normalized()
	# Tronco: gira por la cadera hacia delante (hacia la pared) y la cadera va a su sitio
	r.pivot.global_position += cad - pel.global_position
	var p0 := pel.global_position
	var ladea: float = float(z.m.get("ladea", 0.0)) * sin(PI * clampf(s * 1.1 - 0.05, 0.0, 1.0)) if not z.m.has("fijo") else 0.0
	r.pivot.global_transform = Transform3D(Basis(frente, ladea + z.vuelta(s)) * Basis(der, -inc), p0) * Transform3D(Basis(), -p0) * r.pivot.global_transform
	r.esc_ult = {"cad": cad, "inc": inc, "rueda": Basis(frente, z.vuelta(s))}
	var n: Vector3 = z.agarre.get("n", -frente)
	r.esc_ult.puno = 0.0
	for k: String in ["hl", "hr", "fl", "fr"]:
		var q := _punto(z, k, s, cad)
		r.esc_ult[k] = q[0]
		var nk: Vector3 = (z.m.get("pn", {}) as Dictionary).get(k, n)
		if z.ini.has("n" + k) and not (z.m.ex.get(k, []) as Array).is_empty() and not z.m.has("fijo"):
			var e0: Array = z.m.ex[k][0]
			var n0: Vector3 = z.ini["n" + k]
			if n0.dot(nk) > -0.98: nk = n0.slerp(nk, smoothstep(float(e0[0]), maxf(float(e0[1]), float(e0[0]) + 0.001), s))
		if float(q[2]) > 0.9:
			r.esc_ult["c" + k] = q[1]
			r.esc_ult["n" + k] = nk
		_miembro(r, k, q, nk, frente, der, cad)

## Dónde está un miembro: [punto, cómo apoya, cuánto apoya 0-1]
static func _punto(z: Escalada, k: String, s: float, cad: Vector3) -> Array:
	var l: Array = z.m.ex.get(k, [])
	var ant: Vector3 = z.ini[k]
	var como: String = z.ini.get("c" + k, "")
	if z.m.has("fijo"):
		s = 1.0
	for i in l.size():
		var e: Array = l[i]
		var d: Vector3 = e[2][-1] if e[3] == "paso" else e[2]
		if e[3] == "aire":
			d += cad
		elif e[3] == "cuerpo":                       # derecha, arriba y delante del cuerpo: gira con él
			d = cad + z.p.facing.cross(Vector3.UP).normalized() * d.x + Vector3.UP * d.y + z.p.facing * d.z
		elif e[3] == "rueda":                        # lo mismo, dando la vuelta con el cuerpo
			d = cad + Basis(z.p.facing, z.vuelta(s)) * (z.p.facing.cross(Vector3.UP).normalized() * d.x + Vector3.UP * d.y + z.p.facing * d.z)
		elif e[3] == "tronco":                       # atado al tronco: además se inclina con él (piernas estiradas detrás al doblarse)
			var de := z.p.facing.cross(Vector3.UP).normalized()
			d = cad + Basis(z.p.facing, z.vuelta(s)) * Basis(de, -float(z.cadera(s)[1])) * (de * d.x + Vector3.UP * d.y + z.p.facing * d.z)
		if s < float(e[0]):
			return [ant, como, 1.0 if not como in ["", "aire", "cuerpo", "rueda", "tronco", "paso"] else 0.0]
		if s < float(e[1]):
			var u := smoothstep(0.0, 1.0, (s - float(e[0])) / maxf(float(e[1]) - float(e[0]), 0.001))
			if e[3] == "paso":                          # curva que pasa por varios puntos sin pararse en ninguno
				var pts: Array = [ant] + (e[2] as Array)
				var x := u * (pts.size() - 1)
				var j := mini(int(x), pts.size() - 2)
				return [(pts[j] as Vector3).cubic_interpolate(pts[j + 1], pts[maxi(j - 1, 0)], pts[mini(j + 2, pts.size() - 1)], x - j), "paso", 0.0]
			var arco := minf(ant.distance_to(d) * 0.18, 0.12) * sin(PI * u)
			var n: Vector3 = z.agarre.get("n", Vector3.ZERO)
			if z.m.has("fuera"):                          # doblando una esquina: rodea la arista por fuera
				ant += (z.m.fuera as Vector3) * minf(ant.distance_to(d) * 0.42, 0.34) * sin(PI * u)
			var nuevo := smoothstep(0.55, 1.0, u)
			if k.begins_with("f") and z.p.trepar.activa():      # el pie se separa de la piedra antes de subir: la puntera no la roza
				arco = clampf(ant.distance_to(d) * 0.30, 0.05, 0.17) * pow(sin(PI * u), 0.7)
				return [ant.lerp(d, u) + (n + Vector3.UP * 0.35) * arco, e[3] if u > 0.5 or como == "" else como, nuevo]
			return [ant.lerp(d, u) + (n + Vector3.UP * (0.5 if k.begins_with("h") else 0.9)) * arco, e[3] if u > 0.5 or como == "" or e[3] == "palma" else como, 0.0 if e[3] in ["aire", "cuerpo", "rueda", "tronco"] else nuevo]
		ant = d
		como = e[3]
	return [ant, como, 1.0 if not como in ["", "aire", "cuerpo", "rueda", "tronco", "paso"] else 0.0]

static func _miembro(r: BodyRig, k: String, q: Array, n: Vector3, frente: Vector3, der: Vector3, cad: Vector3) -> void:
	var sd := k.substr(1, 1)
	var fu := der if sd == "r" else -der
	var pt: Vector3 = q[0]
	var como: String = q[1]
	var w: float = q[2]
	var up: Vector3 = (r.esc_ult.rueda as Basis) * Vector3.UP       # en el giro contra el muro el cuerpo va boca abajo
	fu = (r.esc_ult.rueda as Basis) * fu
	if k.begins_with("h"):
		var hom := (r.joints["shoulder_" + sd] as Node3D).global_position
		var alto := clampf((pt.y - hom.y) / 0.35, -1.0, 1.0)      # mano por encima: codo abajo · por debajo (empujando): codo atrás y arriba
		var polo := (-up * (0.35 + 0.4 * alto) + fu * 0.5 - frente * (0.45 - 0.2 * alto)).normalized()
		if r.player.trepar.activa(): polo = (-up * 0.7 + fu * 0.55 - frente * 0.62).normalized()      # el codo no se arrima a la piedra
		r._ik(r.joints["shoulder_" + sd], r.joints["elbow_" + sd], pt, BodyRig.ARM_L1, BodyRig.ARM_L2, polo, 1.0, 1.0)
		r.contact_w[k] = w
		r.plants[k] = pt
		if r.human:
			_mano_malla(r, sd, pt, como, w, n, fu, polo, clampf((hom.y - pt.y) / 0.25, 0.0, 1.0))
	else:
		var cade := (r.joints["hip_" + sd] as Node3D).global_position
		var baja := smoothstep(0.30, 0.80, cade.y - pt.y)      # recogida: rodilla arriba y afuera · estirada: rodilla al frente
		var polo := (up * lerpf(0.75, 0.2, baja) + fu * lerpf(0.75 if r.player.trepar.activa() else 0.38, 0.22, baja) + frente * lerpf(0.45, 1.0, baja)).normalized()
		if r.player.escalada.m.tipo in SUELTOS:
			var h := _humana(r, sd, cade, pt, w)
			pt = h[0]
			polo = h[1]
			r.esc_ult[k] = pt
		r._ik(r.joints["hip_" + sd], r.joints["knee_" + sd], pt, BodyRig.LEG_L1, BodyRig.LEG_L2, polo, -1.0, 1.0)
		r.contact_w[k] = w
		r.plants[k] = pt
		if r.human:
			_pie_malla(r, sd, pt, como, w, n, polo)

## Movimientos en los que el cuerpo se dobla, gira o se tumba: la pierna va con la pelvis, no con el mundo.
const SUELTOS := ["verja", "sobre", "giro", "planta", "cruza"]
const FLEX := Vector2(-0.52, 2.10)     # cadera hacia atrás y hacia delante (rad)
const ABRE := Vector2(-0.26, 0.85)     # hacia dentro y hacia fuera

## Pie dentro de lo que da una cadera y rodilla mirando adonde mira el muslo: [pie, polo de la rodilla]. Apoyado no se mueve.
static func _humana(r: BodyRig, sd: String, cade: Vector3, pt: Vector3, w: float) -> Array:
	var b := (r.joints.pelvis as Node3D).global_basis.orthonormalized()
	var ar := b.y
	var fr := -b.z
	var de := b.x if sd == "r" else -b.x
	var v := pt - cade
	var l := v.length()
	if l < 0.05:
		return [pt, fr]
	var fl := atan2(v.dot(fr), -v.dot(ar))
	var ab := asin(clampf(v.dot(de) / l, -1.0, 1.0))
	if fl < -2.4: fl = FLEX.y                        # arriba del todo se llega por delante
	var f2 := clampf(fl, FLEX.x, FLEX.y)
	var a2 := clampf(ab, ABRE.x, ABRE.y)
	var u := de * sin(a2) + (fr * sin(f2) - ar * cos(f2)) * cos(a2)
	var p := pt.lerp(cade + u * l, 1.0 - smoothstep(0.4, 0.9, w))
	var dir := (p - cade).normalized()
	var q := Quaternion(-ar, dir) if (-ar).dot(dir) > -0.98 else Quaternion.IDENTITY
	return [p, (q * fr + de * 0.22).normalized()]

## Pie de la malla: rodilla y apoyo cambian siempre poco a poco; apoyado manda la media planta y el tobillo solo dobla lo que dobla.
static func _pie_malla(r: BodyRig, sd: String, pt: Vector3, como: String, w: float, n: Vector3, polo: Vector3) -> void:
	var up := Vector3.UP
	var pared := ObstacleSensor.flat(-n).normalized()
	var mira := pared - up * 0.55
	var bola := pt
	match como:
		"puntera":                                   # la media planta y los dedos contra la pared, el talón fuera
			mira = pared + up * 0.15
			bola = pt - n * 0.075 - up * 0.04
		"planta":
			bola = pt + pared * 0.125 - up * 0.035
	var m: Dictionary = r.esc_pies.get(sd, {})
	if m.is_empty():
		var sk: Skeleton3D = r.human.skeleton
		var hu := func(b: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b + sd))).origin
		var q: Vector3 = hu.call("calf_") - (hu.call("thigh_") + hu.call("foot_")) * 0.5
		var de_frente := q.normalized().dot(-(r.joints.pelvis as Node3D).global_basis.orthonormalized().z) > 0.15      # una rodilla nunca apunta hacia atrás: casi recta, la medida engaña
		m = {"sep": hu.call("foot_") - pt, "polo": q.normalized() if q.length() > 0.04 and de_frente else polo, "w": 0.0, "mira": mira.normalized(), "bola": Vector3.ZERO}
		r.esc_pies[sd] = m
	var dt := r.get_process_delta_time()
	m.sep = (m.sep as Vector3) * exp(-14.0 * dt)
	var libre: bool = r.player.escalada.m.tipo in SUELTOS
	if libre:                                        # el cuerpo gira: la rodilla gira con la pelvis, no se queda mirando atrás
		var bp := (r.joints.pelvis as Node3D).global_basis.orthonormalized()
		if m.has("pel"): m.polo = (bp * (m.pel as Basis).inverse() * (m.polo as Vector3)).normalized()
		m.pel = bp
	m.polo = _gira(m.polo, polo, dt * (14.0 if libre else 7.0))
	m.w = lerpf(m.w, w, 1.0 - exp(-20.0 * dt))
	if como in ["puntera", "planta"]:
		var k := 1.0 if m.w < 0.05 else 1.0 - exp(-14.0 * dt)
		m.mira = (m.mira as Vector3).slerp(mira.normalized(), k)
		m.bola = (m.bola as Vector3).lerp(bola - pt, k)
	r.human.pies_fin[sd] = {"tob": pt + m.sep, "bola": pt + m.bola, "w": m.w, "polo": m.polo, "mira": m.mira, "suelto": -0.05 if como == "paso" else 0.3}

## Gira un vector unidad hacia otro, suave y con velocidad máxima (rad por fotograma).
static func _gira(a: Vector3, b: Vector3, tope: float) -> Vector3:
	var ang := a.angle_to(b)
	if ang < 0.001:
		return b
	var eje := a.cross(b)
	eje = eje.normalized() if eje.length() > 0.001 else a.cross(Vector3.UP + Vector3.RIGHT * 0.1).normalized()
	return a.rotated(eje, minf(ang * 0.22, tope)).normalized()

## Mano de la malla: muñeca, codo, dedos y palma cambian siempre poco a poco; cuando está apoyada no se mueve del agarre.
static func _mano_malla(r: BodyRig, sd: String, pt: Vector3, como: String, w: float, n: Vector3, fu: Vector3, polo: Vector3, empuja: float) -> void:
	var up := Vector3.UP
	var sep := Vector3.ZERO                          # de la palma a la muñeca
	var dedos := Vector3.ZERO
	var palma := Vector3.ZERO
	if como == "agarra":
		var g: Dictionary = r.player.escalada.agarre
		var redondo: bool = float(g.get("fino", 0.0)) > 0.0 or float(g.get("hondo", 1.0)) < 0.14
		r.esc_ult.puno = maxf(r.esc_ult.puno, w * (1.0 if redondo else 1.0 - empuja))      # barra o tubería: puño cerrado; repisa: al empujar, palma
		if redondo: empuja *= 0.35
		sep = up * lerpf(-0.03, 0.03, empuja) + n * lerpf(0.06, 0.01, empuja)
		dedos = (-n - up * lerpf(0.45, 0.05, empuja)).normalized()
		palma = (-up - n * lerpf(0.6, 0.0, empuja)).normalized()
		if not redondo:                             # canto de piedra: la mano cuelga por delante, nudillos fuera y los dedos encima
			var trepa: bool = r.player.trepar.activa()
			if trepa: empuja = 0.0
			var c := 1.0 - smoothstep(0.35, 0.85, empuja)
			var canto := 0.027 if trepa else 0.040          # del punto de agarre a la arista
			var alto := 0.012 if trepa else 0.033
			sep = sep.lerp(n * (canto + 0.040) - up * (alto + 0.108), c)
			dedos = dedos.slerp((up - n * 0.10).normalized(), c)
			palma = palma.slerp((-n - up * 0.10).normalized(), c)
			r.human.dedos_canto[sd] = [n, c]
			if c > 0.5: r.esc_ult.puno = 0.0
	var wo := w                                      # cuánto manda la orientación (la mano ya va girada por el aire)
	if como == "agarra" and r.human.dedos_canto.has(sd): wo = maxf(w, float(r.human.dedos_canto[sd][1]))
	if como == "palma":
		sep = n * 0.04 - up * 0.06
		dedos = (up + fu * 0.12).normalized()
		palma = -n
	var m: Dictionary = r.esc_manos.get(sd, {})
	if m.is_empty():
		var sk: Skeleton3D = r.human.skeleton
		var hw: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + sd))).origin
		m = {"sep": hw - pt, "polo": polo, "dedos": dedos if dedos != Vector3.ZERO else -n, "palma": palma if palma != Vector3.ZERO else -up, "w": 0.0}
		r.esc_manos[sd] = m
	var dt := r.get_process_delta_time()
	var k := 1.0 - exp(-13.0 * dt)
	m.sep = (m.sep as Vector3).lerp(sep, k)
	m.polo = (m.polo as Vector3).slerp(polo, k).normalized() if (m.polo as Vector3).dot(polo) > -0.98 else polo
	if dedos != Vector3.ZERO:
		if como == "palma": k = 1.0 - exp(-22.0 * dt)
		m.dedos = _gira(m.dedos, dedos, dt * 13.0)
		m.palma = _gira(m.palma, palma, dt * 13.0)
	if como == "palma":                              # llega al muro ya con la palma girada: los dedos nunca apuntan hacia dentro
		w = 1.0
		wo = 1.0
	m.w = move_toward(float(m.w), wo if dedos != Vector3.ZERO else 0.0, dt * 7.0)
	# Nunca pegada al hombro: de paso, la mano rodea por delante y por fuera
	var hom := (r.joints["shoulder_" + sd] as Node3D).global_position
	var ir: Vector3 = pt + m.sep
	var corto := maxf(0.27 - ir.distance_to(hom), 0.0) * (1.0 - smoothstep(0.2, 0.9, w))
	ir += (n * 0.15 + fu * 0.95 - up * 0.3 if r.player.trepar.activa() else r.player.facing * 0.8 + fu * 0.6 - up * 0.25) * corto * 1.3
	# Suelta en el aire, el brazo gira en el hombro a velocidad humana: si la mano pasa rozándolo, el codo no da un latigazo
	var br := ir - hom
	if m.has("br") and br.length() > 0.01:
		var ba: Vector3 = m.br
		var an := ba.angle_to(br)
		var tope := lerpf(19.0 * dt, PI, smoothstep(0.35, 0.95, w))
		if an > tope:
			var ej := ba.cross(br)
			ej = ej.normalized() if ej.length() > 0.0001 else up
			br = ba.normalized().rotated(ej, tope) * br.length()
			ir = hom + br
	var eb := br.normalized()
	var pl: Vector3 = (m.polo as Vector3).slide(eb)
	var cod: Vector3 = pl.normalized() if pl.length() > 0.05 else Vector3.ZERO
	if m.has("cod") and br.length() > 0.01:
		var q: Vector3 = Basis(Quaternion((m.br as Vector3).normalized(), eb)) * (m.cod as Vector3)      # el codo de antes, llevado por el brazo
		q = q.slide(eb).normalized()
		if cod == Vector3.ZERO: cod = q
		var tw := q.signed_angle_to(cod, eb)
		var tt := lerpf(12.0 * dt, PI, smoothstep(0.35, 0.95, w))
		if absf(tw) > tt: cod = q.rotated(eb, clampf(tw, -tt, tt))
	if cod != Vector3.ZERO: m.cod = cod
	m.br = br
	var meta := [ir, m.get("cod", m.polo), m.dedos, m.palma, m.w]
	r.human.hand_goals[sd] = meta
	r.human.manos_fin[sd] = meta
