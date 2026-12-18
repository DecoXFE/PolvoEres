class_name Player
extends CharacterBody3D
## El Ahorcado: movimiento, combate (machete, revólver, desvío, Hora Muerta, dinamita), interacción y modelo procedural.

enum S { NORMAL, ROLL, ATTACK, DRINK, PARRY, HURT, THROW, DEADEYE_FIRE, DEAD }

const WALK_SPEED := 5.0
const RUN_SPEED := 8.0
const SPRINT_COST := 12.0
const STAMINA_REGEN := 35.0
const REGEN_DELAY := 0.6
const ROLL_TIME := 0.45
const ROLL_COST := 22.0
const ROLL_DIST := 5.0
const IFRAME_START := 0.08
const IFRAME_END := 0.38
const ATTACK_COST := 14.0
const PARRY_COST := 15.0
const PARRY_WINDOW := 0.18
const PARRY_FAIL := 0.35
const SHOT_COOLDOWN := 0.32
const GUN_RANGE := 40.0
const RELOAD_TIME := 1.4
const DRINK_TIME := 0.9
const DEADEYE_MAX := 100.0
const DEADEYE_REAL_SECONDS := 4.0
const GRAVITY := 24.0
const ATK_DUR: Array[float] = [0.38, 0.38, 0.56]
const ATK_HIT: Array[float] = [0.10, 0.10, 0.20]
const ATK_MULT: Array[float] = [1.0, 1.0, 1.6]

var dead: bool = false
var health: Health
var stamina: float = 100.0
var stamina_max: float = 100.0
var deadeye: float = 0.0
var state: S = S.NORMAL
var state_time: float = 0.0
var face_yaw: float = 0.0
var camera_rig: PlayerCameraRig

var _mounted: Node3D = null
var _regen_delay: float = 0.0
var _exhausted: bool = false
var _sprinting: bool = false
var _roll_dir: Vector3 = Vector3.ZERO
var _invuln: float = 0.0
var _kb: Vector3 = Vector3.ZERO
var _combo: int = 0
var _combo_window: float = 0.0
var _cur_atk: int = 0
var _atk_buffer: bool = false
var _atk_fired: bool = false
var _shot_cd: float = 0.0
var _reload_t: float = -1.0
var _recoil: float = 0.0
var _aim_pose_t: float = 0.0
var _drink_healed: bool = false
var _parry_ok: bool = false
var _parry_end: float = PARRY_WINDOW + PARRY_FAIL
var _throw_done: bool = false
var _hurt_t: float = 0.0
var _death_t: float = 0.0
var _deadeye_on: bool = false
var _deadeye_last_ms: int = 0
var _marks: Array[Node3D] = []
var _markers: Dictionary = {}
var _prompt_text: String = ""
var _walk_phase: float = 0.0
var _last_step_sign: float = 0.0
var _aim_point: Vector3 = Vector3.ZERO
var _last_emit_stamina: float = -1.0

var _hitbox: Hitbox
var _sensor: Area3D
var _pivot: Node3D
var _model: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _gun: Node3D
var _bottle: Node3D
var _hat: Node3D


## Regeneración de estamina (pura, testeable).
static func regen_stamina(current: float, maximum: float, delta: float, delay_left: float) -> float:
	if delay_left > 0.0:
		return current
	return minf(maximum, current + STAMINA_REGEN * delta)


func _ready() -> void:
	add_to_group(Registry.GROUP_PLAYER)
	collision_layer = Registry.MASK_PLAYER
	collision_mask = Registry.MASK_WORLD | Registry.MASK_BARRIER | Registry.MASK_ENEMY
	floor_snap_length = 0.4
	health = Health.new()
	health.name = "Health"
	add_child(health)
	health.setup(GameState.max_health())
	health.changed.connect(func(c: float, m: float) -> void: Events.player_health_changed.emit(c, m))
	health.died.connect(_die)
	stamina_max = GameState.max_stamina()
	stamina = stamina_max
	var hb := Hurtbox.create(self, "player", 0.4, 1.7)
	hb.receiver = self
	_build_model()
	_build_hitbox()
	_build_sensor()
	camera_rig = PlayerCameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = self
	add_child(camera_rig)
	Events.enemy_killed.connect(_on_enemy_killed)
	_announce.call_deferred()


func _exit_tree() -> void:
	if _deadeye_on or state == S.DEADEYE_FIRE:
		Game.reset_time_scale()


func _announce() -> void:
	Events.player_spawned.emit(self)
	Events.player_health_changed.emit(health.current, health.max_health)
	_emit_stamina(true)
	Events.player_deadeye_changed.emit(deadeye, DEADEYE_MAX)
	Events.player_ammo_changed.emit(GameState.ammo_loaded, GameState.ammo_capacity, GameState.ammo_reserve)
	Events.player_flasks_changed.emit(GameState.flasks, GameState.flasks_max)
	Events.player_dynamite_changed.emit(GameState.dynamite)
	Events.teeth_changed.emit(GameState.teeth)


