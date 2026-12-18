class_name Horse
extends CharacterBody3D
## Ceniza: caballo espectral negro con crin de llamas verdes. Galope procedural.
## El jugador lo conduce con drive(dir, max_speed) cada tick físico mientras va montado.

enum H { IDLE, ARRIVE, RIDDEN }

const ARRIVE_SPEED := 17.0
const GRAVITY := 24.0
const SUMMON_DIST := 30.0
const BODY_COL := Color("17191b")

var state: H = H.IDLE
var rider: Node3D = null
var heading: float = 0.0
var speed: float = 0.0

var _wish_dir: Vector3 = Vector3.ZERO
var _wish_speed: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _arrive_t: float = 0.0
var _phase: float = 0.0
var _t: float = 0.0
var _last_beat: int = 0
var _beat_cd: float = 0.0
var _rig: Node3D
var _saddle: Node3D
var _head: Node3D
var _tail: Node3D
var _uppers: Array[Node3D] = []
var _lowers: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _flame_mat: StandardMaterial3D
var _fresh: bool = true


## Velocidad con aceleración y frenada distintas (pura, testeable).
static func next_speed(current: float, target: float, accel: float, brake: float, delta: float) -> float:
	return move_toward(current, target, (accel if target > current else brake) * delta)


func _ready() -> void:
	add_to_group(&"horse")
	collision_layer = 0
	collision_mask = Registry.MASK_WORLD | Registry.MASK_BARRIER
	floor_snap_length = 0.6
	process_physics_priority = -5
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.7, 1.6)
	cs.shape = box
	cs.position = Vector3(0.0, 0.95, 0.0)
	add_child(cs)
	_build_model()
	heading = rotation.y


# ================================================================ API
func is_ridden() -> bool:
	return state == H.RIDDEN and rider != null and is_instance_valid(rider)


func get_saddle_position() -> Vector3:
	return _saddle.global_position if _saddle != null else global_position + Vector3.UP * 1.5


## Aparece galopando desde fuera de pantalla y se detiene junto a "near".
func summon(near: Vector3) -> void:
	if state == H.RIDDEN:
		return
	if _fresh or global_position.distance_to(near) > 45.0:
		_fresh = false
		global_position = _find_start(near)
	visible = true
	var away := global_position - near
	away.y = 0.0
	away = away.normalized() if away.length() > 0.5 else Vector3.BACK
	_target = near + away * 2.4
	var to := _target - global_position
	heading = atan2(to.x, to.z)
	rotation.y = heading
	speed = ARRIVE_SPEED * 0.6
	_arrive_t = 0.0
	state = H.ARRIVE
	Audio.play(&"horse_whistle", near)


func mount(p: Node3D) -> void:
	rider = p
	state = H.RIDDEN
	_wish_dir = Vector3.ZERO
	Audio.play(&"horse_neigh", global_position, -4.0)
	if p.has_method("set_mounted"):
		p.call("set_mounted", self)


## Devuelve el punto de suelo junto al caballo donde el jinete aterriza.
func dismount() -> Vector3:
	var p := rider
	rider = null
	state = H.IDLE
	var side := Vector3(cos(heading), 0.0, -sin(heading)) * -1.5
	var spot := global_position + side
	if p != null and is_instance_valid(p) and p.has_method("set_mounted"):
		p.call("set_mounted", null)
	return spot


func drive(dir: Vector3, max_speed: float) -> void:
	_wish_dir = dir
	_wish_speed = max_speed


func _find_start(near: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var a0 := randf() * TAU
	for dist in [SUMMON_DIST, 22.0, 14.0]:
		for i in 8:
			var ang := a0 + float(i) * TAU / 8.0
			var p := near + Vector3(sin(ang), 0.0, cos(ang)) * float(dist)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 40.0, p + Vector3.DOWN * 40.0, Registry.MASK_WORLD)
			var r := space.intersect_ray(q)
			if r.is_empty():
				continue
			var gp: Vector3 = r["position"]
			if absf(gp.y - near.y) > 5.0:
				continue
			var q2 := PhysicsRayQueryParameters3D.create(near + Vector3.UP * 1.2, gp + Vector3.UP * 1.2, Registry.MASK_WORLD | Registry.MASK_BARRIER)
			if space.intersect_ray(q2).is_empty():
				return gp + Vector3.UP * 0.2
	return near + Vector3(sin(a0), 0.0, cos(a0)) * 5.0 + Vector3.UP * 0.5


