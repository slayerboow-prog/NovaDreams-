class_name HumanModel
extends Node3D
## Protagonista anime propio (tools/hero/: cuerpo, cabeza con cara pintada, pelo en mechones, tirantes
## con la P, cargo y zapatillas, montado sobre el esqueleto del maniquí UAL de Quaternius, CC0:
## assets/characters/hero.glb). Sus huesos siguen a las articulaciones del BodyRig, así que usa
## exactamente las mismas animaciones, IK y físicas que el cuerpo procedural.

## Atleta del juego (tools/atleta/): 1,76 m, camiseta holgada con física. Aprobado para publicar el 23-12-2026.
const NUEVO := "res://assets/characters/atleta.glb"
## El anterior: lo siguen llevando los peatones (sin física de tela) y se vuelve a él con FR_ATLETA=0.
const MODEL := "res://assets/characters/athlete_real.glb"
## Sebas, el compañero de ORIGINS: el modelo de Sebastián, publicado con su permiso (sin su voz). En la web va en un paquete aparte.
const SEBAS := "res://assets/characters/sebas/atleta.glb"
static var modelo := MODEL if OS.get_environment("FR_ATLETA") == "0" else (MiPersonaje.MODELO if MiPersonaje.puesto() else NUEVO)
## Atleta humano realista (MakeHuman, CC0: tools/athlete/v2_build.py con ATH_REAL=1): sombreado
## normal con sus texturas, sin cel shading ni contorno.
const REALISTIC := true
## Mapas de la piel (tools/athlete/aaa_textures.py): poros y microrelieve, y brillo de la piel
const SKIN_NORMAL := "res://assets/characters/athlete_skin_normal.jpg"
const SKIN_ROUGH := "res://assets/characters/athlete_skin_rough.jpg"
## Capa de render del atleta: además de la del mundo, la de sus luces propias (relleno y contraluz)
const CHAR_LAYER := 1 << 9
## articulación del BodyRig -> huesos del modelo que la siguen (el resto conserva su pose de reposo)
const MAP := {
	"pelvis": ["pelvis"], "spine": ["spine_01", "spine_02", "spine_03"], "neck": ["neck_01", "Head"],
	"shoulder_l": ["upperarm_l"], "elbow_l": ["lowerarm_l"], "shoulder_r": ["upperarm_r"], "elbow_r": ["lowerarm_r"],
	"hip_l": ["thigh_l"], "knee_l": ["calf_l"], "hip_r": ["thigh_r"], "knee_r": ["calf_r"],
}
## Columna: cada vértebra toma una parte del giro de la espalda (curva redonda, no un bloque).
const SPINE_FRAC := {"spine_01": 0.35, "spine_02": 0.7, "spine_03": 1.0}
## Hacia dónde va el segmento desde cada articulación (en su espacio local, reposo).
const DIR := {"pelvis": Vector3.UP, "spine": Vector3.UP, "neck": Vector3.UP}

var skeleton: Skeleton3D
const FINGER_SIGN := 1.0
var _joints: Dictionary
var wrist_aim := {}      # lado -> [dirección de los dedos en el mundo, peso] (mano apoyada)
const AIM_MAX := 0.9
var wrists := {}          # muñecas del BodyRig: giro de la mano respecto al antebrazo (apoyos)
## Agarres (colgado): lado -> [punto del mundo donde va la muñeca, polo del codo]. El brazo de la
## malla no mide lo mismo que el del BodyRig ni sale del mismo sitio: sin este ajuste final la mano
## quedaba a ~20 cm de la barra (flotando delante) y el brazo se veía estirado de más.
var barra_fija := false
var manos_fin := {}
var pies_fin := {}
var _sale := {}
var _sale_t := 0.0
const SALE := ["thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r"]
var hand_goals := {}
var mano_salida := {}
var brazos: AtletaBrazos            # los brazos no atraviesan las piernas en el aire
var foot_dirs := {}
var media_planta := {}                 # lado -> peso: el pie apoya solo metatarso y dedos (talón arriba)
var pie_vuela := {}                    # lado -> [hacia dónde va el pie por el aire (mundo), puntera arriba (rad), peso]: no se tuerce con la espinilla
var pie_rumbo := {}                    # lado -> [hacia dónde apunta la puntera en planta (mundo), peso]: el pie plantado no pivota
## Fluidez: ningún hueso de la malla gira más deprisa que esto entre dos fotogramas. Los cambios
## de golpe (agarrarse a un borde, empezar a subir, soltarse) se reparten en unos pocos fotogramas
## en vez de saltar; los movimientos normales (carrera, mortales, apoyos) van muy por debajo.
const MAX_BONE_SPEED := deg_to_rad(900.0)
const LIMIT_BONES := ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r",
	"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r",
	"thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]
var _limit_prev := {}
var _limit_ids := []
var limit_enabled := true
var tope_giro := 1.0        # parte de esa velocidad que se permite este fotograma (quiebros: los brazos van con el cuerpo, sin latigazo)
var tope_piernas := 0.0     # >0: tope propio de las piernas (el paso explosivo que sale del derrape)
var limit_t := 0.0          # segundos que queda activo el límite (lo abre el BodyRig en los cambios bruscos)         # lado -> hacia dónde apuntan los dedos del pie (mundo); solo este fotograma
var _links := []          # [articulación, hueso, base de corrección C]
var _pelvis_off := Vector3.ZERO
var _pelvis_bone := -1

var nuevo := false
var pro := false                   # y con la ropa, la cadena y los gestos nuevos (el archivo trae también sus sombreados)
var mio := false                   # el modelo de Sebastián: el privado de su dueño (MiPersonaje) o el de Sebas
var dir := MiPersonaje.DIR         # y la carpeta de la que salen sus texturas y sombreados
var pasa_canto: AtletaCanto
var canto := {}                      # el obstáculo que se está pasando (lo pone el BodyRig)
var tiras: AtletaTiras              # cinchas del pantalón
var camiseta: AtletaCamiseta
var cuerpo: CuerpoBase              # el cuerpo bajo la ropa y el vestidor (personaje de todos)
var tela: SkeletonModifier3D      # física de la ropa (sólo el atleta del jugador)

func build(joints: Dictionary, ruta := "") -> bool:
	_joints = joints
	var r := ruta if ruta != "" else modelo
	mio = r == MiPersonaje.MODELO or r == SEBAS
	dir = r.get_base_dir() + "/" if mio else MiPersonaje.DIR
	pro = mio and ResourceLoader.exists(dir + "shaders/atleta_ojo.gdshader")
	nuevo = r == NUEVO or mio
	var scn := load(r) as PackedScene
	if scn == null:
		return false
	var inst := scn.instantiate()
	add_child(inst)
	var found := inst.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return false
	skeleton = found[0]
	skeleton.reset_bone_poses()
	# El modelo mira a +z; el BodyRig mira a -z. Escala para que la cadera coincida.
	inst.rotation.y = PI
	var pb := skeleton.find_bone("pelvis")
	var hip_y := (skeleton.global_transform * skeleton.get_bone_global_rest(pb)).origin.y - global_position.y
	var rig_hip := (joints["pelvis"] as Node3D).global_position.y - global_position.y
	if hip_y > 0.01:
		inst.scale = Vector3.ONE * (rig_hip / hip_y)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		(mi as MeshInstance3D).layers |= CHAR_LAYER
		_tune_materials(mi as MeshInstance3D)
	if rig_enabled:
		_build_light_rig()
		if nuevo:
			if not pro: _entalla()
			AtletaCamiseta.entallada = pro
			tela = AtletaTela.montar(skeleton, _outfit_mats["top"][0] as ShaderMaterial if _outfit_mats.has("top") else null, mat_pelo)
			camiseta = skeleton.get_node_or_null("Camiseta") as AtletaCamiseta
			if pro:
				if _outfit_mats.has("bottom"): tiras = AtletaTiras.crear(skeleton, _outfit_mats["bottom"][0] as ShaderMaterial)
				if _outfit_mats.has("top") and _outfit_mats.has("bottom"):
					_outfit_mats["top"][0].set_meta("tambien", [_outfit_mats["bottom"][0]] + mat_hilos.values())
				for hs in skeleton.find_children("hilos*", "MeshInstance3D", true, false) + skeleton.find_children("carne*", "MeshInstance3D", true, false): (hs as MeshInstance3D).lod_bias = 128.0      # tiras finísimas: simplificadas desaparecen
				for piezas in skeleton.find_children("piel*", "MeshInstance3D", true, false): (piezas as MeshInstance3D).lod_bias = 128.0      # la versión simplificada de la importación mezcla mal cara y cuero cabelludo (parche claro) y deforma la boca
				mirada = AtletaMirada.crear(skeleton, mat_piel, mat_ojos, mat_pestanas, mat_pelo, dir)
				if mirada: mirada.capas(CHAR_LAYER)
				camiseta = skeleton.get_node_or_null("Camiseta") as AtletaCamiseta
			elif not mio and mat_ojos != null:
				cuerpo = CuerpoBase.crear(skeleton, mat_piel, CHAR_LAYER)
				mirada = AtletaMirada.crear_gen(skeleton, mat_piel, mat_ojos, mat_pestanas, mat_cejas)
				if mirada: mirada.capas(CHAR_LAYER)
	# Calibración en reposo: base del hueso = base de la articulación * C
	for jn in MAP.keys():
		var j: Node3D = joints[jn]
		var jg := j.global_transform.orthonormalized()
		var dir_w: Vector3 = (jg.basis * DIR.get(jn, Vector3.DOWN)).normalized()
		for bn in MAP[jn]:
			var bi := skeleton.find_bone(bn)
			if bi < 0:
				continue
			var bg := skeleton.global_transform * skeleton.get_bone_global_rest(bi)
			var bb := bg.basis.orthonormalized()
			var align := Basis(Quaternion(bb.y.normalized(), dir_w)) if bb.y.normalized().dot(dir_w) > -0.999 else Basis(Vector3.RIGHT, PI)
			var target := align * bb
			_links.append([j, bi, jg.basis.inverse() * target, SPINE_FRAC.get(bn, 1.0)])
			if bn == "pelvis":
				_pelvis_bone = bi
				_pelvis_off = jg.affine_inverse() * bg.origin
	return true

## Materiales del atleta: el exportador los deja todos semitransparentes (orden de dibujo
## incorrecto y piel de plástico). Piel, ropa y zapatillas opacas con su rugosidad real y un leve
## contraluz en la ropa que despega la silueta del fondo.
## Materiales de la ropa (para teñirlos con la equipación de la tienda)
var mat_piel: ShaderMaterial
var mat_pelo: ShaderMaterial
var mat_ojos: ShaderMaterial
var mat_pestanas: ShaderMaterial
var mat_cejas: ShaderMaterial
var mirada: AtletaMirada
var mat_hilos := {}
var _outfit_mats := {}       # "top" / "bottom" / "shoes" -> [material, color base]

func apply_outfit(sk: Dictionary) -> void:
	for part in _outfit_mats:
		var e: Array = _outfit_mats[part]
		if e[0] is ShaderMaterial:
			(e[0] as ShaderMaterial).set_shader_parameter("tinte", (e[1] as Color) * (sk.get(part, Color(1, 1, 1)) as Color))
			continue
		(e[0] as StandardMaterial3D).albedo_color = (e[1] as Color) * (sk.get(part, Color(1, 1, 1)) as Color)

