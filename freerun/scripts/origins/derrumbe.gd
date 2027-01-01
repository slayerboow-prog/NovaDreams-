class_name Derrumbe
extends Node3D
## DERRUMBES CON PESO. Una estructura («vano») se guarda dos veces: entera, en pocas mallas, y partida en
## trozos macizos que solo existen mientras hacen falta. Al ceder pasa por:
##   1. TENSIÓN   crujidos secos: a cada uno se abren las juntas, crecen las grietas y cae polvo. Aún se pisa.
##   2. ROTURA    los tramos se sueltan uno a uno (orden y tiempos fijos) y caen con física real.
##   3. IMPACTO   golpe, polvo, esquirlas y sacudida según la masa, la velocidad y la distancia.
##   4. REPOSO    rebota, rueda y resbala hasta pararse solo; ya quieto es suelo firme, y si otro lo golpea vuelve a moverse; lejos del jugador se funden en pocas mallas.
## Lo que se pisa depende solo del reloj de la rotura, nunca de la simulación: la prueba es siempre igual.
## Una piedra lanzada golpea; en cuanto pierde velocidad ya es maciza para el personaje, que puede pisarla y trepar por ella.
## Si el derrumbe lo deja cubierto, sale empujado hacia arriba hasta quedar de pie encima: nunca se queda dentro.

signal tramo_roto(vano: int, tramo: int)
signal impacto(pos: Vector3, fuerza: float)
signal golpea(empuje: Vector3, fuerza: float)      # una piedra en marcha alcanza al jugador

const CAPA := 16                          # capa propia de los trozos que caen
const DENSIDAD := 2.4                     # toneladas por metro cúbico (piedra)
const CRUJIDOS := [0.0, 0.3, 0.55, 0.76, 0.9]
const LEJOS := 45.0                       # a partir de aquí, menos polvo y sin piedras sueltas
const ALTO := -3.4                        # por encima de aquí, un trozo quieto está encajado, no en el suelo
const FUNDIR_DESDE := 14.0

class Trozo:
	var body: RigidBody3D
	var tramo := 0
	var tipo := ""
	var centro := Vector3.ZERO
	var malla: Array[MeshInstance3D] = []
	var giro := Vector3.ZERO              # cómo se vence en la tensión
	var suelta_en := -1.0                 # segundo de la rotura en que se suelta
	var libre := false
	var firme := false
	var quieto := 0
	var v := Vector3.ZERO
	var golpe_t := -9.0
	var primer_t := -1.0                  # primer golpe: desde ahí se mide cuánto sigue moviéndose
	var primer_p := Vector3.ZERO
	var va: Vano
	var resbala := 0                      # veces que ha vuelto a ceder tras quedarse encajado en alto

class Vano:
	var entero := Node3D.new()
	var trozos: Array[Trozo] = []
	var suelo := {}                       # tramo -> cuerpos que se pisan
	var mats: Array[ShaderMaterial] = []
	var x := 0.0
	var ancho := 1.0
	var t := -1.0                         # reloj de la rotura
	var tension := 1.0
	var crujido := 0
	var abierto := 0.0
	var fundido := false
	var roto := false
	var pila := false
	var alto := ALTO
	var medio := Vector3.ZERO

## Columna: vuelca como un péndulo invertido sobre el canto de su base (lento al principio, y cada vez más deprisa).
class Columna:
	extends Vano
	var eje := Vector3.RIGHT              # giro que la lleva hacia donde cae
	var quicio := Vector3.ZERO            # canto sobre el que gira
	var h := 1.0
	var r := 0.5
	var puente := false                   # true: queda entera, cruzada, y se pisa; false: se parte y los tambores ruedan
	var tope := PI * 0.5                  # ángulo en que toca la otra orilla
	var th := 0.0
	var om := 0.0
	var botes := 0
	var echada := false

var vanos := {}
var jugador: Node3D
var temblor: Callable                     # (fuerza 0..1): sacudida de cámara del juego
var activos := 0
var max_activos := 0
var parada_max := 0.0                     # velocidad más alta con la que un trozo se dio por quieto
var rodado := []                          # [segundos, metros] que se movió cada trozo tras su primer golpe
var _t := 0.0
var _golpe_t := -9.0
var _manchas: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _polvo: Array[CPUParticles3D] = []
var _polvo_t := PackedFloat32Array()
var _esq: Array[CPUParticles3D] = []
var _voz: Array[AudioStreamPlayer3D] = []
var _np := 0
var _ne := 0
var _nv := 0
var _son := {}

func _ready() -> void:
	_rng.seed = 20
	_efectos()

# ------------------------------------------------------------------ montaje

func vano(i: int) -> Vano:
	if not vanos.has(i):
		var n := Vano.new()
		add_child(n.entero)
		vanos[i] = n
	return vanos[i]

## d: {v, s: tramo, k: dovela/suelta/pila, p: puntos del macizo}. piezas: [[malla, material]] en coordenadas de la estructura.
func trozo(d: Dictionary, piezas: Array) -> void:
	var va := vano(int(d.v))
	var tr := Trozo.new()
	tr.tramo = int(d.s)
	tr.tipo = d.k
	var pts := PackedVector3Array()
	for q in d.p:
		pts.append(Vector3(q[0], q[1], q[2]))
	var bb := AABB(pts[0], Vector3.ZERO)
	for q in pts:
		bb = bb.expand(q)
		tr.centro += q / pts.size()
	for k in pts.size():
		pts[k] = (pts[k] - tr.centro) * 0.955       # holgura: no nacen encajados unos en otros
	var b := RigidBody3D.new()
	b.freeze = true
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.collision_layer = 0
	b.collision_mask = 0
	b.mass = maxf(bb.get_volume() * 0.8 * DENSIDAD * 1000.0, 20.0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.5 if tr.tipo == "suelta" else 0.4
	pm.bounce = 0.36 if tr.tipo == "suelta" else 0.14
	b.physics_material_override = pm
	b.linear_damp = 0.02
	b.angular_damp = 0.12
	b.contact_monitor = true
	b.max_contacts_reported = 2
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	b.add_child(cs)
	for pz in piezas:
		var mi := MeshInstance3D.new()
		mi.mesh = pz[0]
		mi.material_override = pz[1]
		mi.position = -tr.centro
		if tr.tipo == "dovela" and not pz[1].has_meta("sombra"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # la sombra la da el macizo
		b.add_child(mi)
		tr.malla.append(mi)
	b.position = tr.centro
	tr.body = b
	b.body_entered.connect(_golpe.bind(tr))
	tr.giro = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.6), _rng.randf_range(-1, 1))
	tr.va = va
	va.trozos.append(tr)

