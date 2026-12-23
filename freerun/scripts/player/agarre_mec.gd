class_name AgarreMec
extends RefCounted
## Usar un mecanismo con las dos manos: palanca, cadena, rueda, cofre y portón; y empujar algo pesado. Aquí está el movimiento del cuerpo; Mecanismos lleva al
## atleta a su sitio, mueve la pieza y dice en cada fotograma dónde está el agarre. Los pies dan un paso para plantarse y
## no se mueven más; la cadera carga el peso y las manos van cerradas alrededor de la pieza de verdad, nunca al aire.

## [plantarse y agarrar, hacer fuerza, soltar] en segundos
const TIEMPOS := {"palanca": [0.55, 1.45, 0.6], "cadena": [0.45, 0.9, 0.45], "rueda": [0.45, 3.4, 0.45], "cofre": [0.6, 1.5, 0.6], "porton": [0.9, 2.3, 0.7]}
## Dónde se pone, desde el eje de la pieza, y dónde planta los pies: [izquierdo, derecho] = [delante, a su lado]
const SITIO := {"palanca": 1.2, "cadena": 0.44, "rueda": 0.5, "cofre": 0.92, "porton": 0.62}
const PIES := {"cofre": [[0.1, 0.17], [-0.24, 0.2]], "porton": [[0.04, 0.19], [-0.08, 0.2]], "palanca": [[0.26, 0.15], [-0.4, 0.19]], "cadena": [[0.1, 0.14], [-0.16, 0.15]], "rueda": [[0.1, 0.17], [-0.2, 0.18]]}
## Cuerpo durante la fuerza (0..1): cadera hacia delante (m), cuánto baja (m), tronco hacia delante (rad), espalda (rad)
const CUERPO := {
	# palanca: se cuelga de ella con los brazos largos, la arrastra con las piernas y remata echándose encima
	"palanca": [[[0, 0.1], [0.2, 0.0], [0.55, -0.16], [0.8, -0.28], [1, -0.28]], [[0, 0.17], [0.2, 0.15], [0.55, 0.17], [0.8, 0.2], [1, 0.22]],
		[[0, 0.3], [0.2, 0.06], [0.55, 0.06], [0.8, 0.28], [1, 0.5]], [[0, -0.1], [0.2, 0.06], [0.55, -0.1], [1, -0.22]]],
	# cofre: en cuclillas mete los dedos bajo la tapa, la despega con las piernas y la vuelca con las palmas
	"cofre": [[[0, -0.14], [0.3, -0.12], [0.6, 0.0], [1, 0.14]], [[0, 0.4], [0.25, 0.42], [0.6, 0.2], [1, 0.1]],
		[[0, 0.5], [0.25, 0.42], [0.6, 0.36], [1, 0.56]], [[0, -0.28], [0.3, -0.16], [1, -0.2]]],
	# portón: peso muerto desde el suelo, se mete debajo a la altura del pecho y lo sube estirando brazos y piernas
	"porton": [[[0, -0.2], [0.15, -0.19], [0.45, 0.03], [0.6, 0.08], [1, 0.18]], [[0, 0.42], [0.15, 0.41], [0.45, 0.1], [0.6, 0.18], [0.85, 0.06], [1, 0.04]],
		[[0, 0.8], [0.15, 0.72], [0.45, 0.14], [0.6, 0.06], [1, 0.0]], [[0, -0.16], [0.3, -0.04], [0.6, 0.1], [1, 0.12]]],
	"cadena": [[[0, 0.0], [0.3, -0.05], [1, -0.1]], [[0, 0.0], [0.3, 0.1], [0.75, 0.26], [1, 0.16]],
		[[0, -0.03], [0.4, 0.06], [1, 0.1]], [[0, 0.05], [0.5, -0.12], [1, -0.1]]],
	"rueda": [[[0, 0.0], [1, 0.0]], [[0, 0.13], [1, 0.13]], [[0, 0.12], [1, 0.12]], [[0, -0.06], [1, -0.06]]]}

static func dura(estilo: String) -> float:
	var t: Array = TIEMPOS[estilo]
	return float(t[0]) + float(t[1]) + float(t[2])

## Avance de la fuerza 0..1 en el instante t.
static func fuerza(estilo: String, t: float) -> float:
	var d: Array = TIEMPOS[estilo]
	return clampf((t - float(d[0])) / float(d[1]), 0.0, 1.0)

