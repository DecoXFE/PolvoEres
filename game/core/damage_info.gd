class_name DamageInfo
extends RefCounted
## Paquete de daño que viaja de Hitbox/disparo/explosión a quien lo recibe (take_damage).

var amount: float = 0.0
var source: Node = null                 # quién causa el daño (actor)
var kind: StringName = &"melee"         # melee | bullet | explosion | fire | fall
var knockback: Vector3 = Vector3.ZERO   # impulso horizontal (m/s)
var poise_damage: float = 10.0          # cuánto rompe la postura (aturdimiento)
var hit_position: Vector3 = Vector3.ZERO
var parryable: bool = false             # el jugador puede desviarlo con "parry"
var critical: bool = false              # golpe crítico (contra enemigo aturdido)


static func make(p_amount: float, p_source: Node, p_kind: StringName = &"melee", p_knockback: Vector3 = Vector3.ZERO) -> DamageInfo:
	var d := DamageInfo.new()
	d.amount = p_amount
	d.source = p_source
	d.kind = p_kind
	d.knockback = p_knockback
	return d
