extends Node
## LA PELÍCULA DE BARCELONA. Rueda, barrio a barrio, la presentación del juego: el monumento desde el dron y los dos
## saltando delante de él. Cada barrio sale a su carpeta, fotograma a fotograma (30 por segundo); luego se montan.
##   godot --fixed-fps 60 --resolution 1280x720 res://tests/pelicula_bcn/rueda.tscn -- --barrio=<id> --out=<carpeta>
## (hace falta pantalla: con xvfb-run y --rendering-driver opengl3)

## Qué se rueda en cada barrio: el monumento (trozo de su nombre en el mapa), el rótulo, los trucos y, si toca, a quién se presenta
const PLAN := {
	"": {"sitio": "Catedral", "rotulo": ["BARRI GÒTIC", "LA CATEDRAL"], "trucos": ["corre:0.5", "cadena:roundoff,bhs,flip_back", "corre:0.3"], "carrera": 21.0, "camara": 6.0,
		"sello": true},
	"sagrada_f": {"sitio": "Basílica", "rotulo": ["EIXAMPLE", "LA SAGRADA FAMÍLIA"], "trucos": ["corre:0.7", "gainer", "corre:0.5", "cork", "corre:0.3"], "ficha": "j",
		"voz": ["Ese que corre por donde no hay calle es Máximo."]},
	"rambla": {"sitio": "Campanar", "alto": 54.0, "rotulo": ["LA RAMBLA", "SANTA MARIA DEL PI"], "trucos": ["corre:0.7", "lateral", "corre:0.5", "gainer", "corre:0.3"],
		"voz": ["Lleva ganándome desde marzo. Yo digo que le dejo."]},
	"arc": {"sitio": "Arc de Triomf", "rotulo": ["PASSEIG DE LLUÍS COMPANYS", "ARC DE TRIOMF"], "trucos": ["corre:0.7", "lateral", "corre:0.5", "cork", "corre:0.3"], "ficha": "s",
		"voz": ["Y el de detrás, el de la rodilla que suena, soy yo."]},
	"macba": {"sitio": "Museu d'Art", "rotulo": ["EL RAVAL", "MACBA"], "trucos": ["corre:0.5", "cadena:cartwheel,flip_back", "corre:0.5", "lateral", "corre:0.3"],
		"voz": ["Tengo un piso de cuarenta metros, una perra negra que manda más que yo y la manía de mirar al cielo."]},
	"forum": {"sitio": "Pèrgola", "rotulo": ["EL FÒRUM", "LA PÉRGOLA"], "trucos": ["corre:0.5", "cadena:roundoff,bhs,bhs,double_back", "corre:0.4"], "final": true,
		"voz": ["Siempre he pensado que ahí arriba tenía que haber algo más.", "Esa tarde dejó de ser una manía."]},
	"fabra": {"sitio": "Sant Pacià", "rotulo": ["SANT ANDREU", "FABRA I COATS"], "trucos": ["corre:0.8", "cork", "corre:0.5", "gainer", "corre:0.3"]},
}
const FICHAS := {"j": ["MÁXIMO", "", "«No mira abajo. Nunca.»"], "s": ["SEBASTIÁN «SEBAS»", "32 AÑOS", "«Paga las cenas.»"]}
const ORO := Color(1.0, 0.76, 0.16)
const HUESO := Color(0.95, 0.92, 0.86)

var game: Node
var run: BcnRun
var pl: PlayerController
var sebas: Companero
var acro: Acrobata
var ojo: Camera3D
var tinta: Control
var out := ""
var n := 0
var _rot: Array = []
var _rot_t := -99.0
var _ficha: Array = []
var _ficha_t := 0.0
var _flash := 0.0
var _negro := 0.0
var _fov := 0.0
var _voz: Array = []                    # lo que dice Sebas en off en este barrio
var _voz_t := -99.0
var _sello_t := -99.0
var gj: GestosCine
var gs: GestosCine

func _suelo(p: Vector3) -> Vector3:
	var esp := pl.get_world_3d().direct_space_state
	var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 80.0, 1))
	return r.position if not r.is_empty() else p

## La altura del suelo justo debajo (no la del tejado de al lado)
func _suelo_cerca(p: Vector3) -> float:
	var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * 12.0, 1))
	return (r.position as Vector3).y if not r.is_empty() else p.y

func _libre(de: Vector3, dir: Vector3, tope: float) -> float:
	var esp := pl.get_world_3d().direct_space_state
	var mejor := tope
	for alto: float in [0.5, 1.2]:
		var q := PhysicsRayQueryParameters3D.create(de + Vector3.UP * alto, de + Vector3.UP * alto + dir * tope, 1)
		q.exclude = [pl.get_rid()]
		var r := esp.intersect_ray(q)
		if not r.is_empty():
			mejor = minf(mejor, de.distance_to(r.position))
	return mejor

