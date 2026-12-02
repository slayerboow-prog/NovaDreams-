class_name ArenaDecor
extends Node3D
## Vestido de la ARENA COMPETITIVA con la identidad PROFECT ARENA: pórtico de salida y meta,
## marcadores LED, mástiles de focos, banderolas, vallas acolchadas, línea de salida a cuadros,
## tarimas de jueces y rótulos con la tipografía de la marca.
## Rendimiento: todas las piezas se fusionan en UNA malla por material (6 materiales = 6 llamadas
## de dibujo para toda la decoración). Las piezas con colisión van además a WorldKit (sólidas).

const MATS := {
	"frame": [Color("1a2133"), 0.0, 0.55, 0.6],         # estructura metálica oscura
	"steel": [Color("8d97ab"), 0.0, 0.35, 0.8],
	"white": [Color("eef1f6"), 0.0, 0.7, 0.0],
	"black": [Color("12151d"), 0.0, 0.8, 0.0],
	"flip": [Color("ff7a14"), 0.45, 0.4, 0.0],           # paneles luminosos del modo FLIP
	"race": [Color("10c4e6"), 0.45, 0.4, 0.0],
	"battle": [Color("b040ff"), 0.45, 0.4, 0.0],
	"gold": [Color("ffc83d"), 0.5, 0.35, 0.3],
	"lamp": [Color("fff6e0"), 1.4, 0.3, 0.0],
	"pad_r": [Color("d8323f"), 0.0, 0.75, 0.0],         # vallas acolchadas rojas y blancas
	"pad_w": [Color("f2f2f2"), 0.0, 0.75, 0.0],
	"banner": [Color("0d1426"), 0.0, 0.9, 0.0],
}

var _st := {}
var kit: WorldKit
var labels := 0

static var _font: Font

func build(w: WorldBuilder) -> void:
	kit = w.kit
	name = "ArenaDecor"
	_flip_park()
	_race_area()
	_freestyle_pit()
	_commit()

# ------------------------------------------------------------------ primitivas

func box(c: Vector3, s: Vector3, mat: String, yaw := 0.0, collide := false) -> void:
	if not _st.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[mat] = st
	var st: SurfaceTool = _st[mat]
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var h := s * 0.5
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var o := n * h
		var uu := u * h
		var vv := v * h
		var p := [o - uu - vv, o - uu + vv, o + uu + vv, o + uu - vv]
		var wn := b * n
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(wn)
			st.add_vertex(c + b * (p[idx] as Vector3))
	if collide:
		kit.collider(c, s, yaw)
		kit.solids.append(AABB(c - s * 0.5, s) if is_zero_approx(fmod(yaw, 180.0)) else AABB(c - Vector3(s.z, s.y, s.x) * 0.5, Vector3(s.z, s.y, s.x)))

func label(text: String, pos: Vector3, yaw: float, size_px: int, col: Color, pixel := 0.01, outline := 0) -> void:
	var l := Label3D.new()
	l.text = text
	if _font == null:
		_font = ArenaStyle.font("display")
	l.font = _font
	l.font_size = size_px
	l.pixel_size = pixel
	l.modulate = col
	l.outline_size = outline
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.position = pos
	l.rotation.y = deg_to_rad(yaw)
	l.double_sided = false
	l.shaded = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(l)
	labels += 1

func _commit() -> void:
	for mat in _st:
		var st: SurfaceTool = _st[mat]
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var d: Array = MATS[mat]
		var m := StandardMaterial3D.new()
		m.albedo_color = d[0]
		m.roughness = d[2]
		m.metallic = d[3]
		if float(d[1]) > 0.0:
			m.emission_enabled = true
			m.emission = d[0]
			m.emission_energy_multiplier = d[1]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if float(d[1]) <= 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Decor_" + mat
		add_child(mi)
	_st.clear()

# ------------------------------------------------------------------ piezas compuestas

## Mástil de focos: poste, travesaño y cuatro focos luminosos mirando a la zona
func light_mast(base: Vector3, yaw: float, h := 11.0) -> void:
	box(base + Vector3(0, h * 0.5, 0), Vector3(0.32, h, 0.32), "frame", 0.0, true)
	box(base + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), "steel")
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	box(base + Vector3(0, h, 0), Vector3(2.6, 0.2, 0.3), "frame", yaw)
	for k in 4:
		var off := b * Vector3(-0.96 + k * 0.64, 0.45, 0.12)
		box(base + Vector3(0, h, 0) + off, Vector3(0.5, 0.5, 0.18), "steel", yaw)
		box(base + Vector3(0, h, 0) + off + b * Vector3(0, 0, 0.1), Vector3(0.4, 0.4, 0.04), "lamp", yaw)

