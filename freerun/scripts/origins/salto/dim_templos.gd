class_name DimTemplos
extends DimEntre
## EL ENTRE · LOS TEMPLOS. Restos de templos flotando en la nebulosa: una torre, una arcada, una plaza, tres pilares y un claustro,
## cada uno más abajo que el anterior. Se baja de ruina en ruina: se corre, se salta al vacío, se cae planeando hasta la siguiente
## y, desde el claustro, la caída larga hasta el portal. Guarda secretos fuera del camino.

const FONDO_T := 130.0
## Dónde se cae en cada caída larga: profundidad, centro (x, z), si lleva escena de película y dónde se reaparece
const TRAMOS := [
	{"fin": 16.0, "eje": Vector2(0.0, -7.0), "escena": false, "pie": Vector3(0.0, -16.0, -6.0)},
	{"fin": 34.0, "eje": Vector2(2.0, -22.0), "escena": false, "pie": Vector3(2.0, -34.0, -22.0)},
	{"fin": 62.0, "eje": Vector2(-4.0, -78.0), "escena": true, "pie": Vector3(-4.0, -62.0, -78.0)},
	{"fin": FONDO_T, "eje": Vector2(2.0, -136.0), "escena": true, "portal": true}]
## Por dónde se va a pie (x, z), en orden
const A_PIE := [Vector2(0.4, -13.6), Vector2(2.0, -29.0), Vector2(2.0, -45.0), Vector2(2.0, -63.6), Vector2(-1.0, -86.0), Vector2(0.0, -91.2),
	Vector2(0.0, -93.5), Vector2(0.8, -98.7), Vector2(-0.4, -103.9), Vector2(2.0, -110.0), Vector2(2.0, -123.2)]
var _libre := false                      # va en caída libre
var _ir := 0
var _sofa := false
var _visto := 0

func levanta() -> void:
	titulo = "EL ENTRE · LOS TEMPLOS"
	meta = "Baja de ruina en ruina hasta el portal"
	clave = "templos"
	salida = Vector3(2.0, -FONDO_T, -136.0)
	portal_escala = 4.6
	portal_giro = Basis(Vector3.RIGHT, -PI * 0.5)
	abre_a = 76.0
	caida = -FONDO_T - 30.0
	controles = [[Vector3(0, 0.3, -0.6), Vector3.FORWARD]]
	aros = [[48.0, Vector2(-1.0, -71.0)], [88.0, Vector2(5.5, -130.0)], [110.0, Vector2(-1.5, -138.0)]]
	_r.seed = 20270105 + variante * 77
	o = DimObra.new(self)
	_decorado(-FONDO_T - 40.0, 30.0, 30.0, Vector2(0.0, -70.0))
	_haz_aros()
	_ruinas()
	_lejos()
	tris = o.acaba()
	_haz_peligros()
	_secretos()
	_haz_estela()
	_haz_chispas()
	_haz_sonido()
	ambiente({"ruido": load(DimObra.RUIDO), "celdas": load("res://assets/historia/cosmos/ruido.png"), "tinte": [Vector3(1.0, 1.0, 1.0), Vector3(0.45, 1.15, 0.95)][variante], "gira": variante * 2.1, "hoyo_d": Vector3(-0.55, -0.35, -0.75)},
		[Color(0.42, 0.46, 0.95), Color(0.30, 0.70, 0.85)][variante], 0.80, Color(0.16, 0.10, 0.40), 0.0018, "vacio")
	sol(Vector3(0.2, -1.0, 0.15), Color(0.60, 0.52, 1.0), 0.9)
	sol(Vector3(-0.5, 0.7, 0.5), Color(0.62, 0.80, 1.0), 1.7)
	sol(Vector3(0.7, 0.3, -0.6), Color(0.92, 0.80, 1.0), 0.5)

func _tramos_aire() -> Array:
	return [
		[[0.0, Vector2(0.0, -1.5)], [16.0, Vector2(0.0, -7.0)]],
		[[16.0, Vector2(0.5, -13.5)], [34.0, Vector2(2.0, -22.0)]],
		[[34.0, Vector2(2.0, -64.0)], aros[0], [62.0, Vector2(-4.0, -78.0)]],
		[[66.0, Vector2(2.0, -123.5)], aros[1], aros[2], [FONDO_T, Vector2(2.0, -136.0)]]]

