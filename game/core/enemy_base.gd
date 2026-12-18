class_name EnemyBase
extends CharacterBody3D
## Base de TODOS los enemigos y jefes. Gestiona vida, postura (aturdimiento), retroceso, desvíos (parry),
## destello al recibir golpe, muerte, recompensa de dientes y gravedad.
##
## Para crear un enemigo: escena con raíz CharacterBody3D + este script (o uno que lo extienda),
## un CollisionShape3D hijo y un Node3D "Model" con la malla. Implementa _ai(delta) en la subclase
## (decidir velocity y llamar a attack_* propios). Llama a move_and_slide() lo hace la base.
##
## Hooks opcionales de la subclase: _on_hurt(info), _on_staggered(), _on_parried(), _on_death(info),
## _on_aggro() (primera vez que ve al jugador).

signal died_signal(enemy: EnemyBase)

@export var display_name: String = "Enemigo"
@export var max_health: float = 60.0
@export var teeth_reward: int = 40
@export var max_poise: float = 40.0              # daño de postura necesario para aturdir
@export var stagger_time: float = 0.9
@export var move_speed: float = 3.5
@export var turn_speed: float = 8.0
@export var aggro_range: float = 14.0
@export var leash_range: float = 40.0            # distancia desde el origen tras la que vuelve a casa
@export var hurtbox_radius: float = 0.55
@export var hurtbox_height: float = 1.9
@export var knockback_resistance: float = 0.0    # 0 = recibe todo, 1 = inamovible
@export var model_path: NodePath = ^"Model"
@export var is_boss: bool = false
@export var boss_id: String = ""

var health: Health
var hurtbox: Hurtbox
var model: Node3D
var target: Node3D = null
var home_position: Vector3
var state: StringName = &"idle"
var state_time: float = 0.0
var poise: float = 0.0
var aggro: bool = false
var dead: bool = false
var _knockback: Vector3 = Vector3.ZERO
var _parry_window_until: float = 0.0
var _flash_material: StandardMaterial3D
var _gravity: float = 22.0


func _ready() -> void:
	add_to_group(Registry.GROUP_ENEMY)
	if is_boss:
		add_to_group(Registry.GROUP_BOSS)
	collision_layer = Registry.MASK_ENEMY
	collision_mask = Registry.MASK_WORLD | Registry.MASK_BARRIER | Registry.MASK_PLAYER | Registry.MASK_ENEMY
	home_position = global_position
	model = get_node_or_null(model_path) as Node3D
	health = Health.new()
	health.name = "Health"
	add_child(health)
	health.setup(max_health * GameState.difficulty_multiplier())
	health.died.connect(_die)
	hurtbox = Hurtbox.create(self, "enemy", hurtbox_radius, hurtbox_height)
	hurtbox.receiver = self
	poise = max_poise
	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1, 1, 1, 0.55)
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _physics_process(delta: float) -> void:
	if dead:
		return
	state_time += delta
	target = Game.get_player()
	if not is_on_floor() and not _ignores_gravity():
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	if not aggro and _can_see_target():
		aggro = true
		_on_aggro()
	if state == &"stagger":
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		if state_time >= _current_stagger_time:
			set_state(&"idle")
	else:
		_ai(delta)
	if _knockback.length() > 0.05:
		velocity.x += _knockback.x
		velocity.z += _knockback.z
		_knockback = _knockback.move_toward(Vector3.ZERO, 30.0 * delta)
	move_and_slide()
	poise = min(max_poise, poise + max_poise * 0.25 * delta)


## Lógica propia del enemigo: decide velocity (x,z), estados y ataques. Sobrescribir.
func _ai(_delta: float) -> void:
	if aggro and is_target_valid():
		var dir := direction_to_target()
		face_direction(dir, _delta)
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _ignores_gravity() -> bool:
	return false


# ---------------------------------------------------------------- utilidades de IA
func set_state(s: StringName) -> void:
	state = s
	state_time = 0.0

func is_target_valid() -> bool:
	return target != null and is_instance_valid(target) and not bool(target.get("dead") if "dead" in target else false)

func distance_to_target() -> float:
	if not is_target_valid():
		return INF
	var a := global_position
	var b := target.global_position
	return Vector2(a.x - b.x, a.z - b.z).length()

func direction_to_target() -> Vector3:
	if not is_target_valid():
		return Vector3.ZERO
	var d := target.global_position - global_position
	d.y = 0.0
	return d.normalized()

