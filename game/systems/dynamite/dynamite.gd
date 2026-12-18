class_name Dynamite
extends Node3D
## Dinamita lanzada: arco parabólico, rebotes, mecha con chispas y explosión que daña a todos.

const GRAVITY := 20.0

var thrower: Node = null
var fuse_time: float = 1.6
var velocity: Vector3 = Vector3.ZERO
var _start_pos: Vector3 = Vector3.ZERO
var _armed := false
var _settled := false
var _elapsed := 0.0
var _spin := Vector3.ZERO
var _body: Node3D
var _sparks: CPUParticles3D
var _light: OmniLight3D
var _band: MeshInstance3D


func _ready() -> void:
	_build()
	if _armed:
		global_position = _start_pos
		Audio.play(&"fuse", global_position)


## Lanza la dinamita desde "from" hacia "target" con arco; explota tras "fuse" segundos.
func throw(from: Vector3, target: Vector3, p_thrower: Node, fuse: float = 1.6) -> void:
	thrower = p_thrower
	fuse_time = fuse
	_start_pos = from
	var flat := Vector3(target.x - from.x, 0.0, target.z - from.z)
	var dist := flat.length()
	var flight := clampf(dist / 10.0, 0.35, 0.95)
	velocity = flat / flight
	velocity.y = (target.y - from.y + 0.5 * GRAVITY * flight * flight) / flight
	_spin = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	_armed = true
	if is_inside_tree():
		global_position = from
		Audio.play(&"fuse", global_position)


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)
	for i in 3:
		MeshKit.cylinder(0.05, 0.05, 0.34, Palette.CLOTH_RED, Vector3((i - 1) * 0.085, 0.0, 0.0), Vector3.ZERO, _body, 8)
	_band = MeshKit.box(Vector3(0.28, 0.05, 0.12), Palette.BLACK, Vector3.ZERO, Vector3.ZERO, _body)
	MeshKit.cylinder(0.012, 0.012, 0.16, Palette.BONE, Vector3(0.0, 0.24, 0.0), Vector3.ZERO, _body, 4)
	_sparks = CPUParticles3D.new()
	_sparks.position = Vector3(0.0, 0.33, 0.0)
	_sparks.amount = 14
	_sparks.lifetime = 0.35
	_sparks.direction = Vector3.UP
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 2.4
	_sparks.gravity = Vector3(0, -6, 0)
	var m := SphereMesh.new()
	m.radius = 0.025
	m.height = 0.05
	m.radial_segments = 4
	m.rings = 2
	m.material = MeshKit.material(Palette.FIRE, 0.5, Palette.FIRE, 4.0)
	_sparks.mesh = m
	_body.add_child(_sparks)
	_light = OmniLight3D.new()
	_light.light_color = Palette.FIRE
	_light.omni_range = 3.0
	_light.light_energy = 1.2
	_light.position = Vector3(0.0, 0.4, 0.0)
	_body.add_child(_light)


func _physics_process(delta: float) -> void:
	if not _armed:
		return
	_elapsed += delta
	if _elapsed >= fuse_time:
		_explode()
		return
	# Parpadeo de la mecha: cada vez más rápido.
	var rate := lerpf(10.0, 30.0, _elapsed / fuse_time)
	_light.light_energy = 0.8 + 1.2 * absf(sin(_elapsed * rate))
	if _settled:
		return
	var prev := global_position
	velocity.y -= GRAVITY * delta
	var next := prev + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(prev, next + velocity.normalized() * 0.1, Registry.MASK_WORLD)
	var r := space.intersect_ray(q)
	if r.is_empty():
		global_position = next
		_body.rotation += _spin * delta
		return
	var n: Vector3 = r["normal"]
	global_position = (r["position"] as Vector3) + n * 0.12
	velocity = velocity.bounce(n) * 0.42
	velocity.x *= 0.75
	velocity.z *= 0.75
	_spin *= 0.5
	if velocity.length() < 1.6 and n.y > 0.5:
		_settled = true
		velocity = Vector3.ZERO
		_body.rotation = Vector3(0.0, _body.rotation.y, PI * 0.5)
		_body.position.y = 0.05
	else:
		Audio.play(&"hit_metal", global_position, -12.0)


func _explode() -> void:
	_armed = false
	Combat.explode(self, global_position, 4.0, 90.0, thrower, true)
	queue_free()
