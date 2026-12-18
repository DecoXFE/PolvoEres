extends Node
## Efectos visuales globales (autoload "Fx"). API ESTABLE — el módulo de VFX la implementa por dentro.
##   Fx.spawn(&"blood", posicion, normal, escala)
##   Fx.bullet_trail(desde, hasta)
##   Fx.damage_number(posicion, cantidad, critico)
## Tipos de spawn: blood, dust, muzzle, spark, explosion, teeth, heal, parry, critical, impact,
##                 fire, smoke, curse, deadeye_mark, step_dust, campfire_rest, boss_death


func spawn(_kind: StringName, _position: Vector3, _normal: Vector3 = Vector3.UP, _scale: float = 1.0) -> void:
	pass


func bullet_trail(_from: Vector3, _to: Vector3, _color: Color = Color(1.0, 0.85, 0.5)) -> void:
	pass


func damage_number(_position: Vector3, _amount: float, _critical: bool = false) -> void:
	pass
