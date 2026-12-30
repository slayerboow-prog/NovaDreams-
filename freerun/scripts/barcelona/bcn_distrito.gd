class_name BcnDistrito
extends Node3D
## Distrito real de Barcelona (OpenStreetMap). El volumen de toda la zona está siempre a la vista (pesa poco); el detalle
## y las colisiones van por sectores que entran y salen alrededor del atleta.

const DIR := "res://assets/barcelona/"
## carpeta de datos del lugar en curso (sectores, mapas): el Gòtic en DIR y los demás en su subcarpeta
static var lugar := DIR
const TEX := "res://assets/barcelona/mat/"      # (copia propia del ruido y la madera: en la web las Ruinas van en otro paquete)
const DENTRO := 78.0                   # m del atleta al sector para pedir su detalle
const FUERA := 105.0                   # y para soltarlo
const DENTRO_MOVIL := 52.0             # en el móvil se pide más tarde y se suelta antes: menos sectores con detalle a la vez
const FUERA_MOVIL := 74.0
const CHOQUE := 40.0                   # la colisión, mucho antes de pisarla
const CHOQUE_FUERA := 70.0
## [foto, tinte (color final en lineal), gris, repeticiones/m, relieve, revoco caído, mojado, rugosidad, metal, veta, suave, color medio de la foto, contraste]
const FOTO := DIR + "mat/"
const MAT := {
	"revoco": ["revoco", Vector3(0.62, 0.58, 0.53), 0.6, 0.45, 0.55, 0.05, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.387, 0.347, 0.333), 1.6],
	"ladrillo": ["ladrillo", Vector3(0.21, 0.13, 0.09), 0.0, 0.5, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.194, 0.119, 0.078), 1.0],
	"piedra": ["piedra", Vector3(0.265, 0.215, 0.155), 0.1, 0.42, 0.8, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.374, 0.284, 0.173), 1.0],
	"mamposteria": ["silleria", Vector3(0.25, 0.195, 0.135), 0.1, 0.36, 1.25, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.243, 0.154, 0.082), 1.0],
	"montjuic": ["montjuic", Vector3(0.235, 0.195, 0.14), 0.2, 0.30, 1.1, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.136, 0.111, 0.066), 0.9],
	"hormigon": ["hormigon", Vector3(0.27, 0.265, 0.255), 0.75, 0.33, 0.8, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.072, 0.055, 0.038), 0.55],
	"blanco": ["hormigon", Vector3(0.66, 0.66, 0.645), 0.9, 0.33, 0.35, 0.0, 0.0, 0.8, 0.0, 0.0, 0.6, Vector3(0.072, 0.055, 0.038), 0.22],      # paneles blancos de un edificio moderno
	"teja": ["teja", Vector3(0.30, 0.115, 0.05), 0.0, 0.42, 1.2, 0.0, 0.0, 0.95, 0.0, 0.0, 0.0, Vector3(0.227, 0.06, 0.016), 1.0],
	"azotea": ["azotea", Vector3(0.118, 0.054, 0.034), 0.1, 0.55, 0.9, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, Vector3(0.09, 0.030, 0.018), 0.30],
	"losa": ["losa", Vector3(0.24, 0.22, 0.20), 0.4, 0.42, 0.8, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, Vector3(0.173, 0.142, 0.106), 1.0],
	"asfalto": ["asfalto", Vector3(0.205, 0.195, 0.180), 0.55, 0.30, 0.9, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.0715, 0.0695, 0.0615), 0.8],
	"cesped": ["cesped", Vector3(0.078, 0.108, 0.040), 0.75, 0.42, 1.1, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.324, 0.238, 0.103), 0.9],
	"arena": ["arena", Vector3(0.42, 0.33, 0.21), 0.2, 0.30, 0.9, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.288, 0.241, 0.199), 0.8],
	"corteza": ["corteza", Vector3(0.19, 0.16, 0.115), 0.1, 0.9, 1.2, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.087, 0.056, 0.038), 1.0],
	"madera_v": ["@wood", Vector3(0.24, 0.13, 0.07), 0.2, 0.55, 1.0, 0.0, 0.0, 0.8, 0.0, 1.0, 0.0, Vector3(0.18, 0.12, 0.08), 1.0],
	"pintada": ["@wood", Vector3(0.62, 0.62, 0.62), 0.95, 0.60, 0.7, 0.0, 0.0, 0.6, 0.0, 1.0, 0.3, Vector3(0.18, 0.12, 0.08), 0.6],
	"hierro": ["@wood", Vector3(0.055, 0.058, 0.066), 0.95, 0.6, 0.35, 0.0, 0.0, 0.45, 0.3, 0.0, 0.0, Vector3(0.18, 0.12, 0.08), 0.5],
}
static var noche := false
static var _mapa := Vector3(0, 0, 1)
static func _con_mapas(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("mapa", _mapa)
	m.set_shader_parameter("movil", 1.0 if Settings.is_mobile() else 0.0)
	if Settings.is_mobile():
		m.set_shader_parameter("pasos", 2)          # reflejos del suelo con menos lecturas
		m.set_shader_parameter("lejos_d", Vector2(56.0, 72.0))      # el detalle se quita a 72 m: ahí ya están las ventanas pintadas
	m.set_shader_parameter("encendido", 1.0 if noche else 0.40)
	m.set_shader_parameter("lluvia", 1.0 if noche else 0.45)
	m.set_shader_parameter("m_luz", load(lugar + "mapa_luz.png"))
	m.set_shader_parameter("m_focos", load(lugar + "mapa_focos.png"))
	m.set_shader_parameter("m_alto", load(lugar + "mapa_alto.png"))
	return m

static var _mats := {}
static var _piezas := {}
## hasta dónde se dibuja cada pieza del mobiliario (m)
const VISTA := {"platano": 170.0, "palmera": 170.0, "naranjo": 110.0, "quiosco": 130.0, "puesto": 120.0, "sombrilla": 100.0, "fuente": 110.0, "contenedor": 80.0,
	"halo": 130.0, "a4": 150.0, "barca": 420.0, "a4b": 110.0, "turismo": 120.0, "ranchera": 120.0, "taxi": 120.0, "furgoneta": 120.0, "coche_tapado": 110.0, "moto": 60.0, "drac": 120.0, "semaforo": 110.0, "bolsa": 45.0, "cono": 45.0, "vapor": 60.0, "farol_pared": 60.0, "clima": 45.0, "persiana": 90.0, "silla": 38.0, "mesa": 45.0, "bici": 45.0, "maceta": 40.0, "colgante": 60.0, "ropa": 60.0, "pizarra": 45.0, "papelera": 50.0}
const SOMBRA := ["a4", "barca", "a4b", "turismo", "ranchera", "taxi", "furgoneta", "coche_tapado", "moto", "drac", "e_caballo", "e_gotica", "e_gato", "e_ballena", "e_toro", "platano", "palmera", "naranjo", "quiosco", "puesto", "sombrilla", "fuente", "contenedor", "banco", "jardinera"]

static func pieza(n: String) -> Mesh:
	if not _piezas.has(n) and n in ["halo", "vapor"]:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1) if n == "halo" else Vector2(1.7, 3.4)
		q.center_offset = Vector3.ZERO if n == "halo" else Vector3(0, 1.7, 0)
		q.material = material(n)
		_piezas[n] = q
	if not _piezas.has(n):
		var e: Node = (load(DIR + "pieza_%s.glb" % n) as PackedScene).instantiate()
		var mi: MeshInstance3D = e.find_children("*", "MeshInstance3D", true, false)[0]
		var m: Mesh = mi.mesh.duplicate()
		for i in m.get_surface_count():
			var mo := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mo and mo.albedo_texture:           # modelo CC0 con sus propias texturas
				continue
			var no := String(mo.resource_name)
			m.surface_set_material(i, material("farol" if ("glass" in no or "bulb" in no) else no))
		_piezas[n] = m
		e.free()
	return _piezas[n]