# ================================================================ API pública
func is_rolling() -> bool:
	return state == S.ROLL


func teleport_to(t: Transform3D) -> void:
	global_transform = Transform3D(Basis.IDENTITY, t.origin)
	face_yaw = t.basis.get_euler().y
	rotation.y = face_yaw
	velocity = Vector3.ZERO
	_kb = Vector3.ZERO
	if camera_rig != null:
		camera_rig.snap()


## Stub: sin caballo en esta versión. Si hay caballo, el jugador sigue su posición.
func set_mounted(horse: Node3D) -> void:
	_mounted = horse
	var m := Registry.MASK_WORLD | Registry.MASK_BARRIER
	collision_mask = m if horse != null else (m | Registry.MASK_ENEMY)
	Events.player_mounted_changed.emit(horse != null)


## Punto del mundo bajo el cursor (plano horizontal a la altura del pecho).
func get_aim_point() -> Vector3:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return global_position + _facing() * 5.0
	var m := vp.get_mouse_position()
	var from := cam.project_ray_origin(m)
	var dir := cam.project_ray_normal(m)
	var hit: Variant = Plane(Vector3.UP, global_position.y + 1.2).intersects_ray(from, dir)
	if hit == null:
		return global_position + _facing() * 5.0
	return hit as Vector3


func _facing() -> Vector3:
	return Vector3(sin(face_yaw), 0.0, cos(face_yaw))


func _flat_dir(to: Vector3) -> Vector3:
	var d := to - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else _facing()


func _face_point(to: Vector3) -> void:
	var d := _flat_dir(to)
	face_yaw = atan2(d.x, d.z)
	rotation.y = face_yaw


# ================================================================ bucle principal
func _physics_process(delta: float) -> void:
	if dead:
		_death_t += delta
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_animate(delta)
		return
	var mounted := _mounted != null and is_instance_valid(_mounted)
	if mounted:
		global_position = _mounted.global_position + Vector3.UP * 0.9
	state_time += delta
	_invuln = maxf(0.0, _invuln - delta)
	_shot_cd -= delta
	_aim_pose_t = maxf(0.0, _aim_pose_t - delta)
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	_hurt_t = maxf(0.0, _hurt_t - delta)
	if state != S.ATTACK:
		_combo_window -= delta
		if _combo_window <= 0.0:
			_combo = 0
	_aim_point = get_aim_point()
	_tick_stamina(delta)
	_tick_reload(delta)
	_update_deadeye()
	var move_in := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mounted:
		move_in = Vector2.ZERO
	var speed_mult := 1.0
	match state:
		S.NORMAL:
			speed_mult = _state_normal(delta, move_in)
		S.ROLL:
			_state_roll()
			speed_mult = -1.0
		S.ATTACK:
			speed_mult = _state_attack()
		S.DRINK:
			speed_mult = 0.35
			if not _drink_healed and state_time >= 0.45:
				_drink_healed = true
				health.heal(GameState.heal_amount())
				Audio.play(&"drink", global_position)
				Fx.spawn(&"heal", global_position + Vector3.UP, Vector3.UP, 1.0)
			if state_time >= DRINK_TIME:
				_set_state(S.NORMAL)
		S.PARRY:
			speed_mult = 0.3
			_state_parry()
		S.HURT:
			speed_mult = 0.0
			if state_time >= 0.28:
				_set_state(S.NORMAL)
		S.THROW:
			speed_mult = 0.5
			if not _throw_done and state_time >= 0.15:
				_throw_done = true
				_spawn_dynamite()
			if state_time >= 0.4:
				_set_state(S.NORMAL)
		S.DEADEYE_FIRE:
			speed_mult = 0.2
	if state != S.NORMAL:
		_sprinting = false
	if speed_mult >= 0.0:
		var speed := (RUN_SPEED if _sprinting else WALK_SPEED) * speed_mult
		var wish := Vector3(move_in.x, 0.0, move_in.y) * speed
		if state == S.ATTACK and state_time < 0.18:
			wish = _facing() * (5.0 if _cur_atk < 2 else 6.5)
		var acc := 70.0 * delta
		velocity.x = move_toward(velocity.x, wish.x, acc)
		velocity.z = move_toward(velocity.z, wish.z, acc)
	if mounted:
		velocity = Vector3.ZERO
	elif is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	velocity.x += _kb.x
	velocity.z += _kb.z
	_kb = _kb.move_toward(Vector3.ZERO, 30.0 * delta)
	if not mounted:
		move_and_slide()
	rotation.y = face_yaw
	_update_interact()
	_animate(delta)


