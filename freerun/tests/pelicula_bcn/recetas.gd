class_name RecetasBcn
extends RefCounted
## RECETAS DEL TRÁILER: demostraciones de parkour dentro del mapa de Barcelona, hechas solo con los botones del juego.
## Cada receta es un diccionario:
##   {"barrio", "pos", "dir", "frames", "mando", "espera", "auto", "asiste", ["ajustes"], ["visto"], ["cae"]}
##   "auto" = Settings.parkour_auto · "asiste" = Settings.rotation_assist · "ajustes" = otros Settings que hay que poner (y devolver después)
##   "cae": true = la receta incluye una caída a propósito (bailed)
## Uso (lo mismo que hace el verificador recetas_prueba.gd):
##   var run := BcnRun.entrar(game, RecetasBcn.barrio_de(nombre))
##   var r := RecetasBcn.receta(nombre, run, pl)        # UNA POR TOMA: el mando guarda su estado dentro
##   Settings.parkour_auto = r.auto; Settings.rotation_assist = r.asiste
##   run.distrito.reparte(r.pos, true)
##   pl.set_spawn(Transform3D(Basis(), r.pos), r.dir); pl.respawn(); pl.camera_yaw = atan2(-r.dir.x, -r.dir.z)
##   (20 fotogramas quieto)  ·  game.router.scripted = func(i, _n): r.mando.call(i, f, pl); f += 1   durante r.frames
## El mando limpia él mismo los botones mantenidos y fija `pl.camera_yaw` (el joystick va respecto a la cámara del juego),
## así que da igual dónde esté la cámara de cine.
## `espera`: nombres que `move_performed` tiene que emitir («A|B» = cualquiera de los dos). Los que empiezan por «~» no son
## movimientos con nombre del juego sino hechos medidos por el propio mando (velocidad, pivote...) y quedan en r.visto.
const S := PlayerController.State

## VERIFICADO (recetas_prueba.gd, 3 tomas de cada una, todas 3/3; los fotogramas son los de `move_performed`, contados desde que empieza el mando):
##   vault_kong f83 · vault_reverso f89 · vault_speed f94 · vault_thief f94 (auto=false) · vault_turn f94 (auto=false) · vault_lazy f91 (auto=false)
##   doble_kong f79 · caida_drop f94–129 · caida_rueda f94 · esprint_freno (esprint a los 5 m, frena en 1 m) · salto_largo f218
##   cadena: Bar Catch f30 … 5 barras … Safety Roll f304 · viga: Rail Balance f129, cruza en ~820 f · heroe: Turn Vault f65, toca suelo f299, Hero Landing f394
##   bar_swing f87 · wallrun f90 · wallrun_salto f69/f92/f171 · tictac f79 · wallflip f90/f110/f188 · pivote / recorte (sin nombre: r.visto)
##   azotea_salto f161/f161/f210 · baranda f62/f201/f249/f288 · barras f41…f226 (4 barras) · muscle_up f41/f227 · caida_kipup cae f75, Kip-up f146
##   azotea_rueda f191 · precision_pilares f63…f416 (6 saltos) · trepa_muro f80/f92/f113/f280 · tobogan (estado SLIDE 567 f, 0 golpes)
## NO CONSEGUIDO: Kong Up (no encontré un obstáculo de tapa larga con carrera libre; en el cajón de 2 m del parque no sale), Slide bajo
## un obstáculo al aire libre (las barandillas son demasiado finas para el slide automático y no hallé vigas bajas despejadas: el único
## slide rodable es el del tobogán). «Parkour Roll» y «Underbar» no existen con ese nombre en el juego (hay Safety Roll / Dive Roll / Roll
## y «Bar Swing»). La arrancada explosiva (pl.poderes.arranque) está apagada de serie: la salida de parado es la aceleración normal.
## Sin probar: Dive Roll, Step/Dash/Gate Vault, Wall Flip desde Wall Climb (desde la carrera por la pared sale «Wall Gainer»).
##
## Parques de parkour del mapa (todos con la misma planta de 26 × 19 m, sin girar): [barrio, índice en man.parques]
## Las recetas de parque valen en otros con `forzar_parque` (una toma de prueba en cada uno): en "rambla" salen todas menos doble_kong;
## en "arc" las de dentro (pilares, baranda, wallrun*, tictac, wallflip, barras, muscle_up, doble_kong, caida_rueda) pero no las que llegan
## desde fuera (vaults, trepa_muro: el parque está 0,65 m por encima de la calle); en "macba" todas menos vault_kong/reverso/speed/thief y doble_kong.
const PARQUES := {"gotic": ["", 2], "rambla": ["rambla", 1], "arc": ["arc", 0], "macba": ["macba", 0]}

