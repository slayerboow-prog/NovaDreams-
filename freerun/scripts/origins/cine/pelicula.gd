class_name Pelicula
extends Control
## El director de las escenas de película. Una escena es una lista de planos; cada plano coloca la cámara de cine con su
## óptica (en milímetros, como en un rodaje), la mueve (travelling, grúa, órbita) y puede lanzar una conversación.
## Las conversaciones se cubren solas en plano y contraplano según quién habla. Mientras dura: bandas de cine, sin botones,
## nadie toca el mando, y un botón para saltarla.
##   run.pelicula.rueda("nombre", [plano, plano…], func(): lo que pasa al acabar)
## Un plano: {dura, de: [cámara, mira], a: [cámara, mira], mm | [mm0, mm1], ladeo, mano, lento, hace, sigue, son, charla,
##   espera (aguanta hasta que acabe la conversación)}  o  {cobertura: id}  (la conversación entera, plano y contraplano)

const SENSOR := 19.2          # alto del sensor de la cámara de referencia: con 24 mm da unos 44° de campo
const OJOS := 1.58

var run: SaltoRun
var activa := false
var nombre := ""
var rodadas := {}             # nombre: cuántos planos se vieron (para las pruebas)
var _planos: Array = []
var _k := -1
var _t := 0.0
var _vida := 0.0
var _fin := Callable()
var _bandas := 0.0
var _saltar: Button
var _de := []
var _a := []
var _cov := {}
var _negro := 0.0

static func campo(mm: float) -> float:
	return rad_to_deg(2.0 * atan(SENSOR * 0.5 / mm))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_saltar = Button.new()
	_saltar.text = "SALTAR  ▸▸"
	_saltar.flat = true
	_saltar.focus_mode = Control.FOCUS_NONE
	_saltar.add_theme_font_override("font", HudEstilo.recta(14, 1.0, 600))
	_saltar.add_theme_font_size_override("font_size", 14)
	_saltar.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_saltar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_saltar.offset_left = -170.0
	_saltar.offset_right = -24.0
	_saltar.offset_top = 8.0
	_saltar.offset_bottom = 40.0
	_saltar.visible = false
	_saltar.pressed.connect(salta)
	add_child(_saltar)

# ------------------------------------------------------------------ quién está dónde
func j() -> Vector3:
	return run.player.global_position

func s() -> Vector3:
	if is_instance_valid(run.sebas) and is_instance_valid(run.sebas.cuerpo):
		return run.sebas.cuerpo.global_position
	return j() + run.player.global_transform.basis.x * 1.1

func frente() -> Vector3:
	var f := -run.player.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func medio() -> Vector3:
	return (j() + s()) * 0.5

# ------------------------------------------------------------------ los planos de siempre
## Plano americano de los dos, de frente: se les ve de las rodillas arriba, con lo que tienen detrás
func dos(dura := 4.0, mm: Variant = 35.0, lado := 1.0, lejos := 4.2, empuja := 0.6) -> Dictionary:
	return {"dura": dura, "mm": mm, "de": func() -> Array:
		var f := frente()
		var d := f.cross(Vector3.UP)
		var m := medio()
		return [m + f * lejos + d * lado * 1.0 + Vector3.UP * 1.3, m + Vector3.UP * 1.32], "a": func() -> Array:
		var f := frente()
		var d := f.cross(Vector3.UP)
		var m := medio()
		return [m + f * (lejos - empuja) + d * lado * 0.6 + Vector3.UP * 1.36, m + Vector3.UP * 1.36]}

## De espaldas a los dos, hacia lo que miran: la cámara sube y descubre el sitio
func espaldas(dura := 5.0, mm: Variant = 24.0, sube := 1.6, atras := 3.4, mira_lejos := 60.0, mira_alto := 6.0) -> Dictionary:
	return {"dura": dura, "mm": mm, "de": func() -> Array:
		var f := frente()
		var m := medio()
		return [m - f * atras + Vector3.UP * 1.5, m + f * mira_lejos + Vector3.UP * mira_alto * 0.4], "a": func() -> Array:
		var f := frente()
		var m := medio()
		return [m - f * (atras + 0.8) + Vector3.UP * (1.5 + sube), m + f * mira_lejos + Vector3.UP * mira_alto]}

## Gran plano general: la cámara, lejos, va de un sitio a otro sin dejar de mirar al mismo punto (o a los dos)
func general(de: Vector3, a: Vector3, mira: Variant = null, dura := 6.0, mm: Variant = 18.0) -> Dictionary:
	return {"dura": dura, "mm": mm, "de": func() -> Array: return [de, mira if mira is Vector3 else medio() + Vector3.UP], "a": func() -> Array: return [a, mira if mira is Vector3 else medio() + Vector3.UP]}

## Órbita alrededor de un punto
func orbita(centro: Variant, radio: float, a0: float, a1: float, alto: float, dura := 5.0, mm: Variant = 35.0) -> Dictionary:
	return {"dura": dura, "mm": mm, "orbita": [centro, radio, a0, a1, alto]}

