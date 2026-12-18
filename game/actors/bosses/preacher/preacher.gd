class_name Preacher
extends BossBase
## El Predicador del Sol Negro. F1 (1300 vida): teletransportes en polvo, columnas de fuego negro, buitres, golpe de Biblia.
## Al "morir" la F1 NO se derrota: se funde con el sol negro y se alza el Bisonte del Fin (misma entidad, escala 6x, 2200 vida).
## F2: estampidas de bisontes fantasma, rayo del sol negro que barre la arena, embestida que deja grietas de fuego.
## Solo la muerte del bisonte emite boss_defeated; después Game.win() a los 4 s.

const PURPLE := Color(0.6, 0.2, 1.0)
const BISON_HEALTH := 1800.0
const BISON_SCALE := 6.0
const BISON_Z := 1.1        # el centro del bisonte va algo adelantado respecto al origen (la cabeza)

var _man: Node3D
var _bison: Node3D
var _parts: Dictionary = {}
var _arm_r: Node3D
var _arm_l: Node3D
var _legs: Array = []
var _cast: float = 0.0
var _cast_t: float = 0.0
var _head: Node3D
var _sun: Node3D
var _head_t: float = 0.0
var _rear_t: float = 0.0
var _sun_charge: float = 1.0
var _t: float = 0.0
var _walk: float = 0.0
var _transforming: bool = false
var _vulture_casts: int = 0
var _core: Node3D
var _horn: Node3D
var _halo: Node3D
var _book_fire: MeshInstance3D
var _hand_glow: MeshInstance3D
var _tails: Array[Node3D] = []
var _fx_t: float = 0.0
var _step_prev: float = 0.0
var _won: bool = false
## Qué hacer 4 s después de matar al Bisonte (los tests lo sustituyen para no cambiar de escena).
var win_callback: Callable = Game.win


func _init() -> void:
	is_boss = true
	boss_id = "preacher"
	display_name = "El Predicador del Sol Negro"
	max_health = 1100.0
	teeth_reward = 3000
	max_poise = 140.0
	stagger_time = 1.2
	move_speed = 2.8
	turn_speed = 6.0
	hurtbox_radius = 0.6
	hurtbox_height = 3.2
	knockback_resistance = 0.8
	music_track = "boss_final"
	death_fx_scale = 6.0
	arena_radius = 15.0


