class_name Sheriff
extends BossBase
## El Sheriff Sin Cara (~2.3 m, cara de cera con estrella). F1: duelo de ráfagas, patada, carga con escopeta.
## F2 (50%): invoca 2 necrófagos, abanico de 6 balas, estrella bumerán.

const NAME_TAG := "SHERIFF SIN CARA"
const RED := Color(1.0, 0.2, 0.1)
const RIG_SCALE := 1.22   # ~3.4 m con sombrero: le saca más de metro y medio al jugador

var _rig: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _tail_l: Node3D
var _tail_r: Node3D
var _star: MeshInstance3D
var _star2: MeshInstance3D
var _halo: OmniLight3D
var _aim: float = 0.0
var _aim_t: float = 0.0
var _kick: float = 0.0
var _kick_t: float = 0.0
var _raise: float = 0.0
var _raise_t: float = 0.0
var _walk: float = 0.0
var _t: float = 0.0
var _smoke_t: float = 0.0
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
	hurtbox_radius = 0.75
	hurtbox_height = 2.9
	knockback_resistance = 0.85
	music_track = "boss_sheriff"
	death_fx_scale = 2.0
	arena_radius = 13.5


func _build_model(m: Node3D) -> void:
	var coat := Color("2a1f19")
	var coat_dark := Color("1b1411")
	var wax := Color("efe3c8")
	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.scale = Vector3.ONE * RIG_SCALE
	m.add_child(_rig)
	# piernas: pantalón, botas altas con espuelas de estrella
	_leg_l = MeshKit.joint("LegL", Vector3(-0.22, 1.0, 0), _rig)
	_leg_r = MeshKit.joint("LegR", Vector3(0.22, 1.0, 0), _rig)
	for leg in [_leg_l, _leg_r]:
		MeshKit.box(Vector3(0.3, 0.6, 0.32), Palette.BLACK, Vector3(0, -0.3, 0), Vector3.ZERO, leg)
		MeshKit.box(Vector3(0.34, 0.5, 0.36), Palette.LEATHER.darkened(0.35), Vector3(0, -0.72, 0.0), Vector3.ZERO, leg)
		MeshKit.box(Vector3(0.38, 0.08, 0.4), Palette.LEATHER.darkened(0.2), Vector3(0, -0.5, 0.0), Vector3.ZERO, leg)   # vuelta de la bota
		MeshKit.box(Vector3(0.34, 0.14, 0.54), Palette.WOOD_DARK, Vector3(0, -0.95, 0.08), Vector3.ZERO, leg)
		MeshKit.cylinder(0.02, 0.02, 0.2, Palette.METAL, Vector3(0, -0.92, -0.26), Vector3(90, 0, 0), leg, 4)
		MeshKit.prism(Vector3(0.16, 0.16, 0.03), Palette.GOLD, Vector3(0, -0.92, -0.37), Vector3(0, 90, 0), leg)
	# torso (respira) con chaleco, bandolera y cinturón
	_torso = MeshKit.joint("Torso", Vector3(0, 1.2, 0), _rig)
	MeshKit.box(Vector3(1.0, 0.95, 0.55), coat, Vector3(0, 0.4, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.42, 0.85, 0.06), Palette.CLOTH_RED.darkened(0.3), Vector3(0, 0.38, 0.28), Vector3.ZERO, _torso)   # chaleco
	for i in 4:
		MeshKit.sphere(0.03, Palette.GOLD, Vector3(0, 0.1 + i * 0.18, 0.32), _torso, 4)
	MeshKit.box(Vector3(0.12, 1.25, 0.6), Palette.LEATHER, Vector3(0, 0.38, 0.0), Vector3(0, 0, 38), _torso)    # bandolera
	for i in 6:
		var by := 0.05 + i * 0.13
		MeshKit.box(Vector3(0.05, 0.12, 0.05), Palette.GOLD, Vector3(-0.32 + i * 0.13, by, 0.31), Vector3(0, 0, 38), _torso)
	MeshKit.box(Vector3(1.04, 0.12, 0.6), Palette.LEATHER, Vector3(0, 0.0, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.2, 0.16, 0.05), Palette.GOLD, Vector3(0, 0.0, 0.31), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.16, 0.4, 0.2), Palette.LEATHER.darkened(0.3), Vector3(0.52, -0.2, 0.08), Vector3(0, 0, -8), _torso)   # funda
	# esclavina (capa corta) sobre los hombros: silueta ancha a la altura de los ojos
	MeshKit.box(Vector3(1.35, 0.32, 0.72), coat_dark, Vector3(0, 0.82, -0.02), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(1.25, 0.18, 0.66), coat_dark, Vector3(0, 0.62, -0.04), Vector3(6, 0, 0), _torso)
	MeshKit.box(Vector3(0.5, 0.18, 0.45), Palette.CLOTH_RED, Vector3(0, 0.95, 0.05), Vector3.ZERO, _torso)   # pañuelo
	MeshKit.prism(Vector3(0.3, 0.3, 0.06), Palette.CLOTH_RED, Vector3(0, 0.78, 0.26), Vector3(0, 0, 180), _torso)
	# faldones del abrigo (se mecen)
	_tail_l = MeshKit.joint("TailL", Vector3(-0.3, 0.0, -0.05), _torso)
	_tail_r = MeshKit.joint("TailR", Vector3(0.3, 0.0, -0.05), _torso)
	for t in [_tail_l, _tail_r]:
		MeshKit.box(Vector3(0.52, 1.05, 0.12), coat, Vector3(0, -0.52, -0.22), Vector3(8, 0, 0), t)
		MeshKit.box(Vector3(0.5, 0.9, 0.1), coat, Vector3(0, -0.45, 0.25), Vector3(-6, 0, 0), t)
		MeshKit.box(Vector3(0.12, 0.95, 0.5), coat_dark, Vector3(signf(t.position.x) * 0.28, -0.48, 0.0), Vector3.ZERO, t)
	# cabeza lisa de cera (sin cara), goterones, estrella clavada con un clavo y sangre
	_head = MeshKit.joint("Head", Vector3(0, 1.1, 0), _torso)
	var head := MeshKit.sphere(0.3, wax, Vector3(0, 0.0, 0), _head, 14)
	head.scale = Vector3(0.92, 1.12, 0.95)
	head.material_override = MeshKit.material(wax, 0.25)
	for d in [Vector3(-0.2, -0.2, 0.15), Vector3(0.12, -0.25, 0.2), Vector3(0.22, -0.18, 0.08), Vector3(-0.05, -0.27, 0.22)]:
		var drip := MeshKit.capsule(0.035, 0.22, wax, d, Vector3.ZERO, _head)
		drip.material_override = MeshKit.material(wax, 0.2)
	_star = MeshKit.prism(Vector3(0.26, 0.24, 0.04), Palette.GOLD, Vector3(0, 0.1, 0.28), Vector3(-8, 0, 0), _head)
	_star2 = MeshKit.prism(Vector3(0.26, 0.24, 0.04), Palette.GOLD, Vector3(0, 0.08, 0.285), Vector3(-8, 0, 180), _head)
	MeshKit.cylinder(0.025, 0.025, 0.12, Palette.METAL, Vector3(0, 0.09, 0.33), Vector3(90, 0, 0), _head, 6)
	MeshKit.box(Vector3(0.025, 0.22, 0.02), Palette.BLOOD, Vector3(0.03, -0.06, 0.29), Vector3(-10, 0, 0), _head)
	# sombrero: ala ancha con bordes levantados, copa con cinta de cuero y un agujero de bala
	MeshKit.cylinder(0.68, 0.68, 0.05, Palette.BLACK, Vector3(0, 0.25, 0), Vector3.ZERO, _head, 18)
	for sx in [-1.0, 1.0]:
		MeshKit.box(Vector3(0.24, 0.05, 1.1), Palette.BLACK, Vector3(sx * 0.62, 0.32, 0), Vector3(0, 0, sx * 28.0), _head)
	MeshKit.cylinder(0.3, 0.35, 0.36, Palette.BLACK, Vector3(0, 0.45, 0), Vector3.ZERO, _head, 14)
	MeshKit.cylinder(0.355, 0.355, 0.07, Palette.LEATHER, Vector3(0, 0.31, 0), Vector3.ZERO, _head, 14)
	MeshKit.box(Vector3(0.22, 0.05, 0.25), Palette.BLACK, Vector3(0, 0.63, 0), Vector3.ZERO, _head)   # hendidura
	BossUtil.glow(MeshKit.sphere(0.03, Palette.FIRE, Vector3(0.18, 0.5, 0.24), _head, 4), Palette.FIRE, 1.5)
	# resplandor maldito bajo el ala (se ve verde en la sombra de la cara)
	_halo = OmniLight3D.new()
	_halo.position = Vector3(0, -0.05, 0.55)
	_halo.light_color = Palette.CURSE
	_halo.light_energy = 0.7
	_halo.omni_range = 1.6
	_halo.shadow_enabled = false
	_head.add_child(_halo)
	# brazos (manga, puño, guante) con revólver y escopeta de dos cañones
	_arm_r = MeshKit.joint("ArmR", Vector3(0.62, 0.8, 0), _torso)
	_arm_l = MeshKit.joint("ArmL", Vector3(-0.62, 0.8, 0), _torso)
	for arm in [_arm_r, _arm_l]:
		MeshKit.box(Vector3(0.24, 0.8, 0.26), coat, Vector3(0, -0.4, 0), Vector3.ZERO, arm)
		MeshKit.box(Vector3(0.28, 0.14, 0.3), coat_dark, Vector3(0, -0.78, 0), Vector3.ZERO, arm)
		MeshKit.box(Vector3(0.2, 0.2, 0.2), Palette.BLACK, Vector3(0, -0.92, 0), Vector3.ZERO, arm)
	# revólver: cañón largo, tambor y culata de hueso
	MeshKit.box(Vector3(0.09, 0.09, 0.55), Palette.METAL, Vector3(0, -0.9, 0.34), Vector3.ZERO, _arm_r)
	MeshKit.cylinder(0.07, 0.07, 0.14, Palette.METAL.darkened(0.3), Vector3(0, -0.92, 0.12), Vector3(90, 0, 0), _arm_r, 6)
	MeshKit.box(Vector3(0.08, 0.2, 0.1), Palette.BONE, Vector3(0, -1.0, 0.02), Vector3(-15, 0, 0), _arm_r)
	# escopeta recortada
	for sx in [-0.045, 0.045]:
		MeshKit.cylinder(0.045, 0.045, 1.05, Palette.METAL.darkened(0.2), Vector3(sx, -0.9, 0.5), Vector3(90, 0, 0), _arm_l, 6)
	MeshKit.box(Vector3(0.14, 0.18, 0.45), Palette.WOOD, Vector3(0, -0.96, -0.12), Vector3(-10, 0, 0), _arm_l)


