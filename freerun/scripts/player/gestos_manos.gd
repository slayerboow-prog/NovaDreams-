class_name GestosManos
extends RefCounted
## Manos que acompañan a la palabra. Cada gesto es una postura de muñeca, palma y dedos medida desde el hombro
## (fuera, arriba, delante, en metros); se pasa de una a otra con inercia, los dedos llegan un poco después que la muñeca
## y cada sílaba fuerte da un golpe pequeño. Dos usos: `guion` (cinemáticas: [segundo, izquierda, derecha]) o automático (diálogos).

const POSE := {
	"palma": [Vector3(-0.03, -0.31, 0.27), Vector3(-0.10, 0.10, 0.99), Vector3(-0.62, 0.78, 0.0), [0.16, 0.22, 0.29, 0.36, 0.12]],
	"dos": [Vector3(-0.05, -0.30, 0.28), Vector3(-0.22, 0.16, 0.96), Vector3(-0.92, 0.38, 0.0), [0.20, 0.25, 0.31, 0.38, 0.14]],
	"ancho": [Vector3(0.07, -0.29, 0.27), Vector3(0.18, 0.16, 0.97), Vector3(-0.72, 0.68, 0.05), [0.12, 0.17, 0.23, 0.30, 0.06]],
	"agarra": [Vector3(-0.04, -0.27, 0.28), Vector3(-0.20, 0.30, 0.93), Vector3(-0.85, 0.40, 0.0), [0.58, 0.64, 0.70, 0.76, 0.46]],
	"pinza": [Vector3(-0.05, -0.25, 0.29), Vector3(-0.22, 0.36, 0.90), Vector3(-0.92, 0.10, 0.20), [0.50, 0.42, 0.38, 0.40, 0.58]],
	"pecho": [Vector3(-0.17, -0.19, 0.215), Vector3(-0.93, 0.30, 0.05), Vector3(0.0, -0.05, -1.0), [0.20, 0.24, 0.28, 0.34, 0.10]],
	"senala": [Vector3(-0.02, -0.25, 0.30), Vector3(-0.10, 0.26, 0.96), Vector3(-0.86, -0.10, 0.20), [0.08, 0.62, 0.70, 0.76, 0.52]],
	"abre": [Vector3(0.03, -0.27, 0.29), Vector3(0.10, 0.24, 0.96), Vector3(-0.55, 0.80, 0.15), [0.08, 0.11, 0.16, 0.23, 0.04]],
	"encoge": [Vector3(0.08, -0.32, 0.24), Vector3(0.32, 0.06, 0.94), Vector3(-0.20, 0.98, 0.0), [0.15, 0.20, 0.26, 0.34, 0.08]],
	# --- gestos de la lámina «gestos con las manos»: [muñeca desde el hombro (fuera, arriba, delante), hacia dónde van los dedos, hacia dónde mira la palma,
	#     dedos (índice, corazón, anular, meñique, pulgar: 0 abierto · 1 cerrado), y, si hace falta, hacia dónde cae el codo]
	"g_senalar": [Vector3(-0.05, 0.02, 0.54), Vector3(0.0, 0.0, 1.0), Vector3(-0.75, -0.65, 0.0), [0.0, 0.88, 0.92, 0.95, 0.62]],
	"g_ven": [Vector3(0.0, -0.06, 0.36), Vector3(0.0, 0.62, 0.78), Vector3(0.0, 0.70, -0.70), [0.46, 0.50, 0.55, 0.60, 0.18]],
	"g_detener": [Vector3(0.0, 0.08, 0.43), Vector3(0.0, 1.0, 0.12), Vector3(0.0, -0.12, 1.0), [0.0, 0.0, 0.0, 0.02, 0.0]],
	"g_ok": [Vector3(0.10, 0.08, 0.26), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), [0.62, 0.0, 0.0, 0.04, 0.70]],
	"g_pregunta": [Vector3(0.10, -0.10, 0.33), Vector3(0.28, 0.0, 0.96), Vector3(0.0, 1.0, 0.0), [0.08, 0.11, 0.15, 0.20, 0.04]],
	"g_desconoce": [Vector3(0.20, -0.04, 0.26), Vector3(0.50, 0.10, 0.86), Vector3(-0.10, 0.99, 0.0), [0.10, 0.14, 0.18, 0.24, 0.04]],
	"g_menton": [Vector3(0.0, 1.690, 0.165), Vector3(-0.30, 0.95, 0.0), Vector3(-0.30, 0.0, -0.95), [0.30, 0.86, 0.90, 0.92, 0.18], Vector3(0.30, -1.0, 0.25), "Head", 0.095],
	"g_cruza": [Vector3(-0.24, -0.27, 0.17), Vector3(-1.0, 0.05, 0.05), Vector3(0.0, 0.25, -0.97), [0.30, 0.34, 0.38, 0.44, 0.20]],
	"g_silencio": [Vector3(0.012, 1.786, 0.180), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), [0.0, 0.92, 0.95, 0.96, 0.70], Vector3(0.35, -1.0, 0.20), "Head", 0.150],
	"g_amenaza": [Vector3(-0.03, -0.10, 0.50), Vector3(0.0, -0.22, 0.97), Vector3(-0.60, -0.80, 0.0), [0.0, 0.90, 0.94, 0.96, 0.30]],
	"g_puno_alto": [Vector3(0.10, 0.20, 0.14), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), [1.0, 1.0, 1.0, 1.0, 0.85], Vector3(0.75, -0.60, 0.10)],
	"g_punos": [Vector3(0.05, 0.03, 0.23), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), [1.0, 1.0, 1.0, 1.0, 0.85]],
	"g_palmas": [Vector3(-0.15, -0.10, 0.28), Vector3(0.0, 0.90, 0.44), Vector3(-1.0, 0.0, 0.0), [0.02, 0.02, 0.03, 0.05, 0.05]],
	"g_cara": [Vector3(0.036, 1.850, 0.160), Vector3(0.0, 1.0, -0.10), Vector3(0.0, 0.0, -1.0), [0.14, 0.14, 0.16, 0.20, 0.10], Vector3(0.45, -1.0, 0.20), "Head", 0.160],
	"g_hombro": [Vector3(-0.215, 1.585, 0.085), Vector3(-0.90, 0.35, -0.25), Vector3(0.10, -0.55, -0.83), [0.34, 0.36, 0.40, 0.44, 0.20], Vector3(0.25, -0.90, 0.45), "spine_03", 0.085],
	"g_frente": [Vector3(0.0, 1.885, 0.150), Vector3(-0.85, 0.50, 0.0), Vector3(0.0, 0.0, -1.0), [0.16, 0.18, 0.20, 0.26, 0.14], Vector3(0.75, -0.55, 0.45), "Head", 0.075],
	"g_victoria": [Vector3(0.14, 0.24, 0.12), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), [0.0, 0.0, 0.95, 0.97, 0.85], Vector3(0.75, -0.60, 0.10)],
	"g_cintura": [Vector3(0.07, -0.40, 0.02), Vector3(-0.35, -0.55, 0.75), Vector3(-0.95, 0.0, -0.30), [0.30, 0.32, 0.34, 0.38, 0.10], Vector3(0.95, -0.20, -0.25)],
	"g_saludo": [Vector3(0.18, 0.20, 0.16), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), [0.0, 0.0, 0.02, 0.05, 0.0], Vector3(0.75, -0.60, 0.10)],
	"g_arriba": [Vector3(0.14, 0.42, 0.04), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), [0.04, 0.04, 0.06, 0.10, 0.02], Vector3(0.80, -0.45, 0.20)],
	"g_cabeza": [Vector3(0.062, 1.945, 0.045), Vector3(-0.90, 0.25, -0.25), Vector3(0.0, -1.0, 0.0), [0.22, 0.24, 0.26, 0.30, 0.14], Vector3(0.90, 0.10, 0.25), "Head", 0.080],
	"g_empuja": [Vector3(0.0, 0.0, 0.48), Vector3(0.0, 1.0, 0.10), Vector3(0.0, -0.10, 1.0), [0.02, 0.02, 0.03, 0.05, 0.04]],
	"g_invita": [Vector3(0.20, -0.10, 0.36), Vector3(0.55, 0.0, 0.84), Vector3(0.0, 1.0, 0.0), [0.06, 0.08, 0.12, 0.16, 0.02]],
	"g_oido": [Vector3(0.100, 1.805, 0.010), Vector3(0.0, 1.0, 0.0), Vector3(0.45, 0.0, 0.89), [0.20, 0.22, 0.24, 0.30, 0.10], Vector3(0.80, -0.55, 0.30), "Head", 0.090],
	# --- poses de actitud de pie
	"g_cruza_d": [Vector3(-0.330, -0.235, 0.215), Vector3(-1.0, 0.12, -0.10), Vector3(0.0, 0.20, -0.98), [0.30, 0.32, 0.36, 0.42, 0.16], Vector3(0.55, -0.80, 0.20)],
	"g_cruza_i": [Vector3(-0.185, -0.290, 0.165), Vector3(-1.0, 0.30, -0.15), Vector3(0.0, 0.30, -0.95), [0.62, 0.66, 0.70, 0.74, 0.40], Vector3(0.55, -0.80, 0.20)],
	"g_bolsillo": [Vector3(0.030, -0.500, 0.085), Vector3(-0.12, -0.97, 0.20), Vector3(-0.90, 0.0, -0.40), [0.55, 0.58, 0.60, 0.62, 0.05], Vector3(0.80, -0.30, -0.50)],
	"g_bebe": [Vector3(-0.005, 1.745, 0.245), Vector3(-0.90, 0.40, 0.10), Vector3(-0.10, -0.25, -0.96), [0.55, 0.58, 0.60, 0.62, 0.30], Vector3(0.55, -0.75, 0.30), "Head", 0.120],
	"g_movil": [Vector3(0.050, 1.385, 0.300), Vector3(-0.60, 0.60, 0.50), Vector3(-0.20, 0.55, -0.80), [0.35, 0.40, 0.42, 0.45, 0.25], Vector3(0.40, -0.90, 0.10), "spine_03", 0.100],
	"g_movil_lado": [Vector3(0.300, 1.400, 0.270), Vector3(-0.30, 0.80, 0.50), Vector3(-0.20, 0.55, -0.80), [0.35, 0.40, 0.42, 0.45, 0.25], Vector3(0.80, -0.60, 0.10), "spine_03", 0.100],
	"g_nuca": [Vector3(0.020, 1.715, -0.075), Vector3(-0.95, 0.10, -0.25), Vector3(0.0, 0.10, 0.99), [0.26, 0.28, 0.30, 0.34, 0.16], Vector3(0.90, 0.35, 0.15), "Head", 0.085],
	"g_insulto": [Vector3(0.10, 0.02, 0.28), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0), [0.94, 0.0, 0.94, 0.97, 0.80]]}

