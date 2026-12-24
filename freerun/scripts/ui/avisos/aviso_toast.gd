class_name AvisoToast
extends Control
## TOAST: compacto y horizontal. Entra por el lado, se lee en un golpe de vista y se retira.
## Se apilan en AvisoToast.Pila, a la derecha del atleta y a la izquierda del minimapa.

const W := 296.0
const H := 62.0
var placa: AvisoPlaca
var dura := 2.6

## d = {papel, icono | pieza, titulo, detalle}
static func nuevo(en: Control, d: Dictionary) -> AvisoToast:
	var a := AvisoToast.new()
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.size = Vector2(W, H)
	en.add_child(a)
	var c: Color = AvisoTema.PAPEL[d.papel]
	a.dura = float(d.get("dura", 2.6))
	a.placa = AvisoPlaca.nueva(a, Rect2(0, 0, W, H), c, Vector4(4, 16, 4, 16), 6.0)
	a.placa.abre = 0.0
	var q := a.placa.dentro()
	var ic: Node
	if d.has("pieza"):
		ic = AvisoMedalla.nueva(q, String(d.pieza), Vector2(40, H * 0.5), 60, AvisoTema.ORO)
		ic.visible = false
	else:
		ic = AvisoIcono.nuevo(q, String(d.icono), c, Vector2(41, H * 0.5), 36)
		ic.scale = Vector2.ZERO
	var ti := AvisoTema.rotulo(q, String(d.titulo), 25, AvisoTema.ORO if d.papel == "premio" else AvisoTema.HIELO, Rect2(76, 6, W - 84, 30), HORIZONTAL_ALIGNMENT_LEFT, 800, true)
	var de := AvisoTema.rotulo(q, String(d.detalle), 15, AvisoTema.SUAVE, Rect2(76, 33, W - 84, 20), HORIZONTAL_ALIGNMENT_LEFT, 500, false, true)
	for l: Label in [ti, de]:
		l.modulate.a = 0.0
	AvisoTema.suena(a, "alerta" if d.papel == "alerta" else "toast", 0.8)
	var tw := a.create_tween().set_parallel()
	tw.tween_property(a.placa, "abre", 1.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var i := 0
	for l: Label in [ti, de]:
		tw.tween_property(l, "modulate:a", 1.0, 0.16).set_delay(0.12 + 0.06 * i)
		tw.tween_property(l, "position:x", 76.0, 0.30).from(112.0).set_delay(0.10 + 0.06 * i).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		i += 1
	if ic is AvisoMedalla:
		tw.tween_callback(func():
			ic.visible = true
			ic.aparece(1.0, 0.42, func(): pass)).set_delay(0.08)
	else:
		tw.tween_property(ic, "scale", Vector2(1.25, 1.25), 0.16).set_delay(0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(ic, "scale", Vector2.ONE, 0.16).set_delay(0.26)
		if d.icono == "visto":
			tw.tween_property(ic, "dibuja", 1.0, 0.28).from(0.0).set_delay(0.22)
	tw.tween_property(a.placa, "barrido", 1.0, 0.65).from(0.0).set_delay(0.30)
	tw.chain().tween_callback(func(): a.placa.barrido = -1.0)
	return a

func sale() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "position:x", position.x + 46.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(placa, "abre", 0.0, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for l in placa.get_child(0).get_children():
		tw.tween_property(l, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(queue_free)

## Apila hasta tres; el resto espera su turno, así nunca invaden la pantalla.
class Pila extends Control:
	const MAX := 3
	var cola: Array[Dictionary] = []
	var vivos: Array[AvisoToast] = []
	var _hueco := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func pide(d: Dictionary) -> void:
		cola.append(d)
	func _process(dt: float) -> void:
		_hueco -= dt
		if not cola.is_empty() and vivos.size() < MAX and _hueco <= 0.0:
			var a := AvisoToast.nuevo(self, cola.pop_front())
			a.position = Vector2(size.x - 262.0 - W, 112.0 + vivos.size() * (H + 12.0))
			vivos.append(a)
			_hueco = 0.38
		for i in range(vivos.size() - 1, -1, -1):
			var a := vivos[i]
			a.dura -= dt
			if a.dura <= 0.0:
				vivos.remove_at(i)
				a.sale()
		for i in vivos.size():
			vivos[i].position.y = lerpf(vivos[i].position.y, 112.0 + i * (H + 12.0), 1.0 - exp(-dt * 11.0))
