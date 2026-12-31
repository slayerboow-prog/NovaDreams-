class_name TelefonoApps
extends RefCounted
## Las aplicaciones del móvil del personaje (ver TelefonoHolo, que pinta el cristal y les pasa los toques):
##  · MÚSICA: elige la canción que suena mientras se juega (Settings.radio; la pone Musica).
##  · MENSAJES: conversaciones con los aliados. Cada una es un guion con respuestas a elegir; lo elegido se guarda
##    en SaveData.movil y la conversación se reconstruye a partir de ello.
## Todo se dibuja en el espacio del panel y cada cosa tocable apunta su hueco en `_zonas`.

const AZUL := Color(0.35, 0.80, 1.0)
const CLARO := Color(0.80, 0.95, 1.0)
const CAB := 72.0
const FILA := 68.0                # filas y botones: con su hueco hacen 74 px, que son 44 pt en el iPhone
const FILA_CHAT := 90.0             # en la lista de chats cabe el nombre y dos líneas del último mensaje
const HUECO := 6.0                 # alto de la cabecera de una aplicación (px a 720 de alto)
const ESCRIBE := 0.9              # segundos que tarda en llegar cada mensaje de respuesta

## Conversaciones. Cada nodo: lo que escriben ("ellos") y las respuestas que se pueden dar ([texto, nodo siguiente]).
## Hablan del juego (movimientos, retos, el propio móvil): nada de la historia, que tiene su canon aparte.
const CHATS := {
	"sebas": {"nombre": "SEBAS", "color": Color(0.30, 0.75, 1.0), "inicio": "a", "nodos": {
		"a": {"ellos": ["¡Ey! ¿Ya tienes el móvil nuevo?", "Dime que no lo vas a usar solo para poner música."],
			"resp": [["Solo un poco de música", "b"], ["¿Qué entreno hoy?", "c"]]},
		"b": {"ellos": ["Vale, eso también cuenta.", "Abre MÚSICA y elige tema: sigue sonando mientras corres."],
			"resp": [["¿Y qué entreno hoy?", "c"], ["Luego te cuento", "fin"]]},
		"c": {"ellos": ["Empieza suave: un kong en un muro bajo y recepción limpia.", "Mantén SALTO más de segundo y medio y acércate al muro: sale solo."],
			"resp": [["¿Y si no hay muro?", "d"], ["Hecho, voy a por ello", "fin"]]},
		"d": {"ellos": ["Entonces te sale un dive. Rueda al caer y no pierdes velocidad."],
			"resp": [["Entendido", "fin"]]},
		"fin": {"ellos": ["Luego me cuentas cómo ha ido."]},
	}},
	"maximo": {"nombre": "MÁXIMO", "color": Color(1.0, 0.72, 0.30), "inicio": "a", "nodos": {
		"a": {"ellos": ["¿Sales a entrenar o qué?", "Yo ya he calentado."],
			"resp": [["Dame cinco minutos", "b"], ["¿Por dónde empiezo?", "c"]]},
		"b": {"ellos": ["Cinco. Ni uno más.", "Mientras, mira MISIONES en el móvil: hay retos nuevos cada día."],
			"resp": [["Voy a verlos", "fin"]]},
		"c": {"ellos": ["Abre el MAPA y elige sitio.", "Y si dudas con un movimiento, en MOVIMIENTOS están todos."],
			"resp": [["Vale, voy", "fin"]]},
		"fin": {"ellos": ["Nos vemos arriba."]},
	}},
	"freerun": {"nombre": "FREERUN", "color": Color(0.55, 1.0, 0.75), "inicio": "a", "nodos": {
		"a": {"ellos": ["Este es tu móvil. Sácalo cuando quieras con el botón MENÚ.", "MÚSICA: elige una canción y seguirá sonando mientras juegas.", "MENSAJES: aquí te escriben tus aliados."]},
	}},
}
const ORDEN := ["sebas", "maximo", "freerun"]

var app := ""                     # "" (inicio), "musica", "mensajes" o "chat"
var contacto := ""
var pagina := 0
var _zonas: Array = []            # [Rect2, Callable]: lo que se puede tocar en la pantalla actual
var aviso := ""                    # algo que decir en pantalla (lo recoge el teléfono)
var cerrar := false                # se ha pulsado la X: el móvil se guarda
var suena := ""                    # la pista que suena de verdad ahora (la pone el teléfono)
var _llega := 99.0                # tiempo desde la última respuesta del jugador: los mensajes de vuelta van llegando
var _toque_t := 0.0
var _toque_r := Rect2()

