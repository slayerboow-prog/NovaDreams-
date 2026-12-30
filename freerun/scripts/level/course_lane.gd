class_name CourseLane
extends RefCounted
## Constructor de recorridos pieza a pieza a lo largo del carril (se avanza hacia -z desde la
## salida). Cada pieza añade a la vez la geometría, su ficha (movimiento, aterrizaje,
## alternativas) y el paso del guion del bot de pruebas, con las distancias de despegue medidas con
## el personaje real en los recorridos U1 y M1:
##   muro fino 0,9 (speed vault): SALTO a 1,3 m de la cara · caja 1,0 × 1,3 (kong): a 0,75 m
##   barandilla en diagonal (lazy): a 1,3 m del eje · bloque 0,7 (subida): a 1,1 m
##   escalón 0,6: a 0,8 m · escalón encima de otro: a 0,4 m · precisión andando: a 0,4 m del borde
##   mortal en carrera desde plataforma: a 0,8 m del borde (atrás: 1,1 m)
## Todo lo demás (trepar, barras, botones de truco) se calibró igual, con el bot, pieza a pieza.

var c: Dictionary
var z := 0.0                     # cursor: cara de delante de la siguiente pieza (negativo = adelante)
var y := 0.0                     # altura del suelo bajo el cursor (encima de plataformas)
var pw := 3.0                    # ancho y material de la plataforma actual (relleno bajo las piezas)
var pmat := "concrete"

func _init(def: Dictionary) -> void:
	c = def
	c.pieces = []
	c.bot = []
	c.gates = []
	c.expect = []

func run(d: float) -> CourseLane:
	z -= d
	return self

func _add(p: Dictionary) -> void:
	c.pieces.append(p)

## Encima de una plataforma, el tramo que ocupa una pieza sigue siendo plataforma por debajo.
func _fill(d: float) -> void:
	if y > 0.05:
		deco(-pw * 0.5, pw * 0.5, 0.0, -d, y, pmat)

func _bot(at: float, act: String, lane := 0.0) -> void:
	c.bot.append([at, act, lane])

func _exp(m: String) -> void:
	if not m in c.expect:
		c.expect.append(m)

func gate() -> CourseLane:
	c.gates.append(z + 0.5)
	return self

## Muro fino a la altura del pecho: speed vault (o step/kash según la altura).
func wall(id: String, h: float, mat: String, alt: String, move := "Speed Vault", w := 3.5, expect := "Speed Vault", off := 1.3) -> CourseLane:
	var d := 0.35
	_fill(d)
	_add(Courses._p(id, Vector3(0, y, z - d * 0.5), Vector3(w, h, d), mat, move, "suelo, a %.1f m" % (1.2 + h), alt))
	_bot(z + off, "jump")
	if expect != "":
		_exp(expect)
	z -= d
	return self

## Caja de 1 m: kong (1,3 m de fondo), kash (1,6) o double kong (2,0).
func box(id: String, d: float, mat: String, alt: String, move := "Kong Vault", expect := "Kong Vault", h := 1.0, w := 3.0) -> CourseLane:
	_fill(d)
	_add(Courses._p(id, Vector3(0, y, z - d * 0.5), Vector3(w, h, d), mat, move, "suelo, pasada la caja", alt))
	_bot(z + 0.75, "jump")
	if expect != "":
		_exp(expect)
	z -= d
	return self

## Barandilla en diagonal (lazy vault) o recta (0,85 m: thief/speed).
func rail(id: String, h: float, yaw: float, alt: String, move := "Lazy Vault", expect := "Lazy Vault|Speed Vault", off := 1.3) -> CourseLane:
	_fill(0.6)
	_add(Courses._p(id, Vector3(0, y, z - 0.08), Vector3(4.2, h, 0.15), "steel", move, "suelo", alt, yaw))
	_bot(z + off, "jump")
	if expect != "":
		_exp(expect)
	z -= 0.15
	return self

## Bloque/plataforma de altura h (absoluta sobre el suelo del recorrido) y fondo d. Si el bloque
## está más alto que el suelo actual, el bot salta a `off` m de la cara (0,7: subida; escalones).
func block(id: String, h: float, d: float, mat: String, move: String, land: String, alt: String, off := 1.1, w := 3.0, x := 0.0) -> CourseLane:
	_add(Courses._blk(id, x - w * 0.5, z, x + w * 0.5, z - d, h, mat, move, land, alt))
	if h > y + 0.25:
		_bot(z + off, "jump", x)
	y = h
	pw = w
	pmat = mat
	z -= d
	return self

