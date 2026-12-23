extends Node
## Modo ONLINE del CUP SYSTEM (autoload "Online"), sobre Supabase:
##   · API (función Edge "cups"): registro del dispositivo, emparejamiento por copas, resultados
##     validados en el servidor (las copas del perfil online las decide el servidor)
##   · Realtime (canal de difusión por partida): cada jugador envía 8 veces por segundo su pose
##     completa (todas las articulaciones) y su marcador; el rival se ve moverse de verdad
## Sin conexión, el juego sigue funcionando en local contra rivales del juego.

signal status_changed

const URL := "https://eqvloqyuqmnvjdqsbeoq.supabase.co"
const KEY := "sb_publishable_uFywy8Snr6jD9Y1ZSY2Mjw_zGnakxRb"   # clave pública (solo da acceso a la función)
var CRED_PATH := SafeFile.path("online.cfg")

var enabled := true                    # las pruebas automáticas lo apagan
var connected := false
var busy := false
var profile := {}
var device_id := ""
var secret := ""
var server_offset_ms := 0.0            # hora del servidor − hora local
var last_error := ""
var _test_proxy := ""                  # solo pruebas automáticas detrás de un proxy

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--offline" in args or DisplayServer.get_name() == "headless":
		enabled = false
	if OS.has_feature("pruebas"):      # versión de pruebas: nunca toca las clasificaciones reales
		enabled = false
	for a in args:
		if a.begins_with("--online-device="):          # pruebas con varios dispositivos
			CRED_PATH = SafeFile.path("online_%s.cfg" % a.substr(16))
			enabled = true
			_test_proxy = OS.get_environment("HTTPS_PROXY")
	_load_creds()
	# Conecta un poco después de arrancar (sin frenar la carga del juego)
	get_tree().create_timer(1.5).timeout.connect(func():
		if enabled:
			connect_now())

func _load_creds() -> void:
	var cfg: ConfigFile = SafeFile.load_cfg(CRED_PATH).cfg
	if not cfg.get_sections().is_empty():
		device_id = String(cfg.get_value("online", "device", ""))
		secret = String(cfg.get_value("online", "secret", ""))
	if device_id.length() < 16 or secret.length() < 24:
		var c := Crypto.new()
		device_id = "pf-" + c.generate_random_bytes(12).hex_encode()
		secret = c.generate_random_bytes(24).hex_encode()
		cfg.set_value("online", "device", device_id)
		cfg.set_value("online", "secret", secret)
		SafeFile.save_cfg(CRED_PATH, cfg)

func server_now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + server_offset_ms

## Llamada a la función del servidor. Devuelve el JSON de respuesta (o {"error": ...}).
func api(action: String, data := {}, fn := "cups") -> Dictionary:
	var body := data.duplicate()
	body["action"] = action
	body["device_id"] = device_id
	body["secret"] = secret
	var http := HTTPRequest.new()
	http.timeout = 15.0
	if _test_proxy != "":
		var hp := _test_proxy.trim_prefix("http://").split(":")
		http.set_https_proxy(hp[0], int(hp[1]))
		var ca := X509Certificate.new()
		if ca.load("/root/.ccr/ca-bundle.crt") == OK:
			http.set_tls_options(TLSOptions.client(ca))
	add_child(http)
	var err := http.request(URL + "/functions/v1/" + fn, ["Content-Type: application/json", "apikey: " + KEY],
		HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {"error": "sin red (%d)" % err}
	var t0 := Time.get_unix_time_from_system() * 1000.0
	var res: Array = await http.request_completed
	http.queue_free()
	var t1 := Time.get_unix_time_from_system() * 1000.0
	var code: int = res[1]
	var parsed = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"error": "respuesta no válida (%d)" % code}
	var d: Dictionary = parsed
	if d.has("now"):
		server_offset_ms = float(d.now) - (t0 + t1) * 0.5
	if code >= 400 and not d.has("error"):
		d["error"] = "error %d" % code
	return d

func connect_now() -> void:
	if busy or not enabled:
		return
	busy = true
	var d := await api("register", {"name": Cups.player_name})
	busy = false
	if d.has("profile"):
		connected = true
		profile = d.profile
		last_error = ""
		Cups.adopt_server_profile(profile)
	else:
		connected = false
		last_error = String(d.get("error", ""))
	status_changed.emit()

func rename(new_name: String, title: String) -> void:
	if not connected:
		return
	var d := await api("rename", {"name": new_name, "title": title})
	if d.has("profile"):
		profile = d.profile
		Cups.adopt_server_profile(profile)

# ------------------------------------------------------------------ emparejamiento

## Una vuelta de búsqueda: {"status": "waiting"|"matched", "match": {...}} o {"error"}
func queue(mode: String, tier: int) -> Dictionary:
	return await api("queue", {"mode": mode, "tier": tier})

## Sale de la cola. Si justo te han emparejado, devuelve esa partida ({"status": "matched"})
func cancel_queue() -> Dictionary:
	return await api("cancel")

## Partida contra un rival del juego registrada en el servidor (copas del perfil online)
func bot_match(mode: String, tier: int, opp_cups: int) -> Dictionary:
	return await api("bot_match", {"mode": mode, "tier": tier, "opp_cups": opp_cups})

