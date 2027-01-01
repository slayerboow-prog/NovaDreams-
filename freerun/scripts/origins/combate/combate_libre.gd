class_name CombateLibre
extends Node
## EL COMBATE LIBRE DE ORIGINS: en tiempo real, sin turnos y sin cortar la partida. Corres, saltas y haces mortales como siempre, con la
## cámara de siempre, y además ATACAS A ESPADA (en el suelo y en el aire), ESQUIVAS y te FUSIONAS. Varios enemigos te rodean andando, pero ataca UNO cada vez y avisa antes.
##   var c := CombateLibre.empieza(run, [rival1, rival2], {"vida": 60.0}); c.fin.connect(func(gana): ...)
## Solo existe dentro de una misión de Origins (empieza() es la única puerta).
signal fin(gana: bool)
signal golpe_dado(id: String, a_quien: int)
signal esquivado(perfecto: bool)
signal tecnica(nombre: String)             # parada · finta · contra_parada · contra_finta · alza · giro

const LLEGA := 6.6                          # m: hasta dónde busca a quién pegar
const TIRON := 1.5                          # m: lo que se desliza dentro de la cadena
const ENTRA := 5.4                          # m: lo que se lanza en la entrada
const DE_ELLOS := ["directo", "zarpazo", "frontal", "reves", "mazazo"]
const DANO_DE := {"directo": 9.0, "zarpazo": 10.0, "frontal": 11.0, "reves": 10.0, "mazazo": 17.0}
const VIDA := 100.0
const FUSION_S := 14.0

static var activo: CombateLibre = null

class Enemigo:
	var l: Luchador
	var vida := 60.0
	var max_vida := 60.0
	var lenta := 1.0
	var estado := "acecha"                  # acecha · entra · ataca · encaja · tumbado · levanta · muerto
	var t := 0.0
	var sentido := 1.0                      # hacia dónde te rodea
	var ronda := 2.7                        # m a los que se queda
	var ficha := {}
	var id := ""
	var dado := false
	var aviso := 0.0
	var barrido := false
	var confuso := 0.0                      # s sin saber dónde estás, tras una finta
	var aturdido := 0.0                     # s vendido tras una parada
	var empujon := Vector3.ZERO
	var antes := Vector3.ZERO
	var vy := 0.0                           # volando: lo que sube o baja
	var tope := -1.0                        # altura a la que lo sostienen los cortes del aire (-1: ninguna)
	var cortado := -1                       # último corte que ya lo ha tocado

var run: OriginsRun
var game: Node
var ellos: Array[Enemigo] = []
var botones: BotonesCombate
var fx: EfectosCombate
var vida := VIDA
var estado := "libre"                       # libre · ataca · esquiva · encaja · caido · fin
var forma: FormaPoder
var cual_forma := 1                         # FormaPoder.ANCESTRAL
var energia := 0.0
var fusion_t := 0.0
var _yo: Actuacion
var _n := 0
var _n_t := 9.0
var _ficha := {}
var _id := ""
var _corte := -1                           # por qué tramo de corte va
var _sello := 0                            # número de serie de cada corte: a cada enemigo le toca una vez
var espada: EspadaMaterias
var _contra := 0.0                          # s que quedan para contraatacar
var _contra_de := ""
var _f_t := 0.0                             # la finta: reloj, de dónde sale y hacia qué lado rodea
var _f_ang := 0.0
var _f_r := 1.0
var _f_giro := -1.0
var _f_lado := 1.0
var _aereo := false                        # cortando en el aire: no cae hasta que acaba
var _alto := 0.0
var _piso := 0.0
var _vuelta := 0.0
var _sin := 9.0                            # s sin pegar
var _punta := Vector3.ZERO
var _corre := Vector3.ZERO                 # por dónde va la punta (para inclinar el destello)
var _desde_mortal := false
var _brillos: Array = []                   # [malla, material, edad]
var _brillo_i := 0
var _obj: Enemigo = null
var _paso := Vector3.ZERO
var _paso_dado := 0.0
var _rumbo_de := Vector3.FORWARD
var _rumbo_a := Vector3.FORWARD
var _cola := ""
var _cola_t := 0.0
var _turno := 0.9                           # s hasta el próximo ataque de alguno
var _ataca: Enemigo = null
var _para := 0.0                            # s reales de micro-pausa
var _lenta := 0.0                           # s reales de cámara lenta
var _extra := 1.0                           # el golpe tras una esquiva perfecta pega más
var _libre_t := 9.0
var _acaba := -1.0
var _azar := RandomNumberGenerator.new()
var _scripted_antes: Callable
var _mando_mio := false
var invulnerable := false                   # lo usan las pruebas

static func empieza(r: OriginsRun, rivales: Array, op := {}) -> CombateLibre:
	if r == null or r.game == null or r.game.in_menu or is_instance_valid(activo) or rivales.is_empty():
		return null
	var c := CombateLibre.new()
	c.run = r
	c.game = r.game
	c._azar.seed = int(op.get("semilla", 7))
	c.cual_forma = int(op.get("forma", 1))
	for i in rivales.size():
		var e := Enemigo.new()
		e.l = rivales[i]
		e.max_vida = float(op.get("vida", 110.0)); e.vida = e.max_vida
		e.sentido = 1.0 if i % 2 == 0 else -1.0
		e.ronda = 2.5 + 0.55 * i
		c.ellos.append(e)
	c.process_priority = 125
	c.process_physics_priority = -20
	r.game.add_child(c)
	activo = c
	return c

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var h = game.rig.human
	if h.acto == null: h.acto = Actuacion.new()
	_yo = h.acto
	botones = BotonesCombate.pon(self, game)
	botones.boton.connect(pide)
	fx = EfectosCombate.new()
	add_child(fx)
	fx._frente.light_energy = 0.0; fx._contra.light_energy = 0.0      # la luz, la del sitio
	espada = EspadaMaterias.pon(game)
	for i in 5:
		var q := QuadMesh.new(); q.size = Vector2(1, 1)
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/espada/impacto.gdshader"); m.render_priority = 6
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = m; mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.top_level = true
		add_child(mi); _brillos.append([mi, m, 1.0])
	if "charla" in run and is_instance_valid(run.charla):      # peleando no se charla: el cuadro taparía los botones. Al acabar sigue donde estaba
		_charla = run.charla
		_charla.visible = false; _charla.process_mode = Node.PROCESS_MODE_DISABLED
	var cam: Camera3D = game.camera.cam
	_capa_antes = cam.cull_mask
	cam.cull_mask |= Luchador.CAPA
	for e in ellos:
		var s := e.l.sitio()
		e.antes = s
		if not e.l.visible: e.l.planta(s, _hacia(s, _pos()))
		_acecha(e)
