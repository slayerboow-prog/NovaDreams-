class_name TelefonoApps
extends RefCounted
## Las aplicaciones del móvil del personaje (ver TelefonoHolo, que pinta el cristal y les pasa los toques):
##  · MÚSICA: elige la canción que suena mientras se juega (Settings.radio; la pone Musica).
##  · MENSAJES: conversaciones con los aliados. Cada una es un guion con respuestas a elegir; lo elegido se guarda
##    en SaveData.movil y la conversación se reconstruye a partir de ello.
## Todo se dibuja en el espacio del panel y cada cosa tocable apunta su hueco en `_zonas`.

const AZUL := Color(0.35, 0.80, 1.0)
const CLARO := Color(0.80, 0.95, 1.0)
const CAB := 52.0                 # alto de la cabecera de una aplicación (px a 720 de alto)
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
var _llega := 99.0                # tiempo desde la última respuesta del jugador: los mensajes de vuelta van llegando
var _toque_t := 0.0
var _toque_r := Rect2()

func inicio() -> void:
	app = ""
	contacto = ""
	pagina = 0
	_zonas.clear()

func abre(cual: String) -> void:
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
			break
	return antes != app + contacto

# ───────── conversaciones ─────────

## La conversación con ese contacto hasta donde ha llegado:
## burbujas [[es_mía, texto]...], resp (respuestas que se pueden dar ahora), ellos (cuántos mensajes han escrito)
## y recientes (cuántas burbujas del final son la contestación a la última respuesta dada).
static func hilo(id: String) -> Dictionary:
	var c: Dictionary = CHATS[id]
	var nodos: Dictionary = c.nodos
	var dadas: Array = (SaveData.movil.get("chats", {}) as Dictionary).get(id, []) if SaveData.movil.get("chats", {}) is Dictionary else []
	var b: Array = []
	var ellos := 0
	var recientes := 0
	var nodo: Dictionary = nodos[c.inicio]
	var resp: Array = []
	var i := 0
	while true:
		var suyas: Array = nodo.get("ellos", [])
		for t in suyas:
			b.append([false, String(t)])
		ellos += suyas.size()
		recientes = suyas.size()
		var ops: Array = nodo.get("resp", [])
		if i >= dadas.size():
			resp = ops
			break
		var e := int(dadas[i])
		if e < 0 or e >= ops.size() or not nodos.has(String(ops[e][1])):      # guardado de otra versión del guion: hasta aquí
			resp = ops
			break
		b.append([true, String(ops[e][0])])
		nodo = nodos[String(ops[e][1])]
		i += 1
	return {"burbujas": b, "resp": resp, "ellos": ellos, "recientes": recientes if i > 0 else 0}

static func sin_leer(id: String) -> int:
	var visto: Dictionary = SaveData.movil.get("visto", {}) if SaveData.movil.get("visto", {}) is Dictionary else {}
	return maxi(0, int(hilo(id).ellos) - int(visto.get(id, 0)))

static func sin_leer_total() -> int:
	var n := 0
	for id: String in ORDEN:
		n += sin_leer(id)
	return n

func _leido(id: String, n: int) -> void:
	var visto: Dictionary = SaveData.movil.get("visto", {}) if SaveData.movil.get("visto", {}) is Dictionary else {}
	if int(visto.get(id, 0)) == n: return
	visto[id] = n
	SaveData.movil["visto"] = visto
	SaveData.cambia_movil()

func _responde(i: int) -> void:
	var chats: Dictionary = SaveData.movil.get("chats", {}) if SaveData.movil.get("chats", {}) is Dictionary else {}
	var dadas: Array = chats.get(contacto, [])
	dadas.append(i)
	chats[contacto] = dadas
	SaveData.movil["chats"] = chats
	SaveData.cambia_movil()
	_llega = 0.0

