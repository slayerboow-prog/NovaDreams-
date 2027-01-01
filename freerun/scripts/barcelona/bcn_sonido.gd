class_name BcnSonido
extends Node3D
## LO QUE SE OYE EN BARCELONA. Capas en bucle que suben y bajan según dónde está el atleta: en la calle, el murmullo de la gente, los pájaros y el
## tráfico de fondo; en las azoteas, el viento, con rachas; cayendo o corriendo, el aire en los oídos; bajo tierra, agua y goteo.
## Y sus pasos, distintos en adoquín, teja, metal, madera, arena, agua y túnel. Grabaciones CC0 (assets/barcelona/son/CREDITS.md).
## Sin efectos de audio: en la web no los hay, así que el eco del túnel ya viene grabado en su propio paso.

const DIR := "res://assets/barcelona/son/"
const CAPAS := ["viento_calle", "viento_alto", "aire_oidos", "trafico", "pajaros", "gente", "agua", "goteo", "interior", "trafico_denso", "ciudad_lejos", "clima", "hojas", "cigarras", "vencejos", "olas"]
const MUDO := -46.0
const PASOS := {"piedra": 6, "arena": 4, "teja": 4, "metal": 4, "madera": 4, "tunel": 4, "agua": 4}
static var racha := 0.5                 # fuerza del viento ahora mismo, 0-1: la usan también las hojas

var run: BcnRun
var p: PlayerController
var capa := {}                           # nombre -> AudioStreamPlayer
var meta := {}                           # nombre -> decibelios a los que va
var sitio := "calle"                     # calle, azotea, interior, subsuelo
var altura := 0.0                        # metros sobre la calle
var suelo := "piedra"
var pasos := 0
var _son := {}
var _uno: Array[AudioStreamPlayer] = []
var _tres: Array[AudioStreamPlayer3D] = []
var _n := 0
var _n3 := 0
var _mira := 0.0
var _gav := 9.0
var _rng := RandomNumberGenerator.new()
var _antes := {}
var _ultimo := {}
var _t := 0.0
var _mov := -1                           # último movimiento de escalada que ya ha sonado
var _roce := 0.0
var _coche := 0.0
var _plato := 4.0
var _obra := 5.0
var _loro := 12.0
var coches_n := 0                        # coches en marcha a menos de 45 m
var arboles_n := 0                       # árboles a menos de 16 m
var oidos := {}                          # cuántas veces ha sonado cada cosa (lo miran las pruebas)

func monta(r: BcnRun) -> void:
	run = r
	p = r.player
	_rng.seed = 5
	for c: String in CAPAS:
		var a := AudioStreamPlayer.new()
		var s := _trae(c)
		if s is AudioStreamOggVorbis:
			s = s.duplicate()
			s.loop = true
		a.stream = s
		a.volume_db = MUDO
		add_child(a)
		capa[c] = a
		meta[c] = MUDO
	for i in 6:
		var a := AudioStreamPlayer.new()
		add_child(a)
		_uno.append(a)
	for i in 8:
		var a := AudioStreamPlayer3D.new()
		a.max_distance = 60.0
		add_child(a)
		_tres.append(a)
	p.landed.connect(_cae)
	p.state_changed.connect(_estado)
	p.trick_started.connect(func(_s): _toca("ropa", -9.0, _rng.randf_range(0.9, 1.15)))
	p.move_performed.connect(func(_m, _q, _i): _toca("ropa", -15.0, _rng.randf_range(0.85, 1.2)))
	run.game.rig.footstep.connect(_paso)
	# los pasos y caídas sintéticos del resto del juego se callan aquí (y vuelven al salir)
	var fb = run.game.get_node_or_null("Feedback")
	if fb and "sounds" in fb:
		var nada := AudioStreamWAV.new()
		nada.format = AudioStreamWAV.FORMAT_16_BITS
		nada.mix_rate = 8000
		var ce := PackedByteArray()
		ce.resize(160)
		nada.data = ce
		for k: String in ["step", "land"]:
			if fb.sounds.has(k):
				_antes[k] = fb.sounds[k]
				fb.sounds[k] = nada

func _exit_tree() -> void:
	var g = run.game if is_instance_valid(run) else null
	if g and is_instance_valid(g):
		var fb = g.get_node_or_null("Feedback")
		if fb and "sounds" in fb:
			for k: String in _antes:
				fb.sounds[k] = _antes[k]
	_antes.clear()

