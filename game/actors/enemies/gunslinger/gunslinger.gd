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
var _arm_r: Array[Node3D] = []
var _arm_l: Array[Node3D] = []
var _leg_r: Array[Node3D] = []
var _leg_l: Array[Node3D] = []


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
	_flinch_states = [&"aim", &"fanwind"]     # un golpe le corta la puntería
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
	var coat := Palette.LEATHER.darkened(0.45)
	var shirt := Palette.CLOTH_RED.darkened(0.35)
	_leg_l = _make_leg(Vector3(-0.15, 0.86, 0), root, 0.44, 0.42, 0.2, Palette.ASH, Palette.ASH.darkened(0.1), Palette.BLACK)
	_leg_r = _make_leg(Vector3(0.15, 0.86, 0), root, 0.44, 0.42, 0.2, Palette.ASH, Palette.ASH.darkened(0.1), Palette.BLACK)
	for l in [_leg_l, _leg_r]:
		MeshKit.cylinder(0.05, 0.05, 0.02, Palette.METAL, Vector3(0, -0.4, -0.16), Vector3(0, 0, 90), (l as Array)[1], 8)   # espuela
	_torso = MeshKit.joint("Torso", Vector3(0, 0.86, 0), root)
	MeshKit.box(Vector3(0.48, 0.7, 0.28), shirt, Vector3(0, 0.38, 0), Vector3.ZERO, _torso)
	# Camisa abierta: esternón y costillas de esqueleto
	_add_ribs(_torso, Vector3(0, 0.5, 0.14), 0.26, 4)
	# Gabardina: hombreras, solapas y faldones raídos detrás
	MeshKit.box(Vector3(0.58, 0.16, 0.34), coat, Vector3(0, 0.7, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.12, 0.66, 0.32), coat, Vector3(-0.25, 0.38, 0.0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.12, 0.66, 0.32), coat, Vector3(0.25, 0.38, 0.0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.5, 0.66, 0.05), coat, Vector3(0, 0.38, -0.15), Vector3.ZERO, _torso)
	_add_rags(_torso, Vector3(0, 0.06, -0.02), 0.6, 0.34, 7, coat, 0.72, true)
	# Cartucheras cruzadas y cinturón con funda
	MeshKit.box(Vector3(0.08, 0.8, 0.3), Palette.LEATHER, Vector3(0, 0.4, 0.02), Vector3(0, 0, 35), _torso)
	MeshKit.box(Vector3(0.56, 0.08, 0.32), Palette.LEATHER.darkened(0.2), Vector3(0, 0.04, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.1, 0.24, 0.12), Palette.LEATHER.darkened(0.3), Vector3(-0.3, -0.06, 0.02), Vector3.ZERO, _torso)
	var head := MeshKit.joint("Head", Vector3(0, 0.82, 0), _torso)
	MeshKit.box(Vector3(0.08, 0.14, 0.08), bone, Vector3(0, -0.03, 0), Vector3.ZERO, head)                 # vértebras del cuello
	MeshKit.sphere(0.19, bone, Vector3(0, 0.14, 0), head)
	MeshKit.box(Vector3(0.3, 0.1, 0.05), Palette.BLACK, Vector3(0, 0.16, 0.16), Vector3.ZERO, head)       # cuencas huecas
	MeshKit.prism(Vector3(0.06, 0.07, 0.04), Palette.BLACK, Vector3(0, 0.07, 0.18), Vector3(180, 0, 0), head)   # nariz de calavera
	var jaw := _add_jaw(head, Vector3(0, 0.02, 0.04), 0.2, bone.darkened(0.1))
	jaw.rotation.x = 0.15
	_add_eyes(head, Vector3(0, 0.16, 0.19), 0.14, 0.06)
	# Pañuelo raído al cuello
	MeshKit.prism(Vector3(0.3, 0.2, 0.05), Palette.CLOTH_RED.darkened(0.1), Vector3(0, -0.06, 0.12), Vector3(180, 0, 0), head)
	# Sombrero de ala ancha agujereado
	MeshKit.cylinder(0.5, 0.5, 0.03, Palette.BLACK, Vector3(0, 0.29, 0), Vector3(-6, 0, 0), head, 14)
	MeshKit.cylinder(0.18, 0.22, 0.24, Palette.BLACK, Vector3(0, 0.41, 0), Vector3.ZERO, head)
	MeshKit.box(Vector3(0.38, 0.04, 0.38), Palette.CLOTH_RED.darkened(0.5), Vector3(0, 0.33, 0), Vector3.ZERO, head)
	_look_head = head
	_look_limit = 1.1
	_limbs.append(head)
	_arm_l = _make_arm(Vector3(-0.33, 0.68, 0), _torso, 0.32, 0.32, 0.14, coat, coat.darkened(0.1))
	_arm_r = _make_arm(Vector3(0.33, 0.68, 0), _torso, 0.32, 0.32, 0.14, coat, coat.darkened(0.1))
	for a in [_arm_l, _arm_r]:
		MeshKit.box(Vector3(0.12, 0.12, 0.12), bone, Vector3(0, -0.37, 0), Vector3.ZERO, (a as Array)[1])          # mano huesuda
		_add_rags((a as Array)[1], Vector3(0, -0.22, 0), 0.16, 0.14, 2, coat.darkened(0.2), 0.14)
	# Revólver en la mano derecha (apunta hacia +Z cuando el brazo está levantado)
	MeshKit.box(Vector3(0.06, 0.07, 0.3), Palette.METAL, Vector3(0, -0.42, 0.0), Vector3(-90, 0, 0), _arm_r[1])
	MeshKit.box(Vector3(0.05, 0.12, 0.06), Palette.WOOD_DARK, Vector3(0, -0.36, -0.05), Vector3.ZERO, _arm_r[1])


