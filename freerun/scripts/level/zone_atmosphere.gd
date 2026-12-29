class_name ZoneAtmosphere
extends Node
## Atmósfera por distrito: mezcla cielo, sol, luz ambiente, niebla y exposición según la distancia
## del jugador a cada distrito (transición de 40 m), anuncia el distrito al entrar y pone un
## ambiente sonoro procedural en bucle por zona. No toca la activación de niebla ni sombras:
## eso sigue siendo cosa de los presets gráficos.

const BLEND := 40.0                     # metros de transición fuera del borde del distrito
const AUDIO_RATE := 11025
const LOOP_S := 4.0

## Presets: los campos que no aparecen se quedan como el cielo base (última hora de la tarde)
const PRESETS := {
	"neon": {   # noche: cielo morado oscuro, luna fría, niebla densa que recoge el neón
		"top": Color(0.025, 0.02, 0.07), "hor": Color(0.2, 0.09, 0.28), "ghor": Color(0.12, 0.07, 0.16),
		"gbot": Color(0.03, 0.03, 0.05), "sun_e": 0.38, "sun_c": Color(0.55, 0.62, 1.0),
		"sun_r": Vector3(-62, 25, 0), "amb": 0.85, "amb_c": Color(0.5, 0.46, 0.78), "amb_sky": 0.0, "fog_c": Color(0.24, 0.11, 0.3), "fog_d": 0.0042,
		"exp": 1.12, "sat": 1.18, "glow": 1.1, "glow_t": 1.0,
	},
	"skyline": {   # hora dorada: sol bajo y cálido, horizonte anaranjado
		"top": Color(0.2, 0.3, 0.58), "hor": Color(1.0, 0.66, 0.4), "ghor": Color(0.8, 0.6, 0.48),
		"gbot": Color(0.3, 0.26, 0.26), "sun_e": 1.55, "sun_c": Color(1.0, 0.7, 0.42),
		"sun_r": Vector3(-17, -62, 0), "amb": 0.50, "fog_c": Color(0.62, 0.46, 0.36), "fog_d": 0.0022,
		"exp": 0.74, "sat": 1.06,
	},
	"origins": {   # claro entre nubes: hormigón mate y sombras marcadas
		"top": Color(0.20, 0.25, 0.32), "hor": Color(0.46, 0.48, 0.51), "ghor": Color(0.42, 0.44, 0.47),
		"gbot": Color(0.34, 0.35, 0.37), "sun_e": 1.25, "sun_c": Color(0.94, 0.96, 1.0),
		"sun_r": Vector3(-34, -40, 0), "amb": 0.52, "fog_c": Color(0.44, 0.47, 0.51), "fog_d": 0.0026,
		"exp": 0.74, "sat": 0.90,
	},
	"academy": {   # nave cubierta: luz de lucernario, más relleno ambiente
		"amb": 0.55, "sun_e": 1.2, "exp": 0.80,
	},
	"arena": {   # arena costera: sol cálido de media mañana, cielo azul intenso, aire limpio
		"top": Color(0.05, 0.17, 0.42), "hor": Color(0.60, 0.56, 0.56), "ghor": Color(0.40, 0.42, 0.48),
		"sun_e": 1.45, "sun_c": Color(1.0, 0.92, 0.78), "sun_r": Vector3(-29, -140, 0),
		"amb": 0.55, "fog_c": Color(0.50, 0.50, 0.56), "fog_d": 0.0006, "exp": 0.78, "sat": 1.10,
	},
}
const ZONES := ["neon", "skyline", "origins", "academy", "arena"]
## Zona de la arena de circuitos generados (coordenadas del mundo, sobre el mar al este)
const ARENA_RECT := [186.0, -110.0, 266.0, 215.0]

var game: Node
var sm: ProceduralSkyMaterial
var base := {}
var weights := {}
var current_id := ""
var _players := {}
var _streams := {}
var _w_smooth := {}

func setup(g: Node) -> void:
	game = g
	var e: Environment = g.env.environment
	sm = e.sky.sky_material
	base = {
		"top": sm.sky_top_color, "hor": sm.sky_horizon_color, "ghor": sm.ground_horizon_color,
		"gbot": sm.ground_bottom_color, "sun_e": g.sun.light_energy, "sun_c": g.sun.light_color,
		"sun_r": g.sun.rotation_degrees, "amb": e.ambient_light_energy, "fog_c": e.fog_light_color,
		"glow": e.glow_intensity, "glow_t": e.glow_hdr_threshold, "fog_d": e.fog_density, "amb_c": e.ambient_light_color, "amb_sky": e.ambient_light_sky_contribution, "exp": e.tonemap_exposure, "sat": e.adjustment_saturation,
	}
	for z in ZONES:
		_w_smooth[z] = 0.0
		var a := AudioStreamPlayer.new()
		a.bus = "Master"
		a.volume_db = -80.0
		add_child(a)
		_players[z] = a

