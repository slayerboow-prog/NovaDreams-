class_name NpcActor
extends Node3D
## Peatón de cerca con el MISMO modelo realista que el jugador (HumanModel: malla esculpida, piel,
## pelo y ropa) y la misma captura de movimiento real (CMU) para andar y correr. Un esqueleto de
## articulaciones mínimo (las del BodyRig) recibe la pose del ciclo y HumanModel la copia a los
## huesos. Cada peatón lleva ropa de otro color y otro tono de piel.

static var loco := {}          # "walk"/"run" -> {"q": [Dictionary], "bob": PackedFloat32Array, "speed": float}

var human: HumanModel
var joints := {}
var body: Node3D
var phase := 0.0
var npc_ref = null             # Dictionary del peatón al que da cuerpo (o null)

static func load_loco() -> void:
	if not loco.is_empty() or not FileAccess.file_exists(BodyRig.LOCOMOTION):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(BodyRig.LOCOMOTION))
	if typeof(data) != TYPE_DICTIONARY:
		return
	for name in ["walk", "run"]:
		if not data.has(name):
			continue
		var qs := []
		var bob := PackedFloat32Array()
		for f in data[name].frames:
			var d := {}
			for k in (f.j as Dictionary).keys():
				var q: Array = f.j[k]
				d[String(k)] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
			qs.append(d)
			bob.append(float(f.bob))
		loco[name] = {"q": qs, "bob": bob, "speed": float(data[name].speed)}

func _joint(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = name
	j.position = pos
	parent.add_child(j)
	joints[name] = j
	return j

## Construye el cuerpo (llamar ya dentro del árbol). Devuelve false si el modelo no carga.
func build(rng: RandomNumberGenerator) -> bool:
	load_loco()
	body = Node3D.new()
	add_child(body)
	var pelvis := _joint("pelvis", body, Vector3(0, 0.95, 0))
	var spine := _joint("spine", pelvis, Vector3(0, 0.06, 0))
	_joint("neck", spine, Vector3(0, 0.54, 0))
	for side in [["l", -1.0], ["r", 1.0]]:
		var sh := _joint("shoulder_" + side[0], spine, Vector3(0.23 * side[1], 0.47, 0))
		_joint("elbow_" + side[0], sh, Vector3(0, -0.29, 0))
		var hip := _joint("hip_" + side[0], pelvis, Vector3(0.1 * side[1], -0.02, 0))
		_joint("knee_" + side[0], hip, Vector3(0, -0.43, 0))
	human = HumanModel.new()
	body.add_child(human)
	var lights := HumanModel.rig_enabled
	HumanModel.rig_enabled = false            # sin luces propias (sólo el jugador las lleva)
	var ok := human.build(joints, HumanModel.MODEL_NPC)
	HumanModel.rig_enabled = lights
	if not ok:
		return false
	_dress(rng)
	return true

## Ropa y piel de cada peatón: camiseta y pantalón de color liso (con los pliegues del tejido),
## tono de piel y, a veces, pelo más claro.
func _dress(rng: RandomNumberGenerator) -> void:
	var shirt := Color.from_hsv(rng.randf(), rng.randf_range(0.25, 0.7), rng.randf_range(0.55, 0.95))
	if rng.randf() < 0.25:
		shirt = [Color(0.95, 0.95, 0.93), Color(0.12, 0.12, 0.13), Color(0.85, 0.8, 0.7)][rng.randi_range(0, 2)]
	var pants: Color = [Color(0.2, 0.28, 0.45), Color(0.32, 0.4, 0.58), Color(0.72, 0.64, 0.5), Color(0.15, 0.15, 0.16),
		Color(0.45, 0.45, 0.47), Color(0.3, 0.36, 0.26)][rng.randi_range(0, 5)]
	var skin := Color(1, 1, 1).lerp(Color(0.5, 0.38, 0.3), pow(rng.randf(), 1.4))
	for mi: MeshInstance3D in human.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = 0.6
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as StandardMaterial3D
			if m == null:
				continue
			var nm := String(m.resource_name).to_lower()
			if nm.contains("casualsuit"):
				m.albedo_texture = null
				m.albedo_color = shirt
			elif nm.contains("worksuit"):
				m.albedo_texture = null
				m.albedo_color = pants
			elif nm.contains("pocket"):
				m.albedo_texture = null
				m.albedo_color = pants * 0.85
			elif nm.ends_with("body"):
				m.albedo_color = skin

## Pose del ciclo de andar/correr según la velocidad (0 = de pie).
func animate(spd: float, dt: float) -> void:
	if loco.size() < 2:
		human.sync(0.0)
		return
	phase += PI * BodyRig.cadence(maxf(spd, 0.6)) * dt
	var ws: float = loco.walk.speed
	var rs: float = loco.run.speed
	var t := clampf((spd - ws) / (rs - ws), 0.0, 1.0)
	var cyc := fposmod(phase, TAU) / TAU
	var amt := clampf(spd / ws, 0.0, 1.0) if spd > 0.05 else 0.0
	for k in joints.keys():
		var q := Quaternion.IDENTITY
		if (loco.walk.q[0] as Dictionary).has(k):
			q = _at("walk", cyc, k).slerp(_at("run", cyc, k), t)
			q = Quaternion.IDENTITY.slerp(q, lerpf(0.06, 1.0, amt))
		(joints[k] as Node3D).quaternion = q
	var bob := lerpf(_bob("walk", cyc), _bob("run", cyc), t) * amt
	(joints["pelvis"] as Node3D).position.y = 0.95 + bob
	human.sync(0.0)

func _at(name: String, cyc: float, joint: String) -> Quaternion:
	var qs: Array = loco[name].q
	var n := qs.size()
	var f := fposmod(cyc, 1.0) * n
	var i := int(f) % n
	return (qs[i].get(joint, Quaternion.IDENTITY) as Quaternion).slerp(qs[(i + 1) % n].get(joint, Quaternion.IDENTITY), f - floorf(f))

func _bob(name: String, cyc: float) -> float:
	var b: PackedFloat32Array = loco[name].bob
	var n := b.size()
	var f := fposmod(cyc, 1.0) * n
	var i := int(f) % n
	return lerpf(b[i], b[(i + 1) % n], f - floorf(f))
