class_name Nitro
extends Node3D
## NITRO: la salida disparada (arrancada, o salida del derrape) contada como en anime. Cargando: aura en el cuerpo y piedras que
## levitan. Golpe: el suelo revienta (Pisoton) y la lente se abre. Salida: estelas finas desde manos y pies, chispas, rayos que
## saltan alrededor y líneas de velocidad. La cámara (CameraRig) lee de aquí el empujón (`k`, `d`) y el derrape (`giro`).

const EMPUJA := 0.40                     # s de la arrancada en que el pie empuja
const CAMARA := 1.0
const RAYAS := 0.62
const ESTELA := 1.0
const VIVE := 0.46                       # s que tarda en apagarse cada trozo de estela
const AZUL := Color(0.10, 0.48, 1.0)
const ORO := Color(1.0, 0.72, 0.08)
const PUNTAS := ["hl", "hr", "fl", "fr"]

var player: PlayerController
var rig: BodyRig
var t := 9.0
var k := 0.0                             # 0..1: cuánto empuja la cámara
var d := Vector3.ZERO
var giro := 0.0                          # 0..1: plano bajo del cambio de sentido
var lado := 0.0
var color := AZUL
var game_suelo := Callable()             # qué suelo pisa (Suciedad.superficie)
var _n := [0, 0]
var camara: CameraRig
var cara := 0.0                          # 0..1: la cara, dentro de la misma vuelta de cámara que acaba detrás (CameraRig)
var _cara_t := 9.0
var _cara_ts := 0.0
const CARA_SIGUE := 0.30                 # s de cara desde que dispara
const CINE_DURA := 1.00                  # s reales que tarda la cámara en dar 180° mirándolo a la cara
const COMBO_BUENO := 1500.0               # puntos de combo en que aparecen las estelas (azules)
const COMBO_GRANDE := 5000.0              # y en que ya van doradas y a tope
const CINE_DESDE := 0.40                 # empieza cuando el cuerpo lleva esta parte de la carga (ya enseña la cara)
var cine := {}                           # {p: Pivote o Arrancada, n, desde, ts, q: s reales que quedan}: el juego espera a la cámara
var combo: ComboSystem                    # Game: con un combo bueno las estelas siguen encendidas
var racha := 0.0                         # 0 sin combo .. 1 combo de los buenos
var con_cine := false                    # Game: aquí se puede ralentizar (en competitivo no)
var _sale_n := 0
var _giro_n := 0
var _rastro := {}                        # punta -> [[sitio, edad], ...]
var _malla: MeshInstance3D
var _im := ImmediateMesh.new()
var _luces: Array[OmniLight3D] = []
var _rayas: ColorRect
var _pisa := Pisoton.new()
var _chispazo: Node3D = preload("res://scripts/fx/chispazo.gd").new()
var _mano_n := false
var _aura: ShaderMaterial
var _cuerpo: Array[GeometryInstance3D] = []
var _au := 0.0
var _arcos := []                          # rayos: [de qué punta, puntos sueltos, cuándo cambia]
var _calienta := 12                      # fotogramas con las luces y las rayas puestas al cargar: así no hay tirón la primera vez

func setup(p: PlayerController, r: BodyRig) -> void:
	player = p
	rig = r
	top_level = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/estela.gdshader")
	_malla = MeshInstance3D.new()
	_malla.mesh = _im
	_malla.material_override = m
	_malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malla.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(_malla)
	add_child(_pisa)
	add_child(_chispazo)
	_aura = ShaderMaterial.new()
	_aura.shader = preload("res://shaders/aura_impulso.gdshader")
	for i in 2:
		var l := OmniLight3D.new()
		l.omni_range = 6.0
		l.omni_attenuation = 1.1
		l.light_specular = 1.6
		l.shadow_enabled = false
		l.light_energy = 0.01
		add_child(l)
		_luces.append(l)
	var capa := CanvasLayer.new()
	capa.layer = 0
	add_child(capa)
	_rayas = ColorRect.new()
	_rayas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rayas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mr := ShaderMaterial.new()
	mr.shader = preload("res://shaders/rayas.gdshader")
	_rayas.material = mr
	capa.add_child(_rayas)

func _dispara(hacia: Vector3, c: Color, rompe := true) -> void:
	t = 0.0
	d = hacia
	color = c
	if _arco_t <= 0.0: _rastro.clear()          # (saliendo del derrape, el arco sigue y se estira hacia la salida)
	if CameraDirector.fx() > 0.05 and player.poderes.pisada and camara: camara.director.golpe(0.55)
	if player.poderes.lanza:
		player.momentum = 1.0
	if player.poderes.pisada and rompe:            # el suelo solo se rompe en los cambios de dirección
		_hunde()

