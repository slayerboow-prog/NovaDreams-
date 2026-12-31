class_name Prologo
extends Control
## LA PRESENTACIÓN DE PELÍCULA DE ORIGINS. Delante del capítulo 1: la leyenda en negro, el Ancestral entre la tormenta, el
## título, Barcelona con su fecha, y Sebas presentando en off a Máximo y a sí mismo con la imagen congelada. Y delante de
## cada capítulo, su cartel. Se puede saltar. Todo lo rueda el director de siempre (Pelicula): esto pone lo que va encima.
##   Prologo.abre(run, ["CAPÍTULO 1", "LA CAÍDA DE LA TARDE", ""], true)

const NOMBRE := "prologo"
const LEYENDA := ["Antes de que hubiera años que contar, alguien encendió las estrellas.", "Dicen que uno de ellos sigue ahí, dormido.", "Casi nadie lo cree."]
const LEYENDA_DURA := [5.4, 4.4, 3.8]
const LUGAR := "BARCELONA"
const FECHA := "29 de diciembre de 2026 · 18:40"
const FICHAS := {"j": ["MÁXIMO", "", "«No mira abajo. Nunca.»"], "s": ["SEBASTIÁN «SEBAS»", "32 AÑOS", "«Paga las cenas.»"]}
const ORO := Color(1.0, 0.76, 0.16)
const HUESO := Color(0.95, 0.92, 0.86)

## Las pruebas que juegan la misión de principio a fin entran sin presentación (la presentación tiene la suya)
static var sin_presentacion := false

var run: SaltoRun
var cap: Array = []
var entero := false
var activo := false
var planos := 0                         # cuántos planos tiene lo que se rueda
var vistos := {}                        # lo que ha llegado a salir en pantalla (para las pruebas)
var _fondo: ColorRect
var _gris: ColorRect
var _anc: TextureRect
var _vp: SubViewport
var _cam: Camera3D
var _tinta: Control
var _caja: Control
var _rot: TituloCine
var _negro := 0.0
var _negro_a := 0.0
var _negro_v := 1.2
var _ley := ""
var _ley_t := 0.0
var _ley_d := 0.0
var _lugar_t := -99.0                   # segundos desde que empezó a escribirse (-99: no está)
var _lugar_sale := -1.0
var _ficha: Array = []
var _ficha_t := 0.0
var _ficha_lado := -1.0
var _flash := 0.0
var _anc_a := 0.0
var _anc_t := 0.0
var _gris_a := 0.0
var _gris_f := 0.0
var _sub := ""
var _sub_t := -1.0
var _sub_d := 0.0

static func abre(r: SaltoRun, capitulo: Array, completo: bool) -> Prologo:
	var p := Prologo.new()
	p.run = r
	p.cap = capitulo
	p.entero = completo
	r._capa.add_child(p)
	p._empieza()
	return p

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gris = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cine/congela.gdshader")
	_gris.material = m
	_gris.visible = false
	_fondo = ColorRect.new()
	_fondo.color = Color(0, 0, 0, 0)
	_anc = TextureRect.new()
	_anc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_anc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_anc.visible = false
	_tinta = Control.new()
	_tinta.draw.connect(_pinta)
	_caja = Control.new()
	_rot = TituloCine.new()
	for c: Control in [_gris, _fondo, _anc, _tinta, _caja]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	_caja.add_child(_rot)
	# el botón de saltar es del director: que quede por encima de lo mío
	if is_instance_valid(run) and is_instance_valid(run.pelicula):
		run._capa.move_child(run.pelicula, -1)

