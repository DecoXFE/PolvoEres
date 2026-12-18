extends GutTest
## Flujos de GameState: NG+, descanso, tumba, guardado, consumibles, límites.


func before_each() -> void:
	GameState.SAVE_PATH = "user://test_partida.json"
	GameState.reset_new_game()


func after_each() -> void:
	GameState.reset_new_game()


func test_level_cost_increases_with_level() -> void:
	var c1 := GameState.level_up_cost()
	GameState.level = 5
	assert_gt(GameState.level_up_cost(), c1)


func test_level_up_bad_stat_id_rejected() -> void:
	GameState.add_teeth(9999)
	assert_false(GameState.level_up("suerte"))
	assert_eq(GameState.teeth, 9999)


func test_derived_stats_scale() -> void:
	var hp := GameState.max_health()
	GameState.stats["vigor"] = 15
	assert_gt(GameState.max_health(), hp)
	var g := GameState.gun_damage()
	GameState.silver_bullets = true
	assert_gt(GameState.gun_damage(), g)


func test_teeth_never_negative_and_spend() -> void:
	GameState.add_teeth(-50)
	assert_eq(GameState.teeth, 0)
	GameState.add_teeth(30)
	assert_false(GameState.spend_teeth(31))
	assert_true(GameState.spend_teeth(30))
	assert_eq(GameState.teeth, 0)


func test_grave_replaced_by_new_death_with_teeth() -> void:
	GameState.add_teeth(100)
	GameState.on_player_death(Vector3(1, 0, 1))
	GameState.add_teeth(40)
	GameState.on_player_death(Vector3(5, 0, 5))
	assert_eq(int(GameState.grave["amount"]), 40)
	assert_eq(GameState.deaths, 2)


func test_recover_without_grave_is_zero() -> void:
	assert_eq(GameState.recover_grave(), 0)
	assert_eq(GameState.grave_position(), Vector3.ZERO)


func test_flask_and_dynamite_limits() -> void:
	for i in 3:
		assert_true(GameState.use_flask())
	assert_false(GameState.use_flask())
	GameState.add_dynamite(50)
	assert_eq(GameState.dynamite, GameState.dynamite_max)
	GameState.dynamite = 0
	assert_false(GameState.use_dynamite())


func test_ammo_cap_and_empty_gun() -> void:
	GameState.add_ammo(999)
	assert_eq(GameState.ammo_reserve, GameState.ammo_reserve_max)
	GameState.ammo_loaded = 0
	assert_false(GameState.shoot_bullet())
	GameState.ammo_reserve = 2
	assert_eq(GameState.reload(), 2)
	assert_eq(GameState.ammo_loaded, 2)


func test_refill_at_rest() -> void:
	GameState.flasks = 0
	GameState.ammo_loaded = 0
	GameState.ammo_reserve = 0
	GameState.dynamite = 0
	GameState.refill_at_rest()
	assert_eq(GameState.flasks, GameState.flasks_max)
	assert_eq(GameState.ammo_loaded, GameState.ammo_capacity)
	assert_eq(GameState.ammo_reserve, GameState.ammo_reserve_max)
	assert_gt(GameState.dynamite, 0)


func test_campfire_and_boss_flags() -> void:
	GameState.light_campfire("a")
	GameState.light_campfire("a")
	GameState.light_campfire("b")
	assert_eq(GameState.lit_campfires.size(), 2)
	assert_eq(GameState.last_campfire, "b")
	GameState.mark_boss_defeated("x")
	GameState.mark_boss_defeated("x")
	assert_eq(GameState.defeated_bosses.size(), 1)
	assert_true(GameState.is_boss_defeated("x"))
	GameState.set_flag("k", 3)
	assert_eq(GameState.get_flag("k"), 3)
	assert_false(GameState.get_flag("nope"))


func test_ng_plus_keeps_progress_resets_world() -> void:
	GameState.level = 7
	GameState.stats["brazo"] = 14
	GameState.light_campfire("town")
	GameState.mark_boss_defeated("widow")
	GameState.grave = {"x": 1.0, "y": 0.0, "z": 1.0, "amount": 5}
	GameState.start_new_game_plus()
	assert_eq(GameState.ng_plus, 1)
	assert_eq(GameState.level, 7)
	assert_eq(GameState.stats["brazo"], 14)
	assert_true(GameState.lit_campfires.is_empty())
	assert_true(GameState.defeated_bosses.is_empty())
	assert_true(GameState.grave.is_empty())
	assert_eq(GameState.difficulty_multiplier(), 1.5)


func test_reset_new_game_keep_ng() -> void:
	GameState.ng_plus = 2
	GameState.reset_new_game(true)
	assert_eq(GameState.ng_plus, 2)
	GameState.reset_new_game()
	assert_eq(GameState.ng_plus, 0)


