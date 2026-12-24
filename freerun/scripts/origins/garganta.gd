class_name Garganta
extends Node3D
## TEMPLO · Sala 3 · LA GARGANTA (prueba aislada: aún no está en el mapa).
## Un cañón con el cauce seco abajo. Entre pilar y pilar no llega ningún salto: se cruza corriendo por
## paneles de bronce que salen del muro. Tres lecciones: un panel quieto; dos enfrentados que respiran
## a la vez y se enlazan con un salto de pared; y LA FRASE, donde solo sirve el panel que dice el mural.
## El que miente se hunde en el muro contigo encima. Se avanza hacia -Z; suelo de los pilares en y = 0.

signal frase(i: int, bien: bool)
signal resuelto
signal suena(que: String, vol: float, tono: float)

const CARA := 2.2                        # de la mitad del cañón a la cara de un panel fuera
const FONDO := 2.2                       # lo que se mete en el muro
const HUECO := 6.8
const DOBLE := 11.6
const LECHO := -3.8
const FUERA := 3.0                       # segundos que un panel que respira pasa fuera
const DENTRO := 1.5
const AVISO := 0.7
const SIGNOS := ["rio", "sol", "luna", "ojo", "monte", "rueda"]

var player: PlayerController
var k: RuinsKit
var paneles: Array[Dictionary] = []      # {n, x, s, z0, z1, modo, k, tramo, signo, mat}
var pilares: Array[Vector2] = []         # z de entrada y de salida de cada pilar
var acertados := 0
var abierta := false
var reloj := 0.0
var reja: AnimatableBody3D
var _mural: Array = []
var _pisa := {}
var _luz_on: StandardMaterial3D

func setup(pl: PlayerController) -> void:
	player = pl
	_luz_on = SealTemple.emissive("garganta_on", Color(0.25, 0.78, 1.0), 2.6)
	k = RuinsKit.new(self, "Geo")
	k.chunk_size = 1000000.0
	k.vis_end = 170.0
	var z := 7.0
	z = _pilar(z, 8.0)
	_panel(z, HUECO, 1.0, "fijo")
	z = _pilar(z - HUECO, 7.0)
	_panel(z, DOBLE * 0.5, 1.0, "respira")
	_panel(z - DOBLE * 0.5, DOBLE * 0.5, -1.0, "respira")
	z = _pilar(z - DOBLE, 9.0)
	_frase_mural(Vector3(0, 0, z + 6.6), ["sol", "rio", "luna"])
	for i in 3:
		var par: Array = [["sol", "ojo"], ["monte", "rio"], ["luna", "rueda"]][i]
		_panel(z, HUECO, 1.0, "frase", i, par[0], i != 1)
		_panel(z, HUECO, -1.0, "frase", i, par[1], i == 1)
		z = _pilar(z - HUECO, 7.0 if i < 2 else 9.0)
	_canon(7.0, z)
	_escalones(pilares[0].y)
	_escalones(pilares[2].y)
	_reja_cauce(pilares[2].x - 3.5)
	_final(pilares[-1])
	k.commit()

# ------------------------------------------------------------------ obra

## Pilar de un acueducto cortado: tapa de losa, imposta de bronce y ojo por donde pasa el cauce
func _pilar(z: float, l: float) -> float:
	var a := z
	var b := z - l
	pilares.append(Vector2(a, b))
	var w := CARA + FONDO + 0.2
	for s: float in [-1.0, 1.0]:
		k.slab(Vector3(s * 1.5, LECHO - 0.3, a), Vector3(s * w, -0.5, b), "ru_wall", true, 0.04)
		k.slab(Vector3(s * 1.36, LECHO, a + 0.06), Vector3(s * 1.7, -1.7, b - 0.06), "ru_stone", false, 0.05)
		for q: float in [a - 0.35, b + 0.35]:
			k.bevel_box(Vector3(s * (w - 0.45), 0.5, q), Vector3(0.62, 1.0, 0.62), "ru_stone", 0.0, true, 0.07)
			k.bevel_box(Vector3(s * (w - 0.45), 1.06, q), Vector3(0.76, 0.14, 0.76), "ru_stone", 0.0, false, 0.03)
	_fuego(Vector3(-(w - 0.45) if pilares.size() % 2 else w - 0.45, 1.13, a - 0.35))
	k.slab(Vector3(-1.5, -1.35, a), Vector3(1.5, -0.5, b), "ru_wall", true, 0.04)
	for q: float in [a, b]:
		k.arch(Vector3(0, LECHO + 1.6, q), 1.5, 0.3, "ru_stone", 0.45)
	k.slab(Vector3(-w, -0.5, a + 0.1), Vector3(w, -0.32, b - 0.1), "ru_bronze", false, 0.03)
	k.slab(Vector3(-w, -0.32, a), Vector3(w, 0, b), "ru_floor", true, 0.05)
	return b