func inicio() -> void:
	_toque_t = 0.0
	app = ""
	contacto = ""
	pagina = 0
	_zonas.clear()

func abre(cual: String) -> void:
	_toque_t = 0.0
	app = cual
	pagina = 0
	_zonas.clear()
	_llega = 99.0

func avanza(dt: float) -> void:
	_llega += dt
	_toque_t = maxf(0.0, _toque_t - dt)

## Toque en el panel (ya en su espacio). Devuelve si ha cambiado de pantalla.
func toque(q: Vector2) -> bool:
	var antes := app + contacto
	for z in _zonas:
		if (z[0] as Rect2).has_point(q):
			_toque_r = z[0]
			_toque_t = 0.22
			(z[1] as Callable).call()
			_zonas.clear()      # lo de debajo ya es otra cosa hasta el próximo dibujo
			break
	return antes != app + contacto

# ───────── conversaciones ─────────

static var _hc := {}       # conversaciones ya reconstruidas (se tiran cuando cambia lo respondido)
static var _hc_h := -1
static var _rc := {}       # vistas previas ya recortadas

## Con quién se puede hablar ahora: en Origins quien juega es Máximo, así que no se escribe a sí mismo.
static func contactos() -> Array:
	var l := []
	for id: String in ORDEN:
		if id == "maximo" and OriginsRun.active != null: continue
		l.append(id)
	return l

static func _dadas(id: String) -> Array:
	var cs = SaveData.movil.get("chats", {})
	var crudo = (cs as Dictionary).get(id, []) if cs is Dictionary else []
	return crudo if crudo is Array else []

## La conversación con ese contacto hasta donde ha llegado:
## burbujas [[es_mía, texto]...], resp (respuestas que se pueden dar ahora), ellos (cuántos mensajes han escrito)
## y recientes (cuántas burbujas del final son la contestación a la última respuesta dada). No modificar lo devuelto.
static func hilo(id: String) -> Dictionary:
	var hh: int = [SaveData.movil.get("chats", {}), SaveData.movil.get("enc", {})].hash()
	if hh != _hc_h:
		_hc.clear()
		_hc_h = hh
	if _hc.has(id): return _hc[id]
	var c: Dictionary = CHATS[id]
	var nodos: Dictionary = c.nodos
	var dadas := _dadas(id)
	var b: Array = []
	var ellos := 0
	var recientes := 0
	var nodo: Dictionary = nodos[c.inicio]
	var resp: Array = []
	var i := 0
	var acabado := false      # el guion base ha llegado a su final: después vienen los encargos
	while true:
		var suyas: Array = nodo.get("ellos", [])
		for t in suyas:
			b.append([false, String(t)])
		ellos += suyas.size()
		recientes = suyas.size()
		var ops: Array = nodo.get("resp", [])
		if i >= dadas.size() or not (dadas[i] is int or dadas[i] is float):
			resp = ops
			acabado = ops.is_empty()
			break
		var e := int(dadas[i])
		if e < 0 or e >= ops.size() or not nodos.has(String(ops[e][1])):      # guardado de otra versión del guion: hasta aquí
			resp = ops
			break
		b.append([true, String(ops[e][0])])
		nodo = nodos[String(ops[e][1])]
		i += 1
	# los encargos de este contacto, uno detrás de otro: oferta → aceptar o dejar para luego → en curso → hecho
	var encargo := ""
	var hay_mas := false
	if acabado:
		for f: Dictionary in Encargos.de(id):
			var est := Encargos.estado(String(f.id))
			for t in f.oferta: b.append([false, String(t)])
			ellos += (f.oferta as Array).size()
			if est == "":
				resp = [[String(f.si), "@si:" + String(f.id)], [String(f.no), "@no:" + String(f.id)]]
				recientes = 0
				hay_mas = true
				break
			if est == "no":
				b.append([true, String(f.no)])
				for t in f.espera: b.append([false, String(t)])
				ellos += (f.espera as Array).size()
				recientes = (f.espera as Array).size()
				resp = [[String(f.retoma), "@si:" + String(f.id)]]
				hay_mas = true
				break
			b.append([true, String(f.si)])
			for t in f.dentro: b.append([false, String(t)])
			ellos += (f.dentro as Array).size()
			recientes = (f.dentro as Array).size()
			if est == "si":
				encargo = String(f.id)
				hay_mas = true
				break
			for t in f.fin: b.append([false, String(t)])      # hecho
			ellos += (f.fin as Array).size()
			recientes = 0
	# lo reciente: lo que han escrito ellos desde lo último que dijiste tú (llega de uno en uno al contestar)
	recientes = 0
	var hay_mio := false
	for j in range(b.size() - 1, -1, -1):
		if b[j][0]:
			hay_mio = true
			break
		recientes += 1
	if not hay_mio: recientes = 0
	var res := {"burbujas": b, "resp": resp, "ellos": ellos, "recientes": recientes, "dadas": i, "encargo": encargo, "pendiente": hay_mas}
	_hc[id] = res
	return res