func _trae(n: String) -> AudioStream:
	if not _son.has(n):
		var f := DIR + n + ".ogg"
		_son[n] = load(f) if ResourceLoader.exists(f) else null
	return _son[n]

func _toca(n: String, db: float, tono := 1.0) -> void:
	var s := _trae(n)
	if s == null:
		return
	oidos[n] = int(oidos.get(n, 0)) + 1
	var a := _uno[_n]
	_n = (_n + 1) % _uno.size()
	a.stream = s
	a.volume_db = db
	a.pitch_scale = tono
	a.play()

func toca_en(n: String, q: Vector3, db: float, tono := 1.0, cerca := 6.0) -> void:
	var s := _trae(n)
	if s == null:
		return
	oidos[n] = int(oidos.get(n, 0)) + 1
	var a := _tres[_n3]
	_n3 = (_n3 + 1) % _tres.size()
	a.stream = s
	a.unit_size = cerca
	a.volume_db = db
	a.pitch_scale = tono
	a.global_position = q
	a.play()

func claxon(q: Vector3) -> void:
	var a := _tres[_n3]
	_n3 = (_n3 + 1) % _tres.size()
	a.stream = _trae("bocina%d" % (_rng.randi() % 2))
	a.unit_size = 9.0
	a.volume_db = -5.0
	a.pitch_scale = _rng.randf_range(0.9, 1.1)
	a.global_position = q
	a.play()

# ---------------------------------------------------------------- pasos
func _variante(s: String) -> String:
	var n: int = PASOS[s]
	var i := _rng.randi() % n
	if i == int(_ultimo.get(s, -1)):          # nunca dos iguales seguidos
		i = (i + 1) % n
	_ultimo[s] = i
	return "paso_%s%d" % [s, i]

func _paso(f: float) -> void:
	pasos += 1
	suelo = _superficie()
	_toca(_variante(suelo), lerpf(-17.0, -5.0, clampf(f, 0.0, 1.0)), _rng.randf_range(0.94, 1.07))

func _cae(r: Dictionary) -> void:
	var g := clampf(float(r.get("impact", 0.0)) / 16.0, 0.1, 1.2)
	suelo = _superficie()
	_toca(_variante(suelo), lerpf(-12.0, -2.0, g), 0.9)
	if g > 0.25:
		_toca("cae%d" % (_rng.randi() % 2), lerpf(-16.0, -1.0, g), _rng.randf_range(0.92, 1.06))
	if g > 0.62:                              # desde muy alto: el cuerpo entero
		_toca("caida_fuerte%d" % (_rng.randi() % 2), lerpf(-9.0, -1.0, g), _rng.randf_range(0.94, 1.04))

# ---------------------------------------------------------------- las manos y el cuerpo contra las cosas
## En qué se agarra: tubo, barra o abrazadera (metal) o piedra
func _agarra_en() -> String:
	var a: Dictionary = p.hang.get("esc", p.escalada.agarre if p.state == PlayerController.State.CLIMB_UP else {})
	var hondo := float(a.get("hondo", 9.0))
	return "metal" if (float(a.get("fino", 0.0)) > 0.0 and float(a.get("fino", 0.0)) < 0.13) or (hondo > 0.17 and hondo < 0.193) else "piedra"

func _mano(fuerza := 1.0) -> void:
	var m := _agarra_en()
	var n := "mano_%s%d" % [m, _rng.randi() % 4] if m == "metal" or _rng.randf() < 0.6 else "agarre_cornisa%d" % (_rng.randi() % 3)
	_toca(n, lerpf(-19.0, -9.0, fuerza), _rng.randf_range(0.92, 1.1))

func _estado(_antes_: int, b: int) -> void:
	match b:
		PlayerController.State.HANG, PlayerController.State.WALLCLIMB, PlayerController.State.VAULT:
			_mano(1.0)
		PlayerController.State.WALLRUN:
			_mano(0.4)
		PlayerController.State.SLIDE:
			_toca("roce%d" % (_rng.randi() % 2), -9.0, _rng.randf_range(0.85, 1.0))
			_roce = 0.7