func _ve(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [pl.get_rid()]
	return pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Lo que no tiene colisión pero tapa igual: farolas, árboles, postes. Se apuntan una vez, alrededor de donde se rueda.
var _postes: Array = []                 # [Vector2 xz, radio, altura de la copa]

func _apunta_postes(centro: Vector3) -> void:
	_postes.clear()
	var cola: Array = [get_tree().root]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).is_visible_in_tree() and (nd as MultiMeshInstance3D).multimesh != null:
			var mm := (nd as MultiMeshInstance3D).multimesh
			if mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
				continue
			var caja := mm.mesh.get_aabb()
			if caja.size.y < 1.8:
				continue
			var cuenta := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in cuenta:
				var t := (nd as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i)
				var o := t * caja.get_center()
				if Vector2(o.x - centro.x, o.z - centro.z).length() < 45.0:
					var esc := t.basis.get_scale()
					_postes.append([Vector2(o.x, o.z), clampf(maxf(caja.size.x * esc.x, caja.size.z * esc.z) * 0.5, 0.2, 2.5), t.origin.y + caja.end.y * esc.y])
		elif nd is MeshInstance3D and (nd as MeshInstance3D).is_visible_in_tree() and (nd as MeshInstance3D).mesh != null and not pl.is_ancestor_of(nd) and not sebas.cuerpo.is_ancestor_of(nd):
			var c2 := (nd as MeshInstance3D).global_transform * (nd as MeshInstance3D).mesh.get_aabb()
			if c2.size.y >= 2.0 and maxf(c2.size.x, c2.size.z) < 3.2 and Vector2(c2.get_center().x - centro.x, c2.get_center().z - centro.z).length() < 45.0:
				_postes.append([Vector2(c2.get_center().x, c2.get_center().z), clampf(maxf(c2.size.x, c2.size.z) * 0.5, 0.2, 1.6), c2.end.y])
	print("POSTES ", _postes.size())

## Sebastián: «Quítale farolas, no parece la vida real con tanta farola». En el mapa van fundidas con el resto del
## mobiliario de parkour de cada sector (farolas de brazos, banderines, barras); en la película esa capa no se dibuja.
## Los sectores se cargan según se mueve el atleta: se repasa cada poco.
const SIN := ["parkour_detalle"]
func _sin_farolas() -> void:
	if OS.get_environment("FR_CON_FAROLAS") != "":
		return
	var cola: Array = [game]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if nd is MeshInstance3D and (nd as MeshInstance3D).visible:
			for trozo: String in SIN:
				if String(nd.name).contains(trozo):
					(nd as MeshInstance3D).visible = false

## Los trastos sueltos de la calle (jardineras, puestos, bancos, motos): por donde corren no puede haber ninguno,
## que el atleta los salta por su cuenta y se queda sin carrera para el mortal.
var _trastos: PackedVector2Array = []

func _apunta_trastos(centro: Vector3, radio: float) -> void:
	_trastos.clear()
	var cola: Array = [game]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).is_visible_in_tree() and (nd as MultiMeshInstance3D).multimesh != null:
			var mm := (nd as MultiMeshInstance3D).multimesh
			if mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
				continue
			var caja := mm.mesh.get_aabb()
			if caja.size.y < 0.4 or minf(caja.size.x, caja.size.z) < 0.2:
				continue                                   # palomas, halos, ropa tendida: no estorban
			var cuenta := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in cuenta:
				var o := (nd as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i) * caja.get_center()
				if absf(o.x - centro.x) < radio and absf(o.z - centro.z) < radio and o.y - centro.y < 6.0:
					_trastos.append(Vector2(o.x, o.z))
	print("TRASTOS ", _trastos.size())

func _pasillo_libre(de: Vector3, a: Vector3, ancho: float) -> bool:
	var a2 := Vector2(de.x, de.z)
	var d2 := Vector2(a.x, a.z) - a2
	var l2 := d2.length_squared()
	for q in _trastos:
		var u := clampf((q - a2).dot(d2) / l2, 0.0, 1.0)
		if (a2 + d2 * u).distance_to(q) < ancho:
			return false
	return true

## Lo que va fundido en las mallas del mapa y no choca (farolas, postes de banderines): una rejilla de celdas de medio
## metro con todo lo fino y vertical que hay alrededor. Se saca de los triángulos, una vez por barrio.
var _rej := {}