## Pebetero encendido sobre el machón de la entrada de cada pilar: alumbra el borde del que se salta
func _fuego(p: Vector3) -> void:
	k.cyl(p + Vector3.UP * 0.08, 0.2, 0.16, "ru_bronze", false, Basis(), 14)
	k.cyl(p + Vector3.UP * 0.2, 0.34, 0.12, "ru_bronze", false, Basis(), 14)
	var s := SphereMesh.new()
	s.radius = 0.2
	s.height = 0.75
	s.radial_segments = 8
	s.rings = 5
	SealTemple.mesh_node(self, s, SealTemple.emissive("flame", Color(1.0, 0.55, 0.16), 4.5), p + Vector3.UP * 0.55)
	var l := OmniLight3D.new()
	l.position = p + Vector3(-signf(p.x) * 0.5, 1.2, -1.0)
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 3.0
	l.omni_range = 11.0
	l.omni_attenuation = 0.8
	l.light_specular = 0.2
	add_child(l)

func _canon(z0: float, z1: float) -> void:
	var w := CARA + FONDO + 0.2
	for s: float in [-1.0, 1.0]:
		var z := z0
		var i := 0
		while z > z1:                      # paños que entran y salen: sillar abajo, roca tallada arriba
			var l := minf(5.2 + 1.4 * sin(i * 2.3 + s), z - z1)
			var e := 0.35 * absf(sin(i * 1.7 + s * 2.0))
			k.block(Vector3(s * (w + e), LECHO - 0.3, z), Vector3(s * (w + 2.6), 11.0 + 1.5 * sin(i * 1.3), z - l), "ru_big")
			k.slab(Vector3(s * (w + e), 7.0, z - 0.1), Vector3(s * (w - 0.35), 7.5, z - l + 0.1), "ru_glyph", false, 0.04)
			k.slab(Vector3(s * (w + e), 7.5, z), Vector3(s * (w - 0.5), 7.72, z - l), "ru_stone", false, 0.04)
			z -= l
			i += 1
	k.block(Vector3(-w - 0.4, LECHO - 0.6, z0), Vector3(w + 0.4, LECHO, z1), "sand")
	k.block(Vector3(-w - 2, LECHO - 0.6, z0), Vector3(w + 2, 11, z0 + 1.0), "ru_big")
	k.block(Vector3(-w - 2, LECHO - 0.6, z1), Vector3(w + 2, 11, z1 - 1.0), "ru_big")
	for i in pilares.size() - 1:
		k.rubble(Vector3(2.6 * (1 if i % 2 else -1), LECHO, (pilares[i].y + pilares[i + 1].x) * 0.5), 1.1, 8, 40 + i)

## Bloques caídos por los que se vuelve a subir desde el cauce, siempre al pilar del que se salió
func _escalones(z: float) -> void:
	for i in 3:
		var y := LECHO + 0.95 * (3 - i)
		k.slab(Vector3(-0.95, LECHO - 0.2, z - 0.95 * i), Vector3(0.95, y, z - 0.95 * (i + 1)), "ru_dark", true, 0.08)

func _reja_cauce(z: float) -> void:
	for i in 8:
		k.bevel_box(Vector3(-1.4 + 0.4 * i, LECHO + 1.2, z), Vector3(0.09, 2.6, 0.09), "ru_bronze", 0.0, false, 0.02)
	k.collider(Vector3(0, LECHO + 1.2, z), Vector3(3.0, 2.6, 0.14))

