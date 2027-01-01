extends Node
## Los cristales y las cajas se rompen al pasar, desaparecen del dibujo conjunto y vuelven. Necesita ventana (xvfb-run): sin ella no se guardan las copias. uso: rompibles.tscn -- --lugar=cura
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var z := "cura"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): z = a.substr(8)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, z); g.ui.visible = false
	for i in 90: await get_tree().physics_frame
	var L := r.distrito.find_children("*", "BcnRompibles", true, false); var bien := 0; var n := 0; var vuelve := 0
	for q in L:
		for e in q._lista:
			if n >= 12 or e.c == "botella": continue
			n += 1; var i: int = -1; var mm: MultiMesh = q._mm[e.c]
			for k in mm.instance_count:
				if mm.get_instance_transform(k).origin.is_equal_approx(e.x.origin): i = k
			q._rompe(e, Vector3(5, 0, 0)); await get_tree().process_frame; var chico: bool = mm.get_instance_transform(i).basis.get_scale().length() < 0.01
			e.m.visible = true; await get_tree().process_frame; bien += int(chico); vuelve += int(mm.get_instance_transform(i).basis.get_scale().length() > 0.05)
	print("ROMPIBLES %s: se van %d de %d, vuelven %d de %d, conjuntos %d" % [z, bien, n, vuelve, n, L.size()]); get_tree().quit(0 if n > 0 and bien == n and vuelve == n else 1)
