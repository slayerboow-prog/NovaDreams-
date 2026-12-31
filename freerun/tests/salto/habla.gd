extends Node3D
## Captura de una frase de radio larga con los controles táctiles en pantalla: debe caber entre la palanca y los botones.
##   -- --out=<carpeta>
func _ready() -> void:
	var out := "."
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="): out = s.trim_prefix("--out=")
	Settings.force_touch_ui = true
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	SaltoRun.fuerza = ["entre", "puente"]
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	var run := SaltoRun.entrar(game)
	run.charla.calla()
	run.hud.talk([["SEBASTIÁN", "«Te oigo. Mal, pero te oigo. Tengo la mesa llena de libros que nadie ha abierto en siglos y ninguno se parece a lo que tengo delante.»"]])
	for i in 300: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + "/habla.jpg", 0.92)
	get_tree().quit()