# ================================================================ física
func _physics_process(delta: float) -> void:
	_t += delta
	_beat_cd -= delta
	var forward := Vector3(sin(heading), 0.0, cos(heading))
	match state:
		H.ARRIVE:
			_arrive_t += delta
			var to := _target - global_position
			to.y = 0.0
			var dist := to.length()
			if dist > 0.3:
				heading = lerp_angle(heading, atan2(to.x, to.z), 1.0 - exp(-9.0 * delta))
			speed = next_speed(speed, clampf(dist * 2.6, 0.0, ARRIVE_SPEED), 30.0, 30.0, delta)
			if (dist < 1.0 and speed < 1.5) or _arrive_t > 5.0:
				if dist > 4.0:
					global_position = _target
				state = H.IDLE
				speed = 0.0
		H.RIDDEN:
			var target := 0.0
			if _wish_dir.length() > 0.1:
				var wd := _wish_dir.normalized()
				heading = lerp_angle(heading, atan2(wd.x, wd.z), 1.0 - exp(-(9.0 if speed < 6.0 else 5.5) * delta))
				forward = Vector3(sin(heading), 0.0, cos(heading))
				target = _wish_speed * lerpf(0.5, 1.0, clampf(forward.dot(wd) * 0.5 + 0.5, 0.0, 1.0))
			speed = next_speed(speed, target, 15.0, 26.0, delta)
			_wish_dir = Vector3.ZERO
		_:
			speed = move_toward(speed, 0.0, 30.0 * delta)
	forward = Vector3(sin(heading), 0.0, cos(heading))
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if is_on_wall() and speed > 1.0:
		speed = maxf(0.0, speed - 40.0 * delta)
	rotation.y = heading
	_animate(delta)


# ================================================================ modelo
func _glow(mi: MeshInstance3D, color: Color, energy: float) -> void:
	mi.material_override = MeshKit.material(color, 0.6, color, energy)