## Cuánto se ha movido la pieza: al principio no cede, luego arranca y va cada vez más deprisa hasta el tope.
static func pieza(estilo: String, s: float) -> float:
	if estilo == "palanca":
		return 0.035 * smoothstep(0.0, 0.12, s) + 0.965 * pow(clampf((s - 0.18) / 0.82, 0.0, 1.0), 1.6)
	if estilo == "cofre":
		return 0.05 * smoothstep(0.08, 0.25, s) + 0.95 * smoothstep(0.22, 1.0, s)
	if estilo == "porton":                                 # al pecho, pausa para meterse debajo y arriba
		return 0.02 * smoothstep(0.05, 0.15, s) + 0.43 * smoothstep(0.15, 0.48, s) + 0.55 * smoothstep(0.58, 1.0, s)
	if estilo == "cadena":
		return clampf(s, 0.0, 1.0) * 0.714                 # hasta el fondo; el resto del recorrido es la vuelta
	return smoothstep(0.0, 0.12, s) * 0.06 + 0.94 * clampf((s - 0.06) / 0.94, 0.0, 1.0)

static func _k(l: Array, a: float) -> float:
	return Unilateral._k(l, a)

## Todo lo que el cuerpo necesita saber en el instante t. `sitio` y `mira` en el mundo.
static func cuerpo(estilo: String, t: float, sitio: Vector3, mira: Vector3) -> Dictionary:
	var d: Array = TIEMPOS[estilo]
	var a := clampf(t / float(d[0]), 0.0, 1.0)
	var s := fuerza(estilo, t)
	var c := clampf((t - float(d[0]) - float(d[1])) / float(d[2]), 0.0, 1.0)
	var w := smoothstep(0.0, 1.0, a) * (1.0 - smoothstep(0.1, 1.0, c))
	var q: Array = CUERPO[estilo]
	var der := mira.cross(Vector3.UP).normalized()
	var pies := {}
	for i in 2:
		var sd := ["l", "r"][i] as String
		var g: Array = PIES[estilo][i]
		var lado := der * (-1.0 if i == 0 else 1.0)
		var ini := sitio + lado * 0.1
		var fin := sitio + mira * float(g[0]) + lado * float(g[1])
		# primero planta un pie y luego el otro; al soltar, al revés
		var va := clampf((a - 0.3 * i) / 0.38, 0.0, 1.0)      # los dos plantados antes de hacer fuerza
		var viene := clampf((c - 0.45 * (1 - i)) / 0.55, 0.0, 1.0)
		var m := va if c <= 0.0 else viene
		var p := ini.lerp(fin, smoothstep(0.0, 1.0, va) * (1.0 - smoothstep(0.0, 1.0, viene)))
		pies["f" + sd] = p + Vector3.UP * sin(m * PI) * clampf(ini.distance_to(fin) * 0.22, 0.0, 0.07)
	# Mientras la pieza no cede, el cuerpo tiembla un poco por el esfuerzo
	var tensa := smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.16, 0.34, s)) * (1.0 if estilo in ["palanca", "cofre", "porton"] else 0.0)
	return {"w": w, "adelante": _k(q[0], s) * w, "baja": _k(q[1], s) * w, "inclina": (_k(q[2], s) + tensa * 0.012 * sin(t * 47.0)) * w, "espalda": _k(q[3], s) * w, "pies": pies,
		"pw": smoothstep(0.0, 0.12, a) * (1.0 - smoothstep(0.85, 1.0, c)), "manos": smoothstep(0.25, 0.95, a) * (1.0 - smoothstep(0.0, 0.6, c))}

## Postura: el cuerpo entero la lleva la cadera; brazos y piernas llegan solos a sus apoyos. Devuelve [baja, inclina].
static func postura(p: Dictionary, c: Dictionary) -> Array:
	var w: float = c.w
	p.spine = (p.spine as Vector3).lerp(Vector3(float(c.espalda), 0, 0), w)
	p.neck = (p.neck as Vector3).lerp(Vector3(-0.12 + float(c.inclina) * 0.4, 0, 0), w)
	return [float(c.baja), float(c.inclina)]

const PASO_L := 0.70          # lo que recorre cada pie apoyado, de delante a atrás
const APOYO := 0.62           # parte del ciclo con el pie en el suelo