func _set_state(s: S) -> void:
	state = s
	state_time = 0.0
	if s != S.ROLL and _mounted == null:
		collision_mask |= Registry.MASK_ENEMY


func _turn_to(dir: Vector3, rate: float, delta: float) -> void:
	face_yaw = lerp_angle(face_yaw, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))


# ---------------------------------------------------------------- NORMAL
func _state_normal(delta: float, move_in: Vector2) -> float:
	var moving := move_in.length() > 0.1
	_sprinting = moving and Input.is_action_pressed("sprint") and stamina > 0.0 and not _exhausted and _reload_t < 0.0 and not _deadeye_on
	if _sprinting:
		_spend_stamina(SPRINT_COST * delta)
		if stamina <= 0.0:
			_exhausted = true
			_sprinting = false
	if _sprinting:
		_turn_to(Vector3(move_in.x, 0.0, move_in.y), 14.0, delta)
	else:
		_turn_to(_flat_dir(_aim_point), 18.0, delta)
	if _deadeye_on:
		return 0.6
	var mounted := _mounted != null and is_instance_valid(_mounted)
	if Input.is_action_just_pressed("dodge") and not mounted and stamina >= ROLL_COST:
		_start_roll(move_in)
		return -1.0
	if Input.is_action_just_pressed("attack") and not mounted:
		_start_attack()
		return 0.25
	if Input.is_action_just_pressed("parry") and not mounted:
		_start_parry()
		return 0.3
	if Input.is_action_just_pressed("heal"):
		_start_drink()
	elif Input.is_action_just_pressed("dynamite"):
		_start_throw()
	elif Input.is_action_just_pressed("deadeye"):
		_start_deadeye()
	elif Input.is_action_just_pressed("reload"):
		_start_reload()
	if Input.is_action_pressed("shoot") and _shot_cd <= 0.0:
		_shoot()
	return 0.6 if _reload_t >= 0.0 else 1.0


# ---------------------------------------------------------------- estamina
func _spend_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_regen_delay = REGEN_DELAY
	_emit_stamina()


func _tick_stamina(delta: float) -> void:
	if _regen_delay > 0.0:
		_regen_delay -= delta
	elif stamina < stamina_max and not _sprinting:
		stamina = regen_stamina(stamina, stamina_max, delta, _regen_delay)
		_emit_stamina()
	if _exhausted and stamina >= 15.0:
		_exhausted = false


func _emit_stamina(force: bool = false) -> void:
	if force or absf(stamina - _last_emit_stamina) >= 0.25:
		_last_emit_stamina = stamina
		Events.player_stamina_changed.emit(stamina, stamina_max)


# ---------------------------------------------------------------- rodar
func _start_roll(move_in: Vector2) -> void:
	_spend_stamina(ROLL_COST)
	_roll_dir = Vector3(move_in.x, 0.0, move_in.y).normalized() if move_in.length() > 0.1 else _facing()
	face_yaw = atan2(_roll_dir.x, _roll_dir.z)
	rotation.y = face_yaw
	_reload_t = -1.0
	_set_state(S.ROLL)
	collision_mask &= ~Registry.MASK_ENEMY
	Audio.play(&"dodge", global_position)
	Fx.spawn(&"dust", global_position, Vector3.UP, 1.0)


func _state_roll() -> void:
	var p := clampf(state_time / ROLL_TIME, 0.0, 1.0)
	var v := (ROLL_DIST / ROLL_TIME) * (1.5 - p)
	velocity.x = _roll_dir.x * v
	velocity.z = _roll_dir.z * v
	if state_time >= ROLL_TIME:
		_set_state(S.NORMAL)


func _iframes_active() -> bool:
	return state == S.ROLL and state_time >= IFRAME_START and state_time <= IFRAME_END


# ---------------------------------------------------------------- machete
func _build_hitbox() -> void:
	_hitbox = Hitbox.new()
	_hitbox.team = "player"
	_hitbox.source = self
	_hitbox.name = "MeleeHitbox"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 1.6, 2.2)
	cs.shape = box
	_hitbox.add_child(cs)
	_hitbox.position = Vector3(0.0, 1.0, 1.2)
	add_child(_hitbox)
	_hitbox.hit.connect(_on_melee_hit)


func _start_attack() -> void:
	if stamina < ATTACK_COST:
		return
	_spend_stamina(ATTACK_COST)
	_cur_atk = _combo
	_combo = (_combo + 1) % 3
	_combo_window = 0.7
	_face_point(_aim_point)
	_atk_buffer = false
	_atk_fired = false
	_reload_t = -1.0
	_set_state(S.ATTACK)


