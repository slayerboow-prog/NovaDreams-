class_name WorldKit
extends RefCounted
## Kit de construcción del mundo abierto, pensado para móvil: toda la geometría se FUSIONA por
## trozo de terreno (48 m) y material en una sola malla, y las colisiones de cada trozo van en un
## único StaticBody con formas simples (cajas, cilindros). Miles de piezas = pocas decenas de
## llamadas de dibujo. Los trozos lejanos se ocultan por distancia (la niebla los funde).
##
## Uso: kit.box(...), kit.rock(...), kit.cyl(...)... y al final kit.commit().

const CHUNK := 96.0                    # trozos grandes: menos mallas y llamadas de dibujo en móvil
const VIS_END := 300.0                 # distancia a la que se oculta un trozo
## Copas de árbol que se mecen con el viento (vértices, sin coste de CPU)
const WIND_MATS := ["foliage", "pine", "jungle_leaf", "jungle_leaf_l"]
## Materiales planos, emisivos o de cristal: no proyectan sombra (ahorran el pase de sombras en móvil)
const NO_SHADOW := ["asphalt", "sidewalk", "sand", "seabed", "plaza", "grass", "glass", "glass_w",
	"neon_pink", "neon_cyan", "neon_amber", "neon_violet", "wet_asphalt", "gym_floor", "tile",
	"arena_deck", "arena_deck_d", "arena_deck_l", "arena_track", "sport_yellow", "sport_orange", "sport_blue", "lamp_glow"]
## Piezas pequeñas (ruedas, tubos, madera): se dejan de dibujar antes y sin sombra. (Los cristales y
## neones no: son parte de las fachadas y los edificios se veían a medias de lejos.)
const DETAIL := ["rubber", "steel", "metal_r", "wood"]
const DETAIL_VIS := 140.0
const SURFACE := preload("res://shaders/surface.gdshader")

