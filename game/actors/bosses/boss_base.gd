class_name BossBase
extends EnemyBase
## Base común de los jefes: inicio del combate, fases, ataques secuenciales con espera cancelable,
## utilidades de telegrafiado y secuencia de muerte (colapso + disolución).
## Las subclases implementan _build_model, _pick_attack, _run_attack (corrutina), _idle_move y _animate.

signal physics_tick

@export var music_track: String = "boss_sheriff"
## Radio (m) alrededor de la posición inicial del que el jefe nunca sale (0 = sin límite).
@export var arena_radius: float = 0.0

var fight_started: bool = false
var phase: int = 1
var death_fx_scale: float = 2.0
var _busy: bool = false
var _token: int = 0
var _cooldown: float = 1.5
var _move_vel: Vector3 = Vector3.ZERO
var _last_attack: StringName = &""
var _body_shape: CollisionShape3D
var arena_interval: float = 6.5   # segundos entre brasas del suelo en fase 2 (0 = desactivado)
var _arena_t: float = 4.0
var _slowed: bool = false
var _minions: Array[Node] = []


func _init() -> void:
	is_boss = true


func _ready() -> void:
	is_boss = true
	var m := get_node_or_null(model_path) as Node3D
	if m == null:
		m = Node3D.new()
		m.name = "Model"
		add_child(m)
	_build_model(m)
	_body_shape = CollisionShape3D.new()
	_body_shape.name = "BodyShape"
	_body_shape.shape = _make_body_shape()
	_body_shape.position.y = _body_shape_y()
	add_child(_body_shape)
	super._ready()


# ---------------------------------------------------------------- a sobrescribir
func _build_model(_m: Node3D) -> void:
	pass

func _make_body_shape() -> Shape3D:
	var c := CapsuleShape3D.new()
	c.radius = hurtbox_radius
	c.height = hurtbox_height
	return c

func _body_shape_y() -> float:
	return hurtbox_height * 0.5

func _pick_attack() -> StringName:
	return &""

func _run_attack(_a: StringName) -> void:
	pass

func _idle_move(_delta: float) -> void:
	pass

func _animate(_delta: float) -> void:
	pass

func _on_phase2() -> void:
	pass

func _next_cooldown() -> float:
	return 1.2

## Vuelve a la pose neutra (se llama al terminar o interrumpir un ataque).
func _reset_pose() -> void:
	pass


# ---------------------------------------------------------------- combate
func start_fight() -> void:
	if fight_started or dead:
		return
	fight_started = true
	aggro = true
	Events.boss_started.emit(self, boss_id, Registry.BOSS_NAMES.get(boss_id, display_name))
	Events.boss_health_changed.emit(boss_id, health.current, health.max_health)
	Audio.play_music(music_track)
	Audio.play(&"boss_roar", global_position)
	_cooldown = 2.0
	_intro_moment()


## Momento de presentación: tarjeta con el nombre, temblor, polvo y rugido.
func _intro_moment() -> void:
	Events.message.emit(String(Registry.BOSS_NAMES.get(boss_id, display_name)).to_upper(), 2.4)
	Game.shake(0.7, 0.8)
	Fx.spawn(&"dust", global_position, Vector3.UP, 2.5)
	Fx.spawn(&"smoke", global_position + Vector3.UP * 0.5, Vector3.UP, 2.0)
	_brief_slow(0.3, 0.45)


## Cámara lenta breve (el tiempo real no se ve afectado por el propio time_scale).
func _brief_slow(scale: float, real_secs: float) -> void:
	if _slowed:
		return
	_slowed = true
	Game.set_slow_motion(scale)
	await get_tree().create_timer(real_secs, true, false, true).timeout
	_slowed = false
	Game.reset_time_scale()


func _exit_tree() -> void:
	if _slowed:
		_slowed = false
		Game.reset_time_scale()


func take_damage(info: DamageInfo) -> bool:
	if not fight_started and not dead:
		start_fight()
	return super.take_damage(info)


func _can_see_target() -> bool:
	return false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not dead:
		_keep_in_arena()
		_animate(delta)
	physics_tick.emit()


## Nunca sale de su arena (embestidas, retroceso, empujones).
func _keep_in_arena() -> void:
	if arena_radius <= 0.0:
		return
	var p := BossUtil.clamp_to_radius(global_position, home_position, arena_radius)
	if p != global_position:
		global_position = p
		_move_vel = Vector3.ZERO


