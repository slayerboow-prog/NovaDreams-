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
const TRAIL_LIFE := 0.32              # estela de luz de manos y pies (s)
const TRAIL_LIMBS := ["hl", "hr", "fl", "fr"]
var _trail := {}                      # extremo → [[posición, edad], ...]
var _rig: BodyRig
var _rev_last := 0                    # vueltas de mortal completadas (destello al cerrar cada una)
var _rev_flash := 0.0
var _rev_pos := Vector3.ZERO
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
	_tick_trail(dt)
	queue_redraw()

## Estela: guarda dónde van las manos y los pies mientras gira (mortales, tirabuzones, rondadas...)
## y envejece los puntos; dibuja el giro en el aire y se desvanece al aterrizar.
func _tick_trail(dt: float) -> void:
	if player == null:
		return
	if _rig == null:
		_rig = player.get_node_or_null("Rig") as BodyRig
		if _rig == null:
			return
	var spinning := (player.state == PlayerController.State.AIR and player.tricks.active and player.tricks.has_rotation()) \
		or player.state == PlayerController.State.SKILL
	for k in TRAIL_LIMBS:
		var arr: Array = _trail.get(k, [])
		for e in arr:
			e[1] = float(e[1]) + dt
		while not arr.is_empty() and float(arr[0][1]) > TRAIL_LIFE:
			arr.pop_front()
		if spinning:
			arr.append([_rig.limb_end(k), 0.0])
		_trail[k] = arr
	# Destello al cerrar cada vuelta de mortal
	var revs := 0
	if player.state == PlayerController.State.AIR and player.tricks.active:
		var tr := player.tricks
		revs = int(floor((absf(float(tr.total.pitch)) + absf(float(tr.total.roll))) / TAU + 0.03))
		if revs > _rev_last:
			_rev_flash = 1.0
			_rev_pos = player.global_position + Vector3.UP * 0.9
	_rev_last = revs
	_rev_flash = move_toward(_rev_flash, 0.0, dt * 4.0)

## Marcador de partida copiado de la hoja de referencia (escena 1190×544):
## arriba a la izquierda pausa + cronómetro, PUNTUACIÓN con el multiplicador en brocha amarilla y
## COMBO; arriba a la derecha el aro de giro con la silueta, los grados y el truco en brocha magenta,
## y la barra de energía vertical por segmentos (resistencia). Con controles táctiles el bloque de
## la derecha se reduce y se aparta para no pisar los botones de trucos.
const YELLOW := Color(1.0, 0.86, 0.0)
const CYAN := Color(0.15, 0.8, 1.0)
const MAGENTA := Color(0.83, 0.24, 1.0)
const REF_H := 544.0

var ui                                  # GameUI (cronómetro de la partida)
var show_score := true                  # en el competitivo el marcador propio lo sustituye
var touch_on := false                   # botones táctiles visibles: el bloque derecho se aparta
var _deg := 0                           # grados del último truco (se mantienen mientras se desvanece)
var _pose := "tuck"
var _rot := 0.0
var _frac := 0.0

func _s() -> float:
	return clampf(size.y / REF_H * 0.8, 0.6, 2.0)

func _draw() -> void:
	if player == null:
		return
	_athlete_fx()
	var s := _s()
	_left_block(s)
	var al := maxf(_alpha, _skill_alpha)
	if _skill_alpha > 0.01 and _alpha < 0.01:
		_pose = "kong" if _skill_text.contains("KONG") else ("vault" if _skill_text.contains("PASAVALLAS") or _skill_text.contains("VAULT") else "run")
		_rot = 0.0
		_frac = 0.0
		_deg = -1
		_last_name = _skill_text
	elif _alpha > 0.01 and player.tricks.active:
		var tr := player.tricks
		var ax := tr.primary_axis()
		var twisting := absf(float(tr.total.twist)) > 0.05 or absf(float(tr.rate.twist)) > 0.1
		var ang: float = absf(float(tr.total.twist)) if twisting else absf(float(tr.total.get(ax, 0.0)))
		var up := tr.basis * Vector3.UP
		match ax:
			"pitch": _rot = -tr.total.pitch
			"roll": _rot = tr.total.roll
			_: _rot = atan2(up.x, up.y)
		_pose = "twist" if twisting and not tr.tucked else ("tuck" if tr.tucked else "layout")
		_deg = int(rad_to_deg(ang) + 0.5)
		_frac = fposmod(ang, TAU) / TAU
		if ang > 0.1 and _frac < 0.02:
			_frac = 1.0
	_right_block(s, al)