var _capa_antes := 0
var _charla: Node

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_suelta_mando()
	if is_instance_valid(game) and is_instance_valid(game.camera): game.camera.cam.cull_mask = _capa_antes
	if is_instance_valid(forma): forma.apaga()
	if is_instance_valid(_charla):
		_charla.visible = true; _charla.process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(escena): escena.queue_free()
	if is_instance_valid(espada): espada.queue_free()
	if activo == self: activo = null

func _pos() -> Vector3: return game.player.global_position
func _hacia(a: Vector3, b: Vector3) -> Vector3:
	var d := b - a; d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD
func _lejos(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func vivos() -> int: return ellos.filter(func(e: Enemigo) -> bool: return e.estado != "muerto").size()

# ------------------------------------------------------------------ el jugador
## Hacia dónde empuja la palanca, en el mundo
func _palanca() -> Vector3:
	var m: Vector2 = game.router.intent.move if not _mando_mio else _palanca_cruda
	var y: float = game.player.camera_yaw
	return Vector3(-sin(y), 0, -cos(y)) * m.y + Vector3(cos(y), 0, -sin(y)) * m.x
var _palanca_cruda := Vector2.ZERO

func _coge_mando() -> void:
	if _mando_mio: return
	_mando_mio = true
	_scripted_antes = game.router.scripted
	game.router.scripted = _quieto
func _suelta_mando() -> void:
	if not _mando_mio: return
	_mando_mio = false
	if is_instance_valid(game): game.router.scripted = _scripted_antes
## Mientras pega o esquiva, las piernas las lleva la toma: el mando solo se apunta
func _quieto(i: InputIntent, f: int) -> void:
	if _scripted_antes.is_valid(): _scripted_antes.call(i, f)
	_palanca_cruda = i.move
	if i.jump_pressed and estado == "ataca" and not _aereo and _yo.t > float((_ficha.cortes as Array)[-1][1]):      # ya ha cortado: el salto sale
		_queda_libre(0.10)
		return
	i.move = Vector2.ZERO; i.sprint = false; i.jump_pressed = false; i.jump_held = false; i.flick = Vector2.ZERO; i.action_pressed = false
	i.flip_press = 99; i.skill_request = ""; i.grab_pressed = false; i.vault_pressed = false; i.kick = false; i.rot_flick = Vector2.ZERO; i.cork_request = false; i.butterfly_request = false

func _en_suelo() -> bool:
	return game.player.state == PlayerController.State.GROUND

## Por aquí pasan los botones, el teclado y las pruebas
func pide(n: String) -> bool:
	if estado in ["fin", "caido", "fusion"]: return false
	match n:
		"atacar":
			if estado == "ataca" and _yo.t < _libre_en() - 0.02 or estado in ["encaja", "esquiva", "finta"] or estado == "para" and _contra <= 0.0 or not _en_suelo() and not _en_aire():
				_cola = n; _cola_t = 0.50
				return false
			return _pega()
		"esquivar":
			if estado == "esquiva" and _yo.t < _yo.dura() * 0.72 or estado in ["finta", "para"] or not _en_suelo():
				_cola = n; _cola_t = 0.25
				return false
			return _esquiva()
		"fusion":
			if fusion_t > 0.0: fusion_t = 0.0; return true
			if energia < 1.0: return false
			_fusiona()
			return true
	return false

func _libre_en() -> float: return float(_ficha.get("libre", 0.6))
func _en_aire() -> bool: return game.player.state == PlayerController.State.AIR

func objetivo() -> Enemigo:
	var q := _palanca()
	if q.length() < 0.3: q = game.player.facing
	var mejor: Enemigo = null; var mp := 1e9
	for e in ellos:
		if e.estado in ["muerto", "tumbado"] or e.estado == "levanta" and e.t < 0.4: continue
		var d := _lejos(_pos(), e.l.sitio())
		if d > LLEGA: continue
		var p := d - 2.2 * _hacia(_pos(), e.l.sitio()).dot(q.normalized()) - (0.5 if e == _ataca else 0.0)
		if p < mp: mp = p; mejor = e
	return mejor

## Empieza una toma por la mitad, con los pies donde están
func _pon_desde(clip: String, t0: float, dir: Vector3, mezcla: float) -> void:
	var a := _pos()
	_yo.pon(clip, a, dir, mezcla, false)
	_yo.t = t0
	_yo._suelo += a - _yo.sitio_ahora()

func _pega() -> bool:
	var sigue := estado == "ataca"
	var aire := _aereo if sigue else _en_aire()
	_asienta()
	_obj = objetivo()
	var a := _pos()
	var lejos := _lejos(a, _obj.l.sitio()) if _obj != null else 0.0
	_desde_mortal = false
	if _n_t > 0.55: _n = 0
	if aire:
		if not sigue:
			_piso = _suelo_bajo(a)
			_desde_mortal = String(game.player.tricks.style) != ""
			_n = 2 if _desde_mortal else 0                      # del mortal se sale directo en picado
			_alto = maxf(a.y, _piso + 0.9)
			game.player.tricks.reset()
			game.player.air_kind = "fall"
		_id = Tajos.AIRE[mini(_n, 2)]
		_aereo = true
	elif _contra > 0.0 and _obj != null and lejos < 3.4: _id = "contra_" + _contra_de
	elif _n >= 2 and not sigue and _n_t > 0.10 and _obj != null and lejos < 2.8: _id = "alza"      # corte, corte… pausa… ¡arriba!
	elif _obj != null and lejos < 2.6 and _palanca().length() > 0.5 and _palanca().normalized().dot(_hacia(a, _obj.l.sitio())) < -0.5: _id = "giro"
	elif _n == 0 and _obj != null and lejos > 2.1: _id = "entrada"
	else: _id = Tajos.SUELO[_n % 4]
	_n = (_n + 1) % (3 if aire else 4)
	if _id in ["alza", "contra_parada"]: _n = 0                 # al subir empieza el combo del aire
	elif _id in ["giro", "contra_finta"]: _n = 0
	if _id.begins_with("contra_"):
		botones.letrero("¡CONTRAATAQUE!", Color(1.0, 0.82, 0.38))
		_contra = 0.0
	if _id in ["alza", "giro"] or _id.begins_with("contra_"): tecnica.emit(_id)
	var antes := _ficha
	_ficha = Tajos.F[_id]
	var dir: Vector3 = game.player.facing
	if _palanca().length() > 0.3: dir = _palanca().normalized()
	if aire: _piso = _suelo_bajo(a)
	if _obj != null:
		dir = _hacia(a, _obj.l.sitio())
		_paso = (_obj.l.sitio() - dir * float(_ficha.alcance)) - a
		_paso.y = 0.0
		var tope := ENTRA if _id == "entrada" or aire else TIRON
		if _paso.length() > tope: _paso = _paso.normalized() * tope
		if _paso.dot(dir) < -0.35: _paso = -dir * 0.35
		if aire: _alto = maxf(_alto, _piso + 1.15)
	else: _paso = dir * (1.6 if _id == "entrada" else 0.45)
	_paso = _cabe(a, _paso)
	game.player.velocity = Vector3.ZERO
	_rumbo_a = dir
	_rumbo_de = _yo.rumbo_ahora() if _yo.activa() and sigue else game.player.facing
	if sigue and String(antes.get("clip", "")) == String(_ficha.clip) and _yo.t <= float(_ficha.cortes[0][0]) - 0.04:
		_rumbo_de = _yo._rumbo                                   # misma toma: sigue rodando, sin costura
	else: _pon_desde(String(_ficha.clip), float(_ficha.de), _rumbo_de, 0.11)
	_yo.ritmo = float(_ficha.ritmo) * (1.18 if fusion_t > 0.0 else 1.0)
	_de_t = _yo.t
	_paso_dado = 0.0; _corte = -1; _vuelta = 0.0
	estado = "ataca"
	if OS.has_environment("LOG"): print("PEGA %s lejos %.2f paso %.2f obj %s" % [_id, lejos, _paso.length(), _obj != null])
	_coge_mando()
	espada.saca(); _sin = 0.0
	espada.aire_meta = 1.0 if aire and _id != "picado" else 0.0
	return true
var _de_t := 0.0

func _suelo_bajo(p: Vector3) -> float:
	var r: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.3, p + Vector3.DOWN * 30.0, 1, [game.player.get_rid()]))
	return float((r.position as Vector3).y) if not r.is_empty() else p.y - 2.0