func _build_model() -> void:
	_rig = MeshKit.joint("Rig", Vector3.ZERO, self)
	var rim := Color(0.05, 0.14, 0.06)
	for part in [
		MeshKit.box(Vector3(0.62, 0.7, 1.5), BODY_COL, Vector3(0.0, 1.2, 0.0), Vector3.ZERO, _rig),
		MeshKit.box(Vector3(0.7, 0.8, 0.5), BODY_COL, Vector3(0.0, 1.22, 0.62), Vector3.ZERO, _rig),
		MeshKit.box(Vector3(0.66, 0.74, 0.5), BODY_COL, Vector3(0.0, 1.2, -0.62), Vector3.ZERO, _rig),
		MeshKit.box(Vector3(0.3, 0.85, 0.34), BODY_COL, Vector3(0.0, 1.7, 0.86), Vector3(32.0, 0.0, 0.0), _rig),
	]:
		(part as MeshInstance3D).material_override = MeshKit.material(BODY_COL, 0.7, rim, 0.6)
	# Silla
	MeshKit.box(Vector3(0.7, 0.07, 0.6), Palette.LEATHER, Vector3(0.0, 1.58, -0.02), Vector3.ZERO, _rig)
	MeshKit.box(Vector3(0.74, 0.12, 0.24), Palette.CLOTH_RED, Vector3(0.0, 1.5, -0.02), Vector3.ZERO, _rig)
	_saddle = MeshKit.joint("Saddle", Vector3(0.0, 1.62, -0.05), _rig)
	# Cabeza
	_head = MeshKit.joint("Head", Vector3(0.0, 2.05, 1.12), _rig)
	var skull := MeshKit.box(Vector3(0.26, 0.3, 0.62), BODY_COL, Vector3(0.0, -0.12, 0.2), Vector3(28.0, 0.0, 0.0), _head)
	skull.material_override = MeshKit.material(BODY_COL, 0.7, rim, 0.6)
	MeshKit.box(Vector3(0.05, 0.14, 0.06), BODY_COL, Vector3(0.1, 0.12, -0.1), Vector3.ZERO, _head)
	MeshKit.box(Vector3(0.05, 0.14, 0.06), BODY_COL, Vector3(-0.1, 0.12, -0.1), Vector3.ZERO, _head)
	for sx in [-1.0, 1.0]:
		_glow(MeshKit.sphere(0.05, Palette.CURSE, Vector3(0.14 * sx, -0.02, 0.16), _head, 6), Palette.CURSE, 4.0)
	# Crin y cola de llamas verdes
	_flame_mat = MeshKit.material(Color(0.4, 1.0, 0.3), 0.5, Palette.CURSE, 3.2)
	for i in 7:
		var f := float(i) / 6.0
		var fl := MeshKit.joint("Flame%d" % i, Vector3(0.0, lerpf(2.05, 1.5, f), lerpf(0.82, 0.38, f)), _rig)
		var cone := MeshKit.cylinder(0.0, 0.11, lerpf(0.55, 0.38, f), Palette.CURSE, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, fl, 6)
		cone.material_override = _flame_mat
		_flames.append(fl)
	_tail = MeshKit.joint("Tail", Vector3(0.0, 1.45, -0.95), _rig)
	MeshKit.box(Vector3(0.1, 0.1, 0.5), BODY_COL, Vector3(0.0, -0.1, -0.2), Vector3(-25.0, 0.0, 0.0), _tail)
	for i in 4:
		var fl := MeshKit.joint("TailFlame%d" % i, Vector3((i - 1.5) * 0.04, -0.2 - i * 0.05, -0.4 - i * 0.22), _tail)
		var cone := MeshKit.cylinder(0.0, 0.09, 0.55, Palette.CURSE, Vector3(0.0, 0.2, 0.0), Vector3.ZERO, fl, 6)
		cone.material_override = _flame_mat
		fl.rotation.x = -1.3
		_flames.append(fl)
	# Patas (cadera + rodilla)
	for lz in [0.6, -0.62]:
		for lx in [0.2, -0.2]:
			var hip := MeshKit.joint("Hip", Vector3(lx, 1.0, lz), _rig)
			MeshKit.box(Vector3(0.17, 0.52, 0.2), BODY_COL, Vector3(0.0, -0.24, 0.0), Vector3.ZERO, hip)
			var knee := MeshKit.joint("Knee", Vector3(0.0, -0.5, 0.0), hip)
			MeshKit.box(Vector3(0.12, 0.5, 0.14), BODY_COL, Vector3(0.0, -0.25, 0.0), Vector3.ZERO, knee)
			MeshKit.box(Vector3(0.16, 0.1, 0.2), Palette.BLACK, Vector3(0.0, -0.52, 0.02), Vector3.ZERO, knee)
			_uppers.append(hip)
			_lowers.append(knee)
	var light := OmniLight3D.new()
	light.light_color = Palette.CURSE
	light.light_energy = 0.9
	light.omni_range = 5.0
	light.position = Vector3(0.0, 2.0, 0.6)
	_rig.add_child(light)
	var p := CPUParticles3D.new()
	p.amount = 20
	p.lifetime = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.3
	p.gravity = Vector3(0.0, 1.0, 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _flame_mat
	p.mesh = sm
	p.position = Vector3(0.0, 1.9, 0.5)
	_rig.add_child(p)


# ================================================================ animación
func _animate(delta: float) -> void:
	var moving := speed > 0.4
	_phase += speed * delta * 1.0
	var amp := clampf(speed / 9.0, 0.0, 1.3) * 0.95
	var offs: Array[float] = [2.4, 2.9, 0.0, 0.4]
	for i in 4:
		var ph := _phase + offs[i]
		var up := _uppers[i]
		var lo := _lowers[i]
		if moving:
			up.rotation.x = lerpf(up.rotation.x, sin(ph) * amp, 1.0 - exp(-30.0 * delta))
			lo.rotation.x = lerpf(lo.rotation.x, maxf(0.0, sin(ph + 1.6)) * amp * 1.4, 1.0 - exp(-30.0 * delta))
		else:
			up.rotation.x = lerpf(up.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
			lo.rotation.x = lerpf(lo.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
	var breathe := sin(_t * 2.2) * 0.012
	_rig.position.y = absf(sin(_phase)) * 0.11 * amp + breathe
	_rig.rotation.x = sin(_phase * 2.0 + 0.5) * 0.045 * amp
	_head.rotation.x = sin(_phase * 2.0) * 0.1 * amp + sin(_t * 1.3) * 0.04 + (0.15 if not moving else -0.05)
	_tail.rotation.x = -0.1 - clampf(speed * 0.03, 0.0, 0.5) + sin(_t * 3.0) * 0.08
	_tail.rotation.y = sin(_t * 1.7) * 0.25 * (1.0 - clampf(speed / 6.0, 0.0, 1.0))
	var blow := clampf(speed * 0.045, 0.0, 0.9)
	for i in _flames.size():
		var fl := _flames[i]
		fl.scale.y = 1.0 + 0.35 * sin(_t * 11.0 + float(i) * 1.7) + blow * 0.5
		fl.scale.x = 1.0 + 0.15 * sin(_t * 9.0 + float(i))
		if i < 7:
			fl.rotation.x = -0.35 - blow
			fl.rotation.z = sin(_t * 6.0 + float(i)) * 0.15
	_flame_mat.emission_energy_multiplier = 3.0 + sin(_t * 9.0) * 0.6
	if speed > 4.0 and is_on_floor():
		var beat := int(floorf(_phase / PI))
		if beat != _last_beat and _beat_cd <= 0.0:
			_beat_cd = 0.22
			Audio.play(&"horse_gallop", global_position, -9.0)
			Fx.spawn(&"step_dust", global_position + Vector3(0.0, 0.0, -0.4).rotated(Vector3.UP, heading), Vector3.UP, 0.9)
		_last_beat = beat