## Materiales del mundo: [color, color 2, patrón, escala, rugosidad, metálico]
## Patrones: 0 pintura · 1 hormigón · 2 asfalto · 3 roca caliza · 4 arena · 5 ladrillo ·
## 6 cristal con ventanas · 7 césped · 8 metal · 9 madera · 10 baldosa · 11 morado (acento)
const MATS := {
	"concrete": [Color(0.74, 0.72, 0.68), Color(0.6, 0.58, 0.55), 1, 1.0, 0.9, 0.0],
	"concrete_d": [Color(0.55, 0.54, 0.52), Color(0.45, 0.44, 0.42), 1, 1.0, 0.92, 0.0],
	"asphalt": [Color(0.2, 0.21, 0.23), Color(0.3, 0.3, 0.32), 2, 1.0, 0.95, 0.0],
	"sidewalk": [Color(0.7, 0.66, 0.6), Color(0.6, 0.56, 0.5), 13, 0.8, 0.88, 0.0],
	"rock": [Color(0.78, 0.7, 0.57), Color(0.58, 0.5, 0.4), 3, 1.0, 0.95, 0.0],
	"rock_d": [Color(0.56, 0.5, 0.43), Color(0.42, 0.37, 0.32), 3, 1.0, 0.97, 0.0],
	"sand": [Color(0.9, 0.8, 0.6), Color(0.8, 0.7, 0.52), 4, 1.0, 1.0, 0.0],
	"seabed": [Color(0.74, 0.7, 0.55), Color(0.5, 0.55, 0.5), 4, 1.0, 1.0, 0.0],
	"brick": [Color(0.7, 0.42, 0.34), Color(0.55, 0.32, 0.27), 5, 1.0, 0.9, 0.0],
	"stucco_w": [Color(0.94, 0.92, 0.86), Color(0.84, 0.82, 0.76), 0, 1.0, 0.85, 0.0],
	"stucco_o": [Color(0.92, 0.74, 0.52), Color(0.82, 0.64, 0.44), 0, 1.0, 0.85, 0.0],
	"stucco_t": [Color(0.8, 0.5, 0.38), Color(0.7, 0.42, 0.32), 0, 1.0, 0.85, 0.0],
	"stucco_b": [Color(0.62, 0.74, 0.82), Color(0.52, 0.64, 0.72), 0, 1.0, 0.85, 0.0],
	"glass": [Color(0.32, 0.42, 0.5), Color(0.75, 0.78, 0.8), 6, 1.0, 0.15, 0.6],
	"glass_w": [Color(0.9, 0.9, 0.88), Color(0.3, 0.42, 0.52), 6, 1.0, 0.5, 0.1],
	"grass": [Color(0.42, 0.5, 0.27), Color(0.5, 0.52, 0.3), 7, 1.0, 1.0, 0.0],
	"metal": [Color(0.4, 0.43, 0.47), Color(0.3, 0.32, 0.35), 8, 1.0, 0.45, 0.8],
	"metal_r": [Color(0.55, 0.36, 0.24), Color(0.38, 0.27, 0.2), 8, 1.0, 0.7, 0.4],
	"metal_y": [Color(0.92, 0.72, 0.14), Color(0.7, 0.55, 0.12), 8, 1.0, 0.55, 0.5],
	"cont_b": [Color(0.18, 0.4, 0.66), Color(0.14, 0.32, 0.54), 8, 1.0, 0.6, 0.5],
	"cont_r": [Color(0.72, 0.22, 0.18), Color(0.58, 0.18, 0.15), 8, 1.0, 0.6, 0.5],
	"cont_g": [Color(0.24, 0.5, 0.34), Color(0.18, 0.4, 0.27), 8, 1.0, 0.6, 0.5],
	"cont_w": [Color(0.86, 0.86, 0.84), Color(0.7, 0.7, 0.68), 8, 1.0, 0.6, 0.4],
	"wood": [Color(0.66, 0.46, 0.3), Color(0.5, 0.34, 0.22), 9, 1.0, 0.8, 0.0],
	"tile": [Color(0.86, 0.9, 0.92), Color(0.76, 0.8, 0.84), 10, 1.0, 0.4, 0.0],
	"terracotta": [Color(0.76, 0.42, 0.28), Color(0.62, 0.34, 0.22), 10, 1.0, 0.85, 0.0],
	"purple": [Color(0.52, 0.22, 0.86), Color(0.7, 0.4, 1.0), 11, 1.0, 0.4, 0.2],
	"foliage": [Color(0.3, 0.46, 0.22), Color(0.22, 0.36, 0.16), 7, 1.0, 1.0, 0.0],
	"pine": [Color(0.2, 0.36, 0.2), Color(0.16, 0.3, 0.16), 7, 1.0, 1.0, 0.0],
	"bark": [Color(0.42, 0.32, 0.24), Color(0.34, 0.26, 0.2), 9, 1.0, 0.95, 0.0],
	# Fachadas mediterráneas (ventanas, contraventanas de color y zócalo): el 7.º valor es el color
	# de las contraventanas
	"facade_w": [Color(0.95, 0.93, 0.88), Color(0.8, 0.78, 0.72), 12, 1.0, 0.85, 0.0, Color(0.2, 0.4, 0.34)],
	"facade_o": [Color(0.93, 0.76, 0.55), Color(0.78, 0.6, 0.42), 12, 1.0, 0.85, 0.0, Color(0.36, 0.25, 0.16)],
	"facade_t": [Color(0.82, 0.52, 0.4), Color(0.66, 0.4, 0.3), 12, 1.0, 0.85, 0.0, Color(0.22, 0.3, 0.42)],
	"facade_b": [Color(0.66, 0.77, 0.84), Color(0.52, 0.62, 0.7), 12, 1.0, 0.85, 0.0, Color(0.93, 0.92, 0.88)],
	"facade_p": [Color(0.86, 0.8, 0.9), Color(0.7, 0.62, 0.76), 12, 1.0, 0.85, 0.0, Color(0.42, 0.2, 0.62)],
	# Pastel art déco de costa tropical (menta, coral, cielo, limón) con contraventanas blancas
	"facade_mint": [Color(0.66, 0.88, 0.8), Color(0.54, 0.76, 0.68), 12, 1.0, 0.85, 0.0, Color(0.96, 0.96, 0.93)],
	"facade_coral": [Color(0.96, 0.66, 0.6), Color(0.82, 0.54, 0.5), 12, 1.0, 0.85, 0.0, Color(0.96, 0.96, 0.93)],
	"facade_sky": [Color(0.6, 0.8, 0.94), Color(0.5, 0.68, 0.82), 12, 1.0, 0.85, 0.0, Color(0.96, 0.96, 0.93)],
	"facade_lemon": [Color(0.97, 0.9, 0.62), Color(0.84, 0.77, 0.5), 12, 1.0, 0.85, 0.0, Color(0.2, 0.55, 0.55)],
	"plaza": [Color(0.76, 0.71, 0.62), Color(0.64, 0.59, 0.51), 13, 1.0, 0.85, 0.0],
	"obstacle": [Color(0.93, 0.6, 0.26), Color(0.8, 0.5, 0.22), 1, 1.0, 0.8, 0.0],
	"rubber": [Color(0.3, 0.3, 0.32), Color(0.35, 0.35, 0.37), 2, 1.0, 0.95, 0.0],
	# Distritos del norte (ver DistrictBuilder): 14 neón · 15 hormigón brutalista encofrado ·
	# 16 muro cortina · 17 fachada de barrio de neón · 18 colchoneta de gimnasio
	"brutal": [Color(0.56, 0.55, 0.52), Color(0.44, 0.43, 0.41), 15, 1.0, 0.92, 0.0],
	"brutal_d": [Color(0.42, 0.42, 0.41), Color(0.33, 0.33, 0.33), 15, 1.0, 0.94, 0.0],
	"brutal_w": [Color(0.66, 0.62, 0.55), Color(0.54, 0.5, 0.44), 15, 1.0, 0.9, 0.0],
	"neon_pink": [Color(1.0, 0.18, 0.62), Color(1.0, 0.3, 0.7), 14, 1.0, 0.3, 0.0],
	"neon_cyan": [Color(0.15, 0.9, 1.0), Color(0.2, 0.8, 1.0), 14, 1.0, 0.3, 0.0],
	"neon_amber": [Color(1.0, 0.62, 0.12), Color(1.0, 0.5, 0.1), 14, 1.0, 0.3, 0.0],
	"neon_violet": [Color(0.62, 0.32, 1.0), Color(0.55, 0.3, 1.0), 14, 1.0, 0.3, 0.0],
	"tower_glass": [Color(0.3, 0.42, 0.55), Color(0.7, 0.8, 0.9), 16, 1.0, 0.1, 0.7],
	"tower_glass_g": [Color(0.36, 0.44, 0.42), Color(0.75, 0.82, 0.78), 16, 1.0, 0.1, 0.7],
	"tower_glass_c": [Color(0.5, 0.42, 0.34), Color(0.92, 0.78, 0.6), 16, 1.0, 0.1, 0.7],
	"neon_facade": [Color(0.27, 0.27, 0.31), Color(0.2, 0.2, 0.24), 17, 1.0, 0.7, 0.1],
	"neon_facade_r": [Color(0.4, 0.22, 0.22), Color(0.28, 0.16, 0.17), 17, 1.0, 0.7, 0.1],
	"neon_facade_b": [Color(0.22, 0.29, 0.36), Color(0.16, 0.21, 0.27), 17, 1.0, 0.7, 0.1],
	"wet_asphalt": [Color(0.14, 0.14, 0.17), Color(0.22, 0.22, 0.26), 2, 1.0, 0.22, 0.3],
	"steel": [Color(0.24, 0.26, 0.29), Color(0.18, 0.19, 0.21), 8, 1.0, 0.35, 0.85],
	"mat_blue": [Color(0.12, 0.34, 0.74), Color(0.1, 0.3, 0.66), 18, 1.0, 0.95, 0.0],
	"mat_red": [Color(0.78, 0.16, 0.14), Color(0.6, 0.12, 0.1), 18, 1.0, 0.95, 0.0],
	"mat_grey": [Color(0.32, 0.33, 0.36), Color(0.26, 0.27, 0.3), 18, 1.0, 0.95, 0.0],
	"gym_floor": [Color(0.56, 0.4, 0.26), Color(0.46, 0.32, 0.2), 9, 1.4, 0.55, 0.0],
	# Arena costera de parkour (circuitos generados)
	"arena_deck": [Color(0.42, 0.4, 0.37), Color(0.35, 0.34, 0.31), 19, 1.0, 0.88, 0.0],
	"arena_deck_d": [Color(0.22, 0.22, 0.22), Color(0.19, 0.19, 0.19), 19, 1.0, 0.9, 0.0],
	"arena_deck_l": [Color(0.5, 0.48, 0.44), Color(0.43, 0.41, 0.38), 19, 1.0, 0.88, 0.0],
	"arena_track": [Color(0.44, 0.42, 0.39), Color(0.38, 0.36, 0.33), 19, 1.0, 0.86, 0.0],
	"arena_conc": [Color(0.6, 0.58, 0.55), Color(0.52, 0.5, 0.47), 15, 1.0, 0.85, 0.0],
	"arena_conc_d": [Color(0.42, 0.42, 0.42), Color(0.36, 0.36, 0.36), 15, 1.0, 0.88, 0.0],
	"arena_wood": [Color(0.78, 0.6, 0.4), Color(0.66, 0.49, 0.31), 9, 1.0, 0.7, 0.0],
	"arena_wood_d": [Color(0.52, 0.37, 0.24), Color(0.44, 0.31, 0.2), 9, 1.0, 0.75, 0.0],
	"graphite": [Color(0.13, 0.135, 0.145), Color(0.1, 0.1, 0.11), 8, 1.0, 0.42, 0.7],
	"grating": [Color(0.46, 0.46, 0.45), Color(0.38, 0.38, 0.37), 8, 1.0, 0.6, 0.3],
	"sport_yellow": [Color(0.98, 0.76, 0.08), Color(0.92, 0.66, 0.06), 0, 1.0, 0.6, 0.0],
	"sport_orange": [Color(0.98, 0.45, 0.1), Color(0.9, 0.38, 0.08), 0, 1.0, 0.6, 0.0],
	"sport_blue": [Color(0.1, 0.45, 0.95), Color(0.08, 0.38, 0.85), 0, 1.0, 0.55, 0.0],
	"lamp_glow": [Color(1.0, 0.96, 0.84), Color(1.0, 0.94, 0.8), 14, 1.0, 0.3, 0.0],
	"dirt": [Color(0.38, 0.29, 0.2), Color(0.29, 0.21, 0.14), 4, 1.0, 0.95, 0.0],
	"hazard": [Color(0.95, 0.72, 0.06), Color(0.07, 0.07, 0.08), 20, 1.0, 0.55, 0.0],
	"moss": [Color(0.2, 0.32, 0.14), Color(0.12, 0.2, 0.09), 7, 1.0, 0.9, 0.0],
	"jungle_leaf": [Color(0.16, 0.38, 0.14), Color(0.08, 0.24, 0.08), 7, 1.0, 0.75, 0.0],
	"jungle_leaf_l": [Color(0.32, 0.52, 0.16), Color(0.18, 0.36, 0.1), 7, 1.0, 0.75, 0.0],
}
static var _shared := {}

