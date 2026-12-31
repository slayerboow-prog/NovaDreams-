class_name DimGotic
extends Dimension
## EL GÒTIC, abierto: el barrio de verdad (el mapa de Barcelona del juego) como escenario de una misión. No es un pasillo:
## se entra y se va adonde se quiera. La misión pone encima sus objetivos, sus vecinos y lo que pasa.
## El mapa lo carga BcnDistrito por sectores alrededor de quien juega; aquí solo se le pide y se le pone la luz.

var distrito: BcnDistrito
var sitios: Array = []                 # los lugares con nombre del barrio: [{nombre, x, z}]
var _montado := false
## Lo que hay que hacer, todo a la vez y en el orden que se quiera: {id, nombre, pista, p (sitio), radio, hecho}
var objetivos: Array = []
var hechos := 0
var acto := 1        # 1 las apuestas · 2 subir a la antena · 3 la escena y el meteorito · 4 al cráter · 5 el cubo · 6 a casa · 7 hecho
var torre := Vector3.ZERO              # el pie del andamio de la antena
var alto_torre := 0.0
var crater := Vector3.ZERO
var casa := Vector3.ZERO
var focos: Array = []                  # los focos que barren el barrio en la huida: [luz, fase]
var visto := 0.0
var _t := 0.0
var _faro: MeshInstance3D
var _busca := 0.0
## Precursores escondidos por el barrio: {xz, puesto, cogido, nodo}. Se posan en lo más alto que haya en su sitio
## (un tejado, un toldo, la calle) cuando quien juega se acerca y el barrio de alrededor ya está cargado.
var precursores: Array = []
var caseta: ParedRompible = null        # la caseta de obra: cerrada con tablas, con un Precursor dentro
var _caseta_t := 0.0
var _caseta_dicho := false
var cogidos := 0
## La grúa: el brazo gira despacio sobre la torre mientras se corre por él; tras el meteorito se vuelve hacia el cráter y golpea
var brazo: AnimatableBody3D
var _brazo_base := 0.0
var _brazo_golpe := false
const LARGO_BRAZO := 28.0
## Miradores: un dron de luz flotando sobre los tejados altos. Tocarlo lanza una escena de la ciudad, con mortal.
var miradores: Array = []               # {xz, puesto, visto, nodo, descartado}
var miradores_vistos := 0
const ALTO_MIRADOR := 9.0               # metros sobre la calle para que un tejado valga de mirador
## Encargos de vecinos, opcionales: {nombre, quien, pide, sitio (xz), cosas: [{xz, nodo, cogida}], estado (0 sin pedir · 1 buscando · 2 hecho)}
var encargos: Array = []
var encargos_hechos := 0
## (Los tres recados de vecinos se quitaron el 30-12: a Sebastián le parecieron infantiles. El mecanismo se queda para historias
## secundarias serias, cuando las apruebe.)
const ENCARGOS := []

## Las tres apuestas de la tarde: tres sitios del barrio, cada uno por donde se quiera llegar
const APUESTAS := [
	["catedral", "LA CATEDRAL", "El último que toque la escalinata paga la cena", "Catedral", 9.0],
	["rey", "LA PLAÇA DEL REI", "Hasta el Palau Reial, por arriba o por abajo", "Palau Reial Major", 9.0],
	["neri", "SANT FELIP NERI", "La plaza escondida. A ver quién la encuentra antes", "Sant Felip Neri", 9.0]]
var _cita := false