static func _sombreador(f: String, prm := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/barcelona/%s.gdshader" % f)
	for k in prm:
		m.set_shader_parameter(k, prm[k])
	return _con_mapas(m)

static func _liso(c: Color, vertice := true, brillo := 0.0) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.vertex_color_use_as_albedo = vertice
	s.vertex_color_is_srgb = vertice
	s.roughness = 0.8
	s.metallic_specular = 0.3
	if brillo > 0.0:
		s.emission_enabled = true
		s.emission = c * brillo
	return s

static func _especial(n: String) -> Material:
	var ruido := load(TEX + "ruido.png")
	match n:
		"prop", "verde": return _sombreador("pieza")
		"neon": return _sombreador("neon", {"ta": load(DIR + "tex/neones.png")})
		"halo": return _sombreador("halo")
		"vapor": return _sombreador("vapor", {"ruido": ruido})
		"pintadas":
			var a := _liso(Color(0.8, 0.8, 0.8), false)
			a.albedo_texture = load(DIR + "tex/pintadas.png")
			a.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			return a
		"agua":
			var a := _liso(Color(0.75, 0.9, 0.95))
			a.roughness = 0.05
			a.metallic_specular = 0.8
			return a
		"interior": return _sombreador("interior", {"ruido": ruido})
		"pintura":
			var a := _liso(Color(0.98, 0.76, 0.10), false, 0.15)
			a.cull_mode = BaseMaterial3D.CULL_DISABLED
			return a
		"hoja": return _sombreador("hoja", {"ta": load(DIR + "tex/hojas.png")})
		"tela": return _sombreador("tela")
		"toldo": return _sombreador("tela", {"rayas": 1.0, "aire": 0.25})
		"ala": return _sombreador("paloma")
		"vitral": return _sombreador("vitral")
		"vitral_n": return _sombreador("vitral", {"claro": 1.0})
		"chapa": return _sombreador("chapa", {"modo": 0})
		"c_pintura", "c_cristal", "c_piezas", "c_piloto", "c_sombra":
			return _sombreador("coche_" + n.substr(2), {} if n == "c_sombra" else {"cielo": cielo()[0], "fuerza_cielo": cielo()[1], "aire": Vector3(0.24, 0.23, 0.30) if noche else Vector3(0.80, 0.82, 0.88)})
		"aigua", "solar":
			return _sombreador(n, {"ruido": ruido, "cielo": cielo()[0], "fuerza_cielo": cielo()[1], "aire": Vector3(0.24, 0.23, 0.30) if noche else Vector3(0.80, 0.82, 0.88)})
		"cl_ladrillo", "cl_suelo", "cl_metal", "cl_tubo", "cl_aviso", "cl_madera", "cl_tapa", "cl_luz", "cl_tobo":
			var k := ["cl_ladrillo", "cl_suelo", "cl_metal", "cl_tubo", "cl_aviso", "cl_madera", "cl_tapa", "cl_luz", "cl_tobo"].find(n)
			return _sombreador("cloaca", {"tipo": k, "ruido": ruido, "ta": load(FOTO + ("hormigon_c.jpg" if k == 1 else "ladrillo_c.jpg"))})
		"aiguota", "corrent": return _sombreador("cloaca_agua", {"ruido": ruido, "corre": 1.0 if n == "corrent" else 0.0})
		"vidrio": return _sombreador("chapa", {"modo": 1})
		"goma": return _sombreador("chapa", {"modo": 2})
		"cromo", "cromo_o": return _sombreador("chapa", {"modo": 3})
		"lente": return _sombreador("lente")
		"faro": return _sombreador("lente", {"modo": 1})
		"cartel": return _sombreador("cartel", {"ta": load(DIR + "tex/carteles.png")})
		"trencadis": return _sombreador("trencadis")
		"pluma", "blanco", "caucho": return _sombreador("pieza")
		"persianeta": return _sombreador("persianeta")
		"calado": return _sombreador("calado")
		"monte", "mar": return _sombreador("monte", {"mar": 1.0 if n == "mar" else 0.0, "aire": Color(0.40, 0.37, 0.46) if noche else Color(0.80, 0.80, 0.80), "luz": 0.55 if noche else 1.0})
		"placa":
			var a := _liso(Color(0.92, 0.90, 0.86), false)
			a.albedo_texture = load(lugar + "mapa_placas.png")
			a.roughness = 0.35
			return a
		"ventana": return _sombreador("ventana")
		"aparador": return _sombreador("aparador", {"ruido": ruido})
		"panot": return _sombreador("suelo", {"ruido": ruido, "tipo": 0, "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.27, 0.26, 0.245), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})
		"ones": return _sombreador("suelo", {"ruido": ruido, "tipo": 3, "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.27, 0.26, 0.245), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})
		"llamborda": return _sombreador("suelo", {"ruido": ruido, "tipo": 1, "ta": load(FOTO + "adoquin_c.jpg"), "na": load(FOTO + "adoquin_n.png"), "tinte": Vector3(0.215, 0.205, 0.19), "escala": 0.4, "media": Vector3(0.216, 0.194, 0.160), "pasos": 3 if Settings.is_mobile() else 7})
		"suelo": return _sombreador("suelo", {"ruido": ruido, "tipo": 2, "ta": load(FOTO + "asfalto_c.jpg"), "na": load(FOTO + "asfalto_n.png"), "tinte": Vector3(0.055, 0.056, 0.060), "escala": 0.33, "media": Vector3(0.0715, 0.0695, 0.0615), "pasos": 3 if Settings.is_mobile() else 7})
		"rotulo":
			var a := _liso(Color.WHITE, false)
			a.albedo_texture = load(DIR + "tex/rotulos.png")
			a.emission_enabled = true
			a.emission = Color.WHITE
			a.emission_texture = a.albedo_texture
			a.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			a.emission_energy_multiplier = 0.8
			return a
	return null

var man := {}
var atleta: Node3D
var sectores: Array[Vector2i] = []
var detalle := {}                      # sector -> nodo
var cuerpos := {}                      # sector -> StaticBody3D
var _datos := {}                       # sector -> {cajas, convexos, suelo, piezas, rompibles}
var rotos: Array[Rompibles] = []
signal roto(clase: String, pos: Vector3)
signal puesto(k: Vector2i, piezas: Dictionary)      # mobiliario de un sector listo: nombre -> {mm, base, lista}
signal quitado(k: Vector2i)
var _espera := 0
var _pide := {}                        # sector -> true: detalle en camino
var tiempos := {"detalle_ms": [], "choque_ms": []}
var con_parkour := true
var _mar: Image
var _aguas: Array[AABB] = []
var _sin_agua: Array[AABB] = []

static func material(n: String) -> Material:
	if _mats.has(n):
		return _mats[n]
	var es := _especial(n)
	if es:
		_mats[n] = es
		return es
	if n == "farol":
		var s := StandardMaterial3D.new()
		s.albedo_color = Color(0.9, 0.7, 0.45)
		s.emission_enabled = true
		s.emission = Color(1.0, 0.66, 0.32)
		s.emission_energy_multiplier = 2.6 if noche else 1.1
		_mats[n] = s
		return s
	var d: Array = MAT[{"esgrafiat": "revoco", "carreus": "revoco", "hidraulic": "losa", "rajola": "ladrillo"}.get(n, n)]
	var m := _con_mapas(ShaderMaterial.new())
	m.shader = load("res://shaders/barcelona/obra.gdshader")
	var b: String = (TEX + String(d[0]).substr(1)) if String(d[0]).begins_with("@") else FOTO + d[0]
	m.set_shader_parameter("ta", load(b + "_c.jpg"))
	m.set_shader_parameter("na", load(b + "_n.png"))
	m.set_shader_parameter("tb", load(FOTO + "ladrillo_c.jpg"))
	m.set_shader_parameter("ruido", load(TEX + "ruido.png"))
	var k := ["tinte", "gris", "escala", "bump", "descon", "mojado", "rugo", "metal", "gira", "suave", "media", "contraste"]
	for i in k.size():
		m.set_shader_parameter(k[i], d[i + 1])
	m.set_shader_parameter("lejos", 1.0 if n in ["revoco", "esgrafiat", "carreus", "mamposteria", "montjuic", "rajola", "blanco"] else 0.0)
	m.set_shader_parameter("dibujo", {"esgrafiat": 1.0, "hidraulic": 2.0, "carreus": 3.0}.get(n, 0.0))
	m.set_shader_parameter("propia", 0.42 if n == "hidraulic" else 0.0)
	m.set_shader_parameter("tope", 0.80 if n == "blanco" else 0.37)
	_mats[n] = m
	return m

static func suelta_materiales() -> void:
	_mats.clear()
	_piezas.clear()

func monta(quien: Node3D) -> void:
	atleta = quien
	_fdet_c.clear(); _hay_det.clear()
	man = _json(lugar + "distrito.json")
	_mapa = Vector3(man.mapa[0], man.mapa[1], man.mapa[2])
	for s in man.sectores:
		var k := Vector2i(int(s[0]), int(s[1]))
		sectores.append(k)
		for q in man.get("sitios", []):
			if String(q.nombre).contains("Catedral") and _dist(k, Vector3(q.x, 0, q.z)) < 45.0:
				_monu[k] = true
		var f := _ruta("s_%d_%d_base" % [k.x, k.y])
		if ResourceLoader.exists(f):
			var n: Node3D = (load(f) as PackedScene).instantiate()
			add_child(n)
			_viste(n)
			_oculta(n)
	var fo: Node3D = (load(_ruta("s_f_f_base")) as PackedScene).instantiate()
	add_child(fo)
	_viste(fo)
	for mi: MeshInstance3D in fo.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var mo := mi.get_surface_override_material(i)
			if mo is ShaderMaterial and mo == _mats.get("revoco"):
				var c := mo.duplicate() as ShaderMaterial
				c.set_shader_parameter("siempre", 1.0)
				mi.set_surface_override_material(i, c)
	if man.has("mar_red"):
		_mar = (load(lugar + "mapa_mar.png") as Texture2D).get_image()
		_aguas = [AABB(Vector3(-3000, float(man.mar) - 30.0, -3000), Vector3(6000, 30.0, 6000))] as Array[AABB]
	_limites()

## Se empieza en la plaza, delante de la portada de la Catedral
func salida() -> Array:
	var s: Array = man.salida
	return [Vector3(s[0], s[2] + 0.2, s[1]), Vector3(s[3], 0, s[4]).normalized()]

func _viste(raiz: Node) -> void:
	for mi: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, material(m.resource_name if m else "piedra"))
		var movil := Settings.is_mobile()
		var n := String(mi.name)
		if "fino" in n:
			mi.visibility_range_end = 26.0 if movil else 38.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif "detalle" in n:
			mi.visibility_range_end = 72.0 if movil else 140.0
		if "parkour" in n:
			mi.visible = con_parkour

## Los volúmenes reales tapan lo que hay detrás (occlusion culling)
func _oculta(raiz: Node) -> void:
	for mi: MeshInstance3D in raiz.find_children("*base*", "MeshInstance3D", true, false):
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			var m := mi.mesh.surface_get_material(i)
			if m and m.resource_name in ["losa", "suelo", "asfalto", "cesped", "arena"]:
				continue
			var o := v.size()
			v.append_array(a[Mesh.ARRAY_VERTEX])
			for q: int in a[Mesh.ARRAY_INDEX]:
				ix.append(q + o)
		if ix.is_empty():
			continue
		var oc := ArrayOccluder3D.new()
		oc.set_arrays(v, ix)
		var oi := OccluderInstance3D.new()
		oi.occluder = oc
		mi.add_child(oi)

func _dist(k: Vector2i, p: Vector3) -> float:
	var l := float(man.sector_m)
	return Vector2(maxf(maxf(k.x * l - p.x, p.x - (k.x + 1) * l), 0.0), maxf(maxf(k.y * l - p.z, p.z - (k.y + 1) * l), 0.0)).length()

## Modelo de un sector. Los distritos nuevos se guardan ya convertidos (.scn, unas cinco veces más ligeros que el .glb).
static func _ruta(n: String) -> String:
	return lugar + n + (".scn" if ResourceLoader.exists(lugar + n + ".scn") else ".glb")

## Cielo fotografiado y su fuerza, para el fondo y para los reflejos (coches, mar y placas). El móvil lleva solo el JPG ligero
static func cielo() -> Array:
	var ligero := DIR + "mat/cielo_m.jpg"
	var hdr := DIR + ("mat/cielo_noche.hdr" if noche else "mat/cielo.hdr")
	if ResourceLoader.exists(ligero) and (Settings.is_mobile() or not ResourceLoader.exists(hdr)):
		return [load(ligero), 0.5 if noche else 1.75]
	return [load(hdr), 0.55 if noche else 1.05]

## Datos de un sector o del distrito. En los paquetes van comprimidos (.json.gz): ocupan la cuarta parte.
static func _json(f: String) -> Variant:
	if FileAccess.file_exists(f + ".gz"):
		return JSON.parse_string(FileAccess.get_file_as_bytes(f + ".gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	return JSON.parse_string(FileAccess.get_file_as_string(f))

var _movil := Settings.is_mobile()
var _monu := {}                         # sectores con un monumento (la Catedral, el Pont del Bisbe…)
## El detalle de un sector. En el móvil hay una versión más ligera (sin barrotes ni molduras pequeñas); si no está, la completa.
## Qué fichero de detalle tiene cada sector y si existe. Se mira UNA vez por sector: `reparte` pasa diez veces por segundo por
## todos los sectores y antes preguntaba cada vez al disco (dos consultas por sector), que en el navegador del móvil es lento.
var _fdet_c := {}                          # sector -> ruta
var _hay_det := {}                         # sector -> bool
func _fdet(k: Vector2i) -> String:
	if _fdet_c.has(k):
		return _fdet_c[k]
	var f := ""
	if _movil:
		var m := lugar + "s_%d_%d_mov.glb" % [k.x, k.y]
		if ResourceLoader.exists(m):
			f = m
	if f == "":
		f = _ruta("s_%d_%d_det" % [k.x, k.y])
	_fdet_c[k] = f
	_hay_det[k] = ResourceLoader.exists(f)
	return f

## Reparte sectores alrededor de p. ya: todo de golpe (al entrar o al reaparecer lejos)
func reparte(p: Vector3, ya := false) -> void:
	if ya:
		_espera = Engine.get_physics_frames() + 20     # reaparición lejos: el atleta tarda en llegar y no hay que soltar lo recién pedido
	var nuevo := false
	for k in sectores:
		var d := _dist(k, p)
		if d < CHOQUE and not cuerpos.has(k) and (ya or not nuevo or d < 12.0):
			_choca(k)
			nuevo = true
		elif d > CHOQUE_FUERA and cuerpos.has(k):
			cuerpos[k].queue_free()
			cuerpos.erase(k)
		var f := _fdet(k)
		var lejos_ := 1.9 if _movil and _monu.has(k) else 1.0      # los monumentos conservan su detalle desde más lejos también en el móvil
		if d < (DENTRO_MOVIL if _movil else DENTRO) * lejos_ and not detalle.has(k):
			if ya:
				_pon(k, load(f) if _hay_det[k] else null)
			elif not _pide.has(k) and _hay_det[k]:
				ResourceLoader.load_threaded_request(f)
				_pide[k] = true
		elif d > (FUERA_MOVIL if _movil else FUERA) * lejos_ and detalle.has(k):
			if detalle[k]:
				detalle[k].queue_free()
				quitado.emit(k)
			detalle.erase(k)
	for k in _pide.keys():
		var f := _fdet(k)
		var e := ResourceLoader.load_threaded_get_status(f)
		if e == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pide.erase(k)
		if e == ResourceLoader.THREAD_LOAD_LOADED:
			_pon(k, ResourceLoader.load_threaded_get(f))
			break                             # uno por paso: no se acumula trabajo en un fotograma

func _pon(k: Vector2i, ps: PackedScene) -> void:
	if detalle.has(k):
		return
	var t := Time.get_ticks_usec()
	var n: Node3D = ps.instantiate() if ps else null
	if n:
		_viste(n)
		if _movil and _monu.has(k):
			for mi: MeshInstance3D in n.find_children("*detalle*", "MeshInstance3D", true, false):
				mi.visibility_range_end = 190.0
		add_child(n)
	if n:
		_amuebla(n, k)
	detalle[k] = n
	tiempos.detalle_ms.append((Time.get_ticks_usec() - t) / 1000.0)

func _lee(k: Vector2i) -> Dictionary:
	if not _datos.has(k):
		_datos[k] = _json(lugar + "s_%d_%d.json" % [k.x, k.y])
	return _datos[k]

## Mobiliario repetido (una orden de dibujo por clase y sector) y cristales que se rompen
func _amuebla(n: Node3D, k: Vector2i) -> void:
	var d := _lee(k)
	var es := 0.65 if Settings.is_mobile() else 1.0
	var c := Vector3((k.x + 0.5) * float(man.sector_m), 0, (k.y + 0.5) * float(man.sector_m))
	var pz := {}
	for nom: String in d.piezas:
		var l: Array = d.piezas[nom]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pieza(nom)
		mm.instance_count = l.size()
		for i in l.size():
			var e: Array = l[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, e[3]) * Basis.from_scale(Vector3.ONE * e[4]), Vector3(e[0], e[1], e[2]) - c))
			mm.set_instance_color(i, Color(e[5], e[6], e[7]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = c
		mi.visibility_range_end = (float(VISTA.get(nom, 70.0)) + 32.0) * es
		if not nom in SOMBRA:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		pz[nom] = {"mm": mm, "base": c, "l": l}
	pz["_toldos"] = d.get("toldos", [])
	pz["_escaparates"] = d.get("escaparates", [])
	puesto.emit(k, pz)
	if not d.rompibles.is_empty() and atleta is PlayerController:
		var r := Rompibles.new()
		n.add_child(r)
		r.monta(atleta, d.rompibles.map(func(e): return [Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[5]), e[6], e[7]]))
		r.roto.connect(func(c2, p2): roto.emit(c2, p2))

func _choca(k: Vector2i) -> void:
	var t := Time.get_ticks_usec()
	var d := _lee(k)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.name = "Choque_%d_%d" % [k.x, k.y]
	var o := b.create_shape_owner(b)
	for c in d.cajas:
		if c[0] == "parkour" and not con_parkour:
			continue
		var s := BoxShape3D.new()
		s.size = Vector3(c[4], c[5], c[6])
		var q := b.create_shape_owner(b)
		b.shape_owner_set_transform(q, Transform3D(Basis(Vector3.UP, c[7]), Vector3(c[1], c[2], c[3])))
		b.shape_owner_add_shape(q, s)
	for c: Array in d.convexos:
		var v := PackedVector3Array()
		for i in range(1, c.size(), 3):
			v.append(Vector3(c[i], c[i + 1], c[i + 2]))
		var s := ConvexPolygonShape3D.new()
		s.points = v
		b.shape_owner_add_shape(o, s)
	if not d.suelo.is_empty():
		var v := PackedVector3Array()
		for i in range(0, d.suelo.size(), 3):
			v.append(Vector3(d.suelo[i], d.suelo[i + 1], d.suelo[i + 2]))
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(v)
		b.shape_owner_add_shape(o, s)
	add_child(b)
	cuerpos[k] = b
	tiempos.choque_ms.append((Time.get_ticks_usec() - t) / 1000.0)

## Borde de la prueba: pared invisible, solo de esta demostración (no es geometría real)
func _limites() -> void:
	var b := StaticBody3D.new()
	b.name = "LimiteDePrueba"
	b.add_to_group("sin_trepar")
	b.collision_layer = 1
	b.collision_mask = 0
	var c: Array = man.contorno
	for i in c.size() - 1:
		var p := Vector3(c[i][0], 40.0, c[i][1])
		var q := Vector3(c[i + 1][0], 40.0, c[i + 1][1])
		var s := BoxShape3D.new()
		s.size = Vector3(p.distance_to(q) + 2.0, 190.0, 1.0)      # baja hasta -55: los túneles del metro también se cierran
		var o := b.create_shape_owner(b)
		var x := (q - p).normalized()
		b.shape_owner_set_transform(o, Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (p + q) * 0.5))
		b.shape_owner_add_shape(o, s)
	add_child(b)

func _physics_process(_dt: float) -> void:
	if atleta and is_instance_valid(atleta) and Engine.get_physics_frames() % 6 == 0 and Engine.get_physics_frames() > _espera:
		reparte(atleta.global_position)
	if _mar and atleta is PlayerController:          # mar solo donde hay mar: bajo tierra y en el muelle no se nada
		var q := atleta.global_position
		var r: Array = man.mar_red
		var i := Vector2i(int((q.x - float(r[0])) / float(r[2])), int((q.z - float(r[1])) / float(r[2])))
		var fuera := i.x < 0 or i.y < 0 or i.x >= _mar.get_width() or i.y >= _mar.get_height()      # más allá del mapa solo hay mar
		var agua := q.y > float(man.mar) - 5.0 and (fuera or _mar.get_pixel(i.x, i.y).r > 0.5)
		(atleta as PlayerController).water_volumes = _aguas if agua else _sin_agua