func _state_attack() -> float:
	var hit_t: float = ATK_HIT[_cur_atk]
	var dur: float = ATK_DUR[_cur_atk]
	if not _atk_fired and state_time >= hit_t:
		_atk_fired = true
		_hitbox.knockback_force = 7.0 if _cur_atk == 2 else 4.0
		_hitbox.poise_damage = 45.0 if _cur_atk == 2 else 20.0
		_hitbox.activate(0.14, GameState.melee_damage() * ATK_MULT[_cur_atk])
		Audio.play(&"slash_heavy" if _cur_atk == 2 else &"slash", global_position)
	if Input.is_action_just_pressed("attack") and state_time > 0.08:
		_atk_buffer = true
	if Input.is_action_just_pressed("dodge") and _atk_fired and stamina >= ROLL_COST:
		_start_roll(Input.get_vector("move_left", "move_right", "move_forward", "move_back"))
		return -1.0
	if state_time >= dur:
		if _atk_buffer and stamina >= ATTACK_COST:
			_start_attack()
		else:
			_set_state(S.NORMAL)
	return 0.25


func _on_melee_hit(_hb: Hurtbox, _info: DamageInfo) -> void:
	_add_deadeye(8.0)
	Game.shake(0.3 if _cur_atk == 2 else 0.15, 0.12)


# ---------------------------------------------------------------- revólver
func _shoot() -> void:
	if GameState.ammo_loaded <= 0:
		_shot_cd = SHOT_COOLDOWN
		Audio.play(&"empty_click", global_position)
		if GameState.ammo_reserve > 0:
			_start_reload()
		return
	if _reload_t >= 0.0:
		return
	GameState.shoot_bullet()
	_shot_cd = SHOT_COOLDOWN
	_aim_pose_t = 0.6
	_recoil = 1.0
	_face_point(_aim_point)
	var point := _aim_point
	point.y = global_position.y + 1.2
	_fire_at(point)


func _fire_at(point: Vector3) -> void:
	var origin := global_position + Vector3.UP * 1.2 + _facing() * 0.7
	var dir := point - origin
	if dir.length() < 0.1:
		dir = _facing()
	dir = dir.normalized()
	var info := DamageInfo.make(GameState.gun_damage(), self, &"bullet")
	info.poise_damage = 18.0
	var r := Combat.hitscan(self, origin, dir, GUN_RANGE, "player", info)
	Fx.bullet_trail(origin, r["position"])
	Fx.spawn(&"muzzle", origin, dir, 1.0)
	Audio.play(&"gunshot", global_position)
	if bool(r["hit"]) and not bool(r["damaged"]):
		Fx.spawn(&"spark", r["position"], r["normal"], 1.0)
	if bool(r["damaged"]):
		_add_deadeye(8.0)
	Game.shake(0.15, 0.1)


func _start_reload() -> void:
	if _reload_t >= 0.0 or GameState.ammo_loaded >= GameState.ammo_capacity or GameState.ammo_reserve <= 0:
		return
	_reload_t = 0.0
	Audio.play(&"reload", global_position)


func _tick_reload(delta: float) -> void:
	if _reload_t < 0.0:
		return
	_reload_t += delta
	if _reload_t >= RELOAD_TIME:
		_reload_t = -1.0
		GameState.reload()


# ---------------------------------------------------------------- whisky
func _start_drink() -> void:
	if GameState.flasks <= 0 or health.current >= health.max_health:
		return
	GameState.use_flask()
	_drink_healed = false
	_reload_t = -1.0
	_set_state(S.DRINK)


# ---------------------------------------------------------------- desvío
func _start_parry() -> void:
	if stamina < PARRY_COST:
		return
	_spend_stamina(PARRY_COST)
	_parry_ok = false
	_parry_end = PARRY_WINDOW + PARRY_FAIL
	_set_state(S.PARRY)


func _state_parry() -> void:
	if not _parry_ok and state_time <= PARRY_WINDOW:
		for n in get_tree().get_nodes_in_group(Registry.GROUP_ENEMY):
			var e := n as Node3D
			if e == null or not e.has_method("is_parryable") or not bool(e.call("is_parryable")):
				continue
			if _in_front(e, 3.2):
				_do_parry(e)
				break
	if state_time >= _parry_end:
		_set_state(S.NORMAL)


func _in_front(e: Node3D, max_dist: float) -> bool:
	var to := e.global_position - global_position
	to.y = 0.0
	if to.length() > max_dist:
		return false
	return to.length() < 0.01 or _facing().dot(to.normalized()) >= 0.2


func _do_parry(e: Node3D) -> void:
	_parry_ok = true
	_parry_end = state_time + 0.12
	if e.has_method("get_parried"):
		e.call("get_parried")
	Events.player_parried.emit(e)
	Audio.play(&"parry", global_position)
	Fx.spawn(&"parry", global_position + _facing() * 0.9 + Vector3.UP * 1.1, Vector3.UP, 1.0)
	Game.hitstop(0.12)
	Game.shake(0.35, 0.2)
	_add_deadeye(8.0)


