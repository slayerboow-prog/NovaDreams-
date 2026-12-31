extends Node
## Hace la foto aérea de la isla que enseña el mapa y la guarda en assets/ui/mapa_isla.jpg.
## Hay que volver a lanzarlo cuando cambie la isla (hace falta tarjeta gráfica o xvfb; con el mismo motor de dibujo que la web):
##   godot --rendering-driver opengl3 res://tools/cuece_mapa.tscn
## Antes la hacía cada móvil cada vez que abría el mapa: quitaba las distancias de dibujado de toda la ciudad, la dibujaba entera tres
## veces y pedía de golpe decenas de megas. Se quedaba congelado, y en el iPhone el navegador podía cerrar la página.
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	Settings.graphics_preset = 2
	var g: Node = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	for i in 10: await get_tree().process_frame
	g.start_mode("freerun")
	for i in 30: await get_tree().process_frame
	var ms := MapScreen.new()
	add_child(ms)
	ms.setup(g)
	await ms.render_aerial()
	var im: Image = ms.tex.get_image()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGB8)
	im.save_jpg("res://assets/ui/mapa_isla.jpg", 0.95)
	print("MAPA ", im.get_size(), " ", im.get_format())
	get_tree().quit()
