class_name Hurtbox
extends Area3D
## Zona que RECIBE daño. Reenvía el DamageInfo al "receiver" (por defecto el padre),
## que debe implementar: func take_damage(info: DamageInfo) -> bool
## team: "player" o "enemy" (configura capa automáticamente).

@export_enum("player", "enemy") var team: String = "enemy"
var receiver: Node = null


func _ready() -> void:
	monitoring = false
	monitorable = true
	collision_mask = 0
	collision_layer = Registry.MASK_PLAYER_HURTBOX if team == "player" else Registry.MASK_ENEMY_HURTBOX
	if receiver == null:
		receiver = get_parent()


func receive(info: DamageInfo) -> bool:
	if receiver != null and receiver.has_method("take_damage"):
		return bool(receiver.call("take_damage", info))
	return false


## Crea una hurtbox con forma de cápsula como hija de "parent".
static func create(parent: Node3D, p_team: String, radius: float = 0.5, height: float = 1.8) -> Hurtbox:
	var hb := Hurtbox.new()
	hb.name = "Hurtbox"
	hb.team = p_team
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = max(height, radius * 2.0)
	cs.shape = cap
	cs.position.y = height * 0.5
	hb.add_child(cs)
	parent.add_child(hb)
	return hb