# ---------------------------------------------------------------- dinamita
func _start_throw() -> void:
	if not GameState.use_dynamite():
		return
	_throw_done = false
	_face_point(_aim_point)
	_set_state(S.THROW)
	Audio.play(&"dynamite_throw", global_position)


func _spawn_dynamite() -> void:
	if not ResourceLoader.exists(Registry.SCENE_DYNAMITE) or get_parent() == null:
		return
	var d := (load(Registry.SCENE_DYNAMITE) as PackedScene).instantiate()
	get_parent().add_child(d)
	var from := global_position + Vector3.UP * 1.4 + _facing() * 0.5
	var to := _aim_point
	to.y = global_position.y + 0.1
	var off := to - global_position
	off.y = 0.0
	if off.length() > 14.0:
		to = global_position + off.normalized() * 14.0
	if d.has_method("throw"):
		d.call("throw", from, to, self, 1.6)


# ---------------------------------------------------------------- Hora Muerta
func _add_deadeye(v: float) -> void:
	if _deadeye_on:
		return
	deadeye = minf(DEADEYE_MAX, deadeye + v)
	Events.player_deadeye_changed.emit(deadeye, DEADEYE_MAX)


func _on_enemy_killed(enemy: Node, _teeth: int) -> void:
	var e := enemy as Node3D
	if e != null and not dead and e.global_position.distance_to(global_position) < 25.0:
		_add_deadeye(20.0)


func _start_deadeye() -> void:
	if _deadeye_on or deadeye < 15.0 or GameState.ammo_loaded <= 0:
		return
	_deadeye_on = true
	_reload_t = -1.0
	_marks.clear()
	_deadeye_last_ms = Time.get_ticks_msec()
	Game.set_slow_motion(0.25)
	Audio.play(&"deadeye_on", global_position)


func _update_deadeye() -> void:
	if not _deadeye_on:
		return
	var now := Time.get_ticks_msec()
	var dt := float(now - _deadeye_last_ms) / 1000.0
	_deadeye_last_ms = now
	deadeye = maxf(0.0, deadeye - DEADEYE_MAX / DEADEYE_REAL_SECONDS * dt)
	Events.player_deadeye_changed.emit(deadeye, DEADEYE_MAX)
	_aim_pose_t = 0.3
	if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("shoot"):
		_mark_target()
	if not Input.is_action_pressed("deadeye") or deadeye <= 0.0:
		_release_deadeye()


func _mark_target() -> void:
	if _marks.size() >= GameState.ammo_loaded:
		return
	var best: Node3D = null
	var best_d := 1.8
	for n in get_tree().get_nodes_in_group(Registry.GROUP_ENEMY):
		var e := n as Node3D
		if e == null or bool(e.get("dead")) or _marks.has(e):
			continue
		var d := Vector2(e.global_position.x - _aim_point.x, e.global_position.z - _aim_point.z).length()
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	_marks.append(best)
	var marker := MeshKit.sphere(0.22, Color(1.0, 0.1, 0.1), Vector3(0.0, 2.3, 0.0), best, 8)
	marker.material_override = MeshKit.material(Color(1.0, 0.15, 0.1), 0.5, Color(1.0, 0.1, 0.1), 3.0)
	_markers[best] = marker
	Audio.play(&"deadeye_mark", best.global_position)
	Fx.spawn(&"deadeye_mark", best.global_position + Vector3.UP * 1.5, Vector3.UP, 1.0)


func _clear_markers() -> void:
	for m: Variant in _markers.values():
		if is_instance_valid(m):
			(m as Node).queue_free()
	_markers.clear()


func _release_deadeye() -> void:
	_deadeye_on = false
	if _marks.is_empty():
		_end_deadeye()
		return
	_set_state(S.DEADEYE_FIRE)
	_fire_marks()


func _fire_marks() -> void:
	for e: Node3D in _marks.duplicate():
		if dead:
			return
		if not is_instance_valid(e) or bool(e.get("dead")) or GameState.ammo_loaded <= 0:
			continue
		var point := e.global_position + Vector3.UP * 0.95
		_face_point(point)
		_aim_pose_t = 0.4
		_recoil = 1.0
		GameState.shoot_bullet()
		_fire_at(point)
		if _markers.has(e) and is_instance_valid(_markers[e]):
			(_markers[e] as Node).queue_free()
		await get_tree().create_timer(0.2, true, false, true).timeout
	_clear_markers()
	_marks.clear()
	if not dead:
		_end_deadeye()
		_set_state(S.NORMAL)