const NOMBRES: Array[String] = ["vault_kong", "vault_reverso", "vault_speed", "vault_thief", "vault_turn", "vault_lazy", "precision_pilares", "baranda",
	"wallrun", "wallrun_salto", "tictac", "wallflip", "trepa_muro", "barras", "muscle_up", "doble_kong", "caida_drop", "caida_rueda",
	"esprint_freno", "salto_largo", "pivote", "recorte", "caida_kipup", "cadena", "viga", "azotea_salto", "azotea_rueda", "tobogan", "heroe", "bar_swing"]

static func barrio_de(n: String) -> String:
	return String(_tabla()[n][0]) if _tabla().has(n) else ""

static func limpia(i: InputIntent) -> void:
	i.move = Vector2.ZERO; i.sprint = false; i.jump_held = false; i.tuck = false; i.action_held = false
	i.rot = Vector2.ZERO; i.twist = 0.0; i.twist_held = false; i.stick_twist = false; i.grab_held = false
	i.kong_hold = false; i.flip_held = false; i.skill_hold = false; i.salto_dedo = false

## joystick hacia una dirección del mundo, con la cámara del juego puesta en `yaw`
static func hacia(i: InputIntent, pl: PlayerController, yaw: float, w: Vector3, mag := 1.0) -> void:
	pl.camera_yaw = yaw
	w.y = 0.0
	if w.length() < 0.001:
		i.move = Vector2.ZERO
		return
	w = w.normalized()
	i.move = Vector2(w.x * cos(yaw) - w.z * sin(yaw), -w.x * sin(yaw) - w.z * cos(yaw)) * mag

