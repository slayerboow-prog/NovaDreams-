class_name Duelo
extends CanvasLayer
## DUELO CINEMATOGRÁFICO POR GESTOS. El rival ataca y la pantalla pide un trazo (deslizar a un lado, medio círculo, círculo
## entero, pulsar muchas veces); si se dibuja a tiempo, el atleta esquiva o golpea; si no, encaja el golpe. No añade
## botones: mientras dura, el mando normal se oculta y toda la pantalla lee el dedo.
##   var rival := Luchador.crea(game, "saqueador")              # en la carga
##   var d := Duelo.lanza(game, rival, Duelo.GUION_CORTO)        # empieza donde está el jugador, mirando a donde mira
##   d.fin.connect(func(gana): ...)                              # el rival vencido se queda en el suelo (rival.visible lo decide quien llama)

signal fin(gana: bool)
signal paso_resuelto(i: int, bien: bool)

## t: "esquiva" (ataca él), "golpea" / "remata" (atacas tú), "machaca" (pulsar n veces).
## g: gesto pedido · ataque/clip: la toma · en: segundo de la toma en que llega el golpe (medidos sobre las capturas)
## d: metros entre los dos · giro: grados a su derecha a los que la toma pega (la patada giratoria pega de lado, a la altura de la cabeza)
const GUION_CORTO := [
	{"t": "esquiva", "g": "izq", "ataque": "punch_cross", "en": 0.57, "d": 0.9},
	{"t": "golpea", "g": "der", "clip": "punch_cross", "en": 0.57, "dano": "hit_head", "d": 0.9},
	{"t": "esquiva", "g": "abajo", "ataque": "kick_roundhouse", "en": 0.38},
	{"t": "golpea", "g": "semi", "clip": "kick_roundhouse", "en": 0.38, "dano": "idle_shield_break"},
	{"t": "machaca", "n": 8, "plazo": 3.4, "d": 0.8},
	{"t": "remata", "g": "circulo", "clip": "kick_spin", "en": 0.57, "d": 1.12, "giro": 74.0},
]
const ESQUIVAS := {"izq": "dodge_left_rm", "der": "dodge_right_rm", "abajo": "dodge_back_rm", "arriba": "dodge_back_rm"}
const TEXTOS := {"izq": "DESLIZA A LA IZQUIERDA", "der": "DESLIZA A LA DERECHA", "arriba": "DESLIZA ARRIBA", "abajo": "DESLIZA ABAJO",
	"semi": "MEDIO CÍRCULO", "circulo": "CÍRCULO COMPLETO", "toque": "¡PULSA RÁPIDO!"}
const DIST := 0.78                       # metros entre los dos si el paso no dice otra cosa («d»): medido para que el golpe llegue al cuerpo
const GUARDIA := 1.3                     # en guardia, entre golpe y golpe, se miden a esta distancia; quien pega entra
const LENTO := 0.2                       # el tiempo, mientras se decide una esquiva
const AVISO := 0.34                      # s de toma antes del golpe en que se frena el tiempo
const PLAZO := 2.6                       # s reales para dibujar un ataque
const VIDAS := 3

var game: Node
var rival: Luchador
var pasos: Array = GUION_CORTO
var vidas := VIDAS
var lector: GestoLector
var activo := false
var gana := false
var _h: HumanModel
var _yo: Actuacion
var _cam: Camera3D
var _luz: OmniLight3D
var _mando_antes := Callable()
var _i := -1
var _fase := ""
var _reloj := 0.0
var _plazo := 0.0
var _n := 0
var _bien := false
var _pint: Control
var _temblor := 0.0
var _rojo := 0.0
var _blanco := 0.0
var _chispa := Vector2.ZERO
var _chispa_t := 9.0
var _aviso := ""
var _aviso_t := 9.0
var _late := 0.0
var _lento_fin := 0.45
var _eje := Vector3.FORWARD             # del jugador hacia el rival

static func lanza(g: Node, r: Luchador, guion: Array = GUION_CORTO, op := {}) -> Duelo:
	var d := Duelo.new()
	d.game = g
	d.rival = r
	d.pasos = guion
	d.vidas = int(op.get("vidas", VIDAS))
	d.layer = 8
	g.add_child(d)
	d._empieza(op)
	return d