func _ai(delta: float) -> void:
	if not fight_started or dead or not is_target_valid():
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		return
	_arena_tick(delta)
	if _busy:
		velocity.x = _move_vel.x
		velocity.z = _move_vel.z
		return
	velocity.x = 0.0
	velocity.z = 0.0
	_cooldown -= delta
	_idle_move(delta)
	if _cooldown <= 0.0:
		_start_attack(_pick_attack())


func _arena_enabled() -> bool:
	return phase >= 2 and arena_interval > 0.0


## Peligro de arena en fase 2: brasas que caen cerca del jugador, siempre con telegrafiado de 1.1 s.
func _arena_tick(delta: float) -> void:
	if not _arena_enabled():
		return
	_arena_t -= delta
	if _arena_t > 0.0:
		return
	_arena_t = arena_interval * randf_range(0.8, 1.2)
	var pos := target.global_position + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * randf_range(1.5, 4.5)
	pos.y = target.global_position.y
	BossUtil.decal_circle(fx_root(), pos, 2.2, 1.1, Color(1.0, 0.45, 0.1))
	var ember := MeshKit.sphere(0.35, Palette.FIRE, Vector3.ZERO, null, 8)
	BossUtil.glow(ember, Palette.FIRE, 3.5)
	lob(pos + Vector3(1.5, 16.0, -1.5), pos, 1.1, ember, Callable(), 0.0)
	await get_tree().create_timer(1.1, false).timeout
	if dead or not is_inside_tree():
		return
	Fx.spawn(&"explosion", pos, Vector3.UP, 1.0)
	Game.shake(0.25, 0.15)
	if is_target_valid() and BossUtil.in_circle(target.global_position, pos, 2.2):
		BossUtil.damage_player(self, 12.0, &"fire", 6.0, 15.0, false, pos)
	spawn_zone(pos, 2.0, 3.5, 6.0)


func _start_attack(a: StringName) -> void:
	_busy = true
	_move_vel = Vector3.ZERO
	_last_attack = a
	_token += 1
	var tok := _token
	await _run_attack(a)
	if tok == _token and not dead:
		_busy = false
		_move_vel = Vector3.ZERO
		_cooldown = _next_cooldown()
		_reset_pose()


## Espera "t" segundos de juego (opcionalmente girando hacia el jugador). Devuelve false si el ataque fue interrumpido.
func _wait(t: float, track: float = 0.0) -> bool:
	var tok := _token
	var left := t
	while left > 0.0:
		await physics_tick
		if tok != _token or dead:
			return false
		var dt := get_physics_process_delta_time()
		left -= dt
		if track > 0.0 and is_target_valid():
			face_direction(direction_to_target(), dt, track)
	return tok == _token and not dead


func _frame() -> bool:
	var tok := _token
	await physics_tick
	return tok == _token and not dead


func _sleep(t: float) -> void:
	var tw := create_tween()
	tw.tween_interval(t)
	await tw.finished


func _choose(pool: Array) -> StringName:
	var opts: Array = pool.filter(func(x: Variant) -> bool: return x != _last_attack)
	if opts.is_empty():
		opts = pool
	return StringName(opts.pick_random())


func _on_staggered() -> void:
	_token += 1
	_busy = false
	_move_vel = Vector3.ZERO
	_cooldown = 0.9
	_reset_pose()


func _on_hurt(_info: DamageInfo) -> void:
	_check_phase()


func _check_phase() -> void:
	if phase == 1 and health.ratio() <= 0.5:
		phase = 2
		Events.boss_phase_changed.emit(boss_id, 2)
		_token += 1
		_busy = false
		_move_vel = Vector3.ZERO
		_cooldown = 0.6
		_arena_t = 3.5
		_reset_pose()
		_phase2_moment()
		_on_phase2()


func _phase2_moment() -> void:
	Events.message.emit("SE ENFURECE", 1.6)
	Audio.play(&"boss_roar", global_position)
	Fx.spawn(&"explosion", global_position + Vector3.UP * 1.5, Vector3.UP, 2.0)
	Fx.spawn(&"dust", global_position, Vector3.UP, 3.0)
	Game.shake(0.9, 0.7)
	_brief_slow(0.25, 0.5)


func shoot_bullet(from: Vector3, dir: Vector3, dmg: float, rng: float = 40.0) -> void:
	var info := DamageInfo.make(dmg * GameState.difficulty_multiplier(), self, &"bullet")
	info.poise_damage = 15.0
	var r := Combat.hitscan(self, from, dir, rng, "enemy", info)
	Fx.bullet_trail(from, r["position"], Color(1.0, 0.5, 0.3))
	Fx.spawn(&"muzzle", from, dir)
	Audio.play(&"gunshot_enemy", from)