## GESTOS CON NOMBRE para las escenas: nombre -> [mano izquierda, mano derecha, expresión de la cara]. `haz("pensar")` lo pone y `haz("")` lo quita.
const GESTOS := {
	"senalar": ["", "g_senalar", "determinado"], "ven_aqui": ["", "g_ven", "confiado"], "detener": ["", "g_detener", "enojado"], "ok": ["", "g_ok", "alegre"],
	"preguntar": ["g_pregunta", "g_pregunta", "confundido"], "desconocer": ["g_desconoce", "g_desconoce", "confundido"], "pensar": ["g_cruza", "g_menton", "pensativo"],
	"silencio": ["", "g_silencio", "determinado"], "amenaza": ["", "g_amenaza", "enojado"], "festejar": ["", "g_puno_alto", "feliz"], "animar": ["g_punos", "g_punos", "alegre"],
	"aplaudir": ["g_palmas", "g_palmas", "alegre"], "gracias": ["g_palmas", "g_palmas", "alivio"], "tristeza": ["g_cara", "g_cara", "muy_triste"],
	"dolor": ["", "g_hombro", "dolor"], "cansancio": ["", "g_frente", "cansado"], "victoria": ["g_victoria", "g_victoria", "feliz"], "seguro": ["g_cintura", "g_cintura", "confiado"],
	"saludar": ["", "g_saludo", "alegre"], "celebrar": ["g_arriba", "g_arriba", "risa"], "desesperado": ["g_cabeza", "g_cabeza", "frustrado"], "empujar": ["g_empuja", "g_empuja", "enojado"],
	"brazos_cruzados": ["g_cruza_i", "g_cruza_d", "neutro"], "manos_bolsillos": ["g_bolsillo", "g_bolsillo", "neutro"], "relajado": ["g_bolsillo", "g_nuca", "confiado"],
	"mirando_arriba": ["g_bolsillo", "g_bolsillo", "mirando_arriba"], "mirando_lado": ["g_bolsillo", "g_bolsillo", "mirando_lado"], "despreocupado": ["g_desconoce", "g_desconoce", "confiado"],
	"gesticulando": ["g_invita", "g_pregunta", "neutro"],
	"beber": ["", "g_bebe", "neutro"], "menu_movil": ["", "g_movil_lado", "mirando_movil_der"], "menu_movil_izq": ["g_movil_lado", "", "mirando_movil_izq"], "usar_movil": ["", "g_movil", "mirando_abajo"],
	"invitar": ["", "g_invita", "alegre"], "insultar": ["", "g_insulto", "enojado"], "explicar": ["g_pregunta", "g_invita", "neutro"], "escuchar": ["", "g_oido", "pensativo"], "asustado": ["g_detener", "g_detener", "con_miedo"]}
