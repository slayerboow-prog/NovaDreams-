class_name MiPersonaje
extends RefCounted
## Personaje privado: su modelo no va en el juego publicado. Su dueño elige una vez su archivo en Ajustes y se queda guardado en su
## navegador (IndexedDB); no se envía a ningún sitio. Sin archivo, el juego lleva el atleta de todos.

const DIR := "res://mio/"
const MODELO := DIR + "atleta.glb"
const CLAVE := "fr_mio"
const FICHERO := "/tmp/mio.pck"
const PIEZAS := ["atleta.glb", "piel.jpg", "piel_m.png", "piel_n.jpg", "ojo.png", "rostro.jpg", "rostro_n.jpg"]
static var _vivo := []             # lo cargado: el fichero se borra para no ocupar memoria dos veces

## Lo que trae el archivo desde que lleva la ropa nueva (los primeros no lo traían y siguen valiendo).
const PRO := ["shaders/atleta_piel.gdshader", "shaders/atleta_pelo.gdshader", "shaders/atleta_tela.gdshader", "shaders/atleta_ojo.gdshader", "shaders/atleta_pestana.gdshader", "shaders/atleta_dientes.gdshader", "shaders/atleta_hilo.gdshader", "shaders/atleta_jiron.gdshader", "shaders/atleta_carne.gdshader", "shaders/atleta_joya.gdshader",
	"camiseta_n.png", "camiseta_m.png", "camiseta_roto.png", "camiseta_tierra.png", "pantalon_m.png", "pantalon_roto.png", "pantalon_tierra.png", "zapatilla.jpg", "logo_ros.png", "logo_ros_h.png", "punto_d.png", "sarga_d.png",
	"arrugas.png", "labio.png", "labio_n.png", "rostro_ao.jpg", "habla.png", "risa.png", "dientes.png", "dientes_h.png", "joyas/collar.res", "joyas/pulsera.res"]

static func pro() -> bool:
	return ResourceLoader.exists(DIR + "shaders/atleta_ojo.gdshader")

static func puesto() -> bool:
	return not _vivo.is_empty() or ResourceLoader.exists(MODELO)

static func guardado() -> bool:
	return OS.has_feature("web") and int(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')?1:0}catch(e){return 0}})()" % CLAVE, true)) == 1

const LEE := """
window.__frmio = {ok: 0, b: null, k: 0, saca: function () { var n = Math.min(3000000, this.b.byteLength - this.k);
	var o = this.b.slice(this.k, this.k + n); this.k += n; return o; }};
(function (d) { try {
	var r = indexedDB.open('fr_mio', 1);
	r.onupgradeneeded = function () { r.result.createObjectStore('f'); };
	r.onerror = function () { d.ok = -1; };
	r.onsuccess = function () { try {
		var g = r.result.transaction('f').objectStore('f').get('pck');
		g.onerror = function () { d.ok = -1; };
		g.onsuccess = function () { r.result.close(); if (g.result && g.result.byteLength) { d.b = g.result; d.ok = 1; } else d.ok = -1; };
	} catch (e) { d.ok = -1; } };
} catch (e) { d.ok = -1; } })(window.__frmio);
"""

## Antes de abrir el juego: deja el personaje cargado. Si algo falla, se juega con el de todos.
static func carga(arbol: SceneTree) -> void:
	if String(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % INTENTO, true)) == GameUI.VERSION:
		fallo = true
		return
	_apunta(GameUI.VERSION)
	JavaScriptBridge.eval(LEE, true)
	var d = JavaScriptBridge.get_interface("__frmio")
	var t0 := Time.get_ticks_msec()
	while int(d.ok) == 0 and Time.get_ticks_msec() - t0 < 8000:
		await arbol.process_frame
	if int(d.ok) == 1:
		var f := FileAccess.open(FICHERO, FileAccess.WRITE)
		if f != null:
			while int(d.k) < int(d.b.byteLength):
				f.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(d.saca()))
				await arbol.process_frame
			f.close()
			monta(FICHERO)
			DirAccess.remove_absolute(FICHERO)
	JavaScriptBridge.eval("delete window.__frmio", true)

static func monta(ruta: String) -> bool:
	if not ProjectSettings.load_resource_pack(ruta, false) or not ResourceLoader.exists(MODELO):
		return false
	for p: String in PIEZAS + (PRO if pro() else []):
		_vivo.append(load(DIR + p))
	if _vivo.has(null):
		_vivo.clear()
		return false
	# Y todo lo demás que traiga el archivo: el fichero se borra al terminar, y lo que no quede cargado aquí ya no se puede leer
	# (un archivo con una pieza fuera de la lista tumbaba la página entera al montar el pantalón)
	for p: String in _todo(DIR):
		if ResourceLoader.exists(p):
			var r := load(p)
			if r != null and not _vivo.has(r): _vivo.append(r)
	HumanModel.modelo = MODELO
	return true

