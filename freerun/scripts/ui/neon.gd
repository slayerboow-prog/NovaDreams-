class_name Neon
extends RefCounted
## Estilo visual "neón" de la interfaz táctil, dibujado por código (sin imágenes):
## botones con halo de color, cuerpo oscuro con brillo, aro luminoso e icono vectorial.

const NAVY := Color(0.035, 0.05, 0.12)
const GOLD := Color(1.0, 0.78, 0.25)
const BLUE := Color(0.25, 0.65, 1.0)
const PURPLE := Color(0.68, 0.38, 1.0)
const CYAN := Color(0.25, 0.92, 0.88)
const ORANGE := Color(1.0, 0.6, 0.22)
const GREEN := Color(0.35, 0.95, 0.5)

## Botón redondo con volumen (estilo de juego de móvil cuidado, sin halos que ocupen sitio):
## sombra suave debajo, relleno en degradado de su color (claro arriba, oscuro abajo), contorno
## oscuro definido, reflejo de cristal arriba y aro interior claro. Pulsado: se hunde y brilla.
static func button(ci: CanvasItem, c: Vector2, r: float, col: Color, pressed: bool, alpha := 1.0) -> void:
	var a := alpha
	var cc := c + Vector2(0, r * 0.05) if pressed else c
	var dark := col.darkened(0.62)
	ci.draw_circle(c + Vector2(0, r * 0.1), r * 1.02, Color(0, 0, 0, 0.32 * a))          # sombra
	ci.draw_circle(cc, r, Color(dark, 0.92 * a))                                           # contorno
	# Degradado vertical (capas desplazadas hacia arriba, cada vez más claras)
	var base := col.darkened(0.25) if not pressed else col.lightened(0.15)
	ci.draw_circle(cc, r * 0.9, Color(base.darkened(0.25), 0.9 * a))
	for k in 5:
		var t := float(k + 1) / 5.0
		ci.draw_circle(cc + Vector2(0, -r * 0.06 * t), r * (0.88 - 0.1 * t), Color(base.lerp(base.lightened(0.35), t), 0.22 * a))
	# Reflejo de cristal arriba y aro interior claro
	ci.draw_arc(cc + Vector2(0, -r * 0.08), r * 0.62, PI * 1.12, PI * 1.88, 24, Color(1, 1, 1, 0.3 * a), maxf(1.5, r * 0.09), true)
	ci.draw_arc(cc, r * 0.9, 0, TAU, 56, Color(base.lightened(0.5), 0.55 * a), maxf(1.2, r * 0.035), true)
	if pressed:
		ci.draw_arc(cc, r * 1.06, 0, TAU, 48, Color(col.lightened(0.3), 0.7 * a), maxf(2.0, r * 0.07), true)

## Rectángulo redondeado con el mismo estilo (barra de habilidades).
static func panel_button(ci: CanvasItem, rect: Rect2, rad: float, col: Color, pressed: bool, alpha := 1.0) -> void:
	var a := alpha
	var rr := rect.grow(-1.0) if not pressed else Rect2(rect.position + Vector2(0, 2), rect.size)
	_rrect(ci, Rect2(rect.position + Vector2(0, rect.size.y * 0.07), rect.size), rad, Color(0, 0, 0, 0.3 * a))
	_rrect(ci, rr, rad, Color(col.darkened(0.62), 0.92 * a))
	var base := col.darkened(0.25) if not pressed else col.lightened(0.15)
	var inner := rr.grow(-maxf(2.0, rad * 0.22))
	_rrect(ci, inner, rad * 0.8, Color(base.darkened(0.2), 0.92 * a))
	_rrect(ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.55)), rad * 0.8, Color(base.lightened(0.25), 0.45 * a))
	_rrect(ci, Rect2(inner.position + Vector2(inner.size.x * 0.1, inner.size.y * 0.08), Vector2(inner.size.x * 0.8, inner.size.y * 0.16)), rad * 0.5, Color(1, 1, 1, 0.16 * a))

static func _rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(maxf(rad, 1.0)))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)

