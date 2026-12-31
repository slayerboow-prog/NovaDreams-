extends Node
## Un piloto sube el andamio de la antena saltando de descansillo en descansillo, sin que nadie lo lleve.
var pl: PlayerController
var d: DimGotic
var _salta := 0
const ESQ := [Vector2(-1.2, -1.2), Vector2(1.2, -1.2), Vector2(1.2, 1.2), Vector2(-1.2, 1.2)]

func _ready() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	var run := GoticRun.entrar(game)
	d = run.act as DimGotic
	pl = game.player
	Settings.parkour_auto = true
	for i in 60 * 2: await get_tree().physics_frame
	if run.pelicula.activa: run.pelicula.salta()
	var esp := 0
	while d.alto_torre == 0.0 and esp < 600:
		esp += 1
		await get_tree().physics_frame
	print("ANDAMIO en ", d.torre, " a ", d.torre.distance_to(d.llegada), " m de casa")
	d.acto = 2
	pl.global_position = d.torre + Vector3(-6.5, 0.4, -1.2)          # en la calle, con unos pasos hasta el primer descansillo
	pl.velocity = Vector3.ZERO
	game.router.scripted = _maneja
	var f := 0
	var techo := pl.global_position.y
	while f < 60 * 90 and d.acto == 2:
		await get_tree().physics_frame
		f += 1
		techo = maxf(techo, pl.global_position.y)
	var ok := d.acto >= 3
	print(("[OK]   " if ok else "[FAIL] ") + "El piloto sube el andamio entero saltando  llegó a %.1f de %.1f m en %.0f s" % [techo - d.torre.y, d.alto_torre - d.torre.y, f / 60.0])
	print("%d bien, %d mal" % [1 if ok else 0, 0 if ok else 1])
	BcnDistrito.noche = false
	get_tree().quit(0 if ok else 1)

func _maneja(i: InputIntent, _x: int) -> void:
	pl.camera_yaw = 0.0
	i.sprint = false
	i.jump_held = _salta > 0
	i.jump_pressed = false
	_salta = maxi(_salta - 1, 0)
	var p := pl.global_position
	var k := clampi(int(floor((p.y - d.torre.y + 0.25) / 1.0)), 0, 17)        # en qué descansillo está (0: la calle)
	var e: Vector2 = ESQ[mini(k, 16) % 4]
	var meta := Vector3(d.torre.x + e.x, p.y, d.torre.z + e.y)
	var dd := Vector2(meta.x - p.x, meta.z - p.z)
	i.move = Vector2(dd.x, -dd.y).limit_length(1.0) if dd.length() > 0.15 else Vector2.ZERO
	if pl.state == PlayerController.State.GROUND and dd.length() < (3.3 if k == 0 else 2.3) and dd.length() > 0.5 and k < 17:
		i.jump_pressed = true
		_salta = 14