## Cada recurso del archivo, esté o no en las listas. En el juego exportado las carpetas enseñan «pieza.png.import» y «pieza.res.remap».
static func _todo(carpeta: String) -> Array:
	var sale := []
	for f: String in DirAccess.get_files_at(carpeta):
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if n.ends_with(".uid") or n.ends_with(".gdshaderinc") or n.ends_with(".md"): continue
		if not sale.has(carpeta + n): sale.append(carpeta + n)
	for c: String in DirAccess.get_directories_at(carpeta):
		sale.append_array(_todo(carpeta + c + "/"))
	return sale

## Seguro contra el bloqueo: se apunta el intento antes de montar y se borra cuando el juego ya está abierto. Si la página se cae a
## medias, la siguiente vez se abre con el atleta de todos en vez de caerse otra vez (antes no había forma de volver a entrar).
const INTENTO := "fr_mio_intento"
static var fallo := false          # el archivo guardado tumbó la carga anterior con esta versión: no se ha montado

static func _apunta(v: String) -> void:
	JavaScriptBridge.eval("(function(){try{%s}catch(e){}})()" % ("localStorage.setItem('%s','%s')" % [INTENTO, v] if v != "" else "localStorage.removeItem('%s')" % INTENTO), true)

static func abierto() -> void:
	if OS.has_feature("web") and not fallo: _apunta("")

## Ventana del navegador para elegir el archivo (el selector del teléfono solo se abre tocando un botón de la página).
const ELIGE := """
(function () {
	if (document.getElementById('frmio')) return;
	var v = document.createElement('div'); v.id = 'frmio';
	v.style.cssText = 'position:fixed;inset:0;z-index:99999;background:rgba(6,11,24,.94);color:#f6f8fc;font:600 17px system-ui,sans-serif;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px;text-align:center;padding:24px';
	var b = 'display:inline-block;padding:15px 30px;border-radius:4px;font-weight:700;';
	var hay = 0; try { hay = localStorage.getItem('fr_mio'); } catch (e) {}
	v.innerHTML = '<div style="font-size:24px;font-weight:800;font-style:italic">MI PERSONAJE</div><div id="frmio_t">Elige tu archivo mi_personaje.pck. Se guarda solo en este navegador.</div>' +
		'<label style="' + b + 'background:#ffc62e;color:#0b1224">ELEGIR ARCHIVO<input id="frmio_f" type="file" style="display:none"></label>' +
		(hay ? '<div id="frmio_q" style="' + b + 'border:1px solid #8fd0ff">QUITAR MI PERSONAJE</div>' : '') + '<div id="frmio_x" style="' + b + '">CERRAR</div>';
	document.body.appendChild(v);
	['touchstart', 'touchend', 'touchmove', 'mousedown', 'mouseup', 'pointerdown', 'pointerup', 'click', 'keydown'].forEach(function (e) { v.addEventListener(e, function (x) { x.stopPropagation(); }); });
	var di = function (t) { document.getElementById('frmio_t').textContent = t; };
	var base = function (f) { var r = indexedDB.open('fr_mio', 1); r.onupgradeneeded = function () { r.result.createObjectStore('f'); };
		r.onerror = function () { di('Este navegador no deja guardar el archivo (¿navegación privada?).'); };
		r.onsuccess = function () { var t = r.result.transaction('f', 'readwrite'); f(t.objectStore('f'));
			t.oncomplete = function () { location.reload(); }; t.onabort = t.onerror = function () { di('No hay sitio para guardarlo en este navegador.'); }; }; };
	document.getElementById('frmio_x').onclick = function () { v.remove(); };
	if (hay) document.getElementById('frmio_q').onclick = function () { localStorage.removeItem('fr_mio'); localStorage.removeItem('fr_mio_intento'); base(function (s) { s.delete('pck'); }); };
	document.getElementById('frmio_f').onchange = function () {
		var a = this.files[0]; if (!a) return; di('Guardando…');
		a.arrayBuffer().then(function (b) {
			var c = new Uint8Array(b, 0, 4);
			if (b.byteLength < 1000 || c[0] != 71 || c[1] != 68 || c[2] != 80 || c[3] != 67) { di('Ese archivo no es un personaje de Freerun.'); return; }
			localStorage.setItem('fr_mio', '1'); localStorage.removeItem('fr_mio_intento'); base(function (s) { s.put(b, 'pck'); });
		}).catch(function () { di('No se ha podido leer el archivo.'); });
	};
})();
"""

static func elige() -> void:
	JavaScriptBridge.eval(ELIGE, true)
