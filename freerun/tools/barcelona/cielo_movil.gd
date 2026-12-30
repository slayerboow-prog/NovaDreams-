extends SceneTree
## Cielo de móvil: el panorama HDR pasado a JPG de 2048x1024 con la curva de tono ya aplicada (pesa la décima parte)
func _init() -> void:
	var im := Image.load_from_file("res://assets/barcelona/mat/cielo.hdr")
	im.resize(2048, 1024, Image.INTERPOLATE_LANCZOS)
	im.convert(Image.FORMAT_RGBF)
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y) * 0.62      # se guarda más oscuro y el juego lo sube: así el azul no se quema y las nubes conservan forma
			var mx := maxf(c.r, maxf(c.g, c.b))
			if mx > 1.0: c = c / mx                  # el sol y los brillos: se recortan sin cambiar de color
			im.set_pixel(x, y, c)      # en lineal: el cielo panorámico lo lee tal cual (con curva sRGB salía blanco)
	im.convert(Image.FORMAT_RGB8)
	print("guardado ", im.save_jpg("res://assets/barcelona/mat/cielo_m.jpg", 0.9), " ", im.get_size())
	quit()
