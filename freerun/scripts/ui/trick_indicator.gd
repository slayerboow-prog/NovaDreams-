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
	if combo != null and combo_on:
		var pts := combo.current_value()
		if pts != _last_pts or absf(combo.multiplier - _last_mult) > 0.01:
			_combo_pop = 1.0
		_last_pts = pts
		_last_mult = combo.multiplier
	_combo_pop = move_toward(_combo_pop, 0.0, dt * 4.0)
	_ult_t = maxf(_ult_t - dt, 0.0)
	if combo != null:
		if combo.active:
			_combo_n = combo.chain.size()
			if combo.chain.size() > _cadena:
				_ult = combo.chain[-1]
				_ult_pts = int((combo.points - (_pts_antes if _cadena > 0 else 0.0)) * combo.multiplier)
				_ult_t = 1.8
			_pts_antes = combo.points
		_cadena = combo.chain.size() if combo.active else 0
		_combo_a = move_toward(_combo_a, 1.0 if combo_on else 0.0, dt * 4.0)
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
		or (player.state == PlayerController.State.SKILL \
			and not (String(player.skill.get("id", "")).begins_with("patada_") and float(player.skill.get("s", 0.0)) > 0.3))   # levantarse no lleva estela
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

## Marcador de partida (estilo en HudEstilo). A la izquierda, pausa, PUNTUACIÓN con el multiplicador, MEJOR y COMBO; a la
## derecha, el aro del giro con los grados, el último movimiento con lo que ha dado y la energía por segmentos.
## Con los botones táctiles puestos ocupa los huecos que dejan: no mueve ni tapa ninguno.
const H := preload("res://scripts/ui/hud_estilo.gd")

var ui                                  # GameUI (cronómetro de la partida)
var show_score := true                  # en el competitivo el marcador propio lo sustituye
var touch_on := false                   # botones táctiles visibles: el bloque derecho se aparta
var _deg := 0                           # grados del último truco (se mantienen mientras se desvanece)
var _pose := "tuck"
var _rot := 0.0
var _frac := 0.0
var _gira := false
var _combo_a := 0.0                     # el COMBO aparece y se va con el combo
var _combo_n := 0
var _ult := ""                          # último movimiento contado y los puntos que dio
var _ult_pts := 0
var _ult_t := 0.0
var _pts_antes := 0.0
var _cadena := 0

func _s() -> float:
	return clampf(size.y / 720.0, 0.55, 2.4)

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
		_gira = twisting
		_pose = "twist" if twisting and not tr.tucked else ("tuck" if tr.tucked else "layout")
		_deg = int(rad_to_deg(ang) + 0.5)
		_frac = fposmod(ang, TAU) / TAU
		if ang > 0.1 and _frac < 0.02:
			_frac = 1.0
	_right_block(s, al)

## Zona de la pausa (la usa GameUI para el botón)
func zona_pausa() -> Rect2:
	var s := _s()
	return Rect2(Vector2(20, 14) * s, Vector2(78, 50) * s)

## Pausa y, cuando cuenta algo, el cronómetro
func _left_block(s: float) -> void:
	var pr := zona_pausa()
	var p := H.tumbado(pr)
	draw_colored_polygon(p, Color(H.NOCHE, 0.62))
	H.contorno(self, p, Color(H.LINEA, 0.62), maxf(1.4 * s, 1.0))
	var c := pr.get_center() + Vector2(pr.size.y * H.INCLINA * 0.5, 0)
	for x: float in [-10.5, 3.5]:
		draw_rect(Rect2(c + Vector2(x, -13) * s, Vector2(7, 26) * s), H.BLANCO)
	var t := _timer_value()
	if t >= 0.0:
		var o := Vector2(140, 14) * s
		H.rotulo(self, o + Vector2(0, 14) * s, "TIEMPO", int(15 * s), H.GRIS)
		H.txt(self, o + Vector2(-3, 47) * s, "%02d:%05.2f" % [int(t / 60.0) % 100, fmod(t, 60.0)], int(36 * s), H.BLANCO)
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

## Puntos en juego: los mismos que cuenta la partida
func _puntos() -> int:
	var rpg = ui.game.get("rpg") if ui != null and ui.game != null else null
	if rpg != null and rpg.has_method("temp_score"):
		return rpg.temp_score()
	return combo.total_score + combo.current_value()

## Récord de verdad: se guarda cuando el combo se cierra, no en cada punto
func _mejor(v: int) -> int:
	var r := int(SaveData.get_record("mejor_puntuacion", 0))
	if v > r and not combo.active:
		SaveData.submit_record("mejor_puntuacion", v)
	return maxi(v, r)