## El pie que empuja hunde el suelo y levanta chispas (en agua, colchonetas y goma no)
func _hunde() -> void:
	var fx := CameraDirector.fx()
	if fx < 0.05 or player.state != PlayerController.State.GROUND: return
	var a := rig.limb_end("fl")
	var b := rig.limb_end("fr")
	var q := a if a.y < b.y - 0.02 or (absf(a.y - b.y) <= 0.02 and (a - b).dot(d) < 0.0) else b
	var h := player.sensor.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.5)
	if h.is_empty() or (h.normal as Vector3).y < 0.8: return
	var s: String = game_suelo.call() if game_suelo.is_valid() else "hormigon"
	if s == "limpia": return
	_pisa.golpe(h.position, h.normal, d, color, Suciedad.SUPERFICIE.get(s, Suciedad.SUPERFICIE.hormigon)[1], clampf(fx, 0.0, 1.0), player.poderes.huella)

var _golpes := 0
var _empujes := 0
var _arco_t := 0.0                       # lo que queda encendido el arco del derrape
func _cae() -> void:
	var q := player.global_position
	var h := player.sensor.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.6)
	if h.is_empty(): return
	var s: String = game_suelo.call() if game_suelo.is_valid() else "hormigon"
	var heroe: bool = player.state == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe"
	_pisa.chato = 0.32 if heroe else 1.0
	_pisa.golpe(h.position, h.normal, player.facing, AZUL, Suciedad.SUPERFICIE.get(s, Suciedad.SUPERFICIE.hormigon)[1], 1.0, 2.5 if heroe else 2.1)

func _process(dt: float) -> void:
	if player == null or rig == null: return
	var ar := player.arrancada
	var pi := player.pivote
	if ar.activo and ar.n != int(_n[0]) and ar.t >= EMPUJA + ar.retraso():
		_n[0] = ar.n
		_dispara(ar.d, AZUL)
	elif pi.activo and pi.derrape and pi.n != int(_n[1]) and pi.t >= pi.ts:
		_n[1] = pi.n
		_dispara(pi.d1, ORO)
	if player.empuje.n != _empujes:                            # sideflip que ha empujado en el muro: cae y sale disparado
		_empujes = player.empuje.n
		_dispara(player.empuje.dir, AZUL, false)
		_chispazo.salta(rig.limb_end("fr" if player.empuje.cerca > 0 else "fl"), player.empuje.dir, AZUL, CameraDirector.fx())
	if player.empuje.hecho != _mano_n:                         # y donde la mano se ha apoyado, un chispazo
		_mano_n = player.empuje.hecho
		if _mano_n: _chispazo.salta(player.empuje.punto, player.empuje.dir, AZUL, 0.6 * CameraDirector.fx())
	if player.poderes.golpes != _golpes:                       # Peso de la Montaña: cae y el suelo cede
		_golpes = player.poderes.golpes
		_cae()
	t = minf(t + dt, 9.0)
	var fx := CameraDirector.fx()
	k = smoothstep(0.0, 0.24, t / CAMARA) * (1.0 - smoothstep(0.34, 1.0, t / CAMARA)) * fx
	var g := 1.0 if pi.activo and pi.derrape and pi.t < pi.ts else 0.0
	if g > 0.0:
		lado = pi.lado
		if pi.n != _giro_n:                                       # la cámara acompaña el giro desde el primer instante
			_giro_n = pi.n
			if fx > 0.05 and camara and camara.acompana_giro(pi.d1, pi.ang, pi.ts) and player.poderes.evolucion:      # sin evolucionar, la cámara solo acompaña
				_cara_t = 0.0
				_cara_ts = pi.ts
				_a_cine(pi, pi.n, pi.ts, pi.sitio(pi.ts))
	if ar.activo and ar.n != _sale_n:                             # arranca hacia la cámara: también la rodea, sin ralentizar (de parado manda la respuesta)
		_sale_n = ar.n
		if fx > 0.05 and camara and camara.acompana_giro(ar.d, ar.ang, EMPUJA + ar.retraso()) and player.poderes.evolucion:
			_cara_t = 0.0
			_cara_ts = EMPUJA + ar.retraso()
	_cara_t = minf(_cara_t + dt, 9.0)
	if player.state != PlayerController.State.GROUND: _cara_t = 9.0
	var qc := smoothstep(0.05, 0.26, _cara_t) * (1.0 - smoothstep(_cara_ts + CARA_SIGUE - 0.34, _cara_ts + CARA_SIGUE, _cara_t)) * clampf(fx, 0.0, 1.0)
	cara = lerpf(cara, qc, 1.0 - exp(-14.0 * dt))
	if rig.human and rig.human.mirada: rig.human.mirada.plano = maxf(cara if cara > 0.02 else 0.0, maxf(0.05 * rig.cara_heroe, 0.6 * rig.pie_heroe))      # en la clavada solo los ojos: es la cámara la que se pone delante, sin torcerle el cuello
	_carga(ar, pi, fx, dt)
	giro = lerpf(giro, g * fx, 1.0 - exp(-(9.0 if g > 0.0 else 5.0) * dt))
	_calienta = maxi(_calienta - 1, 0)
	_pinta_rayas(fx)
	_pinta_estela(dt, fx)