func _empieza(op: Dictionary) -> void:
	var p: PlayerController = game.player
	_h = game.rig.human
	if _h.acto == null: _h.acto = Actuacion.new()
	_yo = _h.acto
	var mira: Vector3 = op.get("mira", p.facing)
	mira.y = 0.0
	_eje = mira.normalized() if mira.length() > 0.01 else Vector3.FORWARD
	var aqui: Vector3 = op.get("sitio", p.global_position)
	_mando_antes = game.router.scripted
	game.router.scripted = _quieto
	p.velocity = Vector3.ZERO
	game.ui.show_hud(false)
	_yo.pon("fighting_idle", aqui, _eje, 0.3)
	rival.planta(aqui + _eje * GUARDIA, -_eje)
	_cam = Camera3D.new()
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.fov = 48.0
	_cam.cull_mask = game.camera.cam.cull_mask | Luchador.CAPA
	add_child(_cam)
	_luz = OmniLight3D.new()
	_luz.shadow_enabled = false
	_luz.omni_range = 14.0
	_luz.omni_attenuation = 0.5
	_luz.light_energy = 1.3
	_luz.light_specular = 0.25
	_luz.light_color = Color(1.0, 0.94, 0.86)
	_luz.light_cull_mask = 2
	_luz.position = Vector3(0.8, 0.5, 0.2)
	_cam.add_child(_luz)
	_toma = "cara"
	_cam.global_transform = _plano()[0]
	_cam.make_current()
	_pint = Control.new()
	_pint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pint.draw.connect(_dibuja)
	add_child(_pint)
	lector = GestoLector.new()
	add_child(lector)
	lector.gesto.connect(_gesto)
	activo = true
	_dice(rival.nombre, 0.0)
	_fase = "intro"
	_reloj = 0.0

func _quieto(i: InputIntent, _f: int) -> void:
	i.move = Vector2.ZERO
	i.jump_pressed = false
	i.jump_held = false
	i.flick = Vector2.ZERO
	i.sprint = false

func _mio() -> Vector3:
	return _yo.sitio_ahora()

## LOS PLANOS. Mientras se pide un trazo manda siempre «hombro» (por encima del hombro derecho del atleta: su izquierda
## es la izquierda de la pantalla, así deslizar a un lado es esquivar a ese lado). El resto son cortes de montaje:
## «cara» presenta al rival, «perfil» enseña el golpe de lado, «esquiva» abre el plano bajo, «bajo» es el contrapicado
## del remate, «vuelo» sigue al rival derribado y «heroe» rodea al atleta en la victoria.
var _toma := "hombro"
var _toma_t := 0.0
var _corte := true
func _pon_toma(n: String, corte := true) -> void:
	if n == _toma: return
	_toma = n
	_toma_t = 0.0
	_corte = _corte or corte

func _plano() -> Array:
	var a := _mio()
	var b := rival.sitio()
	var d := b - a
	d.y = 0.0
	var largo := maxf(d.length(), 0.5)
	var e := d / largo if _toma != "vuelo" and _toma != "heroe" else _eje
	var lado := e.cross(Vector3.UP)
	var arr := Vector3.UP
	var medio := a.lerp(b, 0.5)
	var pos: Vector3
	var mira: Vector3
	var fov := 48.0
	match _toma:
		"cara":
			pos = a - e * 0.55 + lado * 0.62 + arr * 1.58
			mira = b + arr * 1.5
			fov = lerpf(27.0, 31.0, clampf(_toma_t / 1.4, 0.0, 1.0))
		"perfil":
			pos = medio + lado * (2.5 - 0.25 * clampf(_toma_t, 0.0, 1.0)) + arr * 1.2
			mira = medio + arr * 1.18
			fov = 40.0
		"esquiva":
			pos = medio - e * 0.9 + lado * 3.1 + arr * 0.75
			mira = a + arr * 0.95
			fov = 46.0
		"bajo":
			pos = b + e * 1.25 + lado * 2.3 + arr * 0.42          # de lado: la espalda del rival no tapa la patada
			mira = a.lerp(b, 0.5) + arr * 1.25
			fov = 52.0
		"vuelo":
			pos = a + e * 1.2 + lado * 3.3 + arr * 0.9
			mira = rival.hueso("pelvis").lerp(a + arr, 0.25)
			fov = 44.0
		"heroe":
			var frente := _yo.rumbo_ahora()                      # de cara: rodea al atleta empezando por delante
			var th := -0.55 + _toma_t * 0.4
			pos = a + (frente * cos(th) + frente.cross(Vector3.UP) * sin(th)) * 2.4 + arr * 0.62
			mira = a + arr * 1.22
			fov = 44.0
		_:
			pos = a - e * (1.75 + largo * 0.4) + lado * 2.25 + arr * 1.58
			mira = medio + e * 0.55 + arr * 1.08          # los dos quedan a la izquierda del cuadro: a la derecha va lo que se pide
	var q: Dictionary = game.get_viewport().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mira, pos, 1))
	if not q.is_empty(): pos = (q.position as Vector3).lerp(mira, 0.12)      # una pared detrás: la cámara se acerca
	return [Transform3D(Basis.looking_at((mira - pos).normalized(), Vector3.UP), pos), fov]