## Flecha curva (arco con punta). ccw = sentido antihorario en pantalla.
static func _curved_arrow(ci: CanvasItem, c: Vector2, rad: float, a0: float, a1: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := lerpf(a0, a1, i / 16.0)
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	ci.draw_polyline(pts, col, w, true)
	var tip: Vector2 = pts[pts.size() - 1]
	var dirv: Vector2 = (tip - pts[pts.size() - 3]).normalized()
	var nrm := Vector2(-dirv.y, dirv.x)
	ci.draw_colored_polygon(PackedVector2Array([tip + dirv * w * 1.6, tip - dirv * w * 0.6 + nrm * w * 1.5, tip - dirv * w * 0.6 - nrm * w * 1.5]), col)

static func _chevron(ci: CanvasItem, c: Vector2, s: float, dirv: Vector2, col: Color, w: float) -> void:
	var n := Vector2(-dirv.y, dirv.x)
	ci.draw_polyline(PackedVector2Array([c - dirv * s * 0.5 + n * s, c + dirv * s * 0.5, c - dirv * s * 0.5 - n * s]), col, w, true)

## Iconos vectoriales (s = semitamaño).
static func icon(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.2)
	match name:
		"jump":
			_chevron(ci, c + Vector2(0, s * 0.35), s * 0.9, Vector2.UP, col, w * 1.3)
			_chevron(ci, c - Vector2(0, s * 0.45), s * 0.9, Vector2.UP, col, w * 1.3)
		"back":
			_curved_arrow(ci, c, s * 0.8, deg_to_rad(40), deg_to_rad(320), col, w)
		"front":
			_curved_arrow(ci, c, s * 0.8, deg_to_rad(140), deg_to_rad(-140), col, w)
		"side_l", "side_r":
			var sg := -1.0 if name == "side_l" else 1.0
			_curved_arrow(ci, c + Vector2(0, s * 0.3), s * 0.85, deg_to_rad(90 + 70 * sg), deg_to_rad(90 - 110 * sg), col, w)
		"cork":
			var pts := PackedVector2Array()
			for i in 28:
				var t := i / 27.0
				var a := t * TAU * 1.3
				pts.append(c + Vector2(cos(a), sin(a)) * s * lerpf(0.25, 0.9, t))
			ci.draw_polyline(pts, col, w, true)
			ci.draw_circle(pts[pts.size() - 1], w * 1.1, col)
		"piru":
			_curved_arrow(ci, c, s * 0.8, deg_to_rad(40), deg_to_rad(320), col, w)
			ci.draw_line(c + Vector2(-s * 0.35, -s * 0.1), c + Vector2(s * 0.35, s * 0.25), col, w, true)
		"butterfly":
			ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(-s, -s * 0.7), c + Vector2(-s * 0.85, s * 0.55)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(s, -s * 0.7), c + Vector2(s * 0.85, s * 0.55)]), col)
			ci.draw_line(c + Vector2(0, -s * 0.5), c + Vector2(0, s * 0.6), Color(NAVY, 0.9), w * 0.8, true)
		"kick":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.25, -s), c + Vector2(-s * 0.55, s * 0.15), c + Vector2(-s * 0.05, s * 0.15),
				c + Vector2(-s * 0.3, s), c + Vector2(s * 0.55, -s * 0.2), c + Vector2(s * 0.05, -s * 0.2)]), col)
		"wheel":
			ci.draw_arc(c, s * 0.8, 0, TAU, 28, col, w, true)
			for i in 4:
				var a := i * PI * 0.25
				ci.draw_line(c - Vector2(cos(a), sin(a)) * s * 0.8, c + Vector2(cos(a), sin(a)) * s * 0.8, col, w * 0.6, true)
		"hand":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.45, -s * 0.05), Vector2(s * 0.9, s * 0.75)), col)
			for i in 4:
				var x := -s * 0.36 + i * s * 0.24
				ci.draw_line(c + Vector2(x, 0), c + Vector2(x, -s * (0.75 if i in [1, 2] else 0.6)), col, w * 0.9, true)
			ci.draw_line(c + Vector2(-s * 0.45, s * 0.3), c + Vector2(-s * 0.85, -s * 0.05), col, w * 0.9, true)
		"spin":
			_curved_arrow(ci, c, s * 0.75, deg_to_rad(200), deg_to_rad(520), col, w)
			ci.draw_circle(c, w * 0.9, col)
		"run":
			_chevron(ci, c + Vector2(-s * 0.35, 0), s * 0.8, Vector2.RIGHT, col, w * 1.2)
			_chevron(ci, c + Vector2(s * 0.35, 0), s * 0.8, Vector2.RIGHT, col, w * 1.2)
		"grab":
			ci.draw_arc(c + Vector2(0, s * 0.1), s * 0.6, deg_to_rad(200), deg_to_rad(340), 16, col, w, true)
			ci.draw_line(c + Vector2(-s * 0.56, -s * 0.1), c + Vector2(-s * 0.56, s * 0.7), col, w, true)
			ci.draw_line(c + Vector2(s * 0.56, -s * 0.1), c + Vector2(s * 0.56, s * 0.7), col, w, true)
			ci.draw_line(c + Vector2(-s, -s * 0.75), c + Vector2(s, -s * 0.75), col, w * 1.2, true)
		"vault":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.55, s * 0.15), Vector2(s * 1.1, s * 0.6)), col)
			_curved_arrow(ci, c + Vector2(0, s * 0.2), s * 0.85, deg_to_rad(200), deg_to_rad(340), col, w * 0.9)
		"roll":
			_curved_arrow(ci, c, s * 0.7, deg_to_rad(-60), deg_to_rad(240), col, w)
			ci.draw_line(c + Vector2(-s, s * 0.9), c + Vector2(s, s * 0.9), col, w * 0.8, true)
		"swap":
			ci.draw_line(c + Vector2(-s * 0.8, -s * 0.3), c + Vector2(s * 0.8, -s * 0.3), col, w * 1.2, true)
			_chevron(ci, c + Vector2(s * 0.6, -s * 0.3), s * 0.5, Vector2.RIGHT, col, w * 1.2)
			ci.draw_line(c + Vector2(-s * 0.8, s * 0.35), c + Vector2(s * 0.8, s * 0.35), col, w * 1.2, true)
			_chevron(ci, c + Vector2(-s * 0.6, s * 0.35), s * 0.5, Vector2.LEFT, col, w * 1.2)
		"list":
			for i in 3:
				var y := (i - 1) * s * 0.55
				ci.draw_circle(c + Vector2(-s * 0.7, y), w * 0.8, col)
				ci.draw_line(c + Vector2(-s * 0.35, y), c + Vector2(s * 0.8, y), col, w, true)
		"star":
			var st := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * PI / 5.0
				st.append(c + Vector2(cos(a), sin(a)) * s * (0.95 if i % 2 == 0 else 0.42))
			ci.draw_colored_polygon(st, col)
		"gear":
			ci.draw_arc(c, s * 0.55, 0, TAU, 24, col, w * 1.3, true)
			for i in 8:
				var a := i * TAU / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.6, c + Vector2(cos(a), sin(a)) * s * 0.95, col, w * 1.4, true)
		"respawn":
			_curved_arrow(ci, c, s * 0.75, deg_to_rad(-30), deg_to_rad(270), col, w)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 0.5), c + Vector2(-s, -s * 0.4), c + Vector2(-s * 0.5, s * 0.05),
				c + Vector2(0, -s * 0.7), c + Vector2(s * 0.5, s * 0.05), c + Vector2(s, -s * 0.4), c + Vector2(s, s * 0.5)]), col)

