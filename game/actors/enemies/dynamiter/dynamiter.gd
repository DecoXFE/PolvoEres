extends "res://actors/enemies/enemy_kit.gd"
## Minero Dinamitero: lanza dinamita con arco y se aleja si te acercas. Con poca vida (<40 %)
## lanza un FARDO de 3 cartuchos: uno al jugador y dos a los lados (hay que salir hacia delante/atrás).

@export var fuse_time: float = 1.6

var _strafe: float = 1.0
var _strafe_t: float = 2.0
var _torso: Node3D
var _arm_r: Array[Node3D] = []
var _arm_l: Array[Node3D] = []
var _leg_r: Array[Node3D] = []
var _leg_l: Array[Node3D] = []
var _stick: Node3D
var _spark: MeshInstance3D
var _thrown: bool = false
var _bundle: bool = false
var _tele: bool = false


func _ready() -> void:
	super()
	_flinch_states = [&"windup"]


func _init() -> void:
	display_name = "Minero Dinamitero"
	max_health = 50.0
	teeth_reward = 55
	max_poise = 30.0
	move_speed = 3.6
	aggro_range = 16.0
	hurtbox_radius = 0.45
	hurtbox_height = 1.7


func _build_model(root: Node3D) -> void:
	var skin := Color("7d8764")
	var rot := skin.darkened(0.35)
	var shirt := Palette.RUST.darkened(0.3)
	_leg_l = _make_leg(Vector3(-0.15, 0.8, 0), root, 0.41, 0.4, 0.22, Palette.WOOD, Palette.WOOD.darkened(0.15), Palette.BLACK)
	_leg_r = _make_leg(Vector3(0.15, 0.8, 0), root, 0.41, 0.4, 0.22, Palette.WOOD, Palette.WOOD.darkened(0.15), Palette.BLACK)
	_torso = MeshKit.joint("Torso", Vector3(0, 0.8, 0), root)
	MeshKit.box(Vector3(0.58, 0.7, 0.36), shirt, Vector3(0, 0.35, 0), Vector3.ZERO, _torso)
	_add_ribs(_torso, Vector3(-0.14, 0.42, 0.19), 0.2, 3)
	# Delantal de cuero chamuscado y harapos
	MeshKit.box(Vector3(0.46, 0.5, 0.04), Palette.LEATHER.darkened(0.35), Vector3(0, 0.12, 0.2), Vector3.ZERO, _torso)
	_add_rags(_torso, Vector3(0, 0.02, 0), 0.56, 0.38, 5, shirt.darkened(0.2), 0.28)
	# Bandolera de dinamita
	MeshKit.box(Vector3(0.12, 0.8, 0.4), Palette.LEATHER, Vector3(0, 0.38, 0), Vector3(0, 0, 40), _torso)
	for i in 4:
		MeshKit.cylinder(0.04, 0.04, 0.2, Palette.CLOTH_RED, Vector3(-0.18 + i * 0.12, 0.5 - i * 0.1, 0.22), Vector3.ZERO, _torso, 6)
	# Mochila con cartuchos a la espalda
	MeshKit.box(Vector3(0.4, 0.42, 0.2), Palette.LEATHER.darkened(0.2), Vector3(0, 0.45, -0.27), Vector3.ZERO, _torso)
	for i in 3:
		MeshKit.cylinder(0.045, 0.045, 0.28, Palette.CLOTH_RED, Vector3(-0.1 + i * 0.1, 0.72, -0.27), Vector3.ZERO, _torso, 6)
	var head := MeshKit.joint("Head", Vector3(0, 0.8, 0.02), _torso)
	MeshKit.sphere(0.2, skin, Vector3(0, 0.12, 0), head)
	MeshKit.box(Vector3(0.1, 0.12, 0.06), Palette.BONE.darkened(0.1), Vector3(-0.08, 0.08, 0.16), Vector3.ZERO, head)
	var jaw := _add_jaw(head, Vector3(0, -0.02, 0.05), 0.18, rot)
	jaw.rotation.x = 0.3
	MeshKit.cylinder(0.22, 0.26, 0.12, Palette.METAL.darkened(0.2), Vector3(0, 0.3, 0), Vector3.ZERO, head)   # casco
	var lamp := MeshKit.sphere(0.06, Palette.FIRE, Vector3(0, 0.38, 0.2), head, 6)                             # linterna
	lamp.material_override = MeshKit.material(Palette.FIRE, 0.5, Palette.FIRE, 3.0)
	# Gafas de minero sobre la frente
	MeshKit.box(Vector3(0.3, 0.07, 0.05), Palette.BLACK, Vector3(0, 0.25, 0.17), Vector3.ZERO, head)
	_add_eyes(head, Vector3(0, 0.14, 0.18), 0.16)
	_look_head = head
	_look_limit = 1.0
	_limbs.append(head)
	_arm_l = _make_arm(Vector3(-0.36, 0.64, 0), _torso, 0.32, 0.32, 0.15, shirt, rot)
	_arm_r = _make_arm(Vector3(0.36, 0.64, 0), _torso, 0.32, 0.32, 0.15, shirt, skin)
	_add_rags(_arm_l[0], Vector3(0, -0.28, 0), 0.16, 0.16, 2, shirt.darkened(0.1), 0.16)
	# Cartucho en la mano derecha (visible solo al preparar el lanzamiento)
	_stick = MeshKit.joint("Stick", Vector3(0, -0.34, 0), _arm_r[1])
	MeshKit.cylinder(0.05, 0.05, 0.3, Palette.CLOTH_RED, Vector3(0, -0.12, 0), Vector3.ZERO, _stick, 6)
	_spark = MeshKit.sphere(0.07, Palette.FIRE, Vector3(0, 0.07, 0), _stick, 6)
	_spark.material_override = MeshKit.material(Palette.FIRE, 0.5, Palette.FIRE, 4.0)
	_stick.visible = false