## c: {v, pie, dir, h, r, modo}. baja: cuánto más abajo que el pie está el suelo donde cae. Se llama antes que trozo().
func columna(c: Dictionary, baja := 0.0) -> void:
	var va := Columna.new()
	add_child(va.entero)
	vanos[int(c.v)] = va
	var d := Vector3(c.dir[0], 0, c.dir[2]).normalized()
	va.h = c.h
	va.r = c.r
	va.puente = c.modo == "puente"
	va.eje = Vector3.UP.cross(d)
	va.quicio = Vector3(c.pie[0], c.pie[1], c.pie[2]) + d * va.r
	va.tope = PI * 0.5 + asin(clampf(baja / va.h, -0.5, 0.5))
	va.alto = INF

func pisar(v: int, tramo: int, cuerpo: StaticBody3D) -> void:
	var va := vano(v)
	if not va.suelo.has(tramo):
		va.suelo[tramo] = []
	va.suelo[tramo].append(cuerpo)

## Con todos los trozos puestos: la versión entera (pocas mallas) y los datos del vano.
func cerrar() -> void:
	for i in vanos:
		var va: Vano = vanos[i]
		va.entero.add_child(_fundir(va, true))
		var a := INF
		var b := -INF
		for tr in va.trozos:
			a = minf(a, tr.centro.x)
			b = maxf(b, tr.centro.x)
			va.pila = tr.tipo == "pila"
		va.x = (a + b) * 0.5
		va.ancho = maxf(b - a, 0.5)
		va.medio = Vector3(va.x, -4, 0)
		if va is Columna:
			va.medio = va.quicio + va.eje.cross(Vector3.UP) * va.h * 0.5

## origen: en su sitio, antes de romperse.
func _fundir(va: Vano, origen: bool) -> Node3D:
	var st := {}
	for tr in va.trozos:
		for mi in tr.malla:
			var m: Material = mi.material_override
			if not st.has(m):
				st[m] = SurfaceTool.new()
			st[m].append_from(mi.mesh, 0, Transform3D() if origen else tr.body.transform * mi.transform)
	var n := Node3D.new()
	for m in st:
		var o := MeshInstance3D.new()
		o.mesh = st[m].commit()
		o.material_override = m
		n.add_child(o)
	return n

# ------------------------------------------------------------------ rotura

## El vano empieza a ceder. tension: segundos de aviso. orden: [[tramo, segundo tras el aviso], ...]; lo que no
## esté en la lista aguanta hasta otra llamada.
func ceder(i: int, tension := 1.0, orden := []) -> void:
	if not vanos.has(i):
		return
	var va: Vano = vanos[i]
	if orden.is_empty():
		orden = [[2, 0.0], [1, 0.1], [3, 0.17], [0, 0.34], [4, 0.45]] if not va.pila else [[0, 0.0]]
	if va.t < 0.0:
		va.t = 0.0
		va.tension = tension
		va.entero.visible = false
		var propios := {}
		for tr in va.trozos:
			add_child(tr.body)
			for mi in tr.malla:                       # materiales propios: las grietas crecen solo aquí
				var m: Material = mi.material_override
				if not propios.has(m):
					propios[m] = m.duplicate()
					va.mats.append(propios[m])
				mi.material_override = propios[m]
	if va is Columna:
		return
	for o in orden:
		for tr in va.trozos:
			if tr.tramo == int(o[0]) and tr.suelta_en < 0.0:
				var fino := 0.05 if tr.tipo == "suelta" else (0.045 * float(tr.centro.z > 0.0))
				tr.suelta_en = maxf(va.t, va.tension) + float(o[1]) + fino
		_plazos[[i, int(o[0])]] = maxf(va.t, va.tension) + float(o[1])

var _plazos := {}

func cede(i: int) -> bool:
	return vanos.has(i) and (vanos[i] as Vano).t >= 0.0

func _physics_process(dt: float) -> void:
	_t += dt
	activos = 0
	var pendientes := 0
	for i in vanos:
		var va: Vano = vanos[i]
		if va.t < 0.0 or va.fundido:
			continue
		va.t += dt
		if va is Columna:
			_volcar(i, va, dt)
		else:
			_tensar(i, va)
		for s in va.suelo:
			var k := [i, s]
			if _plazos.has(k) and va.t >= float(_plazos[k]) and not (va.suelo[s] as Array).is_empty():
				for b in va.suelo[s]:
					b.queue_free()
				va.suelo[s] = []
				_romper(i, va, s)
		var vivos := 0
		for tr in va.trozos:
			if not tr.libre:
				vivos += 1
				if tr.suelta_en >= 0.0 and va.t >= tr.suelta_en:
					_soltar(va, tr)
				continue
			if tr.firme:
				continue
			vivos += 1
			activos += 1
			_reposar(tr, va)
		pendientes += vivos
	if pendientes == 0:                               # nada se mueve ni está por caer en toda la estructura
		for i in vanos:
			if vanos[i].t >= 0.0 and not vanos[i].fundido:
				_reciclar(vanos[i])
	max_activos = maxi(max_activos, activos)
	_alcanzar()
	_sacar(dt)
	_despejar(dt)

var camara: Node                          # la del juego (CameraRig)
var _sueltos := 0
var _tapan := {}                          # trozo -> segundos que le quedan sin dibujarse
const DESTAPA_T := 0.3