## Salto en carrera desde el borde actual por encima de un hueco de `gap` m (a otra plataforma).
func leap(gap: float, off := 0.5) -> CourseLane:
	_bot(z + off, "jump")
	z -= gap
	return self

## Escalera con rampa física hasta la altura h (run m de recorrido).
func stairs(id: String, h: float, run_len: float, mat := "concrete", w := 4.0) -> CourseLane:
	if y > 0.05:
		deco(-w * 0.5, w * 0.5, 0.0, -run_len, y, pmat)
	_add(Courses._stairs(id, 0.0, z, z - run_len, y, h, w, mat))
	y = h
	pw = w
	pmat = mat
	z -= run_len
	return self

## Bajar del borde actual al suelo corriendo (rodada automática si es alto).
func drop(gap: float) -> CourseLane:
	y = 0.0
	z -= gap
	return self

## Bajar del borde actual al suelo rodando (botón de rodar justo antes de tocar el suelo).
func roll_drop(gap: float) -> CourseLane:
	_bot(z + 0.5, "roll")
	_exp("Safety Roll|Roll")
	y = 0.0
	z -= gap
	return self

## Salto de precisión andando hasta el borde (gap m) a una plataforma de altura h y fondo d.
func precision(id: String, gap: float, h: float, d: float, mat: String, alt: String, w := 1.6) -> CourseLane:
	_bot(z + 4.0, "walk")
	_bot(z + 0.4, "precision")
	z -= gap
	_add(Courses._blk(id, -w * 0.5, z, w * 0.5, z - d, h, mat, "Precision Jump (%.1f m)" % gap, "plataforma %.1f × %.1f m" % [w, d], alt))
	_exp("Precision Jump")
	y = h
	pw = w
	pmat = mat
	z -= d
	return self

## Pared lateral de wall run a la derecha (x 1,3..1,9), 4 m de alto, len m. El bot entra pegado
## a la pared y salta de ella (wall jump) hacia la izquierda.
func wallrun(id: String, len_m: float, mat: String, alt: String, start_back := 0.0, wx := 1.3) -> CourseLane:
	var z0 := z + start_back
	_add(Courses._blk(id, wx, z0, wx + 0.6, z0 - len_m, 4.0, mat, "Wall Run + Wall Jump", "suelo, a la izquierda de la pared", alt))
	_bot(z0 - 1.1, "wallrun", 0.2 if is_equal_approx(wx, 1.3) else wx - 0.75)   # el sensor alcanza 0,95 m
	_bot(0.0, "walljump")
	_exp("Wall Run")
	z = z0 - len_m
	y = 0.0                      # del salto de pared se cae a la calle
	return self

## Muro alto para trepar (wall climb / cat leap + subida): h ≤ 3 m sobre el suelo actual.
func climb(id: String, h: float, d: float, mat: String, alt: String, w := 4.0) -> CourseLane:
	_bot(z + 6.0, "walk")
	_bot(z + 2.0, "climb")
	_add(Courses._blk(id, -w * 0.5, z, w * 0.5, z - d, h, mat, "Wall Climb + Climb Up", "arriba del muro (%.1f m)" % h, alt))
	_bot(z - 0.6, "run")
	_exp("Climb Up|Mantle|Kong Up")
	y = h
	pw = w
	pmat = mat
	z -= d
	return self

## Barra a 2,35 m del suelo: agarre, balanceo y lache (suelta hacia delante). Postes fuera del carril.
func bar(id: String, alt: String, h := 2.35, w := 3.0) -> CourseLane:
	_bot(z + 5.0, "walk")
	_bot(z + 0.5, "bar")
	_add(Courses._p(id, Vector3(0, y + h - 0.03, z), Vector3(w, 0.06, 0.06), "steel", "Bar Catch + balanceo + Lache", "suelo, 2-6 m más allá", alt, 0.0, "bar"))
	for sd in [-1.0, 1.0]:
		_add(Courses._p("", Vector3(sd * (w * 0.5 + 0.08), y, z), Vector3(0.12, h + 0.05, 0.12), "metal_y", "", "", "", 0.0, "post"))
	_bot(z - 2.0, "run")
	_exp("Lache")
	z -= 0.06
	return self