func _tune_materials(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if src == null:
			continue
		if String(src.resource_name).begins_with("fr_"):
			mi.set_surface_override_material(i, _premium(String(src.resource_name).trim_prefix("fr_")))
			continue
		var m := src.duplicate() as StandardMaterial3D
		var nm := String(src.resource_name).to_lower()
		if REALISTIC:
			_tune_real(m, nm)
			mi.set_surface_override_material(i, m)
			var part := "top" if nm.contains("casualsuit") else ("bottom" if nm.contains("worksuit") or nm.contains("pocket") else ("shoes" if nm.contains("shoe") else ""))
			if part != "":
				if not _outfit_mats.has(part):
					_outfit_mats[part] = [m, m.albedo_color]
				else:
					_outfit_mats[part + str(i)] = [m, m.albedo_color]
			continue
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		m.metallic = 0.0
		m.roughness = 0.75
		m.metallic_specular = 0.25
		if nm.contains("skin") and nm != "hero_skin_suit":
			# cuerpo: tono liso; cara: la textura pintada ya lleva la piel
			m.albedo_color = TOON_SKIN if nm.begins_with("body") else Color(1, 1, 1)
			if nm == "body_skin_neck":
				m.albedo_color = Color(0.86, 0.6, 0.45) * 0.8   # mismo tono que la piel de la cara
			m.metallic_specular = 0.15
		elif nm == "hair":
			m.albedo_color = Color(0.30, 0.16, 0.08)   # castaño oscuro como la referencia
			m.roughness = 0.45
			m.metallic_specular = 0.5
		elif nm.contains("shoe_white"):
			m.roughness = 0.5
		elif nm == "hero_skin_suit" or nm == "hero_head":
			# personaje generado desde las imágenes: una sola textura pintada (piel y ropa), mate
			# (a 1,0 la piel se quemaba de blanco con el sol y la luz del personaje)
			m.albedo_color = Color(0.8, 0.8, 0.8)
			m.roughness = 0.9
			m.metallic_specular = 0.05
		m.rim_enabled = true
		m.rim = 0.2
		m.rim_tint = 0.5
		_cartoon(m, nm)
		mi.set_surface_override_material(i, m)

## Materiales del atleta premium (tools/atleta/): cada pieza con su sombreado propio.
const DIR_AT := "res://assets/characters/atleta/"
const TEE := Color(0.285, 0.28, 0.277)       # algodón negro lavado: con el negro puro no se ven los pliegues
const CARGO := Color(0.40, 0.39, 0.375)

func _tex(f: String) -> Resource:
	return load(dir + f if mio and ResourceLoader.exists(dir + f) else DIR_AT + f)

func _sh(n: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load((dir if pro else "res://") + "shaders/atleta_%s.gdshader" % n)
	for k in p:
		m.set_shader_parameter(k, _tex(p[k]) if p[k] is String else p[k])
	return m

func _premium(n: String) -> Material:
	if pro: return _premium_pro(n)
	match n:
		"piel":
			mat_piel = _sh("piel", {"mugre": "mugre.png", "color": "piel.jpg", "mapa_n": "piel_n.jpg", "mapa_m": "piel_m.png"})
			if mio: mat_piel.set_shader_parameter("vivo", 0.0)      # la piel de un personaje propio es su foto: no se retoca
			elif ResourceLoader.exists(DIR_AT + "poros.png"):
				mat_piel.set_shader_parameter("poros", _tex("poros.png"))
				mat_piel.set_shader_parameter("poro", 1.0)
			if mio:
				for t in [["rostro", "rostro.jpg"], ["rostro_n", "rostro_n.jpg"], ["con_rostro", 1.0]]:
					mat_piel.set_shader_parameter(t[0], _tex(t[1]) if t[1] is String else t[1])
			return mat_piel
		"pelo":
			mat_pelo = _sh("pelo", {"hebras": "pelo.png", "con_barba": 1.0, "raiz": Color(0.030, 0.029, 0.033), "punta": Color(0.150, 0.147, 0.160)} if mio else {"hebras": "pelo.png"})
			return mat_pelo
		"camiseta":
			var c := _sh("tela", {"mugre": "mugre.png", "sol": 0.17, "mapa_n": "camiseta_n.png", "mapa_m": "camiseta_m.png", "trama": "punto_d.png", "logo": "logo.png",
				"tinte": TEE, "sombra_min": 0.62, "relieve": 1.5, "hilo": Color(0.36, 0.35, 0.345), "pecho": Vector4(0.786, 0.652, 0.062, 0), "espalda": Vector4(0.245, 0.678, 0.17, 0),
				"arrugas": "arrugas_n.png", "adelanto": 0.055, "repite": 9.0, "fuerza_trama": 0.35, "aspereza": 0.9})
			_outfit_mats["top"] = [c, TEE]
			return c
		"pantalon":
			var p := _sh("tela", {"mugre": "mugre.png", "mapa_n": "pantalon_n.png", "mapa_m": "pantalon_m.png", "trama": "sarga_d.png", "sol": 0.45,
				"tinte": CARGO, "sombra_min": 0.62, "hilo": Color(0.46, 0.44, 0.42), "repite": 13.0, "fuerza_trama": 0.7, "aspereza": 0.86, "roce": 0.7})
			_outfit_mats["bottom"] = [p, CARGO]
			return p
		"canale":
			return _sh("tela", {"trama": "canale_d.png", "tinte": Color(0.21, 0.207, 0.205), "repite": 22.0, "fuerza_trama": 1.0, "roce": 0.0})
	var m := StandardMaterial3D.new()
	match n:
		"zapatilla":
			m.albedo_texture = load(DIR_AT + "zapatilla.jpg")
			m.normal_enabled = true
			m.normal_texture = load(DIR_AT + "zapatilla_n.jpg")
			m.roughness_texture = load(DIR_AT + "zapatilla_m.jpg")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.ao_enabled = true
			m.ao_texture = m.roughness_texture
			m.ao_light_affect = 0.4
			m.metallic_specular = 0.4
			_outfit_mats["shoes"] = [m, Color(1, 1, 1)]
		"ojos":
			if not mio:
				mat_ojos = _sh("ojo", {})
				mat_ojos.set_shader_parameter("color", load("res://assets/characters/athlete_real_brown_eye.png"))
				return mat_ojos
			m.albedo_texture = _tex("ojo.png") if mio else load("res://assets/characters/athlete_real_brown_eye.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.albedo_color = Color(0.95, 0.95, 0.95) if mio else Color(0.80, 0.77, 0.76)
			m.roughness = 0.08
			m.metallic_specular = 0.6
		"cejas", "pestanas":
			if not mio:
				var v := _sh("vello", {"color": n + ".png"})
				if n == "cejas": mat_cejas = v
				else: mat_pestanas = v
				return v
			m.albedo_texture = load(DIR_AT + n + ".png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(0.17, 0.125, 0.10, 0.9)
			m.roughness = 0.8
			m.metallic_specular = 0.1
		"metal":
			m.albedo_color = Color(0.8, 0.8, 0.82)
			m.metallic = 1.0
			m.roughness = 0.25
	return m

const TEE_PRO := Color(0.165, 0.190, 0.262)       # algodón negro lavado: con el negro puro no se ven los pliegues
const CARGO_PRO := Color(0.172, 0.179, 0.198)       # carbón

## Lo mismo para el personaje privado: sus prendas llevan rotos, hilos y tierra propios.
func _premium_pro(n: String) -> Material:
	match n:
		"piel":
			if mat_piel: return mat_piel      # cara, cuello y pecho son piezas distintas de la misma piel: un solo material o la cara no gesticula
			mat_piel = _sh("piel", {"mugre": "mugre.png", "color": "piel.jpg", "mapa_n": "piel_n.jpg", "mapa_m": "piel_m.png", "rostro": "rostro.jpg", "rostro_n": "rostro_n.jpg", "rostro_ao": "rostro_ao.jpg", "arrugas": "arrugas.png", "labio": "labio.png", "labio_n": "labio_n.png"})
			if ResourceLoader.exists(dir + "poros.png"): mat_piel.set_shader_parameter("poros", load(dir + "poros.png")); mat_piel.set_shader_parameter("poro", 1.0)      # microrrelieve (los paquetes antiguos no lo traen: piel lisa)
			return mat_piel
		"pelo":
			mat_pelo = _sh("pelo", {"hebras": "pelo.png", "raiz": Color(0.030, 0.029, 0.033), "punta": Color(0.150, 0.147, 0.160)})
			return mat_pelo
		"ojos":
			mat_ojos = _sh("ojo", {})
			return mat_ojos
		"pestanas":
			mat_pestanas = _sh("pestana", {"color": "pestanas.png"})
			return mat_pestanas
		"camiseta":
			var c := _sh("tela", {"mapa_tierra": "camiseta_tierra.png", "mapa_roto": "camiseta_roto.png", "hebra_rota": Color(0.34, 0.38, 0.50), "mugre": "mugre.png", "sol": 0.26, "mapa_n": "camiseta_n.png", "mapa_m": "camiseta_m.png", "trama": "punto_d.png", "logo": "logo_ros.png", "logo_h": "logo_ros_h.png", "bordado": 1.0,
				"tinte": TEE_PRO, "relieve": 1.5, "hilo": Color(0.150, 0.168, 0.25), "pecho": Vector4(0.785, 0.632, 0.046, 0.34), "espalda": Vector4(0.242, 0.645, 0.185, 0),
				"arrugas": "arrugas_n.png", "adelanto": 0.055, "repite": 9.0, "fuerza_trama": 0.85, "aspereza": 0.92})
			_outfit_mats["top"] = [c, TEE_PRO]
			return c
		"pantalon":
			var p := _sh("tela", {"mapa_tierra": "pantalon_tierra.png", "mapa_roto": "pantalon_roto.png", "pernera": 1.0, "mugre": "mugre.png", "mapa_n": "pantalon_n.png", "mapa_m": "pantalon_m.png", "trama": "sarga_d.png", "sol": 0.45,
				"tinte": CARGO_PRO, "hilo": Color(0.30, 0.30, 0.305), "repite": 8.5, "fuerza_trama": 1.35, "aspereza": 0.86, "roce": 0.62, "lavado": 0.07, "relieve": 1.25})
			_outfit_mats["bottom"] = [p, CARGO_PRO]
			return p
		"hilos_c", "hilos_p":
			var h := _sh("hilo", {"color": Color(0.36, 0.40, 0.52) if n == "hilos_c" else Color(0.60, 0.58, 0.54)})
			mat_hilos[n] = h
			return h
		"jirones_c", "jirones_p":
			var cj := n == "jirones_c"
			var j := _sh("jiron", {"tinte": TEE_PRO if cj else CARGO_PRO, "hebra_rota": Color(0.34, 0.38, 0.50) if cj else Color(0.60, 0.58, 0.54), "sol": 0.17 if cj else 0.45, "repite": 9.0 if cj else 11.0,
				"trama": "punto_d.png" if cj else "sarga_d.png", "mapa_tierra": "camiseta_tierra.png" if cj else "pantalon_tierra.png"})
			mat_hilos[n] = j
			return j
		"carne_c", "carne_p":
			var k := _sh("carne", {"mapa_roto": "camiseta_roto.png" if n == "carne_c" else "pantalon_roto.png", "mugre": "mugre.png"})
			mat_hilos[n] = k
			return k
		"canale":
			return _sh("tela", {"trama": "canale_d.png", "sol": 0.24, "hilo": Color(0.150, 0.172, 0.240), "tinte": Color(0.150, 0.172, 0.240), "repite": 22.0, "fuerza_trama": 1.0, "roce": 0.0})
	var m := StandardMaterial3D.new()
	match n:
		"zapatilla":
			m.albedo_texture = _tex("zapatilla.jpg")
			m.normal_enabled = true
			m.normal_texture = _tex("zapatilla_n.jpg")
			m.roughness_texture = _tex("zapatilla_m.jpg")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.ao_enabled = true
			m.ao_texture = m.roughness_texture
			m.ao_light_affect = 0.4
			m.metallic_specular = 0.4
			_outfit_mats["shoes"] = [m, Color(1, 1, 1)]
		"cuero":
			m.albedo_color = Color(0.040, 0.039, 0.040)
			m.roughness = 0.52
			m.metallic_specular = 0.45
		"caucho":
			m.albedo_color = Color(0.022, 0.022, 0.024)
			m.roughness = 0.6
		"esfera":
			m.albedo_color = Color(0.008, 0.009, 0.012)
			m.roughness = 0.07
			m.metallic_specular = 0.8
		"cuenta":
			m.albedo_color = Color(0.030, 0.030, 0.034)
			m.roughness = 0.45
		"herraje":      # hebilla, anilla y tirador del pantalón
			m.albedo_color = Color(0.27, 0.28, 0.30)
			m.metallic = 0.45
			m.roughness = 0.42
		"plata":
			m.albedo_color = Color(0.62, 0.62, 0.64)
			m.metallic = 0.35
			m.roughness = 0.32
		"cejas":
			m.albedo_texture = _tex(n + ".png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(0.17, 0.125, 0.10, 0.9)
			m.roughness = 0.8
			m.metallic_specular = 0.1
		"metal":
			m.albedo_color = Color(0.8, 0.8, 0.82)
			m.metallic = 1.0
			m.roughness = 0.25
	return m

func _tune_real(m: StandardMaterial3D, nm: String) -> void:
	m.metallic = 0.0
	m.rim_enabled = false
	m.cull_mode = BaseMaterial3D.CULL_BACK
	if nm.contains("short") or nm.contains("eyebrow") or nm.contains("eyelash") or nm.contains("high-poly"):
		# pelo, cejas y pestañas: tarjetas con alfa recortado (sin problemas de orden de dibujo)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.6
		m.metallic_specular = 0.3
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	if nm.contains("body"):
		m.roughness = 0.7
		m.metallic_specular = 0.25
	elif nm.contains("high-poly"):
		m.roughness = 0.15
		m.metallic_specular = 0.5
	elif nm.contains("suit") or nm.contains("pocket"):
		m.roughness = 0.88
		m.metallic_specular = 0.15
	elif nm.contains("shoe"):
		m.roughness = 0.55
		m.metallic_specular = 0.3

## Muñequera negra de la referencia (muñeca izquierda): un aro grueso que sigue al hueso de la mano.
func _add_wristband(bone: String) -> void:
	if skeleton.find_bone(bone) < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.034
	cy.bottom_radius = 0.037
	cy.height = 0.045
	cy.radial_segments = 20
	cy.rings = 1
	mi.mesh = cy
	mi.position = Vector3(0, -0.012, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.05, 0.06)
	m.roughness = 0.7
	_cartoon(m, "wristband_cargo")
	mi.material_override = m
	mi.layers |= CHAR_LAYER
	ba.add_child(mi)

## Estilo cartoon: luz en pocos tonos (cel shading), brillo en mancha, menos relieve fino y un
## contorno negro (casco invertido algo hinchado) en piel, ropa y zapatillas.
const CARTOON_SCALE := {}      # las manos ya miden lo que les toca en el modelo (tools/atleta/talla_manos.py)
const OUTLINE := 0.011                # ropa y zapatillas
const OUTLINE_SKIN := 0.0045          # piel: fino (con más se cuela por nariz y labios)
const TOON_SKIN := Color(0.86, 0.62, 0.48)   # mismo tono que la cara pintada (tools/hero/face_tex.py)
static var _outline_mats := {}

static func _outline(amount: float) -> StandardMaterial3D:
	if not _outline_mats.has(amount):
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.albedo_color = Color(0.03, 0.025, 0.04)
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.grow = true
		o.grow_amount = amount
		_outline_mats[amount] = o
	return _outline_mats[amount]

func _cartoon(m: StandardMaterial3D, nm: String) -> void:
	if REALISTIC:
		return
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if m.normal_enabled:
		m.normal_scale *= 0.5
	m.rim = minf(m.rim, 0.25)
	if nm == "hero_skin_suit" or nm == "hero_head" or nm == "body_skin_neck":
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED   # la textura ya trae sus brillos dibujados
		m.rim = 0.06
	if nm.contains("skin"):
		m.next_pass = _outline(OUTLINE_SKIN)
	elif nm == "hair" or nm.contains("suit") or nm.contains("cargo") or nm.contains("shoe") or nm.contains("band"):
		m.next_pass = _outline(OUTLINE)

## Luces del atleta (como en los juegos AAA): un relleno suave desde el lado de la cámara y un
## contraluz frío desde detrás que recorta la silueta; solo iluminan al atleta (capa CHAR_LAYER),
## sin sombras. Siguen a la cámara para que el atleta tenga volumen también en la sombra.
## (Luces puntuales: en el renderizador de móvil/web las direccionales no respetan la capa.)
static var rig_enabled := true
var _fill: OmniLight3D
var _rim: OmniLight3D

func _mk_light(energy: float, col: Color, rng: float, spec: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_energy = energy
	l.light_color = col
	l.omni_range = rng
	l.omni_attenuation = 0.6
	l.light_cull_mask = CHAR_LAYER
	l.shadow_enabled = false
	l.light_specular = spec
	add_child(l)
	return l

func _build_light_rig() -> void:
	_fill = _mk_light(0.55, Color(1.0, 0.95, 0.88), 4.0, 0.25)
	_rim = _mk_light(0.7 if nuevo else 1.1, Color(0.8, 0.88, 1.0), 3.2, 0.3)   # (más fuerte quemaba de blanco los bordes)

func _process(_dt: float) -> void:
	if _fill == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := global_position + Vector3.UP * 0.95
	var to_cam := cam.global_position - c
	to_cam.y = 0.0
	to_cam = to_cam.normalized() if to_cam.length() > 0.01 else Vector3.BACK
	var side := to_cam.cross(Vector3.UP)
	# Relleno: entre el atleta y la cámara, algo a un lado y por encima
	_fill.global_position = c + to_cam * 1.6 + side * 0.9 + Vector3.UP * 0.8
	# Contraluz: detrás del atleta (visto desde la cámara), alto y al otro lado
	_rim.global_position = c - to_cam * 1.1 - side * 0.7 + Vector3.UP * 0.9

## Clavícula y escápula: acompañan al brazo como en un hombro real. Con el brazo colgando bajan ~12° (el modelo viene en
## pose de A, con las clavículas levantadas); al subirlo suben casi 35° y el hombro se acerca al cuello; si el brazo va
## hacia delante el hombro avanza, y si va hacia atrás se retrae. Sin esto el hombro se queda abajo y a lo ancho, y el brazo
## parece salir de fuera y doblarse como un codo.
const CLAV_DROP := 0.21
const CLAV_RAISE := 0.6
const CLAV_BARRA := 0.72                # colgado, el peso tira del hombro hacia arriba: queda a la altura de la mandíbula
var en_barra := 0.0
const CLAV_BACK := 0.16                  # hombros atrás: pecho abierto (no caídos hacia delante)
const CLAV_FRONT := 0.5
const HUMERO_DELANTE := 0.2
const HUMERO_DENTRO := 0.17               # al subir el brazo, la escápula gira y la cabeza del húmero se mete hacia el cuello
var hombro_sube := {"l": Vector3.ZERO, "r": Vector3.ZERO}     # lo que el hombro se aparta de donde lo cuenta el BodyRig
var agarrando := 0.0                     # agarre de las espinillas en los mortales (0..1)
var apoyo_plano := {}                    # lado -> [sitio de la muñeca, hacia dónde van los dedos, peso, altura mínima de la muñeca, cuánto manda el sitio, hacia dónde apunta el codo]: palma PLANA sobre una tapa
var mano_fija := Vector2.ZERO            # manos apoyadas (izq, der): la muñeca no se mueve aunque el hombro suba
func _relax_clavicle(shoulder: Node3D, sk_inv: Transform3D) -> void:
	var side := "l" if shoulder == _joints.get("shoulder_l") else "r"
	var ci := skeleton.find_bone("clavicle_" + side)
	var ui := skeleton.find_bone("upperarm_" + side)
	if ci < 0 or ui < 0:
		return
	skeleton.set_bone_pose_rotation(ci, skeleton.get_bone_rest(ci).basis.get_rotation_quaternion())
	var pecho := ((shoulder.get_parent() as Node3D).global_basis).orthonormalized()
	var arm := pecho.inverse() * (shoulder.global_basis.orthonormalized() * Vector3.DOWN).normalized()     # respecto al pecho, no al mundo
	var elev := arm.angle_to(Vector3.DOWN)                 # 0 colgando · PI/2 horizontal · PI arriba
	var u := clampf(elev / PI, 0.0, 1.0)
	u = lerpf(u, minf(u, 0.10), _corre)                    # corriendo, los hombros bajos: llevar el codo atrás no los encoge
	var pr := skeleton.get_bone_rest(ui).origin * (HOMBRO_JUNTO if nuevo and not pro else 1.0)
	skeleton.set_bone_pose_position(ui, pr)
	var cg := skeleton.get_bone_global_pose(ci)
	var tip := skeleton.get_bone_global_pose(ui).origin - cg.origin
	var gira := func(sube: float, atras: float) -> Basis:
		var arriba := (sk_inv.basis * (pecho * Vector3.UP)).normalized()
		var detras := (sk_inv.basis * (pecho * Vector3.BACK)).normalized()
		return Basis(tip.cross(detras).normalized(), atras) * Basis(tip.cross(arriba).normalized(), sube)
	# Con lo que cuenta el BodyRig (brazo respecto al suelo): vale para el modelo antiguo, los agarres y las caídas ya ajustadas
	var em := (shoulder.global_basis.orthonormalized() * Vector3.DOWN).angle_to(Vector3.DOWN) / PI
	var viejo := Basis(tip.cross((sk_inv.basis * Vector3.DOWN).normalized()).normalized(), 0.21 * (1.0 - minf(em * 2.0, 1.0)) - 0.32 * maxf(em * 2.0 - 1.0, 0.0))
	var pel: Node3D = _joints.get("pelvis")
	if pel != null:
		viejo = Basis(tip.cross((sk_inv.basis * (pel.global_basis.orthonormalized() * Vector3.BACK)).normalized()).normalized(), CLAV_BACK * (1.0 - em)) * viejo
	var rot := viejo
	if nuevo:
		var k := u * u * (3.0 - 2.0 * u)
		rot = gira.call(lerpf(-CLAV_DROP, lerpf(CLAV_RAISE, CLAV_BARRA, en_barra), k), CLAV_BACK * (1.0 - u) - CLAV_FRONT * clampf(-arm.z, 0.0, 1.0) + 0.12 * clampf(arm.z, 0.0, 1.0))
	var mete := 0.0
	var ag := clampf(agarrando * 3.0, 0.0, 1.0)
	if ag > 0.0:                 # agarrado a las espinillas: el agarre está ajustado al milímetro con el hombro bajo
		rot = Basis(rot.get_rotation_quaternion().slerp(viejo.get_rotation_quaternion(), ag))
	if nuevo:
		mete = maxf(HUMERO_DENTRO * smoothstep(0.1, 0.75, u), HUMERO_DELANTE * smoothstep(0.15, 0.9, -arm.z)) * (1.0 - capa_w) * (1.0 - ag)
		skeleton.set_bone_pose_position(ui, pr * (1.0 - mete))
	hombro_sube[side] = rot * tip * (1.0 - mete) - viejo * tip
	skeleton.set_bone_global_pose(ci, Transform3D((rot * cg.basis).orthonormalized(), cg.origin))

## Mano apoyada: el hombro ha subido, pero la palma sigue en su sitio (dobla el codo lo justo).
func _manos_fijas(sk_inv: Transform3D) -> void:
	var g := {}
	for sd in ["l", "r"]:
		var w := mano_fija.x if sd == "l" else mano_fija.y
		if w > 0.0 and not hand_goals.has(sd):
			var sk := skeleton.global_transform
			var sh := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd)).origin
			var el := skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin
			var wr := skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
			g[sd] = [sk * (wr - (hombro_sube[sd] as Vector3) * w), sk.basis * (el - sh.lerp(wr, 0.5))]
			if apoyo_plano.has(sd):
				g[sd][0] = (g[sd][0] as Vector3).lerp(apoyo_plano[sd][0], float(apoyo_plano[sd][4]))
				g[sd][0].y = maxf(g[sd][0].y, float(apoyo_plano[sd][3]))
				# el codo va siempre al mismo lado (fuera y atrás, en espejo): seguir el del fotograma lo hacía saltar al cruzar el hombro la mano
				var actual := (g[sd][1] as Vector3).normalized()
				g[sd][1] = actual.slerp((apoyo_plano[sd][5] as Vector3).normalized(), clampf(float(apoyo_plano[sd][2]) * 2.0, 0.0, 1.0)) if actual.length() > 0.5 else apoyo_plano[sd][5]
	if not g.is_empty():
		var antes := hand_goals
		hand_goals = g
		var hq := {}
		for sd in g: hq[sd] = skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).basis
		_hand_ik(sk_inv)
		for sd in g:
			var hi := skeleton.find_bone("hand_" + sd)
			var hb: Basis = hq[sd]
			if apoyo_plano.has(sd):
				_alinea_codo(sd)
				hb = _mano_plana(hb, sd, (sk_inv.basis * (apoyo_plano[sd][1] as Vector3)).normalized(), (sk_inv.basis * Vector3.DOWN).normalized(), minf(float(apoyo_plano[sd][2]) * 2.5, 1.0))
			skeleton.set_bone_global_pose(hi, Transform3D(hb, skeleton.get_bone_global_pose(hi).origin))
		hand_goals = antes

## Brazo y antebrazo giran sobre su propio eje hasta que la bisagra del codo queda en el plano en que está doblado
## (lo mismo que en la carrera): si no, la piel y la manga se retuercen.
const CODO_HUMERO := 0.07
const CODO_ANTEBRAZO := 0.26
func _alinea_codo(sd: String) -> void:
	var ui := skeleton.find_bone("upperarm_" + sd)
	var li := skeleton.find_bone("lowerarm_" + sd)
	var hi := skeleton.find_bone("hand_" + sd)
	var u := skeleton.get_bone_global_pose(ui)
	var l := skeleton.get_bone_global_pose(li)
	var h := skeleton.get_bone_global_pose(hi)
	var a := (l.origin - u.origin).normalized()
	var b := (h.origin - l.origin).normalized()
	var n := a.cross(b)
	if n.length() < 0.05:
		return                    # casi estirado: el plano del codo no está definido
	n = n.normalized()
	var ru := skeleton.get_bone_global_rest(ui)
	var rl := skeleton.get_bone_global_rest(li)
	var rn := (rl.origin - ru.origin).cross(skeleton.get_bone_global_rest(hi).origin - rl.origin).normalized()
	var s := 1.0 if sd == "l" else -1.0
	var nu := (u.basis.orthonormalized() * (ru.basis.orthonormalized().inverse() * rn)).normalized()
	var nl := (l.basis.orthonormalized() * (rl.basis.orthonormalized().inverse() * rn)).normalized()
	u.basis = Basis(a, wrapf(nu.signed_angle_to(n, a) - CODO_HUMERO * s, -PI, PI)) * u.basis
	l.basis = Basis(b, wrapf(nl.signed_angle_to(n, b) + CODO_ANTEBRAZO * s, -PI, PI)) * l.basis
	skeleton.set_bone_global_pose(ui, u)
	skeleton.set_bone_global_pose(li, l)
	skeleton.set_bone_global_pose(hi, h)

## Base de la mano con los dedos hacia `dedos` y la palma mirando a `abajo` (no basta con apuntar los dedos:
## la mano quedaba de canto y se hundía en la tapa).
func _mano_plana(b: Basis, sd: String, dedos: Vector3, abajo: Vector3, w: float) -> Basis:
	if dedos.length() < 0.5 or abajo.length() < 0.5 or absf(dedos.dot(abajo)) > 0.999: return b
	var f := (b * skeleton.get_bone_rest(skeleton.find_bone("middle_01_" + sd)).origin).normalized()
	var ax := f.cross(dedos)
	var hb := b
	if ax.length() > 0.001:
		hb = Basis(ax.normalized(), f.angle_to(dedos)) * hb
	var q := (abajo - dedos * abajo.dot(dedos)).normalized()
	var pal := _palma(hb, sd)
	pal = (pal - dedos * pal.dot(dedos)).normalized()
	hb = Basis(dedos, pal.signed_angle_to(q, dedos)) * hb
	return Basis(b.get_rotation_quaternion().slerp(hb.get_rotation_quaternion(), w)) * Basis.from_scale(b.get_scale())

## Grosor de algunas partes (eje Y = largo del hueso, sin cambiar): antebrazos y muñecas más
## fuertes, y pantalón ancho (muslo y pierna holgados, el bajo cae amplio sobre la zapatilla)
const THICK := {}      # el modelo nuevo ya trae el pantalón holgado y los brazos fuertes
## Hijos de esos huesos: manos algo compensadas (un poco más fuertes también), pies y zapatillas iguales
const COMPENSATE := {"hand_l": 1.0, "hand_r": 1.0, "foot_l": 1.0, "foot_r": 1.0}

const ELBOW_MIN := 0.45      # flexión mínima visible del codo (rad, ~26°): el pico del codo siempre se marca

const FINGERS := ["index", "middle", "ring", "pinky"]
var _finger_bones := []    # [hueso, rotación de reposo, curva]

var _mano := Vector2(0.28, 0.28)      # cierre actual de cada mano (izquierda, derecha)
const CURVA_DEDO := {"index": 0.72, "middle": 0.92, "ring": 1.06, "pinky": 1.14}      # mano relajada: el índice queda más abierto

## Llamar después de la IK, cada frame. grip: 0..1 cuánto cierran las manos (agarrar las rodillas).
## palma: 0..1 apoyo de cada mano (izquierda, derecha): la palma se abre y los dedos se estiran sobre la superficie.
## Las posturas sólo escriben giros: la longitud y el grosor de cada hueso son los del modelo. Se devuelven a su sitio al empezar
## cada fotograma para que los redondeos de las capas (choque, manos, muro) no se vayan sumando partida adelante.
var _medidas := []                       # [hueso, posición, escala]
const HOMBRO_JUNTO := 0.76             # el hombro, más cerca del cuello
const TORSO_ANCHO := 0.91              # caja del pecho, de lado a lado
const BRAZO_GRUESO := 0.90             # deltoides y manga: sin hinchar

## Estrecha pecho y hombros sin tocar huesos ni malla: solo cambia dónde agarra cada hueso la piel y la ropa.
func _entalla() -> void:
	var s := Transform3D(Basis.from_scale(Vector3(TORSO_ANCHO, 1, 1)), Vector3.ZERO)
	var de := {}
	for bn in ["spine_01", "spine_02", "spine_03"]: de[bn] = s
	for k in 8:
		for h in ["a", "b"]: de["tela_c%d_%s" % [k, h]] = Transform3D(Basis.from_scale(Vector3(TORSO_ANCHO if h == "a" else 0.88, 1, 1)), Vector3.ZERO)
	for sd in ["l", "r"]:
		var o := skeleton.get_bone_global_rest(skeleton.find_bone("upperarm_" + sd)).origin
		var e := (skeleton.get_bone_global_rest(skeleton.find_bone("lowerarm_" + sd)).origin - o).normalized()
		var f := 1.0 - BRAZO_GRUESO
		var b := Basis(Vector3(BRAZO_GRUESO, 0, 0) + e * e.x * f, Vector3(0, BRAZO_GRUESO, 0) + e * e.y * f, Vector3(0, 0, BRAZO_GRUESO) + e * e.z * f)
		var t := Transform3D(b, o - b * o)
		for h in ["upperarm_", "hombro1_", "hombro2_"]: de[h + sd] = t
		for k in 4: de["tela_m%d_%s" % [k, sd]] = t
	var hechas := {}
	for m: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null: continue
		if not hechas.has(m.skin):
			var n: Skin = m.skin.duplicate()
			for i in n.get_bind_count():
				var bn := String(n.get_bind_name(i))
				if bn == "": bn = skeleton.get_bone_name(n.get_bind_bone(i))
				if de.has(bn): n.set_bind_pose(i, n.get_bind_pose(i) * (de[bn] as Transform3D))
			hechas[m.skin] = n
		m.skin = hechas[m.skin]

var dedos_abanico := 0.0
var dedos_gesto := {}      # lado -> [[índice, corazón, anular, meñique, pulgar], peso]: lo pone GestosManos
const CABEZA := 1.09
const CABEZA_PRO := 1.08
const CUELLO := {"neck_01": 0.020, "Head": 0.030}      # m que se acorta cada tramo: el cuello del modelo era largo y separaba la cabeza de los hombros
func _huesos_a_medida() -> void:
	if _medidas.is_empty():
		for i in skeleton.get_bone_count():
			if i == _pelvis_bone: continue
			var r := skeleton.get_bone_rest(i)
			var o := r.origin
			var e := r.basis.get_scale()
			if nuevo:                                # proporciones humanas: hombros menos anchos y cabeza a su tamaño
				var bn := skeleton.get_bone_name(i)
				if bn.begins_with("upperarm_") and not pro: o *= HOMBRO_JUNTO
				elif bn == "head" or bn == "Head": e *= CABEZA_PRO if pro else CABEZA
				if pro and CUELLO.has(bn): o -= o.normalized() * float(CUELLO[bn])
			_medidas.append([i, o, e])
	for m in _medidas:
		skeleton.set_bone_pose_position(m[0], m[1])
		skeleton.set_bone_pose_scale(m[0], m[2])

## Mano suelta: los dedos se juntan hacia el corazón (la malla los trae abiertos en abanico) y el pulgar se acerca al índice.
var _juntas := {}
func _junta_dedo(bi: int) -> Quaternion:
	if _juntas.has(bi): return _juntas[bi]
	var n := skeleton.get_bone_name(bi)
	var q := Quaternion.IDENTITY
	if n.contains("_01_") and not n.begins_with("middle"):
		var sd := n.right(1)
		var va := func(d: String) -> Vector3:
			var b1 := skeleton.get_bone_rest(skeleton.find_bone(d + "_01_" + sd)); var b2 := skeleton.get_bone_rest(skeleton.find_bone(d + "_02_" + sd))
			return (b1.basis * b2.origin).normalized()
		var medio: Vector3 = va.call("middle"); var mio: Vector3 = va.call(n.get_slice("_", 0))
		var eje := (skeleton.get_bone_rest(skeleton.find_bone("index_01_" + sd)).origin - skeleton.get_bone_rest(skeleton.find_bone("pinky_01_" + sd)).origin).cross(medio).normalized()
		if n.begins_with("thumb"):      # el pulgar cae junto al índice
			_juntas[bi] = Quaternion.IDENTITY.slerp(Quaternion(mio, medio), 0.5)
			return _juntas[bi]
		mio = (mio - eje * mio.dot(eje)).normalized(); medio = (medio - eje * medio.dot(eje)).normalized()
		q = Quaternion(eje, mio.signed_angle_to(medio, eje) * 0.85)
	_juntas[bi] = q
	return q

## Huesos de los dedos con su giro de reposo y cuánto dobla cada falange
func _dedos_lista() -> void:
	if _finger_bones.is_empty():
		for sd in ["l", "r"]:
			for f in FINGERS:
				for k in [1, 2, 3]:
					var bi := skeleton.find_bone("%s_0%d_%s" % [f, k, sd])
					if bi >= 0:
						_finger_bones.append([bi, skeleton.get_bone_rest(bi).basis.get_rotation_quaternion(), [0.95, 1.4, 1.1][k - 1] if nuevo else (1.15 if k == 1 else 1.3), CURVA_DEDO[f] if nuevo else 1.0, sd == "r"])
			for k in ([1, 2, 3] if nuevo else [2, 3]):
				var tb := skeleton.find_bone("thumb_0%d_%s" % [k, sd])
				if tb >= 0:
					_finger_bones.append([tb, skeleton.get_bone_rest(tb).basis.get_rotation_quaternion(), 0.0 if k == 1 else 0.6, 1.0, sd == "r"])

func sync(grip := 0.0, palma := Vector2.ZERO) -> void:
	if skeleton == null:
		return
	_huesos_a_medida()
	_corre = move_toward(_corre, maxf(maxf(zancada, zanc_w), sale_w) * (1.0 - clampf(grip, 0.0, 1.0)), (18.0 if pasando or sale_w > _corre else 6.0) * get_process_delta_time())
	_dedos_lista()
	# Manos y pies no los mueve ninguna articulación del BodyRig: su giro sobre el antebrazo / la
	# pierna vuelve cada fotograma al de reposo. Sin esto, la muñeca doblada de un apoyo (kong,
	# vault, palm) o del agarre se quedaba así para siempre (mano girada con la palma hacia fuera).
	for bn in COMPENSATE:
		var hb := skeleton.find_bone(bn)
		if hb >= 0:
			skeleton.set_bone_pose_rotation(hb, skeleton.get_bone_rest(hb).basis.get_rotation_quaternion())
			skeleton.set_bone_pose_scale(hb, skeleton.get_bone_rest(hb).basis.get_scale())
	if capa_w > 0.0 and capa != null:
		palma = palma.max(capa.palma(capa_t) * capa_w)
	var cierre := clampf(grip, 0.0, 1.0)
	if not nuevo:
		palma = Vector2.ZERO
	var meta := Vector2(lerpf((0.29 if nuevo else 0.28) * (1.0 - 0.93 * palma.x), 1.0, cierre), lerpf((0.29 if nuevo else 0.28) * (1.0 - 0.93 * palma.y), 1.0, cierre))
	meta = meta.lerp(meta.max(Vector2(0.62, 0.62)), _corre * float(nuevo))      # corriendo: semicerrada, como quien lleva un huevo
	meta = meta.lerp(meta.max(Vector2(0.44, 0.44)), reposo * float(nuevo))
	if capa_w > 0.0 and capa != null:
		meta = meta.lerp(capa.dedos(capa_t, meta), capa_w)
	_mano = _mano.lerp(meta, 1.0 - exp(-22.0 * get_process_delta_time())) if nuevo else meta
	var vivos := {}                       # actuando, los dedos no son de maniquí: cada uno con su curva, respiran y se abren al gesticular
	if acto != null and acto.activa() and nuevo:
		for sd: String in ["l", "r"]:
			vivos[sd] = [_dedos_de_acto(sd, get_process_delta_time()), clampf(acto.w, 0.0, 1.0)]
	for fb in _finger_bones:
		var g: float = _mano.y if fb[4] else _mano.x
		var dg = vivos.get("r" if fb[4] else "l", dedos_gesto.get("r" if fb[4] else "l"))      # actuando mandan los dedos de la actuación, no los del reposo
		if dg != null:                    # gesticulando: cada dedo con su cierre
			var qd: int = {"index": 0, "middle": 1, "ring": 2, "pinky": 3, "thumb": 4}.get(String(skeleton.get_bone_name(fb[0])).get_slice("_", 0), 1)
			g = lerpf(g, float(dg[0][qd]) / (float(fb[3]) if qd < 4 else 1.0), float(dg[1]))
		var rel := lerpf(float(fb[3]), 1.0, smoothstep(0.4, 1.0, g))      # al cerrar el puño, todos por igual
		var suelta := (1.0 - (palma.y if fb[4] else palma.x)) * (1.0 - smoothstep(0.5, 0.9, g))
		suelta *= 1.0 - dedos_abanico      # dedos abiertos y separados (mano plantada en el suelo, mano de equilibrio)
		if not vivos.is_empty(): suelta *= 1.0 - 0.50 * float((_dedos_vivos.get("r" if fb[4] else "l", [0, 0.0]) as Array)[1])      # gesticulando, al abrir la mano los dedos se separan
		var junta: Quaternion = _junta_dedo(fb[0]) if nuevo else Quaternion.IDENTITY
		skeleton.set_bone_pose_rotation(fb[0], Quaternion.IDENTITY.slerp(junta, suelta) * (fb[1] as Quaternion) * Quaternion(Vector3.RIGHT, FINGER_SIGN * float(fb[2]) * rel * g))
	var sk_inv := skeleton.global_transform.affine_inverse()
	var sk_rot := skeleton.global_basis.orthonormalized().inverse()
	for l in _links:
		var j: Node3D = l[0]
		var bi: int = l[1]
		if j == _joints.get("shoulder_l") or j == _joints.get("shoulder_r"):
			_relax_clavicle(j, sk_inv)
		var jg := j.global_transform.orthonormalized()
		var jb := jg.basis
		var frac: float = l[3]
		if frac < 1.0:
			# Parte del giro de la espalda respecto a la pelvis
			var pq := (_joints["pelvis"] as Node3D).global_transform.orthonormalized().basis.get_rotation_quaternion()
			var rel := pq.inverse() * jb.get_rotation_quaternion()
			jb = Basis(pq * Quaternion.IDENTITY.slerp(rel, frac))
		var b: Basis = sk_rot * (jb * (l[2] as Basis))
		var origin := skeleton.get_bone_global_pose(bi).origin
		if bi == _pelvis_bone:
			origin = sk_inv * (jg * _pelvis_off)
		# Codo: la malla está esculpida con el codo algo doblado; más recto que ELBOW_MIN se "pasa"
		# (detrás del codo se hunde en vez de marcar el pico del hueso y el bíceps sale por delante).
		# Nunca se muestra más recto que eso: se dobla lo que falte alrededor del eje del codo.
		if j == _joints.get("elbow_l") or j == _joints.get("elbow_r"):
			var flex := j.rotation.x
			if flex < ELBOW_MIN:
				b = Basis((sk_rot * jb.x).normalized(), ELBOW_MIN - flex) * b
		var bt := Transform3D(b.orthonormalized(), origin)
		var thick: Vector3 = THICK.get(skeleton.get_bone_name(bi), Vector3.ONE)
		if thick != Vector3.ONE:
			bt.basis = bt.basis * Basis.from_scale(thick)     # más grueso sin cambiar la longitud
		if pro and skeleton.get_bone_name(bi) == "Head":
			bt.basis = bt.basis * Basis.from_scale(Vector3.ONE * CABEZA_PRO)      # el giro llega sin escala: aquí es donde la cabeza toma su tamaño
		skeleton.set_bone_global_pose(bi, bt)
	# Las piezas que cuelgan de un hueso engrosado (manos, pies) heredan el grosor: se compensa
	# (en el espacio del esqueleto: el pie mira hacia delante, no en el eje del gemelo)
	for bn in COMPENSATE:
		var ci := skeleton.find_bone(bn)
		if ci >= 0:
			var gp := skeleton.get_bone_global_pose(ci)
			skeleton.set_bone_global_pose(ci, Transform3D(gp.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * float(COMPENSATE[bn])), gp.origin))
	# Muñeca: la mano gira sobre el antebrazo lo que diga el BodyRig (palma plana en los apoyos)
	for sd in wrists:
		var wr: Node3D = wrists[sd]
		var wb := wr.basis
		if wb.is_equal_approx(Basis()):
			continue
		var hi := skeleton.find_bone("hand_" + sd)
		if hi < 0:
			continue
		var eb := (_joints["elbow_" + sd] as Node3D).global_basis.orthonormalized()
		var rs := sk_rot * (eb * wb.orthonormalized() * eb.inverse()) * sk_rot.inverse()
		var hp := skeleton.get_bone_global_pose(hi)
		var hb := rs * hp.basis
		# El giro relativo deja los dedos según cómo esté esculpida la mano: se corrige lo que falte
		# para que apunten hacia donde pide el BodyRig (en un apoyo, al frente y no hacia la otra mano)
		var aim: Array = wrist_aim.get(sd, [])
		var mi := skeleton.find_bone("middle_01_" + sd)
		if aim.size() == 2 and mi >= 0:
			var f := (hb * skeleton.get_bone_rest(mi).origin).normalized()
			var d := (sk_rot * (aim[0] as Vector3)).normalized()
			var ax := f.cross(d)
			if ax.length() > 0.001:
				var ang := minf(f.angle_to(d), AIM_MAX) * clampf(float(aim[1]), 0.0, 1.0)
				hb = Basis(ax.normalized(), ang) * hb
		skeleton.set_bone_global_pose(hi, Transform3D(hb, hp.origin))

	if mano_fija != Vector2.ZERO:
		_manos_fijas(sk_inv)
	if not suelo_manos.is_empty():
		_manos_suelo()
	if not hand_goals.is_empty():
		_hand_ik(sk_inv)
		if muneca_rueda and not suelo_manos.is_empty():
			_manos_ceden(sk_inv)
	if not media_planta.is_empty() or not suelo_pies.is_empty() or not _tob.is_empty() or tob_libre != 0.0:
		_tobillos()
	# Pie apoyado en una pared: la puntera (media planta) contra el muro, no el pie colgando
	for sd in foot_dirs.keys():
		var fi := skeleton.find_bone("foot_" + sd)
		var bi2 := skeleton.find_bone("ball_" + sd)
		if fi < 0 or bi2 < 0:
			continue
		var fp := skeleton.get_bone_global_pose(fi)
		var fv := (fp.basis * skeleton.get_bone_rest(bi2).origin).normalized()
		var want := (sk_inv.basis * (foot_dirs[sd] as Vector3)).normalized()
		var ax := fv.cross(want)
		if ax.length() > 0.001:
			skeleton.set_bone_global_pose(fi, Transform3D(Basis(ax.normalized(), fv.angle_to(want)) * fp.basis, fp.origin))
	if capa_w > 0.0 and capa != null:
		capa.aplica(skeleton, capa_t, capa_w, capa_suelo, capa_rumbo)
		if cuelga > 0.0: _brazo_cuelga("l", cuelga)
		_ancla_pies()
		if not capa_ancla.is_empty():
			_comprime(capa_w)
			_rodillas_fuera(capa_w * (1.0 - 0.6 * smoothstep(0.5, 1.0, capa_t)))
	_zancada_real()
	_brazos_corre()
	if nuevo and brazos == null:
		brazos = AtletaBrazos.new(skeleton)
	if brazos:
		brazos.aplica(get_process_delta_time())
	if not mano_salida.is_empty():                       # arrancada: una mano toca el suelo, por encima de la captura y del braceo
		var antes_g := hand_goals
		hand_goals = mano_salida
		_hand_ik(skeleton.global_transform.affine_inverse())
		hand_goals = antes_g
		mano_salida = {}
	if _limit_speed() and brazos and brazos.activo: brazos.aplica(0.0)      # el tope de giro los había vuelto a meter en las piernas
	if choque:
		if escalera: escalera.aplica(baja_escalera, get_process_delta_time())
		if subida: subida.aplica(sube_muro, get_process_delta_time())
		if muro: muro.aplica(muro_n, muro_p, muro_v, get_process_delta_time())
		if trepa: trepa.aplica(trepa_n, trepa_p, get_process_delta_time())
		choque.aplica(get_process_delta_time())
		choque.calma_codos(get_process_delta_time())
	var fijas := {}                       # manos y pies apoyados: el suavizado de transiciones no los mueve
	for sd: String in ["l", "r"]:
		if hand_goals.has(sd) or manos_fin.has(sd) or wrist_aim.has(sd) or apoyo_plano.has(sd): fijas[sd] = true
		if not pies_fin.is_empty(): fijas["p" + sd] = true
	var apoyado := se_desliza or not pies_fin.is_empty() or not _sale.is_empty()      # escalando o deslizando la postura ya sale resuelta
	if not manos_fin.is_empty():      # escalando: los brazos se resuelven los últimos, nada los mueve después
		hand_goals = manos_fin
		manos_fin = {}
		_hand_ik(skeleton.global_transform.affine_inverse())
		for sd: String in dedos_canto:
			_tope_muneca(sd)
			_dedos_canto(sd, dedos_canto[sd][0], dedos_canto[sd][1])
	dedos_canto = {}
	if not pies_fin.is_empty():
		_pies_ik(skeleton.global_transform.affine_inverse(), get_process_delta_time())
		pies_fin = {}
		_sale = {}
		for bn in SALE:                       # postura con la que se sale de la escalada
			var b := skeleton.find_bone(bn)
			_sale[b] = skeleton.get_bone_pose_rotation(b)
		_sale_t = 0.0
	else: _tob_fin = {}
	if pies_fin.is_empty() and _tob_fin.is_empty() and not _sale.is_empty():                # y de ahí a correr o caer, sin tirón
		_sale_t += get_process_delta_time()
		var u := smoothstep(0.0, 0.26, _sale_t)
		for b in _sale:
			skeleton.set_bone_pose_rotation(b, (_sale[b] as Quaternion).slerp(skeleton.get_bone_pose_rotation(b), u))
		if u >= 1.0: _sale = {}
	if barra_fija and not hand_goals.is_empty(): _acerca_barra()
	if barra_fija and not hand_goals.is_empty():      # colgado de una barra: las capas de arriba mueven el brazo, la mano no se suelta
		_hand_ik(skeleton.global_transform.affine_inverse())
		for sd in hand_goals:                          # la punta del codo, hacia donde dobla
			var mano := skeleton.find_bone("hand_" + sd)
			var mp := skeleton.get_bone_global_pose(mano)
			_alinea_codo(sd)
			skeleton.set_bone_global_pose(mano, mp)
	barra_fija = false
	if _corre > 0.01 and hand_goals.is_empty() and mano_roza.is_empty(): _mano_corre()
	_munecas()
	_reparte_hombros()
	zancada = 0.0
	_une_posturas(get_process_delta_time())
	if nuevo:
		if fluidez == null: fluidez = AtletaFluidez.new(skeleton)
		fluidez.prisa = prisa
		fluidez.aplica(jugador, apoyado or en_vuelta or calma > 0.0 or not limit_enabled, get_process_delta_time(), fijas)
	if subida and sube_muro and subida.w > 0.0: _tras_subir = 0.0 if sube_muro.act else 0.35      # la primera zancada encima del muro
	else: _tras_subir = maxf(_tras_subir - get_process_delta_time(), 0.0)
	_clava_pies(get_process_delta_time())
	if rueda and choque: _asienta_rueda()
	else: _pisa_r = {}; _alza_w = 0.0
	if (maxf(zanc_w, capa_w) > 0.0 or heroe_sube or pivotando or recien or _tras_subir > 0.0) and suelo_y > -INF and choque: _piernas_vivas(1.0)
	_pies_sin_tiron(get_process_delta_time())
	heroe_sube = false
	pivotando = false
	_brazos_sin_tiron(get_process_delta_time())
	_planta_mano()
	if not canto.is_empty() and nuevo:
		if pasa_canto == null: pasa_canto = AtletaCanto.new(skeleton)
		pasa_canto.aplica(canto, get_process_delta_time())
	_bascula(get_process_delta_time())
	# Una escena le ha pedido actuar (hablar, reaccionar, esquivar...): la captura manda la ÚLTIMA. Aplicada antes, el
	# braceo de carrera, el apoyo de pies y los suavizados del juego le retorcían las muñecas y le hundían los pies.
	if acto != null and acto.activa():
		if _acto_cuadro != Engine.get_process_frames():
			_acto_cuadro = Engine.get_process_frames()
			acto.avanza(get_process_delta_time())
		acto.aplica(skeleton)
		pule_acto()
	# Proporciones cartoon: cabeza y manos algo mayores (el cuerpo no cambia)
	for bn in CARTOON_SCALE:
		var bi := skeleton.find_bone(bn)
		if bi >= 0:
			var gp := skeleton.get_bone_global_pose(bi)
			skeleton.set_bone_global_pose(bi, Transform3D(gp.basis * Basis.from_scale(Vector3.ONE * float(CARTOON_SCALE[bn])), gp.origin))

## Dedos agarrados a un canto: la primera falange sube desde el nudillo, las otras dos se doblan encima de la piedra y el
## pulgar se apoya en el frente, al lado del índice. `n` = hacia fuera de la pared.
var dedos_canto := {}                   # lado -> [normal de la pared, cuánto 0-1]
func _dedos_canto(sd: String, n: Vector3, w: float) -> void:
	var inv := skeleton.global_transform.affine_inverse().basis.orthonormalized()
	var up := (inv * Vector3.UP).normalized()
	var fuera := (inv * n).normalized()
	var va := [(up * 0.86 - fuera * 0.50).normalized(), (-fuera - up * 0.06).normalized(), (-fuera * 0.90 - up * 0.42).normalized()]
	for d in FINGERS:
		for k in 3:
			_apunta_hueso("%s_0%d_%s" % [d, k + 1, sd], "%s_0%d_%s" % [d, k + 2, sd], va[k], w)
	var hacia := (skeleton.get_bone_global_pose(skeleton.find_bone("index_01_" + sd)).origin - skeleton.get_bone_global_pose(skeleton.find_bone("thumb_01_" + sd)).origin).normalized()
	_apunta_hueso("thumb_01_" + sd, "thumb_02_" + sd, (hacia * 0.6 + up * 0.6 + fuera * 0.10).normalized(), w * 0.8)
	_apunta_hueso("thumb_02_" + sd, "thumb_03_" + sd, (hacia * 0.5 + up * 0.8).normalized(), w * 0.8)

func _apunta_hueso(b: String, sigue: String, dir: Vector3, w: float) -> void:
	var i := skeleton.find_bone(b)
	if i < 0: return
	var t := skeleton.get_bone_global_pose(i)
	var j := skeleton.find_bone(sigue)
	var v: Vector3
	if j >= 0: v = skeleton.get_bone_global_pose(j).origin - t.origin
	else:                                        # última falange: sigue la línea que trae la mano de fábrica
		var pa := skeleton.get_bone_parent(i)
		var r := skeleton.get_bone_global_rest(i)
		v = t.basis.orthonormalized() * (r.basis.orthonormalized().inverse() * (r.origin - skeleton.get_bone_global_rest(pa).origin))
	if v.length() < 0.0001: return
	var eje := v.normalized().cross(dir)
	if eje.length() < 0.0001: return
	t.basis = Basis(eje.normalized(), v.angle_to(dir) * w) * t.basis
	skeleton.set_bone_global_pose(i, t)

## Tras aplicar una captura de actuación: las capturas traen el giro de la mano tal cual, y todo lo que la mano rueda
## respecto al antebrazo (palma arriba / palma abajo) caía en la muñeca, que se retorcía como un trapo (medido: hasta 180°).
## Ese giro es del antebrazo: se le pasa a él (la mano no cambia en el mundo), la muñeca se queda con lo que dobla una
## muñeca, y los huesos correctores del hombro se recolocan con el brazo nuevo.
const ACTO_ANTEBRAZO := 0.82               # parte del giro que hace el antebrazo
const ACTO_MUNECA_GIRO := 0.30             # rad que como mucho rueda la muñeca sola
## LAS MANOS NO ENTRAN EN EL CUERPO. Las capturas vienen de otro cuerpo (más delgado o más ancho que el nuestro): al
## cruzar los brazos, tocarse la cara o apoyar la mano en la cadera, la mano acababa dentro del pecho o del muslo. Se mide
## la muñeca, la palma, la punta de los dedos y el codo contra el tronco, la cabeza y los muslos, y lo que entre se saca
## hasta la piel recolocando el brazo entero (hombro y codo), no la mano sola.
const CUERPO_ANCHO := 0.168        # medio ancho del tronco, m
const CUERPO_FONDO := 0.122        # medio fondo
const CUERPO_CABEZA := 0.112
const CUERPO_MUSLO := 0.082
const CUERPO_MANO := 0.022         # medio grosor de la mano
func _fuera_del_cuerpo(p: Vector3, margen: float, vol: Array) -> Vector3:
	var saca := Vector3.ZERO
	for v: Array in vol:
		var a: Vector3 = v[0]
		var b: Vector3 = v[1]
		var ab := b - a
		var t := clampf((p + saca - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p + saca - (a + ab * t)
		if v.size() > 3:                       # tronco: más ancho que hondo
			var lat: Vector3 = v[3]
			var eje := ab.normalized()
			var fon := eje.cross(lat).normalized()
			var x := d.dot(lat) / (float(v[2]) + margen)
			var z := d.dot(fon) / (float(v[4]) + margen)
			var n := sqrt(x * x + z * z)
			if n < 1.0 and absf(d.dot(eje)) < 0.02:
				if n < 0.05: saca += fon * (float(v[4]) + margen)
				else: saca += (lat * d.dot(lat) + fon * d.dot(fon)) * (1.0 / n - 1.0)
		else:
			var r := float(v[2]) + margen
			var l := d.length()
			if l < r and l > 0.001: saca += d / l * (r - l)
	return saca

func _manos_fuera() -> void:
	var pe := skeleton.find_bone("pelvis")
	var s3 := skeleton.find_bone("spine_03")
	var ne := skeleton.find_bone("neck_01")
	var ca := skeleton.find_bone("Head")
	if pe < 0 or s3 < 0 or ne < 0 or ca < 0: return
	if choque == null: choque = AtletaChoque.new(self)
	var pg := skeleton.get_bone_global_pose(pe)
	var lat := (skeleton.get_bone_global_pose(s3).basis.orthonormalized() * skeleton.get_bone_global_rest(s3).basis.orthonormalized().inverse() * Vector3.RIGHT).normalized()
	var cg := skeleton.get_bone_global_pose(ca)
	var cabeza := cg.origin + (cg.basis.orthonormalized() * skeleton.get_bone_global_rest(ca).basis.orthonormalized().inverse() * Vector3.UP) * 0.09
	var pecho := skeleton.get_bone_global_pose(ne).origin
	var vol: Array = [[pg.origin - (pecho - pg.origin).normalized() * 0.06, pecho, CUERPO_ANCHO, lat, CUERPO_FONDO], [cabeza, cabeza + Vector3(0, 0.001, 0), CUERPO_CABEZA]]
	for s2: String in ["l", "r"]:
		vol.append([skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + s2)).origin, skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + s2)).origin, CUERPO_MUSLO])
	for sd: String in ["l", "r"]:
		var hi := skeleton.find_bone("hand_" + sd)
		var ei := skeleton.find_bone("lowerarm_" + sd)
		var mi := skeleton.find_bone("middle_01_" + sd)
		var di := skeleton.find_bone("middle_03_" + sd)
		if hi < 0 or ei < 0: continue
		var solo: Array = vol.filter(func(v: Array) -> bool: return true)
		for paso in 2:
			var hg := skeleton.get_bone_global_pose(hi)
			var saca := _fuera_del_cuerpo(hg.origin, CUERPO_MANO + 0.008, solo)
			if mi >= 0: 
				var s2 := _fuera_del_cuerpo(skeleton.get_bone_global_pose(mi).origin + saca, CUERPO_MANO, solo)
				saca += s2
			if di >= 0: saca += _fuera_del_cuerpo(skeleton.get_bone_global_pose(di).origin + saca, 0.012, solo) * 0.7
			var codo := skeleton.get_bone_global_pose(ei).origin
			var saca_codo := _fuera_del_cuerpo(codo, 0.045, [vol[0]])
			if saca.length() < 0.0015 and saca_codo.length() < 0.0015: break
			choque._ik("upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, hg.origin + saca, codo + saca_codo * 3.0)
			skeleton.set_bone_global_pose(hi, Transform3D(hg.basis, skeleton.get_bone_global_pose(hi).origin))

## Las clavículas de las capturas vienen con ruido (los marcadores del hombro resbalan sobre la ropa) y el trapecio sube y
## baja solo. Aquí la clavícula se queda cerca de su reposo y el brazo conserva su orientación: el gesto lo hace el brazo.
const CLAVICULA_PARTE := 0.30              # parte del giro de la captura que se le deja
const CLAVICULA_TOPE := 0.11               # ~6° como mucho, salvo en los gestos que son de hombros
func _calma_claviculas() -> void:
	var de_hombros := acto != null and (acto.id.contains("encoge") or acto.id.contains("shrug"))
	for sd: String in ["l", "r"]:
		var ci := skeleton.find_bone("clavicle_" + sd)
		var ui := skeleton.find_bone("upperarm_" + sd)
		if ci < 0 or ui < 0: continue
		var reposo := skeleton.get_bone_rest(ci).basis.get_rotation_quaternion()
		var d := skeleton.get_bone_pose_rotation(ci) * reposo.inverse()
		if d.w < 0.0: d = -d
		var ang := 2.0 * acos(clampf(d.w, -1.0, 1.0))
		if ang < 0.01: continue
		var deja := minf(ang * (0.85 if de_hombros else CLAVICULA_PARTE), 0.42 if de_hombros else CLAVICULA_TOPE)
		var brazo := skeleton.get_bone_global_pose(ui).basis
		skeleton.set_bone_pose_rotation(ci, Quaternion.IDENTITY.slerp(d, deja / ang) * reposo)
		skeleton.set_bone_global_pose(ui, Transform3D(brazo, skeleton.get_bone_global_pose(ui).origin))

var _dedos_vivos := {}                 # lado -> [dónde estaba la mano, cuánto se ha abierto, reloj]
func _dedos_de_acto(sd: String, dt: float) -> Array:
	var p := skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
	var e: Array = _dedos_vivos.get(sd, [p, 0.0, 0.0 if sd == "l" else 3.7])
	var v := (p - (e[0] as Vector3)).length() / maxf(dt, 0.001)
	if v > 6.0: v = 0.0                                                       # cambio de clip o de sitio: no es un gesto
	var quiere := smoothstep(0.15, 0.85, v)
	if mirada != null and mirada.habla.habla(): quiere = maxf(quiere, 0.7 * mirada.habla.acento)      # en la sílaba fuerte la mano se abre, como al recalcar
	var abre := lerpf(float(e[1]), quiere, 1.0 - exp(-(10.0 if quiere > float(e[1]) else 1.6) * dt))      # se abre deprisa, se recoge despacio
	var t := float(e[2]) + dt
	_dedos_vivos[sd] = [p, abre, t]
	var base := [0.15, 0.21, 0.26, 0.31, 0.11]                               # índice, corazón, anular, meñique, pulgar: la mano relajada cae en escalera
	var dedos := []
	for k in 5:
		var vive := 0.045 * sin(t * (0.61 + 0.13 * k) + k * 1.9) + 0.020 * sin(t * 1.7 + k)
		dedos.append(clampf((float(base[k]) + vive) * (1.0 - 0.70 * pow(abre, 0.75 + 0.18 * k)), 0.015, 0.9))      # el índice se estira antes; el meñique, el último
	if _senala_w > 0.01 and sd == senala_lado:                              # señalando: índice recto, los demás recogidos, el pulgar encima
		var pose := [0.02, 0.78, 0.82, 0.84, 0.55]
		for k in 5: dedos[k] = lerpf(float(dedos[k]), float(pose[k]), _senala_w)
	return dedos

## Señalar: en la biblioteca de capturas no hay ningún gesto de señalar de verdad, así que el brazo se lleva aquí hacia el
## punto del mundo que diga la escena (`senala_a`), con el índice estirado. Vale encima de cualquier gesto de pie.
var senala_a = null                        # Vector3 del mundo, o null = no señala
var senala_lado := "r"
var _senala_w := 0.0
var _senala_p := Vector3.ZERO
func _senala(dt: float) -> void:
	if senala_a != null: _senala_p = senala_a
	var quiere := 1.0 if senala_a != null else 0.0
	_senala_w = lerpf(_senala_w, quiere, 1.0 - exp(-dt * (5.5 if quiere > _senala_w else 3.5)))
	if _senala_w < 0.01: return
	var ui := skeleton.find_bone("upperarm_" + senala_lado)
	var li := skeleton.find_bone("lowerarm_" + senala_lado)
	var hi := skeleton.find_bone("hand_" + senala_lado)
	var mi := skeleton.find_bone("middle_01_" + senala_lado)
	if ui < 0 or li < 0 or hi < 0: return
	var w := smoothstep(0.0, 1.0, _senala_w)
	var meta := skeleton.global_transform.affine_inverse() * _senala_p
	var u := skeleton.get_bone_global_pose(ui)
	var dir := (meta - u.origin).normalized()
	dir = (dir + Vector3.DOWN * 0.10).normalized()                             # el brazo queda un poco por debajo de la línea del ojo
	var l := skeleton.get_bone_global_pose(li)
	var q := Quaternion((l.origin - u.origin).normalized(), dir)
	skeleton.set_bone_global_pose(ui, Transform3D(Basis(Quaternion.IDENTITY.slerp(q, w)) * u.basis, u.origin))
	l = skeleton.get_bone_global_pose(li)
	var h := skeleton.get_bone_global_pose(hi)
	q = Quaternion((h.origin - l.origin).normalized(), (dir + Vector3.UP * 0.12).normalized())      # el codo no llega a bloquearse
	skeleton.set_bone_global_pose(li, Transform3D(Basis(Quaternion.IDENTITY.slerp(q, w)) * l.basis, l.origin))
	if mi >= 0:
		h = skeleton.get_bone_global_pose(hi)
		var m := skeleton.get_bone_global_pose(mi)
		q = Quaternion((m.origin - h.origin).normalized(), (meta - h.origin).normalized())
		skeleton.set_bone_global_pose(hi, Transform3D(Basis(Quaternion.IDENTITY.slerp(q, w)) * h.basis, h.origin))
	# La palma mira al suelo (un poco hacia dentro), como al señalar de verdad: sin esto el brazo llegaba retorcido, palma arriba.
	# El giro se reparte entre brazo, antebrazo y muñeca para que ninguna articulación lo cargue entera.
	var ii := skeleton.find_bone("index_01_" + senala_lado)
	var pi_ := skeleton.find_bone("pinky_01_" + senala_lado)
	if mi < 0 or ii < 0 or pi_ < 0: return
	var rf := _reposo_global(mi).origin - _reposo_global(hi).origin
	var signo := signf(rf.cross(_reposo_global(pi_).origin - _reposo_global(ii).origin).dot(Vector3.DOWN))      # en reposo la palma mira abajo
	if signo == 0.0: signo = 1.0
	for parte: Array in [[ui, 0.40], [li, 0.42], [hi, 0.18]]:
		h = skeleton.get_bone_global_pose(hi)
		var eje := (h.origin - skeleton.get_bone_global_pose(ui).origin).normalized()
		var f := skeleton.get_bone_global_pose(mi).origin - h.origin
		var n := f.cross(skeleton.get_bone_global_pose(pi_).origin - skeleton.get_bone_global_pose(ii).origin) * signo
		n = (n - eje * n.dot(eje)).normalized()
		var dentro := Vector3.RIGHT * (1.0 if senala_lado == "r" else -1.0) * -0.25
		var quiero := Vector3.DOWN + dentro
		quiero = (quiero - eje * quiero.dot(eje)).normalized()
		if n.length() < 0.5 or quiero.length() < 0.5: return
		var ang := n.signed_angle_to(quiero, eje)
		var b0 := skeleton.get_bone_global_pose(parte[0])
		var resto := 1.0 if parte[0] == hi else float(parte[1]) / (1.0 if parte[0] == ui else 0.60)
		skeleton.set_bone_global_pose(parte[0], Transform3D(Basis(eje, ang * resto * w) * b0.basis, b0.origin))

## La cabeza de las capturas cabecea y se ladea más de lo que una persona hace hablando de pie: aquí se le deja una parte y un
## tope respecto al pecho, repartido entre cuello y cabeza. Los gestos que son de cabeza (asentir, reverencia, mirar) no se tocan.
const CABEZA_PARTE := 0.72
const CABEZA_TOPE := 0.40                  # ~23° respecto al pecho
func _calma_cabeza() -> void:
	if acto == null: return
	for k: String in ["nod", "bow", "reverencia", "mira", "look", "asiente", "yes", "reject", "pray", "kneel", "tumba", "duerme", "suelo", "roll", "flip", "swim", "crawl", "sit", "lay"]:
		if acto.id.contains(k): return
	var pi := skeleton.find_bone("spine_03")
	var ni := skeleton.find_bone("neck_01")
	var ci := skeleton.find_bone("Head")
	if pi < 0 or ni < 0 or ci < 0: return
	var pecho := skeleton.get_bone_global_pose(pi).basis.orthonormalized()
	var cab := skeleton.get_bone_global_pose(ci)
	var rel0 := skeleton.get_bone_global_rest(pi).basis.orthonormalized().inverse() * skeleton.get_bone_global_rest(ci).basis.orthonormalized()
	var d := (pecho.inverse() * cab.basis.orthonormalized() * rel0.inverse()).get_rotation_quaternion()
	if d.w < 0.0: d = -d
	var ang := 2.0 * acos(clampf(d.w, -1.0, 1.0))
	if ang < 0.05: return
	var f := minf(ang * CABEZA_PARTE, CABEZA_TOPE) / ang
	var rn := skeleton.get_bone_rest(ni).basis.get_rotation_quaternion()
	var dn := skeleton.get_bone_pose_rotation(ni) * rn.inverse()
	skeleton.set_bone_pose_rotation(ni, Quaternion.IDENTITY.slerp(dn, f) * rn)
	var esc := cab.basis.get_scale()
	skeleton.set_bone_global_pose(ci, Transform3D(pecho * Basis(Quaternion.IDENTITY.slerp(d, f)) * rel0 * Basis.from_scale(esc), skeleton.get_bone_global_pose(ci).origin))

## Dedos de la actuación puestos directamente (el compañero no pasa por sync: copia tus huesos y luego actúa)
func _dedos_acto_pon() -> void:
	_dedos_lista()
	var dt := get_process_delta_time()
	var d := {"l": _dedos_de_acto("l", dt), "r": _dedos_de_acto("r", dt)}
	for fb in _finger_bones:
		var sd := "r" if fb[4] else "l"
		var qd: int = {"index": 0, "middle": 1, "ring": 2, "pinky": 3, "thumb": 4}.get(String(skeleton.get_bone_name(fb[0])).get_slice("_", 0), 1)
		var g := float(d[sd][qd])
		var junta: Quaternion = _junta_dedo(fb[0]) if nuevo else Quaternion.IDENTITY
		var suelta := (1.0 - smoothstep(0.5, 0.9, g)) * (1.0 - 0.50 * float((_dedos_vivos[sd] as Array)[1]))
		skeleton.set_bone_pose_rotation(fb[0], Quaternion.IDENTITY.slerp(junta, suelta) * (fb[1] as Quaternion) * Quaternion(Vector3.RIGHT, FINGER_SIGN * float(fb[2]) * g))

## Las capturas vienen de gente más baja de piernas: puestas en este cuerpo, de pie quedaban con las rodillas dobladas 20-45°
## (agachados). De pie y con los dos pies en el suelo se sube la cadera hasta dejar la rodilla casi recta y se vuelven a
## llevar los tobillos a donde estaban. Agachados, sentados, andando o con un pie en el aire no se toca.
const RODILLA_DE_PIE := 0.16               # ~9°: lo que dobla una pierna relajada
const RODILLA_PARTE := 0.30                # parte de lo que sobra que se deja
var _estira := 0.0
func _estira_piernas() -> void:
	if acto == null: return
	for k: String in ["andando", "walk", "run", "corre", "jog", "anda", "crawl", "sneak", "sigilo", "roll", "flip", "salta", "jump", "kick", "patada"]:
		if acto.id.contains(k): return
	var arriba := (skeleton.global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var pi := skeleton.find_bone("pelvis")
	var hu := {}
	var sube := 9.0
	var w := 1.0
	var alto := []
	for sd: String in ["l", "r"]:
		var ui := skeleton.find_bone("thigh_" + sd)
		var li := skeleton.find_bone("calf_" + sd)
		var fi := skeleton.find_bone("foot_" + sd)
		if pi < 0 or ui < 0 or li < 0 or fi < 0: return
		var u := skeleton.get_bone_global_pose(ui)
		var l := skeleton.get_bone_global_pose(li)
		var f := skeleton.get_bone_global_pose(fi)
		var a := u.origin.distance_to(l.origin)
		var b := l.origin.distance_to(f.origin)
		if a < 0.01 or b < 0.01: return
		var flex := (l.origin - u.origin).angle_to(f.origin - l.origin)
		w *= 1.0 - smoothstep(0.85, 1.25, flex)                                 # agachado o sentado: es la postura, no un fallo
		var quiere := minf(flex, RODILLA_DE_PIE + maxf(flex - RODILLA_DE_PIE, 0.0) * RODILLA_PARTE)
		var d := sqrt(a * a + b * b + 2.0 * a * b * cos(quiere))
		var v := u.origin - f.origin
		var vy := v.dot(arriba)
		var raiz := d * d - (v.length_squared() - vy * vy)
		sube = minf(sube, (sqrt(raiz) - vy) if raiz > 0.0 else 0.0)
		alto.append(f.origin.dot(arriba))
		hu[sd] = [ui, li, fi, u, l, f, a, b]
	w *= 1.0 - smoothstep(0.05, 0.11, absf(float(alto[0]) - float(alto[1])))      # un pie en el aire: está dando un paso
	_estira = lerpf(_estira, clampf(sube, 0.0, 0.20) * w, 1.0 - exp(-get_process_delta_time() * 9.0))
	if _estira < 0.0015: return
	var p := skeleton.get_bone_global_pose(pi)
	skeleton.set_bone_global_pose(pi, Transform3D(p.basis, p.origin + arriba * _estira))
	for sd: String in hu:
		var h: Array = hu[sd]
		var u: Transform3D = h[3]
		var f: Transform3D = h[5]
		var a: float = h[6]
		var b: float = h[7]
		var ca := u.origin + arriba * _estira
		var v := f.origin - ca
		var dir := v.normalized()
		var d := clampf(v.length(), absf(a - b) + 0.02, (a + b) * 0.999)
		var polo := (h[4] as Transform3D).origin - u.origin
		polo = polo - dir * polo.dot(dir)
		if polo.length() < 0.003: polo = skeleton.get_bone_global_pose(pi).basis.z
		polo = (polo - dir * polo.dot(dir)).normalized()
		var co := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
		var rod := ca + dir * (a * co) + polo * (a * sqrt(maxf(1.0 - co * co, 0.0)))
		var esc_u := u.basis.get_scale()
		var gu := Basis(Quaternion(((h[4] as Transform3D).origin - u.origin).normalized(), (rod - ca).normalized())) * u.basis.orthonormalized()
		skeleton.set_bone_global_pose(h[0], Transform3D(gu * Basis.from_scale(esc_u), ca))
		var l2 := skeleton.get_bone_global_pose(h[1])
		var f2 := skeleton.get_bone_global_pose(h[2])
		var esc_l := l2.basis.get_scale()
		var gl := Basis(Quaternion((f2.origin - l2.origin).normalized(), (f.origin - l2.origin).normalized())) * l2.basis.orthonormalized()
		skeleton.set_bone_global_pose(h[1], Transform3D(gl * Basis.from_scale(esc_l), l2.origin))
		skeleton.set_bone_global_pose(h[2], Transform3D(f.basis, skeleton.get_bone_global_pose(h[2]).origin))

func pule_acto(con_dedos := false) -> void:
	if skeleton == null: return
	_senala(get_process_delta_time())
	if con_dedos: _dedos_acto_pon()
	_estira_piernas()
	_calma_claviculas()
	_calma_cabeza()
	_manos_fuera()
	for sd: String in ["l", "r"]:
		var li := skeleton.find_bone("lowerarm_" + sd)
		var hi := skeleton.find_bone("hand_" + sd)
		if li < 0 or hi < 0: continue
		var l := skeleton.get_bone_global_pose(li)
		var h := skeleton.get_bone_global_pose(hi)
		var eje := h.origin - l.origin
		if eje.length() < 0.0001: continue
		eje = eje.normalized()
		var esc_l := l.basis.get_scale()
		var esc_h := h.basis.get_scale()
		var lb := l.basis.orthonormalized()
		var hb := h.basis.orthonormalized()
		var recta := lb * skeleton.get_bone_rest(hi).basis.orthonormalized()      # la mano si siguiera al antebrazo sin más
		var d := (hb * recta.inverse()).get_rotation_quaternion()
		if d.w < 0.0: d = -d
		var giro := wrapf(2.0 * atan2(eje.dot(Vector3(d.x, d.y, d.z)), d.w), -PI, PI)      # lo que rueda la mano sobre el eje del antebrazo
		# Cerca de media vuelta el camino corto cambia de lado de un fotograma a otro. Para que no dé un latigazo, a partir de
		# ~117° lo que gira el antebrazo (y lo que se le deja a la muñeca) baja hasta cero en la media vuelta: por los dos lados
		# llega al mismo sitio, sin memoria de por dónde venía (con memoria se quedaba retorcido una vuelta entera).
		var lim_m := ACTO_MUNECA_GIRO
		var para_ante := giro * ACTO_ANTEBRAZO
		if absf(giro) <= ACTO_GIRO_TOPE:
			var resto := giro - para_ante
			if absf(resto) > ACTO_MUNECA_GIRO: para_ante = giro - signf(resto) * ACTO_MUNECA_GIRO
			para_ante = clampf(para_ante, -1.75, 1.75)                          # un antebrazo no da más de unos 100° a cada lado
		else:
			var k := (PI - absf(giro)) / (PI - ACTO_GIRO_TOPE)
			para_ante = signf(giro) * 1.75 * k
			lim_m = ACTO_MUNECA_GIRO * k
		lb = Basis(eje, para_ante) * lb
		skeleton.set_bone_global_pose(li, Transform3D(lb * Basis.from_scale(esc_l), l.origin))
		var sobra := giro - para_ante                                           # si aún pide más, la mano cede: no hay muñeca que ruede 90°
		if absf(sobra) > lim_m: hb = Basis(eje, -(sobra - signf(sobra) * lim_m)) * hb
		skeleton.set_bone_global_pose(hi, Transform3D(hb * Basis.from_scale(esc_h), h.origin))
		if skeleton.find_bone("middle_01_" + sd) >= 0: _tope_muneca(sd)
	_reparte_hombros()
const ACTO_GIRO_TOPE := 2.05

## La muñeca no dobla más que la de una persona: si hace falta, la mano se endereza hacia el antebrazo.
const MUNECA_TOPE := 1.13                  # ~65°
func _tope_muneca(sd: String) -> void:
	var hi := skeleton.find_bone("hand_" + sd)
	var h := skeleton.get_bone_global_pose(hi)
	var ante := (h.origin - skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin).normalized()
	var f := (skeleton.get_bone_global_pose(skeleton.find_bone("middle_01_" + sd)).origin - h.origin).normalized()
	var a := f.angle_to(ante)
	if a <= MUNECA_TOPE: return
	var eje := f.cross(ante)
	if eje.length() < 0.001: return
	h.basis = Basis(eje.normalized(), a - MUNECA_TOPE) * h.basis
	skeleton.set_bone_global_pose(hi, h)

## Al pasar de un movimiento a otro (correr por la pared, agarrarse, colgarse, trepar) el cuerpo sale de la postura del
## fotograma anterior y llega a la nueva en un instante, nunca de golpe.
const UNE_T := 0.18
var une_t := 9.0
var une_dura := UNE_T
var _une_de := {}
var _une_ult := {}
var _une_pel := Transform3D()              # cadera respecto al jugador, para que tampoco salte el cuerpo entero
var _une_pel_ult := Transform3D()
func une(dura := UNE_T) -> void:
	if _une_ult.is_empty(): return
	une_t = 0.0
	une_dura = dura
	_une_de = _une_ult.duplicate()
	_une_pel = _une_pel_ult
	une_rumbo = Vector3.ZERO
	_une_pasa = ""
	une_cae = ""
## El punto de referencia del jugador ha cambiado de sitio (de los pies a la cadera al soltarse de la barra) y el cuerpo no.
func reubica(v: Vector3) -> void:
	_une_pel_ult.origin -= v
	if inercia: inercia._jug += v
## Al unir con una zancada que pide delante el pie que viene detrás: ese pie da un paso de carrera (rodilla arriba), no se arrastra
var une_rumbo := Vector3.ZERO
var une_delante := "r"                 # el pie que tiene que quedar delante
var _une_pasa := ""
var une_cae := ""                       # pierna que recibe una caída: ella y la cadera no se suavizan (se pararían en el aire)
var _une_pies := Vector3.ZERO           # del pie izquierdo al derecho, en el último fotograma
func _entre_pies() -> Vector3:
	return skeleton.global_basis * (skeleton.get_bone_global_pose(skeleton.find_bone("foot_r")).origin - skeleton.get_bone_global_pose(skeleton.find_bone("foot_l")).origin)
const BRAZO_FUERA := 0.33
## El brazo que va de detrás a delante (o al revés) pasa colgando junto a la cadera, repartido por todo el paso
func _bracea_al_unir(u: float) -> void:
	var inv := skeleton.global_basis.orthonormalized().inverse()
	var k := 0.75 * sin(PI * clampf(u, 0.0, 1.0))
	for sd: String in ["l", "r"]:
		var b := skeleton.find_bone("upperarm_" + sd)
		var g := skeleton.get_bone_global_pose(b)
		var de := (skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin - g.origin).normalized()
		var lado := (g.origin - skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + ("r" if sd == "l" else "l"))).origin).normalized()
		var a := (inv * Vector3.DOWN + lado * 0.25).normalized()
		if de.dot(a) < -0.98: continue
		skeleton.set_bone_global_pose(b, Transform3D(Basis(Quaternion().slerp(Quaternion(de, a), k)) * g.basis, g.origin))
		# por fuera de la cadera, no por dentro de la camiseta
		var cad := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd)).origin
		var cad2 := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + ("r" if sd == "l" else "l"))).origin
		var fuera := (cad - cad2).normalized()
		var mano := skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
		var falta := BRAZO_FUERA * smoothstep(0.0, 0.25, u) * smoothstep(1.0, 0.6, u) - (mano - (cad + cad2) * 0.5).dot(fuera)
		if falta <= 0.0: continue
		g = skeleton.get_bone_global_pose(b)
		var br := mano - g.origin
		var eje := br.cross(fuera)
		if eje.length() < 0.05: continue
		skeleton.set_bone_global_pose(b, Transform3D(Basis(eje.normalized(), minf(falta / br.length(), 0.9)) * g.basis, g.origin))
