class_name Recepciones
extends RefCounted
## RECEPCIONES a dos pies. Tres datos independientes deciden la postura:
##   desnivel  (sube / mismo nivel / baja)  -> qué piernas trae y cómo las coloca
##   impacto   (velocidad vertical)         -> cuánto se hunde y cuánto tarda en levantarse
##   marcha    (velocidad horizontal)       -> pies juntos y quieto, o un pie delante y sigue corriendo

static func _s(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## 0 = roce, 1 = caída al límite de lo que se absorbe de pie.
static func fuerza(impacto: float) -> float:
	return clampf((impacto - 2.2) / 6.6, 0.0, 1.0)

## Hundimiento en el tiempo: baja deprisa, aguanta y sube más despacio (más cuanto más fuerte).
static func curva(t: float, k: float, corre: float, aguanta := 0.0) -> float:
	var baja := lerpf(0.075, 0.13, k)
	var fondo := lerpf(0.02, 0.13, k) * (1.0 - 0.75 * corre)
	if aguanta > 0.0:
		fondo = maxf(aguanta - baja, fondo)
	var sube := lerpf(0.24, 0.62, k) * (1.0 - 0.5 * corre)
	if t < baja:
		return _s(0.25 + 0.75 * t / baja)          # al tocar ya venía cediendo
	if t < baja + fondo:
		return 1.0
	return 1.0 - _s((t - baja - fondo) / sube)

static func total(k: float, corre: float) -> float:
	return lerpf(0.075, 0.13, k) + lerpf(0.02, 0.13, k) * (1.0 - 0.75 * corre) + lerpf(0.24, 0.62, k) * (1.0 - 0.5 * corre)

## Aplica la recepción sobre `p`. Devuelve [descenso de cadera, apoyos {hl, hr, fl, fr}, inclinación del cuerpo].
static func pose(r: BodyRig, p: Dictionary, l: Dictionary, t: float, calidad: String) -> Array:
	var k := fuerza(float(l.get("impact", 3.0)))
	var tras_truco := not (l.get("trick", {}) as Dictionary).is_empty()
	if tras_truco:
		k = maxf(k, 0.42)                             # tras un mortal las piernas absorben de verdad
	var vh: float = r.player.speed()
	var corre := _s((vh - 1.6) / 2.6)
	if l.has("frena"):
		k = maxf(k, 0.78)
		corre *= 0.35
	var posa := float(l.get("posa", 0.0))              # kong back: un segundo abajo con las dos manos en el suelo
	if posa > 0.0:
		k = maxf(k, 0.85)
		corre *= _s((t - posa - 0.12) / 0.25)
	var e := curva(t, k, corre, posa)
	if e <= 0.001:
		return [0.0, {}, 0.0]
	var niv := float(l.get("drop", 0.0))
	var sube := _s((-niv - 0.2) / 0.5)
	var cae := _s((niv - 0.6) / 1.2)
	# profundidad: subiendo, las piernas ya llegan recogidas aunque el golpe sea pequeño
	var h := lerpf(lerpf(0.3, 1.0, k), maxf(0.5, k), sube) * (1.0 - 0.45 * corre)
	if posa > 0.0:
		h = 0.66                                        # en cuclillas, con los pies planos: la cadera no llega al suelo
	var fe := float(r.pie_de_apoyo())                 # pie que llega delante
	var asim := lerpf(0.1, 0.32, corre)
	var q := {}
	for s in ["l", "r"]:
		var sg := -1.0 if s == "l" else 1.0
		var del := sg * fe                            # +1 el pie de delante
		q["hip_" + s] = Vector3((1.42 + 0.35 * sube) * h + asim * del * (0.5 + h), 0, sg * (0.07 + 0.1 * h * (1.0 - corre)))
		q["knee_" + s] = Vector3(-(2.2 + 0.15 * sube) * h - 0.12 - 0.12 * asim * del, 0, 0)
	q.spine = Vector3(-(0.72 + 0.22 * sube) * h - 0.1, 0, 0)
	q.neck = Vector3(0.18 + 0.45 * h, 0, 0)
	# brazos: subiendo, delante para no irse atrás; bajando, abiertos y acompañan el hundimiento
	var br := lerpf(0.55, 1.15, h) + 0.25 * sube
	var ab := lerpf(0.4, 0.95, cae) * (1.0 - 0.4 * sube)
	if calidad == "perfect":
		ab *= 0.6
	for s in ["l", "r"]:
		var sg2 := -1.0 if s == "l" else 1.0
		q["shoulder_" + s] = Vector3(br - 0.35 * corre * sg2 * fe, 0, sg2 * ab)
		q["elbow_" + s] = Vector3(0.35 + 0.5 * (1.0 - cae), 0, 0)
	# manos: una si el golpe es serio; las dos si está al límite
	var con := {}
	if corre < 0.5 and (not tras_truco or posa > 0.0):
		var una := _s((k - 0.5) / 0.12)
		var dos := _s((k - 0.64) / 0.12)
		var toca := _s((e - 0.72) / 0.2)
		var m1 := "hr" if fe < 0.0 else "hl"          # la contraria al pie de delante
		var m2 := "hl" if m1 == "hr" else "hr"
		if una * toca > 0.02:
			con[m1] = una * toca
			q["shoulder_" + m1.substr(1)] = Vector3(1.0, 0, (0.15 if m1 == "hr" else -0.15))
			q["elbow_" + m1.substr(1)] = Vector3(0.2, 0, 0)
			q.spine = (q.spine as Vector3) - Vector3(0.3 * una, 0, 0)
		if dos * toca > 0.02:
			con[m2] = dos * toca
			q["shoulder_" + m2.substr(1)] = Vector3(1.0, 0, (0.15 if m2 == "hr" else -0.15))
			q["elbow_" + m2.substr(1)] = Vector3(0.2, 0, 0)
		# a cuatro apoyos: el tronco se inclina más para que las dos manos lleguen de verdad
		q.spine = (q.spine as Vector3) - Vector3(0.24 * dos, 0, 0)
		if posa > 0.0: q.spine = (q.spine as Vector3) - Vector3(0.42, 0, 0)      # y el pecho baja entre las rodillas hasta apoyar las palmas
		else: h += 0.1 * dos
	r._apply(p, q, e * lerpf(1.0, 0.8, corre))
	# parado, los pies se quedan donde han caído; corriendo manda la zancada
	if corre < 0.05:
		con.fl = 1.0
		con.fr = 1.0
	# el tronco baja doblando la cadera, con la espalda larga
	return [(0.05 + 0.62 * h) * e, con, SaltoPrecision.bisagra(p, e)]

## Antes de tocar. Subiendo recoge las rodillas para pasar el borde; bajando estira las piernas hacia
## el suelo y abre los brazos. `sube`/`baja` 0..1, `w` peso.
static func prepara(r: BodyRig, p: Dictionary, sube: float, baja: float, w: float) -> void:
	if sube > 0.0:
		r._apply(p, {"spine": Vector3(-0.38, 0, 0), "neck": Vector3(0.32, 0, 0),
			"hip_l": Vector3(1.3, 0, -0.08), "hip_r": Vector3(1.15, 0, 0.08), "knee_l": Vector3(-1.55, 0, 0), "knee_r": Vector3(-1.5, 0, 0),
			"shoulder_l": Vector3(1.15, 0, -0.4), "shoulder_r": Vector3(1.05, 0, 0.4), "elbow_l": Vector3(0.55, 0, 0), "elbow_r": Vector3(0.55, 0, 0)}, sube * w)
	if baja > 0.0:
		# las piernas llegan recogidas y se van estirando hacia el suelo hasta el último momento; los brazos, abiertos, bajan con el cuerpo
		var e := _s((0.30 - r.player.time_to_ground()) / 0.22)
		r._apply(p, {"spine": Vector3(-0.24, 0, 0), "neck": Vector3(-0.1, 0, 0),
			"hip_l": Vector3(lerpf(1.0, 0.58, e), 0, -0.1), "hip_r": Vector3(lerpf(0.62, 0.36, e), 0, 0.1),
			"knee_l": Vector3(lerpf(-1.15, -0.58, e), 0, 0), "knee_r": Vector3(lerpf(-0.95, -0.42, e), 0, 0),
			"shoulder_l": Vector3(lerpf(1.35, 0.6, e), 0, lerpf(-1.05, -0.8, e)), "shoulder_r": Vector3(lerpf(1.15, 0.45, e), 0, lerpf(1.1, 0.8, e)),
			"elbow_l": Vector3(lerpf(0.65, 0.4, e), 0, 0), "elbow_r": Vector3(lerpf(0.75, 0.45, e), 0, 0)}, baja * w)
