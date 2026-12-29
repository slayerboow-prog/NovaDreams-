extends Node
var mal := 0
## Precursores: suelo debajo, hueco libre, se cogen, cuentan, hablan y se guardan.
##   godot --headless res://tests/precursores/precursores.tscn
func ok(c: bool, t: String) -> void: 
	mal += int(not c)
	print("[OK]   " if c else "[FAIL] ", t)
func fs(n: int) -> void:
	for i in n: await get_tree().physics_frame
func _ready() -> void:
	var antes = SaveData.records.get(RuinasRun.CLAVE)
	SaveData.records.erase(RuinasRun.CLAVE)
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	await fs(10)
	var r := RuinasRun.entrar(game)
	await fs(60)
	SaveData.records.erase(RuinasRun.CLAVE)
	var w: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	for par in 2:
		if par == 1:
			r.tajo._cambia(true); await fs(20)
		for id: String in r.pre._p.keys():
			if r.pre._p[id][1] != (par == 1): continue
			var c: Vector3 = r.pre._p[id][0]
			var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + Vector3.DOWN * 3.0, 1))
			var s := PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); b.radius = 0.36; s.shape = b; s.transform.origin = c
			var d := c.y - (h.position as Vector3).y if h else -1.0
			ok(absf(d - 1.0) < 0.3 and w.intersect_shape(s).is_empty(), "sitio %s: suelo a %.2f, choca %d" % [id, d, w.intersect_shape(s).size()])
	r.tajo._cambia(false); await fs(5)
	var monedas := SaveData.coins
	var n := 0
	for id: String in Precursores.FUERA:
		game.place_player_at((Precursores.FUERA[id] as Vector3) + Vector3.UP * 0.1, Vector3.RIGHT)
		await fs(12)
		n += 1
		if id in r.pre._p: ok(false, "se coge " + id)
		if n == 10:
			ok(not r.hud._lines.is_empty(), "a los diez habla la voz")
	ok(r.pre.cogidos.size() == 21 and SaveData.coins - monedas >= 21 * 5 + 200, "21 cogidos fuera, con sus monedas (%d)" % (SaveData.coins - monedas))
	ok((RuinasRun.hecho().get("precursores", []) as Array).size() == 21, "guardados")
	r._levanta(); await fs(5)
	ok(r.pre.cogidos.size() == 21 and r.pre._p.size() == 9, "al volver siguen cogidos y no reaparecen")
	SaveData.records.erase(RuinasRun.CLAVE)
	if antes != null: SaveData.records[RuinasRun.CLAVE] = antes
	SaveData.save()
	print("FIN: %d fallos" % mal)
	get_tree().quit(1 if mal else 0)