# ------------------------------------------------------------------ lo que se rueda
func _empieza() -> void:
	activo = true
	run.abriendo = true
	var pe := run.pelicula
	var j0: Vector3 = run.cp[0]
	var f: Vector3 = (run.cp[1] as Vector3)
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var d := f.cross(Vector3.UP)
	var vista: Array = run.act.vista_presentacion() if run.act.has_method("vista_presentacion") else [Vector3(-34.0, 30.0, 46.0), Vector3(-8.0, 13.0, 26.0), Vector3(4.0, 2.0, -48.0)]
	var _v := func(q: Vector3) -> Vector3: return j0 + d * q.x + Vector3.UP * q.y - f * q.z
	var arriba := [_v.call(vista[0]), _v.call(vista[2])]
	var P: Array = []
	if entero:
		_negro = 1.0
		_negro_a = 1.0
		P.append({"dura": 1.2, "de": arriba, "son": "cine_grave"})
		for i in LEYENDA.size():
			P.append({"dura": LEYENDA_DURA[i], "de": arriba, "hace": _leyenda.bind(LEYENDA[i], LEYENDA_DURA[i] - 0.5)})
		# el Ancestral, unos segundos, entre la tormenta; y otra vez negro
		P.append({"dura": 7.5, "de": arriba, "son": "ancestral", "hace": _ancestral.bind(true)})
		P.append({"dura": 1.3, "de": arriba, "hace": _ancestral.bind(false)})
		P.append({"dura": 5.6, "de": arriba, "son": "titulo", "hace": _cartel.bind("PROJECT FREERUN", "ORIGINS", "", 5.0)})
		# Barcelona desde lo alto, con el lugar y la fecha
		P.append({"dura": 8.5, "mm": 20.0, "de": arriba, "a": [_v.call(vista[1]), _v.call(vista[2])],
			"son": "cine_grave", "hace": func() -> void:
				_recoloca()
				_a_negro(0.0, 0.55)
				_lugar_t = -1.4
				_lugar_sale = 6.6})
		# Máximo: sale corriendo, salta y gira; la imagen se congela con él en el aire
		var cam_j := func() -> Array:
			var p := pe.j()
			return [Vector3(p.x, j0.y, p.z) + f * 4.3 + d * 2.1 + Vector3.UP * 0.4, p + Vector3.UP * 1.0 + d * 0.95]
		var corre := {"move": Vector2(0, 1), "sprint": true}
		P.append({"dura": 1.05, "mm": 34.0, "mano": 0.02, "vivo": true, "de": cam_j, "charla": "p_01", "mando": corre, "hace": func() -> void:
			_lugar_t = -99.0
			_sebas(false)
			_recoloca()})
		P.append({"dura": 0.5, "mm": 34.0, "mano": 0.02, "vivo": true, "de": cam_j, "mando": {"move": Vector2(0, 1), "sprint": true, "salta": 16, "flick": 40}})
		P.append({"dura": 3.6, "mm": [44.0, 48.0], "vivo": true, "de": cam_j, "lento": 0.05, "son": "estrella", "hace": _pon_ficha.bind("j", -1.0)})
		P.append({"dura": 1.1, "mm": 34.0, "mano": 0.02, "vivo": true, "de": cam_j, "mando": {"move": Vector2(0, 0.6)}, "espera": true, "hace": _quita_ficha})
		# los dos, andando por el terrado; y Sebas, el de detrás
		var cam_dos := func() -> Array:
			var m := pe.medio()
			return [Vector3(m.x, j0.y, m.z) + f * 4.6 - d * 1.5 + Vector3.UP * 1.25, m + Vector3.UP * 1.25]
		var cam_s := func() -> Array:
			var p := pe.s()
			return [Vector3(p.x, j0.y, p.z) + f * 3.3 + d * 0.5 + Vector3.UP * 1.3, p + Vector3.UP * 1.34 + d * 0.22]
		var anda := {"move": Vector2(0, 0.42)}
		P.append({"dura": 3.6, "mm": 35.0, "mano": 0.015, "vivo": true, "de": cam_dos, "charla": "p_02", "mando": anda, "espera": true, "hace": func() -> void:
			_sebas(true)
			_recoloca()})
		P.append({"dura": 1.3, "mm": 66.0, "mano": 0.012, "vivo": true, "de": cam_s, "charla": "p_03", "mando": anda})
		P.append({"dura": 3.6, "mm": [70.0, 74.0], "vivo": true, "de": cam_s, "lento": 0.05, "son": "estrella", "hace": _pon_ficha.bind("s", -1.0)})
		P.append({"dura": 0.9, "mm": 66.0, "mano": 0.012, "vivo": true, "de": cam_s, "mando": anda, "espera": true, "hace": _quita_ficha})
		# parados arriba, con la ciudad delante; y la cámara sube al cielo, que es adonde mira él
		var cielo := func() -> Vector3: return pe.medio() + f * 60.0 + Vector3.UP * 38.0
		P.append(pe.dos(4.2, 40.0, -1.0, 3.1, 0.5).merged({"charla": "p_04", "hace": _recoloca, "miran": cielo}))
		P.append(pe.espaldas(9.5, [26.0, 18.0], 2.6, 3.2, 70.0, 46.0).merged({"espera": true, "miran": cielo}))
		P.append({"dura": 1.1, "de": arriba, "hace": _a_negro.bind(1.0, 0.0)})
	else:
		_negro = 1.0
		_negro_a = 1.0
		P.append({"dura": 0.5, "de": arriba})
	# el cartel del capítulo, sobre negro; y se abre a la misión
	P.append({"dura": 5.2, "de": arriba, "corte": true, "son": "titulo", "hace": _cartel.bind(String(cap[0]), String(cap[1]), String(cap[2]) if cap.size() > 2 else "", 4.8)})
	planos = P.size()
	run.charla.en_off = entero
	pe.rueda(NOMBRE, P, _fin)

