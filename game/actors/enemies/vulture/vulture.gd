extends "res://actors/enemies/enemy_kit.gd"
## Buitre Carroñero: vuela en círculos (y ~ 4), se lanza en picado (a veces DOBLE: pica, remonta y repica
## con menos aviso) y queda vulnerable en el suelo tras el último picado.

@export var damage: float = 15.0
@export var fly_height: float = 4.0
@export var orbit_radius: float = 7.0

var _orbit_a: float = 0.0
var _dive_target: Vector3 = Vector3.ZERO
var _dive_dir: Vector3 = Vector3.ZERO
var _wing_l: Node3D
var _wing_r: Node3D
var _neck: Node3D
var _second: bool = false       # segundo picado de la pasada
var _tele: bool = false


func _init() -> void:
	display_name = "Buitre Carroñero"
	max_health = 40.0
	teeth_reward = 35
	max_poise = 25.0
	move_speed = 7.0
	turn_speed = 6.0
	aggro_range = 18.0
	hurtbox_radius = 0.5
	hurtbox_height = 1.0
	stagger_time = 1.8
	_orbit_a = randf() * TAU


func _ignores_gravity() -> bool:
	return state != &"stagger"     # al ser aturdido cae al suelo


func _build_model(root: Node3D) -> void:
	var feather := Palette.ASH.darkened(0.3)
	var flesh := Color("a5655a")
	var body := MeshKit.joint("Body", Vector3(0, 0.5, 0), root)
	MeshKit.capsule(0.25, 0.9, feather, Vector3.ZERO, Vector3(90, 0, 0), body)
	# Gorguera de plumas sucias y huesos del pecho asomando
	MeshKit.cylinder(0.2, 0.3, 0.2, Palette.BONE.darkened(0.35), Vector3(0, 0.08, 0.32), Vector3(70, 0, 0), body, 8)
	_add_ribs(body, Vector3(0, -0.1, 0.22), 0.22, 3)
	_neck = MeshKit.joint("Neck", Vector3(0, 0.08, 0.4), body)
	MeshKit.cylinder(0.06, 0.1, 0.38, flesh, Vector3(0, 0.12, 0.1), Vector3(35, 0, 0), _neck)
	for i in 3:
		MeshKit.box(Vector3(0.05, 0.04, 0.05), Palette.BONE.darkened(0.1), Vector3(0, 0.05 + i * 0.09, 0.02 + i * 0.07), Vector3(35, 0, 0), _neck)
	var head := MeshKit.joint("Head", Vector3(0, 0.3, 0.22), _neck)
	MeshKit.sphere(0.12, flesh, Vector3.ZERO, head)
	MeshKit.box(Vector3(0.16, 0.08, 0.1), Palette.BONE.darkened(0.05), Vector3(0, 0.05, 0.02), Vector3.ZERO, head)   # cráneo pelado
	MeshKit.prism(Vector3(0.1, 0.24, 0.1), Palette.BONE.darkened(0.2), Vector3(0, -0.04, 0.18), Vector3(90, 0, 0), head)   # pico
	MeshKit.prism(Vector3(0.05, 0.08, 0.05), Palette.BLACK, Vector3(0, -0.1, 0.27), Vector3(180, 0, 0), head)          # gancho
	_add_eyes(head, Vector3(0, 0.03, 0.1), 0.17, 0.05)
	_look_head = head
	_look_limit = 1.2
	MeshKit.box(Vector3(0.3, 0.06, 0.4), feather.darkened(0.2), Vector3(0, 0.0, -0.6), Vector3(10, 0, 0), body)   # cola
	for i in 4:
		MeshKit.prism(Vector3(0.1, 0.22, 0.03), feather.darkened(0.3), Vector3(-0.12 + i * 0.08, -0.02, -0.86), Vector3(-80, 0, 0), body)
	_wing_l = MeshKit.joint("WingL", Vector3(-0.2, 0.1, 0.05), body)
	_wing_r = MeshKit.joint("WingR", Vector3(0.2, 0.1, 0.05), body)
	for w in [[_wing_l, -1.0], [_wing_r, 1.0]]:
		var j: Node3D = w[0]
		var sx: float = w[1]
		MeshKit.box(Vector3(1.1, 0.05, 0.55), feather, Vector3(0.55 * sx, 0, 0), Vector3.ZERO, j)
		MeshKit.box(Vector3(0.5, 0.05, 0.4), feather.darkened(0.25), Vector3(1.25 * sx, 0, -0.05), Vector3.ZERO, j)
		MeshKit.box(Vector3(1.4, 0.04, 0.04), Palette.BONE.darkened(0.25), Vector3(0.75 * sx, 0.03, 0.27), Vector3.ZERO, j)   # hueso del ala
		# Plumas raídas (huecos y puntas sueltas)
		for k in 5:
			MeshKit.prism(Vector3(0.14, 0.32 + 0.08 * float(k % 2), 0.03), feather.darkened(0.15 + 0.05 * float(k % 3)), Vector3((0.35 + k * 0.28) * sx, 0, -0.4), Vector3(-90, 0, 0), j)
		_limbs.append(j)
	_limbs.append(_neck)
	# Garras colgando
	for sx in [-0.1, 0.1]:
		var claw := MeshKit.joint("Claw", Vector3(sx, -0.2, -0.05), body)
		MeshKit.box(Vector3(0.04, 0.22, 0.04), flesh.darkened(0.3), Vector3(0, -0.1, 0), Vector3.ZERO, claw)
		MeshKit.prism(Vector3(0.1, 0.08, 0.1), Palette.BLACK, Vector3(0, -0.24, 0.02), Vector3(180, 0, 0), claw)
		_limbs.append(claw)
	_melee = _make_melee(Vector3(0, 0.5, 0.5), 0.8, damage, 7.0, 30.0)