func _build_model(m: Node3D) -> void:
	_man = Node3D.new()
	_man.name = "Man"
	m.add_child(_man)
	var black := Color("111012")
	var purple := Color("3a1450")
	var legs := MeshKit.joint("Legs", Vector3(0, 1.3, 0), _man)
	MeshKit.box(Vector3(0.28, 1.3, 0.3), black, Vector3(-0.18, -0.65, 0), Vector3.ZERO, legs)
	MeshKit.box(Vector3(0.28, 1.3, 0.3), black, Vector3(0.18, -0.65, 0), Vector3.ZERO, legs)
	MeshKit.cylinder(0.42, 0.75, 1.5, black, Vector3(0, 1.15, 0), Vector3.ZERO, _man, 12)   # levita larga
	# bajo de la sotana hecho jirones
	for k in 10:
		var a := TAU * float(k) / 10.0
		MeshKit.prism(Vector3(0.28, 0.45, 0.06), black, Vector3(sin(a) * 0.72, 0.28, cos(a) * 0.72), Vector3(180, rad_to_deg(a), 0), _man)
	# faldones que ondean detrás
	for sx in [-1.0, 1.0]:
		var t := MeshKit.joint("Tail", Vector3(sx * 0.25, 1.75, -0.3), _man)
		MeshKit.box(Vector3(0.4, 1.5, 0.06), black, Vector3(0, -0.75, -0.05), Vector3.ZERO, t)
		MeshKit.prism(Vector3(0.4, 0.4, 0.06), black, Vector3(0, -1.65, -0.05), Vector3(180, 0, 0), t)
		_tails.append(t)
	MeshKit.box(Vector3(0.85, 0.9, 0.5), black, Vector3(0, 2.0, 0), Vector3.ZERO, _man)
	# estola morada con cruces invertidas y rosario de dientes
	for sx in [-1.0, 1.0]:
		MeshKit.box(Vector3(0.14, 1.5, 0.04), purple, Vector3(sx * 0.16, 1.6, 0.27), Vector3.ZERO, _man)
		MeshKit.box(Vector3(0.1, 0.03, 0.05), Palette.GOLD, Vector3(sx * 0.16, 1.2, 0.3), Vector3.ZERO, _man)
		MeshKit.box(Vector3(0.03, 0.16, 0.05), Palette.GOLD, Vector3(sx * 0.16, 1.17, 0.3), Vector3.ZERO, _man)
	for k in 9:
		var a := lerpf(-1.1, 1.1, float(k) / 8.0)
		MeshKit.box(Vector3(0.05, 0.07, 0.05), Palette.BONE, Vector3(sin(a) * 0.32, 2.38 - cos(a) * 0.5 + 0.4, 0.27), Vector3.ZERO, _man)
	MeshKit.box(Vector3(0.34, 0.12, 0.34), Palette.BONE, Vector3(0, 2.5, 0.03), Vector3.ZERO, _man)
	# cráneo con mandíbula y ojos verdes
	MeshKit.sphere(0.27, Palette.BONE, Vector3(0, 2.74, 0), _man, 12)
	MeshKit.box(Vector3(0.24, 0.12, 0.2), Palette.BONE, Vector3(0, 2.55, 0.08), Vector3(12, 0, 0), _man)
	for s in [-1.0, 1.0]:
		MeshKit.box(Vector3(0.1, 0.08, 0.05), Palette.BLACK, Vector3(s * 0.1, 2.76, 0.23), Vector3.ZERO, _man)
		BossUtil.glow(MeshKit.sphere(0.045, Palette.CURSE, Vector3(s * 0.1, 2.76, 0.25), _man, 6), Palette.CURSE, 4.0)
	MeshKit.cylinder(0.64, 0.64, 0.04, black, Vector3(0, 2.97, 0), Vector3.ZERO, _man, 14)
	MeshKit.cylinder(0.28, 0.32, 0.42, black, Vector3(0, 3.18, 0), Vector3.ZERO, _man, 12)
	# aureola de sol negro tras la cabeza (gira)
	_halo = MeshKit.joint("Halo", Vector3(0, 2.85, -0.35), _man)
	MeshKit.cylinder(0.42, 0.42, 0.03, Color("050405"), Vector3.ZERO, Vector3(90, 0, 0), _halo, 20)
	BossUtil.glow(MeshKit.cylinder(0.55, 0.55, 0.02, Palette.CURSE, Vector3(0, 0, -0.02), Vector3(90, 0, 0), _halo, 24), Palette.CURSE, 2.5)
	for k in 10:
		var a := TAU * float(k) / 10.0
		BossUtil.glow(MeshKit.prism(Vector3(0.07, 0.28, 0.02), Palette.CURSE, Vector3(sin(a) * 0.7, cos(a) * 0.7, -0.03), Vector3(0, 0, -rad_to_deg(a)), _halo), Palette.CURSE, 2.0)
	_arm_r = MeshKit.joint("ArmR", Vector3(0.52, 2.35, 0), _man)
	_arm_l = MeshKit.joint("ArmL", Vector3(-0.52, 2.35, 0), _man)
	for arm in [_arm_r, _arm_l]:
		MeshKit.box(Vector3(0.18, 1.0, 0.2), black, Vector3(0, -0.5, 0), Vector3.ZERO, arm)
		MeshKit.prism(Vector3(0.3, 0.3, 0.26), black, Vector3(0, -0.92, 0), Vector3(180, 0, 0), arm)   # manga acampanada
		MeshKit.sphere(0.1, Palette.BONE, Vector3(0, -1.08, 0), arm, 6)
		for f in 3:
			MeshKit.box(Vector3(0.025, 0.2, 0.025), Palette.BONE, Vector3(-0.05 + f * 0.05, -1.22, 0.02), Vector3.ZERO, arm)
	# mano derecha: brillo maldito al conjurar
	_hand_glow = MeshKit.sphere(0.2, Color(0.72, 1.0, 0.35, 0.8), Vector3(0, -1.15, 0.05), _arm_r, 8)
	_hand_glow.material_override = BossUtil.add_mat(Color(0.72, 1.0, 0.35, 0.8))
	_hand_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand_glow.scale = Vector3.ONE * 0.01
	# Biblia en llamas (mano izquierda)
	MeshKit.box(Vector3(0.45, 0.1, 0.34), Palette.WOOD_DARK, Vector3(0, -1.1, 0.25), Vector3(-10, 0, 0), _arm_l)
	MeshKit.box(Vector3(0.4, 0.06, 0.3), Palette.BONE.darkened(0.2), Vector3(0, -1.04, 0.25), Vector3(-10, 0, 0), _arm_l)
	MeshKit.box(Vector3(0.03, 0.02, 0.2), Palette.GOLD, Vector3(0, -1.0, 0.25), Vector3(-10, 0, 0), _arm_l)
	_book_fire = BossUtil.glow(MeshKit.prism(Vector3(0.42, 0.7, 0.42), Palette.FIRE, Vector3(0, -0.65, 0.25), Vector3.ZERO, _arm_l), Palette.FIRE, 3.0)
	BossUtil.glow(MeshKit.prism(Vector3(0.25, 0.45, 0.25), Color(1.0, 0.95, 0.6), Vector3(0, -0.78, 0.25), Vector3(0, 45, 0), _arm_l), Color(1.0, 0.95, 0.6), 4.0)
	var fl := OmniLight3D.new()
	fl.position = Vector3(0, -0.6, 0.25)
	fl.light_color = Color("ff9a3a")
	fl.light_energy = 1.5
	fl.omni_range = 7.0
	_arm_l.add_child(fl)
	# forma del bisonte (oculta hasta la transformación)
	_parts = BisonModel.build(m, false)
	_bison = _parts["root"] as Node3D
	_head = _parts["head"] as Node3D
	_sun = _parts["sun"] as Node3D
	_core = _parts["core"] as Node3D
	_horn = _parts["horn"] as Node3D
	_legs = _parts["legs"]
	_bison.scale = Vector3.ONE * BISON_SCALE
	_bison.visible = false


