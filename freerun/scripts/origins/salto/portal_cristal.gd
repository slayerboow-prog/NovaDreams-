class_name PortalCristal
extends Node3D
## PORTAL ENTRE DIMENSIONES. Un hueco roto en el aire, como una luna de cristal reventada: esquirlas clavadas en el canto, grietas y
## fragmentos flotando. Por el hueco se ve, en directo, el mundo del otro lado (lo pinta SaltoRun con otra cámara).
## Mira hacia +Z: se entra andando hacia -Z.

const S := "res://shaders/salto/%s.gdshader"
var capas: Array[ShaderMaterial] = []
var e := 1.0
var semi := Vector2.ONE                 # semiancho y semialto del hueco, en metros
var abre := 0.0
var ve := 0.0                           # cuánto se ve ya del otro lado
var golpe := 0.0
var abierto := false
var roto := false
var _t := 0.0
var _hueco: MeshInstance3D
var _halo: MeshInstance3D
var _luz: OmniLight3D
var _r := RandomNumberGenerator.new()
var _v := PackedVector3Array(); var _n := PackedVector3Array(); var _u := PackedVector2Array(); var _c := PackedFloat32Array()

## escala: 1 = hueco de 2 × 3,4 m. suelo: metros del centro al suelo (para la bruma que derrama); negativo: está en el aire
func monta(escala := 1.0, suelo := -1.0, semilla := 41) -> void:
	e = escala
	semi = Vector2(0.95, 1.6) * e
	_r.seed = semilla
	var g := sqrt(e)
	var can: Array[Vector2] = []
	var N := int(34 * g)
	for i in N:
		var a := TAU * (i + _r.randf_range(-0.30, 0.30)) / N
		var d := Vector2(sin(a), cos(a))
		var an := 1.02 - 0.36 * smoothstep(0.1, 0.9, d.y) - 0.20 * smoothstep(0.0, -0.9, d.y)
		can.append(Vector2(d.x * an, d.y * 1.72) * e * (1.0 + (0.13 if i % 2 == 0 else -0.10) * _r.randf_range(0.35, 1.0)))
	for i in N:                                      # el diente que sube por abajo
		if absf(can[i].x + 0.05 * e) < 0.20 * e and can[i].y < 0.0: can[i].y *= 0.66
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N:
		for k: Array in [[Vector2.ZERO, 0.0], [can[(i + 1) % N], 1.0], [can[i], 1.0]]:
			st.set_uv((k[0] as Vector2) / e * Vector2(0.62, 0.55)); st.set_uv2(Vector2(k[1], 0)); st.add_vertex(Vector3(k[0].x, k[0].y, 0))
	_hueco = _pon(st.commit(), "dentro", Transform3D())
	var bor: Array = []
	var paso := 0.115 * g
	for i in N:
		var a := can[i]; var b := can[(i + 1) % N]
		var L := a.distance_to(b)
		for k in maxi(int(L / paso), 1): bor.append([a.lerp(b, (k + _r.randf()) / maxf(L / paso, 1.0)), (b - a).normalized()])
	for q: Array in bor:                              # esquirlas clavadas, amontonadas por unos sitios y sueltas por otros
		var p: Vector2 = q[0]; var f := p.normalized()
		var ab := smoothstep(-0.3 * e, -1.5 * e, p.y)
		var mata := smoothstep(0.30, 0.75, 0.5 + 0.5 * sin(p.angle() * 3.0 + 1.1) * cos(p.angle() * 5.0 + 0.4)) + 0.7 * smoothstep(0.2, -1.0, (p.x + p.y * 0.5) / e)
		for k in 4:
			var fina := k >= 2
			var d := (f + (q[1] as Vector2) * _r.randf_range(-0.85, 0.85) + Vector2(-0.10, -0.75 * ab)).normalized()
			var la := (_r.randf_range(0.10, 0.26) if fina else _r.randf_range(0.12, 0.34)) * (0.75 + 0.55 * mata) * (1.0 + 1.0 * ab * _r.randf()) * g
			var ce := p + d * la * 0.36 + f * (_r.randf_range(0.0, 0.17) * (0.4 + mata) * g if k > 0 else -0.02)
			_trozo(Vector3(ce.x, ce.y, _r.randf_range(-0.10, 0.14) * g), Vector3(d.x, d.y, _r.randf_range(-0.35, 0.55)).normalized(), la, (_r.randf_range(0.012, 0.035) if fina else _r.randf_range(0.04, 0.13)) * g, 0.0)
	for i in int(260 * g):                           # fragmentos sueltos: más pequeños cuanto más lejos
		var q: Array = bor[_r.randi() % bor.size()]
		var p: Vector2 = q[0]; var le := pow(_r.randf(), 1.7)
		var f := (p.normalized() + Vector2(_r.randf_range(-0.3, 0.3), _r.randf_range(-0.35, 0.25))).normalized()
		var t := lerpf(0.12, 0.022, le) * _r.randf_range(0.5, 1.5) * g
		var ce := p + f * (0.12 + le * 0.80) * g
		_trozo(Vector3(ce.x, ce.y, _r.randf_range(-0.25, 0.45) * g), Vector3(_r.randf_range(-1, 1), _r.randf_range(-1, 1), _r.randf_range(-0.5, 0.5)).normalized(), t, t * _r.randf_range(0.30, 0.55), 1.0)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v; arr[Mesh.ARRAY_NORMAL] = _n; arr[Mesh.ARRAY_TEX_UV] = _u; arr[Mesh.ARRAY_CUSTOM0] = _c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_pon(m, "cristal", Transform3D())
	var qm := QuadMesh.new(); qm.size = Vector2(5.6, 6.0) * e
	_halo = _pon(qm, "halo", Transform3D(Basis(), Vector3(0, 0, -0.12)))
	if suelo > 0.0:
		var pl := PlaneMesh.new(); pl.size = Vector2(6.2, 3.4) * e
		_pon(pl, "bruma", Transform3D(Basis(), Vector3(0, -suelo + 0.03, 0.3 * e)))
	_luz = OmniLight3D.new()
	_luz.light_color = Color(0.55, 0.30, 1.0)
	_luz.omni_range = 5.5 * e
	_luz.position = Vector3(0, 0, 0.8 * e)
	_luz.light_energy = 0.0
	add_child(_luz)
	_v = PackedVector3Array(); _n = PackedVector3Array(); _u = PackedVector2Array(); _c = PackedFloat32Array()
	pon("talla", g)
	_sube()

