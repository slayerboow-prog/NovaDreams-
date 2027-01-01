class_name Caidas
extends RefCounted
## CAÍDAS del atleta: cómo cae depende de cómo llega el cuerpo (o de por dónde lo empujan), las manos
## paran el golpe y se levanta por fases. No mueve al jugador: solo decide la postura. La altura del
## cuerpo la pone BodyRig.apoya_cuerpo con la parte que toca el suelo de verdad.
##   "atras"     cae sentado y rueda sobre la espalda; se incorpora con una mano detrás
##   "adelante"  las manos llegan primero, los codos ceden y el pecho toca; se levanta por la rodilla
##   "manos"     mortal atrás corto: manos y rodillas a la vez, los codos ceden y se levanta por la rodilla
##   "lado"      empujón normal: se sienta de lado y balancea por la zona lumbar; fuerte: rueda entero de hombro a cadera

static var captura := true     # false = posturas anteriores (solo para comparar)
const CLIPS := {"atras": "caida_atras", "lado_der": "caida_lado_der", "lado_izq": "caida_lado_izq",
	"rueda_der": "caida_rueda_der", "rueda_izq": "caida_rueda_izq"}      # con captura real de cuerpo entero

const FUERTE := 4.0            # m/s de empujón: desde ahí rueda entero sobre la espalda; por debajo solo balancea la zona lumbar

## Captura que corresponde a una caída ("" = no hay).
static func clip_de(c: Dictionary) -> String:
	var k: String = c.tipo
	if k == "lado":
		if float(c.get("vel", 0.0)) >= FUERTE:
			k = "rueda"
		k += "_der" if float(c.lado) > 0.0 else "_izq"
	return CLIPS.get(k, "")


const GOLPE := 0.46            # s: del primer contacto a quedar tendido
const ALZA := 1.0              # s: de tendido a de pie