func _paso_al_unir(u: float) -> void:
	var lat := (skeleton.global_basis.orthonormalized().inverse() * Vector3.DOWN.cross(une_rumbo)).normalized()
	var k := sin(PI * clampf(u, 0.0, 1.0))
	for par in [["thigh_", 0.5], ["calf_", -1.25]]:
		var b := skeleton.find_bone(par[0] + _une_pasa)
		var g := skeleton.get_bone_global_pose(b)
		skeleton.set_bone_global_pose(b, Transform3D(Basis(lat, par[1] * k) * g.basis, g.origin))
func _une_posturas(dt: float) -> void:
	if une_t < une_dura:
		if une_t <= 0.0 and une_rumbo != Vector3.ZERO:
			if _une_pies.dot(une_rumbo) * (1.0 if une_delante == "r" else -1.0) < -0.15: _une_pasa = une_delante
		une_t += dt
		var u := smoothstep(0.0, une_dura, une_t)
		var g := skeleton.global_transform
		var ahora := g * skeleton.get_bone_global_pose(_pelvis_bone)
		var esc := ahora.basis.get_scale()
		var q := _une_pel.basis.get_rotation_quaternion().slerp(ahora.basis.get_rotation_quaternion(), u)
		if une_cae == "": skeleton.set_bone_global_pose(_pelvis_bone, g.affine_inverse() * Transform3D(Basis(q) * Basis.from_scale(esc), (_une_pel.origin + jugador).lerp(ahora.origin, u)))
		for b: int in _une_de:
			if une_cae != "" and skeleton.get_bone_name(b) in ["thigh_" + une_cae, "calf_" + une_cae, "foot_" + une_cae]: continue
			if not _tob_fin.is_empty() and skeleton.get_bone_name(b).begins_with("foot"): continue      # escalando lo lleva el tobillo
			var de_medio := une_rumbo != Vector3.ZERO and not skeleton.get_bone_name(b).get_slice("_", 0) in ["thigh", "calf", "foot"]
			skeleton.set_bone_pose_rotation(b, (_une_de[b] as Quaternion).slerp(skeleton.get_bone_pose_rotation(b), une_t / une_dura if de_medio else u))
		if une_rumbo != Vector3.ZERO: _bracea_al_unir(une_t / une_dura)
		if _une_pasa != "": _paso_al_unir(une_t / une_dura)
	_une_pel_ult = skeleton.global_transform * skeleton.get_bone_global_pose(_pelvis_bone)
	_une_pel_ult.origin -= jugador
	_une_pies = _entre_pies()
	for bn in SALE + ["spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01", "head"]:
		var b := skeleton.find_bone(bn)
		if b >= 0: _une_ult[b] = skeleton.get_bone_pose_rotation(b)

