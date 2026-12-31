class_name Actuacion
extends RefCounted
## ACTUACIÓN: capturas reales de cuerpo entero para las escenas (hablar, gesticular, reaccionar, esquivar, caer y
## levantarse, coger cosas, dos actores a la vez). No son movimientos de parkour: no las lanza el mando, las pide una
## escena. Cada personaje (HumanModel) puede llevar una en `acto`; el modelo la avanza y la aplica solo.
##
##   var a := Actuacion.new(); modelo.acto = a
##   a.pon("habla_explica", sitio_en_el_suelo, hacia_donde_mira)      # entra mezclando desde lo que hiciera
##   a.pon("sorpresa")                                               # encadena: sigue donde estaba, sin corte
##   a.para()                                                        # vuelve a su postura
##
## Los clips están en assets/mocap/cuerpo/act/ (los preparan tools/mocap/actuacion_lote.py y actuacion_glb.py; fuentes y
## licencias en assets/mocap/CREDITS.md). catalogo.json dice qué hace cada uno y para qué escenas sirve: úsalo para
## elegir, no el nombre del archivo.

const DIR := "act/"
const RUTA_FICHAS := "res://assets/mocap/cuerpo/act/catalogo.json"
## id -> {cat, bucle, que (lo que hace de verdad), sirve (dónde encaja), no_sirve (uso tentador pero equivocado),
## pareja (el clip del otro actor, grabado a la vez), nota, fuente}. Se lee de catalogo.json la primera vez.
static var _cat := {}
static func catalogo() -> Dictionary:
	if _cat.is_empty():
		var f := FileAccess.open(RUTA_FICHAS, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _cat = d
	return _cat

static func ficha(i: String) -> Dictionary:
	return catalogo().get(i, {})

static func ids(categoria := "") -> Array:
	var r := []
	for k: String in catalogo():
		if categoria == "" or String(ficha(k).get("cat", "")) == categoria: r.append(k)
	return r

static func categorias() -> Array:
	var r := []
	for k: String in catalogo():
		if not r.has(ficha(k).get("cat", "")): r.append(ficha(k).get("cat", ""))
	return r

static func pareja(i: String) -> String:
	return String(ficha(i).get("pareja", ""))

## Tomas de dos actores: dónde va el otro y hacia dónde mira, para que queden como se grabaron (la mano en el hombro
## llega al hombro). Devuelve [sitio, rumbo] del actor de `otro` si el de `yo` empieza en `sitio` mirando a `mira`.
static func coloca_pareja(yo: String, otro: String, sitio: Vector3, mira: Vector3, escala := 1.0) -> Array:
	var a := ClipCuerpo.carga(DIR + yo)
	var b := ClipCuerpo.carga(DIR + otro)
	if a == null or b == null or a.ini_izq == Vector2.ZERO or b.ini_izq == Vector2.ZERO: return [sitio, -mira]
	var z := Vector3(mira.x, 0, mira.z).normalized()
	var x := Vector3.UP.cross(z).normalized()                    # la izquierda del actor en el juego
	var ia := a.ini_izq.normalized()
	var fa := Vector2(ia.y, -ia.x)                               # su frente en la sala (z arriba, mano derecha)
	var d := b.ini_sitio - a.ini_sitio
	var ib := b.ini_izq.normalized()
	var fb := Vector2(ib.y, -ib.x)
	return [sitio + (x * d.dot(ia) + z * d.dot(fa)) * escala, (x * fb.dot(ia) + z * fb.dot(fa)).normalized()]

const MEZCLA_BUCLE := 0.45      # los que se repiten vuelven al principio fundiéndose consigo mismos

var id := ""
var t := 0.0
var w := 0.0                     # cuánto manda sobre la postura del personaje (0 = nada)
var ritmo := 1.0
var _clip: ClipCuerpo
var _bucle := false
var _suelo := Vector3.ZERO      # punto del suelo donde empezó el clip
var _rumbo := Vector3.BACK      # hacia dónde miraba al empezarlo
var _ant := {}                  # el anterior, mientras se funde: {c, t, suelo, rumbo}
var _mez := 1.0
var _mez_dur := 0.35
var _meta_w := 0.0
var _w_dur := 0.35
var _esc := 1.0

## Nombres llanos de las láminas de poses y acciones -> el clip que lo hace. `pon("sentado")` vale igual que `pon("sit_ground_idle")`.
const POSES := {
	"sentado": "sit_ground_idle", "sentado_cruzado": "meditate", "sentado_encogido": "sit_ground_crying", "sentado_silla": "sitting_idle",
	"sentarse": "sitting_enter", "levantarse_silla": "sitting_exit", "sentado_hablando": "sitting_talking", "escribir": "sitting_writing",
	"arrodillado": "pray", "hincado": "kneel", "rodilla_en_tierra": "tired_kneeling", "agotado_suelo": "tired_hunched",
	"tumbado_boca_arriba": "sleeping", "tumbado_boca_abajo": "pistol_prone", "levantarse": "laytoidle", "levantarse_boca_abajo": "levanta_bocabajo",
	"agachado": "crouch_idle", "agacharse": "agacha", "andar_agachado": "crouch_walk", "reptar": "crawl_rm", "rodar": "roll_rm",
	"esquivar": "dodge_left_rm", "esquivar_derecha": "dodge_right_rm", "bloquear": "bloquea_izq", "defender": "defend",
	"atacar": "punch_cross", "patada": "kick_roundhouse", "lanzar": "throw_ball", "tirar": "overhandthrow", "empujar": "push",
	"levantar": "pick_up", "recoger": "recoge", "agarrar": "pickup_table", "abrir": "open_door", "brazos_cruzados_quieto": "idle_foldarms",
	"apoyado_barandilla": "idle_rail", "escuchar_de_pie": "idle_listening", "frio": "shiver",
}

## Empieza un clip. Sin `sitio`, sigue donde el anterior tenga ahora los pies; sin `mira`, con su mismo rumbo.
func pon(nuevo: String, sitio: Variant = null, mira: Variant = null, mezcla := 0.35, bucle: Variant = null) -> bool:
	nuevo = String(POSES.get(nuevo, nuevo))
	var c := ClipCuerpo.carga(DIR + nuevo)
	if c == null:
		push_warning("Actuacion: no existe el clip " + nuevo)
		return false
	var aqui := sitio_ahora()
	var hacia := rumbo_ahora()
	if _clip != null and w > 0.0: _ant = {"c": _clip, "t": t, "suelo": _suelo, "rumbo": _rumbo}
	else: _ant = {}
	_mez = 0.0 if not _ant.is_empty() else 1.0
	_mez_dur = maxf(mezcla, 0.01)
	_w_dur = maxf(mezcla, 0.01)
	_clip = c
	id = nuevo
	t = 0.0
	_bucle = bool(bucle) if bucle != null else bool(ficha(nuevo).get("bucle", false))
	_suelo = sitio if sitio != null else aqui
	var m: Vector3 = mira if mira != null else hacia
	m.y = 0.0
	_rumbo = m.normalized() if m.length() > 0.001 else Vector3.BACK
	_meta_w = 1.0
	return true

## Deja de actuar: el personaje vuelve a su postura en `mezcla` segundos.
func para(mezcla := 0.4) -> void:
	_meta_w = 0.0
	_w_dur = maxf(mezcla, 0.01)

func activa() -> bool:
	return _clip != null and (w > 0.0 or _meta_w > 0.0)

## Un clip que no se repite ya llegó al final (se queda en su última postura hasta que se le pida otra cosa).
func acabada() -> bool:
	return _clip == null or (not _bucle and t >= _clip.dur - 0.001)

func dura() -> float:
	return _clip.dur if _clip else 0.0

func _base(rumbo: Vector3) -> Basis:
	var z := rumbo.normalized()
	return Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z)

