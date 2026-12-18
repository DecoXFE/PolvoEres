extends GutTest
## Comprueba que los 6 enemigos cargan, tienen modelo y están en el grupo de reaparición.

func test_enemies_load() -> void:
	for id in ["ghoul", "gunslinger", "coyote", "vulture", "dynamiter", "cactus"]:
		var e := (load(Registry.ENEMY_SCENES[id]) as PackedScene).instantiate() as EnemyBase
		add_child_autofree(e)
		await get_tree().process_frame
		assert_not_null(e.model, id + " tiene Model")
		assert_true(e.is_in_group(Registry.GROUP_RESPAWNABLE), id + " es respawnable")
		assert_gt(e.health.current, 0.0, id + " tiene vida")


class FakePlayer extends Node3D:
	var dead := false
	var velocity := Vector3.ZERO

	func take_damage(_info: DamageInfo) -> bool:
		return true


## El cactus despierta a < 5 m, y luego ataca sin errores (latigazo / espinas).
func test_cactus_wakes_and_attacks() -> void:
	var p := FakePlayer.new()
	p.add_to_group(Registry.GROUP_PLAYER)
	add_child_autofree(p)
	p.position = Vector3(0, 0, 14)
	var c := (load(Registry.ENEMY_CACTUS) as PackedScene).instantiate() as EnemyBase
	add_child_autofree(c)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(c.aggro, "dormido lejos")
	p.position = Vector3(0, 0, 4)
	for i in 30:
		await get_tree().physics_frame
	assert_true(c.aggro, "despierta cerca")
	var seen := {}
	for i in 400:
		await get_tree().physics_frame
		seen[c.state] = true
	assert_true(seen.has(&"whipwind") or seen.has(&"spinewind"), "ataca: " + str(seen.keys()))
