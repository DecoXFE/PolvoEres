extends "res://actors/enemies/enemy_kit.gd"
## Peón Necrófago: minero zombi con pico. Golpe cenital desviable (0.6 s), a veces encadena un barrido
## lateral (desviable) y, a corta distancia, un agarrón NO desviable (hay que rodar). A veces carga.

@export var damage: float = 18.0

var _torso: Node3D
var _head: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _leg_r: Node3D
var _leg_l: Node3D
var _charge_dir: Vector3 = Vector3.ZERO
var _sweep: Hitbox = null
var _grab: Hitbox = null
var _grab_dir: Vector3 = Vector3.ZERO
var _telegraphed: bool = false


func _init() -> void:
	display_name = "Peón Necrófago"
	max_health = 70.0
	teeth_reward = 40
	max_poise = 45.0
	move_speed = 2.6
	aggro_range = 13.0
	hurtbox_radius = 0.5
	hurtbox_height = 1.8


func _build_model(root: Node3D) -> void:
	var skin := Color("6f7a5a")
	_leg_l = MeshKit.joint("LegL", Vector3(-0.17, 0.85, 0), root)
	_leg_r = MeshKit.joint("LegR", Vector3(0.17, 0.85, 0), root)
	for l in [_leg_l, _leg_r]:
		MeshKit.box(Vector3(0.22, 0.85, 0.24), Palette.DIRT, Vector3(0, -0.42, 0), Vector3.ZERO, l)
		MeshKit.box(Vector3(0.26, 0.12, 0.34), Palette.WOOD_DARK, Vector3(0, -0.86, 0.04), Vector3.ZERO, l)
	_torso = MeshKit.joint("Torso", Vector3(0, 0.85, 0), root)
	MeshKit.box(Vector3(0.62, 0.75, 0.36), Palette.CLOTH_BLUE.darkened(0.2), Vector3(0, 0.38, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.66, 0.1, 0.4), Palette.LEATHER, Vector3(0, 0.1, 0), Vector3.ZERO, _torso)
	_head = MeshKit.joint("Head", Vector3(0, 0.85, 0.05), _torso)
	MeshKit.sphere(0.22, skin, Vector3(0, 0.12, 0), _head)
	MeshKit.cylinder(0.2, 0.26, 0.1, Palette.METAL, Vector3(0, 0.3, 0), Vector3.ZERO, _head)   # casco de minero
	_add_eyes(_head, Vector3(0, 0.14, 0.19), 0.17)
	_arm_l = MeshKit.joint("ArmL", Vector3(-0.38, 0.68, 0), _torso)
	_arm_r = MeshKit.joint("ArmR", Vector3(0.38, 0.68, 0), _torso)
	for a in [_arm_l, _arm_r]:
		MeshKit.box(Vector3(0.16, 0.7, 0.16), skin, Vector3(0, -0.32, 0), Vector3.ZERO, a)
	# Pico en la mano derecha
	MeshKit.box(Vector3(0.07, 0.9, 0.07), Palette.WOOD, Vector3(0, -0.7, 0), Vector3.ZERO, _arm_r)
	MeshKit.box(Vector3(0.07, 0.1, 0.75), Palette.METAL, Vector3(0, -1.12, 0), Vector3.ZERO, _arm_r)
	# Cinturón y mugre para mejor silueta + cuerda al hombro
	MeshKit.box(Vector3(0.1, 0.5, 0.42), Palette.LEATHER, Vector3(-0.1, 0.42, 0), Vector3(0, 0, -25), _torso)
	MeshKit.box(Vector3(0.14, 0.2, 0.2), skin.darkened(0.25), Vector3(0.34, 0.74, 0), Vector3.ZERO, _torso)   # hombro hinchado
	_melee = _make_melee(Vector3(0, 1.0, 1.4), 1.0, damage, 6.0, 30.0)
	_sweep = _make_melee(Vector3(0, 0.9, 1.1), 1.25, damage * 0.8, 7.0, 25.0)
	_grab = _make_melee(Vector3(0, 1.0, 1.0), 0.85, damage * 1.3, 8.0, 40.0)
	_grab.parryable = false