func _escombros_del_eje() -> void:
	pass

# ------------------------------------------------------------------ las ruinas

## Una pieza colocada con `xf` (para poder torcer ruinas enteras)
func _pz(xf: Transform3D, c: Vector3, t: Vector3, m: String, choca := true, tono := Color.WHITE) -> void:
	o.caja(xf * c, t, m, choca, tono, xf.basis)

## Torre de templo: cuerpo de sillares, cornisa, impostas, pilastras en las esquinas y ventanas de arco en cada planta.
## `xf` está en el centro de la azotea. `abierta`: lado sin almenas (-1 ninguno, 0 = -Z, 1 = +X, 2 = +Z, 3 = -X)
func _torre(xf: Transform3D, lado: float, alto: float, choca := true, abierta := -1, tono := Color.WHITE) -> void:
	var h := lado * 0.5
	_pz(xf, Vector3(0, -alto * 0.5, 0), Vector3(lado, alto, lado), "sillar", choca, tono)
	_pz(xf, Vector3(0, -0.35, 0), Vector3(lado + 1.0, 0.7, lado + 1.0), "piedra", false, tono)
	_pz(xf, Vector3(0, -1.0, 0), Vector3(lado + 0.5, 0.5, lado + 0.5), "piedra", false, tono * 0.9)
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_pz(xf, Vector3(s.x * h, -alto * 0.5, s.y * h), Vector3(0.9, alto, 0.9), "piedra", false, tono * 0.92)
	var y := -5.0
	var planta := 0
	while y > -alto + 5.0:
		_pz(xf, Vector3(0, y + 3.4, 0), Vector3(lado + 0.3, 0.35, lado + 0.3), "piedra", false, tono * 0.9)
		for c in 4:
			var g := Basis(Vector3.UP, c * PI * 0.5)
			var n := maxi(int(lado / 5.0), 1)
			for i in n:
				var u := (i + 0.5) / n - 0.5
				if (planta + c + i) % 5 == 4: continue                 # alguna cegada
				var q := g * Vector3(u * lado * 0.86, y, -h - 0.03)
				_pz(xf * Transform3D(g, Vector3.ZERO), g.inverse() * q, Vector3(1.5, 3.2, 0.10), "luz", false, DimObra.brillo(Color.BLACK, 1.0))
				_pz(xf * Transform3D(g, Vector3.ZERO), g.inverse() * q + Vector3(0, 1.85, 0), Vector3(1.0, 0.5, 0.10), "luz", false, DimObra.brillo(Color.BLACK, 1.0))
				for sx: float in [-1.0, 1.0]:
					_pz(xf * Transform3D(g, Vector3.ZERO), g.inverse() * q + Vector3(sx * 0.95, 0.0, -0.06), Vector3(0.3, 3.5, 0.22), "piedra", false, tono * 0.95)
				_pz(xf * Transform3D(g, Vector3.ZERO), g.inverse() * q + Vector3(0, -1.75, -0.10), Vector3(2.3, 0.28, 0.34), "piedra", false, tono)
		y -= 7.5
		planta += 1
	if choca:                                                      # almenas rotas en la azotea
		for c in 4:
			if c == abierta: continue
			var g := Basis(Vector3.UP, -c * PI * 0.5)
			var x := -h + 0.6
			while x < h - 0.6:
				var l := _r.randf_range(0.9, 1.6)
				if _r.randf() < 0.7:
					_pz(xf * Transform3D(g, Vector3.ZERO), Vector3(x + l * 0.5, _r.randf_range(0.35, 0.75), -h + 0.35), Vector3(l, _r.randf_range(0.7, 1.5), 0.7), "sillar", true, tono * 0.9)
				x += l + _r.randf_range(0.3, 0.8)
	for k in 5:                                                    # arrancada de cuajo: roca y cascotes colgando
		o.roca(xf * Vector3(_r.randf_range(-h, h) * 0.7, -alto - _r.randf_range(1.0, 5.0), _r.randf_range(-h, h) * 0.7), Vector3(lado * 0.6, _r.randf_range(4.0, 9.0), lado * 0.6), "roca", k * 2.3 + lado, false, Color(0.8, 0.75, 0.95), 3)