func _dice(t: String, _d: float) -> void:
	_aviso = t
	_aviso_t = 0.0

## Antes de cada intercambio: el rival se planta delante otra vez (un paso corto en guardia) y los dos se encaran.
func _recoloca() -> void:
	var a := _mio()
	var d := rival.sitio() - a
	d.y = 0.0
	_eje = d.normalized() if d.length() > 0.05 else _eje
	_yo.pon("fighting_idle", a, _eje, 0.28)
	rival.actua("fighting_idle", a + _eje * GUARDIA, -_eje, 0.32)

func _sig() -> void:
	_i += 1
	_n = 0
	_bien = false
	if _i >= pasos.size():
		_acaba(true)
		return
	_recoloca()
	_pon_toma("hombro")
	_fase = "prep"
	_reloj = 0.0

func paso() -> Dictionary:
	return pasos[_i] if _i >= 0 and _i < pasos.size() else {}

func pide() -> String:
	if _fase != "pide" and _fase != "amenaza": return ""
	var p := paso()
	return "toque" if p.t == "machaca" else String(p.g)

func _gesto(g: String) -> void:
	if not activo: return
	var p := paso()
	if _fase == "amenaza":
		if g == p.g: _esquiva(p)
		elif g != "toque": _encaja("hit_head")                # trazo equivocado: se lo come
	elif _fase == "pide":
		if p.t == "machaca":
			if g == "toque": _machaca(p)
		elif g == p.g: _ataca(p)
		elif g != "toque": _contra()

func _esquiva(p: Dictionary) -> void:
	Engine.time_scale = 1.0
	_bien = true
	_yo.pon(ESQUIVAS.get(p.g, "dodge_back_rm"), null, null, 0.08)
	_suena("jump", 0.7, 1.25)
	_dice("ESQUIVADO", 0.0)
	_pon_toma("esquiva")
	_fase = "resuelve"
	_plazo = 0.95
	_reloj = 0.0
	paso_resuelto.emit(_i, true)

func _encaja(clip: String) -> void:
	Engine.time_scale = 1.0
	_lento_fin = 0.45
	vidas -= 1
	_yo.pon(clip, null, null, 0.05)
	_pon_toma("perfil")
	_temblor = 1.0
	_rojo = 1.0
	_suena("land", 1.0, 0.8)
	_dice("GOLPE RECIBIDO", 0.0)
	_fase = "resuelve"
	_plazo = 0.8
	_reloj = 0.0
	paso_resuelto.emit(_i, false)

func _ataca(p: Dictionary) -> void:
	_bien = true
	if p.t == "remata": _pon_toma("bajo")
	_yo.pon(p.clip, rival.sitio() - _eje * float(p.get("d", DIST)), _eje.rotated(Vector3.UP, deg_to_rad(float(p.get("giro", 0.0)))), 0.16)
	_fase = "ataca"
	_reloj = 0.0

