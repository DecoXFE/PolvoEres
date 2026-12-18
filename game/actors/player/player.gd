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
const BUFFER_TIME := 0.15
const MOUNT_SPEED := 9.0
const MOUNT_SPRINT_SPEED := 14.0
const MOUNT_STAMINA_COST := 9.0
const HEAVY_HIT_FRACTION := 0.2
const LOW_HEALTH := 0.3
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
var aim_on_enemy: bool = false   # el rayo del centro de la pantalla toca a un enemigo (mirilla roja)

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
var _aiming: bool = false
var _last_emit_stamina: float = -1.0
var _buf_attack: float = 0.0
var _buf_dodge: float = 0.0
var _horse_cd: float = 0.0
var _boss_check_t: float = 0.0
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _cyl: Node3D
var _cyl_spin: float = 0.0
var _reload_clicked: bool = false
var _hat_off: bool = false
var _hat_phase: int = 0
var _hat_vel: Vector3 = Vector3.ZERO
var _hat_t: float = 0.0
var _hat_floor: float = 0.0
var _hat_heading: float = 0.0
var _hat_spin: float = 0.0
var _hat_speed: float = 0.0
var _low_hp: bool = false
var _heart_t: float = 0.0
var _heart: AudioStreamPlayer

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


## Temporizador de entrada buffereada: se rearma al pulsar y caduca solo (puro, testeable).
static func tick_buffer(left: float, pressed: bool, delta: float) -> float:
	return BUFFER_TIME if pressed else maxf(0.0, left - delta)


func _ready() -> void:
	add_to_group(Registry.GROUP_PLAYER)
	add_to_group(&"dev_hooks")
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
	Events.boss_started.connect(_on_boss_started)
	_heart = AudioStreamPlayer.new()
	_heart.stream = _make_heartbeat()
	_heart.volume_db = -7.0
	add_child(_heart)
	_announce.call_deferred()


func _exit_tree() -> void:
	if _hat_off and is_instance_valid(_hat):
		_hat.queue_free()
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


## Monta / desmonta. Con caballo: pose de jinete, sin colisiones y la cámara sigue al caballo.
func set_mounted(horse: Node3D) -> void:
	var was := _mounted != null
	_mounted = horse
	if horse != null:
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		_kb = Vector3.ZERO
		_reload_t = -1.0
		if horse.has_method("is_ridden") and not bool(horse.call("is_ridden")):
			horse.call("mount", self)
		var hy: Variant = horse.get("heading")
		if hy != null:
			face_yaw = float(hy)
		if _prompt_text != "":
			_prompt_text = ""
			Events.interact_prompt.emit("")
	else:
		if not dead:
			collision_layer = Registry.MASK_PLAYER
		collision_mask = Registry.MASK_WORLD | Registry.MASK_BARRIER | Registry.MASK_ENEMY
		_sprinting = false
		if _pivot != null:
			_pivot.position.y = 0.9
	if was != (horse != null):
		Events.player_mounted_changed.emit(horse != null)


func is_mounted() -> bool:
	return _mounted != null and is_instance_valid(_mounted)


func _dismount(forced: bool = false) -> void:
	if not is_mounted():
		return
	var h := _mounted
	var spot: Vector3 = h.call("dismount")
	global_position = spot
	velocity = Vector3.ZERO
	if forced:
		var away := spot - h.global_position
		away.y = 0.0
		_kb += away.normalized() * 6.0
	_horse_cd = 0.4
	Fx.spawn(&"dust", global_position, Vector3.UP, 1.0)


func _boss_active() -> bool:
	for n in get_tree().get_nodes_in_group(Registry.GROUP_BOSS):
		if bool(n.get("fight_started")) and not bool(n.get("dead")):
			return true
	return false


func _on_boss_started(_b: Node, _id: String, _n: String) -> void:
	if is_mounted():
		_dismount()
		Events.subtitle.emit("", "Ceniza se asusta y huye del combate.", 2.5)