static func sin_leer(id: String) -> int:
	var visto: Dictionary = SaveData.movil.get("visto", {}) if SaveData.movil.get("visto", {}) is Dictionary else {}
	return maxi(0, int(hilo(id).ellos) - int(visto.get(id, 0)))

static func sin_leer_total() -> int:
	var n := 0
	for id: String in contactos():
		n += sin_leer(id)
	return n

## Cuántas conversaciones tienen algo nuevo (lo que enseña el aviso)
static func chats_nuevos() -> int:
	var n := 0
	for id: String in contactos():
		if sin_leer(id) > 0: n += 1
	return n

func _leido(id: String, n: int) -> void:
	var visto: Dictionary = SaveData.movil.get("visto", {}) if SaveData.movil.get("visto", {}) is Dictionary else {}
	if int(visto.get(id, 0)) == n: return
	visto[id] = n
	SaveData.movil["visto"] = visto
	SaveData.cambia_movil()

func _responde(i: int) -> void:
	var ops: Array = hilo(contacto).resp
	if i >= 0 and i < ops.size() and String(ops[i][1]).begins_with("@"):      # respuesta a un encargo
		var q := String(ops[i][1]).substr(1).split(":")
		Encargos.pon_estado(q[1], q[0])
		if q[0] == "si" and Encargos.actual:
			aviso = "MISIÓN MARCADA EN EL MAPA" if Encargos.actual.marca(q[1]) else "MISIÓN ACEPTADA · sal al mundo libre para ir a por ella"
		_llega = 0.0
		return
	var chats: Dictionary = SaveData.movil.get("chats", {}) if SaveData.movil.get("chats", {}) is Dictionary else {}
	var dadas := _dadas(contacto).duplicate()
	dadas.append(i)
	chats[contacto] = dadas
	SaveData.movil["chats"] = chats
	SaveData.cambia_movil()
	_llega = 0.0

## Volver a empezar una conversación terminada (una respuesta mal pulsada no es para siempre)
func _reinicia() -> void:
	var chats: Dictionary = SaveData.movil.get("chats", {}) if SaveData.movil.get("chats", {}) is Dictionary else {}
	chats.erase(contacto)
	SaveData.movil["chats"] = chats
	var visto: Dictionary = SaveData.movil.get("visto", {}) if SaveData.movil.get("visto", {}) is Dictionary else {}
	visto[contacto] = int(hilo(contacto).ellos)
	SaveData.movil["visto"] = visto
	SaveData.cambia_movil()
	_llega = 99.0

func _pon(id: String) -> void:
	if Settings.radio == id: return
	Settings.radio = id
	Settings.save_settings()

## Alto que pide el contenido de la pantalla abierta (px a 720): el cristal se ajusta a él
func alto_cuerpo() -> float:
	match app:
		"musica": return float(Musica.CANCIONES.size() + 2) * (FILA + HUECO) - HUECO
		"mensajes": return float(contactos().size()) * (FILA_CHAT + HUECO) - HUECO
	return 320.0

# ───────── dibujo ─────────

static func _caja(r: Rect2, c: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c),
		Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])

static func _placa(ci: CanvasItem, r: Rect2, c: float, fondo: Color, borde: Color, ancho: float) -> void:
	var p := _caja(r, c)
	ci.draw_colored_polygon(p, fondo)
	p.append(p[0])
	ci.draw_polyline(p, borde, ancho, true)

