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
var _gj: GestosCine           # la interpretación de quien juega
var _gs: GestosCine           # y la de Sebas
var _acto_j: Actuacion        # la actuación de cuerpo entero (capturas de actores) de quien juega; la de Sebas la lleva él
const SALE := 1.1               # lo que tarda la cámara en volver a la del juego
var _sale_t := -1.0             # volviendo a la cámara del juego (-1: no)
var _sale_de := Transform3D.IDENTITY
var _sale_fov := 50.0
var _cerca := 1.0               # cuánto se ha tenido que acercar la cámara para que nada la tape (1: nada)
var tapadas := 0                # fotogramas en que ha hecho falta
var choque: Variant = null       # punto (del mundo) donde chocan el puño los dos (null: no)
var _capt := false            # hay una captura puesta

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
	# quien habla mira al otro: la cámara se pone del lado del que escucha. Variante 0: plano medio por encima de su hombro
	# (se ven las manos de quien habla); variante 1: primer plano limpio
	var yo := j() if quien == "j" else s()
	var otro := s() if quien == "j" else j()
	var a := yo + Vector3.UP * OJOS
	var b := otro + Vector3.UP * OJOS
	var d := b - a
	d.y = 0.0
	var lejos := maxf(d.length(), 0.6)
	d = d.normalized() if d.length() > 0.05 else frente()
	var f := frente()
	# el lado: hacia delante de los dos (están hombro con hombro, mirando al mismo sitio), para verles la cara y no la nuca
	var lado := f - d * f.dot(d)
	lado = lado.normalized() if lado.length() > 0.05 else d.cross(Vector3.UP)
	if variante % 2 == 0:
		# por encima del hombro de quien escucha: su hombro en un borde del cuadro, no tapándolo
		var cam := b + d * (0.45 - empuja * 0.2) + lado * 1.55 + Vector3.UP * 0.16
		return [_libre(a, cam), a + Vector3.UP * -0.18 + lado * 0.12]
	# primer plano limpio: desde más allá de quien escucha y abierto a un lado, para que no entre en cuadro y se vea la cara de frente
	var cam2 := a + d * (lejos + 0.9 - empuja) + lado * 1.0 + Vector3.UP * 0.03
	return [_libre(a, cam2), a + Vector3.UP * 0.0]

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
	_actores()
	if is_instance_valid(run.hud) and is_instance_valid(run.hud._layer):
		run.hud._layer.visible = false
	if is_instance_valid(run.sebas) and is_instance_valid(run.sebas.rotulo):
		run.sebas.rotulo.visible = false
	_sig()

func _sig() -> void:
	_suelta_capturas()
	_k += 1
	_t = 0.0
	_cerca = 1.0
	_cov = {}
	if _k >= _planos.size():
		# la escena ha acabado: en vez de cortar, la cámara vuela hasta ponerse donde la del juego (salvo que el último plano pida corte)
		var ultimo: Dictionary = _planos[_planos.size() - 1] if not _planos.is_empty() else {}
		if _sale_t < 0.0 and not bool(ultimo.get("corte", false)) and _negro < 0.5 and run._cine and is_instance_valid(run.cine):
			_sale_t = 0.0
			_sale_de = run.cine.global_transform
			_sale_fov = run.cine.fov
			run.game.camera.snap()
			return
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
	if p.has("mando"):
		run.toma_mando(p.mando)
	_de = _vale(p.get("de", []))
	_a = _vale(p.get("a", p.get("de", [])))

func _vale(v: Variant) -> Array:
	return (v as Callable).call() if v is Callable else v

