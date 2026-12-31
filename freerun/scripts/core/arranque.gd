extends Node
## Primera escena: si en este navegador hay un personaje privado guardado, lo carga antes de abrir el juego.

func _ready() -> void:
	if MiPersonaje.guardado():
		await get_tree().process_frame
		await MiPersonaje.carga(get_tree())
	var juego: PackedScene = load("res://scenes/main.tscn")      # (con sus guiones)
	SueltaGuiones.suelta()                                        # antes de levantar la ciudad: usará el sitio que queda libre
	get_tree().change_scene_to_packed.call_deferred(juego)