## Textura de cada patrón: [archivo, repeticiones por metro, intensidad, modo (1 detalle, 2 color)].
## Los materiales concretos pueden cambiarla (TEX_BY_NAME).
const TEX_BY_PATTERN := {
	0: ["plaster", 0.45, 0.55, 1], 1: ["concrete", 0.3, 0.75, 1], 2: ["asphalt", 0.22, 0.85, 1],
	3: ["rock", 0.18, 0.75, 1], 4: ["sand", 0.35, 0.7, 1], 5: ["brick", 0.6, 0.5, 1],
	7: ["leaves", 0.9, 0.8, 1], 8: ["metal", 0.4, 0.6, 1], 9: ["wood", 0.55, 0.75, 1],
	10: ["stone", 0.5, 0.45, 1], 12: ["plaster", 0.45, 0.5, 1], 13: ["stone", 0.45, 0.7, 1],
	15: ["concrete", 0.3, 0.6, 1], 19: ["concrete", 0.3, 0.6, 1], 17: ["concrete", 0.3, 0.4, 1], 18: ["fabric", 1.0, 0.5, 1],
}
const TEX_BY_NAME := {
	"grass": ["grass", 0.32, 0.95, 2], "dirt": ["dirt", 0.4, 0.8, 1], "moss": ["grass", 0.5, 0.7, 2],
	"jungle_leaf": ["leaves", 0.9, 0.85, 1], "jungle_leaf_l": ["leaves", 0.9, 0.85, 1], "seabed": ["sand", 0.3, 0.6, 1],
	# Arena de parkour: texturas fotográficas CC0 de Poly Haven (ver CREDITS_polyhaven.txt)
	"arena_deck": ["ph_floor", 0.22, 0.85, 1], "arena_deck_d": ["ph_floor", 0.22, 0.85, 1],
	"arena_deck_l": ["ph_floor", 0.22, 0.85, 1], "arena_track": ["ph_floor", 0.3, 0.85, 1],
	"arena_conc": ["ph_wall", 0.22, 0.9, 1], "arena_conc_d": ["ph_wall", 0.22, 0.9, 1],
	"arena_wood": ["ph_plywood", 0.45, 0.9, 2], "arena_wood_d": ["ph_plywood", 0.45, 0.7, 1],
	"graphite": ["ph_metal", 0.6, 0.6, 1], "grating": ["ph_metal", 0.5, 0.45, 1], "rubber": ["ph_antislip", 1.6, 0.55, 1],
	"bark": ["wood", 0.8, 0.8, 1], "gym_floor": ["wood", 0.4, 0.6, 1], "obstacle": ["concrete", 0.3, 0.5, 1],
}
static var _tex_cache := {}