## La cámara no choca con los cascotes (se quedaba encerrada debajo, a oscuras): pasa a través, y el trozo que quede
## entre ella y el atleta no se dibuja mientras tape. Sigue siendo macizo y dando sombra.
func _despejar(dt: float) -> void:
	if camara == null or not is_instance_valid(camara) or not jugador:
		return
	var rids: Array[RID] = []
	var de := {}
	for va in vanos.values():
		if va.fundido or not va.roto:
			continue
		for tr in va.trozos:
			if tr.libre and not tr.malla.is_empty() and is_instance_valid(tr.body):
				rids.append(tr.body.get_rid())
				de[tr.body.get_rid()] = tr
	# por debajo de un vano que sigue en pie: el tablero es un techo a un palmo de la cámara
	var pj := to_local(jugador.global_position)
	var pc := to_local(camara.cam.global_position)
	var techo := []
	if pj.y < -1.2 and absf(pj.z) < 3.2:
		for va in vanos.values():
			if not (va is Columna) and not va.fundido and va.x + va.ancho * 0.5 > minf(pj.x, pc.x) - 1.0 and va.x - va.ancho * 0.5 < maxf(pj.x, pc.x) + 1.0:
				techo.append(va)
				for l in va.suelo.values():
					for b in l:
						if is_instance_valid(b):
							rids.append((b as StaticBody3D).get_rid())
				if va.roto:                        # a medio romper: lo que aún cuelga tampoco se dibuja
					for tr in va.trozos:
						if not tr.libre and not tr.malla.is_empty():
							_tapan[tr] = DESTAPA_T
	for va in vanos.values():
		if va.fundido or va is Columna:
			continue
		var oculto: bool = va in techo
		if oculto != bool(va.entero.get_meta("oculto", false)):
			va.entero.set_meta("oculto", oculto)
			for m in va.entero.find_children("*", "MeshInstance3D", true, false):
				if not m.has_meta("sombra0"):
					m.set_meta("sombra0", m.cast_shadow)
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if oculto else m.get_meta("sombra0")
				if int(m.get_meta("sombra0")) == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					m.visible = not oculto
	var clave := hash(rids)
	if clave != _sueltos:
		_sueltos = clave
		camara.ignora(rids)
	for tr in _tapan.keys():
		_tapan[tr] -= dt
	if not rids.is_empty():
		var c: Vector3 = camara.cam.global_position
		var fin := jugador.global_position + Vector3(0, 1.1, 0)
		var q := PhysicsShapeQueryParameters3D.new()
		var bola := SphereShape3D.new()
		bola.radius = 0.22
		q.shape = bola
		q.collision_mask = CAPA
		var esp := get_world_3d().direct_space_state
		# del objetivo hasta casi el cuerpo: lo que el atleta pisa o agarra se sigue viendo
		var largo := maxf(c.distance_to(fin) - 0.55, 0.0)
		var pasos := int(ceilf(largo / 0.35))
		var d := c.direction_to(fin)
		for i in pasos + 1:
			q.transform = Transform3D(Basis(), c + d * minf(i * 0.35, largo))
			for h in esp.intersect_shape(q, 8):
				if de.has(h.rid):
					_tapan[de[h.rid]] = DESTAPA_T
	for tr in _tapan.keys():
		var ver: bool = _tapan[tr] <= 0.0
		for m in tr.malla:
			if is_instance_valid(m):
				m.visible = ver or m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ver else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if ver:
			_tapan.erase(tr)

func _exit_tree() -> void:
	if camara and is_instance_valid(camara) and _sueltos != 0:
		var nada: Array[RID] = []
		camara.ignora(nada)

## Los trozos que no han llegado a caerse no están en la escena: nadie más los suelta (548 piezas y 5 MB por cada visita)
func _notification(que: int) -> void:
	if que == NOTIFICATION_PREDELETE:
		for v: Vano in vanos.values():
			for t: Trozo in v.trozos:
				if is_instance_valid(t.body) and not t.body.is_inside_tree():
					t.body.free()

## Engancha el derrumbe a la partida: sacudida de cámara y golpes (apartan y quitan vida, pero un golpe nunca mata).
func enlazar(game: Node) -> void:
	jugador = game.player
	camara = game.camera
	temblor = func(f: float): game.camera.director._trauma = clampf(maxf(game.camera.director._trauma, f), 0.0, 0.85)
	golpea.connect(func(e: Vector3, f: float):
		# una columna derriba; los trozos del puente solo apartan: hay que poder seguir corriendo
		if _golpe_col:
			game.player.knock(e, "derrumbe")
		else:
			game.player.empuja(e)
		game.rpg.damage(minf(10.0 + 22.0 * f, game.rpg.health - 1.0), "derrumbe"))

const GOLPE_V := 4.0                      # velocidad respecto al personaje; por debajo, la piedra roza y no lo tira
const MACIZA_V := 2.5                     # por debajo de esta velocidad ya se pisa
var _golpe_col := false
const GOLPE_PAUSA := 1.5                  # segundos entre golpe y golpe: da tiempo a levantarse y salir
const AVISO_H := 9.0
const APARTA_V := 3.0
const SALIR_T := 0.2                      # s dentro de una piedra antes de sacarlo al hueco
var _ancla := Vector3.INF
var _ancla_t := 0.0
const SALIR_V := 3.2                      # a qué velocidad asoma el personaje de entre los cascotes
var _cuerpo: CapsuleShape3D
var sepultado := 0.0                      # segundos seguidos dentro de una piedra (para las pruebas)
var sepultado_max := 0.0

## El personaje no puede quedarse dentro de una piedra: si alguna lo cubre, lo sube hasta que está libre.
func _sacar(dt: float) -> void:
	if jugador is PlayerController and (jugador as PlayerController).state == PlayerController.State.SLIDE:
		sepultado = 0.0                       # pasa tumbado por debajo: no está dentro de nada
		return
	if jugador == null or not vanos.values().any(func(v): return v.roto):
		return
	if _cuerpo == null:
		_cuerpo = CapsuleShape3D.new()
		_cuerpo.radius = 0.17
		_cuerpo.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cuerpo
	q.collision_mask = CAPA
	q.transform = Transform3D(Basis(), jugador.global_position + Vector3(0, 0.9, 0))
	var dentro := false
	for h in get_world_3d().direct_space_state.intersect_shape(q, 6):
		var c := h.collider as RigidBody3D
		if c and (c.collision_layer & 1):
			dentro = true
			# trepando a la pila con una losa encima: la aparta con el cuerpo en vez de atravesarla
			if jugador is PlayerController and (jugador as PlayerController).state in [PlayerController.State.HANG, PlayerController.State.CLIMB_UP] and not c.freeze:
				var f := c.global_position - jugador.global_position
				f.y = 0.0
				f = f.normalized() if f.length() > 0.1 else Vector3.RIGHT
				if c.linear_velocity.dot(f) < APARTA_V:
					c.linear_velocity += f * APARTA_V * 0.35
	sepultado = sepultado + dt if dentro else 0.0
	sepultado_max = maxf(sepultado_max, sepultado)
	if (_encerrado(dt) or (dentro and sepultado > SALIR_T)) and _al_hueco():
		_ancla_t = 0.0
		sepultado = 0.0
		return
	if dentro:
		jugador.global_position.y += SALIR_V * dt
		if jugador is CharacterBody3D:
			jugador.velocity.y = maxf(jugador.velocity.y, 0.0)

