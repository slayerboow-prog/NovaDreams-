extends Node
## Primera escena: si en este navegador hay un personaje privado guardado, lo carga antes de abrir el juego.

func _ready() -> void:
	if MiPersonaje.guardado():
		await get_tree().process_frame
		await MiPersonaje.carga(get_tree())
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
