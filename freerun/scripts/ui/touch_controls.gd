class_name TouchControls
extends Control
## Controles táctiles híbridos (multitáctil). Modo por defecto: DOBLE JOYSTICK.
## - Joystick izquierdo (pulgar izquierdo): movimiento analógico; a fondo = sprint.
## - Joystick derecho (pulgar derecho): rotación del cuerpo. Inclinarlo arranca la acrobacia
##   en esa dirección; cuanto más se inclina hacia el giro, más se agrupa y más rápido gira;
##   soltarlo abre el cuerpo; tirar en contra frena y prepara el aterrizaje. Tocar sin
##   inclinar = GIRO (360 / tirabuzón). Volver a inclinar = otra vuelta o tirabuzón añadido.
## - Botones: SALTO, VAULT (superar obstáculos), AGARRAR (bordes y paredes; SOLTAR colgado)
##   y RODAR. En el suelo, el joystick derecho hace tricking de suelo (rueda, rondada,
##   flic-flac...). El reinicio está en el menú de pausa.
## Otros modos (Ajustes): gestos sobre SALTO y cruceta de trucos.
## - Joystick dinámico a la izquierda (aparece donde apoyas el pulgar; a fondo = sprint).
## - SALTO: pulsa para saltar. Sin levantar el dedo, DESLÍZALO para hacer una acrobacia:
##     ↓ backflip · ↑ frontflip · ←/→ lateral · ↙/↘ cork · ↖/↗ butterfly kick
##   Mantener el dedo = agruparse (gira algo más rápido). Doble = deslizar dos veces igual. Soltar = abrirse y preparar el aterrizaje.
## - Cruceta de acrobacias (8 direcciones con nombre): misma función con botones.
## - Zona derecha: en el suelo mueve la cámara; EN EL AIRE controla el cuerpo
##   (un deslizamiento = acrobacia), así cámara y acrobacias no se confunden.
## - Botón contextual (RODAR / SOLTAR) y reinicio.

class TouchFrame:
	var move := Vector2.ZERO
	var jump_pressed := false
	var jump_held := false
	var action_pressed := false
	var action_held := false
	var flick := Vector2.ZERO
	var tuck := false
	var camera_delta := Vector2.ZERO
	var respawn_pressed := false
	var kick := false
	var rot := Vector2.ZERO
	var vault_pressed := false
	var grab_pressed := false
	var grab_held := false
	var camera_recenter := false
	var rot_flick := Vector2.ZERO
	var twist_held := false               # hay un dedo en el joystick morado GIRO
	var skill := ""
	var double := false
	var cork := false
	var butterfly := false
	var skill_hold := false
	var pattern := {}                      # modo gestos: patrón reconocido en el joystick dorado
	var twist_loops: Array[int] = []       # modo gestos: círculos completados en el joystick morado
	var giro_sector := 99                  # modo gestos: línea recta en el joystick morado
	var giro := {}                         # modo gestos: trazo del joystick morado en el suelo
	var flip_press := 99                   # botón de mortal pulsado (sector)
	var flip_held := false
	var one_foot := false                  # botón 1 PIE (flanco)
	var jump_charge := 0.0                 # SALTO mantenido (impulso)

var grab_label := "AGARRAR"           # SOLTAR cuando está colgado
var context_label := "RODAR"
var air_mode := false                 # lo actualiza el juego: el jugador está en el aire

var _fingers := {}                    # index -> datos del dedo
var _joy_base := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _pending := TouchFrame.new()
var _flash := {}
var _hint_time := 0.0
var _redraw_t := 0.0
var _time := 0.0
var _last_flick := Vector2.ZERO
var _rot_vec := Vector2.ZERO          # joystick derecho (x derecha, y arriba)
var _cam_tap_t := -9.0                # último toque en la zona de cámara (doble toque = recentrar)
var _cam_tap_p := Vector2.ZERO
var cam_used := false
var twist_rate_ui := 0.0             # velocidad de giro aéreo actual (-1..1, la pone el juego) para el indicador
var one_foot_on := false               # 1 PIE activado (lo pone el juego): todos los mortales caen a un pie                 # ya se ha movido la cámara: la indicación se atenúa

const FLICK_TIME := 0.22              # en el suelo: un gesto rápido es acrobacia, lento es cámara
const FLICK_PX := 48.0
const PAD_LABELS := {0: "LATERAL", 1: "ADEL.+GIRO", 2: "ADELANTE", 3: "RUEDA AÉREA", 4: "LATERAL",
	-1: "CORK", -2: "ATRÁS", -3: "CORK"}

func _ready() -> void:
	rebuild_moves()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # botones horneados nítidos al reducirse
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Escala de los controles. El diseño está en unidades de una pantalla de 720 de alto
## (con canvas_items la altura virtual del juego siempre es ~720), así que los tamaños
## son proporcionales a la altura real del móvil: un SALTO de ~2,3 cm en un iPhone.
func _s() -> float:
	var s := Settings.control_scale * clampf(minf(size.y / 720.0, size.x / 1280.0), 0.6, 2.0)
	if stick_enabled():
		s = minf(s, size.x / 1100.0)          # joystick + SALTO + joystick deben caber a lo ancho
	if salto_pages_enabled():
		s = minf(s, size.y / 660.0)           # modo gestos: AGARRAR no puede montarse sobre los trucos de SALTO
	return s

## Joystick izquierdo en reposo (dónde se dibuja; al tocar aparece bajo el pulgar).
func _joy_idle() -> Vector2:
	var s := _s()
	if salto_pages_enabled():
		return _lay("joy", Vector2(_mirror(160.0 * s), size.y - 250.0 * s))
	return Vector2(_mirror(JOY_R * s + 50.0 * s), size.y - JOY_R * s - 70.0 * s)

func _mirror(x: float) -> float:
	return x if not Settings.left_handed else size.x - x

## trick_controls: 0 doble joystick · 1 solo gestos · 2 solo cruceta · 3 gestos + cruceta · 4 botonera
## · 5 gestos con dos joysticks: SALTO (mortales por ángulo) y GIRO (suelo / tirabuzones), sin rueda de botones
func gestures_enabled() -> bool:
	return Settings.trick_controls not in [2, 4, 5]

func pad_enabled() -> bool:
	return Settings.trick_controls in [2, 3]

## Joystick GIRO presente (doble joystick y botonera): los tirabuzones son solo suyos.
func stick_enabled() -> bool:
	return Settings.trick_controls in [0, 4, 5]

## Botonera: SALTO grande abajo a la derecha y un arco de 3/4 de círculo con un botón por
## movimiento (mortales, movimientos de suelo y de parkour).
func ring_enabled() -> bool:
	return Settings.trick_controls in [4, 5]

## Botones de movimientos alrededor de SALTO (solo en la botonera; en el modo gestos no hay).
func ring_moves() -> bool:
	return Settings.trick_controls == 4

## [rótulo, tipo, valor]. Tipos: flip (sector de la acrobacia), cork, kick (patada 360),
## (sin botón PIRU: los tirabuzones se hacen solo con el joystick GIRO)
## butterfly, skill (habilidad de suelo), change (CAMBIAR de página).
## Arco de 270° alrededor de SALTO con 8 botones GRANDES por página y CAMBIAR al final (abajo a la
## derecha). VAULT, AGARRAR y RODAR van aparte, en una fila encima del joystick GIRO.
const RING_FIXED := [["VAULT", "vault", ""], ["AGARRAR", "grab", ""]]
const RING_CHANGE := ["CAMBIAR", "change", ""]
const RING_PAGES := [
	{"name": "MORTALES", "buttons": [
		["ATRÁS", "flip", -2], ["ADELANTE", "flip", 2], ["LATERAL\nIZQ.", "flip", 4], ["LATERAL\nDER.", "flip", 0],
		["CORK", "cork", -2], ["AERIAL", "flip", 3], ["PATADA\n360", "kick", 0]]},
	{"name": "SUELO", "buttons": [
		["RONDADA", "skill", "roundoff"], ["FLIC-FLAC", "skill", "bhs"], ["RUEDA", "skill", "cartwheel"],
		["ATRÁS", "flip", -2], ["CORK", "cork", -2]]},
	{"name": "TRICKING", "buttons": [
		["PATADA\n360", "kick", 0], ["CORK", "cork", -2]]},
]
## Modo gestos (tres joysticks: movimiento azul, tirabuzones morado, mortales dorado).
## Joystick dorado (SALTO): tocar = salto · alrededor, 8 botones (back, front, side, chutada,
## webster, gainer, palm flip, wall flip) · patrones dibujados = parkour sin botón propio (vault,
## thief, turn, reverso, escalada, wall climb, agarre). Cada movimiento se hace de una sola
## manera: los que tienen botón (anillo o barra morada) no se dibujan (GestureRecognizer.BUTTON_OWNED). El botón pequeño junto a SALTO cambia de página:
## en TRICKING las líneas rectas son habilidades de suelo (pino, hook, raiz, touchdown raiz, macaco).
## Joystick morado (GIRO): cada círculo = un tirabuzón (horario derecho, antihorario izquierdo;
## dos o tres seguidos = doble o triple; uno y otro al revés = combinado). En el suelo, una línea
## recta = rondada (↑), flic-flac (↓) o rueda (← →).
const SALTO_PAGES := [
	{"name": "MORTALES", "moves": {}},       # los mortales básicos van en sus botones
]
var salto_page := 0
var view_label := "NORMAL"              # vista de cámara actual (botón CÁMARA)
## Botones pequeños arriba a la derecha (junto a la pausa): [rótulo, acción]
const TOP_BTNS := [["CÁMARA", "camera"], ["REPETIR", "replay"], ["FOCUS", "focus"]]
var focus_label := ""          # lo rellena el HUD RPG (energía / ON)
var context_provider: Callable          # () -> Dictionary: qué permite el entorno (PlayerController.gesture_context)
var _toasts := []                       # nombres de los movimientos reconocidos (encima del joystick)
var _trails := []                       # estelas de los trazos ya soltados (se desvanecen)
var _await_tap := {}                    # línea corta hacia arriba: si llega un toque es salto de precisión
var _jump_hold_until := 0.0             # el salto de un toque se mantiene un instante (altura normal)
const PRECISION_LEN := 0.6              # línea más corta que esto (radios) + toque = precisión
const PRECISION_WAIT := 0.3             # s para el toque del salto de precisión
signal gesture_recognized(info: Dictionary)

## Ocho trucos alrededor del joystick dorado, cada uno en la dirección de una de sus flechas:
## [rótulo, mortal (sector) o truco (id), icono, ángulo (grados, 0 = derecha, 90 = arriba)].
## Tocar el botón = ese truco; trazar una línea recta desde SALTO hacia su flecha = el mismo truco
## con el salto completo. ATRÁS, ADELANTE y LATERAL son además los botones de mortal (agrupar,
## abrir, otra pulsación en el aire = otra vuelta).
## Huecos libres (id ""): el botón sigue en su sitio, sin movimiento, a la espera de uno nuevo.
const FLIP_BTNS := [["BACK\nFLIP", -2, "back", 45.0], ["FRONT\nFLIP", 2, "front", 90.0], ["SIDE\nFLIP", 0, "side", 225.0],
	["CHUTADA", "chutada", "chutada", 0.0], ["PALM\nFLIP", "palm", "palm", -45.0], ["WALL\nFLIP", "wall_flip", "wall_flip", -90.0],
	["GAINER", "gainer", "gainer", 180.0], ["WEBSTER", "webster", "webster", 135.0]]
const FLIP_R := 38.0                  # trucos dorados: más grandes y con más aire entre ellos
## Botones de truco tal como están configurados (Settings.ui_flip): cada hueco conserva su sitio
## (ángulo alrededor de SALTO) y lleva el movimiento elegido por el jugador
var flip_btns: Array = FLIP_BTNS.duplicate(true)
var skill_bar: Array = []
var _bar_auto := true                 # con qué modo de parkour se montó la barra

## Id de movimiento de un botón de truco (front/back/side o el del truco).
static func flip_move_id(b: Array) -> String:
	var v = b[1]
	if v is int:
		return {2: "front", -2: "back", 0: "side"}[v]
	return String(v)

## Id de un movimiento de la barra.
static func bar_move_id(b: Array) -> String:
	return String(b[2]) if String(b[2]) != "" else String(b[1])

## Aplica la configuración del jugador (qué movimiento en cada botón).
func rebuild_moves() -> void:
	flip_btns = []
	for i in FLIP_BTNS.size():
		var slot: Array = FLIP_BTNS[i].duplicate()
		if i < Settings.ui_flip.size():
			var want := String(Settings.ui_flip[i])
			for m in FLIP_BTNS:
				if flip_move_id(m) == want:
					slot = [m[0], m[1], m[2], FLIP_BTNS[i][3]]
		flip_btns.append(slot)
	skill_bar = []
	_bar_auto = Settings.parkour_auto
	var used := {}
	if not Settings.ui_bar.is_empty():
		# Botones elegidos por el jugador en el editor: se respetan tal cual (también los de
		# parkour que con el modo automático salen solos con SALTO), en el hueco que eligió.
		for want in Settings.ui_bar:
			for m in SKILL_BAR:
				if bar_move_id(m) == String(want) and not used.has(String(want)):
					skill_bar.append(m)
					used[String(want)] = true
		for m in SKILL_BAR:
			if not used.has(bar_move_id(m)) and not (Settings.parkour_auto and bar_move_id(m) in PARKOUR_AUTO_IDS):
				skill_bar.append(m)
				used[bar_move_id(m)] = true
		return
	if Settings.parkour_auto:
		for pid in PARKOUR_AUTO_IDS:
			used[pid] = true          # parkour automático: estos movimientos salen solos con SALTO
	for want in Settings.ui_bar:
		for m in SKILL_BAR:
			if bar_move_id(m) == String(want) and not used.has(want):
				skill_bar.append(m)
				used[want] = true
	for m in SKILL_BAR:
		if not used.has(bar_move_id(m)):
			skill_bar.append(m)
	if Settings.parkour_auto:
		# La columna de 3 botones morados sale siempre: con el parkour automático se rellena con
		# PASAVALLAS, KASH y WALL RUN (también salen solos con SALTO, pero así se pueden pedir).
		# Empieza en el hueco 5: si hay pocos botones antes, se rellenan con otros de parkour
		for m in SKILL_BAR:
			if skill_bar.size() >= ALWAYS_COLUMN_AT:
				break
			if not bar_move_id(m) in ALWAYS_COLUMN and not skill_bar.has(m):
				skill_bar.append(m)
		for want in ALWAYS_COLUMN:
			for m in SKILL_BAR:
				if bar_move_id(m) == want:
					skill_bar.append(m)

## Posición elegida por el jugador en el editor (fracción de la pantalla) o la de serie.
func _lay(id: String, def: Vector2) -> Vector2:
	if not salto_pages_enabled():
		return def
	var l = Settings.ui_layout.get(id, null)
	if l == null or size.x < 1.0:
		return def
	return Vector2(float(l[0]) * size.x, float(l[1]) * size.y)
## Nombre que aparece al hacer cada truco de las flechas.
const ARROW_NAMES := {"front": "MORTAL ADELANTE", "back": "MORTAL ATRÁS", "side": "MORTAL LATERAL",
	"full": "TWIST · PIRU (ATRÁS CON GIRO COMPLETO)", "double_back": "DOBLE MORTAL ATRÁS", "cork": "CORK",
	"roundoff": "RONDADA", "chutada": "CHUTADA", "webster": "WEBSTER", "gainer": "GAINER",
	"palm": "PALM FLIP", "wall_flip": "WALL FLIP"}

func flip_button_center(i: int) -> Vector2:
	var a := deg_to_rad(float(FLIP_BTNS[i][3]))
	var v := Vector2(cos(a), -sin(a)) * _jump_radius() * 1.95
	if Settings.left_handed:
		v.x = -v.x
	return _lay("flip_%d" % i, _jump_center() + v)

## Truco de la flecha más cercana a una dirección de pantalla (x derecha, y abajo).
func arrow_index(screen_dir: Vector2) -> int:
	var best := -1
	var bd := INF
	for i in FLIP_BTNS.size():
		var d := flip_button_center(i) - _jump_center()
		var ang := absf(d.angle_to(screen_dir))
		if ang < bd:
			bd = ang
			best = i
	return best

## Id del truco de un botón de las flechas (los de mortal: front / back / side).
static func arrow_id(i: int) -> String:
	var v = FLIP_BTNS[i][1]
	if v is int:
		return {2: "front", -2: "back", 0: "side"}[v]
	return String(v)

## Botón 1 PIE: abajo a la izquierda, en la esquina junto al joystick de movimiento.
func one_foot_center() -> Vector2:
	var s := _s()
	return _lay("unpie", Vector2(_mirror(46.0 * s), size.y - 118.0 * s))

func flip_button_at(p: Vector2) -> int:
	for i in FLIP_BTNS.size():
		if p.distance_to(flip_button_center(i)) < FLIP_R * _s() * 1.12:
			return i
	return -1

func salto_pages_enabled() -> bool:
	return Settings.trick_controls == 5

## Joystick GIRO aparte. Con «GIRO dentro de SALTO» (por defecto) no hay joystick morado: en el
## aire el propio SALTO se convierte en GIRO (arrastrar = tirabuzón, tocar = salto).
func giro_separate() -> bool:
	return not (salto_pages_enabled() and Settings.giro_in_salto)

## SALTO hace ahora de GIRO (en el aire, con la opción activada).
func salto_is_giro() -> bool:
	return air_mode and not giro_separate()

## Botón pequeño para cambiar de página de SALTO (arriba a la izquierda de SALTO).
func salto_swap_center() -> Vector2:
	var v := Vector2(-1.6, -1.8) * RING_JUMP_R * _s()
	if Settings.left_handed:
		v.x = -v.x
	return _jump_center() + v

func salto_swap_radius() -> float:
	return 34.0 * _s()

func salto_turn(d := 1) -> void:
	salto_page = posmod(salto_page + d, SALTO_PAGES.size())
	_flash["salto_page"] = 1.2

var ring_page := 0
var _ring_anim := 0.0                 # giro animado de la rueda al cambiar de página (-1..1 → 0)

func ring_buttons() -> Array:
	if not ring_moves():
		return []
	var out: Array = RING_PAGES[ring_page].buttons.duplicate()
	out.append(RING_CHANGE)
	return out

