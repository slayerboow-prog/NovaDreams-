class_name StartCountdown
extends Control
## Cuenta atrás de salida (3 · 2 · 1 · ¡YA!) al empezar un circuito: el atleta espera quieto en la
## salida y se suelta con el ¡YA!. No bloquea los toques (solo se dibuja).

signal go

const STEP := 0.8
var t := -1.0
var _last := -1
var _sfx: Callable

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func start(sfx := Callable()) -> void:
	_sfx = sfx
	t = 0.0
	_last = -1
	visible = true

func running() -> bool:
	return t >= 0.0 and t < STEP * 3.0

func cancel() -> void:
	t = -1.0
	visible = false

func _process(dt: float) -> void:
	if t < 0.0:
		return
	var before := running()
	t += dt
	var n := int(t / STEP)
	if n != _last and n <= 3:
		_last = n
		if _sfx.is_valid():
			_sfx.call(n)
	if before and not running():
		go.emit()
	if t > STEP * 3.0 + 0.9:
		cancel()
	queue_redraw()

func _draw() -> void:
	if t < 0.0:
		return
	var c := Vector2(size.x * 0.5, size.y * 0.42)
	var n := int(t / STEP)
	var k := fmod(t, STEP) / STEP
	var txt := str(3 - n) if n < 3 else "¡YA!"
	var col: Color = KitUI.WHITE if n < 3 else KitUI.YEL
	if n >= 3:
		k = (t - STEP * 3.0) / 0.9
	var s := 1.0 + 0.7 * pow(1.0 - minf(k * 2.5, 1.0), 2.0)
	var a := clampf(1.25 - k, 0.0, 1.0)
	var fs := int(minf(size.y * 0.32, 190.0))
	draw_circle(c, fs * 0.75 * (0.9 + 0.3 * k), Color(KitUI.CYAN if n < 3 else KitUI.YEL, 0.16 * a))
	draw_arc(c, fs * 0.75 * (0.9 + 0.5 * k), 0, TAU, 64, Color(KitUI.CYAN if n < 3 else KitUI.YEL, 0.7 * a), 5.0 * (1.0 - k) + 1.0, true)
	draw_set_transform(c * (1.0 - s), 0.0, Vector2.ONE * s)
	KitUI.txt(self, c + Vector2(-300, fs * 0.36), txt, fs, Color(col, a), 12, HORIZONTAL_ALIGNMENT_CENTER, 600)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