## Arco de dovelas en el plano XY de `xf`, apoyado en y = 0: dos pilares y medio punto
func _arco(xf: Transform3D, luz: float, pilar: float, canto: float, fondo: float, m := "piedra", tono := Color.WHITE) -> void:
	for s: float in [-1.0, 1.0]:
		_pz(xf, Vector3(s * (luz * 0.5 + canto * 0.5), pilar * 0.5, 0), Vector3(canto, pilar, fondo), m, false, tono)
	var n := 7
	var r := luz * 0.5 + canto * 0.5
	for i in n:
		var a := PI * (i + 0.5) / n
		var c := Vector3(cos(a) * r, pilar + sin(a) * r, 0)
		o.caja(xf * c, Vector3(canto, PI * r / n * 1.12, fondo), m, false, tono * (0.92 if i % 2 == 0 else 1.0), xf.basis * Basis(Vector3.BACK, a - PI * 0.5))

func _ruinas() -> void:
	var t := Color(1.0, 0.97, 1.05)
	# 1 · la torre: se cae en su azotea y se sale por el lado de delante
	_torre(Transform3D(Basis(), Vector3(0, -16.0, -7.0)), 11.0, 46.0, true, 0, t)
	for s: float in [-1.0, 1.0]:
		o.b(s * 1.4 - 0.04, -16.0 + 0.004, -12.4, s * 1.4 + 0.04, -16.0 + 0.016, -4.0, "signo", false, DimObra.brillo(Color(1.0, 0.80, 0.45), 1.0))
	# 2 · la arcada: un acueducto roto, con dos tramos caídos
	var ya := -34.0
	for q: Array in [[-18.0, -30.0], [-32.4, -46.0], [-48.4, -62.0]]:
		o.b(-0.5, ya - 1.2, q[1], 4.5, ya, q[0], "losa", true, t)
		o.b(-0.9, ya - 2.0, q[1], 4.9, ya - 1.2, q[0], "piedra", false, t * 0.9)
		for s: float in [-1.0, 1.0]:                                 # pretil bajo, a trozos
			var z: float = q[0]
			while z > float(q[1]) + 1.0:
				var l := minf(_r.randf_range(1.5, 3.5), z - float(q[1]))
				if _r.randf() < 0.65:
					o.b(2.0 + s * 2.5 - 0.22, ya, z - l, 2.0 + s * 2.5 + 0.22, ya + _r.randf_range(0.5, 0.95), z, "sillar", true, t * 0.9)
				z -= l + _r.randf_range(0.2, 1.2)
	var z := -19.0
	var i := 0
	while z > -62.0:                                              # pilas y arcos por debajo
		if not (z < -29.0 and z > -33.5) and not (z < -45.0 and z > -49.5):
			o.b(-0.2, ya - 14.0 - (i % 3) * 3.0, z - 0.8, 4.2, ya - 2.0, z + 0.8, "sillar", false, t * 0.92)
		if i % 2 == 0 and z > -56.0:
			_arco(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2.0, ya - 8.0, z - 2.9)), 4.2, 3.0, 0.8, 4.2, "piedra", t * 0.95)
		z -= 5.8
		i += 1
	# 3 · la plaza: una losa grande con columnas alrededor y un altar
	var yp := -62.0
	o.b(-15.0, yp - 3.5, -90.0, 7.0, yp, -70.0, "losa", true, t)
	o.b(-15.6, yp - 5.0, -90.6, 7.6, yp - 3.5, -69.4, "sillar", false, t * 0.9)
	for q: Array in [[-13.5, -71.5], [-13.5, -80.0], [-13.5, -88.5], [5.5, -71.5], [5.5, -80.0], [-8.0, -71.5], [0.0, -71.5]]:
		var rota := int(absf(q[0] * 3.0 + q[1])) % 3 != 0
		o.columna(Vector3(q[0], yp, q[1]), 0.9, _r.randf_range(3.5, 6.5) if rota else 12.0, "piedra", int(q[0] * 7.0 + q[1]), not rota, t * _r.randf_range(0.88, 1.0))
	o.b(-12.0, yp, -86.6, -7.0, yp + 1.0, -84.4, "piedra", true, t)                   # el altar
	o.b(-12.3, yp + 1.0, -86.9, -6.7, yp + 1.2, -84.1, "losa", true, t)
	for s: float in [-1.0, 1.0]:
		o.b(s * 1.4 - 0.04, yp + 0.004, -90.0, s * 1.4 + 0.04, yp + 0.016, -80.0, "signo", false, DimObra.brillo(Color(1.0, 0.80, 0.45), 1.0))
	for k in 6:
		o.roca(Vector3(_r.randf_range(-12.0, 5.0), yp - 5.0 - _r.randf_range(2.0, 7.0), _r.randf_range(-88.0, -72.0)), Vector3(_r.randf_range(7.0, 12.0), _r.randf_range(7.0, 15.0), _r.randf_range(7.0, 12.0)), "roca", k * 3.3, false, Color(0.8, 0.75, 0.95), 4)
	# 4 · tres pilares: de uno en uno
	for q: Array in [[0.0, -93.5], [0.8, -98.7], [-0.4, -103.9]]:
		o.b(q[0] - 1.3, -64.5, q[1] - 1.3, q[0] + 1.3, -64.0, q[1] + 1.3, "losa", true, t)
		o.b(q[0] - 1.05, -64.0 - _r.randf_range(12.0, 20.0), q[1] - 1.05, q[0] + 1.05, -64.5, q[1] + 1.05, "sillar", true, t * _r.randf_range(0.85, 1.0))
	# 5 · el claustro: arcos a los dos lados y, al fondo, el vacío
	var yc := -66.0
	o.b(-6.0, yc - 3.0, -121.5, 10.0, yc, -107.5, "losa", true, t)
	o.b(-6.5, yc - 4.2, -122.0, 10.5, yc - 3.0, -107.0, "sillar", false, t * 0.9)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			_arco(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(2.0 + s * 7.2, yc, -110.2 - k * 4.4)), 3.2, 3.2, 0.7, 0.9, "piedra", t)
		o.b(2.0 + s * 7.2 - 0.6, yc + 5.6, -121.3, 2.0 + s * 7.2 + 0.6, yc + 6.4, -107.7, "piedra", false, t * 0.9)
		o.b(2.0 + s * 7.2 - 0.45, yc, -121.0, 2.0 + s * 7.2 + 0.45, yc + 0.45, -108.0, "sillar", true, t * 0.9)
		o.b(2.0 + s * 3.4 - 0.5, yc, -121.4, 2.0 + s * 3.4 + 0.5, yc + 9.0, -120.4, "piedra", true, t)          # dos obeliscos enmarcan el salto
		o.b(2.0 + s * 3.4 - 0.02, yc + 1.5, -120.39, 2.0 + s * 3.4 + 0.02, yc + 8.0, -120.38, "signo", false, DimObra.brillo(Color(0.55, 0.85, 1.0), 1.6))
		o.b(2.0 + s * 1.4 - 0.04, yc + 0.004, -121.5, 2.0 + s * 1.4 + 0.04, yc + 0.016, -109.0, "signo", false, DimObra.brillo(Color(0.55, 0.85, 1.0), 1.0))
	for k in 5:
		o.roca(Vector3(_r.randf_range(-4.0, 8.0), yc - 4.2 - _r.randf_range(2.0, 6.0), _r.randf_range(-120.0, -109.0)), Vector3(_r.randf_range(6.0, 10.0), _r.randf_range(6.0, 13.0), _r.randf_range(6.0, 10.0)), "roca", k * 5.1, false, Color(0.8, 0.75, 0.95), 4)