func _apunta_rejilla(centro: Vector3, radio: float) -> void:
	_rej.clear()
	var t0 := Time.get_ticks_msec()
	var tri := 0
	var cola: Array = [get_tree().root]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if not (nd is MeshInstance3D) or (nd as MeshInstance3D).mesh == null or not (nd as MeshInstance3D).is_visible_in_tree():
			continue
		if pl.is_ancestor_of(nd) or sebas.cuerpo.is_ancestor_of(nd):
			continue
		var gt := (nd as MeshInstance3D).global_transform
		var caja := gt * (nd as MeshInstance3D).mesh.get_aabb()
		if caja.position.x > centro.x + radio or caja.end.x < centro.x - radio or caja.position.z > centro.z + radio or caja.end.z < centro.z - radio:
			continue
		if caja.size.y < 0.5:
			continue
		var lc := gt.affine_inverse() * centro          # el centro, visto desde la malla: se descarta sin transformar
		var esc := gt.basis.get_scale().x
		var rl := radio / maxf(esc, 0.001)
		var f := (nd as MeshInstance3D).mesh.get_faces()
		var i := 0
		var fin := f.size() - 2
		while i < fin:
			var a := f[i]
			if absf(a.x - lc.x) < rl and absf(a.z - lc.z) < rl:
				var b := f[i + 1]
				var c := f[i + 2]
				var ab := b - a
				var ac := c - a
				var nrm := ab.cross(ac)
				var area := nrm.length() * 0.5
				if area > 0.0005 and area < 4.0 and absf(nrm.y) < nrm.length() * 0.5 and maxf(a.y, maxf(b.y, c.y)) - minf(a.y, minf(b.y, c.y)) > 0.5:
					tri += 1
					var n1 := clampi(ceili(ab.length() / 0.35), 1, 14)
					var n2 := clampi(ceili(ac.length() / 0.35), 1, 14)
					for u in n1 + 1:
						for v in n2 + 1:
							var fu := float(u) / n1
							var fv := float(v) / n2
							if fu + fv <= 1.001:
								var pw := gt * (a + ab * fu + ac * fv)
								_rej[Vector3i(floori(pw.x * 2.0), floori(pw.y * 2.0), floori(pw.z * 2.0))] = true
			i += 3
	print("REJILLA ", _rej.size(), " celdas de ", tri, " triángulos, ", Time.get_ticks_msec() - t0, " ms")

func _rej_libre(a: Vector3, b: Vector3) -> bool:
	if _rej.is_empty():
		return true
	var d := b - a
	var pasos := maxi(int(d.length() / 0.22), 1)
	var hasta := int(pasos * 0.93)                   # lo que está pegado a ellos sale con ellos, no delante
	for k in range(3, hasta):
		var pw := a + d * (float(k) / pasos)
		if _rej.has(Vector3i(floori(pw.x * 2.0), floori(pw.y * 2.0), floori(pw.z * 2.0))):
			return false
	return true

## Ve de a hasta b sin muros Y sin farolas ni árboles por medio
func _ve_limpio(a: Vector3, b: Vector3) -> bool:
	if not _ve(a, b):
		return false
	var q0 := PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF)      # también lo que choca en otras capas (farolas, cables)
	q0.collide_with_areas = false
	q0.exclude = [pl.get_rid()]
	var r0 := pl.get_world_3d().direct_space_state.intersect_ray(q0)
	if not r0.is_empty() and not sebas.cuerpo.is_ancestor_of(r0.collider) and r0.collider != sebas.cuerpo:
		return false
	var a2 := Vector2(a.x, a.z)
	var d2 := Vector2(b.x, b.z) - a2
	var l2 := d2.length_squared()
	if l2 < 0.01:
		return true
	for q: Array in _postes:
		var u := clampf(((q[0] as Vector2) - a2).dot(d2) / l2, 0.0, 1.0)
		if u > 0.96:
			continue                                # lo que está junto a ellos no los tapa: sale en plano con ellos
		if (a2 + d2 * u).distance_to(q[0]) < float(q[1]) + 0.3 and lerpf(a.y, b.y, u) < float(q[2]) + 0.2:
			return false
	return _rej_libre(a, b)

func _ve_a(p: Vector3, espera := 100) -> void:
	pl.set_spawn(Transform3D(Basis(), p + Vector3.UP * 0.4), Vector3.FORWARD)
	pl.respawn()
	for i in espera:
		await get_tree().physics_frame
		sebas.vive(1.0 / 60.0, false)

## Un fotograma de película: cada dos del juego, se dibuja y se guarda
var _par := 0
var cada := 1                           # --cada=N: ensayo rápido, un fotograma de cada N
func _fotograma(cam: Array, fov: float) -> void:
	sebas.vive(Engine.time_scale / 60.0, false)
	_par += 1
	ojo.look_at_from_position(cam[0], cam[1], Vector3.UP)
	ojo.fov = fov
	var dt := 1.0 / 60.0
	if _rot_t > -90.0: _rot_t += dt
	if _voz_t > -90.0: _voz_t += dt
	if _sello_t > -90.0: _sello_t += dt
	if not _ficha.is_empty(): _ficha_t += dt
	_flash = move_toward(_flash, 0.0, dt * 2.6)
	tinta.queue_redraw()
	if _par % 24 == 0:
		_sin_farolas()
	if _par % 2 == 0 and (n % cada != 0):
		n += 1                                           # ensayo: de cada tantos fotogramas solo se dibuja uno
		await get_tree().process_frame
	elif _par % 2 == 0:
		RenderingServer.render_loop_enabled = true      # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out, n], 0.93)
		n += 1
		RenderingServer.render_loop_enabled = false
	else:
		await get_tree().process_frame

