extends Node
## LA PELÍCULA DE BARCELONA. Rueda, barrio a barrio, la presentación del juego: el monumento desde el dron y los dos
## saltando delante de él. Cada barrio sale a su carpeta, fotograma a fotograma (30 por segundo); luego se montan.
##   godot --fixed-fps 60 --resolution 1280x720 res://tests/pelicula_bcn/rueda.tscn -- --barrio=<id> --out=<carpeta>
## (hace falta pantalla: con xvfb-run y --rendering-driver opengl3)

## Qué se rueda en cada barrio: el monumento (trozo de su nombre en el mapa), el rótulo, los trucos y, si toca, a quién se presenta
const PLAN := {
	"": {"sitio": "Catedral", "rotulo": ["BARRI GÒTIC", "LA CATEDRAL"], "trucos": ["corre:0.5", "cadena:roundoff,bhs,flip_back", "corre:0.3"], "carrera": 21.0, "camara": 6.0},
	"rambla": {"sitio": "Campanar", "rotulo": ["LA RAMBLA", "SANTA MARIA DEL PI"], "trucos": ["corre:0.8", "webster", "corre:0.45", "gainer", "corre:0.3"]},
	"sagrada_f": {"sitio": "Basílica", "rotulo": ["EIXAMPLE", "LA SAGRADA FAMÍLIA"], "trucos": ["corre:0.7", "gainer", "corre:0.5", "cork", "corre:0.3"], "ficha": "j"},
	"arc": {"sitio": "Arc de Triomf", "rotulo": ["PASSEIG DE LLUÍS COMPANYS", "ARC DE TRIOMF"], "trucos": ["corre:0.7", "lateral", "corre:0.5", "webster", "corre:0.3"], "ficha": "s"},
	"macba": {"sitio": "Museu d'Art", "rotulo": ["EL RAVAL", "MACBA"], "trucos": ["corre:0.5", "cadena:cartwheel,flip_back", "corre:0.5", "lateral", "corre:0.3"]},
	"forum": {"sitio": "Pèrgola", "rotulo": ["EL FÒRUM", "LA PÉRGOLA"], "trucos": ["corre:0.5", "cadena:roundoff,bhs,bhs,double_back", "corre:0.4"]},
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

func _ve_a(p: Vector3, espera := 100) -> void:
	pl.set_spawn(Transform3D(Basis(), p + Vector3.UP * 0.4), Vector3.FORWARD)
	pl.respawn()
	for i in espera:
		await get_tree().physics_frame
		sebas.vive(1.0 / 60.0, false)

## Un fotograma de película: cada dos del juego, se dibuja y se guarda
var _par := 0
func _fotograma(cam: Array, fov: float) -> void:
	sebas.vive(Engine.time_scale / 60.0, false)
	_par += 1
	ojo.look_at_from_position(cam[0], cam[1], Vector3.UP)
	ojo.fov = fov
	var dt := 1.0 / 60.0
	if _rot_t > -90.0: _rot_t += dt
	if not _ficha.is_empty(): _ficha_t += dt
	_flash = move_toward(_flash, 0.0, dt * 2.6)
	tinta.queue_redraw()
	if _par % 2 == 0:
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
	print("MONUMENTO ", plan.sitio, " en ", lugar, " alto ", alto)
	# --- la explanada: alrededor del monumento, a pie de calle, un sitio despejado desde el que se le vea y con carrera libre
	var esp := pl.get_world_3d().direct_space_state
	var sitio := Vector3.ZERO
	var rumbo := Vector3.FORWARD
	var nota := -1.0
	for lejos: float in [34.0, 48.0, 62.0, 80.0, 100.0]:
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
			if not _ve(c + Vector3.UP * 1.6, Vector3(lugar.x, base + alto * 0.8, lugar.z) - al * 16.0):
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
				if not llano:
					continue
				var cam_libre := minf(_libre(c + dir * 6.0, -al, 14.0), _libre(c + dir * 14.0, -al, 14.0))
				if cam_libre < float(plan.get("camara", 8.5)):
					continue                               # la cámara va del lado contrario al monumento: que quepa
				var pts := (0.4 + 0.6 * absf(dir.cross(al).y)) * (1.3 - lejos / 200.0) * (0.6 + cam_libre / 30.0)
				if pts > nota:
					nota = pts
					sitio = c
					rumbo = dir
		if nota > 0.0 and lejos >= 48.0:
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
	_rot_t = -0.4
	_negro = 1.0
	var dura1 := 84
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
	# dónde va el trípode: se prueban sitios alrededor (mejor del lado contrario al monumento) y se queda el que ve
	# toda la carrera sin nada delante y con el monumento al fondo
	var medio := sitio + rumbo * 8.0
	var tripode := medio - al_m * 7.0 + Vector3.UP * 1.0
	var mejor := -1.0
	for giro: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
		for dist: float in [6.5, 8.5, 5.0]:
			for sube: float in [0.7, 1.5, 2.4]:
				var c := medio + (-al_m).rotated(Vector3.UP, giro) * dist + Vector3.UP * sube
				var claros := 0
				for paso: float in [-5.0, 0.0, 5.0, 10.0, 15.0, 20.0]:
					for h2: float in [0.4, 1.0, 1.7]:
						if _ve(c, sitio + rumbo * paso + Vector3.UP * h2):
							claros += 1
				if claros < 16:
					continue
				var con_fondo := 1.0 if _ve(c, Vector3(lugar.x, base + alto * 0.8, lugar.z) - al_m * 16.0) else 0.0
				var pts := float(claros) / 18.0 + cos(giro) * 0.9 + con_fondo * 0.8 - absf(sube - 0.7) * 0.15
				if pts > mejor:
					mejor = pts
					tripode = c
	print("TRÍPODE ", tripode, " nota ", mejor)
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
		var foco := m if quien == "" or not presentado or lenta <= 0.0 else (pj if quien == "j" else ps)
		var quiero := foco + Vector3.UP * 1.15
		mira_s = quiero if mira_s == Vector3.ZERO else mira_s.lerp(quiero, 0.16)
		# el zoom: que entre los dos llenen la imagen; con la ficha, más cerca todavía
		var lejos_c := tripode.distance_to(mira_s)
		var ancho := (pj.distance_to(ps) * 0.5 + 2.3) if lenta <= 0.0 else 1.7
		var fov := clampf(rad_to_deg(2.0 * atan(ancho / maxf(lejos_c, 1.0))), 16.0, 52.0)
		_fov = fov if _fov == 0.0 else lerpf(_fov, fov, 0.08)
		await _fotograma([tripode, mira_s], _fov)
	Engine.time_scale = 1.0
	_ficha = []
	for i in 14:
		_negro = move_toward(_negro, 1.0, 1.0 / 12.0)
		await _fotograma([tripode, mira_s], _fov)
	print("TRUCOS ", acro.hechos, " caídas ", acro.caidas, " fotogramas ", n)
	get_tree().quit()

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
	if _rot_t > 0.0 and _rot.size() > 1 and _rot_t < 4.6:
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