## Icono de un botón de la botonera según su tipo y valor.
static func icon_for(kind: String, value) -> String:
	match kind:
		"flip":
			match int(value):
				-2: return "back"
				2: return "front"
				4: return "side_l"
				0: return "side_r"
				3: return "butterfly"
		"cork": return "cork"
		"piru": return "piru"
		"kick": return "kick"
		"butterfly": return "butterfly"
		"change": return "swap"
		"vault": return "vault"
		"grab": return "grab"
		"action": return "roll"
		"skill":
			match String(value):
				"roundoff", "cartwheel": return "wheel"
				"raiz", "td_raiz": return "spin"
				"scoot": return "run"
				_: return "hand"
	return "star"

## Color de la familia de un botón.
static func color_for(kind: String, value) -> Color:
	match kind:
		"flip", "piru": return PURPLE
		"cork", "butterfly": return CYAN
		"kick": return ORANGE
		"change": return GOLD
		"vault": return BLUE
		"grab": return PURPLE
		"action": return GREEN
		"skill":
			match String(value):
				"td_raiz", "scoot": return GREEN
				_: return ORANGE
	return BLUE

# ---------------------------------------------------------------- iconos de atleta
## Posturas del atleta (x derecha, y abajo, unidades de semitamaño): cabeza, cuello, pelvis, codos,
## manos, rodillas y pies. Se dibujan como silueta de trazo grueso con extremos redondeados.
const POSES := {
	"stand": {"h": [0, -0.78], "n": [0, -0.56], "p": [0, 0.06], "le": [-0.2, -0.28], "lh": [-0.25, 0.02], "re": [0.2, -0.28], "rh": [0.25, 0.02],
		"lk": [-0.1, 0.46], "lf": [-0.12, 0.88], "rk": [0.1, 0.46], "rf": [0.12, 0.88]},
	"run": {"h": [0.18, -0.78], "n": [0.1, -0.56], "p": [-0.04, 0.06], "le": [-0.25, -0.32], "lh": [-0.42, -0.08], "re": [0.36, -0.36], "rh": [0.46, -0.62],
		"lk": [0.32, 0.36], "lf": [0.24, 0.84], "rk": [-0.3, 0.42], "rf": [-0.66, 0.56]},
	"tuck": {"h": [0.02, -0.72], "n": [-0.02, -0.48], "p": [-0.2, 0.2], "le": [0.2, -0.36], "lh": [0.44, -0.12], "re": [0.14, -0.3], "rh": [0.38, -0.04],
		"lk": [0.42, -0.06], "lf": [0.22, 0.5], "rk": [0.34, 0.06], "rf": [0.1, 0.58]},
	"layout": {"h": [0, -0.62], "n": [0, -0.44], "p": [0, 0.18], "le": [-0.12, -0.72], "lh": [-0.16, -0.98], "re": [0.12, -0.72], "rh": [0.16, -0.98],
		"lk": [-0.04, 0.55], "lf": [-0.05, 0.92], "rk": [0.04, 0.55], "rf": [0.05, 0.92]},
	"twist": {"h": [0, -0.74], "n": [0, -0.54], "p": [0, 0.1], "le": [-0.2, -0.36], "lh": [0.12, -0.42], "re": [0.2, -0.36], "rh": [-0.12, -0.42],
		"lk": [-0.04, 0.5], "lf": [-0.05, 0.9], "rk": [0.04, 0.5], "rf": [0.05, 0.9]},
	"star": {"h": [0, -0.7], "n": [0, -0.5], "p": [0, 0.1], "le": [-0.36, -0.6], "lh": [-0.66, -0.74], "re": [0.36, -0.6], "rh": [0.66, -0.74],
		"lk": [-0.3, 0.44], "lf": [-0.58, 0.78], "rk": [0.3, 0.44], "rf": [0.58, 0.78]},
	"handstand": {"h": [0, 0.42], "n": [0, 0.24], "p": [0, -0.36], "le": [-0.15, 0.56], "lh": [-0.2, 0.86], "re": [0.15, 0.56], "rh": [0.2, 0.86],
		"lk": [-0.26, -0.62], "lf": [-0.5, -0.9], "rk": [0.26, -0.62], "rf": [0.5, -0.9]},
	"bridge": {"h": [-0.46, 0.22], "n": [-0.36, 0.02], "p": [0.2, -0.26], "le": [-0.56, 0.4], "lh": [-0.62, 0.72], "re": [-0.48, 0.44], "rh": [-0.5, 0.72],
		"lk": [0.46, 0.14], "lf": [0.56, 0.72], "rk": [0.52, 0.2], "rf": [0.7, 0.72]},
	"vault": {"h": [-0.52, -0.3], "n": [-0.34, -0.24], "p": [0.24, -0.34], "le": [-0.26, 0.02], "lh": [-0.14, 0.28], "re": [-0.52, -0.02], "rh": [-0.72, 0.08],
		"lk": [0.56, -0.12], "lf": [0.86, -0.02], "rk": [0.52, -0.46], "rf": [0.84, -0.56]},
	"dive": {"h": [0.48, 0.06], "n": [0.3, -0.04], "p": [-0.26, -0.36], "le": [0.54, 0.22], "lh": [0.7, 0.46], "re": [0.48, 0.28], "rh": [0.6, 0.52],
		"lk": [-0.56, -0.5], "lf": [-0.86, -0.6], "rk": [-0.52, -0.4], "rf": [-0.84, -0.46]},
	"kong": {"h": [0.38, -0.34], "n": [0.2, -0.28], "p": [-0.34, -0.28], "le": [0.32, -0.02], "lh": [0.36, 0.26], "re": [0.24, 0.0], "rh": [0.24, 0.26],
		"lk": [-0.08, -0.02], "lf": [-0.5, 0.04], "rk": [-0.14, -0.08], "rf": [-0.56, -0.02]},
	"kick": {"h": [-0.14, -0.76], "n": [-0.1, -0.54], "p": [0, 0.06], "le": [-0.38, -0.44], "lh": [-0.62, -0.5], "re": [0.14, -0.34], "rh": [0.1, -0.08],
		"lk": [-0.06, 0.46], "lf": [-0.1, 0.88], "rk": [0.4, -0.04], "rf": [0.82, -0.12]},
}