## Incorporándose doblado hacia delante: el brazo cae por delante del pecho, no se queda pegado a la espalda.
var cuelga := 0.0
func _brazo_cuelga(sd: String, w: float) -> void:
	var b := skeleton.find_bone("upperarm_" + sd)
	var e := skeleton.find_bone("lowerarm_" + sd)
	var inv := skeleton.global_transform.affine_inverse().basis.orthonormalized()
	var g := skeleton.get_bone_global_pose(b)
	var de := (skeleton.get_bone_global_pose(e).origin - g.origin).normalized()
	var ant := skeleton.find_bone("spine_03")
	var cab := skeleton.get_bone_global_pose(skeleton.find_bone("neck_01")).origin - skeleton.get_bone_global_pose(ant).origin
	var a := (inv * Vector3.DOWN + cab.normalized() * 0.35).normalized()
	var q := Quaternion(de, a) if de.dot(a) > -0.98 else Quaternion()
	skeleton.set_bone_global_pose(b, Transform3D(Basis(Quaternion().slerp(q, w)) * g.basis, g.origin))
	var ge := skeleton.get_bone_global_pose(e)
	de = (skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin - ge.origin).normalized()
	a = (inv * Vector3.DOWN + cab.normalized() * 0.9).normalized()
	q = Quaternion(de, a) if de.dot(a) > -0.98 else Quaternion()
	skeleton.set_bone_global_pose(e, Transform3D(Basis(Quaternion().slerp(q, w)) * ge.basis, ge.origin))

