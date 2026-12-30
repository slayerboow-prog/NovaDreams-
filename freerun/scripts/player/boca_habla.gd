class_name BocaHabla
extends RefCounted
## Del texto en español a la boca: cada sonido tiene su postura de mandíbula, labios y lengua, y se funde con los vecinos
## como al hablar (las vocales mandan en los labios; m, b y p cierran siempre; f muerde; z y d asoman la lengua).

## seis formas de la cara (AtletaMirada; aprendidas de una persona hablando) · labios apretados · labio mordido · lengua arriba · lengua fuera · cuánto manda en los labios
const POSTURA := {
	"a": [-0.853, -0.694, -0.549, 0.516, 0.254, 0.126, 0.00, 0.00, 0.00, 0.05, 0.54, 0.060],
	"e": [-0.598, -0.557, -0.277, 0.199, 0.181, 0.112, 0.00, 0.00, 0.25, 0.10, 0.70, 0.060],
	"i": [-0.547, -0.318, -0.170, 0.191, 0.402, 0.075, 0.00, 0.00, 0.45, 0.10, 0.63, 0.070],
	"o": [-0.359, -0.580, 0.663, 0.268, -0.267, 0.075, 0.00, 0.00, 0.05, -0.15, 2.16, 0.065],
	"u": [-0.241, -0.745, 1.024, 0.172, -0.071, 0.079, 0.00, 0.00, 0.15, -0.25, 2.16, 0.060],
	"m": [-0.135, -0.271, 0.117, -0.514, -0.113, -0.228, 1.00, 0.00, 0.10, 0.00, 2.20, 0.060],
	"b": [-0.136, -0.259, 0.141, -0.562, -0.011, -0.126, 0.35, 0.00, 0.05, 0.00, 1.26, 0.075],
	"f": [-0.112, -0.090, -0.002, -0.053, -0.298, 0.107, 0.00, 1.00, 0.00, 0.00, 1.40, 0.066],
	"s": [-0.357, -0.286, -0.012, -0.092, 0.261, 0.084, 0.00, 0.00, 0.40, 0.15, 0.50, 0.070],
	"z": [-0.365, -0.310, -0.089, 0.536, 0.391, -0.312, 0.00, 0.00, 0.30, 1.00, 0.50, 0.070],
	"d": [-0.333, -0.299, 0.161, -0.016, 0.112, -0.046, 0.00, 0.00, 0.80, 0.60, 0.78, 0.060],
	"t": [-0.363, -0.160, 0.160, 0.433, 0.352, 0.012, 0.00, 0.00, 0.90, 0.35, 0.45, 0.050],
	"n": [-0.585, -0.437, -0.298, 0.069, 0.277, 0.214, 0.00, 0.00, 1.00, 0.25, 0.49, 0.063],
	"l": [-0.475, -0.509, -0.154, -0.290, -0.164, 0.388, 0.00, 0.00, 1.00, 0.30, 0.35, 0.060],
	"r": [-0.675, -0.574, -0.361, 0.202, 0.026, 0.006, 0.00, 0.00, 0.95, 0.10, 0.30, 0.050],
	"k": [-0.705, -0.707, -0.364, 0.408, 0.221, 0.115, 0.00, 0.00, 0.10, -0.60, 0.30, 0.058],
	"j": [-0.467, -0.777, 0.071, 0.100, 0.416, 0.139, 0.00, 0.00, 0.05, -0.50, 0.35, 0.075],
	"y": [-0.532, -0.509, -0.362, 0.255, 0.069, 0.150, 0.00, 0.00, 0.55, 0.10, 0.60, 0.080],
	" ": [-0.280, -0.238, -0.199, -0.006, 0.087, 0.086, 0.0, 0.0, 0.1, 0.0, 0.8, 0.16]}
const HUECO := [-17.945, 2.597, -1.822, 2.186, 2.376, 0.474]      # mm entre los labios de cada forma
const LETRA := {"p": "m", "v": "b", "ñ": "y", "g": "k", "q": "k", "c": "k", "x": "s", "w": "u", "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u"}

const ABRE := [-1.044, -0.981, -0.690, 0.354, 0.570, 0.399]         # formas (AtletaMirada) que abren la boca 2 cm
const SONRIE := [0.011, 1.107, 0.425, -0.289, -0.403, -0.348]
const MORRO := [-0.206, -0.571, 0.943, 0.160, -0.337, -0.065]
const MENTON := [-0.539, -0.158, 0.029, -0.112, -0.109, -0.094]      # cuánto gira la mandíbula cada forma

