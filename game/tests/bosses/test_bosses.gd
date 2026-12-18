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


# ---------------------------------------------------------------- simulación de combate
class FakePlayer extends Node3D:
	var dead := false
	var velocity := Vector3.ZERO

	func take_damage(_info: DamageInfo) -> bool:
		return true

	func is_rolling() -> bool:
		return false


var _defeated: Array = []
var _phases: Array = []
var _won_calls: int = 0


func before_each() -> void:
	GameState.SAVE_PATH = "user://test_partida.json"
	GameState.reset_new_game()
	_defeated.clear()
	_phases.clear()
	_won_calls = 0
	Events.boss_defeated.connect(_on_defeated)
	Events.boss_phase_changed.connect(_on_phase)


func after_each() -> void:
	if Events.boss_defeated.is_connected(_on_defeated):
		Events.boss_defeated.disconnect(_on_defeated)
	if Events.boss_phase_changed.is_connected(_on_phase):
		Events.boss_phase_changed.disconnect(_on_phase)
	GameState.reset_new_game()


func _on_defeated(id: String) -> void:
	_defeated.append(id)


func _on_phase(id: String, p: int) -> void:
	_phases.append([id, p])


func _on_won() -> void:
	_won_calls += 1


func _spawn(id: String, dist: float = 9.0) -> Array:
	var p := FakePlayer.new()
	p.add_to_group(Registry.GROUP_PLAYER)
	add_child_autofree(p)
	var b := (load(Registry.BOSS_SCENES[id]) as PackedScene).instantiate() as BossBase
	add_child_autofree(b)
	p.global_position = Vector3(0, 0, dist)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return [b, p]


func _hit(b: EnemyBase, amount: float) -> void:
	b.take_damage(DamageInfo.make(amount, null, &"bullet"))


## Deja correr n fotogramas y comprueba que el jefe no sale de la arena ni se queda con NaN.
func _run(b: BossBase, p: Node3D, frames: int, radius: float) -> void:
	for i in frames:
		await get_tree().physics_frame
		if not is_instance_valid(b):
			return
		assert_false(is_nan(b.global_position.x) or is_nan(b.global_position.z), "posición válida")
		assert_lte(Vector2(b.global_position.x - b.home_position.x, b.global_position.z - b.home_position.z).length(), radius + 0.5, "dentro de la arena")


func test_sheriff_full_fight() -> void:
	var r: Array = await _spawn("sheriff")
	var b: BossBase = r[0]
	var p: Node3D = r[1]
	b.start_fight()
	assert_true(b.fight_started)
	await _run(b, p, 900, 40.0)
	assert_false(b.dead)
	_hit(b, b.health.max_health * 0.55)
	assert_eq(b.phase, 2, "fase 2 al 50 por ciento")
	assert_true(_phases.has(["sheriff", 2]))
	await _run(b, p, 900, 40.0)
	assert_lt(b.alive_minions(), 4, "sin invocaciones infinitas")
	_hit(b, 99999.0)
	assert_true(b.dead)
	assert_eq(_defeated, ["sheriff"])
	assert_true(GameState.is_boss_defeated("sheriff"))
	await get_tree().create_timer(2.0, true, false, true).timeout   # deja acabar el vuelo de dientes (Fx) antes de liberar al jugador


func test_widow_full_fight() -> void:
	var r: Array = await _spawn("widow", 12.0)
	var b: BossBase = r[0]
	var p: Node3D = r[1]
	b.start_fight()
	await _run(b, p, 900, 60.0)
	_hit(b, b.health.max_health * 0.55)
	assert_eq(b.phase, 2)
	await _run(b, p, 900, 60.0)
	_hit(b, 99999.0)
	assert_true(b.dead)
	assert_eq(_defeated, ["widow"])
	await get_tree().create_timer(2.0, true, false, true).timeout   # deja acabar el vuelo de dientes (Fx) antes de liberar al jugador


func test_preacher_bison_and_win() -> void:
	var r: Array = await _spawn("preacher", 10.0)
	var b: BossBase = r[0]
	var p: Node3D = r[1]
	b.set("win_callback", Callable(self, "_on_won"))
	b.start_fight()
	await _run(b, p, 600, 15.0)
	# muerte de la fase 1: NO emite boss_defeated, aparece el Bisonte
	_hit(b, 99999.0)
	assert_false(b.dead, "la fase 1 no mata")
	assert_eq(b.phase, 2)
	assert_eq(_defeated.size(), 0, "boss_defeated no se emite al morir la F1")
	assert_true(_phases.has(["preacher", 2]))
	assert_gt(b.health.current, 1000.0, "vida del bisonte repuesta")
	assert_true(b.health.invulnerable, "invulnerable durante la transformación")
	# esperar a que acabe la transformación (~5 s) y combatir unos segundos con el bisonte
	for i in 420:
		await get_tree().physics_frame
	assert_false(b.health.invulnerable, "la transformación termina")
	assert_true((b.get("_bison") as Node3D).visible, "bisonte visible")
	await _run(b, p, 900, 15.0)
	assert_eq(_won_calls, 0)
	_hit(b, 99999.0)
	assert_true(b.dead)
	assert_eq(_defeated, ["preacher"])
	# win a los 4 s reales
	await get_tree().create_timer(4.5, true, false, true).timeout
	assert_eq(_won_calls, 1, "Game.win se llama una sola vez")
