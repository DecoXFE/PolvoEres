extends "res://actors/enemies/enemy_kit.gd"
## Coyote Espectral: rápido, rodea y muerde (salto), poca vida y huye al recibir golpes.
## En manada se reparten alrededor del jugador (flanqueo por ambos lados) y se turnan los saltos con
## un pequeño desfase para que cada mordisco se pueda desviar o esquivar por separado.

@export var damage: float = 12.0

var _orbit_sign: float = 1.0
var _lunge_dir: Vector3 = Vector3.ZERO
var _legs: Array[Node3D] = []
var _lows: Array[Node3D] = []
var _head: Node3D
var _tail: Node3D
var _body: Node3D
static var _next_lunge: float = 0.0     # reloj compartido de la manada (segundos)


func _init() -> void:
	display_name = "Coyote Espectral"
	max_health = 35.0
	teeth_reward = 25
	max_poise = 20.0
	move_speed = 7.0
	turn_speed = 12.0
	aggro_range = 16.0
	hurtbox_radius = 0.4
	hurtbox_height = 0.9
	stagger_time = 0.7
	_orbit_sign = 1.0 if randf() < 0.5 else -1.0


func _ready() -> void:
	super()
	add_to_group(&"coyote_pack")


## Posición asignada en el círculo alrededor del objetivo (los compañeros activos se reparten el círculo).
func _flank_point() -> Vector3:
	var mates: Array[int] = []
	for n in get_tree().get_nodes_in_group(&"coyote_pack"):
		var c := n as EnemyBase
		if c != null and not c.dead and c.aggro:
			mates.append(c.get_instance_id())
	mates.sort()
	var idx := maxi(mates.find(get_instance_id()), 0)
	var count := maxi(mates.size(), 1)
	var ang := TAU * float(idx) / float(count) + Time.get_ticks_msec() / 1000.0 * 0.5 * _orbit_sign
	var radius := 4.2 if count > 1 else 4.0
	return target.global_position + Vector3(cos(ang), 0.0, sin(ang)) * radius


func _build_model(root: Node3D) -> void:
	var fur := Color("8c8f94").darkened(0.25)
	var dark := fur.darkened(0.35)
	var bone := Palette.BONE.darkened(0.15)
	_body = MeshKit.joint("Body", Vector3(0, 0.58, 0), root)
	# Cuerpo famélico: pecho ancho, cintura hundida y costillas a la vista
	MeshKit.capsule(0.21, 0.55, fur, Vector3(0, 0.02, 0.2), Vector3(90, 0, 0), _body)
	MeshKit.capsule(0.15, 0.5, dark, Vector3(0, 0.03, -0.25), Vector3(90, 0, 0), _body)
	MeshKit.capsule(0.17, 0.3, fur, Vector3(0, 0.05, -0.45), Vector3(90, 0, 0), _body)    # ancas
	for sx in [-1.0, 1.0]:
		for i in 4:
			MeshKit.box(Vector3(0.03, 0.2, 0.035), bone, Vector3(0.16 * sx, -0.02, 0.05 - i * 0.09), Vector3(0, 0, -12.0 * sx), _body)
	# Espinazo saliente y pelo erizado
	for i in 7:
		MeshKit.box(Vector3(0.05, 0.06, 0.06), bone, Vector3(0, 0.2, 0.35 - i * 0.13), Vector3.ZERO, _body)
		MeshKit.prism(Vector3(0.12, 0.14 + 0.05 * float(i % 2), 0.05), dark, Vector3(0, 0.25, 0.3 - i * 0.13), Vector3(-25, 0, 0), _body)
	_head = MeshKit.joint("Head", Vector3(0, 0.14, 0.52), _body)
	MeshKit.box(Vector3(0.26, 0.22, 0.24), fur, Vector3(0, 0.05, 0.05), Vector3.ZERO, _head)
	# Hocico descarnado: hueso con colmillos
	MeshKit.box(Vector3(0.13, 0.09, 0.28), bone, Vector3(0, 0.0, 0.28), Vector3.ZERO, _head)
	var jaw := _add_jaw(_head, Vector3(0, -0.06, 0.16), 0.12, bone.darkened(0.15))
	jaw.rotation.x = 0.35
	for sx in [-0.04, 0.04]:
		MeshKit.prism(Vector3(0.025, 0.07, 0.025), Palette.BONE, Vector3(sx, -0.07, 0.38), Vector3(180, 0, 0), _head)
	MeshKit.prism(Vector3(0.1, 0.18, 0.06), dark, Vector3(-0.09, 0.24, 0.0), Vector3(0, 0, 12), _head)
	MeshKit.prism(Vector3(0.1, 0.18, 0.06), dark, Vector3(0.09, 0.24, 0.0), Vector3(0, 0, -12), _head)
	_add_eyes(_head, Vector3(0, 0.1, 0.18), 0.15, 0.06)
	_look_head = _head
	_look_limit = 0.7
	_tail = MeshKit.joint("Tail", Vector3(0, 0.1, -0.6), _body)
	MeshKit.box(Vector3(0.08, 0.08, 0.4), dark, Vector3(0, -0.05, -0.18), Vector3(-25, 0, 0), _tail)
	MeshKit.prism(Vector3(0.12, 0.2, 0.06), dark, Vector3(0, -0.12, -0.38), Vector3(-115, 0, 0), _tail)
	# Patas con codo/corvejón (dos tramos)
	for p in [Vector3(-0.14, 0.45, 0.33), Vector3(0.14, 0.45, 0.33), Vector3(-0.14, 0.45, -0.38), Vector3(0.14, 0.45, -0.38)]:
		var leg := MeshKit.joint("Leg", p, root)
		MeshKit.box(Vector3(0.1, 0.24, 0.11), fur.darkened(0.1), Vector3(0, -0.11, 0), Vector3.ZERO, leg)
		var low := MeshKit.joint("Low", Vector3(0, -0.22, 0), leg)
		MeshKit.box(Vector3(0.06, 0.24, 0.06), bone.darkened(0.25), Vector3(0, -0.11, 0), Vector3.ZERO, low)
		MeshKit.box(Vector3(0.08, 0.04, 0.12), dark, Vector3(0, -0.23, 0.03), Vector3.ZERO, low)
		_legs.append(leg)
		_lows.append(low)
		_limbs.append(leg)
	_limbs.append(_head)
	_limbs.append(_tail)
	_melee = _make_melee(Vector3(0, 0.6, 0.7), 0.6, damage, 5.0, 18.0)