func _ai(delta: float) -> void:
	_cooldown -= delta
	match state:
		&"windup", &"strike", &"recover", &"cwindup", &"charge", &"crecover", &"swwind", &"sweep", &"swrecover", &"gwind", &"grab", &"grecover":
			_run_attack(delta)
			return
	if _idle_or_leash(delta):
		return
	var dist := distance_to_target()
	var dir := direction_to_target()
	face_direction(dir, delta)
	if dist > 1.8:
		_move(dir, move_speed, delta)
	else:
		_stop(delta)
	if _cooldown <= 0.0:
		if dist <= 1.7 and randf() < 0.3:
			_start(&"gwind")
		elif dist <= 2.1:
			_start(&"windup")
		elif dist > 5.0 and dist < 9.0 and randf() < 0.02:
			_parry_opened = false
			set_state(&"cwindup")


func _start(s: StringName) -> void:
	_parry_opened = false
	_telegraphed = false
	set_state(s)


func _cancel_attack() -> void:
	for h in [_melee, _sweep, _grab]:
		if h != null:
			(h as Hitbox).deactivate()


func _run_attack(delta: float) -> void:
	_stop(delta, 30.0)
	match state:
		&"windup":
			if state_time < 0.4:
				face_direction(direction_to_target(), delta, 0.6)
			if state_time >= 0.4 and not _parry_opened:
				_parry_opened = true
				_telegraph(Vector3(0.4, 2.3, 0.3), &"empty_click", 0.8)
				open_parry_window(0.3)
			if state_time >= 0.6:
				Audio.play(&"slash_heavy", global_position)
				_melee.activate(0.2)
				set_state(&"strike")
		&"strike":
			if state_time >= 0.2:
				if randf() < 0.45 and distance_to_target() <= 2.6:
					_start(&"swwind")
				else:
					set_state(&"recover")
		&"swwind":
			if state_time < 0.3:
				face_direction(direction_to_target(), delta, 1.0)
			if state_time >= 0.25 and not _parry_opened:
				_parry_opened = true
				_telegraph(Vector3(-0.6, 1.1, 0.4), &"empty_click", 0.8)
				open_parry_window(0.25)
			if state_time >= 0.45:
				Audio.play(&"slash_heavy", global_position)
				_sweep.activate(0.2)
				set_state(&"sweep")
		&"sweep":
			if state_time >= 0.2:
				set_state(&"swrecover")
		&"swrecover":
			if state_time >= 0.9:
				_cooldown = randf_range(1.0, 1.7)
				set_state(&"idle")
		&"gwind":
			if state_time < 0.5:
				face_direction(direction_to_target(), delta, 1.2)
			if state_time >= 0.45 and not _telegraphed:
				_telegraphed = true
				_grab_dir = forward()
				_telegraph(Vector3(0, 1.6, 0.6), &"ghoul_growl", 1.3)   # no desviable: hay que rodar
			if state_time >= 0.75:
				_grab.activate(0.3)
				set_state(&"grab")
		&"grab":
			velocity.x = _grab_dir.x * 6.0
			velocity.z = _grab_dir.z * 6.0
			if state_time >= 0.3:
				set_state(&"grecover")
		&"grecover":
			if state_time >= 1.1:
				_cooldown = randf_range(1.2, 2.0)
				set_state(&"idle")
		&"recover":
			if state_time >= 0.7:
				_cooldown = randf_range(0.9, 1.6)
				set_state(&"idle")
		&"cwindup":
			if state_time < 0.4:
				face_direction(direction_to_target(), delta, 1.2)
			if state_time >= 0.4 and not _parry_opened:
				_parry_opened = true
				_charge_dir = forward()
				_telegraph(Vector3(0, 1.2, 0.5), &"ghoul_growl", 1.0)
				open_parry_window(0.25)
			if state_time >= 0.55:
				Audio.play(&"ghoul_growl", global_position)
				_melee.activate(0.5)
				set_state(&"charge")
		&"charge":
			velocity.x = _charge_dir.x * 9.0
			velocity.z = _charge_dir.z * 9.0
			if state_time >= 0.5:
				set_state(&"crecover")
		&"crecover":
			if state_time >= 1.0:
				_cooldown = randf_range(1.5, 2.5)
				set_state(&"idle")