func _score_block(s: float) -> void:
	if not show_score or combo == null:
		return
	var x := 112.0 * s                         # a la derecha del botón MENÚ
	var v := _puntos()
	var sv := H.miles(v)
	var fs := int(56 * s)
	var vw := H.mide_recta(sv, fs)
	var mul := "x%.1f" % combo.multiplier
	var ms := int(30 * s * (1.0 + 0.12 * _combo_pop))
	var ancho := maxf(vw + H.mide_recta(mul, int(30 * s)) + 64.0 * s, 250.0 * s)
	H.panel(self, Rect2(Vector2(x - 20 * s, 84 * s), Vector2(ancho, 118 * s)), s)
	H.txt(self, Vector2(x, 108 * s), "PUNTUACIÓN", int(18 * s), H.BLANCO, 0.12, 600, false)
	H.txt_recta(self, Vector2(x - 2 * s, 160 * s), sv, fs, H.BLANCO)          # cifras rectas, sin inclinar
	H.txt_recta(self, Vector2(x + vw + 18 * s, 158 * s), mul, ms, H.ORO)
	var mt := "MEJOR: "
	H.txt(self, Vector2(x, 188 * s), mt, int(17 * s), H.GRIS, 0.08, 600, false)
	H.txt(self, Vector2(x + H.mide(mt, int(17 * s), 0.08, 600, false), 188 * s), H.miles(_mejor(v)), int(17 * s), H.ORO.lerp(H.BLANCO, 0.25), 0.08, 600, false)
	if _combo_a <= 0.01:
		return
	var a := _combo_a
	var y := 214.0 * s
	H.panel(self, Rect2(Vector2(x - 20 * s, y), Vector2(230, 80) * s), s, a)
	H.txt(self, Vector2(x, y + 25 * s), "COMBO", int(18 * s), Color(H.BLANCO, a), 0.12, 600, false)
	H.txt_recta(self, Vector2(x - 1 * s, y + 66 * s), "x%d" % maxi(_combo_n, 1), int(38 * s * (1.0 + 0.10 * _combo_pop)), Color(H.BLANCO, a))
	# lo que le queda al combo antes de cerrarse
	var q := clampf(combo.grace / maxf(ComboSystem.GRACE * combo.grace_mult, 0.01), 0.0, 1.0) if combo.active else 0.0
	draw_rect(Rect2(Vector2(x + 84 * s, y + 60 * s), Vector2(100, 3) * s), Color(H.LINEA, 0.25 * a))
	draw_rect(Rect2(Vector2(x + 84 * s, y + 60 * s), Vector2(100 * q, 3) * s), Color(H.ORO, a))

## Aro del giro, último movimiento con sus puntos y energía
func _right_block(s: float, al: float) -> void:
	var W := size.x
	var rc := Vector2(W - 196.0 * s, 112.0 * s)
	var rr := 62.0 * s
	var bar := Rect2(Vector2(W - 78.0 * s, 26.0 * s), Vector2(34, 208) * s)
	if touch_on:
		# el aro, a la izquierda del minimapa; la energía, bajo MULTI
		rc = Vector2(W - 366.0 * s, 160.0 * s)
		rr = 56.0 * s
		bar = Rect2(Vector2(W - 72.0 * s, 178.0 * s), Vector2(32, 172) * s)
	_energy(bar, s)
	if al > 0.01 and _deg >= 0:
		draw_circle(rc, rr, Color(H.NOCHE, 0.50 * al))
		draw_arc(rc, rr, PI * 0.80, PI * 2.20, 64, Color(H.LINEA, 0.6 * al), maxf(1.4 * s, 1.0), true)
		draw_arc(rc, rr * 0.90, PI * 0.80, PI * 2.20, 64, Color(H.LINEA, 0.25 * al), 1.0, true)
		var f := clampf(_frac, 0.0, 1.0)
		draw_arc(rc, rr, -PI * 0.5, -PI * 0.5 + TAU * maxf(f, 0.01), 56, Color(H.BLANCO.lerp(H.ORO, _tw_flash), al), 7.0 * s, true)
		Neon.athlete(self, _pose, rc + Vector2(0, -rr * 0.40), 19.0 * s, Color(H.BLANCO, al), _rot)
		H.centro(self, rc + Vector2(3 * s, 19 * s), "%d°" % _deg, int(34 * s), Color(H.BLANCO, al))
		H.centro(self, rc + Vector2(0, rr * 0.70), "TIRABUZÓN" if _pose == "twist" or _gira else "MORTAL", int(11.5 * s), Color(H.BLANCO, al), 0.08, 600)
	_ultimo(s, Vector2(rc.x - 92.0 * s, rc.y + rr + 14.0 * s), al)