## H: bajar / montar si Ceniza está cerca / silbarle.
func _horse_action() -> void:
	if dead or _horse_cd > 0.0:
		return
	if is_mounted():
		if state == S.NORMAL:
			_dismount()
		return
	if state != S.NORMAL:
		return
	var h := _nearby_horse()
	if h != null:
		if _boss_active():
			Events.subtitle.emit("", "Ceniza no se acerca al combate.", 2.5)
			return
		_horse_cd = 0.5
		h.call("mount", self)
		return
	if _boss_active():
		Events.subtitle.emit("", "Ceniza no responde... algo oscuro la mantiene lejos.", 3.0)
		_horse_cd = 1.0
		return
	_horse_cd = 1.2
	h = get_tree().get_first_node_in_group(&"horse") as Node3D
	if h == null or not is_instance_valid(h):
		if get_parent() == null or not ResourceLoader.exists(Registry.SCENE_HORSE):
			return
		h = (load(Registry.SCENE_HORSE) as PackedScene).instantiate() as Node3D
		get_parent().add_child(h)
		h.global_position = global_position + Vector3(0.0, 0.5, 30.0)
	h.call("summon", global_position)


func _nearby_horse() -> Node3D:
	var h := get_tree().get_first_node_in_group(&"horse") as Node3D
	if h != null and h.global_position.distance_to(global_position) <= 3.6 and not bool(h.call("is_ridden")):
		return h
	return null


## Atajo de prueba (dev_hooks): silba y, la segunda vez, monta.
func dev_horse() -> void:
	var h := get_tree().get_first_node_in_group(&"horse") as Node3D
	if h == null:
		_horse_cd = 0.0
		_horse_action()
	elif not is_mounted():
		h.global_position = global_position + Vector3(0.0, 0.2, 2.0)
		h.call("mount", self)


## Punto del mundo al que apunta la mirilla (centro de la pantalla): rayo desde la cámara contra el mundo y
## las hurtboxes enemigas hasta GUN_RANGE; si no choca con nada, el punto a GUN_RANGE metros.
func get_aim_point() -> Vector3:
	aim_on_enemy = false
	if camera_rig == null or not is_inside_tree():
		return global_position + Vector3.UP * 1.2 + _facing() * 5.0
	var ray := camera_rig.aim_ray()
	var from: Vector3 = ray["from"]
	var dir: Vector3 = ray["dir"]
	var to := from + dir * GUN_RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, Registry.MASK_WORLD | Registry.MASK_ENEMY_HURTBOX)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return to
	aim_on_enemy = hit["collider"] is Hurtbox
	return hit["position"] as Vector3


## true mientras se mantiene el clic derecho (apuntar sobre el hombro).
func is_aiming() -> bool:
	return _aiming


## Dirección horizontal en el mundo para un vector de movimiento (relativo al yaw de la cámara).
func _world_dir(move_in: Vector2) -> Vector3:
	if camera_rig == null:
		return Vector3(move_in.x, 0.0, move_in.y)
	return camera_rig.flat_right() * move_in.x + camera_rig.flat_forward() * -move_in.y


## Dirección horizontal hacia donde mira la cámara (o hacia el objetivo fijado).
func _view_dir() -> Vector3:
	if camera_rig != null:
		var lt := camera_rig.lock_target
		if lt != null and is_instance_valid(lt):
			return _flat_dir(lt.global_position)
		return camera_rig.flat_forward()
	return _facing()


func _face_view() -> void:
	var d := _view_dir()
	face_yaw = atan2(d.x, d.z)
	rotation.y = face_yaw


func _shoot_held() -> bool:
	return _aiming and Input.is_action_pressed("attack")