func salta() -> void:
	if not activa:
		return
	if _sale_t >= 0.0:                      # ya estaba acabando: se acaba
		_acaba(false)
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
	choque = null
	_sale_t = -1.0
	_fuera_actores()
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
	_bandas = move_toward(_bandas, 1.0 if activa and _sale_t < 0.0 else 0.0, real * (2.4 if activa and _sale_t < 0.0 else 1.6))
	_negro = move_toward(_negro, 0.0, real * 1.2)
	queue_redraw()
	if not activa:
		return
	_vida += real
	if _sale_t >= 0.0:
		# de la escena al juego, de un tirón: la cámara de cine va hasta donde espera la del juego y entonces se cambia
		_sale_t += real
		_saltar.visible = false
		var u := smoothstep(0.0, 1.0, clampf(_sale_t / SALE, 0.0, 1.0))
		var meta: Camera3D = run.game.camera.cam
		run.cine.global_transform = _sale_de.interpolate_with(meta.global_transform, u)
		run.cine.fov = lerpf(_sale_fov, meta.fov, u)
		if _sale_t >= SALE:
			_acaba(false)
		return
	_saltar.visible = _vida > 1.0
	var p: Dictionary = _planos[_k]
	_t += real
	if p.has("cobertura"):
		_cubre(p, real)
		return
	_actua("", "", p.get("miran"), String(p.get("senala", "")))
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
		if bool(p.get("vivo", false)):
			_de = _vale(p.de)
			_a = _vale(p.get("a", p.de))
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
	# un plano dura lo que dice, o hasta que pase algo (`hasta`: se pregunta cada fotograma; `tope`: por si no pasa nunca)
	var cumplido := _t >= dura
	if p.has("hasta"):
		cumplido = bool((p.hasta as Callable).call()) or _t >= float(p.get("tope", 14.0))
	if cumplido and not (bool(p.get("espera", false)) and run.charla.hablando() and _t < dura + 45.0):
		if p.has("lento"):
			Engine.time_scale = 1.0
		if p.has("mando"):
			run.toma_mando({})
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
	_actua(quien, texto, p.get("miran"), "", String(l[2]) if l.size() > 2 else "", int(_cov.get("n", 0)) if not _cov.is_empty() else 0)
	if quien != "" and (quien != String(_cov.quien) or texto != String(_cov.get("texto", ""))):
		var cambia_quien := quien != String(_cov.quien)
		_capturas(quien, texto, String(l[2]) if l.size() > 2 else "")
		_cov.quien = quien
		_cov["texto"] = texto
		if cambia_quien or float(_cov.t) > 5.0:
			_cov.n = int(_cov.n) + 1
			_cov.t = 0.0
			var n := int(_cov.n)
			var v := 1 if n % 3 == 0 or texto.length() > 110 else 0     # dos planos medios por cada primer plano; lo importante, de cerca
			_cov["lt"] = 0.0
			_cov["reac"] = []
			if quien == "SEBASTIÁN" or quien == "MÁXIMO" or quien == "TÚ":
				var qn := "s" if quien == "SEBASTIÁN" else "j"
				_cov.de = _cara(qn, v, 0.0)
				_cov.a = _cara(qn, v, 0.3)
				_cov["mm"] = 40.0 if v == 0 else (85.0 if texto.length() > 110 else 65.0)
				# en las frases largas, a media frase, un plano de quien escucha: su reacción
				if Dialogo.dura(texto) > 5.0:
					var otro := "j" if qn == "s" else "s"
					_cov.reac = [_cara(otro, 1, 0.0), _cara(otro, 1, 0.2), Dialogo.dura(texto)]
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
	_sigue_capturas(quien)
	_cov["lt"] = float(_cov.get("lt", 0.0)) + real
	# insertos: cuando la frase habla de algo que hay que ver (una estrella fugaz), el plano va a eso un momento
	var ins: Dictionary = p.get("insertos", {})
	for clave: String in ins:
		if texto.contains(clave) and float(_cov.lt) > 0.5 and float(_cov.lt) < clampf(Dialogo.dura(texto) * 0.8, 2.0, 3.6):
			var q: Array = (ins[clave] as Callable).call()
			_pon(q[0], q[1], float(q[2]), 0.0, 0.006)
			return
	var rc: Array = _cov.get("reac", [])
	if rc.size() == 3 and float(_cov.lt) > float(rc[2]) * 0.48 and float(_cov.lt) < float(rc[2]) * 0.48 + 1.9:
		var er := clampf((float(_cov.lt) - float(rc[2]) * 0.48) / 1.9, 0.0, 1.0)
		_pon(((rc[0] as Array)[0] as Vector3).lerp((rc[1] as Array)[0], er), (rc[0] as Array)[1], 70.0, 0.0, 0.01)
		return
	var e := smoothstep(0.0, 1.0, clampf(float(_cov.t) / 7.0, 0.0, 1.0))
	_pon(((_cov.de as Array)[0] as Vector3).lerp((_cov.a as Array)[0], e), ((_cov.de as Array)[1] as Vector3).lerp((_cov.a as Array)[1], e), float(_cov.mm), 0.0, 0.012)