func _animate(delta: float) -> void:
	_t += delta
	var sp := Vector2(velocity.x, velocity.z).length()
	_walk += delta * sp * (0.55 if phase >= 2 else 2.0)
	if phase < 2 or _transforming and not _bison.visible:
		_cast = lerpf(_cast, _cast_t, clampf(10.0 * delta, 0.0, 1.0))
		_man.position.y = 0.15 + sin(_t * 2.0) * 0.12
		_man.rotation.x = 0.08 * clampf(sp / 3.0, 0.0, 1.0)
		_arm_r.rotation.x = -_cast * 2.4
		_arm_r.rotation.z = 0.1 + _cast * 0.3
		_arm_l.rotation.x = -_cast * 1.2 - 0.25 + sin(_t * 1.3) * 0.05
		_halo.rotation.z += delta * (0.6 + _cast * 4.0)
		_hand_glow.scale = Vector3.ONE * maxf(0.01, _cast * (1.0 + 0.2 * sin(_t * 20.0)))
		_book_fire.scale = Vector3(1.0, 1.0 + 0.25 * sin(_t * 13.0) + 0.15 * sin(_t * 31.0), 1.0)
		for i in _tails.size():
			_tails[i].rotation.x = 0.25 + 0.35 * clampf(sp / 3.0, 0.0, 1.0) + sin(_t * 3.0 + float(i) * 1.7) * 0.12
		_fx_t -= delta
		if _fx_t <= 0.0:
			_fx_t = 0.35
			Fx.spawn(&"step_dust", global_position, Vector3.UP, 0.8)
		return
	# bisonte: paso pesado (cada pisada levanta polvo y hace temblar), cabeza, encabritarse, sol palpitante
	var amp := clampf(sp / 5.0, 0.0, 1.0) * 0.45
	for i in _legs.size():
		(_legs[i] as Node3D).rotation.x = sin(_walk + (PI if i % 2 == 0 else 0.0)) * amp
	var step := sin(_walk * 2.0)
	if amp > 0.1 and _step_prev < 0.0 and step >= 0.0:
		Fx.spawn(&"dust", global_position + forward() * 2.5, Vector3.UP, 2.0)
		Game.shake(0.25, 0.12)
	_step_prev = step
	_head.rotation.x = lerpf(_head.rotation.x, _head_t * 0.7 + sin(_t * 1.1) * 0.04, clampf(6.0 * delta, 0.0, 1.0))
	_head.rotation.z = sin(_t * 0.7) * 0.05
	_bison.rotation.x = lerpf(_bison.rotation.x, -_rear_t * 0.32, clampf(5.0 * delta, 0.0, 1.0))
	_bison.position.y = sin(_t * 1.6) * 0.08
	if _sun != null:
		_sun.scale = Vector3.ONE * (_sun_charge + 0.06 * sin(_t * 5.0))
		_sun.rotation.z += delta * (0.5 + (_sun_charge - 1.0) * 6.0)
	if _core != null:
		_core.scale = Vector3.ONE * (1.0 + 0.12 * sin(_t * 4.0) + (_sun_charge - 1.0) * 0.6)
	_fx_t -= delta
	if _fx_t <= 0.0:
		_fx_t = 0.3
		if _horn != null:
			Fx.spawn(&"fire", _horn.global_position, Vector3.UP, 1.6)
		if randf() < 0.35:
			Fx.spawn(&"smoke", _head.to_global(Vector3(0, -0.25, 0.72)), Vector3.UP, 1.8)


