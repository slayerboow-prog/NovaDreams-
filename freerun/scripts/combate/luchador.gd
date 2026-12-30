class_name Luchador
extends Node3D
## UN RIVAL DE CARNE Y HUESO para los duelos: otro atleta entero (el mismo cuerpo y la misma cara de calidad que el
## jugador, con otra ropa) que no tiene física propia: solo actúa. Se crea durante la carga, no en mitad de la partida.
##   var r := Luchador.crea(game, "saqueador")        # o "soldado"
##   r.planta(sitio, mira)                             # de pie, en guardia
##   r.actua("punch_cross")                            # cualquier clip del catálogo de actuación

const CAPA := 1 << 11                     # capa de dibujo propia: sus luces de estudio no se suman a las del jugador
const LUZ_CAMARA := 2
## Ropa provisional (no hay todavía modelos propios de los enemigos): tinte de camiseta, pantalón, zapatillas y pelo.
const ASPECTOS := {
	"saqueador": {"top": Color(0.36, 0.09, 0.06), "bottom": Color(0.2, 0.17, 0.13), "shoes": Color(0.35, 0.33, 0.3), "pelo": [Color(0.02, 0.018, 0.016), Color(0.10, 0.085, 0.07)], "nombre": "SAQUEADOR"},
	"soldado": {"top": Color(0.42, 0.3, 0.08), "bottom": Color(0.03, 0.03, 0.04), "shoes": Color(1.0, 0.8, 0.35), "pelo": [Color(0.015, 0.015, 0.02), Color(0.07, 0.07, 0.09)], "nombre": "SOLDADO DE KORAK"},
}

var cuerpo: PlayerController
var rig: BodyRig
var acto := Actuacion.new()
var nombre := ""
var _reposo := {}
var _nombres: Array = []
var _game: Node

static func crea(game: Node, aspecto := "saqueador") -> Luchador:
	var l := Luchador.new()
	game.add_child(l)
	l._monta(game, aspecto)
	return l

func _monta(game: Node, aspecto: String) -> void:
	_game = game
	process_priority = 120                 # después del cuerpo del jugador
	var cara: AtletaMirada = AtletaMirada.mio
	var mando := InputRouter.new()
	add_child(mando)
	mando.enabled = false
	cuerpo = PlayerController.new()
	cuerpo.name = "Rival"
	add_child(cuerpo)
	cuerpo.router = mando
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = 0
	cuerpo.set_physics_process(false)
	cuerpo.set_process(false)
	rig = BodyRig.new()
	cuerpo.add_child(rig)
	rig.setup(cuerpo)
	rig.set_process(false)
	rig.set_physics_process(false)
	var a: Dictionary = ASPECTOS.get(aspecto, ASPECTOS.saqueador)
	nombre = a.nombre
	if rig.human:
		for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			if m.layers & HumanModel.CHAR_LAYER: m.layers = (m.layers & ~HumanModel.CHAR_LAYER) | CAPA
			m.layers |= LUZ_CAMARA
		for l in [rig.human._fill, rig.human._rim]:
			if l: (l as OmniLight3D).light_cull_mask = CAPA
		# la ropa del modelo de calidad lleva el color en el material (no es un tinte sobre una tela blanca): se le da el suyo
		var mats: Dictionary = rig.human._outfit_mats
		for parte: String in ["top", "bottom", "shoes"]:
			if not mats.has(parte): continue
			var m = mats[parte][0]
			if m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("tinte", a[parte])
				if parte == "top": (m as ShaderMaterial).set_shader_parameter("estampado", (a[parte] as Color).darkened(0.45))
			elif m is StandardMaterial3D:
				(m as StandardMaterial3D).albedo_color = a[parte]
		if rig.human.mat_pelo:
			rig.human.mat_pelo.set_shader_parameter("raiz", a.pelo[0])
			rig.human.mat_pelo.set_shader_parameter("punta", a.pelo[1])
	AtletaMirada.mio = cara
	_nombres = (game.rig as BodyRig).joints.keys()
	_toma_reposo()
	visible = false

## La postura de estar de pie: la del jugador ahora mismo (se llama con él parado).
func _toma_reposo() -> void:
	var rj: BodyRig = _game.rig
	var js: Array[Transform3D] = []
	for n in _nombres: js.append((rj.joints[n] as Node3D).transform)
	var hs: Array[Transform3D] = []
	if rj.human and rj.human.skeleton:
		for i in rj.human.skeleton.get_bone_count(): hs.append(rj.human.skeleton.get_bone_pose(i))
	_reposo = {"h": hs, "r": rj.transform, "pv": rj.pivot.transform, "b": rj.body.transform, "j": js, "g": rj.grab_w}

func planta(sitio: Vector3, mira: Vector3, clip := "fighting_idle") -> void:
	visible = true
	_toma_reposo()
	cuerpo.global_transform = Transform3D(Basis.looking_at(-Vector3(mira.x, 0, mira.z).normalized(), Vector3.UP), sitio)
	acto.pon(clip, sitio, mira, 0.0)
	vive(0.0)

func actua(clip: String, sitio: Variant = null, mira: Variant = null, mezcla := 0.12, bucle: Variant = null) -> bool:
	return acto.pon(clip, sitio, mira, mezcla, bucle)

func sitio() -> Vector3:
	return acto.sitio_ahora()

func hueso(n: String) -> Vector3:
	var sk := rig.human.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin

func decir(texto: String, dura: float) -> void:
	if rig.human and is_instance_valid(rig.human.mirada): rig.human.mirada.decir(texto, dura)

func _process(dt: float) -> void:
	if visible: vive(dt)

func vive(dt: float) -> void:
	if _reposo.is_empty() or not acto.activa(): return
	acto.avanza(dt)
	cuerpo.global_position = acto.sitio_ahora()
	rig.transform = _reposo.r
	rig.pivot.transform = _reposo.pv
	rig.body.transform = _reposo.b
	for k in _nombres.size(): (rig.joints[_nombres[k]] as Node3D).transform = _reposo.j[k]
	if rig.skin_body: rig.skin_body.sync()
	if rig.human and rig.human.skeleton:
		var sk: Skeleton3D = rig.human.skeleton
		if (_reposo.h as Array).size() == sk.get_bone_count():
			for i in _reposo.h.size(): sk.set_bone_pose(i, _reposo.h[i])
		acto.aplica(sk)
		rig.human.acto = acto
		rig.human.pule_acto(true)
		rig.human.acto = null