## ¿Hay una piedra caída justo encima? Entonces es una cueva entre cascotes, no una salida.
func _tapado(pie: Vector3) -> bool:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pie + Vector3(0, 1.2, 0), pie + Vector3(0, 7.0, 0), 1 | CAPA))
	return not h.is_empty() and h.collider is RigidBody3D

## Encerrado bajo las losas: empuja y no avanza, con una piedra encima.
func _encerrado(dt: float) -> bool:
	var pc := jugador as PlayerController
	if pc == null or pc.intent.move.length() < 0.5 or pc.global_position.distance_to(_ancla) > 0.9:
		_ancla = jugador.global_position
		_ancla_t = 0.0
		return false
	_ancla_t += dt
	return _ancla_t > 1.0 and _tapado(pc.global_position)

## Empujar no ha bastado (la piedra lo devuelve): pasa al hueco libre más cercano donde quepa de pie.
func _al_hueco() -> bool:
	var pc := jugador as PlayerController
	if pc == null or pc.state == PlayerController.State.CRASH:
		return false
	var c := CapsuleShape3D.new()
	c.radius = PlayerController.CAPSULE_RADIUS + 0.03
	c.height = PlayerController.CAPSULE_HEIGHT
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.collision_mask = 1 | CAPA
	q.exclude = [pc.get_rid()]
	var esp := get_world_3d().direct_space_state
	var p := pc.global_position
	var mejor := Vector3.INF
	var coste := INF
	for i in 13:
		for r: float in ([0.0] if i == 0 else [0.4, 0.8, 1.2]):
			if i > 0 and r == 0.0:
				continue
			var d := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0)) * r
			for k in 24:
				var n := d + Vector3(0, k * 0.2, 0)
				if n.length() >= coste:
					break
				q.transform = Transform3D(Basis(), p + n + Vector3(0, c.height * 0.5 + 0.04, 0))
				if esp.intersect_shape(q, 1).is_empty() and not _tapado(p + n):
					mejor = p + n
					coste = n.length()
					break
	if mejor == Vector3.INF:
		return false
	pc.canto_vis = clampf(pc.canto_vis + mejor.y - p.y, 0.0, 2.0)       # el cuerpo asoma en unas décimas
	if pc.state in [PlayerController.State.HANG, PlayerController.State.CLIMB_UP]:
		pc._enter_air("fall")                 # trepaba a través de una losa asentada: suelta y sale por fuera
	pc.global_position = mejor
	pc.velocity = Vector3.ZERO
	return true

## ¿Alguna piedra en marcha toca al jugador? De paso, sombra en el suelo bajo lo que cae: se ve venir con cualquier calidad gráfica.
func _alcanzar() -> void:
	var n := 0
	if jugador and activos + int(vanos.values().any(func(v): return v is Columna and v.t >= v.tension and not v.echada)) > 0:
		var pj := jugador.global_position + Vector3(0, 0.9, 0)
		var esp := get_world_3d().direct_space_state
		for i in vanos:
			var va: Vano = vanos[i]
			if va.t < 0.0 or va.fundido:
				continue
			var col := va as Columna
			for tr in va.trozos:
				if tr.firme or not is_instance_valid(tr.body) or not tr.body.is_inside_tree() or (not tr.libre and (col == null or col.t < col.tension or col.echada)):
					continue
				var p := tr.body.global_position
				if absf(p.x - pj.x) + absf(p.z - pj.z) > 14.0:
					continue
				var v := tr.v if tr.libre else (col.eje * col.om).cross(tr.body.position - col.quicio)
				if tr.tipo != "suelta" and v.y < -0.4 and n < 8:
					n = _mancha(n, p, esp)
				# quien cae a la vez que la piedra no recibe el golpe: cuenta la velocidad entre los dos
				var rel: Vector3 = v - (jugador.velocity if jugador is CharacterBody3D else Vector3.ZERO)
				if tr.tipo == "suelta" or _t - _golpe_t < GOLPE_PAUSA or v.length() < MACIZA_V or rel.length() < GOLPE_V or p.distance_to(pj) > 3.2:
					continue
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = (tr.body.get_child(0) as CollisionShape3D).shape
				q.transform = tr.body.global_transform
				q.collision_mask = 2
				q.margin = 0.05
				var toca := esp.intersect_shape(q, 4).any(func(h): return h.collider == jugador)
				if not toca:
					continue
				_golpe_t = _t
				_golpe_col = col != null
				var fz := clampf(v.length() / 9.0, 0.0, 1.0) * clampf(pow(tr.body.mass / 3000.0, 0.4), 0.12, 1.0)
				# aparta hacia fuera de la piedra (o de la columna), nunca hacia donde va
				var fuera := pj - p
				if col:
					fuera = col.eje * signf((pj - to_global(col.quicio)).dot(global_basis * col.eje))
				fuera.y = 0.0
				fuera = fuera.normalized() if fuera.length() > 0.15 else Vector3(-v.z, 0, v.x).normalized()
				golpea.emit(fuera * (2.6 + 3.4 * fz) + Vector3(0, 1.8 + fz, 0), fz)
	for k in range(n, _manchas.size()):
		_manchas[k].visible = false