## [Texture2D, color medio] de una textura del mundo (se carga una vez).
static func world_texture(file: String) -> Array:
	if _tex_cache.has(file):
		return _tex_cache[file]
	var t: Texture2D = load("res://assets/textures/world/%s.png" % file)
	var avg := Color(0.5, 0.5, 0.5)
	if t != null:
		var img := t.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
			avg = img.get_pixel(0, 0)
	_tex_cache[file] = [t, avg]
	return _tex_cache[file]

static func _apply_texture(m: ShaderMaterial, name: String, pattern: int) -> void:
	var spec: Array = TEX_BY_NAME.get(name, TEX_BY_PATTERN.get(pattern, []))
	if spec.is_empty():
		return
	var tx: Array = world_texture(spec[0])
	if tx[0] == null:
		return
	m.set_shader_parameter("tex", tx[0])
	m.set_shader_parameter("tex_avg", Vector3(tx[1].r, tx[1].g, tx[1].b))
	m.set_shader_parameter("tex_scale", spec[1])
	m.set_shader_parameter("tex_strength", spec[2])
	m.set_shader_parameter("tex_mode", spec[3])

## Material del mundo por nombre (compartido por todo el juego: núcleo de pruebas y mundo abierto).
static func make_material(name: String) -> ShaderMaterial:
	if _shared.has(name):
		return _shared[name]
	var d: Array = MATS[name]
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("albedo", d[0])
	m.set_shader_parameter("albedo2", d[1])
	m.set_shader_parameter("pattern", d[2])
	m.set_shader_parameter("scale", d[3])
	m.set_shader_parameter("roughness_value", d[4])
	m.set_shader_parameter("metallic_value", d[5])
	if d.size() > 6:
		m.set_shader_parameter("shutter", d[6])
	if name in WIND_MATS:
		m.set_shader_parameter("wind", 1.0)
	_apply_texture(m, name, d[2])
	_shared[name] = m
	return m

var root: Node3D
var _surf := {}                        # Vector3i(cx, cz, mat_index) -> SurfaceTool
var _bodies := {}                      # Vector2i chunk -> StaticBody3D
var _mats := {}
var _mat_names: Array = []
var rng := RandomNumberGenerator.new()
var piece_count := 0                   # piezas añadidas (estadística)
## Volúmenes sólidos (AABB) y escaleras construidos: los usa ParkourGraph para comprobar que todo
## el mapa se puede recorrer haciendo parkour (cada tejado y plataforma alcanzable desde el suelo).
var solids: Array[AABB] = []
var ramps: Array = []
var stair_runs: Array = []             # escaleras: [inicio, fin, ancho] (asistencia al subir)                  # [Vector3 inicio (abajo), Vector3 fin (arriba), ancho]

func _init(parent: Node3D, name := "World") -> void:
	root = Node3D.new()
	root.name = name
	parent.add_child(root)
	rng.seed = 20261201
	_mat_names = MATS.keys()

func material(name: String) -> ShaderMaterial:
	return make_material(name)

## Tamaño del trozo de fusión: más grande = menos llamadas de dibujo, recorte más grueso
var chunk_size := CHUNK
var vis_end := VIS_END

func _chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / chunk_size)), int(floor(p.z / chunk_size)))

func _st(p: Vector3, mat_name: String) -> SurfaceTool:
	var c := _chunk_of(p)
	var key := Vector3i(c.x, c.y, _mat_names.find(mat_name))
	if not _surf.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surf[key] = st
	return _surf[key]

func _body(p: Vector3) -> StaticBody3D:
	var c := _chunk_of(p)
	if not _bodies.has(c):
		var sb := StaticBody3D.new()
		sb.name = "Col_%d_%d" % [c.x, c.y]
		sb.collision_layer = 1
		sb.collision_mask = 0
		root.add_child(sb)
		_bodies[c] = sb
	return _bodies[c]

func _add_shape(p: Vector3, shape: Shape3D, xf: Transform3D, layer := 1, mat_name := "") -> void:
	var sb := _body(p)
	if layer != 1:
		# capa distinta (p. ej. solo cámara): cuerpo aparte por trozo y capa
		var c := _chunk_of(p)
		var k := Vector2i(c.x * 1000 + layer, c.y)
		if not _bodies.has(k):
			var b2 := StaticBody3D.new()
			b2.collision_layer = layer
			b2.collision_mask = 0
			root.add_child(b2)
			_bodies[k] = b2
		sb = _bodies[k]
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xf
	if mat_name != "":
		cs.set_meta("mat", mat_name)       # de qué es (polvo que deja al rodar)
	sb.add_child(cs)

# ------------------------------------------------------------------ primitivas

## Caja (centro, tamaño, material, giro en grados alrededor de Y). collide: colisión exacta.
func box(pos: Vector3, size: Vector3, mat_name: String, yaw_deg := 0.0, collide := true) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var lt: Variant = WorldLayout.piece_xf(pos)
	if lt != null:
		var xf: Transform3D = lt * Transform3D(b, pos)
		_box_mesh(_st(xf.origin, mat_name), xf, size)
		if collide:
			var sh := BoxShape3D.new()
			sh.size = size
			_add_shape(xf.origin, sh, xf, 1, mat_name)
	if collide:
		solids.append(_aabb_of(Transform3D(b, pos), size))
	piece_count += 1

