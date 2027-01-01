class_name Companero
extends Node3D
## SEBAS, EL COMPAÑERO. Va contigo sin estorbar: no choca con nada ni contigo, no se pierde y no se queda atrás.
## Hace tu mismo recorrido unos pasos por detrás (cada salto, cada apoyo, cada voltereta que tú has hecho, los hace él después,
## porque lo que repite son tus propios movimientos); cuando te paras, se para a tu lado. En las caídas largas baja a tu lado.
## Es otro atleta entero, con su ropa y su barba, pero no tiene física propia: por eso nunca se atasca.

const DETRAS := 1.9                      # metros de camino que deja entre los dos
const ESPERA := 0.55                     # segundos por detrás, como poco
const SEPARA := 1.25                     # corriendo a tu lado, a esta distancia
const ATRAS := -0.15                     # y un palmo por delante: se le ve, no se queda en la espalda de la cámara
const AL_LADO := 2.3                     # en caída libre, a esta distancia
const GUARDA := 7.0                      # segundos de camino que recuerda
var jugador: PlayerController
var rig_j: BodyRig
var cuerpo: PlayerController
var rig: BodyRig
var rotulo: Label3D
var mirada: AtletaMirada
var escondido := false                   # una escena lo quiere fuera de plano (está, pero no se dibuja)
var en_escena := false                   # lo dirige una escena de película
var cuadros: Array = []                  # lo que ha hecho el jugador: {t, s, p, r, pv, b, j, h, g}
var _nombres: Array = []
var _reloj := 0.0
var _tau := 0.0                          # el instante del camino por el que va Sebas
var _k := 0
var _dx := SEPARA                        # a qué lado va (metros a tu derecha)
var _quiere := SEPARA
var _sitio := true
var _cae := 0.0
var _lado := 0.0                         # 0: detrás, por tu camino · 1: a tu lado (cayendo)
var _reposo := {}                        # la postura de estar de pie, parado
var _para := 0.0                         # cuánto va ya en esa postura
var _quieto_t := 0.0
var _antes := Vector3.INF

## El modelo de Sebas. En la aplicación viene dentro; en la web va en un paquete aparte (sebas_movil.pck o sebas_pc.pck)
## que se baja la primera vez que se entra en una misión con él. Lo cargado se guarda aquí y el fichero se borra.
static var _vivo := []
const LUZ_CAMARA := 2             # CameraRig.CAPA_ATLETA
const CAPA := 1 << 10            # capa de dibujo del compañero (la del jugador es HumanModel.CHAR_LAYER)
const PIEZAS := ["atleta.glb", "arrugas.png", "camiseta_m.png", "camiseta_n.png", "camiseta_roto.png", "camiseta_tierra.png", "dientes.png", "dientes_h.png",
	"habla.png", "joyas/collar.res", "joyas/pulsera.res", "labio.png", "labio_n.png", "logo_ros.png", "logo_ros_h.png", "musculos.png", "ojo.png",
	"pantalon_m.png", "pantalon_n.png", "pantalon_roto.png", "pantalon_tierra.png", "piel.jpg", "piel_m.png", "piel_n.jpg", "poros.png", "punto_d.png", "risa.png",
	"rostro.jpg", "rostro_ao.jpg", "rostro_n.jpg", "sarga_d.png", "shaders/atleta_carne.gdshader", "shaders/atleta_dientes.gdshader",
	"shaders/atleta_hilo.gdshader", "shaders/atleta_jiron.gdshader", "shaders/atleta_joya.gdshader", "shaders/atleta_ojo.gdshader",
	"shaders/atleta_pelo.gdshader", "shaders/atleta_pestana.gdshader", "shaders/atleta_piel.gdshader", "shaders/atleta_tela.gdshader", "zapatilla.jpg",
	"zapatilla_m.jpg", "zapatilla_n.jpg"]

## Antes de bajar otra región grande: suelta el modelo (en el navegador la memoria es justa). Al volver a una misión suya se baja de nuevo.
static func suelta() -> void:
	_vivo.clear()

static func listo() -> bool:
	return ResourceLoader.exists(HumanModel.SEBAS) and (not OS.has_feature("web") or not _vivo.is_empty())