func _mancha(n: int, p: Vector3, esp: PhysicsDirectSpaceState3D) -> int:
	var h := esp.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3(0, AVISO_H, 0), 1))
	if h.is_empty() or p.y - h.position.y < 0.7:
		return n
	if n >= _manchas.size():
		var nm := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.orientation = PlaneMesh.FACE_Y
		nm.mesh = qm
		var m := StandardMaterial3D.new()
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 64
		g.height = 64
		g.gradient = Gradient.new()
		g.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.0)])
		m.albedo_texture = g
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		nm.material_override = m
		nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nm.top_level = true
		add_child(nm)
		_manchas.append(nm)
	var mi := _manchas[n]
	var k := 1.0 - clampf((p.y - h.position.y) / AVISO_H, 0.0, 1.0)      # más cerca del suelo: más pequeña y más oscura
	mi.visible = true
	mi.global_position = h.position + Vector3(0, 0.04, 0)
	mi.scale = Vector3.ONE * lerpf(3.6, 2.1, k)
	mi.transparency = lerpf(0.75, 0.15, k)
	return n + 1

## Aviso: el movimiento va a golpes, uno por crujido, como la piedra que cede; no un balanceo.
func _tensar(i: int, va: Vano) -> void:
	_crujir(va, Vector3(va.x + _rng.randf_range(-0.4, 0.4) * va.ancho, -0.5, _rng.randf_range(-1.8, 1.8)))
	for tr in va.trozos:
		if tr.libre:
			continue
		var c := clampf((tr.centro.x - va.x) / (va.ancho * 0.5), -1.0, 1.0)
		var clave := 1.0 - absf(c)
		var a := va.abierto
		var vib := 0.004 * a * sin(_t * 61.0 + tr.centro.x * 7.0)
		if va.pila:
			tr.body.transform = Transform3D(Basis.from_euler(Vector3(0, 0, _lado_pila(va) * 0.05 * a)), tr.centro + Vector3(vib - _lado_pila(va) * 0.05 * a * (tr.centro.y + 4.4), 0, 0))
			continue
		var des := Vector3(c * 0.028, -0.015 - 0.075 * clave, signf(tr.centro.z) * 0.02) * a
		tr.body.transform = Transform3D(Basis.from_euler(tr.giro * 0.022 * a + Vector3(0, 0, -c * 0.03 * a)), tr.centro + des + Vector3(0, vib, 0))

## El aviso que comparten todas: crujido, grieta, polvo y sacudida en p.
func _crujir(va: Vano, p: Vector3) -> void:
	var u := va.t / va.tension
	if va.crujido < CRUJIDOS.size() and u >= float(CRUJIDOS[va.crujido]):
		va.crujido += 1
		var f := float(va.crujido) / CRUJIDOS.size()
		_sonar("crac", p, 0.35 + 0.5 * f, _rng.randf_range(0.8, 1.2))
		_polvareda(p - Vector3(0, 0.6, 0), 0.35 + 0.3 * f, 5, 1.6)
		_esquirlas(p - Vector3(0, 0.4, 0), 5, 1.2)
		_sacudir(p, 0.12 + 0.16 * f)
	var meta := float(va.crujido) / CRUJIDOS.size()
	va.abierto = lerpf(va.abierto, meta * meta, 0.42)
	for m in va.mats:
		m.set_shader_parameter("grieta", va.abierto)

# ------------------------------------------------------------------ columnas

func _volcar(i: int, va: Columna, dt: float) -> void:
	if va.echada:
		return
	var d := va.eje.cross(Vector3.UP)
	if va.t < va.tension:                              # la base se machaca por el lado hacia el que va a caer
		_crujir(va, va.quicio + Vector3(0, 0.5, 0) + va.eje * _rng.randf_range(-0.5, 0.5) * va.r)
		va.th = 0.035 * va.abierto + 0.0012 * va.abierto * sin(_t * 47.0)
	else:
		if not va.roto:
			va.roto = true
			va.om = 0.05
			for b in va.suelo.get(0, []):
				b.queue_free()
			va.suelo.clear()
			_sonar("rotura", va.quicio, 1.0, 0.7)
			_polvareda(va.quicio, 1.6, 14, 2.2)
			_esquirlas(va.quicio, 18, 2.8)
			_sacudir(va.quicio, 0.35)
			tramo_roto.emit(i, 0)
		va.om += 1.5 * 9.8 / va.h * sin(va.th) * dt
		va.th += va.om * dt
	if not va.puente and va.th > 0.7:                  # la fábrica no aguanta el tirón: se abre por las juntas
		_sonar("rotura", va.quicio + d * va.h * 0.4 + Vector3(0, va.h * 0.6, 0), 0.9, 0.9)
		for tr in va.trozos:
			_poner(va, tr)
			_lanzar(va, tr)
		va.echada = true
		return
	if va.puente and va.th >= va.tope:
		va.th = va.tope
		if va.om > 0.09:
			_tocar(va, d, clampf(va.om / 1.2, 0.0, 1.0))
			va.om *= -0.17
		else:
			va.om = 0.0
			_tender(va, d)
	for tr in va.trozos:
		if not tr.libre:
			_poner(va, tr)

## Los tambores de arriba van un poco retrasados mientras cae: las juntas se abren y al tocar se cierran.
func _poner(va: Columna, tr: Trozo) -> void:
	var alto := (tr.centro.y - va.quicio.y) / va.h
	var a := va.th - 0.03 * alto * alto * clampf(va.om, 0.0, 1.2) * sin(va.th)
	var b := Basis(va.eje, a)
	tr.body.transform = Transform3D(b * Basis.from_euler(tr.giro * 0.007 * minf(va.botes, 1.0)), va.quicio + b * (tr.centro - va.quicio))

func _lanzar(va: Columna, tr: Trozo) -> void:
	var b := tr.body
	tr.libre = true
	tr.suelta_en = va.t
	b.collision_layer = CAPA
	b.collision_mask = 1 | CAPA
	b.freeze = false
	b.linear_velocity = (va.eje * va.om).cross(b.position - va.quicio) + tr.giro * 0.35
	b.angular_velocity = va.eje * va.om + tr.giro * 0.5

