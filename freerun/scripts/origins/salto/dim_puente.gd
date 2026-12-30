class_name DimPuente
extends DimEntre
## EL ENTRE, a nivel. Aquí no se cae: se cruza corriendo por losas de cristal que flotan sobre la garganta, de salto en salto,
## mientras las estrellas estallan alrededor. Al final espera el portal, de pie.

var _fin := 0.0                          # z del final

func levanta() -> void:
	titulo = "EL ENTRE"
	meta = "Cruza el cristal. No mires abajo"
	llegada = Vector3(0.0, 1.6, 0.0)
	suelo = 0.0
	portal_escala = 1.3
	abre_a = 44.0
	caida = -24.0
	_r.seed = 20270104 + variante * 77
	o = DimObra.new(self)
	_losa(Vector3(0.0, 0.0, -3.5), Vector3(3.6, 0.5, 13.0))              # de z = 3 a z = -10
	controles = [[Vector3(0, 0.05, -1.0), Vector3.FORWARD]]
	var x := 0.0
	var y := 0.0
	var z := -10.0
	for i in 11:
		var largo := _r.randf_range(3.4, 5.6)
		x = clampf(x + _r.randf_range(-1.2, 1.2), -3.0, 3.0)
		y += _r.randf_range(-0.22, 0.30)
		z -= _r.randf_range(2.2, 2.6)
		var c := Vector3(x, y, z - largo * 0.5)
		_losa(c, Vector3(2.7, 0.45, largo))
		ruta.append(Vector2(x, c.z + largo * 0.25))
		ruta.append(Vector2(x, c.z - largo * 0.35))
		if i % 4 == 3:
			controles.append([Vector3(x, y + 0.05, c.z + largo * 0.2), Vector3.FORWARD])
		z -= largo
	z -= 2.4
	_losa(Vector3(0.0, y, z - 4.5), Vector3(5.2, 0.6, 9.0))
	ruta.append(Vector2(0.0, z - 2.0))
	_fin = z - 7.0
	salida = Vector3(0.0, y + 2.05, _fin)
	portal_suelo = 2.05
	_decorado(-60.0, 50.0, 9.0, Vector2(0.0, _fin * 0.5))
	tris = o.acaba()
	_haz_estela()
	_haz_chispas()
	_haz_sonido()
	ambiente({"ruido": load(DimObra.RUIDO), "celdas": load("res://assets/historia/cosmos/ruido.png"), "tinte": Vector3(0.45, 1.15, 0.95), "gira": 2.1},
		Color(0.25, 0.75, 0.80), 0.80, Color(0.06, 0.20, 0.30), 0.0012, "vacio")
	sol(Vector3(0.2, -1.0, 0.15), Color(0.45, 0.95, 0.85), 1.2)                 # la garganta alumbra desde abajo
	sol(Vector3(-0.5, 0.7, 0.5), Color(0.75, 0.60, 1.0), 1.3)
	sol(Vector3(0.8, 0.2, -0.6), Color(1.0, 0.55, 0.30), 0.6)

## Losa de cristal: `c` es el centro de la cara de arriba. Lleva los cantos encendidos y esquirlas colgando.
func _losa(c: Vector3, t: Vector3) -> void:
	o.b(c.x - t.x * 0.5, c.y - t.y, c.z - t.z * 0.5, c.x + t.x * 0.5, c.y, c.z + t.z * 0.5, "amatista")
	for s: float in [-1.0, 1.0]:
		o.b(c.x + s * t.x * 0.5 - 0.05, c.y - 0.04, c.z - t.z * 0.5, c.x + s * t.x * 0.5 + 0.05, c.y + 0.012, c.z + t.z * 0.5, "signo", false, DimObra.brillo(Color(0.55, 0.95, 1.0), 1.3))
	for k in 5:
		var p := Vector3(c.x + _r.randf_range(-0.45, 0.45) * t.x, c.y - t.y, c.z + _r.randf_range(-0.45, 0.45) * t.z)
		var l := _r.randf_range(0.8, 2.6)
		o.cil(p + Vector3.DOWN * l * 0.5, _r.randf_range(0.18, 0.4), l, "amatista", false, Basis(Vector3.RIGHT, _r.randf_range(-0.15, 0.15)), 5, 0.02)

func piloto(_p: Vector3) -> Vector2:
	return Vector2.INF

func marca() -> Variant:
	return null

func en_el_aire() -> bool:
	return false

func _haz_peligros() -> void:
	pass

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	var pl: PlayerController = run.player
	_cayendo = pl.state == PlayerController.State.AIR
	_suena(dt, clampf(pl.velocity.length() / 9.0, 0.0, 1.0) * 0.6)
	if _nova < 2 and p.z < [_fin * 0.28, _fin * 0.68][_nova]:
		_estalla(run)
		if _nova == 1:
			run.charla.di("s_firma")
	if p.z < _fin * 0.45:
		run.charla.di("s_eterno")
	_arde(dt)
	_pinta_estela(dt, pl)