## Iconos propios del móvil: "nota" (música), "chat" (mensajes), "onda" (lo que suena)
static func icono(ci: CanvasItem, cual: String, c: Vector2, s: float, col: Color, t := 0.0) -> void:
	match cual:
		"nota":
			ci.draw_circle(c + Vector2(-0.42, 0.52) * s, 0.26 * s, col)
			ci.draw_circle(c + Vector2(0.46, 0.34) * s, 0.26 * s, col)
			ci.draw_line(c + Vector2(-0.18, 0.52) * s, c + Vector2(-0.18, -0.62) * s, col, 0.14 * s, true)
			ci.draw_line(c + Vector2(0.70, 0.34) * s, c + Vector2(0.70, -0.80) * s, col, 0.14 * s, true)
			ci.draw_line(c + Vector2(-0.18, -0.62) * s, c + Vector2(0.70, -0.80) * s, col, 0.26 * s, true)
		"chat":
			var r := Rect2(c + Vector2(-0.85, -0.70) * s, Vector2(1.70, 1.10) * s)
			ci.draw_colored_polygon(_caja(r, 0.22 * s), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.45, 0.36) * s, c + Vector2(-0.05, 0.36) * s, c + Vector2(-0.55, 0.85) * s]), col)
			for i in 3:
				ci.draw_circle(c + Vector2(-0.42 + 0.42 * float(i), -0.15) * s, 0.11 * s, Color(0.03, 0.12, 0.28, col.a))
		"onda":
			for i in 4:
				var h := (0.35 + 0.55 * absf(sin(t * (5.0 + 1.3 * float(i)) + float(i) * 1.9))) * s
				ci.draw_line(c + Vector2((-0.6 + 0.4 * float(i)) * s, 0.7 * s), c + Vector2((-0.6 + 0.4 * float(i)) * s, 0.7 * s - h), col, 0.20 * s, true)

func _texto(ci: CanvasItem, font: Font, p: Vector2, s: String, fs: int, col: Color, tinta: Color) -> void:
	ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 7), tinta)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Pinta la aplicación abierta dentro del cristal `r`.
func pinta(ci: CanvasItem, r: Rect2, k: float, al: float, t: float) -> void:
	_zonas.clear()
	var font: Font = Neon.heavy()
	var tinta := Color(0.01, 0.04, 0.10, 0.75 * al)
	# cabecera: volver a la izquierda, el nombre en el centro y guardar el móvil a la derecha
	var titulo := "MÚSICA" if app == "musica" else ("MENSAJES" if app == "mensajes" else String(CHATS[contacto].nombre))
	var vuelve := Rect2(r.position, Vector2(r.size.x * 0.42, CAB * k))
	var equis := Rect2(r.end.x - 76.0 * k, r.position.y, 76.0 * k, CAB * k)
	var cy := r.position.y + CAB * 0.5 * k
	ci.draw_polyline(PackedVector2Array([Vector2(r.position.x + 31.0 * k, cy - 11.0 * k), Vector2(r.position.x + 19.0 * k, cy), Vector2(r.position.x + 31.0 * k, cy + 11.0 * k)]), Color(CLARO, al), 3.2 * k, true)
	var atras := "CHATS" if app == "chat" else "INICIO"
	_texto(ci, font, Vector2(r.position.x + 40.0 * k, cy + 6.5 * k), atras, int(20.0 * k), Color(CLARO, al), tinta)
	var xc := equis.get_center() + Vector2(4.0 * k, 0.0)
	ci.draw_line(xc + Vector2(-9, -9) * k, xc + Vector2(9, 9) * k, Color(CLARO, 0.95 * al), 3.0 * k, true)
	ci.draw_line(xc + Vector2(9, -9) * k, xc + Vector2(-9, 9) * k, Color(CLARO, 0.95 * al), 3.0 * k, true)
	if app == "chat":
		_zonas.append([vuelve, func(): abre("mensajes")])
	else:
		_zonas.append([vuelve, func(): inicio()])
	_zonas.append([equis, func(): cerrar = true])
	var ft := int(24.0 * k)
	var wt := font.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, ft).x
	var x_izq := r.position.x + 40.0 * k + font.get_string_size(atras, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20.0 * k)).x + 10.0 * k
	var cxt := maxf(r.get_center().x, x_izq + wt * 0.5)
	_texto(ci, font, Vector2(minf(cxt - wt * 0.5, equis.position.x - wt), cy + 9.0 * k), titulo, ft, Color(1, 1, 1, al), tinta)
	var ys := r.position.y + (CAB - 3.0) * k
	ci.draw_polyline_colors(PackedVector2Array([Vector2(r.position.x + 12.0 * k, ys), Vector2(r.get_center().x, ys), Vector2(r.end.x - 12.0 * k, ys)]),
		PackedColorArray([Color(AZUL, 0.0), Color(CLARO, 0.9 * al), Color(AZUL, 0.0)]), 1.6 * k, true)
	var cuerpo := Rect2(r.position + Vector2(12.0, CAB + 4.0) * k, r.size - Vector2(24.0, CAB + 16.0) * k)
	match app:
		"musica": _musica(ci, cuerpo, k, al, t, font, tinta)
		"mensajes": _lista(ci, cuerpo, k, al, font, tinta)
		"chat": _chat(ci, cuerpo, k, al, t, font, tinta)
	if _toque_t > 0.0:      # lo pulsado se enciende un instante
		ci.draw_rect(_toque_r, Color(CLARO, 0.30 * (_toque_t / 0.22) * al))

