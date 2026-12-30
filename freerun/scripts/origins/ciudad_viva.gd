class_name CiudadViva
extends Node3D
## Lo que hace que una ciudad parezca habitada y no una maqueta: ventanas con marco, persiana y balcón; calles con asfalto
## mojado, farolas, árboles y coches que pasan; humo en las chimeneas, ropa que se mueve con el aire, palomas que salen volando
## cuando te acercas y un avión que cruza el cielo. Se cuelga de un mundo (Dimension) y se le pide lo que haga falta.

var o: DimObra                          # la obra del mundo: aquí va lo que no se mueve
var _r := RandomNumberGenerator.new()
var _t := 0.0
var _coches: Array = []                 # [{n, x, z0, z1, v}]
var _ropa: Array = []                   # [{n, f}]
var _humos: Array = []                  # [{q: [motas], p}]
var _bandos: Array = []                 # [{p, aves: [nodos], t, dir}]
var _avion: Node3D
var _teles: Array = []                  # ventanas con la tele puesta: [material]

func monta(obra: DimObra, semilla: int) -> void:
	o = obra
	_r.seed = semilla

# ------------------------------------------------------------------ fachadas

## Ventanas de una fachada plana. `c`: centro de la pared a ras; `hacia`: hacia dónde mira (±X o ±Z); ancho y alto de la pared.
## Cada hueco lleva su marco, su cristal (encendido o no), media persiana y, uno de cada tres, balcón con barandilla.
func ventanas(c: Vector3, hacia: Vector3, ancho: float, alto: float, encendidas := 0.45, balcones := true, fino := true) -> void:
	var lado := hacia.cross(Vector3.UP).normalized()       # a lo largo de la pared
	var bs := Basis(lado, Vector3.UP, hacia)                # x: a lo largo · y: arriba · z: hacia fuera
	var nx := maxi(int(ancho / 3.1), 1)
	var ny := maxi(int(alto / 3.0), 1)
	var pers := Color.from_hsv(_r.randf_range(0.25, 0.45), 0.35, 0.36) if _r.randf() < 0.6 else Color(0.36, 0.26, 0.2)
	for iy in ny:
		var y := -alto * 0.5 + 1.7 + iy * (alto - 1.2) / maxf(ny, 1.0)
		# imposta: una moldura corrida bajo cada piso
		o.caja(c + bs * Vector3(0, y - 1.25, 0.05), Vector3(ancho, 0.14, 0.12), "fachada", false, Color(0.86, 0.84, 0.80), bs)
		for ix in nx:
			var x := -ancho * 0.5 + (ix + 0.5) * ancho / nx
			var q := c + bs * Vector3(x, y, 0.0)
			var luz := _r.randf() < encendidas
			var tono := Color(1.0, 0.74, 0.42) if _r.randf() < 0.8 else Color(0.55, 0.76, 1.0)
			# el hueco: cristal un palmo hacia dentro, marco de madera y alféizar
			if luz:
				o.caja(q + bs * Vector3(0, 0, 0.01), Vector3(1.05, 1.75, 0.02), "luz", false, DimObra.brillo(tono, _r.randf_range(0.35, 0.95)), bs)
				if _r.randf() < 0.5:                         # la cortina, a un lado
					o.caja(q + bs * Vector3(-0.3, 0, 0.025), Vector3(0.42, 1.7, 0.02), "tela", false, Color(0.95, 0.9, 0.8) * 0.7, bs)
			else:
				o.caja(q + bs * Vector3(0, 0, 0.01), Vector3(1.05, 1.75, 0.02), "metalp", false, Color(0.5, 0.6, 0.9), bs)
			if fino:                                      # de cerca: jambas y parteluz; de lejos basta el dintel y el alféizar
				for sx: float in [-1.0, 1.0]:
					o.caja(q + bs * Vector3(sx * 0.58, 0, 0.05), Vector3(0.11, 1.95, 0.12), "fachada", false, Color(0.9, 0.88, 0.84), bs)
				o.caja(q + bs * Vector3(0, 0, 0.03), Vector3(0.04, 1.75, 0.03), "madera", false, Color(0.3, 0.24, 0.2), bs)
			o.caja(q + bs * Vector3(0, 0.98, 0.06), Vector3(1.42, 0.16, 0.16), "fachada", false, Color(0.9, 0.88, 0.84), bs)
			o.caja(q + bs * Vector3(0, -0.94, 0.09), Vector3(1.36, 0.08, 0.24), "losa", false, Color(0.8, 0.78, 0.74), bs)
			# la persiana, bajada hasta donde le dio la gana a cada vecino
			var baja := _r.randf_range(0.15, 0.85) if _r.randf() < 0.7 else 0.0
			if baja > 0.0:
				o.caja(q + bs * Vector3(0, 0.875 - baja * 0.875, 0.045), Vector3(1.05, baja * 1.75, 0.03), "pintada", false, pers, bs)
			# balcón: losa, barandilla de hierro y alguna maceta
			if balcones and (ix + iy * 2) % 3 == 0:
				o.caja(q + bs * Vector3(0, -1.0, 0.42), Vector3(1.9, 0.12, 0.84), "losa", false, Color(0.78, 0.76, 0.72), bs)
				o.caja(q + bs * Vector3(0, -0.02, 0.82), Vector3(1.9, 0.04, 0.04), "hierro", false, Color.WHITE, bs)
				o.caja(q + bs * Vector3(0, -0.94, 0.82), Vector3(1.9, 0.03, 0.03), "hierro", false, Color.WHITE, bs)
				for k in (9 if fino else 4):
					o.caja(q + bs * Vector3(-0.9 + k * (0.225 if fino else 0.6), -0.48, 0.82), Vector3(0.022, 0.92, 0.022), "hierro", false, Color.WHITE, bs)
				for sx: float in [-0.93, 0.93]:
					o.caja(q + bs * Vector3(sx, -0.48, 0.42), Vector3(0.03, 0.92, 0.8), "hierro", false, Color.WHITE, bs)
				if _r.randf() < 0.6:
					o.caja(q + bs * Vector3(_r.randf_range(-0.6, 0.6), -0.8, 0.6), Vector3(0.26, 0.26, 0.26), "ladrillo", false, Color(0.8, 0.5, 0.4), bs)
					o.caja(q + bs * Vector3(_r.randf_range(-0.6, 0.6), -0.5, 0.6), Vector3(0.36, 0.4, 0.36), "pintada", false, Color(0.12, 0.34, 0.16), bs)
	# cornisa arriba y bajante a un lado
	o.caja(c + bs * Vector3(0, alto * 0.5 - 0.15, 0.14), Vector3(ancho + 0.3, 0.3, 0.3), "fachada", false, Color(0.88, 0.86, 0.82), bs)
	o.caja(c + bs * Vector3(-ancho * 0.5 + 0.25, 0, 0.09), Vector3(0.11, alto, 0.11), "metalp", false, Color(1.6, 1.6, 1.7), bs)

