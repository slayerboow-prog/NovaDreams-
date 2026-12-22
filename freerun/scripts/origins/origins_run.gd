class_name OriginsRun
extends GameModes.Base
## ORIGINS · partida en una región. Descarga la ciudad, monta la región y lleva la misión principal por
## fases: cada una tiene objetivo, marcador, punto de control y condición de fin, y se guarda al
## cumplirla. Al salir (menú u otro modo) se quita la región y vuelve la ciudad.
##
## RUINAS OLVIDADAS · «El Templo de los Siete Sellos»
##   talk → inscr → enter → seals → fragment → escape → return → done

const ORIGIN := Vector3(-3000.0, 60.0, 0.0)          # lejos de los distritos (ambiente propio)
const TEMPLE_AT := Vector3(0.0, 0.0, -400.0)
const KEY := "origins_ruinas"
const PHASES := ["talk", "inscr", "enter", "seals", "fragment", "escape", "return", "done"]
const TITLES := {
	"talk": "EL CAUCE SECO", "inscr": "TRES INSCRIPCIONES", "enter": "LA PUERTA ALTA", "seals": "LOS SIETE SELLOS",
	"fragment": "EL FRAGMENTO", "escape": "EL DERRUMBE", "return": "VUELVE EL AGUA", "done": "RUINAS RESTAURADAS"}
const GOALS := {
	"talk": "Habla con Bruno, junto al puente roto",
	"inscr": "Cruza el puente y lee las tres inscripciones",
	"enter": "Sube por la fachada hasta la puerta… o busca otra entrada",
	"seals": "Enciende los sellos del Templo",
	"fragment": "Coge el Fragmento del Pulso",
	"escape": "¡Sal por arriba! El Templo se hunde",
	"return": "Baja del Templo y vuelve con Bruno",
	"done": "Explora las Ruinas o busca las reliquias que falten"}
const TALK := {
	"talk": [["BRUNO", "Ojo con las losas: el puente se cae a trozos."],
		["BRUNO", "Sin agua no puedo hacer mortero. El río se secó el día que se cerró el Templo."],
		["BRUNO", "Los Trazadores dejaron tres inscripciones. Léelas: dicen cómo se entra."]],
	"ins0": [["INSCRIPCIÓN", "«Lo que abre no es la mano, sino el paso.»"]],
	"ins1": [["INSCRIPCIÓN", "«La puerta alta mira al sur. Tres cornisas, una carrera, un vuelo.»"]],
	"ins2": [["INSCRIPCIÓN", "«Quien no quiera subir, que busque tras el tapiz, donde se pone el sol.»"]],
	"enter": [["EL ECO", "Siete salas. Siete maneras de moverse. Enciéndelas."]],
	"six": [["EL ECO", "Seis brillan. La séptima puerta está abierta."]],
	"fragment": [["EL ECO", "Corríamos para que esto no se apagara nunca."], ["EL ECO", "Cuando paramos… cayó todo."]],
	"escape": [["EL ECO", "¡Sin el Fragmento, el Templo no se sostiene! ¡Corre!"]],
	"escaped": [["EL ECO", "Mira abajo."]],
	"done": [["BRUNO", "¡Agua! ¡Has traído el agua!"], ["BRUNO", "Ya está el puente nuevo. Este no se cae, lo prometo."],
		["BRUNO", "Toma, esto lo llevaban los Trazadores. Te toca a ti."]],
	"bye": [["BRUNO", "Dicen que en el Templo quedan reliquias escondidas."]]}
const REWARD_COINS := 400
const REWARD_XP := 600
const RELIC_COINS := 100
const FALL_OUT := -26.0
const FALL_SPEED := -17.0                 # cae a plomo: el Eco lo recoge antes de estrellarse

const SKY_OUT := {   # media mañana seca: sol cálido de lado, cielo limpio y bruma dorada a lo lejos
	"top": Color(0.13, 0.36, 0.74), "hor": Color(0.96, 0.82, 0.62), "ghor": Color(0.86, 0.78, 0.68), "gbot": Color(0.6, 0.62, 0.7),
	"sun_e": 1.75, "sun_c": Color(1.0, 0.86, 0.64), "sun_r": Vector3(-36, 38, 0),
	"amb": 0.55, "fog_c": Color(0.92, 0.8, 0.66), "fog_d": 0.0013, "exp": 0.95, "sat": 1.12}