## Empujar: zancada larga con el pie delantero bajo el cuerpo y el trasero estirado empujando. `s` = metros que ha avanzado la
## pieza: los pies se cuentan desde ella, así que el que está apoyado no se mueve del suelo. `c` = punto medio de las manos.
static func pasos(s: float, c: Vector3, n: Vector3, base: float) -> Dictionary:
	var der := (-n).cross(Vector3.UP).normalized()
	var delante := maxf(0.64, base + 0.24)
	var out := {}
	for i in 2:
		var f := fposmod(s / (PASO_L / APOYO) + 0.06 + 0.5 * i, 1.0)
		var d := f / APOYO * PASO_L
		var alza := 0.0
		if f > APOYO:
			var v := (f - APOYO) / (1.0 - APOYO)
			d = PASO_L * (1.0 - smoothstep(0.0, 1.0, v))
			alza = sin(v * PI) * 0.09
		out["fl" if i == 0 else "fr"] = c + n * (delante + d) + der * 0.12 * (-1.0 if i == 0 else 1.0) + Vector3.UP * alza
	return out

## Manos: `g` = {"l"/"r": {"p": centro del agarre, "eje": hacia dónde va la barra dentro del puño, "w": 0..1, "dentro": hacia
## dónde queda el centro de la rueda}}. La muñeca sigue la línea del antebrazo y el puño rodea la barra por encima.
static func manos(r: BodyRig, g: Dictionary) -> void:
	for sd: String in g:
		var m: Dictionary = g[sd]
		var w: float = m.w
		if w <= 0.01:
			continue
		var h: Vector3 = (r.joints["shoulder_" + sd] as Node3D).global_position
		var lado: Vector3 = r.global_basis.x * (1.0 if sd == "r" else -1.0)
		var v: Vector3 = (m.p as Vector3) - h
		var dedos: Vector3
		var palma: Vector3
		if m.has("palma"):
			palma = (m.palma as Vector3).normalized()
			dedos = ((m.dedos as Vector3) - palma * (m.dedos as Vector3).dot(palma)).normalized()
		elif m.has("dentro"):
			palma = (m.dentro as Vector3).normalized()
			dedos = (-r.global_basis.z * 0.85 + Vector3.UP * 0.35 - palma * 0.1).normalized()
		else:
			var eje: Vector3 = (m.eje as Vector3).normalized()
			dedos = (v - eje * v.dot(eje)).normalized()
			palma = dedos.cross(r.global_basis.x)          # perpendicular al antebrazo, hacia abajo
			if palma.y > 0.0:
				palma = -palma
			dedos = (dedos - palma * 0.25).normalized()    # el dorso cae un poco: la mano cuelga de la barra
		var muneca: Vector3 = (m.p as Vector3) - dedos * 0.083 - palma * 0.03
		var codo := (Vector3.DOWN + lado * 0.45 + r.global_basis.z * 0.35).normalized()
		r.human.hand_goals[sd] = [r.limb_end("h" + sd).lerp(muneca, w), codo, dedos, palma, w]

## Dónde va cada mano en una pieza sin mecanismo propio. `g` = sitio de la pieza (palanca: su eje; cofre: la bisagra; portón: el
## centro del canto de abajo) y `k` cuánto se ha movido.
static func agarre(estilo: String, g: Transform3D, k: float, mira: Vector3, w: float) -> Dictionary:
	var der := mira.cross(Vector3.UP).normalized()
	var out := {}
	for i in 2:
		var sd := ["l", "r"][i] as String
		var lado := der * (-1.0 if i == 0 else 1.0)
		match estilo:
			"palanca":
				out[sd] = {"p": g * Vector3(0, 1.17, 0) + lado * 0.12, "eje": der, "w": w}
			"cofre":
				# dedos bajo la tapa, palma arriba; a media subida la mano gira y empuja con la palma
				var q := smoothstep(0.3, 0.55, k)
				var bajo := g.basis.y.normalized()
				out[sd] = {"p": g * Vector3(0, 0.0, 0.5) + lado * 0.2 - bajo * 0.01, "w": w * (1.0 - smoothstep(0.86, 0.97, k)),
					"dedos": mira.lerp(Vector3.UP + mira * 0.2, q), "palma": bajo.lerp(mira, q) - lado * sin(q * PI) * 0.9}
			"porton":
				out[sd] = {"p": g.origin + lado * 0.23, "w": w, "dedos": mira - lado * 0.15, "palma": Vector3.UP}
	return out