static func all_ring_labels() -> Array:
	var out := []
	for b in RING_FIXED: out.append(String(b[0]))
	out.append(String(RING_CHANGE[0]))
	for pg in RING_PAGES:
		out.append(String(pg.name))
		for b in pg.buttons: out.append(String(b[0]))
	return out

## Página donde está un botón (para las pruebas y la ayuda).
static func page_of(label: String) -> int:
	for i in RING_PAGES.size():
		for b in RING_PAGES[i].buttons:
			if String(b[0]).replace("\n", " ") == label:
				return i
	return -1

## Gira la rueda a otra página (+1 siguiente, -1 anterior).
func ring_turn(d: int) -> void:
	ring_page = posmod(ring_page + d, RING_PAGES.size())
	_ring_anim = float(d)
	_flash["page"] = 1.2

const RING_JUMP_R := 95.0
const RING_R := 205.0
const RING_BTN_R := 44.0
const RING_A0 := 225.0               # grados (matemáticos, y arriba): abajo a la izquierda
const RING_SPAN := 270.0
const PARK_R := 44.0                 # VAULT, AGARRAR, RODAR en la botonera
const RING_SLOTS := 9                # 8 botones + CAMBIAR

func _ring_center() -> Vector2:
	var s := _s()
	if salto_pages_enabled():
		# Dorado a la derecha, con los 8 trucos a su alrededor y la barra de habilidades debajo
		return Vector2(_mirror(size.x - 217.0 * s), size.y - 250.0 * s)
	return Vector2(_mirror(size.x - 255.0 * s), size.y - 195.0 * s)

func ring_button_center(i: int, animated := false) -> Vector2:
	# CAMBIAR siempre en el último hueco (abajo a la derecha) aunque la página tenga menos
	# botones: los de la página se reparten por el resto del arco.
	var n := ring_buttons().size()
	var frac := 1.0
	if i < n - 1:
		frac = float(i) / float(maxi(n - 2, 1)) * float(RING_SLOTS - 2) / float(RING_SLOTS - 1)
	var a_deg := RING_A0 - RING_SPAN * frac
	if animated and i < n - 1:
		a_deg += _ring_anim * 40.0          # los botones de la página entran girando por el arco
	var ang := deg_to_rad(a_deg)
	var v := Vector2(cos(ang), -sin(ang)) * RING_R * _s()
	if Settings.left_handed:
		v.x = -v.x
	return _ring_center() + v

func ring_button_radius() -> float:
	return RING_BTN_R * _s()

func ring_button_at(p: Vector2) -> int:
	var best := -1
	var bd := ring_button_radius() * 1.06
	for i in ring_buttons().size():
		var d := p.distance_to(ring_button_center(i))
		if d < bd:
			bd = d
			best = i
	return best

## Botonera: VAULT (0), AGARRAR (1) y RODAR (2). Abajo, entre el joystick de movimiento y el
## GIRO (debajo de los pies del atleta, sin taparlo); si no caben ahí, en fila encima del GIRO.
func _park_center(i: int) -> Vector2:
	var s := _s()
	if salto_pages_enabled():
		# Modo gestos: AGARRAR debajo de MULTI, en la columna derecha (VAULT va en la barra de abajo)
		if i == 1:
			return _lay("agarrar", Vector2(_mirror(size.x - 50.0 * s), 196.0 * s))
		return Vector2(-100000.0, -100000.0)
	var rc := _rot_center()
	var r := PARK_R * s * 1.1
	var side := -1.0 if not Settings.left_handed else 1.0
	var joy_edge := (JOY_R * s + 50.0 * s) + JOY_R * s          # borde del joystick en reposo
	var first := absf(rc.x - _mirror(0.0)) - _rot_radius() * 1.08 - 12.0 * s - r
	var last := first - 2.0 * (2.0 * r + 10.0 * s)
	if last - r > joy_edge + 8.0 * s:
		var x := rc.x + side * (_rot_radius() * 1.08 + 12.0 * s + r + float(i) * (2.0 * r + 10.0 * s))
		return Vector2(x, size.y - r - 8.0 * s)
	var y := rc.y - _rot_radius() * 1.08 - 14.0 * s - r
	var dx := (float(i) - 1.0) * 104.0 * s - 40.0 * s
	if Settings.left_handed:
		dx = -dx
	return Vector2(rc.x + dx, y)

# Distribución ergonómica para el pulgar derecho (arco alrededor de la esquina inferior):
#   SALTO grande en la esquina, cruceta de trucos a su izquierda, RODAR encima del salto.
# Las zonas de pulsación no se solapan (se comprueba en las pruebas).
const JUMP_R := 128.0
const PAD_R := 150.0
const ACTION_R := 66.0
const JOY_R := 118.0
# Doble joystick: joystick de rotación en la esquina inferior derecha, SALTO grande a su
# izquierda (abajo, donde el pulgar llega sin estirarse), RODAR encima, AGRUPAR a la izquierda.
const ROT_R := 138.0
const STICK_JUMP_R := 128.0          # rueda SALTO / MORTALES (centro SALTO, 4 zonas de mortal)
const WHEEL_CORE := 0.42              # fracción del radio que ocupa el centro (SALTO)
const WHEEL_LABELS := {2: "ADELANTE", -2: "ATRÁS", 0: "LATERAL", 4: "LATERAL"}
const SMALL_R := 62.0                 # VAULT, AGARRAR, RODAR

func _jump_center() -> Vector2:
	var s := _s()
	if salto_pages_enabled():
		return _lay("salto", _ring_center())
	if ring_enabled():
		return _ring_center()
	if stick_enabled():
		return Vector2(_mirror(size.x - 300.0 * s), maxf(size.y - 430.0 * s, _jump_radius() * 1.03 + 8.0))
	return Vector2(_mirror(size.x - 158.0 * s), size.y - 158.0 * s)

func _jump_radius() -> float:
	if salto_pages_enabled():
		return 72.0 * _s()
	if ring_enabled():
		return RING_JUMP_R * _s()
	return (STICK_JUMP_R if stick_enabled() else JUMP_R) * _s()

func _rot_center() -> Vector2:
	var s := _s()
	if salto_pages_enabled():
		# Modo gestos: el morado pegado al dorado, a su izquierda y algo más arriba
		# Modo gestos: el morado junto al joystick de movimiento, a su derecha
		# Junto a SALTO, a la izquierda de la columna de botones morados
		var dx := -352.0 if not Settings.left_handed else 352.0
		return _lay("giro", _ring_center() + Vector2(dx, 0.0) * s)
	if ring_enabled():
		# Justo a la izquierda del arco de botones (sin invadir el joystick de movimiento)
		var off := (RING_R + RING_BTN_R * 1.06 + 112.0 * 1.08 + 14.0) * s
		var cx := _ring_center().x + (off if Settings.left_handed else -off)
		# Modo gestos: el joystick de tirabuzones algo más arriba que el de mortales
		return Vector2(cx, size.y - (215.0 if salto_pages_enabled() else 150.0) * s)
	return Vector2(_mirror(size.x - 520.0 * s), size.y - 195.0 * s)

func _rot_radius() -> float:
	if salto_pages_enabled():
		return GIRO_R * _s()
	return (112.0 if ring_enabled() else ROT_R) * _s()

## Modo gestos: joystick morado compacto (solo tirabuzones).
const GIRO_R := 66.0

## Recorrido del joystick derecho hasta la inclinación máxima (configurable con la sensibilidad).
func _rot_travel() -> float:
	return ROT_R * 0.62 * _s() / maxf(Settings.gesture_sensitivity, 0.2)

## Columna derecha (doble joystick): VAULT arriba, AGARRAR en medio, RODAR abajo.
## Se compacta con tamaños grandes para no invadir el botón de pausa ni salir de pantalla.
func _column_y(i: int) -> float:
	var s := _s()
	var hit := _small_radius() * 1.15
	var bottom := size.y - maxf(100.0 * s, hit + 8.0)
	var top_min := 80.0 + hit
	var step := minf(230.0 * s, (bottom - top_min) / 2.0)
	return bottom - step * (2 - i)

func _column_x() -> float:
	return _mirror(size.x - 82.0 * _s())

func _small_radius() -> float:
	return (PARK_R if ring_enabled() else SMALL_R) * _s()

func _vault_center() -> Vector2:
	if ring_enabled():
		return _park_center(0)
	return Vector2(_column_x(), _column_y(0))

func _grab_center() -> Vector2:
	if ring_enabled():
		return _park_center(1)
	return Vector2(_column_x(), _column_y(1))

## Pantallas menos panorámicas que un móvil actual (16:9, tablets): la cruceta sube encima
## del SALTO para no tapar al personaje, y RODAR pasa a su izquierda.
func _narrow() -> bool:
	return size.x / maxf(size.y, 1.0) < 1.9

func _action_center() -> Vector2:
	var s := _s()
	if ring_enabled():
		return _park_center(2)
	if stick_enabled():
		return Vector2(_column_x(), _column_y(2))
	if _narrow():
		return Vector2(_mirror(size.x - 392.0 * s), size.y - 130.0 * s)
	# Encima del SALTO, ligeramente hacia dentro (a 234 unidades de su centro)
	return Vector2(_mirror(size.x - 216.0 * s), size.y - 385.0 * s)

func _action_radius() -> float:
	if ring_enabled():
		return PARK_R * _s()
	return (SMALL_R if stick_enabled() else ACTION_R) * _s()

func _pad_center() -> Vector2:
	var s := _s()
	if _narrow():
		var hr := _pad_radius() * 1.08
		var jc := _jump_center()
		return Vector2(_mirror(size.x - maxf(215.0 * s, hr + 8.0)), jc.y - _jump_radius() * 1.12 - 6.0 - hr)
	return Vector2(_mirror(size.x - 510.0 * s), size.y - 205.0 * s)

func _pad_radius() -> float:
	if _narrow():
		var free := _jump_center().y - _jump_radius() * 1.12 - 14.0
		return minf(PAD_R * _s(), free * 0.5 / 1.08)
	return PAD_R * _s()

## Radios de pulsación (algo mayores que el dibujo para acertar con el pulgar sin mirar).
func hit_radii() -> Dictionary:
	if ring_enabled():
		var hr := {"jump": _jump_radius() * 1.04, "rot": _rot_radius() * 1.08,
			"vault": PARK_R * _s() * 1.1, "grab": PARK_R * _s() * 1.1}
		for i in ring_buttons().size():
			hr["ring_%d" % i] = ring_button_radius() * 1.06
		if salto_pages_enabled():
			for i in FLIP_BTNS.size():
				hr["flip_%d" % i] = FLIP_R * _s() * 1.12
			hr["onefoot"] = FLIP_R * _s() * 1.05
		return hr
	var small := 1.15 if stick_enabled() else 1.2
	return {"jump": _jump_radius() * (1.03 if stick_enabled() else 1.12), "action": _action_radius() * small, "pad": _pad_radius() * 1.08,
		"rot": _rot_radius() * 1.08, "vault": _small_radius() * 1.15, "grab": _small_radius() * 1.15}

## Zonas táctiles activas en el modo actual (las pruebas comprueban que no se solapan).
func zones() -> Dictionary:
	if ring_enabled():
		# Sin botón RODAR: al caer desde una altura alta rueda solo
		var zr := {"jump": _jump_center(), "rot": _rot_center(), "vault": _vault_center(), "grab": _grab_center()}
		if salto_pages_enabled():
			zr.erase("vault")
			for i in FLIP_BTNS.size():
				zr["flip_%d" % i] = flip_button_center(i)
			zr["onefoot"] = one_foot_center()
		for i in ring_buttons().size():
			zr["ring_%d" % i] = ring_button_center(i)
		return zr
	var z := {"jump": _jump_center(), "action": _action_center()}
	if pad_enabled():
		z["pad"] = _pad_center()
	if stick_enabled():
		z["rot"] = _rot_center()
		z["vault"] = _vault_center()
		z["grab"] = _grab_center()
	return z

## Joystick izquierdo: mitad izquierda salvo la franja superior (que mueve la cámara).
## Joystick de movimiento: zona muerta en el centro (un roce no mueve) y el resto reescalado de
## 0 a 1, para que poco recorrido = paso lento y preciso.
const JOY_DEAD := 0.1
static func joy_shape(v: Vector2) -> Vector2:
	var l := v.length()
	if l <= JOY_DEAD:
		return Vector2.ZERO
	# Curva de respuesta: cerca del centro más fino (pasos precisos), a fondo respuesta completa
	return v / l * pow(minf((l - JOY_DEAD) / (1.0 - JOY_DEAD), 1.0), 1.3)

func _has_role(r: String) -> bool:
	for f in _fingers.values():
		if f.get("role", "") == r:
			return true
	return false

func _is_move_side(p: Vector2) -> bool:
	if p.y < size.y * 0.3 and stick_enabled():
		return false
	return p.x < size.x * 0.42 if not Settings.left_handed else p.x > size.x * 0.58

## Zona libre (arriba, entre el centro y SALTO) donde se indica que arrastrar mueve la cámara.
func camera_hint_pos() -> Vector2:
	return Vector2(_mirror(size.x * 0.62), size.y * 0.3)

func collect() -> TouchFrame:
	var f := _pending
	f.move = _joy_vec
	f.twist_held = _has_role("twist") or _has_role("rot")
	f.jump_held = false
	f.action_held = false
	f.grab_held = false
	f.tuck = false
	for fd in _fingers.values():
		match fd.role:
			"jump":
				if salto_pages_enabled() and not fd.get("committed", false):
					pass                      # aún dibujando el patrón: no cuenta como salto mantenido
				elif fd.get("grab_hold", false):
					f.grab_held = true       # agarre de borde: el dedo mantenido sigue agarrado
				elif fd.get("skill_hold", false):
					f.skill_hold = true      # PINO dibujado desde SALTO: sigue en el pino mientras mantienes
				else:
					f.jump_held = true
					f.tuck = f.tuck or fd.flicked
			"flipw":
				f.jump_held = true
				f.tuck = true
			"ringflip":
				f.tuck = true            # mantener el botón del mortal = agrupado
			"ringskill":
				f.skill_hold = true      # mantener PINO = sigue en el pino
			"action":
				f.action_held = true
			"pad":
				f.tuck = true
			"grab":
				f.grab_held = true
			"flipbtn":
				f.flip_held = true
			"twist":
				if fd.get("skill_hold", false):
					f.skill_hold = true      # PINO: sigue en el pino mientras mantienes el dedo
			"gesture":
				f.tuck = f.tuck or fd.flicked
	if _time < _jump_hold_until:
		f.jump_held = true
	f.rot = _rot_vec
	_pending = TouchFrame.new()
	return f

## Con el mapa (u otra pantalla encima) abierto los toques son suyos: aquí no se capturan.
func _modal_open() -> bool:
	var ui := get_parent()
	if ui == null:
		return false
	# Mapa, pantalla de fin (NIVEL SUPERADO / PARTIDA TERMINADA) y resultados: sus botones
	# (MENÚ PRINCIPAL, CONTINUAR...) tienen que recibir el toque; antes se lo quedaban los controles
	for k in ["map_screen", "result_panel", "perf_panel"]:
		var ms = ui.get(k)
		if ms is Control and (ms as Control).visible:
			return true
	return false

## Suelta todos los dedos. Si un dedo se queda «apoyado» porque su evento de soltar se perdió
## (menú o pantalla encima, controles ocultos, la app pasa a segundo plano), el joystick creía
## estar ya en uso y todos los toques siguientes movían la cámara.
func release_fingers() -> void:
	if _fingers.is_empty() and _joy_vec == Vector2.ZERO and _rot_vec == Vector2.ZERO:
		return
	_fingers.clear()
	_joy_vec = Vector2.ZERO
	_rot_vec = Vector2.ZERO
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_fingers()

func _input(event: InputEvent) -> void:
	if not visible or _modal_open():
		if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
			_fingers.erase((event as InputEventScreenTouch).index)
		if _modal_open():
			release_fingers()
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_on_drag(event)
		get_viewport().set_input_as_handled()

## 8 direcciones con las principales (↑ ↓ ← →) más anchas: 60° cada una, diagonales 30°.
## Así es difícil sacar un cork o un butterfly sin querer al buscar back/front/lateral.
const CARDINAL_HALF := 30.0
const REPEAT_GAP := 0.12             # s entre dos deslizamientos iguales para contar como doble

static func sector_of(v: Vector2) -> int:
	var ang := rad_to_deg(atan2(v.y, v.x))
	var card := roundf(ang / 90.0) * 90.0
	var sec: int
	if absf(ang - card) <= CARDINAL_HALF:
		sec = int(card / 45.0)
	else:
		sec = int(floorf(ang / 90.0) * 2.0) + 1
	return 4 if sec == -4 else sec

## Rueda de mortales: 4 zonas de 90° (↑ adelante, ↓ atrás, ← → lateral).
static func wheel_sector(v: Vector2) -> int:
	var card := int(roundf(rad_to_deg(atan2(v.y, v.x)) / 90.0)) * 2
	return 4 if card == -4 else card

static func sector_dir(sec: int) -> Vector2:
	var a := deg_to_rad(sec * 45.0)
	return Vector2(cos(a), sin(a))

func _emit_flick(v: Vector2) -> void:
	# Se cuantiza a 8 direcciones para que el gesto sea fiable.
	var sec := sector_of(v)
	_pending.flick = sector_dir(sec)
	_last_flick = _pending.flick
	_flash["flick"] = 0.35
	_flash["sector"] = sec

func _flick_px() -> float:
	return FLICK_PX * _s() / maxf(Settings.gesture_sensitivity, 0.2)

