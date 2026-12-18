class_name Widow
extends BossBase
## La Viuda de Hierro: locomotora negra de ~6 m con ocho patas de raíl. Punto débil: la caldera (trasera, x1.5).
## F1: embestida con faro, carbón ardiente, pisotones. F2 (50%): silbato que aturde, giro con las patas, lluvia de brasas.

const ORANGE := Color(1.0, 0.4, 0.1)

var _legs: Array[Node3D] = []
var _leg_side: Array[float] = []
var _leg_front: Array[bool] = []
var _lamp: SpotLight3D
var _lamp_mesh: MeshInstance3D
var _walk: float = 0.0
var _stomp: float = 0.0
var _stomp_t: float = 0.0
var _spinning: bool = false
var _smoke_t: float = 0.0
var _intro_done: bool = false


func _init() -> void:
	is_boss = true
	boss_id = "widow"
	display_name = "La Viuda de Hierro"
	max_health = 1300.0
	teeth_reward = 1600
	max_poise = 260.0
	stagger_time = 1.6
	move_speed = 3.5
	turn_speed = 2.2
	hurtbox_radius = 1.8
	hurtbox_height = 3.6
	knockback_resistance = 0.97
	music_track = "boss_widow"
	death_fx_scale = 3.0


func _build_model(m: Node3D) -> void:
	var iron := Color("1f1b1c")
	var iron2 := Color("2b2526")
	# chasis y caldera
	MeshKit.box(Vector3(2.3, 0.7, 6.3), iron2, Vector3(0, 1.25, 0), Vector3.ZERO, m)
	MeshKit.cylinder(1.15, 1.15, 4.6, iron, Vector3(0, 2.55, 0.5), Vector3(90, 0, 0), m, 14)
	for z in [-1.0, 0.5, 2.0]:
		MeshKit.cylinder(1.22, 1.22, 0.16, Palette.RUST, Vector3(0, 2.55, z), Vector3(90, 0, 0), m, 14)
	MeshKit.cylinder(1.2, 1.2, 0.5, Palette.BLACK, Vector3(0, 2.55, 2.95), Vector3(90, 0, 0), m, 14)
	# faro
	_lamp_mesh = MeshKit.sphere(0.36, Color("fff2b0"), Vector3(0, 2.7, 3.3), m, 10)
	BossUtil.glow(_lamp_mesh, Color("ffe08a"), 2.0)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, 2.7, 3.4)
	_lamp.rotation_degrees = Vector3(0, 180, 0)
	_lamp.spot_range = 22.0
	_lamp.spot_angle = 22.0
	_lamp.light_color = Color("ffd89a")
	_lamp.light_energy = 1.2
	m.add_child(_lamp)
	# chimenea
	MeshKit.cylinder(0.35, 0.3, 1.3, iron, Vector3(0, 3.95, 2.0), Vector3.ZERO, m, 10)
	MeshKit.cylinder(0.62, 0.35, 0.4, iron, Vector3(0, 4.7, 2.0), Vector3.ZERO, m, 10)
	# cabina
	MeshKit.box(Vector3(2.4, 2.6, 1.9), iron, Vector3(0, 3.1, -2.2), Vector3.ZERO, m)
	MeshKit.box(Vector3(2.7, 0.2, 2.2), Palette.WOOD_DARK, Vector3(0, 4.5, -2.2), Vector3.ZERO, m)
	MeshKit.box(Vector3(0.8, 0.8, 0.06), Palette.BLACK, Vector3(1.22, 3.5, -2.2), Vector3.ZERO, m)
	MeshKit.box(Vector3(0.8, 0.8, 0.06), Palette.BLACK, Vector3(-1.22, 3.5, -2.2), Vector3.ZERO, m)
	# caldera: resplandor trasero (punto débil)
	var fire := MeshKit.box(Vector3(1.5, 1.3, 0.12), ORANGE, Vector3(0, 2.2, -3.2), Vector3.ZERO, m)
	BossUtil.glow(fire, ORANGE, 3.0)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.3, -3.7)
	l.omni_range = 8.0
	l.light_color = Color("ff8a3a")
	l.light_energy = 1.6
	m.add_child(l)
	for sx in [-1.0, 1.0]:
		for z in [-0.4, 1.2]:
			BossUtil.glow(MeshKit.box(Vector3(0.06, 0.5, 1.0), ORANGE, Vector3(sx * 1.17, 2.2, z), Vector3.ZERO, m), ORANGE, 2.0)
	# quitanieves con púas
	MeshKit.box(Vector3(2.3, 0.8, 0.9), iron2, Vector3(0, 1.0, 3.45), Vector3(25, 0, 0), m)
	for i in 5:
		MeshKit.prism(Vector3(0.3, 0.6, 0.3), Palette.METAL, Vector3(-0.9 + i * 0.45, 0.85, 3.95), Vector3(90, 0, 0), m)
	# velo de vapor
	for p in [Vector3(0, 5.3, 2.0), Vector3(-1.0, 3.6, 0.6), Vector3(1.0, 3.8, -0.4)]:
		MeshKit.sphere(1.3, Color(0.9, 0.92, 0.95, 0.22), p, m, 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ocho patas de raíl
	var zs := [-2.2, -0.75, 0.75, 2.2]
	for side in [-1.0, 1.0]:
		for z in zs:
			var j := MeshKit.joint("Leg", Vector3(side * 1.25, 1.2, z), m)
			MeshKit.box(Vector3(0.22, 1.3, 0.22), Palette.METAL, Vector3(side * 0.22, -0.61, 0), Vector3(0, 0, side * 20.0), j)
			MeshKit.box(Vector3(0.5, 0.14, 0.9), Palette.RUST, Vector3(side * 0.45, -1.2, 0.1), Vector3.ZERO, j)
			_legs.append(j)
			_leg_side.append(side)
			_leg_front.append(z > 0.0)


func _make_body_shape() -> Shape3D:
	var b := BoxShape3D.new()
	b.size = Vector3(2.6, 3.0, 6.4)
	return b


func _body_shape_y() -> float:
	return 1.9


func _ready() -> void:
	super._ready()
	var hb := BoxShape3D.new()
	hb.size = Vector3(2.8, 3.6, 6.4)
	_hurtbox_set(hb, 1.9)


func _animate(delta: float) -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	_walk += delta * (sp * 0.9 + (7.0 if _spinning else 0.6))
	_stomp = lerpf(_stomp, _stomp_t, clampf(10.0 * delta, 0.0, 1.0))
	var amp := 0.12 + 0.5 * clampf(sp / 5.0, 0.0, 1.0) + (0.4 if _spinning else 0.0)
	for i in _legs.size():
		var ph := _walk + float(i % 4) * PI * 0.5 + (PI if _leg_side[i] > 0.0 else 0.0)
		var rx := sin(ph) * amp
		if _leg_front[i]:
			rx -= _stomp * 0.9
		_legs[i].rotation.x = rx
	_smoke_t -= delta
	if _smoke_t <= 0.0:
		_smoke_t = 0.5
		Fx.spawn(&"smoke", to_global(Vector3(0, 5.0, 2.0)), Vector3.UP, 1.2)


func take_damage(info: DamageInfo) -> bool:
	var src := info.source as Node3D
	if src != null and is_instance_valid(src):
		var to := src.global_position - global_position
		to.y = 0.0
		if to.length() > 0.1 and to.normalized().dot(forward()) < -0.3:
			info.amount *= 1.5
			Fx.spawn(&"spark", to_global(Vector3(0, 2.2, -3.3)), Vector3.BACK, 1.0)
	return super.take_damage(info)


func _idle_move(delta: float) -> void:
	face_direction(direction_to_target(), delta)
	if distance_to_target() > 9.0:
		var dir := direction_to_target()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed


func _next_cooldown() -> float:
	return randf_range(1.0, 1.7) if phase == 1 else randf_range(0.6, 1.1)


func _pick_attack() -> StringName:
	if phase >= 2 and not _intro_done:
		return &"whistle"
	var pool: Array = [&"charge", &"charge", &"coal", &"coal", &"stomp"]
	if distance_to_target() < 8.0:
		pool.append(&"stomp")
	if phase >= 2:
		pool.append_array([&"whistle", &"spin", &"spin", &"embers", &"embers"])
	return _choose(pool)


func _run_attack(a: StringName) -> void:
	match a:
		&"charge": await _atk_charge()
		&"coal": await _atk_coal()
		&"stomp": await _atk_stomp()
		&"whistle": await _atk_whistle()
		&"spin": await _atk_spin()
		&"embers": await _atk_embers()


func _atk_charge() -> void:
	_lamp.light_energy = 6.0
	if not await _wait(0.9, 2.5):
		return
	var yaw := rotation.y
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	BossUtil.decal_rect(fx_root(), global_position, yaw, 32.0, 4.2, 0.9, ORANGE)
	Audio.play(&"train_whistle", global_position)
	if not await _wait(0.9):
		return
	var speed := 4.0
	var t := 0.0
	var hit := false
	while t < 2.0:
		var dt := get_physics_process_delta_time()
		speed = minf(speed + 40.0 * dt, 22.0)
		_move_vel = dir * speed
		if not hit and is_target_valid():
			var rel := target.global_position - global_position
			var z := rel.dot(dir)
			var x := rel.dot(right)
			if z > -3.3 and z < 3.6 and absf(x) < 1.9:
				hit = BossUtil.damage_player(self, 40.0, &"melee", 14.0, 60.0, false)
		var off := global_position - home_position
		off.y = 0.0
		if off.length() > 17.5 and off.dot(dir) > 0.0:
			break
		if not await _frame():
			return
		t += dt
	_move_vel = Vector3.ZERO
	Game.shake(0.8, 0.5)
	Audio.play(&"hit_metal", global_position)
	Fx.spawn(&"dust", global_position + dir * 3.0, Vector3.UP, 3.0)
	_lamp.light_energy = 1.2
	Fx.spawn(&"smoke", to_global(Vector3(0, 2.4, -3.4)), Vector3.UP, 2.5)
	await _wait(1.8)


func _atk_coal() -> void:
	var n := 3 if phase == 1 else 5
	if not await _wait(0.6, 1.5):
		return
	Audio.play(&"train_steam", global_position)
	for i in n:
		if not is_target_valid():
			return
		var land := target.global_position
		if i > 0:
			land += Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
		land.y = 0.0
		BossUtil.decal_circle(fx_root(), land, 2.2, 1.2, ORANGE)
		var lump := MeshKit.sphere(0.45, Palette.BLACK, Vector3.ZERO, null, 8)
		BossUtil.glow(lump, ORANGE, 2.5)
		lob(to_global(Vector3(0, 5.0, 2.0)), land, 1.2, lump, _coal_land.bind(land), 7.0)
		if not await _wait(0.45, 1.0):
			return
	await _wait(1.4)


func _coal_land(pos: Vector3) -> void:
	if dead:
		return
	Combat.explode(self, pos + Vector3.UP * 0.5, 2.4, 20.0 * GameState.difficulty_multiplier(), self, false, "enemy")
	spawn_zone(pos, 2.0, 6.0, 7.0)


func _atk_stomp() -> void:
	var count := 1 if phase == 1 else 3
	for i in count:
		var r := 5.5 + float(i) * 1.5
		var center := global_position + forward() * 1.5
		BossUtil.decal_circle(fx_root(), center, r, 0.9, Color(1.0, 0.2, 0.1))
		_stomp_t = 1.0
		if not await _wait(0.9, 1.0):
			return
		_stomp_t = 0.0
		Game.shake(0.7, 0.3)
		Audio.play(&"hit_metal", global_position)
		Fx.spawn(&"dust", center, Vector3.UP, r / 3.0)
		if is_target_valid() and BossUtil.in_circle(target.global_position, center, r):
			BossUtil.damage_player(self, 26.0, &"melee", 10.0, 40.0, false, center)
		if not await _wait(0.35):
			return
	await _wait(0.8)


func _atk_whistle() -> void:
	_intro_done = true
	Audio.play(&"train_whistle", global_position)
	Fx.spawn(&"smoke", to_global(Vector3(0, 4.8, 2.0)), Vector3.UP, 3.0)
	BossUtil.decal_circle(fx_root(), global_position, 16.0, 1.3, Color(0.7, 0.3, 1.0))
	if not await _wait(1.3):
		return
	Game.shake(0.8, 0.8)
	if is_target_valid() and distance_to_target() < 16.0:
		BossUtil.damage_player(self, 12.0, &"melee", 3.0, 120.0, false)
		var p := Game.get_player()
		if p != null and p.has_method("apply_stun"):
			p.call("apply_stun", 1.3)
	await _wait(0.8)


func _atk_spin() -> void:
	BossUtil.decal_circle(fx_root(), global_position, 7.0, 0.9, Color(1.0, 0.2, 0.1))
	if not await _wait(0.9):
		return
	_spinning = true
	var t := 0.0
	var tick := 0.0
	while t < 2.6:
		var dt := get_physics_process_delta_time()
		rotation.y += 6.0 * dt
		_move_vel = direction_to_target() * 2.5
		tick -= dt
		if tick <= 0.0 and is_target_valid() and BossUtil.in_circle(target.global_position, global_position, 7.0):
			tick = 0.45
			BossUtil.damage_player(self, 16.0, &"melee", 8.0, 30.0, false)
		var a := rotation.y * 2.0
		Fx.spawn(&"dust", global_position + Vector3(sin(a) * 6.0, 0.2, cos(a) * 6.0), Vector3.UP, 0.8)
		if not await _frame():
			_spinning = false
			return
		t += dt
	_spinning = false
	_move_vel = Vector3.ZERO
	await _wait(1.0)


func _atk_embers() -> void:
	for i in 10:
		var pos := Vector3.ZERO
		if i % 3 == 0 and is_target_valid():
			pos = target.global_position
		else:
			var a := randf() * TAU
			var r := sqrt(randf()) * 16.0
			pos = home_position + Vector3(sin(a) * r, 0.0, cos(a) * r)
		pos.y = 0.0
		BossUtil.decal_circle(fx_root(), pos, 2.0, 1.0, ORANGE)
		var ember := MeshKit.sphere(0.4, ORANGE, Vector3.ZERO, null, 8)
		BossUtil.glow(ember, ORANGE, 3.0)
		lob(pos + Vector3.UP * 14.0, pos, 1.0, ember, _ember_land.bind(pos), 0.0)
		if not await _wait(0.28):
			return
	await _wait(1.2)


func _ember_land(pos: Vector3) -> void:
	if dead:
		return
	Combat.explode(self, pos + Vector3.UP * 0.4, 2.0, 18.0 * GameState.difficulty_multiplier(), self, false, "enemy")