## Peso 0..1 de un distrito en `p`: 1 dentro, cae suave hasta 0 a BLEND metros fuera.
static func zone_weight(id: String, world_p: Vector3) -> float:
	if id == "arena":
		var r: Array = ARENA_RECT
		var ax := maxf(maxf(r[0] - world_p.x, world_p.x - r[2]), 0.0)
		var az := maxf(maxf(r[1] - world_p.z, world_p.z - r[3]), 0.0)
		return smoothstep(0.0, 1.0, 1.0 - sqrt(ax * ax + az * az) / BLEND)
	var p := WorldLayout.design(world_p)
	for d in DistrictBuilder.DISTRICTS:
		if d.id == id:
			var r: Array = d.rect
			var dx := maxf(maxf(r[0] - p.x, p.x - r[2]), 0.0)
			var dz := maxf(maxf(r[1] - p.z, p.z - r[3]), 0.0)
			return smoothstep(0.0, 1.0, 1.0 - sqrt(dx * dx + dz * dz) / BLEND)
	return 0.0

## Valores mezclados para una posición (los usa _process y las pruebas).
func blend_at(p: Vector3) -> Dictionary:
	var w := {}
	for z in ZONES:
		w[z] = zone_weight(z, p)
	return _mix(w)

func _mix(w: Dictionary) -> Dictionary:
	var total := 0.0
	for z in ZONES:
		total += w[z]
	var k_base := maxf(1.0 - total, 0.0)
	var norm := k_base + total
	var out := {}
	for key in base:
		var acc = base[key] * (k_base / norm)
		for z in ZONES:
			if w[z] <= 0.0:
				continue
			var pr: Dictionary = PRESETS[z]
			acc += pr.get(key, base[key]) * (w[z] / norm)
		out[key] = acc
	return out

func _process(dt: float) -> void:
	if game == null or game.player == null or game.in_menu:
		return
	var p: Vector3 = game.player.global_position
	var k := 1.0 - exp(-dt * 2.5)        # suavizado: sin saltos al respawnear ni al viajar
	for z in ZONES:
		_w_smooth[z] = lerpf(_w_smooth[z], zone_weight(z, p), k)
	weights = _w_smooth.duplicate()
	# Rendimiento (móvil): cambiar el cielo o el sol obliga a la gráfica a redibujar y filtrar
	# el cielo entero (mapa de reflejos). Antes se hacía en CADA fotograma y en un móvil eso
	# hundía el juego a ~6 FPS. Ahora el ambiente solo se toca si cambia de verdad, y como
	# mucho unas pocas veces por segundo (menos en el móvil).
	_env_t -= dt
	if _env_t <= 0.0:
		_env_t = ENV_STEP_MOBILE if Settings.is_mobile() else ENV_STEP
		_apply_mix(_mix(weights) if override.is_empty() else _override_mix())
	_tick_audio()
	_tick_label(p)

const ENV_STEP := 0.12           # segundos entre retoques del ambiente (ordenador)
const ENV_STEP_MOBILE := 0.5     # móvil: menos veces (cada cambio de cielo cuesta mucho)
var _env_t := 0.0
var _applied := {}
## Ambiente propio de una prueba (Parque Extremo): mientras no esté vacío manda sobre los
## distritos. Los campos que no trae se quedan como el cielo base.
static var override := {}

func _override_mix() -> Dictionary:
	var out := {}
	for key in base:
		out[key] = override.get(key, base[key])
	return out

