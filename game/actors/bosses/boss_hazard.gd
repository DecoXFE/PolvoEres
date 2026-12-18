class_name BossHazard
extends Node3D
## Peligro temporal de jefe. Modos: zone (charco que hace daño por tick), stampede (proyectil que atraviesa),
## boomerang (va a un punto y vuelve al ancla).

var mode: StringName = &"zone"
var damage: float = 10.0
var radius: float = 1.5
var life: float = 5.0
var tick: float = 0.5
var vel: Vector3 = Vector3.ZERO
var kind: StringName = &"fire"
var knock: float = 8.0
var poise: float = 20.0
var source: Node3D = null
var anchor: Node3D = null
var out_target: Vector3 = Vector3.ZERO
var speed: float = 14.0
var spin: float = 0.0
var bob: bool = false
var visual: Node3D = null
var _t: float = 0.0
var _tick_t: float = 0.0
var _hit: bool = false
var _returning: bool = false
var _fx_t: float = 0.0


func _ready() -> void:
	add_to_group(&"boss_hazard")


func _physics_process(delta: float) -> void:
	_t += delta
	var remaining := life - _t
	if remaining <= 0.0:
		queue_free()
		return
	var p := Game.get_player()
	var pp := Vector3.INF
	if p != null and is_instance_valid(p):
		pp = p.global_position
	match mode:
		&"zone":
			if remaining < 0.8:
				scale.y = maxf(0.05, remaining / 0.8)
			_tick_t -= delta
			if _tick_t <= 0.0 and pp != Vector3.INF and BossUtil.flat_dist(pp, global_position) < radius and pp.y - global_position.y < 1.6:
				_tick_t = tick
				BossUtil.damage_player(source, damage, kind, knock, poise, false, global_position)
			_fx_t -= delta
			if _fx_t <= 0.0:
				_fx_t = 0.9
				Fx.spawn(&"fire", global_position, Vector3.UP, maxf(radius * 0.6, 0.6))
		&"stampede":
			global_position += vel * delta
			if visual != null and bob:
				visual.position.y = absf(sin(_t * 11.0)) * 0.25
			if not _hit and pp != Vector3.INF and BossUtil.flat_dist(pp, global_position) < radius and pp.y - global_position.y < 3.0:
				_hit = BossUtil.damage_player(source, damage, kind, knock, poise, false, global_position)
		&"boomerang":
			var goal := out_target
			if _returning:
				if anchor == null or not is_instance_valid(anchor):
					queue_free()
					return
				goal = anchor.global_position + Vector3.UP * 1.2
			var to := goal - global_position
			var step := speed * delta
			if to.length() <= step + 0.2:
				if not _returning:
					_returning = true
					_hit = false
				else:
					queue_free()
					return
			else:
				global_position += to.normalized() * step
			if visual != null:
				visual.rotation.y += 14.0 * delta
			if not _hit and pp != Vector3.INF and BossUtil.flat_dist(pp, global_position) < radius and absf(pp.y + 1.0 - global_position.y) < 1.6:
				_hit = BossUtil.damage_player(source, damage, kind, knock, poise, false, global_position)