const SKY_IN := {    # bajo techo: penumbra cálida, sin sol directo
	"top": Color(0.05, 0.05, 0.07), "hor": Color(0.1, 0.08, 0.07), "ghor": Color(0.08, 0.06, 0.05), "gbot": Color(0.03, 0.03, 0.04),
	"sun_e": 0.0, "sun_c": Color(1.0, 0.86, 0.64), "sun_r": Vector3(-36, 38, 0),
	"amb": 0.62, "amb_c": Color(0.62, 0.5, 0.42), "amb_sky": 0.0, "fog_c": Color(0.16, 0.11, 0.08), "fog_d": 0.008, "exp": 1.08, "sat": 1.1, "glow": 0.75, "glow_t": 1.2}

static var active: OriginsRun

var root: Node3D
var world: RuinsWorld
var temple: SealTemple
var hud: OriginsHud
var phase := "talk"
var inside := false
var cp: Array = []                       # punto de control [posición del mundo, dirección]
var run_t := 0.0                         # tiempo jugado de la misión
var falls := 0
var via := ""                            # por dónde entró: puerta o grieta
var _busy := false                       # fundido en curso
var _t := 0.0
var _hall_visited := false

func _init() -> void:
	id = "origins"

# ------------------------------------------------------------------ entrar y salir

static func state() -> Dictionary:
	var s = SaveData.records.get(KEY, null)
	return s if s is Dictionary else {}

static func finished_once() -> bool:
	return bool(state().get("done", false))

static func relic_count() -> int:
	return (state().get("relics", {}) as Dictionary).size()

static func summary() -> String:
	var s := state()
	if s.is_empty():
		return "NUEVA AVENTURA"
	if bool(s.get("done", false)):
		return "COMPLETADA · %d/3 RELIQUIAS" % relic_count()
	return "FASE %d DE 7" % (PHASES.find(String(s.get("phase", "talk"))) + 1)

static func enter(g: Node) -> OriginsRun:
	CreatorMode.close_silent(g)
	Origins.clear(g)
	leave(g, false)
	ProcCourseHost.clear(g)
	g._leave_comp()
	if g.mode:
		g.mode.stop()
		g.mode = null
	g.stop_slowmo()
	g.drop_city()
	var o := OriginsRun.new()
	active = o
	o.setup(g)
	o._load()
	o._build()
	g.mode = o
	g.in_menu = false
	g.ui.show_main_menu(false)
	g.ui.show_hud(true)
	g.router.enabled = true
	g.combo.reset_all()
	g.flow.reset()
	CameraRig.far_dist = 1600.0
	o._apply_sky()
	g.camera.cam.make_current()
	o.restart()
	o.hud.title_card("RUINAS OLVIDADAS", "El Templo de los Siete Sellos")
	g._prewarm_shaders.call_deferred()
	return o

## Quita la región. restore: volver a montar la ciudad (no hace falta si se entra en otra región)
static func leave(g: Node, restore := true) -> void:
	if active != null:
		var o := active
		active = null
		o._teardown()
		if g.mode == o:
			g.mode = null
	if restore:
		g.ensure_city()

func _teardown() -> void:
	_save()
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	if is_instance_valid(hud):
		hud.close()
	player.water_volumes = []
	player.stair_runs = []
	ZoneAtmosphere.override = {}
	CameraRig.far_dist = 400.0

func stop() -> void:
	if active == self:
		active = null
		_teardown()

func spawn_key() -> String:
	return "freerun"

func _build() -> void:
	root = Node3D.new()
	root.name = "OriginsRegion"
	root.position = ORIGIN
	game.add_child(root)
	world = RuinsWorld.new()
	world.name = "Ruinas"
	root.add_child(world)
	world.setup(player)
	temple = SealTemple.new()
	temple.name = "Templo"
	temple.position = TEMPLE_AT
	root.add_child(temple)
	temple.setup(player)
	world.spawn_npc()
	world.inscription_read.connect(_on_inscription)
	world.door_reached.connect(_on_door)
	temple.seal_touched.connect(_on_seal)
	temple.relic_taken.connect(_on_relic)
	temple.fragment_taken.connect(_on_fragment)
	temple.escaped.connect(_on_escaped)
	temple.escape_checkpoint.connect(func(_i): _sfx("chime", 0.6, 0.8); hud.flash("PUNTO DE CONTROL"))
	for m: RuinsMech in [world.mech, temple.mech]:
		m.sound.connect(_on_sound)
	hud = OriginsHud.new()
	hud.attach(self)
	_restore_world()