func _esquiva() -> bool:
	_asienta()
	var q := _palanca()
	var cara: Vector3 = game.player.facing
	var e := objetivo()
	_contra = 0.0; _n = 0
	if e != null and _lejos(_pos(), e.l.sitio()) < 2.7:
		if q.length() < 0.3 and (_ataca != null or _sin < 4.0): return _para_golpe(e)
		if q.length() >= 0.3 and q.normalized().dot(_hacia(_pos(), e.l.sitio())) > 0.35: return _finta(e, q)
	if e != null: cara = _hacia(_pos(), e.l.sitio())
	var clip := "dodge_back_rm"
	if q.length() > 0.3:
		q = q.normalized()
		var de := q.dot(cara); var la := q.dot(cara.cross(Vector3.UP))      # la > 0: a su derecha
		if de > 0.72: clip = "roll_rm"; cara = q
		elif absf(la) > 0.55: clip = "dodge_right_rm" if la > 0.0 else "dodge_left_rm"
	var perfecto := _ataca != null and _ataca.estado == "ataca" and not _ataca.dado and float(_ataca.ficha.en) / _ataca.l.acto.ritmo - _ataca.l.acto.t / _ataca.l.acto.ritmo < 0.34 and _lejos(_pos(), _ataca.l.sitio()) < 2.4
	game.player.velocity = Vector3.ZERO
	_yo.ritmo = 1.35
	_yo.pon(clip, _pos(), cara, 0.10, false)
	estado = "esquiva"
	_coge_mando()
	_suena("whoosh", 0.8)
	fx.polvo(_pos())
	_n = 0
	if perfecto:
		_lenta = 0.75
		_extra = 1.6
		energia = minf(energia + 0.18, 1.0)
		botones.letrero("¡ESQUIVA PERFECTA!", Color(0.5, 0.85, 1.0))
	esquivado.emit(perfecto)
	return true

## LA PARADA: sin palanca, la espada se cruza delante. Si el golpe llega en ese momento, lo desvías y se queda vendido
func _para_golpe(e: Enemigo) -> bool:
	game.player.velocity = Vector3.ZERO
	_yo.ritmo = 1.5
	_yo.pon("sword_block", _pos(), _hacia(_pos(), e.l.sitio()), 0.07, false)
	_yo.t = 0.10
	estado = "para"; _f_t = 0.0
	espada.saca(); _sin = 0.0
	_coge_mando()
	return true

func _desvia(e: Enemigo) -> void:
	botones.letrero("¡PARADA!", Color(0.6, 0.88, 1.0))
	tecnica.emit("parada")
	_para = 0.09; _lenta = 0.55
	_contra = 1.1; _contra_de = "parada"; _extra = 1.0
	energia = minf(energia + 0.16, 1.0)
	_corre = Vector3(0.3, 0.6, 0.1)
	_brilla((espada.mano + espada.punta) * 0.5, 0.9)
	fx.chispas((espada.mano + espada.punta) * 0.5, _hacia(_pos(), e.l.sitio()) + Vector3.UP * 0.6, 1.0)
	_suena("slap", 1.0); _suena("land", 0.7)
	_encaja(e, "idle_shield_break", 0.45)
	e.aturdido = 1.15