func _tocar(va: Columna, d: Vector3, f: float) -> void:
	va.botes += 1
	var punta := va.quicio + d * va.h * 0.93 + Vector3(0, -va.h * sin(va.tope - PI * 0.5), 0)
	_sonar("golpe", punta, 0.5 + 0.8 * f, 0.62 + 0.2 * (1.0 - f))
	_sacudir(punta.lerp(va.quicio, 0.5), 0.25 + 0.55 * f)
	impacto.emit(to_global(punta), f)
	for k in 5 if f > 0.5 else 2:
		var p := punta + d * _rng.randf_range(-2.0, 0.8) + va.eje * _rng.randf_range(-1.6, 1.6)
		_polvareda(p, 1.4 + 1.8 * f, 14, 1.5 + 3.5 * f)
	_esquirlas(punta, int(24 * f) + 4, 2.0 + 3.5 * f)
	_polvareda(va.quicio, 1.2, 9, 1.6)
	if f > 0.5:
		_sonar("rotura", punta, 0.9, 0.8)
		for tr in va.trozos:                            # el capitel salta y se va rodando
			if tr.tipo == "capitel" and not tr.libre:
				_poner(va, tr)
				_lanzar(va, tr)
				tr.body.linear_velocity = d * 2.6 + Vector3(0, 1.6, 0) + va.eje * 1.1
				tr.body.angular_velocity = va.eje * 3.2 + tr.giro

## Ya no se mueve: se pisa. Un solo macizo a lo largo, con el lomo plano; si el personaje está dentro, espera a que salga.
func _tender(va: Columna, d: Vector3) -> void:
	var b := Basis(va.eje, va.tope)
	var pts := PackedVector3Array()
	for q in [[0.0, 1.0], [va.h, 0.86]]:
		for s in [[0.55, 0.96], [0.92, 0.4], [0.92, -0.4], [0.55, -0.96]]:
			for m in [-1.0, 1.0]:
				# en pie: a lo largo es Y, y el lomo que quedará arriba mira a -d
				var p: Vector3 = Vector3(0, q[0], 0) - d * (va.r + s[1] * va.r * q[1]) + va.eje * m * s[0] * va.r * q[1]
				pts.append(b * p)
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = global_transform * Transform3D(Basis(), va.quicio)
	q.collision_mask = 2
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return
	var st := StaticBody3D.new()
	st.position = va.quicio
	var cs := CollisionShape3D.new()
	cs.shape = sh
	st.add_child(cs)
	add_child(st)
	va.echada = true
	for tr in va.trozos:
		if not tr.libre:
			_poner(va, tr)
			tr.libre = true
			tr.firme = true

func _romper(i: int, va: Vano, tramo: int) -> void:
	tramo_roto.emit(i, tramo)
	va.roto = true
	var p := Vector3(va.x, -0.6, 0)
	var n := 0
	for tr in va.trozos:
		if tr.tramo == tramo:
			p.x += (tr.centro.x - va.x)
			n += 1
	p.x = va.x + (p.x - va.x) / maxf(n, 1.0)
	_sonar("rotura", p, 0.8, _rng.randf_range(0.85, 1.1))
	_polvareda(p, 1.2, 12, 1.8)
	_esquirlas(p, 14, 2.6)
	_sacudir(p, 0.32)

## La dovela pierde el apoyo: sale girando hacia el hueco que ha dejado la clave, más despacio cuanto más pesa.
func _soltar(va: Vano, tr: Trozo) -> void:
	tr.libre = true
	var b := tr.body
	var lejos := jugador != null and jugador.global_position.distance_to(to_global(tr.centro)) > LEJOS
	if lejos and tr.tipo == "suelta":
		b.queue_free()
		tr.firme = true
		tr.malla.clear()
		return
	b.collision_layer = CAPA
	b.collision_mask = 1 | CAPA
	b.freeze = false
	var c := clampf((tr.centro.x - va.x) / (va.ancho * 0.5), -1.0, 1.0)
	var peso := clampf(pow(1500.0 / b.mass, 0.33), 0.35, 2.2)
	var lado := signf(tr.centro.z)
	match tr.tipo:
		"suelta":
			b.linear_velocity = Vector3(_rng.randf_range(-0.8, 0.8), 0.5, lado * _rng.randf_range(0.7, 1.7))
			b.angular_velocity = Vector3(lado * _rng.randf_range(1.5, 4.0), _rng.randf_range(-1.5, 1.5), _rng.randf_range(-2.0, 2.0))
		"pila":
			# vuelca a lo largo del puente, por el lado estrecho: gira sobre su pie, y lo que apoyaba en ella va detrás
			var s := _lado_pila(va)
			b.angular_velocity = Vector3(0.12 * tr.giro.x, 0.1 * tr.giro.y, s * (1.25 if tr.centro.y > -3.4 else 0.75))
			b.linear_velocity = b.angular_velocity.cross(Vector3(0, tr.centro.y + 4.4, 0))
			_despertar(va)
		_:
			var arranque := absf(c) > 0.7                # sobre la pila: se vence hacia el hueco y se desliza
			b.angular_velocity = (Vector3(tr.giro.x * 0.35, tr.giro.y * 0.25, c * (2.1 if arranque else 1.25)) + Vector3(lado * 0.25, 0, 0)) * peso
			b.linear_velocity = Vector3(-c * (1.5 if arranque else 0.35), 0.2 if arranque else -0.5, lado * 0.22)

func _lado_pila(va: Vano) -> float:
	return 1.0 if va.trozos[0].giro.x > 0.0 else -1.0

## La pila falla: lo que descansaba encima vuelve a caer.
func _despertar(pila: Vano) -> void:
	for i in vanos:
		var va: Vano = vanos[i]
		if va == pila or va.fundido or va.t < 0.0:
			continue
		for tr in va.trozos:
			if tr.firme and is_instance_valid(tr.body) and absf(tr.body.position.x - pila.x) < 1.9 and tr.body.position.y > -3.2:
				_mover(tr)

## Un trozo parado vuelve a la simulación, y con él los que se apoyan encima.
func _mover(tr: Trozo) -> void:
	if not tr.firme or tr.va.fundido or not is_instance_valid(tr.body):
		return
	tr.firme = false
	tr.quieto = 0
	tr.suelta_en = tr.va.t
	var b := tr.body
	b.linear_damp = 0.02
	b.angular_damp = 0.12
	b.collision_layer = CAPA
	b.collision_mask = 1 | CAPA
	b.freeze = false
	b.sleeping = false
	b.set_deferred("contact_monitor", true)
	for i in vanos:
		for o in vanos[i].trozos:
			if o.firme and is_instance_valid(o.body):
				var d: Vector3 = o.body.position - b.position
				if d.y > 0.15 and d.y < 1.6 and Vector2(d.x, d.z).length() < 1.3:
					_mover(o)

