class_name MenuPortada
extends Control
## Fondo vivo del menú principal: la ciudad con nubes que pasan por detrás de los edificios, el
## helicóptero patrullando, drones, tráfico de luces en la azotea, balizas, neones y pájaros.
## Todo se coloca en píxeles del arte (2400 × 995) y se escala con él.

const ART := Vector2(2400, 995)
const DIR := "res://assets/ui/thumbs/"
## [tipo (shader menu_art), x0, y0, x1, y1, amplitud, velocidad, fase]
const FX := [[4, 1985, 690, 2078, 800, 1.1, 2.6, 0.0], [4, 2064, 695, 2162, 805, 1.1, 2.6, -0.7], [4, 2150, 700, 2262, 808, 1.1, 2.6, -1.4],
	[4, 1650, 650, 1735, 730, 0.9, 3.1, 0.8], [4, 1975, 345, 2360, 655, 0.35, 1.5, 0.0], [4, 160, 685, 440, 805, 0.8, 2.6, 0.4],
	[3, 1130, 300, 1405, 640, 0.0016, 1.7, 0.0], [4, 640, 560, 790, 790, 0.5, 2.1, 1.9], [4, 1410, 440, 1530, 560, 0.4, 1.8, 2.6]]
const BALIZAS := [Vector2(1421, 52), Vector2(1553, 292), Vector2(2253, 146), Vector2(1693, 245), Vector2(1193, 224)]
## Carriles de luz: [desde, hasta, color, luces, velocidad]
const CARRILES := [[Vector2(1102, 692), Vector2(640, 884), Color("ffc22e"), 3, 0.16], [Vector2(1392, 690), Vector2(1965, 880), Color("d56bff"), 3, 0.13],
	[Vector2(1812, 798), Vector2(2210, 882), Color("58d8ff"), 2, 0.2]]
const ROTOR := Vector2(193, 18)
const COLA := Vector2(490, 82)

var t := 0.0
var _bg: TextureRect
var _heli: Texture2D

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bg = TextureRect.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/menu_art.gdshader")
	var zr := PackedVector4Array()
	var zp := PackedVector4Array()
	for i in 10:
		var f: Array = FX[i] if i < FX.size() else [0, 0, 0, 0, 0, 0, 0, 0]
		zr.append(Vector4(f[1] / ART.x, f[2] / ART.y, f[3] / ART.x, f[4] / ART.y))
		zp.append(Vector4(f[0], f[5], f[6], f[7]))
	m.set_shader_parameter("zr", zr)
	m.set_shader_parameter("zp", zp)
	m.set_shader_parameter("zn", FX.size())
	m.set_shader_parameter("layered", true)
	_bg.material = m
	add_child(_bg)
	visibility_changed.connect(_cargar)
	_cargar()

## El arte solo ocupa memoria mientras se ve el menú.
func _cargar() -> void:
	var on := is_visible_in_tree()
	_bg.texture = load(DIR + "bg_main.jpg") if on else null
	_heli = load(DIR + "heli.png") if on else null
	_bg.material.set_shader_parameter("sky_mask", load(DIR + "bg_main_sky.png") if on else null)
	_bg.material.set_shader_parameter("clouds", load("res://assets/ui/modes/clouds.png") if on else null)

func escala() -> float:
	return maxf(size.y / ART.y, size.x / ART.x)

func pt(p: Vector2) -> Vector2:
	var e := escala()
	return Vector2(p.x * e, (size.y - ART.y * e) * 0.5 + p.y * e)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	t += dt
	_bg.position = pt(Vector2.ZERO)
	_bg.size = ART * escala()
	queue_redraw()

func _draw() -> void:
	var e := escala()
	for i in BALIZAS.size():
		var b := pow(0.5 + 0.5 * sin(t * 2.4 + i * 1.7), 6.0)
		_luz(pt(BALIZAS[i]), 11.0 * e, Color(1.0, 0.25, 0.3), b)
	for c in CARRILES:
		for k in int(c[3]):
			var u := fposmod(t * float(c[4]) + float(k) / float(c[3]), 1.0)
			var a: float = smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.85, u)
			var v := u * u                                  # en perspectiva: acelera al acercarse
			var p := (c[0] as Vector2).lerp(c[1], v)
			var q := (c[0] as Vector2).lerp(c[1], maxf(v - 0.05 - 0.1 * v, 0.0))
			draw_line(pt(q), pt(p), Color(c[2], 0.5 * a), (2.0 + 6.0 * v) * e, true)
			_luz(pt(p), (6.0 + 14.0 * v) * e, c[2], a)
	_pajaros(e)
	for k in 2:
		var w := t * (0.16 + 0.05 * k) + k * 2.4
		var p := Vector2(1480 + 260 * k + 210 * sin(w), 330 + 50 * k + 26 * sin(w * 2.3))
		draw_circle(pt(p), 3.2 * e, Color(0.05, 0.07, 0.2))
		_luz(pt(p + Vector2(-6, 0)), 7.0 * e, Color(0.4, 1.0, 0.7), 0.5 + 0.5 * sin(t * 7.0 + k))
		_luz(pt(p + Vector2(6, 0)), 7.0 * e, Color(1.0, 0.35, 0.35), 0.5 - 0.5 * sin(t * 7.0 + k))
	_helicoptero(e)