func levanta() -> void:
	titulo = "BARCELONA · EL GÒTIC"
	meta = "La tarde es vuestra"
	BcnDistrito.lugar = BcnDistrito.DIR + BcnRun.entero("") + "/"      # el casco antiguo es hoy el barrio «centro»
	BcnDistrito.noche = false
	var man: Dictionary = BcnDistrito._json(BcnDistrito.lugar + "distrito.json")
	var s: Array = man.salida
	llegada = Vector3(s[0], float(s[2]) + 0.2, s[1])
	llegada_pie = llegada
	salida = llegada + Vector3(0, 0, -4000.0)          # aquí no se sale por un portal
	sitios = man.get("sitios", [])
	caida = -60.0
	suelo = llegada.y - 0.2
	controles = [[llegada, Vector3(s[3], 0, s[4]).normalized()]]
	for q: Array in APUESTAS:
		for st: Dictionary in sitios:
			if String(st.nombre).contains(String(q[3])):
				objetivos.append({"id": q[0], "nombre": q[1], "pista": q[2], "p": Vector3(float(st.x), float(st.y), float(st.z)), "radio": float(q[4]), "hecho": false})
				break
	distrito = BcnDistrito.new()
	add_child(distrito)
	casa = llegada
	var az := RandomNumberGenerator.new()
	az.seed = 20261230
	# candidatos a mirador: repartidos por todo el barrio (solo se quedan los que caen sobre un tejado alto)
	for st: Dictionary in sitios:
		for k in 2:
			var am := az.randf() * TAU
			var rm := az.randf_range(4.0, 34.0)
			miradores.append({"xz": Vector2(float(st.x) + cos(am) * rm, float(st.z) + sin(am) * rm), "puesto": false, "visto": false, "nodo": null, "descartado": false, "nombre": String(st.nombre)})
	for q: Array in ENCARGOS:
		for st: Dictionary in sitios:
			if String(st.nombre).contains(String(q[3])):
				var c := Vector2(float(st.x), float(st.z))
				var cosas := []
				for k in int(q[4]):
					var a2 := TAU * float(k) / float(q[4]) + az.randf()
					cosas.append({"xz": c + Vector2(cos(a2), sin(a2)) * az.randf_range(14.0, 30.0), "nodo": null, "cogida": false})
				encargos.append({"nombre": q[0], "quien": q[1], "pide": q[2], "sitio": c, "cosas": cosas, "estado": 0, "nodo": null, "llevas": 0})
				break
	for st: Dictionary in sitios:
		if precursores.size() >= 12:
			break
		var a := az.randf() * TAU
		var r := az.randf_range(9.0, 26.0)
		precursores.append({"xz": Vector2(float(st.x) + cos(a) * r, float(st.z) + sin(a) * r), "puesto": false, "cogido": false, "nodo": null})
	# el cráter: en mitad de la Plaça Sant Jaume, entre el Palau de la Generalitat y la Casa de la Ciutat (los dos dan a ella;
	# el punto de cada uno en el mapa es el edificio, no la plaza)
	var fachadas: Array[Vector3] = []
	for nombre: String in ["Palau de la Generalitat", "Casa de la Ciutat"]:
		for st: Dictionary in sitios:
			if String(st.nombre).contains(nombre):
				fachadas.append(Vector3(float(st.x), float(st.y), float(st.z)))
				break
	if fachadas.size() == 2:
		crater = fachadas[0].lerp(fachadas[1], 0.6) + Vector3(4.0, -1.2, 0.0)      # comprobado con rayos: 30 m de plaza libre alrededor
	elif fachadas.size() == 1:
		crater = fachadas[0]
	env = BcnRun.ambiente()
	sol(-BcnRun.SOL_TARDE, Color(1.0, 0.83, 0.60), 2.15)

## El objetivo pendiente más cercano: adonde apunta la marca
func cercano(p: Vector3) -> Dictionary:
	var mejor := {}
	var d := INF
	for o: Dictionary in objetivos:
		var dd := Vector2(p.x - (o.p as Vector3).x, p.z - (o.p as Vector3).z).length()
		if not o.hecho and dd < d:
			d = dd
			mejor = o
	return mejor

## Desde dónde se ve el barrio en la presentación: [de, a, mira], en metros a la derecha, arriba y por detrás de la salida
var eventos: EventosCiudad              # tras el capítulo: la gente, los sucesos y lo que toca de la historia

func vista_presentacion() -> Array:
	return [Vector3(-70.0, 95.0, 130.0), Vector3(-30.0, 58.0, 70.0), Vector3(0.0, 8.0, -90.0)]

func marca() -> Variant:
	var pl := OriginsRun.active.player if OriginsRun.active != null else null
	if pl == null:
		return null
	match acto:
		2:
			return Vector3(torre.x, alto_torre + 1.0, torre.z)
		4:
			return crater + Vector3.UP * 2.0
		6:
			return casa + Vector3.UP * 2.0
	var ob := cercano(pl.global_position)
	return (ob.p as Vector3) + Vector3.UP * 2.0 if not ob.is_empty() and acto == 1 else null

func _apuestas(p: Vector3, run: SaltoRun) -> void:
	for o: Dictionary in objetivos:
		if o.hecho:
			continue
		if Vector2(p.x - (o.p as Vector3).x, p.z - (o.p as Vector3).z).length() < float(o.radio):
			o.hecho = true
			hechos += 1
			controles.append([p, Vector3.FORWARD])               # cada apuesta ganada es un punto de control
			run.hud.flash("%s · %d DE %d" % [o.nombre, hechos, objetivos.size()])
			run.son("precursor", ["chime", 1.0, 0.8])
			run.registro(1, 0)
	var pend := cercano(p)
	if pend.is_empty():
		if acto == 1:
			acto = 2
			run.hud.objective("LA TARDE ES VUESTRA", "Tres de tres. Sebas señala la antena más alta del barrio")
	else:
		run.hud.objective("APUESTAS · %d DE %d" % [hechos, objetivos.size()], "%s: %s" % [pend.nombre, pend.pista])