func face_direction(dir: Vector3, delta: float, speed_mult: float = 1.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	var desired := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, desired, clampf(turn_speed * speed_mult * delta, 0.0, 1.0))

func face_target_instant() -> void:
	var d := direction_to_target()
	if d != Vector3.ZERO:
		rotation.y = atan2(d.x, d.z)

func forward() -> Vector3:
	return global_transform.basis.z.normalized()

func _can_see_target() -> bool:
	if not is_target_valid():
		return false
	if distance_to_target() > aggro_range:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.4, target.global_position + Vector3.UP * 1.2, Registry.MASK_WORLD)
	return space.intersect_ray(q).is_empty()

func is_far_from_home() -> bool:
	return global_position.distance_to(home_position) > leash_range


# ---------------------------------------------------------------- desvío (parry)
## Llama a esto justo antes de que un ataque desviable conecte (ventana de ~0.25 s).
func open_parry_window(duration: float = 0.3) -> void:
	_parry_window_until = Time.get_ticks_msec() / 1000.0 + duration

func is_parryable() -> bool:
	return not dead and Time.get_ticks_msec() / 1000.0 <= _parry_window_until

## Lo llama el jugador cuando desvía con éxito: aturdimiento largo y vulnerable a crítico.
func get_parried() -> void:
	_parry_window_until = 0.0
	_stagger(stagger_time * 2.2)
	_on_parried()

func is_staggered() -> bool:
	return state == &"stagger"


# ---------------------------------------------------------------- daño
var _current_stagger_time := 0.9

func take_damage(info: DamageInfo) -> bool:
	if dead:
		return false
	if is_staggered() and info.kind == &"melee":
		info.amount *= 2.5    # crítico contra enemigo aturdido
		info.critical = true
	if not health.apply_damage(info):
		return false
	if not aggro:
		aggro = true
		_on_aggro()
	_knockback += info.knockback * (1.0 - knockback_resistance)
	poise -= info.poise_damage
	_flash()
	Fx.spawn(&"blood", info.hit_position if info.hit_position != Vector3.ZERO else global_position + Vector3.UP, -info.knockback.normalized() if info.knockback != Vector3.ZERO else Vector3.UP)
	Audio.play(&"hit_flesh", global_position)
	if info.critical:
		Fx.spawn(&"critical", global_position + Vector3.UP * 1.2)
		Game.hitstop(0.12)
	else:
		Game.hitstop(0.045)
	if is_boss:
		Events.boss_health_changed.emit(boss_id, health.current, health.max_health)
	if not health.dead:
		if poise <= 0.0 and not is_staggered():
			_stagger(stagger_time)
		_on_hurt(info)
	return true

func _stagger(time: float) -> void:
	poise = max_poise
	_current_stagger_time = time
	set_state(&"stagger")
	_on_staggered()

func _flash() -> void:
	if model == null:
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _flash_material
	await get_tree().create_timer(0.08, false).timeout
	if is_instance_valid(model):
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_overlay = null

func _die(info: DamageInfo) -> void:
	if dead:
		return
	dead = true
	set_state(&"dead")
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = Registry.MASK_WORLD
	hurtbox.set_deferred("monitorable", false)
	var reward := int(round(teeth_reward * (1.0 + 0.25 * GameState.ng_plus)))
	GameState.add_teeth(reward)
	Fx.spawn(&"teeth", global_position + Vector3.UP)
	Events.enemy_killed.emit(self, reward)
	died_signal.emit(self)
	_on_death(info)
	if is_boss:
		GameState.mark_boss_defeated(boss_id)
		Events.boss_defeated.emit(boss_id)
	else:
		_default_death_anim()

func _default_death_anim() -> void:
	if model != null:
		var tw := create_tween()
		tw.tween_property(model, "rotation_degrees:x", -90.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(1.2)
		tw.tween_property(model, "position:y", model.position.y - 1.5, 1.0)
		tw.tween_callback(queue_free)
	else:
		queue_free()


# ---------------------------------------------------------------- hooks
func _on_hurt(_info: DamageInfo) -> void:
	pass

func _on_staggered() -> void:
	pass

func _on_parried() -> void:
	pass

func _on_death(_info: DamageInfo) -> void:
	pass

func _on_aggro() -> void:
	pass
