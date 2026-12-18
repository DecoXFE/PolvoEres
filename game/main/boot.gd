extends Node
## Arranque: intro de logos y después la pantalla de título
## (o el mundo si aún no existe el título).

const SPLASH := Registry.SCENE_SPLASH


func _ready() -> void:
	await get_tree().process_frame
	if ResourceLoader.exists(SPLASH):
		var splash: Node = (load(SPLASH) as PackedScene).instantiate()
		add_child(splash)
		await splash.finished
		splash.queue_free()
	if ResourceLoader.exists(Registry.SCENE_TITLE):
		Game.change_scene(Registry.SCENE_TITLE)
	elif ResourceLoader.exists(Registry.SCENE_WORLD):
		Game.change_scene(Registry.SCENE_WORLD)