## Hombro: dos huesos de reparto (tools/atleta/hombro.py) llevan 1/3 y 2/3 del giro del brazo, para que con los brazos en
## alto la carne y la manga rodeen la articulación en vez de estrangularse en ella.
var _hombros := []
var inercia: AtletaInercia
var fluidez: AtletaFluidez
var prisa := 1.0
var calma := 0.0                      # s que quedan de caída y recuperación: los codos giran sin saltos
var manos_firmes := false               # caída a cuatro patas: las palmas quedan donde se han apoyado
var _firme := {}
var trepa: AtletaTrepa
var trepa_n := Vector3.ZERO              # normal y punto de la pared por la que sube corriendo de frente
var trepa_p := Vector3.ZERO
var jugador := Vector3.ZERO              # posición del jugador, y si da vueltas en el aire o pisa
var en_vuelta := false
var pisando := false
## La camiseta trae una forma esculpida para cada brazo en alto (tools/personaje/brazos_arriba.py): del cuello a la manga en cuesta, sin bultos
var _tela: MeshInstance3D
var _tela_ok := true
func _forma_brazo(lado: String, peso: float) -> void:
	if not _tela_ok: return
	if not is_instance_valid(_tela):
		_tela = skeleton.find_child("camiseta", true, false) as MeshInstance3D
		if _tela == null or _tela.find_blend_shape_by_name("brazo_arriba_l") < 0:
			_tela_ok = false
			return
	var i := _tela.find_blend_shape_by_name("brazo_arriba_" + lado)
	if absf(_tela.get_blend_shape_value(i) - peso) > 0.002: _tela.set_blend_shape_value(i, peso)

const HOMBRO_RECOGE := 0.10
func _reparte_hombros() -> void:
	if _hombros.is_empty():
		for l in ["l", "r"]:
			var h1 := skeleton.find_bone("hombro1_" + l)
			if h1 < 0:
				_hombros = [[]]
				return
			var u := skeleton.find_bone("upperarm_" + l)
			var c := skeleton.find_bone("clavicle_" + l)
			_hombros.append([u, c, h1, skeleton.find_bone("hombro2_" + l), skeleton.get_bone_global_rest(u).basis.orthonormalized(),
				skeleton.get_bone_global_rest(c).basis.orthonormalized()])
	for e in _hombros:
		if e.is_empty():
			return
		var up := skeleton.get_bone_global_pose(e[0])
		var a := (skeleton.get_bone_global_pose(e[1]).basis.orthonormalized() * (e[5] as Basis).inverse() * (e[4] as Basis)).get_rotation_quaternion()
		var b := up.basis.orthonormalized().get_rotation_quaternion()
		var esc := up.basis.get_scale()
		# El brazo sube por delante hasta pasada la vertical (180° de giro): ahí el camino más corto cambiaría de lado de golpe.
		# Hacia atrás un hombro no pasa de 130°, así que más allá de eso siempre es el camino de delante, el largo.
		var giro := b * a.inverse()
		if giro.w < 0.0:
			giro = -giro
		var ang := 2.0 * acos(clampf(giro.w, -1.0, 1.0))
		var eje := Vector3(giro.x, giro.y, giro.z)
		if eje.length() < 1e-5:
			eje = Vector3.RIGHT
			ang = 0.0
		eje = eje.normalized()
		var lado := (skeleton.get_bone_global_pose(e[1]).basis.orthonormalized() * (e[5] as Basis).inverse()) * Vector3.RIGHT
		if ang > 2.27 and eje.dot(lado) > 0.3:
			eje = -eje
			ang = TAU - ang
		# Brazo por encima de la cabeza: el deltoides se recoge hacia el cuello y la axila no abulta hacia fuera (el dorsal es del tronco)
		var alza := smoothstep(0.1, 0.85, (skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + ("l" if e == _hombros[0] else "r"))).origin - up.origin).normalized().dot((skeleton.get_bone_global_pose(e[1]).basis.orthonormalized() * (e[5] as Basis).inverse()) * Vector3.UP))
		var l := lado.normalized()
		var ap := HOMBRO_RECOGE * alza
		var sd := "l" if e == _hombros[0] else "r"
		var ip := skeleton.find_bone("spine_03")
		var pecho := skeleton.get_bone_global_pose(ip).basis.orthonormalized() * skeleton.get_bone_global_rest(ip).basis.orthonormalized().inverse()
		_forma_brazo(sd, smoothstep(0.0, 0.62, (skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin - up.origin).normalized().dot(pecho * Vector3.UP)))
		var aprieta := Basis(Vector3.RIGHT - l * l.x * ap, Vector3.UP - l * l.y * ap, Vector3.BACK - l * l.z * ap)
		for k in 2:
			skeleton.set_bone_global_pose(e[2 + k], Transform3D(aprieta * Basis(eje, ang * (k + 1) / 3.0) * Basis(a) * Basis.from_scale(esc), up.origin))

## Pasando algo a la carrera, el último repaso de los brazos: por rápido que vayan a la tapa o vuelvan, no saltan de sitio.
var piernas_t := 0.0                     # lo mismo para las piernas, al caer en dos pisadas
var brazos_t := 0.0                      # s que quedan vigilándolos (lo pone el BodyRig)
const PIERNAS := ["thigh_l", "calf_l", "thigh_r", "calf_r"]
const BRAZO_MAX := deg_to_rad(1750.0)
var _br_ant := {}
## La palma que carga el peso en un muro se pone la última: ninguna otra capa la despega de la piedra.
var mano_planta := {}                   # lado -> [muñeca, codo, dedos, palma, peso]
func _planta_mano() -> void:
	if mano_planta.is_empty(): return
	var inv := skeleton.global_transform.affine_inverse()
	var antes := hand_goals
	hand_goals = {}
	for sd: String in mano_planta:
		var g: Array = mano_planta[sd]
		var ya := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
		hand_goals[sd] = [ya.lerp(g[0], g[4]), g[1], g[2], g[3], g[4], g[4]]
	_hand_ik(inv)
	hand_goals = antes
	mano_planta = {}

func _brazos_sin_tiron(dt: float) -> void:
	if (brazos_t <= 0.0 and piernas_t <= 0.0) or dt <= 0.0 or dt > 0.1:
		_br_ant.clear()
		return
	brazos_t = maxf(brazos_t - dt, 0.0)
	piernas_t = maxf(piernas_t - dt, 0.0)
	if piernas_t <= 0.0:
		for pn: String in PIERNAS:
			_br_ant.erase(skeleton.find_bone(pn))      # no comparar luego con una postura de piernas vieja
	for bn: String in ["clavicle_l", "upperarm_l", "lowerarm_l", "hand_l", "clavicle_r", "upperarm_r", "lowerarm_r", "hand_r"] + (PIERNAS if piernas_t > 0.0 else []):
		var b := skeleton.find_bone(bn)
		var q := skeleton.get_bone_pose_rotation(b)
		if _br_ant.has(b):
			var a := (_br_ant[b] as Quaternion).angle_to(q)
			if a > BRAZO_MAX * dt:
				q = (_br_ant[b] as Quaternion).slerp(q, BRAZO_MAX * dt / a)
				skeleton.set_bone_pose_rotation(b, q)
		_br_ant[b] = q

func _limit_speed() -> bool:
	if _limit_ids.is_empty():
		for bn in LIMIT_BONES:
			var bi := skeleton.find_bone(bn)
			if bi >= 0:
				_limit_ids.append(bi)
	var dt := get_process_delta_time()
	if not limit_enabled or dt <= 0.0 or dt > 0.1:
		_limit_prev.clear()
		return false
	var tope := false
	var active := limit_t > 0.0
	var mx := MAX_BONE_SPEED * dt * tope_giro
	var mxp := maxf(MAX_BONE_SPEED * dt * tope_piernas, mx)
	tope_giro = 1.0
	tope_piernas = 0.0
	limit_t = maxf(limit_t - dt, 0.0)
	for bi in _limit_ids:
		var q := skeleton.get_bone_pose_rotation(bi)
		var tm := mx
		if mxp > mx and _pierna(bi): tm = mxp
		if active and _limit_prev.has(bi):
			var pq: Quaternion = _limit_prev[bi]
			var ang := pq.angle_to(q)
			if ang > tm:
				tope = true
				q = pq.slerp(q, tm / ang)
				skeleton.set_bone_pose_rotation(bi, q)
		_limit_prev[bi] = q
	return tope

var _es_pierna := {}
func _pierna(bi: int) -> bool:
	if not _es_pierna.has(bi):
		var n := skeleton.get_bone_name(bi)
		_es_pierna[bi] = n.begins_with("thigh") or n.begins_with("calf") or n.begins_with("foot") or n.begins_with("ball")
	return _es_pierna[bi]

## IK de dos huesos sobre la malla: brazo y antebrazo giran lo justo para que la muñeca llegue al
## punto de agarre (el codo dobla hacia su polo; la mano conserva su giro sobre el antebrazo).
## Piernas escalando: {lado: {tob: tobillo en el aire, bola: media planta apoyada, w: apoyo 0-1, polo: rodilla, mira: hacia dónde
## quiere apuntar el pie apoyado, suelto: flexión en el aire}}. Se resuelven las últimas. El tobillo respeta sus límites reales:
## si la espinilla se inclina más de lo que dobla, se levanta el talón y el apoyo queda en la media planta, con los dedos doblados.
const TOB_SUBE := 0.38      # rad que sube la punta
const TOB_BAJA := 0.80      # rad que baja
const TOB_LADO := 0.24
var _tob_fin := {}
func _pies_ik(sk_inv: Transform3D, dt: float) -> void:
	for sd in pies_fin:
		var g: Dictionary = pies_fin[sd]
		var ui := skeleton.find_bone("thigh_" + sd)
		var li := skeleton.find_bone("calf_" + sd)
		var fi := skeleton.find_bone("foot_" + sd)
		var bi := skeleton.find_bone("ball_" + sd)
		var up := skeleton.get_bone_global_pose(ui)
		var ca := up.origin
		var ro := skeleton.get_bone_global_pose(li).origin
		var pie0 := skeleton.get_bone_global_pose(fi).origin
		var a := ca.distance_to(ro)
		var b := ro.distance_to(pie0)
		if a < 0.01 or b < 0.01:
			continue
		# Reposo: espinilla, frente y caída natural de la media planta respecto al tobillo
		var rl := _reposo_global(li)
		var rf := _reposo_global(fi)
		var rb := _reposo_global(bi)
		var s0 := (rf.origin - rl.origin).normalized()
		var otro := "l" if sd == "r" else "r"
		var fr := (rb.origin - rf.origin).normalized() + (_reposo_global(skeleton.find_bone("ball_" + otro)).origin - _reposo_global(skeleton.find_bone("foot_" + otro)).origin).normalized()
		var f0 := (fr - s0 * fr.dot(s0)).normalized()
		var v0 := rb.origin - rf.origin
		var caida := atan2(v0.dot(s0), v0.dot(f0))
		var polo := sk_inv.basis * (g.polo as Vector3)
		var mira := (sk_inv.basis * (g.mira as Vector3)).normalized()
		var w: float = g.w
		var t: Dictionary = _tob_fin.get(sd, {})
		if t.is_empty():
			if une_t < UNE_T and _une_ult.has(fi): skeleton.set_bone_pose_rotation(fi, _une_ult[fi])      # el tobillo arranca como venía y se suelta a su ritmo
			var bo := skeleton.get_bone_global_pose(bi).origin - pie0
			var es := (pie0 - ro).normalized()
			var fe := (bo - es * bo.dot(es)).normalized()
			t = {"flex": clampf(atan2(bo.dot(es), bo.dot(fe)) - caida, -TOB_SUBE, TOB_BAJA), "lado": 0.0, "dedos": 0.0, "bo": bo}
			_tob_fin[sd] = t
		var ro2 := ro
		var tob := pie0
		var base := Basis()
		var quiere := 0.0
		var qlado := 0.0
		for it in 3:
			var v := (sk_inv * (g.tob as Vector3)).lerp(sk_inv * (g.bola as Vector3) - (t.bo as Vector3), w) - ca
			var dir := v.normalized()
			var d := clampf(v.length(), absf(a - b) + 0.12, (a + b) * 0.995)
			var pn := (polo - dir * polo.dot(dir)).normalized()
			var co := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
			ro2 = ca + dir * a * co + pn * a * sqrt(1.0 - co * co)
			tob = ca + dir * d
			var es := (tob - ro2).normalized()
			var fe := (pn - es * pn.dot(es)).normalized()
			quiere = atan2(mira.dot(es), Vector2(mira.dot(fe), mira.dot(es.cross(fe))).length()) - caida
			qlado = clampf(atan2(mira.dot(es.cross(fe)), maxf(mira.dot(fe), 0.01)), -TOB_LADO, TOB_LADO)
			base = Basis(fe, es, fe.cross(es)) * Basis(f0, s0, f0.cross(s0)).inverse()      # del reposo a la espinilla de ahora
			if it == 0:
				var fx := clampf(lerpf(g.suelto, clampf(quiere, -TOB_SUBE, TOB_BAJA), w), -TOB_SUBE, TOB_BAJA)
				t.flex = move_toward(t.flex, lerpf(t.flex, fx, 1.0 - exp(-16.0 * dt)), 9.0 * dt)
				t.lado = lerpf(t.lado, qlado * w, 1.0 - exp(-12.0 * dt))
				t.dedos = lerpf(t.dedos, clampf(t.flex - quiere, 0.0, 0.8) * w, 1.0 - exp(-14.0 * dt))
			var eje := f0.cross(s0)
			var giro := base * Basis(s0, -t.lado) * Basis(eje, t.flex)
			t.bo = giro * v0
			base = giro
		skeleton.set_bone_global_pose(ui, Transform3D(Basis(Quaternion((ro - ca).normalized(), (ro2 - ca).normalized())) * up.basis, ca))
		var lp := skeleton.get_bone_global_pose(li)
		var pie := skeleton.get_bone_global_pose(fi).origin
		skeleton.set_bone_global_pose(li, Transform3D(Basis(Quaternion((pie - lp.origin).normalized(), (tob - lp.origin).normalized())) * lp.basis, lp.origin))
		var esc := skeleton.get_bone_global_pose(fi)
		skeleton.set_bone_global_pose(fi, Transform3D(base * rf.basis, esc.origin))
		var bp := skeleton.get_bone_global_pose(bi)
		skeleton.set_bone_global_pose(bi, Transform3D(base * Basis(f0.cross(s0), -t.dedos) * rb.basis, bp.origin))

func _reposo_global(b: int) -> Transform3D:
	var t := skeleton.get_bone_rest(b)
	var q := skeleton.get_bone_parent(b)
	while q >= 0:
		t = skeleton.get_bone_rest(q) * t
		q = skeleton.get_bone_parent(q)
	return t

## Personajes con otros hombros o brazos: si la mano no llega a la barra, se acerca el cuerpo entero (nunca se cuelga del aire).
func _acerca_barra() -> void:
	var inv := skeleton.global_transform.affine_inverse()
	var mueve := Vector3.ZERO
	var peor := 0.0
	for sd in hand_goals:
		var sh := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd)).origin
		var el := skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin
		var wr := skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
		var v := inv * (hand_goals[sd][0] as Vector3) - sh
		var falta := v.length() - (sh.distance_to(el) + el.distance_to(wr)) * 0.985
		if falta > 0.0:
			mueve += v.normalized() * falta
			peor = maxf(peor, falta)
	if peor <= 0.0 or peor > 0.2:         # más de 20 cm no es de proporciones: es una mano que está pasando la pierna o soltando
		return
	var pg := skeleton.get_bone_global_pose(_pelvis_bone)
	skeleton.set_bone_global_pose(_pelvis_bone, Transform3D(pg.basis, pg.origin + mueve.normalized() * peor))

func _hand_ik(sk_inv: Transform3D) -> void:
	for sd in hand_goals:
		var g: Array = hand_goals[sd]
		var ui := skeleton.find_bone("upperarm_" + sd)
		var li := skeleton.find_bone("lowerarm_" + sd)
		var hi := skeleton.find_bone("hand_" + sd)
		if ui < 0 or li < 0 or hi < 0:
			continue
		var t: Vector3 = sk_inv * (g[0] as Vector3)
		var pole: Vector3 = (sk_inv.basis * (g[1] as Vector3)).normalized()
		var up := skeleton.get_bone_global_pose(ui)
		var sh := up.origin
		var el := skeleton.get_bone_global_pose(li).origin
		var wr := skeleton.get_bone_global_pose(hi).origin
		var qu := skeleton.get_bone_pose_rotation(ui)
		var ql := skeleton.get_bone_pose_rotation(li)
		var a := sh.distance_to(el)
		var b := el.distance_to(wr)
		var v := t - sh
		if v.length() < 0.01 or a < 0.01 or b < 0.01:
			continue
		var dir := v.normalized()
		var d := clampf(v.length(), absf(a - b) + 0.01, (a + b) * 0.998)
		var pn := pole - dir * pole.dot(dir)
		if pn.length() < 0.001:
			pn = (el - sh) - dir * (el - sh).dot(dir)
		pn = pn.normalized()
		var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
		var el2 := sh + dir * a * ca + pn * a * sqrt(1.0 - ca * ca)
		var r1 := Quaternion((el - sh).normalized(), (el2 - sh).normalized())
		skeleton.set_bone_global_pose(ui, Transform3D(Basis(r1) * up.basis, sh))
		var lp := skeleton.get_bone_global_pose(li)
		var wr2 := skeleton.get_bone_global_pose(hi).origin
		var r2 := Quaternion((wr2 - lp.origin).normalized(), (sh + dir * d - lp.origin).normalized())
		skeleton.set_bone_global_pose(li, Transform3D(Basis(r2) * lp.basis, lp.origin))
		if g.size() > 5 and float(g[5]) < 1.0:          # sexto dato: cuánto manda (el brazo va y vuelve sin tirones)
			skeleton.set_bone_pose_rotation(ui, qu.slerp(skeleton.get_bone_pose_rotation(ui), float(g[5])))
			skeleton.set_bone_pose_rotation(li, ql.slerp(skeleton.get_bone_pose_rotation(li), float(g[5])))
		# Tercer dato opcional: hacia dónde apuntan los dedos (mano apoyada sobre un borde: palma
		# encima y dedos por encima de la arista, no siguiendo la línea del antebrazo hacia el aire)
		if g.size() > 2:
			var mi := skeleton.find_bone("middle_01_" + sd)
			if mi >= 0:
				var hp := skeleton.get_bone_global_pose(hi)
				var f := (hp.basis * skeleton.get_bone_rest(mi).origin).normalized()
				var want := (sk_inv.basis * (g[2] as Vector3)).normalized()
				var ax := f.cross(want)
				if ax.length() > 0.001:
					var rot := Basis(ax.normalized(), f.angle_to(want))
					var hb := rot * hp.basis
					if g.size() > 3:                  # palma plana sobre la superficie: la muñeca gira sobre los dedos
						var pal := _palma(hb, sd)
						var q := (sk_inv.basis * (g[3] as Vector3)).normalized()
						q = (q - want * q.dot(want)).normalized()
						hb = Basis(want, pal.signed_angle_to(q, want)) * hb
					if g.size() > 4 and float(g[4]) < 1.0:
						hb = Basis(hp.basis.get_rotation_quaternion().slerp(hb.get_rotation_quaternion(), float(g[4]))).scaled(hp.basis.get_scale())
					skeleton.set_bone_global_pose(hi, Transform3D(hb, hp.origin))


# ------------------------------------------------------------------ tobillos y manos contra el suelo

## Lado -> [altura del suelo bajo ese pie, cuánto debe asentar la planta (0..1)]. Lo pone el BodyRig.
## Captura de cuerpo entero por encima de la postura del BodyRig (caídas): clip, instante, peso y sitio.
## La captura empieza con los pies en otro sitio que los del atleta: cada pie se queda donde estaba hasta que lo levanta y
## recupera el sitio de la captura en el aire. lado -> [puntera de partida, cuándo despega (s), cuánto tarda (s)]
var capa_ancla := {}
func _ancla_pies() -> void:
	for sd: String in capa_ancla:
		var a: Array = capa_ancla[sd]
		var w := 1.0 - smoothstep(float(a[1]), float(a[1]) + float(a[2]), capa_t)
		if w <= 0.0: continue
		var inv := skeleton.global_transform.affine_inverse()
		var bola := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("ball_" + sd)).origin
		var des: Vector3 = ((a[0] as Vector3) - bola) * w
		des.y = 0.0
		var fi := skeleton.find_bone("foot_" + sd)
		var fp := skeleton.get_bone_global_pose(fi)
		var rod := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
		var f := (inv.basis * capa_rumbo).normalized()
		choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, fp.origin + inv.basis * des, rod + f * 0.1)
		skeleton.set_bone_global_pose(fi, Transform3D(fp.basis, skeleton.get_bone_global_pose(fi).origin))

## MUELLE por encima de la captura: con los pies clavados donde están, la cadera baja y se va atrás (doblan las dos rodillas), la
## espalda se enrosca y los hombros se tuercen; al soltarse, todo se estira. {baja, atras (m), curva, gira (rad, + hacia la izquierda)}
const BOLA_ALTO := 0.035
var muelle := {}
func _comprime(w: float) -> void:
	if muelle.is_empty(): return
	var m := muelle
	muelle = {}
	var inv := skeleton.global_transform.affine_inverse()
	var f := (inv.basis * capa_rumbo).normalized()
	var pies := {}
	for sd: String in ["l", "r"]:
		var pt := skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + sd))
		var bola := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("ball_" + sd)).origin
		pt.origin += inv.basis * Vector3.DOWN * maxf(bola.y - capa_suelo.y - BOLA_ALTO, 0.0) * float(m.planta[sd]) * w      # la puntera no se despega hasta que empuja
		pies[sd] = [pt, skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin]
	var pi := skeleton.find_bone("pelvis")
	var pp := skeleton.get_bone_global_pose(pi)
	# el peso, entre los pies: la cadera no adelanta al pie de delante mientras carga (si no, parece que se cae de bruces)
	var del := maxf((pies.l[0].origin as Vector3).dot(f), (pies.r[0].origin as Vector3).dot(f))
	pp.origin -= f * maxf(pp.origin.dot(f) - (del - float(m.detras) * inv.basis.get_scale().x), 0.0) * float(m.apoya) * w
	pp.origin += (Vector3.DOWN * float(m.baja) - f * float(m.atras)) * w * inv.basis.get_scale().x
	skeleton.set_bone_global_pose(pi, pp)
	for sd: String in ["l", "r"]:
		var fp: Transform3D = pies[sd][0]
		choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, fp.origin, (pies[sd][1] as Vector3) + f * 0.35)
		var fi := skeleton.find_bone("foot_" + sd)
		skeleton.set_bone_global_pose(fi, Transform3D(fp.basis, skeleton.get_bone_global_pose(fi).origin))
	var lat := Vector3.UP.cross(f).normalized()              # izquierda del atleta: girar + sobre ella inclina hacia delante
	for q in [["spine_01", 0.30], ["spine_02", 0.36], ["spine_03", 0.34]]:
		_gira_hueso(q[0], Quaternion(lat, float(m.curva) * q[1] * w) * Quaternion(Vector3.UP, float(m.gira) * q[1] * w))
	for q in [["neck_01", 0.5], ["Head", 0.5]]:                # la mirada no se cae ni se va con los hombros
		_gira_hueso(q[0], Quaternion(Vector3.UP, -float(m.gira) * q[1] * w) * Quaternion(lat, -float(m.mira) * q[1] * w))

