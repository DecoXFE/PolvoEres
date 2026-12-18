class_name Sheriff
extends BossBase
## El Sheriff Sin Cara (~2.3 m, cara de cera con estrella). F1: duelo de ráfagas, patada, carga con escopeta.
## F2 (50%): invoca 2 necrófagos, abanico de 6 balas, estrella bumerán.

const NAME_TAG := "SHERIFF SIN CARA"
const RED := Color(1.0, 0.2, 0.1)

var _arm_r: Node3D
var _arm_l: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _aim: float = 0.0
var _aim_t: float = 0.0
var _kick: float = 0.0
var _kick_t: float = 0.0
var _walk: float = 0.0
var _summoned: bool = false


func _init() -> void:
	is_boss = true
	boss_id = "sheriff"
	display_name = "El Sheriff Sin Cara"
	max_health = 950.0
	teeth_reward = 900
	max_poise = 160.0
	stagger_time = 1.3
	move_speed = 3.8
	turn_speed = 6.0
	hurtbox_radius = 0.6
	hurtbox_height = 2.4
	knockback_resistance = 0.85
	music_track = "boss_sheriff"
	death_fx_scale = 2.0


func _build_model(m: Node3D) -> void:
	var coat := Palette.WOOD_DARK
	var wax := Color("e8dcc3")
	_leg_l = MeshKit.joint("LegL", Vector3(-0.22, 1.0, 0), m)
	_leg_r = MeshKit.joint("LegR", Vector3(0.22, 1.0, 0), m)
	for leg in [_leg_l, _leg_r]:
		MeshKit.box(Vector3(0.3, 0.95, 0.32), Palette.BLACK, Vector3(0, -0.48, 0), Vector3.ZERO, leg)
		MeshKit.box(Vector3(0.34, 0.14, 0.5), Palette.WOOD_DARK, Vector3(0, -0.95, 0.07), Vector3.ZERO, leg)
	MeshKit.box(Vector3(1.0, 0.95, 0.55), coat, Vector3(0, 1.6, 0), Vector3.ZERO, m)
	MeshKit.box(Vector3(1.1, 0.8, 0.62), coat, Vector3(0, 0.95, 0), Vector3.ZERO, m)  # faldón del abrigo
	MeshKit.box(Vector3(1.02, 0.1, 0.58), Palette.LEATHER, Vector3(0, 1.2, 0), Vector3.ZERO, m)
	MeshKit.box(Vector3(0.18, 0.14, 0.04), Palette.GOLD, Vector3(0, 1.2, 0.31), Vector3.ZERO, m)
	MeshKit.box(Vector3(0.9, 0.12, 0.5), Palette.BONE, Vector3(0, 2.02, 0.02), Vector3.ZERO, m)  # cuello
	# cabeza lisa de cera (sin cara) + estrella
	var head := MeshKit.sphere(0.3, wax, Vector3(0, 2.3, 0), m, 12)
	head.scale = Vector3(0.92, 1.1, 0.95)
	MeshKit.prism(Vector3(0.24, 0.22, 0.04), Palette.GOLD, Vector3(0, 2.42, 0.28), Vector3.ZERO, m)
	MeshKit.prism(Vector3(0.24, 0.22, 0.04), Palette.GOLD, Vector3(0, 2.4, 0.285), Vector3(0, 0, 180), m)
	MeshKit.cylinder(0.62, 0.62, 0.05, Palette.BLACK, Vector3(0, 2.55, 0), Vector3.ZERO, m, 14)
	MeshKit.cylinder(0.3, 0.34, 0.3, Palette.BLACK, Vector3(0, 2.72, 0), Vector3.ZERO, m, 12)
	# brazos
	_arm_r = MeshKit.joint("ArmR", Vector3(0.62, 2.0, 0), m)
	_arm_l = MeshKit.joint("ArmL", Vector3(-0.62, 2.0, 0), m)
	for arm in [_arm_r, _arm_l]:
		MeshKit.box(Vector3(0.22, 0.85, 0.24), coat, Vector3(0, -0.42, 0), Vector3.ZERO, arm)
		MeshKit.sphere(0.13, wax, Vector3(0, -0.9, 0), arm, 8)
	MeshKit.box(Vector3(0.1, 0.16, 0.42), Palette.METAL, Vector3(0, -0.92, 0.22), Vector3.ZERO, _arm_r)   # revólver
	MeshKit.box(Vector3(0.1, 0.1, 1.0), Palette.METAL, Vector3(0, -0.92, 0.45), Vector3.ZERO, _arm_l)     # escopeta
	MeshKit.box(Vector3(0.14, 0.18, 0.4), Palette.WOOD, Vector3(0, -0.95, -0.1), Vector3.ZERO, _arm_l)