func _pon(m: Mesh, s: String, t: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.transform = t
	var k := ShaderMaterial.new(); k.shader = load(S % s)
	mi.material_override = k; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 4.0 * e
	add_child(mi); capas.append(k)
	return mi

func pon(k: String, x: Variant) -> void:
	for m in capas: m.set_shader_parameter(k, x)

func vista(t: Texture2D) -> void:
	(_hueco.material_override as ShaderMaterial).set_shader_parameter("vista", t)

## El aire se raja: los cristales salen despedidos y se quedan flotando
func abrir() -> void:
	if abierto or roto: return
	abierto = true
	_t = 0.0

## Lo atraviesan: el hueco deja de existir y los cristales estallan hacia quien mira; después se deshacen
func revienta() -> void:
	roto = true
	_t = 0.0
	_hueco.visible = false
	_halo.visible = false

## El punto (en el mundo) ¿cae dentro del hueco? Y a qué lado del cristal está (positivo: delante)
func dentro(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) < semi.x and absf(l.y) < semi.y

func lado(p: Vector3) -> float:
	return to_local(p).z

func _process(dt: float) -> void:
	_t += dt
	if roto:
		golpe = 0.4 + 2.2 * (1.0 - exp(-_t * 5.0))
		abre = 1.0 - smoothstep(0.5, 1.1, _t) * 0.999
		if _t > 1.15:
			queue_free()
			return
	elif abierto:
		abre = clampf(ease(_t / 0.6, 0.3), 0.0, 1.0)
		golpe = smoothstep(0.0, 0.2, _t) * exp(-maxf(_t - 0.2, 0.0) * 2.6)
		ve = move_toward(ve, 1.0 if _t > 0.7 else 0.0, dt / 0.9)
	_sube()

func _sube() -> void:
	pon("abre", abre); pon("golpe", golpe); pon("ve", ve)
	_luz.light_energy = 2.6 * abre * (1.0 + golpe)

## Un trozo: contorno de 3 a 5 lados, afilado en la dirección d, con la cara tallada y grosor de verdad
func _trozo(c: Vector3, d: Vector3, la: float, an: float, suelto: float) -> void:
	var z := Vector3(_r.randf_range(-0.6, 0.6), _r.randf_range(-0.6, 0.6), 1.0); var x := z.cross(d).normalized(); z = d.cross(x).normalized()
	var s := _r.randf()
	var k := _r.randi_range(3, 5)
	var pt: Array[Vector3] = [c + d * la * 0.62]
	for i in range(1, k):
		var a := TAU * i / k + _r.randf_range(-0.25, 0.25)
		pt.append(c + d * cos(a) * la * 0.40 + x * sin(a) * an * _r.randf_range(0.8, 1.35))
	var g := an * _r.randf_range(0.22, 0.42)
	var u := x * an * _r.randf_range(-0.3, 0.3) + d * la * _r.randf_range(-0.15, 0.12)
	var A := c + z * g + u; var B := c - z * g * 0.7 + u * 0.4
	for i in k:
		_tri(A, pt[i], pt[(i + 1) % k], c, s, suelto); _tri(B, pt[(i + 1) % k], pt[i], c, s, suelto)

func _tri(a: Vector3, p: Vector3, q: Vector3, c: Vector3, s: float, su: float) -> void:
	var n := (p - a).cross(q - a).normalized()
	if n.dot((a + p + q) / 3.0 - c) < 0.0: n = -n
	var o := [[a, 0.0], [p, 1.0], [q, 1.0]]
	if (p - a).cross(q - a).dot(n) > 0.0: o = [[a, 0.0], [q, 1.0], [p, 1.0]]
	for k: Array in o:
		_v.append(k[0]); _n.append(n); _u.append(Vector2(k[1], su)); _c.append_array([c.x, c.y, c.z, s])
