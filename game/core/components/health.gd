class_name Health
extends Node
## Vida de un actor. El dueño llama a apply_damage(); escucha las señales para reaccionar.

signal damaged(info: DamageInfo)
signal healed(amount: float)
signal died(info: DamageInfo)
signal changed(current: float, maximum: float)

@export var max_health: float = 100.0
var current: float = 100.0
var invulnerable: bool = false
var dead: bool = false


func _ready() -> void:
	current = max_health


func setup(maximum: float, full: bool = true) -> void:
	max_health = maximum
	if full:
		current = maximum
	else:
		current = min(current, maximum)
	changed.emit(current, max_health)


## Aplica daño. Devuelve true si se aplicó (no invulnerable ni muerto).
func apply_damage(info: DamageInfo) -> bool:
	if dead or invulnerable or info.amount <= 0.0:
		return false
	current = max(0.0, current - info.amount)
	damaged.emit(info)
	changed.emit(current, max_health)
	if current <= 0.0:
		dead = true
		died.emit(info)
	return true


func heal(amount: float) -> void:
	if dead:
		return
	var before := current
	current = min(max_health, current + amount)
	if current > before:
		healed.emit(current - before)
		changed.emit(current, max_health)


func ratio() -> float:
	return current / max_health if max_health > 0.0 else 0.0


func revive() -> void:
	dead = false
	current = max_health
	changed.emit(current, max_health)