# ---------------------------------------------------------------- invocaciones
## Registra un esbirro: no da dientes (evita granjear) y desaparece cuando muere el jefe.
func register_minion(n: Node) -> void:
	if n == null:
		return
	if "teeth_reward" in n:
		n.set("teeth_reward", 0)
	if "aggro" in n:
		n.set("aggro", true)
	_minions.append(n)


func alive_minions() -> int:
	_minions = _minions.filter(func(v: Node) -> bool: return is_instance_valid(v) and not bool(v.get("dead") if "dead" in v else false))
	return _minions.size()


func _dismiss_minions() -> void:
	for v in _minions:
		if is_instance_valid(v) and v is Node3D:
			Fx.spawn(&"curse", (v as Node3D).global_position + Vector3.UP, Vector3.UP, 1.2)
			v.queue_free()
	_minions.clear()


func fx_root() -> Node:
	var p := get_parent()
	return p if p != null else self


func right_vec() -> Vector3:
	return global_transform.basis.x.normalized()


## Lanza un objeto visual en arco y llama a on_land al caer.
func lob(from: Vector3, to: Vector3, flight: float, visual: Node3D, on_land: Callable, arc: float = 6.0) -> void:
	fx_root().add_child(visual)
	visual.global_position = from
	var tw := visual.create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * arc
		visual.global_position = p, 0.0, 1.0, flight)
	tw.tween_callback(func() -> void:
		visual.queue_free()
		if on_land.is_valid():
			on_land.call())


## Charco/grieta de fuego que daña por tick. Si crack_yaw no es NAN se dibuja como grieta alargada.
func spawn_zone(pos: Vector3, radius: float, life: float, dmg: float, crack_yaw: float = NAN) -> BossHazard:
	var z := BossHazard.new()
	z.mode = &"zone"
	z.damage = dmg
	z.radius = radius
	z.life = life
	z.source = self
	fx_root().add_child(z)
	z.global_position = Vector3(pos.x, pos.y, pos.z)
	var col := Color(1.0, 0.4, 0.08, 0.8)
	var mi: MeshInstance3D
	if is_nan(crack_yaw):
		mi = MeshKit.cylinder(radius, radius, 0.06, col, Vector3(0, 0.05, 0), Vector3.ZERO, z, 16)
	else:
		mi = MeshKit.box(Vector3(0.7, 0.06, radius * 2.4), col, Vector3(0, 0.05, 0), Vector3(0, rad_to_deg(crack_yaw), 0), z)
	mi.material_override = MeshKit.material(col, 0.9, Palette.FIRE, 1.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.spawn(&"fire", z.global_position, Vector3.UP, 1.0)
	return z


func _hurtbox_set(shape: Shape3D, y: float) -> void:
	var cs := hurtbox.get_child(0) as CollisionShape3D
	cs.shape = shape
	cs.position.y = y


# ---------------------------------------------------------------- muerte
func _on_death(_info: DamageInfo) -> void:
	_token += 1
	_busy = false
	_move_vel = Vector3.ZERO
	get_tree().call_group("boss_hazard", "queue_free")
	_reset_pose()
	_dismiss_minions()
	Events.message.emit("%s\nHA CAÍDO" % _defeat_name(), 3.5)
	_slowed = false
	_brief_slow(0.2, 1.4)
	_death_sequence()


func _defeat_name() -> String:
	return String(Registry.BOSS_NAMES.get(boss_id, display_name)).to_upper()


## Colapso dramático + disolución, luego queue_free. Las subclases pueden extender con _death_tail.
func _death_sequence() -> void:
	Audio.play(&"boss_roar", global_position)
	Fx.spawn(&"boss_death", global_position + Vector3.UP * 1.5, Vector3.UP, death_fx_scale)
	Game.shake(1.0, 1.4)
	var tw := create_tween()
	if model != null:
		var y0 := model.position.y
		tw.tween_property(model, "rotation_degrees:z", 75.0, 1.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(model, "position:y", y0 - 0.6, 1.5)
		tw.tween_callback(func() -> void:
			Fx.spawn(&"dust", global_position + Vector3.UP * 0.5, Vector3.UP, 3.0)
			Fx.spawn(&"smoke", global_position + Vector3.UP * 1.0, Vector3.UP, 3.0)
			Game.shake(0.8, 0.6))
		tw.tween_property(model, "scale", Vector3.ONE * 0.02, 1.5).set_ease(Tween.EASE_IN)
	else:
		tw.tween_interval(3.0)
	_death_tail(tw)
	tw.tween_callback(queue_free)


func _death_tail(_tw: Tween) -> void:
	pass
