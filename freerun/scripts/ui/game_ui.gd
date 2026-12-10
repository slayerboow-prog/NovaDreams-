class_name GameUI
extends CanvasLayer
## HUD de combo y puntuación, avisos, menú principal, pausa y ajustes.
## Construido por código con un tema propio (limpio, legible en pantallas pequeñas).

signal mode_selected(id: String)
signal resume_requested
signal restart_requested
signal menu_requested
signal extra_pressed
signal respawn_requested

var game: Node
var touch: TouchControls

var hud: Control
var combo_chain: Label
var combo_value: Label
var score_banner: PanelContainer
var combo_mult: Label
var status: Label
var rpg_hud: RpgHud
var mode_title: Label
var speed_label: Label
var flow_bg: ColorRect
var flow_fill: ColorRect
var flow_label: Label
var fps_label: Label
var landing_label: Label
var popups: VBoxContainer
var pause_btn: Button
var extra_btn: Button
var help_label: Label
var rotate_overlay: Control
var trick_indicator: TrickIndicator
var comp: CompUI

var main_menu: Control
var menu_back_btn: Control
var pause_menu: Control
var settings_panel: Control
var athlete_panel: Control
var _ath_box: VBoxContainer
var library_panel: Control
var tutorial_label: Label
var theme_res: Theme

# Tutorial opcional (menú de pausa): cada paso avanza al detectar el movimiento real.
const TUTORIAL := [
	["Corre: inclina el joystick azul (a fondo = sprint)", ["@run"]],
	["Mueve la cámara: arrastra en una zona libre (doble toque = detrás del atleta)", ["@camera"]],
	["Toca el joystick dorado (SALTO)", ["@air"]],
	["SALTO y, en el aire, botón ATRÁS = mortal atrás · otra pulsación = abre para aterrizar", ["Backflip", "Gainer"]],
	["Botón ADELANTE: igual, hacia delante", ["Frontflip", "Webster"]],
	["Botón LATERAL: mortal lateral (empuja el azul a la izquierda para el otro lado)", ["Sideflip"]],
	["Mortal y, en el aire, inclina el morado a un lado: tirabuzón (atrás + giro = Piru)", ["Piru", "Piru 540", "Piru 720", "Front Full", "Sideflip Twist"]],
	["Dorado: arco lateral que sube y baja = Aerial", ["Aerial", "Double Aerial"]],
	["Dorado: diagonal hacia arriba y un círculo pequeño = Cork", ["Cork", "Cork 540", "Cork 720"]],
	["Morado en el suelo: línea a un lado = Rueda · abajo = Flic-flac", ["Cartwheel", "Back Handspring"]],
	["Morado: línea hacia arriba = Rondada y, al recibir (¡ENLAZA!), botón ATRÁS", ["@roundoff_back"]],
	["Corre hacia un obstáculo y dibuja una U invertida en el dorado (o pulsa VAULT)", ["@vault"]],
	["Junto a una pared: línea arriba y un círculo en el dorado = Palm Flip", ["Palm Flip", "Palm Full", "Palm Half"]],
	["Antes de caer desde alto: curva hacia abajo y adelante en el dorado = Rodar", ["Safety Roll", "Roll"]],
]
var tutorial_step := -1
var _last_move := ""
var _last_move_t := 0.0

var _landing_time := 0.0

const ACCENT := Color(0.15, 0.85, 0.78)
const BG := Color(0.06, 0.07, 0.1, 0.86)

func setup(g: Node) -> void:
	game = g
	layer = 10
	theme_res = _make_theme()
	touch = TouchControls.new()
	touch.name = "Touch"
	add_child(touch)
	touch.quick_action.connect(_on_quick_action)
	_build_hud()
	_build_main_menu()
	_build_pause()
	_build_replay()
	_build_settings()
	_build_library()
	_build_athlete()
	comp = CompUI.new()
	comp.name = "Competitive"
	add_child(comp)
	comp.setup(g)
	_build_rotate_overlay()
	Settings.changed.connect(_apply_settings)
	_apply_settings()

## En móvil en vertical el juego no cabe: pedimos girar el teléfono.
func _build_rotate_overlay() -> void:
	rotate_overlay = ColorRect.new()
	(rotate_overlay as ColorRect).color = Color(0.04, 0.06, 0.09, 0.97)
	rotate_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var l := _label("Gira el móvil en horizontal\npara jugar", 44, ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	rotate_overlay.add_child(l)
	rotate_overlay.visible = false
	add_child(rotate_overlay)

func _process(_dt: float) -> void:
	if replay_ui and replay_ui.visible and game and game.replay.playing:
		_rp_sync = true
		_rp_slider.value = game.replay.progress()
		_rp_sync = false
	if rotate_overlay:
		var vs := get_viewport().get_visible_rect().size
		var portrait := vs.y > vs.x * 1.05 and _touch_wanted()
		if rotate_overlay.visible != portrait:
			rotate_overlay.visible = portrait
			move_child(rotate_overlay, get_child_count() - 1)

func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.19, 0.95)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 10; sb.content_margin_bottom = 10
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.16, 0.32, 0.34, 0.98)
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = ACCENT.darkened(0.3)
	th.set_stylebox("normal", "Button", sb)
	th.set_stylebox("hover", "Button", hover)
	th.set_stylebox("pressed", "Button", pressed)
	th.set_stylebox("focus", "Button", hover)
	th.set_color("font_color", "Button", Color(0.95, 0.97, 1))
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG
	panel.set_corner_radius_all(20)
	panel.content_margin_left = 28; panel.content_margin_right = 28
	panel.content_margin_top = 22; panel.content_margin_bottom = 22
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_color("font_color", "Label", Color(0.95, 0.97, 1))
	th.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.7))
	th.set_constant("outline_size", "Label", 4)
	return th

