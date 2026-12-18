extends Node
## Arranque: va a la pantalla de título (o al mundo si aún no existe el título).


func _ready() -> void:
	await get_tree().process_frame
	if ResourceLoader.exists(Registry.SCENE_TITLE):
		Game.change_scene(Registry.SCENE_TITLE)
	elif ResourceLoader.exists(Registry.SCENE_WORLD):
		Game.change_scene(Registry.SCENE_WORLD)