func _pon(id: String) -> void:
	if Settings.radio == id: return
	Settings.radio = id
	Settings.save_settings()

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
	# cabecera: volver a la izquierda y el nombre de la aplicación
	var titulo := "MÚSICA" if app == "musica" else ("MENSAJES" if app == "mensajes" else String(CHATS[contacto].nombre))
	var vuelve := Rect2(r.position, Vector2(104.0, CAB) * k)
	var cy := r.position.y + CAB * 0.5 * k
	ci.draw_polyline(PackedVector2Array([Vector2(r.position.x + 30.0 * k, cy - 10.0 * k), Vector2(r.position.x + 19.0 * k, cy), Vector2(r.position.x + 30.0 * k, cy + 10.0 * k)]), Color(CLARO, al), 3.0 * k, true)
	_texto(ci, font, Vector2(r.position.x + 38.0 * k, cy + 6.0 * k), "CHATS" if app == "chat" else "INICIO", int(16.0 * k), Color(CLARO, 0.9 * al), tinta)
	if app == "chat":
		_zonas.append([vuelve, func(): abre("mensajes")])
	else:
		_zonas.append([vuelve, func(): inicio()])
	var ft := int(24.0 * k)
	var wt := font.get_string_size(titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, ft).x
	_texto(ci, font, Vector2(r.get_center().x - wt * 0.5 + 22.0 * k, cy + 9.0 * k), titulo, ft, Color(1, 1, 1, al), tinta)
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
	var filas: Array = [["", "MÚSICA DEL JUEGO", "la que toque en cada momento"]]
	for s in Musica.CANCIONES:
		filas.append([String(s[0]), String(s[1]), String(s[2])])
	filas.append(["-", "SIN MÚSICA", ""])
	var alto := 56.0 * k
	var hueco := 6.0 * k
	var caben := maxi(2, int((c.size.y + hueco) / (alto + hueco)))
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
		var b := Rect2(c.position.x, y, c.size.x, alto)
		var on := Settings.radio == String(f[0])
		_placa(ci, b, 8.0 * k, Color(0.10, 0.55, 0.95, 0.52 * al) if on else Color(0.04, 0.15, 0.32, 0.46 * al), Color(CLARO if on else AZUL, (1.0 if on else 0.55) * al), (2.0 if on else 1.4) * k)
		var ic := Vector2(b.position.x + 28.0 * k, b.get_center().y)
		if on and String(f[0]) != "-":
			icono(ci, "onda", ic, 14.0 * k, Color(1, 1, 1, al), t)
		elif String(f[0]) == "-":
			ci.draw_line(ic + Vector2(-9, -9) * k, ic + Vector2(9, 9) * k, Color(1, 1, 1, 0.9 * al), 2.6 * k, true)
			ci.draw_line(ic + Vector2(9, -9) * k, ic + Vector2(-9, 9) * k, Color(1, 1, 1, 0.9 * al), 2.6 * k, true)
		else:
			icono(ci, "nota", ic, 13.0 * k, Color(1, 1, 1, 0.9 * al))
		var sub := String(f[2])
		_texto(ci, font, Vector2(b.position.x + 56.0 * k, b.get_center().y + (0.0 if sub != "" else 7.0) * k), String(f[1]), int(20.0 * k), Color(1, 1, 1, al), tinta)
		if sub != "":
			_texto(ci, font, Vector2(b.position.x + 56.0 * k, b.get_center().y + 18.0 * k), sub, int(15.0 * k), Color(CLARO, 0.8 * al), tinta)
		var id := String(f[0])
		_zonas.append([b.grow(hueco * 0.5), func(): _pon(id)])
		y += alto + hueco
	if paginas > 1:
		var b2 := Rect2(c.position.x, c.end.y - alto, c.size.x, alto)
		_placa(ci, b2, 8.0 * k, Color(0.04, 0.15, 0.32, 0.30 * al), Color(AZUL, 0.45 * al), 1.2 * k)
		var s := "MÁS  %d/%d" % [pagina + 1, paginas]
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18.0 * k)).x
		_texto(ci, font, Vector2(b2.get_center().x - w * 0.5, b2.get_center().y + 6.0 * k), s, int(18.0 * k), Color(CLARO, al), tinta)
		_zonas.append([b2, func(): pagina = (pagina + 1) % paginas])

