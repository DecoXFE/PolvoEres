class_name PlayerCameraRig
extends Node3D
## Cámara en tercera persona estilo souls / western AAA (tras el hombro).
## El ratón gira yaw/pitch; el brazo se acorta contra los muros; apuntar (clic der.) acerca la cámara al hombro;
## fijar objetivo (Tab) encuadra a un enemigo. Más lejos a caballo y en combates contra jefes.
## Convención: `yaw` es la rotación Y de la cámara; mira hacia (-sin yaw, 0, -cos yaw).
## El jugador mira hacia `yaw + PI` cuando encara lo mismo que la cámara.

const BASE_FOV := 65.0
const AIM_FOV := 50.0
const ARM_NORMAL := 4.5
const ARM_MOUNTED := 6.0
const ARM_BOSS := 6.5
const ARM_AIM := 4.2
const SHOULDER := 0.6
const SHOULDER_AIM := 1.5
const HEIGHT_NORMAL := 1.6
const HEIGHT_AIM := 1.85
const HEIGHT_MOUNTED := 2.2
const HEIGHT_BOSS := 2.1
const PITCH_MIN := deg_to_rad(-55.0)
const PITCH_MAX := deg_to_rad(30.0)
const PITCH_DEFAULT := deg_to_rad(-12.0)
const LOCK_RANGE := 25.0
const LOCK_DROP := 30.0
const RAD_PER_PIXEL := 0.0025

## Sensibilidad base (multiplicada por el ajuste del jugador en UiSettings.look_sens).
@export var sensitivity: float = RAD_PER_PIXEL

var target: Node3D = null
var camera: Camera3D
var yaw: float = 0.0
var pitch: float = PITCH_DEFAULT
var aiming: bool = false
var lock_target: Node3D = null

var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_total := 0.01
var _boss_fight := false
var _mounted := false
var _kick := Vector3.ZERO
var _fov_punch := 0.0
var _follow := Vector3.ZERO
var _arm := ARM_NORMAL
var _shoulder := SHOULDER
var _height := HEIGHT_NORMAL
var _fov := BASE_FOV
var _coll := 1.0
var _marker: MeshInstance3D = null
var _marker_spin := 0.0


func _ready() -> void:
	top_level = true
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = BASE_FOV
	camera.near = 0.1
	camera.far = 400.0
	add_child(camera)
	camera.current = true
	Events.camera_shake.connect(_on_shake)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.player_mounted_changed.connect(_on_mounted)
	Events.player_died.connect(_on_player_died)
	_build_marker()
	if target != null:
		yaw = float(target.get("face_yaw")) + PI
		_follow = target.global_position
	for b in get_tree().get_nodes_in_group(Registry.GROUP_BOSS):
		if bool(b.get("fight_started")) and not bool(b.get("dead")):
			_boss_fight = true
	_arm = _arm_goal()
	_apply_transform(1.0)


## Recoloca la cámara detrás del jugador (al aparecer / teletransportarse).
func snap() -> void:
	if target != null:
		yaw = float(target.get("face_yaw")) + PI
		pitch = PITCH_DEFAULT
		_follow = target.global_position
		_kick = Vector3.ZERO
		_coll = 1.0
		release_lock()
		_arm = _arm_goal()
		_apply_transform(1.0)


## Empujón breve de la cámara (retroceso de golpe), en metros del mundo.
func kick(v: Vector3) -> void:
	_kick += v * 0.5


## Pulso de FOV (latido). 1.0 = golpe fuerte.
func pulse(amount: float) -> void:
	_fov_punch = maxf(_fov_punch, clampf(amount, 0.0, 1.5) * 1.6)