# ------------------------------------------------------------------ la calle

## Una calle a lo largo de Z: calzada mojada, aceras, farolas encendidas, plátanos y coches que pasan
func calle(xc: float, ancho: float, z0: float, z1: float, y: float) -> void:
	var m := (ancho - 7.0) * 0.5                              # cada acera
	o.b(xc - 3.5, y - 0.4, z1, xc + 3.5, y, z0, "asfalto", false)
	for s: float in [-1.0, 1.0]:
		o.b(xc + s * 3.5 - m * (1.0 - s) * 0.5 - (0.0 if s < 0.0 else 0.0), y - 0.4, z1, xc + s * 3.5 + m * (1.0 + s) * 0.5, y + 0.14, z0, "hormigon", false)
	for k in int((z0 - z1) / 9.0):                            # línea discontinua
		o.caja(Vector3(xc, y + 0.01, z0 - 4.0 - k * 9.0), Vector3(0.14, 0.01, 3.0), "luz", false, DimObra.brillo(Color(1, 1, 1), 0.12))
	var z := z0 - 6.0
	var i := 0
	while z > z1 + 6.0:
		var s := 1.0 if i % 2 == 0 else -1.0
		var px := xc + s * (3.5 + 0.7)
		# farola: fuste, brazo y la lámpara, con su charco de luz en el suelo
		o.caja(Vector3(px, y + 3.6, z), Vector3(0.14, 7.2, 0.14), "metalp", false, Color(1.2, 1.2, 1.3))
		o.caja(Vector3(px - s * 0.8, y + 7.15, z), Vector3(1.7, 0.1, 0.12), "metalp", false, Color(1.2, 1.2, 1.3))
		o.caja(Vector3(px - s * 1.6, y + 7.05, z), Vector3(0.5, 0.12, 0.26), "luz", false, DimObra.brillo(Color(1.0, 0.78, 0.46), 3.2))
		o.caja(Vector3(px - s * 1.6, y + 0.03, z), Vector3(7.5, 0.01, 7.5), "luz", false, DimObra.brillo(Color(1.0, 0.70, 0.36), 0.10))
		# plátano de sombra en la otra acera: tronco y copa en tres volúmenes
		var tx := xc - s * (3.5 + 1.2)
		var tz := z - 7.0
		o.cil(Vector3(tx, y + 2.6, tz), 0.2, 5.2, "madera", false, Basis(), 7, 0.13, Color(0.7, 0.66, 0.6))
		for k in 3:
			o.roca(Vector3(tx + _r.randf_range(-0.9, 0.9), y + 6.0 + k * 1.3, tz + _r.randf_range(-0.9, 0.9)), Vector3(4.6 - k * 0.9, 2.6, 4.6 - k * 0.9), "pintada", tx + k, false, Color(0.10, 0.26, 0.12) * _r.randf_range(0.8, 1.2), 4)
		# un coche aparcado junto a la acera
		if i % 3 != 2:
			_coche_en(o, Vector3(xc + s * 2.7, y, z + 4.0), s, false)
		z -= 14.0
		i += 1
	# coches que pasan: cada uno es un nodo con sus faros
	var n := maxi(int((z0 - z1) / 60.0), 2)
	for k in n:
		for s: float in [-1.0, 1.0]:
			var c := Node3D.new()
			add_child(c)
			var kk := DimObra.new(c)
			_coche_en(kk, Vector3.ZERO, s, true)
			kk.acaba()
			_coches.append({"n": c, "x": xc + s * 1.6, "y": y, "z0": z0, "z1": z1, "v": s * _r.randf_range(9.0, 13.0), "u": _r.randf()})

