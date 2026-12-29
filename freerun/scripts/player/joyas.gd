class_name Joyas
extends Node3D
## Cadenas del atleta: collar plano y pulsera cubana. Cada una es una cuerda cerrada de nudos con peso (Verlet) que
## choca con el cuerpo (campo de distancias ya calculado alrededor del cuello y de la muñeca) y siente las sacudidas:
## en una carrera el collar bota, en un mortal se levanta y al parar vuelve a caer. La malla la curva el sombreador.

const RUTA := MiPersonaje.DIR + "joyas/%s.res"
const PASO := 1.0 / 60.0

class Cadena:
	var malla: MeshInstance3D
	var mat: ShaderMaterial
	var hueso := -1
	var hueso2 := -1
	var rin := Transform3D()
	var n := 0
	var p: PackedVector3Array
	var q: PackedVector3Array
	var reposo: PackedVector3Array
	var fuera: PackedVector3Array
	var antes := Transform3D()
	var tiron: PackedVector3Array
	var tramo := 0.0
	var radio := 0.0
	var campo: PackedByteArray
	var lo := Vector3.ZERO
	var paso := 0.0
	var nx := 0
	var ny := 0
	var nz := 0
	var sigue: Array = []             # [hueso, enlace]: la piel sobre la que descansa cada nudo (hombros y cuello)
	var pesos: PackedFloat32Array
	var eje := Vector3.ZERO           # pulsera: no sale de la muñeca
	var cen := Vector3.ZERO
	var listo := false
	var piel: Array = []              # collar: por nudo, [punto de la piel, normal, huesos, enlaces, pesos, hueco] de la piel real que tiene debajo
	var tope := 0.014                 # lo más que se mueve un nudo por paso (así no salta al otro lado del brazo)
	var suelta := 0.055               # lo más que se separa del cuerpo

var human: HumanModel
var cadenas: Array[Cadena] = []
var _acum := 0.0

func _init(h: HumanModel) -> void:
	human = h
	top_level = true
	name = "Joyas"
	for nom: String in ["collar", "pulsera"]:
		if not ResourceLoader.exists(RUTA % nom): continue
		var m: ArrayMesh = load(RUTA % nom)
		var d: Dictionary = m.get_meta("d")
		var c := Cadena.new()
		c.hueso = h.skeleton.find_bone("spine_03" if nom == "collar" else "lowerarm_r")
		c.rin = _enlace(h.skeleton.get_bone_name(c.hueso))
		c.reposo = d.reposo; c.p = c.reposo.duplicate(); c.q = c.reposo.duplicate(); c.fuera = d.fuera
		c.n = c.p.size(); c.tramo = d.largo / c.n; c.radio = d.radio; c.campo = d.campo; c.lo = d.lo; c.paso = d.paso
		c.nx = d.n3.x; c.ny = d.n3.y; c.nz = d.n3.z
		c.tiron.resize(c.n)
		if d.has("huesos"):
			for b: String in d.huesos: c.sigue.append([h.skeleton.find_bone(b), _enlace(b)])
			c.pesos = d.pesos
		if nom == "pulsera":
			c.tope = 0.0055; c.suelta = 0.011
			c.cen = _enlace("hand_r").affine_inverse().origin
			c.eje = (c.cen - c.rin.affine_inverse().origin).normalized()
		c.mat = ShaderMaterial.new()
		c.mat.shader = load(MiPersonaje.DIR + "shaders/atleta_joya.gdshader")
		c.mat.set_shader_parameter("nudos", c.n)
		c.mat.set_shader_parameter("trenza", 1.0 if nom == "collar" else 0.0)
		c.malla = MeshInstance3D.new()
		c.malla.mesh = m
		c.malla.material_override = c.mat
		c.malla.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
		add_child(c.malla)
		if nom == "collar": _calca_piel(c)
		cadenas.append(c)
	h.skeleton.skeleton_updated.connect(mueve)
	RenderingServer.frame_pre_draw.connect(_pega)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pega): RenderingServer.frame_pre_draw.disconnect(_pega)

## El cuerpo todavía se recoloca después de calcular la cadena (apoyos, barra): justo antes de dibujar, la cadena va con él
var _marco := Transform3D()
func _pega() -> void:
	if not is_inside_tree() or not is_instance_valid(human): return
	var de := human.skeleton.global_transform * _marco.affine_inverse()
	if de.origin.is_equal_approx(Vector3.ZERO) and de.basis.is_equal_approx(Basis()): return
	for c in cadenas:
		c.malla.global_transform = de * c.malla.global_transform
		c.malla.force_update_transform()
	_marco = human.skeleton.global_transform

