class_name RuinasAgua
extends Node3D
## El agua de LAS TRES AGUAS: corre por su cauce, de principio a fin, cuando despierta el mecanismo que la soltaba.
## También enciende las siete marcas de la Clepsidra. Los cauces vienen de tools/muestra_ruinas/aguas.py.

const V := 5.0                           # metros por segundo a los que avanza
var _c := []
var _marcas: Array[MeshInstance3D] = []
var _voz: AudioStreamPlayer3D

func montar(plaza: MuestraRuinas) -> void:
	var ruido := plaza.tex("ruido.png")
	for d: Dictionary in plaza.man.get("cauces", []):
		var a := Vector3(d.a[0], d.a[1], d.a[2])
		var b := Vector3(d.b[0], d.b[1], d.b[2])
		var mi := MeshInstance3D.new()
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/ruinas/cauce.gdshader")
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("largo", a.distance_to(b))
		m.set_shader_parameter("salto", 1.0 if d.tipo == "salto" else 0.0)
		mi.mesh = _cinta(a, b, float(d.w), d.tipo == "salto")
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_c.append({"id": int(d.id), "m": m, "n": mi, "l": a.distance_to(b), "t": -float(d.get("espera", 0.0)), "on": false})
	for q: Array in plaza.man.get("marcas", []):
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.6, 0.13, 0.02)
		mi.mesh = bx
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.35, 0.8, 1.0)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(q[0], q[1], q[2])
		mi.rotation.y = float(q[3])
		mi.visible = false
		add_child(mi)
		_marcas.append(mi)

## Cinta de agua de a hasta b; el salto describe la parábola de la caída.
func _cinta(a: Vector3, b: Vector3, w: float, salto: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var lat := h.cross(Vector3.UP) * w * 0.5
	var n := 10 if salto else 1
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t)
		if salto:
			p = Vector3(lerpf(a.x, b.x, sqrt(t)), a.y + (b.y - a.y) * t, lerpf(a.z, b.z, sqrt(t)))
		for s in 2:
			st.set_uv(Vector2(s, t))
			st.set_normal(h if salto else Vector3.UP)
			st.add_vertex(p + lat * (s * 2.0 - 1.0) * (1.0 + 0.25 * t if salto else 1.0))
	for i in n:
		for k in [0, 1, 3, 0, 3, 2]:
			st.add_index(i * 2 + k)
	return st.commit()

func soltar(id: int, ya := false) -> void:
	for c: Dictionary in _c:
		if c.id == id and not c.on:
			c.on = true
			c.n.visible = true
			if ya:
				c.t = 99.0
			c.m.set_shader_parameter("llega", maxf(c.t, 0.0) * V / float(c.l))

## Marcas encendidas de la Clepsidra: una por segundo que queda.
func clepsidra(queda: float) -> void:
	for i in _marcas.size():
		_marcas[i].visible = queda > float(i) + 0.02

func _process(dt: float) -> void:
	for c: Dictionary in _c:
		if c.on and c.t * V < float(c.l) + 1.0:
			c.t += dt
			c.m.set_shader_parameter("llega", maxf(c.t, 0.0) * V / float(c.l))