func _reset_pose() -> void:
	_aim_t = 0.0
	_kick_t = 0.0
	_raise_t = 0.0


func _on_phase2() -> void:
	# la estrella se pone al rojo y la cera empieza a humear
	for s in [_star, _star2]:
		BossUtil.glow(s, Color(1.0, 0.35, 0.1), 4.0)
	_halo.light_color = Color(1.0, 0.35, 0.1)
	_halo.light_energy = 1.4
	_halo.omni_range = 2.4


func _animate(delta: float) -> void:
	_t += delta
	var sp := Vector2(velocity.x, velocity.z).length()
	_walk += delta * sp * 1.6
	var k := clampf(12.0 * delta, 0.0, 1.0)
	_aim = lerpf(_aim, _aim_t, k)
	_kick = lerpf(_kick, _kick_t, clampf(14.0 * delta, 0.0, 1.0))
	_raise = lerpf(_raise, _raise_t, k)
	var amp := clampf(sp / 4.0, 0.0, 1.0)
	var breath := sin(_t * 1.7)
	_leg_l.rotation.x = sin(_walk) * 0.6 * amp
	_leg_r.rotation.x = -sin(_walk) * 0.6 * amp - _kick * 1.5
	_arm_r.rotation.x = -_aim * 1.45 + sin(_walk) * 0.4 * amp
	_arm_r.rotation.z = 0.12 * (1.0 - _aim) + 0.04 * breath   # mano junto a la funda
	_arm_l.rotation.x = -_aim * 0.4 - sin(_walk) * 0.4 * amp - _raise * 2.6
	_arm_l.rotation.z = -0.1 - _raise * 0.25
	_torso.scale = Vector3(1.0 + 0.015 * breath, 1.0 + 0.02 * breath, 1.0)
	_torso.rotation.x = 0.1 * amp + 0.18 * _kick - 0.05 * _aim
	_head.rotation.z = 0.08 * sin(_t * 0.6) * (1.0 - _aim)
	_head.rotation.x = -0.12 * _raise
	var sway := sin(_walk * 2.0) * 0.25 * amp + sin(_t * 2.3) * 0.05
	_tail_l.rotation.x = 0.25 * amp + sway + _kick * 0.4
	_tail_r.rotation.x = 0.25 * amp - sway + _kick * 0.6
	model.position.y = absf(sin(_walk)) * 0.07 * amp
	if phase >= 2:
		_smoke_t -= delta
		if _smoke_t <= 0.0:
			_smoke_t = 0.6
			Fx.spawn(&"smoke", _head.global_position + Vector3.UP * 0.3, Vector3.UP, 0.5)
		_halo.light_energy = 1.2 + 0.4 * sin(_t * 9.0)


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
	return global_position + forward() * 1.3 + right_vec() * 0.75 + Vector3.UP * 2.1


