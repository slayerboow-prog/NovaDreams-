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

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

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
	queue_redraw()

## Diseño compacto: una pastilla translúcida arriba en el centro (bajo el marcador), con un dial
## pequeño de orientación, el nombre del truco y los grados; la instrucción va debajo, pequeña.
## No tapa al atleta ni a los controles.
const Y := 122.0

func _draw() -> void:
	if player == null:
		return
	var font := get_theme_default_font()
	if _skill_alpha > 0.01:
		var sub := _skill_phase + ("  ·  ¡ENLAZA!" if _skill_link else "")
		_pill(font, Vector2(size.x * 0.5, Y), _skill_text, sub, Color(0.4, 1, 0.6) if _skill_link else Color(1, 0.85, 0.3), _skill_alpha, -1.0)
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
	var hint := ""
	if tr.spotting or tr.all_settled():
		hint = "aterrizando"
	elif tr.twist_mode:
		hint = "modo tirabuzón"
	elif tr.tucked:
		hint = "suelta para abrir"
	_pill(font, Vector2(size.x * 0.5, Y), MoveNames.es(_last_name).to_upper(), "%d°" % int(rad_to_deg(ang)), Color(1, 0.85, 0.3), _alpha, a, hint)
	if absf(float(tr.total.twist)) > 0.05 or absf(float(tr.rate.twist)) > 0.1:
		_twist_bar(font, Vector2(size.x * 0.5, Y + 52.0), tr)

## Contador de tirabuzones: número grande (1, 1½, 2...) y una barra con una marca por cada medio
## tirabuzón; los enteros son marcas grandes. Se ve dónde va el cuerpo y, al soltar GIRO, en qué
## medio tirabuzón va a parar (marca verde), para clavar 1, 2 o 3 exactos.
func _twist_bar(font: Font, c: Vector2, tr: TrickSystem) -> void:
	var al := _alpha
	var tw := absf(float(tr.total.twist)) / TAU                      # tirabuzones hechos
	var stop := -1.0
	if tr.twist_stop_at != INF:
		stop = absf(float(tr.twist_stop_at)) / TAU
	elif tr.settled.get("twist", false):
		stop = roundf(tw * 4.0) / 4.0
	var n_max := maxf(2.0, ceilf(maxf(tw, stop) + 0.5))              # escala: hasta el siguiente entero
	var w := 46.0 * n_max * 2.0 * 0.5 + 40.0
	var h := 34.0
	var rect := Rect2(c - Vector2(w + 64.0, h) * 0.5, Vector2(w + 64.0, h))
	draw_style_box(_box(al), rect)
	# Número: 1, 1½, 2...
	var shown := roundf(tw * 4.0) / 4.0
	var whole := int(floor(shown + 0.001))
	var frac := shown - float(whole)
	var txt := (str(whole) if whole > 0 or frac == 0.0 else "") + ("¼" if absf(frac - 0.25) < 0.01 else ("½" if absf(frac - 0.5) < 0.01 else ("¾" if absf(frac - 0.75) < 0.01 else "")))
	var fl := _tw_flash
	var ncol := Color(1, 1, 1, al).lerp(Color(0.4, 1, 0.6, al), fl)
	draw_string(font, Vector2(rect.position.x + 12.0, c.y + 8.0), txt, HORIZONTAL_ALIGNMENT_LEFT, 44, 22 + int(fl * 6.0), ncol)
	# Barra: 0 → n_max tirabuzones
	var x0 := rect.position.x + 62.0
	var x1 := rect.end.x - 14.0
	var y := c.y
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(1, 1, 1, 0.25 * al), 4.0, true)
	var px := lerpf(x0, x1, clampf(tw / n_max, 0.0, 1.0))
	draw_line(Vector2(x0, y), Vector2(px, y), Color(1, 0.85, 0.3, 0.95 * al), 4.0, true)
	for k in int(n_max * 2.0) + 1:
		var mx := lerpf(x0, x1, float(k) / (n_max * 2.0))
		var full := k % 2 == 0
		var done := float(k) * 0.5 <= tw + 0.001
		var r := 5.0 if full else 3.0
		var col := Color(1, 0.85, 0.3, al) if done else Color(1, 1, 1, 0.5 * al)
		Neon.disc(self, Vector2(mx, y), r, col)
		if full and k > 0:
			var lab := str(k / 2)
			draw_string(font, Vector2(mx - 4.0, y - 8.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.75 * al))
	if stop >= 0.0:
		var sx := lerpf(x0, x1, clampf(stop / n_max, 0.0, 1.0))
		Neon.ring(self, Vector2(sx, y), 8.0, 2.5, Color(0.3, 1, 0.55, al))
	Neon.disc(self, Vector2(px, y), 4.0, Color(1, 1, 1, al))

## Pastilla: [dial] TÍTULO  detalle   (y una línea de ayuda pequeña debajo).
func _pill(font: Font, c: Vector2, title: String, detail: String, dcol: Color, al: float, dial_a: float, hint := "") -> void:
	var fs := 17
	var fd := 14
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var dw := font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, fd).x if detail != "" else 0.0
	var dial := dial_a != -1.0                      # -1 = sin dial (habilidades de suelo)
	var w := tw + (dw + 10.0 if detail != "" else 0.0) + (34.0 if dial else 0.0) + 26.0
	var h := 30.0
	var rect := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	draw_style_box(_box(al), rect)
	var x := rect.position.x + 13.0
	if dial:
		var dc := Vector2(x + 12.0, c.y)
		var r := 10.0
		Neon.ring(self, dc, r, 1.5, Color(1, 1, 1, 0.45 * al))
		var zone := deg_to_rad(lerpf(22.0, 60.0, Settings.assist_strength()))
		draw_arc(dc, r, -PI * 0.5 - zone, -PI * 0.5 + zone, 10, Color(0.3, 1.0, 0.55, 0.9 * al), 3.0, true)
		var ok := player.tricks.upright_error() < deg_to_rad(30.0)
		var nd := Vector2(sin(dial_a), -cos(dial_a)) * r
		draw_line(dc, dc + nd, Color(0.3, 1, 0.55, al) if ok else Color(1, 0.5, 0.3, al), 2.5, true)
		Neon.disc(self, dc + nd, 2.5, Color(1, 1, 1, al))
		x += 34.0
	draw_string(font, Vector2(x, c.y + fs * 0.36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, al))
	if detail != "":
		draw_string(font, Vector2(x + tw + 10.0, c.y + fd * 0.36), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, fd, Color(dcol, al))
	if hint != "":
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string_outline(font, Vector2(c.x - hw * 0.5, c.y + h * 0.5 + 15.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.5 * al))
		draw_string(font, Vector2(c.x - hw * 0.5, c.y + h * 0.5 + 15.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.95, 1, 0.85 * al))

func _box(al: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Neon.NAVY, 0.6 * al)
	sb.border_color = Color(1, 1, 1, 0.18 * al)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(15)
	return sb
