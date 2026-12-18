extends "res://actors/enemies/enemy_kit.gd"
## Peón Necrófago: minero zombi con pico. Golpe cenital desviable (0.6 s), a veces encadena un barrido
## lateral (desviable) y, a corta distancia, un agarrón NO desviable (hay que rodar). A veces carga.
## Pesado: los golpes no le interrumpen (solo romper su postura). Si ya atacan dos, ronda gruñendo.

@export var damage: float = 18.0

const ATTACK_STATES: Array[StringName] = [&"windup", &"strike", &"recover", &"cwindup", &"charge", &"crecover", &"swwind", &"sweep", &"swrecover", &"gwind", &"grab", &"grecover"]

var _torso: Node3D
var _head: Node3D
var _jaw: Node3D
var _arm_r: Array[Node3D] = []
var _arm_l: Array[Node3D] = []
var _leg_r: Array[Node3D] = []
var _leg_l: Array[Node3D] = []
var _charge_dir: Vector3 = Vector3.ZERO
var _sweep: Hitbox = null
var _grab: Hitbox = null
var _grab_dir: Vector3 = Vector3.ZERO
var _telegraphed: bool = false
var _growl_t: float = 0.0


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
	var rot := skin.darkened(0.35)
	var shirt := Palette.CLOTH_BLUE.darkened(0.25)
	_leg_l = _make_leg(Vector3(-0.17, 0.86, 0), root, 0.44, 0.42, 0.22, Palette.DIRT, Palette.DIRT.darkened(0.15), Palette.WOOD_DARK)
	_leg_r = _make_leg(Vector3(0.17, 0.86, 0), root, 0.44, 0.42, 0.22, Palette.DIRT, Palette.DIRT.darkened(0.15), Palette.WOOD_DARK)
	# Rodilla rota: el pantalón deja ver hueso
	MeshKit.box(Vector3(0.12, 0.14, 0.05), Palette.BONE.darkened(0.1), Vector3(0, 0.0, 0.12), Vector3.ZERO, _leg_l[1])
	_torso = MeshKit.joint("Torso", Vector3(0, 0.86, 0), root)
	MeshKit.box(Vector3(0.62, 0.75, 0.36), shirt, Vector3(0, 0.38, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.66, 0.1, 0.4), Palette.LEATHER, Vector3(0, 0.1, 0), Vector3.ZERO, _torso)
	MeshKit.box(Vector3(0.08, 0.04, 0.06), Palette.METAL, Vector3(0, 0.1, 0.2), Vector3.ZERO, _torso)       # hebilla
	# Camisa desgarrada: costillas a la vista en el costado derecho
	_add_ribs(_torso, Vector3(0.14, 0.48, 0.19), 0.24, 4)
	# Tirantes
	for sx in [-0.17, 0.17]:
		MeshKit.box(Vector3(0.06, 0.66, 0.02), Palette.LEATHER.darkened(0.3), Vector3(sx, 0.45, 0.185), Vector3.ZERO, _torso)
	# Joroba y columna asomando por la espalda
	MeshKit.sphere(0.24, shirt.darkened(0.1), Vector3(0.05, 0.66, -0.12), _torso, 8)
	for i in 4:
		MeshKit.box(Vector3(0.06, 0.05, 0.06), Palette.BONE.darkened(0.2), Vector3(0, 0.3 + i * 0.13, -0.2), Vector3.ZERO, _torso)
	# Harapos del faldón
	_add_rags(_torso, Vector3(0, 0.06, 0), 0.6, 0.38, 6, shirt.darkened(0.15), 0.32)
	# Cabeza: cráneo medio descarnado, mandíbula colgando y casco con lámpara maldita
	_head = MeshKit.joint("Head", Vector3(0, 0.84, 0.07), _torso)
	MeshKit.sphere(0.22, skin, Vector3(0, 0.12, 0), _head)
	MeshKit.box(Vector3(0.14, 0.14, 0.08), Palette.BONE.darkened(0.05), Vector3(0.08, 0.1, 0.16), Vector3.ZERO, _head)   # mejilla sin carne
	MeshKit.box(Vector3(0.24, 0.05, 0.06), Palette.BLACK, Vector3(0, 0.2, 0.17), Vector3.ZERO, _head)                    # ceño hundido
	_jaw = _add_jaw(_head, Vector3(0, -0.02, 0.06), 0.2, rot)
	MeshKit.cylinder(0.2, 0.26, 0.1, Palette.METAL.darkened(0.3), Vector3(0, 0.3, 0), Vector3(0, 0, 8), _head)       # casco abollado
	MeshKit.cylinder(0.3, 0.3, 0.02, Palette.METAL.darkened(0.4), Vector3(0, 0.26, 0), Vector3(0, 0, 8), _head, 12)
	var lamp := MeshKit.cylinder(0.06, 0.07, 0.06, Palette.CURSE, Vector3(0, 0.32, 0.22), Vector3(80, 0, 0), _head, 8)
	lamp.material_override = MeshKit.material(Palette.CURSE, 0.4, Palette.CURSE, 4.0)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_eyes(_head, Vector3(0, 0.14, 0.19), 0.17)
	_look_head = _head
	_look_limit = 0.9
	_limbs.append(_head)
	# Brazos: el izquierdo con el antebrazo en hueso
	_arm_l = _make_arm(Vector3(-0.38, 0.68, 0), _torso, 0.36, 0.36, 0.16, shirt, rot)
	_arm_r = _make_arm(Vector3(0.38, 0.68, 0), _torso, 0.36, 0.36, 0.16, shirt, skin)
	MeshKit.box(Vector3(0.05, 0.3, 0.05), Palette.BONE, Vector3(0.03, -0.16, 0.02), Vector3.ZERO, _arm_l[1])
	MeshKit.box(Vector3(0.05, 0.3, 0.05), Palette.BONE, Vector3(-0.03, -0.16, -0.02), Vector3.ZERO, _arm_l[1])
	for el in [_arm_l[1], _arm_r[1]]:
		for f in 3:
			MeshKit.box(Vector3(0.03, 0.12, 0.03), Palette.BONE.darkened(0.2), Vector3(-0.05 + f * 0.05, -0.42, 0.03), Vector3(15, 0, 0), el)
	_add_rags(_arm_r[0], Vector3(0, -0.3, 0), 0.18, 0.16, 2, shirt.darkened(0.1), 0.18)
	# Pico en la mano derecha (cuelga del antebrazo)
	MeshKit.box(Vector3(0.07, 0.95, 0.07), Palette.WOOD, Vector3(0, -0.72, 0.05), Vector3.ZERO, _arm_r[1])
	MeshKit.box(Vector3(0.07, 0.1, 0.8), Palette.METAL, Vector3(0, -1.16, 0.05), Vector3.ZERO, _arm_r[1])
	MeshKit.prism(Vector3(0.07, 0.18, 0.07), Palette.METAL.lightened(0.2), Vector3(0, -1.16, 0.5), Vector3(90, 0, 0), _arm_r[1])
	MeshKit.box(Vector3(0.14, 0.2, 0.2), rot, Vector3(0.34, 0.74, 0), Vector3.ZERO, _torso)   # hombro hinchado
	_melee = _make_melee(Vector3(0, 1.0, 1.4), 1.0, damage, 6.0, 30.0)
	_sweep = _make_melee(Vector3(0, 0.9, 1.1), 1.25, damage * 0.8, 7.0, 25.0)
	_grab = _make_melee(Vector3(0, 1.0, 1.0), 0.85, damage * 1.3, 8.0, 40.0)
	_grab.parryable = false