## Marcador LED: bastidor oscuro con panel luminoso del color del modo y rótulo
func led_board(c: Vector3, width: float, yaw: float, mat: String, text: String, h := 1.0, collide := true) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	box(c + Vector3(0, h * 0.5, 0), Vector3(width, h, 0.3), "frame", yaw, collide)
	box(c + Vector3(0, h * 0.5, 0) + b * Vector3(0, 0, 0.16), Vector3(width - 0.2, h - 0.2, 0.02), mat, yaw)
	box(c + Vector3(0, h * 0.5, 0) + b * Vector3(0, 0, 0.175), Vector3(width - 0.2, (h - 0.2) * 0.5, 0.01), "banner", yaw)
	if text != "":
		label(text, c + Vector3(0, h * 0.5, 0) + b * Vector3(0, 0, 0.2), yaw, 64, Color.WHITE, minf(0.011, (h - 0.25) / 64.0 * 0.9))

## Banderola vertical en mástil
func flag(base: Vector3, mat: String, yaw: float, h := 5.0) -> void:
	box(base + Vector3(0, h * 0.5, 0), Vector3(0.12, h, 0.12), "steel")
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	box(base + Vector3(0, h - 1.4, 0) + b * Vector3(0.55, 0, 0), Vector3(1.0, 2.4, 0.04), "banner", yaw)
	box(base + Vector3(0, h - 1.4, 0) + b * Vector3(0.55, -0.6, 0.03), Vector3(1.0, 0.25, 0.02), mat, yaw)
	box(base + Vector3(0, h - 0.3, 0) + b * Vector3(0.55, 0, 0.03), Vector3(1.0, 0.12, 0.02), mat, yaw)

## Valla acolchada roja y blanca (tramos de 2 m)
func pad_wall(a: Vector3, b: Vector3, h := 0.7) -> void:
	var d := b - a
	var l := d.length()
	var n := maxi(int(round(l / 2.0)), 1)
	var yaw := rad_to_deg(atan2(d.x, d.z)) + 90.0
	for k in n:
		var c := a + d * ((k + 0.5) / n)
		box(c + Vector3(0, h * 0.5, 0), Vector3(l / n, h, 0.35), "pad_r" if k % 2 == 0 else "pad_w", yaw, true)

# ------------------------------------------------------------------ zonas

func _flip_park() -> void:
	var z0 := CompData.FLIP_Z + 2.0
	for s in CompData.SURFACES:
		var x: float = s.x
		# pórtico sobre las dos torres con el nombre de la superficie
		var gy := CompData.TOWER_H + 3.2
		box(Vector3(x - 5.6, gy * 0.5, CompData.FLIP_Z - 2.6), Vector3(0.35, gy, 0.35), "frame", 0.0, true)
		box(Vector3(x + 5.6, gy * 0.5, CompData.FLIP_Z - 2.6), Vector3(0.35, gy, 0.35), "frame", 0.0, true)
		box(Vector3(x, gy, CompData.FLIP_Z - 2.6), Vector3(11.6, 1.5, 0.35), "frame")
		box(Vector3(x, gy, CompData.FLIP_Z - 2.42), Vector3(11.3, 1.25, 0.03), "banner")
		box(Vector3(x, gy - 0.66, CompData.FLIP_Z - 2.4), Vector3(11.3, 0.1, 0.03), "flip")
		box(Vector3(x, gy + 0.66, CompData.FLIP_Z - 2.4), Vector3(11.3, 0.1, 0.03), "flip")
		label(String(s.name), Vector3(x, gy + 0.05, CompData.FLIP_Z - 2.36), 0.0, 96, Color.WHITE, 0.0105)
		label("FLIP CHALLENGE  ·  " + CompData.TIERS[int(s.tier)].name, Vector3(x, gy - 0.44, CompData.FLIP_Z - 2.36), 0.0, 40, Color(1, 0.75, 0.45), 0.006)
		# frente de cada torre: franja luminosa y letra de la torre
		for side in 2:
			var tx := CompData.tower_x(s, side)
			box(Vector3(tx, CompData.TOWER_H - 0.45, z0 + 0.02), Vector3(3.0, 0.14, 0.04), "flip")
			box(Vector3(tx, 0.9, z0 + 0.02), Vector3(3.0, 0.08, 0.04), "flip")
			label("TORRE %s" % ["A", "B"][side], Vector3(tx, CompData.TOWER_H - 1.3, z0 + 0.05), 0.0, 64, Color(1, 1, 1, 0.9), 0.008)
		# marcadores LED al fondo de la zona de recepción
		led_board(Vector3(x, 0, z0 + 16.3), 15.0, 0.0, "flip", "PROFECT ARENA", 1.1)
		flag(Vector3(x - 8.6, 0, z0 + 15.6), "flip", 0.0)
		flag(Vector3(x + 8.6, 0, z0 + 15.6), "flip", 180.0)
	# focos de toda la zona
	for p in [Vector3(-158, 0, -150), Vector3(-158, 0, -134), Vector3(-86, 0, -150), Vector3(-86, 0, -134)]:
		light_mast(p, 90.0 if p.x < -120 else -90.0)