func _fin() -> void:
	var cortada := int(run.pelicula.rodadas.get(NOMBRE, 0)) < planos or run.pelicula._t < 1.0
	activo = false
	run.abriendo = false
	run.charla.en_off = false
	Engine.time_scale = 1.0
	_quita_ficha()
	_sebas(true)
	_ley = ""
	_lugar_t = -99.0
	_sub_t = -1.0
	_ancestral(false)
	_anc_a = 0.0
	_anc.visible = false
	_suelta_ancestral()
	_rot._t = -1.0
	_rot.visible = false
	_negro = maxf(_negro, 1.0 if not cortada else 0.85)
	_a_negro(0.0, 0.9)
	_recoloca()
	run._abre_mision(cortada)
	get_tree().create_timer(2.5).timeout.connect(queue_free)

## De vuelta al punto de salida, los dos, parados
func _recoloca() -> void:
	if not is_instance_valid(run) or not is_instance_valid(run.player):
		return
	run._go(run.cp)
	run.player.velocity = Vector3.ZERO

func _sebas(se_ve: bool) -> void:
	if is_instance_valid(run) and is_instance_valid(run.sebas):
		run.sebas.escondido = not se_ve

func _a_negro(cuanto: float, en: float) -> void:
	_negro_a = cuanto
	if en <= 0.0:
		_negro = cuanto
	else:
		_negro_v = 1.0 / en

func _leyenda(texto: String, dura: float) -> void:
	_ley = texto
	_ley_t = 0.0
	_ley_d = dura
	vistos["leyenda"] = int(vistos.get("leyenda", 0)) + 1

func _cartel(arriba: String, titulo: String, abajo: String, dura: float) -> void:
	# el rótulo de siempre, pero a lo grande y en mitad de la pantalla
	_caja.pivot_offset = size * 0.5
	_caja.scale = Vector2(1.7, 1.7)
	_caja.offset_top = size.y * 0.455
	_caja.offset_bottom = size.y * 0.455
	_rot.muestra(arriba, titulo, "", dura)
	_sub = abajo
	_sub_t = 0.0
	_sub_d = dura
	vistos["cartel_" + titulo] = true

func _pon_ficha(quien: String, lado: float) -> void:
	_ficha = FICHAS[quien]
	_ficha_t = 0.0
	_ficha_lado = lado
	_flash = 1.0
	_gris_a = 1.0
	vistos["ficha_" + quien] = true

func _quita_ficha() -> void:
	_ficha = []
	_gris_a = 0.0
	Engine.time_scale = 1.0

# ------------------------------------------------------------------ el Ancestral, en su propio cielo
func _ancestral(si: bool) -> void:
	if not si:
		_anc_a = 0.0
		return
	if _vp == null:
		_vp = SubViewport.new()
		_vp.own_world_3d = true
		_vp.size = Vector2i(1152, 648)
		_vp.msaa_3d = Viewport.MSAA_DISABLED
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		var we := WorldEnvironment.new()
		var en := Environment.new()
		en.background_mode = Environment.BG_COLOR
		en.background_color = Color(0.012, 0.014, 0.03)
		en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.ambient_light_color = Color(0.5, 0.55, 0.7)
		en.ambient_light_energy = 0.6
		we.environment = en
		_vp.add_child(we)
		var a := AncestralPintado.crea(100.0, 7)
		_vp.add_child(a)
		a.empieza_en(0, 1.2)
		_cam = Camera3D.new()
		_cam.fov = 38.0
		_cam.far = 600.0
		_vp.add_child(_cam)
		_cam.position = Vector3(3.0, 39.0, 128.0)
		_cam.look_at(Vector3(3.0, 39.0, 0.0), Vector3.UP)
		_cam.current = true
		_anc.texture = _vp.get_texture()
	_anc.visible = true
	_anc.modulate.a = 0.0
	_anc_a = 1.0
	_anc_t = 0.0
	vistos["ancestral"] = true

func _suelta_ancestral() -> void:
	if _vp != null:
		_anc.texture = null
		_vp.queue_free()
		_vp = null
		_cam = null