func _aabb_of(xf: Transform3D, size: Vector3) -> AABB:
	var h := size * 0.5
	var a := AABB(xf * -h, Vector3.ZERO)
	for i in 8:
		a = a.expand(xf * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	return a

## Caja por límites mínimo y máximo (sin giro).
func block(a: Vector3, b: Vector3, mat_name: String, collide := true) -> void:
	box((a + b) * 0.5, (b - a).abs(), mat_name, 0.0, collide)

## Caja con una base arbitraria (inclinada: rampas, tejados, vigas).
func box_basis(pos: Vector3, size: Vector3, basis: Basis, mat_name: String, collide := true) -> void:
	var xf := Transform3D(basis, pos)
	var lt: Variant = WorldLayout.piece_xf(pos)
	var wxf: Transform3D = lt * xf if lt != null else xf
	if lt != null:
		_box_mesh(_st(wxf.origin, mat_name), wxf, size)
	if collide:
		if lt != null:
			var sh := BoxShape3D.new()
			sh.size = size
			_add_shape(wxf.origin, sh, wxf, 1, mat_name)
		# Pieza inclinada (rampa): los dos extremos de su cara de arriba se unen andando
		var e0 := xf * Vector3(-size.x * 0.5, size.y * 0.5, 0)
		var e1 := xf * Vector3(size.x * 0.5, size.y * 0.5, 0)
		if absf(e1.y - e0.y) > 0.05:
			ramps.append([e0 if e0.y < e1.y else e1, e1 if e0.y < e1.y else e0, size.z])
		else:
			solids.append(_aabb_of(xf, size))
	piece_count += 1

## Rampa desde `a` (abajo) hasta `b` (arriba), con ancho y grosor.
func ramp(a: Vector3, b: Vector3, width: float, mat_name: String, thick := 0.3) -> void:
	var d := b - a
	var horiz := Vector3(d.x, 0, d.z)
	var yaw := atan2(-horiz.z, horiz.x)
	var pitch := atan2(d.y, horiz.length())
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	var len := d.length()
	var mid := (a + b) * 0.5 - basis.y * thick * 0.5
	box_basis(mid, Vector3(len, thick, width), basis, mat_name)

## Escalera de `start` hacia `dir` (horizontal), subiendo `rise` en `run` metros. Peldaños
## visuales y una rampa invisible para la física (se sube corriendo sin trabarse).
func stairs(start: Vector3, dir: Vector3, run: float, rise: float, width: float, mat_name: String) -> void:
	var n := maxi(int(round(rise / 0.25)), 1)
	var sr := run / n
	var d := dir.normalized()
	var yaw := rad_to_deg(atan2(d.x, d.z))
	for i in n:
		var h := (i + 1) * rise / n
		var c := start + d * sr * (i + 0.5) + Vector3.UP * h * 0.5
		box(c, Vector3(width, h, sr), mat_name, yaw, false)
	# Cuña maciza con la misma pendiente por arriba: de lado choca como lo que se ve, no se entra debajo
	var sh := ConvexPolygonShape3D.new()
	var hw := width * 0.5
	sh.points = PackedVector3Array([Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(-hw, 0, run), Vector3(hw, 0, run), Vector3(-hw, rise, run), Vector3(hw, rise, run)])
	var lt: Variant = WorldLayout.piece_xf(start + d * run * 0.5 + Vector3.UP * (rise * 0.5 - 0.1))
	if lt != null:
		var sxf: Transform3D = lt * Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), start)
		_add_shape(sxf.origin, sh, sxf, 1, mat_name)
	ramps.append([start, start + d * run + Vector3.UP * rise, width])
	stair_runs.append([start, start + d * run + Vector3.UP * rise, width])

## Cilindro vertical (o con base dada): postes, tuberías, troncos, bolardos.
func cyl(pos: Vector3, radius: float, height: float, mat_name: String, collide := true, basis := Basis(), seg := 10) -> void:
	var xf := Transform3D(basis, pos)
	var lt: Variant = WorldLayout.piece_xf(pos)
	if lt == null:
		if collide:
			solids.append(_aabb_of(xf, Vector3(radius * 1.4, height, radius * 1.4)))
		piece_count += 1
		return
	var wxf: Transform3D = lt * xf
	_cyl_mesh(_st(wxf.origin, mat_name), wxf, radius, height, seg)
	if collide:
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = height
		_add_shape(wxf.origin, sh, wxf, 1, mat_name)
		solids.append(_aabb_of(xf, Vector3(radius * 1.4, height, radius * 1.4)))
	piece_count += 1

## Tubería horizontal entre dos puntos.
func pipe(a: Vector3, b: Vector3, radius: float, mat_name: String, collide := true) -> void:
	var d := b - a
	var up := d.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(up).normalized()
	cyl((a + b) * 0.5, radius, d.length(), mat_name, collide, Basis(x, up, z), 10)

## Roca natural: caja deformada (caras irregulares, aristas rotas) con la parte de arriba casi
## plana para poder pisarla y preparar el salto. La colisión es una caja algo más pequeña (las
## manos y los pies no se enganchan en los salientes visuales) con la cara de arriba exacta.
func rock(pos: Vector3, size: Vector3, mat_name := "rock", yaw_deg := 0.0, collide := true, rough := 0.18, flat_top := true) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var xf := Transform3D(b, pos)
	var lt: Variant = WorldLayout.piece_xf(pos)
	var wxf: Transform3D = lt * xf if lt != null else xf
	if lt != null:
		_rock_mesh(_st(wxf.origin, mat_name), wxf, size, rough, flat_top)
	if collide:
		var sh := BoxShape3D.new()
		var inset := Vector3(minf(size.x * 0.06, 0.25), 0.0, minf(size.z * 0.06, 0.25))
		sh.size = size - inset * 2.0
		if lt != null:
			_add_shape(wxf.origin, sh, wxf, 1, mat_name)
		solids.append(_aabb_of(xf, sh.size))
	piece_count += 1

