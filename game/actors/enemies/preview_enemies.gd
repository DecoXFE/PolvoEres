extends PreviewStage
## Vista previa: los 6 enemigos en fila (sin aggro).

func _init() -> void:
	camera_target = Vector3(0, 1.5, 0)
	camera_distance = 15.0


func _build_preview() -> void:
	var ids: Array[String] = ["ghoul", "gunslinger", "coyote", "vulture", "dynamiter", "cactus"]
	var x := -7.5
	for id in ids:
		var path: String = Registry.ENEMY_SCENES[id]
		if ResourceLoader.exists(path):
			var e := (load(path) as PackedScene).instantiate() as EnemyBase
			e.aggro_range = 0.0
			e.position = Vector3(x, 0.05, 0)
			add_child(e)
		x += 3.0
	# Cámara más baja y frontal para ver bien las siluetas
	camera.position = Vector3(0, 3.2, 11.0)
	camera.look_at(Vector3(0, 1.8, 0), Vector3.UP)