## Nada entre la cámara y ellos. Si una pared, un murete o un trasto se cruza entre la cámara y a quien se está mirando,
## la cámara se adelanta hasta pasarlo (de golpe: mejor un salto que un fotograma tapado) y luego vuelve despacio a su sitio.
func _despeja(pos: Vector3, mira: Vector3) -> Vector3:
	if not is_instance_valid(run.player) or not run.player.is_inside_tree():
		return pos
	# a quién se mira: al que esté más cerca del punto de mira (si el plano mira a otra cosa, lejos de los dos, no hay a quién tapar)
	var quien := j() + Vector3.UP * 1.05
	var lejos := quien.distance_to(mira)
	if is_instance_valid(run.sebas) and is_instance_valid(run.sebas.cuerpo) and run.sebas.cuerpo.visible:
		var cs := s() + Vector3.UP * 1.05
		if cs.distance_to(mira) < lejos:
			quien = cs
			lejos = cs.distance_to(mira)
	var tramo := pos - quien
	var largo := tramo.length()
	if lejos > 9.0 or largo < 1.0 or largo > 70.0:
		_cerca = 1.0
		return pos
	var esp := run.player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(quien, pos, 1)
	var fuera: Array[RID] = [run.player.get_rid()]
	if is_instance_valid(run.sebas) and run.sebas.cuerpo is CollisionObject3D:
		fuera.append((run.sebas.cuerpo as CollisionObject3D).get_rid())
	q.exclude = fuera
	var r := esp.intersect_ray(q)
	var quiere := 1.0
	if not r.is_empty():
		quiere = clampf((quien.distance_to(r.position) - 0.35) / largo, minf(0.9 / largo, 1.0), 1.0)
	_cerca = quiere if quiere < _cerca else move_toward(_cerca, quiere, 0.012)
	if _cerca >= 0.999:
		return pos
	tapadas += 1
	return quien + tramo * _cerca

func _pon(pos: Vector3, mira: Vector3, mm: float, ladeo: float, mano: float) -> void:
	pos = _despeja(pos, mira)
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
	# subtítulos, sobre la banda de abajo: quién habla, en su color, y lo que dice
	var l := run.charla.linea() if activa else []
	if l.size() > 1 and run.charla._a > 0.01:
		var op: float = run.charla._a
		var k := h / 720.0
		var fs := int(22.0 * k)
		var ancho := minf(w * 0.74, 940.0 * k)
		var f := HudEstilo.recta(fs, 0.03, 600)
		var txt := String(l[1])
		var alto_t := f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, ancho, fs, 3).y
		var y := h - alto * 0.5 - alto_t * 0.5 + 2.0 * k
		var c: Color = Dialogo.COLOR.get(String(l[0]), Color("f5f8ff"))
		draw_string(HudEstilo.recta(int(12.0 * k), 0.28, 700), Vector2((w - ancho) * 0.5, y - 5.0 * k), String(l[0]), HORIZONTAL_ALIGNMENT_CENTER, ancho, int(12.0 * k), Color(c, op * 0.95))
		draw_multiline_string(f, Vector2((w - ancho) * 0.5, y + fs * 0.9), txt, HORIZONTAL_ALIGNMENT_CENTER, ancho, fs, 3, Color(1, 1, 1, op))