static func _pose_pt(pose: Dictionary, k: String, c: Vector2, s: float, rot: float, mir: bool) -> Vector2:
	var v := Vector2(float(pose[k][0]), float(pose[k][1]))
	if mir:
		v.x = -v.x
	return c + v.rotated(rot) * s

## Silueta de atleta: `pose` de POSES, girada `rot` (radianes) y reflejada si `mir`.
static func athlete(ci: CanvasItem, pose_name: String, c: Vector2, s: float, col: Color, rot := 0.0, mir := false) -> void:
	var pose: Dictionary = POSES.get(pose_name, POSES.stand)
	var w := maxf(2.0, s * 0.17)
	var P := func(k: String) -> Vector2: return _pose_pt(pose, k, c, s, rot, mir)
	for chain in [["n", "p"], ["n", "le", "lh"], ["n", "re", "rh"], ["p", "lk", "lf"], ["p", "rk", "rf"]]:
		var pts := PackedVector2Array()
		for k in chain:
			pts.append(P.call(k))
		ci.draw_polyline(pts, col, w if chain[0] != "n" or chain[1] != "p" else w * 1.45, true)
		for q in pts:
			ci.draw_circle(q, (w if chain[1] != "p" else w * 1.45) * 0.5, col)
	ci.draw_circle(P.call("h"), s * 0.17, col)