func _final(p: Vector2) -> void:
	var z := p.x - 4.2
	var w := CARA + FONDO + 0.2
	for s: float in [-1.0, 1.0]:
		k.slab(Vector3(s * 1.5, 0, z + 0.45), Vector3(s * w, 5.2, z - 0.45), "ru_wall", true, 0.05)
		k.slab(Vector3(s * 1.5, 0, z + 0.55), Vector3(s * 2.0, 3.6, z - 0.55), "ru_stone", false, 0.06)
	k.slab(Vector3(-1.5, 3.5, z + 0.45), Vector3(1.5, 5.2, z - 0.45), "ru_wall", true, 0.05)
	k.slab(Vector3(-2.2, 3.5, z + 0.58), Vector3(2.2, 4.1, z - 0.58), "ru_glyph", false, 0.05)
	reja = RuinsMech.body(self, Vector3(0, 1.75, z), Vector3(3.0, 3.5, 0.2), func(kk: RuinsKit):
		for i in 8:
			kk.bevel_box(Vector3(-1.4 + 0.4 * i, 0, 0), Vector3(0.11, 3.5, 0.13), "ru_bronze~", 0.0, false, 0.02)
		for y: float in [-1.0, 0.0, 1.0]:
			kk.bevel_box(Vector3(0, y, 0), Vector3(3.0, 0.16, 0.18), "ru_bronze~", 0.0, false, 0.03))
	k.bevel_box(Vector3(0, 0.45, z - 3.0), Vector3(1.0, 0.9, 1.0), "ru_stone", 0.0, true, 0.07)

# ------------------------------------------------------------------ paneles

func _panel(z: float, l: float, s: float, modo: String, tramo := -1, signo := "", verdad := true) -> void:
	var L := l - 0.5
	var n := RuinsMech.body(self, Vector3(s * (CARA + 1.35), 3.0, z - l * 0.5), Vector3(2.7, 6.8, L), func(kk: RuinsKit):
		kk.bevel_box(Vector3.ZERO, Vector3(2.7, 6.8, L), "ru_panel~", 0.0, false, 0.05)
		# marco, junquillos y la franja gastada por las pisadas
		var x := -s * 1.35
		for y: float in [-3.25, 3.25]:
			kk.bevel_box(Vector3(x, y, 0), Vector3(0.05, 0.26, L - 0.1), "ru_gold~", 0.0, false, 0.02)
		for q: float in [-1.0, 1.0]:
			kk.bevel_box(Vector3(x, 0, q * (L * 0.5 - 0.16)), Vector3(0.05, 6.2, 0.2), "ru_gold~", 0.0, false, 0.02)
		# franja lisa, bruñida por siglos de pisadas; el relieve queda por encima de las manos y bajo los pies
		kk.bevel_box(Vector3(x + s * 0.004, -1.15, 0), Vector3(0.02, 2.9, L - 0.6), "ru_roce~", 0.0, false, 0.004)
		var nc := maxi(int(L / 1.5), 2)
		for c in nc:
			var cz := -L * 0.5 + 0.35 + (L - 0.7) * (c + 0.5) / nc
			var cw := (L - 0.7) / nc
			if signo == "" or absf(cz) > 1.3:
				kk.bevel_box(Vector3(x, 1.75, cz), Vector3(0.1, 1.9, cw - 0.22), "ru_bronze~", 0.0, false, 0.04)
				kk.bevel_box(Vector3(x - s * 0.04, 1.75, cz), Vector3(0.1, 1.3, cw - 0.62), "ru_panel~", 0.0, false, 0.04)
			for q: float in [2.95, 0.55, -2.85]:
				kk.cyl(Vector3(x, q, cz), 0.07, 0.1, "ru_gold~", false, Basis(Vector3.FORWARD, PI * 0.5), 10))
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.roughness = 0.5
	var luces := Node3D.new()
	luces.position = Vector3(-s * 1.37, 0, 0)
	n.add_child(luces)
	if signo != "":
		_signo(luces, signo, m, 0.95, s, Vector3(0, 1.75, 0))
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.07, L - 0.7)
		SealTemple.mesh_node(luces, bm, m, Vector3(0, 0.72, 0))
	paneles.append({"n": n, "x": n.position.x, "s": s, "z0": z, "z1": z - l, "modo": modo, "k": 0.0, "tramo": tramo,
		"signo": signo, "verdad": verdad, "mat": m, "hunde": -1.0, "listo": false})

