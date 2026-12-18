class_name PlayerCameraRig
extends Node3D
## Cámara isométrica en perspectiva: sigue al jugador suavemente, se adelanta hacia el cursor y la velocidad,
## se aleja en combates contra jefes y a caballo, y tiembla / patea con los golpes.

const OFFSET := Vector3(0.0, 13.0, 9.0)
const BASE_FOV := 45.0

var target: Node3D = null
var camera: Camera3D
var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_total := 0.01
var _zoom := 1.0
var _boss_fight := false
var _mounted := false
var _kick := Vector3.ZERO
var _fov_punch := 0.0
var _lead := Vector3.ZERO
var _vel := Vector3.ZERO
var _last_target_pos := Vector3.ZERO


func _ready() -> void:
	top_level = true
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = BASE_FOV
	camera.far = 400.0
	camera.position = OFFSET
	camera.rotation.x = -atan2(OFFSET.y, OFFSET.z)
	add_child(camera)
	camera.current = true
	Events.camera_shake.connect(_on_shake)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.player_mounted_changed.connect(_on_mounted)
	Events.player_died.connect(_on_player_died)
	if target != null:
		global_position = target.global_position
		_last_target_pos = target.global_position
	for b in get_tree().get_nodes_in_group(Registry.GROUP_BOSS):
		if bool(b.get("fight_started")) and not bool(b.get("dead")):
			_boss_fight = true
			_zoom = 1.3


func snap() -> void:
	if target != null:
		global_position = target.global_position
		_last_target_pos = global_position
		_vel = Vector3.ZERO


## Empujón breve de la cámara (retroceso de golpe), en metros del mundo.
func kick(v: Vector3) -> void:
	_kick += v


## Pulso de FOV (latido). 1.0 = golpe fuerte.
func pulse(amount: float) -> void:
	_fov_punch = maxf(_fov_punch, clampf(amount, 0.0, 1.5) * 1.6)


func _on_boss_started(_b: Node, _id: String, _n: String) -> void:
	_boss_fight = true


func _on_boss_defeated(_id: String) -> void:
	_boss_fight = false


func _on_mounted(m: bool) -> void:
	_mounted = m


func _on_player_died(_p: Vector3) -> void:
	_boss_fight = false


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
	var tp := target.global_position
	var step := tp - _last_target_pos
	step.y = 0.0
	if step.length() > 4.0:
		_vel = Vector3.ZERO
	else:
		_vel = _vel.lerp(step / maxf(d, 0.0001), 1.0 - exp(-6.0 * d))
	_last_target_pos = tp
	var goal := tp
	var cursor_goal := Vector3.ZERO
	var vp := get_viewport()
	if vp != null:
		var size := vp.get_visible_rect().size
		if size.x > 0.0 and size.y > 0.0:
			var n := (vp.get_mouse_position() / size - Vector2(0.5, 0.5)) * 2.0
			n = n.clamp(Vector2(-1, -1), Vector2(1, 1))
			var mag := maxf(0.0, n.length() - 0.12) / 0.88
			if n.length() > 0.001:
				n = n.normalized() * mag
			cursor_goal = Vector3(n.x * 2.6, 0.0, n.y * 1.9)
	_lead = _lead.lerp(cursor_goal, 1.0 - exp(-5.0 * d))
	goal += _lead + (_vel * (0.2 if _mounted else 0.12)).limit_length(4.0)
	goal += _kick
	_kick = _kick.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * d))
	global_position = global_position.lerp(goal, 1.0 - exp(-(6.5 if _mounted else 8.0) * d))
	# Zoom: más lejos en jefes y a caballo (más aún al galope).
	var zoom_goal := 1.0
	if _boss_fight:
		zoom_goal = 1.3
	elif _mounted:
		zoom_goal = 1.12 + clampf(_vel.length() - 9.0, 0.0, 5.0) * 0.02
	_zoom = lerpf(_zoom, zoom_goal, 1.0 - exp(-2.2 * d))
	camera.position = OFFSET * _zoom
	_fov_punch = lerpf(_fov_punch, 0.0, 1.0 - exp(-9.0 * d))
	camera.fov = BASE_FOV + _fov_punch
	if _shake_time > 0.0:
		_shake_time -= d
		var amp := _shake_amp * clampf(_shake_time / _shake_total, 0.0, 1.0)
		camera.h_offset = randf_range(-1.0, 1.0) * amp * 0.5
		camera.v_offset = randf_range(-1.0, 1.0) * amp * 0.5
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
