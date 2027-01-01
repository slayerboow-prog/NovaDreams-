class_name BcnCarga
extends CanvasLayer
## Pantalla de carga de un barrio. Lo que antes daba tirones jugando se hace aquí, con la pantalla tapada: levantar el barrio,
## leer los sectores que rodean la salida, y dibujar una vez cada material y cada pieza para que la gráfica compile sus programas.

const CONSEJOS := ["Farolas, toldos, cables, coches y bancos: todo sirve para seguir la línea.", "Las tapas de alcantarilla se abren: hay otra ciudad debajo.",
	"Los trenes paran: súbete encima y salta de uno a otro.", "Los escaparates se rompen si entras corriendo.", "Hay atajos escondidos en algunas azoteas y patios."]
const PLAZO_S := 25.0                    # pase lo que pase, a los 25 s se juega
static var viva: BcnCarga

var hecho := 0.0
var fases := {}                          # lo que ha tardado cada fase (ms), para las pruebas
var _titulo := ""
var _nota := "Levantando el barrio"
var _tex: Texture2D
var _ciudad := "BARCELONA"
var _c: Control
var _visto := 0.0
var _consejo := 0

## Entra en un barrio con la pantalla puesta. antes: lo que haya que hacer nada más montarlo (p. ej. dejar al atleta en el andén)
static func entra(g: Node, donde: String, titulo: String, foto: Texture2D = null, antes := Callable()) -> BcnRun:
	if is_instance_valid(viva):
		return null
	var p := BcnCarga.new()
	viva = p
	p._titulo = titulo if titulo not in ["BARCELONA", "TORREVIEJA"] else BcnBocas.nombre(donde).to_upper()
	p._ciudad = BcnBocas.ciudad(donde)
	p._tex = foto
	g.get_tree().root.add_child(p)
	for i in 3:                            # que se vea antes de que empiece lo pesado
		await p.get_tree().process_frame
	var t := Time.get_ticks_msec()
	var r := BcnRun.entrar(g, donde)
	p.fases.levantar = Time.get_ticks_msec() - t
	if antes.is_valid():
		antes.call(r)
	g.router.enabled = false
	await p._prepara(r)
	if is_instance_valid(r) and OriginsRun.active == r:
		g.router.enabled = true
	g._res_play_t = 0.0                    # la carga no cuenta para medir si el aparato va justo
	g._fps_avg = 60.0
	await p._fuera()
	viva = null
	return r

func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_consejo = randi() % CONSEJOS.size()
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_c)
	_c.draw.connect(_pinta)

func _process(dt: float) -> void:
	_visto = move_toward(_visto, hecho, dt * 1.6)
	_c.queue_redraw()

func _pinta() -> void:
	var s := _c.size
	var u := clampf(s.y / 720.0, 0.5, 2.4)
	_c.draw_rect(Rect2(Vector2.ZERO, s), KitUI.INK)
	if _tex:
		KitUI.art_bg(_c, s, _tex, 0.5)
		_c.draw_rect(Rect2(Vector2.ZERO, s), Color(KitUI.INK, 0.52))
	var x := maxf(s.x * 0.07, 40.0)
	var an := s.x - x * 2.0
	KitUI.titulo(_c, Vector2(x, s.y * 0.60), _ciudad + "\n" + _titulo.trim_prefix(_ciudad + " · "), int(52 * u), an * 0.8)
	var y := s.y - maxf(78.0 * u, 46.0)
	_c.draw_rect(Rect2(x, y, an, 2.0 * u), Color(1, 1, 1, 0.16))
	_c.draw_rect(Rect2(x, y, an * _visto, 2.0 * u), KitUI.YEL)
	KitUI.txt(_c, Vector2(x, y + maxf(30 * u, 20.0)), CONSEJOS[_consejo], maxi(int(19 * u), 14), KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 500)
	var n := "%s  %d %%" % [_nota, int(_visto * 100.0)]
	KitUI.txt(_c, Vector2(x + an - KitUI.tw(n, maxi(int(19 * u), 14), 500), y - 12 * u), n, maxi(int(19 * u), 14), Color(KitUI.WHITE, 0.8), 0, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 500)

