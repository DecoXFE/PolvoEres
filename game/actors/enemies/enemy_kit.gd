extends EnemyBase
## Base común de los enemigos comunes: construcción del modelo, ojos malditos, esquiva de obstáculos,
## regreso a casa (leash), golpe cuerpo a cuerpo y utilidades de animación.
## Las subclases implementan _build_model(root) y _animate(delta) además de _ai(delta).

var _walk_t: float = 0.0
var _leashing: bool = false
var _melee: Hitbox = null
var _hurt_t: float = 0.0
var _cooldown: float = 1.0
var _parry_opened: bool = false


func _ready() -> void:
	# El modelo se crea antes de la base para que lo encuentre como "Model".
	var root := Node3D.new()
	root.name = "Model"
	add_child(root)
	_build_model(root)
	super()
	add_to_group(Registry.GROUP_RESPAWNABLE)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_hurt_t = maxf(0.0, _hurt_t - delta)
	super(delta)
	if not dead and model != null:
		_animate(delta)


# ---------------------------------------------------------------- a sobrescribir
func _build_model(_root: Node3D) -> void:
	pass

func _animate(_delta: float) -> void:
	pass

func _cancel_attack() -> void:
	if _melee != null:
		_melee.deactivate()


# ---------------------------------------------------------------- hooks
func _on_staggered() -> void:
	_cancel_attack()
	_parry_opened = false
	# Reacción clara de aturdimiento: chispas sobre la cabeza y golpe seco.
	Fx.spawn(&"spark", global_position + Vector3.UP * (hurtbox_height + 0.1), Vector3.UP, 0.9)
	Audio.play(&"hit_metal", global_position)

func _on_hurt(_info: DamageInfo) -> void:
	_hurt_t = 0.25

func _on_death(_info: DamageInfo) -> void:
	_cancel_attack()
	Fx.spawn(&"dust", global_position + Vector3.UP * 0.3, Vector3.UP, 0.9)


# ---------------------------------------------------------------- modelo
func _add_eyes(parent: Node3D, pos: Vector3, spacing: float, size: float = 0.07) -> void:
	var mat := MeshKit.material(Palette.CURSE, 0.5, Palette.CURSE, 3.0)
	for s in [-1.0, 1.0]:
		var e := MeshKit.box(Vector3(size, size * 0.7, size * 0.6), Palette.CURSE, pos + Vector3(spacing * 0.5 * s, 0.0, 0.0), Vector3.ZERO, parent)
		e.material_override = mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Hitbox enemiga esférica delante del cuerpo (coordenadas locales).
func _make_melee(pos: Vector3, radius: float, dmg: float, force: float = 6.0, poise_dmg: float = 25.0) -> Hitbox:
	var hb := Hitbox.new()
	hb.team = "enemy"
	hb.damage = dmg
	hb.knockback_force = force
	hb.poise_damage = poise_dmg
	hb.source = self
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	hb.add_child(cs)
	hb.position = pos
	add_child(hb)
	return hb


# ---------------------------------------------------------------- movimiento
## Rodea obstáculos del mundo probando varias direcciones con un rayo corto.
func _steer(dir: Vector3) -> Vector3:
	if dir == Vector3.ZERO:
		return dir
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3.UP * 0.6
	for ang in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var d := dir.rotated(Vector3.UP, ang)
		var q := PhysicsRayQueryParameters3D.create(origin, origin + d * 1.6, Registry.MASK_WORLD)
		if space.intersect_ray(q).is_empty():
			return d
	return dir

func _move(dir: Vector3, speed: float, delta: float, accel: float = 14.0) -> void:
	var d := _steer(dir) if dir != Vector3.ZERO else dir
	var v := Vector2(velocity.x, velocity.z).move_toward(Vector2(d.x, d.z) * speed, accel * delta)
	velocity.x = v.x
	velocity.z = v.y

func _stop(delta: float, decel: float = 18.0) -> void:
	_move(Vector3.ZERO, 0.0, delta, decel)

func _planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

## Devuelve true si ya gestionó el turno (reposo o vuelta a casa) y la IA no debe seguir.
func _idle_or_leash(delta: float) -> bool:
	if is_far_from_home():
		_leashing = true
	if _leashing:
		var to_home := home_position - global_position
		to_home.y = 0.0
		if to_home.length() < 2.0:
			_leashing = false
			aggro = false
			health.heal(health.max_health)
			set_state(&"idle")
			_stop(delta)
			return true
		var dir := to_home.normalized()
		face_direction(dir, delta)
		_move(dir, move_speed, delta)
		return true
	if not aggro or not is_target_valid():
		_stop(delta)
		return true
	return false

func _has_line_to_target(from: Vector3) -> bool:
	if not is_target_valid():
		return false
	var q := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3.UP * 1.1, Registry.MASK_WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- animación
func _ease(cur: float, tgt: float, rate: float, delta: float) -> float:
	return lerpf(cur, tgt, 1.0 - exp(-rate * delta))

## Inclinación del modelo por daño recibido o aturdimiento (se suma a la pose propia).
func _hurt_lean() -> float:
	var l := -0.35 * (_hurt_t / 0.25)
	if state == &"stagger":
		l = -0.35 + sin(state_time * 22.0) * 0.04
	return l

func _swing_amount() -> float:
	return clampf(_planar_speed() / maxf(move_speed, 0.1), 0.0, 1.0)



# ---------------------------------------------------------------- avisos y muerte
## Aviso de ataque: destello blanco + chispa en un punto local + sonido. Siempre justo antes de golpear.
func _telegraph(local_pos: Vector3, snd: StringName = &"empty_click", fx_scale: float = 1.0) -> void:
	Fx.spawn(&"spark", global_transform * local_pos, Vector3.UP, fx_scale)
	Audio.play(snd, global_position)
	_flash()

## Cae y se deshace en polvo. Las subclases pueden añadir su propia caída antes.
func _default_death_anim() -> void:
	if model == null:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(model, "rotation_degrees:x", -90.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_append_dissolve(tw)

func _append_dissolve(tw: Tween) -> void:
	tw.tween_interval(0.6)
	tw.tween_callback(_dust_puff)
	tw.tween_property(model, "scale", Vector3.ONE * 0.05, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(model, "position:y", model.position.y - 0.4, 0.8)
	tw.tween_callback(_dust_puff)
	tw.tween_callback(queue_free)

func _dust_puff() -> void:
	Fx.spawn(&"dust", global_position + Vector3.UP * 0.3, Vector3.UP, 1.1)