func _a_cine(p: RefCounted, n: int, ts: float, donde: Vector3) -> void:
	if not con_cine: return
	var dura := CINE_DURA * clampf(absf(float(camara._vuelta.da)) / PI, 0.5, 1.2)
	if camara.acompana_cine(ts * CINE_DESDE, dura, donde):
		cine = {"p": p, "n": n, "desde": ts * CINE_DESDE, "ts": ts, "q": dura}

## A qué velocidad debe ir el juego para que salga justo cuando la cámara llega detrás (1 = normal)
func ritmo(real_dt: float) -> float:
	if cine.is_empty(): return 1.0
	var p: RefCounted = cine.p
	var falta := float(cine.ts) - float(p.t)
	if not p.activo or p.n != int(cine.n) or player.state != PlayerController.State.GROUND or camara.manual_timer <= 0.0:
		cine = {}
		camara.suelta_cine()
		return 1.0
	if falta <= 0.012:
		cine = {}
		return 1.0
	if float(p.t) < float(cine.desde): return 1.0
	cine.q = maxf(float(cine.q) - real_dt, 0.0)
	return clampf(falta / maxf(float(cine.q), 0.016), 0.16, 1.0)

func _pinta_rayas(fx: float) -> void:
	if not player.poderes.estela and _calienta == 0:
		_rayas.visible = false
		return
	var f := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(RAYAS * 0.55, RAYAS, t)) * fx
	_rayas.visible = f > 0.01 or _calienta > 0
	if _rayas.visible:
		var m := _rayas.material as ShaderMaterial
		m.set_shader_parameter("fuerza", f)
		m.set_shader_parameter("t", t)
		m.set_shader_parameter("tinte", color.lerp(Color.WHITE, 0.45))

