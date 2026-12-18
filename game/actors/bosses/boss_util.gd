class_name BossUtil
extends RefCounted
## Utilidades compartidas por los jefes: daño al jugador, geometría plana y marcadores de suelo (telegrafiado).


static func damage_player(source: Node3D, dmg: float, kind: StringName = &"melee", knock: float = 8.0, poise: float = 25.0, parry: bool = false, origin: Vector3 = Vector3.INF) -> bool:
	var p := Game.get_player()
	if p == null or not is_instance_valid(p) or not p.has_method("take_damage"):
		return false
	if "dead" in p and bool(p.get("dead")):
		return false
	var from: Vector3 = origin
	if origin == Vector3.INF:
		from = source.global_position if (source != null and is_instance_valid(source)) else p.global_position
	var dir := p.global_position - from
	dir.y = 0.0
	dir = dir.normalized()
	var src: Node = source if (source != null and is_instance_valid(source)) else null
	var info := DamageInfo.make(dmg * GameState.difficulty_multiplier(), src, kind, dir * knock)
	info.poise_damage = poise
	info.parryable = parry
	info.hit_position = p.global_position + Vector3.UP
	return bool(p.call("take_damage", info))


# ---------------------------------------------------------------- geometría plana (XZ)
static func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func in_circle(p: Vector3, center: Vector3, r: float) -> bool:
	return flat_dist(p, center) <= r


static func in_cone(p: Vector3, origin: Vector3, dir: Vector3, rng: float, half_deg: float) -> bool:
	var rel := p - origin
	rel.y = 0.0
	if rel.length() > rng:
		return false
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	if rel.length() < 0.4:
		return true
	return rad_to_deg(acos(clampf(d.dot(rel.normalized()), -1.0, 1.0))) <= half_deg


## Rectángulo que empieza en origin y avanza "length" metros hacia yaw (ancho total 2*half_width).
static func in_rect(p: Vector3, origin: Vector3, yaw: float, length: float, half_width: float) -> bool:
	var rel := p - origin
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var z := rel.dot(fwd)
	var x := rel.dot(right)
	return z >= 0.0 and z <= length and absf(x) <= half_width


# ---------------------------------------------------------------- marcadores de suelo
static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	return m


static func _make_decal(host: Node, pos: Vector3, yaw: float, outline: Mesh, fill: Mesh, offset: Vector3, start_scale: Vector3, dur: float, color: Color) -> Node3D:
	var root := Node3D.new()
	host.add_child(root)
	root.global_position = Vector3(pos.x, pos.y + 0.06, pos.z)
	root.rotation.y = yaw
	var o := MeshInstance3D.new()
	o.mesh = outline
	o.position = offset
	o.material_override = _mat(Color(color.r, color.g, color.b, 0.22))
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(o)
	var pivot := Node3D.new()
	root.add_child(pivot)
	var f := MeshInstance3D.new()
	f.mesh = fill
	f.position = offset + Vector3(0.0, 0.01, 0.0)
	f.material_override = _mat(Color(color.r, color.g, color.b, 0.5))
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(f)
	pivot.scale = start_scale
	var tw := root.create_tween()
	tw.tween_property(pivot, "scale", Vector3.ONE, maxf(dur, 0.05))
	tw.tween_interval(0.08)
	tw.tween_callback(root.queue_free)
	return root


static func decal_circle(host: Node, pos: Vector3, radius: float, dur: float, color: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.02
	m.radial_segments = 32
	m.rings = 1
	return _make_decal(host, pos, 0.0, m, m, Vector3.ZERO, Vector3(0.05, 1.0, 0.05), dur, color)


static func decal_rect(host: Node, pos: Vector3, yaw: float, length: float, width: float, dur: float, color: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var m := BoxMesh.new()
	m.size = Vector3(width, 0.02, length)
	return _make_decal(host, pos, yaw, m, m, Vector3(0.0, 0.0, length * 0.5), Vector3(1.0, 1.0, 0.02), dur, color)


static func decal_fan(host: Node, pos: Vector3, yaw: float, rng: float, half_deg: float, dur: float, color: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := 14
	for i in n:
		var a0 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i) / float(n))
		var a1 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i + 1) / float(n))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1) * rng, 0.0, cos(a1) * rng))
		st.add_vertex(Vector3(sin(a0) * rng, 0.0, cos(a0) * rng))
	var mesh := st.commit()
	return _make_decal(host, pos, yaw, mesh, mesh, Vector3.ZERO, Vector3(0.05, 1.0, 0.05), dur, color)


## Línea de puntería fina (láser) entre dos puntos durante "dur" segundos.
static func laser(host: Node, from: Vector3, to: Vector3, dur: float, color: Color = Color(1.0, 0.1, 0.1, 0.85)) -> void:
	var n := Node3D.new()
	host.add_child(n)
	n.global_position = from
	var len := from.distance_to(to)
	if len < 0.1:
		n.queue_free()
		return
	n.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, len)
	mi.mesh = bm
	mi.position.z = -len * 0.5
	var mat := _mat(color)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var tw := n.create_tween()
	tw.tween_interval(maxf(dur, 0.05))
	tw.tween_callback(n.queue_free)


## Material emisivo translúcido o sólido para brasas, soles, etc.
static func glow(mi: MeshInstance3D, color: Color, energy: float = 2.0) -> MeshInstance3D:
	mi.material_override = MeshKit.material(color, 0.6, color, energy)
	return mi
