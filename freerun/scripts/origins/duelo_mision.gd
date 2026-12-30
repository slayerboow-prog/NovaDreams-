class_name DueloMision
extends Node
## LOS DUELOS DE LAS MISIONES. Envuelve el duelo por gestos (Duelo, de la parte de combate) y le pone lo que es de la
## historia: un guion largo y variado (esquivas, contraataques, cosas que se lanzan, dos guardias rotas y el remate),
## lo que vuela por el aire, y Sebas, que pelea él solo y en su propio momento — nunca a la vez que tú: cuando le rompes
## la guardia al rival, la cámara se abre de lado y es Sebas quien entra a golpear.
##   var d := DueloMision.lanza(run, rival, sitio, mira)           # devuelve el Duelo: d.fin(gana)
## Claves propias en los pasos del guion (Duelo las ignora):
##   "lanza": s      el segundo de la toma en que la mano suelta lo que tira («en» es cuando llega)
##   "retrocede"     antes de atacar, el rival da un salto atrás (para tirar desde lejos)
##   "sebas": toma   tras ese paso (una guardia rota), Sebas entra con esa toma

## Tiempos medidos con tests/duelo_mision/mide.gd (segundo en que el puño o el pie llega más lejos, y hasta dónde)
const GUION_LARGO := [
	# 1 · se miden: dos esquivas y dos contraataques
	{"t": "esquiva", "g": "izq", "ataque": "punch_jab", "en": 0.30, "d": 0.9},
	{"t": "esquiva", "g": "der", "ataque": "punch_cross", "en": 0.57, "d": 0.9},
	{"t": "golpea", "g": "der", "clip": "punch_jab", "en": 0.30, "dano": "hit_head", "d": 0.9},
	{"t": "golpea", "g": "izq", "clip": "punch_cross", "en": 0.57, "dano": "hit_head", "d": 0.9},
	# 2 · patadas
	{"t": "esquiva", "g": "abajo", "ataque": "kick_roundhouse", "en": 0.38},
	{"t": "golpea", "g": "semi", "clip": "kick_front", "en": 0.43, "dano": "hit_chest", "d": 0.82},
	# 3 · se aparta y tira lo que tiene a mano; la segunda se la devuelves
	{"t": "esquiva", "g": "izq", "ataque": "throw_ball", "en": 0.93, "d": 2.5, "lanza": 0.63, "retrocede": true},
	{"t": "esquiva", "g": "der", "ataque": "throw_ball", "en": 0.93, "d": 2.5, "lanza": 0.63, "retrocede": true},
	{"t": "golpea", "g": "arriba", "clip": "throw_ball", "en": 0.93, "dano": "hit_head", "d": 1.9, "lanza": 0.63},
	# 4 · la primera guardia rota: entra Sebas
	{"t": "machaca", "n": 8, "plazo": 3.6, "d": 0.8, "sebas": "punch_cross"},
	# 5 · se revuelve: barrido bajo, patada lateral, y tus dos mejores golpes
	{"t": "esquiva", "g": "arriba", "ataque": "melee_hook", "en": 0.32, "d": 1.4},
	{"t": "esquiva", "g": "abajo", "ataque": "kick_side", "en": 0.43, "d": 0.84},      # (tantas esquivas a un lado como al otro: si no, la pelea se va yendo)
	{"t": "golpea", "g": "semi", "clip": "kick_roundhouse", "en": 0.38, "dano": "idle_shield_break"},
	{"t": "golpea", "g": "der", "clip": "kick_breach", "en": 0.83, "dano": "hit_chest", "d": 0.98},
	# 6 · la segunda guardia rota: Sebas otra vez, y el remate es tuyo
	{"t": "machaca", "n": 10, "plazo": 4.0, "d": 0.8, "sebas": "kick_front"},
	{"t": "remata", "g": "circulo", "clip": "kick_spin", "en": 0.57, "d": 1.12, "giro": 74.0},
]
## Los golpes de Sebas: [segundo en que llega, a cuántos metros se planta del rival, cómo lo encaja el rival]
const GOLPES_SEBAS := {"punch_cross": [0.57, 0.86, "hit_head"], "kick_front": [0.43, 0.80, "hit_chest"], "kick_side": [0.43, 0.82, "hit_chest"]}

