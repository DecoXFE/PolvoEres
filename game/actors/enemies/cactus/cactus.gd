extends "res://actors/enemies/enemy_kit.gd"
## Cactus Maldito: parece un saguaro normal. Si te acercas (< 5 m) o le disparan, se despereza con un
## desplegado de brazos escalofriante y los ojos verdes se encienden. Inmóvil. Ataques:
## - Latigazo de brazos (cuerpo a cuerpo, desviable, avisado por destello en la punta del brazo).
## - Ráfaga de espinas (abanico hitscan, no desviable, se esquiva rodando; el cactus se hincha antes).

@export var whip_damage: float = 16.0
@export var spine_damage: float = 8.0
@export var spine_count: int = 7
@export var spine_range: float = 14.0

var _awake: bool = false
var _arm_j: Array[Node3D] = []     # [derecho, izquierdo]
var _arm_e: Array[Node3D] = []     # codos
var _eye_root: Node3D
var _mouth: Node3D
var _light: OmniLight3D
var _whip_i: int = 0
var _aim_dir: Vector3 = Vector3.FORWARD
var _tele: bool = false
var _fired: bool = false


func _init() -> void:
	display_name = "Cactus Maldito"
	max_health = 90.0
	teeth_reward = 70
	max_poise = 60.0
	stagger_time = 1.0
	move_speed = 0.0
	turn_speed = 4.0
	aggro_range = 5.0                  # distancia de despertar
	hurtbox_radius = 0.6
	hurtbox_height = 2.6
	knockback_resistance = 1.0


func _ready() -> void:
	super()
	_light = OmniLight3D.new()
	_light.light_color = Palette.CURSE
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.0, 0.6)
	add_child(_light)


func _build_model(root: Node3D) -> void:
	var green := Palette.CACTUS
	var dark := green.darkened(0.25)
	MeshKit.cylinder(0.26, 0.33, 2.6, green, Vector3(0, 1.3, 0), Vector3.ZERO, root, 8)
	MeshKit.sphere(0.26, green, Vector3(0, 2.6, 0), root, 8)
	MeshKit.sphere(0.09, Palette.CLOTH_RED.lightened(0.45), Vector3(0.08, 2.9, 0.0), root, 6)   # flor: parece inocente
	for k in 8:
		var a := k * PI / 4.0
		MeshKit.box(Vector3(0.07, 2.4, 0.07), dark, Vector3(sin(a) * 0.3, 1.3, cos(a) * 0.3), Vector3(0, rad_to_deg(a), 0), root)
	for i in 18:
		var a2 := i * 2.4
		var y := 0.35 + fmod(i * 0.37, 2.1)
		MeshKit.box(Vector3(0.02, 0.02, 0.14), Palette.BONE, Vector3(sin(a2) * 0.31, y, cos(a2) * 0.31), Vector3(0, rad_to_deg(a2), 0), root)
	# Brazos de saguaro: tramo horizontal + antebrazo hacia arriba
	for sgn in [1.0, -1.0]:
		var j := MeshKit.joint("Arm", Vector3(0.26 * sgn, 1.2, 0.0), root)
		MeshKit.box(Vector3(0.55, 0.28, 0.28), green, Vector3(0.27 * sgn, 0, 0), Vector3.ZERO, j)
		var e := MeshKit.joint("Elbow", Vector3(0.55 * sgn, 0, 0), j)
		MeshKit.box(Vector3(0.28, 0.95, 0.28), green, Vector3(0, 0.45, 0), Vector3.ZERO, e)
		MeshKit.sphere(0.16, green, Vector3(0, 0.95, 0), e, 8)
		for s in 3:
			MeshKit.box(Vector3(0.03, 0.03, 0.2), Palette.BONE, Vector3(0, 0.3 + s * 0.25, 0.15), Vector3.ZERO, e)
		_arm_j.append(j)
		_arm_e.append(e)
	# Ojos: ocultos hasta despertar
	_eye_root = MeshKit.joint("Eyes", Vector3(0, 2.0, 0.28), root)
	_add_eyes(_eye_root, Vector3.ZERO, 0.22, 0.1)
	_eye_root.visible = false
	# Boca: una grieta que se abre al despertar, con espinas como dientes
	_mouth = MeshKit.joint("Mouth", Vector3(0, 1.72, 0.29), root)
	MeshKit.box(Vector3(0.3, 0.2, 0.05), Palette.BLACK, Vector3.ZERO, Vector3.ZERO, _mouth)
	for k in 5:
		MeshKit.prism(Vector3(0.035, 0.07, 0.03), Palette.BONE, Vector3(-0.12 + k * 0.06, 0.07, 0.02), Vector3(180, 0, 0), _mouth)
		MeshKit.prism(Vector3(0.035, 0.07, 0.03), Palette.BONE, Vector3(-0.09 + k * 0.05, -0.07, 0.02), Vector3.ZERO, _mouth)
	_mouth.scale = Vector3(1, 0.05, 1)
	_mouth.visible = false
	_limbs.append_array(_arm_j)
	_melee = _make_melee(Vector3(0, 1.3, 1.5), 1.25, whip_damage, 7.0, 30.0)