var fijo := ["", ""]               # gesto mantenido por una escena (ver `haz`)
func haz(nombre: String) -> bool:
	if nombre == "":
		fijo = ["", ""]
		if human.mirada: human.mirada.emocion("neutro")
		return true
	if not GESTOS.has(nombre):
		return false
	fijo = [GESTOS[nombre][0], GESTOS[nombre][1]]
	if human.mirada: human.mirada.emocion(String(GESTOS[nombre][2]))
	return true

var human: HumanModel
var guion := []
var t := 0.0
var automatico := false
var _az := RandomNumberGenerator.new()
var _m := {}                 # lado -> estado
var _golpe := 0.0
var _ac := 0.0
var _sig := 0.0
var _auto := ["", ""]

func _init(h: HumanModel) -> void:
	human = h
	_az.seed = 11
	for sd in ["l", "r"]:
		var p: Array = POSE.palma
		_m[sd] = {"p": Vector3(0.09, -0.50, 0.05), "v": Vector3.ZERO, "f": Vector3(0, -0.7, 0.7), "n": Vector3(-1, 0, 0), "d": [0.4, 0.44, 0.48, 0.52, 0.3], "w": 0.0, "wv": 0.0, "f0": p[1]}

func _elige() -> void:
	var acento: float = human.mirada.habla.acento if human.mirada else 0.0
	_sig -= 1.0 / 60.0
	if acento > 0.6 and _ac <= 0.6 and _sig <= 0.0:
		_sig = _az.randf_range(1.0, 2.2)
		var c := _az.randf()
		_auto = ["", "palma"] if c < 0.34 else (["dos", "dos"] if c < 0.54 else (["", "pinza"] if c < 0.68 else (["", "pecho"] if c < 0.78 else (["encoge", "encoge"] if c < 0.86 else (["", "senala"] if c < 0.93 else ["", "abre"])))))
	elif _sig < -1.2:
		_auto = ["", ""]
	if acento > 0.6 and _ac <= 0.6: _golpe = 1.0
	_ac = acento

