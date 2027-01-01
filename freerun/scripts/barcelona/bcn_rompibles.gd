class_name BcnRompibles
extends Rompibles
## Los mismos cristales, cajas y botellas de El Casco, pero dibujados de una vez por clase y sector. En una calle de costa hay cientos de lunas cerca
## y cada una era una orden de dibujo. Cada pieza conserva su nodo (sin malla): al esconderse, se esconde su copia del conjunto.

const LEJOS := {"cristal": 62.0, "carton": 52.0, "botella": 30.0}
static var _vacia := ArrayMesh.new()
var _mm := {}                           # clase -> MultiMesh

func monta(pl: PlayerController, l: Array) -> void:
	player = pl
	var por := {}
	for e: Array in l:
		(por.get_or_add(e[2], []) as Array).append(e)
	for c: String in por:
		var me := _hace(c)
		if c == "cristal":              # luna de escaparate de calle: casi incolora, que se vea lo de dentro
			var mt := me.surface_get_material(0) as StandardMaterial3D
			mt.albedo_color = Color(0.70, 0.78, 0.80, 0.10)
			mt.metallic_specular = 0.45
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = me
		mm.instance_count = por[c].size()
		_mm[c] = mm
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = LEJOS[c]
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # están quietos: se rompen de golpe, no encogiendo
		if c != "carton":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		for i: int in por[c].size():
			var e: Array = por[c][i]
			var mi := MeshInstance3D.new()
			mi.mesh = _vacia      # sin caras, pero malla: quien recorre las mallas no tropieza
			mi.transform = Transform3D(Basis(Vector3.UP, e[3]) * Basis.from_scale(e[1]), e[0] + Vector3.UP * e[1].y * 0.5)
			mm.set_instance_transform(i, mi.transform)
			mi.visibility_changed.connect(_cambia.bind(c, i, mi))
			add_child(mi)
			_lista.append({"p": mi.position, "t": e[1], "c": c, "m": mi, "x": mi.transform, "r": 0.0})

func _cambia(c: String, i: int, mi: MeshInstance3D) -> void:
	(_mm[c] as MultiMesh).set_instance_transform(i, mi.transform if mi.visible else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), mi.position))