## Pausa (cuadrado negro con borde blanco) y cronómetro en una pastilla negra
func _left_block(s: float) -> void:
	var pr := Rect2(Vector2(40, 38) * s, Vector2(60, 54) * s)
	_panel(pr, 8.0 * s)
	draw_rect(Rect2(pr.position + Vector2(20, 14) * s, Vector2(7, 26) * s), Color.WHITE)
	draw_rect(Rect2(pr.position + Vector2(33, 14) * s, Vector2(7, 26) * s), Color.WHITE)
	var t := _timer_value()
	if t < 0.0:                                 # modo libre sin recorrido: sin cronómetro
		_score_block(s)
		return
	var tr := Rect2(Vector2(116, 40) * s, Vector2(196, 50) * s)
	var poly := ArenaStyle.skew(tr, 12.0 * s)
	draw_colored_polygon(poly, Color(0.02, 0.02, 0.04, 0.88))
	var pl := poly.duplicate()
	pl.append(poly[0])
	for g in 3:                                   # halo azul alrededor del marco
		draw_polyline(pl, Color(0.2, 0.5, 1.0, 0.22 - 0.06 * g), (5.0 + 5.0 * g) * s, true)
	draw_polyline(pl, Color(0.75, 0.88, 1.0, 0.95), maxf(1.5, 2.2 * s), true)
	_stopwatch(tr.position + Vector2(33, 25) * s, 15.0 * s)
	var ts := "%02d:%05.2f" % [int(t / 60.0) % 100, fmod(t, 60.0)]
	KitUI.txt(self, tr.position + Vector2(64, 36) * s, ts, int(30 * s), Color.WHITE, 0)
	_score_block(s)

## El cronómetro solo sale cuando cuenta algo: contrarreloj, recorridos/circuitos, Freestyle
## (cuenta atrás) y partidas 1 vs 1. Devuelve -1 para ocultarlo.
func _timer_value() -> float:
	if ui == null or ui.game == null:
		return -1.0
	var g = ui.game
	var m = g.get("mode")
	if m != null and m.get("hide_hud_timer") == true:     # el modo dibuja su propio cronómetro (Creator)
		return -1.0
	if m != null:
		if m.has_method("is_comp") and m.is_comp() and "elapsed" in m:
			return float(m.elapsed)
		if "time_left" in m:
			return float(m.time_left)
		if "running" in m and "time" in m:          # contrarreloj (también antes de salir: 00:00)
			return float(m.time)
	var pk := ChallengePark.current
	if pk != null and is_instance_valid(pk) and (pk.running or pk.done):
		return pk.time
	var ct = g.get("course_tracker")
	if ct != null and int(ct.active) >= 0:
		return float(ct.time)
	return -1.0