## No se dibujó a tiempo (o mal): el rival aprovecha.
func _contra() -> void:
	rival.actua("fighting_right_jab", _mio() + _eje * 0.82, -_eje, 0.14)
	_fase = "contra"
	_reloj = 0.0

func _machaca(p: Dictionary) -> void:
	_n += 1
	_yo.pon("fighting_left_jab" if _n % 2 == 1 else "fighting_right_jab", rival.sitio() - _eje * float(p.get("d", 0.8)) if _n == 1 else null, null, 0.1 if _n == 1 else 0.06)
	_yo.ritmo = 1.9
	rival.actua("hit_chest", null, null, 0.05)
	_temblor = maxf(_temblor, 0.35)
	_late = 1.0
	_impacto(0.5)
	if _n >= int(p.n):
		_yo.ritmo = 1.0
		_bien = true
		rival.actua("idle_shield_break", null, null, 0.1)
		_dice("GUARDIA ROTA", 0.0)
		_fase = "resuelve"
		_plazo = 0.9
		_reloj = 0.0
		paso_resuelto.emit(_i, true)

func _impacto(fuerza: float) -> void:
	_temblor = maxf(_temblor, fuerza)
	_blanco = maxf(_blanco, fuerza * 0.5)
	_chispa = _cam.unproject_position(rival.hueso("spine_03"))
	_chispa_t = 0.0
	_suena("slap", 1.0, 0.7)
	_suena("land", fuerza, 1.1)

func _suena(n: String, vol: float, tono: float) -> void:
	var f := game.get_node_or_null("Feedback")
	if f != null: f.play(n, vol, tono)

func _process(dt: float) -> void:
	if not activo: return
	var real := dt / maxf(Engine.time_scale, 0.05)
	_reloj += real
	_aviso_t += real
	_chispa_t += real
	_temblor = move_toward(_temblor, 0.0, real * 3.2)
	_rojo = move_toward(_rojo, 0.0, real * 1.8)
	_blanco = move_toward(_blanco, 0.0, real * 5.0)
	_late = move_toward(_late, 0.0, real * 6.0)
	var p := paso()
	match _fase:
		"intro":
			if _reloj >= 1.5: _sig()
		"prep":
			if _reloj >= 0.5:
				if p.t == "esquiva":
					rival.actua(p.ataque, _mio() + _eje * float(p.get("d", DIST)), -_eje, 0.16)
					_fase = "amenaza"
				else:
					_fase = "pide"
					_plazo = float(p.get("plazo", PLAZO))
				_reloj = 0.0
		"amenaza":
			var t := rival.acto.t
			if t >= float(p.en) - AVISO: Engine.time_scale = LENTO
			if t >= float(p.en): _encaja("hit_head")
		"pide":
			if _reloj >= _plazo: _contra()
		"contra":
			if rival.acto.t >= 0.38: _encaja("hit_chest")
		"ataca":
			if _yo.t >= float(p.en):
				var remate: bool = p.t == "remata"
				rival.actua("hit_knockback_rm" if remate else String(p.get("dano", "hit_head")), null, null, 0.05)
				_impacto(1.0 if remate else 0.7)
				Engine.time_scale = 0.22 if remate else 0.3          # el golpe se ve: un instante a cámara lenta
				_lento_fin = 0.85 if remate else 0.2
				if not remate: _pon_toma("perfil")
				_dice("¡DERRIBADO!" if remate else "IMPACTO", 0.0)
				_fase = "resuelve"
				_plazo = 2.4 if remate else maxf(_yo.dura() - float(p.en), 0.55)
				_reloj = 0.0
				paso_resuelto.emit(_i, true)
		"resuelve":
			if _reloj >= _lento_fin and Engine.time_scale < 1.0:
				Engine.time_scale = 1.0
				if paso().get("t", "") == "remata" and _bien: _pon_toma("vuelo")
			if _reloj >= _plazo:
				_yo.ritmo = 1.0
				if vidas <= 0: _cae()
				else: _sig()
		"cae":
			if _reloj >= 2.3: _acaba(false)
		"gana":
			if _reloj >= 2.6: _cierra()
	# cámara
	_toma_t += real
	var pl := _plano()
	var q: Transform3D = pl[0]
	var k := 1.0 if _corte else 1.0 - exp(-real * 5.0)
	_corte = false
	_cam.global_position = _cam.global_position.lerp(q.origin, k)
	_cam.global_transform.basis = _cam.global_transform.basis.orthonormalized().slerp(q.basis, k)
	_cam.fov = lerpf(_cam.fov, float(pl[1]), k)
	if _temblor > 0.0:
		var s := _temblor * _temblor * 0.06 * CameraDirector.fx()
		_cam.global_position += Vector3(sin(_reloj * 91.0), cos(_reloj * 77.0), sin(_reloj * 63.0)) * s
	_pint.queue_redraw()