## Vida en reposo: de vez en cuando, y nunca dos seguidos iguales, se rasca (cabeza, codo, antebrazo), mira alrededor, se mira
## y alisa la ropa o levanta un pie y mira si ha pisado algo. Tras una caída alta suele rascarse la cabeza.
const DURA := {"cabeza": 2.5, "codo": 2.7, "antebrazo": 2.9, "ropa": 3.6, "alrededor": 4.6, "suela": 4.8}
const PESO := {"cabeza": 0.14, "codo": 0.14, "antebrazo": 0.14, "ropa": 0.18, "alrededor": 0.26, "suela": 0.14}
var clase := ""                    # gesto en curso
var rasca := -1.0                  # segundos que lleva (-1 = ninguno)
var rascados := 0
var _rs := "r"                     # mano que rasca / pie que se levanta
var _espera := 0.0                 # cuenta atrás para el siguiente
var _desde := 99.0
var _recupera := 0.0
var _pronto := -1.0                # tras una caída: empieza dentro de un momento
var _ultimo := ""
var ocupado := false               # el cuerpo está haciendo otra cosa (soltar brazos, botar...)
var quieto_w := 0.0                # 0-1: dedos vivos en reposo

func tras_caida() -> void:
	if _desde > 8.0 and rasca < 0.0 and _az.randf() < 0.6: _pronto = _az.randf_range(0.45, 0.8); _recupera = 0.0

func empieza_rasca(lado := "", que := "cabeza") -> void:
	clase = que
	_ultimo = que
	rasca = 0.0
	rascados += 1
	_desde = 0.0
	_pronto = -1.0
	_rs = lado if lado != "" else ("r" if _az.randf() < 0.75 else "l")
	_espera = _az.randf_range(7.0, 14.0)
	_pie.clear()

func _sortea() -> String:
	var r := _az.randf()
	for k: String in PESO:
		r -= PESO[k]
		if r <= 0.0: return k if k != _ultimo else "alrededor" if _ultimo != "alrededor" else "ropa"
	return "alrededor"

## 0-1 con entrada y salida suaves del gesto en curso
func fuerza(entra := 0.55, sale := 0.6) -> float:
	if rasca < 0.0: return 0.0
	return smoothstep(0.0, entra, rasca) * (1.0 - smoothstep(DURA[clase] - sale, DURA[clase], rasca))

