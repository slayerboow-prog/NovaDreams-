extends Node
## EL TRÁILER DE PROJECT FREERUN: el plató. Rueda UN plano cada vez, con el juego de verdad y los mismos toques que da un
## jugador en la pantalla (nada se anima a mano), y lo guarda fotograma a fotograma (30 por segundo, 16:9, sin HUD ni
## bandas) junto con los sonidos que le tocan (pasos, saltos, recepciones). El montaje se hace después, fuera.
##   godot --fixed-fps 60 --resolution 1920x1080 res://tests/pelicula_bcn/trailer.tscn -- --plano=<id> --out=<carpeta>
##   --cada=N: ensayo (dibuja uno de cada N) · --lista: escribe los planos que hay
const S := PlayerController.State
## plano → [barrio, función, argumentos]
const PLANOS := {
	"aereo_sagrada": ["sagrada_f", "_aereo", ["Basílica", 1.25, 0.62, 0.20, 2.0, 0.35, 5.0]],
	"aereo_catedral": ["centro", "_aereo", ["Catedral", 1.5, 0.95, 0.42, -1.1, -0.30, 4.5]],
	"aereo_arc": ["arc", "_aereo", ["Arc de Triomf", 2.3, 1.5, 0.75, 0.4, 0.28, 4.0]],
	"aereo_forum": ["forum", "_aereo", ["Pèrgola", 2.4, 1.6, 0.9, 2.6, 0.30, 4.0]],
	"t_gainer": ["eix", "_truco", ["Casa Batlló", "Gainer", [Vector2(0, -1)], true, "heroica"]],
	"t_webster": ["mj", "_truco", ["Palau Nacional", "Webster", [Vector2(0, 1)], true, "frente"]],
	"t_sideflip": ["arc", "_truco", ["Arc de Triomf", "Sideflip", [Vector2(-1, 0)], true, "vuelta"]],
	"t_cork": ["centro", "_truco", ["Catedral", "Cork", [Vector2(0.7, -0.7)], true, "frente"]],
	"t_cork720": ["sagrada_f", "_truco", ["Basílica", "Cork 720", [Vector2(-0.7, -0.7), Vector2(-1, 0)], true, "lenta"]],
	"t_cheat": ["eix", "_truco", ["Casa Batlló", "Cheat Gainer", [Vector2(0, -1), Vector2(1, 0)], true, "vuelta"]],
	"t_piru": ["mj", "_truco", ["Font de la Plaça", "Piru", [Vector2(0, -1), Vector2.ZERO], true, "heroica"]],
	"t_cadena": ["forum", "_cadena", ["Pèrgola"]],
	"prueba": ["sagrada_f", "_prueba", ["Basílica"]],
	"retrato": ["centro", "_retrato", ["Catedral"]],
	"arranque": ["arc", "_arranque", ["Arc de Triomf"]],
	"pareja_lateral": ["arc", "_pareja", ["Arc de Triomf", "lateral"]],
	"pareja_frontal": ["forum", "_pareja", ["Pèrgola", "frontal"]],
	"final": ["arc", "_final", ["Arc de Triomf"]],
	"r_esprint_freno": ["?", "_receta", ["esprint_freno", "lateral", [3.4, 0.55, 0.0, 0.0], 0, 330, true]],
	"r_pivote": ["?", "_receta", ["pivote", "lateral", [5.5, 0.9, 0.0, 0.0], 60, 480, false]],
	"r_vault_kong": ["?", "_receta", ["vault_kong", "fija", [3.2, 0.6, 9.5, 0.0], 20, 170, false]],
	"r_vault_speed": ["?", "_receta", ["vault_speed", "lateral", [4.2, 0.8, 0.0, 0.0], 30, 180, false]],
	"r_doble_kong": ["?", "_receta", ["doble_kong", "fija", [3.0, 0.6, 9.0, 0.0], 20, 190, false]],
	"r_precision": ["?", "_receta", ["precision_pilares", "lateral", [5.2, 1.5, 0.0, 0.0], 30, 330, false]],
	"r_wallrun": ["?", "_receta", ["wallrun", "fija", [1.6, 0.9, 12.5, -1.0], 30, 190, false]],
	"r_wallrun_salto": ["?", "_receta", ["wallrun_salto", "trasera", [3.6, 1.3, 0.0, -1.0], 20, 215, false]],
	"r_wallflip": ["?", "_receta", ["wallflip", "fija", [2.2, 0.8, 14.0, -1.0], 40, 220, false]],
	"r_tictac": ["?", "_receta", ["tictac", "lateral", [4.0, 0.9, 0.0, 0.0], 20, 190, false]],
	"r_trepa": ["?", "_receta", ["trepa_muro", "lateral", [6.0, 1.8, 0.0, 0.0], 30, 330, false]],
	"r_barras": ["?", "_receta", ["barras", "lateral", [5.0, 1.7, 0.0, 0.0], 10, 300, false]],
	"r_muscle_up": ["?", "_receta", ["muscle_up", "lateral", [4.5, 1.9, 0.0, 0.0], 10, 330, false]],
	"r_baranda": ["?", "_receta", ["baranda", "lateral", [4.6, 1.0, 0.0, 0.0], 20, 330, false]],
	"r_cadena": ["?", "_receta", ["cadena", "lateral", [6.0, 0.6, 0.0, 0.0], 0, 360, false]],
	"r_viga": ["?", "_receta", ["viga", "dron", [5.0, 2.6, 0.0, 0.0], 100, 400, false]],
	"r_azotea_salto": ["?", "_receta", ["azotea_salto", "dron", [4.4, 1.7, 0.0, 0.0], 40, 280, false]],
	"r_azotea_rueda": ["?", "_receta", ["azotea_rueda", "lateral", [6.0, 1.2, 0.0, 0.0], 60, 240, false]],
	"r_tobogan": ["?", "_receta", ["tobogan", "frontal", [6.5, 0.2, 0.0, 0.0], 150, 420, false]],
	"r_kipup": ["?", "_receta", ["caida_kipup", "lateral", [4.2, 0.8, 0.0, 0.0], 20, 230, false]],
	"r_heroe": ["?", "_receta", ["heroe", "heroe", [5.5, 0.35, 0.0, 0.0], 20, 460, false]],
	"r_caida_rueda": ["?", "_receta", ["caida_rueda", "lateral", [5.0, 1.0, 0.0, 0.0], 40, 200, false]],
	"final_sagrada": ["sagrada_f", "_final", ["Basílica"]],
}