func _pinta_estela(dt: float, fx: float) -> void:
	for c: String in _rastro:
		var a: Array = _rastro[c]
		for q: Array in a: q[1] = float(q[1]) + dt
		while not a.is_empty() and float(a[0][1]) > VIVE: a.pop_front()
	var pts := float(combo.current_value()) if combo and combo.active else 0.0
	racha = move_toward(racha, 0.0 if pts < COMBO_BUENO else lerpf(0.65, 1.0, smoothstep(COMBO_BUENO, COMBO_GRANDE, pts)), dt / 0.4)
	if racha > 0.0 and t > ESTELA * player.poderes.brasa and _arco_t <= 0.0:
		color = color.lerp(AZUL.lerp(ORO, smoothstep(COMBO_BUENO * 1.5, COMBO_GRANDE, pts)), 1.0 - exp(-5.0 * dt))
	var sale := player.poderes.estela and (t < ESTELA * player.poderes.brasa or racha > 0.02) and fx > 0.05 and player.velocity.length() > 1.2 and not player.state in [PlayerController.State.CRASH, PlayerController.State.SWIM]
	if sale:
		for c: String in PUNTAS + ["pe"]:
			if not _rastro.has(c): _rastro[c] = []
			var p := _punta(c)
			(_rastro[c] as Array).append([p, 0.0])
	_im.clear_surfaces()
	# derrapando: la mano y el pie que barren dejan un arco de energía alrededor del cuerpo
	var pi := player.pivote
	_arco_t = maxf(_arco_t - dt, 0.0)
	if player.poderes.estela and fx > 0.05 and pi.activo and pi.derrape and pi.t > 0.10 and pi.t < pi.ts:
		_arco_t = VIVE
		color = ORO
		for c: String in (["hr", "fr"] if pi.lado > 0.0 else ["hl", "fl"]):
			if not _rastro.has(c): _rastro[c] = []
			(_rastro[c] as Array).append([_punta(c), 0.0])
	var viva := false
	for c: String in _rastro: viva = viva or (_rastro[c] as Array).size() > 2
	var brilla := maxf(1.0 - smoothstep(ESTELA * 0.7 * player.poderes.brasa, ESTELA * player.poderes.brasa + VIVE * 0.8, t), maxf(smoothstep(0.0, VIVE, _arco_t) * 0.9, racha)) * minf(fx, 1.2)
	for i in 2:
		var l := _luces[i]
		l.visible = (viva and brilla > 0.01) or _calienta > 0
		if not (viva and l.visible): continue
		var pe: Array = _rastro.get("pe", [])
		if pe.is_empty(): pe = _rastro.get("fr" if pi.lado > 0.0 else "fl", [[player.global_position, 0.0]])
		if pe.is_empty(): pe = [[player.global_position, 0.0]]          # una va con el cuerpo; la otra, medio metro atrás por donde ha pasado
		var q: Vector3 = pe[pe.size() - 1][0] if i == 0 else pe[pe.size() / 3][0]
		l.global_position = Vector3(q.x, player.global_position.y + 0.55, q.z) - d * 0.35
		l.light_color = color
		l.light_energy = (1.7 if i == 0 else 1.2) * brilla
	if not viva: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ojo := cam.global_position
	for c: String in PUNTAS:
		_cinta(_rastro.get(c, []), 0.115 if c.begins_with("h") else 0.135, ojo, brilla, 1.0, false)
	_pinta_arcos(dt, ojo, brilla)

## Cogiendo impulso (arrancada o derrape): el aura prende y las piedras se despegan del suelo; después del golpe se apaga despacio
func _carga(ar: Arrancada, pi: Pivote, fx: float, dt: float) -> void:
	var w := 0.0
	var hacia := d
	var c := AZUL
	if ar.activo and ar.n != int(_n[0]):
		w = clampf(ar.t / (EMPUJA + ar.retraso()), 0.0, 1.0)
		hacia = ar.d
	elif pi.activo and pi.derrape and pi.t < pi.ts:
		w = clampf(pi.t / maxf(pi.ts, 0.01), 0.0, 1.0)
		hacia = pi.d1
		c = ORO
	if w > 0.0 and fx > 0.05 and player.poderes.pisada and player.state == PlayerController.State.GROUND:
		var q := player.global_position
		var h := player.sensor.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.4)
		var s: String = game_suelo.call() if game_suelo.is_valid() else "hormigon"
		if not h.is_empty() and s != "limpia":
			_pisa.prepara(h.position, h.normal, hacia, Suciedad.SUPERFICIE.get(s, Suciedad.SUPERFICIE.hormigon)[1], smoothstep(0.15, 1.0, w))
	var quiere := 0.0
	if player.poderes.estela and fx > 0.05:
		quiere = maxf(smoothstep(0.25, 1.0, w) * 0.75, (1.0 - smoothstep(0.35, ESTELA * player.poderes.brasa, t)))
	_au = move_toward(_au, quiere, dt * (9.0 if quiere > _au else 3.0))
	var ve := _au > 0.01 or _calienta > 0
	if ve:
		if w > 0.0 and t > ESTELA: color = c
		_aura.set_shader_parameter("tinte", color)
		if rig.human:
			var sk: Skeleton3D = rig.human.skeleton
			var hd := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
			_aura.set_shader_parameter("cabeza", hd.origin + (hd.basis.orthonormalized() * sk.get_bone_global_rest(sk.find_bone("Head")).basis.orthonormalized().inverse()) * Vector3(0.0, 0.06, 0.04))
		_aura.set_shader_parameter("fuerza", _au * minf(fx, 1.0))
	if ve and _cuerpo.is_empty() and rig.human and rig.human.skeleton:
		for g: Node in rig.human.skeleton.find_children("*", "MeshInstance3D", true, false):
			var m := g as MeshInstance3D
			if m.visible and m.mesh and m.mesh.get_aabb().get_longest_axis_size() > 0.24 and m.material_overlay == null:
				m.material_overlay = _aura
				_cuerpo.append(m)
	elif not ve and not _cuerpo.is_empty():
		for m in _cuerpo:
			if is_instance_valid(m) and m.material_overlay == _aura: m.material_overlay = null
		_cuerpo.clear()