# ---------------------------------------------------------------- ataques
func _atk_duel() -> void:
	# Duelo: levanta la mano izquierda contando, la derecha sobre la funda; desenfunda en "¡TRES!"
	_aim_t = 0.0
	_raise_t = 1.0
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
	_raise_t = 0.0
	_aim_t = 1.0
	Audio.play(&"bell", global_position)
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
	BossUtil.glint(fx_root(), from, Color(1.0, 0.3, 0.2), 0.5, tele)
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
	BossUtil.decal_fan(fx_root(), global_position, rotation.y, 3.6, 50.0, 0.6, RED)
	BossUtil.glint(fx_root(), global_position + forward() * 0.8 + Vector3.UP * 1.0, Palette.GOLD, 0.5, 0.4)
	if not await _wait(0.4):
		return
	open_parry_window(0.3)
	if not await _wait(0.2):
		return
	Audio.play(&"slash_heavy", global_position)
	Fx.spawn(&"dust", global_position + forward() * 1.6, Vector3.UP, 1.2)
	if is_target_valid() and BossUtil.in_cone(target.global_position, global_position, forward(), 3.6, 50.0):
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
	BossUtil.glint(fx_root(), _muzzle(), Color(1.0, 0.5, 0.2), 0.7, 0.6)
	Audio.play(&"reload", global_position)
	if not await _wait(0.7):
		return
	var hit := false
	var t := 0.0
	while t < 0.65:
		_move_vel = dir * 20.0
		if not hit and is_target_valid() and BossUtil.in_circle(target.global_position, global_position + dir * 0.5, 1.7):
			hit = BossUtil.damage_player(self, 30.0, &"melee", 12.0, 40.0, true)
		if int(t * 12.0) != int((t + get_physics_process_delta_time()) * 12.0):
			Fx.spawn(&"step_dust", global_position, Vector3.UP, 1.4)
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
	BossUtil.glint(fx_root(), _muzzle(), Color(1.0, 0.3, 0.2), 0.8, 0.7)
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
	BossUtil.glint(fx_root(), _head.global_position + Vector3.UP * 0.1 + forward() * 0.4, Palette.GOLD, 0.7, 0.6)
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
	# la estrella vuela tumbada y ardiendo: se ve de canto desde la cámara baja, así que es grande y brilla
	BossUtil.glow(MeshKit.prism(Vector3(1.1, 1.0, 0.12), Palette.GOLD, Vector3.ZERO, Vector3(90, 0, 0), vis), Palette.GOLD, 2.5)
	BossUtil.glow(MeshKit.prism(Vector3(1.1, 1.0, 0.12), Palette.GOLD, Vector3(0, 0, -0.12), Vector3(90, 0, 180), vis), Palette.GOLD, 2.5)
	var sl := OmniLight3D.new()
	sl.light_color = Palette.GOLD
	sl.light_energy = 1.5
	sl.omni_range = 4.0
	vis.add_child(sl)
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
		var spot: Vector3 = global_position + right_vec() * (4.5 * side) + forward() * 2.0
		g.global_position = BossUtil.clamp_to_radius(spot, home_position, arena_radius - 1.5)
		register_minion(g)
		Fx.spawn(&"curse", g.global_position + Vector3.UP, Vector3.UP, 1.5)
		Fx.spawn(&"dust", g.global_position, Vector3.UP, 1.5)