var game: Node
var run: BcnRun
var pl: PlayerController
var sebas: Companero
var ojo: Camera3D
var out := ""
var cada := 1
var seco := false                       # --seco: ensayo sin dibujar (se puede en headless)
var paso_f := 1                         # 1: 60 fotogramas por segundo (lo normal) · 2: 30 (--fps=30)
var n := 0
var tt := 0.0                           # segundos de vídeo rodados
var ev: Array = []                      # [t, tipo, valor]: lo que suena
var hechos: Array = []                  # los movimientos que el juego ha reconocido
var _cam := Callable()                  # func() -> [pos, mira, fov]
var _fin := false                       # el piloto ha acabado
var _paso := 0.0
var _aire := false
var _ps := Vector3.ZERO                 # el atleta, suavizado (para que la cámara no tiemble con cada zancada)
var _con_sebas := false
var _guardar := true                    # la cámara se aparta de lo que tenga delante (en las aéreas no hace falta: va por el aire)
var SOL := Vector3(0.652, 0.30, -0.758)
var _trastos: PackedVector2Array = []
var _barras: PackedVector2Array = []

# ------------------------------------------------------------------ utilidades del sitio

func f(k: int) -> void:
	for i in k:
		await get_tree().physics_frame

func _suelo(p: Vector3) -> Vector3:
	var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 80.0, 1))
	return r.position if not r.is_empty() else p

func _rayo(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var fuera: Array[RID] = [pl.get_rid()]
	q.exclude = fuera
	return pl.get_world_3d().direct_space_state.intersect_ray(q)

func _ve(a: Vector3, b: Vector3) -> bool:
	return _rayo(a, b).is_empty()

func _libre(de: Vector3, dir: Vector3, tope: float) -> float:
	var r := _rayo(de, de + dir * tope)
	return tope if r.is_empty() else de.distance_to(r.position)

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
				continue
			var cuenta := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in cuenta:
				var o := (nd as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i) * caja.get_center()
				if absf(o.x - centro.x) < radio and absf(o.z - centro.z) < radio:
					_trastos.append(Vector2(o.x, o.z))

func _pasillo(nube: PackedVector2Array, de: Vector3, a: Vector3, ancho: float) -> bool:
	var a2 := Vector2(de.x, de.z)
	var d2 := Vector2(a.x, a.z) - a2
	var l2 := d2.length_squared()
	for q in nube:
		var u := clampf((q - a2).dot(d2) / l2, 0.0, 1.0)
		if (a2 + d2 * u).distance_to(q) < ancho:
			return false
	return true

## Nada por encima del camino (barras, ramas, cables): el atleta se agarra solo a lo que le pase a mano en el aire
func _techo_libre(c: Vector3, dir: Vector3, largo: float) -> bool:
	var esp := pl.get_world_3d().direct_space_state
	var lado := dir.cross(Vector3.UP)
	var d := -2.0
	while d <= largo:
		for l: float in [-0.7, 0.0, 0.7]:
			var q := PhysicsRayQueryParameters3D.create(c + dir * d + lado * l + Vector3.UP * 5.2, c + dir * d + lado * l + Vector3.UP * 1.25, 0xFFFFFFFF)
			var fuera: Array[RID] = [pl.get_rid()]
			q.exclude = fuera
			if not esp.intersect_ray(q).is_empty():
				return false
		d += 0.3
	return true

## El monumento (por un trozo de su nombre en el mapa): dónde está y cuánto levanta
func _monumento(trozo: String) -> Dictionary:
	var lugar := Vector3.ZERO
	for st: Dictionary in run.distrito.man.get("sitios", []):
		if String(st.nombre).contains(trozo):
			lugar = Vector3(float(st.x), float(st.y), float(st.z))
			break
	await _ve_a(_suelo(lugar + Vector3(14, 0, 14)), 150)
	var base := _suelo(lugar + Vector3(30, 0, 30)).y
	var alto := 8.0
	for dx in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for dz in [-16.0, -8.0, 0.0, 8.0, 16.0]:
			var rr := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(lugar + Vector3(dx, 420.0, dz), lugar + Vector3(dx, -20.0, dz), 1))
			if not rr.is_empty():
				alto = maxf(alto, (rr.position as Vector3).y - base)
	return {"lugar": Vector3(lugar.x, base, lugar.z), "alto": minf(alto, 175.0)}

