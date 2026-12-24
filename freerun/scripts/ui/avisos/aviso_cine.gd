class_name AvisoCine
extends Control
## CINEMATIC: presentaciones a pantalla completa de lo que de verdad lo merece (misión, logro,
## desafío y nivel). Reciben los datos ya resueltos: ni calculan ni pagan recompensas.

signal cerrado
var fondo: ColorRect
var capa: Control                 # todo menos el fondo (tiembla en el impacto)
var c := Vector2()                # centro
var tw: Tween
var _t := 0.0
var _listo := false
var _cerrando := false
var _temblor := 0.0
var _oy := 0.0                    # centra la composición (720 de alto) en pantallas más altas
var _placas: Array[AvisoPlaca] = []

static func nuevo(en: Control, luz: Color, foco: Vector2) -> AvisoCine:
	var k := AvisoCine.new()
	k.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	k.mouse_filter = Control.MOUSE_FILTER_STOP
	en.add_child(k)
	k.size = en.size
	k.c = k.size * 0.5
	k._oy = maxf(k.size.y - 720.0, 0.0) * 0.5
	k.fondo = ColorRect.new()
	k.fondo.material = AvisoTema.material("fondo")
	k.fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add_child(k.fondo)
	k.fondo.size = k.size
	k._f("tam", k.size); k._f("foco", k.c + foco); k._f("luz", luz); k._f("n", 0.0)
	k.capa = Control.new()
	k.capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.capa.position.y = k._oy
	k.add_child(k.capa)
	k.tw = k.create_tween().set_parallel()
	k.tw.tween_method(func(v): k._f("n", v), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	return k

func _f(n: String, v) -> void:
	(fondo.material as ShaderMaterial).set_shader_parameter(n, v)

func _process(dt: float) -> void:
	_t += dt
	_f("t", _t)
	if _temblor > 0.0:
		_temblor = maxf(_temblor - dt * 3.4, 0.0)
		capa.position = Vector2(0, _oy) + Vector2(sin(_t * 71.0), cos(_t * 83.0)) * 7.0 * _temblor * _temblor

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and _listo:
		cierra()

func _placa(r: Rect2, a: Color, corte: Vector4, desde := 0.5) -> AvisoPlaca:
	var p := AvisoPlaca.nueva(capa, r, a, corte)
	p._p("desde", desde)
	p.abre = 0.0
	_placas.append(p)
	return p

func _abre(p: AvisoPlaca, en_: float, dur := 0.45) -> void:
	tw.tween_property(p, "abre", 1.0, dur).set_delay(en_).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

func _ver(n: CanvasItem, en_: float, sube := 14.0) -> void:
	n.modulate.a = 0.0
	tw.tween_property(n, "modulate:a", 1.0, 0.28).set_delay(en_)
	if sube != 0.0 and n is Control:
		var y: float = n.position.y
		n.position.y = y + sube
		tw.tween_property(n, "position:y", y, 0.42).set_delay(en_).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

func _destella(n: Object, en_: float, dur := 0.9) -> void:
	tw.tween_property(n, "barrido", 1.0, dur).from(-0.0).set_delay(en_).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): n.barrido = -1.0).set_delay(en_ + dur + 0.02)