func _on_touch(e: InputEventScreenTouch) -> void:
	if edit_mode:
		_edit_touch(e)
		return
	var p := e.position
	if e.pressed:
		# Un toque nuevo con el mismo índice: el anterior terminó aunque no llegara su evento
		if _fingers.has(e.index):
			if String(_fingers[e.index].get("role", "")) == "move":
				_joy_vec = Vector2.ZERO
			_fingers.erase(e.index)
		var role := ""
		var info := {"start": p, "pos": p, "time": _time, "flicked": false, "anchor": p, "sector": 99}
		var hr := hit_radii()
		var rb := ring_button_at(p) if ring_enabled() else -1
		var qb := quick_at(p)
		var tb := top_button_at(p)
		var mb := menu_button_at(p)
		var sb := skill_bar_at(p)
		if mb == MENU_TOGGLE:
			role = "quick"
			menu_open = not menu_open
		elif mb >= 0:
			role = "quick"
			_flash["menu_i"] = mb
			_flash["menu_t"] = 0.25
			menu_open = false
			quick_action.emit(String(MENU_BTNS[mb][2]))
		elif not sb.is_empty():
			role = "skillbar"
			if sb.has("arrow"):
				skill_page = posmod(skill_page + int(sb.arrow), skill_pages())
				_flash["skill_arrow"] = int(sb.arrow)
				_flash["skill_arrow_t"] = 0.25
			else:
				info.sector = int(sb.chip)
				_skill_bar_press(int(sb.chip))
		elif tb >= 0:
			role = "quick"
			_flash["top_i"] = 0.25
			quick_action.emit("multi" if tb >= TOP_BTNS.size() else String(TOP_BTNS[tb][1]))
		elif qb >= 0:
			role = "quick"
			_flash["quick"] = qb
			_flash["quick_t"] = 0.25
			quick_action.emit(String(quick_items()[qb][2]))
		elif rb >= 0:
			# Botonera: cada botón es un movimiento
			var bt: Array = ring_buttons()[rb]
			info.sector = rb
			_flash["ring"] = 0.3
			_flash["ring_i"] = rb
			match String(bt[1]):
				"flip", "flip2", "cork", "piru", "butterfly":
					role = "ringflip"
					if not air_mode:
						_pending.jump_pressed = true
					_emit_flick(sector_dir(int(bt[2])))
					_pending.double = bt[1] == "flip2"
					_pending.cork = bt[1] == "cork"
					_pending.kick = bt[1] == "piru"          # mortal atrás + tirabuzón de 360
					_pending.butterfly = bt[1] == "butterfly"
				"kick":
					role = "ringflip"
					if not air_mode:
						_pending.jump_pressed = true
					_pending.kick = true
				"change":
					role = "ringchange"
					info["turned"] = false
				"skill":
					role = "ringskill"
					_pending.skill = String(bt[2])
				"vault":
					role = "vault"
					_pending.vault_pressed = true
				"grab":
					role = "grab"
					_pending.grab_pressed = true
				"action":
					role = "action"
					_pending.action_pressed = true
		elif p.distance_to(_jump_center()) < hr.jump and stick_enabled() and not ring_enabled() \
				and p.distance_to(_jump_center()) > _jump_radius() * WHEEL_CORE:
			# Rueda: zona de mortal = salta y hace ese mortal (en el aire: lo empieza o suma otra
			# vuelta). Mantener el dedo = agruparse; soltar = abrirse.
			role = "flipw"
			var v := p - _jump_center()
			var sec := wheel_sector(Vector2(v.x, -v.y))
			info.sector = sec
			if not air_mode:
				_pending.jump_pressed = true
			_emit_flick(sector_dir(sec))
			_flash["wheel"] = 0.3
			_flash["wheel_sec"] = sec
		elif salto_pages_enabled() and SALTO_PAGES.size() > 1 and p.distance_to(salto_swap_center()) < salto_swap_radius() * 1.15:
			role = "salto_swap"
			salto_turn(1)
		elif salto_pages_enabled() and p.distance_to(one_foot_center()) < FLIP_R * _s() * 1.05:
			role = "onefoot"
			_pending.one_foot = true
			_flash["onefoot"] = 0.3
			_toast("1 PIE DESACTIVADO" if one_foot_on else "1 PIE ACTIVADO: mortales a un pie", Neon.CYAN, "gold")
			one_foot_on = not one_foot_on            # se ve al momento (el juego lo confirma cada fotograma)
		elif salto_pages_enabled() and flip_button_at(p) >= 0 and not (flip_btns[flip_button_at(p)][1] is int):
			# Truco de un botón del anillo (chutada, webster, gainer, palm flip, wall flip): un toque = ese truco
			role = "trickbtn"
			info.sector = flip_button_at(p)
			_arrow_trick(flip_button_at(p))
		elif salto_pages_enabled() and flip_button_at(p) >= 0:
			# Botón de mortal (estilo Madness): carga · agrupa · abre
			role = "flipbtn"
			var fb: Array = flip_btns[flip_button_at(p)]
			var fsec: int = fb[1]
			if fsec == 0 and _joy_vec.x < -0.3:
				fsec = 4                          # lateral hacia la izquierda si empujas a la izquierda
			_pending.flip_press = fsec
			info.sector = flip_button_at(p)
			_flash["flipbtn"] = 0.25
			_flash["flipbtn_i"] = flip_button_at(p)
		elif training and _train_button_at(p) >= 0:
			role = "train_btn"
			_train_button(_train_button_at(p))
		elif p.distance_to(_jump_center()) < hr.jump:
			role = "jump"
			if salto_pages_enabled():
				# Modo gestos: SALTO es solo saltar (sin gestos dibujados); sale al soltar y
				# mantenerlo pulsado carga el impulso
				pass
			else:
				_pending.jump_pressed = true
				info["jumped"] = true
			_flash["jump"] = 0.15
		elif hr.has("action") and p.distance_to(_action_center()) < hr.action:
			role = "action"
			_pending.action_pressed = true
			_flash["action"] = 0.15
		elif stick_enabled() and p.distance_to(_vault_center()) < hr.vault:
			role = "vault"
			_pending.vault_pressed = true
			_flash["vault"] = 0.15
		elif stick_enabled() and p.distance_to(_grab_center()) < hr.grab:
			role = "grab"
			_pending.grab_pressed = true
			_flash["grab"] = 0.15
		elif salto_pages_enabled() and giro_separate() and p.distance_to(_rot_center()) < hr.rot:
			# Joystick morado: se dibujan círculos (cada vuelta = un tirabuzón) o una línea recta
			role = "twist"
			var lc := GestureRecognizer.LoopCounter.new(_rot_radius())
			lc.feed(p)
			info["lc"] = lc
			info["path"] = [p]
			if air_mode:
				info["air_origin"] = p            # en el aire: joystick con el centro donde apoyas el dedo
		elif stick_enabled() and p.distance_to(_rot_center()) < hr.rot:
			# Joystick flotante: el origen es donde se apoya el pulgar (sin giro accidental al tocar)
			role = "rot"
			info["origin"] = p
			info["armed"] = true
			info["max"] = 0.0
			info["cand"] = 99
			info["cand_t"] = 0.0
			_rot_vec = Vector2.ZERO
		elif pad_enabled() and p.distance_to(_pad_center()) < hr.pad:
			role = "pad"
			var v := p - _pad_center()
			if v.length() < _pad_radius() * 0.3:
				# Centro = GIRO: patada giratoria 360/540/720, o tirabuzón completo durante un mortal
				_pending.kick = true
				_flash["kick"] = 0.35
			else:
				var sec := sector_of(Vector2(v.x, -v.y))
				info.sector = sec
				_emit_flick(sector_dir(sec))
		elif _is_move_side(p) and (not _has_role("move") or p.distance_to(_joy_idle()) < JOY_R * _s() * 1.3):
			# Encima del joystick siempre manda el dedo nuevo (un dedo «fantasma» no lo bloquea)
			for k in _fingers.keys():
				if String(_fingers[k].get("role", "")) == "move":
					_fingers.erase(k)
			role = "move"
			_joy_base = p
			_joy_vec = Vector2.ZERO
		else:
			role = "camera" if stick_enabled() else "gesture"
			_hint_time = 99.0
			if role == "camera":
				# Doble toque rápido en el mismo sitio = cámara detrás del atleta
				if _time - _cam_tap_t < 0.32 and p.distance_to(_cam_tap_p) < 70.0 * _s():
					_pending.camera_recenter = true
					_flash["recenter"] = 0.6
					_cam_tap_t = -9.0
				else:
					_cam_tap_t = _time
					_cam_tap_p = p
		info["role"] = role
		_fingers[e.index] = info
	else:
		var f: Dictionary = _fingers.get(e.index, {})
		if f.is_empty():
			return
		if f.role == "move":
			_joy_vec = Vector2.ZERO
		elif f.role == "ringchange":
			if not f.get("turned", false):
				ring_turn(1)                      # tocar CAMBIAR = siguiente página
		elif f.role == "jump" and salto_pages_enabled() and f.get("dive_hold", false):
			_salto_execute(f.dive_res, f)         # mantenido y soltado: sale el DIVE (no un salto)
		elif f.role == "jump" and salto_pages_enabled():
			# Sin gestos: tocar (o arrastrar) SALTO es siempre un salto
			_salto_execute({"id": "tap", "kind": "tap", "ok": true}, f)
		elif f.role == "twist":
			_rot_vec = Vector2.ZERO
			if not f.get("committed", false):
				_twist_release(f, p)
		elif f.role == "jump" and not f.get("jumped", false) and not f.flicked:
			_pending.jump_pressed = true         # tocar SALTO sin dibujar = salto
		elif f.role == "rot":
			_rot_vec = Vector2.ZERO
			if f.max < 0.3 and _time - f.time < 0.3:
				_pending.kick = true             # toque sin inclinar = GIRO
				_flash["kick"] = 0.35
		elif f.role == "gesture" and not f.flicked and gestures_enabled():
			# Gesto corto soltado antes del umbral de tiempo: también cuenta
			var disp: Vector2 = p - f.start
			if disp.length() > _flick_px() * 0.65 and (_time - f.time < FLICK_TIME or air_mode):
				_emit_flick(Vector2(disp.x, -disp.y))
		_fingers.erase(e.index)
	queue_redraw()

func _on_drag(e: InputEventScreenDrag) -> void:
	if edit_mode:
		_edit_drag(e)
		return
	var f: Dictionary = _fingers.get(e.index, {})
	if f.is_empty():
		return
	# Desplazamiento de ESTE dedo desde su último evento. No se usa e.relative: en el navegador
	# del móvil, con dos dedos (mover + cámara), a veces viene calculado respecto al otro dedo y
	# la cámara pegaba saltos. Un salto imposible entre dos eventos se descarta.
	var last: Vector2 = f.get("pos", e.position)
	var cam_d: Vector2 = e.position - last
	if cam_d.length() > 120.0 * _s():
		cam_d = Vector2.ZERO
	f.pos = e.position
	match f.role:
		"ringchange":
			# Deslizar sobre CAMBIAR: arriba = siguiente página, abajo = anterior
			var dy: float = e.position.y - (f.start as Vector2).y
			if not f.get("turned", false) and absf(dy) > 34.0 * _s():
				ring_turn(1 if dy < 0.0 else -1)
				f["turned"] = true
		"move":
			var r := JOY_R * 0.8 * _s()
			var d: Vector2 = e.position - _joy_base
			if d.length() > r * 1.25:
				_joy_base = e.position - d.normalized() * r * 1.25
				d = e.position - _joy_base
			_joy_vec = joy_shape(Vector2(d.x, -d.y) / r)
		"jump":
			if salto_pages_enabled():
				# GIRO dentro de SALTO: en el aire, al deslizar el pulgar desde SALTO se convierte en
				# el joystick de tirabuzón (centro donde se apoyó el dedo); un toque sigue siendo salto
				if salto_is_giro() and e.position.distance_to(f.start) > 16.0 * _s():
					f.role = "twist"
					f["air_origin"] = f.start
					var lc2 := GestureRecognizer.LoopCounter.new(_jump_radius())
					lc2.feed(f.start)
					f["lc"] = lc2
					f["path"] = [f.start, e.position]
					f["from_salto"] = true
					var dv0: Vector2 = e.position - (f.start as Vector2)
					_rot_vec = (Vector2(dv0.x, 0.0) / _rot_travel()).limit_length(1.0)
					f["air_used"] = true
			elif gestures_enabled():
				_swipe(f, e.position)
			elif ring_enabled():
				_jump_swipe(f, e.position)
		"twist":
			(f.path as Array).append(e.position)
			(f.lc as GestureRecognizer.LoopCounter).feed(e.position)
			if air_mode:
				# En el aire el morado es un joystick: izquierda = gira a la izquierda, derecha = a la
				# derecha (tirabuzón de cualquier mortal; al soltar termina en el cuarto de vuelta)
				if not f.has("air_origin"):
					f["air_origin"] = e.position
				var dv: Vector2 = e.position - (f.air_origin as Vector2)
				_rot_vec = (Vector2(dv.x, -dv.y) / _rot_travel()).limit_length(1.0)
				if absf(dv.y) > 1.2 * absf(dv.x):
					_rot_vec = Vector2.ZERO           # trazo vertical (rondada / flic-flac): no gira
				f["air_used"] = true
		"pad":
			pass   # la cruceta solo cuenta el toque: arrastrar el dedo no lanza trucos extra
		"rot":
			_rot_drag(f, e.position)
		"gesture":
			if not gestures_enabled():
				_pending.camera_delta += cam_d * 0.006 * Settings.camera_sensitivity
				return
			var disp: Vector2 = e.position - f.anchor
			if not f.flicked:
				var fast: bool = _time - f.time < FLICK_TIME
				if disp.length() > _flick_px() and (fast or air_mode):
					_swipe(f, e.position)
				elif not fast and not air_mode:
					f.role = "camera"
					_pending.camera_delta += cam_d * 0.006 * Settings.camera_sensitivity
			else:
				_swipe(f, e.position)
		"camera":
			_pending.camera_delta += cam_d * 0.006 * Settings.camera_sensitivity
			if e.position.distance_to(f.start) > 20.0:
				cam_used = true
	queue_redraw()

## Joystick derecho: vector analógico + eventos de truco al inclinarlo (umbral 0,55) o al
## cambiar de dirección manteniéndolo inclinado (tras 70 ms en la nueva dirección).
func _rot_drag(f: Dictionary, pos: Vector2) -> void:
	var d: Vector2 = pos - f.origin
	var trav := _rot_travel()
	if d.length() > trav * 1.35:
		f.origin = pos - d.normalized() * trav * 1.35   # el origen sigue al pulgar si se pasa
		d = pos - f.origin
	var v := Vector2(d.x, -d.y) / trav
	_rot_vec = v.limit_length(1.0)
	f.max = maxf(f.max, _rot_vec.length())
	var m := _rot_vec.length()
	if m < 0.3:
		f.armed = true
		f.cand = 99
		return
	if m < 0.55:
		return
	var sec := sector_of(_rot_vec)
	# Doble joystick: el joystick derecho es el GIRO (analógico); su inclinación brusca solo
	# cuenta para los movimientos de suelo, nunca lanza un mortal.
	if f.armed:
		f.armed = false
		f.sector = sec
		f.cand = 99
		_pending.rot_flick = sector_dir(sec)
	elif sec != f.sector:
		if f.cand != sec:
			f.cand = sec
			f.cand_t = _time
		elif _time - f.cand_t > 0.07:
			f.sector = sec
			f.cand = 99
			_pending.rot_flick = sector_dir(sec)

## Botonera: SALTO es también un joystick de mortales básicos. Deslizar el dedo desde SALTO:
## adelante (arriba) = mortal adelante · a un lado = mortal lateral · atrás (abajo) = mortal atrás.
## Un solo mortal por toque; mantener el dedo después = agruparse y seguir girando.
func _jump_swipe(f: Dictionary, pos: Vector2) -> void:
	if f.flicked:
		return
	var disp: Vector2 = pos - f.anchor
	if disp.length() > _flick_px() * 0.8:
		var sec := sector_of(Vector2(disp.x, -disp.y))
		f.sector = sec
		f.flicked = true
		if salto_pages_enabled() and salto_page != 0:
			var mv: Array = SALTO_PAGES[salto_page].moves.get(sec, [])
			if mv.is_empty():
				return
			if air_mode:
				return                  # las habilidades de suelo no salen en el aire
			_pending.skill = String(mv[2])
			f["skill_hold"] = String(mv[2]).begins_with("handstand")
			_flash["jump_sec"] = sec
			_flash["jump_swipe"] = 0.35
			return
		_emit_flick(sector_dir(sec))
		_flash["jump_sec"] = sec
		_flash["jump_swipe"] = 0.35

## Deslizamiento con el dedo apoyado: primer gesto = acrobacia; gestos siguientes = añadidos.
func _swipe(f: Dictionary, pos: Vector2) -> void:
	var disp: Vector2 = pos - f.anchor
	var thr := _flick_px() * (1.0 if not f.flicked else 1.15)
	if disp.length() > thr:
		var v := Vector2(disp.x, -disp.y)
		# Misma dirección otra vez (tras una pausa breve) = otra vuelta: doble mortal
		if not f.flicked or sector_of(v) != f.sector or _time - f.get("emit_t", 0.0) > REPEAT_GAP:
			_emit_flick(v)
			f.sector = sector_of(v)
			f["emit_t"] = _time
		f.flicked = true
		f.anchor = pos

# ---------------------------------------------------------------- modo gestos

func _salto_opts() -> Dictionary:
	var ctx := {}
	if context_provider.is_valid():
		ctx = context_provider.call()
	return {"ctx": ctx, "dirs8": salto_page != 0, "training": training, "prefer_templates": Settings.trick_controls == 5,
		"arrows": salto_page == 0 and Settings.trick_controls == 5}