func _cuerpo(dt: float) -> void:
	if p.state == PlayerController.State.CLIMB_UP and p.escalada.ultima != _mov:      # cada mano que alcanza un agarre nuevo
		_mov = p.escalada.ultima
		_mano(0.7)
	if p.state == PlayerController.State.SLIDE:
		_roce -= dt
		if _roce <= 0.0:
			_roce = _rng.randf_range(0.5, 0.8)
			_toca("roce%d" % (_rng.randi() % 2), -13.0, _rng.randf_range(0.8, 0.95))

# ---------------------------------------------------------------- lo que pasa alrededor
## El tren que entra en la estación: se oye llegar, frenar y parar, una vez por pasada
func _trenes() -> void:
	if run.metro == null: return
	for t: Dictionary in run.metro.trenes:
		if String(t.fase) != "viene" or float(t.vel) < 2.0 or (t.coches as Array).is_empty():
			if String(t.fase) == "sale" and t.has("son") and not t.has("va") and float(t.vel) > 0.4 and (t.coches[0] as Node3D).global_position.distance_to(p.global_position) < 90.0:
				t.va = true                            # arranca y se va
				toca_en("metro1", p.global_position + Vector3(0, 1, 3), -3.0, 1.0, 10.0)
			if String(t.fase) == "cola":
				t.erase("son")
				t.erase("va")
			continue
		var b: Node3D = t.coches[0]
		if not t.has("son") and b.visible and b.global_position.distance_to(p.global_position) < 55.0:
			t.son = true
			toca_en("metro0", b.global_position.lerp(p.global_position, 0.5), 0.0, 1.0, 12.0)

func _alrededor(dt: float) -> void:
	if sitio == "subsuelo":
		coches_n = 0
		arboles_n = 0
		return
	var o := p.global_position
	_coche -= dt
	if _coche <= 0.0 and run.trafico:             # el coche que llega se oye venir, pasar e irse, donde está
		_coche = 0.25
		coches_n = 0
		for a in run.trafico.V:
			var d := (a.x as Vector3).distance_to(o)
			if d > 45.0 or float(a.v) < 2.0: continue
			coches_n += 1
			if d < 21.0 and _t - float(a.get("son", -99.0)) > 9.0:
				a.son = _t
				toca_en("autobus1" if a.n == "autobus" else "coche%d" % (_rng.randi() % 3), a.x, -7.0, _rng.randf_range(0.93, 1.08), 7.0)
	_obra -= dt
	if _obra <= 0.0:                            # martillazos y metal de la obra que haya cerca
		_obra = _rng.randf_range(2.5, 9.0)
		for z: Array in run.distrito.man.get("obras", []):
			var q := Vector3(z[0], float(z[1]) + 6.0, z[2])
			if q.distance_to(o) < 70.0:
				toca_en("obra%d" % (_rng.randi() % 4), q, -8.0, _rng.randf_range(0.94, 1.06), 10.0)
				break
	_loro -= dt
	if _loro <= 0.0:                            # las cotorras argentinas, donde hay árboles
		_loro = _rng.randf_range(14.0, 40.0)
		if arboles_n >= 4 and not BcnDistrito.noche:
			toca_en("cotorra%d" % (_rng.randi() % 3), o + Vector3(_rng.randf_range(-14, 14), 9, _rng.randf_range(-14, 14)), -6.0, _rng.randf_range(0.95, 1.06), 10.0)
	_plato -= dt
	if _plato <= 0.0:
		_plato = _rng.randf_range(2.5, 7.0)
		var k := Vector2i(floori(o.x / 64.0), floori(o.z / 64.0))
		var pz: Dictionary = run.distrito._datos.get(k, {}).get("piezas", {})
		arboles_n = 0
		for n: String in ["platano", "palmera"]:
			var l: PackedFloat32Array = pz[n][0] if pz.has(n) else PackedFloat32Array()
			for i in range(0, l.size(), 8):
				arboles_n += int(Vector2(l[i] - o.x, l[i + 2] - o.z).length() < 16.0)
		if sitio == "calle" and pz.has("mesa"):       # terraza al lado: copas, platos y cubiertos en una de sus mesas
			var l: PackedFloat32Array = pz.mesa[0]
			var c := PackedInt32Array()
			for i in range(0, l.size(), 8):
				if Vector3(l[i], l[i + 1], l[i + 2]).distance_squared_to(o) < 200.0: c.append(i)
			if not c.is_empty():
				var i := c[_rng.randi() % c.size()]
				toca_en("vajilla%d" % (_rng.randi() % 3), Vector3(l[i], l[i + 1] + 0.8, l[i + 2]), -13.0, _rng.randf_range(0.94, 1.08), 4.0)

