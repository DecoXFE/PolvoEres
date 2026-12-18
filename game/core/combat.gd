class_name Combat
extends RefCounted
## Utilidades de combate: disparos instantáneos (hitscan) y explosiones.


## Dispara un rayo desde "from" en "dir". team = equipo del TIRADOR ("player"/"enemy").
## Devuelve {"hit": bool, "position": Vector3, "normal": Vector3, "collider": Object, "damaged": bool}.
static func hitscan(world_node: Node3D, from: Vector3, dir: Vector3, max_range: float, team: String, info: DamageInfo) -> Dictionary:
	var space := world_node.get_world_3d().direct_space_state
	var target_mask := Registry.MASK_ENEMY_HURTBOX if team == "player" else Registry.MASK_PLAYER_HURTBOX
	var to := from + dir.normalized() * max_range
	var q := PhysicsRayQueryParameters3D.create(from, to, Registry.MASK_WORLD | target_mask)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var r := space.intersect_ray(q)
	var result := {"hit": false, "position": to, "normal": Vector3.UP, "collider": null, "damaged": false}
	if r.is_empty():
		return result
	result["hit"] = true
	result["position"] = r["position"]
	result["normal"] = r["normal"]
	result["collider"] = r["collider"]
	if r["collider"] is Hurtbox:
		var hb := r["collider"] as Hurtbox
		if hb.team != team:
			info.hit_position = r["position"]
			if info.knockback == Vector3.ZERO:
				var flat := dir
				flat.y = 0.0
				info.knockback = flat.normalized() * 2.0
			result["damaged"] = hb.receive(info)
	return result


## Explosión: daña TODAS las hurtboxes (de ambos equipos si hurt_all) en el radio, con caída por distancia.
static func explode(world_node: Node3D, center: Vector3, radius: float, damage: float, source: Node, hurt_all: bool = true, source_team: String = "player") -> int:
	var space := world_node.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	if hurt_all:
		q.collision_mask = Registry.MASK_PLAYER_HURTBOX | Registry.MASK_ENEMY_HURTBOX
	else:
		q.collision_mask = Registry.MASK_ENEMY_HURTBOX if source_team == "player" else Registry.MASK_PLAYER_HURTBOX
	var hits := space.intersect_shape(q, 64)
	var done: Array[Hurtbox] = []
	for h in hits:
		var hb := h["collider"] as Hurtbox
		if hb == null or done.has(hb):
			continue
		done.append(hb)
		var offset := hb.global_position - center
		var falloff := clampf(1.0 - offset.length() / (radius + 0.5), 0.35, 1.0)
		var flat := Vector3(offset.x, 0.0, offset.z).normalized()
		var info := DamageInfo.make(damage * falloff, source, &"explosion", flat * 9.0)
		info.poise_damage = 60.0
		info.hit_position = hb.global_position + Vector3.UP
		hb.receive(info)
	Fx.spawn(&"explosion", center, Vector3.UP, radius / 3.0)
	Audio.play(&"explosion", center)
	Game.shake(0.8, 0.45)
	return done.size()
