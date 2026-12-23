class_name SaltoPrecision
extends RefCounted
## SALTO DE PRECISIÓN (parado, a pies juntos), copiado fase a fase del vídeo de referencia del usuario:
##   carga      brazos atrás y arriba, tronco doblado, rodillas a fondo
##   despegue   los brazos barren hacia delante y arriba; cuerpo recto e inclinado, en línea de los pies a las manos
##   vuelo      talones atrás, rodillas al pecho mientras los brazos bajan por delante
##   llegada    piernas estiradas al frente, brazos atrás
##   recepción  cede, los brazos vuelven delante y se pone de pie sobre los pies clavados
## `inclina` es el cuerpo entero girando sobre los pies (+ adelante); el resto son articulaciones.

const DURA_CAE := 0.8

static func _k(a: Array, x: float) -> float:
	return Unilateral._k(a, clampf(x, 0.0, 1.0))

static func _pon(p: Dictionary, cad: float, rod: float, hom: float, codo: float, tronco: float, cuello: float, w := 1.0, abre := 0.2) -> void:
	var q := {"spine": Vector3(tronco, 0, 0), "neck": Vector3(cuello, 0, 0)}
	for s in ["l", "r"]:
		var g := -1.0 if s == "l" else 1.0
		q["hip_" + s] = Vector3(cad, 0, 0.05 * g)
		q["knee_" + s] = Vector3(rod, 0, 0)
		q["shoulder_" + s] = Vector3(hom, 0, abre * g)
		q["elbow_" + s] = Vector3(codo, 0, 0)
	for k in q:
		p[k] = (p[k] as Vector3).lerp(q[k], w)

## El tronco se inclina desde la cadera, con la espalda larga: de la flexión pedida a la columna solo se queda una parte
## (toda en la columna hace joroba); el resto lo gira el cuerpo entero y la cadera lo compensa, así las piernas no cambian.
const ESPALDA := 0.28
static func bisagra(p: Dictionary, w := 1.0) -> float:
	var pasa := -minf(p.spine.x, 0.0) * (1.0 - ESPALDA) * w
	p.spine.x += pasa
	p.hip_l.x += pasa
	p.hip_r.x += pasa
	return pasa

## SACAR PECHO: la espalda se abre (esternón arriba y adelante, hombros atrás) al cargar los brazos y llega al máximo al
## despegar, para que el empuje salga por el pecho; se recoge al subir las rodillas. Los brazos, ya arriba (`sube`), siguen apuntando hacia donde salta; la mirada, al frente.
static func pecho(p: Dictionary, x: float, sube: float) -> void:
	p.spine.x += x
	p.neck.x -= x * 0.1
	p.shoulder_l.x -= x * 0.75 * sube
	p.shoulder_r.x -= x * 0.75 * sube

## Flexión antes de despegar. `a` 0..1. Devuelve la inclinación del cuerpo.
static func carga(p: Dictionary, a: float) -> float:
	_pon(p, _k([[0, 0.1], [0.25, 0.75], [0.48, 1.35], [0.62, 1.2], [0.9, 0.0], [1, -0.05]], a),
		_k([[0, -0.15], [0.25, -0.7], [0.48, -1.65], [0.62, -1.45], [0.9, -0.08], [1, -0.05]], a),
		_k([[0, -0.4], [0.26, -1.5], [0.42, -1.25], [0.56, 0.5], [0.8, 2.4], [1, 2.75]], a),
		_k([[0, 0.3], [0.32, 0.1], [0.68, 0.25], [1, 0.12]], a),
		_k([[0, -0.1], [0.28, -0.75], [0.52, -0.8], [0.88, -0.05], [1, 0.0]], a), _k([[0, 0.05], [0.5, 0.35], [1, 0.05]], a))
	var inc := bisagra(p)
	pecho(p, _k([[0, 0.0], [0.2, 0.42], [0.5, 0.36], [0.72, 0.45], [1, 0.48]], a), _k([[0, 0.0], [0.56, 0.0], [0.85, 1.0], [1, 1.0]], a))
	return inc + _k([[0, 0.0], [0.45, 0.1], [0.75, 0.32], [1, 0.52]], a)

