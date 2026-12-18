class_name BossUtil
extends RefCounted
## Utilidades compartidas por los jefes: daño al jugador, geometría plana y marcadores de suelo (telegrafiado).
## Los marcadores están pensados para leerse desde una cámara baja tras el hombro: relleno que crece,
## borde brillante y una "pared" de luz baja en el perímetro, con un destello final justo al impactar.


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


## Limita un punto a un círculo (XZ) alrededor de center.
static func clamp_to_radius(p: Vector3, center: Vector3, r: float) -> Vector3:
	var off := Vector3(p.x - center.x, 0.0, p.z - center.z)
	if off.length() <= r:
		return p
	off = off.normalized() * r
	return Vector3(center.x + off.x, p.y, center.z + off.z)


# ---------------------------------------------------------------- materiales
static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	return m


## Material aditivo sin sombras (haces de luz, halos, paredes de telegrafiado).
static func add_mat(c: Color) -> StandardMaterial3D:
	var m := _mat(c)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.no_depth_test = false
	return m


static func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- marcadores de suelo
## Base común: sombra tenue del área + relleno que crece hasta el tamaño final en "dur" y destella al final.
static func _make_decal(host: Node, pos: Vector3, yaw: float, fill: Mesh, offset: Vector3, start_scale: Vector3, dur: float, color: Color) -> Node3D:
	var root := Node3D.new()
	host.add_child(root)
	root.global_position = Vector3(pos.x, pos.y + 0.06, pos.z)
	root.rotation.y = yaw
	_mi(root, fill, _mat(Color(color.r, color.g, color.b, 0.24)), offset)
	var pivot := Node3D.new()
	root.add_child(pivot)
	var fill_mat := _mat(Color(color.r, color.g, color.b, 0.45))
	_mi(pivot, fill, fill_mat, offset + Vector3(0.0, 0.01, 0.0))
	pivot.scale = start_scale
	var tw := root.create_tween()
	tw.tween_property(pivot, "scale", Vector3.ONE, maxf(dur, 0.05))
	# destello de "¡ahora!" justo cuando el golpe conecta
	tw.tween_property(fill_mat, "albedo_color", Color(1.0, 0.95, 0.85, 0.85), 0.04)
	tw.tween_property(fill_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.16)
	tw.tween_callback(root.queue_free)
	return root


## Pared baja de luz (se lee desde la cámara a ras de suelo).
static func _wall_mat(color: Color) -> StandardMaterial3D:
	return add_mat(Color(color.r, color.g, color.b, 0.3))


