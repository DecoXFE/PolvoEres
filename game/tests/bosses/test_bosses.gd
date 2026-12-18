extends GutTest
## Los jefes se instancian con el contrato correcto y no reaccionan antes de start_fight().


func test_bosses_contract() -> void:
	for id in Registry.BOSS_SCENES:
		var b := (load(Registry.BOSS_SCENES[id]) as PackedScene).instantiate() as EnemyBase
		add_child_autofree(b)
		assert_true(b.is_boss, "%s is_boss" % id)
		assert_eq(b.boss_id, id)
		assert_true(b.has_method("start_fight"))
		await get_tree().physics_frame
		assert_false(b.aggro, "%s no aggro antes del combate" % id)
