class_name Rotulos
extends RefCounted
## RÓTULOS 3D SIN DERROCHE. Cada tamaño de letra (y cada grosor de borde) guarda su propia lámina de letras en memoria y
## otra igual en la gráfica. La ciudad tenía 17 tamaños, hasta de 420 puntos: 100 MB en letras, y en iPhone Safari cerraba
## la pestaña. Todos pasan a un mismo tamaño de letra y se agrandan con pixel_size: en el mundo miden exactamente lo mismo.

const PUNTOS := 96
const BORDES := [0, 8, 16, 26]

static func ajusta(raiz: Node) -> int:
	var n := 0
	var pila: Array = [raiz]
	while not pila.is_empty():
		var x: Node = pila.pop_back()
		pila.append_array(x.get_children())
		if x is Label3D:
			uno(x)
			n += 1
	return n

## Y los que aparezcan después (Competitivo, Desafíos, Creator, nombres de los rivales).
static func vigila(arbol: SceneTree) -> void:
	if not arbol.node_added.is_connected(_nuevo):
		arbol.node_added.connect(_nuevo)

static func _nuevo(x: Node) -> void:
	if x is Label3D:
		_ajusta_luego.call_deferred(x.get_instance_id())      # al terminar de configurarlo

static func _ajusta_luego(id: int) -> void:
	var l := instance_from_id(id) as Label3D
	if l != null:
		uno(l)

static func uno(l: Label3D) -> void:
	if l.font_size <= 64 and l.outline_size == 0:
		return
	var k := float(PUNTOS) / float(l.font_size)
	var borde := l.outline_size * k
	var mejor: int = BORDES[0]
	for b: int in BORDES:
		if absf(b - borde) < absf(mejor - borde):
			mejor = b
	if l.outline_size > 0:
		mejor = maxi(mejor, BORDES[1])
	l.pixel_size /= k
	l.width *= k
	l.line_spacing *= k
	l.offset *= k
	l.font_size = PUNTOS
	l.outline_size = mejor
