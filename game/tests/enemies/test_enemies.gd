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


const KIT := preload("res://actors/enemies/enemy_kit.gd")
const IDS: Array[String] = ["ghoul", "gunslinger", "coyote", "vulture", "dynamiter", "cactus"]


func _floor() -> void:
	var f := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(200, 1, 200)
	cs.shape = b
	f.add_child(cs)
	f.position = Vector3(0, -0.5, 0)
	f.collision_layer = Registry.LAYER_WORLD if "LAYER_WORLD" in Registry else 1
	add_child_autofree(f)


func _spawn(id: String, pos: Vector3) -> EnemyBase:
	var e := (load(Registry.ENEMY_SCENES[id]) as PackedScene).instantiate() as EnemyBase
	add_child_autofree(e)
	e.global_position = pos
	return e


func _player_at(pos: Vector3) -> FakePlayer:
	var p := FakePlayer.new()
	p.add_to_group(Registry.GROUP_PLAYER)
	add_child_autofree(p)
	p.position = pos
	return p


## Cada enemigo: se activa al acercarse el jugador y no se hunde bajo el suelo.
func test_each_enemy_aggro() -> void:
	_floor()
	KIT.clear_tokens()
	for id in IDS:
		var p := _player_at(Vector3(0, 0, 4 if id == "cactus" else 6))
		var e := _spawn(id, Vector3(0, 0.1, 0))
		for i in 40:
			await get_tree().physics_frame
		assert_true(e.aggro, id + " entra en aggro cerca del jugador")
		assert_gt(e.global_position.y, -0.5, id + " no atraviesa el suelo")
		p.queue_free()
		e.queue_free()
		await get_tree().process_frame


## Cada enemigo acaba atacando (cambia a un estado de ataque) con el jugador cerca.
func test_each_enemy_attacks() -> void:
	_floor()
	var passive := [&"idle", &"waking", &"hurt", &"stagger", &"dead", &"flee", &"reload"]
	for id in ["ghoul", "gunslinger", "coyote", "vulture", "dynamiter"]:
		KIT.clear_tokens()
		var p := _player_at(Vector3(0, 0, 7))
		var e := _spawn(id, Vector3(0, 0.1, 0))
		var attacked := false
		for i in 600:
			await get_tree().physics_frame
			if not passive.has(e.state) and e.state != &"chase" and e.state != &"circle" and e.state != &"approach" and e.state != &"retreat" and e.state != &"strafe" and e.state != &"orbit" and e.state != &"hover" and e.state != &"circling":
				attacked = true
				break
		assert_true(attacked, id + " ataca alguna vez (estado final " + str(e.state) + ")")
		p.queue_free()
		e.queue_free()
		await get_tree().process_frame


## Matar a cada enemigo da sus dientes (una sola vez) y deja de estar activo.
func test_each_enemy_death_gives_teeth() -> void:
	for id in IDS:
		GameState.teeth = 0
		var e := _spawn(id, Vector3(0, 0, 0))
		await get_tree().physics_frame
		var expected := e.teeth_reward
		var info := DamageInfo.new()
		info.amount = 99999.0
		info.kind = &"melee"
		e.take_damage(info)
		assert_true(e.dead, id + " muere")
		assert_eq(GameState.teeth, expected, id + " da sus dientes")
		assert_false(e.take_damage(info), id + " muerto no recibe más daño")
		assert_eq(KIT.active_attackers(), 0, id + " libera su ficha al morir")
		e.queue_free()
		await get_tree().process_frame


## Máximo 2 atacantes a la vez.
func test_max_two_attackers() -> void:
	_floor()
	KIT.clear_tokens()
	var p := _player_at(Vector3(0, 0, 5))
	var es: Array[EnemyBase] = []
	for i in 5:
		es.append(_spawn("ghoul", Vector3(i - 2, 0.1, 0)))
	var worst := 0
	for i in 500:
		await get_tree().physics_frame
		var n := 0
		for e in es:
			if bool(e.call("has_attack_token")):
				n += 1
		worst = maxi(worst, n)
	assert_lte(worst, 2, "nunca más de 2 fichas de ataque")
	p.queue_free()


## El desvío aturde a quien tiene ventana abierta.
func test_parry_staggers() -> void:
	for id in ["ghoul", "gunslinger", "coyote", "vulture", "dynamiter"]:
		var e := _spawn(id, Vector3.ZERO)
		await get_tree().physics_frame
		e.open_parry_window(0.3)
		assert_true(e.is_parryable(), id + " desviable con ventana abierta")
		e.get_parried()
		assert_true(e.is_staggered(), id + " aturdido tras desvío")
		assert_false(e.is_parryable(), id + " ventana cerrada tras desvío")
		e.queue_free()
		await get_tree().process_frame