func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var barrio := String(a.get("barrio", ""))
	out = String(a.get("out", ""))
	cada = maxi(int(a.get("cada", 1)), 1)
	var plan: Dictionary = PLAN[barrio]
	SaveData.reset_progress_for_tests()
	SaveData.progress.unlock_all = true
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	run = BcnRun.entrar(game, barrio)
	pl = game.player
	Settings.slow_motion = false
	Settings.parkour_auto = true
	game.camera.set_process(false)
	sebas = Companero.new()
	sebas.name = "Companero"
	run.root.add_child(sebas)
	sebas.monta(game)
	if is_instance_valid(sebas.rotulo):
		sebas.rotulo.visible = false
	for i in 60 * 8: await get_tree().physics_frame
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var capa := CanvasLayer.new()
	capa.layer = 90
	add_child(capa)
	tinta = Control.new()
	tinta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tinta.draw.connect(_pinta)
	capa.add_child(tinta)
	ojo = Camera3D.new()
	ojo.far = 4000.0
	add_child(ojo)
	ojo.make_current()
	acro = Acrobata.new(pl)
	game.router.scripted = acro.mando
	# --- el monumento
	var man: Dictionary = run.distrito.man
	var lugar := Vector3.ZERO
	for st: Dictionary in man.get("sitios", []):
		if String(st.nombre).contains(String(plan.sitio)):
			lugar = Vector3(float(st.x), float(st.y), float(st.z))
			break
	await _ve_a(_suelo(lugar + Vector3(14, 0, 14)), 200)
	var alto := 8.0
	var base := _suelo(lugar + Vector3(30, 0, 30)).y
	for dx in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for dz in [-16.0, -8.0, 0.0, 8.0, 16.0]:
			alto = maxf(alto, _suelo(lugar + Vector3(dx, 0, dz)).y - base)
	# (los edificios muy altos hay que mirarlos desde más arriba)
	for dx in [-12.0, 0.0, 12.0]:
		for dz in [-12.0, 0.0, 12.0]:
			var rr := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(lugar + Vector3(dx, 420.0, dz), lugar + Vector3(dx, -20.0, dz), 1))
			if not rr.is_empty():
				alto = maxf(alto, (rr.position as Vector3).y - base)
	alto = minf(alto, 175.0)
	if plan.has("alto"):
		alto = float(plan.alto)
	print("MONUMENTO ", plan.sitio, " en ", lugar, " alto ", alto)
	# --- la explanada: alrededor del monumento, a pie de calle, un sitio despejado desde el que se le vea y con carrera libre
	var esp := pl.get_world_3d().direct_space_state
	_sin_farolas()
	_apunta_rejilla(lugar, 135.0)
	_apunta_trastos(lugar, 135.0)
	var sitio := Vector3.ZERO
	var rumbo := Vector3.FORWARD
	var nota := -1.0
	for lejos: float in [34.0, 48.0, 62.0, 80.0, 100.0, 34.1, 48.1, 62.1, 80.1, 100.1, 125.1]:
		var exige_verlo := fmod(lejos, 1.0) < 0.05          # la segunda vuelta, si no hubo suerte, ya no pide verlo desde el suelo
		for k in 20:
			var an0 := TAU * k / 20.0
			var c := lugar + Vector3(cos(an0) * lejos, 0, sin(an0) * lejos)
			var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, lugar.y + 3.0, c.z), Vector3(c.x, lugar.y - 7.0, c.z), 1))
			if r.is_empty() or (r.normal as Vector3).y < 0.9:
				continue
			c = r.position
			if not esp.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3.UP * 0.4, c + Vector3.UP * 9.0, 1)).is_empty():
				continue                                   # algo encima: un soportal, un árbol, un toldo
			var al := lugar - c
			al.y = 0.0
			al = al.normalized()
			if exige_verlo and not _ve(c + Vector3.UP * 1.6, Vector3(lugar.x, base + alto + 2.0, lugar.z)):
				continue
			for j in 24:
				var dir := Vector3(cos(TAU * j / 24.0), 0, sin(TAU * j / 24.0))
				var largo := minf(_libre(c, dir, 40.0), 24.0) + minf(_libre(c, -dir, 40.0), 9.0)
				if largo < float(plan.get("carrera", 30.0)):
					continue
				# el suelo tiene que seguir ahí, y llano, a lo largo de la carrera
				var llano := true
				for paso: float in ([-8.0, 6.0, 14.0, 22.0] if float(plan.get("carrera", 30.0)) >= 30.0 else [-6.0, 5.0, 11.0]):
					var rs := esp.intersect_ray(PhysicsRayQueryParameters3D.create(c + dir * paso + Vector3.UP * 1.5, c + dir * paso + Vector3.DOWN * 1.5, 1))
					if rs.is_empty() or absf((rs.position as Vector3).y - c.y) > 0.25:
						llano = false
				if not llano or not _pasillo_libre(c - dir * 5.0, c + dir * 22.0, 1.9):
					continue
				var cam_libre := minf(_libre(c + dir * 6.0, -al, 14.0), _libre(c + dir * 14.0, -al, 14.0))
				if cam_libre < float(plan.get("camara", 8.5)):
					continue                               # la cámara va del lado contrario al monumento: que quepa
				var pts := (0.4 + 0.6 * absf(dir.cross(al).y)) * (1.3 - lejos / 200.0) * (0.6 + cam_libre / 30.0)
				# y que no sea un bosque de farolas: cuántas líneas quedan limpias desde donde iría la cámara
				var limpias := 0
				for paso2: float in [0.0, 4.0, 8.0, 12.0, 16.0]:
					for h3: float in [0.5, 1.2, 1.9]:
						if _rej_libre(c + dir * paso2 - al * 4.6 + Vector3.UP * 0.55, c + dir * paso2 + Vector3.UP * h3):
							limpias += 1
				pts *= 0.12 + pow(limpias / 15.0, 2.0)
				if pts > nota:
					nota = pts
					sitio = c
					rumbo = dir
		if nota > 0.0 and lejos >= 48.0:
			break
		if nota > 0.0 and not exige_verlo:
			break
	print("PLAZA ", sitio, " rumbo ", rumbo, " nota ", nota)
	if nota <= 0.0:
		print("SIN PLAZA")
		get_tree().quit(1)
		return
	var al_m := lugar - sitio
	al_m.y = 0.0
	var lejos_m := al_m.length()
	al_m = al_m.normalized()
	# --- TOMA 1: el dron, girando despacio alrededor del monumento, bajando un poco
	await _ve_a(sitio - rumbo * 8.0, 120)
	var radio := clampf(alto * 1.6, 85.0, 260.0)
	var centro := Vector3(lugar.x, base + alto * 0.48, lugar.z)
	var a0 := atan2(-al_m.z, -al_m.x) - 0.42                # empieza del lado de la plaza
	_rot = plan.rotulo
	_rot_t = -0.4 if not plan.has("sello") else -5.6
	if plan.has("sello"):
		_sello_t = -0.5
	if not plan.has("ficha"):
		_voz = plan.get("voz", [])
		_voz_t = -0.6
	_negro = 1.0
	var dura1 := 70 if not plan.has("sello") else 190
	for i in dura1 * 2:
		var u := float(i) / float(dura1 * 2 - 1)
		var e := u * u * (3.0 - 2.0 * u)
		var an := a0 + 0.62 * e
		var cam := centro + Vector3(cos(an) * radio * lerpf(1.0, 0.84, e), alto * lerpf(0.30, 0.16, e) + lerpf(38.0, 24.0, e), sin(an) * radio * lerpf(1.0, 0.84, e))
		_negro = move_toward(_negro, 0.0, 1.0 / 24.0)
		await _fotograma([cam, centro + Vector3(0, alto * 0.06, 0)], lerpf(46.0, 40.0, e))
	# --- TOMA 2: los dos, saltando delante del monumento. La cámara, baja, del lado contrario; el monumento, detrás
	acro.rumbo = rumbo
	acro.hechos.clear()
	acro.haz(plan.trucos)
	var quien := String(plan.get("ficha", ""))
	var presentado := false
	var lenta := 0.0
	var tope := 0
	# la cámara acompaña a los dos, a su lado y baja (del lado contrario al monumento, que queda detrás). Se prueban
	# varios sitios para ella y se queda el que no tiene nada delante en toda la carrera
	var lado := Vector3.ZERO
	var lejos_cam := 5.0
	var alto_cam := 0.8
	var mejor := -1.0
	_apunta_postes(sitio + rumbo * 7.0)
	var segundo: Array = []                         # si ningún sitio queda limpio del todo, el más limpio
	for giro: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95, 1.3, -1.3, PI, PI - 0.5, PI + 0.5]:
		for dist: float in [4.6, 6.0, 3.6]:
			for sube: float in [0.55, 1.2, 1.9]:
				var fuera := (-al_m).rotated(Vector3.UP, giro)
				if absf(fuera.dot(rumbo)) > 0.82:
					continue                               # de frente o de espaldas a la carrera no se ve el truco
				var claros := 0
				var total := 0
				for paso: float in [-5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0, 11.0, 13.0, 15.0, 17.0, 19.0]:
					var en := sitio + rumbo * paso
					var c := en + fuera * dist + Vector3.UP * sube
					for de_lado: float in [-1.3, 0.0, 1.3]:
						for h2: float in [0.3, 1.0, 1.9]:
							total += 1
							if _ve_limpio(c, en + rumbo.cross(Vector3.UP) * de_lado + Vector3.UP * h2):
								claros += 1
				var limpio := float(claros) / float(total)
				if limpio < 0.93:
					if segundo.is_empty() or limpio > float(segundo[0]):
						segundo = [limpio, fuera, dist, sube]
					continue
				var pts := limpio * 2.0 + cos(giro) * 1.0 - absf(sube - 0.55) * 0.12 - absf(dist - 4.6) * 0.05
				if pts > mejor:
					mejor = pts
					lado = fuera
					lejos_cam = dist
					alto_cam = sube
	if lado == Vector3.ZERO and not segundo.is_empty():
		lado = segundo[1]
		lejos_cam = float(segundo[2])
		alto_cam = float(segundo[3])
		mejor = -float(segundo[0])
	print("CÁMARA lado ", lado, " a ", lejos_cam, " m, alto ", alto_cam, " nota ", mejor)
	if lado == Vector3.ZERO:
		lado = -al_m
	if quien == "s":
		var su_lado := sebas.cuerpo.global_position - pl.global_position
		su_lado.y = 0.0
		if su_lado.length() > 0.3 and su_lado.normalized().dot(lado) < 0.0:
			var otro := -lado
			var libres := 0
			for paso: float in [0.0, 5.0, 10.0, 15.0]:
				if _ve(sitio + rumbo * paso + otro * lejos_cam + Vector3.UP * alto_cam, sitio + rumbo * paso + Vector3.UP * 1.0):
					libres += 1
			if libres >= 4:
				lado = otro
				print("CÁMARA al lado de Sebas")
	if plan.has("ficha"):                            # a quien se presenta se le nombra cuando sale
		_voz = plan.get("voz", [])
		_voz_t = -0.3
	var cam_s := Vector3.ZERO
	var mira_s := Vector3.ZERO
	while (not acro.libre() or lenta > 0.0) and tope < 60 * 22:
		tope += 1
		var pj := pl.global_position
		var ps := sebas.cuerpo.global_position
		var m := (pj + ps) * 0.5
		var gira: bool = pl.state == PlayerController.State.AIR and pl.tricks.active
		# a cámara lenta mientras giran; y a quien toca presentar, casi parado, con su nombre
		var quiere := 0.42 if gira or (ps.y - _suelo_cerca(ps) > 0.5) else 1.0
		if quien != "" and not presentado:
			var el := pj if quien == "j" else ps
			if el.y - _suelo_cerca(el) > 0.7 and (quien == "s" or gira):
				presentado = true
				lenta = 2.6
				_ficha = FICHAS[quien]
				_ficha_t = 0.0
				_flash = 0.6
		if lenta > 0.0:
			lenta -= 1.0 / 60.0
			quiere = 0.06
			if lenta <= 0.0:
				_ficha = []
		Engine.time_scale = move_toward(Engine.time_scale, quiere, 0.2)
		var con_ficha := quien != "" and presentado and lenta > 0.0
		var foco := (pj if quien == "j" else ps) if con_ficha else m
		# con la ficha, la cámara se le acerca y gira un poco a su alrededor: nada se para
		var giro_f := (2.6 - lenta) * 0.16 if con_ficha else 0.0
		var quiero_cam := Vector3(foco.x, sitio.y, foco.z) + lado.rotated(Vector3.UP, giro_f) * (lejos_cam * (0.72 if con_ficha else 1.0)) + Vector3.UP * alto_cam
		cam_s = quiero_cam if cam_s == Vector3.ZERO else cam_s.lerp(quiero_cam, 0.14)
		var quiero := foco + Vector3.UP * 1.1 + (rumbo.cross(Vector3.UP) * (0.9 if con_ficha else 0.0) * signf(rumbo.cross(Vector3.UP).dot(lado.cross(Vector3.UP)) + 0.001))
		mira_s = quiero if mira_s == Vector3.ZERO else mira_s.lerp(quiero, 0.2)
		var ancho := (pj.distance_to(ps) * 0.5 + 1.55) if not con_ficha else 1.5
		var fov := clampf(rad_to_deg(2.0 * atan(ancho / maxf(cam_s.distance_to(mira_s), 1.0))), 18.0, 58.0)
		_fov = fov if _fov == 0.0 else lerpf(_fov, fov, 0.08)
		await _fotograma([cam_s, mira_s], _fov)
	var tripode := cam_s
	if bool(plan.get("final", false)):
		await _despedida(rumbo, lado, lejos_cam, alto_cam, sitio.y)
		tripode = ojo.global_position
		mira_s = (pl.global_position + sebas.cuerpo.global_position) * 0.5 + Vector3.UP * 1.2
	Engine.time_scale = 1.0
	_ficha = []
	for i in 14:
		_negro = move_toward(_negro, 1.0, 1.0 / 12.0)
		await _fotograma([tripode, mira_s], _fov if not bool(plan.get("final", false)) else 32.0)
	print("TRUCOS ", acro.hechos, " caídas ", acro.caidas, " fotogramas ", n)
	get_tree().quit()