## Un sitio llano y despejado cerca del monumento, con `carrera` metros libres y el monumento a la vista
func _explanada(m: Dictionary, carrera: float) -> Dictionary:
	var lugar: Vector3 = m.lugar
	_apunta_trastos(lugar, 140.0)
	var mejor := {}
	var nota := -1.0
	var cuenta := [0, 0, 0, 0, 0, 0]           # por qué se descartan: muro, suelo, trastos, barras, cámara, sombra
	for lejos: float in [30.0, 36.0, 42.0, 48.0, 55.0, 62.0, 70.0, 78.0, 87.0, 96.0, 106.0, 118.0, 130.0]:
		for k in 36:
			var an := TAU * k / 36.0
			var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(lugar.x + cos(an) * lejos, lugar.y + 4.0, lugar.z + sin(an) * lejos), Vector3(lugar.x + cos(an) * lejos, lugar.y - 7.0, lugar.z + sin(an) * lejos), 1))
			if r.is_empty() or (r.normal as Vector3).y < 0.9:
				continue
			var c: Vector3 = r.position
			if absf(c.y - lugar.y) > 3.5:
				continue                                   # a pie de calle: nada de tejados ni terrazas del propio monumento
			var se_ve := _ve(c + Vector3.UP * 1.6, lugar + Vector3.UP * (float(m.alto) + 2.0))
			var al := lugar - c
			al.y = 0.0
			al = al.normalized()
			for j in 24:
				var dir := Vector3(cos(TAU * j / 24.0), 0, sin(TAU * j / 24.0))
				if absf(dir.dot(al)) > 0.72:
					continue                               # se corre de lado al monumento: queda detrás, en el plano lateral
				var ok := true
				for h: float in [0.35, 1.0, 1.7, 2.6]:
					if _libre(c + Vector3.UP * h - dir * 2.0, dir, carrera + 4.0) < carrera + 3.5:
						ok = false
				if not ok:
					cuenta[0] += 1
					continue
				for paso: float in [0.0, 4.0, 8.0, 12.0, 16.0, 20.0]:
					if paso > carrera:
						break
					var rs := _rayo(c + dir * paso + Vector3.UP * 1.5, c + dir * paso + Vector3.DOWN * 1.5)
					if rs.is_empty() or absf((rs.position as Vector3).y - c.y) > 0.2:
						ok = false
				if not ok:
					cuenta[1] += 1
					continue
				if not _pasillo(_trastos, c - dir * 2.0, c + dir * (carrera + 2.0), 1.7):
					cuenta[2] += 1
					continue
				if not _pasillo(_barras, c - dir * 2.0, c + dir * (carrera + 7.0), 2.2) or not _techo_libre(c, dir, carrera + 7.0):
					cuenta[3] += 1
					continue
				var hueco := minf(_libre(c + dir * carrera * 0.5 + Vector3.UP, -al, 12.0), _libre(c + Vector3.UP, -al, 12.0))
				if hueco < 5.0:
					cuenta[4] += 1
					continue                               # la cámara va del lado contrario al monumento: que quepa
				var pts := (1.3 - lejos / 260.0) * (0.5 + hueco / 24.0) * (1.0 - absf(dir.dot(al)) * 0.6) * (1.0 if se_ve else 0.3)
				if pts > nota:
					nota = pts
					mejor = {"sitio": c, "rumbo": dir, "al": al, "hueco": hueco}
	print("EXPLANADA ", mejor, " nota ", nota, " descartes ", cuenta)
	return mejor

## El sol, puesto para este plano: bajo y de tres cuartos, por el lado de la cámara, y que dé de lleno en la carrera
func _pon_sol(c: Vector3, dir: Vector3, largo: float, lado: Vector3) -> void:
	var mejor := SOL
	var nota := -1.0
	for alto: float in [0.36, 0.5, 0.7]:
		for k in 18:
			var an := TAU * k / 18.0
			var sol := Vector3(cos(an), alto, sin(an)).normalized()
			var da := 0
			for paso: float in [0.0, largo * 0.35, largo * 0.7, largo]:
				if _ve(c + dir * paso + Vector3.UP * 1.2, c + dir * paso + Vector3.UP * 1.2 + sol * 400.0):
					da += 1
			var llano := Vector3(sol.x, 0, sol.z).normalized()
			var pts := da * 10.0 + (1.0 - absf(llano.dot(lado) - 0.45)) * 3.0 + absf(llano.dot(dir)) * 1.5 - alto * 4.0
			if pts > nota:
				nota = pts
				mejor = sol
	SOL = mejor
	(game.sun as DirectionalLight3D).basis = Basis.looking_at(-SOL)
	print("SOL ", SOL, " nota ", nota)

func _ve_a(p: Vector3, espera := 100, mira := Vector3.FORWARD) -> void:
	run.distrito.reparte(p, true)
	pl.set_spawn(Transform3D(Basis(), p + Vector3.UP * 0.3), mira)
	pl.respawn()
	pl.camera_yaw = atan2(-mira.x, -mira.z)
	for i in espera:
		await get_tree().physics_frame
		if _con_sebas:
			sebas.vive(1.0 / 60.0, false)
	_ps = pl.global_position

## En el tráiler la ciudad sale sin la capa de mobiliario de parkour (farolas de brazos, banderines) en los planos de plaza
func _mobiliario(se_ve: bool) -> void:
	var cola: Array = [game]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if nd is MeshInstance3D and String(nd.name).contains("parkour_detalle"):
			(nd as MeshInstance3D).visible = se_ve

# ------------------------------------------------------------------ el mando (lo mismo que mandan los botones del juego)

var m_move := Vector2.ZERO              # joystick izquierdo (y = adelante, según hacia dónde mira la cámara del juego)
var m_sprint := false
var m_jump := false                     # SALTO (un toque)
var m_jump_held := false
var m_flick := Vector2.ZERO             # el gesto de mortal sobre SALTO (un toque)
var m_kick := false                     # segundo toque de SALTO en el aire: giro
var acro: Acrobata                      # las cadenas de suelo (rondada, flic-flac…) las lleva ella