var _s: Array = []            # [centro, anchura, postura, fuerza]
var _acentos: Array = []      # sílabas fuertes: ahí suben las cejas y asiente la cabeza
var acento := 0.0
var _t := 0.0
var _fin := 0.0
var _az := RandomNumberGenerator.new()

func decir(texto: String, dura := 0.0) -> void:
	var t := texto.to_lower()
	var x := 0.0
	_s.clear()
	_acentos.clear()
	var _ult := -0.5
	var i := 0
	while i < t.length():
		var c := t[i]
		var sig := t[i + 1] if i + 1 < t.length() else " "
		var k := c
		i += 1
		if c == "h":
			continue
		if c == "q" or c == "g" and sig == "u" and i + 1 < t.length() and t[i + 1] in "eiéí":
			k = "k"; i += 1 if sig == "u" else 0
		elif c == "c" and sig == "h" or c == "l" and sig == "l":
			k = "y"; i += 1
		elif c == "r" and sig == "r":
			k = "r"; i += 1
		elif c == "c" and sig in "eiéí":
			k = "z"
		elif c == "y":
			k = "i" if not sig in "aeiouáéíóú" else "y"
		elif LETRA.has(c):
			k = LETRA[c]
		if c in ",;:.…?!—\n":
			_s.append([x + (0.10 if c in ",;:" else 0.17), 0.09 if c in ",;:" else 0.15, POSTURA[" "], 1.0, -1.0])
			x += 0.16 if c in ",;:" else 0.28
			continue
		if not POSTURA.has(k) or k == " ":
			x += 0.012
			continue
		var voc: bool = k in "aeiou"
		var tono := c in "áéíóú"
		var d: float = POSTURA[k][11] * (1.25 if tono else 1.0)
		if tono or voc and x - _ult > 0.75:
			_acentos.append(x + d * 0.5); _ult = x; tono = true
		_s.append([x + d * 0.5, d * (0.80 if voc else 0.60), POSTURA[k], (1.22 if tono else _az.randf_range(0.72, 1.0)) if voc else 1.0, (1.25 if tono else 1.0) if voc else 0.0])
		x += d
	var f := dura / x if dura > 0.05 and x > 0.0 else 1.0
	for q in _s:
		q[0] *= f
		q[1] *= f
	for q in _acentos.size():
		_acentos[q] *= f
	_fin = x * f + 0.12
	_t = 0.0

func habla() -> bool:
	return _t < _fin and not _s.is_empty()

func calla() -> void:
	_s.clear()

func paso(dt: float) -> Array:
	_t += dt
	return en(_t)

## 0–5 formas · 6 apretados · 7 mordido · 8 lengua arriba · 9 lengua fuera
func en(t: float) -> Array:
	var r := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var wl := 0.10
	var wt := 0.02
	var wv := 0.0      # cuánto de lo que suena ahora es vocal (las pausas restan)
	for q in _s:
		var u: float = (t - q[0]) / q[1]
		if absf(u) > 2.6:
			continue
		var g := exp(-u * u)
		var p: Array = q[2]
		wl += g * p[10]
		wt += g
		wv += g * float(q[4])
		for j in 10:
			r[j] += p[j] * g * (1.0 if j > 7 else p[10] * q[3])
	for j in 10:
		r[j] /= wt if j > 7 else wl
	# La mandíbula marca las sílabas: se abre en la vocal (más en la tónica), casi se cierra en la consonante y se cierra en la
	# pausa. Sin esto todas las posturas llevaban la boca abierta y, fundidas, quedaba una boca abierta y quieta.
	var ab := 0.0
	for j in 6: ab += r[j] * ABRE[j]
	ab /= 3.14
	if ab > 0.0:
		var parte := clampf(wv / wt, -1.0, 1.25)
		var deja := lerpf(0.16, 0.66, smoothstep(0.30, 0.78, parte)) * (0.25 if parte < 0.0 else 1.0)
		for j in 6: r[j] -= ABRE[j] * ab * (1.0 - deja)
	acento = 0.0
	for a: float in _acentos:
		acento = maxf(acento, exp(-pow((t - a + 0.04) / 0.16, 2.0)))
	return r
