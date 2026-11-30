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
		draw_arc(dc, r, 0, TAU, 24, Color(1, 1, 1, 0.45 * al), 1.5, true)
		var zone := deg_to_rad(lerpf(22.0, 60.0, Settings.assist_strength()))
		draw_arc(dc, r, -PI * 0.5 - zone, -PI * 0.5 + zone, 10, Color(0.3, 1.0, 0.55, 0.9 * al), 3.0, true)
		var ok := player.tricks.upright_error() < deg_to_rad(30.0)
		var nd := Vector2(sin(dial_a), -cos(dial_a)) * r
		draw_line(dc, dc + nd, Color(0.3, 1, 0.55, al) if ok else Color(1, 0.5, 0.3, al), 2.5, true)
		draw_circle(dc + nd, 2.5, Color(1, 1, 1, al))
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