## El final: se paran uno frente a otro, chocan el puño y echan a andar. La cámara no deja de acercarse
func _despedida(rumbo: Vector3, lado: Vector3, lejos_cam: float, alto_cam: float, suelo_y: float) -> void:
	Engine.time_scale = 1.0
	game.router.scripted = func(i: InputIntent, _x: int) -> void: i.move = Vector2.ZERO
	for i in 24:
		var m0 := (pl.global_position + sebas.cuerpo.global_position) * 0.5
		await _fotograma([Vector3(m0.x, suelo_y, m0.z) + lado * lejos_cam + Vector3.UP * alto_cam, m0 + Vector3.UP * 1.1], _fov)
	var pj := pl.global_position
	var hacia := sebas.cuerpo.global_position - pj
	hacia.y = 0.0
	hacia = hacia.normalized() if hacia.length() > 0.2 else rumbo.cross(Vector3.UP)
	var ps := pj + hacia * 1.08
	var acto_j := Actuacion.new()
	game.rig.human.acto = acto_j
	acto_j.pon("idle_a", pj, (hacia * 0.8 + lado * 0.6).normalized(), 0.3, true)
	sebas.actua("idle_a", ps, (-hacia * 0.8 + lado * 0.6).normalized(), 0.3, true)
	gj = GestosCine.new()
	game.rig.human.skeleton.add_child(gj)
	gs = GestosCine.new()
	sebas.rig.human.skeleton.add_child(gs)
	var punto := (pj + ps) * 0.5 + Vector3.UP * 1.18 + lado * 0.2
	var m := (pj + ps) * 0.5
	var fr_j := (hacia * 0.8 + lado * 0.6).normalized()
	for i in 150:
		var u := i / 149.0
		if i == 24:
			gj.mano = 0 if hacia.dot(fr_j.cross(Vector3.UP)) > 0.0 else 1
			gs.mano = 1 - gj.mano
			gj.toca = punto
			gs.toca = punto
		if i == 52:
			_flash = 0.3
		if i == 84:
			gj.toca = null
			gs.toca = null
		var cam := Vector3(m.x, suelo_y, m.z) + lado * lerpf(lejos_cam * 0.8, lejos_cam * 0.62, u) + Vector3.UP * lerpf(alto_cam, 1.25, u)
		await _fotograma([cam, m + Vector3.UP * 1.2], lerpf(_fov, 30.0, u))
	# echan a andar, alejándose; la imagen se va a negro
	acto_j.para(0.3)
	sebas.acto.para(0.3)
	gj.queue_free()
	gs.queue_free()
	var por := rumbo
	var sitio_libre := 0.0
	for k in 16:
		var dir := Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0))
		var l := _libre(pl.global_position, dir, 30.0) * (1.0 + 0.35 * dir.dot(-lado))      # mejor alejándose de la cámara
		if l > sitio_libre:
			sitio_libre = l
			por = dir
	game.router.scripted = func(i: InputIntent, _x: int) -> void:
		pl.camera_yaw = 0.0
		i.move = Vector2(por.x, -por.z).normalized() * 0.42
	var cam_f := ojo.global_position
	for i in 110:
		var m2 := (pl.global_position + sebas.cuerpo.global_position) * 0.5
		if i > 80:
			_negro = move_toward(_negro, 1.0, 1.0 / 26.0)
		await _fotograma([cam_f, m2 + Vector3.UP * 1.2], 32.0)