## Antes de entrar en una misión: deja a Sebas listo y luego llama a «sigue». Si la descarga falla se juega igual, con el atleta de todos.
static func con_sebas(ui: Node, sigue: Callable) -> void:
	# quien ya lleva cargado su archivo privado (el mismo modelo) no necesita bajarlo otra vez: Sebas sale de ahí
	if not listo() and OS.has_feature("web") and not (MiPersonaje.puesto() and MiPersonaje.pro()):
		if await RuinasPaquete.traer_extra(ui, "sebas", "SEBAS", HumanModel.SEBAS):
			var d := HumanModel.SEBAS.get_base_dir() + "/"
			for f: String in PIEZAS:
				_vivo.append(load(d + f))
			if _vivo.has(null):                # paquete incompleto: mejor el atleta de todos que un Sebas a medias
				_vivo.clear()
		if FileAccess.file_exists("/tmp/sebas.pck"):
			DirAccess.remove_absolute("/tmp/sebas.pck")
	sigue.call()

func monta(game: Node) -> void:
	jugador = game.player
	rig_j = game.rig
	process_priority = 110                 # después de que el cuerpo del jugador haya acabado su postura
	var cara: AtletaMirada = AtletaMirada.mio
	var mando := InputRouter.new()
	mando.name = "MandoSebas"
	add_child(mando)
	mando.enabled = false
	cuerpo = PlayerController.new()
	cuerpo.name = "Sebas"
	add_child(cuerpo)
	cuerpo.router = mando
	cuerpo.collision_layer = 0             # no es un cuerpo: ni empuja ni tropieza
	cuerpo.collision_mask = 0
	cuerpo.set_physics_process(false)
	cuerpo.set_process(false)
	rig = BodyRig.new()
	rig.name = "CuerpoSebas"
	cuerpo.add_child(rig)
	var antes := HumanModel.modelo         # Sebas lleva su propio modelo (el de Sebastián, publicado con su permiso)
	if listo():
		HumanModel.modelo = HumanModel.SEBAS
	rig.setup(cuerpo)
	HumanModel.modelo = antes
	rig.set_process(false)
	rig.set_physics_process(false)
	if rig.human:
		# sus luces de estudio (relleno y contraluz) son sólo suyas: en otra capa, para que no se sumen a las del jugador
		# ni le falten cuando el jugador se aleja (sin ellas el lado en sombra de la cabeza y la nuca se quedan negros)
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			if m.layers & HumanModel.CHAR_LAYER: m.layers = (m.layers & ~HumanModel.CHAR_LAYER) | CAPA
			m.layers |= LUZ_CAMARA          # y la luz de personaje de la cámara también le alumbra la cara, como al jugador
		for l in [rig.human._fill, rig.human._rim]:
			if l: (l as OmniLight3D).light_cull_mask = CAPA
		mirada = rig.human.mirada
		# su collar y su pulsera: al jugador se los pone su cuerpo al moverse; el de Sebas no se mueve solo (copia al jugador)
		if rig.human.pro and rig.joyas == null:
			rig.joyas = Joyas.new(rig.human)
			rig.add_child(rig.joyas)
		if not rig.human.mio:
			# Si su modelo no ha llegado (en la web va en un paquete aparte y la descarga puede fallar), es el atleta de todos
			# con otra ropa y el pelo negro. Con él cargado, Sebas es él tal cual, sin retocar nada.
			rig.human.apply_outfit({"top": Color(2.9, 2.85, 2.7), "bottom": Color(0.62, 0.66, 0.78), "shoes": Color(1.0, 1.0, 1.0)})
			if rig.human.mat_pelo:
				rig.human.mat_pelo.set_shader_parameter("raiz", Color(0.030, 0.029, 0.033))
				rig.human.mat_pelo.set_shader_parameter("punta", Color(0.150, 0.147, 0.160))
	AtletaMirada.mio = cara                # la cara «del jugador» sigue siendo la del jugador
	_nombres = rig_j.joints.keys()
	rotulo = Label3D.new()
	rotulo.text = "SEBAS"
	rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rotulo.fixed_size = true
	rotulo.pixel_size = 0.0009
	rotulo.font_size = 28
	rotulo.outline_size = 6
	rotulo.outline_modulate = Color(0.02, 0.05, 0.12, 0.9)
	rotulo.modulate = Color(0.55, 0.85, 1.0, 0.85)
	rotulo.position = Vector3(0, 2.0, 0)
	cuerpo.add_child(rotulo)
	_coloca_al_lado()