func _coche_en(k: DimObra, p: Vector3, s: float, luces: bool) -> void:
	var col := Color.from_hsv(_r.randf(), _r.randf_range(0.0, 0.6), _r.randf_range(0.25, 0.9)) * 2.2
	k.caja(p + Vector3(0, 0.55, 0), Vector3(1.75, 0.62, 4.2), "metalp", false, col)
	k.caja(p + Vector3(0, 1.05, 0.15 * s), Vector3(1.55, 0.52, 2.2), "metalp", false, col * 0.9)
	k.caja(p + Vector3(0, 1.06, 0.15 * s), Vector3(1.58, 0.4, 1.9), "metalp", false, Color(0.3, 0.4, 0.6))
	for sx: float in [-0.8, 0.8]:
		for sz: float in [-1.35, 1.35]:
			k.cil(p + Vector3(sx, 0.32, sz), 0.32, 0.22, "hierro", false, Basis(Vector3.BACK, PI * 0.5), 10)
	if luces:
		for sx: float in [-0.6, 0.6]:
			k.caja(p + Vector3(sx, 0.62, -2.11 * s), Vector3(0.3, 0.14, 0.04), "luz", false, DimObra.brillo(Color(1.0, 0.96, 0.85), 3.4))
			k.caja(p + Vector3(sx, 0.66, 2.11 * s), Vector3(0.3, 0.12, 0.04), "luz", false, DimObra.brillo(Color(1.0, 0.1, 0.08), 2.2))
		k.caja(p + Vector3(0, 0.03, -5.5 * s), Vector3(2.6, 0.01, 7.0), "luz", false, DimObra.brillo(Color(1.0, 0.95, 0.8), 0.14))     # el haz de los faros en el asfalto

# ------------------------------------------------------------------ vida

func _mota(tam: float, c: Color, suma: bool) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if suma else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = DimObra.mota()
	m.albedo_color = c
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	return q

## Humo de una chimenea
func humo(p: Vector3) -> void:
	var qs := []
	for i in 6:
		qs.append(_mota(1.0, Color(0.55, 0.52, 0.56, 0.3), false))
	_humos.append({"q": qs, "p": p})

## Cuerda de tender entre dos puntos, con la ropa moviéndose
func tendedero(a: Vector3, b: Vector3, prendas := 4) -> void:
	o.barra(a, b, 0.006, "hierro", false)
	var eje := (b - a).normalized()
	for i in prendas:
		var n := Node3D.new()
		n.position = a.lerp(b, (i + 0.7) / (prendas + 0.4)) + Vector3(0, -0.02, 0)
		n.basis = Basis.looking_at(eje.cross(Vector3.UP).normalized(), Vector3.UP)
		add_child(n)
		var k := DimObra.new(n)
		var alto := _r.randf_range(0.45, 0.95)
		k.caja(Vector3(0, -alto * 0.5, 0), Vector3(_r.randf_range(0.4, 0.9), alto, 0.015), "tela", false, Color.from_hsv(_r.randf(), _r.randf_range(0.05, 0.45), _r.randf_range(0.7, 1.0)))
		k.acaba()
		_ropa.append({"n": n, "f": _r.randf() * TAU, "b": n.basis})

