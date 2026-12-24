class_name AvisoBanner
extends Control
## BANNER: acontecimiento importante sin parar la partida. Emblema, titular, descripción y premios.

static func nuevo(en: Control, d: Dictionary) -> AvisoBanner:
	var b := AvisoBanner.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	en.add_child(b)
	b._monta(d)
	return b

func _monta(d: Dictionary) -> void:
	var w := 600.0
	var h := 104.0
	var o := Vector2(maxf(size.x * 0.5 - w * 0.5 + 60.0, 540.0), 124.0)
	var c: Color = AvisoTema.PAPEL[d.papel]
	# placa de apoyo superpuesta, más oscura y desplazada
	var ba := AvisoPlaca.nueva(self, Rect2(o + Vector2(96, h - 16), Vector2(w - 150, 46)), c, Vector4(2, 2, 14, 14))
	var pl := AvisoPlaca.nueva(self, Rect2(o, Vector2(w, h)), c, Vector4(26, 8, 26, 8))
	for p: AvisoPlaca in [ba, pl]:
		p._p("desde", 0.5)
		p.abre = 0.0
	var luz := AvisoLuz.nueva(self, o + Vector2(66, h * 0.5), 130, c, AvisoTema.ORO)
	var em := AvisoMedalla.nueva(self, String(d.pieza), o + Vector2(64, h * 0.5 - 2), 156, c)
	em.modulate.a = 0.0
	var q := pl.dentro()
	var so := AvisoTema.rotulo(q, String(d.sobre), 16, c, Rect2(140, 12, w - 160, 20), HORIZONTAL_ALIGNMENT_LEFT, 700)
	var ti := AvisoTitular.nuevo(q, String(d.titulo), 42, Vector2(140, 66), 0.0)
	ti.letras = 0.0
	var de := AvisoTema.rotulo(q, String(d.detalle), 16, AvisoTema.SUAVE, Rect2(140, 72, w - 160, 20), HORIZONTAL_ALIGNMENT_LEFT, 500, false, true)
	var pr := AvisoTema.rotulo(ba.dentro(), String(d.premio), 20, AvisoTema.ORO, Rect2(0, 18, w - 150, 24), HORIZONTAL_ALIGNMENT_CENTER, 700, true)
	for l: Label in [so, de, pr]:
		l.modulate.a = 0.0
	AvisoTema.suena(self, "objetivo", 0.9)
	var tw := create_tween().set_parallel()
	tw.tween_property(pl, "abre", 1.0, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): em.aparece(1.0, 0.5, func():
		luz.estalla(0.7)
		AvisoLuz.chispas(self, em.position + em.size * 0.5, 16, c, AvisoTema.HIELO, 300.0, 0.8))).set_delay(0.05)
	tw.tween_property(so, "modulate:a", 1.0, 0.2).set_delay(0.28)
	tw.tween_property(ti, "letras", 1.0, 0.5).set_delay(0.30)
	tw.tween_property(de, "modulate:a", 1.0, 0.25).set_delay(0.62)
	tw.tween_property(ba, "abre", 1.0, 0.35).set_delay(0.70).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(pr, "modulate:a", 1.0, 0.2).set_delay(0.92)
	tw.tween_property(pl, "barrido", 1.0, 0.9).from(0.0).set_delay(0.85)
	tw.tween_property(ti, "barrido", 1.0, 0.9).from(0.0).set_delay(0.92)
	tw.tween_callback(em.brilla.bind(0.8)).set_delay(0.8)
	tw.chain().tween_interval(float(d.get("dura", 2.2)))
	tw.chain().tween_callback(func(): pl.barrido = -1.0)
	for l in [so, de, pr, ti, em]:
		tw.tween_property(l, "modulate:a", 0.0, 0.18)
	tw.tween_property(luz, "modulate:a", 0.0, 0.2)
	tw.tween_property(ba, "abre", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(pl, "abre", 0.0, 0.34).set_delay(0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)