func _end_deadeye() -> void:
	_deadeye_on = false
	Game.reset_time_scale()
	Audio.play(&"deadeye_off", global_position)


# ---------------------------------------------------------------- interacción
func _build_sensor() -> void:
	_sensor = Area3D.new()
	_sensor.name = "InteractSensor"
	_sensor.collision_layer = 0
	_sensor.collision_mask = Registry.MASK_INTERACT
	_sensor.monitorable = false
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.0
	cs.shape = sph
	cs.position.y = 1.0
	_sensor.add_child(cs)
	add_child(_sensor)


func _update_interact() -> void:
	var best: Node = null
	var best_d := INF
	if not dead and _mounted == null:
		for a in _sensor.get_overlapping_areas():
			var n: Node = a
			if not n.has_method("interact"):
				n = a.get_parent()
			if n == null or not n.has_method("interact"):
				continue
			if not (a.is_in_group(Registry.GROUP_INTERACTABLE) or n.is_in_group(Registry.GROUP_INTERACTABLE)):
				continue
			var d := global_position.distance_to(a.global_position)
			if d < best_d:
				best_d = d
				best = n
	var text := ""
	if best != null:
		text = String(best.call("get_interact_text")) if best.has_method("get_interact_text") else "Interactuar"
	if text != _prompt_text:
		_prompt_text = text
		Events.interact_prompt.emit(text)
	if best != null and state == S.NORMAL and Input.is_action_just_pressed("interact"):
		best.call("interact", self)


# ================================================================ daño y muerte
func take_damage(info: DamageInfo) -> bool:
	if dead or _invuln > 0.0 or _iframes_active():
		return false
	if state == S.PARRY and state_time <= PARRY_WINDOW and info.parryable and info.source is Node3D:
		var src := info.source as Node3D
		if _in_front(src, 6.0) and src.has_method("get_parried"):
			_do_parry(src)
			return false
	if not health.apply_damage(info):
		return false
	Events.player_damaged.emit(info.amount, info.source)
	Audio.play(&"player_hurt", global_position)
	Fx.spawn(&"blood", global_position + Vector3.UP * 1.2, Vector3.UP, 1.0)
	Game.shake(clampf(0.25 + info.amount / 60.0, 0.25, 0.8), 0.25)
	if health.dead:
		return true
	_invuln = 0.4
	_kb += info.knockback * 0.35
	_hurt_t = 0.3
	_reload_t = -1.0
	if _deadeye_on:
		_marks.clear()
		_clear_markers()
		_end_deadeye()
	if state != S.DEADEYE_FIRE:
		_set_state(S.HURT)
	Game.hitstop(0.05)
	return true


func _die(_info: DamageInfo) -> void:
	if dead:
		return
	dead = true
	state = S.DEAD
	_deadeye_on = false
	_clear_markers()
	Game.reset_time_scale()
	_hitbox.deactivate()
	collision_layer = 0
	if _prompt_text != "":
		_prompt_text = ""
		Events.interact_prompt.emit("")
	Audio.play(&"player_death", global_position)
	Events.player_died.emit(global_position)