## El movimiento que se está haciendo y, al cerrarlo, los puntos que ha dado
func _ultimo(s: float, o: Vector2, al: float) -> void:
	var a := maxf(al, clampf(_ult_t / 0.4, 0.0, 1.0))
	if a <= 0.01:
		return
	var vivo := al > 0.3 and _ult_t < 1.2
	var nm := MoveNames.es(_last_name if vivo or _ult == "" else _ult).to_upper()
	var fs := int(17 * s)
	while H.mide(nm, fs, 0.05, 600) > 190.0 * s and fs > 9:
		fs -= 1
	var w := maxf(H.mide(nm, fs, 0.05, 600) + 92.0 * s, 190.0 * s)
	var r := Rect2(o, Vector2(w, 58.0 * s))
	H.panel(self, r, s, a, false, 0.72)
	Neon.athlete(self, _pose, r.position + Vector2(38, 30) * s, 21.0 * s, Color(H.BLANCO, a), _rot if vivo else -0.7)
	var x := r.position.x + 74.0 * s
	if _ult_t > 0.0 and _ult_pts > 0 and not vivo:
		H.txt(self, Vector2(x, r.position.y + 24.0 * s), nm, fs, Color(H.BLANCO, a), 0.05, 600)
		H.txt(self, Vector2(x, r.position.y + 48.0 * s), "+" + H.miles(_ult_pts), int(23 * s), Color(H.ORO, a))
	else:
		H.txt(self, Vector2(x, r.position.y + 36.0 * s), nm, fs, Color(H.BLANCO, a), 0.05, 600)

## Energía (resistencia): cápsula fina con segmentos, amarillos arriba y blancos abajo; en rojo cuando se agota
func _energy(r: Rect2, s: float) -> void:
	var rpg = ui.game.get("rpg") if ui != null and ui.game != null else null
	var f := 1.0
	var tired := false
	if rpg != null:
		f = clampf(float(rpg.stamina) / maxf(float(rpg.max_stamina()), 1.0), 0.0, 1.0)
		tired = bool(rpg.exhausted)
	var c := r.size.x * 0.34
	var p := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c),
		Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])
	draw_colored_polygon(p, Color(H.NOCHE, 0.62))
	H.contorno(self, p, H.LINEA, maxf(1.3 * s, 1.0))
	var n := 13
	var y0 := r.position.y + c * 1.25
	var paso := (r.size.y - c * 2.5) / float(n)
	var lit := int(ceilf(f * float(n)))
	for i in n:                                 # 0 = abajo
		var t := float(i) / float(n - 1)
		var col := H.ORO.lerp(H.BLANCO, smoothstep(0.98, 0.62, t)).lerp(Color(0.74, 0.80, 0.90), smoothstep(0.45, 0.0, t))
		if tired:
			col = H.ROJO
		draw_rect(Rect2(Vector2(r.position.x + r.size.x * 0.22, y0 + paso * float(n - 1 - i) + paso * 0.2), Vector2(r.size.x * 0.56, paso * 0.6)),
			col if i < lit else Color(0.55, 0.65, 0.85, 0.16))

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
		for i in 8:
			var a := float(i) / 8.0 * TAU + 0.2
			var d := Vector2(cos(a), sin(a))
			var r0 := rr * (0.55 + t * 0.5)
			var r1 := r0 + rr * (0.25 + (0.2 if i % 2 == 0 else 0.0)) * (1.0 - t * 0.5)
			draw_line(c + d * r0, c + d * r1, Color(ESTELA, 0.06 * _rev_flash), 5.0, true)
			draw_line(c + d * r0, c + d * r1, Color(ESTELA, 0.2 * _rev_flash), 1.5, true)
	if _land_t < 0.35:
		var p := _land_pos
		if not cam.is_position_behind(p):
			var c3 := cam.unproject_position(p)
			var rr2 := (cam.unproject_position(p + cam.global_transform.basis.x * 0.9) - c3).length()
			var t := _land_t / 0.35
			for i in 10:
				var a := PI + float(i) / 9.0 * PI
				var d := Vector2(cos(a), sin(a) * 0.45)
				draw_line(c3 + d * rr2 * (0.3 + t * 0.5), c3 + d * rr2 * (0.6 + t * 0.9), Color(ESTELA, (1.0 - t) * 0.22), 2.0, true)

## Estelas y destellos del atleta: blanco grisáceo muy transparente, para que se vea al personaje.
const ESTELA := Color(0.86, 0.88, 0.9)

func _draw_trail(cam: Camera3D) -> void:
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
			cols.append(Color(ESTELA, a * a * 0.24))
			glow.append(Color(ESTELA, a * a * 0.06))
		if pts.size() < 3:
			continue
		draw_polyline_colors(pts, glow, 9.0, true)
		draw_polyline_colors(pts, cols, 2.5, true)

static func _thousands(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out
