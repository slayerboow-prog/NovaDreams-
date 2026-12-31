extends Node
## Prepara los datos de cada sector (s_x_z.bin) a partir del JSON del generador. Uso: godot --headless res://tools/barcelona/cocina.tscn
func _ready() -> void:
	var D := "res://assets/barcelona/"
	var n := 0
	var zonas := ["", "rambla/", "fabra/", "macba/", "forum/", "arc/", "sagrada_f/", "centro/"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): zonas = [a.substr(8) + "/"]
	for z: String in zonas:
		if not FileAccess.file_exists(D + z + "distrito.json") and not FileAccess.file_exists(D + z + "distrito.json.gz"): continue
		var man: Dictionary = BcnDistrito._json(D + z + "distrito.json")
		for k: Array in man.sectores:
			var f := D + z + "s_%d_%d" % [k[0], k[1]]
			var c := Vector3((k[0] + 0.5) * float(man.sector_m), 0, (k[1] + 0.5) * float(man.sector_m))
			var b := var_to_bytes(BcnDistrito.cuece(BcnDistrito._json(f + ".json"), c)).compress(FileAccess.COMPRESSION_GZIP)
			FileAccess.open(f + ".bin", FileAccess.WRITE).store_buffer(b)
			n += 1
	print("sectores preparados: ", n)
	get_tree().quit()