# ------------------------------------------------------------------ la interpretación
func _actores() -> void:
	_fuera_actores()
	if not is_instance_valid(run.sebas) or run.sebas.rig == null or run.sebas.rig_j == null:
		return
	run.sebas.en_escena = true
	if run.sebas.rig_j.human != null and "acto" in run.sebas.rig_j.human:
		_acto_j = Actuacion.new()
		run.sebas.rig_j.human.acto = _acto_j
	for q: Array in [[run.sebas.rig_j, "j"], [run.sebas.rig, "s"]]:
		var rig: BodyRig = q[0]
		if rig.human == null or rig.human.skeleton == null:
			continue
		var g := GestosCine.new()
		g.fase = 0.0 if q[1] == "j" else 1.9
		# cada uno a su manera: Sebas es expresivo y rápido con las manos; Máximo, contenido
		g.vigor = 0.92 if q[1] == "j" else 1.15
		g.ritmo = 0.86 if q[1] == "j" else 1.1
		rig.human.skeleton.add_child(g)
		if q[1] == "j":
			_gj = g
		else:
			_gs = g

func _fuera_actores() -> void:
	for g: GestosCine in [_gj, _gs]:
		if is_instance_valid(g):
			g.queue_free()
	_gj = null
	_gs = null
	_suelta_capturas()
	_acto_j = null
	if is_instance_valid(run.sebas):
		run.sebas.en_escena = false
	if is_instance_valid(AtletaMirada.mio):
		AtletaMirada.mio.sitio = null
		AtletaMirada.mio.gesto_fijo = null
	if is_instance_valid(run.sebas) and is_instance_valid(run.sebas.mirada):
		run.sebas.mirada.sitio = null
		run.sebas.mirada.gesto_fijo = null

## Cuánto tiene que volverse un cuerpo (que mira hacia `f`) para encarar el punto `a` desde `de`
func _vuelta(de: Vector3, f: Vector3, a: Vector3) -> float:
	var d := a - de
	d.y = 0.0
	if d.length() < 0.2 or f.length() < 0.01:
		return 0.0
	return clampf(f.signed_angle_to(d.normalized(), Vector3.UP), -1.0, 1.0) * 0.85