func _musica(ci: CanvasItem, c: Rect2, k: float, al: float, t: float, font: Font, tinta: Color) -> void:
	var filas: Array = [["", "MÚSICA DEL JUEGO", "la de cada modo de juego"]]
	for s in Musica.CANCIONES:
		filas.append([String(s[0]), String(s[1]), String(s[2])])
	filas.append(["-", "SIN MÚSICA", "en la partida"])
	var alto := FILA * k
	var hueco := HUECO * k
	var justo := (c.size.y + hueco) / float(filas.size()) - hueco      # con poco sitio (zurdo), filas algo más bajas antes que paginar
	if justo < alto and justo >= 54.0 * k: alto = justo
	var caben := maxi(2, int((c.size.y + hueco + 1.0) / (alto + hueco)))
	var paginas := 1
	var por := caben
	if filas.size() > caben:      # no caben todas: la última fila es para pasar de página
		por = caben - 1
		paginas = ceili(float(filas.size()) / float(por))
	pagina = clampi(pagina, 0, paginas - 1)
	var y := c.position.y
	for j in por:
		var i := pagina * por + j
		if i >= filas.size(): break
		var f: Array = filas[i]
		var id := String(f[0])
		var b := Rect2(c.position.x, y, c.size.x, alto)
		var on := Settings.radio == id
		_placa(ci, b, 8.0 * k, Color(0.10, 0.55, 0.95, 0.56 * al) if on else Color(0.03, 0.12, 0.28, 0.66 * al), Color(CLARO if on else AZUL, (1.0 if on else 0.55) * al), (2.2 if on else 1.4) * k)
		var ic := Vector2(b.position.x + 30.0 * k, b.get_center().y)
		var oye := on and id != "-" and (suena == id if id != "" else suena != "")      # las barras solo bailan si de verdad suena
		if oye:
			icono(ci, "onda", ic, 15.0 * k, Color(1, 1, 1, al), t)
		else:
			icono(ci, "nota", ic, 13.0 * k, Color(1, 1, 1, 0.9 * al))
			if id == "-":      # la nota tachada
				ci.draw_line(ic + Vector2(-13, 12) * k, ic + Vector2(14, -13) * k, Color(0.01, 0.05, 0.14, al), 6.0 * k, true)
				ci.draw_line(ic + Vector2(-13, 12) * k, ic + Vector2(14, -13) * k, Color(1.0, 0.45, 0.45, al), 2.8 * k, true)
		var sub := String(f[2])
		_texto(ci, font, Vector2(b.position.x + 60.0 * k, b.get_center().y + (-2.0 if sub != "" else 8.0) * k), String(f[1]), int(22.0 * k), Color(1, 1, 1, al), tinta)
		if sub != "":
			_texto(ci, font, Vector2(b.position.x + 60.0 * k, b.get_center().y + 20.0 * k), sub, int(19.0 * k), Color(CLARO, al), tinta)
		if on:      # marca de elegida
			var m := Vector2(b.end.x - 26.0 * k, b.get_center().y)
			ci.draw_polyline(PackedVector2Array([m + Vector2(-8, 0) * k, m + Vector2(-2, 7) * k, m + Vector2(10, -8) * k]), Color(1, 1, 1, al), 3.0 * k, true)
		_zonas.append([b.grow(hueco * 0.5), func(): _pon(id)])
		y += alto + hueco
	if paginas > 1:
		var b2 := Rect2(c.position.x, c.end.y - alto, c.size.x, alto)
		_placa(ci, b2, 8.0 * k, Color(0.04, 0.15, 0.32, 0.40 * al), Color(AZUL, 0.45 * al), 1.2 * k)
		var s2 := "MÁS  %d/%d" % [pagina + 1, paginas]
		var w := font.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20.0 * k)).x
		_texto(ci, font, Vector2(b2.get_center().x - w * 0.5, b2.get_center().y + 7.0 * k), s2, int(20.0 * k), Color(CLARO, al), tinta)
		_zonas.append([b2.grow(hueco * 0.5), func(): pagina = (pagina + 1) % paginas])

## El retrato de un contacto: una placa biselada con su color y su inicial
func _retrato(ci: CanvasItem, font: Font, cc: Vector2, lado: float, d: Dictionary, al: float) -> void:
	var rr := Rect2(cc - Vector2(lado, lado) * 0.5, Vector2(lado, lado))
	var col: Color = d.color
	_placa(ci, rr, lado * 0.24, Color(col.r * 0.22, col.g * 0.22, col.b * 0.26 + 0.05, 0.92 * al), Color(col, al), lado * 0.055)
	var ini := String(d.nombre).substr(0, 1)
	var fs := int(lado * 0.60)
	var wi := font.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, cc + Vector2(-wi * 0.5, lado * 0.22), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.lerp(Color.WHITE, 0.55), al))