## Informa del resultado. Repite hasta que el servidor lo resuelve (el rival también informa).
func report(match_id: String, rep: Dictionary) -> Dictionary:
	var d := await api("report", {"match_id": match_id, "report": rep})
	var tries := 0
	while String(d.get("status", "")) in ["waiting", "resolving"] and tries < 20:
		await get_tree().create_timer(1.5).timeout
		tries += 1
		d = await api("report", {"match_id": match_id, "final": tries >= 18})
	if d.has("profile"):
		profile = d.profile
	return d


# ------------------------------------------------------------------ canal en tiempo real

## Canal de difusión de Supabase Realtime (protocolo Phoenix sobre WebSocket)
class Channel:
	extends Node
	signal message(event: String, payload: Dictionary)
	signal joined
	var ws := WebSocketPeer.new()
	var topic := ""
	var ref := 0
	var is_joined := false
	var hb_t := 0.0
	var last_rx := 0.0
	var _open := false

	func open(name_: String) -> void:
		topic = "realtime:" + name_
		var url := "wss://" + Online.URL.trim_prefix("https://") + "/realtime/v1/websocket?apikey=" + Online.KEY + "&vsn=1.0.0"
		ws.inbound_buffer_size = 1 << 18
		ws.outbound_buffer_size = 1 << 18
		ws.connect_to_url(url)
		_open = true

	func close() -> void:
		if _open:
			ws.close()
		_open = false
		is_joined = false

	func _send(event: String, payload: Dictionary, t := "") -> void:
		ref += 1
		ws.send_text(JSON.stringify({"topic": t if t != "" else topic, "event": event, "payload": payload, "ref": str(ref)}))

	func broadcast(event: String, payload: Dictionary) -> void:
		if is_joined and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_send("broadcast", {"type": "broadcast", "event": event, "payload": payload})

	func _process(dt: float) -> void:
		if not _open:
			return
		ws.poll()
		var st := ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			if ref == 0:
				_send("phx_join", {"config": {"broadcast": {"self": false, "ack": false}, "presence": {"key": ""}, "private": false}})
			hb_t += dt
			if hb_t > 25.0:
				hb_t = 0.0
				_send("heartbeat", {}, "phoenix")
			while ws.get_available_packet_count() > 0:
				var parsed = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if typeof(parsed) != TYPE_DICTIONARY:
					continue
				var m: Dictionary = parsed
				var ev := String(m.get("event", ""))
				if ev == "phx_reply" and String(m.get("topic", "")) == topic and not is_joined:
					is_joined = true
					joined.emit()
				elif ev == "broadcast":
					var p: Dictionary = m.get("payload", {})
					last_rx = Time.get_ticks_msec() / 1000.0
					message.emit(String(p.get("event", "")), p.get("payload", {}))
		elif st == WebSocketPeer.STATE_CLOSED:
			is_joined = false

func open_channel(match_id: String) -> Channel:
	var ch := Channel.new()
	ch.name = "MatchChannel"
	add_child(ch)
	ch.open("match-" + match_id)
	return ch


# ------------------------------------------------------------------ pose (para ver al rival)

## Pose completa del atleta comprimida: posición y giro del cuerpo + cada articulación
## (cuaternión, 3 decimales). ~1 KB por envío.
static func pack_pose(player: PlayerController, rig: BodyRig) -> Array:
	var out: Array = []
	_push_xf(out, player.global_transform, true)
	_push_xf(out, rig.transform, true)
	_push_xf(out, rig.pivot.transform, true)
	_push_xf(out, rig.body.transform, true)
	for n in rig.joints.keys():
		var tr: Transform3D = (rig.joints[n] as Node3D).transform
		_push_xf(out, tr, false)
	out.append(snappedf(rig.grab_w, 0.01))
	return out

static func _push_xf(out: Array, xf: Transform3D, with_origin: bool) -> void:
	var q := xf.basis.get_rotation_quaternion()
	out.append_array([snappedf(q.x, 0.001), snappedf(q.y, 0.001), snappedf(q.z, 0.001), snappedf(q.w, 0.001)])
	if with_origin:
		out.append_array([snappedf(xf.origin.x, 0.001), snappedf(xf.origin.y, 0.001), snappedf(xf.origin.z, 0.001)])

## Convierte la pose recibida en transformaciones (mismo orden que pack_pose)
static func unpack_pose(a: Array, rig: BodyRig) -> Dictionary:
	var i := [0]
	var rd := func(with_origin: bool, keep: Transform3D) -> Transform3D:
		var k: int = i[0]
		var q := Quaternion(float(a[k]), float(a[k + 1]), float(a[k + 2]), float(a[k + 3])).normalized()
		var o := keep.origin
		k += 4
		if with_origin:
			o = Vector3(float(a[k]), float(a[k + 1]), float(a[k + 2]))
			k += 3
		i[0] = k
		return Transform3D(Basis(q), o)
	var need := 4 * 7 + rig.joints.size() * 4 + 1
	if a.size() < need:
		return {}
	var f := {"p": rd.call(true, Transform3D()), "r": rd.call(true, Transform3D()), "pv": rd.call(true, Transform3D()),
		"b": rd.call(true, Transform3D()), "j": []}
	for n in rig.joints.keys():
		f.j.append(rd.call(false, (rig.joints[n] as Node3D).transform))
	f["g"] = float(a[i[0]])
	return f
