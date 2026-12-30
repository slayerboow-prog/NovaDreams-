class_name Turistas
extends Node3D
## TURISTAS CON CÁMARA en los sitios turísticos. Si haces un mortal cerca, te sacan fotos; si sigues, te dan dinero;
## y si encadenas un súper combo, mucho más, y lo celebran. Solo hay un grupo con cuerpo a la vez (el del sitio en el
## que estás): son pocos y no pesan.
const CERCA := 16.0                     # m a los que un truco les llama la atención
const APARECEN := 44.0
const SE_VAN := 62.0
const SEGUIDOS := 7.0                   # s entre un truco y el siguiente para que cuente como seguir
const PROPINA := 5
const SUPER := 30
var ev: EventosCiudad
var sitios: Array = []                  # [{nombre, p}]
var grupo: Array[Gente] = []
var en := -1                            # en qué sitio está el grupo
var racha := 0
var fotos := 0
var ganado := 0
var _racha_t := 0.0
var _super_dado := false
var _destello: OmniLight3D
var _destello_t := 0.0
var _clic: AudioStreamPlayer3D
var _mira_t := 0.0

func monta(e: EventosCiudad) -> void:
	ev = e
	# los sitios con nombre del barrio, sin repetir los que caen en el mismo punto
	for st: Dictionary in ev.distrito.man.get("sitios", []):
		var p := Vector3(float(st.x), float(st.get("y", 0.0)), float(st.z))
		var hay := false
		for q: Dictionary in sitios:
			if (q.p as Vector3).distance_to(p) < 30.0:
				hay = true
		if not hay:
			sitios.append({"nombre": String(st.nombre), "p": p})
	_destello = OmniLight3D.new()
	_destello.light_color = Color(1, 1, 1)
	_destello.omni_range = 14.0
	_destello.light_energy = 0.0
	_destello.shadow_enabled = false
	add_child(_destello)
	_clic = AudioStreamPlayer3D.new()
	_clic.stream = _obturador()
	_clic.unit_size = 9.0
	_clic.volume_db = -4.0
	add_child(_clic)
	ev.jugador.landed.connect(_ha_caido)
	ev.game.combo.combo_banked.connect(_combo)

func _exit_tree() -> void:
	if ev != null and is_instance_valid(ev.jugador) and ev.jugador.landed.is_connected(_ha_caido):
		ev.jugador.landed.disconnect(_ha_caido)
	if ev != null and is_instance_valid(ev.game) and ev.game.combo.combo_banked.is_connected(_combo):
		ev.game.combo.combo_banked.disconnect(_combo)