func _cae() -> void:
	_yo.pon("hit_knockback_rm", null, null, 0.06)
	_dice("DERROTA", 0.0)
	_fase = "cae"
	_reloj = 0.0

func _acaba(victoria: bool) -> void:
	gana = victoria
	Engine.time_scale = 1.0
	if victoria:
		_pon_toma("heroe")
		_yo.pon("victory", null, null, 0.3)
		_dice("VICTORIA", 0.0)
		_fase = "gana"
		_reloj = 0.0
	else:
		_cierra()

## Devuelve el mando: el atleta queda donde acabó la pelea, mirando al rival, y la cámara vuelve detrás.
func _cierra() -> void:
	activo = false
	_fase = ""
	Engine.time_scale = 1.0
	var p: PlayerController = game.player
	var aqui := _mio()
	p.global_position = Vector3(aqui.x, p.global_position.y, aqui.z)
	p.velocity = Vector3.ZERO
	var d := rival.sitio() - aqui
	d.y = 0.0
	if d.length() > 0.05:
		p.facing = d.normalized()
		p.camera_yaw = atan2(-p.facing.x, -p.facing.z)
	_yo.para(0.3)
	if game.router.scripted == Callable(self, "_quieto"): game.router.scripted = _mando_antes
	game.ui.show_hud(true)
	game.camera.cam.make_current()
	game.camera.snap()
	lector.activo = false
	fin.emit(gana)
	queue_free()

# ------------------------------------------------------------------ lo que se ve