## Al salir a correr cada rodilla abre hacia fuera, en línea con la punta de su pie: nunca se mete hacia la otra.
const RODILLA_FUERA := 0.16              # rad que se abre el muslo respecto a la marcha
func _rodillas_fuera(w: float) -> void:
	var inv := skeleton.global_transform.affine_inverse()
	var f := (inv.basis * capa_rumbo).normalized()
	var iz := Vector3.UP.cross(f)
	for sd: String in ["l", "r"]:
		var la := iz if sd == "l" else -iz
		var ca := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd)).origin
		var ro := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
		var fi := skeleton.find_bone("foot_" + sd)
		var fp := skeleton.get_bone_global_pose(fi)
		var eje := (fp.origin - ca).normalized()
		var sale := (ro - ca).slide(eje)
		if sale.length() < 0.03: continue                    # casi recta: no hay rodilla que abrir
		var quiere := (f * cos(RODILLA_FUERA) + la * sin(RODILLA_FUERA)).slide(eje)
		if quiere.length() < 0.15: continue
		var falta := sale.signed_angle_to(quiere, eje)
		var fuera := sale.normalized().dot(la) < quiere.normalized().dot(la)       # solo abre, no cierra
		if not fuera: continue
		var q := Quaternion(eje, clampf(falta, -1.2, 1.2) * w * smoothstep(0.03, 0.09, sale.length()))
		_gira_hueso("thigh_" + sd, q)
		skeleton.set_bone_global_pose(fi, Transform3D(Basis(Quaternion.IDENTITY.slerp(q, 0.4)) * fp.basis, skeleton.get_bone_global_pose(fi).origin))

var acto: Actuacion          # actuación de escena (scripts/player/actuacion.gd); null = ninguna
var _acto_cuadro := -1
var capa: ClipCuerpo
var capa_t := 0.0
var capa_w := 0.0
var se_desliza := false
var pasando := false         # pasando un obstáculo: los brazos dejan la carrera enseguida
var recien := false          # acaba de caer: la suela no se hunde aunque aún no corra
var _tras_subir := 0.0
var suelo_y := -INF          # altura del suelo llano que se pisa (−INF: en el aire o en cuesta)
## DE PIE NO SACA EL CULO. Al colocar el esqueleto la cadera queda basculada hacia delante respecto a la postura natural
## del modelo, y la lumbar lo compensa arqueándose. De pie o andando se devuelve la cadera a su sitio: las piernas y el
## tronco se quedan como estaban, sólo cambia la curva de la zona lumbar.
const BASCULA := 0.21          # rad
var _bascula_w := 0.0
func _bascula(dt: float) -> void:
	var pe := skeleton.find_bone("pelvis")
	var pg := skeleton.get_bone_global_pose(pe)
	var arriba := (skeleton.global_transform.affine_inverse().basis * Vector3.UP).normalized()
	var tronco := (skeleton.get_bone_global_pose(skeleton.find_bone("neck_01")).origin - pg.origin).normalized()
	var quiere := smoothstep(0.93, 0.985, tronco.dot(arriba)) * (1.0 - clampf(braceo_w, 0.0, 1.0)) * (0.0 if acto != null and acto.activa() else 1.0)
	_bascula_w = move_toward(_bascula_w, quiere, dt * 4.0)
	if _bascula_w < 0.005: return
	var fr := pg.basis.orthonormalized() * skeleton.get_bone_global_rest(pe).basis.orthonormalized().inverse() * Vector3.BACK
	fr -= arriba * fr.dot(arriba)
	if fr.length() < 0.2: return
	var lat := arriba.cross(fr.normalized()).normalized()
	var tl := skeleton.find_bone("thigh_l")
	var tr := skeleton.find_bone("thigh_r")
	var s1 := skeleton.find_bone("spine_01")
	var antes: Array = [[tl, skeleton.get_bone_global_pose(tl)], [tr, skeleton.get_bone_global_pose(tr)], [s1, skeleton.get_bone_global_pose(s1)]]
	var c0: Vector3 = ((antes[0][1] as Transform3D).origin + (antes[1][1] as Transform3D).origin) * 0.5
	skeleton.set_bone_global_pose(pe, Transform3D(Basis(Quaternion(lat, -BASCULA * _bascula_w)) * pg.basis, pg.origin))
	var p2 := skeleton.get_bone_global_pose(pe)
	p2.origin += c0 - (skeleton.get_bone_global_pose(tl).origin + skeleton.get_bone_global_pose(tr).origin) * 0.5      # las caderas no se mueven del sitio: los pies siguen donde pisaban
	skeleton.set_bone_global_pose(pe, p2)
	for par: Array in antes:
		skeleton.set_bone_global_pose(par[0], Transform3D((par[1] as Transform3D).basis, skeleton.get_bone_global_pose(par[0]).origin))

func _gira_hueso(h: String, q: Quaternion) -> void:
	var i := skeleton.find_bone(h)
	var g := skeleton.get_bone_global_pose(i)
	skeleton.set_bone_global_pose(i, Transform3D(Basis(q) * g.basis, g.origin))

func _estira_hueso(h: String, hijo: String, a: Vector3, w: float) -> void:
	var de := (skeleton.get_bone_global_pose(skeleton.find_bone(hijo)).origin - skeleton.get_bone_global_pose(skeleton.find_bone(h)).origin).normalized()
	var q := Quaternion(de, a.normalized()) if de.dot(a.normalized()) > -0.98 else Quaternion.IDENTITY
	_gira_hueso(h, Quaternion.IDENTITY.slerp(q, w))

## De a hasta c pasando por b (el antebrazo va de delante a atrás por abajo, nunca por encima).
func _baja(a: Vector3, b: Vector3, c: Vector3, x: float) -> Vector3:
	b = b.normalized()
	return a.slerp(b, x).slerp(b.slerp(c, x), x)

## El húmero rota sobre sí mismo hasta que la bisagra del codo queda donde el antebrazo dobla: hacia delante, nunca al revés ni de lado.
func _gira_codo(sd: String, u: Vector3, f: Vector3, iz: Vector3, w: float) -> void:
	var i := skeleton.find_bone("upperarm_" + sd)
	var r := skeleton.get_bone_global_rest(i)
	var u0 := (skeleton.get_bone_global_rest(skeleton.find_bone("lowerarm_" + sd)).origin - r.origin).normalized()
	var h0 := u0.cross(Vector3.BACK).normalized()
	var hoy := (skeleton.get_bone_global_pose(i).basis.orthonormalized() * r.basis.orthonormalized().inverse() * h0).slide(u)
	var c := u.cross(f)
	var h := (-iz).slide(u).normalized().lerp(c.normalized(), smoothstep(0.15, 0.6, c.length())).slide(u)
	if hoy.length() < 0.05 or h.length() < 0.05: return
	_gira_hueso("upperarm_" + sd, Quaternion(u, hoy.signed_angle_to(h, u) * w))

## Brazo que sube: la mano queda por DELANTE de la frente y a su altura, con el codo abajo. Devuelve [brazo, antebrazo].
func _a_la_frente(sd: String, fr: Vector3, la: Vector3) -> Array:
	var ca := skeleton.find_bone("Head")
	var cab := skeleton.get_bone_global_pose(ca)
	var gir := cab.basis.orthonormalized() * skeleton.get_bone_global_rest(ca).basis.orthonormalized().inverse()
	var h := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd)).origin
	var c := skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin
	var m := skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
	var a := h.distance_to(c)
	var b := c.distance_to(m)
	var meta := cab.origin + gir * Vector3(0.0, FRENTE.x, FRENTE.y) + fr * FRENTE.z + la * FUERA
	if mirada and mirada.plano > 0.01: meta += (la * 0.17 - Vector3.UP * 0.25 - fr * 0.03) * mirada.plano      # primer plano de la cara: el puño no se la tapa
	meta.y -= 0.17 * _echado
	var v := meta - h
	var d := clampf(v.length(), absf(a - b) + 0.02, sqrt(a * a + b * b - 2.0 * a * b * cos(CODO_V)))      # codo en V, no en L
	v = v.normalized()
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var codo := v * x + (la * 0.45 - Vector3.UP * 0.75 + fr * 0.60).slide(v).normalized() * sqrt(maxf(a * a - x * x, 0.0))
	return [codo.normalized(), (v * d - codo).normalized()]
const CODO_V := 1.38                           # rad: lo más abierto que queda el codo con la mano arriba (79°)
const FRENTE := Vector3(0.02, 0.10, 0.34)      # m desde la base del cráneo: alto y saliente de la frente, y cuánto por delante va la mano
const FUERA := 0.21                            # m hacia su lado: la mano sube delante del hombro, nunca delante de la cara

## BRAZOS DE VELOCISTA (la forma elegida): delante, codo en V con la mano a la altura de la frente; detrás, codo por encima del hombro con
## el antebrazo colgando. Van sobre la zancada de captura y a su compás: brazo derecho delante cuando va delante la pierna izquierda.
var braceo := {"l": 0.0, "r": 0.0}      # −1 atrás … 1 delante
var braceo_w := 0.0
var braceo_sd := {"l": 1.0, "r": 1.0}      # cuánto manda en cada brazo
var braceo_abre := 0.0                  # 0-1: el brazo de atrás, abierto al lado del pecho (derrape), no a la espalda
var braceo_dobla := 0.0                 # el brazo de atrás, con el codo doblado
var braceo_su := 0.0                    # 0 salida … 1 lanzado
var _echado := 0.0             # 1 = tronco muy inclinado (salida): las manos no pasan de la barbilla ni el codo del hombro
func _brazos_corre() -> void:
	if braceo_w <= 0.0: return
	var pe := skeleton.find_bone("pelvis")
	var fr := (skeleton.get_bone_global_pose(pe).basis.orthonormalized() * skeleton.get_bone_global_rest(pe).basis.orthonormalized().inverse() * Vector3.BACK)
	fr.y = 0.0
	if fr.length() < 0.2: return
	fr = fr.normalized()
	var iz := Vector3.UP.cross(fr)
	var w := braceo_w
	var su := braceo_su
	_echado = smoothstep(0.45, 0.85, (skeleton.get_bone_global_pose(skeleton.find_bone("neck_01")).origin - skeleton.get_bone_global_pose(pe).origin).angle_to(Vector3.UP))
	var tw := (float(braceo.r) - float(braceo.l)) * 0.5            # +1 = brazo derecho delante
	_gira_hueso("spine_02", Quaternion(fr, 0.26 * tw * w) * Quaternion(Vector3.UP, 0.10 * tw * w))         # el hombro de atrás sube y el de delante baja
	_gira_hueso("neck_01", Quaternion(fr, -0.17 * tw * w))
	var tronco := (skeleton.get_bone_global_pose(skeleton.find_bone("neck_01")).origin - skeleton.get_bone_global_pose(pe).origin).normalized()
	for sd: String in ["l", "r"]:
		var q: float = braceo[sd]
		var la := iz * (1.0 if sd == "l" else -1.0)
		# el brazo va de un extremo al otro pasando pegado al costado, con el codo a 90°
		var u := la * 0.40 - tronco
		var f := la * 0.10 + (fr - tronco * fr.dot(tronco)).normalized() - tronco * 0.12      # codo a 90° pegado a las costillas
		var x := minf(absf(q), 1.0)                                   # al compás de la zancada: sin acelerón al pasar por el costado
		if q < 0.0:
			u = u.normalized().slerp((la * lerpf(0.40, 0.66, su) + Vector3.UP * lerpf(0.34, 1.35, su) * (1.0 - 0.55 * _echado) - fr * lerpf(1.0, 0.72, su)).normalized(), x)
			var f0 := f.normalized()
			f = _baja(f0, -Vector3.UP + la * 0.1, (la * 0.15 + Vector3.UP * lerpf(-0.25, -0.80, su) - fr * lerpf(1.0, 0.72, su)).normalized(), x)
			# arrancando el codo nunca se estira: tira hacia atrás doblado, con el antebrazo colgando
			f = f.normalized().slerp(f0.slerp((la * 0.10 - Vector3.UP - fr * 0.45).normalized(), x), maxf(sale_w, braceo_dobla))
			if braceo_abre > 0.0:
				# derrapando, todo medido en el propio pecho: un hombro no llega por encima de la espalda. Primero equilibra abierto al costado
				# con el codo doblado; al cargar baja junto a la cadera, codo atrás y antebrazo colgando, como en unos tacos de salida
				var s3 := skeleton.find_bone("spine_03")
				var pe3 := skeleton.get_bone_global_pose(s3).basis.orthonormalized() * skeleton.get_bone_global_rest(s3).basis.orthonormalized().inverse()
				var lp := (pe3 * Vector3.RIGHT) * (1.0 if sd == "l" else -1.0)
				lp = (lp - tronco * lp.dot(tronco)).normalized()
				var de3 := lp.cross(tronco) * (1.0 if sd == "l" else -1.0)
				var k := smoothstep(0.0, 1.0, braceo_dobla)
				var suelto := smoothstep(0.42, 0.56, braceo_su)      # en el disparo el brazo pasa por fuera de la camiseta, que va hinchada
				var ua := (lp * 0.78 - tronco * 0.62 + de3 * 0.02).normalized().slerp((lp * lerpf(0.32, 0.72, suelto) - tronco * 0.90 - de3 * lerpf(lerpf(0.40, -0.05, smoothstep(0.35, 0.52, braceo_su)), 0.55, smoothstep(0.58, 0.75, braceo_su))).normalized(), k)
				var fa := (de3 * 0.85 + lp * 0.42 + tronco * 0.10).normalized().slerp((de3 * 0.86 - tronco * 0.42 + lp * lerpf(0.05, 0.34, suelto)).normalized(), k)
				u = u.normalized().slerp(ua, braceo_abre)
				f = f.normalized().slerp(fa, braceo_abre)
		else:
			_gira_hueso("clavicle_" + sd, Quaternion(Vector3.UP, (-0.40 if sd == "l" else 0.40) * x * w))      # el hombro acompaña hacia delante
			var br := _a_la_frente(sd, fr, la)
			u = u.normalized().slerp(br[0], x)
			f = f.normalized().slerp(br[1], x)
		var ws: float = w * float(braceo_sd[sd])
		if ws <= 0.0: continue
		_estira_hueso("upperarm_" + sd, "lowerarm_" + sd, u, ws)
		_gira_codo(sd, u.normalized(), f, iz, ws)
		_estira_hueso("lowerarm_" + sd, "hand_" + sd, f, ws)

## Lo último al correr: ninguna rodilla llega a bloquearse y ninguna zapatilla se hunde en el suelo.
const RODILLA_MIN := 0.44      # rad (25°)
## Cambio de dirección: el tobillo de la malla va donde el plan dice que pisa. Los restos de la zancada lo dejaban 10 cm corto,
## llegaba cuatro fotogramas tarde y resbalaba. {lado: [tobillo en el mundo, fuerza 0..1]}; al soltarlo se va en 0,1 s.
var pie_clava := {}
var pivotando := false                 # cambio de dirección: al cargar el pie se inclina antes de que suba el tobillo y la puntera se hundía
var heroe_sube := false                # levantándose de la clavada: la suela nunca baja del suelo
var _clavo := {}
## Una rodilla solo dobla hacia delante. En el suelo (carrera, salida, cambio de dirección) la dirección no se copia de la postura
## anterior: si la articulación venía retrasada se quedaba doblada al revés, como dislocada.
func _dobla_bien(rod: Vector3, hacia: Vector3, cad: Vector3, pie: Vector3) -> Vector3:
	if not pivotando and zanc_w <= 0.0: return rod + hacia * 0.1
	var der := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_r")).origin - skeleton.get_bone_global_pose(skeleton.find_bone("thigh_l")).origin
	var fr := der.cross(pie - cad).normalized()
	var d := hacia.dot(fr)
	return rod + hacia * 0.1 if d > 0.5 else (cad + pie) * 0.5 + (hacia + fr * (0.5 - d) * 2.0).normalized() * 0.4

## Al entrar en un cambio de dirección el pie que viene por el aire gira sobre su tobillo poco a poco, desde como lo traía la carrera.
var _pie_era := {}
var _gira_t := 0.0      # s que lleva en el cambio de dirección
func _pies_sin_tiron(dt: float) -> void:
	_gira_t = _gira_t + dt if pivotando else 0.0
	for sd: String in ["l", "r"]:
		var fi := skeleton.find_bone("foot_" + sd)
		var pie := skeleton.get_bone_global_pose(fi)
		var tib := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).basis.orthonormalized()
		var q := (tib.inverse() * pie.basis.orthonormalized()).get_rotation_quaternion()
		if pivotando and _gira_t < 0.16 and _pie_era.has(sd) and suelo_y > -INF and (skeleton.global_transform * pie.origin).y > suelo_y + 0.20:
			var era: Quaternion = _pie_era[sd]
			var g := era.angle_to(q)
			if g > 15.0 * dt:
				q = era.slerp(q, 15.0 * dt / g)
				skeleton.set_bone_global_pose(fi, Transform3D(Basis(tib.get_rotation_quaternion() * q).scaled(pie.basis.get_scale()), pie.origin))
		_pie_era[sd] = q

## Cae de espaldas a la marcha: los dos pies se quedan donde han tocado mientras amortigua; al girarse pivota y empuja con el
## más cargado, que no se suelta hasta que la pierna se ha estirado.
var espaldas_f := 0
var espaldas_suelo := 0.0
var espaldas_va := Vector3.ZERO      # hacia dónde marcha
var _esp_pie := {}           # lado -> [tobillo en el mundo, peso]
var _esp_uno := ""
var _esp_paso := {}          # el primer paso del otro pie: {s, p (hasta donde ha llegado), w, fin}
## Donde llega el pie libre, ahí se queda: el cuerpo le pasa por encima y empuja; no vuelve hacia atrás
func _paso_libre(sd: String, pie: Vector3, bola: Vector3, dt: float) -> void:
	if _esp_paso.is_empty(): _esp_paso = {"s": sd, "p": bola, "w": 0.0, "fin": false}
	var va := espaldas_va
	var cad := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd))).origin
	var va_atras := (bola - (_esp_paso.p as Vector3)).dot(va) < 0.0
	if not va_atras and _esp_paso.w <= 0.0: _esp_paso.p = bola
	elif va_atras and _esp_paso.w <= 0.0 and not _esp_paso.fin:      # cae bajo su cadera, no delante del otro pie
		var de_lado := Vector3(cad.x - _esp_paso.p.x, 0.0, cad.z - _esp_paso.p.z)
		_esp_paso.p += (de_lado - va * de_lado.dot(va)) * 0.8
	if cad.distance_to(_esp_paso.p) > 0.96 or espaldas_f != 2 and _esp_paso.w <= 0.0: _esp_paso.fin = true
	_esp_paso.w = move_toward(float(_esp_paso.w), 1.0 if va_atras and not _esp_paso.fin else 0.0, dt / (0.05 if not _esp_paso.fin else 0.1))
	if _esp_paso.fin and _esp_paso.w <= 0.0:
		if espaldas_f != 2: _esp_paso = {}
		return
	if _esp_paso.w <= 0.0: return
	var punta := Vector3(bola.x - pie.x, 0.0, bola.z - pie.z)
	var y := pie.y + clampf(espaldas_suelo - suela_y(sd), -0.6, 0.1)
	pie_clava[sd] = [Vector3(_esp_paso.p.x - punta.x, y, _esp_paso.p.z - punta.z), _esp_paso.w, punta.normalized()]

func _pies_de_espaldas(dt: float) -> void:
	if espaldas_f == 0 and _esp_pie.is_empty():
		_esp_uno = ""
		if _esp_paso.is_empty(): return
	if espaldas_f < 2: _esp_uno = ""
	elif _esp_uno == "": _esp_uno = "l" if suela_y("l") < suela_y("r") else "r"
	for sd: String in ["l", "r"]:
		var fi := skeleton.find_bone("foot_" + sd)
		var pie := (skeleton.global_transform * skeleton.get_bone_global_pose(fi)).origin
		var bola := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("ball_" + sd))).origin
		if espaldas_f == 2 and _esp_uno != sd and not _esp_pie.has(sd) or _esp_paso.get("s", "") == sd:
			_paso_libre(sd, pie, bola, dt)
			continue
		if not _esp_pie.has(sd):
			if espaldas_f != 1: continue
			var ca0 := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd))).origin
			var atras := (bola - ca0).dot(espaldas_va)
			_esp_pie[sd] = [bola + espaldas_va * maxf(-0.04 - atras, 0.0), 0.0]      # recibe debajo del cuerpo, no se lo deja atrás
		var c: Array = _esp_pie[sd]
		var cad := (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd))).origin
		var agarra := espaldas_f == 1 or espaldas_f == 2 and _esp_uno == sd and c.size() < 3
		if espaldas_f == 2 and cad.distance_to(c[0]) > 0.96 and c.size() < 3: c.append(true)      # pierna estirada: ya ha empujado
		c[1] = move_toward(float(c[1]), 1.0 if agarra else 0.0, dt / (0.05 if agarra else 0.1))
		if not agarra and float(c[1]) <= 0.0:
			_esp_pie.erase(sd)
			continue
		var y := pie.y + clampf(espaldas_suelo - suela_y(sd), -0.3, 0.1)
		var punta := Vector3(bola.x - pie.x, 0.0, bola.z - pie.z)
		# gira sobre la bola del pie, con la rodilla hacia donde apunta la puntera
		pie_clava[sd] = [Vector3(c[0].x - punta.x, y if agarra else pie.y, c[0].z - punta.z), c[1], punta.normalized()]

## Pie que sostiene todo el cuerpo (lado -> altura del suelo): la suela toca de verdad; si la rodilla se dobla, cede la pierna y no se levanta el pie.
var pie_pisa := {}
func _clava_pies(dt: float) -> void:
	if choque == null: return
	for sd: String in pie_pisa:
		var sube := clampf(float(pie_pisa[sd]) - suela_y(sd), -0.1, 0.1)      # también la puntera: la suela entera queda por encima
		if absf(sube) < 0.002: continue
		var fi := skeleton.find_bone("foot_" + sd)
		var pie := skeleton.get_bone_global_pose(fi)
		var cad := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd)).origin
		var rod := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
		var fuera := rod - (cad + pie.origin) * 0.5
		var fin := pie.origin + skeleton.global_transform.affine_inverse().basis * (Vector3.UP * sube)
		choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, fin, _dobla_bien(rod, fuera.normalized() if fuera.length() > 0.02 else pie.basis.y.normalized(), cad, fin))
		skeleton.set_bone_global_pose(fi, Transform3D(pie.basis, skeleton.get_bone_global_pose(fi).origin))
	pie_pisa.clear()
	_pies_de_espaldas(dt)
	for sd: String in ["l", "r"]:
		var c: Array = _clavo.get(sd, [Vector3.ZERO, 0.0])
		if pie_clava.has(sd): c = [pie_clava[sd][0], pie_clava[sd][1]]
		elif c[1] > 0.0: c[1] = move_toward(float(c[1]), 0.0, dt / 0.1)
		var hacia: Vector3 = pie_clava[sd][2] if pie_clava.has(sd) and pie_clava[sd].size() > 2 else Vector3.ZERO
		_clavo[sd] = c
		if float(c[1]) <= 0.0: continue
		var fi := skeleton.find_bone("foot_" + sd)
		var pie := skeleton.get_bone_global_pose(fi)
		var meta := skeleton.global_transform.affine_inverse() * (c[0] as Vector3)
		var cad := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd)).origin
		var rod := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
		var fuera := rod - (cad + pie.origin) * 0.5
		var fin := pie.origin.lerp(meta, c[1])
		if hacia != Vector3.ZERO:
			fuera = (skeleton.global_transform.affine_inverse().basis * hacia).normalized() * maxf(fuera.length(), 0.05)
			rod = (cad + fin) * 0.5 + fuera
		choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, fin, _dobla_bien(rod, fuera.normalized() if fuera.length() > 0.02 else pie.basis.y.normalized(), cad, fin))
		skeleton.set_bone_global_pose(fi, Transform3D(pie.basis, skeleton.get_bone_global_pose(fi).origin))
	pie_clava.clear()