## Arco con flecha alrededor de un icono (sentido de giro).
static func spin_arc(ci: CanvasItem, c: Vector2, rad: float, a0: float, a1: float, col: Color, s: float) -> void:
	_curved_arrow(ci, c, rad, a0, a1, Color(col, 0.85), maxf(1.5, s * 0.1))

## Icono de cada truco / habilidad / menú del modo gestos (estilo de la imagen de referencia).
static func trick_icon(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.5, s * 0.12)
	match id:
		"front":
			athlete(ci, "tuck", c, s * 0.82, col, deg_to_rad(120.0))
			spin_arc(ci, c, s * 0.98, deg_to_rad(-120), deg_to_rad(20), col, s)
		"back":
			athlete(ci, "tuck", c + Vector2(s * 0.05, 0), s * 0.82, col, deg_to_rad(-40.0), true)
			spin_arc(ci, c, s * 0.95, deg_to_rad(-60), deg_to_rad(-200), col, s)
		"full":
			athlete(ci, "twist", c, s * 0.95, col, deg_to_rad(-20.0))
			ci.draw_arc(c + Vector2(0, s * 0.1), s * 0.6, deg_to_rad(10), deg_to_rad(170), 16, Color(col, 0.8), w, true)
		"double_back":
			athlete(ci, "tuck", c, s * 0.85, col, deg_to_rad(110.0), true)
			spin_arc(ci, c, s * 0.98, deg_to_rad(200), deg_to_rad(330), col, s)
			spin_arc(ci, c, s * 0.98, deg_to_rad(20), deg_to_rad(150), col, s)
		"cork":
			athlete(ci, "kick", c, s * 0.95, col, deg_to_rad(-15.0))
		"side":
			athlete(ci, "tuck", c, s * 0.9, col, deg_to_rad(-60.0))
		"roundoff", "cartwheel":
			athlete(ci, "handstand", c + Vector2(0, -s * 0.05), s * 0.92, col, deg_to_rad(15.0 if id == "roundoff" else 0.0))
		"aerial":
			athlete(ci, "star", c, s * 0.92, col, deg_to_rad(-75.0))
		"bhs":
			athlete(ci, "bridge", c, s, col)
		"chutada":
			# Patada al aire, pecho fuera, echándose atrás
			athlete(ci, "kick", c, s * 0.92, col, deg_to_rad(-35.0))
			spin_arc(ci, c, s * 0.98, deg_to_rad(-70), deg_to_rad(-190), col, s)
		"spin_flip":
			athlete(ci, "star", c, s * 0.9, col, deg_to_rad(-35.0))
			ci.draw_arc(c, s * 0.75, deg_to_rad(200), deg_to_rad(340), 16, Color(col, 0.8), w, true)
		"vault", "speed":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.45, s * 0.32), Vector2(s * 0.9, s * 0.55)), Color(col, 0.75))
			athlete(ci, "vault", c + Vector2(0, -s * 0.12), s * 0.9, col, 0.0, id == "speed")
		"dive":
			# Tirarse de cabeza: cuerpo horizontal, brazos por delante, y una barra al frente
			ci.draw_line(c + Vector2(s * 0.85, -s * 0.75), c + Vector2(s * 0.85, s * 0.2), Color(col, 0.75), w * 1.4, true)
			ci.draw_line(c + Vector2(-s * 0.95, s * 0.5), c + Vector2(-s * 0.45, s * 0.5), Color(col, 0.55), w, true)
			ci.draw_line(c + Vector2(-s * 0.9, s * 0.72), c + Vector2(-s * 0.55, s * 0.72), Color(col, 0.4), w, true)
			athlete(ci, "layout", c + Vector2(-s * 0.05, -s * 0.12), s * 0.8, col, deg_to_rad(90.0))
		"dive_roll":
			ci.draw_line(c + Vector2(-s, s * 0.88), c + Vector2(s, s * 0.88), Color(col, 0.7), w, true)
			athlete(ci, "dive", c, s * 0.95, col)
		"kong", "kash":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.1, s * 0.34), Vector2(s * 0.85, s * 0.52)), Color(col, 0.75))
			athlete(ci, "kong" if id == "kong" else "tuck", c + Vector2(-s * 0.08, -s * 0.1), s * 0.95, col, 0.0 if id == "kong" else deg_to_rad(90.0))
		"wall_flip", "palm":
			ci.draw_line(c + Vector2(s * 0.8, -s), c + Vector2(s * 0.8, s), Color(col, 0.75), w * 1.6, true)
			athlete(ci, "tuck", c + Vector2(-s * 0.1, 0), s * 0.85, col, deg_to_rad(-150.0 if id == "wall_flip" else -60.0), true)
		"wall_run":
			ci.draw_line(c + Vector2(s * 0.85, -s), c + Vector2(s * 0.85, s), Color(col, 0.75), w * 1.6, true)
			athlete(ci, "run", c + Vector2(-s * 0.05, 0), s * 0.9, col, deg_to_rad(-55.0))
		"webster":
			athlete(ci, "kick", c, s * 0.9, col, deg_to_rad(140.0))
		"gainer":
			athlete(ci, "tuck", c, s * 0.85, col, deg_to_rad(-60.0), true)
			_chevron(ci, c + Vector2(s * 0.75, s * 0.75), s * 0.25, Vector2.RIGHT, col, w)
		"precision":
			ci.draw_rect(Rect2(c + Vector2(-s, s * 0.62), Vector2(s * 0.5, s * 0.38)), Color(col, 0.75))
			ci.draw_rect(Rect2(c + Vector2(s * 0.5, s * 0.62), Vector2(s * 0.5, s * 0.38)), Color(col, 0.75))
			athlete(ci, "tuck", c + Vector2(0, -s * 0.15), s * 0.8, col)
		"spin360":
			_curved_arrow(ci, c, s * 0.7, deg_to_rad(200), deg_to_rad(340), col, w * 1.6)
			_curved_arrow(ci, c, s * 0.7, deg_to_rad(20), deg_to_rad(160), col, w * 1.6)
		"super_jump":
			icon(ci, "jump", c, s * 0.95, col)
		"run":
			athlete(ci, "run", c, s * 0.95, col)
		"cart":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s, -s * 0.6), c + Vector2(-s * 0.7, -s * 0.6), c + Vector2(-s * 0.45, s * 0.35), c + Vector2(s * 0.7, s * 0.35)]), col, w * 1.4, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.62, -s * 0.38), c + Vector2(s * 0.9, -s * 0.38), c + Vector2(s * 0.7, s * 0.18), c + Vector2(-s * 0.46, s * 0.18)]), col)
			ci.draw_circle(c + Vector2(-s * 0.3, s * 0.7), s * 0.14, col)
			ci.draw_circle(c + Vector2(s * 0.55, s * 0.7), s * 0.14, col)
		"trophy":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.85), c + Vector2(s * 0.55, -s * 0.85), c + Vector2(s * 0.45, -s * 0.2),
				c + Vector2(s * 0.12, s * 0.15), c + Vector2(-s * 0.12, s * 0.15), c + Vector2(-s * 0.45, -s * 0.2)]), col)
			ci.draw_arc(c + Vector2(-s * 0.55, -s * 0.5), s * 0.28, deg_to_rad(90), deg_to_rad(270), 10, col, w * 1.2, true)
			ci.draw_arc(c + Vector2(s * 0.55, -s * 0.5), s * 0.28, deg_to_rad(-90), deg_to_rad(90), 10, col, w * 1.2, true)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.1, s * 0.12), Vector2(s * 0.2, s * 0.42)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.45, s * 0.52), Vector2(s * 0.9, s * 0.28)), col)
		"map":
			# plano plegado en tres con un pin
			var pts := PackedVector2Array([c + Vector2(-s * 0.9, -s * 0.55), c + Vector2(-s * 0.3, -s * 0.75), c + Vector2(s * 0.3, -s * 0.55),
				c + Vector2(s * 0.9, -s * 0.75), c + Vector2(s * 0.9, s * 0.6), c + Vector2(s * 0.3, s * 0.8), c + Vector2(-s * 0.3, s * 0.6), c + Vector2(-s * 0.9, s * 0.8)])
			pts.append(pts[0])
			ci.draw_polyline(pts, col, w * 1.3, true)
			ci.draw_line(c + Vector2(-s * 0.3, -s * 0.75), c + Vector2(-s * 0.3, s * 0.6), col, w, true)
			ci.draw_line(c + Vector2(s * 0.3, -s * 0.55), c + Vector2(s * 0.3, s * 0.8), col, w, true)
			ci.draw_circle(c + Vector2(0, -s * 0.12), s * 0.26, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, 0), c + Vector2(s * 0.2, 0), c + Vector2(0, s * 0.42)]), col)
		"people":
			ci.draw_circle(c + Vector2(0, -s * 0.42), s * 0.27, col)
			ci.draw_colored_polygon(_dome(c + Vector2(0, s * 0.55), s * 0.55, s * 0.62), col)
			for sx in [-1.0, 1.0]:
				ci.draw_circle(c + Vector2(sx * s * 0.62, -s * 0.28), s * 0.2, Color(col, 0.85))
				ci.draw_colored_polygon(_dome(c + Vector2(sx * s * 0.68, s * 0.45), s * 0.38, s * 0.45), Color(col, 0.85))
		_:
			icon(ci, id, c, s, col)

## Semielipse rellena (hombros de las siluetas de personas).
static func _dome(base: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		pts.append(base + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
