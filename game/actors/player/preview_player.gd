extends PreviewStage
## Escenario de prueba del jugador con un muñeco enemigo delante.


func _build_preview() -> void:
	var dummy := EnemyBase.new()
	dummy.max_health = 500.0
	dummy.position = Vector3(0.0, 0.1, 1.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	dummy.add_child(cs)
	var m := Node3D.new()
	m.name = "Model"
	dummy.add_child(m)
	MeshKit.capsule(0.4, 1.8, Palette.ASH, Vector3(0, 0.9, 0), Vector3.ZERO, m)
	add_child(dummy)