## quieto = de pie, sin moverse, sin hablar y sin estar sacudiéndose
func vida(dt: float, quieto: bool) -> void:
	# con un gesto o una emoción de escena puestos no se rasca ni se mira la ropa: actúa
	if fijo[0] != "" or fijo[1] != "" or (human.mirada and human.mirada._emo_meta != Vector4.ZERO):
		if rasca >= 0.0:
			rasca = -1.0
			_pie.clear()
		_espera = maxf(_espera, 3.0)
		_pronto = 0.0
		quieto_w = move_toward(quieto_w, 0.0, dt * 1.6)
		return
	_desde += dt
	quieto_w = move_toward(quieto_w, 1.0 if quieto else 0.0, dt * 1.6)
	if _espera <= 0.0: _espera = _az.randf_range(5.0, 9.0)
	if not quieto:
		rasca = -1.0
		_pie.clear()
		_recupera += dt
		if _recupera > 3.5: _pronto = -1.0      # se ha ido corriendo: ya no viene a cuento
		return
	if rasca >= 0.0:
		rasca += dt
		if rasca > DURA[clase]:
			rasca = -1.0
			_pie.clear()
		return
	if _pronto > 0.0:
		_recupera = 0.0
		_pronto -= dt
		if _pronto <= 0.0: empieza_rasca()
		return
	if ocupado: return
	_espera -= dt
	if _espera <= 0.0: empieza_rasca("", _sortea())

## hacia dónde se inclina la cabeza (cabeceo, giro a la izquierda, ladeo)
func cabeza() -> Vector3:
	if rasca < 0.0: return Vector3.ZERO
	var s := 1.0 if _rs == "r" else -1.0      # el brazo rascado es el contrario
	match clase:
		"cabeza": return Vector3(0.10, 0.0, -0.13 * s)
		"codo": return Vector3(0.30, 0.42 * s, 0.0) * fuerza()
		"antebrazo": return Vector3(0.42, 0.20 * s, 0.0) * fuerza()
		"suela": return Vector3(0.50, 0.12 * s, 0.0) * fuerza(0.9)
		"ropa": return Vector3(0.52 if rasca < 2.1 else 0.46, 0.0 if rasca < 2.1 else 0.40 * s, 0.0) * fuerza()
		"alrededor":
			var u := rasca / float(DURA[clase])
			return Vector3(0.02, 0.62 * s * (smoothstep(0.04, 0.22, u) - 2.0 * smoothstep(0.44, 0.66, u) + smoothstep(0.86, 1.0, u)), 0.0)
	return Vector3.ZERO

## Mirarse la suela: el pie se cruza por delante de la otra pierna, las dos manos lo sujetan y la planta mira hacia la cara
var _pie := {}
func suela(der: Vector3, fr: Vector3) -> Dictionary:
	var sk := human.skeleton
	var g3 := sk.global_transform
	var otro := "l" if _rs == "r" else "r"
	var s := 1.0 if _rs == "r" else -1.0
	var pt := func(b: String) -> Vector3: return (g3 * sk.get_bone_global_pose(sk.find_bone(b))).origin
	if _pie.is_empty():
		_pie = {"tob": pt.call("foot_" + _rs), "bola": pt.call("ball_" + _rs), "tob2": pt.call("foot_" + otro), "bola2": pt.call("ball_" + otro)}
	var w := fuerza(1.0, 1.0)
	var cad: Vector3 = pt.call("thigh_" + _rs)
	var fin := cad - der * s * 0.20 + fr * 0.31 - Vector3.UP * 0.115
	var tob := (_pie.tob as Vector3).lerp(fin, w) + (der * s * 0.10 + fr * 0.10) * sin(w * PI)
	var polo := (fr * (1.0 - 0.35 * w) + der * s * 0.95 * w - Vector3.UP * 0.35 * w).normalized()
	return {"w": w, "tob": tob, "polo": polo, "s": s, "otro": otro, "cad": cad}

