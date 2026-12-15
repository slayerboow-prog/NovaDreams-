class_name TrickIndicator
extends Control
## Indicador de control corporal en el aire: nombre del truco en directo, vueltas,
## un dial con la orientación del cuerpo (zona verde = vertical para aterrizar)
## y la instrucción del momento (mantener para girar más / soltar para aterrizar).

var player: PlayerController
var _alpha := 0.0
var _last_name := ""
var _skill_alpha := 0.0
var _skill_text := ""
var _skill_phase := ""
var _skill_link := false
var _tw_last := 0                   # medios tirabuzones ya pasados (para el aviso al cruzar uno)
var _tw_flash := 0.0
var combo: ComboSystem               # lo pone game_ui: COMBO (izquierda) y PUNTOS (derecha)
var combo_on := false
var mode_name := "Freerunning"       # etiqueta bajo el cartel (modo de juego real)
var _land_t := 9.0                   # tiempo desde el último aterrizaje (destello en los pies)
var _was_air := false
var _land_pos := Vector3.ZERO
var _combo_pop := 0.0
var _last_pts := 0
var _last_mult := 1.0
var _brush: Texture2D = preload("res://assets/ui/hud_brush.png")
var _glow: Texture2D = preload("res://assets/ui/hud_brush_glow.png")
var _fi: FontVariation               # cursiva negrita (Barlow Condensed 800 inclinada)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fi = FontVariation.new()
	var bf = load("res://assets/fonts/BarlowCondensed-800.woff2")
	_fi.base_font = bf if bf is Font else get_theme_default_font()
	_fi.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.22, 1), Vector2.ZERO)

func _process(dt: float) -> void:
	_skill_alpha = move_toward(_skill_alpha, 1.0 if player != null and player.state == PlayerController.State.SKILL else 0.0, dt * 6.0)
	if player != null and player.state == PlayerController.State.SKILL:
		var smp := player.skill_sample()
		_skill_text = MoveNames.es(SkillLibrary.get_def(player.skill.id).name).to_upper()
		_skill_phase = String(smp.get("phase", ""))
		_skill_link = player.skill.get("linked", false)
	var show := player != null and player.state == PlayerController.State.AIR and player.tricks.active
	_alpha = move_toward(_alpha, 1.0 if show else 0.0, dt * (8.0 if show else 3.0))
	if show:
		_last_name = player.tricks.live_name()
		# Aviso al completar cada tirabuzón entero: destello y una vibración corta en el móvil
		var halves := int(floor(absf(float(player.tricks.total.twist)) / PI + 0.02))
		if halves > _tw_last and halves % 2 == 0:
			_tw_flash = 1.0
			if Settings.is_mobile():
				Input.vibrate_handheld(25)
		_tw_last = halves
	else:
		_tw_last = 0
	_tw_flash = move_toward(_tw_flash, 0.0, dt * 3.0)
	if combo != null and combo_on:
		var pts := combo.current_value()
		if pts != _last_pts or absf(combo.multiplier - _last_mult) > 0.01:
			_combo_pop = 1.0
		_last_pts = pts
		_last_mult = combo.multiplier
	_combo_pop = move_toward(_combo_pop, 0.0, dt * 4.0)
	if player != null:
		var air := player.state == PlayerController.State.AIR
		if _was_air and not air and player.is_on_floor():
			_land_t = 0.0
			_land_pos = player.global_position
		_was_air = air
	_land_t += dt
	queue_redraw()

## HUD de trucos copiado de la referencia (escena de 1024×510): cartel de brocha negra arriba al
## centro con la insignia redonda (silueta girando como el cuerpo, aro cian), el nombre en cursiva
## blanca, los grados en amarillo y la barra amarilla con marcas; la etiqueta del modo debajo;
## COMBO ×n arriba a la izquierda y PUNTOS arriba a la derecha; aro cian alrededor del atleta en los
## mortales, anillo en la cintura en los tirabuzones y destello en los pies al aterrizar.
const YELLOW := Color(1.0, 0.86, 0.0)
const CYAN := Color(0.15, 0.8, 1.0)
const MAGENTA := Color(1.0, 0.15, 0.75)
const REF_H := 510.0

func _k() -> float:
	return clampf(size.y / REF_H * 0.68, 0.55, 1.5)       # algo más pequeño que la maqueta: no tapa el juego

func _ref(x: float, y: float) -> Vector2:
	# Posición de la referencia: x relativa al ancho (1024), y y tamaños según la altura
	# (centrado en la pantalla; las distancias horizontales escalan como el resto)
	return Vector2(size.x * 0.5 + (x - 500.0) * _k(), y * _k())

