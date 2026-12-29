class_name Adornos
extends Node3D
## Lo que se ve puesto en el atleta: aros de bronce en tobillos y muñecas, y las alas de las sandalias, que se abren al planear.
## Va pegado a los huesos de quien esté jugando, sea cual sea su ropa o su cuerpo.

const HUESOS := {"tl": ["calf_l", "foot_l"], "tr": ["calf_r", "foot_r"], "ml": ["lowerarm_l", "hand_l"], "mr": ["lowerarm_r", "hand_r"]}

var player: PlayerController
var rig: BodyRig
var _n := {}
var _alas := {}
static var _ala: ArrayMesh
static var _aro: ArrayMesh

func setup(p: PlayerController, r: BodyRig) -> void:
	player = p
	rig = r
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # se colocan en cada imagen: si se interpolan, van tarde
	process_priority = 90                      # después de colocar los huesos
	for k: String in HUESOS:
		var m := MeshInstance3D.new()
		m.mesh = aro()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_n[k] = m
	for k: String in ["tl", "tr"]:
		var m := MeshInstance3D.new()
		m.mesh = ala()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_alas[k] = m

func _process(_dt: float) -> void:
	var q := player.poderes
	var tob := q.salto > 1.0 or q.alas
	var mun := q.trepa > 1.0
	visible = (tob or mun) and rig.human != null and rig.human.skeleton != null and rig.is_visible_in_tree()
	if not visible: return
	var sk: Skeleton3D = rig.human.skeleton
	for k: String in _n:
		var pie := k.begins_with("t")
		var m: MeshInstance3D = _n[k]
		m.visible = tob if pie else mun
		if not m.visible: continue
		var a := sk.find_bone(HUESOS[k][0])
		var b := sk.find_bone(HUESOS[k][1])
		if a < 0 or b < 0:
			m.visible = false
			continue
		var pa := sk.global_transform * sk.get_bone_global_pose(a).origin
		var pb := sk.global_transform * sk.get_bone_global_pose(b).origin
		var y := (pa - pb).normalized()
		var x := rig.global_basis.x - y * rig.global_basis.x.dot(y)
		if x.length() < 0.2:
			x = rig.global_basis.z - y * rig.global_basis.z.dot(y)
		x = x.normalized()
		var bas := Basis(x, y, x.cross(y))
		m.global_transform = Transform3D(bas * Basis.from_scale(Vector3.ONE * (1.0 if pie else 0.74)), pb + y * (0.085 if pie else 0.035))
		if pie:
			var w: MeshInstance3D = _alas[k]
			w.visible = q.alas
			var s := -1.0 if k == "tl" else 1.0
			var ab := lerpf(0.25, 1.0, q.abre)
			var bate := sin(Time.get_ticks_msec() * 0.016) * 0.22 * q.abre
			# plegada queda pegada al tobillo, hacia atrás; al planear se abre hacia fuera
			var ba := bas * Basis(Vector3.UP, s * lerpf(-1.25, -0.35, q.abre)) * Basis(Vector3(0, 0, 1), s * (bate + lerpf(0.55, 0.0, q.abre)))
			w.global_transform = Transform3D(ba * Basis.from_scale(Vector3(s, 1, 1) * lerpf(0.62, 2.3, q.abre) * Vector3(ab * 0.4 + 0.6, 1, 1)), pb + y * 0.09 + bas.x * s * 0.062)

static func aro() -> ArrayMesh:
	if _aro == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Precursores._aro(st, 0.066, 0.006, 0.021, 0.0, Basis())
		_aro = st.commit()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/precursor.gdshader")
		m.set_shader_parameter("suelta", 0.0)
		_aro.surface_set_material(0, m)
	return _aro

## Ala derecha (hacia +X): cinco plumas en abanico, de luz y con el borde de bronce
static func ala() -> ArrayMesh:
	if _ala == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 5:
			var a := lerpf(1.15, 0.05, i / 4.0)
			var l := lerpf(0.20, 0.145, absf(i - 1.0) / 3.0)
			var d := Vector3(cos(a), sin(a), 0)
			var la := Vector3(-sin(a), cos(a), 0)
			var z := Vector3(0, 0, 0.004 * i)
			var antes := []
			for j in 7:
				var u := j / 6.0
				var w := 0.021 * sin(clampf(u * 1.05 + 0.16, 0.0, 1.0) * PI * 0.93) + 0.002
				var c := d * (0.012 + l * u) + la * (0.03 * u * u) + z
				var par := [[c + la * w, Vector2(u, 0)], [c - la * w, Vector2(u, 1)]]
				if j > 0:
					for q: Array in [antes[0], par[0], par[1], antes[0], par[1], antes[1]]:
						st.set_normal(Vector3.BACK)
						st.set_uv(q[1])
						st.set_uv2(Vector2(i / 5.0, 0))
						st.add_vertex(q[0])
				antes = par
		_ala = st.commit()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ala.gdshader")
		_ala.surface_set_material(0, m)
	return _ala