var run: SaltoRun
var d: Duelo
var _i := -2
var _fase := ""
var _vuela: MeshInstance3D              # lo que va por el aire (o todavía en la mano)
var _v := {}                            # {de: "rival"/"yo", suelta, en, p0, meta, suelto}
var _sebas := ""                        # la toma con la que Sebas está golpeando
var _sebas_dado := false
var _sebas_t := 0.0

static func lanza(r: SaltoRun, rival: Luchador, sitio: Vector3, mira: Vector3, guion: Array = GUION_LARGO, vidas := 4) -> Duelo:
	var m := DueloMision.new()
	m.run = r
	m.process_priority = 130                         # después del duelo y de los cuerpos: lee dónde han quedado
	r.game.add_child(m)
	# mientras dura solo se ve el duelo: ni objetivo, ni frases, ni rótulos
	r.charla.calla()
	r.hud._layer.visible = false
	if is_instance_valid(r.sebas) and is_instance_valid(r.sebas.rotulo):
		r.sebas.rotulo.visible = false
	m.d = Duelo.lanza(r.game, rival, guion, {"sitio": sitio, "mira": mira, "vidas": vidas})
	m._guardia(0.35)
	m.d.paso_resuelto.connect(m._resuelto)
	m.d.fin.connect(m._fin)
	return m.d

func _hay_sebas() -> bool:
	return is_instance_valid(run.sebas) and is_instance_valid(run.sebas.cuerpo)

## El lado del rival que no tapa la cámara del duelo
func _lejos() -> Vector3:
	return -(d._eje.cross(Vector3.UP)).normalized()

func _pie_sebas(desde_rival: Vector3) -> Vector3:
	var r := d.rival.sitio()
	return Vector3(r.x, run.sebas.cuerpo.global_position.y, r.z) + desde_rival

## Sebas, en guardia: a la espalda del rival (entre los dos lo rodeáis); para el remate se abre a un lado, que el rival sale despedido
func _guardia(mezcla: float) -> void:
	if not _hay_sebas():
		return
	var p: Dictionary = d.paso()
	# en diagonal, detrás y a un lado; más abierto cuando el rival va a saltar atrás o a salir despedido
	var de := d._eje * 0.3 + _lejos() * 2.3 if (String(p.get("t", "")) == "remata" or p.has("retrocede")) else d._eje * 1.05 + _lejos() * 1.5
	run.sebas.actua("fighting_idle", _pie_sebas(de), -de, mezcla, true)

func _resuelto(i: int, bien: bool) -> void:
	if not bien or i < 0 or i >= d.pasos.size() or not _hay_sebas():
		return
	var toma := String((d.pasos[i] as Dictionary).get("sebas", ""))
	if toma == "" or not GOLPES_SEBAS.has(toma):
		return
	# la guardia está rota y tú has acabado: ahora, y solo ahora, entra Sebas. La cámara se abre de lado para verlo
	var g: Array = GOLPES_SEBAS[toma]
	var de := (d._eje * 0.94 + _lejos() * 0.34).normalized() * float(g[1])
	run.sebas.actua(toma, _pie_sebas(de), -de, 0.14, false)
	_sebas = toma
	_sebas_dado = false
	_sebas_t = 0.0
	if d.has_method("_pon_toma"):
		d._pon_toma("perfil")
	if "_plazo" in d:
		d._plazo = float(g[0]) + 1.0                  # el duelo espera a que Sebas acabe

func _fin(gana: bool) -> void:
	if is_instance_valid(_vuela):
		_vuela.queue_free()
	if is_instance_valid(run):
		run.duelo_ahora = null
		if is_instance_valid(run.hud) and is_instance_valid(run.hud._layer):
			run.hud._layer.visible = true
		if _hay_sebas():
			if is_instance_valid(run.sebas.rotulo):
				run.sebas.rotulo.visible = true
			if gana:
				run.sebas.actua("victory", null, null, 0.3, false)
			else:
				run.sebas.acto.para(0.3)
	queue_free()