func _idle_move(delta: float) -> void:
	if _transforming:
		return
	face_direction(direction_to_target(), delta)
	var keep := 5.0 if phase < 2 else 10.0
	if distance_to_target() > keep:
		var dir := direction_to_target()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed


func _next_cooldown() -> float:
	return randf_range(0.9, 1.5) if phase < 2 else randf_range(1.0, 1.6)


func _arena_enabled() -> bool:
	return phase >= 2 and not _transforming


func _defeat_name() -> String:
	return "EL BISONTE DEL FIN"


func _check_phase() -> void:
	pass   # las fases del Predicador las gestiona _die


func _pick_attack() -> StringName:
	if phase < 2:
		var pool: Array = [&"columns", &"columns", &"teleport", &"teleport"]
		# como mucho 3 invocaciones por combate y nunca más de 2 buitres vivos
		if _vulture_casts < 3 and alive_minions() < 2:
			pool.append(&"vultures")
		if distance_to_target() < 4.5:
			pool.append_array([&"smite", &"smite", &"smite"])
		return _choose(pool)
	var pool2: Array = [&"stampede", &"beam", &"charge"]
	if distance_to_target() < 10.0:
		pool2.append_array([&"slam", &"slam", &"slam"])
	return _choose(pool2)


func _run_attack(a: StringName) -> void:
	match a:
		&"columns": await _atk_columns()
		&"teleport": await _atk_teleport()
		&"vultures": await _atk_vultures()
		&"smite": await _atk_smite()
		&"stampede": await _atk_stampede()
		&"beam": await _atk_beam()
		&"charge": await _atk_charge()
		&"slam": await _atk_slam()


func _on_staggered() -> void:
	if _transforming:
		return
	super._on_staggered()


func _reset_pose() -> void:
	_cast_t = 0.0
	_head_t = 0.0
	_rear_t = 0.0


# ---------------------------------------------------------------- Fase 1
func _atk_teleport() -> void:
	Fx.spawn(&"curse", global_position + Vector3.UP, Vector3.UP, 2.0)
	Fx.spawn(&"dust", global_position, Vector3.UP, 1.5)
	Audio.play(&"preacher_chant", global_position)
	hurtbox.set_deferred("monitorable", false)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3.ONE * 0.02, 0.25)
	if not await _wait(0.35):
		# interrumpido (p. ej. transformación): parar el encogido para que no se quede invisible
		tw.kill()
		hurtbox.set_deferred("monitorable", true)
		model.scale = Vector3.ONE
		return
	var tp := global_position
	if is_target_valid():
		var a := randf() * TAU
		tp = target.global_position + Vector3(sin(a), 0.0, cos(a)) * randf_range(5.0, 8.0)
	var off := tp - home_position
	off.y = 0.0
	if off.length() > 15.0:
		tp = home_position + off.normalized() * 15.0
	global_position = Vector3(tp.x, global_position.y, tp.z)
	face_target_instant()
	Fx.spawn(&"curse", global_position + Vector3.UP, Vector3.UP, 2.0)
	Fx.spawn(&"dust", global_position, Vector3.UP, 1.5)
	var tw2 := create_tween()
	tw2.tween_property(model, "scale", Vector3.ONE, 0.25)
	hurtbox.set_deferred("monitorable", true)
	Audio.play(&"dust_wall", global_position)
	await _wait(0.4)
	tw2.kill()
	model.scale = Vector3.ONE


func _atk_columns() -> void:
	_cast_t = 1.0
	Audio.play(&"preacher_chant", global_position)
	Events.subtitle.emit("PREDICADOR", "¡Arded en la luz del sol negro!", 1.4)
	var base := target.global_position
	var centers: Array[Vector3] = [Vector3(base.x, 0.0, base.z)]
	for i in 4:
		var a := TAU * float(i) / 4.0 + randf() * 0.6
		var c := base + Vector3(sin(a), 0.0, cos(a)) * randf_range(3.5, 6.0)
		centers.append(Vector3(c.x, 0.0, c.z))
	for i in centers.size():
		var c := centers[i]
		var delay := 1.0 + 0.3 * float(i)
		BossUtil.decal_circle(fx_root(), c, 1.7, delay, PURPLE)
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(_erupt_column.bind(c))
	if not await _wait(1.0 + 0.3 * float(centers.size()) + 0.3):
		_cast_t = 0.0
		return
	_cast_t = 0.0
	await _wait(0.5)