## Ruido suave 3D barato (suma de senos desfasados): [0, 1]. Determinista por semilla.
static func _snoise(v: Vector3, seed: float) -> float:
	var a := sin(v.x * 1.31 + seed * 1.7 + sin(v.y * 2.07 + seed)) + sin(v.y * 1.73 + v.z * 0.61 + seed * 2.3)
	var b := sin(v.z * 1.57 - v.x * 0.83 + seed * 0.9) + sin((v.x + v.y + v.z) * 2.9 + seed * 3.1) * 0.5
	var c := sin(v.x * 4.3 + v.z * 3.7 + seed) * sin(v.y * 4.9 - seed) * 0.35
	return clampf(0.5 + (a + b + c) * 0.14, 0.0, 1.0)

## Masa orgánica: esfera deformada con ruido y normales suaves (rocas naturales, islotes, copas
## de árbol, matorral). `radii` = semiejes; `noise` = cuánto se deforma (0,1-0,4); las piezas
## grandes usan más anillos. Sin colisión (es escenografía).
func blob(pos: Vector3, radii: Vector3, mat_name: String, seed := 0.0, noise := 0.25, rings := 7, segs := 12) -> void:
	var lt: Variant = WorldLayout.piece_xf(pos)
	piece_count += 1
	if lt == null:
		return
	var xf: Transform3D = lt * Transform3D(Basis(), pos)
	var st := _st(xf.origin, mat_name)
	var grid: Array = []
	for j in rings + 1:
		var row: Array = []
		var th := PI * float(j) / rings
		for i in segs:
			var ph := TAU * float(i) / segs
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var nz := _snoise(d * 1.6, seed) * 0.75 + _snoise(d * 3.7, seed + 11.0) * 0.25
			var r := 1.0 + noise * (nz - 0.5) * 2.0
			row.append(d * radii * r)
		grid.append(row)
	var nrm := func(j: int, i: int) -> Vector3:
		if j == 0 or j == rings:
			return Vector3(0, 1 if j == 0 else -1, 0)
		var a: Vector3 = grid[j][(i + 1) % segs] - grid[j][(i - 1 + segs) % segs]
		var b: Vector3 = grid[j + 1][i] - grid[j - 1][i]
		var n := b.cross(a)
		if n.dot(grid[j][i]) < 0.0:
			n = -n
		return n.normalized()
	var norms: Array = []
	for j in rings + 1:
		var row: Array = []
		for i in segs:
			row.append(xf.basis * nrm.call(j, i))
		norms.append(row)
	var vert := func(j: int, i: int) -> void:
		var p: Vector3 = grid[j][i]
		var ao := lerpf(0.72, 1.0, clampf(p.y / maxf(radii.y, 0.01) * 0.5 + 0.5, 0.0, 1.0))
		st.set_color(Color(ao, ao, ao))
		st.set_normal(norms[j][i])
		st.add_vertex(xf * p)
	for j in rings:
		for i in segs:
			var i2 := (i + 1) % segs
			vert.call(j, i); vert.call(j, i2); vert.call(j + 1, i2)
			vert.call(j, i); vert.call(j + 1, i2); vert.call(j + 1, i)

## Tubo curvo que se estrecha a lo largo de una polilínea (troncos, ramas, raíces, lianas,
## cables, tuberías dobladas). `radii` uno por punto. Normales suaves, sin colisión.
func tube(points: Array, radii: Array, mat_name: String, seg := 8) -> void:
	if points.size() < 2:
		return
	var p0: Vector3 = points[0]
	var lt: Variant = WorldLayout.piece_xf(p0)
	piece_count += 1
	if lt == null:
		return
	var lxf: Transform3D = lt
	var st := _st(lxf * p0, mat_name)
	var n := points.size()
	var t0: Vector3 = (points[1] - points[0]).normalized()
	var side := t0.cross(Vector3.FORWARD if absf(t0.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var rings: Array = []
	var rnorms: Array = []
	for k in n:
		var tg: Vector3
		if k == 0:
			tg = points[1] - points[0]
		elif k == n - 1:
			tg = points[k] - points[k - 1]
		else:
			tg = points[k + 1] - points[k - 1]
		tg = tg.normalized()
		side = (side - tg * side.dot(tg)).normalized()
		var up := tg.cross(side).normalized()
		var ring: Array = []
		var rn: Array = []
		var r: float = radii[mini(k, radii.size() - 1)]
		for i in seg:
			var a := TAU * float(i) / seg
			var d := side * cos(a) + up * sin(a)
			ring.append(lxf * (points[k] + d * r))
			rn.append((lxf.basis * d).normalized())
		rings.append(ring)
		rnorms.append(rn)
	for k in n - 1:
		var c0 := Color(0.85, 0.85, 0.85) if k == 0 else Color(1, 1, 1)
		for i in seg:
			var i2 := (i + 1) % seg
			var quad := [[k, i], [k, i2], [k + 1, i2], [k, i], [k + 1, i2], [k + 1, i]]
			for q in quad:
				st.set_color(c0)
				st.set_normal(rnorms[q[0]][q[1]])
				st.add_vertex(rings[q[0]][q[1]])

## Colisión sin malla (barreras invisibles mínimas, rampas de física).
func collider(pos: Vector3, size: Vector3, yaw_deg := 0.0, layer := 1) -> void:
	var sh := BoxShape3D.new()
	sh.size = size
	var lt: Variant = WorldLayout.piece_xf(pos)
	if lt != null:
		var cxf: Transform3D = lt * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos)
		_add_shape(cxf.origin, sh, cxf, layer)

# ------------------------------------------------------------------ mallas

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col); st.set_normal(n)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

