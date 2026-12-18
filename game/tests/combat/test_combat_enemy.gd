extends GutTest
## Combat.explode / hitscan contra hurtboxes ficticias y EnemyBase (aturdir, parry, muerte, recompensas).


class Dummy extends Node3D:
	var hits: Array[DamageInfo] = []
	func take_damage(info: DamageInfo) -> bool:
		hits.append(info)
		return true


func before_each() -> void:
	GameState.reset_new_game()


func after_each() -> void:
	Game.reset_time_scale()
	GameState.reset_new_game()


func _dummy(team: String, pos: Vector3) -> Dummy:
	var d := Dummy.new()
	add_child_autofree(d)
	d.global_position = pos
	var hb := Hurtbox.create(d, team, 0.5, 1.8)
	hb.receiver = d
	return d


func _physics_settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_explode_hits_inside_radius_only() -> void:
	var near := _dummy("enemy", Vector3(1, 0, 0))
	var far := _dummy("enemy", Vector3(30, 0, 0))
	await _physics_settle()
	var n := Combat.explode(near, Vector3.ZERO, 4.0, 50.0, null, true)
	assert_eq(n, 1)
	assert_eq(near.hits.size(), 1)
	assert_eq(far.hits.size(), 0)
	assert_gt(near.hits[0].amount, 0.0)
	assert_lte(near.hits[0].amount, 50.0)
	assert_eq(near.hits[0].kind, &"explosion")


func test_explode_falloff_closer_hurts_more() -> void:
	var a := _dummy("enemy", Vector3(0.5, 0, 0))
	var b := _dummy("enemy", Vector3(3, 0, 0))
	await _physics_settle()
	Combat.explode(a, Vector3.ZERO, 4.0, 100.0, null, true)
	assert_gt(a.hits[0].amount, b.hits[0].amount)


func test_explode_team_filter() -> void:
	var foe := _dummy("enemy", Vector3(1, 0, 0))
	var me := _dummy("player", Vector3(-1, 0, 0))
	await _physics_settle()
	Combat.explode(foe, Vector3.ZERO, 4.0, 30.0, null, false, "player")
	assert_eq(foe.hits.size(), 1)
	assert_eq(me.hits.size(), 0)
	Combat.explode(foe, Vector3.ZERO, 4.0, 30.0, null, true)
	assert_eq(me.hits.size(), 1)


func test_hitscan_hits_enemy_hurtbox_for_player_team() -> void:
	var foe := _dummy("enemy", Vector3(5, 0, 0))
	await _physics_settle()
	var info := DamageInfo.make(20.0, null, &"bullet")
	var r := Combat.hitscan(foe, Vector3(0, 1, 0), Vector3.RIGHT, 30.0, "player", info)
	assert_true(r["hit"])
	assert_true(r["damaged"])
	assert_eq(foe.hits.size(), 1)
	assert_ne(foe.hits[0].knockback, Vector3.ZERO)


func test_hitscan_ignores_own_team_and_misses() -> void:
	var friend := _dummy("player", Vector3(5, 0, 0))
	await _physics_settle()
	var r := Combat.hitscan(friend, Vector3(0, 1, 0), Vector3.RIGHT, 30.0, "player", DamageInfo.make(20.0, null, &"bullet"))
	assert_false(r["damaged"])
	assert_eq(friend.hits.size(), 0)
	var miss := Combat.hitscan(friend, Vector3(0, 1, 0), Vector3.LEFT, 30.0, "player", DamageInfo.make(20.0, null, &"bullet"))
	assert_false(miss["hit"])


func _enemy(hp: float = 100.0, reward: int = 40, poise: float = 40.0) -> EnemyBase:
	var e := EnemyBase.new()
	e.max_health = hp
	e.teeth_reward = reward
	e.max_poise = poise
	add_child_autofree(e)
	return e


func test_enemy_takes_damage_and_wakes() -> void:
	var e := _enemy()
	var info := DamageInfo.make(30.0, null, &"bullet")
	assert_true(e.take_damage(info))
	assert_almost_eq(e.health.current, 70.0, 0.01)
	assert_true(e.aggro)


func test_enemy_poise_break_staggers_and_crit() -> void:
	var e := _enemy(1000.0)
	var hit := DamageInfo.make(5.0, null, &"melee")
	hit.poise_damage = 100.0
	e.take_damage(hit)
	assert_true(e.is_staggered())
	var crit := DamageInfo.make(10.0, null, &"melee")
	e.take_damage(crit)
	assert_true(crit.critical)
	assert_almost_eq(crit.amount, 25.0, 0.01)
	var shot := DamageInfo.make(10.0, null, &"bullet")
	e.take_damage(shot)
	assert_false(shot.critical)


func test_enemy_parry_window_and_get_parried() -> void:
	var e := _enemy()
	assert_false(e.is_parryable())
	e.open_parry_window(0.5)
	assert_true(e.is_parryable())
	e.get_parried()
	assert_false(e.is_parryable())
	assert_true(e.is_staggered())


func test_enemy_death_rewards_teeth_once() -> void:
	var e := _enemy(10.0, 40)
	var killed := []
	e.died_signal.connect(func(_x: EnemyBase) -> void: killed.append(1))
	e.take_damage(DamageInfo.make(50.0, null, &"bullet"))
	assert_true(e.dead)
	assert_eq(GameState.teeth, 40)
	e.take_damage(DamageInfo.make(50.0, null, &"bullet"))
	assert_eq(GameState.teeth, 40)
	assert_eq(killed.size(), 1)


func test_enemy_reward_scales_with_ng_plus() -> void:
	GameState.ng_plus = 2
	var e := _enemy(10.0, 40)
	e.take_damage(DamageInfo.make(500.0, null, &"bullet"))
	assert_eq(GameState.teeth, 60)


func test_enemy_health_scales_with_ng_plus() -> void:
	GameState.ng_plus = 2
	var e := _enemy(100.0)
	assert_almost_eq(e.health.max_health, 200.0, 0.01)


func test_boss_death_marks_defeated() -> void:
	var e := EnemyBase.new()
	e.max_health = 10.0
	e.is_boss = true
	e.boss_id = "qa_boss"
	add_child_autofree(e)
	e.take_damage(DamageInfo.make(99.0, null, &"bullet"))
	assert_true(GameState.is_boss_defeated("qa_boss"))
	assert_true(e.is_in_group(Registry.GROUP_BOSS))


func test_dead_enemy_not_hurtable() -> void:
	var e := _enemy(10.0)
	e.take_damage(DamageInfo.make(99.0, null, &"bullet"))
	assert_false(e.take_damage(DamageInfo.make(1.0, null, &"bullet")))
