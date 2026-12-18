extends GutTest
## Recorrido del mundo: suelo continuo en las rutas, sin enemigos/hogueras dentro de sólidos.

var _world: Node3D


func before_each() -> void:
	GameState.SAVE_PATH = "user://test_partida.json"
	GameState.reset_new_game()
	_world = (load(Registry.SCENE_WORLD) as PackedScene).instantiate() as Node3D
	add_child_autofree(_world)
	await wait_physics_frames(4)


func _ray_down(x: float, z: float) -> Dictionary:
	var space := _world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -20, z), 1)
	return space.intersect_ray(q)


func _inside_solid(p: Vector3) -> bool:
	var space := _world.get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 1
	return space.intersect_point(q, 1).size() > 0


func test_main_route_has_ground() -> void:
	var pts: Array[Vector2] = [Vector2(0, 8), Vector2(0, 0), Vector2(7, -60), Vector2(12, -64), Vector2(40, -85),
		Vector2(75, -88), Vector2(130, -88), Vector2(160, -90), Vector2(0, -112), Vector2(0, -128),
		Vector2(0, -160), Vector2(0, -212), Vector2(0, -245), Vector2(0, -268)]
	for p in pts:
		var h := _ray_down(p.x, p.y)
		assert_false(h.is_empty(), "sin suelo en %s" % p)
		if not h.is_empty():
			assert_lt(absf((h.position as Vector3).y), 3.0, "suelo raro en %s: y=%s" % [p, h.position.y])


func test_route_samples_no_holes() -> void:
	# muestreo denso de la calle mayor y de la cresta
	for z in range(-10, -240, -6):
		var h := _ray_down(0.0, float(z))
		assert_false(h.is_empty(), "agujero en (0,%d)" % z)


func test_actors_not_buried() -> void:
	var count := 0
	for grp in [Registry.GROUP_ENEMY, Registry.GROUP_CAMPFIRE]:
		for n in get_tree().get_nodes_in_group(grp):
			var n3 := n as Node3D
			if n3 == null or not _world.is_ancestor_of(n3):
				continue
			count += 1
			assert_false(_inside_solid(n3.global_position + Vector3(0, 1.0, 0)), "%s dentro de un sólido en %s" % [n3.name, n3.global_position])
			var h := _ray_down(n3.global_position.x, n3.global_position.z)
			if not h.is_empty() and n3.global_position.y > 0.0:
				pass
			assert_false(h.is_empty(), "%s sin suelo en %s" % [n3.name, n3.global_position])
	assert_gt(count, 5)


func test_zone_mapping() -> void:
	assert_eq(_world.call("_zone_for", Vector3(0, 0, 0)), Registry.ZONE_GALLOWS)
	assert_eq(_world.call("_zone_for", Vector3(0, 0, -80)), Registry.ZONE_TOWN)
	assert_eq(_world.call("_zone_for", Vector3(80, 0, -88)), Registry.ZONE_CANYON)
	assert_eq(_world.call("_zone_for", Vector3(0, 0, -200)), Registry.ZONE_MESA)