## El andamio de la antena: una torre de obra con descansillos en espiral, que se sube saltando de uno a otro
func _andamio(pie: Vector3) -> void:
	torre = pie
	o = DimObra.new(self)
	var esq := [Vector2(-1.2, -1.2), Vector2(1.2, -1.2), Vector2(1.2, 1.2), Vector2(-1.2, 1.2)]
	var n := 16
	for i in n:
		var e: Vector2 = esq[i % 4]
		var y := pie.y + 1.0 * (i + 1)
		# el primero sale más hacia la calle: se entra corriendo desde cualquier lado sin pasarlo por encima
		var fx := 1.35 if i == 0 else 0.0
		o.b(pie.x + e.x - 1.05 - fx, y - 0.16, pie.z + e.y - 1.05 - fx, pie.x + e.x + 1.05, y, pie.z + e.y + 1.05, "madera" if i % 2 == 0 else "chapa", true)
		if i > 0:
			_red(Vector3(pie.x + e.x, y, pie.z + e.y), signf(e.x), signf(e.y), minf(2.2, pie.y + float(n) + 0.55 - y))
	alto_torre = pie.y + 1.0 * n + 1.0
	for e: Vector2 in [Vector2(-2.3, -2.3), Vector2(2.3, -2.3), Vector2(2.3, 2.3), Vector2(-2.3, 2.3)]:
		o.b(pie.x + e.x - 0.06, pie.y, pie.z + e.y - 0.06, pie.x + e.x + 0.06, alto_torre - 1.2, pie.z + e.y + 0.06, "metalp", false)
	# arriba no hay tapa (taparía el último salto): el último descansillo es más ancho y sale hacia fuera, con el mástil en su esquina
	var u: Vector2 = esq[n % 4]
	o.b(pie.x + u.x - 1.9, alto_torre - 0.18, pie.z + u.y - 1.9, pie.x + u.x + 1.05, alto_torre, pie.z + u.y + 1.05, "chapa", true)
	o.b(pie.x + u.x - 1.8, alto_torre, pie.z + u.y - 1.8, pie.x + u.x - 1.64, alto_torre + 9.0, pie.z + u.y - 1.64, "metalp", false)
	o.b(pie.x + u.x - 1.92, alto_torre + 9.0, pie.z + u.y - 1.92, pie.x + u.x - 1.52, alto_torre + 9.3, pie.z + u.y - 1.52, "signo", false, DimObra.brillo(Color(1.0, 0.15, 0.1), 2.5))
	o.acaba()
	_pon_brazo(pie)