# ================================================================ modelo procedural
func _build_model() -> void:
	_pivot = Node3D.new()
	_pivot.name = "RollPivot"
	_pivot.position = Vector3(0.0, 0.9, 0.0)
	add_child(_pivot)
	_model = Node3D.new()
	_model.name = "Model"
	_model.position = Vector3(0.0, -0.9, 0.0)
	_pivot.add_child(_model)
	# Piernas
	_leg_l = MeshKit.joint("LegL", Vector3(0.17, 0.85, 0.0), _model)
	_leg_r = MeshKit.joint("LegR", Vector3(-0.17, 0.85, 0.0), _model)
	for leg in [_leg_l, _leg_r]:
		MeshKit.box(Vector3(0.22, 0.8, 0.26), Palette.ASH, Vector3(0.0, -0.4, 0.0), Vector3.ZERO, leg)
		MeshKit.box(Vector3(0.26, 0.16, 0.38), Palette.BLACK, Vector3(0.0, -0.78, 0.06), Vector3.ZERO, leg)
	# Torso y poncho
	_torso = MeshKit.joint("Torso", Vector3(0.0, 0.85, 0.0), _model)
	MeshKit.box(Vector3(0.5, 0.64, 0.3), Palette.LEATHER, Vector3(0.0, 0.32, 0.0), Vector3.ZERO, _torso)
	MeshKit.cylinder(0.3, 0.6, 0.78, Palette.CLOTH_RED, Vector3(0.0, 0.3, 0.0), Vector3.ZERO, _torso, 8)
	MeshKit.cylinder(0.605, 0.62, 0.07, Palette.GOLD, Vector3(0.0, -0.06, 0.0), Vector3.ZERO, _torso, 8)
	MeshKit.box(Vector3(0.7, 0.08, 0.34), Palette.BLACK, Vector3(0.0, 0.32, 0.0), Vector3.ZERO, _torso)
	# Soga al cuello
	var noose := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.17
	tm.outer_radius = 0.24
	tm.rings = 10
	tm.ring_segments = 5
	noose.mesh = tm
	noose.material_override = MeshKit.material(Color("b79a62"))
	noose.position = Vector3(0.0, 0.66, 0.0)
	_torso.add_child(noose)
	MeshKit.cylinder(0.025, 0.025, 0.7, Color("b79a62"), Vector3(0.1, 0.38, 0.27), Vector3(8.0, 0.0, -4.0), _torso, 5)
	MeshKit.sphere(0.05, Color("b79a62"), Vector3(0.12, 0.02, 0.29), _torso, 6)
	# Cabeza: calavera, ojos verdes, sombrero
	_head = MeshKit.joint("Head", Vector3(0.0, 0.76, 0.0), _torso)
	MeshKit.sphere(0.2, Palette.BONE, Vector3.ZERO, _head, 10)
	MeshKit.box(Vector3(0.17, 0.1, 0.15), Palette.BONE, Vector3(0.0, -0.17, 0.05), Vector3.ZERO, _head)
	MeshKit.box(Vector3(0.05, 0.07, 0.03), Palette.BLACK, Vector3(0.0, -0.05, 0.19), Vector3.ZERO, _head)
	var eye_mat := MeshKit.material(Palette.CURSE, 0.5, Palette.CURSE, 3.0)
	for sx in [-1.0, 1.0]:
		var eye := MeshKit.sphere(0.055, Palette.CURSE, Vector3(0.085 * sx, 0.04, 0.16), _head, 6)
		eye.material_override = eye_mat
	_hat = MeshKit.joint("Hat", Vector3(0.0, 0.14, 0.0), _head)
	MeshKit.cylinder(0.5, 0.5, 0.04, Palette.BLACK, Vector3.ZERO, Vector3(-4.0, 0.0, 0.0), _hat, 12)
	MeshKit.cylinder(0.2, 0.26, 0.28, Palette.BLACK, Vector3(0.0, 0.15, 0.0), Vector3.ZERO, _hat, 10)
	MeshKit.cylinder(0.265, 0.27, 0.06, Palette.CLOTH_RED, Vector3(0.0, 0.05, 0.0), Vector3.ZERO, _hat, 10)
	# Brazos
	_arm_l = MeshKit.joint("ArmL", Vector3(0.36, 0.56, 0.0), _torso)
	_arm_r = MeshKit.joint("ArmR", Vector3(-0.36, 0.56, 0.0), _torso)
	for arm in [_arm_l, _arm_r]:
		MeshKit.box(Vector3(0.16, 0.6, 0.16), Palette.CLOTH_RED, Vector3(0.0, -0.28, 0.0), Vector3.ZERO, arm)
		MeshKit.sphere(0.08, Palette.BONE, Vector3(0.0, -0.6, 0.0), arm, 6)
	# Revólver plateado (mano izquierda)
	_gun = MeshKit.joint("Gun", Vector3(0.0, -0.6, 0.0), _arm_l)
	MeshKit.box(Vector3(0.07, 0.1, 0.3), Color("d0d3d8"), Vector3(0.0, 0.0, 0.16), Vector3.ZERO, _gun)
	MeshKit.box(Vector3(0.06, 0.16, 0.07), Palette.WOOD_DARK, Vector3(0.0, -0.09, 0.0), Vector3(15.0, 0.0, 0.0), _gun)
	# Botella de whisky (solo al beber)
	_bottle = MeshKit.joint("Bottle", Vector3(0.0, -0.62, 0.0), _arm_l)
	MeshKit.cylinder(0.06, 0.06, 0.24, Color("7a4a1c"), Vector3(0.0, 0.0, 0.05), Vector3(70.0, 0.0, 0.0), _bottle, 8)
	_bottle.visible = false
	# Machete (mano derecha)
	var weapon := MeshKit.joint("Machete", Vector3(0.0, -0.6, 0.0), _arm_r)
	MeshKit.box(Vector3(0.05, 0.05, 0.2), Palette.WOOD_DARK, Vector3.ZERO, Vector3.ZERO, weapon)
	MeshKit.box(Vector3(0.03, 0.12, 0.7), Palette.METAL, Vector3(0.0, 0.0, 0.5), Vector3.ZERO, weapon)