func _animate(delta: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	_walk += delta * sp * 1.8
	_aim = lerpf(_aim, _aim_t, clampf(12.0 * delta, 0.0, 1.0))
	_kick = lerpf(_kick, _kick_t, clampf(14.0 * delta, 0.0, 1.0))
	var amp := clampf(sp / 4.0, 0.0, 1.0)
	_leg_l.rotation.x = sin(_walk) * 0.6 * amp
	_leg_r.rotation.x = -sin(_walk) * 0.6 * amp - _kick * 1.4
	_arm_r.rotation.x = -_aim * 1.45 + sin(_walk) * 0.4 * amp
	_arm_l.rotation.x = -_aim * 0.4 - sin(_walk) * 0.4 * amp
	model.position.y = absf(sin(_walk)) * 0.06 * amp


func _idle_move(delta: float) -> void:
	var d := distance_to_target()
	face_direction(direction_to_target(), delta)
	if d > 5.5:
		var dir := direction_to_target()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed


func _next_cooldown() -> float:
	return randf_range(0.9, 1.5) if phase == 1 else randf_range(0.5, 1.0)


func _pick_attack() -> StringName:
	if phase >= 2 and not _summoned:
		return &"phase2"
	var d := distance_to_target()
	var pool: Array = []
	if d < 4.0:
		pool = [&"kick", &"kick", &"duel", &"charge"]
	else:
		pool = [&"duel", &"duel", &"charge"]
	if phase >= 2:
		pool.append_array([&"fan", &"fan", &"star", &"star"])
	return _choose(pool)


func _run_attack(a: StringName) -> void:
	match a:
		&"duel": await _atk_duel()
		&"kick": await _atk_kick()
		&"charge": await _atk_charge()
		&"fan": await _atk_fan()
		&"star": await _atk_star()
		&"phase2": await _atk_phase2()


func _muzzle() -> Vector3:
	return global_position + forward() * 0.9 + right_vec() * 0.6 + Vector3.UP * 1.4


# ---------------------------------------------------------------- ataques
func _atk_duel() -> void:
	_aim_t = 1.0
	face_target_instant()
	Audio.play(&"sheriff_count", global_position)
	Events.subtitle.emit(NAME_TAG, "Uno...", 0.7)
	if not await _wait(0.75, 2.0):
		return
	Audio.play(&"sheriff_count", global_position)
	Events.subtitle.emit(NAME_TAG, "Dos...", 0.7)
	if not await _wait(0.75, 2.0):
		return
	Events.subtitle.emit(NAME_TAG, "¡TRES!", 0.5)
	for i in 3:
		if not await _fire_shot(0.42):
			return
		if not await _wait(0.12):
			return
	_aim_t = 0.0
	await _wait(0.5)


func _fire_shot(tele: float) -> bool:
	if not is_target_valid():
		return false
	face_target_instant()
	var from := _muzzle()
	var aim := target.global_position + Vector3.UP * 1.0
	var dir := (aim - from).normalized()
	BossUtil.laser(fx_root(), from, from + dir * 30.0, tele)
	if not await _wait(tele):
		return false
	shoot_bullet(from, dir, 16.0)
	return true


func _atk_kick() -> void:
	var t := 0.0
	while distance_to_target() > 3.0 and t < 1.6:
		face_direction(direction_to_target(), get_physics_process_delta_time(), 1.5)
		_move_vel = direction_to_target() * 6.5
		if not await _frame():
			return
		t += get_physics_process_delta_time()
	_move_vel = Vector3.ZERO
	face_target_instant()
	_kick_t = 1.0
	BossUtil.decal_fan(fx_root(), global_position, rotation.y, 3.4, 50.0, 0.6, RED)
	if not await _wait(0.4):
		return
	open_parry_window(0.3)
	if not await _wait(0.2):
		return
	Audio.play(&"slash_heavy", global_position)
	if is_target_valid() and BossUtil.in_cone(target.global_position, global_position, forward(), 3.4, 50.0):
		BossUtil.damage_player(self, 22.0, &"melee", 9.0, 30.0, true)
	await _wait(0.2)
	_kick_t = 0.0
	await _wait(0.5)


func _atk_charge() -> void:
	_aim_t = 0.5
	if not await _wait(0.5, 4.0):
		return
	var yaw := rotation.y
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	BossUtil.decal_rect(fx_root(), global_position, yaw, 14.0, 2.4, 0.7, RED)
	if not await _wait(0.7):
		return
	var hit := false
	var t := 0.0
	while t < 0.65:
		_move_vel = dir * 20.0
		if not hit and is_target_valid() and BossUtil.in_circle(target.global_position, global_position + dir * 0.5, 1.7):
			hit = BossUtil.damage_player(self, 30.0, &"melee", 12.0, 40.0, true)
		if global_position.distance_to(home_position) > 17.5:
			break
		if not await _frame():
			return
		t += get_physics_process_delta_time()
	_move_vel = Vector3.ZERO
	# culatazo de escopeta
	_aim_t = 1.0
	BossUtil.decal_fan(fx_root(), global_position, yaw, 7.0, 35.0, 0.4, RED)
	if not await _wait(0.4):
		return
	Fx.spawn(&"muzzle", _muzzle(), forward())
	Audio.play(&"gunshot_enemy", global_position)
	Game.shake(0.4, 0.2)
	if is_target_valid() and BossUtil.in_cone(target.global_position, global_position, Vector3(sin(yaw), 0, cos(yaw)), 7.0, 35.0):
		BossUtil.damage_player(self, 26.0, &"bullet", 11.0, 40.0, false)
	_aim_t = 0.0
	await _wait(0.8)


func _atk_fan() -> void:
	_aim_t = 1.0
	if not await _wait(0.4, 4.0):
		return
	var yaw := rotation.y
	BossUtil.decal_fan(fx_root(), global_position, yaw, 16.0, 25.0, 0.8, RED)
	if not await _wait(0.8):
		return
	var from := _muzzle()
	for i in 6:
		var ang := yaw + deg_to_rad(-25.0 + 50.0 * float(i) / 5.0)
		shoot_bullet(from, Vector3(sin(ang), 0.0, cos(ang)), 11.0, 16.0)
	Game.shake(0.4, 0.2)
	_aim_t = 0.0
	await _wait(0.8)


func _atk_star() -> void:
	_aim_t = 0.7
	if not await _wait(0.3, 4.0):
		return
	if not is_target_valid():
		return
	var dest := target.global_position
	dest.y = 0.0
	var from := global_position
	var to := dest - from
	to.y = 0.0
	var dist := to.length()
	var dir := to.normalized()
	BossUtil.decal_rect(fx_root(), from, atan2(dir.x, dir.z), dist + 3.0, 1.6, 0.7, Palette.GOLD)
	if not await _wait(0.7):
		return
	var star := BossHazard.new()
	star.mode = &"boomerang"
	star.damage = 24.0
	star.radius = 1.1
	star.life = 7.0
	star.speed = 15.0
	star.kind = &"melee"
	star.source = self
	star.anchor = self
	star.out_target = Vector3(dest.x, 1.2, dest.z) + dir * 3.0
	var vis := Node3D.new()
	star.visual = vis
	MeshKit.prism(Vector3(0.9, 0.8, 0.1), Palette.GOLD, Vector3(0, 0, 0), Vector3.ZERO, vis)
	MeshKit.prism(Vector3(0.9, 0.8, 0.1), Palette.GOLD, Vector3(0, -0.1, 0), Vector3(0, 0, 180), vis)
	star.add_child(vis)
	fx_root().add_child(star)
	star.global_position = from + Vector3(0, 1.2, 0) + dir * 0.8
	Audio.play(&"slash", global_position)
	_aim_t = 0.0
	await _wait(2.6)


func _atk_phase2() -> void:
	face_target_instant()
	Audio.play(&"boss_roar", global_position)
	Fx.spawn(&"dust", global_position, Vector3.UP, 2.0)
	Game.shake(0.6, 0.6)
	Events.subtitle.emit(NAME_TAG, "Ayudantes... levantaos.", 2.0)
	_aim_t = 0.0
	if not await _wait(0.9):
		return
	_summoned = true
	_summon_ghouls()
	await _wait(1.0)


func _summon_ghouls() -> void:
	if not ResourceLoader.exists(Registry.ENEMY_GHOUL):
		return
	var scene := load(Registry.ENEMY_GHOUL) as PackedScene
	if scene == null:
		return
	for side in [-1.0, 1.0]:
		var g := scene.instantiate() as Node3D
		if g == null:
			continue
		fx_root().add_child(g)
		g.global_position = global_position + right_vec() * (4.5 * side) + forward() * 2.0
		if "aggro" in g:
			g.set("aggro", true)
		Fx.spawn(&"curse", g.global_position + Vector3.UP, Vector3.UP, 1.5)
		Fx.spawn(&"dust", g.global_position, Vector3.UP, 1.5)