## Rayos que saltan del cuerpo hacia atrás: zigzag nuevo cada tres o cuatro fotogramas
func _pinta_arcos(dt: float, ojo: Vector3, brilla: float) -> void:
	if t > 0.75: return
	if _arcos.is_empty():
		for i in 4: _arcos.append([PUNTAS[i], [], 0.0])
	for a: Array in _arcos:
		a[2] = float(a[2]) - dt
		if float(a[2]) <= 0.0:
			a[2] = randf_range(0.04, 0.09)
			a[0] = PUNTAS[randi() % 4]
			var fin := -d * randf_range(0.5, 1.1) + Vector3(randf_range(-0.45, 0.45), randf_range(-0.25, 0.5), randf_range(-0.45, 0.45))
			var pts := []
			for j in 7:
				var u := j / 6.0
				var am := 0.15 * sin(u * PI)
				pts.append(fin * u + Vector3(randf_range(-am, am), randf_range(-am, am), randf_range(-am, am)))
			a[1] = pts if randf() < 0.75 else []
		if (a[1] as Array).is_empty(): continue
		var de := _punta(a[0])
		var ca := []
		for p: Vector3 in a[1]: ca.append([de + p, 0.0])
		_tira(ca, 0.020, ojo, brilla, 1.0, false, true)

## De dónde nace cada estela: de la mano y del pie que se ven (la malla), no del esqueleto de cálculo
const HUESO := {"hl": "hand_l", "hr": "hand_r", "fl": "foot_l", "fr": "foot_r"}
func _punta(c: String) -> Vector3:
	if c == "pe": return (rig.joints.spine as Node3D).global_position
	var sk: Skeleton3D = rig.human.skeleton if rig.human else null
	var i := sk.find_bone(HUESO[c]) if sk else -1
	return (sk.global_transform * sk.get_bone_global_pose(i)).origin if i >= 0 else rig.limb_end(c)

## La misma línea, curva: tres puntos entre cada dos fotogramas (Catmull-Rom)
func _curva(a: Array) -> Array:
	var r := []
	for i in a.size() - 1:
		var p0: Vector3 = a[maxi(i - 1, 0)][0]
		var p1: Vector3 = a[i][0]
		var p2: Vector3 = a[i + 1][0]
		var p3: Vector3 = a[mini(i + 2, a.size() - 1)][0]
		for j in 3:
			var u := j / 3.0
			r.append([p1.cubic_interpolate(p2, p0, p3, u), lerpf(float(a[i][1]), float(a[i + 1][1]), u)])
	r.append(a[a.size() - 1])
	return r

func _cinta(a: Array, ancho: float, ojo: Vector3, alfa: float, nucleo: float, suelo: bool, lisa := false) -> void:
	if a.size() > 2: _tira(_curva(a), ancho, ojo, alfa, nucleo, suelo, lisa)

func _tira(a: Array, ancho: float, ojo: Vector3, alfa: float, nucleo: float, suelo: bool, lisa: bool) -> void:
	var largo := 0.0
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in a.size():
		var p: Vector3 = a[i][0]
		var tg := (a[mini(i + 1, a.size() - 1)][0] as Vector3) - (a[maxi(i - 1, 0)][0] as Vector3)
		if tg.length() < 0.001: tg = d
		if i > 0: largo += (a[i][0] as Vector3).distance_to(a[i - 1][0])
		var n := Vector3.UP if suelo else ojo - p
		if suelo: p.y = player.global_position.y + 0.025
		var la := tg.cross(n).normalized()
		var v := 1.0 - float(a[i][1]) / VIVE
		var punta := minf(float(a.size() - 1 - i) / 9.0, 1.0) if suelo else 1.0
		# pincelada: nace fina en la mano, se ensancha enseguida y termina en punta
		var w := ancho if suelo or lisa else ancho * minf(0.30 + float(a.size() - 1 - i) / 7.0, 1.0) * pow(maxf(v, 0.0), 0.55)
		if lisa and not suelo: w *= 1.0 - 0.8 * float(i) / a.size()
		for s in 2:
			_im.surface_set_color(Color(color, alfa * (v * v if suelo else v) * punta))
			_im.surface_set_uv(Vector2(largo, float(s)))
			_im.surface_set_uv2(Vector2(nucleo, 1.0 if lisa else 0.0))
			_im.surface_add_vertex(p + la * w * (1.0 if s == 0 else -1.0))
	_im.surface_end()