## LA FINTA: palanca hacia él. Te deslizas a su alrededor y apareces a su espalda
func _finta(e: Enemigo, q: Vector3) -> bool:
	var al := _hacia(_pos(), e.l.sitio()); var c := e.l.sitio(); var d := _pos() - c
	var la := q.normalized().dot(al.cross(Vector3.UP))
	_f_lado = (1.0 if la > 0.0 else -1.0) if absf(la) > 0.12 else (1.0 if _azar.randf() > 0.5 else -1.0)
	_f_ang = atan2(d.x, d.z); _f_r = maxf(d.length(), 0.9); _f_t = 0.0
	_obj = e; _f_giro = -1.0
	game.player.velocity = Vector3.ZERO
	_yo.ritmo = 1.9
	_yo.pon("dodge_right_rm" if _f_lado > 0.0 else "dodge_left_rm", _pos(), al, 0.08, false)
	estado = "finta"
	_coge_mando()
	espada.saca(); _sin = 0.0
	_suena("whoosh", 1.0)
	fx.polvo(_pos())
	for h: String in ["head", "hand_l", "foot_l", "foot_r", "spine_03"]:      # la estela de luz del cuerpo
		if game.rig.human.skeleton.find_bone(h) >= 0: fx.estela(_miembro.bind(h), Color(0.55, 0.78, 1.0, 0.34) if fusion_t <= 0.0 else Color(espada.tonos[0], 0.5), 0.34, 0.10 if h != "spine_03" else 0.26)
	var acierto := _ataca == e and e.estado == "ataca" and not e.dado
	_contra = 1.25; _contra_de = "finta"
	e.confuso = 1.35
	if acierto:
		_lenta = 0.50
		energia = minf(energia + 0.18, 1.0)
		botones.letrero("¡FINTA!", Color(0.5, 0.85, 1.0))
	tecnica.emit("finta")
	esquivado.emit(acierto)
	return true

func _vive_finta(dt: float) -> void:
	_f_t += dt / 0.40
	var k := clampf(_f_t, 0.0, 1.0); k = k * k * (3.0 - 2.0 * k)
	var c := _obj.l.sitio()
	# la meta es SU espalda de ahora mismo, aunque el golpe lo haya girado
	var esp := -_obj.l.acto.rumbo_ahora()
	var giro := wrapf((atan2(esp.x, esp.z) - _f_ang) * _f_lado, 0.0, TAU)
	_f_giro = clampf(giro, PI * 0.55, PI * 1.40) if _f_giro < 0.0 else lerpf(_f_giro, clampf(giro, PI * 0.55, PI * 1.40), 0.25)
	var a := _f_ang + _f_lado * _f_giro * k
	var r := lerpf(_f_r, 1.15, minf(k * 2.0, 1.0))
	var meta := c + Vector3(sin(a), 0, cos(a)) * r
	var s := _yo.sitio_ahora()
	_yo._suelo += Vector3(meta.x - s.x, 0, meta.z - s.z)
	_encarado(_hacia(meta, c))
	if _f_t >= 1.0: _queda_libre(0.16)

var escena: FusionEscena
func _fusiona() -> void:
	if not is_instance_valid(forma): forma = FormaPoder.pon(game)
	_asienta()
	game.player.velocity = Vector3.ZERO
	_yo.ritmo = 1.0
	_yo.pon("fighting_idle", _pos(), game.player.facing, 0.15, true)
	estado = "fusion"
	_coge_mando()
	_n = 0; _contra = 0.0
	escena = FusionEscena.empieza(game, forma, cual_forma)
	escena.estalla.connect(func() -> void:
		espada.colores(cual_forma == 1, cual_forma == 2)
		TituloFusion.pon(self, cual_forma, false, 2.4).en_juego()
		fusion_t = FUSION_S)
	for e in ellos: e.barrido = false

## La onda barre a cada uno cuando le llega
func _vive_escena() -> void:
	if not is_instance_valid(escena):
		if estado == "fusion": _queda_libre(0.25)
		return
	var r := escena.radio()
	for e in ellos:
		if r < 0.0 or e.barrido or e.estado == "muerto" or _lejos(_pos(), e.l.sitio()) > r: continue
		e.barrido = true
		e.vida = maxf(e.vida - 15.0, 0.0)
		e.vy = 0.0; e.tope = -1.0
		if e.vida <= 0.0: _mata(e)
		else: _tumba(e, 6.0)
		e.empujon = _hacia(_pos(), e.l.sitio()) * maxf(1.9 - _lejos(_pos(), e.l.sitio()) * 0.15, 0.3)

## ¿Cabe ese paso? Si hay pared, se queda antes
func _cabe(a: Vector3, d: Vector3) -> Vector3:
	if d.length() < 0.02: return d
	var de := a + Vector3.UP * 0.9
	var r: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + d + d.normalized() * 0.35, 1, [game.player.get_rid()]))
	if r.is_empty(): return d
	return d.normalized() * maxf(de.distance_to(r.position) - 0.4, 0.0)

func _miembro(n: String) -> Vector3:
	var sk: Skeleton3D = game.rig.human.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin

func _suena(n: String, v: float) -> void:
	var fb := game.get_node_or_null("Feedback")
	if fb != null: fb.play(n, v, _azar.randf_range(0.92, 1.08))

## El cuerpo que choca y corre va donde ha quedado la figura
func _asienta() -> void:
	if not _yo.activa() or estado == "libre": return
	var p: PlayerController = game.player
	var d := _cabe(p.global_position, Vector3(_yo.sitio_ahora().x - p.global_position.x, 0, _yo.sitio_ahora().z - p.global_position.z))
	p.global_position += d
	p.velocity = Vector3.ZERO
	p.facing = _yo.rumbo_ahora() if estado != "ataca" else _rumbo_a

func _queda_libre(mezcla := 0.16) -> void:
	_asienta()
	_yo.para(mezcla)
	_yo.ritmo = 1.0
	estado = "libre"
	_libre_t = 0.0
	_aereo = false
	espada.corta = false; espada.aire_meta = 0.0
	_suelta_mando()