## La red de obra de un descansillo, por sus dos lados de fuera. Además de no dejar caer a nadie, le dice al parkour automático
## que detrás del descansillo no hay nada que cruzar: sin ella lo pasaba por encima de un salto y se iba a la calle.
func _red(c: Vector3, sx: float, sz: float, alto: float) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.add_to_group(&"sin_agarre")                 # es malla: ni se trepa, ni se corre por ella
	add_child(cuerpo)
	var tela := StandardMaterial3D.new()
	tela.albedo_color = Color(0.16, 0.42, 0.26, 0.34)
	tela.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tela.cull_mode = BaseMaterial3D.CULL_DISABLED
	tela.roughness = 1.0
	for lado: Array in [[Vector3(c.x + sx * 1.08, c.y + alto * 0.5, c.z), Vector3(0.05, alto, 2.1)], [Vector3(c.x, c.y + alto * 0.5, c.z + sz * 1.08), Vector3(2.1, alto, 0.05)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = lado[1]
		cs.shape = bs
		cs.position = lado[0]
		cuerpo.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = lado[1]
		bm.material = tela
		mi.mesh = bm
		mi.position = lado[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cuerpo.add_child(mi)

## El brazo de la grúa: una pasarela larga que gira sobre la torre. Lleva encima a quien esté corriendo por ella.
func _pon_brazo(pie: Vector3) -> void:
	brazo = AnimatableBody3D.new()
	brazo.sync_to_physics = false                    # lo muevo yo cada fotograma, y me llevo a quien va encima
	brazo.position = Vector3(pie.x, alto_torre, pie.z)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 0.3, LARGO_BRAZO)
	cs.shape = bs
	cs.position = Vector3(0, -0.15, -LARGO_BRAZO * 0.5 - 2.6)
	brazo.add_child(cs)
	var k := DimObra.new(brazo)
	k.b(-0.9, -0.3, -LARGO_BRAZO - 2.6, 0.9, 0.0, -2.6, "chapa", false, Color(1.0, 0.78, 0.2))
	for sx: float in [-0.9, 0.9]:
		k.b(sx - 0.05, 0.0, -LARGO_BRAZO - 2.6, sx + 0.05, 0.9, -2.6, "metalp", false, Color(1.0, 0.78, 0.2))
	k.b(-0.6, -0.3, 2.6, 0.6, 0.0, 10.0, "chapa", false, Color(1.0, 0.78, 0.2))                    # el contrapeso
	k.b(-1.0, -1.6, 8.0, 1.0, -0.3, 10.0, "hormigon", false)
	k.acaba()
	add_child(brazo)
	_brazo_base = brazo.rotation.y

func _mueve_brazo(dt: float, run: SaltoRun) -> void:
	if brazo == null:
		return
	var pl := run.player
	var loc := brazo.to_local(pl.global_position)
	var encima := absf(loc.x) < 1.1 and loc.z < -2.0 and loc.z > -LARGO_BRAZO - 3.0 and absf(loc.y) < 0.6 and pl.state == PlayerController.State.GROUND
	var antes := brazo.rotation.y
	if acto <= 3:
		brazo.rotation.y = _brazo_base + sin(_t * 0.22) * 0.75
	else:
		var d := crater - brazo.position
		var meta := atan2(-d.x, -d.z)
		brazo.rotation.y = rotate_toward(brazo.rotation.y, meta, dt * 0.22)
		if not _brazo_golpe and absf(angle_difference(brazo.rotation.y, meta)) < 0.01:
			_brazo_golpe = true                                # ha llegado al tope: golpe seco, y desde la punta se salta a los tejados
			run.tiembla(0.7, 0.5)
			run.son("choque", ["quake", 0.8, 0.5])
	if encima and brazo.rotation.y != antes:
		pl.global_position = brazo.to_global(loc)              # el brazo se lleva a quien corre por él

## Dron de luz: el cuerpo, cuatro brazos y cuatro rotores, encendido
func _dron() -> Node3D:
	var n := Node3D.new()
	var st := StandardMaterial3D.new()
	st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.albedo_color = Color(0.55, 0.9, 1.0)
	st.disable_fog = true
	for q: Array in [[Vector3(0.36, 0.12, 0.36), Vector3.ZERO], [Vector3(1.3, 0.05, 0.08), Vector3.ZERO], [Vector3(0.08, 0.05, 1.3), Vector3.ZERO]]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = q[0]
		m.mesh = bm
		m.material_override = st
		m.rotation.y = PI * 0.25
		n.add_child(m)
	for e: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var r := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.26
		cm.bottom_radius = 0.26
		cm.height = 0.03
		r.mesh = cm
		r.material_override = st
		r.position = Vector3(e.x * 0.46, 0.08, e.y * 0.46)
		n.add_child(r)
	var g := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(3.2, 3.2)
	g.mesh = qm
	var sg := StandardMaterial3D.new()
	sg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sg.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sg.albedo_texture = DimObra.mota()
	sg.albedo_color = Color(0.45, 0.85, 1.0, 0.6)
	sg.disable_fog = true
	g.material_override = sg
	n.add_child(g)
	return n

## Los miradores: se posan sobre los tejados altos al acercarse; al tocarlos, la escena de la ciudad
func _miradores(p: Vector3, run: SaltoRun) -> void:
	var esp := run.player.get_world_3d().direct_space_state
	var calle := llegada.y - 0.2
	for m: Dictionary in miradores:
		if m.visto or m.descartado:
			continue
		var xz: Vector2 = m.xz
		if not m.puesto:
			if Vector2(p.x - xz.x, p.z - xz.y).length() > 36.0:
				continue
			var de := Vector3(xz.x, calle + 90.0, xz.y)
			var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 120.0, 1))
			if r.is_empty():
				continue
			if (r.position as Vector3).y < calle + ALTO_MIRADOR:
				m.descartado = true                            # ahí no hay tejado alto: no es mirador
				continue
			m.puesto = true
			var n := _dron()
			n.position = (r.position as Vector3) + Vector3.UP * 1.5
			add_child(n)
			m.nodo = n
		var nd: Node3D = m.nodo
		nd.rotation.y = _t * 1.2
		nd.position.y += sin(_t * 2.0 + xz.x) * 0.004
		if nd.position.distance_to(p + Vector3.UP * 0.9) < 2.2 and run.player.state == PlayerController.State.GROUND:
			m.visto = true
			miradores_vistos += 1
			nd.queue_free()
			run.registro(0, 1)
			run.son("titulo", ["chime", 1.0, 0.9])
			var pe := run.pelicula
			var c := p + Vector3.UP * 1.0
			run.titulo.muestra("MIRADOR · %d" % miradores_vistos, String(m.nombre).to_upper())
			# la ciudad: una vuelta baja alrededor de quien juega, el mortal a cámara lenta con el barrio detrás, y el dron que se va
			pe.rueda("mirador", [
				pe.orbita(c, 4.2, 0.6, 2.0, 0.5, 3.2, 28.0),
				{"dura": 2.4, "mm": 24.0, "lento": 0.4, "mando": {"salta": 16, "flick": 40}, "de": [c + Vector3(3.4, -0.4, 3.4), c + Vector3(0, 0.9, 0)], "a": [c + Vector3(2.6, 0.2, 4.4), c + Vector3(0, 1.3, 0)]},
				{"dura": 5.0, "mm": [20.0, 14.0], "de": [c + Vector3(-5.0, 2.5, 6.0), c + Vector3(0, 0.5, -20.0)], "a": [c + Vector3(-12.0, 16.0, 16.0), c + Vector3(0, -4.0, -40.0)]}])
			return

