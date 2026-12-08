extends SceneTree
## Genera docs/RECORRIDOS.md con la ficha técnica de cada recorrido (Courses.sheet).
##   godot --headless -s res://tools/course_sheets.gd
func _init() -> void:
	var s := "# Recorridos de parkour y acrobacias\n\n"
	s += "Fichas generadas desde scripts/level/courses.gd (`godot --headless -s res://tools/course_sheets.gd`).\n"
	s += "Coordenadas del mundo en metros; distancias medidas a lo largo del recorrido entre caras de las piezas.\n"
	s += "Cada recorrido lo completa el personaje real en la prueba `t_courses` (tests/course_bot.gd).\n\n"
	var by_kind := {}
	for c in Courses.all():
		by_kind[c.kind] = by_kind.get(c.kind, 0) + 1
	s += "| Tipo | Recorridos |\n|---|---|\n"
	for k in Courses.KIND_NAMES:
		s += "| %s | %d |\n" % [Courses.KIND_NAMES[k], by_kind.get(k, 0)]
	s += "\n"
	for c in Courses.all():
		s += Courses.sheet(c)
	var f := FileAccess.open("res://docs/RECORRIDOS.md", FileAccess.WRITE)
	f.store_string(s)
	f.close()
	print("RECORRIDOS.md: ", Courses.all().size(), " recorridos")
	quit()