# ---------------------------------------------------------------- mirada y vistas
func flat_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func flat_right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## Rayo del centro de la pantalla: {"from": Vector3, "dir": Vector3}.
func aim_ray() -> Dictionary:
	if camera == null or not camera.is_inside_tree():
		return {"from": global_position, "dir": flat_forward()}
	return {"from": camera.global_position, "dir": -camera.global_basis.z}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and lock_target == null and not Game.is_menu_open() and not get_tree().paused:
		var rel := (event as InputEventMouseMotion).relative
		var k := sensitivity * UiSettings.look_sens * (0.6 if aiming else 1.0)
		yaw = wrapf(yaw - rel.x * k, -PI, PI)
		pitch = clampf(pitch - rel.y * k, PITCH_MIN, PITCH_MAX)


## Inyecta un giro (en píxeles de ratón), útil para pruebas.
func look(rel: Vector2) -> void:
	var k := sensitivity * UiSettings.look_sens
	yaw = wrapf(yaw - rel.x * k, -PI, PI)
	pitch = clampf(pitch - rel.y * k, PITCH_MIN, PITCH_MAX)


# ---------------------------------------------------------------- fijar objetivo
func toggle_lock() -> bool:
	if lock_target != null:
		release_lock()
		return false
	var best: Node3D = null
	var best_score := 9999.0
	var fwd := (-camera.global_basis.z) if camera != null else flat_forward()
	var cam_pos := camera.global_position if camera != null else global_position
	for n in get_tree().get_nodes_in_group(Registry.GROUP_ENEMY):
		var e := n as Node3D
		if e == null or not e.is_inside_tree() or bool(e.get("dead")):
			continue
		var dist := e.global_position.distance_to(target.global_position)
		if dist > LOCK_RANGE:
			continue
		var to := (focus_point(e) - cam_pos).normalized()
		var ang := acos(clampf(fwd.dot(to), -1.0, 1.0))
		if ang > deg_to_rad(60.0):
			continue
		var score := ang + dist * 0.004
		if score < best_score:
			best_score = score
			best = e
	if best == null:
		return false
	lock_target = best
	_marker.visible = true
	Audio.play_ui(&"ui_select")
	return true


func release_lock() -> void:
	lock_target = null
	if _marker != null:
		_marker.visible = false


## Punto del cuerpo del enemigo que se encuadra (pecho, escalado para jefes enormes).
func focus_point(e: Node3D) -> Vector3:
	return e.global_position + Vector3.UP * (1.1 * _scale_of(e))


func _scale_of(e: Node3D) -> float:
	return clampf(e.global_transform.basis.y.length(), 1.0, 6.0)


func _build_marker() -> void:
	# Rombo emisivo (octaedro) sobre el enemigo fijado.
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 4
	m.rings = 2
	_marker = MeshInstance3D.new()
	_marker.name = "LockMarker"
	_marker.mesh = m
	_marker.top_level = true
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 1.0, 0.55)
	mat.no_depth_test = true
	mat.render_priority = 100
	_marker.material_override = mat
	_marker.visible = false
	add_child(_marker)


# ---------------------------------------------------------------- eventos
func _on_boss_started(_b: Node, _id: String, _n: String) -> void:
	_boss_fight = true


func _on_boss_defeated(_id: String) -> void:
	_boss_fight = false


func _on_mounted(m: bool) -> void:
	_mounted = m


func _on_player_died(_p: Vector3) -> void:
	_boss_fight = false
	release_lock()


func _on_shake(strength: float, duration: float) -> void:
	if strength >= _shake_amp * (_shake_time / _shake_total):
		_shake_amp = strength
		_shake_total = max(duration, 0.05)
		_shake_time = _shake_total