## Lo que hacen los dos en este instante: quién habla (gesticula), quién escucha (asiente, reacciona), adónde miran
func _actua(quien: String, texto: String, miran: Variant, senala: String, gesto := "", n := 0) -> void:
	if not is_instance_valid(_gj) or not is_instance_valid(_gs):
		return
	var pj := j()
	var ps := s()
	var fj := frente()
	var fs := -run.sebas.cuerpo.global_transform.basis.z
	fs.y = 0.0
	fs = fs.normalized() if fs.length() > 0.01 else fj
	var cj := pj + Vector3.UP * OJOS
	var cs := ps + Vector3.UP * OJOS
	var punto: Variant = (miran as Callable).call() if miran is Callable else miran
	var habla_j := quien == "MÁXIMO" or quien == "TÚ"
	var habla_s := quien == "SEBASTIÁN"
	if _capt:
		# con una captura de actor puesta, el cuerpo ya actúa: mis gestos se apartan (queda la mirada y la cara)
		for g: GestosCine in [_gj, _gs]:
			g.habla = 0.0
			g.escucha = 0.0
			g.gira = 0.0
			g.postura = ""
			g.niega = 0.0
			g.senala = null
		# …salvo que la captura sea solo «estar de pie»: entonces las manos dicen lo que dice la frase
		if habla_j and bool(_cov.get("nj", false)):
			_gj.habla = 1.0
			_gj.frase(texto, gesto)
		if habla_s and bool(_cov.get("ns", false)):
			_gs.habla = 1.0
			_gs.frase(texto, gesto)
		_caras(quien, texto, punto, cj, cs)
		return
	if habla_j:
		_gj.frase(texto, gesto)
	if habla_s:
		_gs.frase(texto, gesto)
	_gj.habla = 1.0 if habla_j else 0.0
	_gs.habla = 1.0 if habla_s else 0.0
	_gj.escucha = 1.0 if habla_s else 0.0
	_gs.escucha = 1.0 if habla_j else 0.0
	# con qué mano: cambia de una frase a otra; si la frase es larga o va con exclamación, las dos
	var semilla := texto.length()
	var m := 2 if texto.length() > 70 or texto.contains("!") else semilla % 2
	if habla_j:
		_gj.mano = m
	if habla_s:
		_gs.mano = m
	_gj.gira = _vuelta(pj, fj, punto if punto is Vector3 else cs)
	_gs.gira = _vuelta(ps, fs, punto if punto is Vector3 else cj)
	# lo que hace cada uno con las manos cuando calla: Máximo se las lleva a la cintura de vez en cuando; quien piensa,
	# a la barbilla. Y quien oye un «no» que no comparte, niega con la cabeza
	_gj.postura = "cintura" if habla_s and n % 3 == 1 else ("cara" if habla_j and gesto == "pensativo" else "")
	_gs.postura = "cintura" if habla_j and n % 4 == 2 else ("cara" if habla_s and gesto == "pensativo" else "")
	_gj.niega = 1.0 if habla_j and texto.begins_with("No") else 0.0
	_gs.niega = 1.0 if habla_s and texto.begins_with("No") else 0.0
	if gesto == "serio":
		_gj.habla *= 0.55
		_gs.habla *= 0.55
	_gj.senala = punto if senala == "j" and punto is Vector3 else null
	_gs.senala = punto if senala == "s" and punto is Vector3 else null
	# chocan el puño: cada uno lleva el de dentro (el del lado del otro) al mismo punto, entre los dos
	_gj.toca = null
	_gs.toca = null
	if choque != null:
		var sebas_a_la_derecha := (ps - pj).dot(fj.cross(Vector3.UP)) > 0.0
		_gj.mano = 0 if sebas_a_la_derecha else 1
		_gs.mano = 1 if (pj - ps).dot(fs.cross(Vector3.UP)) < 0.0 else 0
		_gj.toca = choque
		_gs.toca = choque
		_gj.gira = _vuelta(pj, fj, ps) * 0.6
		_gs.gira = _vuelta(ps, fs, pj) * 0.6
		_gj.postura = ""
		_gs.postura = ""
	_caras(quien, texto, punto, cj, cs)

## Los ojos y la cara de cada uno: adónde miran y cómo reacciona quien escucha
func _caras(quien: String, texto: String, punto: Variant, cj: Vector3, cs: Vector3) -> void:
	var habla_j := quien == "MÁXIMO" or quien == "TÚ"
	var habla_s := quien == "SEBASTIÁN"
	var mj: AtletaMirada = run.sebas.rig_j.human.mirada if run.sebas.rig_j != null and run.sebas.rig_j.human != null else null
	var ms := run.sebas.mirada
	if is_instance_valid(mj):
		mj.sitio = punto if punto is Vector3 else cs
		# quien escucha reacciona a lo que oye: cejas arriba con las preguntas, media sonrisa con las bromas, ceño con lo serio
		mj.gesto_fijo = _reaccion(texto) if habla_s else (_emocion() if habla_j else null)
	if is_instance_valid(ms):
		ms.sitio = punto if punto is Vector3 else cj
		ms.gesto_fijo = _reaccion(texto) if habla_j else (_emocion() if habla_s else null)

func _reaccion(texto: String) -> Array:
	if texto.contains("?"):
		return [0.0, 0.05, 0.55, 0.0]
	if texto.contains("!"):
		return [0.05, 0.25, 0.45, 0.0]
	if texto.length() > 90:
		return [0.0, 0.0, 0.1, 0.35]
	return [0.0, 0.18, 0.15, 0.0]