func _dibuja() -> void:
	var c := _pint
	var tam := c.get_viewport_rect().size
	var g := tam.y / 720.0
	if _rojo > 0.0: c.draw_rect(Rect2(Vector2.ZERO, tam), Color(0.8, 0.05, 0.03, 0.28 * _rojo))
	if _blanco > 0.0: c.draw_rect(Rect2(Vector2.ZERO, tam), Color(1, 1, 1, 0.22 * _blanco))
	# franjas de cine
	c.draw_rect(Rect2(0, 0, tam.x, 46 * g), Color(0, 0, 0, 0.85))
	c.draw_rect(Rect2(0, tam.y - 46 * g, tam.x, 46 * g), Color(0, 0, 0, 0.85))
	# el golpe: estrella de líneas en el punto de impacto
	if _chispa_t < 0.22:
		var a := 1.0 - _chispa_t / 0.22
		for j in 10:
			var v := Vector2.from_angle(j * TAU / 10.0 + 0.3)
			c.draw_line(_chispa + v * (20.0 + 90.0 * (1.0 - a)) * g, _chispa + v * (70.0 + 170.0 * (1.0 - a)) * g, Color(1.0, 0.93, 0.7, a), 5.0 * g * a + 1.0, true)
	# vidas (arriba a la izquierda) y avance del duelo (arriba a la derecha)
	var f := HudEstilo.recta(int(15 * g), 0.12, 700)
	c.draw_string(f, Vector2(34, 82) * g, "MÁXIMO", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * g), Color(1, 1, 1, 0.9))
	for j in VIDAS:
		var r := Rect2(Vector2(34 + j * 46, 92) * g, Vector2(38, 9) * g)
		c.draw_rect(r, Color(0.35, 0.9, 1.0) if j < vidas else Color(1, 1, 1, 0.16))
	var ancho := 230.0 * g
	var x0 := tam.x - 34 * g - ancho
	c.draw_string(f, Vector2(x0, 82 * g), rival.nombre, HORIZONTAL_ALIGNMENT_RIGHT, ancho, int(15 * g), Color(1, 1, 1, 0.9))
	c.draw_rect(Rect2(x0, 92 * g, ancho, 9 * g), Color(1, 1, 1, 0.16))
	var queda := 1.0 - float(clampi(_i + (1 if _fase == "resuelve" and _bien else 0), 0, pasos.size())) / maxf(pasos.size(), 1.0)
	c.draw_rect(Rect2(x0 + ancho * (1.0 - queda), 92 * g, ancho * queda, 9 * g), Color(1.0, 0.36, 0.22))
	# el aviso (ESQUIVADO, IMPACTO...)
	if _aviso_t < 1.1 and _aviso != "":
		var a := clampf(_aviso_t / 0.08, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.1, _aviso_t))
		var fa := HudEstilo.recta(int(30 * g), 0.14, 800)
		c.draw_string(fa, Vector2(0, 168 * g), _aviso, HORIZONTAL_ALIGNMENT_CENTER, tam.x, int(30 * g), Color(1, 1, 1, a))
	# lo que se pide
	var que := pide()
	if que == "": return
	var o := Vector2(tam.x * 0.77, tam.y * 0.56)
	var col := Color(1.0, 0.82, 0.3) if _fase == "amenaza" else Color(0.55, 0.9, 1.0)
	var r0 := (74.0 + 8.0 * _late) * g
	c.draw_circle(o, r0 + 16 * g, Color(0.02, 0.04, 0.08, 0.55))
	# el tiempo que queda: un aro que se va cerrando
	var resto := 1.0
	var p := paso()
	if _fase == "pide": resto = 1.0 - _reloj / maxf(_plazo, 0.01)
	else: resto = clampf((float(p.en) - rival.acto.t) / maxf(float(p.en), 0.01), 0.0, 1.0)
	c.draw_arc(o, r0 + 16 * g, -PI * 0.5, -PI * 0.5 + TAU * resto, 48, col, 5.0 * g, true)
	var gr := 9.0 * g
	match que:
		"izq", "der", "arriba", "abajo":
			var v: Vector2 = {"izq": Vector2.LEFT, "der": Vector2.RIGHT, "arriba": Vector2.UP, "abajo": Vector2.DOWN}[que]
			_flecha(c, o - v * 44 * g, o + v * 44 * g, col, gr)
		"semi":
			c.draw_arc(o + Vector2(0, 14 * g), 44 * g, PI, TAU, 24, col, gr, true)
			_punta(c, o + Vector2(44 * g, 14 * g), Vector2.DOWN, col, gr)
		"circulo":
			c.draw_arc(o, 44 * g, -PI * 0.5, PI * 1.32, 36, col, gr, true)
			_punta(c, o + Vector2.from_angle(PI * 1.32) * 44 * g, Vector2.from_angle(PI * 1.32 + PI * 0.5), col, gr)
		"toque":
			c.draw_circle(o, 22 * g, col)
			c.draw_arc(o, (36.0 + 10.0 * _late) * g, 0, TAU, 32, Color(col, 0.7), 4.0 * g, true)
			var n := int(p.n)
			for j in n:
				c.draw_rect(Rect2(o.x - n * 9.0 * g + j * 18.0 * g, o.y + 112 * g, 14 * g, 7 * g), col if j < _n else Color(1, 1, 1, 0.2))
	var ft := HudEstilo.recta(int(21 * g), 0.12, 800)
	c.draw_string(ft, Vector2(o.x - 220 * g, o.y - 112 * g), TEXTOS.get(que, ""), HORIZONTAL_ALIGNMENT_CENTER, 440 * g, int(21 * g), Color(1, 1, 1, 0.97))

func _flecha(c: Control, a: Vector2, b: Vector2, col: Color, gr: float) -> void:
	c.draw_line(a, b, col, gr, true)
	_punta(c, b, (b - a).normalized(), col, gr)

func _punta(c: Control, en: Vector2, v: Vector2, col: Color, gr: float) -> void:
	var l := v.orthogonal()
	c.draw_colored_polygon(PackedVector2Array([en + v * gr * 2.6, en + l * gr * 2.0, en - l * gr * 2.0]), col)
