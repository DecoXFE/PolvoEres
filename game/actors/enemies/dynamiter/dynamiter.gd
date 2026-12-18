extends "res://actors/enemies/enemy_kit.gd"
## Minero Dinamitero: lanza dinamita con arco y se aleja si te acercas. Con poca vida (<40 %)
## lanza un FARDO de 3 cartuchos: uno al jugador y dos a los lados (hay que salir hacia delante/atrás).

@export var fuse_time: float = 1.6

var _strafe: float = 1.0
var _strafe_t: float = 2.0
var _torso: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _leg_r: Node3D
var _leg_l: Node3D
var _stick: Node3D
var _spark: MeshInstance3D
var _thrown: bool = false
var _bundle: bool = false
var _tele: bool = false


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
	_leg_l = MeshKit.joint("LegL", Vector3(-0.15, 0.8, 0), root)
	_leg_r = MeshKit.joint("LegR", Vector3(0.15, 0.8, 0), root)
	for l in [_leg_l, _leg_r]:
		MeshKit.box(Vector3(0.22, 0.8, 0.24), Palette.WOOD, Vector3(0, -0.4, 0), Vector3.ZERO, l)
		MeshKit.box(Vector3(0.26, 0.12, 0.34), Palette.BLACK, Vector3(0, -0.82, 0.04), Vector3.ZERO, l)
	_torso = MeshKit.joint("Torso", Vector3(0, 0.8, 0), root)
	MeshKit.box(Vector3(0.58, 0.7, 0.36), Palette.RUST.darkened(0.2), Vector3(0, 0.35, 0), Vector3.ZERO, _torso)
	# Bandolera de dinamita
	MeshKit.box(Vector3(0.12, 0.8, 0.4), Palette.LEATHER, Vector3(0, 0.38, 0), Vector3(0, 0, 40), _torso)
	for i in 3:
		MeshKit.cylinder(0.04, 0.04, 0.2, Palette.CLOTH_RED, Vector3(-0.12 + i * 0.12, 0.42 - i * 0.1, 0.22), Vector3.ZERO, _torso, 6)
	var head := MeshKit.joint("Head", Vector3(0, 0.8, 0.02), _torso)
	MeshKit.sphere(0.2, skin, Vector3(0, 0.12, 0), head)
	MeshKit.cylinder(0.22, 0.26, 0.12, Palette.METAL, Vector3(0, 0.3, 0), Vector3.ZERO, head)   # casco
	MeshKit.sphere(0.06, Palette.FIRE, Vector3(0, 0.38, 0.2), head, 6)                           # linterna
	_add_eyes(head, Vector3(0, 0.14, 0.18), 0.16)
	_arm_l = MeshKit.joint("ArmL", Vector3(-0.36, 0.64, 0), _torso)
	_arm_r = MeshKit.joint("ArmR", Vector3(0.36, 0.64, 0), _torso)
	for a in [_arm_l, _arm_r]:
		MeshKit.box(Vector3(0.15, 0.62, 0.15), skin, Vector3(0, -0.28, 0), Vector3.ZERO, a)
	# Cartucho en la mano derecha (visible solo al preparar el lanzamiento)
	_stick = MeshKit.joint("Stick", Vector3(0, -0.62, 0), _arm_r)
	MeshKit.cylinder(0.05, 0.05, 0.3, Palette.CLOTH_RED, Vector3(0, -0.12, 0), Vector3.ZERO, _stick, 6)
	_spark = MeshKit.sphere(0.07, Palette.FIRE, Vector3(0, 0.07, 0), _stick, 6)
	_spark.material_override = MeshKit.material(Palette.FIRE, 0.5, Palette.FIRE, 4.0)
	_stick.visible = false


func _ai(delta: float) -> void:
	_cooldown -= delta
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
	if _cooldown <= 0.0 and dist > 3.0 and dist < 16.0:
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
	_leg_r.rotation.x = s * 0.6 * amp
	_leg_l.rotation.x = -s * 0.6 * amp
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
	_arm_r.rotation.x = _ease(_arm_r.rotation.x, arm_r_t, 24.0, delta)
	_arm_l.rotation.x = _ease(_arm_l.rotation.x, arm_l_t, 24.0, delta)
	_torso.rotation.x = _ease(_torso.rotation.x, lean_t, 14.0, delta)
	model.rotation.x = _hurt_lean()
	model.position.y = absf(s) * 0.05 * amp
