extends "res://actors/enemies/enemy_kit.gd"
## Pistolero Hueco: mantiene 8-14 m, apunta con láser rojo 0.7 s y dispara (esquivable rodando). Recarga 2 s.
## Si te acercas: abanica el martillo (ráfaga en abanico, avisada por destello) y rueda para alejarse.

@export var damage: float = 20.0
@export var aim_time: float = 0.7
@export var lock_time: float = 0.45     # el láser deja de seguir al jugador a partir de aquí

var _ammo: int = 6
var _strafe: float = 1.0
var _strafe_t: float = 2.0
var _aim_dir: Vector3 = Vector3.FORWARD
var _laser: Node3D
var _laser_mat: StandardMaterial3D
var _recoil: float = 0.0
var _fan_shots: int = 0
var _fan_telegraphed: bool = false
var _roll_dir: Vector3 = Vector3.ZERO
var _torso: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _leg_r: Node3D
var _leg_l: Node3D


func _init() -> void:
	display_name = "Pistolero Hueco"
	max_health = 55.0
	teeth_reward = 60
	max_poise = 35.0
	move_speed = 3.4
	aggro_range = 18.0
	hurtbox_radius = 0.45
	hurtbox_height = 1.8


func _ready() -> void:
	super()
	_laser = Node3D.new()
	_laser.top_level = true
	_laser.visible = false
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 1.0)
	mi.mesh = bm
	mi.position.z = -0.5
	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.albedo_color = Color(1.0, 0.1, 0.08, 0.85)
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = _laser_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser.add_child(mi)
	add_child(_laser)


func _build_model(root: Node3D) -> void:
	var bone := Palette.BONE.darkened(0.1)
	_leg_l = MeshKit.joint("LegL", Vector3(-0.15, 0.85, 0), root)
	_leg_r = MeshKit.joint("LegR", Vector3(0.15, 0.85, 0), root)
	for l in [_leg_l, _leg_r]:
		MeshKit.box(Vector3(0.2, 0.85, 0.22), Palette.ASH, Vector3(0, -0.42, 0), Vector3.ZERO, l)
		MeshKit.box(Vector3(0.24, 0.12, 0.34), Palette.BLACK, Vector3(0, -0.86, 0.05), Vector3.ZERO, l)
	_torso = MeshKit.joint("Torso", Vector3(0, 0.85, 0), root)
	MeshKit.box(Vector3(0.5, 0.7, 0.3), Palette.CLOTH_RED.darkened(0.3), Vector3(0, 0.38, 0), Vector3.ZERO, _torso)
	MeshKit.cylinder(0.3, 0.4, 0.75, Palette.LEATHER.darkened(0.3), Vector3(0, 0.0, 0), Vector3.ZERO, _torso)   # gabardina
	var head := MeshKit.joint("Head", Vector3(0, 0.82, 0), _torso)
	MeshKit.sphere(0.2, bone, Vector3(0, 0.12, 0), head)
	MeshKit.box(Vector3(0.3, 0.12, 0.05), Palette.BLACK, Vector3(0, 0.14, 0.17), Vector3.ZERO, head)   # cuencas huecas
	_add_eyes(head, Vector3(0, 0.14, 0.2), 0.14, 0.06)
	MeshKit.cylinder(0.5, 0.5, 0.03, Palette.BLACK, Vector3(0, 0.27, 0), Vector3.ZERO, head, 12)       # ala del sombrero
	MeshKit.cylinder(0.2, 0.22, 0.22, Palette.BLACK, Vector3(0, 0.38, 0), Vector3.ZERO, head)
	_arm_l = MeshKit.joint("ArmL", Vector3(-0.32, 0.68, 0), _torso)
	_arm_r = MeshKit.joint("ArmR", Vector3(0.32, 0.68, 0), _torso)
	for a in [_arm_l, _arm_r]:
		MeshKit.box(Vector3(0.14, 0.62, 0.14), Palette.CLOTH_RED.darkened(0.3), Vector3(0, -0.28, 0), Vector3.ZERO, a)
		MeshKit.box(Vector3(0.12, 0.12, 0.12), bone, Vector3(0, -0.62, 0), Vector3.ZERO, a)
	# Revólver en la mano derecha (apunta hacia +Z cuando el brazo está levantado)
	MeshKit.box(Vector3(0.06, 0.07, 0.3), Palette.METAL, Vector3(0, -0.66, 0.0), Vector3(-90, 0, 0), _arm_r)