func _warn_sound() -> StringName:
	return &"ghoul_growl"


func _ai(delta: float) -> void:
	_cooldown -= delta
	_growl_t -= delta
	if ATTACK_STATES.has(state):
		_run_attack(delta)
		return
	if _idle_or_leash(delta):
		return
	var dist := distance_to_target()
	var dir := direction_to_target()
	face_direction(dir, delta)
	# Ataques (cada uno necesita ficha libre y, fuera de cámara, aviso previo)
	if _cooldown <= 0.0:
		if dist <= 2.1:
			if _can_start_attack():
				_start(&"gwind" if dist <= 1.7 and randf() < 0.3 else &"windup")
				return
		elif dist > 5.0 and dist < 9.0 and randf() < 0.02 and _can_start_attack():
			_start(&"cwindup")
			return
	if _attackers_full() and dist < 7.0:
		# Ya hay dos atacando: ronda a distancia, gruñendo de vez en cuando
		_circle_target(delta, 3.6, move_speed * 0.8)
		if _growl_t <= 0.0:
			_growl_t = randf_range(2.5, 5.0)
			Audio.play(&"ghoul_growl", global_position)
		return
	if dist > 1.8:
		_move(dir, move_speed, delta)
	else:
		_stop(delta)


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
				if distance_to_target() < 4.0:
					Game.shake(0.15, 0.12)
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
			# Si choca contra una pared, se aturde un instante (y no se queda empujando)
			if state_time > 0.1 and is_on_wall():
				_melee.deactivate()
				Game.shake(0.2, 0.15)
				set_state(&"crecover")
			elif state_time >= 0.5:
				set_state(&"crecover")
		&"crecover":
			if state_time >= 1.0:
				_cooldown = randf_range(1.5, 2.5)
				set_state(&"idle")


func _on_aggro() -> void:
	Audio.play(&"ghoul_growl", global_position)