func _erupt_column(c: Vector3) -> void:
	if dead or _transforming or phase >= 2:
		return
	var col := Node3D.new()
	fx_root().add_child(col)
	col.global_position = c
	MeshKit.cylinder(1.0, 1.2, 8.0, Color(0.12, 0.02, 0.18, 0.85), Vector3(0, 4, 0), Vector3.ZERO, col, 10)
	BossUtil.glow(MeshKit.cylinder(0.5, 0.7, 8.0, Color(1.0, 0.55, 0.2, 0.8), Vector3(0, 4, 0), Vector3.ZERO, col, 8), Palette.FIRE, 3.0)
	col.scale = Vector3(1.0, 0.1, 1.0)
	var tw := col.create_tween()
	tw.tween_property(col, "scale", Vector3.ONE, 0.15)
	tw.tween_property(col, "scale", Vector3(0.05, 1.0, 0.05), 0.5)
	tw.tween_callback(col.queue_free)
	Fx.spawn(&"fire", c, Vector3.UP, 2.0)
	Audio.play(&"thunder", c)
	Game.shake(0.3, 0.2)
	if is_target_valid() and BossUtil.in_circle(target.global_position, c, 1.7):
		BossUtil.damage_player(self, 24.0, &"fire", 8.0, 40.0, false, c)


func _atk_vultures() -> void:
	_cast_t = 1.0
	Audio.play(&"vulture_screech", global_position)
	Events.subtitle.emit("PREDICADOR", "Venid, hijos del carroñeo.", 1.4)
	if not await _wait(0.7):
		_cast_t = 0.0
		return
	_vulture_casts += 1
	var want := 2 - alive_minions()
	if want > 0 and ResourceLoader.exists(Registry.ENEMY_VULTURE):
		var scene := load(Registry.ENEMY_VULTURE) as PackedScene
		if scene != null:
			for side in [-1.0, 1.0]:
				if want <= 0:
					break
				var v := scene.instantiate() as Node3D
				if v == null:
					continue
				fx_root().add_child(v)
				var spot: Vector3 = global_position + right_vec() * (3.0 * side)
				spot = BossUtil.clamp_to_radius(spot, home_position, arena_radius)
				v.global_position = spot + Vector3.UP * 3.0
				register_minion(v)
				Fx.spawn(&"curse", v.global_position, Vector3.UP, 1.5)
				want -= 1
	_cast_t = 0.0
	await _wait(0.8)


func _atk_smite() -> void:
	face_target_instant()
	BossUtil.decal_fan(fx_root(), global_position, rotation.y, 3.8, 55.0, 0.6, PURPLE)
	BossUtil.glint(fx_root(), _arm_l.global_position + forward() * 0.4 + Vector3.DOWN * 0.6, Palette.FIRE, 0.7, 0.45)
	_cast_t = 0.6
	if not await _wait(0.4):
		_cast_t = 0.0
		return
	open_parry_window(0.3)
	if not await _wait(0.2):
		_cast_t = 0.0
		return
	Audio.play(&"slash_heavy", global_position)
	Fx.spawn(&"fire", global_position + forward() * 2.0 + Vector3.UP, Vector3.UP, 1.5)
	if is_target_valid() and BossUtil.in_cone(target.global_position, global_position, forward(), 3.8, 55.0):
		BossUtil.damage_player(self, 24.0, &"fire", 9.0, 35.0, true)
	_cast_t = 0.0
	await _wait(0.6)


# ---------------------------------------------------------------- Transformación
func _die(info: DamageInfo) -> void:
	if phase == 1 and not _transforming:
		_begin_transformation()
		return
	super._die(info)


func _begin_transformation() -> void:
	phase = 2
	_transforming = true
	health.dead = false
	health.invulnerable = true
	health.setup(BISON_HEALTH * GameState.difficulty_multiplier())
	Events.boss_health_changed.emit(boss_id, health.current, health.max_health)
	Events.boss_phase_changed.emit(boss_id, 2)
	_token += 1
	_busy = true
	_move_vel = Vector3.ZERO
	_reset_pose()
	set_state(&"idle")
	get_tree().call_group("boss_hazard", "queue_free")
	_dismiss_minions()
	_transform_seq()