func _cerca_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Dónde cabe el andamio: un hueco de calle despejado cerca de casa (sin edificio ni toldo encima). Se busca con el barrio
## ya cargado, tirando rayos hacia abajo; si no aparece ninguno, se queda donde se pueda.
func _sitio_andamio(run: SaltoRun) -> bool:
	var esp := run.player.get_world_3d().direct_space_state
	var calle := llegada.y - 0.2
	for radio: float in [8.0, 11.0, 14.0, 18.0, 23.0, 28.0]:
		for k in 12:
			var a := TAU * float(k) / 12.0
			var c := Vector3(llegada.x + cos(a) * radio, calle, llegada.z + sin(a) * radio)
			var libre := true
			for q: Vector2 in [Vector2.ZERO, Vector2(-3.2, -3.2), Vector2(3.2, -3.2), Vector2(3.2, 3.2), Vector2(-3.2, 3.2), Vector2(0, 3.2), Vector2(0, -3.2), Vector2(3.2, 0), Vector2(-3.2, 0)]:
				var de := Vector3(c.x + q.x, calle + 30.0, c.z + q.y)
				var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 34.0, 1))
				if r.is_empty() or absf((r.position as Vector3).y - calle) > 0.5:
					libre = false
					break
			if libre:
				_andamio(c)
				return true
	return false

## La caseta de obra, junto a la grúa: cerrada por los cuatro lados y por arriba; el frente es de tablas viejas y solo se
## abre con un mortal y la patada. Dentro, un Precursor. Se busca un hueco de calle con carrerilla delante.
func _sitio_caseta(run: SaltoRun) -> bool:
	var esp := run.player.get_world_3d().direct_space_state
	var calle := torre.y
	var libre := func(x: float, z: float) -> bool:
		var de := Vector3(x, calle + 30.0, z)
		var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 34.0, 1))
		return not r.is_empty() and absf((r.position as Vector3).y - calle) < 0.5
	for radio: float in [7.5, 10.0, 13.0, 17.0, 22.0, 28.0]:
		for k in 12:
			var a := TAU * float(k) / 12.0 + 0.26
			var c := Vector3(torre.x + cos(a) * radio, calle, torre.z + sin(a) * radio)
			var cabe := true
			for q: Vector2 in [Vector2.ZERO, Vector2(-2.3, -2.3), Vector2(2.3, -2.3), Vector2(2.3, 2.3), Vector2(-2.3, 2.3), Vector2(0, 2.3), Vector2(0, -2.3), Vector2(2.3, 0), Vector2(-2.3, 0)]:
				if not libre.call(c.x + q.x, c.z + q.y):
					cabe = false
					break
			if not cabe:
				continue
			for f: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
				var corre := true
				for m: float in [3.4, 4.8, 6.2, 7.6]:                # la carrerilla, delante de las tablas
					for l: float in [-0.9, 0.9]:
						if not libre.call(c.x + f.x * m - f.y * l, c.z + f.y * m + f.x * l):
							corre = false
				if corre and Vector2(c.x + f.x * 6.0 - torre.x, c.z + f.y * 6.0 - torre.z).length() > 4.5:
					_caseta(c, f)
					return true
	return false