func _muzzle() -> Vector3:
	return global_transform * Vector3(0.3, 1.3, 0.75)

func _aim_point() -> Vector3:
	if target != null and target.has_method("get_aim_point"):
		return target.call("get_aim_point")
	return target.global_position + Vector3.UP * 1.1


func _ai(delta: float) -> void:
	_cooldown -= delta
	_recoil = maxf(0.0, _recoil - delta)
	match state:
		&"aim":
			_run_aim(delta)
			return
		&"fanwind":
			_run_fanwind(delta)
			return
		&"fan":
			_run_fan(delta)
			return
		&"roll":
			_run_roll(delta)
			return
		&"reload":
			_stop(delta)
			if is_target_valid():
				face_direction(direction_to_target(), delta, 0.5)
			if state_time >= 2.0:
				_ammo = 6
				_cooldown = 0.4
				set_state(&"idle")
			return
	_laser.visible = false
	if _idle_or_leash(delta):
		return
	var dist := distance_to_target()
	var dir := direction_to_target()
	face_direction(dir, delta)
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = -_strafe
		_strafe_t = randf_range(1.5, 3.0)
	var tangent := dir.cross(Vector3.UP) * _strafe
	if dist < 5.0 and _cooldown <= 0.0 and _ammo >= 3 and _has_line_to_target(_muzzle()):
		_start_fan()
		return
	if dist < 2.6 and _cooldown <= 0.8 and randf() < 0.02:
		_start_roll()       # si le pegas demasiado, rueda para ganar distancia
		return
	var mv := Vector3.ZERO
	if dist < 8.0:
		mv = (-dir * 1.0 + tangent * 0.4).normalized()
	elif dist > 14.0:
		mv = dir
	else:
		mv = tangent * 0.5
	_move(mv, move_speed, delta)
	if _cooldown <= 0.0 and dist <= 16.0 and _has_line_to_target(_muzzle()):
		_aim_dir = (_aim_point() - _muzzle()).normalized()
		set_state(&"aim")
		Audio.play(&"empty_click", global_position)


func _run_aim(delta: float) -> void:
	_stop(delta, 30.0)
	if not is_target_valid():
		_laser.visible = false
		set_state(&"idle")
		return
	if state_time < lock_time:
		face_direction(direction_to_target(), delta, 1.5)
		_aim_dir = (_aim_point() - _muzzle()).normalized()
	_update_laser()
	if state_time >= aim_time:
		_fire()


func _update_laser() -> void:
	var from := _muzzle()
	var q := PhysicsRayQueryParameters3D.create(from, from + _aim_dir * 40.0, Registry.MASK_WORLD | Registry.MASK_PLAYER_HURTBOX)
	q.collide_with_areas = true
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var length := 40.0 if r.is_empty() else from.distance_to(r["position"])
	_laser.visible = true
	_laser.look_at_from_position(from, from + _aim_dir, Vector3.UP)
	var w := lerpf(1.0, 2.6, clampf(state_time / aim_time, 0.0, 1.0))
	_laser.scale = Vector3(w, w, length)
	# Parpadeo en el último instante: aviso claro de que va a disparar
	var blink := state_time > aim_time - 0.2 and int(state_time * 40.0) % 2 == 0
	_laser_mat.albedo_color = Color(1.0, 0.9, 0.7, 0.95) if blink else Color(1.0, 0.1, 0.08, 0.85)


func _start_fan() -> void:
	_fan_shots = 0
	_fan_telegraphed = false
	_aim_dir = (_aim_point() - _muzzle()).normalized()
	set_state(&"fanwind")


func _run_fanwind(delta: float) -> void:
	_stop(delta, 30.0)
	if not is_target_valid():
		set_state(&"idle")
		return
	if state_time < 0.3:
		face_direction(direction_to_target(), delta, 1.5)
		_aim_dir = (_aim_point() - _muzzle()).normalized()
	if state_time >= 0.3 and not _fan_telegraphed:
		_fan_telegraphed = true
		_telegraph(Vector3(0.3, 1.3, 0.7), &"empty_click", 1.2)   # destello + clic: va a abanicar
	# Línea tenue fija: el abanico va a barrer alrededor de esta dirección
	_update_laser()
	_laser_mat.albedo_color = Color(1.0, 0.55, 0.1, 0.7)
	if state_time >= 0.6:
		set_state(&"fan")


