class_name HumanModel
extends Node3D
## Atleta realista (malla esculpida, piel, pelo, ropa y texturas CC0 de MakeHuman, montado con
## MPFB en Blender: assets/characters/athlete.glb). Sus huesos siguen a las articulaciones del
## BodyRig, así que usa exactamente las mismas animaciones, IK y físicas que el cuerpo procedural.

const MODEL := "res://assets/characters/athlete.glb"
## Mapas de la piel (tools/athlete/aaa_textures.py): poros y microrelieve, y brillo de la piel
const SKIN_NORMAL := "res://assets/characters/athlete_skin_normal.jpg"
const SKIN_ROUGH := "res://assets/characters/athlete_skin_rough.jpg"
## Capa de render del atleta: además de la del mundo, la de sus luces propias (relleno y contraluz)
const CHAR_LAYER := 1 << 9
## articulación del BodyRig -> huesos del modelo que la siguen (el resto conserva su pose de reposo)
const MAP := {
	"pelvis": ["pelvis"], "spine": ["spine_01", "spine_02", "spine_03"], "neck": ["neck_01", "head"],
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
var hand_goals := {}
var _links := []          # [articulación, hueso, base de corrección C]
var _pelvis_off := Vector3.ZERO
var _pelvis_bone := -1

func build(joints: Dictionary) -> bool:
	_joints = joints
	var scn := load(MODEL) as PackedScene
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
	_add_wristband("hand_l")
	if rig_enabled:
		_build_light_rig()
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
func _tune_materials(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as StandardMaterial3D
		if src == null:
			continue
		var m := src.duplicate() as StandardMaterial3D
		var nm := String(src.resource_name).to_lower()
		if nm.ends_with("body"):
			# Piel pintada (estilo cartoon, tools/athlete/v3_style.py): suave, brillo amplio y uniforme,
			# relieve solo de los volúmenes grandes y un borde cálido a contraluz
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			m.roughness = 0.62
			m.metallic_specular = 0.35
			m.roughness_texture = null
			if ResourceLoader.exists(SKIN_NORMAL):
				m.normal_enabled = true
				m.normal_texture = load(SKIN_NORMAL)
				m.normal_scale = 0.3
			m.rim_enabled = true
			m.rim = 0.3
			m.rim_tint = 0.75
		elif nm.contains("suit") or nm.contains("cargo"):
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			# Camiseta azul con paneles naranjas y pantalón cargo carbón (v3): pliegues grandes y un
			# brillo suave en los bordes; paneles, ribetes y logo P ya van en la textura
			m.roughness = 0.8
			m.metallic_specular = 0.3
			m.albedo_color = Color(1.0, 1.0, 1.0)
			if m.normal_texture != null:
				m.normal_enabled = true
				m.normal_scale = 0.6
			m.rim_enabled = true
			m.rim = 0.4
			m.rim_tint = 0.25
		elif nm.contains("shoe"):
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			# Zapatillas blancas y negras (la textura ya trae el blanco: sin aclarar)
			m.roughness = 0.5
			m.metallic_specular = 0.45
			m.albedo_color = Color(1.0, 1.0, 1.0)
			m.rim_enabled = true
			m.rim = 0.2
			m.rim_tint = 0.3
		elif nm.contains("short02"):
			# Pelo: recorte por alfa (sin problemas de orden) y brillo suave
			# (alfa a cobertura con MSAA: bordes de los mechones suaves, sin parpadeos)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			m.roughness = 0.62
			m.metallic_specular = 0.3
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.rim_enabled = true
			m.rim = 0.3
			m.rim_tint = 0.6
		elif nm.contains("brow") or nm.contains("lash"):
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.3
			m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		elif nm.contains("eye") and not nm.contains("brow") and not nm.contains("lash"):
			m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			m.roughness = 0.15
			m.metallic_specular = 0.7
		_cartoon(m, nm)
		mi.set_surface_override_material(i, m)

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
const CARTOON_SCALE := {"head": 1.13, "hand_l": 1.12, "hand_r": 1.12}
const OUTLINE := 0.011                # ropa y zapatillas
const OUTLINE_SKIN := 0.0045          # piel: fino (con más se cuela por nariz y labios)
const TOON_SKIN := Color(0.74, 0.64, 0.58)   # la luz en un solo tono quema la piel: se baja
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
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if m.normal_enabled:
		m.normal_scale *= 0.5
	m.rim = minf(m.rim, 0.25)
	if nm.ends_with("body"):
		m.albedo_color = TOON_SKIN
		m.metallic_specular = 0.2
		m.next_pass = _outline(OUTLINE_SKIN)
	elif nm.contains("suit") or nm.contains("cargo") or nm.contains("shoe"):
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
	_rim = _mk_light(2.6, Color(0.8, 0.88, 1.0), 3.2, 1.0)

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

## Clavícula: el modelo viene en pose de A (clavículas levantadas). Sin esto, con los brazos
## abajo los hombros quedan encogidos hacia las orejas. Baja ~12° con el brazo colgando, queda
## neutra con el brazo horizontal y sube al levantarlo por encima de la cabeza (colgarse, agarrar).
const CLAV_DROP := 0.21
const CLAV_RAISE := 0.32
const CLAV_BACK := 0.16                  # hombros atrás: pecho abierto (no caídos hacia delante)
func _relax_clavicle(shoulder: Node3D, sk_inv: Transform3D) -> void:
	var side := "l" if shoulder == _joints.get("shoulder_l") else "r"
	var ci := skeleton.find_bone("clavicle_" + side)
	var ui := skeleton.find_bone("upperarm_" + side)
	if ci < 0 or ui < 0:
		return
	skeleton.set_bone_pose_rotation(ci, skeleton.get_bone_rest(ci).basis.get_rotation_quaternion())
	var arm := (shoulder.global_transform.basis.orthonormalized() * Vector3.DOWN).normalized()
	var elev := arm.angle_to(Vector3.DOWN)                 # 0 colgando · PI/2 horizontal · PI arriba
	var a := -CLAV_DROP * (1.0 - clampf(elev / (PI * 0.5), 0.0, 1.0)) + CLAV_RAISE * clampf((elev - PI * 0.5) / (PI * 0.5), 0.0, 1.0)
	if absf(a) < 0.001:
		return
	var cg := skeleton.get_bone_global_pose(ci)
	var tip := skeleton.get_bone_global_pose(ui).origin - cg.origin
	var down := (sk_inv.basis * Vector3.DOWN).normalized()
	var axis := tip.cross(down)
	if axis.length() < 1e-5:
		return
	# a < 0 baja el extremo del hombro (hacia abajo), a > 0 lo sube
	var rot := Basis(axis.normalized(), -a)
	# Hombro atrás (retracción de la escápula), menos cuanto más alto va el brazo
	var pel: Node3D = _joints.get("pelvis")
	if pel != null:
		var back := (sk_inv.basis * (pel.global_transform.basis.orthonormalized() * Vector3.BACK)).normalized()
		var ax2 := tip.cross(back)
		if ax2.length() > 1e-5:
			rot = Basis(ax2.normalized(), CLAV_BACK * (1.0 - clampf(elev / PI, 0.0, 1.0))) * rot
	skeleton.set_bone_global_pose(ci, Transform3D((rot * cg.basis).orthonormalized(), cg.origin))

## Grosor de algunas partes (eje Y = largo del hueso, sin cambiar): antebrazos y muñecas más
## fuertes, y pantalón ancho (muslo y pierna holgados, el bajo cae amplio sobre la zapatilla)
const THICK := {"lowerarm_l": Vector3(1.12, 1.0, 1.1), "lowerarm_r": Vector3(1.12, 1.0, 1.1),
	"thigh_l": Vector3(1.4, 1.0, 1.4), "thigh_r": Vector3(1.4, 1.0, 1.4),
	"calf_l": Vector3(1.5, 1.0, 1.5), "calf_r": Vector3(1.5, 1.0, 1.5)}
## Hijos de esos huesos: manos algo compensadas (un poco más fuertes también), pies y zapatillas iguales
const COMPENSATE := {"hand_l": 1.0, "hand_r": 1.0, "foot_l": 1.0, "foot_r": 1.0}

const ELBOW_MIN := 0.45      # flexión mínima visible del codo (rad, ~26°): el pico del codo siempre se marca

const FINGERS := ["index", "middle", "ring", "pinky"]
var _finger_bones := []    # [hueso, rotación de reposo, curva]

## Llamar después de la IK, cada frame. grip: 0..1 cuánto cierran las manos (agarrar las rodillas).
func sync(grip := 0.0) -> void:
	if skeleton == null:
		return
	if _finger_bones.is_empty():
		for sd in ["l", "r"]:
			for f in FINGERS:
				for k in [1, 2, 3]:
					var bi := skeleton.find_bone("%s_0%d_%s" % [f, k, sd])
					if bi >= 0:
						_finger_bones.append([bi, skeleton.get_bone_rest(bi).basis.get_rotation_quaternion(), 1.15 if k == 1 else 1.3])
			for k in [2, 3]:
				var tb := skeleton.find_bone("thumb_0%d_%s" % [k, sd])
				if tb >= 0:
					_finger_bones.append([tb, skeleton.get_bone_rest(tb).basis.get_rotation_quaternion(), 0.6])
	# Manos y pies no los mueve ninguna articulación del BodyRig: su giro sobre el antebrazo / la
	# pierna vuelve cada fotograma al de reposo. Sin esto, la muñeca doblada de un apoyo (kong,
	# vault, palm) o del agarre se quedaba así para siempre (mano girada con la palma hacia fuera).
	for bn in COMPENSATE:
		var hb := skeleton.find_bone(bn)
		if hb >= 0:
			skeleton.set_bone_pose_rotation(hb, skeleton.get_bone_rest(hb).basis.get_rotation_quaternion())
			skeleton.set_bone_pose_scale(hb, skeleton.get_bone_rest(hb).basis.get_scale())
	var g := clampf(grip, 0.0, 1.0) * 0.72 + 0.28        # en reposo, dedos algo curvados (mano relajada)
	for fb in _finger_bones:
		skeleton.set_bone_pose_rotation(fb[0], (fb[1] as Quaternion) * Quaternion(Vector3.RIGHT, FINGER_SIGN * float(fb[2]) * g))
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

	if not hand_goals.is_empty():
		_hand_ik(sk_inv)
	# Proporciones cartoon: cabeza y manos algo mayores (el cuerpo no cambia)
	for bn in CARTOON_SCALE:
		var bi := skeleton.find_bone(bn)
		if bi >= 0:
			var gp := skeleton.get_bone_global_pose(bi)
			skeleton.set_bone_global_pose(bi, Transform3D(gp.basis * Basis.from_scale(Vector3.ONE * float(CARTOON_SCALE[bn])), gp.origin))

## IK de dos huesos sobre la malla: brazo y antebrazo giran lo justo para que la muñeca llegue al
## punto de agarre (el codo dobla hacia su polo; la mano conserva su giro sobre el antebrazo).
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