const PREQUEUE_IDS := ["vault", "kong", "double_kong", "kong_up", "kash", "thief", "turn", "speed", "reverse"]
## Ejecuta lo reconocido en el joystick dorado (al soltar, o antes si el dedo se para tras una línea).
func _salto_execute(res: Dictionary, f: Dictionary) -> void:
	var id := String(res.get("id", ""))
	var kind := String(res.get("kind", ""))
	if kind == "tap":
		_pending.jump_pressed = true
		_pending.jump_charge = clampf(_time - float(f.get("time", _time)), 0.0, 0.3)   # mantener = impulso
		_jump_hold_until = _time + 0.22
		_flash["jump"] = 0.15
		return
	if kind == "simple":
		var sec := int(res.sector)
		if salto_page != 0:
			var mv: Array = SALTO_PAGES[salto_page].moves.get(sec, [])
			if mv.is_empty():
				_toast("Sin movimiento en esa dirección", Color(1, 0.45, 0.4), "gold")
				return
			if air_mode:
				_toast("%s: solo en el suelo" % mv[0], Color(1, 0.45, 0.4), "gold")
				return
			_pending.skill = String(mv[2])
			f["skill_hold"] = String(mv[2]).begins_with("handstand")
			_flash["jump_sec"] = sec
			_flash["jump_swipe"] = 0.35
			_recognized({"id": String(mv[2]), "name": String(mv[0]), "kind": "skill"}, "gold")
			return
		if Settings.trick_controls == 5:
			# Modo gestos: cada movimiento se hace de una sola manera; los de las flechas
			# (y el salto de precisión) están en sus botones, así que la línea no hace nada
			var dv5 := sector_dir(sec)
			var ai5 := arrow_index(Vector2(dv5.x, -dv5.y))
			if ai5 >= 0 and String(flip_btns[ai5][0]) != "":
				_toast("%s: usa su botón" % String(flip_btns[ai5][0]).replace("\n", " "), Color(1, 0.75, 0.4), "gold")
			return
		if id == "front" and float(res.get("len", 1.0)) < PRECISION_LEN and not air_mode and not f.get("committed", false):
			_await_tap = {"t": _time, "res": res}     # ¿toque enseguida? = salto de precisión
			return
		# Línea recta hacia una flecha = el truco de esa flecha (con el salto completo). Los mortales
		# básicos (front, back, side) no van en las flechas: solo en sus botones.
		var dv := sector_dir(sec)
		var ai := arrow_index(Vector2(dv.x, -dv.y))
		if ai >= 0 and flip_btns[ai][1] is int:
			_toast("%s: usa su botón" % String(flip_btns[ai][0]).replace("\n", " "), Color(1, 0.75, 0.4), "gold")
			return
		_arrow_trick(ai)
		return
	if kind in ["pattern", "parkour"]:
		if not res.get("ok", false) and not training and id in PREQUEUE_IDS:
			# Vault dibujado un poco antes de llegar (aún no se ve el obstáculo): queda en espera
			# ~1 s y sale en cuanto llegas
			var pend := res.duplicate()
			pend.ok = true
			_pending.pattern = pend
			_toast("%s…" % res.get("name", id), Color(Neon.GOLD, 0.75), "gold")
			_train_check(res)
			return
		if not res.get("ok", false):
			_toast("%s: %s" % [res.get("name", id), res.get("reason", "")], Color(1, 0.45, 0.4), "gold")
			_train_check(res)
			return
		_pending.pattern = res
		_flash["gold_ok"] = 0.4
		_recognized(res, "gold")
		return
	_toast(String(res.get("reason", "")) if res.get("reason", "") != "" else "?", Color(1, 0.45, 0.4), "gold")

## Truco de una flecha de SALTO (botón tocado o línea recta hacia ella). Un solo movimiento: en
## el suelo salta y lo hace; en el aire lo empieza (o, en un mortal, suma lo que pida).
func _arrow_trick(i: int) -> void:
	if i < 0:
		return
	var id := flip_move_id(flip_btns[i])
	if id == "":
		_toast("Hueco libre: aquí irá un movimiento nuevo", Color(1, 0.75, 0.4), "gold")
		return
	_flash["flipbtn"] = 0.3
	_flash["flipbtn_i"] = i
	_flash["jump_sec"] = sector_of(Vector2(cos(deg_to_rad(float(FLIP_BTNS[i][3]))), sin(deg_to_rad(float(FLIP_BTNS[i][3])))))
	_flash["jump_swipe"] = 0.35
	if id == "roundoff":
		if air_mode:
			_toast("RONDADA: solo en el suelo", Color(1, 0.45, 0.4), "gold")
			return
		_pending.skill = "roundoff"
	else:
		var side := -1 if _joy_vec.x < -0.3 else 1
		var nm := String(ARROW_NAMES.get(id, id.to_upper()))
		var kind := "parkour" if GestureRecognizer.NEEDS.has(id) else "pattern"
		var res := GestureRecognizer._result(id, kind, 1.0, {"side": side, "loops": 1, "twist": 1}, _salto_opts())
		if not res.get("ok", false):
			# Palm flip / wall flip: necesitan una pared delante
			_toast("%s: %s" % [nm, res.get("reason", "")], Color(1, 0.45, 0.4), "gold")
			return
		res.name = nm
		_pending.pattern = res
	_flash["gold_ok"] = 0.4
	_recognized({"id": id, "name": String(ARROW_NAMES.get(id, id.to_upper())), "kind": "arrow"}, "gold")

## Mortal básico (línea recta): salta (en el suelo) y empieza el mortal en esa dirección.
func _salto_flip(res: Dictionary) -> void:
	var sec := int(res.sector)
	if not air_mode:
		_pending.jump_pressed = true
	_emit_flick(sector_dir(sec))
	_flash["jump_sec"] = sec
	_flash["jump_swipe"] = 0.35
	_flash["gold_ok"] = 0.4
	var r := res.duplicate()
	if sec in [0, 4]:
		r["id"] = "side_r" if sec == 0 else "side_l"
		r["name"] = "LATERAL " + ("DERECHO" if sec == 0 else "IZQUIERDO")
	_recognized(r, "gold")

## Joystick morado soltado. En el aire los círculos ya salieron mientras se dibujaban; en el suelo
## se reconoce el trazo entero: líneas (rondada, flic-flac, rueda, raiz, touchdown raiz), arcos
## (macaco, hook), scoot, entradas de potencia y círculos (giro / tirabuzón con el dorado).
## Trazo morado en el aire: arriba = rondada, abajo = flic-flac (para cuando toque el suelo).
## {} si no es un trazo vertical claro (un giro a los lados es el tirabuzón).
static func air_giro(path: Array, radius: float) -> Dictionary:
	if path.size() < 2:
		return {}
	var ch: Vector2 = (path[path.size() - 1] as Vector2) - (path[0] as Vector2)
	if ch.length() < radius * 0.42 or absf(ch.y) < 1.2 * absf(ch.x):
		return {}
	var side := 1 if ch.x >= 0.0 else -1
	return GestureRecognizer._giro_result("rondada" if ch.y < 0.0 else "flicflac", side, {"air": true})

func _twist_release(f: Dictionary, p: Vector2) -> void:
	var lc: GestureRecognizer.LoopCounter = f.lc
	(f.path as Array).append(p)
	_add_trail(f.path, Neon.PURPLE)
	_rot_vec = Vector2.ZERO
	if air_mode or f.get("air_used", false):
		# En el aire el morado es el tirabuzón (izquierda/derecha); un trazo vertical claro
		# (arriba = rondada, abajo = flic-flac) queda pedido para cuando toque el suelo
		# Se mira la dirección general del trazo (el pulgar no traza recto): basta con que sea
		# claramente más vertical que horizontal (hasta ~40° de inclinación)
		var ra := {} if salto_pages_enabled() else air_giro(f.path, _rot_radius())
		if not ra.is_empty():
			_pending.giro = ra
			_flash["twist_ok"] = 0.4
			_toast("%s…" % ra.get("name", ""), Neon.PURPLE, "purple")
		return
	var res := GestureRecognizer.recognize_giro(PackedVector2Array(f.path), _rot_radius())
	var id := String(res.get("id", ""))
	if salto_pages_enabled() and id != "twist":
		# Modo gestos: el morado solo hace tirabuzones (rondada, flic-flac, rueda y dive kong
		# tienen su botón en la barra)
		return
	if id in GIRO_DISABLED:
		_toast("%s: desactivado por ahora" % res.get("name", id), Color(1, 0.75, 0.4), "purple")
		return
	if id == "":
		if not lc.events.is_empty():
			_train_twist(lc.events)
		return
	_pending.giro = res
	_flash["twist_ok"] = 0.4
	if id == "twist":
		var evs: Array = []
		for k in int(res.loops):
			evs.append(int(res.dir))
		_train_twist(evs)
		_toast(String(res.name), Neon.PURPLE, "purple")
		gesture_recognized.emit({"id": "twist", "name": res.name, "joystick": "purple"})
		return
	_toast(String(res.name), Neon.PURPLE, "purple")
	_train_check({"id": "g_" + id, "name": res.name})
	gesture_recognized.emit({"id": "g_" + id, "name": res.name, "joystick": "purple"})

## Tricking de suelo desactivado mientras se rehacen sus animaciones (vuelven más adelante).
const GIRO_DISABLED := ["macaco", "td_raiz", "scoot", "scoot_power"]

func _train_twist(events: Array) -> void:
	if events.is_empty():
		return
	var tid := "twist_r" if int(events[0]) > 0 else "twist_l"
	var mixed := false
	for e in events:
		if int(e) != int(events[0]):
			mixed = true
	if mixed:
		tid = "twist_combo"
	elif events.size() == 2:
		tid = "twist_2"
	elif events.size() >= 3:
		tid = "twist_3"
	_train_check({"id": tid, "name": GestureRecognizer.twist_name(events)})

func _recognized(res: Dictionary, joy: String) -> void:
	_toast(String(res.get("name", "")), Neon.GOLD if joy == "gold" else (Neon.CYAN if joy == "move" else Neon.PURPLE), joy)
	_train_check(res)
	var info := res.duplicate()
	info["joystick"] = joy
	gesture_recognized.emit(info)

## Nombre del movimiento encima del joystick que lo reconoció (sin tapar al atleta).
func _toast(txt: String, col: Color, joy: String) -> void:
	if txt == "":
		return
	for t in _toasts:
		if t.joy == joy:
			_toasts.erase(t)
			break
	_toasts.append({"text": txt, "col": col, "joy": joy, "t": 1.1})

func _add_trail(path: Array, col: Color) -> void:
	if path.size() >= 2:
		_trails.append({"pts": PackedVector2Array(path), "col": col, "t": 0.45})
		if _trails.size() > 4:
			_trails.pop_front()

## Dedo parado en el joystick dorado tras una línea recta larga: el mortal sale ya (y mantener el
## dedo después = agruparse). J hacia arriba y dedo quieto = agarre de borde (mientras se mantiene).
func _gesture_rest_checks() -> void:
	for fd in _fingers.values():
		if fd.role == "twist" and false:          # (pino desactivado por ahora)
			# Morado: línea hacia arriba y dedo quieto = PINO (se sostiene mientras mantienes)
			var tp: Array = fd.path
			if tp.size() >= 3:
				if (tp[tp.size() - 1] as Vector2).distance_to(fd.get("last_p", Vector2.INF)) > 3.0:
					fd["last_p"] = tp[tp.size() - 1]
					fd["rest_t"] = _time
				elif _time - float(fd.get("rest_t", _time)) > 0.35:
					var u := GestureRecognizer.to_units(PackedVector2Array(tp), _rot_radius())
					var ch := u[u.size() - 1] - u[0]
					if ch.y > 0.45 and absf(ch.x) < ch.y * 0.6 and (fd.lc as GestureRecognizer.LoopCounter).events.is_empty():
						fd["committed"] = true
						fd["skill_hold"] = true
						_pending.skill = "handstand:1"
						_flash["twist_ok"] = 0.4
						_toast("PINO", Neon.PURPLE, "purple")
						_train_check({"id": "g_pino", "name": "PINO"})
			continue
		if fd.role == "jump" and salto_pages_enabled() and not air_mode and not fd.get("committed", false) \
				and _time - float(fd.time) >= DIVE_HOLD and (fd.pos as Vector2).distance_to(fd.start) < _jump_radius() * 0.35:
			# SALTO mantenido (sin dibujar): el DIVE queda preparado y sale AL SOLTAR el botón
			fd["committed"] = true
			fd["dive_hold"] = true
			var dres := GestureRecognizer._result("dive", "pattern", 1.0, {"side": 1, "loops": 1, "twist": 1}, _salto_opts())
			dres.name = "DIVE"
			fd["dive_res"] = dres
			_flash["jump"] = 0.4
			continue
		if fd.role != "jump" or fd.get("committed", false) or not fd.has("path"):
			continue
		var path: Array = fd.path
		if path.size() < 3 or fd.get("rest_checked", -1.0) == fd.moved_t:
			continue
		var rest: float = _time - float(fd.moved_t)
		if rest < 0.09:
			continue
		var res := GestureRecognizer.recognize_salto(PackedVector2Array(path), _jump_radius(), _salto_opts())
		if res.get("id", "") == "ledge_grab" and res.get("ok", false):
			if rest < 0.15:
				continue
			fd["committed"] = true
			fd["grab_hold"] = true
			_salto_execute(res, fd)
		fd["rest_checked"] = fd.moved_t

# ---------------------------------------------------------------- práctica de gestos

## [id, nombre, joystick, cómo se dibuja]
const TRAIN := [
	["aerial", "AERIAL", "gold", "Arco lateral que sube y baja, sin cerrar"],
	["aerial_twist", "AERIAL TWIST", "gold", "Arco lateral y un círculo pequeño al final"],
	["chutada", "CHUTADA", "gold", "Diagonal recta hacia arriba (mortal chutado, sin tirabuzón)"],
	["cork", "CORK", "gold", "Diagonal hacia arriba y un círculo pequeño"],
	["cork720", "CORK 720", "gold", "Diagonal hacia arriba y dos círculos pequeños"],
	["webster", "WEBSTER", "gold", "Sube, cae por delante y retrocede un poco"],
	["gainer", "GAINER", "gold", "Baja (hacia atrás) y da una vuelta ovalada"],
	["palm", "PALM FLIP", "gold", "Línea hacia arriba y un círculo (pared delante)"],
	["speed", "PASAVALLAS", "gold", "Sube y pasa de lado (Γ) (obstáculo delante)"],
	["reverse", "REVERSO", "gold", "De abajo arriba rodeando por un lado (obstáculo delante)"],
	["vault", "VAULT", "gold", "U invertida: sube, pasa por encima y baja (obstáculo delante)"],
	["kong", "KONG VAULT", "gold", "M en punta: sube, baja, sube, baja (obstáculo y carrera)"],
	["double_kong", "DOBLE KONG", "gold", "Tres picos (obstáculo largo y carrera)"],
	["kash", "KASH VAULT", "gold", "V que sube al final, como ✓ (obstáculo y carrera)"],
	["thief", "THIEF VAULT", "gold", "V y otra bajada: baja, sube, baja (obstáculo delante)"],
	["turn", "TURN VAULT", "gold", "De arriba abajo rodeando por un lado (obstáculo delante)"],
	["wall_run", "WALL RUN", "gold", "Diagonal hacia arriba que se curva adelante (pared al lado)"],
	["wall_flip", "WALL FLIP", "gold", "Sube y vuelve en semicírculo (pared delante)"],
	["climb", "ESCALADA", "gold", "Zigzag hacia arriba de tres tramos (pared delante)"],
	["wall_climb", "WALL CLIMB", "gold", "Zigzag hacia arriba de dos tramos (pared delante)"],
	["ledge_grab", "AGARRE DE BORDE", "gold", "J hacia arriba y mantén el dedo"],
	["cat_leap", "CAT LEAP", "gold", "Un círculo solo (pared delante)"],
	["precision", "SALTO DE PRECISIÓN", "gold", "Línea corta hacia arriba y un toque"],
]
## Gestos que se practican (en modo gestos ya no hay gestos dibujados: ninguno).
func train_items() -> Array:
	if Settings.trick_controls != 5:
		return TRAIN
	return []

var training := false
var train_i := 0
var train_done := {}
var train_last := {}                     # {"ok": bool, "text": String, "t": tiempo}

func toggle_training(on := not training) -> void:
	if on and Settings.trick_controls == 5:
		# Modo gestos sin gestos: no hay nada que dibujar, cada truco tiene su botón
		training = false
		_toast("Sin gestos: cada truco va en su botón · tirabuzones con el morado", Color(1, 0.75, 0.4), "gold")
		queue_redraw()
		return
	training = on
	train_last = {}
	queue_redraw()

func _train_check(res: Dictionary) -> void:
	if not training:
		return
	var want: String = train_items()[train_i][0]
	var got := String(res.get("id", ""))
	if got == "side":
		got = "side_r" if int(res.get("side", 1)) > 0 else "side_l"
	var ok := got == want
	var txt := "¡Correcto! %s" % train_items()[train_i][1] if ok else "Has hecho: %s" % String(res.get("name", got))
	if ok and not res.get("ok", true):
		txt += " (%s: aquí no se ejecuta)" % res.get("reason", "")
	train_last = {"ok": ok, "text": txt, "t": _time}
	if ok:
		train_done[want] = true

func _train_panel_rect() -> Rect2:
	var s := _s()
	var w := minf(620.0 * s, size.x - 40.0)
	return Rect2(Vector2(size.x * 0.5 - w * 0.5, 64.0 * s), Vector2(w, 150.0 * s))

func _train_button_center(i: int) -> Vector2:
	var r := _train_panel_rect()
	var s := _s()
	match i:
		0: return r.position + Vector2(r.size.x - 118.0 * s, r.size.y - 26.0 * s)    # anterior
		1: return r.position + Vector2(r.size.x - 70.0 * s, r.size.y - 26.0 * s)     # siguiente
	return r.position + Vector2(r.size.x - 22.0 * s, 22.0 * s)                         # salir

func _train_button_at(p: Vector2) -> int:
	for i in 3:
		if p.distance_to(_train_button_center(i)) < 24.0 * _s():
			return i
	return -1

func _train_button(i: int) -> void:
	match i:
		0: train_i = posmod(train_i - 1, train_items().size())
		1: train_i = posmod(train_i + 1, train_items().size())
		2: toggle_training(false)
	train_last = {}