# ---------------------------------------------------------------- bucle
func _arm_goal() -> float:
	if aiming:
		return ARM_AIM
	if _boss_fight:
		return ARM_BOSS
	if _mounted:
		return ARM_MOUNTED
	return ARM_NORMAL


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	# Tiempo "real": la cámara no se ralentiza con la Hora Muerta ni con el hitstop.
	var d := minf(delta / maxf(Engine.time_scale, 0.02), 0.05)
	_update_lock(d)
	# Seguimiento del jugador (más suave en vertical).
	var tp := target.global_position
	if tp.distance_to(_follow) > 8.0:
		_follow = tp
	_follow.x = lerpf(_follow.x, tp.x, 1.0 - exp(-22.0 * d))
	_follow.z = lerpf(_follow.z, tp.z, 1.0 - exp(-22.0 * d))
	_follow.y = lerpf(_follow.y, tp.y, 1.0 - exp(-9.0 * d))
	_kick = _kick.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * d))
	# Metas del brazo, hombro, altura y FOV.
	var h_goal := HEIGHT_AIM if aiming else (HEIGHT_BOSS if _boss_fight else (HEIGHT_MOUNTED if _mounted else HEIGHT_NORMAL))
	var k := 1.0 - exp(-(11.0 if aiming else 4.5) * d)
	_arm = lerpf(_arm, _arm_goal(), k)
	_shoulder = lerpf(_shoulder, SHOULDER_AIM if aiming else SHOULDER, k)
	_height = lerpf(_height, h_goal, k)
	_fov = lerpf(_fov, AIM_FOV if aiming else BASE_FOV, k)
	_fov_punch = lerpf(_fov_punch, 0.0, 1.0 - exp(-9.0 * d))
	camera.fov = _fov + _fov_punch
	_apply_transform(d)
	if _shake_time > 0.0:
		_shake_time -= d
		var amp := _shake_amp * clampf(_shake_time / _shake_total, 0.0, 1.0)
		camera.h_offset = randf_range(-1.0, 1.0) * amp * 0.5
		camera.v_offset = randf_range(-1.0, 1.0) * amp * 0.5
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	_update_marker(d)


func _update_lock(d: float) -> void:
	if lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_inside_tree() or bool(lock_target.get("dead")) \
			or lock_target.global_position.distance_to(target.global_position) > LOCK_DROP:
		release_lock()
		return
	var pivot := _follow + Vector3.UP * _height
	var to := focus_point(lock_target) - pivot
	var flat := Vector2(to.x, to.z).length()
	var goal_yaw := atan2(-to.x, -to.z)
	var goal_pitch := clampf(atan2(to.y, maxf(flat, 0.5)) - 0.1, deg_to_rad(-40.0), deg_to_rad(20.0))
	var k := 1.0 - exp(-8.0 * d)
	yaw = lerp_angle(yaw, goal_yaw, k)
	pitch = lerpf(pitch, goal_pitch, k)


func _update_marker(d: float) -> void:
	if lock_target == null or not _marker.visible:
		return
	_marker_spin += d * 2.5
	var s := _scale_of(lock_target)
	var pos := lock_target.global_position + Vector3.UP * (2.5 * s + 0.2)
	_marker.global_position = pos
	var dist := maxf(camera.global_position.distance_to(pos), 2.0)
	_marker.scale = Vector3(0.9, 1.5, 0.9) * (0.045 * dist)
	_marker.rotation = Vector3(0.0, _marker_spin, 0.0)


## Coloca el rig en el pivote del hombro y la cámara al final del brazo, acortándolo contra los muros.
func _apply_transform(d: float) -> void:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0), EULER_ORDER_YXZ)
	var pivot := _follow + _kick + Vector3.UP * _height
	global_transform = Transform3D(b, pivot)
	var local := Vector3(_shoulder, 0.0, _arm)
	var frac := 1.0
	if is_inside_tree():
		var want := pivot + b * local
		var q := PhysicsRayQueryParameters3D.create(pivot, want, Registry.MASK_WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hd := pivot.distance_to(hit["position"] as Vector3)
			frac = clampf((hd - 0.35) / maxf(local.length(), 0.01), 0.08, 1.0)
	# Se acorta al instante contra un muro y se estira despacio al despejarse.
	if frac < _coll:
		_coll = frac
	else:
		_coll = lerpf(_coll, frac, 1.0 - exp(-2.5 * d))
	camera.position = local * _coll