func _lista(ci: CanvasItem, c: Rect2, k: float, al: float, font: Font, tinta: Color) -> void:
	var alto := 62.0 * k
	var hueco := 6.0 * k
	var y := c.position.y
	for id: String in ORDEN:
		if y + alto > c.end.y + 1.0: break
		var d: Dictionary = CHATS[id]
		var h := hilo(id)
		var b := Rect2(c.position.x, y, c.size.x, alto)
		var nuevos := sin_leer(id)
		_placa(ci, b, 8.0 * k, Color(0.04, 0.15, 0.32, 0.46 * al), Color(AZUL, 0.55 * al), 1.4 * k)
		var cc := Vector2(b.position.x + 32.0 * k, b.get_center().y)
		ci.draw_circle(cc, 21.0 * k, Color(d.color, 0.95 * al))
		var ini := String(d.nombre).substr(0, 1)
		var wi := font.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, int(24.0 * k)).x
		ci.draw_string(font, cc + Vector2(-wi * 0.5, 9.0 * k), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, int(24.0 * k), Color(0.02, 0.08, 0.20, al))
		_texto(ci, font, Vector2(b.position.x + 64.0 * k, b.get_center().y - 3.0 * k), String(d.nombre), int(20.0 * k), Color(1, 1, 1, al), tinta)
		var ult: Array = (h.burbujas as Array).back()
		var corto := ("Tú: " if ult[0] else "") + String(ult[1])
		var fsn := int(15.0 * k)
		var tope := b.size.x - (64.0 + (44.0 if nuevos > 0 else 12.0)) * k
		while corto.length() > 4 and font.get_string_size(corto + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsn).x > tope:
			corto = corto.substr(0, corto.length() - 1)
		if corto != ("Tú: " if ult[0] else "") + String(ult[1]): corto += "…"
		_texto(ci, font, Vector2(b.position.x + 64.0 * k, b.get_center().y + 17.0 * k), corto, fsn, Color(CLARO, (1.0 if nuevos > 0 else 0.75) * al), tinta)
		if nuevos > 0:
			var pc := Vector2(b.end.x - 24.0 * k, b.get_center().y)
			ci.draw_circle(pc, 12.0 * k, Color(1.0, 0.35, 0.35, al))
			var sn := str(mini(nuevos, 9))
			var wn := font.get_string_size(sn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(16.0 * k)).x
			ci.draw_string(font, pc + Vector2(-wn * 0.5, 6.0 * k), sn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(16.0 * k), Color(1, 1, 1, al))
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
	# respuestas, abajo
	var resp: Array = h.resp if faltan == 0 else []
	var ar := 42.0 * k
	var hueco := 5.0 * k
	var y := c.end.y
	var fr := int(18.0 * k)
	for i in range(resp.size() - 1, -1, -1):
		y -= ar
		var rb := Rect2(c.position.x + c.size.x * 0.10, y, c.size.x * 0.90, ar)
		_placa(ci, rb, 8.0 * k, Color(0.10, 0.55, 0.95, 0.42 * al), Color(CLARO, 0.9 * al), 1.6 * k)
		var s := String(resp[i][0])
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fr).x
		_texto(ci, font, Vector2(rb.get_center().x - w * 0.5, rb.get_center().y + 6.0 * k), s, fr, Color(1, 1, 1, al), tinta)
		var e := i
		_zonas.append([rb.grow(hueco * 0.5), func(): _responde(e)])
		y -= hueco
	var suelo := y - 2.0 * k
	# "escribiendo…"
	if faltan > 0:
		var pr := Rect2(c.position.x, suelo - 26.0 * k, 58.0 * k, 26.0 * k)
		_placa(ci, pr, 8.0 * k, Color(0.03, 0.12, 0.26, 0.80 * al), Color(AZUL, 0.5 * al), 1.2 * k)
		for i in 3:
			ci.draw_circle(pr.position + Vector2((17.0 + 12.0 * float(i)) * k, 13.0 * k - 3.0 * k * maxf(0.0, sin(t * 6.0 - float(i) * 0.9))), 3.2 * k, Color(CLARO, 0.9 * al))
		suelo = pr.position.y - 6.0 * k
	# burbujas, de la última hacia arriba, hasta donde quepan
	var fs := int(18.0 * k)
	var ancho := c.size.x * 0.82
	var mar := 9.0 * k
	for i in range(visibles - 1, -1, -1):
		var mio: bool = b[i][0]
		var txt := String(b[i][1])
		var tam := font.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, ancho - mar * 2.0, fs)
		var bh := tam.y + mar * 1.4
		if suelo - bh < c.position.y: break
		var bw := minf(ancho, tam.x + mar * 2.0)
		var br := Rect2(c.end.x - bw if mio else c.position.x, suelo - bh, bw, bh)
		_placa(ci, br, 8.0 * k, Color(0.10, 0.50, 0.90, 0.62 * al) if mio else Color(0.03, 0.12, 0.26, 0.82 * al), Color(CLARO if mio else AZUL, (0.8 if mio else 0.5) * al), 1.2 * k)
		ci.draw_multiline_string(font, br.position + Vector2(mar, mar * 0.7 + font.get_ascent(fs)), txt, HORIZONTAL_ALIGNMENT_LEFT, ancho - mar * 2.0, fs, -1, Color(1, 1, 1, al))
		suelo = br.position.y - 6.0 * k