func _warn_sound() -> StringName:
	return &"fuse"


## Si le interrumpen con la mecha encendida, se le cae el cartucho a los pies.
func _on_hurt(info: DamageInfo) -> void:
	var lit := state == &"windup" and _tele and not _thrown
	super(info)
	if lit and state != &"windup":
		_drop_lit_stick()


func _on_staggered() -> void:
	var lit := _tele and not _thrown
	super()
	if lit:
		_drop_lit_stick()


func _on_death(info: DamageInfo) -> void:
	var lit := state == &"dead" and _tele and not _thrown
	super(info)
	if lit:
		_drop_lit_stick()


func _drop_lit_stick() -> void:
	_thrown = true
	_tele = false
	if not ResourceLoader.exists(Registry.SCENE_DYNAMITE) or get_parent() == null:
		return
	var scn := load(Registry.SCENE_DYNAMITE) as PackedScene
	if scn == null:
		return
	var d := scn.instantiate()
	get_parent().add_child(d)
	var from := global_transform * Vector3(0.35, 1.4, 0.3)
	if d.has_method("throw"):
		d.call("throw", from, global_position + forward() * 0.4, self, 1.1)
	Audio.play(&"fuse", global_position)


func _ai(delta: float) -> void:
	_cooldown -= delta
	if _run_hurt(delta):
		return
	match state:
		&"windup":
			_stop(delta, 25.0)
			face_direction(direction_to_target(), delta, 1.2)
			var tt := 1.1 if _bundle else 0.8
			if state_time >= tt - 0.25 and not _tele:
				_tele = true
				_telegraph(Vector3(0.35, 1.9, 0.3), &"fuse", 1.2)     # chispa de la mecha sobre la cabeza
			if state_time >= tt and not _thrown:
				_thrown = true
				_throw()
			if state_time >= tt + 0.4:
				_cooldown = randf_range(2.6, 3.8)
				set_state(&"idle")
			return
	if _idle_or_leash(delta):
		return
	var dist := distance_to_target()
	var dir := direction_to_target()
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = -_strafe
		_strafe_t = randf_range(1.5, 3.0)
	var tangent := dir.cross(Vector3.UP) * _strafe
	if dist < 4.5:
		face_direction(-dir, delta)
		_move((-dir + tangent * 0.3).normalized(), move_speed * 1.3, delta, 20.0)
	elif dist > 12.0:
		face_direction(dir, delta)
		_move(dir, move_speed, delta)
	else:
		face_direction(dir, delta)
		_move(tangent * 0.4, move_speed, delta)
	if _cooldown <= 0.0 and dist > 3.0 and dist < 16.0 and _can_start_attack():
		_thrown = false
		_tele = false
		_bundle = health.current < health.max_health * 0.4
		Audio.play(&"fuse", global_position)
		set_state(&"windup")