func _base_y() -> float:
	return _mounted.global_position.y if is_mounted() else global_position.y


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
		velocity.x = move_toward(velocity.x, 0.0, 9.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 9.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_tick_hat(delta)
		_animate(delta)
		return
	var mounted := is_mounted()
	if _mounted != null and not mounted:
		set_mounted(null)
	_aiming = Input.is_action_pressed("aim") and not Game.is_menu_open()
	if camera_rig != null:
		camera_rig.aiming = _aiming
		if Input.is_action_just_pressed("lock_on"):
			camera_rig.toggle_lock()
	_buf_attack = tick_buffer(_buf_attack, Input.is_action_just_pressed("attack") and not _aiming, delta)
	_buf_dodge = tick_buffer(_buf_dodge, Input.is_action_just_pressed("dodge"), delta)
	_horse_cd = maxf(0.0, _horse_cd - delta)
	if Input.is_action_just_pressed("horse"):
		_horse_action()
		mounted = is_mounted()
	if mounted:
		global_position = (_mounted.call("get_saddle_position") as Vector3) - Vector3.UP * 0.8
	_tick_heartbeat(delta)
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
	if mounted and is_mounted():
		var ride := _world_dir(move_in)
		var mult := 0.0 if state == S.HURT else (1.0 if state == S.NORMAL else 0.5)
		_mounted.call("drive", ride, (MOUNT_SPRINT_SPEED if _sprinting else MOUNT_SPEED) * mult)
	if speed_mult >= 0.0:
		var speed := (RUN_SPEED if _sprinting else WALK_SPEED) * speed_mult
		var wish := _world_dir(move_in) * speed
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


func _locked() -> bool:
	return camera_rig != null and camera_rig.lock_target != null


func _turn_to(dir: Vector3, rate: float, delta: float) -> void:
	face_yaw = lerp_angle(face_yaw, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))


# ---------------------------------------------------------------- NORMAL
func _state_normal(delta: float, move_in: Vector2) -> float:
	var moving := move_in.length() > 0.1
	var mounted := is_mounted()
	_sprinting = moving and Input.is_action_pressed("sprint") and stamina > 0.0 and not _exhausted and (mounted or _reload_t < 0.0) and not _deadeye_on and not _aiming
	if _sprinting:
		_spend_stamina((MOUNT_STAMINA_COST if mounted else SPRINT_COST) * delta)
		if stamina <= 0.0:
			_exhausted = true
			_sprinting = false
	if _aiming and state == S.NORMAL:
		_aim_pose_t = maxf(_aim_pose_t, 0.2)
	if _aiming or _aim_pose_t > 0.0 or _deadeye_on:
		_turn_to(_view_dir(), 18.0, delta)
	elif mounted:
		face_yaw = lerp_angle(face_yaw, float(_mounted.get("heading")), 1.0 - exp(-10.0 * delta))
	elif _sprinting or (moving and not _locked()):
		_turn_to(_world_dir(move_in), 14.0, delta)
	elif _locked():
		_turn_to(_view_dir(), 14.0, delta)
	if _deadeye_on:
		return 0.6
	if mounted:
		_buf_attack = 0.0
		_buf_dodge = 0.0
	if _buf_dodge > 0.0 and not mounted and stamina >= ROLL_COST:
		_buf_dodge = 0.0
		_start_roll(move_in)
		return -1.0
	if _buf_attack > 0.0 and not mounted and stamina >= ATTACK_COST:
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
	if _shoot_held() and _shot_cd <= 0.0:
		_shoot()
	if _aiming:
		return 0.5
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
	_roll_dir = _world_dir(move_in).normalized() if move_in.length() > 0.1 else _facing()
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
	# Ventanas de cancelación: encadenar otra voltereta o atacar al final de la recuperación.
	if state_time >= ROLL_TIME * 0.7:
		if _buf_attack > 0.0 and stamina >= ATTACK_COST:
			_start_attack()
			return
		if _buf_dodge > 0.0 and stamina >= ROLL_COST:
			_buf_dodge = 0.0
			_start_roll(Input.get_vector("move_left", "move_right", "move_forward", "move_back"))
			return
	if state_time >= ROLL_TIME:
		_set_state(S.NORMAL)
		Fx.spawn(&"step_dust", global_position, Vector3.UP, 1.0)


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
	_face_view()
	_atk_buffer = false
	_atk_fired = false
	_buf_attack = 0.0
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
	if _buf_attack > 0.0 and state_time > 0.08:
		_atk_buffer = true
		_buf_attack = 0.0
	if _buf_dodge > 0.0 and _atk_fired and stamina >= ROLL_COST:
		_buf_dodge = 0.0
		_start_roll(Input.get_vector("move_left", "move_right", "move_forward", "move_back"))
		return -1.0
	if state_time >= dur:
		if _atk_buffer and stamina >= ATTACK_COST:
			_start_attack()
		else:
			_set_state(S.NORMAL)
	return 0.25