static func decal_circle(host: Node, pos: Vector3, radius: float, dur: float, color: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.02
	m.radial_segments = 40
	m.rings = 1
	var root := _make_decal(host, pos, 0.0, m, Vector3.ZERO, Vector3(0.05, 1.0, 0.05), dur, color)
	# borde brillante
	var ring := TorusMesh.new()
	ring.inner_radius = maxf(radius - 0.16, 0.05)
	ring.outer_radius = radius
	ring.rings = 40
	ring.ring_segments = 4
	var e := _mi(root, ring, _mat(Color(color.r * 1.2, color.g * 1.2, color.b * 1.2, 0.95)), Vector3(0, 0.02, 0))
	e.scale = Vector3(1.0, 0.15, 1.0)
	# pared baja de luz en el perímetro
	var wall := CylinderMesh.new()
	wall.top_radius = radius
	wall.bottom_radius = radius
	wall.height = 0.55 if radius < 6.0 else 0.9
	wall.radial_segments = 40
	wall.rings = 1
	wall.cap_top = false
	wall.cap_bottom = false
	_mi(root, wall, _wall_mat(color), Vector3(0, wall.height * 0.5, 0))
	return root


static func decal_rect(host: Node, pos: Vector3, yaw: float, length: float, width: float, dur: float, color: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var m := BoxMesh.new()
	m.size = Vector3(width, 0.02, length)
	var root := _make_decal(host, pos, yaw, m, Vector3(0.0, 0.0, length * 0.5), Vector3(1.0, 1.0, 0.02), dur, color)
	var edge_mat := _mat(Color(color.r * 1.2, color.g * 1.2, color.b * 1.2, 0.95))
	var wall_mat := _wall_mat(color)
	for s in [-1.0, 1.0]:
		var e := BoxMesh.new()
		e.size = Vector3(0.14, 0.03, length)
		_mi(root, e, edge_mat, Vector3(s * (width * 0.5 - 0.07), 0.02, length * 0.5))
		var w := BoxMesh.new()
		w.size = Vector3(0.02, 0.6, length)
		_mi(root, w, wall_mat, Vector3(s * width * 0.5, 0.3, length * 0.5))
	# flechas (chevrons) que indican el sentido del ataque
	var n := clampi(int(length / 5.0), 1, 8)
	for i in n:
		var z := length * (float(i) + 0.6) / float(n)
		for s in [-1.0, 1.0]:
			var c := BoxMesh.new()
			c.size = Vector3(0.12, 0.03, minf(width * 0.45, 1.6))
			_mi(root, c, edge_mat, Vector3(s * width * 0.16, 0.025, z), Vector3(0, s * -50.0, 0))
	return root


static func decal_fan(host: Node, pos: Vector3, yaw: float, rng: float, half_deg: float, dur: float, color: Color = Color(1.0, 0.25, 0.1)) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var n := 16
	for i in n:
		var a0 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i) / float(n))
		var a1 := deg_to_rad(-half_deg + 2.0 * half_deg * float(i + 1) / float(n))
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1) * rng, 0.0, cos(a1) * rng))
		st.add_vertex(Vector3(sin(a0) * rng, 0.0, cos(a0) * rng))
	var mesh := st.commit()
	var root := _make_decal(host, pos, yaw, mesh, Vector3.ZERO, Vector3(0.05, 1.0, 0.05), dur, color)
	var edge_mat := _mat(Color(color.r * 1.2, color.g * 1.2, color.b * 1.2, 0.95))
	var wall_mat := _wall_mat(color)
	for s in [-1.0, 1.0]:
		var a := deg_to_rad(s * half_deg)
		var e := BoxMesh.new()
		e.size = Vector3(0.12, 0.03, rng)
		_mi(root, e, edge_mat, Vector3(sin(a) * rng * 0.5, 0.02, cos(a) * rng * 0.5), Vector3(0, rad_to_deg(a), 0))
		var w := BoxMesh.new()
		w.size = Vector3(0.02, 0.5, rng)
		_mi(root, w, wall_mat, Vector3(sin(a) * rng * 0.5, 0.25, cos(a) * rng * 0.5), Vector3(0, rad_to_deg(a), 0))
	return root


## Línea de puntería (láser) entre dos puntos durante "dur" segundos: se estrecha y se intensifica al final.
static func laser(host: Node, from: Vector3, to: Vector3, dur: float, color: Color = Color(1.0, 0.1, 0.1, 0.85)) -> void:
	var n := Node3D.new()
	host.add_child(n)
	n.global_position = from
	var len := from.distance_to(to)
	if len < 0.1:
		n.queue_free()
		return
	n.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, len)
	_mi(n, bm, _mat(color), Vector3(0, 0, -len * 0.5))
	var halo := BoxMesh.new()
	halo.size = Vector3(0.22, 0.22, len)
	var hm := add_mat(Color(color.r, color.g * 0.5, color.b * 0.5, 0.25))
	var h := _mi(n, halo, hm, Vector3(0, 0, -len * 0.5))
	var tw := n.create_tween()
	tw.tween_property(h, "scale", Vector3(0.25, 0.25, 1.0), maxf(dur, 0.05))
	tw.tween_callback(n.queue_free)


## Material emisivo para brasas, soles, etc.
static func glow(mi: MeshInstance3D, color: Color, energy: float = 2.0) -> MeshInstance3D:
	mi.material_override = MeshKit.material(color, 0.6, color, energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Destello de aviso (brillo en el arma/ojos) visible desde lejos: estrella aditiva siempre de cara a la cámara.
static func glint(host: Node, pos: Vector3, color: Color, size: float = 0.6, dur: float = 0.35) -> void:
	var root := Node3D.new()
	host.add_child(root)
	root.global_position = pos
	var mat := add_mat(Color(color.r, color.g, color.b, 0.9))
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var sm := SphereMesh.new()
	sm.radius = size * 0.5
	sm.height = size
	sm.radial_segments = 10
	sm.rings = 5
	_mi(root, sm, mat)
	var q1 := QuadMesh.new()
	q1.size = Vector2(size * 3.2, size * 0.12)
	_mi(root, q1, mat)
	var q2 := QuadMesh.new()
	q2.size = Vector2(size * 0.12, size * 3.2)
	_mi(root, q2, mat)
	root.scale = Vector3.ONE * 0.2
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, dur * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "scale", Vector3.ONE * 0.05, dur * 0.6)
	tw.tween_callback(root.queue_free)