## Dónde tiene ahora los pies (el clip puede andar): para mover al personaje cuando acabe o encadenar otro.
func sitio_ahora() -> Vector3:
	if _clip == null: return _suelo
	return _suelo + _base(_rumbo) * (_clip.paso(0.0, t) * _esc)

## Hacia dónde mira ahora (los clips que giran lo cuentan al acabar).
func rumbo_ahora() -> Vector3:
	if _clip == null: return _rumbo
	return _rumbo.rotated(Vector3.UP, _clip.rumbo_fin * smoothstep(0.0, 1.0, t / maxf(_clip.dur, 0.01)))

func avanza(dt: float) -> void:
	if _clip == null: return
	w = move_toward(w, _meta_w, dt / _w_dur)
	if w <= 0.0 and _meta_w <= 0.0:
		_clip = null
		_ant = {}
		id = ""
		return
	t += dt * ritmo
	if not _ant.is_empty():
		_ant.t = float(_ant.t) + dt * ritmo
		_mez = minf(_mez + dt / _mez_dur, 1.0)
		if _mez >= 1.0: _ant = {}
	if _bucle and _clip.dur < 0.3:      # una pose mantenida (apuntar, tiritar): no hay ciclo que fundir
		t = fmod(t, _clip.dur)
	elif _bucle and t >= _clip.dur - minf(MEZCLA_BUCLE, _clip.dur * 0.35):      # vuelve a empezar desde donde está, fundiéndose con su propio final
		var aqui := sitio_ahora()
		_ant = {"c": _clip, "t": t, "suelo": _suelo, "rumbo": _rumbo}
		_mez = 0.0
		_mez_dur = minf(MEZCLA_BUCLE, _clip.dur * 0.35)
		_suelo = aqui
		t = 0.0
	elif t > _clip.dur: t = _clip.dur

func aplica(sk: Skeleton3D) -> void:
	if _clip == null or w <= 0.0: return
	_esc = sk.global_transform.basis.get_scale().x
	if not _ant.is_empty() and _mez < 1.0:
		var a: ClipCuerpo = _ant.c
		var ta := minf(float(_ant.t), a.dur)
		a.aplica(sk, ta, w, (_ant.suelo as Vector3) + _base(_ant.rumbo) * (a.paso(0.0, ta) * _esc), _ant.rumbo)
		_clip.aplica(sk, t, w * smoothstep(0.0, 1.0, _mez), sitio_ahora(), _rumbo)
	else:
		_clip.aplica(sk, t, w, sitio_ahora(), _rumbo)