func _on_melee_hit(hb: Hurtbox, _info: DamageInfo) -> void:
	_add_deadeye(8.0)
	var heavy := _cur_atk == 2
	Game.shake(0.5 if heavy else 0.24, 0.16)
	Game.hitstop(0.09 if heavy else 0.05)
	if hb != null and is_instance_valid(hb):
		var at := hb.global_position + Vector3.UP * 0.6
		Fx.spawn(&"spark", at, -_facing(), 1.4 if heavy else 1.0)
		Fx.spawn(&"blood", at, -_facing(), 1.0)
	if camera_rig != null:
		camera_rig.kick(_facing() * (0.7 if heavy else 0.35))
	_kb -= _facing() * (1.6 if heavy else 0.8)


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
	_face_view()
	_fire_at(_aim_point)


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
	_reload_clicked = false
	Audio.play(&"reload", global_position)


func _tick_reload(delta: float) -> void:
	if _reload_t < 0.0:
		return
	_reload_t += delta
	if not _reload_clicked and _reload_t >= RELOAD_TIME * 0.88:
		_reload_clicked = true
		Audio.play(&"empty_click", global_position, -5.0, 0.03)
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
	_face_view()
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
	if Input.is_action_just_pressed("attack"):
		_mark_target()
	if not Input.is_action_pressed("deadeye") or deadeye <= 0.0:
		_release_deadeye()


func _mark_target() -> void:
	if _marks.size() >= GameState.ammo_loaded or camera_rig == null:
		return
	# El enemigo más cercano al rayo de la mirilla, dentro de un cono pequeño.
	var ray := camera_rig.aim_ray()
	var from: Vector3 = ray["from"]
	var dir: Vector3 = ray["dir"]
	var best: Node3D = null
	var best_score := 1.0
	for n in get_tree().get_nodes_in_group(Registry.GROUP_ENEMY):
		var e := n as Node3D
		if e == null or bool(e.get("dead")) or _marks.has(e):
			continue
		var sc := camera_rig.focus_point(e)
		var t := (sc - from).dot(dir)
		if t < 1.0:
			continue
		var perp := (sc - (from + dir * t)).length()
		var allowed := (sc.y - e.global_position.y) + t * 0.07
		var score := perp / allowed
		if score < best_score:
			best_score = score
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
	var horse_near: Node3D = null
	if best == null and not dead and not is_mounted() and not _boss_active():
		horse_near = _nearby_horse()
	if best != null:
		text = String(best.call("get_interact_text")) if best.has_method("get_interact_text") else "Interactuar"
	elif horse_near != null:
		text = "Montar a Ceniza"
	elif is_mounted():
		text = "Bajar del caballo"
	if text != _prompt_text:
		_prompt_text = text
		Events.interact_prompt.emit(text)
	if state == S.NORMAL and Input.is_action_just_pressed("interact"):
		if best != null:
			best.call("interact", self)
		elif is_mounted():
			_horse_cd = 0.0
			_dismount()
		elif horse_near != null and _horse_cd <= 0.0:
			_horse_cd = 0.5
			horse_near.call("mount", self)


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
	if is_mounted() and info.amount >= health.max_health * HEAVY_HIT_FRACTION:
		_dismount(true)
		Events.subtitle.emit("", "El golpe te tira de la silla.", 2.0)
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