func _draw() -> void:
	if player == null:
		return
	_athlete_fx()
	if combo != null and combo_on:
		_combo_block()
		_points_block()
	if _skill_alpha > 0.01:
		var pose := "kong" if _skill_text.contains("KONG") else ("vault" if _skill_text.contains("PASAVALLAS") or _skill_text.contains("VAULT") else "run")
		_banner(_skill_text, "", _skill_alpha, pose, 0.0, null)
	if _alpha <= 0.01:
		return
	var tr := player.tricks
	var ax := tr.primary_axis()
	var ang: float = absf(tr.total.get(ax, 0.0))
	var up := tr.basis * Vector3.UP
	var a := 0.0
	match ax:
		"pitch": a = -tr.total.pitch
		"roll": a = tr.total.roll
		_: a = atan2(up.x, up.y)
	var twisting := absf(float(tr.total.twist)) > 0.05 or absf(float(tr.rate.twist)) > 0.1
	var pose := "twist" if twisting and not tr.tucked else ("tuck" if tr.tucked else "layout")
	_banner(MoveNames.es(_last_name).to_upper(), "%d°" % int(rad_to_deg(ang)), _alpha, pose, a, tr)

## Brocha de la textura (trazo real recortado de la referencia), con resplandor opcional.
func _brush_rect(r: Rect2, col: Color, flip := false) -> void:
	if flip:
		draw_texture_rect(_brush, Rect2(r.position, Vector2(-r.size.x, r.size.y)), false, col)   # ancho negativo = reflejada en el mismo sitio
	else:
		draw_texture_rect(_brush, r, false, col)

func _glow_rect(r: Rect2, col: Color) -> void:
	draw_texture_rect(_glow, r, false, col)