## Qué está pisando. El choque no lleva material: se deduce del sitio
func _superficie() -> String:
	if not p.rail.is_empty():
		return "metal"
	var q := p.global_position
	if sitio == "subsuelo":
		for z: Array in run.distrito.man.get("pozos", []):
			if Vector2(z[0] - q.x, z[2] - q.z).length() < 40.0:
				return "agua" if q.y < float(z[3]) - 0.45 and q.y > float(z[3]) - 2.0 else "tunel"
		return "tunel"
	if run.arena and p.is_on_floor() and run.arena.suelo != "":
		return "arena"
	if p.is_on_floor() and p.get_floor_normal().y < 0.93:
		return "teja"
	for z: Array in run.distrito.man.get("parques", []):
		if absf(q.x - z[0]) < z[3] and absf(q.z - z[2]) < z[4] and absf(q.y - z[1]) < 3.0:
			return "arena"
	for z: Array in run.distrito.man.get("obras", []):
		if Vector2(q.x - z[0], q.z - z[2]).length() < 9.0 and q.y > float(z[1]) + 1.5:
			return "madera"
	return "madera" if sitio == "interior" else "piedra"

# ---------------------------------------------------------------- dónde está
func _calle(q: Vector3) -> float:
	var g := run.gente
	if g:
		for r: float in [0.0, 3.0, 6.0, 12.0, 20.0]:
			for k in (1 if r == 0.0 else 8):
				var y := g.alto(q + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * r)
				if y != -INF:
					return y
	var m := run.distrito.calle_en(q)      # lejos de cualquier camino (una plaza grande, un parque): lo que dice el mapa de alturas
	return m if m != -INF else float(run.salida[0].y)

func _situa() -> void:
	var q := p.global_position
	altura = q.y - _calle(q)
	if altura < 0.0 and run.distrito.a_cielo(q):      # al pie de un acantilado o en el mar se está al aire libre, por muy arriba que quede la calle
		altura = 0.0
	run.distrito.plantas(q, altura)
	var arriba := p.sensor.ray(q + Vector3.UP * 2.1, q + Vector3.UP * 9.0)
	if altura < -2.6:
		sitio = "subsuelo"
	elif not arriba.is_empty() and p.sensor.ground_below(q, 4.0) != -INF and _tapado(q):
		sitio = "interior"
	else:
		sitio = "azotea" if altura > 5.0 else "calle"

## Un toldo o un balcón encima no es estar dentro: el techo tiene que seguir un par de metros a cada lado (o hasta la pared)
func _tapado(q: Vector3) -> bool:
	var ojo := q + Vector3.UP * 1.9
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var h := p.sensor.ray(ojo, ojo + d * 2.4)
		var l := 2.2 if h.is_empty() else maxf(ojo.distance_to(h.position) - 0.25, 0.0)
		if p.sensor.ray(ojo + d * l, ojo + d * l + Vector3.UP * 7.0).is_empty():
			return false
	var pared := 0      # una terraza cubierta o un soportal dan a la calle: dentro hay pared casi todo alrededor
	for k in 8:
		pared += int(not p.sensor.ray(ojo, ojo + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 8.0) * 12.0).is_empty())
	return pared >= 6

