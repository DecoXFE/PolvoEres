extends GutTest
## Comprueba que los 5 enemigos cargan, tienen modelo y están en el grupo de reaparición.

func test_enemies_load() -> void:
	for id in ["ghoul", "gunslinger", "coyote", "vulture", "dynamiter"]:
		var e := (load(Registry.ENEMY_SCENES[id]) as PackedScene).instantiate() as EnemyBase
		add_child_autofree(e)
		await get_tree().process_frame
		assert_not_null(e.model, id + " tiene Model")
		assert_true(e.is_in_group(Registry.GROUP_RESPAWNABLE), id + " es respawnable")
		assert_gt(e.health.current, 0.0, id + " tiene vida")