func _die(info: DamageInfo) -> void:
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
	if is_mounted():
		_dismount(true)
	_set_low_hp(false)
	_death_t = 0.0
	_launch_hat(info.knockback)
	var push := info.knockback
	push.y = 0.0
	velocity += push.limit_length(5.0) * 0.8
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
	# Tambor (gira y se abre al recargar)
	_cyl = MeshKit.joint("Cylinder", Vector3(0.0, 0.0, 0.05), _gun)
	MeshKit.cylinder(0.06, 0.06, 0.11, Color("b8bcc4"), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _cyl, 8)
	for ci in 6:
		var ca := float(ci) * TAU / 6.0
		MeshKit.sphere(0.014, Palette.GOLD, Vector3(sin(ca) * 0.052, cos(ca) * 0.052, 0.058), _cyl, 4)
	# Estela del machete
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.name = "SlashTrail"
	_trail.mesh = _trail_mesh
	_trail.top_level = false
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tmat.vertex_color_use_as_albedo = true
	_trail.material_override = tmat
	_trail.visible = false
	add_child(_trail)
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
	var mounted := is_mounted()
	var leg_zl := 0.0
	var leg_zr := 0.0
	var gun_tilt := 0.0
	var cyl_out := 0.0
	if state != S.ATTACK and state != S.ROLL and state != S.DEAD and not mounted:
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
				if hspeed > 2.5:
					Fx.spawn(&"step_dust", global_position, Vector3.UP, 1.0 if _sprinting else 0.6)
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
			# 1) Se arrodilla y cabecea; 2) se desploma hacia atrás con un pequeño rebote.
			var kp := clampf(_death_t / 0.5, 0.0, 1.0)
			var fp := clampf((_death_t - 0.45) / 0.55, 0.0, 1.0)
			var fall := fp * fp
			var bounce := sin(clampf((_death_t - 1.0) / 0.25, 0.0, 1.0) * PI) * 0.05
			_pivot.rotation.x = lerpf(0.25 * kp, -PI * 0.5, fall)
			_pivot.rotation.z = 0.25 * fall
			_pivot.position.y = lerpf(lerpf(0.9, 0.52, kp), 0.2, fall) + bounce
			leg_l = lerpf(-1.3, -0.2, fall)
			leg_r = lerpf(0.7, 0.2, fall)
			arm_l = Vector3(lerpf(-0.2, -0.3, fall), 0.0, lerpf(-0.3, -1.1, fall))
			arm_r = Vector3(lerpf(-0.2, -0.2, fall), 0.0, lerpf(0.3, 1.2, fall))
			head.x = lerpf(0.6, -0.5, fall)
			torso.x = 0.2 * (1.0 - fall)
	if mounted and state != S.DEAD:
		leg_l = -0.65
		leg_r = -0.65
		leg_zl = 0.32
		leg_zr = -0.32
		arm_r = Vector3(-0.8, 0.0, 0.15)
		arm_l = Vector3(-0.8, 0.0, -0.15)
		lean = clampf(float(_mounted.get("speed")) / 14.0, 0.0, 1.0) * 0.32
		bob = 0.0
		if state == S.HURT:
			lean = -0.4
	if state != S.ROLL and state != S.DEAD:
		if _aim_pose_t > 0.0 and state != S.DRINK and state != S.ATTACK:
			arm_l = Vector3(-1.5 - _recoil * 0.35, 0.0, 0.0)
		elif _reload_t >= 0.0 and state == S.NORMAL:
			# Recarga: levanta el revólver, abre el tambor, lo agita, lo gira y lo cierra.
			var rp := clampf(_reload_t / RELOAD_TIME, 0.0, 1.0)
			cyl_out = smoothstep(0.12, 0.26, rp) * (1.0 - smoothstep(0.8, 0.9, rp))
			arm_l = Vector3(-1.05 + sin(rp * 38.0) * 0.07 * cyl_out, 0.0, 0.2)
			gun_tilt = -0.9 * smoothstep(0.05, 0.25, rp)
			if rp > 0.88:
				gun_tilt = lerpf(-0.9, 0.0, (rp - 0.88) / 0.12)
			head.x = 0.35
			if rp > 0.55 and rp < 0.9:
				_cyl_spin += delta * 28.0
		if _hurt_t > 0.0:
			lean = -0.45 * (_hurt_t / 0.3)
		_pivot.rotation.x = lerpf(wrapf(_pivot.rotation.x, -PI, PI), lean, k)
		_pivot.rotation.z = lerpf(_pivot.rotation.z, 0.0, k)
		_pivot.position.y = 0.9 + bob
	_gun.rotation.x = lerpf(_gun.rotation.x, gun_tilt, k)
	_cyl.position.x = lerpf(_cyl.position.x, 0.075 * cyl_out, k)
	_cyl.rotation.z = _cyl_spin
	_cyl.rotation.y = lerpf(_cyl.rotation.y, -0.5 * cyl_out, k)
	_leg_l.rotation.z = lerpf(_leg_l.rotation.z, leg_zl, k)
	_leg_r.rotation.z = lerpf(_leg_r.rotation.z, leg_zr, k)
	_update_trail()
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, leg_l, k)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, leg_r, k)
	_arm_l.rotation = _arm_l.rotation.lerp(arm_l, k)
	_arm_r.rotation = _arm_r.rotation.lerp(arm_r, k)
	_torso.rotation = _torso.rotation.lerp(torso, k)
	_head.rotation = _head.rotation.lerp(head, k)
	_gun.visible = gun_visible
	_bottle.visible = bottle_visible