func _muzzle() -> Vector3:
	return global_transform * Vector3(0.3, 1.3, 0.75)

func _aim_point() -> Vector3:
	return target.global_position + Vector3.UP * 1.1


func _warn_sound() -> StringName:
	return &"reload"     # giro del tambor a tu espalda: aviso de que va a disparar


func _ai(delta: float) -> void:
	_cooldown -= delta
	_recoil = maxf(0.0, _recoil - delta)
	if _run_hurt(delta):
		_laser.visible = false
		return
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
			_laser.visible = false
			if is_target_valid():
				face_direction(direction_to_target(), delta, 0.5)
				# Recarga retrocediendo despacio si lo tienes encima
				if distance_to_target() < 6.0:
					_move(-direction_to_target(), move_speed * 0.5, delta)
				else:
					_stop(delta)
			else:
				_stop(delta)
			if state_time >= 2.0:
				_ammo = 6
				_cooldown = 0.4
				set_state(&"idle")
			return
	_laser.visible = false
	if _idle_or_leash(delta):
		return
	if _ammo <= 0:
		Audio.play(&"reload", global_position)
		set_state(&"reload")
		return
	var dist := distance_to_target()
	var dir := direction_to_target()
	face_direction(dir, delta)
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = -_strafe
		_strafe_t = randf_range(1.5, 3.0)
	var tangent := dir.cross(Vector3.UP) * _strafe
	if dist < 5.0 and _cooldown <= 0.0 and _ammo >= 4 and _has_line_to_target(_muzzle()) and _can_start_attack():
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
	if _attackers_full() and dist < 16.0:
		# Esperando turno: se recoloca al lado visible manteniendo la distancia
		_circle_target(delta, clampf(dist, 8.0, 12.0), move_speed * 0.7)
		return
	_move(mv, move_speed, delta)
	if _cooldown <= 0.0 and dist <= 16.0 and _has_line_to_target(_muzzle()) and _can_start_attack():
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
		_laser.visible = false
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
		_laser.visible = false
		set_state(&"fan")


func _run_fan(delta: float) -> void:
	_stop(delta, 30.0)
	_laser.visible = false
	# 4 disparos separados 0.13 s, barriendo de izquierda a derecha en +-14 grados
	var due := int(state_time / 0.13) + 1
	while _fan_shots < mini(due, 4) and _ammo > 0:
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
	if _roll_dir == Vector3.ZERO:
		_roll_dir = -forward()
	_cancel_attack()
	Audio.play(&"dodge", global_position)
	Fx.spawn(&"step_dust", global_position, Vector3.UP, 1.0)
	set_state(&"roll")