func _physics_process(_dt: float) -> void:
	if estado != "fin" and game.player.state in [PlayerController.State.GROUND, PlayerController.State.AIR]:      # red de seguridad: nunca bajo el suelo
		var q: Vector3 = game.player.global_position
		var piso := _suelo_bajo(q)
		if q.y < piso - 0.02 and piso - q.y < 1.3: game.player.global_position.y = piso + 0.03
	# durante una toma el cuerpo de verdad acompaña a la figura (la cámara lo sigue y choca donde toca)
	if estado in ["ataca", "esquiva", "finta", "para", "encaja", "caido"] and _yo.activa():
		var p: PlayerController = game.player
		var s := _yo.sitio_ahora()
		var d := Vector3(s.x - p.global_position.x, 0, s.z - p.global_position.z)
		var c := _cabe(p.global_position, d)
		if c.length() < d.length() - 0.02: _yo._suelo -= d - c      # contra la pared, la figura también se para
		p.global_position += c
		if _aereo:                                               # suspendido mientras corta; en el picado baja con la hoja
			var y := _alto
			if _ficha.has("cae"):
				var k := clampf((_yo.t - float(_ficha.cae[0])) / (float(_ficha.cae[1]) - float(_ficha.cae[0])), 0.0, 1.0)
				y = lerpf(_alto + 0.35 * sin(PI * clampf(_yo.t / float(_ficha.cae[0]), 0.0, 1.0)), _piso + 0.04, k * k)
			p.global_position.y = move_toward(p.global_position.y, lerpf(p.global_position.y, y, 0.30), 0.20) if not _ficha.has("cae") or _yo.t < float(_ficha.cae[0]) else y
			_yo._suelo.y += p.global_position.y - _yo.sitio_ahora().y
			p.velocity = Vector3.UP * (2.5 if y - p.global_position.y > 0.04 and not (_ficha.has("cae") and _yo.t >= float(_ficha.cae[0])) else 0.0)
			if p.state == PlayerController.State.GROUND: p._set_state(PlayerController.State.AIR)      # mientras sube no se vuelve a pegar al suelo
		else:
			_yo._suelo.y = lerpf(_yo._suelo.y, p.global_position.y, 0.35)
			p.velocity = Vector3(0, minf(p.velocity.y, 0.0), 0)

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.02)
	_para = maxf(_para - real, 0.0); _lenta = maxf(_lenta - real, 0.0)
	var en_escena := is_instance_valid(escena) and escena.t < FusionEscena.ESTALLA
	Engine.time_scale = 0.06 if en_escena else 0.04 if _para > 0.0 else (0.30 if _lenta > 0.0 else 1.0)
	_n_t += dt; _libre_t += dt; _sin += dt
	for b: Array in _brillos:
		if float(b[2]) >= 1.0: continue
		b[2] = minf(float(b[2]) + real / 0.26, 1.0)
		(b[1] as ShaderMaterial).set_shader_parameter("edad", b[2])
		(b[0] as MeshInstance3D).visible = float(b[2]) < 1.0
	if estado == "libre":                                    # las manos, libres para trepar; y si no peleas, se deshace sola
		if not game.player.state in [PlayerController.State.GROUND, PlayerController.State.AIR] or _sin > 4.0: espada.guarda()
		elif espada.meta > 0.5 and _sin > 0.25:                # y si la hoja va a atravesar una pared, tampoco se queda fuera
			var w := game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_pos() + Vector3.UP * 1.0, espada.punta, 1, [game.player.get_rid()])) as Dictionary
			if not w.is_empty() and absf((w.normal as Vector3).y) < 0.5: espada.guarda()
	_cola_t -= dt; _contra = maxf(_contra - real, 0.0)
	botones.contra = clampf(_contra / 0.4, 0.0, 1.0) if estado != "finta" else 0.0
	match estado:
		"ataca": _vive_golpe()
		"esquiva":
			if _yo.t >= _yo.dura() * 0.80 or _yo.acabada(): _queda_libre(0.14)
		"finta": _vive_finta(dt)
		"para":
			_f_t += dt
			if _f_t > 0.46 or _yo.acabada(): _queda_libre(0.16)
		"encaja":
			if _yo.t >= 0.42 or _yo.acabada(): _queda_libre(0.18)
		"caido":
			if _yo.acabada() and _acaba < 0.0: _acaba = 0.0
	if _cola != "" and _cola_t > 0.0 and estado in ["libre", "ataca", "esquiva", "finta", "para"]:
		var q := _cola
		_cola = ""
		if not pide(q) and _cola_t > dt: _cola = q
	if fusion_t > 0.0:
		fusion_t -= dt
		botones.fusionado = true
		if fusion_t <= 0.0:
			fusion_t = 0.0; energia = 0.0; botones.fusionado = false
			if is_instance_valid(forma): forma.apaga()
	elif botones.fusionado:
		botones.fusionado = false; energia = 0.0
		if is_instance_valid(forma): forma.apaga()
	_vive_escena()
	_dirige(dt)
	for e in ellos: _vive(e, dt)
	fx.vive(dt, get_viewport().get_camera_3d())
	_pantalla(real)
	if vivos() == 0 and estado != "fin":
		_acaba = maxf(_acaba, 0.0)
	if _acaba >= 0.0:
		_acaba += real
		if _acaba > 1.6: termina(vida > 0.0)

func _pantalla(real: float) -> void:
	botones.vida = vida / VIDA
	botones.energia = 1.0 if fusion_t > 0.0 else energia
	var cerca := false
	var l: Array = []
	for e in ellos:
		if e.estado == "muerto": continue
		cerca = cerca or _lejos(_pos(), e.l.sitio()) < 14.0
		e.lenta = lerpf(e.lenta, e.vida / e.max_vida, 1.0 - exp(-real * 3.0))
		l.append({"p": e.l.hueso("Head") + Vector3.UP * 0.42, "vida": e.vida / e.max_vida, "lenta": e.lenta, "aviso": e.aviso})
	botones.enemigos = l
	botones.quiere = (cerca or _acaba >= 0.0 and _acaba < 0.8) and estado != "fin"