func _process(dt: float) -> void:
	if not is_instance_valid(d) or not d.activo:
		return
	var p: Dictionary = d.paso()
	if d._i != _i or d._fase != _fase:
		var nuevo_paso := d._i != _i
		_i = d._i
		_fase = d._fase
		if nuevo_paso:
			if is_instance_valid(_vuela):
				_vuela.queue_free()
			if _sebas == "":
				_guardia(0.3)
		if _fase == "prep" and p.has("retrocede"):          # se aparta de un salto antes de tirar
			d.rival.actua("dodge_back_rm", d._mio() + d._eje * Duelo.GUARDIA, -d._eje, 0.12)
		if p.has("lanza") and (_fase == "amenaza" and p.t == "esquiva" or _fase == "ataca" and p.t != "esquiva"):
			_coge(p)
	_mueve_lo_que_vuela(p)
	# el golpe de Sebas: cuando llega, el rival lo encaja; cuando acaba, vuelve a su guardia
	if _sebas != "" and _hay_sebas():
		_sebas_t += dt
		var g: Array = GOLPES_SEBAS[_sebas]
		if not _sebas_dado and run.sebas.acto.t >= float(g[0]):
			_sebas_dado = true
			d.rival.actua(String(g[2]), null, null, 0.05)
			if d.has_method("_impacto"):
				d._impacto(0.75)
			if d.has_method("_dice"):
				d._dice("¡SEBAS!", 0.0)
		if _sebas_t >= float(g[0]) + 0.75:
			_sebas = ""
			_guardia(0.3)

# ------------------------------------------------------------------ lo que se lanza

func _mano(de: String) -> Vector3:
	if de == "rival":
		return d.rival.hueso("hand_r")
	var sk := run.game.rig.human.skeleton as Skeleton3D
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_r")).origin

func _reloj_de(de: String) -> float:
	return d.rival.acto.t if de == "rival" else d._yo.t

## Aparece en la mano de quien va a tirar: una esquirla de las lámparas de los saqueadores, o un cascote del suelo
func _coge(p: Dictionary) -> void:
	if is_instance_valid(_vuela):
		_vuela.queue_free()
	var de := "rival" if p.t == "esquiva" else "yo"
	_vuela = MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.26, 0.11, 0.13) if de == "rival" else Vector3(0.17, 0.13, 0.14)
	_vuela.mesh = caja
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.12, 0.32) if de == "rival" else Color(0.36, 0.33, 0.31)
	mat.roughness = 0.6
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.36, 1.0) if de == "rival" else Color(1.0, 0.6, 0.25)
	mat.emission_energy_multiplier = 2.6 if de == "rival" else 0.5
	_vuela.material_override = mat
	_vuela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# un halo, para que se lea en pantalla aunque sea pequeño
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	halo.mesh = q
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.albedo_texture = DimObra.mota()
	hm.albedo_color = Color(0.62, 0.36, 1.0, 0.75) if de == "rival" else Color(1.0, 0.7, 0.4, 0.45)
	hm.disable_fog = true
	halo.material_override = hm
	_vuela.add_child(halo)
	run.game.add_child(_vuela)
	_vuela.global_position = _mano(de)
	_v = {"de": de, "suelta": float(p.lanza), "en": float(p.en), "suelto": false, "p0": Vector3.ZERO, "meta": Vector3.ZERO}

func _mueve_lo_que_vuela(p: Dictionary) -> void:
	if not is_instance_valid(_vuela):
		return
	var de := String(_v.de)
	var t := _reloj_de(de)
	if not _v.suelto:
		_vuela.global_position = _mano(de)
		if t < float(_v.suelta):
			return
		_v.suelto = true
		_v.p0 = _vuela.global_position
		# al pecho del otro, donde esté al soltarlo: si se aparta, pasa de largo
		_v.meta = d._mio() + Vector3.UP * 1.25 if de == "rival" else d.rival.hueso("spine_03")
	var u := (t - float(_v.suelta)) / maxf(float(_v.en) - float(_v.suelta), 0.05)
	var p0: Vector3 = _v.p0
	var meta: Vector3 = _v.meta
	_vuela.global_position = p0 + (meta - p0) * u + Vector3.UP * sin(PI * clampf(u, 0.0, 1.0)) * 0.14
	_vuela.rotation += Vector3(0.31, 0.47, 0.19)
	var esquivada: bool = de == "rival" and d._bien
	if u >= 1.0 and not esquivada or u > 2.6:
		_vuela.queue_free()
