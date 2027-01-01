class_name CuerpoBase
extends RefCounted
## El cuerpo del atleta debajo de la ropa (con un bóxer deportivo) y el vestidor que lo tapa por piezas.
## Cada prenda oculta la parte de cuerpo que cubre: así no se dibuja de más ni asoma piel a través de la tela.
## tronco, piernas y bóxer vienen de cuerpo.glb; cabeza, cuello, brazos y manos siguen siendo los del atleta.

const ARCHIVO := "res://assets/characters/atleta/cuerpo.glb"
const PRENDAS := {"top": ["camiseta"], "bottom": ["pantalon"], "shoes": ["zapatillas"]}
const CINTURA := 1.037    # m en reposo: desde aquí la cinturilla sustituye al borde del pantalón
const METE := 0.016      # m que se encoge el pecho debajo de la camiseta

var sk: Skeleton3D
var piezas := {}         # tronco · piernas · boxer
var puesto := {"top": true, "bottom": true, "shoes": true}
var mat: ShaderMaterial
var mat_piel: ShaderMaterial
var mallas := {}         # pantalón → [malla de siempre, copia que sabe la altura de cada punto en reposo]
var pretina := ShaderMaterial.new()      # cinturilla del pantalón: solo se ve sin camiseta o cuando se levanta
var asoma := false       # el aire levanta la camiseta y se ve la cintura

static func crear(s: Skeleton3D, piel: ShaderMaterial, capa: int) -> CuerpoBase:
	if not ResourceLoader.exists(ARCHIVO): return null
	var c := CuerpoBase.new()
	c.sk = s
	var ins := (load(ARCHIVO) as PackedScene).instantiate()
	c.mat = ShaderMaterial.new()
	c.mat.shader = load("res://shaders/atleta_cuerpo.gdshader")
	c.mat.set_shader_parameter("color", load("res://assets/characters/atleta/cuerpo.jpg"))
	c.mat_piel = piel
	if piel:
		for k in ["tono", "poros", "mapa_n", "mapa_m"]:
			var v: Variant = piel.get_shader_parameter(k)
			if v != null: c.mat.set_shader_parameter(k, v)
	for mi: MeshInstance3D in s.find_children("pantalon*", "MeshInstance3D", true, false): c.mallas[mi] = [mi.mesh, _con_altura(mi.mesh)]
	var tela := StandardMaterial3D.new()
	tela.albedo_color = Color(0.20, 0.21, 0.235)
	tela.roughness = 0.82
	tela.metallic_specular = 0.25
	tela.rim_enabled = true
	tela.rim = 0.15
	c.pretina.shader = load("res://shaders/atleta_cinturilla.gdshader")
	for mi: MeshInstance3D in ins.find_children("*", "MeshInstance3D", true, false):
		var n := "tronco" if mi.name.begins_with("tronco") else ("piernas" if mi.name.begins_with("piernas") else ("cintura" if mi.name.begins_with("cintura") else "boxer"))
		var m := MeshInstance3D.new()
		m.name = "cuerpo_" + n
		m.mesh = mi.mesh
		m.skin = mi.skin
		m.layers |= capa
		m.visible = false
		m.set_surface_override_material(0, tela if n == "boxer" else (c.pretina if n == "cintura" else c.mat))
		s.add_child(m)
		m.skeleton = NodePath("..")
		c.piezas[n] = m
	ins.free()
	c._repasa()
	return c

static func _con_altura(o: Mesh) -> ArrayMesh:
	var r := ArrayMesh.new()
	for i in o.get_surface_count():
		var a := o.surface_get_arrays(i)
		var u := PackedVector2Array()
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]: u.append(Vector2(v.y, 0.0))
		a[Mesh.ARRAY_TEX_UV2] = u
		r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (o as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		r.surface_set_material(i, o.surface_get_material(i))
	return r

## Quita o pone una prenda: "top", "bottom" o "shoes".
func viste(prenda: String, si: bool) -> void:
	puesto[prenda] = si
	for n: String in PRENDAS.get(prenda, []):
		for m: MeshInstance3D in sk.find_children(n + "*", "MeshInstance3D", true, false): m.visible = si
	_repasa()

func levanta(si: bool) -> void:
	if si == asoma: return
	asoma = si
	_repasa()

func _repasa() -> void:
	if piezas.is_empty(): return
	(piezas.tronco as MeshInstance3D).visible = not puesto.top or asoma
	(piezas.cintura as MeshInstance3D).visible = puesto.bottom and (not puesto.top or asoma)
	(piezas.boxer as MeshInstance3D).visible = not puesto.bottom
	(piezas.piernas as MeshInstance3D).visible = not puesto.bottom      # los pies van con las piernas: con zapatillas se recortan en el sombreado
	for m: MeshInstance3D in sk.find_children("pantalon*", "MeshInstance3D", true, false):
		var ve := (piezas.cintura as MeshInstance3D).visible
		if mallas.has(m) and m.mesh != mallas[m][1 if ve else 0]: m.mesh = mallas[m][1 if ve else 0]
		for i in m.mesh.get_surface_count():
			var t := m.get_active_material(i) as ShaderMaterial
			if ve and t and i == 0:
				for k in ["tinte", "hilo", "trama"]: pretina.set_shader_parameter(k, t.get_shader_parameter(k))
			if t and t.shader.resource_path.ends_with("atleta_tela.gdshader"): t.set_shader_parameter("corte", CINTURA if ve else 9.0)
	mat.set_shader_parameter("mete", METE if puesto.top else 0.0)
	mat.set_shader_parameter("tapado", 1.0 if puesto.top else 0.0)
	mat.set_shader_parameter("calzado", 1.0 if puesto.shoes else 0.0)
	if mat_piel: mat_piel.set_shader_parameter("hunde", 0.024 if puesto.top else 0.055)
