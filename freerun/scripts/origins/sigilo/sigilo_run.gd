class_name SigiloRun
extends SaltoRun
## ORIGINS · MISIÓN 4 · NO HAGAS RUIDO. Los saqueadores han llegado a por el cubo: hay que sacarlo del barrio, de los patios a
## la reja de las alcantarillas, sin que un rayo lo toque ni un paso se oiga. Usa la base de las misiones de la historia.

const REG_S := "origins_sigilo"

func _init() -> void:
	id = "sigilo"
	phase = "sigilo"

func _reg() -> String:
	return REG_S

func _nombre() -> String:
	return "NO HAGAS RUIDO"

func _texto() -> String:
	var ruta := "res://_privado/sigilo_guion.txt"
	if FileAccess.file_exists(ruta) and OS.get_environment("FR_SIN_PRIVADO") != "1":
		return FileAccess.get_file_as_string(ruta)
	return ""                                # las frases se suben cuando su autor las haya visto: sin ellas se juega igual

func _mundos() -> Array[String]:
	var out: Array[String] = ["barrio"]
	return out

func _crea(_k: String) -> Dimension:
	return DimBarrio.new()

func _primera() -> String:
	return "k_20"

func _premio() -> Vector2i:
	return Vector2i(160, 260)

func _despedida() -> Array:
	return ["DENTRO", "Continúa en las alcantarillas"]

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, SigiloRun.new())

static func resumen() -> String:
	return SaltoRun.resumen_de(REG_S)