# ---------------------------------------------------------------- estela del machete
func _trail_point(kind: int, a: float, r: float) -> Vector3:
	if kind == 2:
		return Vector3(0.0, 0.9 + r * cos(a) * 0.9, 0.2 + r * sin(a))
	return Vector3(sin(a) * r, 1.0, cos(a) * r)


func _update_trail() -> void:
	if _trail == null:
		return
	var span := 0.28
	var t := state_time - (ATK_HIT[_cur_atk] - 0.07) if state == S.ATTACK else -1.0
	if t < 0.0 or t > span + 0.1:
		if _trail.visible:
			_trail.visible = false
			_trail_mesh.clear_surfaces()
		return
	var heavy := _cur_atk == 2
	var p := clampf(t / span, 0.0, 1.0)
	var a0 := 1.2
	var a1 := -1.2
	if _cur_atk == 1:
		a0 = -1.2
		a1 = 1.2
	elif heavy:
		a0 = -0.5
		a1 = 1.9
	var head_a := lerpf(a0, a1, 1.0 - (1.0 - p) * (1.0 - p))
	var tail_a := lerpf(a0, head_a, clampf((p - 0.35) / 0.65, 0.0, 1.0) * 0.92)
	var fade := 1.0 - smoothstep(0.55, 1.0, (t - 0.02) / (span + 0.08))
	var col := Color(1.0, 0.72, 0.35) if heavy else Color(0.95, 0.95, 1.0)
	var r_in := 0.55 if heavy else 0.8
	var r_out := 1.9 if heavy else 2.2
	_trail.visible = true
	_trail_mesh.clear_surfaces()
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := 14
	for i in n + 1:
		var f := float(i) / float(n)
		var a := lerpf(tail_a, head_a, f)
		var alpha := pow(f, 1.7) * fade
		_trail_mesh.surface_set_color(Color(col.r, col.g, col.b, alpha * 0.15))
		_trail_mesh.surface_add_vertex(_trail_point(_cur_atk, a, r_in))
		_trail_mesh.surface_set_color(Color(col.r, col.g, col.b, alpha * 0.9))
		_trail_mesh.surface_add_vertex(_trail_point(_cur_atk, a, r_out))
	_trail_mesh.surface_end()


