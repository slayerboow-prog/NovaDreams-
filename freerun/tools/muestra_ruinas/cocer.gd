extends Node3D
## Deja la plaza lista para el juego: res://assets/ruinas/plaza.res (mallas ya troceadas).
##   godot --headless res://tools/muestra_ruinas/cocer.tscn -- <carpeta con plaza.bin>   (las texturas se copian aparte a assets/ruinas/tex)
func _ready() -> void:
	var m := MuestraRuinas.new()
	m.optimo = true
	add_child(m)
	m.build(OS.get_cmdline_user_args()[0])
	await get_tree().process_frame            # se van las mallas enteras de las que salen los trozos
	m.cocer("res://assets/ruinas/plaza.res")
	get_tree().quit()