func _vive_golpe() -> void:
	var t := _yo.t; var cortes: Array = _ficha.cortes; var en := float(cortes[0][0])
	if _paso_dado < 1.0:
		var h := clampf((t - _de_t) / maxf(en + 0.03 - _de_t, 0.06), 0.0, 1.0); h = h * h * (3.0 - 2.0 * h)
		_yo._suelo += _paso * (h - _paso_dado)
		_paso_dado = h
		var g := clampf((t - _de_t) / maxf(en - _de_t, 0.06), 0.0, 1.0); g = g * g * (3.0 - 2.0 * g)
		if _vuelta == 0.0: _encarado(_rumbo_de.slerp(_rumbo_a, g).normalized() if _rumbo_de.dot(_rumbo_a) > -0.98 else _rumbo_a)
	if _ficha.has("vuelta"):                                  # el corte en giro: el cuerpo da la vuelta entera con la hoja
		var k := clampf((t - _de_t) / (float(_ficha.libre) - _de_t), 0.0, 1.0); k = k * k * (3.0 - 2.0 * k)
		_vuelta = deg_to_rad(float(_ficha.vuelta)) * k
		if _vuelta != 0.0: _encarado(_rumbo_a.rotated(Vector3.UP, _vuelta))
	if _ficha.has("sube") and not _aereo and t >= float(_ficha.sube):      # sube con él
		_piso = _suelo_bajo(_pos()); _alto = _piso + 1.45
		_aereo = true
		game.player.tricks.reset()
		game.player._set_state(PlayerController.State.AIR)      # si sigue «en el suelo», el cuerpo se pega otra vez a él
		game.player.air_kind = "fall"
		espada.aire_meta = 1.0
	var dentro := -1
	for i in cortes.size():
		if t >= float(cortes[i][0]) and t <= float(cortes[i][1]): dentro = i
	if dentro >= 0 and dentro != _corte:
		_corte = dentro; _sello += 1
		_suena("whoosh", 0.55 + 0.35 * float(_ficha.fuerza))
	espada.corta = dentro >= 0
	if dentro >= 0: _corta(t >= lerpf(float(cortes[dentro][0]), float(cortes[dentro][1]), 0.55))
	if _ficha.has("cae") and _aereo and t >= float(_ficha.cae[1]):      # toca el suelo: onda, polvo y a recuperar
		_aereo = false
		game.player.global_position.y = _piso + 0.04
		fx.onda(_pos()); fx.polvo(_pos())
		_suena("land", 1.0)
		if fusion_t > 0.0 or _desde_mortal: botones.letrero("¡CAÍDA DEL MORTAL!" if _desde_mortal else "REMATE", Color(1.0, 0.8, 0.35))
	_n_t = 0.0; _sin = 0.0
	if t >= _libre_en():
		if _cola == "" and (_palanca().length() > 0.3 or t >= float(_ficha.libre) + (0.12 if _aereo else 0.30)) or _yo.acabada(): _queda_libre(0.20)

## Gira la toma sin que los pies se vayan del sitio
func _encarado(r: Vector3) -> void:
	var s0 := _yo.sitio_ahora()
	_yo._rumbo = r
	_yo._suelo += s0 - _yo.sitio_ahora()

## La hoja contra los cuerpos: toca a todos los que barra, y el que tienes fijado no se escapa si está a tiro
func _corta(pasado: bool) -> void:
	var yo := _pos(); var f := float(_ficha.fuerza)
	var grande := 0.62 if fusion_t > 0.0 else 0.42
	_corre = _corre.lerp(espada.punta - _punta, 0.6); _punta = espada.punta
	for e in ellos:
		if e.cortado == _sello or e.estado in ["muerto", "tumbado"] or e.estado == "levanta" and e.t < 0.5: continue
		var s := e.l.sitio()
		var r := Geometry3D.get_closest_points_between_segments(espada.mano, espada.punta, s + Vector3.UP * 0.25, s + Vector3.UP * 1.65)
		var toca := r[0].distance_to(r[1]) < grande
		var fijado := e == _obj and pasado and _lejos(yo, s) < float(_ficha.alcance) + 0.60 and absf(s.y - yo.y) < 1.9
		if not toca and not fijado: continue
		e.cortado = _sello
		_toca(e, r[1].lerp(s + Vector3.UP * 1.15, 0.0 if toca else 1.0), f)

func _toca(e: Enemigo, donde: Vector3, f: float) -> void:
	var ultimo := _corte == (_ficha.cortes as Array).size() - 1
	var yo := _pos(); var s := e.l.sitio()
	e.vida = maxf(e.vida - float(_ficha.dano) * _extra * (1.7 if fusion_t > 0.0 else 1.0) * (1.5 if _desde_mortal else 1.0), 0.0)
	energia = minf(energia + 0.035 + 0.04 * f, 1.0)
	botones.suma_combo()
	_brilla(donde, f if ultimo else 0.45)
	fx.chispas(donde, _hacia(yo, s) + Vector3.UP * 0.35, 0.4 + 0.6 * f)
	_para = maxf(_para, 0.035 + (0.065 * f if ultimo else 0.02))
	_suena("slap", 0.55 + 0.45 * f)
	if f > 0.55: _suena("land", f)
	var ef := String(_ficha.efecto)
	if e.vida <= 0.0 and not (ef == "eleva" or ef == "clava" and not ultimo): _mata(e)
	elif ef == "remate" and ultimo:
		_tumba(e, 3.0)
		_lenta = 0.20
		fx.onda(s)
	elif ef == "eleva" or ef == "clava" and not ultimo: _eleva(e)
	elif ef == "clava":
		e.vy = -16.0; e.tope = -1.0
		if e.estado != "aire": _tumba(e, 3.0)
		_lenta = 0.20
	else: _encaja(e, String(_ficha.encaja), float(_ficha.empuje))
	if ultimo and ef != "eleva": _extra = 1.0
	golpe_dado.emit(_id, ellos.find(e))