## Caja con aristas biseladas (chaflán de `bevel` m): 6 caras, 12 chaflanes y 8 esquinas. Mismo
## volumen y colisión que box() (la colisión es la caja exacta); solo cambia el acabado visual.
func bevel_box(pos: Vector3, size: Vector3, mat_name: String, yaw_deg := 0.0, collide := true, bevel := 0.04) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var lt: Variant = WorldLayout.piece_xf(pos)
	if lt != null:
		var xf: Transform3D = lt * Transform3D(b, pos)
		_bevel_mesh(_st(xf.origin, mat_name), xf, size, minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.3))
		if collide:
			var sh := BoxShape3D.new()
			sh.size = size
			_add_shape(xf.origin, sh, xf, 1, mat_name)
	if collide:
		solids.append(_aabb_of(Transform3D(b, pos), size))
	piece_count += 1

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col); st.set_normal(n)
	if (b - a).cross(c - a).dot(n) > 0.0:
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	else:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)

func _bevel_mesh(st: SurfaceTool, xf: Transform3D, size: Vector3, bv: float) -> void:
	var h := size * 0.5
	var i := h - Vector3(bv, bv, bv)
	var bs := xf.basis
	var col := Color(0.95, 0.95, 0.95, 1)
	# punto de la cara del eje `ax` con signo `sg`, en la esquina (s1, s2) de los otros dos ejes
	var fp := func(ax: int, sg: float, s: Vector3) -> Vector3:
		var v := Vector3(s.x * i.x, s.y * i.y, s.z * i.z)
		v[ax] = sg * h[ax]
		return xf * v
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var t1 := (ax + 1) % 3
			var t2 := (ax + 2) % 3
			var cs := []
			for k in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var s := Vector3.ZERO
				s[t1] = k[0]
				s[t2] = k[1]
				cs.append(fp.call(ax, sg, s))
			var wn := (bs * n).normalized()
			var c2 := col if ax != 1 else (Color(1, 1, 1, 1) if sg > 0 else Color(0.7, 0.7, 0.7, 1))
			_tri(st, cs[0], cs[1], cs[2], wn, c2)
			_tri(st, cs[0], cs[2], cs[3], wn, c2)
	# chaflanes de las 12 aristas
	for d in 3:
		var a1 := (d + 1) % 3
		var a2 := (d + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[a1] = s1
				n[a2] = s2
				var wn := (bs * n).normalized()
				var q := []
				for e in [-1.0, 1.0]:
					var sa := Vector3.ZERO
					sa[a2] = s2
					sa[d] = e
					var sb := Vector3.ZERO
					sb[a1] = s1
					sb[d] = e
					q.append(fp.call(a1, s1, sa))
					q.append(fp.call(a2, s2, sb))
				_tri(st, q[0], q[1], q[3], wn, col)
				_tri(st, q[0], q[3], q[2], wn, col)
	# esquinas
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				_tri(st, fp.call(0, sx, s), fp.call(1, sy, s), fp.call(2, sz, s), (bs * s).normalized(), col)

func _box_mesh(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var p := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var w := []
	for v in p:
		w.append(xf * v)
	var bs := xf.basis
	var top := Color(1, 1, 1, 1)
	var side := Color(0.92, 0.92, 0.92, 1)
	var bot := Color(0.7, 0.7, 0.7, 1)
	_quad(st, w[3], w[2], w[6], w[7], (bs * Vector3.UP).normalized(), top)
	_quad(st, w[4], w[5], w[1], w[0], (bs * Vector3.DOWN).normalized(), bot)
	_quad(st, w[4], w[7], w[6], w[5], (bs * Vector3.BACK).normalized(), side)
	_quad(st, w[1], w[2], w[3], w[0], (bs * Vector3.FORWARD).normalized(), side)
	_quad(st, w[5], w[6], w[2], w[1], (bs * Vector3.RIGHT).normalized(), side)
	_quad(st, w[0], w[3], w[7], w[4], (bs * Vector3.LEFT).normalized(), side)

func _cyl_mesh(st: SurfaceTool, xf: Transform3D, r: float, h: float, seg: int) -> void:
	var hh := h * 0.5
	for i in seg:
		var a0 := TAU * float(i) / seg
		var a1 := TAU * float(i + 1) / seg
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var n := (xf.basis * Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))).normalized()
		var b0 := xf * (p0 - Vector3.UP * hh)
		var b1 := xf * (p1 - Vector3.UP * hh)
		var t0 := xf * (p0 + Vector3.UP * hh)
		var t1 := xf * (p1 + Vector3.UP * hh)
		_quad(st, b0, t0, t1, b1, n, Color(0.92, 0.92, 0.92))
		var nt := (xf.basis * Vector3.UP).normalized()
		var ct := xf * (Vector3.UP * hh)
		st.set_color(Color.WHITE); st.set_normal(nt)
		st.add_vertex(ct); st.add_vertex(t1); st.add_vertex(t0)