func test_save_roundtrip_through_json_file() -> void:
	GameState.add_teeth(77)
	GameState.level = 4
	GameState.stats["vigor"] = 13
	GameState.silver_bullets = true
	GameState.mark_boss_defeated("sheriff")
	GameState.grave = {"x": 1.5, "y": 0.0, "z": -2.0, "amount": 9}
	GameState.set_flag("met", true)
	assert_true(GameState.save_game())
	GameState.reset_new_game()
	assert_true(GameState.load_game())
	assert_eq(GameState.teeth, 77)
	assert_eq(GameState.level, 4)
	assert_eq(GameState.stats["vigor"], 13)
	assert_true(GameState.silver_bullets)
	assert_true(GameState.is_boss_defeated("sheriff"))
	assert_eq(GameState.grave_position(), Vector3(1.5, 0.0, -2.0))
	assert_true(GameState.get_flag("met"))
	GameState.delete_save()
	assert_false(GameState.has_save())


func test_from_dict_missing_keys_uses_defaults() -> void:
	GameState.from_dict({})
	assert_eq(GameState.level, 1)
	assert_eq(GameState.stats["aguante"], 10)
	assert_eq(GameState.flasks, GameState.flasks_max)


func after_all() -> void:
	GameState.delete_save()
	GameState.SAVE_PATH = "user://partida.json"


# ---------------------------------------------------------------- bucle souls completo
func test_death_twice_loses_first_grave() -> void:
	GameState.add_teeth(100)
	GameState.on_player_death(Vector3(1, 0, 2))
	assert_eq(int(GameState.grave["amount"]), 100)
	assert_eq(GameState.teeth, 0)
	GameState.add_teeth(30)
	GameState.on_player_death(Vector3(5, 0, 6))
	assert_eq(int(GameState.grave["amount"]), 30)
	assert_eq(GameState.recover_grave(), 30)
	assert_eq(GameState.teeth, 30)
	assert_eq(GameState.deaths, 2)


func test_death_with_zero_teeth_keeps_old_grave() -> void:
	GameState.add_teeth(50)
	GameState.on_player_death(Vector3(1, 0, 2))
	GameState.on_player_death(Vector3(9, 0, 9))
	assert_eq(int(GameState.grave["amount"]), 50)
	assert_eq(GameState.grave_position(), Vector3(1, 0, 2))


func test_death_refills_consumables() -> void:
	GameState.flasks = 0
	GameState.ammo_loaded = 0
	GameState.ammo_reserve = 0
	GameState.on_player_death(Vector3.ZERO)
	assert_eq(GameState.flasks, GameState.flasks_max)
	assert_eq(GameState.ammo_loaded, GameState.ammo_capacity)
	assert_eq(GameState.ammo_reserve, GameState.ammo_reserve_max)


func test_level_up_with_exact_cost_and_stats() -> void:
	var cost := GameState.level_up_cost()
	GameState.add_teeth(cost)
	assert_true(GameState.level_up("vigor"))
	assert_eq(GameState.teeth, 0)
	assert_eq(GameState.level, 2)
	assert_eq(GameState.max_health(), 112.0)
	GameState.add_teeth(GameState.level_up_cost() - 1)
	assert_false(GameState.level_up("aguante"))


func test_save_load_continue_keeps_grave_and_campfire() -> void:
	GameState.light_campfire("town")
	GameState.add_teeth(40)
	GameState.on_player_death(Vector3(3, 0, -70))
	assert_true(GameState.save_game())
	GameState.reset_new_game()
	assert_true(GameState.load_game())
	assert_eq(GameState.last_campfire, "town")
	assert_eq(int(GameState.grave["amount"]), 40)
	assert_true(GameState.lit_campfires.has("town"))
	GameState.delete_save()
	assert_false(GameState.load_game())


func test_gate_requires_both_seals() -> void:
	assert_false(GameState.is_boss_defeated("sheriff") and GameState.is_boss_defeated("widow"))
	GameState.mark_boss_defeated("sheriff")
	assert_false(GameState.is_boss_defeated("sheriff") and GameState.is_boss_defeated("widow"))
	GameState.mark_boss_defeated("widow")
	assert_true(GameState.is_boss_defeated("sheriff") and GameState.is_boss_defeated("widow"))


func test_ng_plus_keeps_tutorial_flag() -> void:
	GameState.set_flag("tutorial_seen")
	GameState.set_flag("won")
	GameState.start_new_game_plus()
	assert_true(GameState.get_flag("tutorial_seen"))
	assert_false(GameState.get_flag("won"))
	GameState.delete_save()