static func _s(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Dirección de la caída. `b` = giro del cuerpo al tocar el suelo (truco), `vel` = velocidad que lleva,
## `facing` = hacia dónde mira, `golpe` = lo han empujado. {"tipo", "lado", "facing", "fuerza"}
static func decide(b: Basis, facing: Vector3, vel: Vector3, impacto: float, golpe: bool) -> Dictionary:
	var hv := ObstacleSensor.flat(vel)
	var fuerza := clampf((impacto - 3.0) / 9.0 + hv.length() / 16.0, 0.0, 1.0)
	var fr := ObstacleSensor.flat(facing).normalized()
	if fr == Vector3.ZERO:
		fr = Vector3.FORWARD
	var mundo := Basis.looking_at(fr, Vector3.UP) * b
	var cabeza := ObstacleSensor.flat(mundo.y)        # hacia dónde queda la cabeza
	if not golpe and (cabeza.length() > 0.42 or mundo.y.y < 0.0):
		if cabeza.length() < 0.2:
			cabeza = fr
		cabeza = cabeza.normalized()
		var pecho := (-mundo.z).y                      # > 0: pecho hacia el cielo
		if absf(pecho) < 0.35 and mundo.y.y > -0.3 and absf(cabeza.dot(fr)) < 0.7:
			var der := fr.cross(Vector3.UP).normalized()
			return {"tipo": "lado", "lado": 1.0 if cabeza.dot(der) > 0.0 else -1.0, "facing": fr, "fuerza": fuerza}
		if pecho > 0.0:
			return {"tipo": "atras", "lado": 1.0, "facing": -cabeza, "fuerza": fuerza}
		return {"tipo": "adelante", "lado": 1.0, "facing": cabeza, "fuerza": fuerza}
	if hv.length() < 0.6:
		return {"tipo": "atras", "lado": 1.0, "facing": fr, "fuerza": fuerza}
	var d := hv.normalized()
	var der2 := fr.cross(Vector3.UP).normalized()
	if absf(d.dot(der2)) > 0.72:
		return {"tipo": "lado", "lado": signf(d.dot(der2)), "facing": fr, "fuerza": fuerza, "vel": hv.length()}
	return {"tipo": "adelante" if d.dot(fr) > 0.0 else "atras", "lado": 1.0, "facing": fr, "fuerza": fuerza}

## Instante de la caída por el que empieza un cuerpo que llega inclinado `b`: de pie, desde el principio; tumbado, ya en el golpe.
static func entrada(b: Basis) -> float:
	return 0.34 * _s((acos(clampf(b.y.y, -1.0, 1.0)) - 0.45) / 0.85)

const ALZA_ROD := 0.62        # lo que dura ponerse de pie desde las rodillas
const AVANZA := 0.2       # cuánto pasa el peso por encima del pie de delante
static func de_rodilla(c: Dictionary) -> bool:
	return not c.has("clip") and String(c.tipo) in ["manos", "adelante", "lado"]

## Una caída fuerte tarda más en levantarse.
static func dura(base: float, fuerza: float) -> float:
	return base * lerpf(0.95, 1.2, fuerza)

# Cada clave: [cabeceo, vuelco (× lado), postura, apoyos]. Cabeceo + = de espaldas; − = de bruces.
# Ángulos en radianes: cadera + muslo delante · rodilla − doblada · hombro + brazo delante/arriba ·
# columna − encogida. `N` = lado de la caída, `F` = el contrario (en caídas de lado).
const CLAVES := {
	"de_pie": [0.0, 0.0, {"spine": Vector3(-0.1, 0, 0)}, {"fl": 1.0, "fr": 1.0}],
	# --- hacia delante
	"ad_tropieza": [-0.55, 0.0, {"spine": Vector3(-0.25, 0, 0), "neck": Vector3(0.35, 0, 0),
		"hip_N": Vector3(0.75, 0, 0), "hip_F": Vector3(-0.15, 0, 0), "knee_N": Vector3(-1.0, 0, 0), "knee_F": Vector3(-0.9, 0, 0),
		"shoulder_N": Vector3(1.55, 0, 0.3), "shoulder_F": Vector3(1.7, 0, 0.3), "elbow_N": Vector3(0.45, 0, 0), "elbow_F": Vector3(0.4, 0, 0)}, {}],
	"ad_manos": [-1.12, 0.0, {"spine": Vector3(0.05, 0, 0), "neck": Vector3(0.6, 0, 0),
		"hip_N": Vector3(0.55, 0, 0.05), "hip_F": Vector3(0.3, 0, 0.05), "knee_N": Vector3(-1.05, 0, 0), "knee_F": Vector3(-0.85, 0, 0),
		"shoulder_N": Vector3(1.35, 0, 0.3), "shoulder_F": Vector3(1.4, 0, 0.3), "elbow_N": Vector3(0.7, 0, 0), "elbow_F": Vector3(0.7, 0, 0)}, {"hl": 1.0, "hr": 1.0}],
	"ad_pecho": [-1.5, 0.0, {"spine": Vector3(0.12, 0, 0), "neck": Vector3(0.42, 0.5, 0),
		"hip_N": Vector3(0.02, 0, 0.12), "hip_F": Vector3(-0.05, 0, 0.1), "knee_N": Vector3(-0.35, 0, 0), "knee_F": Vector3(-0.12, 0, 0),
		"shoulder_N": Vector3(0.75, 0, 0.75), "shoulder_F": Vector3(0.95, 0, 0.8), "elbow_N": Vector3(1.7, 0, 0), "elbow_F": Vector3(1.75, 0, 0)}, {"hl": 1.0, "hr": 1.0}],
	"ad_tendido": [-1.52, 0.0, {"spine": Vector3(0.03, 0, 0), "neck": Vector3(0.15, 0.75, 0),
		"hip_N": Vector3(0.12, 0, 0.16), "hip_F": Vector3(0.0, 0, 0.1), "knee_N": Vector3(-0.3, 0, 0), "knee_F": Vector3(-0.08, 0, 0),
		"shoulder_N": Vector3(0.7, 0, 0.9), "shoulder_F": Vector3(1.1, 0, 0.85), "elbow_N": Vector3(1.8, 0, 0), "elbow_F": Vector3(1.6, 0, 0)}, {"hl": 0.8, "hr": 0.8}],
	"cuatro": [-1.2, 0.0, {"spine": Vector3(-0.12, 0, 0), "neck": Vector3(0.35, 0, 0),
		"hip_N": Vector3(1.2, 0, 0.06), "hip_F": Vector3(1.0, 0, 0.06), "knee_N": Vector3(-1.6, 0, 0), "knee_F": Vector3(-1.45, 0, 0),
		"shoulder_N": Vector3(1.4, 0, 0.1), "shoulder_F": Vector3(1.4, 0, 0.1), "elbow_N": Vector3(0.2, 0, 0), "elbow_F": Vector3(0.2, 0, 0)}, {"hl": 1.0, "hr": 1.0}],
	"rodilla": [-0.42, 0.0, {"spine": Vector3(-0.55, 0, 0), "neck": Vector3(0.5, 0, 0),
		"hip_N": Vector3(1.75, 0, 0.1), "hip_F": Vector3(0.35, 0, 0.04), "knee_N": Vector3(-1.75, 0, 0), "knee_F": Vector3(-1.65, 0, 0),
		"shoulder_N": Vector3(0.95, 0, 0.12), "shoulder_F": Vector3(1.3, 0, 0.12), "elbow_N": Vector3(1.0, 0, 0), "elbow_F": Vector3(0.15, 0, 0)}, {"hF": 0.8, "fN": 1.0}],
	"empuja": [-0.18, 0.0, {"spine": Vector3(-0.5, 0, 0), "neck": Vector3(0.4, 0, 0),
		"hip_N": Vector3(1.15, 0, 0.08), "hip_F": Vector3(0.45, 0, 0.04), "knee_N": Vector3(-1.3, 0, 0), "knee_F": Vector3(-0.95, 0, 0),
		"shoulder_N": Vector3(0.6, 0, 0.2), "shoulder_F": Vector3(0.35, 0, 0.35), "elbow_N": Vector3(0.9, 0, 0), "elbow_F": Vector3(0.6, 0, 0)}, {"fl": 1.0, "fr": 1.0}],
	# invertido, los brazos por encima de la cabeza con los codos doblados y las palmas al suelo: la cabeza queda protegida entre ellos
	"manos_busca": [-2.32, 0.0, {"spine": Vector3(-0.12, 0, 0), "neck": Vector3(-0.1, 0, 0),
		"hip_N": Vector3(1.4, 0, 0.08), "hip_F": Vector3(1.25, 0, 0.08), "knee_N": Vector3(-1.8, 0, 0), "knee_F": Vector3(-1.65, 0, 0),
		"shoulder_N": Vector3(2.6, 0, 0.16), "shoulder_F": Vector3(2.5, 0, 0.16), "elbow_N": Vector3(0.75, 0, 0), "elbow_F": Vector3(0.85, 0, 0)}, {"hl": 1.0, "hr": 1.0}],
	"cuatro_cede": [-1.36, 0.0, {"spine": Vector3(-0.2, 0, 0), "neck": Vector3(0.1, 0, 0),
		"hip_N": Vector3(1.3, 0, 0.08), "hip_F": Vector3(1.1, 0, 0.08), "knee_N": Vector3(-1.75, 0, 0), "knee_F": Vector3(-1.6, 0, 0),
		"shoulder_N": Vector3(1.5, 0, 0.2), "shoulder_F": Vector3(1.4, 0, 0.2), "elbow_N": Vector3(1.05, 0, 0), "elbow_F": Vector3(0.95, 0, 0)}, {"hl": 1.0, "hr": 1.0}],
	# --- hacia atrás
	"at_sienta": [0.35, 0.0, {"spine": Vector3(-0.45, 0, 0), "neck": Vector3(-0.35, 0, 0),
		"hip_N": Vector3(1.35, 0, 0.12), "hip_F": Vector3(1.15, 0, 0.12), "knee_N": Vector3(-1.45, 0, 0), "knee_F": Vector3(-1.2, 0, 0),
		"shoulder_N": Vector3(-0.65, 0, 0.45), "shoulder_F": Vector3(-0.55, 0, 0.5), "elbow_N": Vector3(0.35, 0, 0), "elbow_F": Vector3(0.35, 0, 0)}, {}],
	"at_nalgas": [0.8, 0.0, {"spine": Vector3(-0.5, 0, 0), "neck": Vector3(-0.45, 0, 0),
		"hip_N": Vector3(1.55, 0, 0.12), "hip_F": Vector3(1.35, 0, 0.14), "knee_N": Vector3(-1.3, 0, 0), "knee_F": Vector3(-1.0, 0, 0),
		"shoulder_N": Vector3(-0.85, 0, 0.5), "shoulder_F": Vector3(-0.8, 0, 0.5), "elbow_N": Vector3(0.45, 0, 0), "elbow_F": Vector3(0.45, 0, 0)}, {"hl": 1.0, "hr": 1.0}],
	"at_espalda": [1.5, 0.0, {"spine": Vector3(-0.3, 0, 0), "neck": Vector3(-0.45, 0, 0),
		"hip_N": Vector3(1.05, 0, 0.16), "hip_F": Vector3(0.8, 0, 0.16), "knee_N": Vector3(-1.2, 0, 0), "knee_F": Vector3(-0.8, 0, 0),
		"shoulder_N": Vector3(-0.02, 0, 0.95), "shoulder_F": Vector3(-0.02, 0, 1.0), "elbow_N": Vector3(0.25, 0, 0), "elbow_F": Vector3(0.25, 0, 0)}, {"hl": 0.8, "hr": 0.8}],
	"at_tendido": [1.52, 0.0, {"spine": Vector3(-0.05, 0, 0), "neck": Vector3(-0.12, 0.3, 0),
		"hip_N": Vector3(0.72, 0, 0.1), "hip_F": Vector3(0.1, 0, 0.14), "knee_N": Vector3(-1.3, 0, 0), "knee_F": Vector3(-0.15, 0, 0),
		"shoulder_N": Vector3(0.45, 0, 0.35), "shoulder_F": Vector3(0.0, 0, 0.85), "elbow_N": Vector3(1.35, 0, 0), "elbow_F": Vector3(0.35, 0, 0)}, {"hF": 0.8}],
	"at_incorpora": [0.85, 0.0, {"spine": Vector3(-0.6, 0.15, 0), "neck": Vector3(-0.1, 0, 0),
		"hip_N": Vector3(1.75, 0, 0.12), "hip_F": Vector3(1.35, 0, 0.12), "knee_N": Vector3(-2.0, 0, 0), "knee_F": Vector3(-1.35, 0, 0),
		"shoulder_N": Vector3(1.1, 0, 0.1), "shoulder_F": Vector3(-0.75, 0, 0.4), "elbow_N": Vector3(0.5, 0, 0), "elbow_F": Vector3(0.25, 0, 0)}, {"hF": 1.0, "fN": 1.0}],
	"at_cuclillas": [0.02, 0.0, {"spine": Vector3(-0.75, 0, 0), "neck": Vector3(0.35, 0, 0),
		"hip_N": Vector3(1.95, 0, 0.14), "hip_F": Vector3(1.75, 0, 0.14), "knee_N": Vector3(-2.3, 0, 0), "knee_F": Vector3(-2.3, 0, 0),
		"shoulder_N": Vector3(1.25, 0, 0.1), "shoulder_F": Vector3(0.6, 0, 0.3), "elbow_N": Vector3(0.5, 0, 0), "elbow_F": Vector3(0.4, 0, 0)}, {"fl": 1.0, "fr": 1.0}],
	# --- de lado
	"la_busca": [-0.1, 1.2, {"spine": Vector3(-0.3, 0, 0), "neck": Vector3(-0.2, 0, -0.25),
		"hip_N": Vector3(0.8, 0, 0.02), "hip_F": Vector3(0.55, 0, 0.18), "knee_N": Vector3(-1.2, 0, 0), "knee_F": Vector3(-0.85, 0, 0),
		"shoulder_N": Vector3(1.75, 0, 0.75), "shoulder_F": Vector3(1.9, 0, 0.0), "elbow_N": Vector3(0.75, 0, 0), "elbow_F": Vector3(1.55, 0, 0)}, {}],
	"la_vence": [-0.12, 0.5, {"spine": Vector3(-0.2, 0, 0), "neck": Vector3(0.05, 0, 0),
		"hip_N": Vector3(0.55, 0, 0.05), "hip_F": Vector3(0.25, 0, 0.45), "knee_N": Vector3(-1.1, 0, 0), "knee_F": Vector3(-0.4, 0, 0),
		"shoulder_N": Vector3(0.35, 0, 0.95), "shoulder_F": Vector3(0.5, 0, 1.2), "elbow_N": Vector3(0.35, 0, 0), "elbow_F": Vector3(0.4, 0, 0)}, {}],
	"la_mano": [-0.2, 1.05, {"spine": Vector3(-0.3, 0, 0), "neck": Vector3(0.1, 0, 0),
		"hip_N": Vector3(1.0, 0, 0.0), "hip_F": Vector3(0.55, 0, 0.3), "knee_N": Vector3(-1.5, 0, 0), "knee_F": Vector3(-0.8, 0, 0),
		"shoulder_N": Vector3(0.45, 0, 1.1), "shoulder_F": Vector3(0.9, 0, 0.5), "elbow_N": Vector3(0.6, 0, 0), "elbow_F": Vector3(0.6, 0, 0)}, {"hN": 1.0}],
	"la_costado": [-0.1, 1.48, {"spine": Vector3(-0.3, 0, 0), "neck": Vector3(0.0, 0, 0),
		"hip_N": Vector3(0.75, 0, 0.0), "hip_F": Vector3(0.5, 0, 0.12), "knee_N": Vector3(-1.2, 0, 0), "knee_F": Vector3(-0.75, 0, 0),
		"shoulder_N": Vector3(1.75, 0, 0.05), "shoulder_F": Vector3(0.9, 0, 0.05), "elbow_N": Vector3(0.9, 0, 0), "elbow_F": Vector3(0.9, 0, 0)}, {"hF": 0.9}],
	"la_tendido": [-0.12, 1.52, {"spine": Vector3(-0.35, 0, 0), "neck": Vector3(-0.1, 0, 0),
		"hip_N": Vector3(0.85, 0, 0.0), "hip_F": Vector3(0.65, 0, 0.05), "knee_N": Vector3(-1.4, 0, 0), "knee_F": Vector3(-1.0, 0, 0),
		"shoulder_N": Vector3(1.7, 0, 0.05), "shoulder_F": Vector3(1.0, 0, 0.0), "elbow_N": Vector3(1.1, 0, 0), "elbow_F": Vector3(1.0, 0, 0)}, {"hF": 0.9}],
}
# Tiempo de cada clave: los del golpe en segundos desde el contacto; los de levantarse, desde el final.
const PASOS := {
	"adelante": [["ad_tropieza", 0.07], ["ad_manos", 0.19], ["ad_pecho", 0.34], ["ad_tendido", 0.46], ["ad_tendido", -0.95], ["cuatro", -0.66], ["rodilla", -0.38], ["empuja", -0.17], ["de_pie", 0.0]],
	"manos": [["manos_busca", 0.02], ["cuatro_cede", 0.27], ["cuatro", 0.55], ["cuatro", -0.68], ["rodilla", -0.4], ["empuja", -0.17], ["de_pie", 0.0]],
	"atras": [["at_sienta", 0.09], ["at_nalgas", 0.2], ["at_espalda", 0.36], ["at_tendido", 0.5], ["at_tendido", -0.98], ["at_incorpora", -0.68], ["at_cuclillas", -0.36], ["empuja", -0.16], ["de_pie", 0.0]],
	"lado": [["la_vence", 0.09], ["la_mano", 0.21], ["la_costado", 0.36], ["la_tendido", 0.48], ["la_tendido", -0.98], ["cuatro", -0.64], ["rodilla", -0.38], ["empuja", -0.17], ["de_pie", 0.0]],
}

## Postura en el instante t de una caída que dura T. {"basis", "pose", "contactos", "suelo"}
static func muestra(c: Dictionary, t: float, dur: float) -> Dictionary:
	var pasos: Array = PASOS[c.tipo]
	var ant := ["de_pie", 0.0]
	var sig: Array = pasos[pasos.size() - 1]
	for p in pasos:
		var tp := float(p[1]) if float(p[1]) > 0.0 else dur + float(p[1])
		if t <= tp:
			sig = [p[0], tp]
			break
		ant = [p[0], tp]
		sig = [p[0], tp]
	var w := _s((t - float(ant[1])) / maxf(float(sig[1]) - float(ant[1]), 0.001))
	var a := _clave(ant[0], float(c.lado))
	var b := _clave(sig[0], float(c.lado))
	var pose := {}
	for k in b.pose:
		pose[k] = (a.pose.get(k, Vector3.ZERO) as Vector3).lerp(b.pose[k], w)
	for k in a.pose:
		if not pose.has(k):
			pose[k] = (a.pose[k] as Vector3).lerp(Vector3.ZERO, w)
	var con := {}
	for k in ["hl", "hr", "fl", "fr"]:
		var v := lerpf(float(a.con.get(k, 0.0)), float(b.con.get(k, 0.0)), w)
		if v > 0.02:
			con[k] = v
	# respiración agitada y peso muerto: tendido no se queda congelado
	var quieto := 1.0 if ant[0] == sig[0] else 0.0
	if quieto > 0.0:
		var r := sin((t - float(ant[1])) * 7.0) * 0.03
		pose["spine"] = (pose.get("spine", Vector3.ZERO) as Vector3) + Vector3(r, 0, 0)
	# rebote del impacto: el tronco se sacude al tocar el suelo, más cuanto más fuerte
	var td := t - 0.34
	if td > 0.0 and td < 0.35:
		var reb := exp(-td * 11.0) * sin(td * 26.0) * 0.16 * float(c.fuerza)
		pose["neck"] = (pose.get("neck", Vector3.ZERO) as Vector3) + Vector3(-reb * 1.4, 0, 0)
		pose["spine"] = (pose.get("spine", Vector3.ZERO) as Vector3) + Vector3(reb, 0, 0)
	var q := (a.q as Quaternion).slerp(b.q, w)
	if c.has("t0"):
		q = q * Quaternion(Vector3.RIGHT, _amortigua(pose, c, t - float(c.t0)))
	return {"basis": Basis(q), "pose": pose, "contactos": con, "clave": sig[0]}

## RECEPCIÓN DEL GOLPE: las articulaciones ceden en cadena desde lo que toca primero (codo, hombro, espalda, cadera y rodilla, y
## el cuello al final, como un latigazo) y vuelven empujando. Cuánto ceden depende del impacto. Devuelve el cabeceo de más.
const CEDE := {      # [codo, hombro, espalda, cadera, rodilla, cuello, cabeceo]
	"manos": [0.8, 0.2, -0.34, 0.5, -0.45, -0.2, -0.06], "adelante": [0.7, 0.15, -0.26, 0.3, -0.35, -0.4, 0.0],
	"atras": [0.55, 0.2, -0.32, 0.45, -0.45, -0.4, 0.0], "lado": [0.7, 0.25, -0.34, 0.5, -0.5, -0.2, 0.0]}
static func _onda(x: float, pico: float) -> float:
	x = maxf(x, 0.0) / pico
	return pow(x * exp(1.0 - x), 1.6)

static func _amortigua(p: Dictionary, c: Dictionary, x: float) -> float:
	var k: Array = CEDE[c.tipo]
	var f := lerpf(0.7, 1.15, clampf(float(c.fuerza) * 2.0, 0.0, 1.0))
	for s in ["l", "r"]:
		var d := 0.0 if (s == "r") == (float(c.lado) > 0.0) else 0.035      # un lado carga antes que el otro
		for j in [["elbow_", 0, 0.11], ["shoulder_", 1, 0.14], ["hip_", 3, 0.19], ["knee_", 4, 0.19]]:
			p[j[0] + s] = (p.get(j[0] + s, Vector3.ZERO) as Vector3) + Vector3(float(k[j[1]]) * f * _onda(x - d, j[2]), 0, 0)
	p.spine = (p.get("spine", Vector3.ZERO) as Vector3) + Vector3(float(k[2]) * f * _onda(x, 0.16), 0, 0)
	p.neck = (p.get("neck", Vector3.ZERO) as Vector3) + Vector3(float(k[5]) * f * (_onda(x, 0.2) - 0.35 * _onda(x - 0.22, 0.16)), 0,
		0.3 * float(c.lado) * f * _onda(x, 0.2) if c.tipo == "lado" else 0.0)
	return float(k[6]) * f * _onda(x, 0.17)

## Brazos que van a buscar el suelo antes de tocar, para que nunca llegue la cabeza primero. De costado, un brazo busca y el otro
## tapa la cara; en el mortal atrás corto, las dos palmas.
static func pose_busca(manos: bool, lado: float, espalda := false) -> Dictionary:
	if espalda: return _clave("at_nalgas", lado).pose
	return _clave("manos_busca" if manos else "la_busca", lado).pose

static func _clave(n: String, lado: float) -> Dictionary:
	var k: Array = CLAVES[n]
	var der := lado > 0.0
	var pose := {}
	for j in k[2]:
		var v: Vector3 = k[2][j]
		var nm: String = j
		if nm.ends_with("_N") or nm.ends_with("_F"):
			var s := "r" if nm.ends_with("_N") == der else "l"
			nm = nm.trim_suffix("_N").trim_suffix("_F") + "_" + s
			v.z *= 1.0 if s == "r" else -1.0         # + = hacia fuera
		else:
			v.y *= lado
			v.z *= lado
		pose[nm] = v
	var con := {}
	for j in k[3]:
		var nm2: String = j
		if nm2.ends_with("N") or nm2.ends_with("F"):
			nm2 = nm2.substr(0, 1) + ("r" if nm2.ends_with("N") == der else "l")
		con[nm2] = k[3][j]
	return {"q": (Basis(Vector3.BACK, -float(k[1]) * lado) * Basis(Vector3.RIGHT, float(k[0]))).get_rotation_quaternion(), "pose": pose, "con": con}

## TROPIEZO: recepción torcida en la que aún puede recuperar el equilibrio (no se cae). Pasos cortos
## y rápidos por delante del peso, tronco vencido hacia donde iba y brazos que compensan; si llega
## fuerte, una mano toca el suelo. `q` = 1 al empezar → 0 al recuperarse. Devuelve cuánto baja la cadera.
static func tropiezo(r: BodyRig, p: Dictionary, q: float, vel: float, lado: float, fuerte: float) -> Array:
	var w := _s(q / 0.35)
	var t := 1.0 - q
	var fase := t * lerpf(8.0, 13.0, clampf(vel / 5.0, 0.0, 1.0))
	var paso := sin(fase) * clampf(vel / 3.0, 0.25, 1.0)
	var hondo := lerpf(0.55, 1.0, fuerte) * (0.35 + 0.65 * _s(q / 0.7))
	var osc := sin(t * 10.0 + 0.6) * q
	r._apply(p, {
		"hip_l": Vector3(0.75 * hondo + 0.55 * paso, 0, -0.1), "hip_r": Vector3(0.75 * hondo - 0.55 * paso, 0, 0.1),
		"knee_l": Vector3(-1.25 * hondo - 0.35 * maxf(paso, 0.0), 0, 0), "knee_r": Vector3(-1.25 * hondo - 0.35 * maxf(-paso, 0.0), 0, 0),
		"spine": Vector3(-0.35 - 0.6 * hondo * q, 0.12 * osc, 0.16 * lado * q + 0.12 * osc), "neck": Vector3(0.25 + 0.35 * hondo * q, 0, -0.1 * lado * q),
		"shoulder_l": Vector3(0.7 + 0.9 * osc, 0, -0.95 - 0.25 * osc), "shoulder_r": Vector3(0.7 - 0.9 * osc, 0, 0.95 - 0.25 * osc),
		"elbow_l": Vector3(0.5, 0, 0), "elbow_r": Vector3(0.5, 0, 0)}, w)
	return [(0.09 + 0.2 * hondo) * w, _s((q - 0.55) / 0.2) * _s((0.95 - q) / 0.1) if fuerte > 0.6 else 0.0]