## RODAR Y LEVANTARSE: lo que se ve pisa el suelo de verdad. Mientras sostienen los pies, la cadera baja hasta que la suela
## toca (al encoger las piernas baja el cuerpo, no suben los pies), y ninguna zapatilla queda por debajo del suelo.
var rueda := false
var rueda_pis := 0.0
var rueda_suelo := 0.0
var _suela := {}             # talón, bola y puntera de cada zapatilla, en su hueso
func suela_y(sd: String) -> float:
	var W := skeleton.global_transform
	var fi := skeleton.find_bone("foot_" + sd)
	var bi := skeleton.find_bone("ball_" + sd)
	if not _suela.has(sd):
		var rf := skeleton.get_bone_global_rest(fi)
		var rb := skeleton.get_bone_global_rest(bi)
		var base := rb.origin.y - 0.014
		_suela[sd] = [rf.affine_inverse() * Vector3(rf.origin.x, base, rf.origin.z - 0.045), rb.affine_inverse() * Vector3(rb.origin.x, base, rb.origin.z), rb.affine_inverse() * Vector3(rb.origin.x, base + 0.012, rb.origin.z + 0.085)]
	var pf := W * skeleton.get_bone_global_pose(fi)
	var pb := W * skeleton.get_bone_global_pose(bi)
	return minf((pf * (_suela[sd][0] as Vector3)).y, minf((pb * (_suela[sd][1] as Vector3)).y, (pb * (_suela[sd][2] as Vector3)).y))
func _sube_cadera(alto: float) -> void:
	var pv := skeleton.find_bone("pelvis")
	var t := skeleton.get_bone_global_pose(pv)
	t.origin += skeleton.global_transform.affine_inverse().basis * (Vector3.UP * alto)
	skeleton.set_bone_global_pose(pv, t)
var rueda_w := 1.0
var rueda_s := 0.0           # s desde que tocó / desde que se levanta
var rueda_lomo := 0.0        # 0..1 sostiene la espalda
var rueda_cede := 0.0        # 0..1 las piernas ceden al tocar desde alto
var rodando := false
var rueda_alza := false      # ya rodó y se pone de pie en el sitio
## hueso -> lo que hay de ahí a la piel (o la camiseta) por detrás
const LOMO := {"neck_01": 0.07, "upperarm_l": 0.07, "upperarm_r": 0.07, "spine_03": 0.10, "spine_02": 0.10, "spine_01": 0.10, "pelvis": 0.12}
var _pisa_r := {}            # pie -> [dónde apoyó (tobillo, mundo), cuándo da el paso]
var _cad_r := 0.0            # altura de la cadera al levantarse
var _cad_v := 0.0
var _alza_w := 0.0
func _alto_hueso(b: String) -> float:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(b)).origin).y
func _asienta_rueda() -> void:
	var dt := get_process_delta_time()
	var aire := minf(suela_y("l"), suela_y("r")) - rueda_suelo
	if aire > 0.0 and rueda_pis > 0.0: _sube_cadera(-minf(aire, 0.5) * rueda_pis)
	if rueda_cede > 0.0:                    # desde el primer instante de contacto baja la cadera, con los pies ya en el suelo
		var h := _alto_hueso("pelvis") - rueda_suelo
		_sube_cadera((minf(h, lerpf(0.92, 0.50, smoothstep(0.0, 0.10, rueda_s + 0.016))) - h) * rueda_cede)
	if rueda_lomo > 0.0:                    # rodando: la espalda toca el suelo, no pasa por encima
		var bajo := INF
		for b: String in LOMO: bajo = minf(bajo, _alto_hueso(b) - float(LOMO[b]))
		_sube_cadera(clampf(rueda_suelo - bajo, -0.25, 0.1) * rueda_lomo)
	for sd: String in ["l", "r"]:
		_suela_plana(sd)
		var hondo := rueda_suelo - suela_y(sd)
		if hondo <= 0.0: continue
		var pf := skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + sd))
		_pie_a(sd, pf.origin + skeleton.global_transform.affine_inverse().basis * (Vector3.UP * hondo * rueda_w), pf.basis)
	var falta := rueda_suelo - minf(suela_y("l"), suela_y("r"))      # pierna ya del todo encogida: sube el cuerpo
	if falta > 0.0: _sube_cadera(minf(falta, 0.15) * rueda_w)
	_levanta(dt)
	for sd: String in ["l", "r"]: _tope_tobillo(sd)
	# cuclilla tan honda que el pie no cabe: sube la cadera lo justo y el otro pie no se mueve
	for k in 2:
		var hl := rueda_suelo - suela_y("l")
		var hr := rueda_suelo - suela_y("r")
		if maxf(hl, hr) < 0.004: break
		var donde := {}
		for sd: String in ["l", "r"]:
			var gp := skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + sd))
			gp.origin += skeleton.global_transform.affine_inverse().basis * (Vector3.UP * maxf(hl if sd == "l" else hr, 0.0) * rueda_w)
			donde[sd] = gp
		_sube_cadera(minf(maxf(hl, hr), 0.12) * rueda_w)
		for sd: String in donde:
			_pie_a(sd, (donde[sd] as Transform3D).origin, (donde[sd] as Transform3D).basis)
			_dedos_planos(sd, _talon_alto.get(sd, 0.0))
	_manos_rodando()

## Ninguna mano atraviesa el suelo mientras rueda: se queda apoyada encima y el codo cede.
func _manos_rodando() -> void:
	var W := skeleton.global_transform
	var inv := W.affine_inverse()
	for sd: String in ["l", "r"]:
		var mi := skeleton.find_bone("hand_" + sd)
		var mano := skeleton.get_bone_global_pose(mi)
		var bajo := INF
		for b: String in ["hand_", "middle_01_", "middle_03_", "thumb_03_", "pinky_03_"]:
			bajo = minf(bajo, _alto_hueso(b + sd) - (0.035 if b == "hand_" else 0.014))
		var hondo := rueda_suelo - bajo
		if hondo > 0.0:
			var cod := skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin
			choque._ik("upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, mano.origin + inv.basis * (Vector3.UP * hondo * rueda_w), cod + inv.basis * Vector3.UP * 0.1)
			skeleton.set_bone_global_pose(mi, Transform3D(mano.basis, skeleton.get_bone_global_pose(mi).origin))

## PONERSE DE PIE tras rodar: cada pie se queda donde apoyó y luego da su paso, uno detrás de otro; la cadera sube con peso.
func _levanta(dt: float) -> void:
	var W := skeleton.global_transform
	if not rueda_alza and not rodando:
		_pisa_r = {}
		return
	if not rueda_alza:
		_alza_w = move_toward(_alza_w, 0.0, dt / 0.12)
		if rueda_pis >= 1.0 and rueda_s > 0.3 and _alza_w <= 0.0:      # los últimos fotogramas rodando: se apunta dónde queda cada pie
			for sd: String in ["l", "r"]:
				if suela_y(sd) - rueda_suelo < 0.03 and not _pisa_r.has(sd): _pisa_r[sd] = [W * skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + sd)).origin, -1.0]
		elif rueda_pis < 1.0: _pisa_r = {}
		_cad_r = _alto_hueso("pelvis") - rueda_suelo
		_cad_v = 1.5                       # sale ya empujando, con la inercia de la voltereta
		if _pisa_r.size() < 2 or rueda_pis < 1.0: return
	else: _alza_w = 1.0
	if _pisa_r.size() < 2: return
	var inv := W.affine_inverse()
	if rueda_alza:
		if float(_pisa_r.l[1]) < 0.0:          # primero, el pie que ha quedado más lejos de la cadera
			var c := W * skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin
			var dl := Vector2(c.x - _pisa_r.l[0].x, c.z - _pisa_r.l[0].z).length()
			var dr := Vector2(c.x - _pisa_r.r[0].x, c.z - _pisa_r.r[0].z).length()
			_pisa_r.l[1] = 0.05 if dl >= dr else 0.27
			_pisa_r.r[1] = 0.27 if dl >= dr else 0.05
		var h := _alto_hueso("pelvis") - rueda_suelo
		var ac := 125.0 * (h - _cad_r) - 19.0 * _cad_v
		_cad_v = minf(_cad_v + ac * dt, 2.6)
		_cad_r += _cad_v * dt
		var metas := {}
		for sd: String in ["l", "r"]:
			var pie := skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + sd))
			var t := W * pie.origin
			t.y -= suela_y(sd) - rueda_suelo
			var a: Vector3 = _pisa_r[sd][0]
			var u := clampf((rueda_s - float(_pisa_r[sd][1])) / 0.24, 0.0, 1.0)
			var d := Vector2(t.x - a.x, t.z - a.z).length()
			var m := a.lerp(t, smoothstep(0.0, 1.0, u))
			m.y += minf(d * 0.35, 0.09) * sin(PI * u)
			metas[sd] = [(W * pie.origin).lerp(m, rueda_w), pie.basis]
		_sube_cadera((_cad_r - h) * rueda_w)
		# en cuclillas la cadera va detrás de los talones y el pecho delante; se endereza según sube
		var bajo := clampf((0.88 - _cad_r) / 0.45, 0.0, 1.0) * smoothstep(0.0, 0.12, rueda_s) * rueda_w
		var rot := W.basis.orthonormalized()
		var fr := Vector3(rot.z.x, 0.0, rot.z.z).normalized()
		if bajo > 0.0:
			var pv := skeleton.find_bone("pelvis")
			var gp := skeleton.get_bone_global_pose(pv)
			var gira := Basis((rot.inverse() * Vector3.UP.cross(fr)).normalized(), deg_to_rad(38.0) * bajo)
			skeleton.set_bone_global_pose(pv, Transform3D(gira * gp.basis, gp.origin - inv.basis * (fr * 0.17 * bajo)))
			var cu := skeleton.find_bone("neck_01")       # la mirada sigue al frente
			var gc := skeleton.get_bone_global_pose(cu)
			skeleton.set_bone_global_pose(cu, Transform3D(Basis((rot.inverse() * Vector3.UP.cross(fr)).normalized(), -deg_to_rad(24.0) * bajo) * gc.basis, gc.origin))
		for sd: String in metas:
			var fuera := Vector3.UP.cross(fr) * (0.3 if sd == "l" else -0.3)
			_pie_a(sd, inv * (metas[sd][0] as Vector3), metas[sd][1], (rot.inverse() * (fr + fuera)).normalized() * smoothstep(0.0, 0.1, rueda_s))
	else:
		for sd: String in ["l", "r"]:
			var pie := skeleton.get_bone_global_pose(skeleton.find_bone("foot_" + sd))
			var w := W * pie.origin
			_pie_a(sd, inv * Vector3(_pisa_r[sd][0].x, w.y, _pisa_r[sd][0].z), pie.basis)

## La zapatilla que apoya se asienta entera, no de canto.
func _suela_plana(sd: String) -> void:
	var w := rueda_pis * rueda_w * (1.0 - smoothstep(0.02, 0.16, suela_y(sd) - rueda_suelo))
	if w <= 0.0: return
	var fi := skeleton.find_bone("foot_" + sd)
	var rot := skeleton.global_transform.basis.orthonormalized()
	var gp := skeleton.get_bone_global_pose(fi)
	var q := rot * (gp.basis.orthonormalized() * skeleton.get_bone_global_rest(fi).basis.orthonormalized().inverse())
	var lado := Vector3.UP.cross(q.z)
	if lado.length() < 0.3: return
	var g := Basis(q.z.normalized(), clampf(q.x.signed_angle_to(lado.normalized(), q.z.normalized()), -0.8, 0.8) * w)
	gp.basis = (rot.inverse() * g * rot) * gp.basis
	skeleton.set_bone_global_pose(fi, gp)

## Un tobillo no da más de sí: si la espinilla se echa más encima del pie, se despega el talón y se apoya en la bola.
const TOBILLO_MAX := 0.64
func tobillo_ang(sd: String) -> float:
	var fi := skeleton.find_bone("foot_" + sd)
	var gp := skeleton.get_bone_global_pose(fi)
	var q := gp.basis.orthonormalized() * skeleton.get_bone_global_rest(fi).basis.orthonormalized().inverse()
	var esp := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin - gp.origin
	return atan2(esp.dot(q.z), esp.dot(q.y))
## Con el talón en alto los dedos se doblan hacia delante y quedan planos en el suelo.
var _talon_alto := {}
func _dedos_planos(sd: String, w: float) -> void:
	if w <= 0.0: return
	var fi := skeleton.find_bone("foot_" + sd)
	var bi := skeleton.find_bone("ball_" + sd)
	var q := skeleton.get_bone_global_pose(fi).basis.orthonormalized() * skeleton.get_bone_global_rest(fi).basis.orthonormalized().inverse()
	var arr := (skeleton.global_transform.basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var de := q.z - arr * q.z.dot(arr)
	if de.length() < 0.2: return
	de = de.normalized()
	var b := skeleton.get_bone_global_pose(bi)
	var plano := Basis(arr.cross(de), arr, de) * skeleton.get_bone_global_rest(bi).basis.orthonormalized()
	var esc := b.basis.get_scale()
	skeleton.set_bone_global_pose(bi, Transform3D(Basis(b.basis.get_rotation_quaternion().slerp(plano.get_rotation_quaternion(), w)).scaled(esc), b.origin))

func _tope_tobillo(sd: String) -> void:
	_talon_alto[sd] = 0.0
	if suela_y(sd) - rueda_suelo > 0.12: return
	var fi := skeleton.find_bone("foot_" + sd)
	var bi := skeleton.find_bone("ball_" + sd)
	var subido := 0.0
	for k in 5:
		var sobra := (tobillo_ang(sd) - TOBILLO_MAX) * rueda_w
		if sobra < 0.01 or subido > 0.84: break
		sobra = minf(sobra, 0.85 - subido)
		subido += sobra
		var pie := skeleton.get_bone_global_pose(fi)
		var bola := skeleton.get_bone_global_pose(bi)
		var q := pie.basis.orthonormalized() * skeleton.get_bone_global_rest(fi).basis.orthonormalized().inverse()
		var g := Basis(q.x.normalized(), sobra)
		_pie_a(sd, bola.origin + g * (pie.origin - bola.origin), g * pie.basis)
		_dedos_planos(sd, clampf(subido / 0.25, 0.0, 1.0))
	_talon_alto[sd] = clampf(subido / 0.25, 0.0, 1.0)

func _pie_a(sd: String, meta: Vector3, base: Basis, rumbo := Vector3.ZERO) -> void:
	var fi := skeleton.find_bone("foot_" + sd)
	var cad := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd)).origin
	var rod := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
	var fuera := rod - (cad + skeleton.get_bone_global_pose(fi).origin) * 0.5
	var hacia := fuera.normalized() if fuera.length() > 0.02 else (skeleton.global_transform.basis.inverse() * zanc_rumbo).normalized()
	hacia = (hacia * (1.0 - rumbo.length()) + rumbo).normalized()
	choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, meta, (cad + meta) * 0.5 + hacia * 0.4)
	skeleton.set_bone_global_pose(fi, Transform3D(base, skeleton.get_bone_global_pose(fi).origin))

func _piernas_vivas(w: float) -> void:
	var W := skeleton.global_transform
	var k := maxf(W.basis.get_scale().y, 0.1)
	for sd: String in ["l", "r"]:
		var fi := skeleton.find_bone("foot_" + sd)
		var pie := skeleton.get_bone_global_pose(fi)
		var bola := skeleton.get_bone_global_pose(skeleton.find_bone("ball_" + sd)).origin
		var cad := skeleton.get_bone_global_pose(skeleton.find_bone("thigh_" + sd)).origin
		var rod := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
		var a := cad.distance_to(rod)
		var b := rod.distance_to(pie.origin)
		var meta := pie.origin
		var bm := bola
		if suelo_y > -INF:
			var hunde := maxf(suelo_y + 0.014 - (W * bola).y, suelo_y + 0.085 - (W * pie.origin).y) / k
			if hunde > 0.0:
				meta.y += hunde
				bm.y += hunde
		var largo := sqrt(a * a + b * b + 2.0 * a * b * cos(RODILLA_MIN))
		if meta.distance_to(cad) > largo: meta = cad + (meta - cad).normalized() * largo
		if pivotando:      # una rodilla no se cierra del todo: el pie pasa recogido, no pegado a la cadera
			var corto := sqrt(a * a + b * b - 2.0 * a * b * cos(deg_to_rad(44.0)))
			if meta.distance_to(cad) < corto: meta = cad + (meta - cad).normalized() * corto
		var fuera := rod - (cad + pie.origin) * 0.5
		var mal := pivotando and fuera.length() > 0.02 and _dobla_bien(rod, fuera.normalized(), cad, pie.origin) != rod + fuera.normalized() * 0.1
		if not mal and meta.distance_squared_to(pie.origin) < 0.000001: continue
		choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, pie.origin.lerp(meta, w), _dobla_bien(rod, fuera.normalized() if fuera.length() > 0.02 else skeleton.get_bone_global_pose(fi).basis.y.normalized(), cad, pie.origin.lerp(meta, w)))
		skeleton.set_bone_global_pose(fi, Transform3D(pie.basis, skeleton.get_bone_global_pose(fi).origin))
		_estira_hueso("foot_" + sd, "ball_" + sd, bm - skeleton.get_bone_global_pose(fi).origin, w)      # la puntera se queda donde pisaba

## ESPRINT (assets/mocap/cuerpo/esprint.json): una zancada real de cuerpo entero en bucle. El BodyRig pone cuánto manda, por dónde va
## la zancada y cuánto mide; aquí solo se alarga el paso de la toma hasta la velocidad que lleva, para que el pie que pisa no patine.
var zanc: ClipCuerpo
var zanc_w := 0.0
var zanc_fase := 0.0         # 0 = pisa el izquierdo, 0.5 = pisa el derecho
var zanc_largo := 3.2        # metros por zancada completa
var zanc_suelo := Vector3.ZERO
var zanc_rumbo := Vector3.FORWARD
func _zancada_real() -> void:
	if zanc == null: zanc = ClipCuerpo.carga("esprint")
	if zanc == null or zanc_w <= 0.0 or choque == null: return
	zanc.aplica(skeleton, fposmod(zanc_fase, 1.0) * zanc.dur, zanc_w, zanc_suelo, zanc_rumbo)
	var inv := skeleton.global_transform.affine_inverse()
	var fr := (inv.basis * zanc_rumbo).normalized()
	var esc := skeleton.global_transform.basis.get_scale().y
	var k := clampf(zanc_largo / (zanc.zancada * esc), 0.6, 1.35) - 1.0
	var o := inv * zanc_suelo
	for sd: String in ["l", "r"]:
		var fi := skeleton.find_bone("foot_" + sd)
		var fp := skeleton.get_bone_global_pose(fi)
		var rod := skeleton.get_bone_global_pose(skeleton.find_bone("calf_" + sd)).origin
		choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, fp.origin + fr * (fp.origin - o).dot(fr) * k * zanc_w, rod + fr * 0.1)
		skeleton.set_bone_global_pose(fi, Transform3D(fp.basis, skeleton.get_bone_global_pose(fi).origin))

var capa_suelo := Vector3.ZERO
var capa_rumbo := Vector3.FORWARD
var escalera: AtletaEscalera         # pies clavados en los peldaños al bajar escaleras
var baja_escalera: Escalera
var subida: AtletaSubida             # pies clavados al subir un muro bajo
var sube_muro: Subida
var muro: AtletaMuro                   # correr por la pared
var muro_n := Vector3.ZERO
var muro_p := Vector3.ZERO
var muro_v := Vector3.ZERO
var choque: AtletaChoque           # nada atraviesa nada (sólo el atleta del jugador)
var suelo_pies := {}
var pie_falta := {}                    # lado -> cuánto tiene que subir el tobillo porque ya no flexiona más (talón arriba)
var suelo_manos := {}                  # lado -> altura del suelo bajo esa mano
## Tobillo cuando el pie no pisa (rad, negativo = estirado de puntillas): lo pone el BodyRig en los saltos.
var tob_libre := 0.0
var _tob := {}                         # lado -> flexión actual del tobillo (rad): + puntera hacia la espinilla
const TOB_DORSI := 0.72                # ~41°: puntera hacia la espinilla
const TOB_PLANTAR := -1.05             # ~60°: pie estirado
# Zapatilla medida en la malla (m, modelo de 1,85): altura del tobillo, talón, metatarso y punta
const PIE_ALTO := 0.0955
## Zancada (0-1, lo pone la carrera en cada fotograma): el pie viaja abierto por el aire y pisa con la punta algo hacia fuera.
## En carrera real casi todos pisan entre 11° hacia fuera y 6° hacia dentro, y la tibia llega girada hacia fuera al despegue.
var zancada := 0.0
var _zanc := {"l": 0.0, "r": 0.0}
const PIE_FUERA := 0.27      # por el aire, radianes (~15°)
const PIE_PISA := 0.23       # al pisar (~13°): las puntas, algo abiertas
const PIE_TALON := -0.08
const PIE_BOLA := 0.139
const PIE_PUNTA := 0.232
var reposo := 0.0                       # 0..1 de pie y quieto: puntas hacia fuera, suela plana y mano medio cerrada
const REPOSO_PUNTA := 0.40

