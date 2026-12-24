extends Control
## Las cinco demostraciones de la fase A, sobre una captura real del juego.
##   godot res://tests/avisos/demo_avisos.tscn                       botones 1-5 (o teclas) para lanzarlas
##   … -- --demo=1 --graba=<carpeta> [--cada=2] [--hasta=6.0]        guarda los fotogramas
## Los datos son de ejemplo con el formato de los sistemas reales (Achievements, Progression, ChallengePark).

const NOMBRES := ["1 · NOTIFICACIONES", "2 · MISIÓN COMPLETADA", "3 · LOGRO", "4 · DESAFÍO", "5 · SUBIDA DE NIVEL"]
const DURA := [13.0, 5.4, 6.0, 6.2, 5.6]
var arg := {}
var hud: Control
var _i := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var b := TextureRect.new()
	b.texture = load("res://tests/avisos/fondo_juego.jpg")
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(b)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	await get_tree().process_frame
	if arg.has("demo"):
		if arg.has("graba"):
			DirAccess.make_dir_recursive_absolute(arg.graba)
			RenderingServer.frame_post_draw.connect(_graba)
		for k in String(arg.demo).split(","):
			await lanza(int(k), true)
		await espera(0.3)
		print("NODOS al acabar: demo ", hud.get_child_count(), " cine ", find_children("*", "AvisoCine", true, false).size(), " huérfanos ", Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		get_tree().quit()
		return
	for i in 5:
		var bt := Button.new()
		bt.text = NOMBRES[i]
		bt.position = Vector2(20 + i * 250, 670)
		bt.size = Vector2(240, 40)
		bt.pressed.connect(lanza.bind(i + 1, false))
		add_child(bt)

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and e.keycode >= KEY_1 and e.keycode <= KEY_5:
		lanza(e.keycode - KEY_0, false)

func _graba() -> void:
	_i += 1
	if _i % int(arg.get("cada", "2")) == 0:
		get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [arg.graba, _i / int(arg.get("cada", "2"))], 0.93)

func espera(s: float) -> void:
	await get_tree().create_timer(s).timeout

func lanza(n: int, solo: bool) -> void:
	await call(["", "_notificaciones", "_mision", "_logro", "_desafio", "_nivel"][n], solo)

func _fin(k: AvisoCine, n: int, solo: bool) -> void:
	if solo:
		await espera(float(arg.get("hasta", DURA[n - 1])) - 0.8)
		k.cierra()
		await espera(0.8)

func _notificaciones(_s: bool) -> void:
	var m := AvisoMision.nuevo(hud, {"mision": "LAS TRES AGUAS", "objetivo": "Devuelve el agua al Obelisco", "van": 1, "de": 3,
		"secundarios": [["Encuentra la estela", false], ["Sin caer al foso", true]]})
	await espera(1.1)
	var p := AvisoToast.Pila.new()
	hud.add_child(p)
	p.pide({"papel": "info", "icono": "zona", "titulo": "ZONA DESCUBIERTA", "detalle": "El Estanque del Norte"})
	p.pide({"papel": "premio", "pieza": "xp", "titulo": "+250 XP", "detalle": "Combo de 5 movimientos"})
	p.pide({"papel": "exito", "icono": "visto", "titulo": "PROGRESO GUARDADO", "detalle": "Hoguera del Foro"})
	p.pide({"papel": "alerta", "icono": "alerta", "titulo": "RESISTENCIA BAJA", "detalle": "Descansa antes de escalar"})
	await espera(5.0)
	m.secundario(0)
	await espera(1.0)
	m.avanza(2)
	await espera(0.7)
	AvisoBanner.nuevo(hud, {"papel": "progreso", "pieza": "mision", "sobre": "OBJETIVO CUMPLIDO", "titulo": "EL AGUA DEL SUR",
		"detalle": "Se abre el paso del este", "premio": "+120 MONEDAS     +90 XP"})
	await espera(4.6)
	m.cierra()
	await espera(0.4)
	p.queue_free()

func _mision(solo: bool) -> void:
	var k := AvisoCine.nuevo(self, AvisoTema.AZUL, Vector2(0, -174))
	k.mision({"titulo": "EL FORO DESPIERTO", "detalle": "Las tres aguas vuelven a correr hasta el Obelisco.",
		"premios": [{"pieza": "xp", "n": 600, "nombre": "EXPERIENCIA"}, {"pieza": "moneda", "n": 400, "nombre": "MONEDAS"}]})
	await _fin(k, 2, solo)

func _logro(solo: bool) -> void:
	var a: Dictionary = Achievements.LIST[0]
	var k := AvisoCine.nuevo(self, AvisoTema.VIOLETA, Vector2(-330, -24))
	k.logro({"emblema": "logro_epico", "nombre": a.name, "detalle": a.desc, "rareza": "epico", "van": a.goal, "de": a.goal,
		"premio": {"pieza": "moneda", "n": a.reward, "nombre": "MONEDAS"}, "estado": "RECOMPENSA LISTA EN LOGROS"})
	await _fin(k, 3, solo)

func _desafio(solo: bool) -> void:
	var k := AvisoCine.nuevo(self, AvisoTema.AZUL, Vector2(-400, -42))
	k.desafio({"mundo": "LOS MOLINOS  ·  OBSTÁCULOS GIRATORIOS", "medalla": "oro", "tiempo": 36.42, "anterior": 38.26, "par": [38.0, 56.0],
		"caidas": 0, "puntos": 12480, "premios": [{"pieza": "xp", "n": 240, "nombre": "EXPERIENCIA"}, {"pieza": "moneda", "n": 130, "nombre": "MONEDAS"}]})
	await _fin(k, 4, solo)

func _nivel(solo: bool) -> void:
	var k := AvisoCine.nuevo(self, AvisoTema.AZUL, Vector2(0, -98))
	k.nivel({"de": 7, "a": 8, "xp_ini": int(Progression.xp_needed(7) * 0.62), "xp_max": Progression.xp_needed(7), "xp_fin": 540, "xp_max2": Progression.xp_needed(8),
		"premios": [{"pieza": "punto", "n": Progression.POINTS_PER_LEVEL, "nombre": "PUNTOS DE ATRIBUTO"}]})
	await _fin(k, 5, solo)