func _prepara(r: BcnRun) -> void:
	var t0 := Time.get_ticks_msec()
	var d := r.distrito
	hecho = 0.35
	var vp := r.game.get_viewport()
	vp.disable_3d = true                   # dibujar la ciudad detrás de la pantalla sería tiempo perdido
	await get_tree().process_frame
	# 1 · los sectores de alrededor, del más cercano al más lejano: se quedan guardados y al llegar a ellos ya están leídos
	_nota = "Leyendo las calles"
	var ks: Array = d.sectores.duplicate()
	var p: Vector3 = r.cp[0]
	if d.bloques:                          # ciudad grande: primero, los bloques que rodean la salida; el resto llega mientras se juega
		_nota = "Bajando las calles"
		d.bloques.mira(p)
		var t9 := Time.get_ticks_msec()
		get_tree().paused = true               # sin suelo todavía: el atleta no se mueve
		while is_instance_valid(d) and not d.bloques.faltan(p, 60.0).is_empty() and Time.get_ticks_msec() - t9 < 60000:
			d.bloques.mira(p)
			await get_tree().process_frame
		get_tree().paused = false
		if not is_instance_valid(d):
			return
		d.reparte(p, true)
		r._go(r.cp)
		_nota = "Leyendo las calles"
		t0 = Time.get_ticks_msec()
		ks = d._alrededor(p).filter(func(k): return d.esta(k))
	ks.sort_custom(func(a, b): return d._dist(a, p) < d._dist(b, p))
	for i in ks.size():
		if not is_instance_valid(d) or Time.get_ticks_msec() - t0 > PLAZO_S * 600.0:
			break
		if not d.adelanta(ks[i]):
			break                            # la memoria reservada para esto está llena
		hecho = 0.35 + 0.35 * float(i + 1) / ks.size()
		await get_tree().process_frame
	fases.sectores = Time.get_ticks_msec() - t0
	# 2 · cada material con cada forma de dibujarse (malla suelta o repetida): el primer dibujado es el que compila
	_nota = "Encendiendo las luces"
	var t1 := Time.get_ticks_msec()
	vp.disable_3d = false
	if is_instance_valid(d):
		await _calienta(d, r.game.camera.cam, r)
	fases.sombreadores = Time.get_ticks_msec() - t1
	# 3 · lo que falte por poner cerca del atleta
	_nota = "Todo listo"
	var t2 := Time.get_ticks_msec()
	while is_instance_valid(d) and (not d._montando.is_empty() or not d._tareas.is_empty()) and Time.get_ticks_msec() - t2 < 4000:
		d.apura(8000)
		await get_tree().process_frame
	fases.remate = Time.get_ticks_msec() - t2
	hecho = 1.0
	for i in 4:
		await get_tree().process_frame

## La ciudad entera se esconde mientras tanto: solo se dibujan las muestras, unas pocas por imagen, y así la barra avanza
func _calienta(d: BcnDistrito, cam: Camera3D, r: BcnRun) -> void:
	var L: Array = []                      # [malla, material o null, ¿repetida?]
	for nom: String in BcnDistrito._piezas:
		L.append([BcnDistrito._piezas[nom], null, true])
	var vistos := {}
	for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m and not vistos.has(m):
				vistos[m] = true
				L.append([mi.mesh, m, false])
	r.root.visible = false
	var h := Node3D.new()
	cam.add_child(h)
	for i in L.size():
		var q: Array = L[i]
		var m: Mesh = q[0]
		var gi: GeometryInstance3D
		if q[2]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = m
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D())
			mm.set_instance_color(0, Color.WHITE)
			gi = MultiMeshInstance3D.new()
			gi.multimesh = mm
		else:
			gi = MeshInstance3D.new()
			gi.mesh = m
			gi.material_override = q[1]
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.position = Vector3((i % 20 - 10) * 0.004, (i / 20 % 20 - 10) * 0.004, -0.6)
		gi.scale = Vector3.ONE * (0.003 / maxf(m.get_aabb().size.length(), 0.01))
		h.add_child(gi)
		if i % 8 == 7:
			hecho = 0.70 + 0.28 * float(i) / L.size()
			await get_tree().process_frame
			if not is_instance_valid(h) or not is_instance_valid(r) or not is_instance_valid(r.root):
				return
	await get_tree().process_frame
	if is_instance_valid(r) and is_instance_valid(r.root):
		r.root.visible = true              # lo que quede (luces, texturas grandes) lo termina el primer dibujado de verdad, aún tapado
	await get_tree().process_frame
	if is_instance_valid(h):
		h.queue_free()

func _fuera() -> void:
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(_c, "modulate:a", 0.0, 0.35)
	await t.finished
	queue_free()