var _rec := {}                          # la receta de parkour que se está rodando (RecetasBcn)
var _rec_f := 0
func _mando(i: InputIntent, x: int) -> void:
	if not _rec.is_empty():
		if _rec_f < int(_rec.frames):
			(_rec.mando as Callable).call(i, _rec_f, pl)
		_rec_f += 1
		return
	if acro != null and not acro.libre():
		acro.mando(i, x)
		return
	i.move = m_move
	i.sprint = m_sprint
	i.jump_held = m_jump_held
	i.tuck = false; i.action_held = false; i.rot = Vector2.ZERO; i.twist = 0.0
	if m_jump:
		i.jump_pressed = true
		m_jump = false
	if m_flick != Vector2.ZERO:
		i.flick = m_flick
		m_flick = Vector2.ZERO
	if m_kick:
		i.kick = true
		m_kick = false

func joystick(si: bool) -> void:
	m_move = Vector2(0, 1) if si else Vector2.ZERO
	m_sprint = si

## SALTO y gesto: cada gesto es un mortal; Vector2.ZERO = otro toque de SALTO en el aire (giro)
func gesto(gestos: Array) -> void:
	Settings.trick_controls = 1                      # «solo gestos»: las diagonales son cork y aerial
	var d0: Vector2 = gestos[0]
	m_jump = true
	if d0 != Vector2.ZERO:
		m_flick = d0.normalized()
	else:
		await f(9)
		m_kick = true
	for si in range(1, gestos.size()):
		await f(10)
		var dv: Vector2 = gestos[si]
		if dv == Vector2.ZERO:
			m_kick = true
		else:
			m_flick = dv.normalized()
	await tierra()

## Espera a que despegue y vuelva a pisar
func tierra() -> void:
	var volo := false
	for i in 260:
		await f(1)
		if pl.state in [S.AIR, S.SKILL]:
			volo = true
		elif volo:
			return

# ------------------------------------------------------------------ rodar

## La cámara no atraviesa nada: si hay algo entre ella y a quien mira, se queda delante de eso
var _tapado := 0
var _corr := Vector3.ZERO
func _guarda(pos: Vector3, mira: Vector3) -> Vector3:
	# Un poste que cruza por delante un instante es cine; lo que no puede ser es quedarse detrás de un muro. Solo se
	# corrige si lleva tapada un rato, y sin saltos: la corrección entra y sale poco a poco.
	var quiere := Vector3.ZERO
	var r := _rayo(mira, pos)
	var pies := pl.global_position + Vector3.UP * 0.25
	if not r.is_empty() or not _ve(pos, pies):
		_tapado += 1
	else:
		_tapado = 0
	if _tapado >= 8:
		var p2 := pos
		for k in 7:
			if _ve(p2, pies):
				break
			p2.y += 0.35
		var r2 := _rayo(mira, p2)
		if not r2.is_empty():
			p2 = (r2.position as Vector3) + (mira - p2).normalized() * 0.4
		quiere = p2 - pos
	_corr = _corr.lerp(quiere, 0.12)
	pos += _corr
	var s := _rayo(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 0.3)
	if not s.is_empty():
		pos.y = maxf(pos.y, (s.position as Vector3).y + 0.3)
	return pos

func _suena() -> void:
	var v := Vector3(pl.velocity.x, 0, pl.velocity.z).length()
	if pl.state == S.GROUND and v > 1.0:
		_paso += v / 60.0 * Engine.time_scale
		var zancada := lerpf(0.72, 1.25, clampf(v / 8.0, 0.0, 1.0))
		if _paso >= zancada:
			_paso = 0.0
			ev.append([snappedf(tt, 0.001), "paso", snappedf(v, 0.1)])
	var aire: bool = pl.state == S.AIR
	if aire != _aire:
		_aire = aire
		ev.append([snappedf(tt, 0.001), "aire_ini" if aire else "aire_fin", 0])
		if aire:
			ev.append([snappedf(tt, 0.001), "salto", 0])

## Rueda hasta que el piloto acabe (más una cola) o hasta `tope` segundos de vídeo
func rueda(tope: float, cola := 0.5) -> void:
	if not seco and n == 0:                         # un fotograma de calentamiento, que no se guarda
		var c0: Array = _cam.call()
		ojo.look_at_from_position(c0[0], c0[1], Vector3.UP)
		ojo.fov = c0[2]
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
	var k := 0
	var resto := -1.0
	while tt < tope:
		await get_tree().physics_frame
		k += 1
		if _con_sebas:
			sebas.vive(Engine.time_scale / 60.0, false)
		run.distrito.reparte(pl.global_position)
		_ps = _ps.lerp(pl.global_position, 0.22)
		_suena()
		if k % 30 == 1:
			for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
				(cl as CanvasLayer).visible = false
		tt += 1.0 / 60.0
		if _fin:
			if resto < 0.0:
				resto = cola
			resto -= 1.0 / 60.0
			if resto <= 0.0:
				break
		if k % paso_f == 0:
			var c: Array = _cam.call()
			var pos: Vector3 = _guarda(c[0], c[1]) if _guardar else c[0]
			ojo.look_at_from_position(pos, c[1], Vector3.UP)
			ojo.fov = c[2]
			if n % cada == 0 and not seco:
				RenderingServer.render_loop_enabled = true      # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out, n], 0.95)
				RenderingServer.render_loop_enabled = false
			n += 1

# ------------------------------------------------------------------ los planos