## Primer plano de uno de los dos ("j" o "s"), tres cuartos
func primer(quien := "j", dura := 3.0, mm := 60.0) -> Dictionary:
	return {"dura": dura, "mm": mm, "de": func() -> Array: return _cara(quien, 0, 0.0), "a": func() -> Array: return _cara(quien, 0, 0.25)}

func _cara(quien: String, variante: int, empuja: float) -> Array:
	var yo := j() if quien == "j" else s()
	var a := yo + Vector3.UP * OJOS
	# de frente a él, tres cuartos: hacia donde mira de verdad su cuerpo (Sebas, parado, se vuelve hacia quien juega)
	var f := frente()
	if quien == "s" and is_instance_valid(run.sebas) and is_instance_valid(run.sebas.cuerpo):
		f = -run.sebas.cuerpo.global_transform.basis.z
		f.y = 0.0
		f = f.normalized() if f.length() > 0.01 else frente()
	var d := f.cross(Vector3.UP)
	var lado := 1.0 if variante % 2 == 0 else -1.0
	var cam := a + f * (2.35 - empuja) + d * lado * 0.75 + Vector3.UP * 0.04
	return [_libre(a, cam), a + Vector3.UP * 0.03]

## Si entre lo que se mira y la cámara hay una pared, la cámara se pone delante de la pared
func _libre(mira: Vector3, cam: Vector3) -> Vector3:
	var esp := run.player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(mira, cam, 1)
	q.exclude = [run.player.get_rid()]
	var r := esp.intersect_ray(q)
	if r.is_empty():
		return cam
	return (r.position as Vector3) + (mira - cam).normalized() * 0.3

# ------------------------------------------------------------------ rodar
func rueda(nom: String, planos: Array, al_acabar := Callable()) -> void:
	if activa:
		_acaba(true)
	nombre = nom
	_planos = planos
	_fin = al_acabar
	_k = -1
	_vida = 0.0
	activa = true
	rodadas[nom] = 0
	run.toma_mando({})
	run.game.ui.show_hud(false)
	if is_instance_valid(run.hud) and is_instance_valid(run.hud._layer):
		run.hud._layer.visible = false
	if is_instance_valid(run.sebas) and is_instance_valid(run.sebas.rotulo):
		run.sebas.rotulo.visible = false
	_sig()

func _sig() -> void:
	_k += 1
	_t = 0.0
	_cov = {}
	if _k >= _planos.size():
		_acaba(false)
		return
	rodadas[nombre] = _k + 1
	var p: Dictionary = _planos[_k]
	if p.has("hace"):
		(p.hace as Callable).call()
	if p.has("son"):
		run.son(String(p.son))
	if p.has("negro"):
		_negro = 1.0
	if p.has("cobertura"):
		# la conversación puede venir ya empezada (se dijo al llegar): entonces se cubre lo que quede
		var id := String(p.cobertura)
		if run.charla._id != id and not run.charla._cola.has(id) and not run.charla.di(id, true):
			_sig()
		return
	if p.has("charla"):
		run.charla.di(String(p.charla), true)
	_de = _vale(p.get("de", []))
	_a = _vale(p.get("a", p.get("de", [])))

func _vale(v: Variant) -> Array:
	return (v as Callable).call() if v is Callable else v

func salta() -> void:
	if not activa:
		return
	# lo que los planos que faltan iban a hacer, se hace; lo que iban a decir, se da por dicho
	for i in range(_k + 1, _planos.size()):
		var p: Dictionary = _planos[i]
		if p.has("hace"):
			(p.hace as Callable).call()
	for p: Dictionary in _planos:
		for c: String in ["cobertura", "charla"]:
			if p.has(c):
				run.charla.dichas[String(p[c])] = true
	run.charla.calla()
	if run.charla._id != "":
		run.charla._id = ""
		run.charla._voz.stop()
	_acaba(true)

func _acaba(cortada: bool) -> void:
	activa = false
	Engine.time_scale = 1.0
	_saltar.visible = false
	run.camara_fuera()
	run.suelta_mando()
	run.game.ui.show_hud(true)
	if is_instance_valid(run.hud) and is_instance_valid(run.hud._layer):
		run.hud._layer.visible = true
	if is_instance_valid(run.sebas) and is_instance_valid(run.sebas.rotulo):
		run.sebas.rotulo.visible = true
	var f := _fin
	_fin = Callable()
	_planos = []
	if f.is_valid():
		f.call()
	if cortada:
		_negro = 0.0