func _throw() -> void:
	Audio.play(&"dynamite_throw", global_position)
	if not ResourceLoader.exists(Registry.SCENE_DYNAMITE) or not is_target_valid():
		return
	var scn := load(Registry.SCENE_DYNAMITE) as PackedScene
	if scn == null:
		return
	var lead := Vector3.ZERO
	var tv: Variant = target.get("velocity")
	if tv is Vector3:
		lead = (tv as Vector3) * 0.8
		lead.y = 0.0
	var aim := target.global_position + lead
	_throw_one(scn, aim, fuse_time)
	if _bundle:
		# Fardo: dos cartuchos más, a los lados, fuera del radio de la explosión central (4 m)
		var side := direction_to_target().cross(Vector3.UP) * 4.8
		_throw_one(scn, aim + side, fuse_time + 0.25)
		_throw_one(scn, aim - side, fuse_time + 0.5)


func _throw_one(scn: PackedScene, point: Vector3, fuse: float) -> void:
	var d := scn.instantiate()
	get_parent().add_child(d)
	var from := global_transform * Vector3(0.35, 1.6, 0.5)
	if d.has_method("throw"):
		d.call("throw", from, point, self, fuse)


func _animate(delta: float) -> void:
	_walk_t += _planar_speed() * delta * 2.6
	var amp := clampf(_planar_speed() / 3.6, 0.0, 1.0)
	var s := sin(_walk_t)
	_gait(_leg_l, _leg_r, amp, 0.6, delta)
	var arm_r_t := -s * 0.4 * amp
	var arm_l_t := s * 0.4 * amp
	var lean_t := 0.0
	_stick.visible = false
	_stick.scale = _stick.scale.lerp(Vector3.ONE * (1.7 if _bundle else 1.0), 1.0 - exp(-12.0 * delta))
	if state == &"windup":
		var p := clampf(state_time / (1.1 if _bundle else 0.8), 0.0, 1.0)
		_stick.visible = not _thrown
		_spark.scale = Vector3.ONE * (1.0 + 0.5 * sin(state_time * 40.0))
		if _thrown:
			arm_r_t = -0.5
			lean_t = 0.35
		else:
			arm_r_t = lerpf(0.0, -3.2, p)      # brazo atrás y arriba: aviso del lanzamiento
			arm_l_t = lerpf(0.0, -1.2, p)
			lean_t = lerpf(0.0, -0.25, p)
	if state == &"hurt":
		arm_r_t = 0.4
		arm_l_t = 0.5
		lean_t = -0.3
	var el_r_t := -0.9 if state == &"windup" and not _thrown else -0.3
	_arm_r[0].rotation.x = _ease(_arm_r[0].rotation.x, arm_r_t, 24.0, delta)
	_arm_l[0].rotation.x = _ease(_arm_l[0].rotation.x, arm_l_t, 24.0, delta)
	_arm_r[1].rotation.x = _ease(_arm_r[1].rotation.x, el_r_t, 20.0, delta)
	_arm_l[1].rotation.x = _ease(_arm_l[1].rotation.x, -0.35, 20.0, delta)
	_torso.rotation.x = _ease(_torso.rotation.x, lean_t + 0.08 * amp, 14.0, delta)
	_torso.rotation.z = _ease(_torso.rotation.z, s * 0.08 * amp, 10.0, delta)
	model.rotation.x = _hurt_lean()
	model.position.y = -absf(s) * 0.05 * amp