## Lo levanta y lo deja a tu altura mientras sigas cortando
func _eleva(e: Enemigo) -> void:
	_pone(e, "aire")
	e.tope = _alto if _aereo else _suelo_bajo(_pos()) + 1.45; e.vy = 0.0
	e.l.acto.ritmo = 0.55
	e.l.actua(String(_ficha.encaja), null, _hacia(e.l.sitio(), _pos()), 0.06, false)

func _brilla(donde: Vector3, f: float) -> void:
	var b: Array = _brillos[_brillo_i % _brillos.size()]; _brillo_i += 1
	var cam := get_viewport().get_camera_3d()
	var ang := 0.6
	if cam != null and _corre.length() > 0.01: ang = atan2(-_corre.dot(cam.global_basis.y), _corre.dot(cam.global_basis.x))
	(b[0] as MeshInstance3D).global_transform = Transform3D(Basis().scaled(Vector3.ONE * (1.35 + 1.35 * f)), donde)
	(b[0] as MeshInstance3D).visible = true
	(b[1] as ShaderMaterial).set_shader_parameter("angulo", ang)
	(b[1] as ShaderMaterial).set_shader_parameter("gordo", f)
	(b[1] as ShaderMaterial).set_shader_parameter("luz", espada.tonos[0] if _brillo_i % 2 == 0 else (espada.tonos[1] as Color).lerp(espada.tonos[0], 0.35))
	b[2] = 0.0

# ------------------------------------------------------------------ ellos
func _pone(e: Enemigo, est: String) -> void:
	e.estado = est; e.t = 0.0; e.aviso = 0.0
	if e == _ataca and est != "ataca" and est != "entra": _ataca = null

func _acecha(e: Enemigo) -> void:
	_pone(e, "acecha")
	e.l.acto.ritmo = 1.0
	e.l.actua("fighting_idle", null, null if e.confuso > 0.0 else _hacia(e.l.sitio(), _pos()), 0.22, true)

## Un clip que anda: cambia solo si es otro, para no empezar la zancada a cada fotograma
func _anda(e: Enemigo, clip: String, ritmo := 1.0) -> void:
	e.l.acto.ritmo = ritmo
	if e.l.acto.id != clip: e.l.actua(clip, null, null if e.confuso > 0.0 else _hacia(e.l.sitio(), _pos()), 0.20, true)

## Lo encara sin que los pies se vayan del sitio
func _encara(e: Enemigo, dt: float, rapido := 7.0) -> void:
	if e.confuso > 0.0: return
	var a := e.l.acto; var s := a.sitio_ahora(); var q := _hacia(s, _pos())
	var r := a._rumbo
	r = r.slerp(q, 1.0 - exp(-dt * rapido)).normalized() if r.dot(q) > -0.98 else r.rotated(Vector3.UP, dt * rapido)
	a._rumbo = r
	a._suelo += s - a.sitio_ahora()

## Reparte los turnos: ataca uno cada vez, y el siguiente espera
func _dirige(dt: float) -> void:
	if estado in ["fin", "caido", "fusion"] or _ataca != null: return
	_turno -= dt
	if _turno > 0.0: return
	var mejor: Enemigo = null; var md := 1e9
	for e in ellos:
		if e.estado != "acecha" or e.t < 0.5 or e.confuso > 0.0: continue
		var d := _lejos(e.l.sitio(), _pos()) + _azar.randf() * 1.2
		if d < md and d < 9.0: md = d; mejor = e
	if mejor == null: return
	_ataca = mejor
	_pone(mejor, "entra")
	_ataca = mejor
	mejor.id = DE_ELLOS[_azar.randi() % DE_ELLOS.size()]
	mejor.ficha = (GolpesCombate.DEL_RIVAL[mejor.id] if GolpesCombate.DEL_RIVAL.has(mejor.id) else GolpesCombate.FICHAS[mejor.id])
	_turno = _azar.randf_range(0.7, 1.4)