func _score_block(s: float) -> void:
	if not show_score or combo == null:
		return
	# PUNTUACIÓN: rótulo en brocha negra, cifra grande y el multiplicador en brocha amarilla
	var pop := 1.0 + 0.08 * _combo_pop
	var lx := 84.0 if touch_on else 0.0           # con táctil, el rótulo va a la derecha del botón MENÚ
	KitUI.brush(self, Rect2(Vector2(26 + lx, 108) * s, Vector2(190, 54) * s), Color(0, 0, 0.02, 0.92))
	KitUI.txt(self, Vector2(46 + lx, 146) * s, "PUNTUACIÓN", int(25 * s), Color.WHITE, 0)
	var score := combo.total_score + combo.current_value()
	var rpg = ui.game.get("rpg") if ui != null and ui.game != null else null
	if rpg != null and rpg.has_method("temp_score"):
		score = rpg.temp_score()
	var sv := KitUI.fmt_int(score)
	var vfs := int(64 * s * pop)
	var vw := KitUI.tw(sv, vfs)
	KitUI.brush(self, Rect2(Vector2(14, 150) * s, Vector2(maxf(250.0, vw / s + 70.0), 90) * s), Color(0, 0, 0.02, 0.9))
	KitUI.txt(self, Vector2(44, 222) * s, sv, vfs, Color.WHITE, int(3 * s))
	var mx := 44.0 * s + vw + 10.0 * s
	var mr := Rect2(Vector2(mx, 172 * s), Vector2(130, 58) * s)
	KitUI.brush(self, mr.grow(6.0 * s), Color(YELLOW, 0.35), true)
	KitUI.brush(self, mr, YELLOW)
	KitUI.txt(self, mr.position + Vector2(30, 42) * s, "x%.1f" % combo.multiplier, int(38 * s * pop), Color(0.05, 0.05, 0.08), 0)
	# COMBO en amarillo sobre brocha negra con el trazo morado detrás
	var on := combo.active
	var ca := 1.0 if on else 0.55
	KitUI.brush(self, Rect2(Vector2(30, 262) * s, Vector2(200, 60) * s), Color(MAGENTA, 0.95 * ca), true)
	KitUI.brush(self, Rect2(Vector2(22, 252) * s, Vector2(190, 62) * s), Color(0, 0, 0.02, 0.94 * ca))
	KitUI.txt(self, Vector2(44, 302) * s, "COMBO", int(48 * s * (1.0 + 0.06 * _combo_pop)), Color(YELLOW, ca), int(3 * s))
	if on and not combo.chain.is_empty():
		var tail: Array = combo.chain.slice(maxi(0, combo.chain.size() - 3)).map(func(n): return MoveNames.es(n))
		KitUI.txt(self, Vector2(48, 244) * s, " › ".join(tail), int(15 * s), Color(YELLOW, 0.95), int(2 * s))

func _panel(r: Rect2, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.04, 0.9)
	sb.border_color = Color(0.75, 0.88, 1.0, 0.95)
	sb.set_border_width_all(maxi(2, int(2.5 * _s())))
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	sb.shadow_color = Color(0.2, 0.5, 1.0, 0.55)          # brillo azul de la hoja
	sb.shadow_size = int(9 * _s())
	draw_style_box(sb, r)

func _stopwatch(c: Vector2, r: float) -> void:
	draw_arc(c, r, 0.0, TAU, 32, Color.WHITE, maxf(2.0, r * 0.2), true)
	draw_rect(Rect2(c + Vector2(-r * 0.25, -r * 1.45), Vector2(r * 0.5, r * 0.3)), Color.WHITE)
	draw_line(c + Vector2(r * 0.75, -r * 0.75), c + Vector2(r * 1.0, -r * 1.0), Color.WHITE, maxf(2.0, r * 0.18))
	draw_line(c, c + Vector2(r * 0.45, -r * 0.45), Color.WHITE, maxf(2.0, r * 0.16))
	draw_line(c, c + Vector2(0, -r * 0.65), Color.WHITE, maxf(2.0, r * 0.16))