func _warn_sound() -> StringName:
	return &"coyote_howl"


func _ai(delta: float) -> void:
	_cooldown -= delta
	match state:
		&"windup":
			_stop(delta, 30.0)
			if state_time < 0.25:
				face_direction(direction_to_target(), delta, 1.5)
			if state_time >= 0.2 and not _parry_opened:
				_parry_opened = true
				_lunge_dir = forward()
				_telegraph(Vector3(0, 0.7, 0.8), &"ghoul_growl", 0.7)
				open_parry_window(0.25)
			if state_time >= 0.4:
				_melee.activate(0.35)
				velocity.y = 3.5
				Audio.play(&"coyote_howl", global_position)
				set_state(&"lunge")
			return
		&"lunge":
			velocity.x = _lunge_dir.x * 11.0
			velocity.z = _lunge_dir.z * 11.0
			if state_time >= 0.35:
				set_state(&"recover")
			return
		&"recover":
			_stop(delta, 25.0)
			if state_time >= 0.5:
				_cooldown = randf_range(0.9, 1.9)
				if randf() < 0.5:
					_orbit_sign = -_orbit_sign
				set_state(&"idle")
			return
		&"flee":
			if is_target_valid():
				var away := -direction_to_target()
				face_direction(away, delta)
				_move(away, move_speed * 1.2, delta, 30.0)
			if state_time >= 1.5:
				_cooldown = 1.0
				set_state(&"idle")
			return
	if _idle_or_leash(delta):
		return
	var dist := distance_to_target()
	var dir := direction_to_target()
	face_direction(dir, delta)
	var to_slot := _flank_point() - global_position
	to_slot.y = 0.0
	if to_slot.length() > 0.6:
		_move(to_slot.normalized(), move_speed, delta, 20.0)
	else:
		_stop(delta, 20.0)
	var now := Time.get_ticks_msec() / 1000.0
	if _cooldown <= 0.0 and dist < 7.0 and now >= _next_lunge and _can_start_attack():
		_next_lunge = now + randf_range(0.6, 1.0)      # el siguiente de la manada salta algo después
		_parry_opened = false
		set_state(&"windup")


func _on_hurt(info: DamageInfo) -> void:
	super(info)
	if is_staggered() or dead:
		return
	_cancel_attack()
	set_state(&"flee")


func _on_aggro() -> void:
	Audio.play(&"coyote_howl", global_position)


func _default_death_anim() -> void:
	_death_flop(true)      # cae de costado


func _animate(delta: float) -> void:
	_walk_t += _planar_speed() * delta * 1.6
	var amp := clampf(_planar_speed() / 5.0, 0.0, 1.0)
	var s := sin(_walk_t)
	var c := cos(_walk_t)
	var sg: Array[float] = [1.0, -1.0, -1.0, 1.0]
	for i in 4:
		_legs[i].rotation.x = s * 0.8 * amp * sg[i]
		# Tramo bajo: se dobla al recoger la pata (delanteras hacia atrás, traseras al revés)
		var fold := maxf(0.0, -c * sg[i]) * 0.9 * amp
		_lows[i].rotation.x = fold if i < 2 else -fold * 0.8
	var pitch_t := 0.0
	var crouch_t := 0.0
	var head_t := 0.0
	match state:
		&"windup":
			var p := clampf(state_time / 0.4, 0.0, 1.0)
			pitch_t = -0.3 * p        # se agacha con el morro bajo
			crouch_t = -0.18 * p
			head_t = 0.4 * p
		&"lunge":
			pitch_t = 0.35
			head_t = -0.3
		&"recover":
			pitch_t = 0.1
	_body.rotation.x = _ease(_body.rotation.x, -pitch_t, 20.0, delta)
	_body.position.y = _ease(_body.position.y, 0.55 + crouch_t + absf(s) * 0.05 * amp, 20.0, delta)
	_head.rotation.x = _ease(_head.rotation.x, head_t, 20.0, delta)
	_tail.rotation.y = sin(Time.get_ticks_msec() / 150.0) * 0.4
	model.rotation.x = _hurt_lean() * 0.5