## Del modelo tal como se esculpió al hueso (el enlace de la piel, no la postura de reposo del esqueleto)
func _enlace(hueso: String) -> Transform3D:
	for m: MeshInstance3D in human.skeleton.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or not String(m.name).to_lower().contains("piel"): continue
		for k in m.skin.get_bind_count():
			var b := m.skin.get_bind_bone(k)
			var nom: String = m.skin.get_bind_name(k) if m.skin.get_bind_name(k) != "" else human.skeleton.get_bone_name(b)
			if nom == hueso: return m.skin.get_bind_pose(k)
	return human.skeleton.get_bone_global_rest(human.skeleton.find_bone(hueso)).affine_inverse()

## La piel que hay debajo de cada nudo del collar en reposo, con los huesos que la mueven.
func _calca_piel(c: Cadena) -> void:
	var caja := AABB(c.reposo[0], Vector3.ZERO)
	for r in c.reposo: caja = caja.expand(r)
	caja = caja.grow(0.03)
	var dis := PackedFloat32Array(); dis.resize(c.n); dis.fill(INF)
	c.piel.resize(c.n)
	for m: MeshInstance3D in human.skeleton.find_children("*", "MeshInstance3D", true, false):
		if m.skin == null or m.mesh == null or not String(m.name).to_lower().contains("piel"): continue
		for s in m.mesh.get_surface_count():
			var ar := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var no: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
			var hu: PackedInt32Array = ar[Mesh.ARRAY_BONES]; var pe: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var por := pe.size() / maxi(v.size(), 1)
			for j in v.size():
				if not caja.has_point(v[j]): continue
				for i in c.n:
					var d := v[j].distance_squared_to(c.reposo[i])
					if d >= dis[i]: continue
					dis[i] = d
					var bs := []; var en := []; var ws := []
					for z in por:
						var w := pe[j * por + z]
						if w <= 0.001: continue
						var k := hu[j * por + z]
						var nb := m.skin.get_bind_name(k)
						bs.append(human.skeleton.find_bone(nb) if nb != "" else m.skin.get_bind_bone(k)); en.append(m.skin.get_bind_pose(k)); ws.append(w)
					c.piel[i] = [v[j], no[j], bs, en, ws, clampf((c.reposo[i] - v[j]).dot(no[j]), c.radio + 0.003, 0.012)]
	for e in c.piel:
		if e == null: c.piel = []; return

func _cuerpo(c: Cadena) -> Transform3D:
	return human.skeleton.global_transform * human.skeleton.get_bone_global_pose(c.hueso) * c.rin

## Se llama con la postura ya terminada (después de los modificadores del esqueleto: balanceo del brazo, ropa...)
var _cuadro := -1
func mueve() -> void:
	_marco = human.skeleton.global_transform
	var f0 := Engine.get_process_frames()
	if f0 != _cuadro: _acum = minf(_acum + get_process_delta_time(), PASO * 2.0)
	_cuadro = f0
	var pasos := int(_acum / PASO + 0.01)
	_acum -= pasos * PASO
	for c in cadenas:
		var M := _cuerpo(c)
		if not c.listo or M.origin.distance_to(c.antes.origin) > 1.2:
			c.listo = true
			c.p = c.reposo.duplicate(); c.q = c.reposo.duplicate(); c.antes = M
			c.tiron.fill(Vector3.ZERO)
		if pasos > 0:
			_pisa(c, M, pasos)
			_vigila(c)
			c.antes = M
		# a la malla: coordenadas del mundo respecto a un punto cercano (sin perder precisión lejos del origen)
		var ori := M * c.reposo[0]
		c.malla.global_transform = Transform3D(Basis(), ori)
		var a := PackedVector3Array(); a.resize(c.n)
		var f := PackedVector3Array(); f.resize(c.n)
		var nb := c.sigue.size()
		var Ts: Array[Transform3D] = []
		for b: Array in c.sigue: Ts.append(human.skeleton.global_transform * human.skeleton.get_bone_global_pose(b[0]) * (b[1] as Transform3D))
		for i in c.n:
			if nb == 0:
				a[i] = M * c.p[i] - ori
				f[i] = M.basis * c.fuera[i]
				continue
			var x := Vector3.ZERO; var y := Vector3.ZERO; var ws := 0.0
			for b in nb:
				var w := c.pesos[i * nb + b]
				if w <= 0.0: continue
				ws += w
				x += (Ts[b] * c.p[i]) * w; y += (Ts[b].basis * c.fuera[i]) * w
			x /= ws
			if i < c.piel.size():                    # inclinado o girando, el pecho se dobla más que el collar: nunca queda por debajo de la piel
				var e: Array = c.piel[i]
				var pp := Vector3.ZERO; var pn := Vector3.ZERO
				for b in (e[2] as Array).size():
					var tb: Transform3D = human.skeleton.global_transform * human.skeleton.get_bone_global_pose(e[2][b]) * (e[3][b] as Transform3D)
					pp += (tb * (e[0] as Vector3)) * float(e[4][b]); pn += (tb.basis * (e[1] as Vector3)) * float(e[4][b])
				pn = pn.normalized()
				var alto := (x - pp).dot(pn)
				x += pn * (clampf(alto, float(e[5]), float(e[5]) + 0.012) - alto)      # ni debajo de la piel ni flotando detrás de la nuca
			a[i] = x - ori
			f[i] = y
		for v in 3:                                          # la cinta gira despacio: sin quiebros donde pasa de la piel al ribete
			var f2 := f.duplicate()
			for i in c.n: f[i] = f2[i] * 0.5 + (f2[i - 1] + f2[(i + 1) % c.n]) * 0.25
		c.mat.set_shader_parameter("pos", a)
		c.mat.set_shader_parameter("fuera", f)