## Lo que se ve alrededor: torres y arcadas enormes a la deriva, torcidas
func _lejos() -> void:
	for k in 14:
		var a := TAU * k / 14.0 + _r.randf_range(-0.2, 0.2)
		var d := _r.randf_range(42.0, 115.0)
		var c := Vector3(cos(a) * d, _r.randf_range(-150.0, 20.0), -70.0 + sin(a) * d)
		var bs := Basis.from_euler(Vector3(_r.randf_range(-0.35, 0.35), _r.randf() * TAU, _r.randf_range(-0.35, 0.35)))
		var tono := Color(0.90, 0.86, 1.0) * _r.randf_range(0.75, 1.0)
		if k % 3 == 2:                                               # un trozo de arcada
			var xf := Transform3D(bs, c)
			_pz(xf, Vector3(0, 0, 0), Vector3(6.0, 2.0, 44.0), "sillar", false, tono)
			for j in 5:
				_arco(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, -13.0, -17.6 + j * 8.8)), 6.0, 6.0, 1.4, 6.0, "sillar", tono)
		else:
			_torre(Transform3D(bs, c), _r.randf_range(10.0, 18.0), _r.randf_range(34.0, 78.0), false, -1, tono)

## Lo escondido: una repisa bajo la arcada y un trozo del comedor de Sebastián, sofá incluido, que se coló por el primer portal
func _secretos() -> void:
	var k := DimObra.new(self)
	k.b(-0.5, -41.0, -53.5, 4.5, -40.0, -46.5, "sillar", true, Color(0.9, 0.86, 1.0))
	k.b(-0.5, -40.0, -46.9, 4.5, -37.5, -46.5, "sillar", true, Color(0.85, 0.80, 0.95))
	k.b(1.9, -39.99, -53.5, 2.1, -39.98, -47.2, "signo", false, DimObra.brillo(Color(1.0, 0.80, 0.45), 1.2))
	# el comedor: baldosa hidráulica, el sofá, la lámpara de pie
	var y := -62.4
	k.b(-20.2, y - 0.5, -82.4, -16.6, y, -77.6, "baldosa", true)
	k.b(-20.3, y - 1.4, -82.5, -16.5, y - 0.5, -77.5, "ladrillo", false)
	k.b(-20.0, y, -81.6, -19.05, y + 0.42, -78.4, "tela", true, Color(0.20, 0.30, 0.36))
	k.b(-20.0, y + 0.42, -81.6, -19.8, y + 0.85, -78.4, "tela", true, Color(0.18, 0.27, 0.33))
	for z: float in [-81.6, -78.58]:
		k.b(-20.0, y + 0.42, z, -19.05, y + 0.62, z + 0.18, "tela", false, Color(0.18, 0.27, 0.33))
	k.caja(Vector3(-19.5, y + 0.5, -80.6), Vector3(0.42, 0.12, 0.45), "tela", false, Color(0.70, 0.42, 0.16), Basis(Vector3.RIGHT, 0.3))
	k.cil(Vector3(-17.2, y + 0.75, -81.8), 0.025, 1.5, "hierro", false)
	k.cil(Vector3(-17.2, y + 1.6, -81.8), 0.22, 0.3, "tela", false, Basis(), 12, 0.12, Color(0.8, 0.7, 0.5))
	tris += k.acaba()
	luz(Vector3(-17.2, y + 1.5, -81.8), Color(1.0, 0.72, 0.42), 1.6, 6.0)
	for p: Vector3 in [Vector3(0.8, -39.0, -49.0), Vector3(2.0, -39.0, -50.5), Vector3(3.2, -39.0, -52.0), Vector3(-18.4, y + 1.1, -80.0)]:
		_precursor(p)