func tick(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	_bandas = move_toward(_bandas, 1.0 if activa else 0.0, real * (2.4 if activa else 1.6))
	_negro = move_toward(_negro, 0.0, real * 1.2)
	queue_redraw()
	if not activa:
		return
	_vida += real
	_saltar.visible = _vida > 1.0
	var p: Dictionary = _planos[_k]
	_t += real
	if p.has("cobertura"):
		_cubre(p, real)
		return
	var dura := float(p.get("dura", 4.0))
	var u := clampf(_t / dura, 0.0, 1.0)
	var e := u if String(p.get("suave", "io")) == "lin" else smoothstep(0.0, 1.0, u)
	var pos: Vector3
	var mira: Vector3
	if p.has("orbita"):
		var o: Array = p.orbita
		var c: Vector3 = (o[0] as Callable).call() if o[0] is Callable else o[0]
		var an := lerpf(float(o[2]), float(o[3]), e)
		pos = _libre(c, c + Vector3(sin(an) * float(o[1]), float(o[4]), cos(an) * float(o[1])))
		mira = c
	else:
		pos = (_de[0] as Vector3).lerp(_a[0], e)
		mira = (_de[1] as Vector3).lerp(_a[1], e)
	var mm: Variant = p.get("mm", 24.0)
	var foco := lerpf(float(mm[0]), float(mm[1]), e) if mm is Array else float(mm)
	var ld: Variant = p.get("ladeo", 0.0)
	var ladeo := lerpf(float(ld[0]), float(ld[1]), e) if ld is Array else float(ld)
	_pon(pos, mira, foco, ladeo, float(p.get("mano", 0.0)))
	if p.has("lento"):
		Engine.time_scale = float(p.lento)
	if p.has("sigue"):
		(p.sigue as Callable).call(u, real)
	if _t >= dura and not (bool(p.get("espera", false)) and run.charla.hablando() and _t < dura + 45.0):
		if p.has("lento"):
			Engine.time_scale = 1.0
		_sig()

## La conversación, en plano y contraplano: cada vez que cambia quien habla, corta
func _cubre(p: Dictionary, real: float) -> void:
	var l := run.charla.linea()
	var quien := String(l[0]) if l.size() > 1 else ""
	if _cov.is_empty():
		_cov = {"quien": "", "n": 0, "t": 0.0, "visto": false, "de": [], "a": []}
	if quien != "":
		_cov.visto = true
	if (quien == "" and (_cov.visto or _t > 2.5) and not run.charla.hablando()) or _t > 120.0:
		_sig()
		return
	var texto := String(l[1]) if l.size() > 1 else ""
	if quien != "" and (quien != String(_cov.quien) or texto != String(_cov.get("texto", ""))):
		var cambia_quien := quien != String(_cov.quien)
		_cov.quien = quien
		_cov["texto"] = texto
		if cambia_quien or float(_cov.t) > 5.0:
			_cov.n = int(_cov.n) + 1
			_cov.t = 0.0
			var n := int(_cov.n)
			if quien == "SEBASTIÁN":
				_cov.de = _cara("s", n % 2, 0.0)
				_cov.a = _cara("s", n % 2, 0.3)
				_cov["mm"] = 50.0 if n % 2 == 1 else 62.0
			elif quien == "MÁXIMO" or quien == "TÚ":
				_cov.de = _cara("j", 0, 0.0)
				_cov.a = _cara("j", 0, 0.3)
				_cov["mm"] = 58.0 if n % 3 != 0 else 75.0
			else:
				var d := dos(8.0, 35.0, 1.0 if n % 2 == 0 else -1.0)
				_cov.de = (d.de as Callable).call()
				_cov.a = (d.a as Callable).call()
				_cov["mm"] = 35.0
	if (_cov.de as Array).is_empty():
		var d := dos(8.0, 35.0)
		_cov.de = (d.de as Callable).call()
		_cov.a = (d.a as Callable).call()
		_cov["mm"] = 35.0
	_cov.t = float(_cov.t) + real
	var e := smoothstep(0.0, 1.0, clampf(float(_cov.t) / 7.0, 0.0, 1.0))
	_pon(((_cov.de as Array)[0] as Vector3).lerp((_cov.a as Array)[0], e), ((_cov.de as Array)[1] as Vector3).lerp((_cov.a as Array)[1], e), float(_cov.mm), 0.0, 0.012)

func _pon(pos: Vector3, mira: Vector3, mm: float, ladeo: float, mano: float) -> void:
	if mano > 0.0:
		var t := _vida
		pos += Vector3(sin(t * 1.7) + sin(t * 4.1) * 0.4, sin(t * 2.3 + 1.0) + sin(t * 5.2) * 0.35, sin(t * 1.3 + 2.0)) * mano
	run.camara_plano(pos, mira, campo(mm), ladeo)

func _draw() -> void:
	if _bandas <= 0.001 and _negro <= 0.001:
		return
	var w := size.x
	var h := size.y
	var alto := maxf((h - w / 2.39) * 0.5, h * 0.085) * smoothstep(0.0, 1.0, _bandas)
	draw_rect(Rect2(0, 0, w, alto), Color.BLACK)
	draw_rect(Rect2(0, h - alto, w, alto), Color.BLACK)
	if _negro > 0.001:
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, _negro))