func _process(dt: float) -> void:
	if not is_instance_valid(p):
		return
	dt = minf(dt, 0.1)
	_t += dt
	# rachas: tres ondas lentas que casi nunca coinciden
	racha = clampf(0.45 + 0.28 * sin(_t * 0.23) + 0.22 * sin(_t * 0.61 + 1.7) + 0.15 * sin(_t * 1.37 + 0.4), 0.0, 1.0)
	_mira -= dt
	if _mira <= 0.0:
		_mira = 0.3
		_situa()
		_mezcla()
	var v := p.velocity.length() if p.state != PlayerController.State.HANG else 0.0
	var a := clampf((v - 5.0) / 17.0, 0.0, 1.0)
	meta.aire_oidos = lerpf(MUDO, -5.0, sqrt(a)) if a > 0.0 else MUDO
	(capa.aire_oidos as AudioStreamPlayer).pitch_scale = 0.85 + 0.45 * a
	for c: String in CAPAS:
		var s: AudioStreamPlayer = capa[c]
		var m: float = meta[c]
		s.volume_db = move_toward(s.volume_db, m, dt * (60.0 if c == "aire_oidos" else 18.0))
		if s.volume_db > MUDO + 1.0 and not s.playing:
			s.play(_rng.randf() * 5.0)
		elif s.volume_db <= MUDO + 1.0 and s.playing and m <= MUDO:
			s.stop()
	_gav -= dt
	if _gav <= 0.0:
		_gav = _rng.randf_range(11.0, 34.0)
		if sitio != "subsuelo" and sitio != "interior":
			toca_en("gaviota%d" % (_rng.randi() % 4), p.global_position + Vector3(_rng.randf_range(-30, 30), 22, _rng.randf_range(-30, 30)), -2.0, _rng.randf_range(0.92, 1.1), 22.0)
	_vecinos()
	_cuerpo(dt)
	_alrededor(dt)
	_trenes()

func _mezcla() -> void:
	var alto := clampf(altura / 22.0, 0.0, 1.0)
	var dentro := sitio == "interior"
	var bajo := sitio == "subsuelo"
	var g := run.gente
	var hay := 0.0
	if g and g.cerca_n > 0:
		hay = clampf(g.cerca_n / 14.0, 0.0, 1.0) * clampf(1.3 - g.centro.distance_to(p.global_position) / 45.0, 0.0, 1.0)
	meta.viento_calle = MUDO if bajo else -34.0 if dentro else lerpf(-20.0, -13.0, racha)
	meta.viento_alto = MUDO if bajo or dentro or alto < 0.1 else lerpf(-21.0, -8.0, alto) + lerpf(-5.0, 4.0, racha)
	meta.trafico = MUDO if bajo else -34.0 if dentro else lerpf(-23.0, -17.0, alto)
	meta.pajaros = MUDO if bajo or BcnDistrito.noche else -36.0 if dentro else lerpf(-16.0, -24.0, alto)
	meta.gente = MUDO if bajo or hay < 0.03 else linear_to_db(hay) - (9.0 if not dentro else 20.0) - alto * 12.0
	meta.agua = -13.0 if bajo else MUDO
	meta.goteo = -9.0 if bajo else MUDO
	var noche := BcnDistrito.noche
	meta.trafico_denso = MUDO if bajo or dentro or coches_n < 2 else lerpf(-24.0, -13.0, clampf(coches_n / 7.0, 0.0, 1.0)) - alto * 6.0
	meta.ciudad_lejos = MUDO if bajo or dentro or alto < 0.35 else lerpf(-27.0, -15.0, alto)
	meta.clima = MUDO if bajo or dentro or alto < 0.25 or alto > 1.4 else -27.0
	meta.hojas = MUDO if bajo or dentro or arboles_n < 2 else lerpf(-27.0, -15.0, clampf(arboles_n / 8.0, 0.0, 1.0)) + lerpf(-4.0, 3.0, racha) - alto * 14.0
	meta.cigarras = MUDO if bajo or dentro or noche or arboles_n < 5 or coches_n > 1 else -27.0
	meta.vencejos = MUDO if bajo or dentro or noche else lerpf(-29.0, -20.0, alto)
	meta.olas = MUDO if bajo or dentro or not run.distrito.man.has("mar") else -17.0 - clampf(p.global_position.y - float(run.distrito.man.mar) - 6.0, 0.0, 30.0) * 0.5
	meta.interior = -14.0 if dentro else -20.0 if bajo else MUDO

## Los pasos del peatón que pasa al lado
var _pie := {}
func _vecinos() -> void:
	var g := run.gente
	if g == null or sitio == "subsuelo":
		return
	var o := p.global_position
	for a in g.L:
		if float(a.v) < 0.4 or (a.p as Vector3).distance_squared_to(o) > 49.0:
			continue
		var m := int(float(a.f) * 2.0)
		if int(a.get("pie", -1)) != m:
			a.pie = m
			toca_en(_variante("piedra"), a.p, -14.0 if a.modo != "huye" else -7.0, _rng.randf_range(1.0, 1.2), 2.5)