## Un bando de palomas posado ahí: salen volando cuando alguien se acerca
func palomas(p: Vector3, cuantas := 7) -> void:
	var aves := []
	for i in cuantas:
		var n := Node3D.new()
		n.position = p + Vector3(_r.randf_range(-1.4, 1.4), 0.0, _r.randf_range(-1.0, 1.0))
		n.rotation.y = _r.randf() * TAU
		add_child(n)
		var k := DimObra.new(n)
		var gris := Color(1.6, 1.6, 1.8) * _r.randf_range(0.7, 1.1)
		k.caja(Vector3(0, 0.11, 0), Vector3(0.11, 0.12, 0.26), "metalp", false, gris)
		k.caja(Vector3(0, 0.19, -0.13), Vector3(0.07, 0.08, 0.08), "metalp", false, gris * 0.8)
		k.acaba()
		var alas := []
		for s: float in [-1.0, 1.0]:
			var a := Node3D.new()
			a.position = Vector3(s * 0.05, 0.15, 0)
			n.add_child(a)
			var ka := DimObra.new(a)
			ka.caja(Vector3(s * 0.15, 0, 0.02), Vector3(0.3, 0.012, 0.16), "metalp", false, gris * 1.1)
			ka.acaba()
			a.rotation.z = -s * 1.35                    # plegadas
			alas.append(a)
		aves.append({"n": n, "alas": alas, "p0": n.position, "d": Vector3(_r.randf_range(-0.6, 0.6), _r.randf_range(0.7, 1.1), _r.randf_range(-1.0, -0.3)).normalized(), "f": _r.randf() * TAU})
	_bandos.append({"p": p, "aves": aves, "t": -1.0})

## Un avión con sus luces, muy alto, cruzando despacio
func avion(alto := 260.0) -> void:
	_avion = Node3D.new()
	add_child(_avion)
	for q in [[Vector3.ZERO, Color(1, 1, 1, 0.9), 5.0], [Vector3(-9, 0, 0), Color(1.0, 0.15, 0.1, 0.9), 3.5], [Vector3(9, 0, 0), Color(0.2, 1.0, 0.3, 0.9), 3.5]]:
		var m := _mota(q[2], q[1], true)
		remove_child(m)
		_avion.add_child(m)
		m.position = q[0]
	_avion.position.y = alto

## Cada fotograma. `p`: dónde está el jugador, en las medidas del mundo.
func vive(dt: float, p: Vector3) -> void:
	_t += dt
	for c: Dictionary in _coches:
		var largo: float = float(c.z0) - float(c.z1)
		var u := fposmod(float(c.u) + _t * absf(float(c.v)) / largo, 1.0)
		var z: float = lerpf(c.z0, c.z1, u) if float(c.v) > 0.0 else lerpf(c.z1, c.z0, u)
		(c.n as Node3D).position = Vector3(c.x, c.y, z)
	for r: Dictionary in _ropa:
		var a := sin(_t * 1.7 + float(r.f)) * 0.16 + sin(_t * 3.1 + float(r.f) * 2.0) * 0.06 + 0.10
		(r.n as Node3D).basis = (r.b as Basis) * Basis(Vector3.RIGHT, a)
	for h: Dictionary in _humos:
		var qs: Array = h.q
		for i in qs.size():
			var u := fposmod(_t * 0.16 + i / float(qs.size()), 1.0)
			var q: MeshInstance3D = qs[i]
			q.position = (h.p as Vector3) + Vector3(u * 2.6 + sin(u * 5.0 + i) * 0.3, u * 5.5, u * 1.2)
			q.scale = Vector3.ONE * (0.5 + u * 2.4)
			(q.material_override as StandardMaterial3D).albedo_color.a = sin(u * PI) * 0.30
	for b: Dictionary in _bandos:
		if float(b.t) < 0.0:
			if p.distance_to(b.p) < 5.5:
				b.t = 0.0
			else:
				for a: Dictionary in b.aves:                      # picotean
					(a.n as Node3D).rotation.x = maxf(sin(_t * 3.0 + float(a.f)), 0.0) * 0.5
				continue
		b.t = float(b.t) + dt
		for a: Dictionary in b.aves:
			var n: Node3D = a.n
			var tt := maxf(float(b.t) - fposmod(float(a.f), 0.35), 0.0)
			n.rotation.x = 0.0
			n.position = (a.p0 as Vector3) + (a.d as Vector3) * (tt * 7.0) + Vector3(sin(tt * 2.0 + float(a.f)) * 1.5, tt * tt * 0.6, 0)
			n.rotation.y = atan2(-(a.d as Vector3).x, -(a.d as Vector3).z)
			var bate := sin(tt * 26.0 + float(a.f)) * 0.9
			(a.alas[0] as Node3D).rotation.z = bate if tt > 0.0 else 1.35
			(a.alas[1] as Node3D).rotation.z = -bate if tt > 0.0 else -1.35
			n.visible = tt < 9.0
	if _avion != null:
		var u := fposmod(_t * 0.012, 1.0)
		_avion.position = Vector3(lerpf(-600.0, 600.0, u), _avion.position.y, -320.0 + u * 120.0)
		(_avion.get_child(0) as Node3D).visible = fposmod(_t, 1.3) < 0.12       # la luz blanca destella