func _pisa(c: Cadena, M: Transform3D, pasos: int) -> void:
	var inv := M.affine_inverse()
	var muelle := 0.0 if c.eje != Vector3.ZERO else 0.11      # el collar plano tiene forma propia: descansa en su U y solo la pierde con las sacudidas o boca abajo
	var rel := inv * c.antes                               # cuánto se ha movido el cuerpo bajo la cadena
	var g := inv.basis * Vector3(0, -9.8 * PASO * PASO, 0)
	if muelle > 0.0:
		var dg := g - Vector3(0, -9.8 * PASO * PASO, 0)
		g = dg * smoothstep(0.7, 1.5, dg.length() / (9.8 * PASO * PASO))      # con el tronco inclinado apoya igual; tumbado o boca abajo se va
	var n := c.n
	var p := c.p
	var q := c.q
	for s in pasos:
		for i in n:
			var v := (p[i] - q[i]) * 0.955
			if s == 0:
				var t := (rel * p[i] - p[i]) / pasos
				v += ((t - c.tiron[i]) * 0.85 + t * 0.012).limit_length(c.tope * 0.8)      # solo las sacudidas, no la velocidad constante
				c.tiron[i] = t
			q[i] = p[i]
			p[i] += v.limit_length(c.tope) + g + (c.reposo[i] - p[i]) * muelle
		for it in 5:
			var a := p[n - 1]
			for i in n:
				var d := p[i] - a
				var l := d.length()
				var m := d * (0.5 * (l - c.tramo) / maxf(l, 1e-5))
				var k := i - 1 if i > 0 else n - 1
				p[k] += m
				p[i] -= m
				a = p[i]
			if it == 2 or it == 4:
				for i in n: _choca(c, p, q, i, it == 4)
		# el metal no hace picos: cada nudo tiende al centro de sus vecinos
		var a0 := p[n - 1]
		for i in n:
			var x := p[i]
			p[i] = x + ((a0 + p[(i + 1) % n]) * 0.5 - x) * 0.10
			a0 = x
	c.p = p
	c.q = q

## Si un tirón imposible (un cambio de sitio, un frenazo de la imagen) la saca del cuerpo, vuelve a ponerse
func _vigila(c: Cadena) -> void:
	var m := Vector3.ZERO
	for i in c.n: m += c.p[i] - c.reposo[i]
	m /= c.n
	if c.eje != Vector3.ZERO: m -= c.eje * m.dot(c.eje)
	if m.length() > (0.017 if c.eje != Vector3.ZERO else 0.09):
		sueltas += 1
		c.p = c.reposo.duplicate(); c.q = c.reposo.duplicate()

var sueltas := 0
func _choca(c: Cadena, p: PackedVector3Array, q: PackedVector3Array, i: int, roza: bool) -> void:
	var x := p[i]
	if c.eje != Vector3.ZERO:
		var t := (x - c.cen).dot(c.eje)
		x -= c.eje * (t - clampf(t, -0.060, -0.006))
	var r := (x - c.lo) / c.paso
	var ix := clampi(roundi(r.x), 0, c.nx - 1)
	var iy := clampi(roundi(r.y), 0, c.ny - 1)
	var iz := clampi(roundi(r.z), 0, c.nz - 1)
	var k := ((ix * c.ny + iy) * c.nz + iz) * 4
	var nor := Vector3(c.campo.decode_s8(k + 1), c.campo.decode_s8(k + 2), c.campo.decode_s8(k + 3)) / 127.0
	var e := c.campo.decode_s8(k) * 0.0005 + (r - Vector3(ix, iy, iz)).dot(nor) * c.paso
	if e < c.radio: x += nor * minf(c.radio - e, 0.02)
	elif e > c.suelta: x -= nor * minf(e - c.suelta, 0.03)
	p[i] = x
	if roza:
		if e < c.radio + 0.002: q[i] += (x - q[i]) * 0.30          # roce con la piel o la tela
		c.fuera[i] = c.fuera[i].lerp(nor, 0.25)