func _transform_seq() -> void:
	Audio.play(&"bison_roar", global_position)
	Events.message.emit("EL BISONTE DEL FIN", 3.5)
	Game.shake(1.0, 3.5)
	var sun := Node3D.new()
	fx_root().add_child(sun)
	sun.global_position = global_position + Vector3(0, 13, 0)
	MeshKit.sphere(2.6, Color("050405"), Vector3.ZERO, sun, 14)
	BossUtil.glow(MeshKit.cylinder(4.6, 4.6, 0.1, Palette.CURSE, Vector3(0, 0, -0.3), Vector3(90, 0, 0), sun, 24), Palette.CURSE, 3.0)
	sun.scale = Vector3.ONE * 0.1
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sun, "scale", Vector3.ONE, 1.3)
	tw.tween_property(model, "position:y", 4.5, 1.4).set_ease(Tween.EASE_IN)
	tw.tween_property(_man, "rotation:y", TAU * 3.0, 1.4)
	model.scale = Vector3.ONE
	Fx.spawn(&"curse", global_position + Vector3.UP * 2.0, Vector3.UP, 3.0)
	await _sleep(1.5)
	if not is_inside_tree():
		return
	# destello y cambio de forma
	Fx.spawn(&"explosion", global_position + Vector3.UP * 4.0, Vector3.UP, 3.0)
	Fx.spawn(&"curse", global_position + Vector3.UP * 3.0, Vector3.UP, 4.0)
	_man.visible = false
	_man.rotation.y = 0.0
	model.position.y = 0.0
	_bison.visible = true
	_bison.scale = Vector3.ONE * 1.0
	var flash := MeshKit.sphere(3.0, Color(1, 1, 1, 0.8), Vector3(0, 6, 0), model, 10)
	flash.material_override = MeshKit.material(Color(1, 1, 1, 0.8), 1.0, Color.WHITE, 3.0)
	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(_bison, "scale", Vector3.ONE * BISON_SCALE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_property(sun, "scale", Vector3.ONE * 0.02, 1.2)
	tw2.tween_property(flash, "scale", Vector3.ONE * 4.0, 0.7)
	tw2.tween_property(flash, "transparency", 1.0, 0.7)
	tw2.chain().tween_callback(sun.queue_free)
	tw2.tween_callback(flash.queue_free)
	_apply_bison_collision()
	Audio.play(&"bison_roar", global_position)
	Fx.spawn(&"dust", global_position, Vector3.UP, 5.0)
	Fx.spawn(&"smoke", global_position + Vector3.UP * 2.0, Vector3.UP, 4.0)
	await _sleep(1.6)
	if not is_inside_tree():
		return
	# rugido con la cabeza alzada: el momento "póster"
	_rear_t = 1.0
	Game.shake(1.2, 1.0)
	Fx.spawn(&"explosion", global_position + forward() * 4.0, Vector3.UP, 2.0)
	await _sleep(0.9)
	if not is_inside_tree():
		return
	_rear_t = 0.0
	max_poise = 700.0
	poise = max_poise
	knockback_resistance = 1.0
	turn_speed = 1.6
	move_speed = 4.5
	teeth_reward = 3000
	health.invulnerable = false
	_transforming = false
	_busy = false
	_cooldown = 1.2
	set_state(&"idle")


func _apply_bison_collision() -> void:
	# cuerpo: caja hasta la panza (no se puede pasar por debajo y la cámara no se mete dentro)
	var c := BoxShape3D.new()
	c.size = Vector3(3.4, 5.2, 9.6)
	_body_shape.shape = c
	_body_shape.position = Vector3(0, 2.6, BISON_Z)
	# recibe golpes en patas, cuerpo y cabeza (machete a ~1 m y balas a la altura del pecho)
	var h := BoxShape3D.new()
	h.size = Vector3(4.6, 11.0, 11.0)
	var cs := hurtbox.get_child(0) as CollisionShape3D
	cs.shape = h
	cs.position = Vector3(0, 5.5, BISON_Z)
	# no se frena contra el jugador al embestir
	collision_mask = Registry.MASK_WORLD | Registry.MASK_BARRIER | Registry.MASK_ENEMY


# ---------------------------------------------------------------- Fase 2: Bisonte del Fin
func _atk_stampede() -> void:
	Audio.play(&"bison_roar", global_position)
	_head_t = 0.0
	for w in 2:
		var yaw := randf() * TAU
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var perp := Vector3(cos(yaw), 0.0, -sin(yaw))
		var pp := 0.0
		if is_target_valid():
			pp = clampf((target.global_position - home_position).dot(perp), -13.0, 13.0)
		var offs: Array[float] = [pp]
		for k in [-2.0, -1.0, 1.0, 2.0]:
			if randf() < 0.6:
				offs.append(clampf(pp + 5.2 * k, -15.0, 15.0))
		var origins: Array[Vector3] = []
		for o in offs:
			var org := home_position + perp * o - dir * 21.0
			BossUtil.decal_rect(fx_root(), org, yaw, 42.0, 3.8, 1.4, Color(0.6, 1.0, 0.5))
			origins.append(org)
		Audio.play(&"stampede", home_position)
		if not await _wait(1.4):
			return
		for org in origins:
			_spawn_ghost(org + dir * randf_range(0.0, 3.0), dir, yaw)
		if not await _wait(0.9):
			return
	await _wait(1.4)


func _spawn_ghost(origin: Vector3, dir: Vector3, yaw: float) -> void:
	var h := BossHazard.new()
	h.mode = &"stampede"
	h.damage = 32.0
	h.radius = 1.9
	h.life = 2.3
	h.vel = dir * 24.0
	h.kind = &"melee"
	h.knock = 14.0
	h.poise = 60.0
	h.source = self
	h.bob = true
	var holder := Node3D.new()
	h.visual = holder
	h.add_child(holder)
	BisonModel.build(holder, true)
	holder.scale = Vector3.ONE * 2.1
	fx_root().add_child(h)
	h.global_position = origin
	h.rotation.y = yaw
	Fx.spawn(&"dust", origin, Vector3.UP, 1.5)


func _atk_beam() -> void:
	Audio.play(&"sun_beam", global_position)
	face_target_instant()
	BossUtil.glint(fx_root(), _sun.global_position, Palette.CURSE, 4.0, 1.3)
	var tw := create_tween()
	tw.tween_property(self, "_sun_charge", 1.7, 1.2)
	var to_p := direction_to_target()
	var start_yaw := atan2(to_p.x, to_p.z)
	var sgn := 1.0 if randf() < 0.5 else -1.0
	var sweep := 130.0
	var a0 := start_yaw - sgn * deg_to_rad(sweep * 0.5)
	var origin := _sun.global_position
	var h := maxf(origin.y, 4.0)
	BossUtil.decal_rect(fx_root(), Vector3(origin.x, 0, origin.z), a0, 24.0, 2.0, 1.4, PURPLE)
	BossUtil.decal_rect(fx_root(), Vector3(origin.x, 0, origin.z), a0 + sgn * deg_to_rad(sweep), 24.0, 2.0, 1.4, Color(0.6, 0.6, 0.6))
	if not await _wait(1.4):
		_sun_charge = 1.0
		return
	var beam := _make_beam(h)
	fx_root().add_child(beam)
	var dur := 2.5
	var t := 0.0
	var tick := 0.0
	while t < dur:
		var dt := get_physics_process_delta_time()
		var a := a0 + sgn * deg_to_rad(sweep) * (t / dur)
		beam.global_position = _sun.global_position
		beam.rotation.y = a
		tick -= dt
		if tick <= 0.0 and is_target_valid():
			var rel := target.global_position - beam.global_position
			var fwd := Vector3(sin(a), 0.0, cos(a))
			var right := Vector3(cos(a), 0.0, -sin(a))
			var z := rel.dot(fwd)
			if z > 1.5 and z < 25.0 and absf(rel.dot(right)) < 1.1:
				tick = 0.5
				BossUtil.damage_player(self, 22.0, &"fire", 9.0, 40.0, false, beam.global_position)
		if int(t * 20.0) != int((t - dt) * 20.0):
			var d := randf_range(4.0, 24.0)
			Fx.spawn(&"fire", Vector3(beam.global_position.x + sin(a) * d, 0.1, beam.global_position.z + cos(a) * d), Vector3.UP, 1.0)
		if not await _frame():
			beam.queue_free()
			_sun_charge = 1.0
			return
		t += dt
	beam.queue_free()
	var tw2 := create_tween()
	tw2.tween_property(self, "_sun_charge", 1.0, 0.5)
	await _wait(1.0)


func _make_beam(h: float) -> Node3D:
	var n := Node3D.new()
	var len := sqrt(24.0 * 24.0 + h * h)
	var pitch := rad_to_deg(atan2(h, 24.0))
	var outer := MeshKit.box(Vector3(1.0, 1.0, len), Color(0.4, 1.0, 0.4, 0.55), Vector3(0, -h * 0.5, 12.0), Vector3(pitch, 0, 0), n)
	BossUtil.glow(outer, Color(0.4, 1.0, 0.4, 0.55), 2.5)
	var inner := MeshKit.box(Vector3(0.4, 0.4, len), Color(0.9, 1.0, 0.9, 0.9), Vector3(0, -h * 0.5, 12.0), Vector3(pitch, 0, 0), n)
	BossUtil.glow(inner, Color(0.9, 1.0, 0.9, 0.9), 4.0)
	return n


func _atk_charge() -> void:
	_head_t = 1.0
	Audio.play(&"bison_roar", global_position)
	Fx.spawn(&"dust", global_position - forward() * 3.0, Vector3.UP, 2.5)   # escarba el suelo
	if not await _wait(0.8, 2.0):
		_head_t = 0.0
		return
	var yaw := rotation.y
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	BossUtil.decal_rect(fx_root(), global_position, yaw, 34.0, 6.0, 1.0, Color(1.0, 0.4, 0.1))
	if not await _wait(1.0):
		_head_t = 0.0
		return
	var speed := 4.0
	var t := 0.0
	var hit := false
	var last_crack := global_position
	while t < 1.6:
		var dt := get_physics_process_delta_time()
		speed = minf(speed + 30.0 * dt, 21.0)
		_move_vel = dir * speed
		if not hit and is_target_valid():
			var rel := target.global_position - global_position
			var z := rel.dot(dir)
			if z > BISON_Z - 4.8 and z < BISON_Z + 6.0 and absf(rel.dot(right)) < 2.6:
				hit = BossUtil.damage_player(self, 42.0, &"melee", 16.0, 70.0, false)
		if global_position.distance_to(last_crack) > 2.6:
			last_crack = global_position
			spawn_zone(global_position - dir * 2.0, 1.6, 6.0, 6.0, yaw)
		var off := global_position - home_position
		off.y = 0.0
		if off.length() > arena_radius - 0.5 and off.dot(dir) > 0.0:
			break
		if not await _frame():
			_head_t = 0.0
			return
		t += dt
	_move_vel = Vector3.ZERO
	Game.shake(1.0, 0.6)
	Fx.spawn(&"explosion", global_position + dir * 4.0, Vector3.UP, 3.0)
	_head_t = 0.0
	await _wait(1.6)


func _atk_slam() -> void:
	_rear_t = 1.0
	Audio.play(&"bison_roar", global_position)
	var center := global_position + forward() * (BISON_Z + 2.0)
	BossUtil.decal_circle(fx_root(), center, 9.0, 1.3, Color(1.0, 0.2, 0.1))
	BossUtil.glint(fx_root(), _sun.global_position, Palette.CURSE, 3.0, 1.0)
	if not await _wait(1.3):
		_rear_t = 0.0
		return
	_rear_t = 0.0
	Game.shake(1.0, 0.5)
	Fx.spawn(&"dust", center, Vector3.UP, 4.0)
	Fx.spawn(&"explosion", center, Vector3.UP, 2.5)
	if is_target_valid() and BossUtil.in_circle(target.global_position, center, 9.0):
		BossUtil.damage_player(self, 36.0, &"melee", 14.0, 60.0, false, center)
	# grietas de fuego radiales
	for k in 5:
		var a := rotation.y + TAU * float(k) / 5.0
		spawn_zone(center + Vector3(sin(a), 0.0, cos(a)) * 5.0, 1.4, 4.0, 6.0, a)
	await _wait(1.2)


# ---------------------------------------------------------------- Muerte final
func _death_sequence() -> void:
	# explosión de luz: esfera blanca que lo engulle todo + columna de luz
	var flash := MeshKit.sphere(4.0, Color(1, 1, 1, 0.9), Vector3(0, 6, BISON_Z), self, 12)
	flash.material_override = BossUtil.add_mat(Color(1.0, 0.97, 0.85, 0.95))
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.position = Vector3(0, 8, BISON_Z)
	light.light_color = Color(1.0, 0.95, 0.8)
	light.light_energy = 12.0
	light.omni_range = 60.0
	add_child(light)
	var tw := flash.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 9.0, 1.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "transparency", 1.0, 1.6)
	tw.tween_property(light, "light_energy", 0.0, 2.5)
	Fx.spawn(&"explosion", global_position + Vector3.UP * 5.0, Vector3.UP, 6.0)
	Fx.spawn(&"curse", global_position + Vector3.UP * 8.0, Vector3.UP, 6.0)
	Audio.play(&"victory", global_position)
	# Game.win() a los 4 s reales exactos (no depende de la cámara lenta de la muerte)
	get_tree().create_timer(4.0, true, false, true).timeout.connect(_on_win_timer)
	super._death_sequence()


func _on_win_timer() -> void:
	if _won:
		return
	_won = true
	if win_callback.is_valid():
		win_callback.call()


## El nodo sigue vivo hasta después del temporizador de victoria (si se liberase antes, la señal se perdería).
func _death_tail(tw: Tween) -> void:
	tw.tween_interval(1.5)