## La dirección de actores de las escenas escritas: por cada frase, [lo que hace quien la dice, lo que hace quien la oye].
## Se elige por lo que muestra de verdad cada captura (su ficha en el catálogo), no por su nombre.
const ACTOS := {"s_demo": [
	["senala_y_avisa", "espera", "sorpresa"],          # «No te muevas. Mira al fondo.»: avisa, con los ojos muy abiertos
	["idle_talking", "habla_escucha", "sorpresa"],     # «Lo estoy mirando. Dime que es una montaña.»
	["reject", "habla_escucha", "serio"],              # «Las montañas no tienen manos.»: las manos por delante, que no
	["confused", "espera", "duda"],                    # «¿Está vivo?»: la mano a la cabeza, sin entender
	["encoge_hombros", "habla_escucha", "duda"],       # «No lo sé…»: se encoge de hombros, y luego explica
	["idle_talking", "habla_escucha", "ironia"],       # «Pues tu cuento mide trescientos metros.»: media sonrisa
	["habla_explica", "espera", "serio"],              # «Y lleva ahí desde antes de que hubiera nadie…»
	["idle_talking", "espera", "ternura"],             # «¿Tienes miedo?»: lo pregunta bajito
	["habla_explica", "habla_escucha", "emocion"],     # «Mucho. Pero de pequeño…»: lo cuenta despacio, tocado
	["idle_talking", "habla_escucha", "decidido"],     # «Entonces vamos a verlo de cerca.»
	["confused", "espera", "alegre"],                  # «¿Así, sin plan?»: se le escapa la risa
	["encoge_hombros", "rie", "ironia"]]}              # «El plan es no caernos.»: y el otro se ríe

## La cara de cada emoción al empezar la frase: [boca, sonrisa, cejas, ceño]. Dura un instante y luego deja hablar a la boca.
const EMOCIONES := {
	"sorpresa": [0.35, 0.0, 0.95, 0.0], "alegre": [0.12, 0.75, 0.35, 0.0], "serio": [0.0, -0.1, 0.0, 0.6], "duda": [0.0, 0.0, 0.6, 0.3],
	"ironia": [0.0, 0.45, 0.55, 0.1], "ternura": [0.0, 0.3, 0.3, 0.0], "emocion": [0.05, 0.1, 0.45, 0.35], "decidido": [0.0, 0.15, 0.0, 0.45],
	"pensativo": [0.0, 0.0, 0.2, 0.4]}

## Qué captura le toca a una frase que no tiene dirección escrita: según lo que dice
func _elige(texto: String, gesto: String, antes: String) -> String:
	var t := texto.to_lower()
	if t.contains("no lo sé") or t.contains("no sé") or t.contains("ni idea"):
		return "encoge_hombros"
	if gesto == "alegre" and texto.length() < 40:
		return "rie"
	if t.contains("mira") and texto.contains("!"):
		return "senala_y_avisa"
	if t.begins_with("no ") or t.begins_with("no,") or t.begins_with("no."):
		return "reject"
	if texto.contains("?") and texto.length() < 45:
		return "confused"
	# lo demás: hablar, alternando la manera para no repetir el mismo gesto dos veces seguidas
	return "idle_talking" if antes == "habla_explica" else "habla_explica"