func _recorta(font: Font, txt: String, tope: float, fs: int) -> String:
	var clave := "%s|%d|%d" % [txt, int(tope), fs]
	if _rc.has(clave): return _rc[clave]
	var corto := txt
	if font.get_string_size(corto, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > tope:
		while corto.length() > 4 and font.get_string_size(corto.strip_edges() + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > tope:
			corto = corto.substr(0, corto.length() - 1)
		corto = corto.strip_edges() + "…"
	if _rc.size() > 60: _rc.clear()
	_rc[clave] = corto
	return corto

## El texto partido en las líneas que ocupa a ese ancho
var _lc := {}
func _lineas(font: Font, txt: String, ancho: float, fs: int) -> PackedStringArray:
	var clave := "%s|%d|%d" % [txt, int(ancho), fs]
	if _lc.has(clave): return _lc[clave]
	var p := TextParagraph.new()
	p.width = ancho
	p.add_string(txt, font, fs)
	var l := PackedStringArray()
	for i in p.get_line_count():
		var g := p.get_line_range(i)
		l.append(txt.substr(g.x, g.y - g.x).strip_edges())
	if _lc.size() > 60: _lc.clear()
	_lc[clave] = l
	return l

func _lista(ci: CanvasItem, c: Rect2, k: float, al: float, font: Font, tinta: Color) -> void:
	var hueco := HUECO * k
	var nc := maxi(contactos().size(), 1)
	var alto := clampf((c.size.y + hueco) / float(nc) - hueco, FILA * k, FILA_CHAT * k)
	var dos := alto >= 86.0 * k      # ¿caben dos líneas de mensaje?
	var y := c.position.y
	for id: String in contactos():
		if y + alto > c.end.y + 2.0: break
		var d: Dictionary = CHATS[id]
		var h := hilo(id)
		var b := Rect2(c.position.x, y, c.size.x, alto)
		var nuevos := sin_leer(id)
		var yn := b.get_center().y - (18.0 if dos else 4.0) * k      # línea del nombre
		_placa(ci, b, 8.0 * k, Color(0.03, 0.12, 0.28, 0.70 * al), Color(CLARO if nuevos > 0 else AZUL, (0.85 if nuevos > 0 else 0.55) * al), 1.5 * k)
		_retrato(ci, font, Vector2(b.position.x + 35.0 * k, b.get_center().y), 46.0 * k, d, al)
		_texto(ci, font, Vector2(b.position.x + 68.0 * k, yn), String(d.nombre), int(22.0 * k), Color(1, 1, 1, al), tinta)
		if String(h.encargo) != "":      # tiene una misión tuya en curso
			var wn0 := font.get_string_size(String(d.nombre), HORIZONTAL_ALIGNMENT_LEFT, -1, int(22.0 * k)).x
			var et := Rect2(b.position.x + 68.0 * k + wn0 + 10.0 * k, yn - 18.0 * k, 66.0 * k, 21.0 * k)
			_placa(ci, et, 5.0 * k, Color(Encargos.ORO, 0.22 * al), Color(Encargos.ORO, al), 1.3 * k)
			ci.draw_string(font, Vector2(et.position.x + 8.0 * k, et.end.y - 5.0 * k), "MISIÓN", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * k), Color(Encargos.ORO.lerp(Color.WHITE, 0.4), al))
		var ult: Array = (h.burbujas as Array).back()
		var fsn := int(19.0 * k)
		var tope := b.size.x - (68.0 + (46.0 if nuevos > 0 else 12.0)) * k
		var lin := _lineas(font, ("Tú: " if ult[0] else "") + String(ult[1]), tope, fsn) if dos else PackedStringArray([("Tú: " if ult[0] else "") + String(ult[1])])
		if lin.size() > 2: lin = PackedStringArray([lin[0], " ".join(lin.slice(1))])
		for q in lin.size():
			var corto := _recorta(font, lin[q], tope, fsn)
			_texto(ci, font, Vector2(b.position.x + 68.0 * k, yn + (24.0 + 21.0 * float(q)) * k), corto, fsn, Color(CLARO if nuevos > 0 else CLARO.lerp(AZUL, 0.35), al), tinta)
		if nuevos > 0:
			var pc := Vector2(b.end.x - 25.0 * k, b.get_center().y)
			ci.draw_circle(pc, 13.0 * k, Color(1.0, 0.35, 0.35, al))
			var sn := str(mini(nuevos, 9))
			var wn := font.get_string_size(sn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18.0 * k)).x
			ci.draw_string(font, pc + Vector2(-wn * 0.5, 6.5 * k), sn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18.0 * k), Color(1, 1, 1, al))
		_zonas.append([b.grow(hueco * 0.5), func():
			contacto = id
			abre("chat")])
		y += alto + hueco