## Aro de giro con silueta, grados, truco en brocha magenta y barra de energía vertical
func _right_block(s: float, al: float) -> void:
	var W := size.x
	var k := s
	var rc := Vector2(W - 225.0 * s, 115.0 * s)        # centro del aro (x 965 de 1190 en la referencia)
	var rr := 98.0 * s
	var bar := Rect2(Vector2(W - 82.0 * s, 38.0 * s), Vector2(32, 224) * s)
	if touch_on:
		# Móvil: fila compacta por encima de la rueda de SALTO (aro, grados a su derecha y el
		# truco debajo), todo por encima de y≈150 y a la izquierda de VAULT
		k = s * 0.46
		rc = Vector2(W - 430.0 * s, 58.0 * s)
		rr = 98.0 * k
		bar = Rect2(Vector2(W - 150.0 * s, 10.0 * s), Vector2(18, 76) * s)
	_energy(bar)
	if al <= 0.01:
		return
	# Aro: pista azul oscura, arco del giro (blanco → magenta → cian) y silueta negra dentro
	Neon.disc(self, rc, rr - 12.0 * k, Color(0.85, 0.92, 1.0, 0.28 * al))
	draw_arc(rc, rr, 0.0, TAU, 72, Color(0.05, 0.12, 0.35, 0.85 * al), 20.0 * k, true)
	draw_arc(rc, rr, 0.0, TAU, 72, Color(CYAN, 0.35 * al), 3.0 * k, true)
	var f := clampf(_frac, 0.0, 1.0) if _deg >= 0 else 1.0
	var n := maxi(2, int(48.0 * f))
	for i in n:
		var a0 := -PI * 0.5 - TAU * f * float(i) / float(n)
		var a1 := -PI * 0.5 - TAU * f * float(i + 1) / float(n)
		var t := float(i) / float(n)
		var col := Color.WHITE.lerp(MAGENTA, clampf(t * 2.0, 0.0, 1.0)).lerp(CYAN, clampf(t * 2.0 - 1.0, 0.0, 1.0))
		draw_arc(rc, rr, a0, a1, 3, Color(col, al), 16.0 * k, true)
	KitUI.brush(self, Rect2(rc - Vector2(rr, rr * 0.75), Vector2(rr * 2.0, rr * 1.5)), Color(MAGENTA, 0.18 * al), true)
	Neon.athlete(self, _pose, rc + Vector2(0, 4) * k, 62.0 * k, Color(0, 0, 0.02, al), _rot)
	# Grados grandes bajo el aro
	if _deg >= 0:
		var ds := "%d°" % _deg
		var dfs := int(68 * k)
		var dw := KitUI.tw(ds, dfs)
		var dp := Vector2(rc.x - dw * 0.5, rc.y + rr + 58.0 * k)
		if touch_on:
			dfs = int(52 * s * 0.8)
			dp = Vector2(rc.x + rr + 16.0 * s, rc.y + 18.0 * s)
		KitUI.txt(self, dp, ds, dfs, Color(1, 1, 1, al), int(4 * k))
	# Nombre del truco en brocha magenta
	var nm := MoveNames.es(_last_name).to_upper()
	var nfs := int(34 * k)
	var bw := 230.0 * k
	while KitUI.tw(nm, nfs) > bw * 1.25 and nfs > int(14 * k):
		nfs -= 1
	var nw := KitUI.tw(nm, nfs)
	var bw2 := maxf(bw, nw + 50.0 * k)
	var ny := rc.y + rr + (118.0 if _deg >= 0 else 40.0) * k
	if touch_on:
		nfs = int(nfs * 1.25)
		while KitUI.tw(nm, nfs) > 290.0 * s and nfs > 12:
			nfs -= 1
		nw = KitUI.tw(nm, nfs)
		bw2 = nw + 40.0 * s
		ny = rc.y + rr + 34.0 * s
	var br := Rect2(Vector2(rc.x - bw2 * 0.5, ny - 40.0 * k), Vector2(bw2, 56.0 * k))
	if touch_on:
		br = Rect2(Vector2(rc.x - rr, ny - 26.0 * s), Vector2(bw2, 36.0 * s))
	KitUI.brush(self, br.grow(6.0 * k), Color(MAGENTA, 0.45 * al), true)
	KitUI.brush(self, br, Color(MAGENTA, al))
	KitUI.txt(self, Vector2(br.get_center().x - nw * 0.5, ny), nm, nfs, Color(1, 1, 1, al), int(3 * k))
	if _tw_flash > 0.01:
		draw_arc(rc, rr + 10.0 * k, 0.0, TAU, 64, Color(1, 1, 1, _tw_flash * al), 5.0 * k, true)