# ------------------------------------------------------------------ bajar

func _objetivo(prof: float) -> Dictionary:
	for t: Dictionary in TRAMOS:
		if float(t.fin) > prof + 1.5:
			return t
	return TRAMOS[TRAMOS.size() - 1]

## Metros de aire por debajo del atleta
func _alto(pl: PlayerController) -> float:
	var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 0.3, pl.global_position + Vector3.DOWN * 70.0, 1)
	q.exclude = [pl.get_rid()]
	var r := pl.get_world_3d().direct_space_state.intersect_ray(q)
	return INF if r.is_empty() else pl.global_position.y - (r.position as Vector3).y

func en_el_aire() -> bool:
	return _libre

func marca() -> Variant:
	if _libre or _ir >= A_PIE.size():
		return null
	var q: Vector2 = A_PIE[A_PIE.size() - 1] if _ir >= 9 else A_PIE[[0, 3, 3, 3, 5, 5, 8, 8, 8][_ir]]
	return position + Vector3(q.x, -[16.0, 34.0, 34.0, 34.0, 62.0, 62.0, 64.0, 64.0, 64.0, 66.0, 66.0][mini(_ir, 10)] + 1.5, q.y)

func piloto(p: Vector3) -> Vector2:
	var prof := -p.y
	if _libre:
		for cam: Array in _tramos_aire():
			if prof + 5.0 <= float(cam[cam.size() - 1][0]) and prof >= float(cam[0][0]) - 6.0:
				for i in cam.size() - 1:
					if prof + 5.0 <= float(cam[i + 1][0]):
						return (cam[i][1] as Vector2).lerp(cam[i + 1][1], clampf((prof + 5.0 - float(cam[i][0])) / (float(cam[i + 1][0]) - float(cam[i][0])), 0.0, 1.0))
		return _objetivo(prof).eje
	while _ir < A_PIE.size() and (Vector2(p.x, p.z).distance_to(A_PIE[_ir]) < 0.9 or p.z < (A_PIE[_ir] as Vector2).y - 0.4):
		_ir += 1
	return A_PIE[_ir] if _ir < A_PIE.size() else Vector2(2.0, -130.0)