func _caseta(c: Vector3, f: Vector2) -> void:
	var ob := DimObra.new(self)
	var caja := func(s0: float, f0: float, s1: float, f1: float, y0: float, y1: float, mat: String) -> void:
		var a := Vector2(c.x - f.y * s0 + f.x * f0, c.z + f.x * s0 + f.y * f0)
		var b := Vector2(c.x - f.y * s1 + f.x * f1, c.z + f.x * s1 + f.y * f1)
		ob.b(minf(a.x, b.x), c.y + y0, minf(a.y, b.y), maxf(a.x, b.x), c.y + y1, maxf(a.y, b.y), mat, true)
	caja.call(-1.6, -1.8, 1.6, -1.7, 0.0, 2.9, "chapa")                  # el fondo
	caja.call(-1.6, -1.8, -1.5, 1.76, 0.0, 2.9, "chapa")                 # los lados
	caja.call(1.5, -1.8, 1.6, 1.76, 0.0, 2.9, "chapa")
	caja.call(-1.6, 1.64, -1.1, 1.76, 0.0, 2.9, "madera")                # las jambas y el dintel, alrededor de las tablas
	caja.call(1.1, 1.64, 1.6, 1.76, 0.0, 2.9, "madera")
	caja.call(-1.1, 1.64, 1.1, 1.76, 2.7, 2.9, "madera")
	caja.call(-1.75, -1.95, 1.75, 1.95, 2.9, 3.02, "chapa")              # el techo
	ob.acaba()
	caseta = ParedRompible.pon(self, Vector3(c.x + f.x * 1.7, c.y, c.z + f.y * 1.7), 0.0 if absf(f.y) > 0.5 else PI * 0.5, Vector3(2.2, 2.7, 0.12), {"semilla": 31})
	caseta.rota.connect(func(_pa: ParedRompible) -> void: _caseta_dicho = true)
	# dentro, al fondo, la luz que se ve por las rendijas
	var m := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.9)
	m.mesh = qm
	var st := StandardMaterial3D.new()
	st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	st.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	st.albedo_texture = DimObra.mota()
	st.albedo_color = Color(0.45, 0.85, 1.0, 0.95)
	st.disable_fog = true
	m.material_override = st
	m.position = Vector3(c.x - f.x * 0.7, c.y + 1.1, c.z - f.y * 0.7)
	add_child(m)
	precursores.append({"xz": Vector2(m.position.x, m.position.z), "puesto": true, "cogido": false, "nodo": m})

## Una luz posada en lo más alto que haya en ese punto del barrio (o null si ahí aún no hay nada cargado)
func _posa(xz: Vector2, p: Vector3, esp: PhysicsDirectSpaceState3D, color: Color, talla := 0.9) -> MeshInstance3D:
	var de := Vector3(xz.x, p.y + 70.0, xz.y)
	var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 120.0, 1))
	if r.is_empty():
		return null
	var m := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(talla, talla)
	m.mesh = qm
	var st := StandardMaterial3D.new()
	st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	st.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	st.albedo_texture = DimObra.mota()
	st.albedo_color = color
	st.disable_fog = true
	m.material_override = st
	m.position = (r.position as Vector3) + Vector3.UP * 1.1
	add_child(m)
	return m

## Los vecinos: te acercas, te piden algo, lo buscas por los tejados de alrededor y se lo devuelves
func _encargos(p: Vector3, run: SaltoRun) -> void:
	var esp := run.player.get_world_3d().direct_space_state
	for e: Dictionary in encargos:
		if int(e.estado) == 2:
			continue
		var c: Vector2 = e.sitio
		var lejos := Vector2(p.x - c.x, p.z - c.y).length()
		if e.nodo == null and lejos < 34.0:
			e.nodo = _posa(c, p, esp, Color(1.0, 0.8, 0.25, 0.95), 1.6)             # la señal del vecino, en su portal
			if e.nodo != null:
				var l := Label3D.new()
				l.text = String(e.quien)
				l.font_size = 40
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.modulate = Color(1.0, 0.85, 0.4)
				l.position = Vector3(0, 1.1, 0)
				(e.nodo as Node3D).add_child(l)
		if e.nodo == null:
			continue
		var cerca := (e.nodo as Node3D).position.distance_to(p + Vector3.UP * 0.9) < 3.2
		if int(e.estado) == 0 and cerca:
			e.estado = 1
			run.hud.flash("ENCARGO · %s" % e.nombre)
			run.hud.hint("%s: %s" % [e.quien, e.pide])
			run.son("precursor", ["chime", 0.8, 0.7])
		if int(e.estado) == 1:
			for k: Dictionary in e.cosas:
				if k.cogida:
					continue
				if k.nodo == null:
					if Vector2(p.x - (k.xz as Vector2).x, p.z - (k.xz as Vector2).y).length() < 34.0:
						k.nodo = _posa(k.xz, p, esp, Color(1.0, 0.5, 0.2, 0.95))
					continue
				if (k.nodo as Node3D).position.distance_to(p + Vector3.UP * 0.9) < 1.9:
					k.cogida = true
					e.llevas = int(e.llevas) + 1
					(k.nodo as Node3D).queue_free()
					run.hud.flash("%s · %d DE %d" % [e.nombre, e.llevas, (e.cosas as Array).size()])
					run.son("precursor", ["chime", 1.0, 1.3])
			if int(e.llevas) == (e.cosas as Array).size() and cerca:
				e.estado = 2
				encargos_hechos += 1
				(e.nodo as Node3D).queue_free()
				run.hud.flash("%s · HECHO" % e.nombre)
				run.son("a_salvo", ["chime", 0.9, 0.9])
				run.registro(1, 0)