## Habla (mueve la boca): lo llaman los diálogos cuando la frase es suya
func decir(texto: String, dura: float) -> void:
	if is_instance_valid(mirada):
		mirada.decir(texto, dura)

func _toma() -> Dictionary:
	var js: Array[Transform3D] = []
	for n in _nombres:
		js.append((rig_j.joints[n] as Node3D).transform)
	var hs: Array[Transform3D] = []
	if rig_j.human and rig_j.human.skeleton:
		var sk: Skeleton3D = rig_j.human.skeleton
		for i in sk.get_bone_count():
			hs.append(sk.get_bone_pose(i))
	return {"h": hs, "t": _reloj, "s": 0.0, "p": jugador.global_transform, "r": rig_j.transform, "pv": rig_j.pivot.transform,
		"b": rig_j.body.transform, "j": js, "g": rig_j.grab_w}

func _mezcla(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a
	var js: Array[Transform3D] = []
	for k in a.j.size():
		js.append((a.j[k] as Transform3D).interpolate_with(b.j[k], w))
	var hs: Array[Transform3D] = []
	if a.h.size() == b.h.size():
		for k in a.h.size():
			hs.append((a.h[k] as Transform3D).interpolate_with(b.h[k], w))
	return {"h": hs, "t": lerpf(a.t, b.t, w), "s": lerpf(a.s, b.s, w), "p": (a.p as Transform3D).interpolate_with(b.p, w), "r": (a.r as Transform3D).interpolate_with(b.r, w),
		"pv": (a.pv as Transform3D).interpolate_with(b.pv, w), "b": (a.b as Transform3D).interpolate_with(b.b, w), "j": js, "g": lerpf(a.g, b.g, w)}

func _en(t: float) -> Dictionary:
	var lo := 0
	var hi := cuadros.size() - 1
	while hi - lo > 1:
		var m := (lo + hi) / 2
		if float(cuadros[m].t) <= t:
			lo = m
		else:
			hi = m
	var a: Dictionary = cuadros[lo]
	var b: Dictionary = cuadros[hi]
	var tramo := float(b.t) - float(a.t)
	return _mezcla(a, b, 0.0 if tramo <= 0.0 else clampf((t - float(a.t)) / tramo, 0.0, 1.0))

## Parado a tu lado te mira a la cara (y la cabeza se vuelve un poco); en marcha, al frente. Nunca a la cámara: no es
## quien juega. Si una escena le ha puesto otro sitio al que mirar, se respeta.
var _mi_sitio: Variant = null
func _mira_al_jugador(p: Vector3, yo: Vector3) -> void:
	if not is_instance_valid(mirada): return
	mirada.a_camara = false
	mirada.vuelta = 0.5
	if mirada.sitio != null and (_mi_sitio == null or not (mirada.sitio as Vector3).is_equal_approx(_mi_sitio)): return
	var d := Vector2(p.x - yo.x, p.z - yo.z).length()
	_mi_sitio = p + Vector3.UP * 1.66 if _para > 0.5 and d > 0.5 and d < 7.0 and absf(p.y - yo.y) < 1.2 else null
	mirada.sitio = _mi_sitio

func _pon(f: Dictionary, sitio: Transform3D) -> void:
	cuerpo.global_transform = sitio
	rig.transform = f.r
	rig.pivot.transform = f.pv
	rig.body.transform = f.b
	for k in _nombres.size():
		(rig.joints[_nombres[k]] as Node3D).transform = f.j[k]
	if rig.skin_body:
		rig.skin_body.sync()
	if rig.human:
		var sk: Skeleton3D = rig.human.skeleton
		if sk and (f.h as Array).size() == sk.get_bone_count():
			for i in f.h.size():
				sk.set_bone_pose(i, f.h[i])
			# con otro cuerpo que el jugador (otro cuello, otros hombros) copia sus giros pero conserva sus propias medidas:
			# con las del jugador se le estiraba el cuello y se le abrían los brazos
			if rig.human.dir != rig_j.human.dir or rig.human.mio != rig_j.human.mio:
				rig.human._huesos_a_medida()
		else:
			rig.human.sync(float(f.g))

## Recién llegado (o tras reaparecer el jugador): a su derecha, de pie
func _coloca_al_lado() -> void:
	cuadros.clear()
	_k = 0
	_reloj = 0.0
	_tau = 0.0
	_antes = jugador.global_position
	var f := _toma()
	cuadros.append(f)
	if _reposo.is_empty():
		_reposo = f
	var x := jugador.global_transform
	x.origin += x.basis.x * SEPARA + x.basis.z * 0.3
	_pon(_reposo, x)
	_para = 1.0
	_lado = 1.0

## ¿Hay suelo y sitio a ese lado del jugador (dx metros a su derecha), ahora mismo?
func _cabe(dx: float) -> bool:
	var x := jugador.global_transform
	var esp := jugador.get_world_3d().direct_space_state
	var pie := x.origin + x.basis.x * dx + x.basis.z * ATRAS
	var q := PhysicsRayQueryParameters3D.create(pie + Vector3.UP * 0.9, pie + Vector3.DOWN * 0.55, 1)
	var r := esp.intersect_ray(q)
	if r.is_empty() or absf((r.position as Vector3).y - x.origin.y) > 0.35:
		return false                                         # ahí no hay suelo a su altura
	var q2 := PhysicsRayQueryParameters3D.create(x.origin + Vector3.UP * 1.0, pie + Vector3.UP * 1.0, 1)
	return esp.intersect_ray(q2).is_empty()                  # ni una pared en medio

## ACTUACIÓN de escena (hablar, gesticular, reaccionar...): ver scripts/player/actuacion.gd. Mientras actúa no te imita.
## Sin `sitio` actúa donde está; `mira` es hacia dónde queda de frente.
var acto := Actuacion.new()
func actua(clip: String, sitio: Variant = null, mira: Variant = null, mezcla := 0.35, bucle: Variant = null) -> bool:
	if sitio == null and not acto.activa(): sitio = cuerpo.global_position
	if mira == null and not acto.activa() and is_instance_valid(jugador): mira = jugador.global_position - cuerpo.global_position
	return acto.pon(clip, sitio, mira, mezcla, bucle)

## `cayendo`: va en caída libre (entonces baja a tu lado, separado)
var _tras_caer := 0.0
func vive(dt: float, cayendo: bool) -> void:
	if not is_instance_valid(jugador):
		return
	var p := jugador.global_position
	if _antes != Vector3.INF and p.distance_to(_antes) > 5.0:       # el jugador ha reaparecido en otro sitio
		_coloca_al_lado()
		return
	if acto.activa() and not _reposo.is_empty():      # una escena le ha pedido actuar: deja de imitarte y hace su papel donde le toca
		acto.avanza(dt)
		_antes = p
		_pon(_reposo, Transform3D(cuerpo.global_transform.basis, acto.sitio_ahora()))
		if rig.human and rig.human.skeleton:
			acto.aplica(rig.human.skeleton)
			rig.human.acto = acto      # para que el pulido sepa qué gesto es (los de hombros y los de cabeza no se calman)
			rig.human.pule_acto(true)      # dedos, antebrazos, muñecas, hombros y cabeza, igual que en el jugador
			rig.human.acto = null
		if not acto.activa(): _coloca_al_lado()      # ha terminado: vuelve a tu lado
		return
	_reloj += dt
	var f := _toma()
	f.s = float(cuadros[cuadros.size() - 1].s) + p.distance_to(_antes)
	_antes = p
	cuadros.append(f)
	# la postura de parado: la del jugador cuando lleva un momento quieto en el suelo
	var en_suelo := jugador.state == PlayerController.State.GROUND
	var parado := en_suelo and jugador.velocity.length() < 0.15
	_quieto_t = _quieto_t + dt if parado else 0.0
	if _quieto_t > 0.7 and _quieto_t < 0.7 + dt * 1.5:
		_reposo = f
	while cuadros.size() > 4 and float(cuadros[1].t) < minf(_tau, _reloj - GUARDA) - 0.2:
		cuadros.pop_front()
		_k = maxi(_k - 1, 0)
	# ¿a tu lado o detrás? A tu lado siempre que haya suelo y sitio (primero a la derecha, si no a la izquierda);
	# en lo estrecho (un pilar, una viga) se pone detrás y hace tu mismo camino
	if en_suelo and not cayendo:
		var dcha := _cabe(SEPARA)
		var izda := _cabe(-SEPARA)
		if dcha and (_dx >= 0.0 or not izda):
			_quiere = SEPARA
		elif izda:
			_quiere = -SEPARA
		_sitio = dcha or izda
	_tras_caer = 1.6 if cayendo else maxf(_tras_caer - dt, 0.0)       # recién caído sigue a tu lado: no vuelve atrás en el tiempo
	var al_lado := cayendo or _sitio or _tras_caer > 0.0
	_lado = move_toward(_lado, 1.0 if al_lado else 0.0, dt * (1.6 if al_lado else 2.4))
	_cae = move_toward(_cae, 1.0 if cayendo else 0.0, dt * 1.5)
	_dx = move_toward(_dx, _quiere, dt * 3.5)
	# detrás: hasta dónde puede llegar ya (el último instante en que tú ibas DETRAS metros y ESPERA segundos por delante)
	var s_ya := float(f.s)
	while _k + 1 < cuadros.size() - 1 and s_ya - float(cuadros[_k + 1].s) >= DETRAS and _reloj - float(cuadros[_k + 1].t) >= ESPERA:
		_k += 1
	var tope := float(cuadros[_k].t)
	var antes_tau := _tau
	_tau = minf(_tau + dt * (1.0 if tope - _tau < 0.35 else 1.7), tope)        # si se ha quedado lejos, aprieta el paso
	_tau = maxf(_tau, _reloj - GUARDA + 0.3)
	var t := lerpf(_tau, _reloj - lerpf(0.10, 0.05, _cae), _lado)
	var c := _en(clampf(t, float(cuadros[0].t), _reloj))
	var x: Transform3D = c.p
	var en_tierra: Vector3 = x.basis.x * _dx + x.basis.z * ATRAS            # a tu lado y medio paso atrás
	x.origin += (en_tierra.lerp(Vector3(AL_LADO * signf(_dx + 0.001), -0.3, -0.5), _cae)) * _lado
	# parado: suelta lo que iba haciendo y se queda de pie, vuelto hacia ti
	var va := (_tau - antes_tau) > dt * 0.2 if _lado < 0.5 else not parado
	_para = move_toward(_para, 0.0 if va else 1.0, dt * (5.0 if va else 2.5))
	if _para > 0.0 and not _reposo.is_empty():
		c = _mezcla(c, _reposo, smoothstep(0.0, 1.0, _para))
		var hacia := p - x.origin
		hacia.y = 0.0
		if hacia.length() > 0.6 and not en_escena:        # en una escena de película no se vuelve entero: lo dirige el director
			var mira := Basis.looking_at(hacia.normalized().lerp(-x.basis.z, 0.45).normalized(), Vector3.UP)
			x.basis = x.basis.orthonormalized().slerp(mira, smoothstep(0.0, 1.0, _para) * 0.9)
	_pon(c, x)
	_mira_al_jugador(p, x.origin)
	# si queda pegado a la cámara (va detrás por un paso estrecho), no se dibuja: no tapa
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(x.origin + Vector3.UP * 1.0)
		if escondido:
			cuerpo.visible = false
		elif cuerpo.visible and d < 1.25:
			cuerpo.visible = false
		elif not cuerpo.visible and d > 1.7:
			cuerpo.visible = true
		rotulo.modulate.a = clampf((d - 4.0) / 3.0, 0.0, 0.85) * clampf((60.0 - d) / 20.0, 0.0, 1.0)