## Deja el mundo como lo dejó la partida guardada
func _restore_world() -> void:
	var s := state()
	var ins: Array = s.get("ins", [])
	for i in 3:
		if i < ins.size() and bool(ins[i]):
			world.set_read(i, true)
	var se: Array = s.get("seals", [])
	for i in 7:
		if i < se.size() and bool(se[i]):
			temple.set_seal(i, true)
	for r: String in (s.get("relics", {}) as Dictionary):
		if temple.relics.has(r):
			temple.relics[r].taken = true
			(temple.relics[r].node as Node3D).visible = false
	if _at_least("escape"):
		temple.fragment.visible = false
	temple.frag_on = phase == "fragment"
	temple.refresh()
	if _at_least("return"):
		world.bring_water(true)
		player.water_volumes = [world.water_box()]
	if phase == "done":
		world.show_new_bridge()

func _at_least(p: String) -> bool:
	return PHASES.find(phase) >= PHASES.find(p)

# ------------------------------------------------------------------ guardado

func _load() -> void:
	var s := state()
	phase = String(s.get("phase", "talk"))
	if not phase in PHASES:
		phase = "talk"
	run_t = float(s.get("time", 0.0))
	falls = int(s.get("falls", 0))
	via = String(s.get("via", ""))

func _save() -> void:
	var s := state().duplicate(true)
	s.phase = phase
	s.time = run_t
	s.falls = falls
	s.via = via
	if world:
		s.ins = world.read.duplicate()
	if temple:
		s.seals = temple.seals.duplicate()
	SaveData.records[KEY] = s
	SaveData.save()

func set_phase(p: String) -> void:
	phase = p
	temple.frag_on = p == "fragment"
	_save()
	hud.objective(String(TITLES[p]), goal())
	_sfx("chime", 0.8, 1.2)

func goal() -> String:
	match phase:
		"inscr": return "%s  (%d/3)" % [GOALS.inscr, world.read.count(true)]
		"seals": return "%s  (%d/7)" % [GOALS.seals, temple.count()]
	return String(GOALS[phase])

## Dónde se vuelve al empezar o al caerse, según la fase
func _phase_spawn() -> Array:
	match phase:
		"talk": return _w(RuinsWorld.SPAWN)
		"inscr", "enter": return _w(RuinsWorld.BRIDGE_CP if world.read.count(true) == 0 else RuinsWorld.PLAZA_CP)
		"seals": return temple.hall_spawn()
		"fragment": return temple.room_spawn(6) if not temple.seals[6] else [temple.global_transform * Vector3(0, 0.1, -65.0), Vector3.FORWARD]
		"escape": return temple.escape_spawn()
		"return": return _w(RuinsWorld.TOP_EXIT)
	return _w(RuinsWorld.PLAZA_CP)

func _w(sp: Array) -> Array:
	return [world.global_transform * (sp[0] as Vector3), sp[1]]

## Vuelve al punto de control de la fase (REINICIAR, entrar o caerse)
func restart() -> void:
	finished = false
	_set_inside(phase in ["seals", "fragment", "escape"])
	if phase == "escape":
		if not temple.escaping:
			temple.start_escape()
		else:
			temple.on_escape_respawn()
	cp = _phase_spawn()
	_go(cp)
	hud.objective(String(TITLES[phase]), goal())

func _go(sp: Array) -> void:
	game.place_player_at(sp[0], sp[1])
	game.camera.snap()

func _set_inside(on: bool) -> void:
	inside = on
	world.visible = not on
	temple.visible = on
	_apply_sky()

func _apply_sky() -> void:
	ZoneAtmosphere.override = SKY_IN if inside else SKY_OUT
	var at: ZoneAtmosphere = game.atmosphere
	at._apply_mix(at._override_mix())

## Fundido corto: tapa el cambio de sitio
func _fade(act: Callable) -> void:
	if _busy:
		return
	_busy = true
	game.router.enabled = false
	hud.fade_to(1.0, 0.22)
	await game.get_tree().create_timer(0.25).timeout
	if active != self:
		return
	act.call()
	await game.get_tree().physics_frame
	await game.get_tree().physics_frame
	if active != self:
		return
	hud.fade_to(0.0, 0.35)
	if not game.in_menu:
		game.router.enabled = true
	_busy = false