## Aplica la mezcla solo en lo que ha cambiado de forma apreciable. Cielo y sol (lo caro)
## con un umbral algo mayor; el resto (niebla, exposición…) es barato.
func _apply_mix(v: Dictionary) -> void:
	var sky_dirty := false
	for k in ["top", "hor", "ghor", "gbot"]:
		if _changed(k, v[k], 0.006):
			sky_dirty = true
	if sky_dirty:
		sm.sky_top_color = v.top
		sm.sky_horizon_color = v.hor
		sm.ground_horizon_color = v.ghor
		sm.ground_bottom_color = v.gbot
		for k in ["top", "hor", "ghor", "gbot"]:
			_applied[k] = v[k]
	if _changed("sun_r", v.sun_r, 0.4):
		game.sun.rotation_degrees = v.sun_r
		_applied["sun_r"] = v.sun_r
	if _changed("sun_e", v.sun_e, 0.01):
		game.sun.light_energy = v.sun_e
		_applied["sun_e"] = v.sun_e
	if _changed("sun_c", v.sun_c, 0.006):
		game.sun.light_color = v.sun_c
		_applied["sun_c"] = v.sun_c
	var e: Environment = game.env.environment
	for k in ["amb", "amb_c", "amb_sky", "fog_c", "fog_d", "exp", "glow", "glow_t", "sat"]:
		if not _changed(k, v[k], 0.0005 if k == "fog_d" else 0.005):
			continue
		_applied[k] = v[k]
		match k:
			"amb": e.ambient_light_energy = v.amb
			"amb_c": e.ambient_light_color = v.amb_c
			"amb_sky": e.ambient_light_sky_contribution = v.amb_sky
			"fog_c": e.fog_light_color = v.fog_c
			"fog_d": e.fog_density = v.fog_d
			"exp": e.tonemap_exposure = v.exp
			"glow": e.glow_intensity = v.glow
			"glow_t": e.glow_hdr_threshold = v.glow_t
			"sat": e.adjustment_saturation = v.sat

func _changed(k: String, val, eps: float) -> bool:
	if not _applied.has(k):
		return true
	var old = _applied[k]
	if val is Color:
		var a: Color = old; var b: Color = val
		return absf(a.r - b.r) > eps or absf(a.g - b.g) > eps or absf(a.b - b.b) > eps
	if val is Vector3:
		return (old as Vector3).distance_to(val) > eps
	return absf(float(old) - float(val)) > eps

func _tick_label(p: Vector3) -> void:
	var d: Dictionary = DistrictBuilder.district_at(p)
	if d.id == current_id:
		return
	var first := current_id == ""
	current_id = d.id
	var comp: bool = game.mode != null and game.mode.is_comp()
	if not first and not comp and game.ui:
		game.ui.popup(d.name, d.color)

func _tick_audio() -> void:
	for z in ZONES:
		var a: AudioStreamPlayer = _players[z]
		var w: float = weights[z]
		if w < 0.02:
			if a.playing:
				a.stop()
			continue
		if not _streams.has(z):
			_streams[z] = make_loop(z)
		if not a.playing:
			a.stream = _streams[z]
			a.play()
		a.volume_db = linear_to_db(w * 0.32)

## Bucle de ambiente de 4 s sin corte (fundido cruzado del final con el principio).
static func make_loop(id: String) -> AudioStreamWAV:
	var n := int(LOOP_S * AUDIO_RATE)
	var m := int(0.4 * AUDIO_RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var x := PackedFloat32Array()
	x.resize(n + m)
	var brown := 0.0
	var lp := 0.0
	var bp := 0.0
	for i in n + m:
		var t := float(i) / AUDIO_RATE
		var wn := rng.randf_range(-1.0, 1.0)
		brown = clampf(brown + wn * 0.02, -1.0, 1.0) * 0.998
		lp += (wn - lp) * 0.08
		bp += (lp - bp) * 0.3
		var s := 0.0
		match id:
			"neon":   # zumbido eléctrico, tráfico lejano y acorde de sintetizador que respira
				s = 0.12 * sin(TAU * 60.0 * t) + 0.05 * sin(TAU * 120.0 * t) + 0.5 * brown
				var pad := sin(TAU * 110.0 * t) + 0.7 * sin(TAU * 165.0 * t) + 0.5 * sin(TAU * 220.0 * t)
				s += 0.07 * pad * (0.6 + 0.4 * sin(TAU * 0.25 * t))
			"skyline":   # viento en altura con rachas
				s = (lp - bp) * 2.4 * (0.55 + 0.45 * sin(TAU * 0.25 * t) * sin(TAU * 0.5 * t + 1.0)) + 0.25 * brown
			"origins":   # ciudad lejana, sorda
				s = 0.7 * brown + 0.3 * lp * (0.7 + 0.3 * sin(TAU * 0.5 * t))
			_:   # nave cubierta: tono de sala grave
				s = 0.45 * brown + 0.04 * sin(TAU * 50.0 * t)
		x[i] = s
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := x[i]
		if i < m:
			var f := float(i) / m
			v = x[i] * f + x[n + i] * (1.0 - f)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = AUDIO_RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w