## Vista de dron del monumento: una vuelta corta y lenta, acercándose. Sin nadie.
func _aereo(trozo: String, r0: float, r1: float, sube: float, an0: float, giro: float, dura: float) -> void:
	var m: Dictionary = await _monumento(trozo)
	var centro: Vector3 = m.lugar
	var alto: float = m.alto
	_mobiliario(false)
	await f(60)
	_fin = false
	_guardar = false
	var t0 := tt
	_cam = func() -> Array:
		var u := clampf((tt - t0) / dura, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var an := an0 + giro * (0.35 * u + 0.65 * e)
		var radio := maxf(alto, 40.0) * lerpf(r0, r1, e)
		var cam := centro + Vector3(cos(an) * radio, alto * lerpf(sube + 0.25, sube, e) + 10.0, sin(an) * radio)
		return [cam, centro + Vector3.UP * alto * 0.52, lerpf(46.0, 40.0, e)]
	await rueda(tt + dura)

func _estilo(como: String, sp: Dictionary, corre: bool) -> void:
	var rumbo: Vector3 = sp.rumbo
	var lado: Vector3 = -(sp.al as Vector3)
	var sitio: Vector3 = sp.sitio
	var t0 := tt
	var hueco: float = minf(float(sp.hueco) - 1.0, 9.0)
	match como:
		"lateral":
			_cam = func() -> Array:
				return [_ps + lado * minf(4.3, hueco) + Vector3.UP * 0.75 + rumbo * 0.9, _ps + Vector3.UP * 1.1 + rumbo * 0.7, 36.0]
		"bajo":
			var fijo := sitio + rumbo * (11.5 if corre else 8.2) + lado * 1.3 + Vector3.UP * 0.5
			_cam = func() -> Array:
				return [fijo, pl.global_position + Vector3.UP * 1.25, 46.0 if corre else 52.0]
		"trasera":
			_cam = func() -> Array:
				return [_ps - rumbo * 3.1 + lado * 1.0 + Vector3.UP * 1.0, _ps + rumbo * 2.0 + Vector3.UP * 1.25, 46.0]
		"orbita":
			_cam = func() -> Array:
				var an := 0.5 + (tt - t0) * 0.55
				return [_ps + (lado * cos(an) + rumbo * sin(an)) * minf(3.9, hueco) + Vector3.UP * (0.8 + 0.25 * sin(an)), _ps + Vector3.UP * 1.1, 40.0]
		"heroica":
			# baja y pegada, por delante: el atleta crece en cuadro con el monumento detrás
			_cam = func() -> Array:
				return [_ps + lado * minf(3.1, hueco) + rumbo * 2.2 + Vector3.UP * 0.28, _ps + Vector3.UP * 1.25 - lado * 2.0, 52.0]
		"frente":
			# espera en el suelo y él viene de frente: el truco le pasa por encima
			var espera := sitio + rumbo * 13.5 + lado * 0.9 + Vector3.UP * 0.25
			_cam = func() -> Array:
				return [espera, pl.global_position + Vector3.UP * 1.3, 50.0]
		"vuelta":
			# travelling que lo adelanta girando a su alrededor mientras corre y gira
			_cam = func() -> Array:
				var an := -0.9 + (tt - t0) * 0.7
				return [_ps + (lado * cos(an) + rumbo * sin(an)) * minf(3.4, hueco) + Vector3.UP * (0.45 + 0.35 * sin(an * 0.7 + 1.0)), _ps + Vector3.UP * 1.2, 46.0]
		"grua", "lenta":
			_cam = func() -> Array:
				var u := clampf((tt - t0) / 3.2, 0.0, 1.0)
				var e := u * u * (3.0 - 2.0 * u)
				return [_ps + lado * minf(lerpf(3.6, 5.6, e), hueco) + rumbo * lerpf(2.4, 0.6, e) + Vector3.UP * lerpf(0.4, 1.9, e), _ps + Vector3.UP * lerpf(1.15, 1.4, e), lerpf(38.0, 44.0, e)]

func _prepara_truco(trozo: String, carrera: float, corre: bool) -> Dictionary:
	var m: Dictionary = await _monumento(trozo)
	_mobiliario(false)
	var sp: Dictionary = _explanada(m, carrera)
	if sp.is_empty():
		print("SIN EXPLANADA")
		get_tree().quit(1)
		return {}
	var rumbo: Vector3 = sp.rumbo
	_pon_sol(sp.sitio, rumbo, carrera, -(sp.al as Vector3))
	await _ve_a((sp.sitio as Vector3) - rumbo * (0.0 if corre else -5.0), 90, rumbo)
	return sp

## Un truco de gesto (SALTO + deslizar), parado o con carrera
func _truco(trozo: String, nombre: String, gestos: Array, corre: bool, cam: String) -> void:
	var sp: Dictionary = await _prepara_truco(trozo, 20.0 if corre else 12.0, corre)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	_estilo(cam, sp, corre)
	_fin = false
	var piloto := func() -> void:
		await f(18)
		if corre:
			joystick(true)
			for k in 110:
				await f(1)
				if k > 45 and pl.speed() > 6.4:
					break
		if cam == "lenta":                              # el único momento a cámara lenta: el más difícil
			_lenta(0.30, 1.2, 8 + 10 * gestos.size())
		await gesto(gestos)
		joystick(true)                                  # cae y sigue corriendo: el plano se corta en marcha
		await f(50)
		_fin = true
		await f(30)
		joystick(false)
	piloto.call()
	await rueda(tt + 9.0, 0.3)
	print("PLANO ", nombre, " → ", hechos, " ", "BIEN" if str(hechos).contains(nombre) else "MAL")

func _lenta(cuanto: float, dura: float, tras: int) -> void:
	await f(tras)                                    # cuando ya están dados todos los toques
	Engine.time_scale = cuanto
	ev.append([snappedf(tt, 0.001), "silencio_ini", 0])
	await f(int(dura * 60.0))
	Engine.time_scale = 1.0
	ev.append([snappedf(tt, 0.001), "silencio_fin", 0])

## Rondada · flic-flac · mortal atrás, con la palanca derecha
func _cadena(trozo: String) -> void:
	var sp: Dictionary = await _prepara_truco(trozo, 24.0, true)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	_estilo("lateral", sp, true)
	_fin = false
	var piloto := func() -> void:
		await f(18)
		joystick(true)
		await f(40)
		joystick(false)
		acro.rumbo = sp.rumbo
		acro.haz(["cadena:roundoff,bhs,flip_back"])
		while not acro.libre():
			await f(1)
		pl.camera_yaw = atan2(-(sp.rumbo as Vector3).x, -(sp.rumbo as Vector3).z)
		await f(40)
		_fin = true
	piloto.call()
	await rueda(tt + 12.0, 0.3)
	print("PLANO cadena → ", hechos, " ", "BIEN" if str(hechos).contains("Round-off") and str(hechos).contains("Backflip") else "MAL")

func _trae_sebas() -> void:
	sebas = Companero.new()
	sebas.name = "Companero"
	run.root.add_child(sebas)
	sebas.monta(game)
	if is_instance_valid(sebas.rotulo):
		sebas.rotulo.visible = false
	_con_sebas = true
	for i in 30:
		await get_tree().physics_frame
		sebas.vive(1.0 / 60.0, false)

## Los dos parados en lo alto, mirando la ciudad: primer plano que se acerca despacio
func _retrato(trozo: String) -> void:
	await _trae_sebas()
	var sp: Dictionary = await _prepara_truco(trozo, 20.0, true)
	if sp.is_empty():
		return
	var al: Vector3 = sp.al
	var lado := al.cross(Vector3.UP)
	await _ve_a(sp.sitio, 150, al)
	var t0 := tt
	_fin = false
	_cam = func() -> Array:
		var u := clampf((tt - t0) / 3.6, 0.0, 1.0)
		var cab := pl.global_position + Vector3.UP * 1.6
		var otro := sebas.cuerpo.global_position + Vector3.UP * 1.6
		var medio := cab.lerp(otro, 0.32)
		return [medio + al * lerpf(2.5, 1.9, u) + lado * lerpf(-0.5, -0.2, u) + Vector3.UP * lerpf(-0.12, 0.0, u), medio, 30.0]
	await rueda(tt + 3.6)

## De parado a toda velocidad y a frenar: la cámara empieza en los pies y se abre
func _arranque(trozo: String) -> void:
	await _trae_sebas()
	var sp: Dictionary = await _prepara_truco(trozo, 30.0, true)
	if sp.is_empty():
		return
	var rumbo: Vector3 = sp.rumbo
	var lado: Vector3 = -(sp.al as Vector3)
	var t0 := tt
	_fin = false
	_cam = func() -> Array:
		var u := clampf((tt - t0 - 0.9) / 1.8, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		return [_ps + lado * lerpf(2.2, 4.4, e) + rumbo * lerpf(1.4, 0.9, e) + Vector3.UP * lerpf(0.22, 0.9, e), _ps + rumbo * 0.6 + Vector3.UP * lerpf(0.4, 1.05, e), lerpf(40.0, 36.0, e)]
	var piloto := func() -> void:
		await f(40)
		joystick(true)
		await f(120)
		joystick(false)
		await f(55)
		_fin = true
	piloto.call()
	await rueda(tt + 6.0, 0.2)
	print("PLANO arranque → ", hechos)

## Los dos a la carrera: travelling lateral, o de frente con la cámara retrocediendo
func _pareja(trozo: String, como: String) -> void:
	await _trae_sebas()
	var sp: Dictionary = await _prepara_truco(trozo, 34.0, true)
	if sp.is_empty():
		return
	var rumbo: Vector3 = sp.rumbo
	var lado: Vector3 = -(sp.al as Vector3)
	_fin = false
	if como == "lateral":
		_cam = func() -> Array:
			return [_ps + lado * 4.6 + rumbo * 0.2 + Vector3.UP * 0.8, _ps + Vector3.UP * 1.1 - rumbo * 0.4, 38.0]
	else:
		_cam = func() -> Array:
			return [_ps + rumbo * 5.6 + lado * 1.1 + Vector3.UP * 0.9, _ps + Vector3.UP * 1.25 - rumbo * 0.6, 36.0]
	var piloto := func() -> void:
		await f(10)
		joystick(true)
		await f(190)
		joystick(false)
		await f(50)
		_fin = true
	piloto.call()
	await rueda(tt + 6.0, 0.2)

## El plano del final: los dos llegan andando al borde y se quedan mirando la ciudad; la cámara sube por detrás
func _final(trozo: String) -> void:
	await _trae_sebas()
	var m: Dictionary = await _monumento(trozo)
	_mobiliario(false)
	var sp: Dictionary = _explanada(m, 20.0)
	if sp.is_empty():
		return
	var al: Vector3 = sp.al
	var lado := al.cross(Vector3.UP)
	var sitio: Vector3 = sp.sitio
	sitio += (sp.rumbo as Vector3) * 6.0                # dentro del trecho que se sabe llano
	_pon_sol(sitio, al, 2.0, -al)
	await _ve_a(sitio, 150, al)
	var t0 := tt
	var cima: Vector3 = (m.lugar as Vector3) + Vector3.UP * minf(float(m.alto) * 0.8, 70.0)
	_fin = false
	_cam = func() -> Array:
		var u := clampf((tt - t0) / 10.5, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 2.2)                 # sale decidida y se va posando: bajo el título sigue moviéndose
		var medio := pl.global_position.lerp(sebas.cuerpo.global_position, 0.5)
		return [medio - al * lerpf(2.6, 5.2, e) + lado * lerpf(0.5, 0.0, e) + Vector3.UP * lerpf(0.55, 1.5, e), (medio + Vector3.UP * 1.5).lerp(cima, 0.10 + 0.45 * e), lerpf(40.0, 50.0, e)]
	var piloto := func() -> void:
		await f(680)
		_fin = true
	piloto.call()
	await rueda(tt + 11.0, 0.1)

## Una receta de parkour verificada (RecetasBcn): el sitio, la dirección y los toques los trae ella.
## cam: lateral | trasera | frontal | fija | dron | heroe · args: [distancia, alto, adelante(fija), lado(+1 dcha, -1 izda, 0 = el más despejado)]
func _receta(nombre: String, cam: String, args: Array, desde: int, hasta: int, con_sebas: bool) -> void:
	if con_sebas:
		await _trae_sebas()
	var r: Dictionary = RecetasBcn.receta(nombre, run, pl)
	Settings.parkour_auto = bool(r.auto)
	Settings.rotation_assist = int(r.asiste)
	for k: String in (r.get("ajustes", {}) as Dictionary):
		Settings.set(k, r.ajustes[k])
	var pos: Vector3 = r.pos
	var dir: Vector3 = (r.dir as Vector3).normalized()
	await _ve_a(pos - Vector3.UP * 0.3, 40, dir)
	var der := -dir.cross(Vector3.UP).normalized() * -1.0
	der = dir.cross(Vector3.UP).normalized()         # a la derecha de la marcha
	var lado := der * float(args[3])
	if float(args[3]) == 0.0:
		var li := 0.0
		var ld := 0.0
		for paso: float in [0.0, 4.0, 8.0]:
			li += _libre(pos + dir * paso + Vector3.UP * 1.3, -der, 12.0)
			ld += _libre(pos + dir * paso + Vector3.UP * 1.3, der, 12.0)
		lado = der if ld >= li else -der
	_pon_sol(pos, dir, 8.0, lado)
	var lejos: float = args[0]
	var alto: float = args[1]
	var fijo := pos + dir * float(args[2]) + lado * lejos + Vector3.UP * alto
	var t0 := tt
	match cam:
		"lateral":
			_cam = func() -> Array: return [_ps + lado * lejos + dir * 0.6 + Vector3.UP * alto, _ps + Vector3.UP * 1.1 + dir * 0.5, 38.0]
		"trasera":
			_cam = func() -> Array: return [_ps - dir * lejos + lado * 1.0 + Vector3.UP * alto, _ps + dir * 2.0 + Vector3.UP * 1.2, 46.0]
		"frontal":
			_cam = func() -> Array: return [_ps + dir * lejos + lado * 1.2 + Vector3.UP * alto, _ps + Vector3.UP * 1.2, 40.0]
		"fija":
			_cam = func() -> Array: return [fijo, pl.global_position + Vector3.UP * 1.1, 42.0]
		"dron":
			_cam = func() -> Array: return [_ps - dir * lejos * 0.8 + lado * lejos * 0.7 + Vector3.UP * alto, _ps + dir * 1.5 + Vector3.UP * 0.9, 48.0]
		"heroe":
			# arriba, por detrás, hasta que salta; en el aire, a su lado, cayendo con él; al final, en el suelo, esperándolo
			var suelo_cam := [Vector3.ZERO, 0.0]
			_cam = func() -> Array:
				if pl.global_position.y > pos.y - 2.5:
					return [_ps - dir * 4.2 + lado * 1.6 + Vector3.UP * 2.0, _ps + dir * 1.5 + Vector3.UP * 1.1, 50.0]
				if suelo_cam[0] == Vector3.ZERO:
					var abajo := _rayo(pl.global_position + Vector3.DOWN * 2.0, pl.global_position + Vector3.DOWN * 90.0)
					var base: Vector3 = abajo.position if not abajo.is_empty() else pl.global_position + Vector3.DOWN * 50.0
					suelo_cam[0] = base + dir * lejos + lado * 2.0 + Vector3.UP * alto
					suelo_cam[1] = base.y
					_corr = Vector3.ZERO
				var queda: float = pl.global_position.y - float(suelo_cam[1])
				if queda > 11.0:
					return [pl.global_position + dir * 6.5 + lado * 3.0 + Vector3.UP * 1.2, pl.global_position + Vector3.UP * 0.9, 46.0]
				return [suelo_cam[0], pl.global_position + Vector3.UP * 1.0, 44.0]
	_fin = false
	_rec = r
	_rec_f = 0
	var piloto := func() -> void:
		while _rec_f < mini(int(r.frames), hasta):
			await f(1)
		_fin = true
	piloto.call()
	# no se rueda el principio que no interesa: se deja correr sin dibujar
	while _rec_f < desde:
		await get_tree().physics_frame
		if _con_sebas:
			sebas.vive(1.0 / 60.0, false)
		run.distrito.reparte(pl.global_position)
		_ps = _ps.lerp(pl.global_position, 0.22)
	await rueda(tt + 20.0, 0.25)
	_rec = {}
	print("PLANO ", nombre, " → ", hechos, " visto ", r.get("visto", {}), " ", "BIEN" if (r.espera as Array).all(func(e: String) -> bool: return e.begins_with("~") or hechos.has(e)) else "MAL")

## Ensayo: todos los trucos de gesto, uno tras otro, en el mismo sitio (con --seco, sin dibujar)
func _prueba(trozo: String) -> void:
	var sp: Dictionary = await _prepara_truco(trozo, 20.0, true)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	_cam = func() -> Array: return [_ps + Vector3(4, 2, 4), _ps, 50.0]
	for q: Array in [["Backflip", [Vector2(0, -1)], false], ["Frontflip", [Vector2(0, 1)], false], ["Sideflip", [Vector2(1, 0)], false], ["Sideflip", [Vector2(-1, 0)], true],
			["Aerial", [Vector2(-0.7, 0.7)], false], ["Aerial", [Vector2(-0.7, 0.7)], true], ["Gainer", [Vector2(0, -1)], true], ["Webster", [Vector2(0, 1)], true],
			["Cheat Gainer", [Vector2(0, -1), Vector2(1, 0)], true], ["Cork", [Vector2(0.7, -0.7)], true], ["Cork 720", [Vector2(-0.7, -0.7), Vector2(-1, 0)], true],
			["360 Kick", [Vector2.ZERO], false], ["Piru", [Vector2(0, -1), Vector2.ZERO], false], ["Piru", [Vector2(0, -1), Vector2.ZERO], true]]:
		await _ve_a((sp.sitio as Vector3) + (sp.rumbo as Vector3) * (0.0 if q[2] else 5.0), 40, sp.rumbo)
		hechos.clear()
		var caidas0 := _caidas
		if q[2]:
			joystick(true)
			await f(52)
		await gesto(q[1])
		joystick(true)
		await f(30)
		joystick(false)
		await f(25)
		print("  ", q[0], " (carrera)" if q[2] else " (parado)", " → ", hechos, " caídas ", _caidas - caidas0, "  ", "BIEN" if str(hechos).contains(String(q[0])) and _caidas == caidas0 else "MAL")
	_fin = true

var _caidas := 0
# ------------------------------------------------------------------ arranque

## La hora dorada: el sol bajo y cálido, sombras largas, el aire con algo de bruma
func _luz() -> void:
	var s: DirectionalLight3D = game.sun
	s.basis = Basis.looking_at(-SOL.normalized())
	s.light_color = Color(1.0, 0.74, 0.50)
	s.light_energy = 2.5
	var e: Environment = game.env.environment
	e.ambient_light_color = Color(0.62, 0.66, 0.84)
	e.ambient_light_energy = 0.95
	e.fog_light_color = Color(0.86, 0.72, 0.62)
	e.fog_density = 0.0016
	e.fog_sun_scatter = 0.45
	e.glow_intensity = 0.42
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.07
	e.adjustment_saturation = 1.12

func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if a.has("lista"):
		print("PLANOS ", " ".join(PLANOS.keys()))
		get_tree().quit()
		return
	var id := String(a.get("plano", ""))
	var plano: Array = PLANOS[id]
	out = String(a.get("out", ""))
	cada = maxi(int(a.get("cada", 1)), 1)
	seco = a.has("seco")
	paso_f = 2 if String(a.get("fps", "60")) == "30" else 1
	DirAccess.make_dir_recursive_absolute(out)
	SaveData.reset_progress_for_tests()
	SaveData.progress.unlock_all = true
	Settings.slow_motion = false
	Settings.twist_slowmo = false
	Settings.giro_in_salto = false
	Settings.takeoff_cam = false
	Settings.rpg_survival = false
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	Settings.rotation_assist = 2
	if String(plano[0]) == "?":
		plano = plano.duplicate()
		plano[0] = RecetasBcn.barrio_de(String(plano[2][0]))
	run = BcnRun.entrar(game, String(plano[0]))
	pl = game.player
	acro = Acrobata.new(pl)
	game.router.scripted = _mando
	game.camera.set_process(false)
	pl.move_performed.connect(func(nombre: String, _q: float, _i: Dictionary) -> void:
		hechos.append(nombre)
		ev.append([snappedf(tt, 0.001), "giro" if nombre in ["Backflip", "Frontflip", "Sideflip", "Aerial", "Gainer", "Webster", "Cork", "Cork 720", "Piru", "360 Kick", "Cheat Gainer"] else "mano", 1]))
	pl.bailed.connect(func(_r: String) -> void: _caidas += 1)
	pl.landed.connect(func(r: Dictionary) -> void:
		ev.append([snappedf(tt, 0.001), "cae", snappedf(absf(float(r.get("impact", r.get("speed", 4.0)))), 0.1)])
		var tr: Dictionary = r.get("trick", {})
		if not tr.is_empty():
			hechos.append(String(tr.get("name", "?")) + ":" + String(r.get("quality", ""))))
	for q: Array in run.distrito.man.get("red", []):
		_barras.append(Vector2(float(q[0]), float(q[2])))
	for i in 60 * 6:
		await get_tree().physics_frame
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	ojo = Camera3D.new()
	ojo.far = 4000.0
	add_child(ojo)
	ojo.make_current()
	_luz()
	await callv(String(plano[1]), plano[2])
	var fa := FileAccess.open(out + "/eventos.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify({"plano": id, "fotogramas": n, "fps": 60 / paso_f, "dura": n * paso_f / 60.0, "eventos": ev, "hechos": hechos}))
	fa.close()
	print("RODADO ", id, " ", n, " fotogramas (", snappedf(n * paso_f / 60.0, 0.1), " s)")
	get_tree().quit()