## Capturas de actores para la conversación: cada frase lleva el gesto que le corresponde; quien escucha, el suyo.
## De cuerpo entero, cada uno en su sitio y vuelto hacia el otro.
func _capturas(quien: String, texto: String, gesto: String) -> void:
	if _acto_j == null or not is_instance_valid(run.sebas) or not run.sebas.has_method("actua"):
		return
	var habla_j := quien == "MÁXIMO" or quien == "TÚ"
	if not habla_j and quien != "SEBASTIÁN":
		return
	if not _cov.has("pj"):
		_cov["pj"] = j()
		_cov["ps"] = s()
		_cov["cj"] = ""
		_cov["cs"] = ""
	var pj: Vector3 = _cov.pj
	var ps: Vector3 = _cov.ps
	var hacia := ps - pj
	hacia.y = 0.0
	if hacia.length() < 0.3:
		return
	var escrita: Array = ACTOS.get(run.charla._id, [])
	_cov["emo"] = gesto                       # la emoción de la frase: la del guion, o la de la dirección escrita
	var k: int = run.charla._n
	var dice := ""
	var oye := ""
	if k >= 0 and k < escrita.size():
		dice = String(escrita[k][0])
		oye = String(escrita[k][1])
		if (escrita[k] as Array).size() > 2:
			_cov.emo = String(escrita[k][2])
	else:
		dice = _elige(texto, gesto, String(_cov.cj) if habla_j else String(_cov.cs))
		oye = ["idle_listening", "habla_escucha", "espera"][k % 3]
	# hablar «en general» no es un gesto: el cuerpo se queda de pie y las manos hacen el gesto de lo que dice.
	# Y una captura que ya ha salido hace poco no se repite
	var hechas: Array = _cov.get("hj" if habla_j else "hs", [])
	var neutro := dice in ["idle_talking", "habla_explica"] or hechas.slice(maxi(0, hechas.size() - 3)).has(dice)
	if neutro:
		dice = "idle_subtle"
	else:
		hechas.append(dice)
		_cov["hj" if habla_j else "hs"] = hechas
	_cov["nj"] = neutro and habla_j
	_cov["ns"] = neutro and not habla_j
	var cat := Actuacion.catalogo()
	if not cat.has(dice):
		dice = "habla_explica"
	if not cat.has(oye):
		oye = "habla_escucha"
	# no del todo de frente: tres cuartos, abiertos hacia donde miraban, como se habla de pie con alguien al lado
	var f := frente()
	var dj := (hacia.normalized() * 0.75 + f * 0.25).normalized()
	var ds := (-hacia.normalized() * 0.75 + f * 0.25).normalized()
	var para_j := dice if habla_j else oye
	var para_s := oye if habla_j else dice
	if para_j != String(_cov.cj):                    # si ya está en ello, sigue: no vuelve a empezar el gesto
		_acto_j.pon(para_j, pj, dj)
		_cov.cj = para_j
	if para_s != String(_cov.cs):
		run.sebas.actua(para_s, ps, ds)
		_cov.cs = para_s
	_capt = true

## Un gesto corto (encogerse de hombros, negar) se acaba antes que la frase: entonces sigue hablando o escuchando
func _sigue_capturas(quien: String) -> void:
	if not _capt or not _cov.has("pj"):
		return
	var habla_j := quien == "MÁXIMO" or quien == "TÚ"
	if _acto_j != null and _acto_j.activa() and _acto_j.acabada():
		_cov.cj = "idle_talking" if habla_j else "habla_escucha"
		_acto_j.pon(String(_cov.cj))
	if "acto" in run.sebas and run.sebas.acto != null and run.sebas.acto.activa() and run.sebas.acto.acabada():
		_cov.cs = "habla_escucha" if habla_j else "idle_talking"
		run.sebas.actua(String(_cov.cs))

func _suelta_capturas() -> void:
	if not _capt:
		return
	_capt = false
	if _acto_j != null:
		_acto_j.para()
	if is_instance_valid(run.sebas) and "acto" in run.sebas and run.sebas.acto != null:
		run.sebas.acto.para()

## La emoción de quien habla, en la cara: al empezar la frase y otra vez hacia la mitad; el resto del tiempo, la boca habla
func _emocion() -> Variant:
	var e := String(_cov.get("emo", ""))
	if not EMOCIONES.has(e):
		return null
	var t := float(_cov.get("lt", 0.0))
	if t < 0.55 or (t > 2.6 and t < 3.0):
		return EMOCIONES[e]
	return null
