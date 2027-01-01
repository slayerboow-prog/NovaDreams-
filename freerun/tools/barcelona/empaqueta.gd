extends SceneTree
## Paquetes de la web de los barrios grandes, sin un preajuste por cada uno: el principal (edificios de lejos y mapas) y uno por bloque de 256 m, que se
## baja jugando (BcnBloques). uso, con el proyecto ya importado: godot --headless --script res://tools/barcelona/empaqueta.gd -- export/web centro arc ...
const DIR := "res://assets/barcelona/"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var mal := 0
	for z in a.slice(1):
		mal += _zona("res://" + a[0] + "/", z)
	quit(1 if mal > 0 else 0)

func _mete(p: PCKPacker, f: String) -> int:
	if f.ends_with(".png") or f.ends_with(".jpg"):      # una textura viaja ya importada: su .import y lo que hay detrás
		var c := ConfigFile.new()
		if c.load(f + ".import") != OK:
			printerr("EMPAQUETA sin importar ", f)
			return 1
		p.add_file(f + ".import", f + ".import")
		for d: String in c.get_value("deps", "dest_files", []):
			p.add_file(d, d)
		return 0
	return 0 if p.add_file(f, f) == OK else 1

func _zona(sal: String, z: String) -> int:
	var d := DIR + z + "/"
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_bytes(d + "distrito.json.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	var n := int(man.get("por_bloque", 0))
	var gr := {"": []}
	for f0 in DirAccess.get_files_at(d):
		var f := f0.trim_suffix(".import") if f0.ends_with(".import") else f0
		if f.get_extension() in ["scn", "br", "bin", "png", "jpg"] or f in ["distrito.json.gz", "trafico.json.gz"]:
			var t := f.get_basename().split("_")
			var b := ""
			if n > 0 and t[0] == "b":
				b = "_%s_%s" % [t[1], t[2]]
			elif n > 0 and t[0] == "s" and t[1] != "f" and not f.ends_with("_base.scn"):
				b = "_%d_%d" % [floori(float(t[1]) / n), floori(float(t[2]) / n)]
			elif n > 0 and f.ends_with("_base.scn") and t[1] != "f" and FileAccess.file_exists(d + "j_%d_%d.scn" % [floori(float(t[1]) / n), floori(float(t[2]) / n)]):
				continue                          # ya va unida en la malla del bloque
			var l: Array = gr.get_or_add(b, [])
			if f not in l:
				l.append(f)
	var mal := 0
	var total := 0
	for b: String in gr:
		var p := PCKPacker.new()
		var s := sal + "barcelona_%s%s.pck" % [z, b]
		p.pck_start(s)
		for f: String in gr[b]:
			mal += _mete(p, d + f)
		mal += int(p.flush() != OK)
		total += FileAccess.open(s, FileAccess.READ).get_length()
	print("EMPAQUETA %s: principal %.1f MB, %d bloques, total %.1f MB, fallos %d" % [z, FileAccess.open(sal + "barcelona_%s.pck" % z, FileAccess.READ).get_length() / 1e6, gr.size() - 1, total / 1e6, mal])
	return mal
