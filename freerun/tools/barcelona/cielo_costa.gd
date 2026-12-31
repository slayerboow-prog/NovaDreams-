extends SceneTree
## Cielo de costa: panorama HDR (Poly Haven, CC0) girado para que su sol coincida con el del juego, en JPG
const SOL := Vector3(0.368, 0.743, 0.559)
func sol(im: Image) -> Vector2:
	var p := Vector2.ZERO; var mj := 0.0
	for y in range(0, im.get_height() / 2):
		for x in im.get_width():
			var c := im.get_pixel(x, y); var v := c.r + c.g + c.b
			if v > mj: mj = v; p = Vector2(x, y)
	return p / Vector2(im.get_size())
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var v := Image.load_from_file("res://assets/barcelona/mat/cielo.hdr"); var sv := sol(v)
	var ref := atan2(0.652, 0.758) / TAU      # el cielo actual y su sol dan la relación entre textura y mundo
	var im := Image.load_from_file(a[0]); im.resize(2048, 1024, Image.INTERPOLATE_LANCZOS); im.convert(Image.FORMAT_RGBF); var s := sol(im)
	var quiero := fposmod(sv.x + atan2(SOL.x, -SOL.z) / TAU - ref, 1.0); var d := int(round((quiero - s.x) * 2048.0))
	print("sol viejo ", sv, " esperado ", ref, " nuevo ", s, " elevacion ", 90.0 - s.y * 180.0, " gira ", d)
	var o := Image.create(2048, 1024, false, Image.FORMAT_RGBF)
	for y in 1024:
		for x in 2048:
			var c := im.get_pixel(posmod(x - d, 2048), y) * 1.15; var mx := maxf(c.r, maxf(c.g, c.b))
			o.set_pixel(x, y, c / mx if mx > 1.0 else c)
	o.convert(Image.FORMAT_RGB8); print(o.save_jpg(a[1], 0.9)); quit()
