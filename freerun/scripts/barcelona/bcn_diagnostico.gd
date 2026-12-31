class_name BcnDiagnostico
extends CanvasLayer
## Diagnóstico de rendimiento en el aparato de verdad: apaga cada cosa un par de segundos y mide cuánto tarda la imagen sin ella.
## Lo que más baje los milisegundos es lo que frena. Se lanza desde Ajustes → «Diagnóstico de Barcelona (45 s)».

const CALMA := 0.6                       # s que se deja asentar cada cambio
const MIDE := 2.2                        # s que se mide
static var vivo: BcnDiagnostico

var run: BcnRun
var g: Node
var filas: Array = []                    # [nombre, ms, peor ms, órdenes]
var _c: Control
var _nota := ""
var _fin := false

static func lanza(juego: Node) -> bool:
	var r := OriginsRun.active as BcnRun
	if r == null or is_instance_valid(vivo):
		return false
	var d := BcnDiagnostico.new()
	vivo = d
	d.run = r
	d.g = juego
	juego.get_tree().root.add_child(d)
	d._corre()
	return true

func _init() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_c)
	_c.draw.connect(_pinta)

func _pausa(s: float) -> void:
	var f := Time.get_ticks_usec() + int(s * 1e6)
	while Time.get_ticks_usec() < f:
		await get_tree().process_frame

## Media y peor imagen en milisegundos de reloj
func _mide(nom: String) -> float:
	_nota = nom
	_c.queue_redraw()
	await _pausa(CALMA)
	var t0 := Time.get_ticks_usec()
	var ant := t0
	var n := 0
	var peor := 0.0
	var ord := 0.0
	var pro := 0.0
	var fis := 0.0
	while Time.get_ticks_usec() - t0 < int(MIDE * 1e6) or n < 3:
		await get_tree().process_frame
		var a := Time.get_ticks_usec()
		peor = maxf(peor, (a - ant) / 1000.0)
		ant = a
		n += 1
		ord += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		pro += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		fis += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var ms := (ant - t0) / 1000.0 / n
	filas.append([nom, ms, peor, int(ord / n), pro / n, fis / n])
	return ms

func _nodos(txt: String) -> Array:
	return run.distrito.find_children("*", "MeshInstance3D", true, false).filter(func(m): return txt in String(m.name) and m.visible)

func _sin(nom: String, quita: Callable, pon: Callable) -> void:
	if not is_instance_valid(run) or OriginsRun.active != run:
		return
	quita.call()
	await _mide(nom)
	if is_instance_valid(run):
		pon.call()

func _oculta(l: Array, v: bool) -> void:
	for n in l:
		if is_instance_valid(n):
			n.visible = v

func _corre() -> void:
	var vp: Viewport = g.get_viewport()
	var e: Environment = g.env.environment
	var antes := {"fps": Engine.max_fps, "msaa": vp.msaa_3d, "esc": vp.scaling_3d_scale, "glow": e.glow_enabled, "fog": e.fog_enabled, "som": g.sun.shadow_enabled, "adj": e.adjustment_enabled, "ticks": Engine.max_physics_steps_per_frame}
	g.router.enabled = false
	g.set_process(false)                     # que la nitidez automática no se meta
	Engine.max_fps = 0
	await _mide("Todo")
	await _sin("Sin ciudad", func(): run.root.visible = false, func(): run.root.visible = true)
	await _sin("Sin atleta", func(): g.rig.visible = false, func(): g.rig.visible = true)
	await _sin("Atleta sin animar", func(): g.rig.process_mode = Node.PROCESS_MODE_DISABLED, func(): g.rig.process_mode = Node.PROCESS_MODE_INHERIT)
	await _sin("Sin interfaz", func(): g.ui.visible = false, func(): g.ui.visible = true)
	await _sin("Sin sombras", func(): g.sun.shadow_enabled = false, func(): g.sun.shadow_enabled = antes.som)
	await _sin("Sin suavizado", func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = antes.msaa)
	await _sin("Sin resplandor", func(): e.glow_enabled = false, func(): e.glow_enabled = antes.glow)
	await _sin("Sin ajuste de color", func(): e.adjustment_enabled = false, func(): e.adjustment_enabled = antes.adj)
	await _sin("Nitidez a la mitad", func(): vp.scaling_3d_scale = antes.esc * 0.5, func(): vp.scaling_3d_scale = antes.esc)
	var mu := run.root.find_children("*", "MultiMeshInstance3D", true, false).filter(func(m): return m.visible)
	await _sin("Sin mobiliario", _oculta.bind(mu, false), _oculta.bind(mu, true))
	var de := _nodos("detalle") + _nodos("fino")
	await _sin("Sin detalle", _oculta.bind(de, false), _oculta.bind(de, true))
	var ba := _nodos("base")
	await _sin("Sin edificios", _oculta.bind(ba, false), _oculta.bind(ba, true))
	var vi := [run.vida, run.interactivo, run.tobogan, run.metro, run.tapiados, run.botines, run.bocas].filter(func(n): return n != null)
	await _sin("Sin vida ni objetos", func(): for n in vi: n.process_mode = Node.PROCESS_MODE_DISABLED, func(): for n in vi: if is_instance_valid(n): n.process_mode = Node.PROCESS_MODE_INHERIT)
	await _sin("Sin física", func(): PhysicsServer3D.set_active(false); g.player.process_mode = Node.PROCESS_MODE_DISABLED, func(): PhysicsServer3D.set_active(true); g.player.process_mode = Node.PROCESS_MODE_INHERIT)
	await _sin("Sin nada (solo cielo)", func(): run.root.visible = false; g.rig.visible = false; g.ui.visible = false, func(): run.root.visible = true; g.rig.visible = true; g.ui.visible = true)
	await _mide("Todo otra vez")
	Engine.max_fps = antes.fps
	if is_instance_valid(g):
		g.set_process(true)
		g._res_play_t = 0.0
		g._fps_avg = 60.0
	_fin = true
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
	var b := Button.new()
	b.text = "CERRAR"
	b.custom_minimum_size = Vector2(180, 60)
	b.position = Vector2(_c.size.x - 210, _c.size.y - 80)
	b.size = Vector2(180, 60)
	b.pressed.connect(cierra)
	_c.add_child(b)
	var k := Button.new()
	k.text = "COPIAR"
	k.position = Vector2(_c.size.x - 410, _c.size.y - 80)
	k.size = Vector2(180, 60)
	k.pressed.connect(func(): DisplayServer.clipboard_set(texto()); k.text = "COPIADO")
	_c.add_child(k)
	_c.queue_redraw()
	print(texto())

