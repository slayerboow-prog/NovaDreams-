extends Node
## Qué se ve de la persona cuando manda la figura de energía (no debería quedar nada de su ropa)
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	RenderingServer.render_loop_enabled = false
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 20: await get_tree().process_frame
	var f := FormaPoder.pon(game)
	f.transforma(FormaPoder.ANCESTRAL, true)
	for i in 150: await get_tree().process_frame
	var mal := 0
	for n: Node in game.rig.find_children("*", "VisualInstance3D", true, false):
		var v := n as VisualInstance3D
		if v.is_visible_in_tree() and v.layers != 0 and not f.is_ancestor_of(n) and not (String(n.name) in ["CuerpoEnergia", "CabezaNova", "pelo"]):
			print("SE VE ", game.rig.get_path_to(n), " ", n.get_class()); mal += 0 if n is Light3D else 1
	f.apaga()
	for i in 200: await get_tree().process_frame
	var vuelve := true
	for q: String in ["piel", "camiseta", "pantalon", "pelo", "zapatillas"]:
		var m := game.rig.human.skeleton.find_child(q, true, false) as MeshInstance3D
		vuelve = vuelve and m.visible and m.layers != 0 and m.material_overlay == null
	print("RESULTADO  restos=", mal, "  al apagar vuelve todo=", vuelve, "  forma=", f.forma)
	get_tree().quit()