func _run_roll(delta: float) -> void:
	velocity.x = _roll_dir.x * 8.5
	velocity.z = _roll_dir.z * 8.5
	face_direction(-_roll_dir, delta, 0.5)
	if state_time >= 0.4:
		_cooldown = randf_range(1.0, 1.8)
		if _ammo <= 0:
			Audio.play(&"reload", global_position)
			set_state(&"reload")
		else:
			set_state(&"idle")


func _fire() -> void:
	_laser.visible = false
	var from := _muzzle()
	var info := DamageInfo.make(damage, self, &"bullet")
	info.poise_damage = 15.0
	var res := Combat.hitscan(self, from, _aim_dir, 40.0, "enemy", info)
	Fx.bullet_trail(from, res["position"])
	Fx.spawn(&"muzzle", from, _aim_dir, 1.0)
	Audio.play(&"gunshot_enemy", global_position)
	_recoil = 0.2
	_ammo -= 1
	if _ammo <= 0:
		Audio.play(&"reload", global_position)
		set_state(&"reload")
	else:
		_cooldown = randf_range(1.2, 2.2)
		set_state(&"idle")


func _cancel_attack() -> void:
	if _laser != null:
		_laser.visible = false


func _on_death(info: DamageInfo) -> void:
	super(info)
	_cancel_attack()


func _animate(delta: float) -> void:
	_walk_t += _planar_speed() * delta * 2.4
	var amp := _swing_amount()
	var s := sin(_walk_t)
	_gait(_leg_l, _leg_r, amp, 0.55, delta)
	var arm_r_t := -s * 0.3 * amp
	var arm_l_t := s * 0.3 * amp
	var el_r_t := -0.25
	var el_l_t := -0.2
	var lean_t := 0.05 * amp
	match state:
		&"aim":
			arm_r_t = -1.57
			el_r_t = 0.0
			arm_l_t = -1.2
			el_l_t = -0.6
			lean_t = 0.08
		&"reload":
			arm_r_t = -0.7 + sin(state_time * 14.0) * 0.1
			el_r_t = -0.9
			arm_l_t = -0.9
			el_l_t = -1.0 + sin(state_time * 14.0) * 0.2
			lean_t = 0.2
		&"hurt":
			arm_r_t = 0.4
			arm_l_t = 0.5
			lean_t = -0.3
	if _recoil > 0.0:
		arm_r_t = -2.2
		lean_t = -0.12
	match state:
		&"fanwind":
			arm_r_t = -1.57
			el_r_t = 0.0
			arm_l_t = -0.6 + sin(state_time * 30.0) * 0.1      # mano izquierda lista sobre el martillo
			el_l_t = -1.0
		&"fan":
			arm_r_t = -1.57 - sin(state_time * 60.0) * 0.25
			el_r_t = 0.0
			arm_l_t = -1.0 + sin(state_time * 60.0) * 0.5      # abanica el martillo
			el_l_t = -1.0
	_arm_r[0].rotation.x = _ease(_arm_r[0].rotation.x, arm_r_t, 25.0, delta)
	_arm_l[0].rotation.x = _ease(_arm_l[0].rotation.x, arm_l_t, 25.0, delta)
	_arm_r[1].rotation.x = _ease(_arm_r[1].rotation.x, el_r_t, 25.0, delta)
	_arm_l[1].rotation.x = _ease(_arm_l[1].rotation.x, el_l_t, 25.0, delta)
	_torso.rotation.x = _ease(_torso.rotation.x, lean_t, 14.0, delta)
	_torso.rotation.z = _ease(_torso.rotation.z, s * 0.06 * amp, 10.0, delta)
	if state == &"roll":
		model.rotation.x = clampf(state_time / 0.4, 0.0, 1.0) * TAU
		model.position.y = 0.4
		return
	model.rotation.x = _hurt_lean()
	model.position.y = -absf(s) * 0.04 * amp