func _vive(e: Enemigo, dt: float) -> void:
	e.t += dt; e.confuso = maxf(e.confuso - dt, 0.0)
	var a := e.l.acto
	var s := e.l.sitio(); var d := _lejos(s, _pos())
	if e.empujon.length() > 0.01:                            # el empujón del golpe, frenándose
		a._suelo += _cabe(s, e.empujon * minf(dt * 9.0, 1.0)); e.empujon *= exp(-dt * 9.0)
	match e.estado:
		"acecha":
			if e.confuso > 0.0: _anda(e, "fighting_idle")
			elif d > e.ronda + 3.0: _anda(e, "run_anime", 1.0)
			elif d > e.ronda + 0.7: _anda(e, "walk_large", 1.45)
			elif d < e.ronda - 0.8: _anda(e, "walk_backwards", 1.35)
			elif fmod(e.t + e.ronda * 3.0, 4.2) < 2.3:
				_anda(e, "strafe_left" if e.sentido > 0.0 else "strafe_right", 0.9)
				if _cabe(s, a._rumbo.cross(Vector3.UP) * (-0.8 if e.sentido > 0.0 else 0.8)).length() < 0.5: e.sentido *= -1.0
			else: _anda(e, "fighting_idle")
			_encara(e, dt)
		"entra":
			if d > float(e.ficha.alcance) + 0.55:
				_anda(e, "run_anime" if d > 2.6 else "walk_large", 1.0 if d > 2.6 else 1.9)
				_encara(e, dt, 10.0)
				if e.t > 3.5: _acecha(e)
			elif a._mez < 0.9 and e.t < 4.0: _encara(e, dt, 10.0)      # a media mezcla de la zancada no se corta: daría un tirón
			else:
				_pone(e, "ataca")
				_ataca = e
				e.dado = false
				a.ritmo = 0.86 if float(e.ficha.en) < 0.6 else 1.0
				e.l.actua(String(e.ficha.clip), null, _hacia(s, _pos()).rotated(Vector3.UP, deg_to_rad(float(e.ficha.get("giro", 0.0)))), 0.14, false)
		"ataca":
			var en := float(e.ficha.en)
			e.aviso = clampf(1.0 - a.t / en, 0.0, 1.0) if not e.dado else 0.0
			if a.t < en * 0.7:                               # mientras prepara, te sigue un poco
				var falta := _hacia(s, _pos()) * clampf(d - float(e.ficha.alcance), -0.3, 0.9)
				a._suelo += falta * minf(dt * 4.0, 1.0)
			if not e.dado and a.t >= en:
				e.dado = true; e.aviso = 0.0
				if d < float(e.ficha.alcance) + 0.42 and a._rumbo.rotated(Vector3.UP, -deg_to_rad(float(e.ficha.get("giro", 0.0)))).dot(_hacia(s, _pos())) > 0.55: _me_dan(e)
				else: _suena("whoosh", 0.5)
			if a.acabada() or a.t > en + 0.75:
				_ataca = null
				_acecha(e)
		"encaja":
			if (a.acabada() or e.t > 0.55) and e.t > e.aturdido:
				e.aturdido = 0.0
				_acecha(e)
		"aire":
			var y := a.sitio_ahora().y; var piso := _suelo_bajo(Vector3(s.x, maxf(s.y, _pos().y), s.z))
			if e.tope > 0.0 and e.t < 0.55 and (_aereo or e.t < 0.2): a._suelo.y += (e.tope - y) * (1.0 - exp(-dt * 13.0))
			else:
				e.tope = -1.0
				e.vy -= 17.0 * dt
				a._suelo.y += e.vy * dt
				if y + e.vy * dt <= piso:
					a._suelo.y += piso - a.sitio_ahora().y
					if e.vida <= 0.0: _mata(e)
					else: _tumba(e, 2.0)
			_encara(e, dt, 4.0)
		"tumbado":
			if a.acabada() and e.t > 1.3:
				_pone(e, "levanta"); a.ritmo = 1.15
				e.l.actua("laytoidle", null, null, 0.30, false)
		"levanta":
			if a.acabada(): _acecha(e)
		"muerto":
			if e.t > 5.0: e.l.visible = false
	if e.l.visible:                                          # ni andando ni despedidos atraviesan paredes
		var av := a.sitio_ahora() - e.antes; av.y = 0.0
		if av.length() > 0.001 and av.length() < 1.0:
			var ca := _cabe(e.antes, av)
			if ca.length() < av.length() - 0.002: a._suelo -= av - ca; e.sentido *= -1.0
	e.antes = a.sitio_ahora()
	# que no se pisen entre ellos ni contigo
	if e.estado in ["acecha", "entra"]:
		for o in ellos:
			if o == e or o.estado in ["muerto", "tumbado"]: continue
			var v := s - o.l.sitio(); v.y = 0.0
			if v.length() < 1.3 and v.length() > 0.01: a._suelo += v.normalized() * (1.3 - v.length()) * minf(dt * 3.0, 1.0)
		if d < 0.75: a._suelo += _hacia(_pos(), s) * (0.75 - d) * minf(dt * 8.0, 1.0)
	# los pies, en el suelo que haya
	var r: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3.UP * 1.0, s + Vector3.DOWN * 1.6, 1, [game.player.get_rid()]))
	if not r.is_empty() and e.estado != "aire": a._suelo.y = lerpf(a._suelo.y, r.position.y, 1.0 - exp(-dt * 14.0))

func _encaja(e: Enemigo, clip: String, empuje: float) -> void:
	_pone(e, "encaja")
	e.l.acto.ritmo = 1.0
	e.l.actua(clip, null, _hacia(e.l.sitio(), _pos()), 0.07, false)
	e.empujon = _hacia(_pos(), e.l.sitio()) * empuje
	_turno = maxf(_turno, 0.45)

func _tumba(e: Enemigo, _fuerza: float) -> void:
	_pone(e, "tumbado")
	e.l.acto.ritmo = 1.15
	e.l.actua("hit_knockback_rm", null, _hacia(e.l.sitio(), _pos()), 0.05, false)
	fx.polvo(e.l.sitio())

func _mata(e: Enemigo) -> void:
	_pone(e, "muerto")
	e.l.acto.ritmo = 1.0
	e.l.actua("hit_knockback_rm" if float(_ficha.get("fuerza", 0.0)) >= 1.0 or fusion_t > 0.0 else ["death_b", "death_c", "death_d"][_azar.randi() % 3], null, _hacia(e.l.sitio(), _pos()), 0.06, false)
	if vivos() == 0: _lenta = 1.1

func _me_dan(e: Enemigo) -> void:
	if estado == "para" and _f_t < 0.42:
		_desvia(e)
		return
	if invulnerable or _aereo or estado in ["fin", "caido", "finta", "fusion"] or estado == "esquiva" and _yo.t < _yo.dura() * 0.62: return
	var dano := float(DANO_DE.get(e.id, 10.0)) * (0.5 if fusion_t > 0.0 else 1.0)
	vida = maxf(vida - dano, 0.0)
	botones.golpeado(); botones.combo = 0
	_para = 0.06
	_suena("slap", 0.9)
	fx.chispas(_pos() + Vector3.UP * 1.3, _hacia(e.l.sitio(), _pos()), 0.5)
	if vida <= 0.0:
		_asienta()
		game.player.velocity = Vector3.ZERO
		_yo.ritmo = 1.0
		_yo.pon("hit_knockback_rm", _pos(), _hacia(_pos(), e.l.sitio()), 0.06, false)
		estado = "caido"; _coge_mando(); _lenta = 0.9
		botones.letrero("TE HAN DERRIBADO", Color(1.0, 0.4, 0.3))
	elif _en_suelo() and not (estado == "ataca" and fusion_t > 0.0):      # fusionado no te cortan el golpe
		_asienta()
		_yo.ritmo = 1.1
		_yo.pon("hit_chest" if dano < 15.0 else "hit_head", _pos(), _hacia(_pos(), e.l.sitio()), 0.06, false)
		estado = "encaja"; _coge_mando()

func termina(gana: bool) -> void:
	if estado == "fin": return
	estado = "fin"
	Engine.time_scale = 1.0
	botones.quiere = false
	_aereo = false; espada.corta = false; espada.aire_meta = 0.0; espada.guarda()
	_yo.para(0.3); _yo.ritmo = 1.0
	_suelta_mando()
	fin.emit(gana)
	get_tree().create_timer(0.5).timeout.connect(queue_free)