## Dibujo de un signo con trazos en relieve, en el plano de la cara (YZ)
func _signo(padre: Node3D, cual: String, m: Material, r: float, s: float, en: Vector3) -> void:
	var trazos: Array = []
	var aro := func(c: Vector2, rr: float, a0 := 0.0, a1 := TAU):
		var n := maxi(int(absf(a1 - a0) * 5.0), 3)
		var t: Array = []
		for i in n + 1:
			t.append(c + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * rr)
		trazos.append(t)
	match cual:
		"sol":
			aro.call(Vector2.ZERO, 0.42)
			for i in 8:
				trazos.append([Vector2.from_angle(TAU * i / 8) * 0.6, Vector2.from_angle(TAU * i / 8) * 1.0])
		"rio":
			for q in 3:
				var t: Array = []
				for i in 13:
					t.append(Vector2(-1.0 + i / 6.0, (q - 1) * 0.55 + 0.17 * sin(i * TAU / 6.0)))
				trazos.append(t)
		"luna":
			aro.call(Vector2.ZERO, 0.9, 0.75, TAU - 0.75)
			aro.call(Vector2(0.42, 0), 0.66, 1.2, TAU - 1.2)
		"ojo":
			aro.call(Vector2.ZERO, 0.3)
			aro.call(Vector2(0, -0.75), 1.25, 0.64, PI - 0.64)
			aro.call(Vector2(0, 0.75), 1.25, PI + 0.64, TAU - 0.64)
		"monte":
			trazos.append([Vector2(-1, -0.7), Vector2(-0.3, 0.75), Vector2(0.12, -0.05), Vector2(0.42, 0.4), Vector2(1, -0.7), Vector2(-1, -0.7)])
		"rueda":
			aro.call(Vector2.ZERO, 0.9)
			aro.call(Vector2.ZERO, 0.22)
			for i in 6:
				trazos.append([Vector2.from_angle(TAU * i / 6) * 0.22, Vector2.from_angle(TAU * i / 6) * 0.9])
	var kk := SurfaceTool.new()
	kk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bm := BoxMesh.new()
	for t: Array in trazos:
		for i in t.size() - 1:
			var a: Vector2 = t[i] * r
			var b: Vector2 = t[i + 1] * r
			bm.size = Vector3(0.05, 0.1, a.distance_to(b) + 0.05)
			var va := Vector3(0, a.y, a.x * s)
			var vb := Vector3(0, b.y, b.x * s)
			var d := (vb - va).normalized()
			kk.append_from(bm, 0, Transform3D(Basis(Vector3.RIGHT, d.cross(Vector3.RIGHT), d), (va + vb) * 0.5))
	SealTemple.mesh_node(padre, kk.commit(), m, en)

## Estela con la frase tallada: se lee de arriba abajo, en el orden en que hay que pisar
func _frase_mural(p: Vector3, orden: Array) -> void:
	for s: float in [-1.0, 1.0]:
		k.bevel_box(p + Vector3(s * 0.95, 2.1, 0), Vector3(0.34, 4.2, 0.5), "ru_stone", 0.0, false, 0.06)
	k.bevel_box(p + Vector3(0, 2.0, 0), Vector3(1.7, 4.0, 0.34), "ru_wall", 0.0, true, 0.04)
	k.bevel_box(p + Vector3(0, 4.3, 0), Vector3(2.5, 0.35, 0.7), "ru_stone", 0.0, false, 0.07)
	k.bevel_box(p + Vector3(0, 0.12, 0), Vector3(2.5, 0.24, 0.8), "ru_stone", 0.0, false, 0.06)
	for cara: float in [1.0, -1.0]:       # por delante al llegar y por detrás para consultarla
		var piv := Node3D.new()
		piv.position = p + Vector3(0, 0, cara * 0.19)
		piv.rotation.y = -PI * 0.5 * cara
		add_child(piv)
		for i in 3:
			var m := StandardMaterial3D.new()
			m.emission_enabled = true
			_mural.append([i, m])
			_signo(piv, orden[i], m, 0.42, 1.0, Vector3(0, 3.35 - i * 1.15, 0))