func _italic(pos: Vector2, txt: String, fs: int, col: Color, outline := 0) -> void:
	if outline > 0:
		draw_string_outline(_fi, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0, 0, 0, col.a * 0.9))
	draw_string(_fi, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _banner(title: String, deg: String, al: float, pose: String, rot: float, tr) -> void:
	var k := _k()
	var bc := _ref(250.0, 75.0)                         # insignia
	var tx := bc.x + 72.0 * k                           # inicio del título (x 322 en la referencia)
	var fs := int(36.0 * k)
	var fd := int(52.0 * k)
	var dw := _fi.get_string_size(deg, HORIZONTAL_ALIGNMENT_LEFT, -1, fd).x if deg != "" else 0.0
	var right_max := size.x - 220.0 * k                 # sin pisar el bloque de PUNTOS
	var tw := _fi.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while tx + tw + 24.0 * k + dw > right_max and fs > int(18.0 * k):
		fs -= 1
		tw = _fi.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var dx := maxf(_ref(745.0, 0).x - dw, tx + tw + 24.0 * k)     # grados alineados a la derecha (x 745)
	var x1 := dx + dw + 22.0 * k
	# Brocha negra del cartel (x 205 → 765, y 18 → 130) con salpicaduras cian a la izquierda/arriba
	var br := Rect2(Vector2(bc.x - 45.0 * k, 14.0 * k), Vector2(x1 - (bc.x - 45.0 * k), 118.0 * k))
	_glow_rect(Rect2(br.position + Vector2(-30, -16) * k, Vector2(br.size.x * 0.45, br.size.y * 1.1)), Color(CYAN, 0.75 * al))
	_brush_rect(Rect2(br.position + Vector2(-10, -8) * k, Vector2(br.size.x * 0.5, br.size.y * 0.8)), Color(CYAN, 0.9 * al))
	_brush_rect(Rect2(br.position + Vector2(18, 10) * k, br.size), Color(0.1, 0.35, 0.95, 0.85 * al))
	_brush_rect(br, Color(0.0, 0.0, 0.02, 0.96 * al))
	# Insignia: resplandor cian, disco negro, aro cian y la silueta blanca
	var r := 44.0 * k
	_glow_rect(Rect2(bc - Vector2(r * 1.9, r * 1.5), Vector2(r * 3.8, r * 3.0)), Color(CYAN, 0.8 * al))
	Neon.disc(self, bc, r + 7.0 * k, Color(CYAN, 0.95 * al))
	Neon.disc(self, bc, r + 2.0 * k, Color(0.05, 0.2, 0.45, al))
	Neon.disc(self, bc, r - 2.0 * k, Color(0.0, 0.0, 0.03, al))
	Neon.athlete(self, pose, bc, 31.0 * k, Color(1, 1, 1, al), rot)
	# Título y grados
	var ty := 78.0 * k - (0.0 if tr != null else -8.0 * k)
	_italic(Vector2(tx, ty), title, fs, Color(1, 1, 1, al), int(5 * k))
	if deg != "":
		_italic(Vector2(dx, 72.0 * k + fd * 0.12), deg, fd, Color(YELLOW, al), int(6 * k))
	if tr != null:
		_bar(tx + 8.0 * k, maxf(_ref(700.0, 0).x, tx + 250.0 * k), 98.0 * k, tr, al)
	# Etiqueta del modo bajo el cartel (x 395 → 605, y 112 → 152)
	var tc := Vector2(_ref(505.0, 0).x, 132.0 * k)
	var tfs := int(28.0 * k)
	var ttw := _fi.get_string_size(mode_name, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
	var trc := Rect2(tc - Vector2(ttw * 0.5 + 40.0 * k, 21.0 * k), Vector2(ttw + 80.0 * k, 42.0 * k))
	_brush_rect(trc, Color(0.0, 0.0, 0.02, 0.95 * al), true)
	_italic(Vector2(tc.x - ttw * 0.5, tc.y + 9.0 * k), mode_name, tfs, Color(1, 1, 1, al), int(3 * k))

## Barra de la referencia: pista gris con borde negro y extremos redondos, relleno amarillo y marcas
## blancas. Mortal: una marca cada cuarto de vuelta hasta las vueltas pedidas. Tirabuzón: una marca
## cada medio tirabuzón y la marca grande donde va a parar al soltar GIRO.
func _bar(x0: float, x1: float, y: float, tr: TrickSystem, al: float) -> void:
	var k := _k()
	var twisting := absf(float(tr.total.twist)) > 0.05 or absf(float(tr.rate.twist)) > 0.1
	var done := 0.0
	var n := 1.0
	var step := 0.25
	var stop := -1.0
	if twisting:
		done = absf(float(tr.total.twist)) / TAU
		if tr.twist_stop_at != INF:
			stop = absf(float(tr.twist_stop_at)) / TAU
		elif tr.settled.get("twist", false):
			stop = roundf(done * 4.0) / 4.0
		n = maxf(1.0, ceilf(maxf(done, stop) + 0.25))
		step = 0.5
	else:
		var ax := tr.primary_axis()
		done = absf(float(tr.total.get(ax, 0.0))) / TAU
		n = maxf(1.0, maxf(float(tr.goal.get(ax, 1)), ceilf(done - 0.05)))
	var h := 18.0 * k
	var rr := Rect2(Vector2(x0, y - h * 0.5), Vector2(x1 - x0, h))
	_round_bar(rr.grow(3.0 * k), Color(0, 0, 0, 0.95 * al))
	_round_bar(rr, Color(0.32, 0.33, 0.36, al))
	var f := clampf(done / n, 0.0, 1.0)
	if f > 0.0:
		_round_bar(Rect2(rr.position + Vector2(2, 2) * k, Vector2(maxf((rr.size.x - 4.0 * k) * f, h - 4.0 * k), h - 4.0 * k)), Color(YELLOW, al))
		draw_line(rr.position + Vector2(h * 0.4, 4.0 * k), rr.position + Vector2(maxf((rr.size.x - 4.0 * k) * f - h * 0.3, h * 0.4), 4.0 * k), Color(1, 1, 0.75, 0.6 * al), 2.0 * k)
	var m := int(roundf(n / step))
	for i in range(1, m + 1):
		var mx := lerpf(x0, x1 - 6.0 * k, float(i) / float(m))
		var big := absf(float(i) * step - stop) < 0.01
		var d := (14.0 if big else 11.0) * k
		var w := (6.0 if big else 4.0) * k
		var dp := PackedVector2Array([Vector2(mx, y - d), Vector2(mx + w, y), Vector2(mx, y + d), Vector2(mx - w, y)])
		draw_colored_polygon(dp, Color(0, 0, 0, 0.8 * al) if not big else Color(YELLOW, al))
		var dp2 := PackedVector2Array([Vector2(mx, y - d + 3 * k), Vector2(mx + w - 1.5 * k, y), Vector2(mx, y + d - 3 * k), Vector2(mx - w + 1.5 * k, y)])
		draw_colored_polygon(dp2, Color(1, 1, 1, al))

func _round_bar(r: Rect2, col: Color) -> void:
	var rad := r.size.y * 0.5
	if r.size.x <= r.size.y:
		Neon.disc(self, r.get_center(), rad, col)
		return
	draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(r.size.x - 2.0 * rad, r.size.y)), col)
	Neon.disc(self, r.position + Vector2(rad, rad), rad, col)
	Neon.disc(self, r.position + Vector2(r.size.x - rad, rad), rad, col)