func _chat(ci: CanvasItem, c: Rect2, k: float, al: float, t: float, font: Font, tinta: Color) -> void:
	var h := hilo(contacto)
	var b: Array = h.burbujas
	# los mensajes de vuelta a la última respuesta llegan de uno en uno
	var faltan := clampi(int(h.recientes) - int(_llega / ESCRIBE), 0, int(h.recientes))
	var visibles := b.size() - faltan
	_leido(contacto, int(h.ellos) - faltan)
	# respuestas, abajo: botones a medida de dedo, separados de la conversación
	var resp: Array = h.resp if faltan == 0 else []
	var en_curso := String(h.encargo) if faltan == 0 else ""      # hay un encargo aceptado: el botón lo marca en el mapa
	var otra_vez := faltan == 0 and resp.is_empty() and int(h.dadas) > 0 and Encargos.de(contacto).is_empty()      # con encargos el hilo sigue vivo: no se reinicia
	if en_curso != "": otra_vez = true      # (misma casilla, otro rótulo)
	var ar := 64.0 * k      # con el hueco, 74 px: 44 pt en el iPhone
	var hueco := 10.0 * k
	var y := c.end.y
	var fr := int(20.0 * k)
	var n := 1 if otra_vez else resp.size()
	var juntas := n == 2 and c.size.y - (2.0 * ar + hueco + 16.0 * k) < 110.0 * k      # con poco alto (zurdo), las dos respuestas en una fila: que se vea a qué se contesta
	if n > 0:
		var alto_r := (ar if juntas else float(n) * ar + float(n - 1) * hueco) + 10.0 * k
		ci.draw_rect(Rect2(c.position.x - 6.0 * k, c.end.y - alto_r - 2.0 * k, c.size.x + 12.0 * k, alto_r + 8.0 * k), Color(0.01, 0.04, 0.12, 0.55 * al))
		var yl := c.end.y - alto_r - 2.0 * k
		ci.draw_polyline_colors(PackedVector2Array([Vector2(c.position.x, yl), Vector2(c.get_center().x, yl), Vector2(c.end.x, yl)]),
			PackedColorArray([Color(AZUL, 0.0), Color(CLARO, 0.7 * al), Color(AZUL, 0.0)]), 1.4 * k, true)
	for i in range(n - 1, -1, -1):
		if not juntas or i == n - 1: y -= ar
		var rb := Rect2(c.position.x, y, c.size.x, ar)
		if juntas:
			var medio := (c.size.x - hueco) * 0.5
			rb = Rect2(c.position.x + float(i) * (medio + hueco), y, medio, ar)
		var s := ("MARCAR EN EL MAPA" if en_curso != "" else "EMPEZAR DE NUEVO") if otra_vez else String(resp[i][0])
		var cb := Encargos.ORO if en_curso != "" else CLARO
		_placa(ci, rb, 10.0 * k, Color(0.02, 0.08, 0.20, 0.90 * al), Color(cb, (0.55 if (otra_vez and en_curso == "") else 1.0) * al), 2.0 * k)
		if juntas:
			var fj := int(20.0 * k)
			var tj := font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, rb.size.x - 16.0 * k, fj)
			ci.draw_multiline_string(font, Vector2(rb.position.x + 8.0 * k, rb.get_center().y - tj.y * 0.5 + font.get_ascent(fj)), s, HORIZONTAL_ALIGNMENT_CENTER, rb.size.x - 16.0 * k, fj, -1, Color(1, 1, 1, al))
		else:
			var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fr).x
			_texto(ci, font, Vector2(rb.get_center().x - w * 0.5, rb.get_center().y + 7.0 * k), s, fr, Color(1, 1, 1, (0.8 if otra_vez else 1.0) * al), tinta)
			if not otra_vez:      # flecha de enviar
				var fx := Vector2(rb.end.x - 22.0 * k, rb.get_center().y)
				ci.draw_polyline(PackedVector2Array([fx + Vector2(-6, -8) * k, fx + Vector2(4, 0) * k, fx + Vector2(-6, 8) * k]), Color(CLARO, al), 2.6 * k, true)
		var e := i
		if otra_vez:
			if en_curso != "":
				_zonas.append([rb.grow(hueco * 0.5), func():
					aviso = "MISIÓN MARCADA EN EL MAPA" if (Encargos.actual and Encargos.actual.marca(en_curso)) else "Sal al mundo libre para ir a por ella"])
			else:
				_zonas.append([rb.grow(hueco * 0.5), func(): _reinicia()])
		else:
			_zonas.append([rb.grow(hueco * 0.5), func(): _responde(e)])
		if not juntas: y -= hueco
	if juntas: y -= hueco
	var suelo := y - 6.0 * k
	# "escribiendo…"
	if faltan > 0:
		var pr := Rect2(c.position.x, suelo - 30.0 * k, 64.0 * k, 30.0 * k)
		_placa(ci, pr, 8.0 * k, Color(0.03, 0.12, 0.26, 0.85 * al), Color(AZUL, 0.5 * al), 1.2 * k)
		for i in 3:
			ci.draw_circle(pr.position + Vector2((19.0 + 13.0 * float(i)) * k, 16.0 * k - 3.5 * k * maxf(0.0, sin(t * 6.0 - float(i) * 0.9))), 3.6 * k, Color(CLARO, 0.9 * al))
		suelo = pr.position.y - 7.0 * k
	# burbujas, de la última hacia arriba, hasta donde quepan
	var fs := int(22.0 * k)
	var ancho := c.size.x * 0.88
	var mar := 10.0 * k
	for i in range(visibles - 1, -1, -1):
		var mio: bool = b[i][0]
		var txt := String(b[i][1])
		var tam := font.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, ancho - mar * 2.0, fs)
		var bh := tam.y + mar * 1.4
		if suelo - bh < c.position.y:      # no cabe entera: se ven sus últimas líneas, como al deslizar un chat
			var lin := _lineas(font, txt, ancho - mar * 2.0, fs)
			var al1 := tam.y / float(maxi(lin.size(), 1))
			var cab := mini(int((suelo - c.position.y - mar * 0.7) / al1), lin.size() - 1)
			if cab < 1: break
			var bp := Rect2(c.end.x - minf(ancho, tam.x + mar * 2.0) if mio else c.position.x, suelo - (al1 * float(cab) + mar * 0.7), minf(ancho, tam.x + mar * 2.0), al1 * float(cab) + mar * 0.7)
			var fp := Color(0.12, 0.52, 0.92, 0.80 * al) if mio else Color(0.03, 0.11, 0.25, 0.88 * al)
			ci.draw_polygon(PackedVector2Array([bp.position, Vector2(bp.end.x, bp.position.y), bp.end, Vector2(bp.position.x, bp.end.y)]), PackedColorArray([Color(fp, 0.25 * al), Color(fp, 0.25 * al), fp, fp]))
			for q in cab:
				ci.draw_string(font, Vector2(bp.position.x + mar, bp.position.y + al1 * float(q) + font.get_ascent(fs)), lin[lin.size() - cab + q], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, (0.75 if q == 0 else 1.0) * al))
			suelo = bp.position.y
			break
		var bw := minf(ancho, tam.x + mar * 2.0)
		var br := Rect2(c.end.x - bw if mio else c.position.x, suelo - bh, bw, bh)
		_placa(ci, br, 9.0 * k, Color(0.12, 0.52, 0.92, 0.80 * al) if mio else Color(0.03, 0.11, 0.25, 0.88 * al), Color(CLARO if mio else AZUL, (0.8 if mio else 0.5) * al), 1.2 * k)
		ci.draw_multiline_string(font, br.position + Vector2(mar, mar * 0.7 + font.get_ascent(fs)), txt, HORIZONTAL_ALIGNMENT_LEFT, ancho - mar * 2.0, fs, -1, Color(1, 1, 1, al))
		suelo = br.position.y - 7.0 * k
	if suelo - c.position.y > 34.0 * k and not b.is_empty():      # arriba, el día, como en cualquier mensajería
		var hoy := "HOY"
		var fh := int(15.0 * k)
		var wh := font.get_string_size(hoy, HORIZONTAL_ALIGNMENT_LEFT, -1, fh).x
		var ch := Rect2(c.get_center().x - wh * 0.5 - 12.0 * k, suelo - 26.0 * k, wh + 24.0 * k, 22.0 * k)
		_placa(ci, ch, 6.0 * k, Color(0.02, 0.08, 0.20, 0.70 * al), Color(AZUL, 0.35 * al), 1.0 * k)
		ci.draw_string(font, Vector2(ch.get_center().x - wh * 0.5, ch.get_center().y + 5.0 * k), hoy, HORIZONTAL_ALIGNMENT_LEFT, -1, fh, Color(CLARO, 0.85 * al))