# ---------------------------------------------------------------- vida baja
func _set_low_hp(on: bool) -> void:
	if on == _low_hp:
		return
	_low_hp = on
	_heart_t = 0.0
	if Events.has_signal(&"player_low_health"):
		Events.emit_signal(&"player_low_health", on)


func _tick_heartbeat(delta: float) -> void:
	var ratio := health.current / maxf(health.max_health, 1.0)
	_set_low_hp(ratio < LOW_HEALTH and ratio > 0.0)
	if not _low_hp:
		return
	_heart_t -= delta
	if _heart_t > 0.0:
		return
	_heart_t = lerpf(0.55, 1.1, clampf(ratio / LOW_HEALTH, 0.0, 1.0))
	if _heart != null:
		_heart.pitch_scale = randf_range(0.95, 1.05)
		_heart.play()
	if camera_rig != null:
		camera_rig.pulse(1.0 - ratio / LOW_HEALTH * 0.5)


## Latido "lub-dub" sintetizado (graves, sin recursos externos).
func _make_heartbeat() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.6)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(rate)
		var v := 0.0
		v += sin(TAU * 52.0 * t) * exp(-t * 26.0)
		var t2 := t - 0.2
		if t2 > 0.0:
			v += sin(TAU * 44.0 * t2) * exp(-t2 * 24.0) * 0.75
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 28000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


# ---------------------------------------------------------------- sombrero rodante
func _launch_hat(knock: Vector3) -> void:
	if _hat == null or _hat_off or get_parent() == null:
		return
	_hat.reparent(get_parent(), true)
	_hat_off = true
	_hat_phase = 0
	_hat_t = 0.0
	_hat_floor = global_position.y
	var dir := Vector3(knock.x, 0.0, knock.z)
	if dir.length() < 0.1:
		dir = -_facing()
	dir = dir.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
	_hat_vel = dir * randf_range(3.0, 4.2) + Vector3.UP * 4.5
	_hat_heading = atan2(dir.x, dir.z)
	_hat_spin = randf_range(-8.0, 8.0)


func _tick_hat(delta: float) -> void:
	if not _hat_off or not is_instance_valid(_hat):
		return
	_hat_t += delta
	var gy := _hat_floor
	match _hat_phase:
		0:
			_hat.global_position += _hat_vel * delta
			_hat_vel.y -= 22.0 * delta
			_hat.rotate_object_local(Vector3.UP, _hat_spin * delta)
			_hat.rotate_object_local(Vector3.RIGHT, 5.0 * delta)
			if _hat_vel.y < 0.0 and _hat.global_position.y <= gy + 0.5:
				_hat_phase = 1
				_hat_t = 0.0
				_hat_speed = clampf(Vector2(_hat_vel.x, _hat_vel.z).length(), 2.5, 5.0)
				_hat_spin = 0.0
		1:
			var f := clampf(_hat_t / 1.3, 0.0, 1.0)
			var sp := _hat_speed * pow(1.0 - f, 1.5)
			var fwd := Vector3(sin(_hat_heading), 0.0, cos(_hat_heading))
			var pos := _hat.global_position + fwd * sp * delta
			pos.y = gy + 0.5
			_hat_spin += sp / 0.5 * delta
			_hat.global_transform = Transform3D(Basis(Vector3.UP, _hat_heading) * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, _hat_spin), pos)
			if f >= 1.0:
				_hat_phase = 2
				_hat_t = 0.0
		2:
			var tilt := (PI * 0.5) * exp(-5.0 * _hat_t) * absf(cos(16.0 * _hat_t))
			var pos := _hat.global_position
			pos.y = gy + 0.04 + 0.46 * sin(tilt)
			_hat.global_transform = Transform3D(Basis(Vector3.UP, _hat_heading) * Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, _hat_spin), pos)
			if _hat_t > 1.2:
				_hat_phase = 3