func _draw_training(font: Font, s: float) -> void:
	var r := _train_panel_rect()
	var item: Array = train_items()[train_i]
	var col: Color = Neon.GOLD if item[2] == "gold" else (Neon.CYAN if item[2] == "move" else Neon.PURPLE)
	draw_rect(r, Color(Neon.NAVY, 0.86))
	draw_rect(r, Color(col, 0.9), false, 2.0 * s)
	# Ejemplo del trazo (punto = inicio, flecha = final)
	var box := Rect2(r.position + Vector2(10, 10) * s, Vector2(130, 130) * s)
	draw_rect(box, Color(1, 1, 1, 0.06))
	var pts := GestureRecognizer.giro_preview(String(item[0])) if String(item[0]).begins_with("g_") else GestureRecognizer.preview_points(String(item[0]))
	if pts.size() >= 2:
		var c := box.get_center()
		var k := box.size.x * 0.42
		var poly := PackedVector2Array()
		for q in pts:
			poly.append(c + Vector2(q.x, -q.y) * k)
		draw_polyline(poly, Color(col, 0.35), 9.0 * s, true)
		draw_polyline(poly, col, 3.5 * s, true)
		Neon.disc(self, poly[0], 6.0 * s, Color(1, 1, 1))
		var dv := (poly[poly.size() - 1] - poly[maxi(poly.size() - 3, 0)]).normalized()
		Neon._chevron(self, poly[poly.size() - 1], 9.0 * s, dv, Color(1, 1, 1), 3.0 * s)
		if item[0] == "precision":
			Neon.ring(self, c + Vector2(0, -0.2) * k + Vector2(0, -0.35 * k), 9.0 * s, 2.5 * s, Color(1, 1, 1))
	var x0 := box.end.x + 14.0 * s
	var tx := x0 + (r.end.x - x0 - 130.0 * s) * 0.5
	_label(font, Vector2(tx, r.position.y + 20.0 * s), "PRÁCTICA DE GESTOS  %d/%d  ·  hechos %d" % [train_i + 1, train_items().size(), train_done.size()], 14 * s, Color(1, 1, 1, 0.8))
	_label(font, Vector2(tx, r.position.y + 50.0 * s), String(item[1]) + ("  ✓" if train_done.has(item[0]) else ""), 26 * s, col)
	_label(font, Vector2(tx, r.position.y + 82.0 * s), "Joystick %s: %s" % [{"gold": "dorado", "move": "de movimiento (izquierdo)"}.get(item[2], "morado"), item[3]], 14 * s, Color(1, 1, 1, 0.92))
	if not train_last.is_empty() and _time - float(train_last.t) < 2.5:
		_label(font, Vector2(tx, r.position.y + 112.0 * s), String(train_last.text), 15 * s, Color(0.45, 1, 0.55) if train_last.ok else Color(1, 0.5, 0.45))
	for i in 3:
		var bc := _train_button_center(i)
		Neon.button(self, bc, 20.0 * s, col if i < 2 else Color(1, 0.45, 0.4), false, 0.95)
		_label(font, bc, ["<", ">", "X"][i], 18 * s, Color(1, 1, 1))

## Aro azul de neón común a los botones de arriba (FOCUS, REPETIR, CÁMARA, MULTI), como en la hoja
func _blue_rim(c: Vector2, r: float) -> void:
	for k in 3:
		Neon.ring(self, c, r * (1.04 + 0.05 * k), r * 0.07, Color(0.2, 0.55, 1.0, 0.34 - 0.1 * k))
	Neon.ring(self, c, r * 0.95, r * 0.11, Color(0.12, 0.38, 0.95, 0.95))
	Neon.ring(self, c, r * 1.0, r * 0.035, Color(0.7, 0.88, 1.0, 0.95))
	Neon.ring(self, c, r * 0.89, r * 0.02, Color(0.02, 0.06, 0.2, 0.9))

func _draw_top_buttons(font: Font, s: float) -> void:
	for i in TOP_BTNS.size():
		var c := top_button_center(i)
		var r := TOP_R * s
		Neon.button(self, c, r, [Neon.CYAN, Neon.ORANGE, Color(0.3, 0.95, 1.0)][i], focus_label.begins_with("ON") and i == 2, 0.95)
		_blue_rim(c, r)
		var t1 := String(TOP_BTNS[i][0])
		_label(font, c + Vector2(0, -7 * s), t1, 14 * s, Color(1, 1, 1, 0.97))
		_label(font, c + Vector2(0, 11 * s), [view_label, "15 s", focus_label][i], 11 * s, Color(1, 1, 1, 0.9))
	var mc := multi_center()
	Neon.button(self, mc, 35.0 * s, Neon.BLUE, false, 0.95)
	_blue_rim(mc, 35.0 * s)
	_defer_icon(func(ci: CanvasItem): Neon.trick_icon(ci, "people", mc + Vector2(0, -9 * s), 13.0 * s, Color(1, 1, 1, 0.97)))
	_label(font, mc + Vector2(0, 17 * s), "MULTI", 13 * s, Color(1, 1, 1, 0.97))
	_draw_menu_row(font, s)
	_draw_skill_bar(font, s)

func _draw_flip_buttons(font: Font, s: float) -> void:
	_draw_top_buttons(font, s)
	var held := {}
	for fd in _fingers.values():
		if fd.role == "flipbtn":
			held[int(fd.sector)] = true
	for i in FLIP_BTNS.size():
		var c := flip_button_center(i)
		var r := FLIP_R * s
		var hot: bool = held.has(i) or (_flash.has("flipbtn") and int(_flash.get("flipbtn_i", -1)) == i)
		if String(flip_btns[i][0]) == "":
			_draw_free_slot(font, s, c, r, Neon.GOLD, hot)
			continue
		Neon.button(self, c, r, Neon.GOLD, hot, 0.97)
		_defer_icon(func(ci: CanvasItem): Neon.trick_icon(ci, String(flip_btns[i][2]), c + Vector2(0, -r * 0.26), r * 0.52, Color(1, 1, 1, 0.97)))
		var lines := String(flip_btns[i][0]).split("\n")
		var fs := 11.5 * s if lines.size() > 1 else 10.5 * s
		for li in lines.size():
			_label(font, c + Vector2(0, r * 0.22 + (float(li) - (lines.size() - 1) * 0.5 + (0.5 if lines.size() > 1 else 0.3)) * fs * 1.05), lines[li], fs, Color(1, 1, 1, 0.97))
	var oc := one_foot_center()
	var orr := FLIP_R * s * 0.95
	var ohot := _flash.has("onefoot") or one_foot_on     # encendido mientras la cadena a un pie sigue
	for fd in _fingers.values():
		if fd.role == "onefoot":
			ohot = true
	Neon.button(self, oc, orr, Neon.CYAN, ohot, 0.95)
	_label(font, oc + Vector2(0, -orr * 0.15), "1", 20 * s, Color(1, 1, 1, 0.95))
	_label(font, oc + Vector2(0, orr * 0.45), "UN PIE", 12 * s, Color(1, 1, 1, 0.95))

func _draw_gesture_fx(font: Font, s: float) -> void:
	_draw_flip_buttons(font, s)
	# Estela luminosa que sigue exactamente al dedo mientras dibuja
	for fd in _fingers.values():
		if fd.role in ["jump", "twist"] and fd.has("path") and salto_pages_enabled():
			var path: Array = fd.path
			if path.size() >= 2:
				var col: Color = Neon.GOLD if fd.role == "jump" else Neon.PURPLE
				var poly := PackedVector2Array(path)
				draw_polyline(poly, Color(col, 0.28), 16.0 * s, true)
				draw_polyline(poly, Color(col, 0.95), 5.0 * s, true)
				Neon.disc(self, poly[poly.size() - 1], 9.0 * s, Color(1, 1, 1, 0.9))
	for tr in _trails:
		var a: float = clampf(float(tr.t) / 0.45, 0.0, 1.0)
		draw_polyline(tr.pts, Color(tr.col, 0.22 * a), 16.0 * s, true)
		draw_polyline(tr.pts, Color(tr.col, 0.8 * a), 5.0 * s, true)
	# Joystick iluminado y nombre del movimiento reconocido
	if _flash.has("gold_ok"):
		Neon.ring(self, _jump_center(), _jump_radius() * 1.12, 8.0 * s, Color(Neon.GOLD, minf(1.0, _flash.gold_ok * 2.5)))
	if _flash.has("twist_ok"):
		Neon.ring(self, _rot_center(), _rot_radius() * 1.1, 8.0 * s, Color(Neon.PURPLE, minf(1.0, _flash.twist_ok * 2.5)))
	# Indicador de giro aéreo: arco desde arriba hacia el sentido del giro, más largo cuanto más
	# rápido (derecha = horario, izquierda = antihorario). Fino, sobre el borde del joystick.
	if absf(twist_rate_ui) > 0.03:
		var a0 := -PI * 0.5
		var a1 := a0 + twist_rate_ui * PI * 0.85
		var col := Color(1.0, 0.55, 1.0, 0.9)
		draw_arc(_rot_center(), _rot_radius() * 1.16, minf(a0, a1), maxf(a0, a1), 32, col, 6.0 * s, true)
		var tip := _rot_center() + Vector2(cos(a1), sin(a1)) * _rot_radius() * 1.16
		Neon.disc(self, tip, 7.0 * s, col)
	for t in _toasts:
		var at: Vector2 = _jump_center() + Vector2(0, -_jump_radius() * 2.65) if t.joy == "gold" else _rot_center() + Vector2(0, -_rot_radius() * 1.75)
		if t.joy == "move":
			at = _joy_idle() + Vector2(0, -JOY_R * s * 1.45)
		var a2 := clampf(float(t.t) * 2.0, 0.0, 1.0)
		var fs := 22.0 * s if String(t.text).length() < 22 else 16.0 * s
		_pill(font, at + Vector2(0, -(1.1 - float(t.t)) * 18.0 * s), String(t.text), fs, t.col, a2, true)

func _process(dt: float) -> void:
	if _bar_auto != Settings.parkour_auto:
		rebuild_moves()               # parkour automático activado o quitado en Ajustes
	if not visible:
		return
	_time += dt
	if salto_pages_enabled():
		_gesture_rest_checks()
		if not _await_tap.is_empty() and _time - float(_await_tap.t) >= PRECISION_WAIT:
			_await_tap = {}                          # sin toque: nada (FRONT FLIP va en su botón)
	for t in _toasts.duplicate():
		t.t -= dt
		if t.t <= 0.0:
			_toasts.erase(t)
	for tr in _trails.duplicate():
		tr.t -= dt
		if tr.t <= 0.0:
			_trails.erase(tr)
	_hint_time += dt
	var vs := get_viewport_rect().size
	if size != vs:
		size = vs
	if _flash.has("quick_t"):
		_flash["quick_t"] -= dt
		if _flash["quick_t"] <= 0.0:
			_flash.erase("quick_t"); _flash.erase("quick")
	for k in _flash.keys():
		if k in ["sector", "wheel_sec", "ring_i", "quick", "quick_t", "jump_sec", "flipbtn_i", "menu_i", "skillbar_i", "skill_arrow"]:
			continue
		_flash[k] -= dt
		if _flash[k] <= 0.0:
			_flash.erase(k)
	if not _flash.has("flick"):
		_flash.erase("sector")
	if not _flash.has("wheel"):
		_flash.erase("wheel_sec")
	if not _flash.has("jump_swipe"):
		_flash.erase("jump_sec")
	if not _flash.has("ring"):
		_flash.erase("ring_i")
	for pair in [["flipbtn", "flipbtn_i"], ["menu_t", "menu_i"], ["skillbar_t", "skillbar_i"], ["skill_arrow_t", "skill_arrow"]]:
		if not _flash.has(pair[0]):
			_flash.erase(pair[1])
	_ring_anim = move_toward(_ring_anim, 0.0, dt * 5.0)
	# Redibujar los controles es caro (círculos, arcos y textos en GDScript): cada fotograma solo
	# mientras hay algo que se mueve (dedos, destellos, avisos, estelas, pistas); en reposo, a 10 Hz
	# (lo que dependa del estado del juego se actualiza igual, con como mucho 0,1 s de retraso).
	_redraw_t -= dt
	var busy := not _fingers.is_empty() or not _flash.is_empty() or not _toasts.is_empty() or not _trails.is_empty() \
		or _ring_anim > 0.0 or _hint_time < 9.0 or not _await_tap.is_empty() or edit_mode \
		or (not train_last.is_empty() and _time - float(train_last.t) < 2.6)
	if busy or _redraw_t <= 0.0:
		_redraw_t = 0.1
		queue_redraw()

func _draw() -> void:
	# Por capas para que la gráfica junte las órdenes de dibujo: aquí los fondos de los botones,
	# encima todos los iconos (capa 1) y encima todos los textos (capa 2). Antes se alternaban
	# botón → icono → texto (una orden de dibujo cada vez que cambia la textura: ~70 por fotograma).
	_icon_q.clear()
	_text_q.clear()
	_drawing = not edit_mode                    # (en el editor todo en una capa, bajo sus marcas)
	_draw_controls()
	_drawing = false
	_layers_ready()
	_icon_layer.queue_redraw()
	_text_layer.queue_redraw()
	if edit_mode:
		_draw_editor()

var _drawing := false
var _icon_q: Array[Callable] = []
var _text_q: Array = []
var _icon_layer: Control
var _text_layer: Control

func _defer_icon(f: Callable) -> void:
	if _drawing:
		_icon_q.append(f)
	else:
		f.call(self)

func _layers_ready() -> void:
	if _icon_layer != null:
		return
	_icon_layer = Control.new()
	_text_layer = Control.new()
	for l in [_icon_layer, _text_layer]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.texture_filter = texture_filter
		add_child(l)
	_icon_layer.draw.connect(func():
		for f in _icon_q:
			f.call(_icon_layer))
	_text_layer.draw.connect(func():
		for pass_i in 3:                     # sombra, contorno y relleno de todos los textos juntos
			for q in _text_q:
				_label_on(_text_layer, q[0], q[1], q[2], q[3], q[4], pass_i))

func _draw_controls() -> void:
	var a := Settings.control_opacity
	var s := _s()
	var white := Color(1, 1, 1, minf(a + 0.3, 1.0))
	var dark := Color(0.05, 0.07, 0.1, a * 0.6)
	var accent := Color(0.15, 0.85, 0.78, minf(a + 0.2, 1.0))
	var font := Neon.heavy()
	# Joystick
	var joy_active := false
	for f in _fingers.values():
		if f.role == "move":
			joy_active = true
	var jr := JOY_R * s
	var base := _joy_base if joy_active else _joy_idle()
	if ring_enabled():
		_draw_neon_joy(font, s, a, base, joy_active)
		_draw_quick(font, s, a)
	else:
		Neon.disc(self, base, jr, dark)
		Neon.ring(self, base, jr, 4.0 * s, white)
		var knob := base + Vector2(_joy_vec.x, -_joy_vec.y) * jr * 0.8
		Neon.disc(self, knob, 48.0 * s, Color(1, 1, 1, a * (0.95 if joy_active else 0.55)))
		if _joy_vec.length() > 0.93:
			_label(font, base + Vector2(0, -jr - 26 * s), "SPRINT", 26 * s, accent)
	# Salto (con pista de deslizamiento)
	var jc := _jump_center()
	var jheld := false
	for f in _fingers.values():
		if f.role == "jump":
			jheld = true
	if ring_enabled():
		_draw_ring(font, s, a, white, dark, accent, jheld)
	elif stick_enabled():
		_draw_wheel(font, s, a, white, dark, accent)
	else:
		Neon.disc(self, jc, _jump_radius(), accent if (jheld or _flash.has("jump")) else dark)
		Neon.ring(self, jc, _jump_radius(), 4.0 * s, white)
		_label(font, jc + Vector2(0, -10 * s), "SALTO", 40 * s, white)
		if gestures_enabled():
			_label(font, jc + Vector2(0, 36 * s), "desliza = truco", 19 * s, Color(1, 1, 1, a + 0.15))
	if ring_enabled():
		# VAULT y AGARRAR (rodar es automático al caer desde una altura alta)
		var heldp := {}
		for f in _fingers.values():
			heldp[f.role] = true
		var alp := clampf(a + 0.35, 0.5, 1.0)
		var parks := [["vault", _vault_center(), "VAULT", Neon.BLUE], ["grab", _grab_center(), grab_label, Neon.PURPLE]]
		if salto_pages_enabled():
			parks = [parks[1]]                   # VAULT va en la barra de habilidades
		for pk in parks:
			var pr := PARK_R * s * (0.86 if salto_pages_enabled() else 1.0)
			Neon.button(self, pk[1], pr, pk[3], heldp.has(pk[0]) or _flash.has(pk[0]), alp)
			_defer_icon(func(ci: CanvasItem): Neon.icon(ci, Neon.icon_for(pk[0], ""), pk[1] + Vector2(0, -pr * 0.2), pr * 0.36, Color(1, 1, 1, alp)))
			_label(font, pk[1] + Vector2(0, pr * 0.42), pk[2], 13 * s, Color(1, 1, 1, alp))
		_draw_rot_stick(font, s, a, white, dark, accent)
		_draw_camera_hint(font, s, a)
		_draw_ring_hint(font, s)
		if salto_pages_enabled():
			_draw_gesture_fx(font, s)
			if training:
				_draw_training(font, s)
		return
	# RODAR (y, en los modos clásicos, acción contextual)
	var ac := _action_center()
	var roll_ring := Color(0.35, 0.95, 0.45, white.a) if stick_enabled() else white
	Neon.disc(self, ac, _action_radius(), accent if _flash.has("action") else dark)
	Neon.ring(self, ac, _action_radius(), 4.0 * s, roll_ring)
	var alabel := "RODAR" if stick_enabled() else (context_label if context_label != "" else "RODAR")
	_label(font, ac, alabel, 22 * s, white)
	if stick_enabled():
		var held := {}
		for f in _fingers.values():
			held[f.role] = true
		var vc := _vault_center()
		Neon.disc(self, vc, _small_radius(), accent if (held.has("vault") or _flash.has("vault")) else dark)
		Neon.ring(self, vc, _small_radius(), 4.0 * s, Color(0.35, 0.65, 1.0, white.a))
		_label(font, vc, "VAULT", 22 * s, white)
		var gc := _grab_center()
		Neon.disc(self, gc, _small_radius(), accent if (held.has("grab") or _flash.has("grab")) else dark)
		Neon.ring(self, gc, _small_radius(), 4.0 * s, white)
		_label(font, gc, grab_label, 20 * s, white)
	# Cruceta de acrobacias
	if pad_enabled():
		_draw_pad(font, s, a, white, dark, accent)
	if stick_enabled():
		_draw_rot_stick(font, s, a, white, dark, accent)
		_draw_camera_hint(font, s, a)
	# Pista de gestos al principio
	if _hint_time < 9.0 and gestures_enabled():
		var hc := Vector2(size.x * 0.5, size.y * 0.46)   # bajo el marcador, sin pisarlo
		var ha := clampf(1.0 - (_hint_time - 7.0) / 2.0, 0.0, 1.0)
		if stick_enabled():
			_kit_hints(hc, s, ha, [["RUEDA DE SALTO", "adelante · atrás · lateral = mortales (mantén = agrupado)"],
				["JOYSTICK GIRO", "en el mortal = ¼ híper, ½ o tirabuzón · en el suelo: soltar, mantener o arco"],
				["PAUSA", "biblioteca de movimientos y tutorial"]])
			return
		_kit_hints(hc, s, ha, [["SALTO + DESLIZAR", "abajo mortal atrás · arriba adelante · lados lateral"],
			["DOS VECES", "desliza igual = doble mortal (en la cruceta, toca dos veces)"],
			["SALTO EN EL AIRE", "giro 360 (o tirabuzón durante un mortal)"]])
	# Rastro del gesto
	if _flash.has("flick"):
		for f in _fingers.values():
			if f.role in ["gesture", "jump"]:
				Neon.disc(self, f.pos, 40.0 * s, Color(accent, 0.45))