## Mortal en carrera desde el borde de la plataforma actual (acción del bot) sobre colchonetas
## (o foso de espuma) que empiezan a `gap` m del borde.
func flip(act: String, gap: float, mats_len: float, expect: String, foam := false, mats_mat := "mat_blue", off := 0.8) -> CourseLane:
	_bot(z + off, act)
	if expect != "":
		_exp(expect)
	y = 0.0
	z -= gap
	if foam:
		_add(Courses._foam("Foso de espuma", -4.0, z, 4.0, z - mats_len))
	else:
		_add(Courses._mats("Colchonetas", -3.5, z, 3.5, z - mats_len, mats_mat))
	z -= mats_len
	return self

## Botón de truco de la botonera en el punto `at` (relativo al cursor: +2 = 2 m antes).
func trick(act: String, at: float, expect: String) -> CourseLane:
	_bot(z + at, act)
	if expect != "":
		_exp(expect)
	return self

## Truco de pared (palm flip, wall flip): colchonetas de 6 m, pared de 1,6 m de ancho en el eje y
## botón de truco andando a 4 m de ella. Después el bot la rodea por el lado `side` y vuelve al eje.
func wall_trick(id: String, pat: String, expect: String, h: float, d: float, mat: String, alt: String, side := 1.0) -> CourseLane:
	_add(Courses._mats("Colchonetas", -3.5, z, 3.5, z - 6.0, "mat_blue"))
	z -= 6.0
	_bot(z + 6.0, "jog")
	_bot(z + 3.0, "pat:" + pat)
	_bot(z + 4.0, "jog", side * 2.4)
	_exp(expect)
	_add(Courses._blk(id, -0.8, z, 0.8, z - d, h, mat, expect, "colchonetas delante de la pared", alt))
	z -= d
	_bot(z - 1.0, "run", 0.0)
	return self

## Colchonetas a ras del suelo (zona de trucos en llano).
func mats(id: String, len_m: float, mat := "mat_blue", w := 7.0) -> CourseLane:
	_add(Courses._mats(id, -w * 0.5, z, w * 0.5, z - len_m, mat))
	z -= len_m
	return self

## Pieza de la ruta alternativa (fuera del carril del recorrido principal).
func side(id: String, x0: float, x1: float, z0: float, z1: float, h: float, mat: String, move: String, note: String, y0 := 0.0) -> CourseLane:
	_add(Courses._blk(id, x0, z + z0, x1, z + z1, h, mat, move, "ruta alternativa", note, y0))
	return self

## Pieza decorativa/estructural (sin ficha de movimiento propio).
func deco(x0: float, x1: float, z0: float, z1: float, h: float, mat: String, y0 := 0.0) -> CourseLane:
	var p := Courses._blk("", x0, z + z0, x1, z + z1, h, mat, "", "", "", y0)
	p.k = "deco"
	_add(p)
	return self

## Decoración del entorno (sin ficha ni paso del bot). `kind`: box · cyl (size.x = radio) · tree
## (size.x = copa, size.y = altura) · mural (pared con grafiti geométrico; size.x = largo, size.y =
## alto, size.z = grosor) · planter (jardinera con césped y arbustos) · lamp (farola). x y z relativos
## al cursor (z0 negativo = más adelante). Sin colisión salvo `collide`.
func scenery(kind: String, x: float, z0: float, size: Vector3, mat := "concrete", collide := false, yaw := 0.0, y0 := 0.0) -> CourseLane:
	c.pieces.append({"id": "", "k": "scn_" + kind, "base": Vector3(x, y0, z + z0), "size": size, "mat": mat,
		"yaw": yaw, "collide": collide, "move": "", "land": "", "alt": ""})
	return self

## Tramo de un circuito: datos para encadenarlo con el anterior y el siguiente.
func leg_of(circuit: String, circuit_name: String, leg: int, legs: int) -> CourseLane:
	c.circuit = circuit
	c.circuit_name = circuit_name
	c.leg = leg
	c.legs = legs
	return self

## Cierra el recorrido: meta `extra` m después del cursor.
func finish(extra := 6.0) -> Dictionary:
	c.length = -z + extra + 2.0
	if not c.has("land"):
		c.land = c.length
	return c