# ------------------------------------------------------------------ cada fotograma
func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.05)
	_negro = move_toward(_negro, _negro_a, dt * _negro_v)
	_fondo.color = Color(0, 0, 0, _negro)
	_flash = move_toward(_flash, 0.0, dt * 2.6)
	# la imagen congelada pierde el color
	_gris_f = move_toward(_gris_f, _gris_a, dt * (5.0 if _gris_a > _gris_f else 3.0))
	(_gris.material as ShaderMaterial).set_shader_parameter("fuerza", _gris_f)
	_gris.visible = _gris_f > 0.004
	if not _ficha.is_empty():
		_ficha_t += dt
		# con el tiempo casi parado, la frase de Sebas no se para con él
		if is_instance_valid(run) and run.charla._id != "":
			run.charla._t += dt - delta
	if _ley != "":
		_ley_t += dt
		if _ley_t > _ley_d:
			_ley = ""
	if _lugar_t > -90.0:
		_lugar_t += dt
		if _lugar_sale > 0.0 and _lugar_t > _lugar_sale + 1.0:
			_lugar_t = -99.0
	if _sub_t >= 0.0:
		_sub_t += dt
		if _sub_t > _sub_d:
			_sub_t = -1.0
	# el Ancestral aparece del negro, la cámara se le acerca muy despacio, y vuelve al negro
	if _anc.visible:
		_anc_t += dt
		_anc.modulate.a = move_toward(_anc.modulate.a, _anc_a, dt * (0.55 if _anc_a > 0.5 else 1.1))
		if is_instance_valid(_cam):
			_cam.position.z = 128.0 - _anc_t * 2.2
		if _anc_a <= 0.0 and _anc.modulate.a <= 0.001:
			_anc.visible = false
			_suelta_ancestral()
	_tinta.queue_redraw()