func _race_area() -> void:
	# pórtico de SALIDA / META sobre las tres salidas (x = −53, z −123..−87)
	var gx := -52.6
	var h := 6.2
	for z in [-123.2, -86.8]:
		box(Vector3(gx, h * 0.5, z), Vector3(0.6, h, 0.6), "frame", 0.0, true)
		box(Vector3(gx, 0.2, z), Vector3(1.2, 0.4, 1.2), "steel")
		box(Vector3(gx - 0.32, h * 0.5, z), Vector3(0.04, h - 0.6, 0.18), "race", 0.0)
	box(Vector3(gx, h, -105), Vector3(0.6, 1.8, 36.8), "frame")
	box(Vector3(gx - 0.32, h, -105), Vector3(0.03, 1.5, 36.2), "banner")
	box(Vector3(gx - 0.34, h - 0.78, -105), Vector3(0.02, 0.1, 36.2), "race")
	box(Vector3(gx - 0.34, h + 0.78, -105), Vector3(0.02, 0.1, 36.2), "race")
	label("SALIDA  ·  PROFECT ARENA  ·  META", Vector3(gx - 0.36, h + 0.03, -105), -90.0, 96, Color.WHITE, 0.0115)
	label("SALIDA  ·  PROFECT ARENA  ·  META", Vector3(gx + 0.36, h + 0.03, -105), 90.0, 96, Color.WHITE, 0.0115)
	# línea de salida a cuadros en el suelo (x = −56..−55)
	for k in 70:
		var z := -122.0 + k * 0.5
		for j in 2:
			box(Vector3(-55.75 + j * 0.5, 0.035, z + 0.25), Vector3(0.5, 0.012, 0.5), "white" if (k + j) % 2 == 0 else "black")
	# separadores de calle en la salida
	for z in [-95.0, -102.0, -109.0, -114.5, -121.0]:
		box(Vector3(-57.5, 0.035, z), Vector3(5.0, 0.012, 0.12), "white")
	# vallas acolchadas por el borde exterior (con huecos para entrar)
	pad_wall(Vector3(-163, 0, -125.2), Vector3(-60, 0, -125.2))
	pad_wall(Vector3(-163, 0, -84.8), Vector3(-60, 0, -84.8))
	pad_wall(Vector3(-165.2, 0, -123), Vector3(-165.2, 0, -110))
	pad_wall(Vector3(-165.2, 0, -100), Vector3(-165.2, 0, -87))
	# marcadores LED a lo largo de las rectas
	for x in [-80.0, -112.0, -144.0]:
		led_board(Vector3(x, 0, -126.4), 12.0, 0.0, "race", "RACE  ·  PROFECT ARENA", 1.0)
		led_board(Vector3(x, 0, -83.6), 12.0, 180.0, "race", "RACE  ·  PROFECT ARENA", 1.0)
	# líneas blancas de la zona
	box(Vector3(-107, 0.03, -124.6), Vector3(114, 0.01, 0.15), "white")
	box(Vector3(-107, 0.03, -85.4), Vector3(114, 0.01, 0.15), "white")
	for p in [Vector3(-167.5, 0, -126.5), Vector3(-167.5, 0, -83.5), Vector3(-60, 0, -128.5), Vector3(-60, 0, -81.5)]:
		light_mast(p, 0.0 if p.z < -105 else 180.0, 12.0)
	for k in 5:
		flag(Vector3(-62 - k * 24.0, 0, -127.8), "race", 0.0, 4.5)

func _freestyle_pit() -> void:
	var c := CompData.FS_CENTER
	# tarima de jueces en el lado sur, mirando al foso
	box(c + Vector3(0, 0.3, 12.6), Vector3(8, 0.6, 2.6), "frame", 0.0, true)
	box(c + Vector3(0, 0.95, 12.0), Vector3(6.4, 0.7, 0.6), "banner", 0.0, true)
	box(c + Vector3(0, 0.95, 11.68), Vector3(6.2, 0.12, 0.02), "battle")
	label("JUECES", c + Vector3(0, 1.05, 11.66), 180.0, 64, Color.WHITE, 0.007)
	for k in 3:
		box(c + Vector3(-2.0 + k * 2.0, 1.45, 12.3), Vector3(0.7, 0.4, 0.06), "battle")
	# marcadores a los lados
	led_board(c + Vector3(-15.4, 0, 0), 14.0, 90.0, "battle", "FREESTYLE BATTLE", 1.1)
	led_board(c + Vector3(15.4, 0, 0), 14.0, -90.0, "battle", "FREESTYLE BATTLE", 1.1)
	led_board(c + Vector3(0, 0, -11.4), 20.0, 0.0, "battle", "PROFECT ARENA  ·  60 SEGUNDOS", 1.1)
	# conos luminosos en las esquinas y círculo central
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(c + Vector3(sx * 13.6, 0.5, sz * 9.6), Vector3(0.5, 1.0, 0.5), "frame", 0.0, true)
			box(c + Vector3(sx * 13.6, 1.05, sz * 9.6), Vector3(0.4, 0.1, 0.4), "battle")
	for k in 32:
		var a := TAU * k / 32.0
		box(c + Vector3(cos(a) * 3.0, 0.035, sin(a) * 3.0), Vector3(0.62, 0.012, 0.14), "white", -rad_to_deg(a) + 90.0)
	for p in [c + Vector3(-17, 0, -12), c + Vector3(17, 0, -12)]:
		light_mast(p, 180.0 if p.x < c.x else 180.0, 11.0)