func _luz(c: Vector2, r: float, col: Color, a: float) -> void:
	draw_circle(c, r, Color(col, 0.14 * a))
	draw_circle(c, r * 0.55, Color(col, 0.3 * a))
	draw_circle(c, r * 0.25, Color(col.lerp(Color.WHITE, 0.6), a))

func _pajaros(e: float) -> void:
	for i in 5:
		var u := fposmod(t * 0.022 + i * 0.035, 1.0)
		var c := pt(Vector2(1180 + 1260 * u, 120 + 20 * sin(i * 2.0) + 24 * sin(t * 0.5 + i)))
		var s := (9.0 + 2.0 * sin(i * 3.1)) * e
		var f := sin(t * 8.0 + i * 1.3)
		draw_polyline(PackedVector2Array([c + Vector2(-s, -f * s * 0.6), c + Vector2(-s * 0.4, -s * 0.12), c, c + Vector2(s * 0.4, -s * 0.12), c + Vector2(s, -f * s * 0.6)]),
			Color(0.05, 0.07, 0.2, 0.85), 1.8 * e, true)

## Vuelo en óvalo sobre la ciudad: avanza, se inclina al virar, da la vuelta y se acerca o se aleja.
func _helicoptero(e: float) -> void:
	if _heli == null:
		return
	var w := t * 0.24 + 0.4
	var vx := cos(w)
	var c := pt(Vector2(1560 + 330 * sin(w), 205 + 42 * sin(w * 1.7) + 5 * sin(t * 1.9)))
	var cerca := 0.41 + 0.13 * -cos(w)
	var cara := clampf(-vx * 2.4, -1.0, 1.0)              # -1 mira a la derecha · 1 a la izquierda
	if absf(cara) < 0.16:
		cara = 0.16 if cara >= 0.0 else -0.16
	var giro := -0.10 * vx * (1.0 if cara > 0.0 else 1.0) + 0.02 * sin(t * 1.3)
	var k := cerca * e
	# foco que barre la ciudad
	var foco := c + Vector2(-60.0 * cara * k, 85.0 * k)
	var fin := foco + Vector2(sin(t * 0.7) * 170.0, 420.0) * e * 0.8
	draw_polygon(PackedVector2Array([foco, fin + Vector2(-70, 0) * e, fin + Vector2(70, 0) * e]),
		PackedColorArray([Color(0.8, 0.95, 1.0, 0.26), Color(0.8, 0.95, 1.0, 0.0), Color(0.8, 0.95, 1.0, 0.0)]))
	draw_set_transform_matrix(Transform2D(giro, c) * Transform2D(0.0, Vector2(k * cara, k), 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(-215, -110)))
	draw_texture(_heli, Vector2.ZERO)
	# rotor de cola
	for j in 2:
		var a := t * 31.0 + j * PI * 0.5
		var d := Vector2(cos(a), sin(a)) * 27.0
		draw_line(COLA - d, COLA + d, Color(0.07, 0.09, 0.2, 0.75), 4.0, true)
	# rotor principal: disco borroso y palas que pasan
	var disco := PackedVector2Array()
	for j in 40:
		disco.append(ROTOR + Vector2(cos(TAU * j / 40.0) * 212.0, sin(TAU * j / 40.0) * 13.0))
	draw_colored_polygon(disco, Color(0.75, 0.88, 1.0, 0.2))
	for j in 2:
		var a := t * 23.0 + j * PI * 0.5
		var d := Vector2(cos(a) * 210.0, sin(a) * 12.0)
		draw_line(ROTOR - d, ROTOR + d, Color(0.06, 0.08, 0.18, 0.85), 5.0, true)
	draw_circle(ROTOR, 8.0, Color(0.06, 0.08, 0.18))
	var bl := pow(0.5 + 0.5 * sin(t * 5.0), 8.0)
	_luz(Vector2(500, 42), 20.0, Color(1.0, 0.2, 0.25), bl)
	_luz(Vector2(150, 180), 16.0, Color(0.4, 1.0, 0.6), 1.0 - bl)
	draw_set_transform_matrix(Transform2D.IDENTITY)
