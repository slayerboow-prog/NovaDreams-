class_name Unilateral
extends RefCounted
## Postura del atleta en los saltos a una pierna (Zancada): apoyo e impulso, vuelo, recepción sobre
## la contraria y equilibrio. La pierna que empuja y la que recibe tienen papeles distintos; el pie
## plantado se queda clavado en su punto del suelo (IK) mientras el cuerpo pasa por encima.
## Signos: cadera +x = muslo delante · rodilla -x = flexión · hombro +x = brazo delante ·
## tronco -x = inclinado adelante · z hacia fuera: izquierda negativa, derecha positiva.

static func _s(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

static func _k(a: Array, x: float) -> float:       # curva por puntos [[t, v], ...]
	for i in range(1, a.size()):
		if x <= a[i][0]:
			return lerpf(a[i - 1][1], a[i][1], _s((x - a[i - 1][0]) / maxf(a[i][0] - a[i - 1][0], 0.001)))
	return a[a.size() - 1][1]

## IMPULSO. Devuelve cuánto baja el cuerpo. El pie llega algo por delante, la rodilla cede, el
## cuerpo pasa por encima y la pierna se estira hasta la punta; la rodilla libre y el brazo
## contrario suben a la vez (son los que dan altura).
static func impulso(r: BodyRig, p: Dictionary) -> float:
	var z: Zancada = r.player.zancada
	var a := clampf(1.0 - r.player.jump_load / maxf(r.player.jump_load_total, 0.01), 0.0, 1.0)
	var e := "r" if z.pierna > 0 else "l"
	var l := "l" if z.pierna > 0 else "r"
	var fe := float(z.pierna)
	var lat := z.tipo in ["lateral", "diagonal"]
	var lw := (1.0 if z.tipo == "lateral" else 0.6) if lat else 0.0
	p["hip_" + e] = Vector3(_k([[0, 0.42], [0.45, 0.2], [1, -0.42]], a), 0, fe * (0.1 + 0.35 * lw * _s(a)))
	p["knee_" + e] = Vector3(_k([[0, -0.4], [0.45, -0.85 - 0.25 * lw], [1, -0.1]], a), 0, 0)
	p["hip_" + l] = Vector3(_k([[0, -0.25], [0.5, 0.5], [1, 1.35 - 0.35 * lw]], a), 0, -fe * (0.06 + 0.45 * lw * _s(a)))
	p["knee_" + l] = Vector3(_k([[0, -1.6], [0.5, -2.1], [1, -1.45]], a), 0, 0)
	p["shoulder_" + e] = Vector3(_k([[0, -0.7], [0.4, -0.2], [1, 1.5]], a), 0, fe * 0.22)
	p["elbow_" + e] = Vector3(1.35, 0, 0)
	p["shoulder_" + l] = Vector3(_k([[0, 0.7], [0.4, 0.2], [1, -0.85]], a), 0, -fe * (0.3 + 0.5 * lw))
	p["elbow_" + l] = Vector3(1.1, 0, 0)
	p.spine = Vector3(_k([[0, -0.3], [0.5, -0.34], [1, -0.08]], a), fe * lerpf(-0.18, 0.2, a), fe * 0.2 * lw * _s(a))
	p.pelvis = Vector3(0, -fe * lerpf(-0.12, 0.14, a), 0)
	p.neck = Vector3(0.18, 0, 0)
	return _k([[0, 0.05], [0.45, 0.15 + 0.07 * lw], [1, -0.02]], a)

## Pie de impulso clavado en el suelo hasta que se despega la punta.
static func apoyo(r: BodyRig) -> Array:
	var z: Zancada = r.player.zancada
	var c := "fr" if z.pierna > 0 else "fl"
	var a := clampf(1.0 - r.player.jump_load / maxf(r.player.jump_load_total, 0.01), 0.0, 1.0)
	if z.apoyo == Vector3.INF:
		var hv := r.player.horizontal_velocity()
		var side := Vector3.UP.cross(r.player.facing).normalized() * -float(z.pierna)
		z.apoyo = r.player.global_position + hv * r.player.jump_load_total * 0.42 + side * 0.07
	return [c, 1.0 - _s((a - 0.8) / 0.2), z.apoyo + Vector3.UP * (BodyRig.SOLE + 0.05 * _s((a - 0.5) / 0.4))]

## VUELO. Corta: rodillas recogidas y compactas. Larga: piernas abiertas en tijera, sostenida, y
## brazos amplios. Lateral: las piernas se abren hacia el lado. Al final la pierna que va a recibir
## busca el suelo y la otra se recoge por detrás.
static func aire(r: BodyRig, p: Dictionary, a: float, baja_fuerte: bool) -> void:
	var z: Zancada = r.player.zancada
	var e := "r" if z.pierna > 0 else "l"
	var l := "l" if z.pierna > 0 else "r"
	var fe := float(z.pierna)
	var am := z.amplitud                            # paso corto → zancada al límite, según la distancia
	var lw := {"lateral": 1.0, "diagonal": 0.55}.get(z.tipo, 0.0) as float
	var ab := lw * sin(PI * clampf(a * 1.05, 0.0, 1.0))
	p["hip_" + e] = Vector3(_k([[0, -0.55], [0.35, lerpf(-0.35, -1.0, am) + 0.7 * lw], [0.75, lerpf(-0.2, -0.85, am) + 0.5 * lw], [1, lerpf(-0.1, -0.5, am) + 0.4 * lw]], a), 0, fe * (0.08 + 0.5 * ab))
	p["knee_" + e] = Vector3(_k([[0, -0.1], [0.35, lerpf(-1.0, -0.35, am) - 0.4 * lw], [0.8, lerpf(-1.3, -0.65, am) - 0.4 * lw], [1, lerpf(-1.4, -1.0, am)]], a), 0, 0)
	p["hip_" + l] = Vector3(_k([[0, lerpf(1.1, 1.5, am) - 0.3 * lw], [0.4, lerpf(1.05, 1.7, am) - 0.45 * lw], [0.8, lerpf(0.75, 1.25, am) - 0.2 * lw], [1, lerpf(0.45, 0.8, am) - 0.1 * lw]], a), 0, -fe * (0.06 + 0.42 * ab))
	p["knee_" + l] = Vector3(_k([[0, -1.5], [0.4, lerpf(-1.25, -0.5, am)], [0.76, lerpf(-0.4, -0.16, am)], [1, -0.26]], a), 0, 0)
	p["shoulder_" + e] = Vector3(_k([[0, 1.5], [0.5, lerpf(1.0, 1.9, am)], [1, 0.45]], a), 0, fe * (0.25 + 0.3 * am + 0.7 * lw))
	p["elbow_" + e] = Vector3(_k([[0, 1.3], [0.5, 0.9 - 0.5 * am], [1, 1.0]], a), 0, 0)
	p["shoulder_" + l] = Vector3(_k([[0, -0.85], [0.5, lerpf(-0.55, -1.2, am)], [1, -0.1]], a), 0, -fe * (0.45 + 0.3 * am + 0.55 * lw))
	p["elbow_" + l] = Vector3(_k([[0, 1.1], [0.5, 0.65], [1, 0.9]], a), 0, 0)
	p.spine = Vector3(_k([[0, -0.08], [0.5, -0.16], [1, -0.3]], a), fe * lerpf(0.2, -0.08, a), fe * 0.16 * lw * (1.0 - a))
	p.pelvis = Vector3(0, -fe * lerpf(0.14, -0.06, a), 0)
	p.neck = Vector3(lerpf(0.08, 0.2, a), -fe * lerpf(0.1, 0.0, a), 0)
	if baja_fuerte:
		# Cae desde bastante más abajo: no se recibe con una; junta las dos piernas
		var w := _s((a - 0.55) / 0.35)
		for s in ["l", "r"]:
			var sg := -1.0 if s == "l" else 1.0
			p["hip_" + s] = (p["hip_" + s] as Vector3).lerp(Vector3(0.42, 0, 0.08 * sg), w)
			p["knee_" + s] = (p["knee_" + s] as Vector3).lerp(Vector3(-0.35, 0, 0), w)

## Sale del gato con UN PIE: una pierna se estira ya buscando el apoyo, la otra se queda recogida detrás y los brazos se abren.
static func busca(r: BodyRig, p: Dictionary) -> void:
	var w := _s(1.0 - (r.player.time_to_ground() - 0.06) / 0.3)
	var l := "l" if r.player.zancada.pierna > 0 else "r"        # la que recibe
	var e := "r" if l == "l" else "l"
	var fe := float(r.player.zancada.pierna)
	var q := {"hip_" + l: Vector3(0.72, 0, -fe * 0.02), "knee_" + l: Vector3(-0.24, 0, 0),
		"hip_" + e: Vector3(-0.45, 0, fe * 0.08), "knee_" + e: Vector3(-1.05, 0, 0),
		"shoulder_" + l: Vector3(-0.35, 0, -fe * 0.8), "elbow_" + l: Vector3(0.5, 0, 0),
		"shoulder_" + e: Vector3(0.55, 0, fe * 0.7), "elbow_" + e: Vector3(0.6, 0, 0),
		"spine": Vector3(-0.3, 0, 0), "neck": Vector3(0.05, 0, 0)}
	r._apply(p, q, w)

## RECEPCIÓN sobre una pierna. `peso` = cuánto manda sobre la carrera. Devuelve {"drop", "peso"}.
## La pierna cede (más cuanto más fuerte), la cadera va atrás, el brazo contrario equilibra y la
## pierna libre pasa por delante para seguir corriendo, o se queda arriba si está quieto.
static func recepcion(r: BodyRig, p: Dictionary) -> float:
	var c: Dictionary = r.player.zancada.cae
	var t: float = c.t
	var fz: float = c.f
	var s := "r" if int(c.p) > 0 else "l"            # la que recibe
	var o := "l" if s == "r" else "r"
	var fs := float(c.p)
	var ced := _k([[0, 0.25], [0.09, 1.0], [0.34, 0.25], [0.6, 0.12]], t) * lerpf(0.75, 1.3, fz)
	var q := {}
	if c.quieto:
		# Equilibrio: correcciones pequeñas que se apagan; la pierna libre se balancea y baja al final
		var fin := _s((t - 0.85) / 0.35)
		var viv := (1.0 - fin) * exp(-1.6 * t)
		var os := sin(t * 11.0) * viv
		q["hip_" + s] = Vector3(0.35 + 0.55 * ced + lerpf(0.05, 0.34, r.player.zancada.amplitud) * exp(-12.0 * t), 0, fs * (0.02 + 0.06 * os))
		q["knee_" + s] = Vector3(-0.5 - 0.95 * ced, 0, 0)
		q["hip_" + o] = Vector3(_k([[0, -0.3], [0.1, 0.1], [0.26, 1.2], [0.8, 1.05]], t) + 0.18 * os, 0, -fs * (0.14 + 0.12 * os))
		q["knee_" + o] = Vector3(_k([[0, -1.3], [0.09, -2.0], [0.2, -2.15], [0.5, -1.75]], t) + 0.15 * os, 0, 0)
		q["shoulder_" + s] = Vector3(0.45 - 0.5 * os, 0, fs * (1.05 + 0.35 * os))
		q["shoulder_" + o] = Vector3(0.45 + 0.5 * os, 0, -fs * (1.15 - 0.35 * os))
		q["elbow_" + s] = Vector3(0.4, 0, 0)
		q["elbow_" + o] = Vector3(0.35, 0, 0)
		q.spine = Vector3(-0.22 - 0.28 * ced, 0.1 * os, fs * (0.06 + 0.16 * os))
		q.neck = Vector3(0.18 + 0.15 * ced, 0, -fs * 0.1 * os)
		r._apply(p, q, 1.0 - fin)
		return (0.05 + 0.2 * ced) * (1.0 - fin)
	if c.has("paso"):      # pisa la de cerca del muro y la otra ya va estirada delante, a por la segunda pisada
		var wp := 1.0 - _s((t - 0.10) / 0.13)
		r._apply(p, {"hip_" + s: Vector3(_k([[0, 0.12], [0.1, -0.2], [0.2, -0.55]], t), 0, fs * 0.02), "knee_" + s: Vector3(-0.3 - 0.35 * ced, 0, 0),
			"hip_" + o: Vector3(_k([[0, 1.15], [0.09, 0.72], [0.2, 0.3]], t), 0, -fs * 0.02), "knee_" + o: Vector3(_k([[0, -0.06], [0.10, -0.14], [0.19, -0.42]], t), 0, 0),
			"ankle_" + o: Vector3(_k([[0, 0.42], [0.10, 0.38], [0.17, 0.0]], t), 0, 0)}, wp)      # talón, planta y punta
		return 0.05 * ced * wp
	var w := 1.0 - _s((t - 0.13) / 0.24)
	q["hip_" + s] = Vector3(_k([[0, 0.42], [0.2, 0.1], [0.4, -0.35]], t) + 0.25 * ced, 0, fs * 0.04)
	q["knee_" + s] = Vector3(-0.3 - 0.75 * ced, 0, 0)
	q["hip_" + o] = Vector3(_k([[0, 0.2], [0.2, 0.75], [0.4, 1.1]], t), 0, -fs * 0.05)
	q["knee_" + o] = Vector3(-1.5, 0, 0)
	q["shoulder_" + s] = Vector3(_k([[0, 0.35], [0.3, 0.9]], t), 0, fs * 0.4)
	q["shoulder_" + o] = Vector3(_k([[0, 0.25], [0.3, -0.7]], t), 0, -fs * 0.5)
	q["elbow_" + s] = Vector3(1.0, 0, 0)
	q["elbow_" + o] = Vector3(0.9, 0, 0)
	q.spine = Vector3(-0.22 - 0.2 * ced, 0, 0)
	q.neck = Vector3(0.2, 0, 0)
	r._apply(p, q, w)
	return (0.03 + 0.13 * ced) * w