func _animate(delta: float) -> void:
	_walk_t += _planar_speed() * delta * 2.4
	var amp := _swing_amount()
	var s := sin(_walk_t)
	var t := _now()
	_gait(_leg_l, _leg_r, amp, 0.55, delta, 0.35)    # cojea de la pierna izquierda
	var arm_r_t := -1.3 + s * 0.15 * amp   # brazos adelantados, estilo zombi
	var arm_l_t := -1.25 - s * 0.15 * amp
	var el_r_t := -0.35
	var el_l_t := -0.5 + sin(t * 2.0) * 0.1
	var lean_t := 0.22 + amp * 0.08
	var scale_t := 1.0
	var yaw_t := 0.0
	var jaw_t := 0.25 + sin(t * 1.7) * 0.1
	match state:
		&"swwind":
			var p := clampf(state_time / 0.45, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, -1.5, p)
			arm_l_t = -1.3
			el_r_t = -0.1
			yaw_t = lerpf(0.0, 1.0, p)        # se enrosca hacia atrás
			lean_t = 0.15
			scale_t = 1.0 + 0.05 * p
		&"sweep":
			arm_r_t = -1.5
			arm_l_t = -1.3
			el_r_t = 0.0
			yaw_t = -1.1
			lean_t = 0.3
		&"swrecover":
			arm_r_t = -1.0
			yaw_t = -0.6
			lean_t = 0.35
		&"gwind":
			var p := clampf(state_time / 0.75, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, -2.6, p)    # brazos abiertos de par en par
			arm_l_t = lerpf(-1.4, -2.6, p)
			el_r_t = -0.8 * p
			el_l_t = -0.8 * p
			lean_t = lerpf(0.12, -0.25, p)
			scale_t = 1.0 + 0.12 * p
			jaw_t = 0.6 * p                   # abre la boca: aviso visual del agarrón
		&"grab":
			arm_r_t = -1.6
			arm_l_t = -1.6
			el_r_t = 0.0
			el_l_t = 0.0
			lean_t = 0.65
			jaw_t = 0.7
		&"grecover":
			arm_r_t = -1.2
			arm_l_t = -1.2
			lean_t = 0.5
		&"windup":
			var p := clampf(state_time / 0.6, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, -3.4, p)
			arm_l_t = lerpf(-1.4, -2.4, p)
			el_r_t = lerpf(-0.35, -0.9, p)
			lean_t = lerpf(0.12, -0.35, p)
			scale_t = 1.0 + 0.08 * p
			jaw_t = 0.45 * p
		&"strike":
			arm_r_t = -0.6
			arm_l_t = -0.9
			el_r_t = 0.0
			lean_t = 0.55
		&"recover":
			arm_r_t = -0.6
			lean_t = 0.35
		&"cwindup":
			var p := clampf(state_time / 0.55, 0.0, 1.0)
			arm_r_t = lerpf(-1.4, 0.6, p)
			arm_l_t = lerpf(-1.4, 0.6, p)
			lean_t = lerpf(0.12, 0.6, p)
			scale_t = 1.0 - 0.1 * p
			jaw_t = 0.6
		&"charge":
			arm_r_t = -2.2
			arm_l_t = -2.2
			lean_t = 0.6
			jaw_t = 0.7
		&"crecover":
			lean_t = 0.25
		&"stagger":
			arm_r_t = -0.3
			arm_l_t = 0.2
			el_r_t = -0.2
			jaw_t = 0.55
	_arm_r[0].rotation.x = _ease(_arm_r[0].rotation.x, arm_r_t, 18.0, delta)
	_arm_l[0].rotation.x = _ease(_arm_l[0].rotation.x, arm_l_t, 18.0, delta)
	_arm_r[1].rotation.x = _ease(_arm_r[1].rotation.x, el_r_t, 16.0, delta)
	_arm_l[1].rotation.x = _ease(_arm_l[1].rotation.x, el_l_t, 16.0, delta)
	_torso.rotation.x = _ease(_torso.rotation.x, lean_t, 12.0, delta)
	# Bamboleo lateral pesado al andar (carga el peso en cada pierna)
	_torso.rotation.z = _ease(_torso.rotation.z, s * 0.12 * amp, 10.0, delta)
	_jaw.rotation.x = _ease(_jaw.rotation.x, jaw_t, 12.0, delta)
	model.scale = model.scale.lerp(Vector3.ONE * scale_t, 1.0 - exp(-14.0 * delta))
	model.rotation.x = _hurt_lean()
	_torso.rotation.y = _ease(_torso.rotation.y, yaw_t, 20.0, delta)
	_head.rotation.z = sin(t * 2.5) * 0.12 + 0.1
	model.position.y = -absf(s) * 0.06 * amp
