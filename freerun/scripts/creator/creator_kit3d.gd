class_name CreatorKit3D
extends WorldKit
## FREERUN CREATOR · constructor de geometría del editor.
##
## Es el WorldKit del juego (mismas primitivas, misma fusión por material, misma colisión) con
## tres añadidos que solo afectan a los mapas de Creator:
##   · acabados propios (LOOK): hormigón de paneles prefabricados y metales que se leen a la luz
##   · tinte por pieza: un material «nombre#rrggbb» usa la textura del material con ese color
##   · mallas orgánicas (rocas, copas, tubos) con las caras hacia fuera: las primitivas del juego
##     las generan con el orden de vértices invertido y se veían huecas desde el editor

const CONCRETE := preload("res://shaders/creator_concrete.gdshader")

## material -> [color, color 2, panel (m), losa (m), oscurecido de junta, taladros]
const LOOK := {
	"arena_conc": [Color(0.66, 0.65, 0.62), Color(0.55, 0.54, 0.52), Vector2(1.5, 1.5), Vector2(1.5, 1.5), 0.5, 1.0],
	"concrete": [Color(0.78, 0.77, 0.73), Color(0.68, 0.67, 0.63), Vector2(2.0, 1.25), Vector2(2.0, 2.0), 0.4, 1.0],
	"concrete_d": [Color(0.5, 0.5, 0.5), Color(0.42, 0.42, 0.42), Vector2(2.0, 1.25), Vector2(2.0, 2.0), 0.45, 1.0],
	"arena_conc_d": [Color(0.38, 0.385, 0.4), Color(0.32, 0.325, 0.34), Vector2(3.0, 3.0), Vector2(3.0, 3.0), 0.4, 0.0],
	"brutal": [Color(0.58, 0.575, 0.56), Color(0.47, 0.465, 0.45), Vector2(1.25, 2.5), Vector2(2.5, 2.5), 0.55, 1.0],
	"brutal_w": [Color(0.74, 0.7, 0.63), Color(0.63, 0.59, 0.52), Vector2(2.5, 1.25), Vector2(2.5, 2.5), 0.45, 1.0],
	"arena_deck": [Color(0.4, 0.41, 0.43), Color(0.32, 0.33, 0.35), Vector2(2.0, 1.0), Vector2(1.0, 1.0), 0.45, 0.0],
	"arena_deck_l": [Color(0.6, 0.6, 0.59), Color(0.52, 0.52, 0.51), Vector2(2.0, 1.0), Vector2(2.0, 1.0), 0.45, 0.0],
	"arena_track": [Color(0.5, 0.46, 0.42), Color(0.42, 0.38, 0.35), Vector2(2.0, 1.0), Vector2(1.0, 2.0), 0.4, 0.0],
}
## Metales: más claros y menos espejo (sin entorno que reflejar salían casi negros)
const METAL := {
	"steel": [Color(0.62, 0.65, 0.7), Color(0.46, 0.49, 0.54), 0.42, 0.35],
	"metal": [Color(0.5, 0.54, 0.6), Color(0.38, 0.41, 0.46), 0.5, 0.35],
	"graphite": [Color(0.2, 0.215, 0.245), Color(0.15, 0.16, 0.185), 0.5, 0.3],
	"metal_y": [Color(0.98, 0.74, 0.1), Color(0.78, 0.56, 0.08), 0.5, 0.15],
	"cont_b": [Color(0.08, 0.3, 0.78), Color(0.06, 0.22, 0.6), 0.5, 0.15],
	"cont_r": [Color(0.8, 0.13, 0.11), Color(0.6, 0.1, 0.09), 0.5, 0.15],
	"cont_g": [Color(0.12, 0.5, 0.33), Color(0.09, 0.38, 0.25), 0.5, 0.15],
	"foliage": [Color(0.38, 0.6, 0.22), Color(0.22, 0.42, 0.13), 1.0, 0.0],
	"jungle_leaf": [Color(0.24, 0.52, 0.17), Color(0.13, 0.35, 0.1), 0.8, 0.0],
	"jungle_leaf_l": [Color(0.44, 0.66, 0.2), Color(0.27, 0.48, 0.13), 0.8, 0.0],
}
## Colores para teñir una pieza (campo «c.col» de la pieza: 0 = el color del material)
const TINTS := ["", "f2f4f8", "9aa3b2", "2b303a", "d3202a", "ff7a1a", "ffc81f", "3bbf5b", "18b8c9", "1f6fff", "6a3df0", "e23d9a"]

static var _look := {}
var _cap: SurfaceTool = null

static func tinted(m: String, idx: int) -> String:
	return m if idx <= 0 or idx >= TINTS.size() else "%s#%s" % [m, TINTS[idx]]

## Color que se ve de un material (para muestras de la interfaz)
static func look_color(m: String) -> Color:
	var base := m.get_slice("#", 0)
	if "#" in m:
		return Color(m.get_slice("#", 1))
	if LOOK.has(base):
		return LOOK[base][0]
	if METAL.has(base):
		return METAL[base][0]
	return (WorldKit.MATS.get(base, [Color.GRAY]) as Array)[0]

static func look_texture(m: String) -> Texture2D:
	var base := m.get_slice("#", 0)
	if LOOK.has(base):
		return WorldKit.world_texture("ph_wall")[0]
	var pat: int = (WorldKit.MATS.get(base, [0, 0, 0]) as Array)[2]
	var spec: Array = WorldKit.TEX_BY_NAME.get(base, WorldKit.TEX_BY_PATTERN.get(pat, []))
	return WorldKit.world_texture(spec[0])[0] if not spec.is_empty() else null