## Gestos que tocan la cabeza o el tronco: el punto va en el modelo en reposo (x hacia el lado de la propia mano) y sigue al hueso,
## cabeceo de la cara incluido. Devuelve dónde va la muñeca, vista desde el hombro: (fuera, arriba, delante).
func _ancla(sk: Skeleton3D, g3: Transform3D, sd: String, p: Array, der: Vector3, fr: Vector3) -> Vector3:
	var b := sk.find_bone(String(p[5]))
	var ua := sk.find_bone("upperarm_" + sd)
	if b < 0: return Vector3(0.09, -0.30, 0.20)
	var pt := Vector3((p[0] as Vector3).x * signf(sk.get_bone_global_rest(ua).origin.x), (p[0] as Vector3).y, (p[0] as Vector3).z)
	var gl := sk.get_bone_global_pose(b)
	var v := gl.basis * (sk.get_bone_global_rest(b).affine_inverse() * pt)
	if String(p[5]) == "Head" and human.mirada:      # la cabeza todavía no lleva el giro de la mirada de esta imagen: se lo pongo
		var rs := (gl.basis * sk.get_bone_global_rest(b).basis.inverse()).orthonormalized()
		v = rs * Basis.from_euler(human.mirada._vuelve) * rs.inverse() * v
	var s := -1.0 if sd == "l" else 1.0
	var d: Vector3 = g3 * (gl.origin + v) - (g3 * sk.get_bone_global_pose(ua)).origin
	return Vector3(d.dot(der) * s, d.y, d.dot(fr)) - (p[1] as Vector3).normalized() * float(p[6])

func vivo() -> bool: return float(_m.l.w) > 0.004 or float(_m.r.w) > 0.004 or fijo[0] != "" or fijo[1] != ""

## Posturas que dependen de otra parte del cuerpo: rascarse el brazo contrario, alisarse la camiseta, sujetar el pie
func _pose_reposo(sd: String, g3: Transform3D, der: Vector3, fr: Vector3) -> Array:
	if clase == "cabeza": return _pose_rasca(sd, g3, der, fr) if sd == _rs else []
	if clase == "alrededor": return []
	var sk := human.skeleton
	var s := -1.0 if sd == "l" else 1.0
	var ho := (g3 * sk.get_bone_global_pose(sk.find_bone("upperarm_" + sd))).origin
	var loc := func(v: Vector3) -> Vector3: return Vector3(v.dot(der) * s, v.y, v.dot(fr))
	var dur: float = DURA[clase]
	if clase == "ropa":
		if rasca > 2.0 or rasca < 0.15: return []
		var u := smoothstep(0.7, 1.7, rasca)      # del pecho a la barriga, alisando
		return [Vector3(-0.10, lerpf(-0.17, -0.40, u), lerpf(0.235, 0.215, u)), Vector3(-0.80, lerpf(0.35, -0.25, u), 0.12), Vector3(-0.12, 0.0, -1.0), [0.10, 0.13, 0.17, 0.22, 0.05]]
	if clase == "suela":
		if rasca < 0.45 or rasca > dur - 0.75: return []
		var q := suela(der, fr)
		var fin: Vector3 = q.tob
		var sp := -der * float(q.s)                  # la espinilla va de la rodilla (fuera) al pie (dentro)
		var mira := 0.012 * sin(rasca * 3.1)
		var bola := (g3 * sk.get_bone_global_pose(sk.find_bone("ball_" + _rs))).origin
		if sd == _rs:                              # la mano del mismo lado, en la puntera: pulgar en el empeine, dedos por la suela
			var f2 := (sp * 0.50 - Vector3.UP * 0.66 + fr * 0.42).normalized()
			var mu2 := bola + Vector3.UP * (0.030 + mira) - sp * 0.045 - f2 * 0.088
			return [loc.call(mu2 - ho), loc.call(f2), loc.call((sp * 0.80 - Vector3.UP * 0.15 - fr * 0.45).normalized()), [0.44, 0.48, 0.52, 0.56, 0.32]]
		var f3 := (-sp * 0.42 - Vector3.UP * 0.86 - fr * 0.10).normalized()      # la otra abraza el talón
		var mu := fin - sp * 0.030 + Vector3.UP * (0.012 + mira) - f3 * 0.085
		return [loc.call(mu - ho), loc.call(f3), loc.call((-sp * 0.85 + Vector3.UP * 0.35).normalized()), [0.46, 0.50, 0.54, 0.58, 0.30]]
	# codo y antebrazo: el brazo contrario se ofrece por delante y la otra mano rasca
	if sd != _rs:
		if clase == "codo": return [Vector3(-0.13, -0.17, 0.27), Vector3(-0.75, 0.45, 0.45), Vector3(0.1, -0.3, -1.0), [0.42, 0.46, 0.50, 0.54, 0.30]]
		return [Vector3(-0.09, -0.25, 0.33), Vector3(-0.45, -0.05, 0.90), Vector3(-0.35, -0.94, 0.0), [0.34, 0.38, 0.42, 0.46, 0.22]]
	if rasca < 0.12: return []
	var otro := "l" if sd == "r" else "r"
	var codo := (g3 * sk.get_bone_global_pose(sk.find_bone("lowerarm_" + otro))).origin
	var mano := (g3 * sk.get_bone_global_pose(sk.find_bone("hand_" + otro))).origin
	var va := smoothstep(0.7, 0.95, rasca) * (1.0 - smoothstep(dur - 0.8, dur - 0.55, rasca))
	var vv := sin(rasca * TAU * 3.0) * va
	var eje := (mano - codo).normalized()
	var punto := codo + eje * (0.02 + 0.014 * vv) - Vector3.UP * 0.035 + fr * 0.02
	var f := (-der * s * 0.92 - fr * 0.10 - Vector3.UP * 0.25).normalized()
	var palma := (Vector3.UP * 0.35 - fr * 0.9).normalized()
	if clase == "antebrazo":
		punto = codo.lerp(mano, 0.52 + 0.10 * sin(rasca * 1.7)) + eje * 0.018 * vv + Vector3.UP * 0.042
		f = (-der * s * 0.80 + fr * 0.30 - Vector3.UP * 0.42).normalized()
		palma = (-Vector3.UP * 0.9 - der * s * 0.25).normalized()
	var mu3 := punto - f * 0.158
	return [loc.call(mu3 - ho), loc.call(f), loc.call(palma), [0.36 + 0.17 * vv, 0.40 + 0.18 * vv, 0.42 + 0.17 * sin(rasca * TAU * 3.0 - 0.5) * va, 0.46 + 0.14 * sin(rasca * TAU * 3.0 - 0.9) * va, 0.25]]