# ------------------------------------------------------------------ mecanismo

func _tinte(m: StandardMaterial3D, c: Color, e: float) -> void:
	m.albedo_color = c
	m.emission = c
	m.emission_energy_multiplier = e

func _physics_process(dt: float) -> void:
	if player == null:
		return
	reloj += dt
	var ciclo := fmod(reloj, FUERA + DENTRO + 1.0)
	var lp := to_local(player.global_position)
	for p: Dictionary in paneles:
		var quiere := 1.0
		var c := Color(0.95, 0.66, 0.25)
		var e := 0.7
		match String(p.modo):
			"respira":
				quiere = 1.0 if ciclo < FUERA else 0.0
				if ciclo < FUERA and ciclo > FUERA - AVISO:      # avisa antes de esconderse
					e = 2.4 if fmod(ciclo, 0.24) < 0.12 else 0.2
				elif ciclo >= FUERA:
					e = 0.05
			"frase":
				_pisado(p, dt)
				if p.listo:
					c = Color(0.25, 0.78, 1.0); e = 2.6
				if float(p.hunde) >= 0.0:                         # el que miente se va con quien lo pisa
					p.hunde += dt
					quiere = 0.0 if float(p.hunde) < 3.5 else 1.0
					c = Color(1.0, 0.25, 0.12); e = 1.6
					if float(p.hunde) > 4.5:
						p.hunde = -1.0
		var antes: float = p.k
		p.k = move_toward(antes, quiere, dt * (1.4 if quiere > antes else (4.0 if p.modo == "frase" else 1.1)))
		if antes in [0.0, 1.0] and p.k != antes and absf((float(p.z0) + float(p.z1)) * 0.5 - lp.z) < 20.0:
			suena.emit("piedra", 0.7, 1.0)
		var n: AnimatableBody3D = p.n
		n.position.x = float(p.x) + float(p.s) * FONDO * (1.0 - smoothstep(0.0, 1.0, float(p.k)))
		_tinte(p.mat, c, e)
	for q: Array in _mural:
		var si: bool = int(q[0]) < acertados
		_tinte(q[1], Color(0.25, 0.78, 1.0) if si else Color(0.95, 0.66, 0.25), 2.4 if si else 0.9)
	if reja:
		reja.position.y = move_toward(reja.position.y, 1.75 + (3.3 if abierta else 0.0), dt * 1.3)

func _pisado(p: Dictionary, dt: float) -> void:
	var pisa: bool = player.state == PlayerController.State.WALLRUN and pisando() == p
	if not pisa:
		_pisa.erase(p.n)
		return
	_pisa[p.n] = float(_pisa.get(p.n, 0.0)) + dt
	if float(_pisa[p.n]) < 0.12 or p.listo or float(p.hunde) >= 0.0:
		return
	if p.verdad:
		if int(p.tramo) == acertados:
			p.listo = true
			acertados += 1
			frase.emit(int(p.tramo), true)
			if acertados == 3:
				abierta = true
				resuelto.emit()
	else:
		p.hunde = 0.0
		# la losa cede bajo los pies: se pierde el apoyo y casi todo el impulso
		player.velocity = Vector3(player.velocity.x * 0.3, minf(player.velocity.y, 0.0) - 1.0, player.velocity.z * 0.3)
		player.wall_cooldown = 0.6
		player._enter_air("wallrun_end")
		frase.emit(int(p.tramo), false)

## Panel por el que corre ahora el atleta
func pisando() -> Dictionary:
	var l := to_local(player.global_position)
	for p: Dictionary in paneles:
		if l.z < float(p.z0) + 0.6 and l.z > float(p.z1) - 0.6 and signf(l.x) == signf(float(p.s)):
			return p
	return {}