static func look_material(name: String) -> ShaderMaterial:
	if _look.has(name):
		return _look[name]
	var base := name.get_slice("#", 0)
	var m: ShaderMaterial
	if LOOK.has(base):
		var d: Array = LOOK[base]
		m = ShaderMaterial.new()
		m.shader = CONCRETE
		m.set_shader_parameter("albedo", d[0])
		m.set_shader_parameter("albedo2", d[1])
		m.set_shader_parameter("panel", d[2])
		m.set_shader_parameter("slab", d[3])
		m.set_shader_parameter("joint_dark", d[4])
		m.set_shader_parameter("holes", d[5])
		var tx: Array = WorldKit.world_texture("ph_wall")
		m.set_shader_parameter("tex", tx[0])
		m.set_shader_parameter("tex_avg", Vector3(tx[1].r, tx[1].g, tx[1].b))
		if base.begins_with("arena_deck"):
			m.set_shader_parameter("tex_strength", 0.28)      # suelo grande: sin manchas repetidas
	else:
		m = WorldKit.make_material(base)
		if METAL.has(base) or "#" in name:
			m = m.duplicate() as ShaderMaterial
		if METAL.has(base):
			var e: Array = METAL[base]
			m.set_shader_parameter("albedo", e[0])
			m.set_shader_parameter("albedo2", e[1])
			m.set_shader_parameter("roughness_value", e[2])
			m.set_shader_parameter("metallic_value", e[3])
	if "#" in name:
		var c := Color(name.get_slice("#", 1))
		m.set_shader_parameter("albedo", c)
		m.set_shader_parameter("albedo2", c.darkened(0.18))
	_look[name] = m
	return m

func material(name: String) -> ShaderMaterial:
	return look_material(name)

func _st(p: Vector3, mat_name: String) -> SurfaceTool:
	if _cap != null:
		return _cap
	if not _mat_names.has(mat_name):
		_mat_names = _mat_names.duplicate()
		_mat_names.append(mat_name)
	return super._st(p, mat_name)

func _outward(p: Vector3, mat_name: String, build: Callable) -> void:
	_cap = SurfaceTool.new()
	_cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	build.call()
	var arr := _cap.commit_to_arrays()
	_cap = null
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return
	_append_outward(_st(p, mat_name), arr)

## Copia los triángulos dejando cada uno mirando hacia donde apunta su normal
static func _append_outward(st: SurfaceTool, arr: Array) -> void:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	for t in vs.size() / 3:
		var i := t * 3
		var g := (vs[i + 2] - vs[i]).cross(vs[i + 1] - vs[i])      # frente de Godot: sentido horario
		var order := [0, 1, 2] if g.dot(ns[i] + ns[i + 1] + ns[i + 2]) >= 0.0 else [0, 2, 1]
		for o: int in order:
			if not cs.is_empty():
				st.set_color(cs[i + o])
			st.set_normal(ns[i + o])
			st.add_vertex(vs[i + o])

func _rock_mesh(st: SurfaceTool, xf: Transform3D, size: Vector3, rough: float, flat_top: bool) -> void:
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	super._rock_mesh(tmp, xf, size, rough, flat_top)
	_append_outward(st, tmp.commit_to_arrays())

func blob(pos: Vector3, radii: Vector3, mat_name: String, seed := 0.0, noise := 0.25, rings := 7, segs := 12) -> void:
	_outward(pos, mat_name, func(): super_blob(pos, radii, mat_name, seed, noise, rings, segs))

func super_blob(pos: Vector3, radii: Vector3, mat_name: String, seed: float, noise: float, rings: int, segs: int) -> void:
	super.blob(pos, radii, mat_name, seed, noise, rings, segs)

func tube(points: Array, radii: Array, mat_name: String, seg := 8) -> void:
	_outward(points[0], mat_name, func(): super_tube(points, radii, mat_name, seg))

func super_tube(points: Array, radii: Array, mat_name: String, seg: int) -> void:
	super.tube(points, radii, mat_name, seg)

## Cilindro con sombreado liso y las dos tapas (el del juego es facetado y sin tapa inferior)
func _cyl_mesh(st: SurfaceTool, xf: Transform3D, r: float, h: float, seg: int) -> void:
	var hh := Vector3.UP * h * 0.5
	var nb := xf.basis.orthonormalized()
	seg = maxi(seg, 10)
	var dn := Color(0.86, 0.86, 0.86)
	# el sentido de los triángulos depende solo de si la base está reflejada
	var flip := xf.basis.determinant() < 0.0
	var top := xf * hh
	var bot := xf * -hh
	var pb := xf * (Vector3.RIGHT * r - hh)
	var pt := xf * (Vector3.RIGHT * r + hh)
	var pn := nb.x
	for i in range(1, seg + 1):
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / seg)
		var qb := xf * (d * r - hh)
		var qt := xf * (d * r + hh)
		var qn := nb * d
		_tri3(st, pb, pt, qt, pn, pn, qn, dn, Color.WHITE, Color.WHITE, flip)
		_tri3(st, pb, qt, qb, pn, qn, qn, dn, Color.WHITE, dn, flip)
		_tri3(st, top, qt, pt, nb.y, nb.y, nb.y, Color.WHITE, Color.WHITE, Color.WHITE, flip)
		_tri3(st, bot, pb, qb, -nb.y, -nb.y, -nb.y, dn, dn, dn, flip)
		pb = qb
		pt = qt
		pn = qn

static func _tri3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color, flip: bool) -> void:
	st.set_color(ca)
	st.set_normal(na)
	st.add_vertex(a)
	st.set_color(cc if flip else cb)
	st.set_normal(nc if flip else nb)
	st.add_vertex(c if flip else b)
	st.set_color(cb if flip else cc)
	st.set_normal(nb if flip else nc)
	st.add_vertex(b if flip else c)