## Barra de energía: marco negro con borde claro y segmentos verde (arriba) → cian → azul (abajo)
func _energy(r: Rect2) -> void:
	var rpg = ui.game.get("rpg") if ui != null and ui.game != null else null
	var f := 1.0
	var tired := false
	if rpg != null:
		f = clampf(float(rpg.stamina) / maxf(float(rpg.max_stamina()), 1.0), 0.0, 1.0)
		tired = bool(rpg.exhausted)
	_panel(r, r.size.x * 0.3)
	var segs := 16
	var inner := r.grow(-r.size.x * 0.18)
	var gap := maxf(1.0, inner.size.y * 0.012)
	var sh := (inner.size.y - gap * float(segs - 1)) / float(segs)
	var lit := int(ceilf(f * float(segs)))
	for i in segs:
		var y := inner.end.y - float(i + 1) * sh - float(i) * gap
		var t := float(i) / float(segs - 1)
		var col := Color(0.15, 0.45, 1.0).lerp(Color(0.1, 0.85, 1.0), clampf(t * 2.0, 0.0, 1.0)).lerp(Color(0.35, 1.0, 0.3), clampf(t * 2.0 - 1.0, 0.0, 1.0))
		if tired:
			col = Color(1.0, 0.4, 0.2)
		draw_rect(Rect2(Vector2(inner.position.x, y), Vector2(inner.size.x, sh)), col if i < lit else Color(0.12, 0.14, 0.2, 0.8))

## Efectos sobre el atleta: destello en los pies al aterrizar.
func _athlete_fx() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# (sin aro alrededor del atleta durante el mortal ni anillo en el tirabuzón: no gustaba)
	_draw_trail(cam)
	if _rev_flash > 0.01 and not cam.is_position_behind(_rev_pos):
		# Vuelta cerrada: destello en estrella (rayos cortos que salen del cuerpo)
		var c := cam.unproject_position(_rev_pos)
		var rr := (cam.unproject_position(_rev_pos + cam.global_transform.basis.x * 0.9) - c).length()
		var t := 1.0 - _rev_flash
		var col := _trail_color()
		for i in 8:
			var a := float(i) / 8.0 * TAU + 0.2
			var d := Vector2(cos(a), sin(a))
			var r0 := rr * (0.55 + t * 0.5)
			var r1 := r0 + rr * (0.25 + (0.2 if i % 2 == 0 else 0.0)) * (1.0 - t * 0.5)
			draw_line(c + d * r0, c + d * r1, Color(col, 0.35 * _rev_flash), 7.0, true)
			draw_line(c + d * r0, c + d * r1, Color(1, 1, 1, 0.9 * _rev_flash), 2.5, true)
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

## Color de la estela según el multiplicador del combo: cian → magenta → dorado.
func _trail_color() -> Color:
	var m := combo.multiplier if combo != null and combo_on else 1.0
	if m >= 2.5:
		return YELLOW
	if m >= 1.5:
		return MAGENTA
	return CYAN

func _draw_trail(cam: Camera3D) -> void:
	var col := _trail_color()
	for k in TRAIL_LIMBS:
		var arr: Array = _trail.get(k, [])
		if arr.size() < 3:
			continue
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var glow := PackedColorArray()
		for e in arr:
			var wp: Vector3 = e[0]
			if cam.is_position_behind(wp):
				continue
			var a := clampf(1.0 - float(e[1]) / TRAIL_LIFE, 0.0, 1.0)
			pts.append(cam.unproject_position(wp))
			cols.append(Color(col.lerp(Color.WHITE, a * 0.6), a * a * 0.95))
			glow.append(Color(col, a * a * 0.3))
		if pts.size() < 3:
			continue
		draw_polyline_colors(pts, glow, 14.0, true)
		draw_polyline_colors(pts, cols, 4.0, true)

static func _thousands(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out