## Cámara: cualquier zona libre de la pantalla se arrastra para girarla. Se indica con un
## rótulo tenue (más visible hasta que se usa) y un anillo bajo el dedo mientras se arrastra.
func _draw_camera_hint(font: Font, s: float, a: float) -> void:
	var cam_finger := {}
	for f in _fingers.values():
		if f.role == "camera":
			cam_finger = f
	if not cam_finger.is_empty():
		Neon.ring(self, cam_finger.pos, 46.0 * s, 3.0 * s, Color(1, 1, 1, 0.5))
		draw_line(cam_finger.start, cam_finger.pos, Color(1, 1, 1, 0.25), 3.0 * s, true)
	if _flash.has("recenter"):
		_label(font, camera_hint_pos(), "CÁMARA DETRÁS", 24 * s, Color(0.4, 1, 0.9, minf(1.0, _flash.recenter * 2.0)))
		return
	if (_hint_time < 9.0 and gestures_enabled()) or salto_pages_enabled():
		return                         # no se superpone a la ayuda inicial (ni al diseño del modo gestos)
	var ha := (minf(a + 0.35, 1.0) if not cam_used else a * 0.45)
	var c := camera_hint_pos()
	var col := Color(1, 1, 1, ha)
	if not cam_used:
		# Fondo oscuro suave para que se lea sobre cielo o paredes claras
		var box := Rect2(c + Vector2(-175, -24) * s, Vector2(350, 62) * s)
		draw_rect(box, Color(0.05, 0.07, 0.1, 0.35 * ha))
	_label(font, c, "<   CÁMARA   >", 22 * s, col)
	_label(font, c + Vector2(0, 26 * s), "arrastra aquí · doble toque = detrás", 15 * s, col)

## Botonera: SALTO grande y el arco de botones (cada uno con su movimiento). Colores por familia:
## mortales (turquesa), suelo (naranja), parkour (azul/verde).
func _draw_ring(font: Font, s: float, a: float, white: Color, dark: Color, accent: Color, jheld: bool) -> void:
	var jc := _jump_center()
	var held := {}
	for f in _fingers.values():
		if f.role in ["ringflip", "ringskill", "ringchange"]:
			held[int(f.get("sector", -1))] = true
	var flash_i: int = _flash.get("ring_i", -1)
	var br := ring_button_radius()
	var btns := ring_buttons()
	var al := clampf(a + 0.35, 0.5, 1.0)
	for i in btns.size():
		var bt: Array = btns[i]
		var c := ring_button_center(i, true)
		var hot: bool = held.has(i) or i == flash_i
		var col: Color = Neon.color_for(String(bt[1]), bt[2])
		Neon.button(self, c, br, col, hot, al)
		_defer_icon(func(ci: CanvasItem): Neon.icon(ci, Neon.icon_for(String(bt[1]), bt[2]), c + Vector2(0, -br * 0.22), br * 0.36, Color(1, 1, 1, al)))
		var lines := String(bt[0]).split("\n")
		var fs := (11.0 if lines.size() > 1 or String(bt[0]).length() > 8 else 13.0) * s
		for li in lines.size():
			_label(font, c + Vector2(0, br * 0.38 + (li - (lines.size() - 1) * 0.5) * fs * 1.0), lines[li], fs, Color(1, 1, 1, al))
	# SALTO: aro dorado, corona y doble flecha
	var jr := _jump_radius()
	var jhot := jheld or _flash.has("jump")
	var giro_now := salto_is_giro()
	var twisting := false
	for fd in _fingers.values():
		if fd.role == "twist" and fd.get("from_salto", false):
			twisting = true
	Neon.button(self, jc, jr, Neon.PURPLE if giro_now else Neon.GOLD, jhot or twisting, al)
	if giro_now:
		# Flechas de giro a los lados (izquierda / derecha = sentido del tirabuzón)
		Neon._curved_arrow(self, jc, jr * 0.78, PI * 0.72, PI * 1.28, Color(1, 1, 1, 0.85 * al), maxf(2.0, jr * 0.05))
		Neon._curved_arrow(self, jc, jr * 0.78, PI * 0.28, -PI * 0.28, Color(1, 1, 1, 0.85 * al), maxf(2.0, jr * 0.05))
	if not salto_pages_enabled():
		_defer_icon(func(ci: CanvasItem): Neon.icon(ci, "crown", jc + Vector2(0, -jr * 1.12), jr * 0.26, Color(Neon.GOLD, al)))
	if giro_now:
		_defer_icon(func(ci: CanvasItem): Neon.trick_icon(ci, "twist", jc + Vector2(0, -jr * 0.22), jr * 0.32, Color(1, 1, 1, al)))
		_label(font, jc + Vector2(0, jr * 0.36), "GIRO", 30 * s, Color(1, 1, 1, al))
	else:
		_defer_icon(func(ci: CanvasItem): Neon.icon(ci, "jump", jc + Vector2(0, -jr * 0.22), jr * 0.32, Color(1, 1, 1, al)))
		_label(font, jc + Vector2(0, jr * 0.36), "SALTO", 30 * s, Color(1, 1, 1, al))
	# Deslizar desde SALTO: ↑ mortal adelante · ← → lateral · ↓ atrás (marcas en el borde)
	var js: int = int(_flash.get("jump_sec", 99))
	for d in [[2, Vector2.UP], [0, Vector2.RIGHT], [4, Vector2.LEFT], [-2, Vector2.DOWN],
			[1, Vector2(0.71, -0.71)], [3, Vector2(-0.71, -0.71)], [-1, Vector2(0.71, 0.71)], [-3, Vector2(-0.71, 0.71)]]:
		var hot2: bool = js == int(d[0])
		var dv: Vector2 = d[1]
		if salto_pages_enabled():
			var ai := arrow_index(dv)
			if ai >= 0:
				continue                          # cada truco va en su botón: sin flechas de deslizar
		Neon._chevron(self, jc + dv * jr * 0.8, jr * (0.11 if hot2 else 0.08), dv,
			Color(Neon.GOLD, al) if hot2 else Color(1, 1, 1, 0.55 * al), jr * (0.05 if hot2 else 0.035))
	if salto_pages_enabled():
		_draw_salto_page(font, s, al, jc, jr)
	# Página actual de la rueda (más visible justo después de cambiar)
	if btns.is_empty():
		return
	var pa := minf(1.0, 0.55 + float(_flash.get("page", 0.0)))
	var top := ring_button_center(int(btns.size() / 2))
	_label(font, top + Vector2(0, -br - 20 * s), "%s  %d/%d" % [RING_PAGES[ring_page].name, ring_page + 1, RING_PAGES.size()], 20 * s, Color(Neon.GOLD, pa))

## Etiqueta con fondo oscuro y borde de color (legible sobre cualquier fondo).
func _pill(font: Font, pos: Vector2, txt: String, fs: float, border: Color, al: float, hot := false) -> void:
	var s := _s()
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x
	var rect := Rect2(pos - Vector2(tw * 0.5 + 7 * s, fs * 0.72), Vector2(tw + 14 * s, fs * 1.44))
	draw_rect(rect, Color(Neon.NAVY, 0.78 * al))
	draw_rect(rect, Color(border, 0.9 * al), false, 1.5 * s)
	_label(font, pos, txt, fs, Color(Neon.GOLD, al) if hot else Color(1, 1, 1, al))

## Movimientos de la página de SALTO alrededor del botón y botón de cambiar página.
func _draw_salto_page(font: Font, s: float, al: float, jc: Vector2, jr: float) -> void:
	var pg: Dictionary = SALTO_PAGES[salto_page]
	var js: int = int(_flash.get("jump_sec", 99))
	var done := {}
	for sec in pg.moves.keys():
		var mv: Array = pg.moves[sec]
		var dv := sector_dir(int(sec))
		var pos := jc + Vector2(dv.x, -dv.y) * jr * 1.45
		var hot := js == int(sec)
		var txt := String(mv[0])
		_pill(font, pos, txt, (15.0 if txt.length() < 10 else 12.5) * s, Neon.GOLD if hot else Neon.PURPLE, al, hot)
	if SALTO_PAGES.size() <= 1:
		return                         # una sola página: sin botón de cambiar
	var sc := salto_swap_center()
	var sr := salto_swap_radius()
	Neon.button(self, sc, sr, Neon.GOLD, _flash.has("salto_page"), al)
	_defer_icon(func(ci: CanvasItem): Neon.icon(ci, "swap", sc + Vector2(0, -sr * 0.2), sr * 0.4, Color(1, 1, 1, al)))
	_label(font, sc + Vector2(0, sr * 0.45), "%d/%d" % [salto_page + 1, SALTO_PAGES.size()], 11 * s, Color(1, 1, 1, al))
	var pa := minf(1.0, 0.6 + float(_flash.get("salto_page", 0.0)))
	_label(font, sc + Vector2(0, -sr - 16 * s), pg.name, 18 * s, Color(Neon.GOLD, pa))

# ---------------------------------------------------------------- modo gestos: menú y barra

## Menú de arriba a la izquierda (modo gestos), botones redondos bajo los puntos: [rótulo, icono, acción]
const MENU_BTNS := [["MAPA", "map", "map"], ["MOVIMIENTO", "run", "library"], ["ATLETA", "people", "athlete"], ["MISIONES", "trophy", "missions"],
	["AJUSTES", "gear", "settings"], ["PARKOUR", "star", "parkour"]]
const MENU_R := 30.0
## El menú va plegado en un solo botón (MENÚ); al tocarlo se despliega en fila a su lado
var menu_open := false
const MENU_TOGGLE := -2

func menu_toggle_center() -> Vector2:
	var s := _s()
	return _lay("menu", Vector2(_mirror(46.0 * s), 118.0 * s))

func menu_button_center(i: int) -> Vector2:
	var s := _s()
	var t := menu_toggle_center()
	var dir := 1.0 if not Settings.left_handed else -1.0
	if t.x > size.x * 0.5:
		dir = -dir
	return t + Vector2(dir * (68.0 + 64.0 * float(i)) * s, 0.0)

## Botón del menú bajo el dedo: MENU_TOGGLE (plegar/desplegar), índice de opción (desplegado) o -1.
func menu_button_at(p: Vector2) -> int:
	if not salto_pages_enabled():
		return -1
	if p.distance_to(menu_toggle_center()) < MENU_R * 1.1 * _s():
		return MENU_TOGGLE
	if not menu_open:
		return -1
	for i in MENU_BTNS.size():
		if p.distance_to(menu_button_center(i)) < MENU_R * 1.1 * _s():
			return i
	return -1

func _draw_menu_row(font: Font, s: float) -> void:
	var r := MENU_R * s
	var tc := menu_toggle_center()
	Neon.button(self, tc, r, Neon.PURPLE, menu_open, 0.97)
	# Icono de menú (tres rayas) o aspa si está abierto
	if menu_open:
		draw_line(tc + Vector2(-0.3, -0.42) * r, tc + Vector2(0.3, 0.18) * r, Color.WHITE, 3.0 * s, true)
		draw_line(tc + Vector2(0.3, -0.42) * r, tc + Vector2(-0.3, 0.18) * r, Color.WHITE, 3.0 * s, true)
	else:
		for k in 3:
			var y := (-0.42 + 0.22 * k) * r
			draw_line(tc + Vector2(-0.34 * r, y), tc + Vector2(0.34 * r, y), Color.WHITE, 3.0 * s, true)
	_label(font, tc + Vector2(0, r * 0.55), "MENÚ", 10.5 * s, Color(1, 1, 1, 0.97))
	if not menu_open:
		return
	for i in MENU_BTNS.size():
		var c := menu_button_center(i)
		var hot: bool = _flash.has("menu_t") and int(_flash.get("menu_i", -1)) == i
		Neon.button(self, c, r, Neon.PURPLE, hot, 0.97)
		_defer_icon(func(ci: CanvasItem): Neon.trick_icon(ci, String(MENU_BTNS[i][1]), c + Vector2(0, -r * 0.2), r * 0.38, Color(1, 1, 1, 0.97)))
		_label(font, c + Vector2(0, r * 0.55), String(MENU_BTNS[i][0]), (9.0 if String(MENU_BTNS[i][0]).length() > 8 else 10.5) * s, Color(1, 1, 1, 0.97))

## Barra de habilidades (modo gestos): abajo, a lo ancho y centrada, con ‹ › para pasar de página.
## Cada botón es UN movimiento: [rótulo, tipo, valor, icono]
## Solo movimientos que no se pueden hacer de otra manera; el resto son huecos libres.
const SKILL_BAR := [["DIVE ROLL", "roll", "", "dive_roll"], ["KONG", "pattern", "kong", "kong"],
	["DOUBLE KONG", "pattern", "double_kong", "kong"], ["KONG UP", "pattern", "kong_up", "kong"],
	["PASAVALLAS", "pattern", "speed", "speed"],
	["KASH", "pattern", "kash", "kash"], ["WALL RUN", "pattern", "wall_run", "wall_run"],
	["CAT LEAP", "pattern", "cat_leap", "wall_flip"], ["PRECISIÓN", "pattern", "precision", "precision"],
	["RONDADA", "skill", "roundoff", "roundoff"], ["FLIC-FLAC", "skill", "bhs", "bhs"],
	["RUEDA", "skill", "cartwheel", "cartwheel"],
	["THIEF", "pattern", "thief", "vault"], ["TURN VAULT", "pattern", "turn", "vault"],
	["REVERSO", "pattern", "reverse", "speed"]]
## Movimientos de parkour que con el parkour automático salen solos al saltar a un obstáculo
## (no ocupan botón)
## Los 3 botones de la columna morada (siempre visibles, también con el parkour automático)
const ALWAYS_COLUMN := ["speed", "kash", "wall_run"]
const ALWAYS_COLUMN_AT := 5
const PARKOUR_AUTO_IDS := ["kong", "double_kong", "kong_up", "speed", "kash", "wall_run", "cat_leap",
	"precision", "thief", "turn", "reverse"]
const SKILL_W := 80.0
## SALTO mantenido este tiempo sin dibujar = DIVE (la carga del salto llega hasta 0,3 s)
const DIVE_HOLD := 0.45
const SKILL_H := 60.0
const SKILL_ARROW := 36.0
var skill_page := 0

## Botones de habilidad (modo gestos): redondos y morados, alrededor de los trucos dorados: una
## fila de 5 debajo y una columna de 3 a su lado (hacia el centro de la pantalla). Un botón
## pequeño en la esquina pasa de página. Cada uno se puede mover en el editor.
const SKILL_R := 34.0
const SKILL_ROW := 5
const SKILL_GAP := 84.0               # separación entre botones morados (antes 68: casi se tocaban)

func skill_bar_count() -> int:
	return 8

func skill_pages() -> int:
	return int(ceil(float(skill_bar.size()) / float(skill_bar_count())))

func skill_chip_center(k: int) -> Vector2:
	var s := _s()
	var sc := _ring_center()
	var side := -1.0 if not Settings.left_handed else 1.0
	var def: Vector2
	if k < SKILL_ROW:
		# Fila abajo, a la izquierda del anillo dorado (la parte baja central estaba vacía)
		def = sc + Vector2(side * SKILL_GAP * float(SKILL_ROW - k), 198.0) * s
	else:
		def = sc + Vector2(side * 236.0, float(k - SKILL_ROW - 1) * SKILL_GAP) * s
	return _lay("skill_%d" % k, def)

## Botón de página de los botones morados (en la esquina entre la fila y la columna).
func skill_arrow_center(_d := 1) -> Vector2:
	var s := _s()
	var side := -1.0 if not Settings.left_handed else 1.0
	return _lay("skill_page", _ring_center() + Vector2(side * (SKILL_GAP * float(SKILL_ROW) + 72.0), 198.0) * s)

const SKILL_PAGE_R := 24.0

## Índice en SKILL_BAR del hueco visible k (-1 si está vacío en la última página).
func skill_index(k: int) -> int:
	var i := skill_page * skill_bar_count() + k
	return i if i < skill_bar.size() else -1

## Qué hay bajo el dedo: {"chip": índice en la lista} o {"arrow": 1} (página); {} si nada.
func skill_bar_at(p: Vector2) -> Dictionary:
	if not salto_pages_enabled():
		return {}
	var s := _s()
	if p.distance_to(skill_arrow_center()) < SKILL_PAGE_R * 1.15 * s:
		return {"arrow": 1}
	for k in skill_bar_count():
		if p.distance_to(skill_chip_center(k)) < SKILL_R * 1.1 * s:
			var i := skill_index(k)
			return {"chip": i} if i >= 0 else {}
	return {}