func _titular(s: String, px: int, pos: Vector2, en_: float, estilo: Array, al := 0.5) -> AvisoTitular:
	var t := AvisoTitular.nuevo(capa, s, px, pos, al, estilo)
	t.letras = 0.0
	tw.tween_property(t, "letras", 1.0, 0.62).set_delay(en_)
	tw.tween_property(t, "golpe", 0.0, 0.35).from(0.035).set_delay(en_ + 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return t

func _golpea(fuerza := 1.0) -> void:
	_temblor = fuerza

func _premios(lista: Array, centro: Vector2, en_: float, w := 214.0) -> void:
	var h := 66.0
	var g := 16.0
	var x := centro.x - (lista.size() * w + (lista.size() - 1) * g) * 0.5
	for i in lista.size():
		var p := AvisoPremio.nuevo(capa, lista[i], Rect2(x + i * (w + g), centro.y - h * 0.5, w, h))
		_placas.append(p.placa)
		tw.tween_callback(p.entra.bind(i)).set_delay(en_ + 0.22 * i)

func _sigue(en_: float) -> void:
	var l := AvisoTema.rotulo(capa, "TOCA PARA CONTINUAR", 16, AvisoTema.SUAVE, Rect2(c.x - 200, size.y - _oy - 38, 400, 24), HORIZONTAL_ALIGNMENT_CENTER, 600)
	_ver(l, en_, 0.0)
	tw.tween_callback(func(): _listo = true).set_delay(en_)

func cierra() -> void:
	if _cerrando:
		return
	_cerrando = true
	var z := create_tween().set_parallel()
	for n in capa.get_children():
		if n is AvisoPlaca:
			z.tween_property(n, "abre", 0.0, 0.32).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		elif n is AvisoPremio:
			z.tween_property(n.placa, "abre", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			z.tween_property(n, "modulate:a", 0.0, 0.2)
		else:
			z.tween_property(n, "modulate:a", 0.0, 0.24)
	z.tween_method(func(v): _f("n", v), 1.0, 0.0, 0.45).set_delay(0.12).set_trans(Tween.TRANS_SINE)
	z.chain().tween_callback(func():
		cerrado.emit()
		queue_free())

# ------------------------------------------------------------------ MISIÓN COMPLETADA
## d = {titulo, detalle, premios:[]}
func mision(d: Dictionary) -> void:
	tw.tween_callback(AvisoTema.suena.bind(self, "mision")).set_delay(0.16)   # el golpe suena con el impacto
	var e := Vector2(c.x, 186)
	var pe := _placa(Rect2(c.x - 470, 396, 940, 122), AvisoTema.CIAN, Vector4(10, 40, 10, 40))
	var pl := _placa(Rect2(c.x - 560, 330, 1120, 112), AvisoTema.ORO, Vector4(34, 10, 34, 10))
	var luz := AvisoLuz.nueva(capa, e, 430, AvisoTema.CIAN, AvisoTema.ORO)
	var em := AvisoMedalla.nueva(capa, "mision", e, 340)
	em.modulate.a = 0.0
	# 2 · emblema
	tw.tween_callback(func(): em.aparece(1.5, 0.62, func():
		luz.estalla(1.0)
		_golpea(1.0)
		AvisoLuz.chispas(capa, e, 46, AvisoTema.ORO, AvisoTema.CIAN, 760.0, 1.4))).set_delay(0.22)
	# 3 · barrido dorado: una hoja de luz abre la placa desde el centro
	_abre(pl, 0.86, 0.55)
	_destella(pl, 1.05, 0.8)
	tw.tween_callback(em.brilla.bind(0.8)).set_delay(1.0)
	# 4 · titular
	var ti := _titular("MISIÓN COMPLETADA", 104, Vector2(c.x, 420), 1.05, AvisoTitular.ORO)
	_destella(ti, 1.95, 0.95)
	# 5 · descripción
	_abre(pe, 1.55, 0.5)
	var no := AvisoTitular.nuevo(capa, String(d.titulo), 38, Vector2(c.x, 480), 0.5)
	_ver(no, 1.72)
	_ver(AvisoTema.rotulo(capa, String(d.detalle), 19, AvisoTema.SUAVE, Rect2(c.x - 440, 486, 880, 26), HORIZONTAL_ALIGNMENT_CENTER, 500, false, true), 1.86)
	# 6 · recompensas
	_premios(d.premios, Vector2(c.x, 580), 2.15)
	_sigue(3.6)

# ------------------------------------------------------------------ LOGRO
## d = {emblema, nombre, detalle, rareza, van, de, premio:{}, estado}
func logro(d: Dictionary) -> void:
	tw.tween_callback(AvisoTema.suena.bind(self, "logro")).set_delay(0.73)   # el golpe suena con el impacto
	var r: Dictionary = AvisoTema.RAREZA[d.rareza]
	var co: Color = r.color
	var e := Vector2(c.x - 330, 336)
	var x := c.x - 96.0
	var pl := _placa(Rect2(x - 150, 196, 760, 252), co, Vector4(12, 38, 12, 38), 0.0)
	var luz := AvisoLuz.nueva(capa, e, 400, r.luz, co)
	var em := AvisoMedalla.nueva(capa, String(d.emblema), e, 500, co)
	em.modulate.a = 0.0
	tw.tween_callback(func(): em.aparece(3.0, 1.05, func():
		luz.estalla(1.1)
		_golpea(0.8)
		AvisoLuz.chispas(capa, e, 52, co, AvisoTema.HIELO, 760.0, 1.5))).set_delay(0.2)
	_abre(pl, 1.22, 0.6)
	_destella(pl, 1.5, 0.9)
	# rareza, montada sobre el borde de la placa
	var w := AvisoTema.ancho(r.nombre, 24) + 56.0
	var ra := _placa(Rect2(x + 588 - w, 178, w, 38), co, Vector4(12, 4, 12, 4), 1.0)
	ra._p("fondo_a", co.darkened(0.25)); ra._p("fondo_b", co.darkened(0.6)); ra._p("filete", 0.0); ra._p("tecnica", 0.0)
	_abre(ra, 1.75, 0.35)
	_ver(AvisoTema.rotulo(capa, r.nombre, 24, AvisoTema.HIELO, Rect2(x + 588 - w, 178, w, 37), HORIZONTAL_ALIGNMENT_CENTER, 800, true), 1.9, 0.0)
	_ver(AvisoTema.rotulo(capa, "LOGRO DESBLOQUEADO", 21, co.lerp(Color.WHITE, 0.35), Rect2(x + 20, 214, 400, 28), HORIZONTAL_ALIGNMENT_LEFT, 700), 1.5)
	var ti := _titular(String(d.nombre).to_upper(), 62, Vector2(x + 18, 302), 1.55, AvisoTitular.HIELO, 0.0)
	_destella(ti, 2.4, 0.9)
	_ver(AvisoTema.rotulo(capa, String(d.detalle), 21, AvisoTema.SUAVE, Rect2(x + 20, 320, 480, 28), HORIZONTAL_ALIGNMENT_LEFT, 500, false, true), 1.95)
	var ba := AvisoBarra.nueva(capa, Rect2(x + 20, 376, 440, 16), co, int(d.de))
	_ver(ba, 2.05, 0.0)
	var cu := AvisoTema.rotulo(capa, "0/%d" % d.de, 32, AvisoTema.HIELO, Rect2(x + 470, 362, 116, 42), HORIZONTAL_ALIGNMENT_RIGHT, 800, true)
	_ver(cu, 2.05, 0.0)
	tw.tween_callback(ba.sube.bind(1.0, 0.7)).set_delay(2.2)
	tw.tween_method(func(v): cu.text = "%d/%d" % [int(v), d.de], 0.0, float(d.van), 0.7).set_delay(2.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_premios([d.premio], Vector2(x + 119, 494), 2.75, 198.0)
	var ic := AvisoIcono.nuevo(capa, "visto", AvisoTema.VERDE, Vector2(x + 274, 494), 30)
	ic.dibuja = 0.0
	_ver(ic, 3.1, 0.0)
	tw.tween_property(ic, "dibuja", 1.0, 0.35).set_delay(3.2)
	_ver(AvisoTema.rotulo(capa, String(d.estado), 21, AvisoTema.VERDE, Rect2(x + 300, 478, 320, 32), HORIZONTAL_ALIGNMENT_LEFT, 700, true), 3.15, 0.0)
	_sigue(3.9)

# ------------------------------------------------------------------ RESULTADO DE DESAFÍO
## d = {mundo, medalla:"oro"|"plata"|"bronce", tiempo, anterior, par:[oro, plata], caidas, puntos, premios}
func desafio(d: Dictionary) -> void:
	AvisoTema.suena(self, "desafio")
	var ve := ColorRect.new()
	ve.material = AvisoTema.material("velocidad")
	ve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ve.size = size
	ve.position.y = -_oy
	capa.add_child(ve)
	(ve.material as ShaderMaterial).set_shader_parameter("tam", size)
	tw.tween_method(func(v): (ve.material as ShaderMaterial).set_shader_parameter("t", v), 0.0, 9.0, 16.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): (ve.material as ShaderMaterial).set_shader_parameter("fuerza", v), 0.0, 1.0, 0.3)
	tw.tween_method(func(v): (ve.material as ShaderMaterial).set_shader_parameter("fuerza", v), 1.0, 0.32, 1.6).set_delay(0.9)
	var e := Vector2(c.x - 418, 318)
	var x := c.x - 170.0
	var pl := _placa(Rect2(x - 10, 172, 740, 218), AvisoTema.CIAN, Vector4(10, 44, 10, 44), 0.0)
	var luz := AvisoLuz.nueva(capa, e, 400, AvisoTema.CIAN, AvisoTema.ORO)
	var em := AvisoMedalla.nueva(capa, "desafio_" + String(d.medalla), e, 500, AvisoTema.ORO)
	em.modulate.a = 0.0
	var ti := _titular("DESAFÍO SUPERADO", 82, Vector2(x + 4, 122), 0.35, AvisoTitular.CIAN, 0.0)
	_destella(ti, 1.3, 0.8)
	_ver(AvisoTema.rotulo(capa, String(d.mundo), 24, AvisoTema.ORO, Rect2(x + 6, 132, 600, 30), HORIZONTAL_ALIGNMENT_LEFT, 700, true), 0.95)
	tw.tween_callback(func(): em.aparece(1.0, 0.55, func():
		luz.estalla(0.9)
		_golpea(1.0)
		AvisoLuz.chispas(capa, e, 40, AvisoTema.CIAN, AvisoTema.ORO, 800.0, 1.2))).set_delay(0.16)
	_abre(pl, 0.7, 0.5)
	_destella(pl, 1.0, 0.8)
	_ver(AvisoTema.rotulo(capa, "TIEMPO", 19, AvisoTema.CIAN, Rect2(x + 26, 186, 200, 26), HORIZONTAL_ALIGNMENT_LEFT, 700), 0.95)
	var re := AvisoTitular.nuevo(capa, _reloj(0.0), 122, Vector2(x + 22, 304), 0.0)
	_ver(re, 0.95, 0.0)
	tw.tween_method(func(v): re.texto = _reloj(v), 0.0, float(d.tiempo), 1.25).set_delay(1.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for i in 9:
		tw.tween_callback(AvisoTema.suena.bind(self, "cuenta", 0.5, 0.8 + 0.05 * i)).set_delay(1.0 + 0.09 * i + 0.007 * i * i)
	tw.tween_property(re, "golpe", 0.0, 0.35).from(0.06).set_delay(2.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_destella(re, 2.3, 0.7)
	# récord
	var ml := float(d.anterior) - float(d.tiempo)
	if ml > 0.0:
		var rp := _placa(Rect2(x + 446, 212, 254, 78), AvisoTema.ORO, Vector4(4, 20, 4, 20), 1.0)
		_abre(rp, 2.3, 0.35)
		_destella(rp, 2.65, 0.6)
		_ver(AvisoTitular.nuevo(capa, "¡NUEVO RÉCORD!", 32, Vector2(x + 573, 247), 0.5, AvisoTitular.ORO), 2.4, 0.0)
		_ver(AvisoTema.rotulo(capa, ("-%.2f s respecto al anterior" % ml).replace(".", ","), 16, AvisoTema.HIELO, Rect2(x + 446, 256, 254, 24), HORIZONTAL_ALIGNMENT_CENTER, 500, false, true), 2.5, 0.0)
	# clasificación por tiempo: bronce · plata · oro, con la marca del jugador
	var es := Escala.new()
	es.d = d
	es.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(es)
	es.position = Vector2(x + 26, 340)
	es.size = Vector2(672, 34)
	_ver(es, 1.5, 0.0)
	tw.tween_property(es, "n", 1.0, 1.0).from(0.0).set_delay(1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# datos
	var da := [["PUNTUACIÓN", AvisoTema.miles(int(d.puntos))], ["RÉCORD ANTERIOR", _reloj(float(d.anterior))], ["CAÍDAS", str(int(d.caidas))]]
	for i in 3:
		var rr := Rect2(x - 10 + i * 248, 410, 232, 74)
		var p := _placa(rr, AvisoTema.AZUL.lightened(0.15), Vector4(4, 14, 4, 14), 0.0)
		_abre(p, 2.55 + 0.1 * i, 0.35)
		_ver(AvisoTema.rotulo(capa, da[i][0], 15, AvisoTema.SUAVE, Rect2(rr.position + Vector2(20, 9), Vector2(200, 20)), HORIZONTAL_ALIGNMENT_LEFT, 600), 2.7 + 0.1 * i, 0.0)
		_ver(AvisoTema.rotulo(capa, da[i][1], 33, AvisoTema.HIELO, Rect2(rr.position + Vector2(20, 26), Vector2(200, 40)), HORIZONTAL_ALIGNMENT_LEFT, 800, true), 2.76 + 0.1 * i, 8.0)
	_premios(d.premios, Vector2(x - 10 + 240, 536), 3.05, 232.0)
	_sigue(4.0)

static func _reloj(s: float) -> String:
	return "%02d:%05.2f" % [int(s) / 60, fmod(s, 60.0)]

class Escala extends Control:
	var d := {}
	var n := 0.0:
		set(v): n = v; queue_redraw()
	func _draw() -> void:
		var f := AvisoTema.fuente(700, false)
		var col := [Color("D98A52"), Color("D5E0F2"), AvisoTema.ORO]
		var nom := ["BRONCE", "PLATA", "ORO"]
		var par: Array = d.par
		var w := size.x / 3.0
		var van: int = 3 if d.tiempo <= par[0] else (2 if d.tiempo <= par[1] else 1)
		for i in 3:
			var x := i * w
			var lle := clampf(n * 3.0 - i, 0.0, 1.0) if i < van else 0.0
			var a := PackedVector2Array([Vector2(x, 9), Vector2(x + w - 13, 9), Vector2(x + w - 6, 0), Vector2(x + 7, 0)])
			draw_colored_polygon(a, Color(0.01, 0.03, 0.08, 0.95))
			if lle > 0.0:
				var b := PackedVector2Array([Vector2(x, 9), Vector2(x + (w - 13) * lle, 9), Vector2(x + 7 + (w - 13) * lle, 0), Vector2(x + 7, 0)])
				draw_polygon(b, PackedColorArray([col[i].darkened(0.35), col[i].darkened(0.1), col[i].lightened(0.45), col[i]]))
			var act := lle > 0.6
			draw_colored_polygon(PackedVector2Array([Vector2(x + 8, 17), Vector2(x + 15, 24), Vector2(x + 8, 31), Vector2(x + 1, 24)]), col[i] if act else Color(0.25, 0.32, 0.45))
			draw_string(f, Vector2(x + 22, 30), nom[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, AvisoTema.HIELO if act else AvisoTema.SUAVE)
			var t: String = "terminar" if i == 0 else "≤ %d s" % int(par[2 - i])
			draw_string(AvisoTema.fuente(500, false, true), Vector2(x + 26 + f.get_string_size(nom[i], 0, -1, 17).x, 30), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, AvisoTema.SUAVE)

# ------------------------------------------------------------------ SUBIDA DE NIVEL
## d = {de, a, xp_ini, xp_max, gana, xp_fin, xp_max2, premios}
func nivel(d: Dictionary) -> void:
	AvisoTema.suena(self, "nivel")
	var e := Vector2(c.x, 262)
	var imp := 1.25
	var luz := AvisoLuz.nueva(capa, e, 520, AvisoTema.CIAN, AvisoTema.ORO)
	var em := AvisoMedalla.nueva(capa, "nivel", e, 440)
	em.modulate.a = 0.0
	var nu := AvisoTitular.nuevo(capa, str(int(d.de)), 184, e + Vector2(0, 64), 0.5, AvisoTitular.HIELO)
	_ver(em, 0.15, 0.0)
	_ver(nu, 0.25, 0.0)
	tw.tween_property(em, "scale", Vector2.ONE, 0.5).from(Vector2(0.86, 0.86)).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# la barra termina de llenarse y arrastra la energía hacia el emblema
	var pb := _placa(Rect2(c.x - 400, 520, 800, 62), AvisoTema.CIAN, Vector4(10, 22, 10, 22))
	_abre(pb, 0.12, 0.4)
	var ba := AvisoBarra.nueva(capa, Rect2(c.x - 372, 552, 744, 16), AvisoTema.CIAN, 24)
	ba.valor = float(d.xp_ini) / d.xp_max
	ba.previo(ba.valor)
	_ver(ba, 0.3, 0.0)
	var iz := AvisoTema.rotulo(capa, "EXPERIENCIA", 17, AvisoTema.CIAN, Rect2(c.x - 370, 526, 200, 24), HORIZONTAL_ALIGNMENT_LEFT, 700)
	var de := AvisoTema.rotulo(capa, "", 21, AvisoTema.HIELO, Rect2(c.x - 30, 524, 400, 26), HORIZONTAL_ALIGNMENT_RIGHT, 700, true)
	_ver(iz, 0.35, 0.0)
	_ver(de, 0.35, 0.0)
	tw.tween_property(ba, "valor", 1.0, 0.75).set_delay(0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v): de.text = "%s / %s XP" % [AvisoTema.miles(int(v)), AvisoTema.miles(int(d.xp_max))], float(d.xp_ini), float(d.xp_max), 0.75).set_delay(0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# anticipación: el emblema se encoge y el número viejo se hunde
	tw.tween_property(em, "scale", Vector2(0.88, 0.88), 0.3).set_delay(imp - 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(em, "giro", -0.5, 0.3).set_delay(imp - 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(nu, "scale", Vector2(0.1, 0.8), 0.28).set_delay(imp - 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(luz, "nucleo", 1.6, 0.35).set_delay(imp - 0.35)
	tw.tween_callback(func():
		nu.texto = str(int(d.a))
		nu.tinte(AvisoTitular.ORO)
		luz.estalla(1.2)
		_golpea(1.35)
		ba.previo(0.0)
		AvisoLuz.chispas(capa, e, 72, AvisoTema.ORO, AvisoTema.CIAN, 980.0, 1.7)).set_delay(imp)
	tw.tween_property(em, "scale", Vector2(1.14, 1.14), 0.10).set_delay(imp)
	tw.tween_property(em, "scale", Vector2.ONE, 0.5).set_delay(imp + 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(em, "giro", 0.0, 0.5).from(TAU - 0.5).set_delay(imp).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(em, "destello", 0.0, 0.45).from(0.9).set_delay(imp)
	tw.tween_property(nu, "scale", Vector2(1.45, 1.45), 0.10).from(Vector2(0.1, 1.2)).set_delay(imp + 0.06)
	tw.tween_property(nu, "scale", Vector2.ONE, 0.4).set_delay(imp + 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(em.brilla.bind(1.0)).set_delay(imp + 0.7)
	_destella(nu, imp + 0.9, 0.8)
	# lo que sobra empieza el nivel nuevo
	tw.tween_property(ba, "valor", float(d.xp_fin) / d.xp_max2, 0.6).from(0.0).set_delay(imp + 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v): de.text = "%s / %s XP" % [AvisoTema.miles(int(v)), AvisoTema.miles(int(d.xp_max2))], 0.0, float(d.xp_fin), 0.6).set_delay(imp + 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_destella(pb, imp + 0.4, 0.8)
	# titular a los lados del emblema
	var wp := minf(480.0, c.x - 196.0)
	var iq := _placa(Rect2(c.x - 180 - wp, 212, wp, 100), AvisoTema.ORO, Vector4(10, 30, 10, 30), 1.0)
	var dr := _placa(Rect2(c.x + 180, 212, wp, 100), AvisoTema.ORO, Vector4(30, 10, 30, 10), 0.0)
	capa.move_child(dr, 0)
	capa.move_child(iq, 0)
	_abre(iq, imp + 0.22, 0.45)
	_abre(dr, imp + 0.22, 0.45)
	var t1 := _titular("SUBES DE", 82, Vector2(c.x - 188 - wp * 0.5, 290), imp + 0.32, AvisoTitular.ORO)
	var t2 := _titular("NIVEL", 82, Vector2(c.x + 188 + wp * 0.5, 290), imp + 0.46, AvisoTitular.ORO)
	_destella(t1, imp + 1.2, 0.5)
	_destella(t2, imp + 1.5, 0.5)
	_premios(d.premios, Vector2(c.x, 628), imp + 1.15, 252.0)
	_sigue(imp + 2.4)
