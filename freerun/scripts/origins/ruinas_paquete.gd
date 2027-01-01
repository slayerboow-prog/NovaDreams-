class_name RuinasPaquete
extends CanvasLayer
## En la web la región de Ruinas va aparte: lo que vale para todos (ruinas.pck) y las texturas en el formato del aparato
## (ruinas_tex_movil.pck o ruinas_tex_pc.pck). Se descargan al entrar por primera vez en la sesión:
## así el juego no tarda más en abrirse. En la aplicación ya viene dentro.

const PRUEBA := "res://assets/ruinas/plaza.res"
const FICHERO := "/tmp/ruinas.pck"
const TEXTURAS := "/tmp/ruinas_tex.pck"
const COMUN := 0.56                       # lo que pesa la parte común en la descarga
var _que := "ruinas"             # paquete que se baja: ruinas o vor
var _titulo := "RUINAS OLVIDADAS"
var _prueba := PRUEBA
var _c: Control
var _nota := "Preparando el viaje…"

static func listo() -> bool:
	return ResourceLoader.exists(PRUEBA) and (not OS.has_feature("web") or FileAccess.file_exists(FICHERO))

## Lo que la región tiene cargado. En la web el fichero descargado ocupa memoria (68 MB): en cuanto la obra está en pie
## se borra, así que volver a levantarla (REINICIAR, caída con el puente roto) tira de aquí.
static var vivo := {}

static func trae(r: String) -> Resource:
	if not vivo.has(r):
		vivo[r] = load(r)
	return vivo[r]

static func montada() -> void:
	if not OS.has_feature("web"):
		return
	for f: String in [FICHERO, TEXTURAS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

static func suelta() -> void:
	vivo.clear()

## Otra escena que también va aparte (VOR): se baja la primera vez que se abre y el fichero se borra al soltarla.
## Con `unico`, el paquete es el mismo en móvil y PC (que.pck, sin _movil ni _pc).
static func traer_extra(ui: Node, que: String, titulo: String, prueba: String, unico := false) -> bool:
	if ResourceLoader.exists(prueba) and (not OS.has_feature("web") or FileAccess.file_exists("/tmp/%s.pck" % que)):
		return true
	if not OS.has_feature("web"):
		return false
	var p := RuinasPaquete.new()
	p.layer = 100
	p._que = que
	p._titulo = titulo
	p._prueba = prueba
	p._unico = unico
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.get_tree().root.add_child(p)
	p._cartel()
	var ok: bool = await p._baja()
	p.queue_free()
	return ok

## Devuelve true cuando la región se puede montar. Enseña el avance; si falla, avisa y deja seguir jugando.
static func traer(ui: Node, titulo := "RUINAS OLVIDADAS", levanta := "Levantando las ruinas…") -> bool:
	var p := RuinasPaquete.new()
	p._titulo = titulo
	p.layer = 60
	ui.get_tree().root.add_child(p)
	p._cartel()
	await p.get_tree().process_frame
	await p.get_tree().process_frame
	var ok := listo()
	if not ok and OS.has_feature("web"):
		# primero las texturas: si la descarga se corta, «listo» (que mira la parte común) sigue siendo que no
		p._que = "ruinas_tex"
		p._prueba = ""
		p._tramo = Vector2(0.0, 1.0 - COMUN)
		ok = await p._baja()
		if ok:
			p._que = "ruinas"
			p._prueba = PRUEBA
			p._unico = true
			p._tramo = Vector2(1.0 - COMUN, 1.0)
			ok = await p._baja()
	if ok:
		p._nota = levanta
		p._c.queue_redraw()
		await p.get_tree().process_frame
		await p.get_tree().process_frame
	p.queue_free()
	return ok

## Lectura por trozos con fetch: enseña el avance real y no guarda el fichero dos veces en memoria.
const JS := """
window.__frpck = {q: [], n: 0, t: 0, fin: 0, mal: 0, saca: function () {
	var a = [], n = 0; while (this.q.length && n < 3000000) { var c = this.q.shift(); a.push(c); n += c.length; }
	var o = new Uint8Array(n), k = 0; a.forEach(function (c) { o.set(c, k); k += c.length; }); return o.buffer; }};
(function (d) {
	fetch(new URL('%s', location.href).href).then(function (r) {
		if (!r.ok) throw r.status;
		d.t = +r.headers.get('content-length') || 0; var l = r.body.getReader();
		return (function sig() { return l.read().then(function (x) {
			if (x.done) { d.fin = 1; return; }
			d.q.push(x.value); d.n += x.value.length; return sig(); }); })();
	}).catch(function () { d.mal = 1; });
})(window.__frpck);
"""
var _k := -1.0
var _unico := false
var _tramo := Vector2(0.0, 1.0)            # qué parte de la barra llena esta descarga

func _baja() -> bool:
	var fichero := "/tmp/%s.pck" % _que
	var f := FileAccess.open(fichero, FileAccess.WRITE)
	if f == null:
		return false
	JavaScriptBridge.eval(JS % ("%s%s.pck?v=%s" % [_que, "" if _unico else "_pc" if OS.has_feature("s3tc") else "_movil", GameUI.VERSION]), true)
	var d = JavaScriptBridge.get_interface("__frpck")
	_k = _tramo.x
	var parado := 0.0
	var visto := 0
	while true:
		var fin := int(d.fin) == 1
		if int(d.q.length) > 0:
			f.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(d.saca()))
		elif fin:
			break
		parado = 0.0 if int(d.n) != visto else parado + get_process_delta_time()
		visto = int(d.n)
		if int(d.mal) == 1 or (parado > 25.0 and not fin):
			f.close()
			return false
		_k = lerpf(_tramo.x, _tramo.y, clampf(float(f.get_position()) / float(d.t), 0.0, 1.0) if int(d.t) > 0 else 0.0)
		_c.queue_redraw()
		await get_tree().process_frame
	f.close()
	JavaScriptBridge.eval("delete window.__frpck", true)
	return ProjectSettings.load_resource_pack(fichero, false) and (_prueba == "" or ResourceLoader.exists(_prueba))

func _cartel() -> void:
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_c)
	_c.draw.connect(func():
		var s := _c.size
		var u := clampf(s.y / 720.0, 0.55, 2.4)
		_c.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.05, 0.1))
		var t := _titulo
		KitUI.txt(_c, Vector2((s.x - KitUI.tw(t, int(56 * u))) * 0.5, s.y * 0.45), t, int(56 * u), KitUI.WHITE)
		var n := _nota
		if _k >= 0.0 and _k < 1.0:
			n = ("Descargando a Sebas  %d %%" if _que == "sebas" else "Descargando la región  %d %%") % int(_k * 100.0)
		KitUI.txt(_c, Vector2((s.x - KitUI.tw(n, int(22 * u))) * 0.5, s.y * 0.53), n, int(22 * u), KitUI.YEL)
		if _k >= 0.0:
			var b := Rect2(Vector2(s.x * 0.5 - 220 * u, s.y * 0.58), Vector2(440, 8) * u)
			_c.draw_rect(b, Color(1, 1, 1, 0.14))
			_c.draw_rect(Rect2(b.position, Vector2(b.size.x * _k, b.size.y)), KitUI.YEL))