## Vuelo. `a` = avance real del salto (0 despegue, 1 suelo).
static func vuelo(p: Dictionary, a: float) -> float:
	_pon(p, _k([[0, -0.05], [0.1, -0.1], [0.26, 0.3], [0.42, 1.05], [0.54, 1.45], [0.64, 1.4], [0.78, 0.95], [0.9, 0.5], [1, 0.5]], a),
		_k([[0, -0.05], [0.12, -0.5], [0.27, -1.4], [0.42, -2.0], [0.54, -2.0], [0.65, -1.4], [0.78, -0.45], [0.9, -0.1], [1, -0.22]], a),
		_k([[0, 2.75], [0.15, 2.65], [0.29, 1.85], [0.42, 1.2], [0.55, 0.85], [0.66, 0.15], [0.8, -0.65], [0.92, -0.75], [1, -0.6]], a),
		_k([[0, 0.12], [0.3, 0.15], [0.55, 0.25], [0.8, 0.2], [1, 0.25]], a),
		_k([[0, -0.05], [0.27, -0.2], [0.5, -0.42], [0.75, -0.45], [0.92, -0.55], [1, -0.55]], a), _k([[0, 0.05], [0.3, -0.05], [1, 0.05]], a))
	var inc := bisagra(p)
	pecho(p, _k([[0, 0.48], [0.12, 0.45], [0.28, 0.2], [0.42, 0.0], [1, 0.0]], a), 1.0)
	return inc + _k([[0, 0.52], [0.12, 0.45], [0.3, 0.2], [0.5, 0.05], [0.75, -0.18], [0.92, -0.32], [1, -0.3]], a)

## Tobillo en el aire: estirado al empujar y al buscar el apoyo (cae sobre la punta de los pies), suelto con las rodillas arriba.
static func tobillo(a: float) -> float:
	return -_k([[0, 0.75], [0.25, 0.6], [0.5, 0.4], [0.8, 0.68], [1, 0.65]], a)

## Recepción: `t` segundos desde que toca, `f` 0..1 fuerza de la caída, `w` cuánto manda sobre la pose que toque.
static func recepcion(p: Dictionary, t: float, f: float, w: float) -> float:
	var h := lerpf(0.8, 1.25, f)
	var a := t / DURA_CAE
	_pon(p, _k([[0, 0.5], [0.16, 1.15 * h], [0.34, 1.3 * h], [0.62, 0.7], [1, 0.08]], a),
		_k([[0, -0.22], [0.16, -1.05 * h], [0.34, -1.45 * h], [0.62, -0.75], [1, -0.1]], a),
		_k([[0, -0.6], [0.16, -0.15], [0.36, 0.95], [0.62, 0.75], [1, 0.0]], a),
		_k([[0, 0.25], [0.36, 0.35], [1, 0.15]], a),
		_k([[0, -0.55], [0.34, -0.65], [0.62, -0.35], [1, -0.03]], a), _k([[0, 0.05], [0.4, 0.3], [1, 0.0]], a), w)
	return bisagra(p, w) + _k([[0, -0.3], [0.2, -0.1], [0.36, 0.04], [1, 0.0]], a) * w

## Coloca el cuerpo para que los pies queden en su sitio (`pies` 0..1) y no floten ni se hundan (`suelo` 0..1).
static func planta(r: BodyRig, pies: float, suelo: float) -> void:
	if pies <= 0.0 and suelo <= 0.0:
		return
	var m := (r.limb_end("fl") + r.limb_end("fr")) * 0.5 - r.player.global_position
	var d := Vector3(-m.x, 0.0, -m.z) * pies
	if suelo > 0.0:
		d.y = (r.player.global_position.y + BodyRig.SOLE - minf(r.limb_end("fl").y, r.limb_end("fr").y)) * suelo
	r.pivot.global_position += d