func golpe() -> void: _golpe = 1.0

## las yemas en el pelo, por encima de la oreja; la muñeca va y viene y los dedos rascan
func _pose_rasca(sd: String, g3: Transform3D, der: Vector3, fr: Vector3) -> Array:
	var sk := human.skeleton
	var hb := sk.find_bone("Head")
	var de := g3 * sk.get_bone_global_pose(hb) * sk.get_bone_global_rest(hb).affine_inverse()
	var s := -1.0 if sd == "l" else 1.0
	var ho := (g3 * sk.get_bone_global_pose(sk.find_bone("upperarm_" + sd))).origin
	var va := smoothstep(0.45, 0.7, rasca) * (1.0 - smoothstep(1.9, 2.15, rasca))
	var vaiven := sin(rasca * TAU * 3.4) * va
	var punto := de * Vector3(-0.055 * s, 1.915 + 0.010 * vaiven, 0.010 - 0.012 * vaiven)
	var f := (-der * s * 0.62 + Vector3.UP * 0.42 - fr * 0.66).normalized()
	var mu := punto - f * 0.138
	var cen := de * Vector3(0, 1.86, 0.02)
	var loc := func(v: Vector3) -> Vector3: return Vector3(v.dot(der) * s, v.y, v.dot(fr))
	return [loc.call(mu - ho), loc.call(f), loc.call((cen - mu).normalized()), [0.34 + 0.16 * vaiven, 0.38 + 0.18 * vaiven, 0.40 + 0.18 * sin(rasca * TAU * 3.4 - 0.5) * va, 0.42 + 0.14 * sin(rasca * TAU * 3.4 - 0.9) * va, 0.25]]