## La nota de la misión, para el final
func nota() -> String:
	return "APUESTAS %d/%d · PRECURSORES %d/%d · MIRADORES %d" % [hechos, objetivos.size(), cogidos, precursores.size(), miradores_vistos]

func _precursores(p: Vector3, run: SaltoRun) -> void:
	var esp := run.player.get_world_3d().direct_space_state
	for q: Dictionary in precursores:
		if q.cogido:
			continue
		var xz: Vector2 = q.xz
		if not q.puesto:
			if Vector2(p.x - xz.x, p.z - xz.y).length() > 34.0:
				continue
			var de := Vector3(xz.x, p.y + 70.0, xz.y)
			var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 120.0, 1))
			if r.is_empty():
				continue
			q.puesto = true
			var m := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.9, 0.9)
			m.mesh = qm
			var st := StandardMaterial3D.new()
			st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			st.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			st.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			st.albedo_texture = DimObra.mota()
			st.albedo_color = Color(0.45, 0.85, 1.0, 0.95)
			st.disable_fog = true
			m.material_override = st
			m.position = (r.position as Vector3) + Vector3.UP * 1.1
			add_child(m)
			q.nodo = m
		var n: MeshInstance3D = q.nodo
		n.scale = Vector3.ONE * (1.0 + 0.18 * sin(_t * 3.0 + xz.x))
		if n.position.distance_to(p + Vector3.UP * 0.9) < 1.9:
			q.cogido = true
			cogidos += 1
			n.queue_free()
			run.hud.flash("PRECURSOR · %d DE %d" % [cogidos, precursores.size()])
			run.son("precursor", ["chime", 1.0, 1.1])
			run.registro(0, 1)

func _cerca(p: Vector3, q: Vector3, r: float) -> bool:
	return Vector2(p.x - q.x, p.z - q.z).length() < r

## Cae el meteorito: el barrio se queda de noche y a oscuras, y al fondo sube una columna de luz
func _anochece(run: SaltoRun) -> void:
	BcnDistrito.noche = true
	env = BcnRun.ambiente()
	run.game.env.environment = env
	if not soles.is_empty():
		soles[0].basis = Basis.looking_at(-BcnRun.SOL_NOCHE.normalized())
		soles[0].light_color = Color(1.0, 0.60, 0.34)
		soles[0].light_energy = 1.2
	_faro = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.2, 160.0, 1.2)
	_faro.mesh = bm
	var st := StandardMaterial3D.new()
	st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st.albedo_color = Color(0.75, 0.5, 1.0, 0.55)
	st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	st.disable_fog = true
	_faro.material_override = st
	_faro.position = crater + Vector3(0, 80.0, 0)
	add_child(_faro)
	luz(crater + Vector3(0, 3.0, 0), Color(0.7, 0.45, 1.0), 6.0, 40.0)
	run.destello(1.0, 1.4, 1.0)
	run.tiembla(1.0, 0.5)
	run.son("meteorito_cae", ["quake", 1.0, 0.5])
	Settings.vibrate(200)

## La huida: tres focos barren las calles entre el cráter y casa
func _pon_focos() -> void:
	for i in 3:
		var l := SpotLight3D.new()
		l.light_color = Color(0.85, 0.92, 1.0)
		l.light_energy = 9.0
		l.spot_range = 70.0
		l.spot_angle = 9.0
		l.rotation.x = -PI * 0.5
		add_child(l)
		focos.append([l, float(i) * 2.1])

func _huida(dt: float, p: Vector3, run: SaltoRun) -> void:
	var eje := casa - crater
	var lado := Vector3(-eje.z, 0, eje.x).normalized()
	var pillado := false
	for i in focos.size():
		var c := crater.lerp(casa, float(i + 1) / 4.0) + lado * sin(_t * 0.5 + float(focos[i][1])) * 20.0
		(focos[i][0] as SpotLight3D).position = Vector3(c.x, p.y + 42.0, c.z)
		if _cerca(p, c, 6.0):
			pillado = true
	visto = visto + dt if pillado else maxf(visto - dt * 2.0, 0.0)
	if visto > 1.0:
		visto = 0.0
		run.hud.flash("OS HAN VISTO")
		run.caido()

