class_name SueltaGuiones
extends RefCounted
## Devuelve la memoria que Godot 4.4/4.5 se queda al compilar los guiones.
##
## El motor guarda el árbol de análisis de cada guion mientras otro lo necesite. Como aquí casi todos se nombran entre sí, forman
## círculos y no se sueltan nunca: más de 100 MB que en el iPhone cuentan para que el navegador cierre la página. Una vez compilados
## no sirven de nada (si un guion nuevo los necesita, el motor los vuelve a leer).
##
## El motor los borra con GDScriptCache::remove_script(ruta), que llama al destruir un guion que tuviera variables de ese tipo. Así que:
##   1. se aparta la ruta de cada guion bueno (su sitio en la caché se va con él; el árbol se queda en la ruta vieja),
##   2. se destruye un guion de usar y tirar cuyas variables son «moldes» que llevan prestadas esas rutas,
##   3. se devuelven las rutas. Guiones, instancias y variables estáticas no se tocan.

const Moldes := preload("res://scripts/core/suelta_moldes.gd")
const APARTE := "#aparte"

## Suelta los árboles de todos los guiones cargados. Llamar sin nada compilándose. Devuelve cuántos ha repasado.
static func suelta() -> int:
	var v := Engine.get_version_info()
	if v.major != 4 or v.minor < 4 or v.minor > 5:
		return 0                              # (comprobado solo con el motor 4.4 y 4.5)
	var rutas: Array[String] = []
	_busca("res://scripts", rutas)
	var gs: Array[GDScript] = []
	for p in rutas:
		if ResourceLoader.has_cached(p):
			var g := load(p) as GDScript       # ya está en memoria: no lee nada
			if g and g.resource_path == p and g != (Moldes as GDScript):
				gs.append(g)
	var mapa := (Moldes as GDScript).get_script_constant_map()
	var n := mini(gs.size(), mapa.size())
	var t := "extends RefCounted\nconst M := preload(\"res://scripts/core/suelta_moldes.gd\")\n"
	for i in n:
		t += "var v%d: M.M%d\n" % [i, i]
	var tirar := GDScript.new()
	tirar.source_code = t
	if tirar.reload() != OK:
		return 0
	var otro := GDScript.new()
	otro.source_code = "extends RefCounted\n"
	if otro.reload() != OK:
		return 0
	rutas.clear()
	for i in n:
		var p := gs[i].resource_path
		rutas.append(p)
		gs[i].resource_path = p + APARTE
		(mapa["M%d" % i] as GDScript).set_path_cache(p)
	# El motor también guarda en su caché el guion de usar y tirar: se le pasa a la ruta vacía y otro ocupa ese sitio.
	# Al quedarse sin dueño se destruye, y con él el motor olvida esas rutas (y sus árboles).
	tirar.resource_path = ""
	tirar = null
	otro.resource_path = ""
	for i in n:
		(mapa["M%d" % i] as GDScript).set_path_cache("")
		gs[i].resource_path = rutas[i]
	return n

static func _busca(d: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(d):
		var n := f.trim_suffix(".remap")
		if n.ends_with(".gdc"):
			n = n.trim_suffix("c")
		if n.ends_with(".gd") and not out.has(d + "/" + n):
			out.append(d + "/" + n)
	for s in DirAccess.get_directories_at(d):
		_busca(d + "/" + s, out)