# ------------------------------------------------------------------ acontecimientos

func _on_inscription(i: int) -> void:
	if not _at_least("inscr"):
		return
	hud.talk(TALK["ins%d" % i])
	_sfx("chime", 0.9, 0.9 + i * 0.15)
	if phase == "inscr":
		cp = _w(RuinsWorld.PLAZA_CP) if i != 2 else cp
		if world.read.count(true) == 3:
			set_phase("enter")
		else:
			hud.objective(String(TITLES.inscr), goal())
			_save()

func _on_door(which: String) -> void:
	if _busy or inside:
		return
	if phase in ["talk", "inscr"]:
		hud.hint("Los signos están apagados. Faltan inscripciones: %d/3" % world.read.count(true))
		return
	if phase == "done" or phase == "enter" or phase == "return":
		if phase == "return":
			return
		_fade(func():
			if phase == "enter":
				via = which
				set_phase("seals")
				hud.talk(TALK.enter)
			_set_inside(true)
			if which == "grieta":
				cp = [temple.global_transform * Vector3(-9, 0.1, 37.6), Vector3.FORWARD]
			else:
				cp = [temple.global_transform * Vector3(0, 0.1, 26.6), Vector3.FORWARD]
			_go(cp))

func _on_seal(i: int) -> void:
	_sfx("chime", 1.0, 0.7 + i * 0.1)
	hud.flash("SELLO DEL %s" % SealTemple.NAMES[i])
	SaveData.add_coins(20)
	if temple.count() == 7:
		set_phase("fragment")
	else:
		if temple.count() == 6:
			hud.talk(TALK.six)
		hud.objective(String(TITLES.seals), goal())
		_save()

func _on_relic(rid: String) -> void:
	var s := state().duplicate(true)
	var r: Dictionary = s.get("relics", {})
	if r.has(rid):
		return
	r[rid] = true
	s.relics = r
	SaveData.records[KEY] = s
	SaveData.add_coins(RELIC_COINS)
	SaveData.save()
	_sfx("chime", 1.0, 1.6)
	hud.flash("RELIQUIA %d/3   +%d MONEDAS" % [r.size(), RELIC_COINS])

func _on_fragment() -> void:
	_sfx("chime", 1.0, 0.5)
	hud.talk((TALK.fragment as Array) + (TALK.escape as Array))
	set_phase("escape")
	temple.start_escape()
	hud.shake(1.2)
	Settings.vibrate(120)

func _on_escaped() -> void:
	_fade(func():
		set_phase("return")
		_set_inside(false)
		cp = _w(RuinsWorld.TOP_EXIT)
		_go(cp)
		world.bring_water()
		player.water_volumes = [world.water_box()]
		_sfx("quake", 0.8, 1.2)
		hud.talk(TALK.escaped))

func _finish() -> void:
	var s := state()
	var first := not bool(s.get("done", false))
	set_phase("done")
	s = state().duplicate(true)
	s.done = true
	if first:
		s.first_time = run_t
	SaveData.records[KEY] = s
	world.show_new_bridge()
	hud.talk(TALK.done)
	if first:
		SaveData.add_coins(REWARD_COINS)
		SaveData.add_xp(REWARD_XP)
		Shop.grant("trazador")
		hud.reward(run_t, falls)
	SaveData.save()

# ------------------------------------------------------------------ cada fotograma