func vive(_dt: float, _p: Vector3, run: SaltoRun) -> void:
	_t += _dt
	if _montado and alto_torre == 0.0:
		_busca += _dt
		if _busca > 1.0 and (_sitio_andamio(run) or _busca > 8.0):
			if alto_torre == 0.0:
				_andamio(llegada + Vector3(0, -0.2, 9.0))
		elif _busca > 1.0:
			_busca = 0.6                     # aún no hay suelo cargado alrededor: vuelve a mirar enseguida
	if _montado and alto_torre > 0.0:
		_mueve_brazo(_dt, run)
		if caseta == null and _caseta_t < 12.0:
			_caseta_t += _dt
			if fmod(_caseta_t, 1.0) < _dt:
				_sitio_caseta(run)
		elif caseta != null and not caseta.esta_rota and not _caseta_dicho and _cerca_xz(_p, caseta.global_position) < 6.5 and not run.pelicula.activa:
			_caseta_dicho = true
			run.hud.hint("TABLAS SUELTAS · Solo ceden con un mortal y la patada")
	if _montado and alto_torre > 0.0 and not run.pelicula.activa:
		var pe := run.pelicula
		_precursores(_p, run)
		_encargos(_p, run)
		_miradores(_p, run)
		match acto:
			1:
				_apuestas(_p, run)
			2:
				run.hud.objective("LA ANTENA", "El andamio de la obra, junto a casa. Hasta arriba del todo")
				if _cerca(_p, torre, 4.2) and _p.y > alto_torre - 0.3:
					acto = 3
					controles.append([Vector3(torre.x, alto_torre + 0.1, torre.z), Vector3.FORWARD])
					# arriba del todo: lo que hablan, el cielo (la estrella fugaz, «Esa viene») y el meteorito visto desde el espacio
					pe.rueda("g1_antena", [pe.espaldas(3.6, 28.0, 0.5, 2.2, 60.0, 5.0), {"cobertura": "k_03"},
						pe.espaldas(7.5, [24.0, 17.0], 2.0, 2.2, 70.0, 40.0).merged({"charla": "k_03b", "espera": true, "corte": true})], func() -> void:
						var arriba := [torre + Vector3(0, 400, 0), torre + Vector3(0, 900, -400)]
						pe.rueda("g1_meteoro", EscenaEspacio.planos(run, arriba), func() -> void:
							EscenaEspacio.fuera(run)
							run.destello(0.9, 0.7, 1.0)
							_anochece(run)
							run.charla.di("k_04", true)
							acto = 4))
			4:
				run.hud.objective("EL CRÁTER", "Ha caído en la Plaça Sant Jaume. La luz violeta marca el sitio")
				if _cerca(_p, crater, 8.0) and _p.y < crater.y + 6.0:            # en la plaza, no desde un tejado
					acto = 5
					controles.append([_p, Vector3.FORWARD])
					run.son("cubo", ["chime", 1.0, 0.6])
					pe.rueda("g1_crater", [pe.orbita(func() -> Vector3: return pe.medio() + Vector3.UP * 1.1, 3.4, 0.4, 1.6, 0.4, 5.0, 28.0), {"cobertura": "k_05"}], func() -> void:
						if is_instance_valid(_faro):
							_faro.visible = false
						_pon_focos()
						run.charla.di("k_06", true)
						run.titulo.muestra("A CASA")
						acto = 6)
			6:
				run.hud.objective("A CASA", "Con el cubo. Que no os coja ningún foco")
				_huida(_dt, _p, run)
				if _cerca(_p, casa, 5.0):
					acto = 7
					run.hud.objective("A SALVO", nota())
					run.son("a_salvo", ["chime", 0.9, 0.9])
					pe.rueda("g1_final", [pe.dos(3.0, 35.0, 1.0, 3.6, 0.5), pe.espaldas(5.0, [24.0, 16.0], 3.0, 3.0, 60.0, 14.0).merged({"son": "completado"})], func() -> void: run.termina())
			7:
				# capítulo hecho: no se sale a ningún menú. La ciudad queda libre, con su gente, sus sucesos y el capítulo siguiente
				if run._hecho and eventos == null and not run.charla.hablando():
					acto = 8
					eventos = EventosCiudad.monta(run, distrito)
					if eventos:
						eventos.capitulos = CapitulosCiudad.monta(eventos)
					run.hud.objective("BARCELONA", "Ciudad libre. El siguiente capítulo espera bajo la luz dorada")
	if not _montado:
		_montado = true
		distrito.monta(run.player)
		run.game.get_viewport().use_occlusion_culling = true
	if not _cita:
		# el mapa sale de datos abiertos: hay que decirlo, como hace el modo libre
		_cita = true
		var c := CanvasLayer.new()
		c.layer = 60
		var l := Label.new()
		l.text = "© OpenStreetMap contributors · %s · Poly Haven" % ("ICGC" if distrito.man.has("mar") else "IGN")
		l.add_theme_font_size_override("font_size", 8)
		l.modulate.a = 0.35
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -13
		l.offset_right = -6
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(l)
		add_child(c)
		var t := l.create_tween()
		t.tween_interval(6.0)
		t.tween_property(l, "modulate:a", 0.0, 1.0)
		t.tween_callback(c.queue_free)
