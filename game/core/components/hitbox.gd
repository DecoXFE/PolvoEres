class_name Hitbox
extends Area3D
## Zona que HACE daño cuerpo a cuerpo mientras está activa. Golpea una vez a cada Hurtbox por activación.
## team: equipo del ATACANTE ("player" golpea hurtboxes de "enemy" y viceversa).

signal hit(hurtbox: Hurtbox, info: DamageInfo)

@export_enum("player", "enemy") var team: String = "player"
@export var damage: float = 20.0
@export var knockback_force: float = 4.0
@export var poise_damage: float = 20.0
@export var parryable: bool = true
var source: Node = null
var kind: StringName = &"melee"
var _hit: Array[Hurtbox] = []
var _active_until := 0.0


func _ready() -> void:
	monitorable = false
	monitoring = false
	collision_layer = 0
	collision_mask = Registry.MASK_ENEMY_HURTBOX if team == "player" else Registry.MASK_PLAYER_HURTBOX
	if source == null:
		source = owner if owner != null else get_parent()
	area_entered.connect(_on_area_entered)


## Activa el golpe durante "duration" segundos (opcionalmente con otro daño).
func activate(duration: float = 0.15, p_damage: float = -1.0) -> void:
	if p_damage >= 0.0:
		damage = p_damage
	_hit.clear()
	_active_until = Time.get_ticks_msec() / 1000.0 + duration
	monitoring = true
	# Golpear también lo que ya está solapado al activarse.
	await get_tree().physics_frame
	if monitoring:
		for a in get_overlapping_areas():
			_on_area_entered(a)


func deactivate() -> void:
	set_deferred("monitoring", false)


func _physics_process(_delta: float) -> void:
	if monitoring and Time.get_ticks_msec() / 1000.0 >= _active_until:
		deactivate()


func _on_area_entered(area: Area3D) -> void:
	if not monitoring or not (area is Hurtbox):
		return
	var hb := area as Hurtbox
	if _hit.has(hb) or hb.team == team:
		return
	_hit.append(hb)
	var src3d := source as Node3D
	var dir := Vector3.ZERO
	if src3d != null:
		dir = (hb.global_position - src3d.global_position)
		dir.y = 0.0
		dir = dir.normalized()
	var info := DamageInfo.make(damage, source, kind, dir * knockback_force)
	info.poise_damage = poise_damage
	info.parryable = parryable
	info.hit_position = hb.global_position + Vector3.UP
	if hb.receive(info):
		hit.emit(hb, info)