func _warn_sound() -> StringName:
	return &"vulture_screech"


func _fly_to(point: Vector3, speed: float, delta: float, accel: float = 8.0) -> void:
	var v := (point - global_position) * 3.0
	if v.length() > speed:
		v = v.normalized() * speed
	velocity = velocity.move_toward(v, accel * delta * 3.0)


func _ai(delta: float) -> void:
	_cooldown -= delta
	match state:
		&"windup":
			velocity = velocity.move_toward(Vector3(0, 1.2, 0), 20.0 * delta)
			if is_target_valid():
				face_direction(direction_to_target(), delta, 1.5)
			var wt := 0.5 if _second else 0.7
			if state_time >= wt - 0.2 and not _tele:
				_tele = true
				_telegraph(Vector3(0, 0.6, 0.7), &"vulture_screech", 0.9)
			if state_time >= wt:
				_start_dive()
			return
		&"rebound":
			var away := -direction_to_target() if is_target_valid() else Vector3.ZERO
			velocity = velocity.move_toward(Vector3(away.x * 3.0, 8.0, away.z * 3.0), 40.0 * delta)
			if is_target_valid():
				face_direction(direction_to_target(), delta, 2.0)
			if state_time >= 0.6 or global_position.y >= home_position.y + fly_height + 0.5:
				_tele = false
				_parry_opened = false
				Audio.play(&"vulture_screech", global_position)
				set_state(&"windup")
			return
		&"dive":
			_run_dive(delta)
			return
	var base_y := home_position.y + fly_height
	if _idle_or_leash_air(delta):
		return
	_orbit_a += delta * 0.9
	var center := target.global_position
	var desired := Vector3(center.x + cos(_orbit_a) * orbit_radius, base_y + sin(_orbit_a * 2.3) * 0.4, center.z + sin(_orbit_a) * orbit_radius)
	_fly_to(desired, move_speed, delta)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > 0.5:
		face_direction(flat.normalized(), delta)
	if _cooldown <= 0.0 and distance_to_target() < 12.0 and absf(global_position.y - base_y) < 1.0 and _can_start_attack():
		_parry_opened = false
		_second = false
		_tele = false
		Audio.play(&"vulture_screech", global_position)
		set_state(&"windup")