func cierra() -> void:
	if is_instance_valid(g):
		g.router.enabled = true
	vivo = null
	queue_free()

func cabecera() -> String:
	var vp: Viewport = g.get_viewport()
	var v := (vp as Window).size if vp is Window else Vector2i.ZERO
	return "%s · %s · %dx%d · 3D %d %% · suavizado %d · %s · memoria %d MB" % [GameUI.VERSION, ["Baja", "Media", "Alta"][clampi(Settings.graphics_preset, 0, 2)], v.x, v.y, int(vp.scaling_3d_scale * 100), vp.msaa_3d, RenderingServer.get_video_adapter_name().left(40), int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)]

func texto() -> String:
	var l := PackedStringArray(["DIAGNÓSTICO BARCELONA · " + cabecera()])
	for f: Array in filas:
		l.append("%s: %.1f ms (%.0f FPS) · peor %.0f · órdenes %d · lógica %.1f · física %.1f" % [f[0], f[1], 1000.0 / maxf(f[1], 0.1), f[2], f[3], f[4], f[5]])
	return "\n".join(l)

func _pinta() -> void:
	var s := _c.size
	var u := s.y / 720.0
	if not _fin:
		_c.draw_rect(Rect2(s.x * 0.5 - 260 * u, 8 * u, 520 * u, 44 * u), Color(KitUI.INK, 0.85))
		var t := "Diagnóstico %d de 17 · no toques nada" % (filas.size() + 1)
		KitUI.txt(_c, Vector2(s.x * 0.5 - KitUI.tw(t, int(22 * u)) * 0.5, 38 * u), t, int(22 * u), KitUI.YEL)
		return
	_c.draw_rect(Rect2(Vector2.ZERO, s), Color(KitUI.INK, 0.96))
	KitUI.txt(_c, Vector2(50 * u, 46 * u), "DIAGNÓSTICO · haz una captura de esta pantalla", int(28 * u), KitUI.YEL)
	KitUI.txt(_c, Vector2(50 * u, 76 * u), cabecera(), int(16 * u), KitUI.GREY)
	var todo: float = filas[0][1]
	for i in filas.size():
		var f: Array = filas[i]
		var y := (112 + i * 31) * u
		var gana := todo - float(f[1])
		var col := KitUI.GREEN if gana > todo * 0.25 else KitUI.WHITE
		KitUI.txt(_c, Vector2(50 * u, y), f[0], int(21 * u), col)
		KitUI.txt(_c, Vector2(400 * u, y), "%.1f ms" % f[1], int(21 * u), col)
		KitUI.txt(_c, Vector2(530 * u, y), "%d FPS" % int(1000.0 / maxf(f[1], 0.1)), int(21 * u), col)
		KitUI.txt(_c, Vector2(660 * u, y), "peor %d" % int(f[2]), int(18 * u), KitUI.GREY)
		KitUI.txt(_c, Vector2(790 * u, y), "%d órd · lóg %.1f · fís %.1f" % [f[3], f[4], f[5]], int(18 * u), KitUI.GREY)