func rehace() -> void:
	super.rehace()
	etapa = 0
	_libre = false
	var prof := -(run_cp_y - position.y)
	_aro = 0
	for q: Array in aros:
		if float(q[0]) < prof:
			_aro += 1
	_ir = 0
var run_cp_y := 0.0

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	var pl: PlayerController = run.player
	var prof := -p.y
	run_cp_y = (run.cp[0] as Vector3).y
	_suena(dt, clampf(-pl.velocity.y / V_CAE, 0.0, 1.0))
	_inmune = maxf(_inmune - dt, 0.0)
	_cayendo = _libre
	if pl.state != PlayerController.State.AIR:
		if _libre:
			_libre = false
			for t: Dictionary in TRAMOS:                               # donde ha caído, ahí se reaparece
				if t.has("pie") and absf(float(t.fin) - prof) < 2.0:
					run.cp = [position + (t.pie as Vector3) + Vector3.UP * 0.05, Vector3.FORWARD]
		if pl.state == PlayerController.State.GROUND and absf(prof - 66.0) < 0.6 and (run.cp[0] as Vector3).y > position.y - 65.0:
			run.cp = [position + Vector3(2.0, -65.95, -111.0), Vector3.FORWARD]
		if run._at.is_empty() and run._pre.is_empty():
			run.camara_fuera()
			if "caida_libre" in pl:
				pl.set("caida_libre", false)
	else:
		if not _libre and pl.velocity.y < -8.0 and _alto(pl) > 9.0:
			_libre = true
		if _libre:
			var t := _objetivo(prof)
			_planea(dt, p, run, pl, float(t.fin), t.eje, {} if t.has("portal") else {"mat": "losa", "polvo": Color(0.78, 0.70, 0.90), "brilla": false}, bool(t.escena))
			if prof > FONDO_T - 42.0:
				run.charla.di("s_portal", true)
	if not _sofa and Vector2(p.x, p.z).distance_to(Vector2(-18.4, -80.0)) < 2.2 and absf(prof - 62.4) < 1.5:
		_sofa = true
		run.hud.flash("EL SOFÁ DE SEBAS")
		run._sfx("chime", 0.9, 0.7)
	if _aro < aros.size() and prof > float(aros[_aro][0]):
		if Vector2(p.x, p.z).distance_to(aros[_aro][1]) < R_ARO:
			run._sfx("chime", 0.9, 0.8 + _aro * 0.18)
			run.destello(0.35, 0.3)
			run.hud.flash("¡POR EL ARO!")
			_oro = maxf(_oro, 0.8)
			_estallido.restart(); _estallido.emitting = true
		_aro += 1
	if _nova < 2 and prof > [40.0, 84.0][_nova]:
		_estalla(run)
	_arde(dt)
	_peligros(dt, p, run)
	_pinta_estela(dt, pl)