func _label(text: String, size: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, mobile_boost := true) -> Label:
	var l := Label.new()
	l.text = text
	# En móvil los textos de los menús se ven mucho más pequeños: se agrandan (las notificaciones
	# del juego no: ya están pensadas para la pantalla del móvil y taparían la acción).
	var k := 1.3 if mobile_boost and (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")) else 1.0
	l.add_theme_font_size_override("font_size", int(size * k))
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, cb: Callable, min_w := 320.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 58)
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_ALL
	return b

# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
	hud = Control.new()
	hud.theme = theme_res
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	move_child(hud, 0)

	mode_title = _label("", 18, ACCENT)
	mode_title.position = Vector2(24, 14)
	hud.add_child(mode_title)
	status = _label("", 18)
	status.position = Vector2(24, 38)
	hud.add_child(status)
	rpg_hud = RpgHud.new()
	hud.add_child(rpg_hud)
	if game.get("rpg") != null:
		rpg_hud.setup(game.rpg)

	# Marcador de combo en un cartel neón (navy + aro dorado).
	score_banner = PanelContainer.new()
	var sbx := StyleBoxFlat.new()
	sbx.bg_color = Color(Neon.NAVY, 0.62)
	sbx.border_color = Color(Neon.GOLD, 0.55)
	sbx.set_border_width_all(1)
	sbx.set_corner_radius_all(14)
	sbx.shadow_color = Color(0, 0, 0, 0.25)
	sbx.shadow_size = 4
	sbx.content_margin_left = 16; sbx.content_margin_right = 16
	sbx.content_margin_top = 2; sbx.content_margin_bottom = 4
	score_banner.add_theme_stylebox_override("panel", sbx)
	score_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	score_banner.position.y = 42
	score_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	score_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_banner.visible = false
	hud.add_child(score_banner)
	# Marcador compacto: puntos y multiplicador en una línea, cadena de movimientos debajo, pequeña
	var top := VBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	top.add_theme_constant_override("separation", -2)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_banner.add_child(top)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
	combo_value = _label("", 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, false)
	combo_mult = _label("", 14, Color(1, 0.85, 0.25), HORIZONTAL_ALIGNMENT_CENTER, false)
	combo_chain = _label("", 12, Color(0.85, 0.95, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, false)
	row.add_child(combo_value)
	row.add_child(combo_mult)
	top.add_child(combo_chain)

	# Calidad de la recepción: pequeña, con contorno, encima del atleta y con un leve "pop"
	landing_label = _label("", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false)
	landing_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	landing_label.position.y = 168
	landing_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	landing_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	landing_label.add_theme_constant_override("outline_size", 5)
	hud.add_child(landing_label)
	tutorial_label = _label("", 24, Color(1, 0.92, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	tutorial_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tutorial_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tutorial_label.position.y = 118
	tutorial_label.add_theme_color_override("font_outline_color", Color.BLACK)
	tutorial_label.add_theme_constant_override("outline_size", 7)
	tutorial_label.visible = false
	hud.add_child(tutorial_label)

	popups = VBoxContainer.new()
	popups.set_anchors_preset(Control.PRESET_CENTER_TOP)
	popups.grow_horizontal = Control.GROW_DIRECTION_BOTH
	popups.position.y = 196
	popups.alignment = BoxContainer.ALIGNMENT_BEGIN
	popups.add_theme_constant_override("separation", 4)
	popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(popups)

	# Velocidad y estado: arriba a la izquierda, bajo la puntuación (abajo lo tapaban los botones)
	speed_label = _label("", 15, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT)
	speed_label.position = Vector2(24, 64)
	hud.add_child(speed_label)

	# Medidor FLOW (arriba al centro, fino para no tapar la acción)
	flow_bg = ColorRect.new()
	flow_bg.color = Color(0, 0, 0, 0.35)
	flow_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	flow_bg.size = Vector2(220, 8)
	flow_bg.position = Vector2(-110, 14)
	flow_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flow_bg)
	flow_fill = ColorRect.new()
	flow_fill.color = Color(0.2, 0.85, 0.78)
	flow_fill.size = Vector2(0, 8)
	flow_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow_bg.add_child(flow_fill)
	flow_label = _label("FLOW", 13, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	flow_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	flow_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	flow_label.position.y = 22
	hud.add_child(flow_label)

	fps_label = _label("", 14, Color(0.7, 1, 0.7))
	fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_label.position = Vector2(-200, 76)
	hud.add_child(fps_label)

	help_label = _label("WASD mover · Shift sprint · Espacio saltar (mantener: wall run) · Ctrl rodar\n" +
		"Flechas: acrobacias (abajo back · arriba front · lados lateral · diagonal = tirabuzón; mantener = agruparse)\n" +
		"Ratón: cámara (clic para capturar) · R reaparecer · Esc pausa", 15, Color(1, 1, 1, 0.75))
	help_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help_label.position = Vector2(20, -80)
	hud.add_child(help_label)

	pause_btn = Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(64, 56)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.position = Vector2(-88, 14)
	pause_btn.pressed.connect(func(): game.set_paused(true))
	hud.add_child(pause_btn)

	extra_btn = Button.new()
	extra_btn.custom_minimum_size = Vector2(200, 52)
	extra_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	extra_btn.position = Vector2(-310, 16)
	extra_btn.pressed.connect(func(): extra_pressed.emit())
	extra_btn.visible = false
	hud.add_child(extra_btn)
	trick_indicator = TrickIndicator.new()
	trick_indicator.name = "TrickIndicator"
	hud.add_child(trick_indicator)
	hud.visible = false

func show_hud(v: bool) -> void:
	hud.visible = v
	touch.visible = v and (_touch_wanted())

func _touch_wanted() -> bool:
	return Settings.force_touch_ui or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")

func update_flow(v: float, flowing: bool) -> void:
	if flow_bg == null:
		return
	flow_fill.size.x = 220.0 * v / 100.0
	flow_fill.color = Color(1.0, 0.82, 0.3) if flowing else Color(0.2, 0.85, 0.78)
	flow_label.text = ("FLOW %d" % int(v)) + ("  ·  EN FLOW" if flowing else "")
	flow_bg.modulate.a = 1.0 if v > 0.5 else 0.45
	flow_label.modulate.a = 1.0 if v > 0.5 else 0.45

func update_hud(combo: ComboSystem, player: PlayerController, mode_status: String, mode_name: String, extra: String) -> void:
	mode_title.text = mode_name
	status.text = mode_status
	var in_comp: bool = game.mode != null and game.mode.is_comp()
	mode_title.visible = not in_comp           # el marcador competitivo ya lo dice todo
	status.visible = not in_comp
	flow_bg.visible = not in_comp
	flow_label.visible = not in_comp
	if combo.active and not in_comp:
		combo_value.text = str(combo.current_value())
		score_banner.visible = true
		combo_mult.text = "×%.1f" % combo.multiplier + ("  +%d%% vel." % int(combo.speed_bonus() * 100) if combo.speed_bonus() > 0.01 else "")
		var tail: Array = combo.chain.slice(maxi(0, combo.chain.size() - 5)).map(func(n): return MoveNames.es(n))
		combo_chain.text = ("… › " if combo.chain.size() > 5 else "") + " › ".join(tail)
	else:
		combo_value.text = ""
		score_banner.visible = false
		combo_mult.text = ""
		combo_chain.text = ""
	speed_label.text = "%d km/h  ·  %s" % [int(player.speed() * 3.6), PlayerController.STATE_NAMES[player.state]]
	fps_label.visible = Settings.show_fps
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	touch.context_label = player.context_hint
	touch.grab_label = "SOLTAR" if player.state == PlayerController.State.HANG else "AGARRAR"
	_tutorial_tick(player)
	help_label.visible = not touch.visible
	extra_btn.visible = extra != ""
	extra_btn.text = extra
	if _landing_time > 0.0:
		_landing_time -= get_process_delta_time()
		landing_label.modulate.a = clampf(_landing_time / 0.4, 0.0, 1.0)

func show_landing(text: String, color: Color) -> void:
	landing_label.text = text
	landing_label.add_theme_color_override("font_color", color)
	landing_label.modulate.a = 1.0
	_landing_time = 1.1
	# Pequeño "pop": aparece algo más grande y se asienta
	landing_label.pivot_offset = landing_label.size * 0.5
	landing_label.scale = Vector2.ONE * 1.25
	var tw := landing_label.create_tween()
	tw.tween_property(landing_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Aviso breve (movimiento, bonus, sistema): pastilla pequeña y translúcida con el borde del color
## del aviso, arriba en el centro; entra deslizándose y se desvanece. Como mucho 3 a la vez.
func popup(text: String, color := Color.WHITE) -> void:
	var pill := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Neon.NAVY, 0.6)
	sb.border_color = Color(color, 0.6)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 1; sb.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", sb)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := _label(MoveNames.safe(text), 15, color.lerp(Color.WHITE, 0.25), HORIZONTAL_ALIGNMENT_CENTER, false)
	pill.add_child(l)
	popups.add_child(pill)
	while popups.get_child_count() > 3:
		var old := popups.get_child(0)
		popups.remove_child(old)
		old.queue_free()
	pill.modulate.a = 0.0
	var tw := pill.create_tween()
	tw.tween_property(pill, "modulate:a", 1.0, 0.12)
	tw.tween_interval(1.8)
	tw.tween_property(pill, "modulate:a", 0.0, 0.45)
	tw.tween_callback(pill.queue_free)

# ------------------------------------------------------------------ menús

func _centered_panel() -> Array:
	var root := Control.new()
	root.theme = theme_res
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	add_child(root)
	return [root, box]

func _build_main_menu() -> void:
	var mm := MainMenuArena.new()
	mm.name = "MainMenu"
	add_child(mm)
	mm.setup(self)
	main_menu = mm
	menu_back_btn = mm.back_btn

func _build_pause() -> void:
	var r := _centered_panel()
	pause_menu = r[0]
	var box: VBoxContainer = r[1]
	box.add_child(_label("PAUSA", 44, ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(_button("Volver al juego", func(): resume_requested.emit()))
	box.add_child(_button("Reaparecer", func(): respawn_requested.emit()))
	box.add_child(_button("Reiniciar", func(): restart_requested.emit()))
	box.add_child(_button("Mapa", func(): open_map()))
	box.add_child(_button("Atleta (nivel y atributos)", func(): open_athlete()))
	box.add_child(_button("Movimientos", func(): open_library()))
	box.add_child(_button("Tutorial de controles", func(): start_tutorial()))
	box.add_child(_button("Práctica de gestos", func():
		resume_requested.emit()
		Settings.trick_controls = 5
		touch.toggle_training(true)))
	box.add_child(_button("Ver repetición", func():
		resume_requested.emit()
		_on_quick_action("replay")))
	box.add_child(_button("Ajustes", func(): open_settings()))
	box.add_child(_button("Menú principal", func(): menu_requested.emit()))
	# Versión y calidad (para comprobar en el móvil que ha llegado la última)
	box.add_child(_label("Versión %s · calidad %s" % [VERSION, ["Baja", "Media", "Alta"][clampi(Settings.graphics_preset, 0, 2)]], 16, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER))
	pause_menu.visible = false

## Biblioteca de movimientos: solo en el menú, nunca ocupa la pantalla de juego.
func _build_library() -> void:
	var r := _centered_panel()
	library_panel = r[0]
	var box: VBoxContainer = r[1]
	box.add_child(_label("MOVIMIENTOS", 36, ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1000, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(980, 0)
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_font_size_override("bold_font_size", 20)
	text.text = MoveNames.safe(MoveLibrary.bbcode())
	scroll.add_child(text)
	box.add_child(_button("Volver", func(): library_panel.visible = false))
	library_panel.visible = false

## Distritos del mundo abierto a los que se puede viajar desde la pausa (clave de aparición, nombre, color)
const TRAVEL := [
	["freerun", "URBAN CITY · plaza central", Color(0.85, 0.9, 1.0)],
	["origins", "ORIGINS · hormigón y precisión", Color(0.9, 0.82, 0.66)],
	["neon", "NEON DISTRICT · azoteas de noche", Color(1.0, 0.3, 0.75)],
	["skyline", "SKYLINE · rascacielos", Color(1.0, 0.75, 0.4)],
	["sky_core", "SKYLINE · cima de la torre (48 m)", Color(1.0, 0.75, 0.4)],
	["academy", "FREERUNNING ACADEMY", Color(0.62, 0.42, 1.0)],
	["meeting", "PUNTO DE ENCUENTRO", Color(1.0, 0.85, 0.55)],
	["punta", "MEDITERRANEAN COAST · acantilado", Color(0.4, 0.85, 1.0)],
]
var travel_panel: Control

func _build_travel() -> void:
	var r := _centered_panel()
	travel_panel = r[0]
	var box: VBoxContainer = r[1]
	box.add_child(_label("VIAJAR", 40, ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	for t in TRAVEL:
		var key: String = t[0]
		var b := _button(t[1], func():
			travel_panel.visible = false
			game.travel_to(key))
		b.add_theme_color_override("font_color", t[2])
		box.add_child(b)
	box.add_child(_button("Volver", func(): travel_panel.visible = false))
	travel_panel.visible = false

func open_travel() -> void:
	if game.mode and game.mode.is_comp():
		popup("En una partida competitiva no se puede viajar", Color(1, 0.6, 0.4))
		return
	if travel_panel == null:
		_build_travel()
	travel_panel.visible = true
	move_child(travel_panel, get_child_count() - 1)

const VERSION := "2026.12.10-e"          # se sube en cada publicación (se ve en el menú de pausa)
var map_screen: MapScreen

## Mapa del mundo a pantalla completa (pausa el juego mientras está abierto).
func open_map() -> void:
	if map_screen == null:
		map_screen = MapScreen.new()
		map_screen.name = "MapScreen"
		add_child(map_screen)
		map_screen.setup(game)
		map_screen.closed.connect(func():
			touch.visible = _touch_wanted() and not game.paused
			if not game.paused:
				game.get_tree().paused = false)
	move_child(map_screen, get_child_count() - 1)
	if not game.paused:
		game.get_tree().paused = true
	touch.visible = false                   # los toques van al mapa (botones, fichas, cerrar)
	map_screen.open()

func open_library() -> void:
	library_panel.visible = true
	move_child(library_panel, get_child_count() - 1)

## Accesos rápidos neón de la botonera (columna izquierda).
func _on_quick_action(id: String) -> void:
	match id:
		"map":
			open_map()
		"library":
			game.set_paused(true)
			open_library()
		"tutorial":
			start_tutorial()
		"training", "parkour":
			touch.toggle_training()          # PARKOUR: práctica de los gestos, con su dibujo de ejemplo
		"shop":
			popup("TIENDA: próximamente (aún no hay objetos ni monedas)", Color(1, 0.8, 0.4))
		"missions":
			game.set_paused(true)
			open_athlete("daily")
		"focus":
			if game.rpg:
				game.rpg.toggle_focus()
		"multi":
			# Competitivo 1 vs 1 (CUP SYSTEM)
			if game.mode and game.mode.is_comp() and not game.mode.finished:
				popup("Ya estás en una partida competitiva", Color(1, 0.8, 0.4))
			else:
				game.show_menu()
				comp.open_hub()
		"settings":
			game.set_paused(true)
			open_settings()
		"respawn":
			respawn_requested.emit()
		"camera":
			game.camera.cycle_view()
			touch.view_label = CameraRig.VIEW_NAMES[game.camera.view]
			popup("Cámara: " + touch.view_label, ACCENT)
		"replay":
			if game.replay.can_start():
				game.start_replay()
			else:
				popup("Aún no hay nada que repetir", Color(1, 0.7, 0.4))

func start_tutorial() -> void:
	tutorial_step = 0
	touch.cam_used = false
	var p: PlayerController = game.player
	if not p.move_performed.is_connected(_on_tutorial_move):
		p.move_performed.connect(_on_tutorial_move)
	resume_requested.emit()
	_refresh_tutorial()

func _refresh_tutorial() -> void:
	if tutorial_label == null:
		return
	tutorial_label.visible = tutorial_step >= 0
	if tutorial_step >= 0:
		tutorial_label.text = MoveNames.safe("TUTORIAL %d/%d   %s" % [tutorial_step + 1, TUTORIAL.size(), TUTORIAL[tutorial_step][0]])

func _tutorial_advance() -> void:
	tutorial_step += 1
	if tutorial_step >= TUTORIAL.size():
		tutorial_step = -1
		popup("¡Tutorial completado! Biblioteca completa en Pausa › Movimientos", ACCENT)
	else:
		popup("¡Bien!", ACCENT)
	_refresh_tutorial()

func _on_tutorial_move(move_name: String, _q: float, _i: Dictionary) -> void:
	var prev := _last_move
	var recent := Time.get_ticks_msec() / 1000.0 - _last_move_t < 2.0
	_last_move = move_name
	_last_move_t = Time.get_ticks_msec() / 1000.0
	if tutorial_step < 0:
		return
	var want: Array = TUTORIAL[tutorial_step][1]
	var ok := want.has(move_name)
	if want.has("@twist") and (_i.get("twist_quarters", 0) > 0):
		ok = true
	if want.has("@vault") and (move_name.contains("Vault") or move_name.contains("Kong")):
		ok = true
	if want.has("@roundoff_back") and move_name in ["Backflip", "Gainer"] and prev == "Round-off" and recent:
		ok = true
	if ok:
		_tutorial_advance()

func _tutorial_tick(player: PlayerController) -> void:
	if tutorial_step < 0:
		return
	var want: Array = TUTORIAL[tutorial_step][1]
	if want.has("@camera") and (touch.cam_used or not touch.visible):
		_tutorial_advance()
		return
	if (want.has("@run") and player.speed() > 5.0) or (want.has("@air") and player.state == PlayerController.State.AIR):
		_tutorial_advance()

const SET_LABEL_W := 250.0
const SET_CTRL_W := 290.0
func _slider(box: VBoxContainer, text: String, key: String, mn: float, mx: float, step: float) -> void:
	var row := HBoxContainer.new()
	var l := _label(text, 18)
	l.custom_minimum_size.x = SET_LABEL_W
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = Settings.get(key)
	s.custom_minimum_size = Vector2(SET_CTRL_W - 70.0, 40)
	var val := _label("%.2f" % s.value, 18)
	val.custom_minimum_size.x = 60
	s.value_changed.connect(func(v):
		Settings.set(key, v)
		val.text = "%.2f" % v)
	row.add_child(s)
	row.add_child(val)
	box.add_child(row)

func _option(box: VBoxContainer, text: String, key: String, options: Array) -> void:
	var row := HBoxContainer.new()
	var l := _label(text, 18)
	l.custom_minimum_size.x = SET_LABEL_W
	row.add_child(l)
	var ob := OptionButton.new()
	for o in options:
		ob.add_item(o)
	ob.selected = int(Settings.get(key))
	ob.custom_minimum_size = Vector2(SET_CTRL_W, 44)
	ob.clip_text = true
	ob.fit_to_longest_item = false
	ob.item_selected.connect(func(i): Settings.set(key, i))
	row.add_child(ob)
	box.add_child(row)

func _check(box: VBoxContainer, text: String, key: String) -> void:
	var cb := CheckButton.new()
	cb.text = text
	cb.button_pressed = bool(Settings.get(key))
	cb.toggled.connect(func(v): Settings.set(key, v))
	box.add_child(cb)

## Ajustes en horizontal: dos columnas que caben en la pantalla del móvil (con desplazamiento si
## hace falta) y el botón de volver siempre visible arriba.
var _settings_scroll: ScrollContainer
func _build_settings() -> void:
	var r := _centered_panel()
	settings_panel = r[0]
	var box: VBoxContainer = r[1]
	var head := HBoxContainer.new()
	var title := _label("AJUSTES", 34, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Guardar y volver", func():
		Settings.save_settings()
		settings_panel.visible = false))
	box.add_child(head)
	_settings_scroll = ScrollContainer.new()
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.custom_minimum_size = Vector2(1160, 460)
	box.add_child(_settings_scroll)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 34)
	_settings_scroll.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	cols.add_child(right)
	# Columna izquierda: juego y cámara
	_option(left, "Ayuda de rotación", "rotation_assist", ["Pro (sin ayudas)", "Media", "Alta"])
	_option(left, "Controles de trucos", "trick_controls", ["Doble joystick (rueda)", "Solo gestos", "Solo cruceta", "Gestos + cruceta", "Botonera de botones", "Gestos: SALTO + GIRO (por defecto)"])
	_option(left, "Gráficos", "graphics_preset", ["Bajo", "Medio", "Alto"])
	# Backflip de captura real: versión desbloqueable (con N backflips hechos)
	var brow := HBoxContainer.new()
	var bl := _label("Estilo de backflip", 18)
	bl.custom_minimum_size.x = SET_LABEL_W
	brow.add_child(bl)
	var bob := OptionButton.new()
	bob.add_item("Clásico")
	bob.add_item("Captura real" if Settings.backflip_real_unlocked() else "Captura real (bloqueado)")
	bob.selected = Settings.backflip_style
	bob.custom_minimum_size = Vector2(SET_CTRL_W, 44)
	bob.clip_text = true
	bob.item_selected.connect(func(i):
		if i == 1 and not Settings.backflip_real_unlocked():
			bob.selected = 0
			popup("Te faltan %d backflips para desbloquearlo" % (Settings.BACKFLIP_REAL_UNLOCK - Settings.backflips_done()), Color(1, 0.7, 0.4))
			return
		Settings.backflip_style = i)
	brow.add_child(bob)
	left.add_child(brow)
	_option(left, "Estilo de mortales", "flip_anim_style", ["Clásico (agrupado)", "Capturado (Mixamo, más abierto)", "Variado (al azar)"])
	_option(left, "Cámara", "camera_mode", ["Híbrida (sigue y respeta lo que muevas)", "Manual", "Automática", "Pro (detrás de la carrera, como en los juegos profesionales)"])
	_slider(left, "Distancia cámara", "camera_distance", 0.75, 1.4, 0.05)
	_slider(left, "Altura cámara", "camera_height", 0.7, 1.5, 0.05)
	_slider(left, "Sensibilidad cámara", "camera_sensitivity", 0.3, 2.5, 0.05)
	_slider(left, "Cámara cinematográfica: intensidad", "camera_fx", 0.0, 1.5, 0.05)
	_slider(left, "Cámara: rapidez de reacción", "camera_response", 0.4, 2.0, 0.05)
	_slider(left, "Campo de visión (FOV)", "camera_fov", 0.85, 1.2, 0.01)
	_check(left, "Desenfoque de velocidad", "motion_blur")
	_slider(left, "Cantidad de desenfoque", "motion_blur_amount", 0.0, 1.5, 0.05)
	# Giro aéreo (joystick morado GIRO)
	_slider(left, "Giro: sensibilidad", "twist_sensitivity", 0.5, 2.0, 0.05)
	_slider(left, "Giro: velocidad máxima", "twist_max_speed", 8.0, 22.0, 0.5)
	_slider(left, "Giro: aceleración", "twist_accel", 40.0, 240.0, 5.0)
	_slider(left, "Giro: frenada al soltar", "twist_decel", 20.0, 160.0, 2.0)
	_slider(left, "Giro: asistencia", "twist_assist", 0.0, 1.0, 0.05)
	# Columna derecha: controles y pantalla
	_slider(right, "Sensibilidad joystick/gestos", "gesture_sensitivity", 0.4, 2.0, 0.05)
	_slider(right, "Tamaño controles", "control_scale", 0.7, 1.4, 0.05)
	# Editor de controles: mover cada botón y elegir qué movimiento lleva
	var eb := _button("EDITAR CONTROLES (mover botones y cambiar movimientos)", func():
		settings_panel.visible = false
		if game:
			game.set_paused(false)
			show_pause(false)
		touch.visible = true
		touch.start_edit(), 300.0)
	right.add_child(eb)
	_slider(right, "Opacidad controles", "control_opacity", 0.2, 1.0, 0.05)
	_check(right, "Parkour automático con SALTO (según el obstáculo)", "parkour_auto")
	_check(right, "GIRO dentro de SALTO (en el aire SALTO hace de GIRO)", "giro_in_salto")
	_check(right, "Modo zurdo (joystick a la derecha)", "left_handed")
	_check(right, "Invertir eje Y de cámara", "invert_camera_y")
	_check(right, "Encuadre libre de controles (atleta arriba a la izquierda)", "camera_framing")
	_check(right, "Forzar controles táctiles", "force_touch_ui")
	_check(right, "Mostrar FPS", "show_fps")
	_check(right, "Modo supervivencia (daño por caídas, vida y game over)", "rpg_survival")
	_check(right, "Bloquear trucos avanzados hasta desbloquearlos (habilidades)", "rpg_skill_locks")
	_check(right, "Cámara lenta al empezar un mortal", "slow_motion")
	_check(right, "Tiempo más lento al girar tirabuzones", "twist_slowmo")
	_check(right, "Cámara de despegue en los mortales", "takeoff_cam")
	settings_panel.visible = false

## ATLETA (RPG): pestañas ATRIBUTOS · HABILIDADES · DESAFÍOS · RÉCORDS.
var _ath_tab := "stats"
var _ath_tabs: HBoxContainer
var _ath_scroll: ScrollContainer
func _build_athlete() -> void:
	var r := _centered_panel()
	athlete_panel = r[0]
	var box: VBoxContainer = r[1]
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var title := _label("ATLETA", 32, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Volver", func(): athlete_panel.visible = false, 170.0))
	box.add_child(head)
	_ath_tabs = HBoxContainer.new()
	_ath_tabs.add_theme_constant_override("separation", 8)
	for t in [["stats", "ATRIBUTOS"], ["skills", "HABILIDADES"], ["daily", "DESAFÍOS"], ["records", "RÉCORDS"]]:
		var b := _button(t[1], func(): _ath_tab = t[0]; _refresh_athlete(), 230.0)
		b.set_meta("tab", t[0])
		_ath_tabs.add_child(b)
	box.add_child(_ath_tabs)
	_ath_scroll = ScrollContainer.new()
	_ath_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ath_scroll.custom_minimum_size = Vector2(1120, 430)
	box.add_child(_ath_scroll)
	_ath_box = VBoxContainer.new()
	_ath_box.add_theme_constant_override("separation", 6)
	_ath_box.custom_minimum_size.x = 1100
	_ath_scroll.add_child(_ath_box)
	athlete_panel.visible = false
	SaveData.progress_changed.connect(func(): if athlete_panel.visible: _refresh_athlete())

## Barra simple (fondo oscuro + relleno de color) que se ve igual en todos los temas
func _bar(sz: Vector2, frac: float, col: Color) -> Control:
	var bg := Panel.new()
	bg.custom_minimum_size = sz
	bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.12)
	sb.set_corner_radius_all(int(sz.y * 0.5))
	bg.add_theme_stylebox_override("panel", sb)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if frac > 0.0:
		var fill := Panel.new()
		var fs := StyleBoxFlat.new()
		fs.bg_color = col
		fs.set_corner_radius_all(int(sz.y * 0.5))
		fill.add_theme_stylebox_override("panel", fs)
		fill.position = Vector2.ZERO
		fill.size = Vector2(maxf(sz.x * clampf(frac, 0.0, 1.0), sz.y), sz.y)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(fill)
	return bg

func open_athlete(tab := "") -> void:
	if tab != "":
		_ath_tab = tab
	# El alto de la lista se ajusta a la pantalla (el botón de volver siempre a la vista)
	_ath_scroll.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y - 300.0, 220.0, 460.0)
	_refresh_athlete()
	athlete_panel.visible = true

func _refresh_athlete() -> void:
	for c in _ath_box.get_children():
		c.queue_free()
	for b in _ath_tabs.get_children():
		b.modulate = Color(1, 1, 1) if b.get_meta("tab") == _ath_tab else Color(1, 1, 1, 0.5)
	var p: Dictionary = SaveData.progress
	var lv := int(p.level)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(_label("NIVEL %d" % lv, 28, Color(0.75, 0.6, 1.0)))
	var frac := 1.0 if lv >= Progression.MAX_LEVEL else float(p.xp) / float(Progression.xp_needed(lv))
	top.add_child(_bar(Vector2(380, 20), frac, Color(0.75, 0.6, 1.0)))
	top.add_child(_label("MÁX" if lv >= Progression.MAX_LEVEL else "%d / %d XP" % [int(p.xp), Progression.xp_needed(lv)], 17, Color(1, 1, 1, 0.75)))
	_ath_box.add_child(top)
	match _ath_tab:
		"stats":
			_ath_stats(p)
		"skills":
			_ath_skills(p)
		"daily":
			_ath_daily(p)
		_:
			_ath_records(p)

func _ath_stats(p: Dictionary) -> void:
	var pts := int(p.points)
	_ath_box.add_child(_label("Puntos: %d   ·   cada nivel da %d   ·   subir cuesta más cuanto más alto (1, 1, 1, 1, 2, 2...)" % [pts, Progression.POINTS_PER_LEVEL], 18, Color(1, 0.88, 0.3) if pts > 0 else Color(1, 1, 1, 0.6)))
	for k in Progression.STATS:
		var v := int(p.stats.get(k, 0))
		var mx := Progression.stat_max(k)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 520
		col.add_child(_label(Progression.stat_name(k), 19))
		col.add_child(_label(Progression.stat_info(k), 14, Color(1, 1, 1, 0.6)))
		row.add_child(col)
		row.add_child(_bar(Vector2(260, 16), float(v) / mx, ACCENT))
		row.add_child(_label("%d / %d" % [v, mx], 18))
		var plus := _button("+%d" % Progression.cost(v) if v < mx else "MÁX", func():
			if not SaveData.spend_point(k):
				popup("Te faltan puntos: sube de nivel" if v < mx else "Ya está al máximo", Color(1, 0.7, 0.4)), 86.0)
		plus.disabled = not Progression.can_raise(p, k)
		row.add_child(plus)
		_ath_box.add_child(row)
	_ath_box.add_child(_button("Repartir de nuevo (devuelve todos los puntos)", func(): SaveData.reset_stat_points(), 520.0))

func _ath_skills(p: Dictionary) -> void:
	if not Settings.rpg_skill_locks:
		_ath_box.add_child(_label("Desbloqueos desactivados en Ajustes: tienes todos los movimientos", 17, Color(1, 0.8, 0.4)))
	var branch := ""
	for id in Skills.ORDER:
		var d: Array = Skills.TREE[id]
		if String(d[1]) != branch:
			branch = String(d[1])
			_ath_box.add_child(_label(branch.to_upper(), 20, ACCENT))
		var ok := Skills.unlocked(p, id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var icon := _label("✓" if ok else "✗", 20, Color(0.45, 1, 0.6) if ok else Color(1, 1, 1, 0.45))
		icon.custom_minimum_size.x = 34
		row.add_child(icon)
		var nm := _label(String(d[0]), 18, Color.WHITE if ok else Color(1, 1, 1, 0.6))
		nm.custom_minimum_size.x = 330
		row.add_child(nm)
		row.add_child(_label(String(d[5]) if ok else Skills.missing(p, id), 15, Color(1, 1, 1, 0.65) if ok else Color(1, 0.75, 0.45)))
		_ath_box.add_child(row)

func _ath_daily(p: Dictionary) -> void:
	_ath_box.add_child(_label("DESAFÍOS DE HOY (%s) · se renuevan cada día" % Challenges.today(), 19, ACCENT))
	for c in Challenges.ensure(p):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var nm := _label(("✓  " if c.done else "") + Challenges.text(c), 18, Color(0.45, 1, 0.6) if c.done else Color.WHITE)
		nm.custom_minimum_size.x = 560
		row.add_child(nm)
		row.add_child(_bar(Vector2(240, 16), float(c.n) / maxf(float(c.target), 1.0), Color(1, 0.8, 0.3)))
		row.add_child(_label("%d / %d   ·   +%d XP" % [int(c.n), int(c.target), int(c.xp)], 16, Color(1, 1, 1, 0.75)))
		_ath_box.add_child(row)
	_ath_box.add_child(_label("Más experiencia: trucos, combos, recepciones perfectas, recorridos, zonas nuevas y coleccionables (fragmentos azules 10 XP, cristales dorados 50, núcleos morados 150)", 14, Color(1, 1, 1, 0.6)))

func _ath_records(p: Dictionary) -> void:
	var st: Dictionary = SaveData.stats
	var col: Node = game.rpg.collectibles if game and game.rpg else null
	var lines := [
		["Puntuación guardada (total)", str(int(SaveData.get_record("saved_score", 0)))],
		["Mejor combo (modo libre)", str(int(SaveData.get_record("freerun_best_combo", 0)))],
		["Experiencia total", str(int(p.get("total_xp", 0)))],
		["Mayor caída superada", "%.1f m" % float(SaveData.get_record("max_drop", 0.0))],
		["Más tiempo en el aire", "%.2f s" % float(SaveData.get_record("max_air", 0.0))],
		["Movimientos hechos", str(int(st.get("moves_total", 0)))],
		["Mortales", str(int(st.get("flips_total", 0)))],
		["Recepciones perfectas", str(int(st.get("perfect_landings", 0)))],
		["Recorridos terminados", str(int(st.get("courses_done", 0)))],
		["Zonas descubiertas", str(int(st.get("discovered", 0)))],
		["Desafíos diarios completados", str(int(st.get("daily_done", 0)))],
		["Game over", str(int(st.get("game_overs", 0)))],
	]
	if col:
		lines.append(["Coleccionables", "%d / %d  (azules %d/%d · dorados %d/%d · morados %d/%d)" % [col.taken_count(), col.total(),
			col.taken_count("fragment"), col.total("fragment"), col.taken_count("crystal"), col.total("crystal"), col.taken_count("core"), col.total("core")]])
	for l in lines:
		var row := HBoxContainer.new()
		var a := _label(l[0], 18, Color(1, 1, 1, 0.75))
		a.custom_minimum_size.x = 460
		row.add_child(a)
		row.add_child(_label(l[1], 18))
		_ath_box.add_child(row)
	_ath_box.add_child(_label("Clasificaciones online: todavía no (el servidor online solo gestiona las partidas competitivas).", 14, Color(1, 1, 1, 0.5)))

func open_settings() -> void:
	settings_panel.visible = true
	# El alto del área de ajustes se ajusta a la pantalla (el botón de volver siempre se ve)
	if _settings_scroll:
		var vh: float = get_viewport().get_visible_rect().size.y
		_settings_scroll.custom_minimum_size.y = clampf(vh - 170.0, 220.0, 520.0)
	move_child(settings_panel, get_child_count() - 1)

func show_main_menu(v: bool) -> void:
	main_menu.visible = v
	if menu_back_btn:
		menu_back_btn.visible = v and game != null and String(game.get("last_mode")) != ""

# ---------------------------------------------------------------- repetición

var replay_ui: Control
var _rp_play: Button
var _rp_speed: Button
var _rp_view: Button
var _rp_slider: HSlider
var _rp_sync := false

func _build_replay() -> void:
	replay_ui = Control.new()
	replay_ui.theme = theme_res
	replay_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	replay_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	replay_ui.visible = false
	add_child(replay_ui)
	# Arrastrar en cualquier parte = mover la cámara libre alrededor del atleta
	replay_ui.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventScreenDrag:
			game.replay.orbit(ev.relative)
		elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			game.replay.orbit(ev.relative)
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			game.replay.zoom(0.9)
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			game.replay.zoom(1.1))
	var title := _label("REPETICIÓN  ·  arrastra para mover la cámara  ·  graba con la grabación de pantalla del móvil", 18, Color(1, 0.92, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	title.position.y = 14
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	replay_ui.add_child(title)
	var bar := VBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -132
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_bottom = -12
	replay_ui.add_child(bar)
	_rp_slider = HSlider.new()
	_rp_slider.min_value = 0.0
	_rp_slider.max_value = 1.0
	_rp_slider.step = 0.001
	_rp_slider.custom_minimum_size.y = 34
	_rp_slider.value_changed.connect(func(v: float):
		if not _rp_sync:
			game.replay.paused = true
			game.replay.seek(v)
			_refresh_replay())
	bar.add_child(_rp_slider)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	_rp_play = _button("PAUSA", func(): game.replay.toggle_pause(), 130)
	row.add_child(_rp_play)
	row.add_child(_button("INICIO", func(): game.replay.restart(), 120))
	_rp_speed = _button("x1", func(): game.replay.cycle_speed(), 90)
	row.add_child(_rp_speed)
	_rp_view = _button("CÁMARA: LIBRE", func(): game.replay.cycle_view(), 230)
	row.add_child(_rp_view)
	row.add_child(_button("-", func(): game.replay.zoom(1.2), 60))
	row.add_child(_button("+", func(): game.replay.zoom(0.8), 60))
	row.add_child(_button("SALIR", func(): game.stop_replay(), 120))
	game.replay.changed.connect(_refresh_replay)

func _refresh_replay() -> void:
	if replay_ui == null:
		return
	var rp: Replay = game.replay
	_rp_play.text = "PLAY" if rp.paused else "PAUSA"
	_rp_speed.text = "x%s" % ("1" if rp.speed == 1.0 else ("0.5" if rp.speed == 0.5 else "0.25"))
	_rp_view.text = "CÁMARA: " + String(Replay.VIEWS[rp.view])

func show_replay(v: bool) -> void:
	replay_ui.visible = v
	hud.visible = not v
	touch.visible = (not v) and _touch_wanted()
	_refresh_replay()

func show_pause(v: bool) -> void:
	pause_menu.visible = v

func _apply_settings() -> void:
	if hud.visible:
		touch.visible = _touch_wanted()
	if game and game.has_method("apply_graphics"):
		game.apply_graphics()