func tick(dt: float) -> void:
	if not is_instance_valid(root) or game.in_menu:
		return
	_t += dt
	if phase != "done":
		run_t += dt
	var pp: Vector3 = player.global_position
	var lp := world.to_local(pp)
	if not inside and world.npc:
		world.npc.animate(0.0, dt)
		var d := world.npc.global_position - pp
		if d.length() < 9.0:
			world.npc.rotation.y = lerp_angle(world.npc.rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 4.0))
		if d.length() < 3.2 and not _busy:
			if phase == "talk":
				hud.talk(TALK.talk)
				cp = _w(RuinsWorld.BRIDGE_CP)
				set_phase("inscr")
				for i in 3:                       # las que ya se leyeron de paso también cuentan
					if world.read[i] and world.read.count(true) == 3:
						set_phase("enter")
						break
			elif phase == "return":
				_finish()
	if inside and not _busy:
		var room := temple.room_of(pp)
		hud.room = room if not temple.escaping else -1
		if phase == "seals" or phase == "fragment":
			if room >= 0:
				cp = temple.room_spawn(room)
				var fy: float = temple.rooms[room].floor_y
				if temple.to_local(pp).y < fy:
					_fall()
					return
			elif absf(temple.to_local(pp).x) < 13.0 and absf(temple.to_local(pp).z) < 13.0:
				cp = temple.hall_spawn()
		elif phase == "escape":
			cp = temple.escape_spawn()
			if temple.to_local(pp).y < -3.0 and temple.to_local(pp).z > -16.0:
				_fall()
				return
		if temple.in_beam():
			_sfx("whoosh", 0.9, 0.6)
			_fade(func():
				cp = temple.hall_spawn()
				_go(cp))
		if phase == "done" and temple.to_local(pp).z > 27.8:
			_leave_temple()
	var floor_out := FALL_OUT if not inside else -14.0
	if not _busy and (lp.y < floor_out or (player.velocity.y < FALL_SPEED and player.state != PlayerController.State.SWIM)):
		_fall()

func _leave_temple() -> void:
	_fade(func():
		_set_inside(false)
		cp = [world.global_transform * Vector3(-5.0, 7.3, -25.0), Vector3(0, 0, 1)]
		_go(cp))

func _fall() -> void:
	if _busy:
		return
	falls += 1
	_fade(func():
		if phase == "escape":
			temple.on_escape_respawn()
			cp = temple.escape_spawn()
		_go(cp))

## Game over del RPG: en Origins no se pierde la partida; se vuelve al punto de control
func on_game_over() -> void:
	game.rpg.heal(1000.0, true)
	_fall()

func marker() -> Variant:
	if inside:
		match phase:
			"fragment": return temple.fragment.global_position
			"escape":
				var i := clampi(temple.esc_i + 1, 0, 3)
				return temple.to_global([Vector3(12.9, 1.5, -73.2), Vector3(13, 11, -38), Vector3(12, 11, -2), Vector3(6, 13.5, 14)][i])
			"seals":
				var r := temple.room_of(player.global_position)
				if r >= 0 and not temple.seals[r]:
					return (temple.rooms[r].node as Node3D).to_global((temple.rooms[r].seal as Vector3) + Vector3.UP * 1.8)
				var best = null
				var bd := INF
				for k in 7:
					if temple.seals[k] or (k == 6 and temple.count() < 6):
						continue
					var q := temple.to_global((SealTemple.DOORS[k][0] as Vector3) + Vector3.UP * 2.4)
					if q.distance_to(player.global_position) < bd:
						bd = q.distance_to(player.global_position)
						best = q
				return best
		return null
	match phase:
		"talk", "return": return world.to_global(RuinsWorld.BRUNO + Vector3.UP * 2.3)
		"inscr":
			var bp = null
			var b2 := INF
			for i in 3:
				if world.read[i]:
					continue
				var q2 := world.to_global((world.steles[i].pos as Vector3) + Vector3.UP * 3.0)
				if q2.distance_to(player.global_position) < b2:
					b2 = q2.distance_to(player.global_position)
					bp = q2
			return bp
		"enter": return world.to_global(RuinsWorld.DOOR + Vector3.UP * 2.0)
	return null

func status_text() -> String:
	return ""

func on_combo_banked(points: int) -> void:
	SaveData.submit_record("origins_best_combo", points)

func on_respawn() -> void:
	pass

func _sfx(n: String, vol := 1.0, pitch := 1.0) -> void:
	var fb := game.get_node_or_null("Feedback") as Feedback
	if fb == null:
		return
	if n == "quake" and not fb.sounds.has("quake"):
		fb.add_quake()
	fb.play(n, vol, pitch)

func _on_sound(kind: String, vol: float, pitch: float) -> void:
	match kind:
		"plate": _sfx("land", vol, pitch)
		"stone": _sfx("quake", vol * 0.5, pitch * 1.5)
		"quake":
			_sfx("quake", vol, pitch)
			hud.shake(vol)
		_: _sfx(kind, vol, pitch)