func _aim_point() -> Vector3:
	return target.global_position + Vector3.UP * 1.1


func _chest() -> Vector3:
	return global_transform * Vector3(0, 1.5, 0.45)


func _tip_local(i: int) -> Vector3:
	return to_local(_arm_e[i].global_transform * Vector3(0, 0.95, 0))


# ---------------------------------------------------------------- IA
func _ai(delta: float) -> void:
	_cooldown -= delta
	velocity.x = 0.0
	velocity.z = 0.0
	if not aggro or not is_target_valid():
		return
	if not _awake and state != &"waking":
		_tele = false
		set_state(&"waking")
		Audio.play(&"cactus_rustle", global_position)
	match state:
		&"waking":
			if state_time >= 1.1:
				_awake = true
				_cooldown = 0.5
				set_state(&"idle")
		&"whipwind":
			if state_time < 0.4:
				face_direction(direction_to_target(), delta, 1.2)
			if state_time >= 0.35 and not _tele:
				_tele = true
				_telegraph(_tip_local(_whip_i), &"cactus_rustle", 0.9)
			if state_time >= 0.4 and not _parry_opened:
				_parry_opened = true
				open_parry_window(0.28)
			if state_time >= 0.6:
				Audio.play(&"slash_heavy", global_position)
				_melee.activate(0.22)
				set_state(&"whip")
		&"whip":
			if state_time >= 0.25:
				set_state(&"recover")
		&"recover":
			if state_time >= 0.7:
				_cooldown = randf_range(0.9, 1.5)
				set_state(&"idle")
		&"spinewind":
			if state_time < 0.55:
				face_direction(direction_to_target(), delta, 1.5)
				_aim_dir = (_aim_point() - _chest()).normalized()
			if state_time >= 0.55 and not _tele:
				_tele = true
				_telegraph(Vector3(0, 1.6, 0.5), &"cactus_rustle", 1.4)   # destello: dirección ya fijada
			if state_time >= 0.9:
				_fire_spines()
				set_state(&"spinefire")
		&"spinefire":
			if state_time >= 0.5:
				_cooldown = randf_range(1.8, 2.8)
				set_state(&"idle")
		_:
			face_direction(direction_to_target(), delta, 0.5)
			if _cooldown > 0.0 or not _awake:
				return
			var dist := distance_to_target()
			_parry_opened = false
			_tele = false
			var want := &""
			if dist <= 3.0 and randf() < 0.75:
				want = &"whipwind"
			elif dist <= spine_range and _has_line_to_target(_chest()):
				want = &"spinewind"
			elif dist <= 3.0:
				want = &"whipwind"
			if want == &"" or not _can_start_attack():
				return
			if want == &"whipwind":
				_whip_i = 1 - _whip_i
			else:
				_aim_dir = (_aim_point() - _chest()).normalized()
			set_state(want)


func _fire_spines() -> void:
	var from := _chest()
	Audio.play(&"ricochet", global_position)
	Audio.play(&"cactus_rustle", global_position)
	Fx.spawn(&"dust", from, Vector3.UP, 0.5)
	var half := (spine_count - 1) * 0.5
	for i in spine_count:
		var a := deg_to_rad((float(i) - half) * 7.5)
		var d := _aim_dir.rotated(Vector3.UP, a)
		var info := DamageInfo.make(spine_damage, self, &"bullet")
		info.poise_damage = 8.0
		var res := Combat.hitscan(self, from, d, spine_range + 2.0, "enemy", info)
		Fx.bullet_trail(from, res["position"], Color(0.72, 1.0, 0.35))