func _golpe(otro: Node, tr: Trozo) -> void:
	if not tr.libre or tr.firme:
		return
	var vel := tr.v.length()
	if tr.primer_t < 0.0:
		tr.primer_t = _t
		tr.primer_p = tr.body.position
	# cae sobre un trozo ya parado: lo empuja. Si el personaje está encima, aguanta.
	if vel > 1.2 and otro is RigidBody3D and (jugador == null or jugador.global_position.distance_to(otro.global_position) > 2.5):
		for i in vanos:
			for o in vanos[i].trozos:
				if o.firme and o.body == otro and tr.body.mass * vel > o.body.mass * 0.4:
					_mover.call_deferred(o)
	if _t - tr.golpe_t < 0.22:
		return
	if vel < 1.6:
		return
	tr.golpe_t = _t
	var f := clampf(vel / 9.0, 0.0, 1.0) * clampf(pow(tr.body.mass / 3000.0, 0.4), 0.12, 1.3)
	var p := to_local(tr.body.global_position) - Vector3(0, 0.35, 0)
	if tr.tipo == "suelta":
		_sonar("canto", p, 0.25 + f, _rng.randf_range(0.8, 1.5))
		_polvareda(p, 0.35, 3, 0.9)
		return
	_sonar("golpe", p, 0.45 + 0.75 * f, _rng.randf_range(0.8, 1.1) - 0.2 * f)
	_polvareda(p, 1.1 + 1.6 * f, 14, 3.0)
	_esquirlas(p, int(6 + 14 * f), 2.0 + 3.0 * f)
	_sacudir(p, 0.25 + 0.4 * f)
	impacto.emit(to_global(p), f)

## Una piedra encajada entre dos pilas no aguanta para siempre: cruje, pierde el agarre y resbala hacia el lado al que ya se inclina.
func _ceder_encajado(tr: Trozo) -> void:
	tr.resbala += 1
	tr.quieto = 0
	tr.suelta_en = tr.va.t
	var b := tr.body
	b.physics_material_override.friction = maxf(0.4 - 0.13 * tr.resbala, 0.02)
	b.physics_material_override.bounce = 0.05
	b.linear_damp = 0.02
	b.angular_damp = 0.12
	b.sleeping = false
	var lado := signf(b.position.z) if absf(b.position.z) > 0.2 else signf(tr.giro.x)
	b.apply_central_impulse(Vector3(0, 0.3, lado * 0.5) * b.mass * tr.resbala)
	b.apply_torque_impulse(Vector3(lado * 0.35, 0, tr.giro.z * 0.3) * b.mass * tr.resbala)
	_sonar("crac", b.position, 0.5, _rng.randf_range(0.7, 1.0))
	_polvareda(b.position - Vector3(0, 0.6, 0), 0.7, 7, 1.2)

func _reposar(tr: Trozo, va: Vano) -> void:
	var b := tr.body
	tr.v = b.linear_velocity
	var w := b.angular_velocity.length()
	# maciza para el personaje mientras va despacio (con margen, para que no parpadee)
	if tr.tipo != "suelta":
		var mac := (b.collision_layer & 1) != 0
		var rap := tr.v.length() + w * 0.5
		if mac and rap > MACIZA_V * 1.6:
			b.collision_layer = CAPA
		elif not mac and rap < MACIZA_V and tr.primer_t >= 0.0:
			b.collision_layer = 1 | CAPA
	if tr.resbala > 0 and b.position.y < va.alto - 0.4:
		b.physics_material_override.friction = 0.6         # ya está abajo: recupera el agarre
	tr.quieto = tr.quieto + 1 if tr.v.length() < 0.05 and w < 0.06 else 0
	# nunca se para de golpe: si tras 9 s sigue balanceándose, el rozamiento crece poco a poco
	var de_mas := va.t - tr.suelta_en - 9.0
	if de_mas > 0.0:
		b.linear_damp = 0.02 + de_mas * 0.35
		b.angular_damp = 0.12 + de_mas * 0.6
	if tr.quieto < 40 and not b.sleeping and b.position.y > -60.0:
		return
	if b.position.y < -60.0:
		b.queue_free()
		tr.firme = true
		tr.malla.clear()
		return
	if tr.resbala < 4 and va.t > va.tension + 2.0 and b.position.y > va.alto and _dist(b.position) > 3.0:
		_ceder_encajado(tr)
		return
	parada_max = maxf(parada_max, tr.v.length())
	if tr.primer_t >= 0.0:
		rodado.append([_t - tr.primer_t, b.position.distance_to(tr.primer_p)])
		tr.primer_t = _t
	b.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	b.freeze = true
	b.contact_monitor = false
	b.collision_layer = 1 | CAPA
	b.collision_mask = 0
	tr.firme = true

## Todo quieto y el jugador lejos: las mallas sueltas se funden en unas pocas (la colisión se queda).
func _reciclar(va: Vano) -> void:
	if va.t < va.tension + 9.0:
		return
	if jugador and jugador.global_position.distance_to(to_global(va.medio)) < FUNDIR_DESDE:
		return
	add_child(_fundir(va, false))
	for tr in va.trozos:
		for mi in tr.malla:
			mi.queue_free()
		tr.malla.clear()
	va.entero.queue_free()
	va.fundido = true

# ------------------------------------------------------------------ polvo, esquirlas, sonido y sacudida

func _dist(p: Vector3) -> float:
	return jugador.global_position.distance_to(to_global(p)) if jugador else 10.0

func _sacudir(p: Vector3, f: float) -> void:
	if temblor.is_valid():
		var k := f * clampf(1.0 - _dist(p) / 26.0, 0.0, 1.0)
		if k > 0.02:
			temblor.call(k)