static func _sale(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

func _pinta() -> void:
	var w := tinta.size.x
	var h := tinta.size.y
	var ci := tinta
	# bandas de cine
	var banda := maxf((h - w / 2.39) * 0.5, 0.0)
	ci.draw_rect(Rect2(0, 0, w, banda), Color.BLACK)
	ci.draw_rect(Rect2(0, h - banda, w, banda), Color.BLACK)
	# el rótulo del lugar: abajo a la izquierda, el barrio en oro y el sitio en grande
	if _rot_t > 0.0 and _rot.size() > 1 and _rot_t < 4.6 and _ficha.is_empty():
		var a := clampf(_rot_t / 0.35, 0.0, 1.0) * clampf((4.6 - _rot_t) / 0.6, 0.0, 1.0)
		var x := w * 0.07
		var y := h * 0.76
		var fl := int(h * 0.062)
		var ff := int(h * 0.027)
		var e := _sale(_rot_t / 0.6)
		ci.draw_rect(Rect2(x - fl * 0.42, y - (fl * 0.86 + ff * 1.4) * e, maxf(h * 0.005, 2.0), (fl * 0.98 + ff * 1.4) * e), Color(ORO, a))
		var fo := TituloCine.ancha(false, 700, 108, int(ff * 0.4))
		var fg := TituloCine.ancha(true, 800, 118, 0)
		var n1 := mini(int(_rot_t * 30.0), String(_rot[0]).length())
		ci.draw_string(fo, Vector2(x + 1.5, y - fl * 1.0 + 1.5), String(_rot[0]).substr(0, n1), HORIZONTAL_ALIGNMENT_LEFT, -1, ff, Color(0, 0, 0, a * 0.7))
		ci.draw_string(fo, Vector2(x, y - fl * 1.0), String(_rot[0]).substr(0, n1), HORIZONTAL_ALIGNMENT_LEFT, -1, ff, Color(ORO, a))
		ci.draw_string(fg, Vector2(x + 2.5 + (1.0 - e) * w * 0.02, y + 2.5), String(_rot[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fl, Color(0, 0, 0, a * 0.6))
		ci.draw_string(fg, Vector2(x + (1.0 - e) * w * 0.02, y), String(_rot[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fl, Color(1, 1, 1, a * e))
	# el sello del principio: BARCELONA y la fecha, que se escriben
	if _sello_t > 0.0 and _sello_t < 5.4:
		var a2 := clampf(_sello_t / 0.3, 0.0, 1.0) * clampf((5.4 - _sello_t) / 0.7, 0.0, 1.0)
		var xs := w * 0.07
		var ys := h * 0.74
		var fl2 := int(h * 0.078)
		var ff2 := int(h * 0.032)
		var fo2 := TituloCine.ancha(false, 700, 112, int(fl2 * 0.16))
		var n2 := mini(int(_sello_t * 16.0), 9)
		ci.draw_rect(Rect2(xs - fl2 * 0.42, ys - fl2 * 0.86 * _sale(_sello_t / 0.5), maxf(h * 0.005, 2.0), (fl2 * 0.95 + ff2 * 1.5) * _sale(_sello_t / 0.5)), Color(ORO, a2))
		ci.draw_string(fo2, Vector2(xs + 2, ys + 2), "BARCELONA".substr(0, n2), HORIZONTAL_ALIGNMENT_LEFT, -1, fl2, Color(0, 0, 0, a2 * 0.5))
		ci.draw_string(fo2, Vector2(xs, ys), "BARCELONA".substr(0, n2), HORIZONTAL_ALIGNMENT_LEFT, -1, fl2, Color(1, 1, 1, a2))
		var fecha := "29 de diciembre de 2026 · 18:40"
		var n3 := clampi(int((_sello_t - 0.75) * 26.0), 0, fecha.length())
		var f3 := HudEstilo.recta(ff2, 0.08, 500)
		ci.draw_string(f3, Vector2(xs + 1.5, ys + ff2 * 1.5 + 1.5), fecha.substr(0, n3), HORIZONTAL_ALIGNMENT_LEFT, -1, ff2, Color(0, 0, 0, a2 * 0.5))
		ci.draw_string(f3, Vector2(xs, ys + ff2 * 1.5), fecha.substr(0, n3), HORIZONTAL_ALIGNMENT_LEFT, -1, ff2, Color(HUESO, a2 * 0.95))
	# la voz de Sebas, en la banda de abajo: quién habla y lo que dice
	if _voz_t > 0.0 and not _voz.is_empty():
		var t0 := 0.0
		for frase: String in _voz:
			var d := clampf(1.0 + frase.length() / 16.0, 1.7, 9.0)
			if _voz_t >= t0 and _voz_t < t0 + d:
				var tv := _voz_t - t0
				var av := clampf(tv / 0.16, 0.0, 1.0) * clampf((d - tv) / 0.2, 0.0, 1.0)
				var fs := int(22.0 * h / 720.0)
				var ancho_v := minf(w * 0.74, 940.0 * h / 720.0)
				var fv := HudEstilo.recta(fs, 0.03, 600)
				var alto_t := fv.get_multiline_string_size(frase, HORIZONTAL_ALIGNMENT_CENTER, ancho_v, fs, 3).y
				var yv := h - banda * 0.5 - alto_t * 0.5 + 2.0
				ci.draw_string(HudEstilo.recta(int(12.0 * h / 720.0), 0.28, 700), Vector2((w - ancho_v) * 0.5, yv - 5.0), "SEBASTIÁN", HORIZONTAL_ALIGNMENT_CENTER, ancho_v, int(12.0 * h / 720.0), Color(Color("20bfff"), av * 0.95))
				ci.draw_multiline_string(fv, Vector2((w - ancho_v) * 0.5, yv + fs * 0.9), frase, HORIZONTAL_ALIGNMENT_CENTER, ancho_v, fs, 3, Color(1, 1, 1, av))
			t0 += d + 0.25
	# la ficha de quien se presenta
	if not _ficha.is_empty():
		var t := _ficha_t
		var e2 := _sale((t - 0.10) / 0.4)
		var fn := int(h * 0.088)
		var fq := int(h * 0.036)
		var fd := int(h * 0.026)
		var font := TituloCine.ancha(true, 800, 118, 0)
		var nombre := String(_ficha[0])
		var tw := font.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn).x
		if tw > w * 0.40:
			fn = int(fn * w * 0.40 / tw)
			tw = font.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn).x
		var x0 := w * 0.07 - (1.0 - e2) * w * 0.05
		var y0 := h * 0.56
		if String(_ficha[1]) != "":
			var fdato := TituloCine.ancha(false, 700, 108, int(fd * 0.35))
			ci.draw_string(fdato, Vector2(x0 + 1.5, y0 - fn * 0.98 + 1.5), String(_ficha[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fd, Color(0, 0, 0, e2 * 0.8))
			ci.draw_string(fdato, Vector2(x0, y0 - fn * 0.98), String(_ficha[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fd, Color(ORO, e2))
		ci.draw_string(font, Vector2(x0 + fn * 0.035, y0 + fn * 0.05), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn, Color(0, 0, 0, e2 * 0.6))
		ci.draw_string(font, Vector2(x0, y0), nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, fn, Color(1, 1, 1, e2))
		var yr := y0 + fn * 0.26
		ci.draw_rect(Rect2(x0, yr, tw * _sale((t - 0.25) / 0.45), maxf(h * 0.0045, 2.0)), Color(ORO, e2))
		var eq := _sale((t - 0.6) / 0.45)
		var fr := HudEstilo.recta(fq, 0.04, 500)
		ci.draw_string(fr, Vector2(x0 + 1.5, yr + fq * 1.75 + 1.5), String(_ficha[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, fq, Color(0, 0, 0, eq * 0.6))
		ci.draw_string(fr, Vector2(x0, yr + fq * 1.75), String(_ficha[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, fq, Color(HUESO, eq))
	if _flash > 0.01:
		ci.draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, _flash * _flash * 0.8))
	if _negro > 0.004:
		ci.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, _negro))