## Roca: retícula sobre la caja (más fina cuanto más grande: ~3,5 m por celda) con
## desplazamientos pseudoaleatorios; arriba se mantiene casi plana y con el borde nítido (se salta
## desde ahí). En los macizos grandes las caras se erosionan HACIA DENTRO (surcos, entrantes): la
## silueta nunca sobresale de la colisión. Normales por cara (aspecto facetado de piedra).
func _rock_mesh(st: SurfaceTool, xf: Transform3D, size: Vector3, rough: float, flat_top: bool) -> void:
	var nx := clampi(int(size.x / 3.5), 4, 12)
	var ny := clampi(int(size.y / 3.0), 3, 12)
	var nz := clampi(int(size.z / 3.5), 4, 12)
	var h := size * 0.5
	var big := maxf(size.x, size.z) >= 6.0 and size.y >= 4.0
	var amp := Vector3(minf(size.x * rough * 0.5, 0.45), minf(size.y * rough * 0.5, 0.6), minf(size.z * rough * 0.5, 0.45))
	var erode := minf(minf(size.x, size.z) * 0.12, 1.4)
	var seed := rng.randi()
	var pt := func(i: int, j: int, k: int) -> Vector3:
		var v := Vector3(-h.x + size.x * float(i) / nx, -h.y + size.y * float(j) / ny, -h.z + size.z * float(k) / nz)
		var border_x := i == 0 or i == nx
		var border_z := k == 0 or k == nz
		var top := j == ny
		var hsh := hash(Vector4i(i, j, k, seed))
		var r1 := float(hsh & 1023) / 1023.0 - 0.5
		var r2 := float((hsh >> 10) & 1023) / 1023.0 - 0.5
		var r3 := float((hsh >> 20) & 1023) / 1023.0 - 0.5
		var d := Vector3(r1 * amp.x, r2 * amp.y, r3 * amp.z)
		if big and (border_x or border_z):
			# Erosión hacia dentro; el anillo de arriba casi intacto (borde de salto limpio)
			var depth := (r1 + 0.5) * erode * (0.08 if top else (0.45 if j == ny - 1 else 1.0))
			d = Vector3(0, r2 * minf(amp.y, size.y / ny * 0.3), 0)
			if border_x: d.x = -signf(v.x) * depth
			if border_z: d.z = -signf(v.z) * depth * (1.0 if not border_x else 0.6)
			if top and flat_top: d.y = 0.0
		else:
			if top and flat_top:
				d.y = clampf(d.y * (0.12 if not (border_x or border_z) else 0.4), -0.12, 0.03)
				if not (border_x or border_z):
					d.x *= 0.4; d.z *= 0.4
			if border_x: d.x = absf(d.x) * signf(v.x) * 0.6 + d.x * 0.4
			if border_z: d.z = absf(d.z) * signf(v.z) * 0.6 + d.z * 0.4
		if j == 0:
			d.y = minf(d.y, 0.0)
		return xf * (v + d)
	var face := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n := (b - a).cross(c - a)
		if n.length() < 1e-6:
			return
		n = n.normalized()
		var col := Color(1, 1, 1) if n.y > 0.6 else Color(0.9, 0.9, 0.9)
		st.set_color(col); st.set_normal(n)
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	# Caras: +Y, -Y, ±X, ±Z (cada una una retícula de quads partidos en triángulos)
	for i in nx:
		for k in nz:
			var a: Vector3 = pt.call(i, ny, k); var b: Vector3 = pt.call(i + 1, ny, k)
			var c: Vector3 = pt.call(i + 1, ny, k + 1); var d: Vector3 = pt.call(i, ny, k + 1)
			face.call(a, d, c); face.call(a, c, b)
			a = pt.call(i, 0, k); b = pt.call(i + 1, 0, k); c = pt.call(i + 1, 0, k + 1); d = pt.call(i, 0, k + 1)
			face.call(a, b, c); face.call(a, c, d)
	for j in ny:
		for k in nz:
			var a: Vector3 = pt.call(nx, j, k); var b: Vector3 = pt.call(nx, j + 1, k)
			var c: Vector3 = pt.call(nx, j + 1, k + 1); var d: Vector3 = pt.call(nx, j, k + 1)
			face.call(a, b, c); face.call(a, c, d)
			a = pt.call(0, j, k); b = pt.call(0, j + 1, k); c = pt.call(0, j + 1, k + 1); d = pt.call(0, j, k + 1)
			face.call(a, c, b); face.call(a, d, c)
	for i in nx:
		for j in ny:
			var a: Vector3 = pt.call(i, j, nz); var b: Vector3 = pt.call(i + 1, j, nz)
			var c: Vector3 = pt.call(i + 1, j + 1, nz); var d: Vector3 = pt.call(i, j + 1, nz)
			face.call(a, b, c); face.call(a, c, d)
			a = pt.call(i, j, 0); b = pt.call(i + 1, j, 0); c = pt.call(i + 1, j + 1, 0); d = pt.call(i, j + 1, 0)
			face.call(a, c, b); face.call(a, d, c)

# ------------------------------------------------------------------ cierre

## Traslada los datos de huella (colisiones, rampas, escaleras) del bloque norte a su sitio final
## y los nodos sueltos (rótulos, lonas, láminas de agua…) creados con coordenadas de diseño.
func move_layout() -> void:
	var keep: Array[AABB] = []
	for a in solids:
		if WorldLayout.region_of(a.get_center()) != -2:
			keep.append(WorldLayout.move_data(a))
	solids = keep
	for lst in [ramps, stair_runs]:
		var out := []
		for r in lst:
			var mid: Vector3 = (r[0] + r[1]) * 0.5
			var ri := WorldLayout.region_of(mid)
			if ri == -2:
				continue
			var t := WorldLayout.xf_at(mid)
			out.append([t * r[0], t * r[1], r[2]])
		lst.clear()
		lst.append_array(out)
	var bodies := _bodies.values()
	for ch in root.get_children():
		if not (ch is Node3D) or ch in bodies:
			continue
		var ri := WorldLayout.region_of(ch.position)
		if ri == -2:
			ch.queue_free()
		elif ri >= 0:
			ch.transform = WorldLayout.xf_at(ch.position) * ch.transform

## Crea las mallas fusionadas (una por trozo y material) y devuelve cuántas hay.
func commit() -> int:
	var n := 0
	for key in _surf.keys():
		var st: SurfaceTool = _surf[key]
		st.index()   # vértices compartidos (sin índice, cada vértice se repetía ~6 veces)
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = material(_mat_names[key.z])
		var mname: String = _mat_names[key.z]
		mi.visibility_range_end = minf(vis_end, DETAIL_VIS) if mname in DETAIL else vis_end
		mi.visibility_range_end_margin = 20.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (mname in NO_SHADOW or mname in DETAIL) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
		n += 1
	_surf.clear()
	return n