func _run_fan(delta: float) -> void:
	_stop(delta, 30.0)
	_laser.visible = false
	# 4 disparos separados 0.13 s, barriendo de izquierda a derecha en +-14 grados
	var due := int(state_time / 0.13) + 1
	while _fan_shots < mini(due, 4):
		var a := deg_to_rad(lerpf(-14.0, 14.0, float(_fan_shots) / 3.0))
		var d := _aim_dir.rotated(Vector3.UP, a)
		var from := _muzzle()
		var info := DamageInfo.make(damage * 0.7, self, &"bullet")
		info.poise_damage = 10.0
		var res := Combat.hitscan(self, from, d, 30.0, "enemy", info)
		Fx.bullet_trail(from, res["position"])
		Fx.spawn(&"muzzle", from, d, 0.8)
		Audio.play(&"gunshot_enemy", global_position)
		_recoil = 0.1
		_ammo -= 1
		_fan_shots += 1
	if state_time >= 0.6:
		_start_roll()


func _start_roll() -> void:
	var dir := direction_to_target()
	var side := dir.cross(Vector3.UP) * _strafe
	_roll_dir = (-dir * 0.8 + side * 0.6).normalized()
	Audio.play(&"dodge", global_position)
	Fx.spawn(&"step_dust", global_position, Vector3.UP, 1.0)
	set_state(&"roll")


func _run_roll(delta: float) -> void:
	velocity.x = _roll_dir.x * 8.5
	velocity.z = _roll_dir.z * 8.5
	face_direction(-_roll_dir, delta, 0.5)
	if state_time >= 0.4:
		_cooldown = randf_range(1.0, 1.8)
		set_state(&"idle")


func _fire() -> void:
	_laser.visible = false
	var from := _muzzle()
	var info := DamageInfo.make(damage, self, &"bullet")
	info.poise_damage = 15.0
	var res := Combat.hitscan(self, from, _aim_dir, 40.0, "enemy", info)
	Fx.bullet_trail(from, res["position"])
	Audio.play(&"gunshot_enemy", global_position)
	_recoil = 0.2
	_ammo -= 1
	if _ammo <= 0:
		set_state(&"reload")
	else:
		_cooldown = randf_range(1.2, 2.2)
		set_state(&"idle")


func _cancel_attack() -> void:
	if _laser != null:
		_laser.visible = false


func _on_death(_info: DamageInfo) -> void:
	_cancel_attack()


func _animate(delta: float) -> void:
	_walk_t += _planar_speed() * delta * 2.4
	var amp := _swing_amount()
	var s := sin(_walk_t)
	_leg_r.rotation.x = s * 0.55 * amp
	_leg_l.rotation.x = -s * 0.55 * amp
	var arm_r_t := -s * 0.3 * amp
	var arm_l_t := s * 0.3 * amp
	var lean_t := 0.0
	match state:
		&"aim":
			arm_r_t = -1.57
			arm_l_t = -1.2
			lean_t = 0.08
		&"reload":
			arm_r_t = -0.7 + sin(state_time * 14.0) * 0.1
			arm_l_t = -0.9
			lean_t = 0.2
	if _recoil > 0.0:
		arm_r_t = -2.2
		lean_t = -0.12
	match state:
		&"fanwind":
			arm_r_t = -1.57
			arm_l_t = -0.6 + sin(state_time * 30.0) * 0.1      # mano izquierda lista sobre el martillo
		&"fan":
			arm_r_t = -1.57 - sin(state_time * 60.0) * 0.25
			arm_l_t = -1.0 + sin(state_time * 60.0) * 0.5      # abanica el martillo
	_arm_r.rotation.x = _ease(_arm_r.rotation.x, arm_r_t, 25.0, delta)
	_arm_l.rotation.x = _ease(_arm_l.rotation.x, arm_l_t, 25.0, delta)
	_torso.rotation.x = _ease(_torso.rotation.x, lean_t, 14.0, delta)
	if state == &"roll":
		model.rotation.x = clampf(state_time / 0.4, 0.0, 1.0) * TAU
		model.position.y = 0.4
		return
	model.rotation.x = _hurt_lean()
	model.position.y = absf(s) * 0.04 * amp