## COMBO (arriba a la izquierda, x 0 → 170, y 70 → 200): trazo amarillo y magenta en el borde,
## brocha negra inclinada, "COMBO" en amarillo y el multiplicador real en blanco.
func _combo_block() -> void:
	var k := _k()
	var pop := 1.0 + 0.1 * _combo_pop
	var c := Vector2(80.0, 140.0) * k
	draw_set_transform(c, -0.17, Vector2(pop, pop))
	_brush_rect(Rect2(Vector2(-130, -60) * k, Vector2(120, 26) * k), Color(MAGENTA, 0.95))
	_brush_rect(Rect2(Vector2(-125, -38) * k, Vector2(150, 100) * k), Color(YELLOW, 0.97))
	_brush_rect(Rect2(Vector2(-70, -55) * k, Vector2(185, 118) * k), Color(0, 0, 0.02, 0.95))
	_italic(Vector2(-50, -4) * k, "COMBO", int(40 * k), Color(YELLOW), int(4 * k))
	_italic(Vector2(-25, 46) * k, "x%.1f" % combo.multiplier, int(56 * k), Color(1, 1, 1), int(5 * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## PUNTOS (arriba a la derecha, x 835 → 1024, y 20 → 115): brocha negra con trazo magenta en el
## borde derecho y la puntuación real del combo con separador de miles. Deja libre el botón de pausa.
func _points_block() -> void:
	var k := _k()
	var pop := 1.0 + 0.1 * _combo_pop
	var right := size.x - 100.0                   # deja libre el botón de pausa
	var pv := _thousands(combo.current_value())
	var vfs := int(44 * k)
	var vw := _fi.get_string_size(pv, HORIZONTAL_ALIGNMENT_LEFT, -1, vfs).x
	var w := maxf(185.0 * k, vw + 90.0 * k)
	var c := Vector2(right - w * 0.5, 66.0 * k)
	draw_set_transform(c, -0.12, Vector2(pop, pop))
	_brush_rect(Rect2(Vector2(w * 0.3, -50 * k), Vector2(w * 0.45, 70 * k)), Color(MAGENTA, 0.9), true)
	_brush_rect(Rect2(Vector2(w * 0.35, -30 * k), Vector2(w * 0.35, 60 * k)), Color(0.55, 0.2, 1.0, 0.9), true)
	_brush_rect(Rect2(Vector2(-w * 0.55, -48 * k), Vector2(w * 1.05, 100 * k)), Color(0, 0, 0.02, 0.95), true)
	_italic(Vector2(-w * 0.5 + 45.0 * k, -8 * k), "PUNTOS", int(28 * k), Color(1, 1, 1), int(3 * k))
	_italic(Vector2(-w * 0.5 + 55.0 * k, 34 * k), pv, vfs, Color(1, 1, 1), int(4 * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Efectos sobre el atleta: aro cian que gira con el mortal, anillo en la cintura durante los
## tirabuzones y destello en los pies al aterrizar.
func _athlete_fx() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _alpha > 0.01 and player.tricks.active:
		var ctr := player.global_position + Vector3.UP * 0.9
		if not cam.is_position_behind(ctr):
			var c2 := cam.unproject_position(ctr)
			var rr := (cam.unproject_position(ctr + cam.global_transform.basis.x * 1.15) - c2).length()
			var tr := player.tricks
			var twisting := absf(float(tr.total.twist)) > 0.05 or absf(float(tr.rate.twist)) > 0.1
			if twisting:
				_ellipse(c2 + Vector2(0, rr * 0.05), rr * 0.75, rr * 0.2, float(tr.total.twist), _alpha)
			else:
				var ang := -float(tr.total.get(tr.primary_axis(), 0.0))
				for i in 3:
					draw_arc(c2, rr, 0.0, TAU, 64, Color(CYAN, 0.12 * _alpha), (10.0 - i * 3.0), true)
				draw_arc(c2, rr, 0.0, TAU, 64, Color(0.6, 0.95, 1.0, 0.55 * _alpha), 2.0, true)
				draw_arc(c2, rr, ang - 1.2, ang + 0.2, 24, Color(0.8, 1.0, 1.0, 0.9 * _alpha), 4.0, true)
	if _land_t < 0.35:
		var p := _land_pos
		if not cam.is_position_behind(p):
			var c3 := cam.unproject_position(p)
			var rr2 := (cam.unproject_position(p + cam.global_transform.basis.x * 0.9) - c3).length()
			var t := _land_t / 0.35
			for i in 10:
				var a := PI + float(i) / 9.0 * PI
				var d := Vector2(cos(a), sin(a) * 0.45)
				draw_line(c3 + d * rr2 * (0.3 + t * 0.5), c3 + d * rr2 * (0.6 + t * 0.9), Color(0.85, 0.97, 1.0, (1.0 - t) * 0.9), 3.0, true)

func _ellipse(c: Vector2, rx: float, ry: float, phase: float, al: float) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := float(i) / 48.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, Color(CYAN, 0.25 * al), 9.0, true)
	draw_polyline(pts, Color(0.7, 0.97, 1.0, 0.85 * al), 2.5, true)
	var hp := PackedVector2Array()
	for i in 13:
		var a := phase + float(i) / 12.0 * 1.4
		hp.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(hp, Color(1, 1, 1, 0.95 * al), 4.0, true)

static func _thousands(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out