static func _yaw(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

static func _r(barrio: String, pos: Vector3, dir: Vector3, frames: int, espera: Array, mando: Callable, mas := {}) -> Dictionary:
	var r := {"barrio": barrio, "pos": pos, "dir": dir.normalized(), "frames": frames, "espera": espera, "mando": mando, "auto": true, "asiste": 2}
	r.merge(mas, true)
	return r

## centro del parque (a ras de su suelo)
static func parque(run: BcnRun, k: int) -> Vector3:
	var z: Array = run.distrito.man.parques[k]
	return Vector3(float(z[0]), float(z[1]), float(z[2]))

## nombre → parque en el que está verificada (clave de PARQUES). Con `forzar_parque` se rueda la misma receta en otro.
const EN_PARQUE := {
	"vault_kong": "gotic", "vault_reverso": "gotic", "vault_speed": "gotic", "vault_thief": "gotic", "vault_turn": "gotic", "vault_lazy": "gotic",
	"doble_kong": "gotic", "caida_drop": "gotic", "caida_rueda": "gotic",
	"barras": "rambla", "muscle_up": "rambla", "baranda": "rambla",
	"wallrun": "arc", "wallrun_salto": "arc", "tictac": "arc", "wallflip": "arc",
	"trepa_muro": "macba", "precision_pilares": "macba"}
## las demás: nombre → barrio
const EN_BARRIO := {"esprint_freno": "", "salto_largo": "", "cadena": "", "viga": "", "pivote": "arc", "recorte": "arc", "azotea_salto": "arc",
	"azotea_rueda": "rambla", "caida_kipup": "rambla", "tobogan": "forum", "heroe": "", "bar_swing": ""}
static var forzar_parque := ""

static func _clave(n: String) -> String:
	return forzar_parque if forzar_parque != "" else String(EN_PARQUE.get(n, ""))

static func _tabla() -> Dictionary:
	var t := {}
	for n: String in EN_PARQUE:
		t[n] = [PARQUES[_clave(n)][0]]
	for n: String in EN_BARRIO:
		t[n] = [EN_BARRIO[n]]
	return t

static func receta(n: String, run: BcnRun, pl: PlayerController) -> Dictionary:
	var c := Vector3.ZERO
	var b := barrio_de(n)
	if EN_PARQUE.has(n):
		c = parque(run, int(PARQUES[_clave(n)][1]))
	match n:
		"vault_kong": return _vault(b, c, 1.4, "kong", ["Kong Vault"])
		"vault_reverso": return _vault(b, c, 1.4, "reverso", ["Reverse Vault"])
		"vault_speed": return _vault(b, c, 1.4, "speed", ["Speed Vault"])
		"vault_thief": return _vault(b, c, 1.4, "thief", ["Thief Vault"])
		"vault_turn": return _vault(b, c, 1.4, "turn", ["Turn Vault"])
		"vault_lazy": return _vault(b, c, -1.6, "lazy", ["Lazy Vault"])
		"precision_pilares": return _pilares(b, c)
		"baranda": return _baranda(b, c)
		"wallrun": return _wallrun(b, c)
		"wallrun_salto": return _wallrun_salto(b, c)
		"tictac": return _tictac(b, c)
		"wallflip": return _wallflip(b, c)
		"trepa_muro": return _trepa_muro(b, c)
		"barras": return _barras(b, c)
		"muscle_up": return _muscle_up(b, c)
		"doble_kong": return _doble_kong(b, c)
		"esprint_freno": return _esprint(b, Vector3(24.0, -2.55, -61.7), Vector3(0.866, 0, -0.5), "freno")
		"salto_largo": return _esprint(b, Vector3(24.0, -2.55, -61.7), Vector3(0.866, 0, -0.5), "salto")
		"pivote": return _esprint(b, Vector3(-139.5, 1.4, 0.85), Vector3(0.94, 0, -0.342), "vuelta")
		"recorte": return _esprint(b, Vector3(-139.5, 1.4, 0.85), Vector3(0.94, 0, -0.342), "recorte")
		"caida_kipup": return _kipup(b, Vector3(14.0, -0.85, 187.5), Vector3(-1, 0, 0))
		"cadena": return _cadena(b, run.distrito.man.cadenas, Vector3(52.92, 18.87, 133.61))
		"viga": return _viga(b, run.distrito.man.vigas, Vector3(16.31, 19.51, 142.78))
		"azotea_salto": return _azotea(b, Vector3(38.49, 23.04, -201.07), Vector3(-0.707, 0, 0.707), 9.0, ["Long Jump", "Roof Gap", "Safety Roll"])
		"azotea_rueda": return _azotea(b, Vector3(131.65, 14.96, 36.06), Vector3(0, 0, 1), 9.0, ["Safety Roll"])
		"tobogan": return _tobogan(b, run, 0)
		"heroe": return _heroe(b, Vector3(65.38, 53.3, 8.17), Vector3(1, 0, 0))
		"bar_swing": return _bar_swing(b, Vector3(103.86, -2.6, -4.39), Vector3(105.46, -0.55, -12.23))
		"caida_drop": return _caida(b, c, false)
		"caida_rueda": return _caida(b, c, true)
	return {}

# ------------------------------------------------------------------ PARQUE (medidas respecto a su centro `c`)
# muretes en z=+8,4 (x=-10,8 alto 1,1 · -1,6 alto 0,9 · +1,4 alto 1,05 · +4,4 alto 1,2) · pilares en z=-8,5 (x=-11,6…-0,1, altos 0,45…2,2)
# muro A x=-12,0 (3,4 m de alto, z -3…3) · muro B x=-9,1 (2,5 m, z -1…3,4) · barandillas z=+1,5 (0,98 m) y z=+2,9 (1,3 m), x -2,4…3,0
# barras altas x=-0,8 / 1,7 / 4,2 / 6,7 (2,55 / 2,9 / 2,55 / 2,9 m), a lo largo de z -1,9…0,5 · cajón 2 m en (10,2, -6,5) y 1 m en (11,8, -6,5)

## Pasos de obstáculo en los muretes del borde norte: llega corriendo desde fuera del parque (hacia -z).
static func _vault(b: String, c: Vector3, xm: float, modo: String, esp: Array) -> Dictionary:
	var lazy := modo == "lazy"
	var d := Vector3(0, 0, -1) if not lazy else Vector3(-0.55, 0, -0.835).normalized()
	var cara := c + Vector3(xm, 0, 8.6)                       # cara norte del murete
	var pos := cara - d * (8.5 if modo in ["kong", "reverso"] else 6.5) + Vector3.UP * 0.12
	var yaw := _yaw(d)
	var e := {"v": false, "p": false, "fin": false}
	var manual := modo in ["thief", "turn", "lazy"]
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		var x := (cara - pl.global_position).dot(Vector3(0, 0, -1))          # metros hasta la cara del murete
		e.v = e.v or pl.state == S.VAULT
		if e.v and pl.state == S.GROUND and x < -3.2: e.fin = true
		if f < 8 or e.fin or (modo == "turn" and e.v and pl.state != S.VAULT):
			pl.camera_yaw = yaw
			return
		var trote := modo in ["speed", "thief", "turn", "lazy"]
		hacia(i, pl, yaw, d, 0.8 if trote else 1.0)
		i.sprint = not trote
		if modo == "kong":
			i.kong_hold = not e.v                              # SALTO mantenido: el kong sale solo al llegar
		elif modo == "reverso":
			i.vault_pressed = not e.p and x < 2.6
			e.p = e.p or i.vault_pressed
		else:
			if modo == "thief": i.rot = Vector2(0.7, 0.7) if x < 1.9 and not e.p else Vector2.ZERO
			if modo == "turn": i.rot = Vector2(-0.7, -0.7) if x < 1.9 and not e.p else Vector2.ZERO
			i.vault_pressed = not e.p and x < 1.05
			e.p = e.p or i.vault_pressed
	return _r(b, pos, d, 190, esp, mando, {"auto": not manual})

## Salto de precisión de pilar en pilar (cada uno 35 cm más alto que el anterior) y bajada del último.
static func _pilares(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(1, 0, 0)
	var pos := c + Vector3(-12.9, 0.12, -8.5)
	var yaw := _yaw(d)
	var e := {"t": 0, "n": 0}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		var quieto := pl.state == S.GROUND and pl.speed() < 0.25 and pl.jump_load <= 0.0
		e.t = e.t + 1 if quieto else 0
		if f < 10: return
		if pl.state == S.GROUND and pl.jump_load > 0.0:
			hacia(i, pl, yaw, d, 0.6)                          # durante la flexión sigue pidiendo adelante
			i.jump_held = true
		elif pl.state == S.AIR:
			i.jump_held = true
		if e.t == 22 and e.n < 6:
			hacia(i, pl, yaw, d, 0.6)
			i.jump_pressed = true
			i.jump_held = true
			e.n += 1
	return _r(b, pos, d, 560, ["Precision Jump"], mando)

## Barandilla: salto a pies juntos encima (Rail Precision), equilibrio andando por ella (Rail Balance) y salto a la barandilla alta (Rail Hop).
static func _baranda(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(0, 0, 1)
	var pos := c + Vector3(0.45, 0.12, -0.25)
	var yaw := _yaw(d)
	var e := {"fase": 0, "t": 0, "x0": 0.0}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		e.t += 1
		var arriba: bool = pl.state == S.GROUND and pl.global_position.y > c.y + 0.7
		match int(e.fase):
			0:
				if f >= 12:
					hacia(i, pl, yaw, d, 0.6)
					i.jump_pressed = f == 12
					i.jump_held = true
				if arriba and pl.speed() < 0.3: e.fase = 1; e.t = 0; e.x0 = pl.global_position.x
			1:
				if e.t > 25: hacia(i, pl, yaw, Vector3(1, 0, 0), 0.45)
				if pl.global_position.x - float(e.x0) > 2.3: e.fase = 2; e.t = 0
			2:
				if e.t > 30:
					hacia(i, pl, yaw, d, 0.6)
					i.jump_pressed = e.t == 31
					i.jump_held = true
	return _r(b, pos, d, 520, ["Rail Precision", "Rail Balance"], mando)

## Carrera por la pared del muro B (cara que da al parque).
static func _wallrun(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(0, 0, 1)
	var pos := c + Vector3(-8.925 + 0.62, 0.12, -7.6)
	var yaw := _yaw(d)
	var e := {"p": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var z := pl.global_position.z - c.z
		if z > 7.0 and pl.state == S.GROUND: return
		hacia(i, pl, yaw, Vector3(-0.12 if e.p else 0.0, 0, 1)); i.sprint = true
		i.jump_pressed = not e.p and z > -0.85
		e.p = e.p or i.jump_pressed
		i.jump_held = e.p
	return _r(b, pos, d, 200, ["Wall Run"], mando)

## Carrera por la pared del muro A y salto a la pared de enfrente (muro B), dentro del pasillo de 2,5 m.
static func _wallrun_salto(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(0, 0, 1)
	var pos := c + Vector3(-11.825 + 0.75, 0.12, -7.6)
	var yaw := _yaw(d)
	var e := {"p": false, "s": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var z := pl.global_position.z - c.z
		if z > 7.0 and pl.state == S.GROUND: return
		hacia(i, pl, yaw, Vector3(-0.12 if not e.s else 0.12, 0, 1)); i.sprint = true
		var salta: bool = pl.state == S.WALLRUN and pl.state_time > 0.35 and not e.s
		e.s = e.s or salta
		i.jump_pressed = (not e.p and z > -3.1) or salta
		e.p = e.p or i.jump_pressed
		i.jump_held = e.p
	return _r(b, pos, d, 220, ["Wall Run", "Wall Jump"], mando)

## Tic tac: llega en diagonal al muro B, salta y patea la pared.
static func _tictac(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(-0.72, 0, 0.69).normalized()
	var toca := c + Vector3(-8.925, 0, 1.2)
	var pos := toca - d * 7.5 + Vector3.UP * 0.12
	var yaw := _yaw(d)
	var e := {"p": 0, "f": 0}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var x := pl.global_position.x - (c.x - 8.925)             # metros a la pared
		if e.p >= 2 and pl.state == S.GROUND:
			return
		hacia(i, pl, yaw, d if e.p < 2 else Vector3(0, 0, 1)); i.sprint = true
		if e.p == 0 and x < 1.9:
			i.jump_pressed = true; e.p = 1; e.f = f
		elif e.p == 1 and pl.state == S.AIR and x < 0.95 and f - int(e.f) > 4:
			i.jump_pressed = true; e.p = 2
	return _r(b, pos, d, 200, ["Tic Tac"], mando)

## Carrera por la pared y mortal atrás desde ella (joystick derecho ↓ en la pared).
static func _wallflip(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(0, 0, 1)
	var pos := c + Vector3(-8.925 + 0.62, 0.12, -7.6)
	var yaw := _yaw(d)
	var e := {"p": false, "h": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var z := pl.global_position.z - c.z
		if e.h and pl.state == S.GROUND: return
		if not e.h: hacia(i, pl, yaw, Vector3(-0.12 if e.p else 0.0, 0, 1))
		i.sprint = true
		i.jump_pressed = not e.p and z > -0.85
		e.p = e.p or i.jump_pressed
		i.jump_held = e.p
		var ya: bool = pl.state == S.WALLRUN and pl.state_time > 0.3 and not e.h
		i.flick = Vector2(0, -1) if ya else Vector2.ZERO
		e.h = e.h or ya
		i.tuck = e.h and pl.state == S.AIR and absf(pl.tricks.total_pitch) < 4.4
	return _r(b, pos, d, 220, ["Wall Run", "Wall Flip|Wall Gainer"], mando)

## Sube el muro A (3,4 m) por fuera: carrera, pasos por la pared, agarre al canto y arriba. Luego salto de precisión
## del canto del muro A al del muro B (2,5 m) y de ahí al suelo.
static func _trepa_muro(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(1, 0, 0)
	var pos := c + Vector3(-12.175 - 5.0, 0.3, 1.2)
	var yaw := _yaw(d)
	var e := {"sube": false, "t": 0, "n": 0}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var arriba: bool = pl.state == S.GROUND and pl.global_position.y > c.y + 2.0
		e.sube = e.sube or pl.state == S.CLIMB_UP
		if not e.sube:
			i.move = Vector2(0, 0.8)
			var x := (c.x - 12.175) - pl.global_position.x
			i.jump_pressed = (pl.state == S.GROUND and x < 1.1 and f % 24 == 0) or (pl.state == S.HANG and pl.state_time > 0.25 and f % 8 == 0)
			i.jump_held = true
			return
		var quieto := arriba and pl.speed() < 0.25 and pl.jump_load <= 0.0
		e.t = e.t + 1 if quieto else 0
		if pl.state == S.GROUND and pl.jump_load > 0.0:
			hacia(i, pl, yaw, d, 0.6); i.jump_held = true
		elif pl.state == S.AIR:
			i.jump_held = true
		if e.t == 30 and e.n < 1:
			hacia(i, pl, yaw, d, 0.6)
			i.jump_pressed = true; i.jump_held = true
			e.n += 1
	return _r(b, pos, d, 360, ["Wall Climb", "Ledge Grab|Cat Leap", "Climb Up", "Precision Jump"], mando)

## Caída desde lo alto del muro A (3,4 m) hacia fuera del parque: recepción de caída (Drop Landing) o, pulsando RODAR, rodada (Safety Roll).
static func _caida(b: String, c: Vector3, rueda: bool) -> Dictionary:
	var d := Vector3(-1, 0, 0)
	var pos := c + Vector3(-12.0, 3.4 + 0.15, 1.2)
	var yaw := _yaw(d)
	var e := {"aire": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 30: return
		e.aire = e.aire or (pl.state == S.AIR and pl.global_position.y < c.y + 3.2)
		if not e.aire:
			hacia(i, pl, yaw, d, 0.5)
		elif rueda and pl.state == S.AIR:
			hacia(i, pl, yaw, d, 0.5)
			i.action_pressed = pl.global_position.y < c.y + 1.2 and pl.velocity.y < 0.0
	return _r(b, pos, d, 200, ["Safety Roll"] if rueda else ["Drop Landing"], mando)

## Barras: salta y se cuelga de la primera, se balancea y suelta a la siguiente (lache), así las cuatro.
static func _barras(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(1, 0, 0)
	var pos := c + Vector3(-0.8 - 3.4, 0.12, -0.7)
	var yaw := _yaw(d)
	var e := {"n": 0, "u": Vector3.INF}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var hg: bool = pl.state == S.HANG and pl.hang.get("bar", false)
		if hg and (e.u as Vector3).distance_to(pl.hang.pivot) > 1.0:
			e.u = pl.hang.pivot; e.n += 1
		if e.n > 0 and pl.state == S.GROUND:
			return
		i.move = Vector2(0, 1)
		var x := (c.x - 0.8) - pl.global_position.x
		i.jump_pressed = (e.n == 0 and x < 1.75 and pl.state == S.GROUND) or (hg and pl.state_time > 0.3 and float(pl.hang.phi) > 0.5 and float(pl.hang.omega) > 0.3)
		i.jump_held = pl.state == S.AIR
		i.grab_pressed = pl.state == S.AIR and f % 3 == 0
		i.grab_held = pl.state == S.AIR
	return _r(b, pos, d, 900, ["Bar Catch", "Lache"], mando)

## Barra: se cuelga y sube a pulso hasta el apoyo (VAULT colgado y quieto).
static func _muscle_up(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(1, 0, 0)
	var pos := c + Vector3(-0.8 - 3.4, 0.12, -0.7)
	var yaw := _yaw(d)
	var e := {"n": 0, "m": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		var hg: bool = pl.state == S.HANG and pl.hang.get("bar", false)
		if not hg and not e.m:
			i.move = Vector2(0, 1)
			var x := (c.x - 0.8) - pl.global_position.x
			i.jump_pressed = x < 1.75 and pl.state == S.GROUND
			i.jump_held = pl.state == S.AIR
			i.grab_pressed = pl.state == S.AIR and f % 3 == 0
			i.grab_held = pl.state == S.AIR
		elif hg and not e.m and pl.state_time > 1.6 and absf(float(pl.hang.omega)) < 0.5 and absf(float(pl.hang.phi)) < 0.3:
			i.vault_pressed = true
			e.m = true
	return _r(b, pos, d, 420, ["Bar Catch", "Muscle Up"], mando)

## Cajón de 1 m de alto y 2,2 m de fondo, desde fuera del parque por el sur: esprint con SALTO mantenido = doble kong (dos apoyos de manos).
static func _doble_kong(b: String, c: Vector3) -> Dictionary:
	var d := Vector3(0, 0, 1)
	var pos := c + Vector3(11.8, 0.12, -7.6 - 8.0)
	var yaw := _yaw(d)
	var e := {"v": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 8: return
		e.v = e.v or pl.state == S.VAULT
		if e.v and pl.state == S.GROUND: return
		i.move = Vector2(0, 1); i.sprint = true
		i.kong_hold = not e.v
	return _r(b, pos, d, 200, ["Double Kong"], mando)

# ------------------------------------------------------------------ CALLE Y AZOTEAS
## Carrera en una recta despejada. `modo`: "freno" (arranca de parado, esprint y frena hasta pararse) · "salto" (esprint y salto de
## longitud) · "vuelta" (esprint y media vuelta en seco: pivote con derrape, y vuelve esprintando) · "recorte" (esprint y recorte de 90°).
## En r.visto queda lo medido: "~Sprint" (llegó al 95 % de la velocidad de esprint), "~Parado", "~Pivote", "~Derrape", y las velocidades.
static func _esprint(b: String, pos: Vector3, d: Vector3, modo: String) -> Dictionary:
	d = d.normalized()
	var yaw := _yaw(d)
	var visto := {"~Sprint": false, "~Parado": false, "~Pivote": false, "~Derrape": false, "vmax": 0.0, "m_esprint": 0.0, "m_frenada": 0.0}
	var e := {"fase": 0, "t": 0, "x1": 0.0}
	var izq := Vector3(d.z, 0, -d.x)                             # 90° a la izquierda del rumbo
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		var x := (pl.global_position - pos).dot(d)
		var v := pl.speed()
		visto.vmax = maxf(float(visto.vmax), v)
		if v >= pl.t.sprint_speed * 0.95 and not visto["~Sprint"]:
			visto["~Sprint"] = true; visto.m_esprint = snappedf(x, 0.1)
		visto["~Pivote"] = visto["~Pivote"] or pl.pivote.activo
		visto["~Derrape"] = visto["~Derrape"] or (pl.pivote.activo and pl.pivote.derrape)
		e.t += 1
		match int(e.fase):
			0:
				hacia(i, pl, yaw, d); i.sprint = true
				if x > (18.0 if modo == "freno" else 14.0): e.fase = 1; e.t = 0; e.x1 = x
			1:
				if modo == "freno":
					if v < 0.15 and not visto["~Parado"]:
						visto["~Parado"] = true; visto.m_frenada = snappedf(x - float(e.x1), 0.1)
				elif modo == "salto":
					hacia(i, pl, yaw, d); i.sprint = true
					i.jump_pressed = e.t == 1
					i.jump_held = e.t < 12
					if e.t > 20 and pl.state == S.GROUND: e.fase = 2; e.t = 0
				elif modo == "vuelta":
					hacia(i, pl, yaw, -d); i.sprint = true
					if x < 4.0: e.fase = 2; e.t = 0
				else:
					hacia(i, pl, yaw, izq); i.sprint = true
					if e.t > 110: e.fase = 2; e.t = 0
			2:
				if modo == "salto" and e.t < 50:
					hacia(i, pl, yaw, d); i.sprint = true
	var esp := {"freno": ["~Sprint", "~Parado"], "salto": ["Long Jump|Long Stride"], "vuelta": ["~Sprint", "~Pivote", "~Derrape"], "recorte": ["~Sprint", "~Pivote"]}
	return _r(b, pos, d, {"freno": 330, "salto": 330, "vuelta": 480, "recorte": 380}[modo], esp[modo], mando, {"visto": visto})

## Caída y recuperación: mortal adelante de parado sin agruparse (ayuda de rotación a 0) = cae mal (bail); SALTO en el suelo = kip-up.
static func _kipup(b: String, pos: Vector3, d: Vector3) -> Dictionary:
	var yaw := _yaw(d)
	var e := {"cae": -1}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		if e.cae < 0:
			i.jump_pressed = f == 20
			i.jump_held = true
			i.flick = Vector2(0, 1) if f == 22 else Vector2.ZERO
			if pl.state == S.CRASH: e.cae = f
		else:
			i.jump_pressed = f == int(e.cae) + 25
	return _r(b, pos, d, 330, ["Kip-up"], mando, {"asiste": 0, "cae": true, "ajustes": {"trick_controls": 0, "rotation_assist": 0}})

static func _mas_cerca(l: Array, q: Vector3) -> Array:
	var m := []
	var dm := INF
	for z: Array in l:
		var dd := Vector3(z[0], z[1], z[2]).distance_to(q)
		if dd < dm: dm = dd; m = z
	return m

## De azotea a azotea por las barras tendidas sobre la calle (man.cadenas): salta a la primera, se balancea y va soltando de una a otra.
static func _cadena(b: String, cadenas: Array, cerca: Vector3) -> Dictionary:
	var z := _mas_cerca(cadenas, cerca)
	var o := Vector3(z[0], z[1], z[2])
	var d := Vector3(z[3], 0, z[4]).normalized()
	var hueco: float = z[5]
	var yaw := _yaw(d)
	var pos := o - d * 0.12 + Vector3.UP * 0.96
	var e := {"fin": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		e.fin = e.fin or ((pl.global_position - o).dot(d) > hueco - 0.3 and pl.state in [S.GROUND, S.ROLL] and pl.global_position.y > float(z[6]) - 0.4)
		if e.fin: return
		i.move = Vector2(0, 1)
		var hg: bool = pl.state == S.HANG and pl.hang.get("bar", false)
		i.jump_pressed = (pl.state == S.GROUND and f == 26) or (hg and pl.state_time > 0.3 and float(pl.hang.phi) > 0.5 and float(pl.hang.omega) > 0.3) or (pl.state == S.HANG and not hg and f % 20 == 0)
		i.jump_held = pl.state == S.AIR
		i.grab_pressed = pl.state == S.AIR and f % 3 == 0
		i.grab_held = pl.state == S.AIR
	print("RecetasBcn cadena: sale de ", pos, " rumbo ", d, " hueco ", hueco, " m, ", z[8], " barras a y ", z[7], ", llega a y ", z[6])
	return _r(b, pos, d, 480, ["Bar Catch", "Lache"], mando, {"llega": o + d * hueco})

## Viga entre dos azoteas (man.vigas): la cruza andando en equilibrio.
static func _viga(b: String, vigas: Array, cerca: Vector3) -> Dictionary:
	var z := _mas_cerca(vigas, cerca)
	var d := Vector3(z[3], 0, z[4]).normalized()
	var largo: float = z[5]
	var a := Vector3(z[0], z[1], z[2]) - d * (largo * 0.5 + 0.1)
	var yaw := _yaw(d)
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		if (pl.global_position - a).dot(d) < largo + 1.0:
			i.move = Vector2(0, 0.45)
	print("RecetasBcn viga: sale de ", a, " rumbo ", d, " largo ", largo, " m")
	return _r(b, a + Vector3.UP * 0.05, d, int(largo / 1.05 * 60.0) + 120, ["Rail Balance"], mando)

## Salto entre azoteas: esprint hasta el borde (a `carrera` m), salto de longitud sobre el hueco y sigue corriendo.
static func _azotea(b: String, pos: Vector3, d: Vector3, carrera: float, esp: Array) -> Dictionary:
	d = d.normalized()
	var yaw := _yaw(d)
	var e := {"p": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		var x := carrera - (pl.global_position - pos).dot(d)
		hacia(i, pl, yaw, d); i.sprint = true
		i.jump_pressed = not e.p and x < 0.75
		e.p = e.p or i.jump_pressed
	return _r(b, pos, d, 290, esp, mando)

## Tobogán (BcnTobogan, el slide del propio atleta dentro del canal): baja esquivando por el carril más despejado y saltando lo bajo.
## Es el piloto de tests/barcelona/atleta.gd (toboganes).
static func _tobogan(b: String, run: BcnRun, k: int) -> Dictionary:
	var tb := run.tobogan
	var t: Dictionary = tb.T[k]
	var v: PackedVector3Array = t.pts
	var d := ObstacleSensor.flat(v[2] - v[1]).normalized()
	var yaw := _yaw(d)
	var mx := {"j": -99}
	var visto := {"~Slide": true, "golpes": 0}
	var mando := func(i: InputIntent, f: int, p: PlayerController) -> void:
		limpia(i)
		p.camera_yaw = yaw
		visto.golpes = tb.golpes
		if tb.en != k: return
		var c := tb.cerca(p.global_position)
		if c.is_empty(): return
		var dd: Vector3 = c[3]; var sd := dd.cross(Vector3.UP); var d3: Vector3 = (v[int(c[1]) + 1] - v[int(c[1])]).normalized(); var w := float(t.w) - 0.45; var best := 0.0; var bl := float(c[2])
		for L: float in [0.0, -0.45, 0.45, -0.85, 0.85]:
			var lib := 0.0; var k0 := int(c[1]); var ant := Vector3.INF
			for kq in range(k0, mini(k0 + 7, v.size() - 1)):
				var dk: Vector3 = ObstacleSensor.flat(v[kq + 1] - v[kq]).normalized(); var sk: Vector3 = dk.cross(Vector3.UP); var q0: Vector3 = v[kq] + sk * (L * w) + (v[kq + 1] - v[kq]) * (float(c[4]) if kq == k0 else 0.5)
				var su := p.sensor.ray(q0 + Vector3.UP * 2.2, q0 + Vector3.DOWN * 2.5); var pk: Vector3 = (su.position if not su.is_empty() else q0) + Vector3.UP * 0.5
				if ant != Vector3.INF:
					var hit := {}
					for an: float in [-0.34, 0.34]:
						var hh := p.sensor.ray(ant + sk * an, pk + sk * an)
						if not hh.is_empty() and (hit.is_empty() or ant.distance_to(hh.position) < ant.distance_to(hit.position)): hit = hh
					if not hit.is_empty(): lib += ant.distance_to(hit.position); break
					lib += ant.distance_to(pk)
				ant = pk
			if lib > best + 0.6: best = lib; bl = L * w
		var x := clampf((bl - float(c[2])) * 1.6, -1.0, 1.0); var vv := sd * x + dd * 0.3
		hacia(i, p, yaw, vv, vv.length())
		var a3 := p.global_position + Vector3.UP * 0.22; var bajo := p.sensor.ray(a3, a3 + d3 * 6.0); var a4 := p.global_position + Vector3.UP * 0.85
		var a5 := p.global_position + Vector3.UP * 0.58; var ancho := true
		if not bajo.is_empty():
			for an: float in [-1.0, 1.0]:
				var hb := p.sensor.ray(a3 + sd * an, a3 + sd * an + d3 * 6.0)
				if hb.is_empty() or absf(a3.distance_to(bajo.position) - (a3 + sd * an).distance_to(hb.position)) > 0.5: ancho = false
		if not bajo.is_empty() and ancho and absf((bajo.normal as Vector3).y) < 0.5 and p.sensor.ray(a5, a5 + d3 * 7.0).is_empty() and p.sensor.ray(a4, a4 + d3 * 7.0).is_empty() and p.state == S.SLIDE and f - int(mx.j) > 45: mx.j = f
		i.jump_pressed = f == int(mx.j); i.jump_held = f >= int(mx.j) and f - int(mx.j) < 9
	print("RecetasBcn tobogán «", t.nombre, "»: sale de ", v[1], " rumbo ", d, ", acaba en ", v[v.size() - 1])
	return _r(b, v[1] + Vector3.UP * 0.25, d, 900, ["~Slide"], mando, {"visto": visto})

## Caída de héroe: desde lo alto de la torre de la Catedral (53 m) corre al pretil, lo pasa (VAULT) y se deja caer a la calle.
## La caída libre, el mortal de entrada y la recepción con rodilla y mano en el suelo los pone el juego solo (CaidaLibre).
static func _heroe(b: String, pos: Vector3, d: Vector3) -> Dictionary:
	var yaw := _yaw(d)
	var e := {"cae": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		e.cae = e.cae or pl.global_position.y < pos.y - 3.5
		if e.cae: return
		i.move = Vector2(0, 1); i.sprint = true
		i.vault_pressed = f % 30 == 4
	return _r(b, pos, d, 470, ["Hero Landing"], mando)

## Barra de calle a 2,2 m: llega esprintando, VAULT a 2 m y pasa por debajo colgándose de ella (Bar Swing, el «underbar» del juego).
static func _bar_swing(b: String, pos: Vector3, barra: Vector3) -> Dictionary:
	var d := Vector3(barra.x - pos.x, 0, barra.z - pos.z).normalized()
	var yaw := _yaw(d)
	var e := {"p": false, "v": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		var x := (barra - pl.global_position).dot(d)
		e.v = e.v or pl.state == S.VAULT
		if e.v and pl.state == S.GROUND and x < -4.0: return
		hacia(i, pl, yaw, d); i.sprint = true
		i.vault_pressed = not e.p and x < 2.2
		e.p = e.p or i.vault_pressed
	return _r(b, pos, d, 200, ["Bar Swing"], mando)