## Botón de la barra pulsado: un solo movimiento (los de parkour solo si el entorno lo permite).
func _skill_bar_press(i: int) -> void:
	var b: Array = skill_bar[i]
	var nm := String(b[0])
	var bad := Color(1, 0.45, 0.4)
	_flash["skillbar_i"] = i
	_flash["skillbar_t"] = 0.3
	var ctx: Dictionary = _salto_opts().ctx
	match String(b[1]):
		"free":
			_toast("Hueco libre: aquí irá un movimiento nuevo", Color(1, 0.75, 0.4), "gold")
		"skill":
			const AIR_Q := {"roundoff": "rondada", "bhs": "flicflac", "cartwheel": "rueda"}
			if air_mode and AIR_Q.has(String(b[2])):
				# Pulsado en el aire (p. ej. durante un frontflip): sale en cuanto toca el suelo
				_pending.giro = GestureRecognizer._giro_result(AIR_Q[String(b[2])], -1 if _joy_vec.x < -0.3 else 1, {"air": true})
				_toast("%s…" % nm, Neon.PURPLE, "gold")
				return
			if air_mode:
				_toast("%s: solo en el suelo" % nm, bad, "gold")
				return
			_pending.skill = String(b[2])
			_recognized({"id": String(b[2]), "name": nm, "kind": "skill"}, "gold")
		"giro":
			# Movimiento que antes salía del morado (dive kong): ahora es su botón
			_pending.giro = GestureRecognizer._giro_result(String(b[2]), 1, {})
			_recognized({"id": String(b[2]), "name": nm, "kind": "skill"}, "gold")
		"kick":
			if not air_mode:
				_pending.jump_pressed = true
			_pending.kick = true
			_recognized({"id": "kick", "name": "GIRO 360°", "kind": "skill"}, "gold")
		"vault":
			_pending.vault_pressed = true
			if not ctx.is_empty() and not ctx.get("obstacle", false):
				_toast("VAULT: no hay obstáculo delante", bad, "gold")
		"roll":
			if not ctx.is_empty() and not ctx.get("roll", false):
				_toast("DIVE ROLL: ve corriendo o en el aire", bad, "gold")
				return
			_pending.action_pressed = true
			_recognized({"id": "roll", "name": nm, "kind": "skill"}, "gold")
		"pattern":
			var id := String(b[2])
			if id == "super_jump" and air_mode:
				_toast("%s: solo en el suelo" % nm, bad, "gold")
				return
			var res := GestureRecognizer._result(id, "parkour" if GestureRecognizer.NEEDS.has(id) else "pattern", 1.0,
				{"side": 1, "loops": 1, "twist": 1}, _salto_opts())
			res.name = nm
			_salto_execute(res, {})

## Hueco libre en el anillo de SALTO: botón apagado con un «+».
func _draw_free_slot(font: Font, s: float, c: Vector2, r: float, col: Color, hot: bool) -> void:
	Neon.disc(self, c, r, Color(Neon.NAVY, 0.55))
	Neon.ring(self, c, r, maxf(2.0, r * 0.07), Color(col, 0.75 if hot else 0.4))
	_draw_plus(c + Vector2(0, -r * 0.18), r * 0.3, Color(1, 1, 1, 0.45), s)
	_label(font, c + Vector2(0, r * 0.45), "LIBRE", 10.0 * s, Color(1, 1, 1, 0.5))

func _draw_plus(c: Vector2, h: float, col: Color, s: float) -> void:
	draw_line(c - Vector2(h, 0), c + Vector2(h, 0), col, 3.0 * s, true)
	draw_line(c - Vector2(0, h), c + Vector2(0, h), col, 3.0 * s, true)

## Rectángulo con esquinas redondeadas (relleno o solo borde).
func _round_rect(rect: Rect2, rad: float, col: Color, filled := true, width := 2.0) -> void:
	var pts := PackedVector2Array()
	var corners := [[rect.position + Vector2(rect.size.x - rad, rad), -PI * 0.5], [rect.end - Vector2(rad, rad), 0.0],
		[rect.position + Vector2(rad, rect.size.y - rad), PI * 0.5], [rect.position + Vector2(rad, rad), PI]]
	for cn in corners:
		for k in 7:
			var ang: float = float(cn[1]) + PI * 0.5 * float(k) / 6.0
			pts.append(cn[0] + Vector2(cos(ang), sin(ang)) * rad)
	if filled:
		draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		draw_polyline(pts, col, width, true)

func _draw_skill_bar(font: Font, s: float) -> void:
	var held := -1
	for fd in _fingers.values():
		if fd.role == "skillbar":
			held = int(fd.sector)
	var r := SKILL_R * s
	for k in skill_bar_count():
		var i := skill_index(k)
		var c := skill_chip_center(k)
		if i < 0:
			continue
		var b: Array = skill_bar[i]
		var hot: bool = held == i or (_flash.has("skillbar_t") and int(_flash.get("skillbar_i", -1)) == i)
		Neon.button(self, c, r, Neon.PURPLE, hot, 0.97)
		_defer_icon(func(ci: CanvasItem): Neon.trick_icon(ci, String(b[3]), c + Vector2(0, -r * 0.2), r * 0.5, Color(1, 1, 1, 0.97)))
		var nm := String(b[0])
		_label(font, c + Vector2(0, r * 0.5), nm, (9.0 if nm.length() > 8 else 10.0) * s, Color(1, 1, 1, 0.97))
	var pc := skill_arrow_center()
	var phot: bool = _flash.has("skill_arrow_t")
	Neon.button(self, pc, SKILL_PAGE_R * s, Neon.PURPLE.darkened(0.2), phot, 0.95)
	Neon._chevron(self, pc + Vector2(0, -4.0 * s), 9.0 * s, Vector2.RIGHT, Color.WHITE, 3.0 * s)
	_label(font, pc + Vector2(0, SKILL_PAGE_R * 0.55 * s), "%d/%d" % [skill_page + 1, skill_pages()], 9.0 * s, Color(1, 1, 1, 0.9))

## Accesos rápidos (botonera): columna a la izquierda si cabe sobre el joystick; si no, fila arriba.
const QUICK := [["MOVIMIENTOS", "list", "library"], ["PRÁCTICA", "hand", "training"], ["TUTORIAL", "star", "tutorial"], ["AJUSTES", "gear", "settings"], ["REAPARECER", "respawn", "respawn"]]
signal quick_action(id: String)
const QUICK_R := 27.0

## Modo gestos: MOVIMIENTOS y AJUSTES van en el menú de arriba y PRÁCTICA es el botón PARKOUR.
const QUICK_GESTURES := []          # tutorial y reaparecer: en el menú de pausa

func quick_items() -> Array:
	return QUICK_GESTURES if salto_pages_enabled() else QUICK

func quick_center(i: int) -> Vector2:
	var s := _s()
	var r := QUICK_R * s
	var joy_top := _joy_idle().y - JOY_R * s
	var y0 := 128.0 * s
	var step := 60.0 * s
	if y0 + step * float(quick_items().size() - 1) + r * 1.15 < joy_top - 8.0:
		return Vector2(_mirror(56.0 * s), y0 + step * float(i))
	return Vector2(_mirror(56.0 * s + float(i) * 80.0 * s), 130.0 * s)

func top_button_center(i: int) -> Vector2:
	var s := _s()
	return _lay("top_%d" % i, Vector2(_mirror(size.x - 135.0 * s - float(i) * 78.0 * s), 46.0 * s))

const TOP_R := 32.0

## MULTI: columna derecha, debajo de la pausa.
func multi_center() -> Vector2:
	return _lay("multi", Vector2(_mirror(size.x - 50.0 * _s()), 118.0 * _s()))

## -1 si no hay botón; TOP_BTNS.size() = MULTI.
func top_button_at(p: Vector2) -> int:
	if not salto_pages_enabled():
		return -1
	for i in TOP_BTNS.size():
		if p.distance_to(top_button_center(i)) < TOP_R * 1.05 * _s():
			return i
	if p.distance_to(multi_center()) < 31.0 * 1.08 * _s():
		return TOP_BTNS.size()
	return -1

func quick_at(p: Vector2) -> int:
	if not ring_enabled():
		return -1
	for i in quick_items().size():
		if p.distance_to(quick_center(i)) < QUICK_R * _s() * 1.15:
			return i
	return -1

