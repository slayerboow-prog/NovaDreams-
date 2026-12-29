class_name CaraMusculos
extends RefCounted
## MÚSCULOS DE LA CARA: dieciséis por lado, cada uno con su fuerza y su velocidad. Las EXPRESIONES son mezclas de músculos (más
## mandíbula, párpado y labios) y las SECUENCIAS las encadenan en el tiempo desde un archivo. AtletaMirada los pinta en la piel.

const NOMBRES := ["corrugador", "frontal_dentro", "frontal_fuera", "frontal", "procer", "nasal", "ala", "orbicular",
	"elevador_labio", "cigomatico", "risorio", "depresor_comisura", "depresor_labio", "orbicular_boca", "borde", "platisma"]
## Cuánto tarda cada uno: el ceño y la frente son lentos, el párpado y los labios rápidos.
const VEL := [11.0, 9.0, 9.0, 9.0, 11.0, 14.0, 14.0, 18.0, 15.0, 11.0, 12.0, 9.0, 14.0, 15.0, 15.0, 9.0]
## "x": [izquierdo, derecho] cuando no son iguales: nadie gesticula simétrico. `boca` mandíbula · `par` párpado (−1 muy abierto … 1 cerrado)
## · `son` sonrisa · `labios` [redondos, sube el de arriba, baja el de abajo, apretados]
const EXPRESIONES := {
	"neutra": {},
	"serio": {"corrugador": [0.62, 0.55], "procer": 0.40, "nasal": 0.10, "borde": 0.10, "par": 0.14, "labios": [0, 0, 0, 0.35]},
	"concentrado": {"corrugador": [0.85, 0.72], "procer": 0.55, "orbicular": 0.8, "nasal": 0.18, "par": 0.24, "labios": [0, 0, 0, 0.55]},
	"grito": {"corrugador": [1.0, 0.92], "procer": 0.9, "nasal": [0.95, 0.80], "ala": 1.0, "orbicular": 1.0, "elevador_labio": 0.35, "risorio": 0.35, "platisma": 0.7,
		"boca": 1.0, "par": 0.20, "labios": [0, 0.55, 0.75, 0]},
	"aprieta": {"corrugador": [0.85, 0.75], "procer": 0.65, "nasal": [0.45, 0.38], "ala": 0.7, "orbicular": 0.85, "risorio": 0.30, "platisma": 0.45, "boca": 0.12, "par": 0.18, "labios": [0, 0.80, 0.45, 0], "fiera": [1.0, 0.0]},      # dientes apretados y a la vista
	"grito_i": {"corrugador": [0.85, 0.78], "procer": 0.7, "nasal": [0.55, 0.45], "ala": 0.8, "orbicular": 0.85, "risorio": 0.55, "platisma": 0.6, "boca": 0.17, "par": 0.16, "labios": [0, 0.85, 0.55, 0], "fiera": [1.0, 0.0]},      # «YYY…»
	"grito_a": {"corrugador": [0.85, 0.75], "procer": 0.7, "nasal": [0.5, 0.42], "ala": 0.9, "orbicular": 0.8, "risorio": 0.18, "platisma": 0.6, "boca": 1.0, "par": 0.08, "labios": [0.12, 0.25, 0.40, 0], "fiera": [0.0, 1.0]},      # «…AAAA»
	"rabia": {"corrugador": [1.0, 0.95], "procer": 1.0, "nasal": [0.85, 0.65], "ala": 0.9, "orbicular": 0.7, "elevador_labio": 0.25, "risorio": 0.25, "platisma": 0.3, "par": 0.10, "labios": [0, 0.2, 0.2, 0.2]},
	"esfuerzo": {"corrugador": [0.9, 0.8], "procer": 0.7, "nasal": 0.55, "ala": 0.6, "orbicular": 1.0, "cigomatico": 0.12, "risorio": 0.45, "platisma": 0.6, "boca": 0.08, "par": 0.40, "labios": [0, 0.45, 0.45, 0]},
	"miedo": {"frontal_dentro": 1.0, "frontal": 0.55, "corrugador": 0.25, "ala": 0.4, "risorio": 0.35, "platisma": 0.5, "boca": 0.28, "par": -0.09, "labios": [0, 0, 0.2, 0]},
	"sorpresa": {"frontal": 1.0, "frontal_dentro": 0.45, "frontal_fuera": 0.5, "boca": 0.45, "par": -0.09, "labios": [0.25, 0, 0, 0]},
	"tristeza": {"frontal_dentro": [1.0, 0.9], "corrugador": 0.45, "depresor_comisura": 0.45, "par": 0.22, "labios": [0, 0, 0, 0.2]},
	"dolor": {"corrugador": 1.0, "frontal_dentro": 0.4, "procer": 0.6, "nasal": 0.7, "orbicular": 1.0, "risorio": 0.5, "platisma": 0.5, "boca": 0.18, "par": 0.62, "labios": [0, 0.35, 0.35, 0]},
	"asco": {"corrugador": 0.6, "procer": 0.7, "nasal": [1.0, 0.75], "elevador_labio": 0.35, "depresor_comisura": 0.25, "orbicular": 0.6, "par": 0.25},
	"desprecio": {"cigomatico": [0.35, 0.0], "frontal_fuera": [0.0, 0.35], "par": 0.14},
	"duda": {"frontal_fuera": [0.0, 1.0], "frontal": [0.0, 0.55], "corrugador": [0.45, 0.0], "par": 0.12, "labios": [0, 0, 0, 0.3]},
	"sonrisa": {"son": 0.55, "orbicular": 0.6},
	"risa": {"son": 1.0, "boca": 0.40, "orbicular": 1.0, "frontal": 0.2, "par": 0.15},
	"alivio": {"frontal_dentro": 0.4, "son": 0.22, "boca": 0.12, "par": 0.30, "labios": [0.25, 0, 0, 0]},
}

