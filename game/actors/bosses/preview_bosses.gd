extends PreviewStage
## Vista previa de los 3 jefes y de la forma del Bisonte del Fin.


func _init() -> void:
	ground_size = 110.0
	camera_target = Vector3(8, 4, 0)
	camera_distance = 46.0


func _build_preview() -> void:
	var spots: Array = [[Registry.BOSS_SHERIFF, Vector3(-14, 0, 6)], [Registry.BOSS_WIDOW, Vector3(0, 0, 6)], [Registry.BOSS_PREACHER, Vector3(12, 0, 6)]]
	for s in spots:
		var path: String = s[0]
		if ResourceLoader.exists(path):
			var b := (load(path) as PackedScene).instantiate() as Node3D
			add_child(b)
			b.position = s[1]
	var holder := Node3D.new()
	add_child(holder)
	holder.position = Vector3(34, 0, -4)
	BisonModel.build(holder, false)
	holder.scale = Vector3.ONE * 6.0