## Versión aérea de reposo/leash: sin objetivo flota en su sitio.
func _idle_or_leash_air(delta: float) -> bool:
	var base_y := home_position.y + fly_height
	if is_far_from_home():
		_leashing = true
	if _leashing:
		var home_air := Vector3(home_position.x, base_y, home_position.z)
		if global_position.distance_to(home_air) < 2.0:
			_leashing = false
			aggro = false
			health.heal(health.max_health)
			set_state(&"idle")
		else:
			_fly_to(home_air, move_speed, delta)
			var flat := Vector3(velocity.x, 0.0, velocity.z)
			if flat.length() > 0.5:
				face_direction(flat.normalized(), delta)
			return true
	if not aggro or not is_target_valid():
		var t := Time.get_ticks_msec() / 1000.0
		var hover := Vector3(home_position.x + cos(t * 0.8 + _orbit_a) * 1.2, base_y + sin(t * 1.7) * 0.25, home_position.z + sin(t * 0.8 + _orbit_a) * 1.2)
		_fly_to(hover, 3.0, delta)
		return true
	return false


func _start_dive() -> void:
	_parry_opened = false
	if not is_target_valid():
		_tele = false
		set_state(&"idle")
		return
	_dive_target = target.global_position + Vector3.UP * 0.6
	_dive_dir = ((_dive_target - (global_position + Vector3.UP * 0.5))).normalized()
	_melee.activate(1.0)
	set_state(&"dive")


func _run_dive(delta: float) -> void:
	velocity = _dive_dir * 17.0
	face_direction(Vector3(_dive_dir.x, 0.0, _dive_dir.z), delta, 3.0)
	var to_t := _dive_target - global_position
	if to_t.length() < 3.5 and not _parry_opened:
		_parry_opened = true
		open_parry_window(0.3)
	var passed := to_t.dot(_dive_dir) < -0.5
	if state_time >= 1.2 or is_on_floor() or passed:
		_melee.deactivate()
		if not _second and randf() < 0.55:
			_second = true      # doble picado: remonta y repica
			velocity = Vector3(0, 4.0, 0)
			set_state(&"rebound")
			return
		_second = false
		velocity = Vector3.ZERO
		_cooldown = randf_range(2.0, 3.5)
		_quiet_stagger = true
		Fx.spawn(&"dust", global_position, Vector3.UP, 1.0)
		_stagger(1.8)       # queda vulnerable (y cae al suelo) tras el picado


func _on_aggro() -> void:
	Audio.play(&"vulture_screech", global_position)


func _default_death_anim() -> void:
	_death_flop(true)      # cae del cielo y queda panza arriba de lado


func _animate(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var wing_t := 0.0
	var pitch_t := 0.0
	var neck_t := 0.0
	match state:
		&"windup":
			wing_t = 0.9 + sin(t * 30.0) * 0.1      # alas muy abiertas y temblando: aviso de picado
			pitch_t = -0.5
			neck_t = -0.4
			model.scale = model.scale.lerp(Vector3.ONE * 1.15, 1.0 - exp(-12.0 * delta))
		&"rebound":
			wing_t = sin(t * 28.0) * 0.8              # aleteo frenético al remontar
			pitch_t = -0.6
			neck_t = -0.2
		&"dive":
			wing_t = -1.2                            # alas plegadas hacia atrás
			pitch_t = 0.9
			neck_t = 0.4
		&"stagger":
			wing_t = -0.6 + sin(state_time * 20.0) * 0.1
			pitch_t = -0.1
		_:
			wing_t = sin(t * 9.0) * 0.6
			model.scale = model.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
	if state != &"windup":
		model.scale = model.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
	_wing_l.rotation.z = _ease(_wing_l.rotation.z, wing_t, 25.0, delta)
	_wing_r.rotation.z = _ease(_wing_r.rotation.z, -wing_t, 25.0, delta)
	_neck.rotation.x = _ease(_neck.rotation.x, neck_t, 15.0, delta)
	model.rotation.x = _ease(model.rotation.x, pitch_t + _hurt_lean() * 0.5, 12.0, delta)
	model.position.y = sin(t * 9.0) * 0.05 if state == &"idle" else 0.0