## El clic de una cámara: dos chasquidos secos
func _obturador() -> AudioStreamWAV:
	var hz := 16000
	var n := int(0.09 * hz)
	var b := PackedByteArray()
	b.resize(n * 2)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in n:
		var t := float(i) / hz
		var e := exp(-t * 160.0) + exp(-maxf(t - 0.045, 0.0) * 210.0) * (1.0 if t > 0.045 else 0.0)
		b.encode_s16(i * 2, int(clampf(r.randf_range(-1.0, 1.0) * e * 0.8, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = hz
	w.data = b
	return w

func _quita() -> void:
	for g: Gente in grupo:
		if is_instance_valid(g):
			g.queue_free()
	grupo.clear()
	en = -1

func _pon(i: int) -> void:
	var c: Vector3 = sitios[i].p
	# un hueco de plaza cerca del sitio: se tantea el suelo alrededor, sin nada encima
	var esp := ev.jugador.get_world_3d().direct_space_state
	var j: Vector3 = ev.jugador.global_position
	var mejor: Variant = null
	for k in 16:
		var a := TAU * float(k) / 16.0
		var radio := 6.0 + 5.0 * float(k % 3)
		var q := Vector3(j.x + (c.x - j.x) * 0.6 + cos(a) * radio, j.y + 30.0, j.z + (c.z - j.z) * 0.6 + sin(a) * radio)
		var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + Vector3.DOWN * 60.0, 1))
		if r.is_empty() or absf((r.position as Vector3).y - j.y) > 2.5:
			continue
		if mejor == null or (r.position as Vector3).distance_to(j) > 9.0:
			mejor = r.position
			if (r.position as Vector3).distance_to(j) > 9.0:
				break
	if mejor == null:
		return
	en = i
	var m: Vector3 = mejor
	for k in 3:
		var a := TAU * float(k) / 3.0 + ev.azar.randf()
		var g := Gente.crea(self, m + Vector3(cos(a), 0.0, sin(a)) * 1.3, ev.azar, "camara")
		if g != null:
			grupo.append(g)

func centro() -> Vector3:
	var c := Vector3.ZERO
	for g: Gente in grupo:
		c += g.global_position
	return c / maxf(float(grupo.size()), 1.0)

func _process(dt: float) -> void:
	if ev == null or not is_instance_valid(ev.jugador):
		return
	var j: Vector3 = ev.jugador.global_position
	# ¿en qué sitio turístico está?
	_mira_t -= dt
	if _mira_t <= 0.0:
		_mira_t = 0.7
		if en >= 0 and (grupo.is_empty() or centro().distance_to(j) > SE_VAN):
			_quita()
		if en < 0:
			for i in sitios.size():
				if Vector2((sitios[i].p as Vector3).x - j.x, (sitios[i].p as Vector3).z - j.z).length() < APARECEN:
					_pon(i)
					break
	for g: Gente in grupo:
		g.mira_a(j if g.global_position.distance_to(j) < CERCA * 1.4 else null)
		g.vive(dt)
	_racha_t -= dt
	if _racha_t <= 0.0 and racha > 0:
		racha = 0
		_super_dado = false
	_destello_t -= dt
	_destello.light_energy = maxf(_destello_t / 0.12, 0.0) * 6.0

func _cerca() -> bool:
	return not grupo.is_empty() and centro().distance_to(ev.jugador.global_position) < CERCA

func _fotos() -> void:
	fotos += 1
	for g: Gente in grupo:
		g.gesto("foto", 1.5)
	var quien: Gente = grupo[ev.azar.randi() % grupo.size()]
	_destello.global_position = quien.global_position + Vector3.UP * 1.6
	_destello_t = 0.12
	_clic.global_position = quien.global_position + Vector3.UP * 1.5
	_clic.pitch_scale = ev.azar.randf_range(0.92, 1.1)
	_clic.play()

## Ha caído de un salto: si venía de un truco y están cerca, foto; si ya van varios, propina
func _ha_caido(res: Dictionary) -> void:
	if not _cerca():
		return
	var truco: Dictionary = res.get("trick", {})
	if truco.is_empty():
		return
	if String(res.get("quality", "")) == "crash":
		racha = 0
		_super_dado = false
		for g: Gente in grupo:
			g.gesto("manos", 1.2)
		return
	racha += 1
	_racha_t = SEGUIDOS
	_fotos()
	if racha == 1:
		ev.avisa("¡TE HACEN FOTOS!", "Sigue: si les gusta, hay propina", Color(0.8, 0.95, 1.0))
	elif racha >= 5 and not _super_dado:
		_super(racha)
	else:
		_paga(PROPINA + (3 if racha > 5 else 0), "PROPINA")

func _combo(puntos: int, resumen: Dictionary) -> void:
	if _cerca() and not _super_dado and (int(resumen.get("moves", 0)) >= 5 or puntos >= 2500):
		_super(int(resumen.get("moves", 5)))

func _super(n: int) -> void:
	_super_dado = true
	_fotos()
	for g: Gente in grupo:
		g.gesto("arriba", 2.6)
	_paga(SUPER, "¡SÚPER COMBO! · %d SEGUIDOS" % n)

func _paga(monedas: int, por: String) -> void:
	ganado += monedas
	SaveData.add_coins(monedas)
	ev.avisa(por, "+%d MONEDAS" % monedas, Color(1.0, 0.85, 0.3))
