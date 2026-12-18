class_name PlayerCameraRig
extends Node3D
## Cámara isométrica en perspectiva: sigue al jugador suavemente, mira un poco hacia el cursor y tiembla.

const OFFSET := Vector3(0.0, 13.0, 9.0)

var target: Node3D = null
var camera: Camera3D
var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_total := 0.01


func _ready() -> void:
	top_level = true
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 45.0
	camera.far = 400.0
	camera.position = OFFSET
	camera.rotation.x = -atan2(OFFSET.y, OFFSET.z)
	add_child(camera)
	camera.current = true
	Events.camera_shake.connect(_on_shake)
	if target != null:
		global_position = target.global_position


func snap() -> void:
	if target != null:
		global_position = target.global_position


func _on_shake(strength: float, duration: float) -> void:
	if strength >= _shake_amp * (_shake_time / _shake_total):
		_shake_amp = strength
		_shake_total = max(duration, 0.05)
		_shake_time = _shake_total


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	# Tiempo "real": la cámara no se ralentiza con la Hora Muerta ni con el hitstop.
	var d := minf(delta / maxf(Engine.time_scale, 0.02), 0.05)
	var goal := target.global_position
	var vp := get_viewport()
	if vp != null:
		var size := vp.get_visible_rect().size
		if size.x > 0.0 and size.y > 0.0:
			var n := (vp.get_mouse_position() / size - Vector2(0.5, 0.5)) * 2.0
			n = n.clamp(Vector2(-1, -1), Vector2(1, 1))
			goal += Vector3(n.x * 2.2, 0.0, n.y * 1.6)
	global_position = global_position.lerp(goal, 1.0 - exp(-8.0 * d))
	if _shake_time > 0.0:
		_shake_time -= d
		var amp := _shake_amp * clampf(_shake_time / _shake_total, 0.0, 1.0)
		camera.h_offset = randf_range(-1.0, 1.0) * amp * 0.5
		camera.v_offset = randf_range(-1.0, 1.0) * amp * 0.5
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