func _cancel_attack() -> void:
	super()
	_tele = false


func _on_aggro() -> void:
	Audio.play(&"cactus_rustle", global_position)


func _warn_sound() -> StringName:
	return &"cactus_rustle"


func _on_death(info: DamageInfo) -> void:
	super(info)
	_light.light_energy = 0.0
	Fx.spawn(&"curse", global_position + Vector3.UP * 1.8, Vector3.UP, 1.0)


func _default_death_anim() -> void:
	_mouth.scale = Vector3(1, 1.2, 1)
	_death_flop(false)     # se tala como un árbol


# ---------------------------------------------------------------- animación
func _animate(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var elbow := [0.0, 0.0]        # 0 = antebrazo arriba, 1.57 = horizontal hacia fuera
	var sw := [0.0, 0.0]           # barrido de cada brazo (positivo = hacia delante)
	var swell := 1.0
	var shake := 0.0
	var eyes := _awake
	if state == &"waking":
		var p := clampf(state_time / 1.1, 0.0, 1.0)
		var pp := clampf(p + sin(p * 34.0) * 0.04, 0.0, 1.0)     # desplegado a tirones
		pp = pp * pp * (3.0 - 2.0 * pp)
		elbow = [pp * 0.9, pp * 0.9]
		sw = [pp * 0.3, pp * 0.3]
		shake = (1.0 - p) * 0.05
		swell = 1.0 + 0.06 * sin(p * PI)
		eyes = p > 0.45
		_light.light_energy = lerpf(0.0, 1.4, clampf((p - 0.4) * 2.0, 0.0, 1.0))
	elif _awake:
		var sway := sin(t * 1.4) * 0.08
		elbow = [0.9 + sway, 0.9 - sway]
		sw = [0.3, 0.3]
		_light.light_energy = _ease(_light.light_energy, 1.4 + sin(t * 3.0) * 0.2, 8.0, delta)
		match state:
			&"whipwind":
				var p2 := clampf(state_time / 0.6, 0.0, 1.0)
				elbow[_whip_i] = lerpf(0.9, 1.55, p2)
				sw[_whip_i] = lerpf(0.3, -1.3, p2)
				swell = 1.0 + 0.05 * p2
			&"whip":
				elbow[_whip_i] = 1.55
				sw[_whip_i] = 2.0
			&"recover":
				elbow[_whip_i] = 1.4
				sw[_whip_i] = 1.2
			&"spinewind":
				var p3 := clampf(state_time / 0.9, 0.0, 1.0)
				elbow = [lerpf(0.9, 0.1, p3), lerpf(0.9, 0.1, p3)]   # brazos en alto, el cuerpo se hincha
				swell = 1.0 + 0.22 * p3
				shake = 0.03 * p3
				_light.light_energy = 1.4 + 3.0 * p3
			&"spinefire":
				elbow = [0.5, 0.5]
				swell = 0.9
			&"stagger":
				elbow = [0.2, 0.2]
				shake = 0.05
	_eye_root.visible = eyes
	var mouth_t := 0.05
	if _awake or state == &"waking":
		mouth_t = 0.35 + sin(t * 2.0) * 0.08
		match state:
			&"waking":
				mouth_t = clampf(state_time / 1.1, 0.0, 1.0) * 0.9
			&"whipwind", &"whip":
				mouth_t = 0.8
			&"spinewind":
				mouth_t = 1.0
			&"spinefire":
				mouth_t = 1.2
	_mouth.visible = mouth_t > 0.08
	_mouth.scale.y = _ease(_mouth.scale.y, mouth_t, 12.0, delta)
	for i in 2:
		var sgn := 1.0 if i == 0 else -1.0
		_arm_e[i].rotation.z = _ease(_arm_e[i].rotation.z, -sgn * float(elbow[i]), 18.0, delta)
		_arm_j[i].rotation.y = _ease(_arm_j[i].rotation.y, -sgn * float(sw[i]), 22.0, delta)
	model.scale = model.scale.lerp(Vector3(swell, 1.0 + (swell - 1.0) * 0.3, swell), 1.0 - exp(-14.0 * delta))
	model.rotation.z = sin(t * 55.0) * shake
	model.rotation.x = _hurt_lean() * 0.3