# ---------------------------------------------------------------- animación
func _animate(delta: float) -> void:
	if _pivot == null:
		return
	var k := 1.0 - exp(-24.0 * delta)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var leg_l := 0.0
	var leg_r := 0.0
	var arm_l := Vector3(0.0, 0.0, -0.15)
	var arm_r := Vector3(0.0, 0.0, 0.15)
	var torso := Vector3.ZERO
	var head := Vector3.ZERO
	var lean := 0.0
	var bob := 0.0
	var gun_visible := true
	var bottle_visible := false
	if state != S.ATTACK and state != S.ROLL and state != S.DEAD:
		var amp := clampf(hspeed / WALK_SPEED, 0.0, 1.4) * 0.75
		if hspeed > 0.3:
			_walk_phase += hspeed * delta * 1.7
		leg_l = sin(_walk_phase) * amp
		leg_r = -leg_l
		arm_l.x = -leg_l * 0.8
		arm_r.x = leg_l * 0.8
		bob = absf(sin(_walk_phase)) * 0.06 * clampf(hspeed / WALK_SPEED, 0.0, 1.4)
		if _sprinting:
			lean = 0.28
		var s := signf(sin(_walk_phase))
		if s != _last_step_sign:
			if _last_step_sign != 0.0 and hspeed > 0.3 and is_on_floor():
				Audio.play(&"footstep", global_position, -8.0)
				if _sprinting:
					Fx.spawn(&"step_dust", global_position, Vector3.UP, 1.0)
			_last_step_sign = s
	match state:
		S.ATTACK:
			var sp := clampf((state_time - (ATK_HIT[_cur_atk] - 0.08)) / 0.2, 0.0, 1.0)
			arm_l = Vector3(-0.3, 0.0, -0.3)
			leg_l = 0.4
			leg_r = -0.4
			if _cur_atk == 0:
				torso.y = lerpf(1.0, -1.0, sp)
				arm_r = Vector3(lerpf(-0.5, -1.4, sp), 0.0, 0.0)
			elif _cur_atk == 1:
				torso.y = lerpf(-1.0, 1.0, sp)
				arm_r = Vector3(lerpf(-0.5, -1.4, sp), 0.0, 0.0)
			else:
				torso.x = lerpf(-0.2, 0.5, sp)
				arm_r = Vector3(lerpf(2.8, -1.2, sp), 0.0, 0.0)
			lean = 0.15 * sp
		S.ROLL:
			var p := clampf(state_time / ROLL_TIME, 0.0, 1.0)
			_pivot.rotation.x = -TAU * (1.0 - (1.0 - p) * (1.0 - p))
			arm_l = Vector3(-2.2, 0.0, 0.0)
			arm_r = Vector3(-2.2, 0.0, 0.0)
			leg_l = -1.2
			leg_r = -1.2
			head.x = 0.5
		S.DRINK:
			arm_l = Vector3(-2.5, 0.0, 0.3)
			head.x = -0.45
			gun_visible = false
			bottle_visible = true
		S.PARRY:
			arm_r = Vector3(-1.9, 0.0, 0.3)
			torso.y = 0.3
		S.THROW:
			arm_r = Vector3(2.4 if state_time < 0.15 else -1.4, 0.0, 0.0)
			torso.y = 0.4 if state_time < 0.15 else -0.4
		S.HURT:
			head.x = -0.4
		S.DEAD:
			var dp := clampf(_death_t / 0.55, 0.0, 1.0)
			_pivot.rotation.x = -PI * 0.5 * (1.0 - (1.0 - dp) * (1.0 - dp))
			_pivot.position.y = lerpf(0.9, 0.22, dp)
			arm_l = Vector3(-0.4, 0.0, -0.8)
			arm_r = Vector3(-0.4, 0.0, 0.8)
			_hat.rotation.z = lerpf(_hat.rotation.z, 0.5, k)
	if state != S.ROLL and state != S.DEAD:
		if _aim_pose_t > 0.0 and state != S.DRINK and state != S.ATTACK:
			arm_l = Vector3(-1.5 - _recoil * 0.35, 0.0, 0.0)
		elif _reload_t >= 0.0 and state == S.NORMAL:
			arm_l = Vector3(-0.9 + sin(_reload_t * 20.0) * 0.1, 0.0, 0.0)
			head.x = 0.3
		if _hurt_t > 0.0:
			lean = -0.45 * (_hurt_t / 0.3)
		_pivot.rotation.x = lerpf(_pivot.rotation.x, lean, k)
		_pivot.position.y = 0.9 + bob
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, leg_l, k)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, leg_r, k)
	_arm_l.rotation = _arm_l.rotation.lerp(arm_l, k)
	_arm_r.rotation = _arm_r.rotation.lerp(arm_r, k)
	_torso.rotation = _torso.rotation.lerp(torso, k)
	_head.rotation = _head.rotation.lerp(head, k)
	_gun.visible = gun_visible
	_bottle.visible = bottle_visible