func _on_aggro() -> void:
	Audio.play(&"ghoul_growl", global_position)


func _animate(delta: float) -> void:
	_walk_t += _planar_speed() * delta * 2.6
	var amp := _swing_amount()
	var s := sin(_walk_t)
	_leg_r.rotation.x = s * 0.6 * amp
	_leg_l.rotation.x = -s * 0.6 * amp
	var arm_r_t := -1.4 + s * 0.15 * amp   # brazos adelantados, estilo zombi
	var arm_l_t := -1.4 - s * 0.15 * amp
	var lean_t := 0.12
	var scale_t := 1.0
	var yaw_t := 0.0
	match state:
		&"swwind":
			var p := clampf(state_time / 0.45, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, -1.5, p)
			arm_l_t = -1.3
			yaw_t = lerpf(0.0, 1.0, p)        # se enrosca hacia atrás
			lean_t = 0.15
			scale_t = 1.0 + 0.05 * p
		&"sweep":
			arm_r_t = -1.5
			arm_l_t = -1.3
			yaw_t = -1.1
			lean_t = 0.25
		&"swrecover":
			arm_r_t = -1.0
			yaw_t = -0.6
			lean_t = 0.3
		&"gwind":
			var p := clampf(state_time / 0.75, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, -2.6, p)    # brazos abiertos de par en par
			arm_l_t = lerpf(-1.4, -2.6, p)
			lean_t = lerpf(0.12, -0.2, p)
			scale_t = 1.0 + 0.12 * p
		&"grab":
			arm_r_t = -1.6
			arm_l_t = -1.6
			lean_t = 0.6
		&"grecover":
			arm_r_t = -1.2
			arm_l_t = -1.2
			lean_t = 0.45
		&"windup":
			var p := clampf(state_time / 0.6, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, -3.4, p)
			arm_l_t = lerpf(-1.4, -2.4, p)
			lean_t = lerpf(0.12, -0.3, p)
			scale_t = 1.0 + 0.08 * p
		&"strike":
			arm_r_t = -0.7
			arm_l_t = -1.0
			lean_t = 0.45
		&"recover":
			arm_r_t = -0.7
			lean_t = 0.3
		&"cwindup":
			var p := clampf(state_time / 0.55, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, 0.6, p)
			arm_l_t = lerpf(-1.4, 0.6, p)
			lean_t = lerpf(0.12, 0.6, p)
			scale_t = 1.0 - 0.1 * p
		&"charge":
			arm_r_t = -2.2
			arm_l_t = -2.2
			lean_t = 0.55
		&"crecover":
			lean_t = 0.2
	_arm_r.rotation.x = _ease(_arm_r.rotation.x, arm_r_t, 22.0, delta)
	_arm_l.rotation.x = _ease(_arm_l.rotation.x, arm_l_t, 22.0, delta)
	_torso.rotation.x = _ease(_torso.rotation.x, lean_t, 14.0, delta)
	model.scale = model.scale.lerp(Vector3.ONE * scale_t, 1.0 - exp(-14.0 * delta))
	model.rotation.x = _hurt_lean()
	_torso.rotation.y = _ease(_torso.rotation.y, yaw_t, 22.0, delta)
	_head.rotation.z = sin(Time.get_ticks_msec() / 400.0) * 0.08
	model.position.y = absf(s) * 0.05 * amp