static func _sale(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

func _pinta() -> void:
	var w := size.x
	var h := size.y
	var ci := _tinta
	# --- la leyenda: letras claras sobre negro, que llegan despacio, se quedan y se van
	if _ley != "":
		var a := clampf(_ley_t / 1.1, 0.0, 1.0) * clampf((_ley_d - _ley_t) / 0.9, 0.0, 1.0)
		var fs := int(clampf(h * 0.054, 16.0, 72.0))
		var f := HudEstilo.recta(fs, 0.06, 400)
		var ancho := minf(w * 0.72, h * 1.5)
		var alto := f.get_multiline_string_size(_ley, HORIZONTAL_ALIGNMENT_CENTER, ancho, fs).y
		var sube := (1.0 - _sale(_ley_t / 1.6)) * h * 0.012
		ci.draw_multiline_string(f, Vector2((w - ancho) * 0.5, h * 0.5 - alto * 0.5 + fs * 0.8 + sube), _ley, HORIZONTAL_ALIGNMENT_CENTER, ancho, fs, -1, Color(HUESO, a))
		var raya := w * 0.035 * _sale(_ley_t / 1.4)
		ci.draw_line(Vector2(w * 0.5 - raya, h * 0.5 + alto * 0.5 + fs * 0.9), Vector2(w * 0.5 + raya, h * 0.5 + alto * 0.5 + fs * 0.9), Color(ORO, a * 0.7), maxf(h * 0.002, 1.0))
	# --- el lugar y la fecha: se escriben letra a letra, abajo a la izquierda, junto a una raya de oro
	if _lugar_t > 0.0:
		var a2 := clampf(_lugar_t / 0.3, 0.0, 1.0) * (clampf((_lugar_sale + 1.0 - _lugar_t) / 0.8, 0.0, 1.0) if _lugar_sale > 0.0 else 1.0)
		var x := w * 0.075
		var y := h * 0.735
		var fl := int(clampf(h * 0.062, 18.0, 90.0))
		var ff := int(clampf(h * 0.030, 11.0, 44.0))
		var fo := TituloCine.ancha(false, 700, 112, int(fl * 0.16))
		var n := mini(int(_lugar_t * 16.0), LUGAR.length())
		ci.draw_rect(Rect2(x - fl * 0.42, y - fl * 0.86 * _sale(_lugar_t / 0.5), maxf(h * 0.005, 2.0), (fl * 0.95 + ff * 1.5) * _sale(_lugar_t / 0.5)), Color(ORO, a2))
		ci.draw_string(fo, Vector2(x + 2, y + 2), LUGAR.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, fl, Color(0, 0, 0, a2 * 0.5))
		ci.draw_string(fo, Vector2(x, y), LUGAR.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, -1, fl, Color(1, 1, 1, a2))
		var n2 := clampi(int((_lugar_t - 0.75) * 26.0), 0, FECHA.length())
		var f2 := HudEstilo.recta(ff, 0.08, 500)
		ci.draw_string(f2, Vector2(x + 1.5, y + ff * 1.5 + 1.5), FECHA.substr(0, n2), HORIZONTAL_ALIGNMENT_LEFT, -1, ff, Color(0, 0, 0, a2 * 0.5))
		ci.draw_string(f2, Vector2(x, y + ff * 1.5), FECHA.substr(0, n2), HORIZONTAL_ALIGNMENT_LEFT, -1, ff, Color(HUESO, a2 * 0.95))
		vistos["lugar"] = true
	# --- la ficha de quien se presenta, sobre la imagen congelada
	if not _ficha.is_empty():
		var t := _ficha_t
		var e := _sale((t - 0.12) / 0.45)
		var fn := int(clampf(h * 0.088, 24.0, 130.0))
		var fq := int(clampf(h * 0.036, 12.0, 54.0))
		var fd := int(clampf(h * 0.026, 10.0, 40.0))
		var font := TituloCine.ancha(true, 800, 118, 0)
		var nombre := String(_ficha[0])
		var tw := font.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn).x
		if tw > w * 0.40:
			fn = int(fn * w * 0.40 / tw)
			tw = font.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn).x
		var izq := _ficha_lado < 0.0
		var x0 := w * 0.07 if izq else w * 0.93 - tw
		var entra := (1.0 - e) * w * 0.05 * (-1.0 if izq else 1.0)
		var y0 := h * 0.60
		if String(_ficha[1]) != "":
			var fdato := TituloCine.ancha(false, 700, 108, int(fd * 0.35))
			ci.draw_string(fdato, Vector2(x0 + entra + 1.5, y0 - fn * 0.98 + 1.5), String(_ficha[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fd, Color(0, 0, 0, e * 0.8))
			ci.draw_string(fdato, Vector2(x0 + entra, y0 - fn * 0.98), String(_ficha[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fd, Color(ORO, e))
		ci.draw_string(font, Vector2(x0 + entra + fn * 0.035, y0 + fn * 0.05), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn, Color(0, 0, 0, e * 0.6))
		ci.draw_string(font, Vector2(x0 + entra, y0), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn, Color(1, 1, 1, e))
		# la raya de oro corre bajo el nombre, y debajo, lo que hay que saber de él
		var largo := tw * _sale((t - 0.3) / 0.5)
		var yr := y0 + fn * 0.26
		var gr := maxf(h * 0.0045, 2.0)
		if izq:
			ci.draw_rect(Rect2(x0, yr, largo, gr), Color(ORO, e))
		else:
			ci.draw_rect(Rect2(x0 + tw - largo, yr, largo, gr), Color(ORO, e))
		var eq := _sale((t - 0.75) / 0.5)
		var fr := HudEstilo.recta(fq, 0.04, 500)
		var frase := String(_ficha[2])
		var qw := fr.get_string_size(frase, HORIZONTAL_ALIGNMENT_LEFT, -1, fq).x
		var xq := x0 if izq else x0 + tw - qw
		ci.draw_string(fr, Vector2(xq + 1.5, yr + fq * 1.75 + 1.5), frase, HORIZONTAL_ALIGNMENT_LEFT, -1, fq, Color(0, 0, 0, eq * 0.6))
		ci.draw_string(fr, Vector2(xq, yr + fq * 1.75 + (1.0 - eq) * fq * 0.4), frase, HORIZONTAL_ALIGNMENT_LEFT, -1, fq, Color(HUESO, eq))
	# --- bajo el cartel del capítulo, cuándo y dónde
	if _sub_t >= 0.0 and _sub != "":
		var a3 := clampf((_sub_t - 0.9) / 0.7, 0.0, 1.0) * clampf((_sub_d - _sub_t) / 0.5, 0.0, 1.0)
		var fs3 := int(clampf(h * 0.034, 12.0, 50.0))
		var f3 := HudEstilo.recta(fs3, 0.10, 400)
		ci.draw_string(f3, Vector2(0, h * 0.66), _sub, HORIZONTAL_ALIGNMENT_CENTER, w, fs3, Color(HUESO, a3 * 0.92))
	# --- el fogonazo de la foto
	if _flash > 0.01:
		ci.draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, _flash * _flash * 0.85))