func _draw_quick(font: Font, s: float, a: float) -> void:
	var al := clampf(a + 0.3, 0.45, 0.95)
	var items := quick_items()
	for i in items.size():
		var c := quick_center(i)
		var r := QUICK_R * s
		var hot: bool = int(_flash.get("quick", -1)) == i
		var qcols: Array[Color] = [Neon.GOLD, Neon.GREEN, Neon.CYAN, Neon.PURPLE, Neon.BLUE]
		Neon.button(self, c, r, qcols[i], hot, al)
		_defer_icon(func(ci: CanvasItem): Neon.icon(ci, items[i][1], c + Vector2(0, -r * 0.18), r * 0.38, Color(1, 1, 1, al)))
		if quick_center(1).x == quick_center(0).x:
			# Columna: el texto va a la derecha del botón (izquierda en modo zurdo)
			var fs := int(13.0 * s)
			var tw := font.get_string_size(items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var dx := r * 1.3 if not Settings.left_handed else -r * 1.3 - tw
			_label(font, c + Vector2(dx + tw * 0.5, 0), items[i][0], 13.0 * s, Color(1, 1, 1, al * 0.9))
		else:
			_label(font, c + Vector2(0, r * 0.5), items[i][0], 9.0 * s, Color(1, 1, 1, al))

## Joystick de movimiento en estilo neón (con las cuatro flechas).
func _draw_neon_joy(font: Font, s: float, a: float, base: Vector2, active: bool) -> void:
	var jr := JOY_R * s * (0.85 if salto_pages_enabled() else 1.0)
	var al := clampf(a + 0.35, 0.5, 1.0)
	# Base de la hoja: halo azul de neón, aro metálico azul con filo claro y fondo oscuro translúcido
	for k in 4:
		Neon.ring(self, base, jr * (1.03 + 0.035 * k), jr * 0.05, Color(0.2, 0.55, 1.0, (0.3 - 0.07 * k) * al))
	Neon.disc(self, base, jr, Color(0.04, 0.08, 0.2, 0.55 * al))
	Neon.disc(self, base, jr * 0.8, Color(0.08, 0.16, 0.36, 0.35 * al))
	Neon.ring(self, base, jr * 0.965, jr * 0.075, Color(0.1, 0.32, 0.8, 0.95 * al))
	Neon.ring(self, base, jr * 0.995, jr * 0.022, Color(0.62, 0.85, 1.0, 0.95 * al))
	Neon.ring(self, base, jr * 0.925, jr * 0.015, Color(0.02, 0.06, 0.18, 0.9 * al))
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		Neon._chevron(self, base + d * jr * 0.74 + Vector2(0, jr * 0.015), jr * 0.12, d, Color(0, 0, 0, 0.5 * al), jr * 0.065)
		Neon._chevron(self, base + d * jr * 0.74, jr * 0.12, d, Color(1, 1, 1, 0.95 * al), jr * 0.05)
	var knob := base + Vector2(_joy_vec.x, -_joy_vec.y) * jr * 0.8
	Neon.button(self, knob, 50.0 * s, Color(0.2, 0.5, 1.0), active, al)
	if _joy_vec.length() > 0.93:
		_label(font, base + Vector2(0, -jr - 26 * s), "SPRINT", 26 * s, Color(Neon.CYAN, al))

func _draw_ring_hint(font: Font, s: float) -> void:
	if _hint_time >= 9.0 or salto_pages_enabled():
		return
	var hc := Vector2(size.x * 0.5, size.y * 0.46)   # bajo el marcador, sin pisarlo
	var ha := clampf(1.0 - (_hint_time - 7.0) / 2.0, 0.0, 1.0)
	if salto_pages_enabled():
		_kit_hints(hc, s, ha, [["SALTO", "toca = salto · botones de alrededor y barra de abajo: un truco por botón (‹ › más)"],
			["MORADO", "tirabuzones (inclinar en el aire, círculos)"]])
		return
	_kit_hints(hc, s, ha, [["DESDE SALTO", "dibuja una dirección: cada página (botón dorado) tiene 8 movimientos"],
		["GIRO EN EL SUELO", "arriba rondada · abajo flic-flac · lado rueda · semicírculo macaco"],
		["MANTÉN EL DEDO", "sigue girando · en el aire, GIRO = tirabuzones"]])

## Rueda SALTO / MORTALES: centro SALTO y 4 zonas (ADELANTE, ATRÁS, LATERAL ← →).
func _draw_wheel(font: Font, s: float, a: float, white: Color, dark: Color, accent: Color) -> void:
	var jc := _jump_center()
	var r := _jump_radius()
	var held_sec := 99
	var core_held := false
	for f in _fingers.values():
		if f.role == "flipw":
			held_sec = f.sector
		elif f.role == "jump":
			core_held = true
	if held_sec == 99 and _flash.has("wheel"):
		held_sec = _flash.get("wheel_sec", 99)
	Neon.disc(self, jc, r, Color(dark, dark.a * 0.85))
	for sec in [2, -2, 0, 4]:
		var c := -deg_to_rad(sec * 45.0)
		var pts := PackedVector2Array()
		for i in 9:
			var ang := c + deg_to_rad(lerpf(-43.0, 43.0, i / 8.0))
			pts.append(jc + Vector2(cos(ang), sin(ang)) * r * 0.97)
		for i in 9:
			var ang := c + deg_to_rad(lerpf(43.0, -43.0, i / 8.0))
			pts.append(jc + Vector2(cos(ang), sin(ang)) * r * (WHEEL_CORE + 0.03))
		draw_colored_polygon(pts, accent if sec == held_sec else Color(1, 1, 1, a * 0.14))
		var d := sector_dir(sec)
		var lbl: String = WHEEL_LABELS[sec]
		_label(font, jc + Vector2(d.x, -d.y) * r * 0.71, lbl, (15.0 if sec % 4 == 0 else 17.0) * s, white)
	Neon.ring(self, jc, r, 4.0 * s, white)
	Neon.disc(self, jc, r * WHEEL_CORE, accent if (core_held or _flash.has("jump")) else Color(dark, minf(dark.a + 0.25, 1.0)))
	Neon.ring(self, jc, r * WHEEL_CORE, 3.0 * s, Color(white, white.a * 0.8))
	_label(font, jc, "SALTO", 20 * s, white)

## Joystick derecho de rotación: base con las 8 direcciones rotuladas y mando analógico.
func _draw_rot_stick(font: Font, s: float, a: float, white: Color, dark: Color, accent: Color) -> void:
	if salto_pages_enabled() and not giro_separate():
		return                                       # GIRO va dentro de SALTO
	var rc := _rot_center()
	var rr := _rot_radius()
	var finger := {}
	for f in _fingers.values():
		if f.role == "rot" or f.role == "twist":
			finger = f
	var base := rc
	if not finger.is_empty() and finger.has("origin"):
		base = finger.origin
	var neon := ring_enabled()
	var al := clampf(a + 0.35, 0.5, 1.0)
	if neon:
		Neon.disc(self, base, rr, Color(0.06, 0.03, 0.12, 0.5 * al))
		Neon.ring(self, base, rr, maxf(2.0, rr * 0.07), Color(Neon.PURPLE.darkened(0.55), 0.9 * al))
	else:
		Neon.disc(self, base, rr, Color(dark, dark.a * 0.85))
	# Joystick GIRO: mitades izquierda / derecha = sentido del tirabuzón (analógico).
	for side in [1, -1]:
		var hot: bool = not finger.is_empty() and _rot_vec.x * side > 0.35
		var c := 0.0 if side == 1 else PI
		var pts := PackedVector2Array()
		for i in 9:
			var ang := c + deg_to_rad(lerpf(-60.0, 60.0, i / 8.0))
			pts.append(base + Vector2(cos(ang), sin(ang)) * rr * 0.97)
		for i in 9:
			var ang := c + deg_to_rad(lerpf(60.0, -60.0, i / 8.0))
			pts.append(base + Vector2(cos(ang), sin(ang)) * rr * 0.7)
		var idle := Color(Neon.PURPLE, 0.16 * al) if neon else Color(1, 1, 1, a * 0.13)
		draw_colored_polygon(pts, (Color(Neon.PURPLE, 0.7 * al) if neon else accent) if hot else idle)
		if neon:
			Neon._curved_arrow(self, base, rr * 0.84, deg_to_rad(-35.0 if side == 1 else 215.0), deg_to_rad(35.0 if side == 1 else 145.0), Color(1, 1, 1, 0.85 * al), maxf(2.0, rr * 0.035))
		else:
			_label(font, base + Vector2(side * rr * 0.84, 0), "GIRO", 15 * s, white)
	if salto_pages_enabled():
		_draw_giro_bubble(font, s, base, rr, al)
		if not finger.is_empty() and finger.has("air_origin") and air_mode:
			_draw_twist_zones(font, s, finger.air_origin, al)
	elif ring_enabled() and not air_mode:
		# En el suelo el GIRO hace movimientos: ↑ rondada · ↓ flic-flac · ← → rueda ·
		# semicírculo desde arriba = macaco
		var la := clampf(a + 0.35, 0.5, 1.0)
		_pill(font, base + Vector2(0, -rr - 14 * s), "RONDADA", 14 * s, Neon.PURPLE, la)
		_pill(font, base + Vector2(0, rr + 14 * s), "FLIC-FLAC", 14 * s, Neon.PURPLE, la)
		_pill(font, base + Vector2(-rr - 30 * s, 0), "RUEDA", 13 * s, Neon.PURPLE, la)
		_pill(font, base + Vector2(rr + 30 * s, 0), "RUEDA", 13 * s, Neon.PURPLE, la)
		if not salto_pages_enabled():
			_pill(font, base + Vector2(rr * 0.78, -rr * 0.86), "MACACO arco", 11 * s, Neon.PURPLE, la)
	elif not salto_pages_enabled():
		_label(font, base + Vector2(0, -rr * 0.82), "¼ · ½ · 1", 14 * s, Color(1, 1, 1, white.a * 0.8))
	if not ring_enabled():
		_label(font, base + Vector2(0, rr + 18 * s), "suelo: soltar · mantener · arco", 13 * s, Color(1, 1, 1, white.a * 0.75))
	Neon.ring(self, base, rr, maxf(1.5, rr * 0.035) if neon else 3.0 * s, Color(Color(1, 1, 1).lerp(Neon.PURPLE, 0.35), 0.6 * al) if neon else Color(white, white.a * 0.8))
	# Mando (modo gestos: sigue al dedo dentro del joystick)
	var knob := base + Vector2(_rot_vec.x, -_rot_vec.y) * _rot_travel()
	if not finger.is_empty() and finger.role == "twist":
		knob = base + (finger.pos - base).limit_length(rr * 0.6)
	if neon:
		var kr := minf(50.0 * s, rr * 0.48)
		Neon.button(self, knob, kr, Neon.PURPLE, not finger.is_empty() or _flash.has("kick"), al)
		_defer_icon(func(ci: CanvasItem): Neon.icon(ci, "spin", knob + Vector2(0, -kr * 0.24), kr * 0.3, Color(1, 1, 1, al)))
		_label(font, knob + Vector2(0, kr * 0.4), "GIRO", kr * 0.3, Color(1, 1, 1, al))
	else:
		Neon.disc(self, knob, 50.0 * s, Color(1, 1, 1, a * (0.95 if not finger.is_empty() else 0.5)) if not _flash.has("kick") else accent)
		_label(font, knob, "GIRO", 17 * s, Color(0.1, 0.12, 0.15, 0.9))

## En el aire, con el dedo en GIRO: dónde empieza el modo TIRABUZÓN (marcas a los lados del punto
## donde apoyaste el dedo) y qué zona está activa.
func _draw_twist_zones(font: Font, s: float, o: Vector2, al: float) -> void:
	var tr := _rot_travel()
	var edge := tr * TrickSystem.TWIST_MODE_AT
	var deep := absf(_rot_vec.x) >= TrickSystem.TWIST_MODE_AT
	Neon.disc(self, o, 5.0 * s, Color(1, 1, 1, 0.6 * al))
	for sd in [-1.0, 1.0]:
		var x: float = o.x + sd * edge
		draw_line(Vector2(x, o.y - 26 * s), Vector2(x, o.y + 26 * s), Color(Neon.GOLD, 0.8 * al), 3.0 * s, true)
		draw_line(Vector2(o.x + sd * 8.0 * s, o.y), Vector2(x - sd * 6.0 * s, o.y), Color(1, 1, 1, 0.25 * al), 2.0 * s, true)
	var txt := "TIRABUZÓN" if deep else ("GIRO" if absf(_rot_vec.x) > TrickSystem.TWIST_DEAD else "")
	if txt != "":
		_pill(font, o + Vector2(0, -44 * s), txt, 15 * s, Neon.GOLD if deep else Neon.PURPLE, al, deep)

## Modo gestos: bocadillo encima del GIRO y estelas de giro a su alrededor (como en el diseño).
func _draw_giro_bubble(font: Font, s: float, base: Vector2, rr: float, al: float) -> void:
	# Compacto: solo una etiqueta pequeña encima (el joystick ocupa lo mínimo)
	_pill(font, base + Vector2(0, -rr - 13.0 * s), "TIRABUZONES", 11 * s, Neon.PURPLE, al)
	return
	var bw := 226.0 * s
	var bh := 52.0 * s
	var bc := base + Vector2(30.0 * s, -rr - bh * 0.5 - 22.0 * s)
	var rect := Rect2(bc - Vector2(bw, bh) * 0.5, Vector2(bw, bh))
	draw_rect(rect, Color(0.12, 0.05, 0.25, 0.9 * al))
	draw_rect(rect, Color(Neon.PURPLE, 0.95 * al), false, 2.0 * s)
	draw_colored_polygon(PackedVector2Array([bc + Vector2(-38 * s, bh * 0.5), bc + Vector2(-22 * s, bh * 0.5), bc + Vector2(-30 * s, bh * 0.5 + 10 * s)]), Color(Neon.PURPLE, 0.95 * al))
	_defer_icon(func(ci: CanvasItem): Neon.icon(ci, "spin", bc + Vector2(-bw * 0.5 + 24 * s, 0), 13 * s, Color(1, 1, 1, al)))
	_label(font, bc + Vector2(18 * s, -10 * s), "Arrastra para girar", 14 * s, Color(1, 1, 1, al))
	_label(font, bc + Vector2(18 * s, 11 * s), "en cualquier momento", 14 * s, Color(1, 1, 1, al))

## Cruceta en 8 sectores grandes (cuñas): cualquier punto del sector cuenta, no solo el círculo.
func _draw_pad(font: Font, s: float, a: float, white: Color, dark: Color, accent: Color) -> void:
	var pc := _pad_center()
	var pr := _pad_radius()
	var active_sec := 99
	for f in _fingers.values():
		if f.role == "pad":
			active_sec = f.sector
	Neon.disc(self, pc, pr, Color(dark, dark.a * 0.85))
	for sec in [0, 1, 2, 3, 4, -1, -2, -3]:
		var hot: bool = sec == active_sec or (_flash.has("sector") and _flash.sector == sec)
		# Cuña del sector (ángulo de pantalla: y hacia abajo)
		var half := (CARDINAL_HALF if sec % 2 == 0 else 45.0 - CARDINAL_HALF) - 2.0
		var a0 := -deg_to_rad(sec * 45.0) - deg_to_rad(half)
		var a1 := -deg_to_rad(sec * 45.0) + deg_to_rad(half)
		var pts := PackedVector2Array()
		var inner := pr * 0.3
		for i in 9:
			var ang := lerpf(a0, a1, i / 8.0)
			pts.append(pc + Vector2(cos(ang), sin(ang)) * pr * 0.97)
		for i in 9:
			var ang := lerpf(a1, a0, i / 8.0)
			pts.append(pc + Vector2(cos(ang), sin(ang)) * inner)
		draw_colored_polygon(pts, accent if hot else Color(1, 1, 1, a * 0.16))
		var d := sector_dir(sec)
		var lbl: String = PAD_LABELS[sec]
		var fs := (13.0 if lbl.length() > 5 else 16.0) if sec % 2 != 0 else (17.0 if lbl.length() > 5 else 20.0)
		_label(font, pc + Vector2(d.x, -d.y) * pr * 0.68, lbl, fs * s, white)
	Neon.ring(self, pc, pr, 3.0 * s, Color(white, white.a * 0.8))
	Neon.disc(self, pc, pr * 0.28, accent if _flash.has("kick") else Color(1, 1, 1, a * 0.22))
	_label(font, pc, "GIRO", 19 * s, Color(1, 1, 1, a + 0.25))

## Pistas con el estilo de la hoja: franja oscura de pincel, etiqueta en amarillo y texto en cursiva
func _kit_hints(c: Vector2, s: float, a: float, rows: Array) -> void:
	if a <= 0.0:
		return
	var fs := int(19 * s)
	var gap := 40.0 * s
	for i in rows.size():
		var key: String = rows[i][0]
		var rest: String = rows[i][1]
		var kw := KitUI.tw(key, fs, 800) + 14.0 * s
		var rw := KitUI.tw(rest, fs, 700)
		var w := minf(kw + rw + 44.0 * s, size.x - 40.0)
		var y := c.y + i * gap
		var r := Rect2(c.x - w * 0.5, y - fs * 0.95, w, fs * 1.55)
		KitUI.brush(self, r, Color(KitUI.INK, 0.82 * a))
		KitUI.brush(self, Rect2(r.position.x + 6.0 * s, r.position.y + 3.0 * s, kw + 10.0 * s, r.size.y - 6.0 * s), Color(KitUI.YEL, a))
		KitUI.txt(self, Vector2(r.position.x + 12.0 * s, y + fs * 0.32), key, fs, Color(KitUI.INK, a), 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		KitUI.txt(self, Vector2(r.position.x + kw + 26.0 * s, y + fs * 0.32), rest, fs, Color(KitUI.WHITE, a), 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)

func _label(font: Font, center: Vector2, text: String, fsize: float, color: Color) -> void:
	if _drawing:
		_text_q.append([font, center, text, fsize, color])   # (se dibuja en la capa de textos)
		return
	_label_on(self, font, center, text, fsize, color)

func _label_on(ci: CanvasItem, font: Font, center: Vector2, text: String, fsize: float, color: Color, pass_i := -1) -> void:
	# Rótulos de botón más grandes y gruesos, como en la hoja de estilo (la letra condensada cabe)
	var fs := int(fsize * (1.42 if fsize < 16.0 * _s() else 1.0))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	if pass_i == 0:
		# (mismo grosor que el contorno: misma textura de letras, se dibujan juntos)
		ci.draw_string_outline(font, center + Vector2(-w * 0.5, fs * 0.35 + maxf(1.5, fs * 0.08)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.2)), Color(0, 0, 0, color.a * 0.5))
		return
	if pass_i == 1:
		ci.draw_string_outline(font, center + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.2)), Color(0.03, 0.02, 0.06, color.a * 0.85))
		return
	if pass_i == 2:
		ci.draw_string(font, center + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
		return
	ci.draw_string_outline(font, center + Vector2(-w * 0.5, fs * 0.35 + maxf(1.0, fs * 0.06)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(fs * 0.26)), Color(0, 0, 0, color.a * 0.45))
	ci.draw_string_outline(font, center + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.2)), Color(0.03, 0.02, 0.06, color.a * 0.85))
	ci.draw_string(font, center + Vector2(-w * 0.5, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


# ---------------------------------------------------------------- editor de controles

## EDITOR DE CONTROLES (modo gestos): arrastrar cualquier botón o joystick lo mueve; tocar un
## botón de truco o un hueco de la barra abre la lista para elegir qué movimiento lleva (se
## intercambia con el botón que lo tenía, así ningún movimiento se pierde). TAMAÑO − / + cambia
## el tamaño de todos, RESTABLECER vuelve al diseño de serie y LISTO guarda.
var edit_mode := false
var _edit_pick := {}                      # lista abierta: {"kind": "flip"/"bar", "slot": i}
signal edit_finished
const EDIT_BTNS := [["LISTO", "done"], ["TAMAÑO −", "smaller"], ["TAMAÑO +", "bigger"], ["RESTABLECER", "reset"]]

func start_edit() -> void:
	edit_mode = true
	menu_open = false
	_fingers.clear()
	_joy_vec = Vector2.ZERO
	_rot_vec = Vector2.ZERO
	_edit_pick = {}
	queue_redraw()

func end_edit() -> void:
	edit_mode = false
	_edit_pick = {}
	_fingers.clear()
	Settings.save_settings()
	edit_finished.emit()
	queue_redraw()

## Elementos que se pueden mover: [id, centro, radio de toque]
func edit_items() -> Array:
	var s := _s()
	var it := []
	for i in FLIP_BTNS.size():
		it.append(["flip_%d" % i, flip_button_center(i), FLIP_R * s])
	if giro_separate():
		it.append(["giro", _rot_center(), _rot_radius()])
	it.append_array([["salto", _jump_center(), _jump_radius()],
		["joy", _joy_idle(), JOY_R * s * 0.85], ["agarrar", _park_center(1), PARK_R * s],
		["multi", multi_center(), 31.0 * s], ["unpie", one_foot_center(), FLIP_R * s], ["menu", menu_toggle_center(), MENU_R * s]])
	for i in TOP_BTNS.size():
		it.append(["top_%d" % i, top_button_center(i), TOP_R * s])
	for k in skill_bar_count():
		it.append(["skill_%d" % k, skill_chip_center(k), SKILL_R * s])
	it.append(["skill_page", skill_arrow_center(), SKILL_PAGE_R * s])
	return it

func edit_button_rect(i: int) -> Rect2:
	var s := _s()
	var w := 150.0 * s
	var h := 46.0 * s
	var total := float(EDIT_BTNS.size()) * w + float(EDIT_BTNS.size() - 1) * 12.0 * s
	return Rect2(Vector2(size.x * 0.5 - total * 0.5 + float(i) * (w + 12.0 * s), 70.0 * s), Vector2(w, h))

## Opciones de la lista abierta: [rótulo, id]
func edit_pick_options() -> Array:
	var out := []
	if _edit_pick.get("kind", "") == "flip":
		for m in FLIP_BTNS:
			out.append([String(m[0]).replace("\n", " "), flip_move_id(m)])
	elif _edit_pick.get("kind", "") == "bar":
		for m in SKILL_BAR:
			out.append([String(m[0]), bar_move_id(m)])
	return out

func edit_pick_rect(k: int) -> Rect2:
	var s := _s()
	var cols := 4
	var w := 190.0 * s
	var h := 50.0 * s
	var n := edit_pick_options().size()
	var rows := int(ceil(float(n) / float(cols)))
	var total := Vector2(float(cols) * w + float(cols - 1) * 10.0 * s, float(rows) * h + float(rows - 1) * 10.0 * s)
	var o := size * 0.5 - total * 0.5 + Vector2(0, 20.0 * s)
	return Rect2(o + Vector2(float(k % cols) * (w + 10.0 * s), float(k / cols) * (h + 10.0 * s)), Vector2(w, h))

## Asigna el movimiento `id` al hueco abierto (intercambiándolo con el botón que lo tenía).
func edit_assign(id: String) -> void:
	var kind := String(_edit_pick.get("kind", ""))
	var slot := int(_edit_pick.get("slot", -1))
	if kind == "flip":
		var cur := []
		for b in flip_btns:
			cur.append(flip_move_id(b))
		var j := cur.find(id)
		if slot >= 0 and j >= 0:
			var t = cur[slot]; cur[slot] = cur[j]; cur[j] = t
		Settings.ui_flip = cur
	elif kind == "bar":
		var curb := []
		for b in skill_bar:
			curb.append(bar_move_id(b))
		var jb := curb.find(id)
		if slot >= 0 and jb >= 0:
			var tb = curb[slot]; curb[slot] = curb[jb]; curb[jb] = tb
		elif slot >= 0 and slot < curb.size():
			curb[slot] = id                     # movimiento que no estaba en la barra: ocupa el hueco
		Settings.ui_bar = curb
	rebuild_moves()
	_edit_pick = {}
	queue_redraw()

func _edit_touch(e: InputEventScreenTouch) -> void:
	var p := e.position
	if e.pressed:
		if not _edit_pick.is_empty():
			var opts := edit_pick_options()
			for k in opts.size():
				if edit_pick_rect(k).has_point(p):
					edit_assign(String(opts[k][1]))
					return
			_edit_pick = {}
			queue_redraw()
			return
		for i in EDIT_BTNS.size():
			if edit_button_rect(i).has_point(p):
				match String(EDIT_BTNS[i][1]):
					"done": end_edit()
					"smaller": Settings.control_scale = clampf(Settings.control_scale - 0.05, 0.6, 1.5)
					"bigger": Settings.control_scale = clampf(Settings.control_scale + 0.05, 0.6, 1.5)
					"reset":
						Settings.ui_layout = {}
						Settings.ui_flip = []
						Settings.ui_bar = []
						Settings.control_scale = 1.0
						rebuild_moves()
				queue_redraw()
				return
		# El más cercano al dedo (en proporción a su tamaño): un botón pequeño encima de uno
		# grande (los morados junto a SALTO o GIRO) se puede coger siempre
		var hit := {}
		var best := INF
		for it in edit_items():
			var q := p.distance_to(it[1]) / maxf(float(it[2]), 1.0)
			if q < 1.1 and q < best:
				best = q
				hit = {"id": it[0], "c": it[1]}
		if hit.is_empty():
			return
		_fingers[e.index] = {"role": "edit", "id": hit.id, "off": (hit.c as Vector2) - p, "start": p, "moved": false,
			"chip": hit.get("chip", -1)}
	else:
		var f: Dictionary = _fingers.get(e.index, {})
		_fingers.erase(e.index)
		if f.is_empty() or f.get("moved", false):
			queue_redraw()
			return
		var id := String(f.id)
		if id.begins_with("flip_"):
			_edit_pick = {"kind": "flip", "slot": int(id.substr(5))}
		elif id.begins_with("skill_") and id != "skill_page":
			var si := skill_index(int(id.substr(6)))
			if si >= 0:
				_edit_pick = {"kind": "bar", "slot": si}
		elif id == "skill_page":
			skill_page = posmod(skill_page + 1, skill_pages())
		queue_redraw()

func _edit_drag(e: InputEventScreenDrag) -> void:
	var f: Dictionary = _fingers.get(e.index, {})
	if f.is_empty() or f.get("role", "") != "edit":
		return
	if e.position.distance_to(f.start) > 12.0 * _s():
		f.moved = true
	if not f.moved:
		return
	var c: Vector2 = e.position + (f.off as Vector2)
	var m := 30.0 * _s()
	c = Vector2(clampf(c.x, m, size.x - m), clampf(c.y, m, size.y - m))
	Settings.ui_layout[String(f.id)] = [c.x / size.x, c.y / size.y]
	queue_redraw()

func _draw_editor() -> void:
	var s := _s()
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.28))
	_label(font, Vector2(size.x * 0.5, 38.0 * s), "EDITAR CONTROLES · arrastra para mover · toca un truco o la barra para cambiar su movimiento", 15.0 * s, Color(1, 1, 1, 0.95))
	for it in edit_items():
		var c: Vector2 = it[1]
		var r: float = it[2]
		for k in 16:
			var a0 := TAU * float(k) / 16.0
			draw_arc(c, r * 1.12, a0, a0 + TAU / 32.0, 4, Color(1, 1, 1, 0.9), 2.0 * s, true)
	for i in EDIT_BTNS.size():
		var r := edit_button_rect(i)
		Neon.panel_button(self, r, 12.0 * s, Neon.GREEN if i == 0 else Neon.PURPLE, false, 0.97)
		_label(font, r.get_center() + Vector2(0, 5.0 * s), String(EDIT_BTNS[i][0]), 15.0 * s, Color.WHITE)
	if _edit_pick.is_empty():
		return
	var opts := edit_pick_options()
	var r0 := edit_pick_rect(0)
	var r1 := edit_pick_rect(opts.size() - 1)
	var panel := Rect2(r0.position, Vector2(edit_pick_rect(mini(3, opts.size() - 1)).end.x - r0.position.x, r1.end.y - r0.position.y)).grow(16.0 * s)
	_round_rect(panel, 16.0 * s, Color(0.05, 0.05, 0.1, 0.92))
	_label(font, Vector2(panel.get_center().x, panel.position.y - 12.0 * s), "Elige el movimiento para este botón", 16.0 * s, Color.WHITE)
	var cur_id := ""
	var slot := int(_edit_pick.get("slot", -1))
	if _edit_pick.kind == "flip" and slot >= 0:
		cur_id = flip_move_id(flip_btns[slot])
	elif _edit_pick.kind == "bar" and slot >= 0 and slot < skill_bar.size():
		cur_id = bar_move_id(skill_bar[slot])
	for k in opts.size():
		var r := edit_pick_rect(k)
		Neon.panel_button(self, r, 10.0 * s, Neon.GOLD if String(opts[k][1]) == cur_id else Neon.PURPLE, false, 0.97)
		_label(font, r.get_center() + Vector2(0, 5.0 * s), String(opts[k][0]), 14.0 * s, Color.WHITE)
