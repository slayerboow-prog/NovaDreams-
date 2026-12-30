class_name HudCache
extends Control
## Guarda lo que pinta un panel de la interfaz en una imagen y enseña la imagen. Los mandos táctiles son unas 130 órdenes de dibujo y casi
## siempre están quietos: así solo se pintan cuando cambian (un toque, el joystick, un aviso) y el resto del tiempo son una sola orden.
## El panel no se entera: sigue en su sitio, con su lógica y sus toques; solo su dibujo va a otro lienzo.
##   HudCache.pon(touch)

var de: Control
var _vp := RID()
var _lienzo := RID()
var _tam := Vector2i.ZERO
var _trans := Transform2D()
var _t := 0.0
var _falta := 3                          # imágenes que quedan por pintar
var pintadas := 0                       # cuántas veces se ha repintado (para las pruebas)

static func pon(c: Control) -> HudCache:
	var h := HudCache.new()
	h.de = c
	h.name = String(c.name) + "Imagen"
	c.get_parent().add_child(h)
	c.get_parent().move_child(h, c.get_index())
	return h

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000                 # después de que los paneles decidan si se repintan
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = m
	_vp = RenderingServer.viewport_create()
	_lienzo = RenderingServer.canvas_create()
	RenderingServer.viewport_set_parent_viewport(_vp, get_viewport().get_viewport_rid())
	RenderingServer.viewport_set_transparent_background(_vp, true)
	RenderingServer.viewport_set_disable_3d(_vp, true)
	RenderingServer.viewport_set_clear_mode(_vp, RenderingServer.VIEWPORT_CLEAR_ALWAYS)
	RenderingServer.viewport_attach_canvas(_vp, _lienzo)
	RenderingServer.viewport_set_active(_vp, true)
	RenderingServer.viewport_set_update_mode(_vp, RenderingServer.VIEWPORT_UPDATE_DISABLED)
	RenderingServer.canvas_item_set_parent(de.get_canvas_item(), _lienzo)
	_vigila(de)
	de.child_entered_tree.connect(func(n: Node): if n is CanvasItem: _vigila(n))
	de.visibility_changed.connect(_cambia)
	_cambia()

func _vigila(c: CanvasItem) -> void:
	c.draw.connect(func(): _falta = maxi(_falta, 1))
	for n in c.get_children():
		if n is CanvasItem:
			_vigila(n)

func _cambia() -> void:
	visible = de.visible
	_falta = 3

func _process(dt: float) -> void:
	_t += dt
	if not visible:
		return
	var v := get_viewport()
	var t := (v as Window).size if v is Window else Vector2i(v.get_visible_rect().size)
	var x := v.get_final_transform() * get_canvas_transform()
	if t != _tam or x != _trans:
		_tam = t
		_trans = x
		RenderingServer.viewport_set_size(_vp, t.x, t.y)
		RenderingServer.viewport_set_global_canvas_transform(_vp, x)
		_falta = 3
		queue_redraw()
	if _falta > 0 and _t >= 0.045:
		_t = 0.0
		_falta -= 1
		pintadas += 1
		RenderingServer.viewport_set_update_mode(_vp, RenderingServer.VIEWPORT_UPDATE_ONCE)

func _draw() -> void:
	if _tam.x > 0:
		var r := _trans.affine_inverse() * Rect2(Vector2.ZERO, Vector2(_tam))
		RenderingServer.canvas_item_add_texture_rect(get_canvas_item(), r, RenderingServer.viewport_get_texture(_vp))

func _exit_tree() -> void:
	if _vp.is_valid():
		RenderingServer.free_rid(_vp)
		RenderingServer.free_rid(_lienzo)
		_vp = RID()
