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
const ADELANTO := 20.0                 # m que se adelanta la carga en el sentido de la carrera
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
	"blanco": ["hormigon", Vector3(0.47, 0.47, 0.455), 0.9, 0.33, 0.35, 0.0, 0.0, 0.8, 0.0, 0.0, 0.6, Vector3(0.072, 0.055, 0.038), 0.22],      # paneles blancos de un edificio moderno
	"teja": ["teja", Vector3(0.30, 0.115, 0.05), 0.0, 0.42, 1.2, 0.0, 0.0, 0.95, 0.0, 0.0, 0.0, Vector3(0.227, 0.06, 0.016), 1.0],
	"azotea": ["azotea", Vector3(0.118, 0.054, 0.034), 0.1, 0.55, 0.9, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, Vector3(0.09, 0.030, 0.018), 0.30],
	"terrat": ["azotea", Vector3(0.80, 0.74, 0.70), 1.0, 0.55, 0.6, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, Vector3(0.09, 0.030, 0.018), 0.22],      # azotea con el color de la foto aérea en el vértice
	"losa": ["losa", Vector3(0.24, 0.22, 0.20), 0.4, 0.42, 0.8, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, Vector3(0.173, 0.142, 0.106), 1.0],
	"asfalto": ["asfalto", Vector3(0.205, 0.195, 0.180), 0.55, 0.30, 0.9, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.0715, 0.0695, 0.0615), 0.8],
	"cesped": ["cesped", Vector3(0.078, 0.108, 0.040), 0.75, 0.42, 1.1, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.324, 0.238, 0.103), 0.9],
	"roca": ["roca", Vector3(0.235, 0.195, 0.150), 0.15, 0.42, 1.7, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.400, 0.339, 0.272), 1.15],      # costa de Torrevieja: caliza ocre (Poly Haven, CC0)
	"sal": ["arena", Vector3(0.66, 0.66, 0.69), 1.0, 0.55, 1.2, 0.0, 0.0, 0.8, 0.0, 0.0, 0.0, Vector3(0.288, 0.241, 0.199), 0.45],
	"pista": ["asfalto", Vector3(0.9, 0.9, 0.9), 0.9, 0.5, 0.7, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.0715, 0.0695, 0.0615), 0.5],
	"arena": ["arena", Vector3(0.42, 0.33, 0.21), 0.2, 0.30, 0.9, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.288, 0.241, 0.199), 0.8],
	"corteza": ["corteza", Vector3(0.19, 0.16, 0.115), 0.1, 0.9, 1.2, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, Vector3(0.087, 0.056, 0.038), 1.0],
	"madera_v": ["@wood", Vector3(0.24, 0.13, 0.07), 0.2, 0.55, 1.0, 0.0, 0.0, 0.8, 0.0, 1.0, 0.0, Vector3(0.18, 0.12, 0.08), 1.0],
	"pintada": ["@wood", Vector3(0.62, 0.62, 0.62), 0.95, 0.60, 0.7, 0.0, 0.0, 0.6, 0.0, 1.0, 0.3, Vector3(0.18, 0.12, 0.08), 0.6],
	"hierro": ["@wood", Vector3(0.055, 0.058, 0.066), 0.95, 0.6, 0.35, 0.0, 0.0, 0.45, 0.3, 0.0, 0.0, Vector3(0.18, 0.12, 0.08), 0.5],
}
static var noche := false
static var _mapa := Vector3(0, 0, 1)
static var _cota := Vector2(-12.0, 24.0)
static var caracter := ""               # "poble" o "costa": fuera de Barcelona el suelo, los rótulos y las fachadas lejanas son otros
static var ensanche := false             # barrio de calles anchas con tráfico
static func _con_mapas(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("mapa", _mapa)
	m.set_shader_parameter("cota", _cota)
	m.set_shader_parameter("sol_fijo", 1.0 if sol_fijo else 0.0)
	if sol_fijo:
		m.set_shader_parameter("m_sol", load(lugar + "mapa_sol.png"))
	m.set_shader_parameter("movil", 1.0 if Settings.is_mobile() else 0.0)
	if Settings.is_mobile():
		m.set_shader_parameter("pasos", 2)          # reflejos del suelo con menos lecturas
		m.set_shader_parameter("lejos_d", Vector2(56.0, 72.0))      # el detalle se quita a 72 m: ahí ya están las ventanas pintadas
	m.set_shader_parameter("encendido", 1.0 if noche else 0.40)
	m.set_shader_parameter("lluvia", 1.0 if noche else 0.0)      # en el Eixample, calle seca: se tienen que leer los carriles
	m.set_shader_parameter("m_luz", load(lugar + "mapa_luz.png"))
	m.set_shader_parameter("m_focos", load(lugar + "mapa_focos.png"))
	m.set_shader_parameter("m_alto", load(lugar + "mapa_alto.png"))
	if ResourceLoader.exists(lugar + "mapa_color.jpg"):
		m.set_shader_parameter("m_color", load(lugar + "mapa_color.jpg"))
		m.set_shader_parameter("con_color", 1.0)
	if ResourceLoader.exists(lugar + "mapa_orilla.png"):      # playas: espuma y arena mojada
		m.set_shader_parameter("m_orilla", load(lugar + "mapa_orilla.png"))
		m.set_shader_parameter("con_orilla", 1.0)
	if ResourceLoader.exists(lugar + "mapa_acera.png"):
		m.set_shader_parameter("m_acera", load(lugar + "mapa_acera.png"))
	return m

static var _mats := {}
static var _piezas := {}
## hasta dónde se dibuja cada pieza del mobiliario (m)
const VISTA := {"platano": 170.0, "pino": 170.0, "arbusto": 90.0, "palmera": 170.0, "naranjo": 110.0, "quiosco": 130.0, "puesto": 120.0, "sombrilla": 200.0, "fuente": 110.0, "contenedor": 80.0,
	"halo": 130.0, "bajante": 62.0, "a4": 150.0, "barca": 420.0, "a4b": 110.0, "turismo": 120.0, "ranchera": 120.0, "taxi": 120.0, "furgoneta": 120.0, "coche_tapado": 110.0, "moto": 60.0, "drac": 120.0, "semaforo": 110.0, "bolsa": 45.0, "cono": 45.0, "vapor": 60.0, "farol_pared": 60.0, "clima": 45.0, "persiana": 90.0, "silla": 38.0, "mesa": 45.0, "bici": 45.0, "maceta": 40.0, "colgante": 60.0, "ropa": 60.0, "pizarra": 45.0, "papelera": 50.0}
const SOMBRA := ["a4", "barca", "a4b", "turismo", "ranchera", "taxi", "furgoneta", "coche_tapado", "moto", "drac", "e_caballo", "e_gotica", "e_gato", "e_ballena", "e_toro", "platano", "pino", "palmera", "naranjo", "quiosco", "puesto", "sombrilla", "fuente", "contenedor", "banco", "jardinera"]

static func pieza(n: String) -> Mesh:
	if not _piezas.has(n) and n in ["halo", "vapor"]:
		var q := QuadMesh.new()
		q.size = Vector2(1, 1) if n == "halo" else Vector2(1.7, 3.4)
		q.center_offset = Vector3.ZERO if n == "halo" else Vector3(0, 1.7, 0)
		q.material = material(n)
		_piezas[n] = q
	if not _piezas.has(n) and n.ends_with("_l"):      # versión ligera: mismos materiales que la completa
		var gr := pieza(n.trim_suffix("_l"))
		var eg: Node = (load(DIR + "pieza_%s.glb" % n.trim_suffix("_l")) as PackedScene).instantiate()
		var el: Node = (load(DIR + "pieza_%s.glb" % n) as PackedScene).instantiate()
		var mg: Mesh = (eg.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		var ml: Mesh = (el.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
		for i in ml.get_surface_count():
			for j in mg.get_surface_count():
				if mg.surface_get_material(j).resource_name == ml.surface_get_material(i).resource_name:
					ml.surface_set_material(i, gr.surface_get_material(j))
		_piezas[n] = ml
		eg.free()
		el.free()
	if not _piezas.has(n) and not ResourceLoader.exists(DIR + "pieza_%s.glb" % n):      # mejor un mapa sin esa pieza que un mapa que no arranca
		push_error("falta la pieza " + n)
		_piezas[n] = ArrayMesh.new()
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

## El mismo sombreador con los interruptores de este material escritos como constantes: la imagen es idéntica, pero la gráfica ya
## no lleva a cuestas (ni evalúa en cada píxel) lo que el material no usa: mosaicos, esgrafiados, revoco caído, ventanas pintadas…
## El sol multiplicado por la sombra calculada de antemano (v_sol)
const LUZ := """
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * v_sol;
	DIFFUSE_LIGHT += nl * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW); float nh = clamp(dot(NORMAL, h), 0.0, 1.0); float nv = max(dot(NORMAL, VIEW), 0.0001); float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.012); float d = nh * nh * (a * a - 1.0) + 1.0; float f5 = pow(1.0 - lh, 5.0);
	SPECULAR_LIGHT += nl * LIGHT_COLOR * SPECULAR_AMOUNT * min(a * a / (PI * d * d), 9.0) * (0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 0.0001)) * mix(v_f0, clamp(50.0 * v_f0, 0.0, 1.0), f5);
}
"""
static var sol_fijo := false             # true: sin sombras del motor, las calculadas de antemano
static var a_medida := true
static var _hechos := {}
static func _fija(f: String, vals: Dictionary) -> Shader:
	var ruta := "res://shaders/barcelona/%s.gdshader" % f
	var base: Shader = load(ruta)
	if not a_medida:
		return base
	var clave := f + str(vals)
	if not _hechos.has(clave):
		var c := base.code.replace("#include \"luces.gdshaderinc\"", (load("res://shaders/barcelona/luces.gdshaderinc") as ShaderInclude).code)
		for k: String in vals:
			var re := RegEx.create_from_string("uniform (int|float) %s = [^;]+;" % k)
			var v: float = vals[k]
			c = re.sub(c, "const $1 %s = %s;" % [k, "%d" % int(v) if re.search(c) and re.search(c).get_string(1) == "int" else "%.4f" % v])
		if vals.get("sol_fijo", 0.0) > 0.5 and not c.contains("void light()"):
			c += LUZ
		var s := Shader.new()
		s.code = c
		_hechos[clave] = s
	return _hechos[clave]

static func _sombreador(f: String, prm := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if f == "suelo":
		m.shader = _fija(f, {"tipo": prm.tipo, "movil": 1.0 if Settings.is_mobile() else 0.0, "pasos": 2 if Settings.is_mobile() else prm.pasos, "sol_fijo": 1.0 if sol_fijo else 0.0})
	elif sol_fijo and f in ["pieza", "hoja", "gente", "arena"]:
		m.shader = _fija(f, {"sol_fijo": 1.0})
	else:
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
			var a := _liso(Color(0.75, 0.9, 0.95, 0.62))
			a.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			a.roughness = 0.05
			a.metallic_specular = 0.8
			return a
		"interior": return _sombreador("interior", {"ruido": ruido})
		"pintura":
			var a := _liso(Color(0.98, 0.76, 0.10), false, 0.15)
			a.cull_mode = BaseMaterial3D.CULL_DISABLED
			return a
		"hoja": return _sombreador("hoja", {"ta": load(DIR + "tex/hojas.png")})
		"hoja2": return _sombreador("hoja", {"ta": load(DIR + "tex/ramas.png"), "viveza": 0.25, "tono": 0.58})      # ramas dibujadas en tools/barcelona/ramas.py
		"valla": return _sombreador("valla")
		"vista", "vistacopa": return _sombreador(n, {"ruido": ruido, "aire": Color(0.40, 0.37, 0.46) if noche else Color(0.80, 0.80, 0.80), "luz": 0.30 if noche else 1.0})
		"cascada", "espuma": return _sombreador(n, {"ruido": ruido})
		"tela": return _sombreador("tela")
		"toldo": return _sombreador("tela", {"rayas": 1.0, "aire": 0.25})
		"ala": return _sombreador("paloma")
		"vitral": return _sombreador("vitral")
		"vitral_n": return _sombreador("vitral", {"claro": 1.0})
		"chapa": return _sombreador("chapa", {"modo": 0})
		"c_pintura", "c_cristal", "c_piezas", "c_piloto", "c_sombra":
			return _sombreador("coche_" + n.substr(2), {} if n == "c_sombra" else {"cielo": cielo()[0], "fuerza_cielo": cielo()[1], "aire": Vector3(0.24, 0.23, 0.30) if noche else Vector3(0.80, 0.82, 0.88)})
		"sal_luz", "sal_viva":      # cueva de sal: la luz atraviesa la pared
			var a := StandardMaterial3D.new()
			a.vertex_color_use_as_albedo = true
			a.roughness = 0.6
			a.albedo_color = Color(0.56, 0.47, 0.48) if n == "sal_luz" else Color(0.95, 0.93, 0.93)
			a.emission_enabled = true
			a.emission = Color(0.95, 0.66, 0.66) if n == "sal_luz" else Color(1.0, 0.93, 0.92)
			a.emission_energy_multiplier = 0.045 if n == "sal_luz" else 0.30
			return a
		"rosa": return _sombreador("aigua", {"ruido": ruido, "cielo": cielo()[0], "fuerza_cielo": cielo()[1], "aire": Vector3(0.24, 0.23, 0.30) if noche else Vector3(0.80, 0.82, 0.88), "rosa": 1.0})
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
		"reixa": return _sombreador("reixa")
		"monte", "mar": return _sombreador("monte", {"mar": 1.0 if n == "mar" else 0.0, "aire": Color(0.40, 0.37, 0.46) if noche else Color(0.84, 0.80, 0.73) if caracter == "costa" else Color(0.80, 0.80, 0.80), "luz": 0.55 if noche else 1.0})
		"placa":
			var a := _liso(Color(0.92, 0.90, 0.86), false)
			a.albedo_texture = load(lugar + "mapa_placas.png")
			a.roughness = 0.35
			return a
		"ventana": return _sombreador("ventana")
		"aparador": return _sombreador("aparador", {"ruido": ruido})
		"panot": return _sombreador("suelo", {"ruido": ruido, "tipo": {"costa": 5, "poble": 6}.get(caracter, 0), "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.108, 0.103, 0.097) if caracter == "costa" else Vector3(0.105, 0.102, 0.097) if caracter == "poble" else Vector3(0.150, 0.146, 0.140) if ensanche else Vector3(0.27, 0.26, 0.245), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})
		"pavi": return _sombreador("suelo", {"ruido": ruido, "tipo": 5, "banda": 0.0, "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.108, 0.103, 0.097), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})      # pavimento con el color de la foto aérea
		"ones": return _sombreador("suelo", {"ruido": ruido, "tipo": 3, "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.27, 0.26, 0.245), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})
		"vorera": return _sombreador("suelo", {"ruido": ruido, "tipo": 7 if caracter == "costa" else 6, "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.175, 0.112, 0.094), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})      # acera rojiza de Torrevieja
		"gaudi": return _sombreador("suelo", {"ruido": ruido, "tipo": 4, "ta": load(FOTO + "losa_c.jpg"), "na": load(FOTO + "losa_n.png"), "tinte": Vector3(0.150, 0.157, 0.156), "escala": 0.5, "media": Vector3(0.173, 0.142, 0.106), "pasos": 3 if Settings.is_mobile() else 7})
		"llamborda": return _sombreador("suelo", {"ruido": ruido, "tipo": 1, "ta": load(FOTO + "adoquin_c.jpg"), "na": load(FOTO + "adoquin_n.png"), "tinte": Vector3(0.215, 0.205, 0.19), "escala": 0.4, "media": Vector3(0.216, 0.194, 0.160), "pasos": 3 if Settings.is_mobile() else 7})
		"suelo": return _sombreador("suelo", {"ruido": ruido, "tipo": 2, "ta": load(FOTO + "asfalto_c.jpg"), "na": load(FOTO + "asfalto_n.png"), "nuevo": 0.85 if caracter == "costa" else 0.5, "tinte": Vector3(0.082, 0.080, 0.079) if caracter == "costa" else Vector3(0.088, 0.085, 0.082) if ensanche else Vector3(0.055, 0.056, 0.060), "escala": 0.33, "media": Vector3(0.0715, 0.0695, 0.0615), "pasos": 3 if Settings.is_mobile() else 7})
		"rotulo":
			var a := _liso(Color.WHITE, false)
			a.albedo_texture = load(DIR + ("tex/rotulos_es.png" if caracter == "costa" else "tex/rotulos.png"))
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
	if n == "arena" or n == "sal":      # se hunde al pisarla (BcnArena)
		var z: Array = MAT[n]
		var a := _sombreador("arena", {"ta": load(FOTO + "arena_c.jpg"), "na": load(FOTO + "arena_n.png"), "ruido": load(TEX + "ruido.png"), "media": z[11], "tinte": z[1], "escala": z[3], "ondas": 1.0 if n == "arena" else 0.0})
		_arenas.append(a)
		_mats[n] = a
		return a
	var d: Array = MAT[{"seto": "cesped", "esgrafiat": "revoco", "carreus": "revoco", "hidraulic": "losa", "rajola": "ladrillo"}.get(n, n)]
	var m := _con_mapas(ShaderMaterial.new())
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
	m.shader = _fija("obra", {"movil": 1.0 if Settings.is_mobile() else 0.0, "gira": d[9], "descon": d[5], "mojado": d[6], "metal": d[8], "suave": d[10],
		"lejos": m.get_shader_parameter("lejos"), "dibujo": m.get_shader_parameter("dibujo"), "propia": m.get_shader_parameter("propia"), "sol_fijo": 1.0 if sol_fijo else 0.0, "limpio": 1.0 if caracter == "costa" else 0.0, "costa": 1.0 if caracter == "costa" else 0.0})
	_mats[n] = m
	return m

static func suelta_materiales() -> void:
	_mats.clear()
	_mats_b.clear()
	_piezas.clear()

func monta(quien: Node3D) -> void:
	atleta = quien
	_fdet_c.clear(); _hay_det.clear()
	man = _json(lugar + "distrito.json")
	var juntos := {}
	_mapa = Vector3(man.mapa[0], man.mapa[1], man.mapa[2])
	ensanche = man.has("cota_mapa")
	caracter = String(man.get("caracter", ""))
	_cota = Vector2(man.cota_mapa[0], man.cota_mapa[1]) if man.has("cota_mapa") else Vector2(-12.0, 24.0)
	por_bloque = int(man.get("por_bloque", 0))
	if por_bloque > 0:
		var lb := float(man.sector_m) * por_bloque
		var mg := float(man.get("margen_mapa", 24.0))
		_mapa_b = func(b: Vector2i): return Vector3(b.x * lb - mg, b.y * lb - mg, lb + mg * 2.0)
	for s in man.sectores:
		var k := Vector2i(int(s[0]), int(s[1]))
		sectores.append(k)
		_son[k] = true
		for q in man.get("sitios", []):
			if String(q.nombre).contains("Catedral") and _dist(k, Vector3(q.x, 0, q.z)) < 45.0:
				_monu[k] = true
		# lo lejano va unido en una malla por material (tools/barcelona/junta_bases.gd): muchas menos órdenes de dibujo
		var f := lugar + "j_base.scn"
		var bq := BcnBloques.de(k, por_bloque) if por_bloque > 0 else Vector2i.ZERO
		if por_bloque > 0:
			f = lugar + "j_%d_%d.scn" % [bq.x, bq.y]
		if juntos.has(f):
			continue
		if ResourceLoader.exists(f):
			juntos[f] = true
		else:
			f = _ruta("s_%d_%d_base" % [k.x, k.y])
		if ResourceLoader.exists(f):
			var n: Node3D = (load(f) as PackedScene).instantiate()
			add_child(n)
			_suelo_y_casas.append(n)
			_viste(n)
			if por_bloque > 0:
				_bases[bq] = n
			if not Settings.is_mobile():      # calcular qué tapa a qué cuesta más en el móvil que dibujarlo
				_oculta(n)
	if por_bloque > 0:
		bloques = BcnBloques.new()
		add_child(bloques)
		bloques.monta(self)
		bloques.listo.connect(_llega)
		for b: Vector2i in bloques.listos:
			if not Settings.is_mobile():
				_llega(b)
	var fo: Node3D = (load(_ruta("s_f_f_base")) as PackedScene).instantiate()
	_baja_contorno(fo)
	add_child(fo)
	_suelo_y_casas.append(fo)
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
	if caracter == "costa":
		_contorno()
	for e: String in man.get("estimado", {}):       # los modelos del mobiliario, ya: cargarlos al verlos por primera vez era un tirón
		if e.begins_with("mobiliario: "):
			var nom := e.trim_prefix("mobiliario: ")
			if nom in ["halo", "vapor"] or ResourceLoader.exists(DIR + "pieza_%s.glb" % nom):
				pieza(nom)
				if CERCA.has(nom):
					pieza(nom + "_l")
	_limites()
	_planta_copas()

## El suelo que rodea el mapa iba a -9 m fijos: donde la calle del borde es más baja quedaba por encima, como una losa. Se hunde hasta debajo de ella.
func _baja_contorno(fo: Node3D) -> void:
	var fondo := _cota.x - 1.0
	if fondo > -9.5:
		return
	for mi: MeshInstance3D in fo.find_children("*", "MeshInstance3D", true, false):
		var hay := false
		var nueva := ArrayMesh.new()
		for i in mi.mesh.get_surface_count():
			var ar := mi.mesh.surface_get_arrays(i)
			var mt := mi.mesh.surface_get_material(i)
			if mt and mt.resource_name == "monte":
				var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
				for k in v.size():
					if absf(v[k].y + 9.0) < 0.05:
						v[k].y = fondo
						hay = true
				ar[Mesh.ARRAY_VERTEX] = v
			nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
			nueva.surface_set_material(i, mt)
		if hay:
			mi.mesh = nueva

## --- ciudad grande por bloques (ver bcn_bloques.gd). En los barrios pequeños por_bloque es 0 y todo sigue igual
var por_bloque := 0
var bloques: BcnBloques
var _bases := {}                         # bloque -> nodo con sus edificios (siempre a la vista)
static var _mats_b := {}                 # bloque -> {material -> copia con los mapas de luz de ese bloque}

func zona() -> String:
	return lugar.trim_prefix(DIR).trim_suffix("/")

func esta(k: Vector2i) -> bool:
	return bloques == null or bloques.esta(k)

## El mismo material con los mapas (luz, focos, alturas y sol) de su bloque: cada uno cubre 256 m a buena resolución
static func material_de(n: String, b: Vector2i) -> Material:
	var m := material(n)
	if not (m is ShaderMaterial) or (m as ShaderMaterial).get_shader_parameter("m_alto") == null:
		return m
	var t: Dictionary = _mats_b.get_or_add(b, {})
	if not t.has(n):
		var pre := lugar + "b_%d_%d_" % [b.x, b.y]
		if not ResourceLoader.exists(pre + "alto.png"):
			return m
		var c := m.duplicate() as ShaderMaterial
		c.set_shader_parameter("mapa", _mapa_b.call(b))
		for q: String in ["luz", "focos", "alto"]:
			c.set_shader_parameter("m_" + q, load(pre + q + ".png"))
		if sol_fijo and ResourceLoader.exists(pre + "sol.png"):
			c.set_shader_parameter("m_sol", load(pre + "sol.png"))
		t[n] = c
		if n == "arena" or n == "sal":
			_arenas.append(c)
	return t[n]

static var _arenas: Array[ShaderMaterial] = []
static func arenas() -> Array[ShaderMaterial]:
	return _arenas

static var _mapa_b := Callable()

func _llega(b: Vector2i) -> void:
	if _bases.has(b) and is_instance_valid(_bases[b]):
		_viste(_bases[b], b)

## Su paquete ya no está: lo que quedaba guardado de él, fuera
func olvida(b: Vector2i) -> void:
	if _bases.has(b) and is_instance_valid(_bases[b]):
		_viste(_bases[b])
	_mats_b.erase(b)
	for k: Vector2i in _fdet_c.keys():
		if BcnBloques.de(k, por_bloque) == b:
			_guardados.erase(_fdet_c[k])
			_fdet_c.erase(k)
			_hay_det.erase(k)
			_datos.erase(k)

## Los sectores que pueden importar alrededor de p: los cercanos y los que ya están puestos (con cientos de sectores no se miran todos)
func _alrededor(p: Vector3) -> Array:
	if por_bloque == 0:
		return sectores
	var l := float(man.sector_m)
	var c := Vector2i(floori(p.x / l), floori(p.z / l))
	var v := {}
	for x in range(c.x - 3, c.x + 4):
		for z in range(c.y - 3, c.y + 4):
			if _son.has(Vector2i(x, z)):
				v[Vector2i(x, z)] = true
	for q: Dictionary in [cuerpos, _montando, detalle]:
		for k: Vector2i in q:
			v[k] = true
	return v.keys()
var _son := {}

## Se empieza en la plaza, delante de la portada de la Catedral
func salida() -> Array:
	var s: Array = man.salida
	return [Vector3(s[0], s[2] + 0.2, s[1]), Vector3(s[3], 0, s[4]).normalized()]

func _viste(raiz: Node, b = null) -> void:
	for mi: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, material_de(m.resource_name if m else "piedra", b) if b != null else material(m.resource_name if m else "piedra"))
		var movil := Settings.is_mobile()
		var n := String(mi.name)
		if sol_fijo:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # su sombra ya está en el mapa
		if "fino" in n:
			mi.visibility_range_end = 26.0 if movil else 38.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif "detalle" in n:
			mi.visibility_range_end = 72.0 if movil else 140.0
		if "parkour" in n:
			mi.visible = con_parkour

## Por plantas: desde la calle no se dibujan las alcantarillas, y desde las alcantarillas no se dibuja la ciudad. Cerca de un hueco (pozo, ascensor)
## se ve todo. hondo = metros sobre la calle (negativo, bajo tierra); lo dice BcnSonido, que ya lo calcula
var planta := 0                          # 0 todo, 1 calle, -1 subsuelo
var _huecos := PackedVector2Array()
var bajo_tierra := false
## Mar, repisas y rocas al pie de un acantilado: por debajo de la calle, pero al aire libre (canal verde de mapa_mar.png)
func a_cielo(q: Vector3) -> bool:
	if not _mar or q.y < float(man.mar) - 5.0:
		return false
	var r: Array = man.mar_red
	var i := Vector2i(int((q.x - float(r[0])) / float(r[2])), int((q.z - float(r[1])) / float(r[2])))
	return i.x < 0 or i.y < 0 or i.x >= _mar.get_width() or i.y >= _mar.get_height() or _mar.get_pixel(i.x, i.y).g > 0.5

## Altura de la calle en un punto según el mapa de alturas; -INF si no hay mapa. Para plazas y parques sin camino cerca
var _alturas: Image
func calle_en(q: Vector3) -> float:
	if not man.has("cota_mapa") or not man.has("mapa"):
		return -INF
	if not _alturas:
		_alturas = (load(lugar + "mapa_alto.png") as Texture2D).get_image()
		if _alturas.is_compressed():
			_alturas.decompress()
	var r: Array = man.mapa
	var n := _alturas.get_width()
	var i := Vector2i(int((q.x - float(r[0])) / float(r[2]) * n), int((q.z - float(r[1])) / float(r[2]) * n))
	if i.x < 0 or i.y < 0 or i.x >= n or i.y >= _alturas.get_height():
		return -INF
	return _alturas.get_pixelv(i).r * float(man.cota_mapa[1]) + float(man.cota_mapa[0])

func plantas(q: Vector3, hondo: float) -> void:
	bajo_tierra = hondo < -2.6
	if _huecos.is_empty():
		for z: Array in man.get("pozos", []):
			_huecos.append(Vector2(z[0], z[2]))
		for z: Array in man.get("ascensores", []):
			_huecos.append(Vector2(z[0], z[2]))
			_huecos.append(Vector2(z[3], z[5]))
		for z: Dictionary in man.get("toboganes", []):
			if z.has("entrada"):
				_huecos.append(Vector2(z.entrada[0], z.entrada[2]))
	var c := INF
	for h in _huecos:
		c = minf(c, h.distance_squared_to(Vector2(q.x, q.z)))
	c = sqrt(c)
	var va := planta
	if hondo > -0.6 and c > (24.0 if planta == 1 else 28.0):
		va = 1
	elif hondo < -4.0 and c > (18.0 if planta == -1 else 22.0):
		va = -1
	else:
		va = 0
	if va == planta:
		return
	planta = va
	for b: Node3D in _suelo_y_casas:
		if is_instance_valid(b):
			b.visible = planta >= 0
	for k: Vector2i in detalle:
		if detalle[k]:
			_planta_de(detalle[k])

var _suelo_y_casas: Array[Node3D] = []
func _planta_de(n: Node3D) -> void:
	for h: Node in n.find_children("*", "GeometryInstance3D", true, false):
		var nm := String(h.name)
		if "parkour" in nm and not con_parkour:
			continue
		(h as GeometryInstance3D).visible = planta == 0 or ("subsol" in nm) == (planta < 0)

## Los volúmenes reales tapan lo que hay detrás (occlusion culling)
func _oculta(raiz: Node) -> void:
	for mi: MeshInstance3D in raiz.find_children("*base*", "MeshInstance3D", true, false):
		var v := PackedVector3Array()
		var ix := PackedInt32Array()
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			var m := mi.mesh.surface_get_material(i)
			if m and m.resource_name in ["losa", "suelo", "asfalto", "cesped", "arena", "panot", "gaudi", "vorera", "pavi"]:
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
	if FileAccess.file_exists(lugar + n + ".scn.br"):
		return lugar + n + ".scn.br"
	return lugar + n + (".scn" if ResourceLoader.exists(lugar + n + ".scn") else ".glb")

## Los modelos van comprimidos enteros (brotli): ocupan la mitad que con la compresión de Godot, que va en trocitos de 4 KB. Se abren en dos
## pasos, para poder repartirlos en dos imágenes: descomprimir a un fichero de paso y cargarlo
static func _temporal(f: String) -> String:
	return ("/tmp/" if OS.has_feature("web") else "user://") + "br_%d_%s.scn" % [OS.get_process_id(), f.md5_text().left(10)]

static func _descomprime(f: String) -> void:
	var w := FileAccess.open(_temporal(f), FileAccess.WRITE)
	w.store_buffer(FileAccess.get_file_as_bytes(f).decompress_dynamic(-1, FileAccess.COMPRESSION_BROTLI))
	w.close()

static func _carga(f: String) -> PackedScene:
	if not f.ends_with(".br"):
		return load(f)
	var t := _temporal(f)
	if not FileAccess.file_exists(t):
		_descomprime(f)
	var ps := ResourceLoader.load(t, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	DirAccess.remove_absolute(t)
	return ps

static func _existe(f: String) -> bool:
	return FileAccess.file_exists(f) if f.ends_with(".br") else ResourceLoader.exists(f)

## Cielo fotografiado y su fuerza, para el fondo y para los reflejos (coches, mar y placas). El móvil lleva solo el JPG ligero
static func cielo() -> Array:
	if caracter == "costa" and not noche and ResourceLoader.exists(DIR + "mat/cielo_costa.jpg"):
		return [load(DIR + "mat/cielo_costa.jpg"), 1.45]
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
	_hay_det[k] = _existe(f)
	return f

## Reparte sectores alrededor de p. ya: todo de golpe (al entrar o al reaparecer lejos)
## Los árboles vistos de lejos: un bulto de pocas caras por sector, que se esconde cuando está puesto el detalle de ese sector. Sin esto la calle y el
## paseo se quedaban pelados a partir de 80 m.
var _copas := {}

func _planta_copas() -> void:
	var por := {}
	for t: Array in man.get("copas", []):
		var q := [Vector2i(floori(t[0] / float(man.sector_m)), floori(t[2] / float(man.sector_m))), int(t[4])]
		if not por.has(q):
			por[q] = []
		por[q].append(t)
	var formas := [_copa(true), _copa(false)]
	for q: Array in por:
		var l: Array = por[q]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = formas[0 if q[1] == 0 else 1]
		mm.instance_count = l.size()
		var c := _centro(q[0])
		for i in l.size():
			var e: float = float(l[i][3]) * (0.45 if q[1] == 2 else 1.0)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(i) * 1.7).scaled(Vector3.ONE * e), Vector3(l[i][0], l[i][1], l[i][2]) - c))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 260.0 if _movil else 520.0
		add_child(mi)
		if not _copas.has(q[0]):
			_copas[q[0]] = []
		_copas[q[0]].append(mi)

func _copa(palmera: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tronco := Color(0.20, 0.16, 0.12)
	var h := 7.2 if palmera else 4.2
	for k in 3:
		var a := Vector3(0.16, 0, 0).rotated(Vector3.UP, k * TAU / 3.0)
		var b := Vector3(0.16, 0, 0).rotated(Vector3.UP, (k + 1) * TAU / 3.0)
		for v: Vector3 in [a, b + Vector3.UP * h, b, a, a + Vector3.UP * h, b + Vector3.UP * h]:
			st.set_color(tronco)
			st.add_vertex(v)
	if palmera:
		for k in 11:
			var d := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4)
			var w := d.cross(Vector3.UP) * 0.42
			var u := 0.9 - 0.16 * (k % 5)
			var o := Vector3.UP * h
			var m := o + d * 1.5 + Vector3.UP * u
			st.set_color(Color(0.13, 0.20, 0.08) * (0.8 + 0.08 * (k % 4)))
			for v: Vector3 in [o, m + w, m - w, m - w, m + w, o + d * 2.7 + Vector3.UP * (u - 1.35)]:
				st.add_vertex(v)
	else:      # copa redondeada e irregular: tres anillos de cinco puntos, treinta caras, más clara arriba
		var an := [[-0.5, 0.0], [0.35, 1.55], [1.55, 2.05], [2.75, 1.35], [3.45, 0.0]]
		var q := func(f: int, k: int) -> Vector3:
			var r: float = an[f][1] * (0.84 + 0.32 * fposmod(sin((k % 5) * 12.9 + f * 4.7) * 43.7, 1.0))
			return Vector3(r, 0, 0).rotated(Vector3.UP, (k + 0.5 * (f % 2)) * TAU / 5.0) + Vector3.UP * (h + float(an[f][0]))
		for f in 4:
			for k in 5:
				var cu := [q.call(f, k), q.call(f, k + 1), q.call(f + 1, k), q.call(f + 1, k + 1)]
				st.set_color(Color(0.075, 0.125, 0.045).lerp(Color(0.16, 0.24, 0.085), f / 3.0) * (0.88 + 0.06 * ((k * 3 + f) % 4)))
				if f < 3:
					for v: Vector3 in [cu[0], cu[1], cu[3], cu[0], cu[3], cu[2]] if f > 0 else [cu[0], cu[3], cu[2]]: st.add_vertex(v)
				else:
					for v: Vector3 in [cu[0], cu[1], cu[2]]: st.add_vertex(v)
	st.generate_normals()
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.roughness = 1.0
	st.set_material(mt)
	return st.commit()

func reparte(p: Vector3, ya := false) -> void:
	if ya:
		_espera = Engine.get_physics_frames() + 20     # reaparición lejos: el atleta tarda en llegar y no hay que soltar lo recién pedido
	# se carga hacia donde se corre: el detalle se mide también desde donde estará el atleta dentro de un segundo, y lo que queda atrás espera más
	var va := Vector3.ZERO
	if not ya and atleta is CharacterBody3D:
		va = ((atleta as CharacterBody3D).velocity * Vector3(1, 0, 1)).limit_length(ADELANTO)
	if bloques:
		bloques.mira(p + va * 2.0)
	for k: Vector2i in _alrededor(p):
		if not esta(k):
			continue
		var d := _dist(k, p)
		if d < CHOQUE and not cuerpos.has(k):
			if ya or d < 12.0:
				_choca(k)                         # lo que está al lado no puede esperar
			elif not _montando.has(k):
				_empieza(k)
		elif d > CHOQUE_FUERA and _montando.has(k):
			_montando[k].n.queue_free()
			_montando.erase(k)
		elif d > CHOQUE_FUERA and cuerpos.has(k):
			cuerpos[k].queue_free()
			cuerpos.erase(k)
			if not detalle.has(k):
				_datos.erase(k)
		var f := _fdet(k)
		if va.length_squared() > 9.0:
			d = minf(d, _dist(k, p + va)) if (_centro(k) - p).dot(va) > 0.0 else d + (8.0 if d > 20.0 else 0.0)
		var lejos_ := 1.9 if _movil and _monu.has(k) else 1.0      # los monumentos conservan su detalle desde más lejos también en el móvil
		if d < (DENTRO_MOVIL if _movil else DENTRO) * lejos_ and not detalle.has(k):
			if ya:
				_pon(k, _carga(f) if _hay_det[k] else null)
			elif not _pide.has(k) and _hay_det[k]:
				_pide[k] = _encarga(f)
		elif d > (FUERA_MOVIL if _movil else FUERA) * lejos_ and detalle.has(k):
			if detalle[k]:
				detalle[k].queue_free()
				quitado.emit(k)
			detalle.erase(k)
	for k: Vector2i in _copas:
		for mi: Node3D in _copas[k]:
			mi.visible = not detalle.has(k)
	for k in _pide.keys():
		var q: Dictionary = _pide[k]
		if q.tarea >= 0:                          # con hilos: se abre fuera del juego
			if not WorkerThreadPool.is_task_completed(q.tarea):
				continue
			WorkerThreadPool.wait_for_task_completion(q.tarea)
		elif q.f.ends_with(".br") and not q.abierto:      # sin hilos (la web): hoy se descomprime y en la siguiente vuelta se carga
			q.abierto = true
			_descomprime(q.f)
			break
		_pide.erase(k)
		if q.tarea < 0 and q.ps == null:
			q.ps = _carga(q.f)
		if q.ps:
			_pon(k, q.ps, false)
			break                             # uno por paso: no se acumula trabajo en un fotograma

func _encarga(f: String) -> Dictionary:
	var q := {"f": f, "ps": _guardados.get(f), "tarea": -1, "abierto": false}
	if q.ps == null and not OS.has_feature("web"):
		q.tarea = WorkerThreadPool.add_task(func(): q.ps = _carga(f))
	elif q.ps:
		q.abierto = true
		q.f = ""
	return q

## Piezas pesadas (un coche son 36.000 triángulos): de lejos se dibuja la versión ligera y solo las que están cerca van completas.
## clase -> [metros en el móvil, metros en el ordenador, cuántas completas a la vez]
const CERCA := {"a4b": [15.0, 32.0, 10], "taxi": [15.0, 32.0, 6], "farol_pared": [12.0, 24.0, 28]}
var _pesadas := {}                     # [sector, clase] -> {mm, base, l}
var _finas := {}                       # clase -> MultiMesh con las completas
var _puestas := {}                     # clase -> {"id del MultiMesh:i" -> [hueco, mm, i, base]}

func _acerca(p: Vector3) -> void:
	for nom: String in CERCA:
		var r: float = CERCA[nom][0 if _movil else 1]
		var tope: int = CERCA[nom][2]
		var ahora: Dictionary = _puestas.get(nom, {})
		var van := {}
		for q: Array in _pesadas.keys():
			if q[1] != nom:
				continue
			var z: Dictionary = _pesadas[q]
			if not detalle.has(q[0]) or detalle[q[0]] == null:
				_pesadas.erase(q)
				continue
			if _dist(q[0], p) > r + 3.0:
				continue
			var l: PackedFloat32Array = z.l
			var id := str(z.mm.get_instance_id()) + ":"
			for i in l.size() / 8:
				var d := Vector2(l[i * 8] - p.x, l[i * 8 + 2] - p.z).length_squared()
				if d > (r + 3.0) * (r + 3.0):
					continue
				var ce := id + str(i)
				var li := r + (3.0 if ahora.has(ce) else 0.0)
				if d < li * li and van.size() < tope:
					van[ce] = [0, z.mm, i, z.base, l]
		if van.size() == ahora.size() and van.has_all(ahora.keys()):
			continue
		if not _finas.has(nom):
			var mi := MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = pieza(nom)
			mm.instance_count = tope
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if nom in SOMBRA and not sol_fijo else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_finas[nom] = mm
		var fino: MultiMesh = _finas[nom]
		for ce: String in ahora:                 # las que se alejan vuelven a su versión ligera
			if not van.has(ce) and is_instance_valid(ahora[ce][1]):
				ahora[ce][1].set_instance_transform(ahora[ce][2], _donde(ahora[ce]))
		var h := 0
		for ce: String in van:
			var v: Array = van[ce]
			v[0] = h
			var x := _donde(v)
			if not ahora.has(ce):
				v[1].set_instance_transform(v[2], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), x.origin))
			fino.set_instance_transform(h, Transform3D(x.basis, x.origin + (v[3] as Vector3)))
			var j: int = v[2] * 8
			fino.set_instance_color(h, Color(v[4][j + 5], v[4][j + 6], v[4][j + 7]))
			h += 1
		fino.visible_instance_count = h
		_puestas[nom] = van

static func _donde(v: Array) -> Transform3D:
	var l: PackedFloat32Array = v[4]
	var j: int = v[2] * 8
	return Transform3D(Basis(Vector3.UP, l[j + 3]).scaled(Vector3.ONE * l[j + 4]), Vector3(l[j], l[j + 1], l[j + 2]) - (v[3] as Vector3))

## Mueve una pieza del mobiliario, esté dibujada en su versión ligera o en la completa (x: respecto a la base de su sector)
func mueve(nom: String, mm: MultiMesh, i: int, x: Transform3D) -> void:
	var v = _puestas.get(nom, {}).get("%d:%d" % [mm.get_instance_id(), i]) if CERCA.has(nom) else null
	if v == null:
		mm.set_instance_transform(i, x)
	else:
		(_finas[nom] as MultiMesh).set_instance_transform(v[0], Transform3D(x.basis, x.origin + (v[3] as Vector3)))

## Sectores ya leídos que se guardan aunque se quiten de la vista: volver a ellos (o llegar por primera vez a los que adelantó la
## pantalla de carga) no lee nada del disco. Se olvida el que hace más que no se usa; en el móvil, menos memoria.
var _guardados := {}                     # ruta -> escena
var _mem := {}                           # ruta -> memoria de la gráfica que ocupó al leerla
var _tope := 22
func guarda_tope() -> int:
	return _tope
func _guarda(f: String, ps: PackedScene) -> void:
	_guardados.erase(f)
	_guardados[f] = ps
	while _guardados.size() > guarda_tope():
		_guardados.erase(_guardados.keys()[0])

## Lee un sector antes de que haga falta. false: ya no cabe más en la memoria reservada
func adelanta(k: Vector2i) -> bool:
	var f := _fdet(k)
	if not _hay_det[k] or _guardados.has(f):
		return true
	var usado := 0.0
	for v in _mem.values():
		usado += v
	if usado > (150.0 if _movil else 400.0) * 1048576.0:
		return false
	var a := Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)
	_tope = maxi(_tope, _guardados.size() + 1)      # lo que quepa al cargar se queda para toda la partida
	_guarda(f, _carga(f))
	_lee(k)
	_mem[f] = maxf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) - a, 0.0)
	return true

## Con la pantalla de carga puesta no importan los tirones: `us` microsegundos seguidos de montaje
func apura(us: int) -> void:
	var fin := Time.get_ticks_usec() + us
	while Time.get_ticks_usec() < fin and not _montando.is_empty():
		_sigue(_montando.keys()[0], fin)
	if not _tareas.is_empty():
		_trabaja(fin)

## Pone el detalle de un sector. ya: de una vez; si no, en tareas de un paso cada una (malla, y luego el mobiliario clase a clase)
func _pon(k: Vector2i, ps: PackedScene, ya := true) -> void:
	if detalle.has(k):
		return
	var t := Time.get_ticks_usec()
	var n: Node3D = ps.instantiate() if ps else null
	detalle[k] = n
	if ps:
		_guarda(_fdet(k), ps)
	if n:
		_viste(n, BcnBloques.de(k, por_bloque) if por_bloque > 0 else null)
		if _movil and _monu.has(k):
			for mi: MeshInstance3D in n.find_children("*detalle*", "MeshInstance3D", true, false):
				mi.visibility_range_end = 190.0
		if planta != 0:
			_planta_de(n)
		add_child(n)
		if ya:
			_amuebla(n, k)
		else:
			_tareas.append([n, func(): _lee(k)])
			_tareas.append([n, _amuebla.bind(n, k, false)])
	tiempos.detalle_ms.append((Time.get_ticks_usec() - t) / 1000.0)

var _tareas: Array = []                    # [nodo del sector, qué hacer]: si el sector ya no está, no se hace

func _trabaja(hasta: int) -> void:
	while not _tareas.is_empty():
		var t: Array = _tareas.pop_front()
		if is_instance_valid(t[0]) and not t[0].is_queued_for_deletion():
			t[1].call()
		if Time.get_ticks_usec() > hasta:
			return

## Datos del sector ya preparados (s_x_z.bin, los escribe tools/barcelona/cocina.gd): listas de números que Godot lee de golpe.
## Si no está el .bin se preparan aquí a partir del JSON (mucho más lento).
func _lee(k: Vector2i) -> Dictionary:
	if not _datos.has(k):
		var f := lugar + "s_%d_%d" % [k.x, k.y]
		if FileAccess.file_exists(f + ".bin"):
			_datos[k] = bytes_to_var(FileAccess.get_file_as_bytes(f + ".bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP))
		else:
			_datos[k] = cuece(_json(f + ".json"), _centro(k))
	return _datos[k]

func _centro(k: Vector2i) -> Vector3:
	return Vector3((k.x + 0.5) * float(man.sector_m), 0, (k.y + 0.5) * float(man.sector_m))

## JSON del generador -> listas planas. cajas: 7 números cada una; piezas: 8 por objeto y, aparte, el bloque listo para el MultiMesh
## Los faldones de teja vienen como prismas triangulares pegados. Entre uno y otro queda un canto que no se ve, y el atleta, subiendo, se
## quedaba clavado en él. Un faldón: tres puntos de base a la misma altura y los tres de arriba en su vertical, inclinados.
static func _es_faldon(v: PackedVector3Array) -> bool:
	if v.size() != 6 or absf(v[0].y - v[1].y) > 0.01 or absf(v[0].y - v[2].y) > 0.01:
		return false
	for i in 3:
		if Vector2(v[i].x - v[i + 3].x, v[i].z - v[i + 3].z).length() > 0.01 or v[i + 3].y < v[i].y + 0.2:
			return false
	return maxf(v[3].y, maxf(v[4].y, v[5].y)) - minf(v[3].y, minf(v[4].y, v[5].y)) > 0.05

const BARRA := 0.10
static func cuece(d: Dictionary, c: Vector3) -> Dictionary:
	var cj := PackedFloat32Array()
	var pk := PackedByteArray()
	for q: Array in d.cajas:
		pk.append(1 if q[0] == "parkour" else 0)
		var m := [q[1], q[2], q[3], q[4], q[5], q[6], q[7]]      # x, y, z, largo, alto, fondo, giro
		if q[0] == "parkour" and float(m[4]) < BARRA and float(m[5]) < BARRA and float(m[3]) > 0.8:
			m[1] = float(m[1]) - (BARRA - float(m[4])) * 0.5      # barra o cable: se ve igual de fino, pero se deja agarrar como un tubo de 10 cm
			m[4] = BARRA                                          # (la parte de arriba, donde van las manos, no se mueve)
			m[5] = BARRA
		cj.append_array(PackedFloat32Array(m))
	var cv := []
	var techo := PackedVector3Array()
	for q: Array in d.convexos:
		var v := PackedVector3Array()
		for i in range(1, q.size(), 3):
			v.append(Vector3(q[i], q[i + 1], q[i + 2]))
		if _es_faldon(v):                    # tejado: la cara de arriba va a la malla continua; el macizo, hundido, solo rellena
			techo.append_array(PackedVector3Array([v[3], v[4], v[5]]))
			for i in range(3, 6):
				v[i].y -= 0.08
		cv.append(v)
	var su := PackedVector3Array()
	for i in range(0, d.suelo.size(), 3):
		su.append(Vector3(d.suelo[i], d.suelo[i + 1], d.suelo[i + 2]))
	su.append_array(techo)
	var pz := {}
	for nom: String in d.piezas:
		var l := PackedFloat32Array()
		var b := PackedFloat32Array()
		for e: Array in d.piezas[nom]:
			for i in 8:
				l.append(e[i])
			var co := cos(float(e[3])) * float(e[4])
			var se := sin(float(e[3])) * float(e[4])
			b.append_array(PackedFloat32Array([co, 0, se, e[0] - c.x, 0, e[4], 0, e[1] - c.y, -se, 0, co, e[2] - c.z, e[5], e[6], e[7], 1.0]))
		pz[nom] = [l, b]
	return {"cajas": cj, "park": pk, "convexos": cv, "suelo": su, "piezas": pz, "rompibles": d.rompibles, "escaparates": d.get("escaparates", []), "toldos": d.get("toldos", [])}

## Mobiliario repetido (una orden de dibujo por clase y sector) y cristales que se rompen
func _amuebla(n: Node3D, k: Vector2i, ya := true) -> void:
	var d := _lee(k)
	var pz := {}
	var otra: Array = []
	for nom: String in d.piezas:
		if ya:
			_clase(n, k, nom, pz)
		else:
			otra.append([n, _clase.bind(n, k, nom, pz)])
	if ya:
		_remata(n, k, pz)
	else:
		otra.append([n, _remata.bind(n, k, pz)])
		_tareas = otra + _tareas

func _clase(n: Node3D, k: Vector2i, nom: String, pz: Dictionary) -> void:
	var d := _lee(k)
	var c := _centro(k)
	var l: PackedFloat32Array = d.piezas[nom][0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = pieza(nom + "_l" if CERCA.has(nom) else nom)
	mm.instance_count = l.size() / 8
	mm.set_instance_transform(0, Transform3D())      # crea la copia en memoria antes de llenarlo: así moverlos luego no obliga a leer de la gráfica
	mm.buffer = d.piezas[nom][1]
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = c
	mi.visibility_range_end = (float(VISTA.get(nom, 70.0)) + 32.0) * (0.65 if _movil else 1.0)
	if sol_fijo or not nom in SOMBRA:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	pz[nom] = {"mm": mm, "base": c, "l": l}
	if CERCA.has(nom):
		_pesadas[[k, nom]] = pz[nom]

func _remata(n: Node3D, k: Vector2i, pz: Dictionary) -> void:
	var d := _lee(k)
	pz["_toldos"] = d.toldos
	pz["_escaparates"] = d.escaparates
	puesto.emit(k, pz)
	if not d.rompibles.is_empty() and atleta is PlayerController:
		var r := Rompibles.new()
		n.add_child(r)
		r.monta(atleta, d.rompibles.map(func(e): return [Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[5]), e[6], e[7]]))
		r.roto.connect(func(c2, p2): roto.emit(c2, p2))
		for mi: Node in r.get_children():      # luna de escaparate de calle: casi incolora, que se vea lo de dentro
			if mi is MeshInstance3D:
				var mt: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
				if mt is StandardMaterial3D and is_equal_approx(mt.albedo_color.a, 0.30):
					mt.albedo_color = Color(0.70, 0.78, 0.80, 0.10)
					mt.metallic_specular = 0.45

## El choque de un sector se monta a ratitos, sin pasar de PLAZO por paso, para que no haya tirones al avanzar.
const PLAZO := 1200                        # microsegundos por paso de física
var _montando := {}                        # sector -> {n: nodo que junta sus cuerpos, f: fase, i: por dónde va}
static var _cajas := {}                    # medida -> forma (muchas cajas son iguales)

func _empieza(k: Vector2i) -> void:
	var n := Node3D.new()
	n.name = "Choque_%d_%d" % [k.x, k.y]
	add_child(n)
	_montando[k] = {"n": n, "f": 0, "i": 0}

const BOCA_CALLE := Vector3(3.2, 1.06, 4.7)

func _caja(b: StaticBody3D, en: Transform3D, t: Vector3) -> void:
	var s: BoxShape3D = _cajas.get(t)
	if s == null:
		s = BoxShape3D.new()
		s.size = t
		_cajas[t] = s
	var q := b.create_shape_owner(b)
	b.shape_owner_set_transform(q, en)
	b.shape_owner_add_shape(q, s)

## Sigue montando el sector k hasta `hasta` (microsegundos de reloj; 0 = de un tirón). Devuelve true al acabar.
## Cada tanda es un cuerpo aparte: así tampoco se paga de golpe el alta de todas las formas en la física
func _sigue(k: Vector2i, hasta := 0) -> bool:
	var m: Dictionary = _montando[k]
	if hasta > 0 and not _datos.has(k):
		_lee(k)
		return false
	var d := _lee(k)
	while true:
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var i: int = m.i
		if m.f == 0:
			var cj: PackedFloat32Array = d.cajas
			var pk: PackedByteArray = d.park
			while i < pk.size() and (hasta == 0 or i & 7 != 0 or i == m.i or Time.get_ticks_usec() < hasta):
				if con_parkour or pk[i] == 0:
					var j := i * 7
					var t := Vector3(cj[j + 3], cj[j + 4], cj[j + 5])
					var en := Transform3D(Basis(Vector3.UP, cj[j + 6]), Vector3(cj[j], cj[j + 1], cj[j + 2]))
					if t.is_equal_approx(BOCA_CALLE):      # la entrada de metro es una baranda en U, no un bloque: hueca por dentro y abierta por delante
						_caja(b, en * Transform3D(Basis.IDENTITY, Vector3(-1.5, 0, 0)), Vector3(0.14, t.y, t.z))
						_caja(b, en * Transform3D(Basis.IDENTITY, Vector3(1.5, 0, 0)), Vector3(0.14, t.y, t.z))
						_caja(b, en * Transform3D(Basis.IDENTITY, Vector3(0, -0.03, -2.3)), Vector3(3.1, t.y - 0.06, 0.10))
					else:
						_caja(b, en, t)
				i += 1
			m.i = i
			if i >= pk.size():
				m.f = 1
				m.i = 0
		elif m.f == 1:
			var o := b.create_shape_owner(b)
			while i < d.convexos.size() and (hasta == 0 or i == m.i or Time.get_ticks_usec() < hasta):
				var s := ConvexPolygonShape3D.new()
				s.points = d.convexos[i]
				b.shape_owner_add_shape(o, s)
				i += 1
			m.i = i
			if i >= d.convexos.size():
				m.f = 2
				m.i = 0
		else:                                  # el suelo, en trozos de 600 triángulos
			var de: int = i * 1800
			if de < d.suelo.size():
				var s := ConcavePolygonShape3D.new()
				s.backface_collision = true
				s.set_faces(d.suelo.slice(de, mini(de + 1800, d.suelo.size())))
				b.shape_owner_add_shape(b.create_shape_owner(b), s)
			m.i = i + 1
			if de + 1800 >= d.suelo.size():
				m.f = 3
		m.n.add_child(b)
		if m.f == 3:
			break
		if hasta > 0:
			return false
	cuerpos[k] = m.n
	_montando.erase(k)
	return true

func _choca(k: Vector2i) -> void:
	var t := Time.get_ticks_usec()
	if not _montando.has(k):
		_empieza(k)
	_sigue(k)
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

## Red de seguridad: si por lo que sea el atleta se sale del mundo (atraviesa la pared de una galería, cae por una rendija…), vuelve al último
## sitio firme que pisó en vez de caer al vacío. Solo actúa cuando debajo no hay absolutamente nada y el choque de alrededor ya está puesto.
var _firme := Vector3.INF
var _firme_dir := Vector3.FORWARD
var _vacio := 0.0
var rescates := 0
signal rescatado(desde: Vector3, a: Vector3)

func _red(dt: float) -> void:
	var p := atleta as PlayerController
	if p == null or not _montando.is_empty():
		return
	var q := p.global_position
	if q.distance_to(_ult) > 6.0:            # lo han llevado a otro sitio: lo firme de antes ya no vale
		_firme = q
	_ult = q
	# encajado en el aire (ni cae ni pisa) más de dos segundos y medio: también se le saca
	if p.state == PlayerController.State.AIR and q.distance_to(_fijo) < 0.2:
		_encajado += dt
		if _encajado > 2.5:
			_devuelve(q)
			return
	else:
		_encajado = 0.0
		_fijo = q
	if p.state == PlayerController.State.GROUND and p.is_on_floor():
		_vacio = 0.0
		if Engine.get_physics_frames() % 10 == 0 and p.get_floor_normal().y > 0.8:
			_firme = q
			_firme_dir = ObstacleSensor.flat(p.facing).normalized()
		return
	if p.velocity.y > -3.0 or _firme == Vector3.INF or p.sensor.ground_below(q, 150.0) != -INF:
		_vacio = 0.0
		return
	_vacio += dt
	if _vacio < 0.2 or not cuerpos.has(Vector2i(floori(q.x / float(man.sector_m)), floori(q.z / float(man.sector_m)))) and _vacio < 1.0:
		return
	_devuelve(q)

var _ult := Vector3.INF
var _fijo := Vector3.INF
var _encajado := 0.0
func _devuelve(q: Vector3) -> void:
	var p := atleta as PlayerController
	_vacio = 0.0
	_encajado = 0.0
	if _firme == Vector3.INF:
		return
	rescates += 1
	rescatado.emit(q, _firme)
	reparte(_firme, true)
	var antes := [p.spawn_transform, p.spawn_facing]
	p.set_spawn(Transform3D(Basis(), _firme + Vector3.UP * 0.05), _firme_dir)
	p.respawn()
	p.set_spawn(antes[0], antes[1])

func _physics_process(dt: float) -> void:
	_red(dt)
	if not _montando.is_empty():
		var k: Vector2i = _montando.keys()[0]
		if atleta and is_instance_valid(atleta):      # primero el que está más cerca
			for q: Vector2i in _montando:
				if _dist(q, atleta.global_position) < _dist(k, atleta.global_position):
					k = q
		var t0 := Time.get_ticks_usec()
		_sigue(k, t0 + PLAZO)
		tiempos.choque_ms.append((Time.get_ticks_usec() - t0) / 1000.0)
	elif not _tareas.is_empty():              # el mobiliario, cuando no hay choque pendiente
		_trabaja(Time.get_ticks_usec() + PLAZO)
	if atleta and is_instance_valid(atleta) and Engine.get_physics_frames() % 6 == 0 and Engine.get_physics_frames() > _espera:
		reparte(atleta.global_position)
		_acerca(atleta.global_position)
	if _mar and atleta is PlayerController:          # mar solo donde hay mar: bajo tierra y en el muelle no se nada
		var q := atleta.global_position
		var r: Array = man.mar_red
		var i := Vector2i(int((q.x - float(r[0])) / float(r[2])), int((q.z - float(r[1])) / float(r[2])))
		var fuera := i.x < 0 or i.y < 0 or i.x >= _mar.get_width() or i.y >= _mar.get_height()      # más allá del mapa solo hay mar
		var agua := q.y > float(man.mar) - 5.0 and (fuera or _mar.get_pixel(i.x, i.y).r > 0.5)
		(atleta as PlayerController).water_volumes = _aguas if agua else _sin_agua

## Alrededor del mapa, hasta el horizonte: mar del norte-nordeste al sur-suroeste (así corre esta costa) y tierra por el otro lado. Sin esto, desde una azotea se ve el vacío.
func _contorno() -> void:
	var g := deg_to_rad(float(man.get("giro_grados", 0.0)))
	var x0 := float(man.mapa[0]); var z0 := float(man.mapa[1]); var l := float(man.mapa[2])
	var c := Vector2(x0 + l * 0.5, z0 + l * 0.5)
	var mar := man.has("mar") and man.get("mar") != null
	for t in 2:
		if t == 0 and not mar: continue      # mapa de interior: todo alrededor es tierra
		var y := float(man.mar) - 0.7 if mar else -14.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a0 := 12.0 if t == 0 else 205.0
		var a1 := 205.0 if t == 0 else 372.0
		if not mar: a0 = 0.0; a1 = 360.0
		var q := []
		for k in 25:
			var az := deg_to_rad(lerpf(a0, a1, k / 24.0))
			var d := Vector2(sin(az) * cos(g) - cos(az) * sin(g), -(sin(az) * sin(g) + cos(az) * cos(g)))
			var r := l * 0.5 / maxf(absf(d.x), absf(d.y))      # del borde cuadrado del mapa hacia fuera
			q.append([c + d * r, c + d * 6000.0])
		for k in 24:
			for v: Vector2 in [q[k][0], q[k][1], q[k + 1][1], q[k][0], q[k + 1][1], q[k + 1][0]]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(0.46, 0.43, 0.39))
				st.add_vertex(Vector3(v.x, y, v.y))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = material("aigua") if t == 0 else _sombreador("monte", {"mar": 0.0, "aire": Color(0.84, 0.80, 0.73), "luz": 1.0})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "contorno%d" % t
		add_child(mi)
