class_name MeteoritoGuion
## Lo que se dicen Máximo y Sebastián la noche del meteorito. Las frases se enseñan antes a su autor: mientras no las apruebe,
## viven fuera del repositorio (en _privado) y aquí no hay ninguna; la misión se juega igual, sin conversación.

const TEXTO := """
"""

static func texto() -> String:
	var ruta := "res://_privado/meteorito_guion.txt"
	if FileAccess.file_exists(ruta) and OS.get_environment("FR_SIN_PRIVADO") != "1":
		return FileAccess.get_file_as_string(ruta)
	return TEXTO