func _polvareda(p: Vector3, tam: float, n: int, vel: float) -> void:
	var k := -1                                 # un emisor libre; si no hay, el más viejo, y solo para golpes grandes
	for i in _polvo.size():
		if _t - _polvo_t[i] > 2.4:
			k = i
			break
	if k < 0:
		if tam < 1.0:
			return
		k = _np
		_np = (_np + 1) % _polvo.size()
	_polvo_t[k] = _t
	var e := _polvo[k]
	e.position = p
	e.amount = maxi(2, int(n * (0.4 if _dist(p) > LEJOS else 1.0)))
	e.scale_amount_min = tam * 0.8
	e.scale_amount_max = tam * 1.9
	e.initial_velocity_min = vel * 0.25
	e.initial_velocity_max = vel
	e.restart()
	e.emitting = true

func _esquirlas(p: Vector3, n: int, vel: float) -> void:
	if _dist(p) > LEJOS:
		return
	var e := _esq[_ne]
	_ne = (_ne + 1) % _esq.size()
	e.position = p
	e.amount = maxi(2, n)
	e.initial_velocity_min = vel * 0.3
	e.initial_velocity_max = vel
	e.restart()
	e.emitting = true

func _sonar(n: String, p: Vector3, vol: float, tono: float) -> void:
	var a := _voz[_nv]
	_nv = (_nv + 1) % _voz.size()
	a.stream = _son[n]
	a.position = p
	a.volume_db = linear_to_db(clampf(vol, 0.02, 1.4)) - 5.0
	a.pitch_scale = maxf(tono, 0.4)
	a.play()

func _efectos() -> void:
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)       # jirón de polvo: disco blando y desigual
	var fn := FastNoiseLite.new()
	fn.seed = 4
	fn.frequency = 0.055
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a) * clampf(0.75 + fn.get_noise_2d(x, y) * 1.1, 0.0, 1.0)
			im.set_pixel(x, y, Color(1, 1, 1, a))
	im.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var qm := QuadMesh.new()
	qm.material = m
	qm.size = Vector2(1.7, 1.7)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 1.0])
	g.colors = PackedColorArray([Color(0.8, 0.69, 0.53, 0.0), Color(0.86, 0.75, 0.58, 0.75), Color(0.82, 0.72, 0.57, 0.42), Color(0.74, 0.66, 0.54, 0.0)])
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.35))
	cr.add_point(Vector2(0.25, 0.75))
	cr.add_point(Vector2(1, 1))
	for i in 24:
		var p := _emisor(qm, 2.4)
		p.direction = Vector3.UP
		p.spread = 85.0
		p.gravity = Vector3(0, 0.12, 0)
		p.damping_min = 1.6
		p.damping_max = 3.0
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -14.0
		p.angular_velocity_max = 14.0
		p.scale_amount_curve = cr
		p.color_ramp = g
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.6, 0.15, 0.9)
		p.lifetime_randomness = 0.35
		_polvo.append(p)
		_polvo_t.append(-9.0)
	var pm := PrismMesh.new()                                      # esquirla: cuña irregular
	pm.size = Vector3(0.09, 0.06, 0.075)
	pm.left_to_right = 0.25
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.62, 0.5, 0.36)
	sm.roughness = 1.0
	pm.material = sm
	for i in 8:
		var p := _emisor(pm, 1.3)
		p.direction = Vector3.UP
		p.spread = 80.0
		p.gravity = Vector3(0, -9.8, 0)
		p.particle_flag_rotate_y = true
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.8
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.5, 0.1, 1.2)
		_esq.append(p)
	var fin := Curve.new()
	fin.add_point(Vector2(0, 1))
	fin.add_point(Vector2(0.8, 1))
	fin.add_point(Vector2(1, 0))
	for p in _esq:
		p.scale_amount_curve = fin
	for i in 12:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 9.0
		a.max_distance = 90.0
		add_child(a)
		_voz.append(a)
	_son = {"crac": _sint(0.32, _s_crac, 0.75), "rotura": _sint(0.8, _s_rotura, 0.4), "golpe": _sint(1.3, _s_golpe, 0.3), "canto": _sint(0.22, _s_canto, 0.8)}

func _emisor(me: Mesh, vida: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = vida
	p.mesh = me
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # si no, nace en el sitio anterior
	add_child(p)
	return p

var _imp := 0.0

## Chasquido: varios golpes secos muy juntos
func _s_crac(t: float) -> float:
	var e := 0.0
	for k in [0.0, 0.018, 0.05, 0.11]:
		if t >= k:
			e += exp(-(t - k) * 85.0) * (1.0 - k * 5.0)
	return _rng.randf_range(-1, 1) * e

## Piedra que se parte: chasquido, cuerpo grave y roce que se apaga
func _s_rotura(t: float) -> float:
	return _rng.randf_range(-1, 1) * (exp(-t * 40.0) * 1.1 + 0.4 * exp(-t * 6.0) * (0.55 + 0.45 * sin(t * 90.0 + 5.0 * sin(t * 37.0)))) + 0.45 * sin(TAU * (74.0 - 30.0 * t) * t) * exp(-t * 7.0)

## Bloque de toneladas contra el suelo: golpe grave y cascajo rodando después
func _s_golpe(t: float) -> float:
	_imp *= 0.985
	if _rng.randf() < 0.0016 * exp(-t * 1.6):
		_imp = _rng.randf_range(0.3, 0.8)
	return sin(TAU * (58.0 - 16.0 * t) * t) * exp(-t * 5.5) * 0.95 + _rng.randf_range(-1, 1) * (exp(-t * 26.0) + 0.2 * exp(-t * 3.2) + _imp * 0.55)

func _s_canto(t: float) -> float:
	return (_rng.randf_range(-1, 1) * 0.7 + sin(TAU * 420.0 * t) * 0.35) * exp(-t * 38.0)

func _sint(dur: float, f: Callable, paso: float) -> AudioStreamWAV:
	var n := int(dur * 22050)
	var d := PackedByteArray()
	d.resize(n * 2)
	var lp := 0.0
	_imp = 0.0
	for i in n:
		lp += (float(f.call(i / 22050.0)) - lp) * paso
		d.encode_s16(i * 2, int(clampf(lp, -1.0, 1.0) * 30000.0 * minf(1.0, (n - i) / 400.0)))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.data = d
	return w