## El tobillo trabaja: el pie deja de ir soldado a la espinilla. Con la planta en el suelo se queda
## plano aunque la pierna se incline; de rodillas o tendido, el empeine o los dedos descansan en el
## suelo; y nunca hay una parte de la zapatilla por debajo de él. Sólo gira dentro de lo que da un
## tobillo humano.
func _tobillos() -> void:
	var g := skeleton.global_transform
	var rot := g.basis.orthonormalized()
	var esc := g.basis.get_scale().y
	var dt := get_process_delta_time()
	for sd in ["l", "r"]:
		var fi := skeleton.find_bone("foot_" + sd)
		if fi < 0:
			continue
		var act: float = _tob.get(sd, 0.0)
		var meta := tob_libre
		var gp := skeleton.get_bone_global_pose(fi)
		var r := rot * (gp.basis.orthonormalized() * skeleton.get_bone_global_rest(fi).basis.orthonormalized().inverse())
		var recto := 0.0
		if pie_vuela.has(sd):
			recto = float(pie_vuela[sd][2])
			var pf: Vector3 = ((pie_vuela[sd][0] as Vector3).normalized() * cos(float(pie_vuela[sd][1])) + Vector3.UP * sin(float(pie_vuela[sd][1]))).normalized()
			var px := Vector3.UP.cross(pf).normalized()
			var rv := Basis(r.get_rotation_quaternion().slerp(Basis(px, pf.cross(px), pf).get_rotation_quaternion(), recto))
			gp.basis = (rot.inverse() * rv * r.inverse() * rot) * gp.basis
			r = rv
			skeleton.set_bone_global_pose(fi, gp)
		if pie_rumbo.has(sd):
			var plan := Vector3(r.z.x, 0.0, r.z.z)
			if plan.length() > 0.2:
				var gira := clampf(plan.signed_angle_to(pie_rumbo[sd][0], Vector3.UP), -0.7, 0.7) * float(pie_rumbo[sd][1])
				gp.basis = Basis((rot.inverse() * Vector3.UP).normalized(), gira) * gp.basis
				r = Basis(Vector3.UP, gira) * r
				skeleton.set_bone_global_pose(fi, gp)
		if reposo > 0.0:
			var pr := Vector3(r.z.x, 0.0, r.z.z)
			var fq := Vector3(rot.z.x, 0.0, rot.z.z)
			if pr.length() > 0.25 and fq.length() > 0.2:
				var gq := clampf((REPOSO_PUNTA if sd == "l" else -REPOSO_PUNTA) - fq.signed_angle_to(pr, Vector3.UP), -0.5, 0.5) * reposo
				var bq := Basis(Vector3.UP, gq)
				var rq := bq * r
				var lado := rq.z.cross(Vector3.UP) * -1.0            # la suela no se queda apoyada sobre un canto
				bq = Basis(rq.z.normalized(), clampf(rq.x.signed_angle_to(lado.normalized(), rq.z), -0.25, 0.25) * reposo) * bq
				gp.basis = (rot.inverse() * bq * rot) * gp.basis
				r = bq * r
				skeleton.set_bone_global_pose(fi, gp)
		if zancada > 0.0:
			var alto := 1.0
			if suelo_pies.has(sd):
				alto = ((g * gp.origin).y - float(suelo_pies[sd][0])) / esc - PIE_ALTO + minf(r.z.y * PIE_BOLA, r.z.y * PIE_TALON)
			_zanc[sd] = lerpf(float(_zanc[sd]), smoothstep(0.055, 0.15, alto), 1.0 - exp(-60.0 * dt))
			var pl := Vector3(r.z.x, 0.0, r.z.z)
			var fr := Vector3(rot.z.x, 0.0, rot.z.z)
			if pl.length() > 0.25 and fr.length() > 0.2:
				var quiere := (1.0 if sd == "l" else -1.0) * lerpf(PIE_PISA, PIE_FUERA, float(_zanc[sd]))
				var gz := clampf(quiere - fr.signed_angle_to(pl, Vector3.UP), -0.35, 0.35) * zancada * smoothstep(0.25, 0.6, pl.length())
				gp.basis = Basis((rot.inverse() * Vector3.UP).normalized(), gz) * gp.basis
				r = Basis(Vector3.UP, gz) * r
				skeleton.set_bone_global_pose(fi, gp)
		elif reposo <= 0.0 and not pie_rumbo.has(sd) and not foot_dirs.has(sd) and suelo_pies.has(sd):
			# en los pasos de entrada y salida de un movimiento la captura mete la punta hacia dentro: el pie que apoya se abre un poco
			var cerca := 1.0 - smoothstep(0.12, 0.30, ((g * gp.origin).y - float(suelo_pies[sd][0])) / esc)
			var pq := Vector3(r.z.x, 0.0, r.z.z)
			var fz := Vector3(rot.z.x, 0.0, rot.z.z)
			var firme := cerca * smoothstep(0.75, 0.95, rot.y.y) * smoothstep(0.5, 0.8, r.y.y)
			if firme > 0.0 and pq.length() > 0.5 and fz.length() > 0.2:
				var s_ := 1.0 if sd == "l" else -1.0
				var ang := fz.signed_angle_to(pq, Vector3.UP) * s_
				var gi := clampf(PIE_PISA - ang, 0.0, 0.45) * smoothstep(-1.2, -0.7, ang) * firme * s_
				gp.basis = Basis((rot.inverse() * Vector3.UP).normalized(), gi) * gp.basis
				r = Basis(Vector3.UP, gi) * r
				skeleton.set_bone_global_pose(fi, gp)
		var ad: Vector3 = r.z                          # del talón a la punta
		var ar: Vector3 = r.y                          # de la suela al empeine
		var lat: Vector3 = r.x
		if suelo_pies.has(sd) and not foot_dirs.has(sd):
			var y0: float = suelo_pies[sd][0]
			var asienta: float = suelo_pies[sd][1]
			var tob := (g * gp.origin).y - y0
			if tob < 0.45 * esc:
				meta = _flex(ad, ar, lat, tob / esc, asienta, act)
		var mp: float = media_planta.get(sd, 0.0)
		if mp > 0.0:
			meta = lerpf(meta, _de_puntas(ad, ar, lat, ((g * gp.origin).y - float(suelo_pies[sd][0])) / esc if suelo_pies.has(sd) else 0.17, act), mp)
		meta *= 1.0 - recto
		act = move_toward(act, meta, 26.0 * dt) if dt > 0.0 else act
		_tob[sd] = act
		var falta := 0.0
		var sobra := INF                   # aire entre la suela y el suelo
		if suelo_pies.has(sd) and not foot_dirs.has(sd):
			sobra = _aire(ad, ar, lat, ((g * gp.origin).y - float(suelo_pies[sd][0])) / esc, act) * esc
			falta = clampf(-sobra - 0.004, 0.0, 0.16) * (1.0 - mp)      # de media planta la punta se dobla: no hay que subir el pie
		# sube al momento y baja despacio, y sólo lo que sobra: si no, el pie se hundía y salía en cada fotograma y la rodilla temblaba
		var antes: float = pie_falta.get(sd, 0.0)
		pie_falta[sd] = minf(antes + falta, 0.16) if falta > 0.0 else move_toward(antes, 0.0, clampf((sobra - 0.001) * 0.5, 0.0, dt * 0.5))
		if absf(act) > 0.002:
			var eje := (rot.inverse() * lat).normalized()
			skeleton.set_bone_global_pose(fi, Transform3D(Basis(eje, -act) * gp.basis, gp.origin))
		var bi := skeleton.find_bone("ball_" + sd)
		if mp > 0.0 and bi >= 0:      # los dedos se quedan planos en el suelo
			var cae := asin(clampf(-(Basis(lat, -act) * ad).y, -1.0, 1.0))
			var bp := skeleton.get_bone_global_pose(fi) * skeleton.get_bone_rest(bi)      # desde el reposo: el giro no se acumula
			skeleton.set_bone_global_pose(bi, Transform3D(Basis((rot.inverse() * lat).normalized(), -clampf(cae, 0.0, 1.05) * mp) * bp.basis, bp.origin))
			_dedos[sd] = true
		elif _dedos.has(sd) and bi >= 0:
			skeleton.reset_bone_pose(bi)
			_dedos.erase(sd)

## Flexión más pequeña (o la que asienta la planta) que deja la zapatilla entera por encima del suelo.
func _flex(ad: Vector3, ar: Vector3, lat: Vector3, alto: float, asienta: float, act: float) -> float:
	var mejor := 0.0
	var coste := INF
	var plano := clampf(1.0 - (alto - PIE_ALTO - 0.01) / 0.06, 0.0, 1.0) * asienta
	for i in 25:
		var a := lerpf(TOB_PLANTAR, TOB_DORSI, float(i) / 24.0)
		var q := Basis(lat, -a)
		var d := q * ad
		var u := q * ar
		var talon := alto + d.y * PIE_TALON - u.y * PIE_ALTO
		var bola := alto + d.y * PIE_BOLA - u.y * PIE_ALTO
		var punta := alto + d.y * PIE_PUNTA - u.y * (PIE_ALTO - 0.012)
		var emp := alto + d.y * PIE_PUNTA * 0.9 - u.y * 0.045
		var dentro := maxf(0.0, -minf(minf(talon, bola), minf(punta, emp)))
		var c := dentro * 60.0 + absf(a - tob_libre) * 0.12 * (1.0 - plano) + absf(a - act) * 0.3
		if ar.y > 0.0:
			c += absf(talon - bola) * 9.0 * plano
		if c < coste:
			coste = c
			mejor = a
	return mejor

## Tobillo que deja el metatarso en el suelo con el talón arriba.
var _dedos := {}
func _de_puntas(ad: Vector3, ar: Vector3, lat: Vector3, alto: float, act: float) -> float:
	var mejor := 0.0
	var coste := INF
	for i in 41:
		var a := lerpf(TOB_PLANTAR, TOB_DORSI + 0.2, float(i) / 40.0)
		var q := Basis(lat, -a)
		var c := absf(a - act) * 0.02 + absf(alto + (q * ad).y * PIE_BOLA - (q * ar).y * PIE_ALTO) + (0.3 if (q * ad).y > 0.0 or (q * ar).y < 0.0 else 0.0)
		if c < coste:
			coste = c
			mejor = a
	return mejor

## Aire que queda bajo la zapatilla (negativo si está hundida).
func _aire(ad: Vector3, ar: Vector3, lat: Vector3, alto: float, a: float) -> float:
	var q := Basis(lat, -a)
	var d := q * ad
	var u := q * ar
	return minf(minf(alto + d.y * PIE_TALON - u.y * PIE_ALTO, alto + d.y * PIE_BOLA - u.y * PIE_ALTO),
		minf(alto + d.y * PIE_PUNTA - u.y * (PIE_ALTO - 0.012), alto + d.y * PIE_PUNTA * 0.9 - u.y * 0.045))

## Hacia dónde mira la palma (con `b`, la base de la mano).
## Deslizándose: lado -> [altura del suelo (-INF: mano en el aire), peso]. Lo pone el BodyRig.
var mano_roza := {}
var mano_cara := {}                     # lado -> peso: palma delante de la cara, codo contra el pecho
const CARA := Vector3(0.055, 0.0, 0.128)  # la muñeca, desde el hueso de la cabeza: al lado, arriba, delante
const MUNECA_AIRE := 0.45               # la del aire va casi recta
var _mun := {}                          # lado -> giro de la muñeca del fotograma anterior
const MUNECA_EXT := 1.0                 # ~57°: lo que se dobla cómoda una muñeca

## Hacia dónde mira la cara (en el esqueleto)
func _frente() -> Vector3:
	var f := skeleton.get_bone_global_rest(skeleton.find_bone("ball_l")).origin - skeleton.get_bone_global_rest(skeleton.find_bone("foot_l")).origin
	f = Vector3(f.x, 0.0, f.z).normalized()
	var ci := skeleton.find_bone("Head")
	return (skeleton.get_bone_global_pose(ci).basis.orthonormalized() * skeleton.get_bone_global_rest(ci).basis.orthonormalized().inverse() * f).normalized()

## Una mano protege la cara: la palma a un palmo de la nariz, el codo recogido contra el pecho.
func _protege(sd: String, w: float) -> void:
	var g := skeleton.global_transform
	var cab := skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var fr := _frente()
	var arriba := cab.basis.y.normalized()
	var ho := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd)).origin
	var co := skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin
	var ma := skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
	var lat := (ho - cab.origin); lat = (lat - arriba * lat.dot(arriba) - fr * lat.dot(fr)).normalized()
	var meta := cab.origin + fr * CARA.z + arriba * CARA.y + lat * CARA.x
	var polo := (-arriba * 0.7 - fr * 0.6 + lat).normalized()
	var antes := (co - (ho + ma) * 0.5).normalized()
	var otras := hand_goals
	hand_goals = {sd: [g * ma.lerp(meta, w), (g.basis * antes.slerp(polo, w)).normalized()]}
	_hand_ik(g.affine_inverse())
	hand_goals = otras
	# el antebrazo gira para que la palma mire a la cara
	var li := skeleton.find_bone("lowerarm_" + sd)
	var hi := skeleton.find_bone("hand_" + sd)
	var lp := skeleton.get_bone_global_pose(li)
	var fa := (skeleton.get_bone_global_pose(hi).origin - lp.origin).normalized()
	var recta := lp.basis.orthonormalized() * skeleton.get_bone_rest(hi).basis.orthonormalized()
	var pal := _palma(recta, sd); pal = (pal - fa * pal.dot(fa)).normalized()
	var q := -fr; q = (q - fa * q.dot(fa)).normalized()
	lp.basis = Basis(fa, pal.signed_angle_to(q, fa) * w) * lp.basis
	skeleton.set_bone_global_pose(li, lp)
	var hp := skeleton.get_bone_global_pose(hi)
	var de := hp.basis.get_rotation_quaternion()
	recta = lp.basis.orthonormalized() * skeleton.get_bone_rest(hi).basis.orthonormalized()
	var eje := fa.cross(-fr)
	if eje.length() > 0.05:                  # los dedos se curvan un poco hacia la cara
		recta = Basis(eje.normalized(), 0.42) * recta
	hp.basis = Basis(de.slerp(recta.get_rotation_quaternion(), w)).scaled(hp.basis.get_scale())
	skeleton.set_bone_global_pose(hi, hp)

## Últimas en resolverse: la mano sigue al antebrazo y sólo se dobla lo que da una muñeca. La que roza el
## suelo lleva la palma hacia abajo y las yemas tocando; el giro lo hace el antebrazo, no la muñeca.
## Mano al correr: prolongación recta del antebrazo, el pulgar hacia arriba (mira al hombro con el codo a 90°) y la palma
## hacia el cuerpo. Gira el antebrazo, no la muñeca.
var _corre := 0.0
var sale_w := 0.0                       # arrancando: la mano ya va de canto, con la palma hacia el muslo, lista para tirar
func _mano_corre() -> void:
	for sd in ["l", "r"]:
		var libre := _corre * (1.0 - clampf((mano_fija.x if sd == "l" else mano_fija.y) * 2.5, 0.0, 1.0))      # apoyada en algo: manda la palma
		if libre <= 0.0: continue
		var li := skeleton.find_bone("lowerarm_" + sd)
		var hi := skeleton.find_bone("hand_" + sd)
		var lp := skeleton.get_bone_global_pose(li)
		var hp := skeleton.get_bone_global_pose(hi)
		var hombro := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd)).origin
		var fa := (hp.origin - lp.origin).normalized()
		# la palma mira al muslo: el pulgar arriba con el codo doblado y delante con el brazo colgando
		var der := skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_r")).origin - skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_l")).origin
		var dentro := der.normalized().cross(fa)
		var arriba := hombro - lp.origin
		arriba -= fa * arriba.dot(fa)
		var dobla := smoothstep(0.05, 0.16, arriba.length())
		if dentro.length() > 0.2: arriba = dentro.normalized().lerp(arriba.normalized(), dobla * (1.0 - sale_w))
		elif arriba.length() < 0.05: continue
		arriba = (arriba - fa * arriba.dot(fa)).normalized()
		var hr := skeleton.get_bone_rest(hi).basis
		var i := skeleton.get_bone_rest(skeleton.find_bone("index_01_" + sd)).origin
		var q := skeleton.get_bone_rest(skeleton.find_bone("pinky_01_" + sd)).origin
		var recta := lp.basis.orthonormalized() * hr.orthonormalized()
		var canto := recta * (i - q)
		canto = (canto - fa * canto.dot(fa)).normalized()
		var gira := Basis(fa, clampf(canto.signed_angle_to(arriba, fa), -1.3 - 0.5 * sale_w, 1.3 + 0.5 * sale_w) * libre)
		lp.basis = gira * lp.basis
		skeleton.set_bone_global_pose(li, lp)
		recta = lp.basis.orthonormalized() * hr.orthonormalized()
		var medio := (recta * skeleton.get_bone_rest(skeleton.find_bone("middle_01_" + sd)).origin).normalized()
		var ax := medio.cross(fa)
		if ax.length() > 0.001:
			recta = Basis(ax.normalized(), medio.angle_to(fa) * 0.85 * libre) * recta
		recta = Basis(hp.basis.get_rotation_quaternion().slerp(recta.get_rotation_quaternion(), smoothstep(0.0, 1.0, libre / maxf(_corre, 0.01))))
		skeleton.set_bone_global_pose(hi, Transform3D(recta * Basis.from_scale(hp.basis.get_scale()), hp.origin))

func _munecas() -> void:
	if muneca_rueda:
		_tope_munecas()
	if mano_roza.is_empty():
		_mun.clear()
		return
	var g := skeleton.global_transform
	for sd: String in mano_roza:             # la malla tiene el hombro más alto que el BodyRig: la mano baja hasta rozar
		var m := g * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)).origin
		var sobra: float = (m.y - float(mano_roza[sd][0]) - 0.1) * float(mano_roza[sd][1]) if float(mano_roza[sd][0]) > -1e6 else 0.0
		if sobra > 0.004:
			var ho := g * skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd)).origin
			var co := g * skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin
			var otras := hand_goals
			hand_goals = {sd: [m + Vector3.DOWN * sobra, (co - (ho + m) * 0.5).normalized()]}
			_hand_ik(g.affine_inverse())
			hand_goals = otras
	for sd: String in mano_cara:
		_protege(sd, float(mano_cara[sd]))
	var rot := g.basis.orthonormalized()
	for sd: String in mano_roza:
		var y0: float = mano_roza[sd][0]
		var w: float = mano_roza[sd][1]
		var hi := skeleton.find_bone("hand_" + sd)
		var li := skeleton.find_bone("lowerarm_" + sd)
		var hp := skeleton.get_bone_global_pose(hi)
		var lp := skeleton.get_bone_global_pose(li)
		var esc := hp.basis.get_scale()
		var medio := skeleton.get_bone_rest(skeleton.find_bone("middle_01_" + sd)).origin.normalized()
		var fa := (rot * (hp.origin - lp.origin)).normalized()
		var recta := lp.basis.orthonormalized() * skeleton.get_bone_rest(hi).basis.orthonormalized()
		if y0 > -1e6 and w > 0.0:
			var alto := (g * hp.origin).y - y0
			var h := Vector3(fa.x, 0.0, fa.z)
			var baja := asin(clampf(-fa.y, -1.0, 1.0))                    # cuánto apunta hacia abajo el antebrazo
			if h.length() > 0.05:
				h = h.normalized()
				var toca := asin(clampf((alto - 0.02) / 0.17, 0.0, 1.0))  # las yemas llegan al suelo
				var cae := maxf(minf(toca, maxf(baja, 0.0)), baja - MUNECA_EXT)
				var dorso := h * sin(baja) + Vector3.UP * cos(baja)       # el del antebrazo, en el mismo plano
				var dn := rot * -_palma(recta, sd)
				dn = (dn - fa * dn.dot(fa)).normalized()
				var gira := dn.signed_angle_to(dorso, fa) * w
				lp.basis = (rot.inverse() * Basis(fa, gira) * rot) * lp.basis
				skeleton.set_bone_global_pose(li, lp)
				recta = lp.basis.orthonormalized() * skeleton.get_bone_rest(hi).basis.orthonormalized()
				var f := rot * (recta * medio)
				var q := h * cos(cae) + Vector3.DOWN * sin(cae)
				var eje := f.cross(q)
				var hb := recta
				if eje.length() > 0.001:
					hb = rot.inverse() * Basis(eje.normalized(), f.angle_to(q)) * rot * recta
				var de := hp.basis.get_rotation_quaternion()
				hp.basis = Basis(de.slerp(hb.orthonormalized().get_rotation_quaternion(), w)).scaled(esc)
		var dif := (recta.get_rotation_quaternion().inverse() * hp.basis.get_rotation_quaternion()).normalized()
		if dif.w < 0.0: dif = -dif
		var tope := lerpf(MUNECA_AIRE, MUNECA_EXT, w)
		if dif.get_angle() > tope:
			dif = Quaternion().slerp(dif, tope / dif.get_angle())
		if _mun.has(sd):                      # y gira a velocidad de muñeca, sin saltos
			var va: float = (_mun[sd] as Quaternion).angle_to(dif)
			if va > 0.001: dif = (_mun[sd] as Quaternion).slerp(dif, minf(1.0, 5.0 * get_process_delta_time() / va))
		_mun[sd] = dif
		hp.basis = Basis(recta.get_rotation_quaternion() * dif).scaled(esc)
		skeleton.set_bone_global_pose(hi, hp)

func _palma(b: Basis, sd: String) -> Vector3:
	var m := skeleton.get_bone_rest(skeleton.find_bone("middle_01_" + sd)).origin
	var i := skeleton.get_bone_rest(skeleton.find_bone("index_01_" + sd)).origin
	var q := skeleton.get_bone_rest(skeleton.find_bone("pinky_01_" + sd)).origin
	return (b * (m.cross(i - q) * (1.0 if sd == "l" else -1.0))).normalized()

## Hacia dónde apunta el codo de una mano sujeta: cambia poco a poco al pasar de apoyada a suelta.
func _codo_firme(sd: String, meta: Vector3) -> Vector3:
	if not _firme.has(sd):
		return meta
	var c: Vector3 = _firme[sd][3]
	var a := c.angle_to(meta)
	return meta if a < 0.001 or a > 3.1 else c.slerp(meta, minf(2.5 * get_process_delta_time() / a, 1.0)).normalized()

## Rodando, el cuerpo adelanta a la mano apoyada: cuando la muñeca ya no da más, se levanta el talón de la palma y
## quedan las yemas en el suelo, hasta que la mano se va con el brazo.
var muneca_rueda := false
const MUNECA_CARGA := 1.3               # ~75°: tope de una muñeca con peso encima
func _manos_ceden(sk_inv: Transform3D) -> void:
	var g := skeleton.global_transform
	for vuelta in 3:
		var metas := {}
		for sd: String in suelo_manos:
			if not hand_goals.has(sd):
				continue
			var hp := (g * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + sd)))
			var ante := (hp.origin - (g * skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd))).origin).normalized()
			var dedos := ((g * skeleton.get_bone_global_pose(skeleton.find_bone("middle_01_" + sd))).origin - hp.origin).normalized()
			var dobla := ante.angle_to(dedos)
			if dobla <= MUNECA_CARGA + 0.02 or dobla > 3.0:
				continue
			dedos = dedos.rotated(dedos.cross(ante).normalized(), dobla - MUNECA_CARGA)
			var falta := maxf(float(suelo_manos[sd]) + 0.02 - (hp.origin.y + dedos.y * 0.17), 0.0)
			var pal := _palma(hp.basis, sd)
			metas[sd] = [hp.origin + Vector3.UP * falta, hand_goals[sd][1], dedos, (pal - dedos * pal.dot(dedos)).normalized()]
		if metas.is_empty():
			return
		var otras := hand_goals
		hand_goals = metas
		_hand_ik(sk_inv)
		hand_goals = otras

## Último paso: ninguna muñeca pasa del tope mientras rueda.
func _tope_munecas() -> void:
	for sd: String in ["l", "r"]:
		var hi := skeleton.find_bone("hand_" + sd)
		var hp := skeleton.get_bone_global_pose(hi)
		var ante := (hp.origin - skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd)).origin).normalized()
		var dedos := (skeleton.get_bone_global_pose(skeleton.find_bone("middle_01_" + sd)).origin - hp.origin).normalized()
		var dobla := ante.angle_to(dedos)
		if dobla > MUNECA_CARGA and dobla < 3.1:
			hp.basis = Basis(dedos.cross(ante).normalized(), dobla - MUNECA_CARGA) * hp.basis
			skeleton.set_bone_global_pose(hi, hp)

## Una mano que llegaría a meterse en el suelo se apoya en él: muñeca por encima y dedos extendidos
## sobre la superficie.
func _manos_suelo() -> void:
	var g := skeleton.global_transform
	for sd in suelo_manos:
		if hand_goals.has(sd):
			continue
		var hi := skeleton.find_bone("hand_" + sd)
		var mi := skeleton.find_bone("middle_01_" + sd)
		if hi < 0 or mi < 0:
			continue
		var y0: float = suelo_manos[sd]
		var hp := g * skeleton.get_bone_global_pose(hi)
		var dedos := ((g * skeleton.get_bone_global_pose(mi)).origin - hp.origin).normalized()
		var alto := hp.origin.y - y0
		if minf(alto - 0.05, alto + dedos.y * 0.17 - 0.025) > 0.0:
			if manos_firmes and _firme.has(sd):
				# Al despegarse, lo que se había sujetado se devuelve poco a poco (sin brinco)
				var resto: Vector3 = (_firme[sd][2] as Vector3).move_toward(Vector3.ZERO, 0.6 * get_process_delta_time())
				if resto.length() < 0.002:
					_firme.erase(sd)
					continue
				var co := (g * skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_" + sd))).origin
				var ho := (g * skeleton.get_bone_global_pose(skeleton.find_bone("upperarm_" + sd))).origin
				var cd := _codo_firme(sd, (co - (ho + hp.origin) * 0.5).normalized())
				hand_goals[sd] = [hp.origin + resto, cd, dedos, _palma(hp.basis, sd)]
				_firme[sd] = [hp.origin + resto, _firme[sd][1], resto, cd]
			continue
		var plano := Vector3(dedos.x, 0.0, dedos.z)
		if plano.length() < 0.15:
			plano = -(_joints["pelvis"] as Node3D).global_basis.z
			plano.y = 0.0
		var y := maxf(alto, 0.052)
		plano = plano.normalized() * 0.17
		plano.y = maxf(-(y - 0.03), minf(dedos.y * 0.17, 0.0))
		var sp: Node3D = _joints["spine"]
		var pal := _palma(hp.basis, sd)
		var en := Vector3(hp.origin.x, y0 + y, hp.origin.z)
		var codo := (Vector3.UP * 0.7 + sp.global_basis.z * 0.5 + sp.global_basis.x * (0.5 if sd == "r" else -0.5)).normalized()
		if manos_firmes:
			# La palma ya apoyada carga peso: ni patina ni gira de golpe aunque el brazo se recoloque
			codo = _codo_firme(sd, codo)
			var dt := get_process_delta_time()
			if _firme.has(sd) and (_firme[sd][0] as Vector3).distance_to(en) < 0.25:
				var f0: Vector3 = _firme[sd][0]
				en = Vector3(f0.x, en.y, f0.z).move_toward(en, 0.25 * dt)
				var d0: Vector3 = _firme[sd][1]
				var giro := d0.signed_angle_to(plano, Vector3.UP)
				plano = plano.rotated(Vector3.UP, -giro + clampf(giro, -1.5 * dt, 1.5 * dt))
			_firme[sd] = [en, Vector3(plano.x, 0.0, plano.z).normalized(), Vector3(en.x - hp.origin.x, 0.0, en.z - hp.origin.z), codo]
		hand_goals[sd] = [en, codo, plano.normalized(), Vector3.UP if pal.y > 0.35 else Vector3.DOWN]

## Dónde está la puntera de un pie de la malla.
func punta(sd: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("ball_" + sd)).origin
