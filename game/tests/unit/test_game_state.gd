extends GutTest
## Pruebas del estado de partida (progresión, consumibles, tumba, guardado).


func before_each() -> void:
	GameState.SAVE_PATH = "user://test_partida.json"
	GameState.reset_new_game()


func test_level_up_spends_teeth_and_raises_stat() -> void:
	var cost := GameState.level_up_cost()
	GameState.add_teeth(cost + 5)
	assert_true(GameState.level_up("vigor"))
	assert_eq(GameState.stats["vigor"], 11)
	assert_eq(GameState.level, 2)
	assert_eq(GameState.teeth, 5)


func test_level_up_fails_without_teeth() -> void:
	assert_false(GameState.level_up("brazo"))
	assert_eq(GameState.level, 1)


func test_death_drops_teeth_into_grave_and_recovers() -> void:
	GameState.add_teeth(300)
	GameState.on_player_death(Vector3(1, 2, 3))
	assert_eq(GameState.teeth, 0)
	assert_eq(GameState.grave_position(), Vector3(1, 2, 3))
	assert_eq(GameState.recover_grave(), 300)
	assert_eq(GameState.teeth, 300)
	assert_true(GameState.grave.is_empty())


func test_reload_uses_reserve() -> void:
	for i in 4:
		assert_true(GameState.shoot_bullet())
	assert_eq(GameState.ammo_loaded, 2)
	assert_eq(GameState.reload(), 4)
	assert_eq(GameState.ammo_loaded, 6)
	assert_eq(GameState.ammo_reserve, 20)


func test_save_roundtrip() -> void:
	GameState.add_teeth(123)
	GameState.light_campfire("town")
	var d := GameState.to_dict()
	GameState.reset_new_game()
	GameState.from_dict(d)
	assert_eq(GameState.teeth, 123)
	assert_true(GameState.lit_campfires.has("town"))
	assert_eq(GameState.last_campfire, "town")