var suelta := false                # se echa a andar: las manos vuelven solas, sin tirón
var aguanta := false               # …salvo que lleve algo en la mano (el teléfono): lo sigue sujetando al andar
func aplica(dt: float) -> void:
	t += dt
	var q := ["", ""]
	if not guion.is_empty():
		for g in guion:
			if t >= float(g[0]):
				q = [g[1], g[2]]
				if t - float(g[0]) < dt * 1.01 and g.size() > 3: _golpe = 1.0
	elif fijo[0] != "" or fijo[1] != "":
		q = [fijo[0], fijo[1]]
	elif automatico:
		_elige()
		q = _auto
	_golpe = move_toward(_golpe, 0.0, dt * 3.6)
	var sk := human.skeleton
	var g3 := sk.global_transform
	var c := g3 * sk.get_bone_global_pose(sk.find_bone("spine_03"))
	var a := (g3 * sk.get_bone_global_pose(sk.find_bone("upperarm_r"))).origin - (g3 * sk.get_bone_global_pose(sk.find_bone("upperarm_l"))).origin
	var der := Vector3(a.x, 0, a.z).normalized()
	var fr := Vector3.UP.cross(der).normalized()
	for i in 2:
		var sd: String = ["l", "r"][i]
		var m: Dictionary = _m[sd]
		var pr: Array = _pose_reposo(sd, g3, der, fr) if rasca >= 0.0 else []
		var ras := not pr.is_empty()
		if ras: q[i] = "rasca"
		var hay: bool = q[i] != "" and not suelta
		# peso del gesto con arranque y final suaves
		m.wv += ((1.0 if hay else 0.0) - m.w) * 70.0 * dt - m.wv * 15.0 * dt
		m.w = clampf(m.w + m.wv * dt, 0.0, 1.0)
		if hay:
			var p: Array = pr if ras else POSE[q[i]]
			var gol := sin(_golpe * PI) * 0.034
			var base: Vector3 = _ancla(sk, g3, sd, p, der, fr) if not ras and p.size() > 5 else (p[0] as Vector3)
			var meta: Vector3 = base + Vector3(0.007 * sin(t * 1.9 + i * 2.0), 0.008 * sin(t * 2.7 + i) - gol, 0.008 * sin(t * 1.3 + i * 1.4) + gol * 0.5)
			m.v += (meta - m.p) * (62.0 - 8.0 * i) * dt - m.v * 14.2 * dt      # llega con un pelín de rebote
			m.p += m.v * dt
			var kd := 1.0 - exp(-dt * 8.0)
			var quiere := ((p[1] as Vector3) - Vector3(0, clampf(m.v.y * 0.35, -0.35, 0.35), 0) - Vector3(clampf(m.v.x * 0.25, -0.3, 0.3), 0, 0)).normalized()      # la mano se queda atrás de la muñeca
			m.f = (m.f as Vector3).normalized().slerp(quiere, kd)
			m.n = ((m.n as Vector3).normalized().lerp((p[2] as Vector3).normalized(), kd)).normalized()
			for k in 5:
				var ret := 7.5 - 0.7 * k
				# cada dedo a su aire: se recogen entre palabras y se abren uno tras otro (del meñique al índice) en la sílaba fuerte
				var ola := 0.045 * sin(t * 1.15 - k * 0.45 + i * 1.9) + 0.02 * sin(t * (2.1 - 0.2 * k) + k * 1.3)
				var abre := 0.20 * smoothstep(0.0, 0.35, _golpe - 0.06 * (3 - mini(k, 3))) if _golpe > 0.0 else 0.0
				var suelto := 0.35 if q[i] in ["agarra", "pinza", "senala"] else (0.0 if ras or String(q[i]).begins_with("g_") else 1.0)
				m.d[k] = lerpf(m.d[k], clampf(float(p[3][k]) + (0.10 + ola - abre) * suelto, -0.04, 1.0), 1.0 - exp(-dt * (ret + 4.0)))
		else:
			m.p = (m.p as Vector3).lerp(Vector3(0.09, -0.46, 0.10), 1.0 - exp(-dt * 3.5)); m.v = Vector3.ZERO
		if m.w < 0.004:
			# en reposo los dedos no están muertos: se abren y se cierran un poco, cada uno a su aire
			var dd := []
			for k in 5: dd.append([0.34, 0.39, 0.44, 0.50, 0.26][k] + (0.13 * sin(t * (0.75 + 0.13 * k) + k * 0.9 + i * 2.3) + 0.09 * sin(t * (1.9 - 0.21 * k) + k * 2.2 + i)))
			m.d = dd
			if quieto_w > 0.01: human.dedos_gesto[sd] = [dd, quieto_w * 0.9]
			else: human.dedos_gesto.erase(sd)
			continue
		var s := -1.0 if sd == "l" else 1.0
		var mundo := func(v: Vector3) -> Vector3: return der * (v.x * s) + Vector3.UP * v.y + fr * v.z
		var ho := (g3 * sk.get_bone_global_pose(sk.find_bone("upperarm_" + sd))).origin
		var u := smoothstep(0.0, 1.0, float(m.w))
		human.manos_fin[sd] = [ho + (mundo.call(m.p) as Vector3), mundo.call(Vector3(0.95, -0.35, 0.45) if ras and clase == "cabeza" else (Vector3(1.0, -0.30, -0.55) if clase == "suela" else Vector3(0.85, -0.75, -0.10) if ras else ((POSE[q[i]][4] as Vector3) if q[i] != "" and (POSE[q[i]] as Array).size() > 4 and POSE[q[i]][4] != null else Vector3(0.40, -1.0, -0.55)))), (mundo.call(m.f) as Vector3).normalized(), (mundo.call(m.n) as Vector3).normalized(), u, u]
		human.dedos_gesto[sd] = [m.d, maxf(u, quieto_w * 0.9)]