var meta := {}                        # expresión → cuánto (se mezclan)
var fijo := false                     # la manda una secuencia o una escena: el juego no la toca
var boca := 0.0
var son := 0.0
var fiera := Vector2.ZERO            # x dientes apretados · y grito: lo que no hace un músculo solo
var par := 0.0
var labios := Vector4.ZERO
var _v := PackedVector2Array()        # izquierda, derecha
var _t := 0.0
var _seq: Array = []
var _i := 0
var _sale := {}                       # expresión que se va → lo que le quedaba
var _x := 1.0
var _dura := 0.2
var mira: Variant = null              # Vector3 en ejes de la cabeza · "camara" · null
var cabeza := Vector3.ZERO            # cabeceo, giro, ladeo (rad)
var di := ""
var parpadea := false

func _init() -> void:
	_v.resize(16)

func expresa(nombre: String, fuerza := 1.0, dura := 0.2) -> void:
	_sale = meta.duplicate() if _x >= 1.0 else mezcla()
	meta = {} if nombre == "neutra" else {nombre: fuerza}
	_x = 0.0
	_dura = maxf(dura, 0.03)

func mezcla() -> Dictionary:
	var e := smoothstep(0.0, 1.0, _x)
	var m := {}
	for k: String in _sale: m[k] = float(_sale[k]) * (1.0 - e)
	for k: String in meta: m[k] = float(m.get(k, 0.0)) + float(meta[k]) * e
	return m

## Secuencia: lista de [{"t": s, "expresion": "rabia", "fuerza": 1, "dura": 0.3, "mira": "camara" | [x, y, z], "cabeza": [grados ×3], "parpadea": true, "di": "texto"}]
func actua(secuencia: Array) -> void:
	_seq = secuencia
	_i = 0
	_t = 0.0
	fijo = not _seq.is_empty()

static func lee(ruta: String) -> Array:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if j is Dictionary: j = (j as Dictionary).get("secuencia", [])
	return j if j is Array else []

func corta() -> void:
	_seq = []
	fijo = false
	mira = null
	cabeza = Vector3.ZERO
	expresa("neutra", 1.0, 0.3)

func paso(dt: float) -> void:
	_t += dt
	while _i < _seq.size() and float(_seq[_i].get("t", 0.0)) <= _t:
		var c: Dictionary = _seq[_i]
		_i += 1
		if c.has("expresion"): expresa(String(c.expresion), float(c.get("fuerza", 1.0)), float(c.get("dura", 0.25)))
		if c.has("mira"): mira = null if c.mira == null else (String(c.mira) if c.mira is String else Vector3(c.mira[0], c.mira[1], c.mira[2]))
		if c.has("cabeza"): cabeza = Vector3(c.cabeza[0], c.cabeza[1], c.cabeza[2]) * PI / 180.0
		if c.has("di"): di = String(c.di)
		if c.get("parpadea", false): parpadea = true
		if c.get("fin", false): corta()
	_x = minf(_x + dt / _dura, 1.0)
	var o := PackedVector2Array()
	o.resize(16)
	var b := 0.0
	var s := 0.0
	var p := 0.0
	var l := Vector4.ZERO
	var fi := Vector2.ZERO
	var mz := mezcla()
	for n: String in mz:
		var w := float(mz[n])
		var e: Dictionary = EXPRESIONES.get(n, {})
		b += float(e.get("boca", 0.0)) * w
		if e.has("fiera"): fi += Vector2(e.fiera[0], e.fiera[1]) * w
		s += float(e.get("son", 0.0)) * w
		p += float(e.get("par", 0.0)) * w
		if e.has("labios"): l += Vector4(e.labios[0], e.labios[1], e.labios[2], e.labios[3]) * w
		for i in 16:
			var q: Variant = e.get(NOMBRES[i])
			if q == null: continue
			o[i] += (Vector2(q[0], q[1]) if q is Array else Vector2(q, q)) * w
	for i in 16:
		# un músculo en tensión nunca está del todo quieto
		var viva := 1.0 + 0.035 * sin(_t * (5.1 + i * 0.37) + i * 2.1)
		_v[i] = _v[i].lerp(o[i] * viva, 1.0 - exp(-dt * float(VEL[i])))
	boca = lerpf(boca, b, 1.0 - exp(-dt * 17.0))
	son = lerpf(son, s, 1.0 - exp(-dt * 11.0))
	fiera = fiera.lerp(fi, 1.0 - exp(-dt * 16.0))
	par = lerpf(par, p, 1.0 - exp(-dt * 16.0))
	labios = labios.lerp(l, 1.0 - exp(-dt * 15.0))

func fuerza(n: String) -> float:
	var q := _v[NOMBRES.find(n)]
	return maxf(q.x, q.y)

## Los ocho que más tiran, para el sombreador: (músculo, izquierdo, derecho)
func activos() -> PackedVector3Array:
	var a: Array = []
	for i in 16:
		var f := maxf(absf(_v[i].x), absf(_v[i].y))
		if f > 0.015: a.append([f, i])
	a.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var r := PackedVector3Array()
	for k in mini(a.size(), 8): r.append(Vector3(a[k][1], _v[a[k][1]].x, _v[a[k][1]].y))
	return r
