extends Node
## Efectos visuales globales (autoload "Fx"). API ESTABLE.
##   Fx.spawn(&"blood", posicion, normal, escala)
##   Fx.bullet_trail(desde, hasta)
##   Fx.damage_number(posicion, cantidad, critico)
## Tipos: blood, dust, muzzle, spark, explosion, teeth, heal, parry, critical, impact,
##        fire, smoke, curse, deadeye_mark, step_dust, campfire_rest, boss_death
## Partículas CPU de un solo disparo (baratas) que se liberan solas. Un tipo desconocido se ignora.

const MAX_ACTIVE := 70
const LOW_PRIORITY: Array[StringName] = [&"dust", &"step_dust", &"smoke", &"impact"]

var _active := 0
var _cube: BoxMesh
var _ball: SphereMesh
var _ring: TorusMesh
var _mat_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cube = BoxMesh.new()
	_cube.size = Vector3.ONE * 0.12
	_ball = SphereMesh.new()
	_ball.radius = 0.1
	_ball.height = 0.2
	_ball.radial_segments = 6
	_ball.rings = 3
	_ring = TorusMesh.new()
	_ring.inner_radius = 0.9
	_ring.outer_radius = 1.0
	_ring.rings = 12
	_ring.ring_segments = 4


# ---------------------------------------------------------------- API
func spawn(kind: StringName, position: Vector3, normal: Vector3 = Vector3.UP, scale: float = 1.0) -> void:
	if not is_inside_tree():
		return
	if _active >= MAX_ACTIVE and LOW_PRIORITY.has(kind):
		return
	var n := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var root := Node3D.new()
	root.position = position
	add_child(root)
	var life := 1.0
	match kind:
		&"blood":
			_burst(root, 14, 0.55, _cube, Color("8a1014"), Color("3a0508"), 2.0, 5.0, 55.0, -14.0, 0.6, 1.4, n, scale, false)
			life = 0.7
		&"dust", &"step_dust":
			var cnt := 4 if kind == &"step_dust" else 10
			_burst(root, cnt, 0.8, _ball, Color(0.78, 0.62, 0.42, 0.7), Color(0.78, 0.62, 0.42, 0.0), 0.4, 1.6, 70.0, 0.6, 0.5, 1.4, Vector3.UP, scale * (0.6 if kind == &"step_dust" else 1.0), true)
			life = 1.0
		&"muzzle":
			_flash(root, Color(1.0, 0.85, 0.45), 0.35 * scale, 0.06, 3.0)
			_burst(root, 6, 0.18, _cube, Color(1.0, 0.8, 0.3), Color(1.0, 0.4, 0.1, 0.0), 4.0, 9.0, 18.0, 0.0, 0.5, 1.0, n, scale, false, true)
			life = 0.3
		&"spark":
			_burst(root, 9, 0.35, _cube, Color(1.0, 0.9, 0.5), Color(1.0, 0.5, 0.1, 0.0), 3.0, 8.0, 80.0, -12.0, 0.4, 0.9, n, scale, false, true)
			life = 0.5
		&"impact":
			_burst(root, 5, 0.5, _ball, Color(0.7, 0.58, 0.42, 0.7), Color(0.7, 0.58, 0.42, 0.0), 0.8, 2.5, 60.0, 0.0, 0.4, 1.0, n, scale, true)
			_burst(root, 5, 0.3, _cube, Color(1.0, 0.85, 0.5), Color(1.0, 0.5, 0.1, 0.0), 3.0, 7.0, 60.0, -12.0, 0.3, 0.7, n, scale, false, true)
			life = 0.7
		&"explosion":
			_flash(root, Color(1.0, 0.7, 0.3), 4.0 * scale, 0.35, 6.0)
			_burst(root, 26, 0.8, _ball, Color(1.0, 0.65, 0.15), Color(0.8, 0.15, 0.05, 0.0), 2.0, 8.0, 180.0, 1.0, 1.5, 4.0, Vector3.UP, scale, true, true)
			_burst(root, 18, 1.8, _ball, Color(0.2, 0.18, 0.17, 0.8), Color(0.15, 0.14, 0.13, 0.0), 1.0, 4.0, 150.0, 2.0, 2.0, 5.0, Vector3.UP, scale, true)
			_burst(root, 24, 0.9, _cube, Color(1.0, 0.85, 0.4), Color(1.0, 0.4, 0.1, 0.0), 6.0, 15.0, 180.0, -10.0, 0.5, 1.2, Vector3.UP, scale, false, true)
			_ring_wave(root, Color(1.0, 0.8, 0.5, 0.8), 5.0 * scale, 0.35)
			life = 2.2
		&"teeth":
			_burst(root, 10, 0.9, _cube, Color(1.0, 0.82, 0.25), Color(1.0, 0.7, 0.1, 0.0), 2.5, 5.0, 40.0, -9.0, 0.6, 1.1, Vector3.UP, scale, false, true)
			life = 1.1
		&"heal":
			_burst(root, 18, 1.1, _ball, Color(0.7, 1.0, 0.5, 0.9), Color(1.0, 0.9, 0.4, 0.0), 0.6, 1.6, 25.0, 0.5, 0.3, 0.8, Vector3.UP, scale, true, true, 0.7)
			life = 1.3
		&"parry":
			_flash(root, Color(1.0, 0.95, 0.8), 0.6 * scale, 0.1, 3.5)
			_burst(root, 14, 0.4, _cube, Color(1.0, 0.95, 0.7), Color(1.0, 0.8, 0.3, 0.0), 4.0, 10.0, 180.0, -3.0, 0.5, 1.0, Vector3.UP, scale, false, true)
			_ring_wave(root, Color(1.0, 0.95, 0.7, 0.9), 1.6 * scale, 0.22)
			life = 0.6
		&"critical":
			_flash(root, Color(1.0, 0.85, 0.3), 0.7 * scale, 0.12, 3.0)
			_burst(root, 16, 0.45, _cube, Color(1.0, 0.9, 0.4), Color(1.0, 0.6, 0.1, 0.0), 4.0, 11.0, 180.0, -4.0, 0.5, 1.1, Vector3.UP, scale, false, true)
			_ring_wave(root, Color(1.0, 0.85, 0.3, 0.9), 1.2 * scale, 0.2)
			life = 0.6
		&"fire":
			_burst(root, 14, 0.9, _ball, Color(1.0, 0.65, 0.15, 0.9), Color(0.9, 0.2, 0.05, 0.0), 0.8, 2.0, 25.0, 1.5, 0.5, 1.3, Vector3.UP, scale, true, true)
			life = 1.1
		&"smoke":
			_burst(root, 8, 1.6, _ball, Color(0.25, 0.23, 0.22, 0.7), Color(0.25, 0.23, 0.22, 0.0), 0.5, 1.2, 25.0, 0.8, 1.0, 2.4, Vector3.UP, scale, true)
			life = 1.8
		&"curse":
			_burst(root, 12, 1.2, _ball, Color(0.72, 1.0, 0.35, 0.9), Color(0.3, 0.8, 0.2, 0.0), 0.5, 1.5, 30.0, 0.6, 0.3, 0.8, Vector3.UP, scale, true, true)
			life = 1.4
		&"deadeye_mark":
			var r := _ring_wave(root, Color(1.0, 0.8, 0.2, 0.95), 0.9 * scale, 0.35)
			r.rotation_degrees.x = 90.0
			_flash(root, Color(1.0, 0.8, 0.2), 0.3 * scale, 0.2, 1.5)
			life = 0.5
		&"campfire_rest":
			_flash(root, Color(1.0, 0.6, 0.25), 5.0 * scale, 0.9, 4.0)
			_burst(root, 30, 1.8, _cube, Color(1.0, 0.7, 0.25), Color(1.0, 0.3, 0.05, 0.0), 1.0, 3.5, 35.0, 0.8, 0.4, 0.9, Vector3.UP, scale, false, true)
			life = 2.0
		&"boss_death":
			_flash(root, Color(1.0, 0.95, 0.8), 14.0 * scale, 1.2, 9.0)
			_burst(root, 50, 2.0, _cube, Color(1.0, 0.85, 0.35), Color(1.0, 0.5, 0.1, 0.0), 4.0, 16.0, 180.0, -3.0, 0.8, 2.0, Vector3.UP, scale, false, true)
			_burst(root, 24, 2.4, _ball, Color(0.15, 0.13, 0.13, 0.8), Color(0.1, 0.1, 0.1, 0.0), 1.0, 5.0, 180.0, 1.5, 3.0, 8.0, Vector3.UP, scale, true)
			_ring_wave(root, Color(1.0, 0.95, 0.8, 0.9), 16.0 * scale, 0.9)
			_ring_wave(root, Color(1.0, 0.7, 0.3, 0.7), 10.0 * scale, 1.4)
			Events.camera_shake.emit(1.0, 1.0)
			life = 2.8
		_:
			root.queue_free()
			return
	_active += 1
	get_tree().create_timer(life + 0.3, true, false, true).timeout.connect(_release.bind(root))


func bullet_trail(from: Vector3, to: Vector3, color: Color = Color(1.0, 0.85, 0.5)) -> void:
	if not is_inside_tree():
		return
	var dist := from.distance_to(to)
	if dist < 0.05:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, dist)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = (from + to) * 0.5
	var up := Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT
	mi.look_at(to, up)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.08)
	tw.tween_callback(mi.queue_free)


func damage_number(position: Vector3, amount: float, critical: bool = false) -> void:
	if not is_inside_tree():
		return
	var l := Label3D.new()
	l.text = str(int(round(amount))) + ("!" if critical else "")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.pixel_size = 0.008 if critical else 0.0055
	l.font_size = 72 if critical else 56
	l.outline_size = 14
	l.outline_modulate = Color(0.1, 0.04, 0.02)
	l.modulate = Color("ffcf4a") if critical else Color("f3ece0")
	l.render_priority = 10
	add_child(l)
	l.position = position + Vector3(randf_range(-0.3, 0.3), 0.2, randf_range(-0.2, 0.2))
	var rise := 1.6 if critical else 1.1
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	if critical:
		l.scale = Vector3.ONE * 0.5
		tw.tween_property(l, "scale", Vector3.ONE * 1.2, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y + rise, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


# ---------------------------------------------------------------- utilidades
func _release(node: Node) -> void:
	_active = maxi(0, _active - 1)
	if is_instance_valid(node):
		node.queue_free()


func _material(emissive: bool) -> StandardMaterial3D:
	if _mat_cache.has(emissive):
		return _mat_cache[emissive]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_cache[emissive] = m
	return m


## Ráfaga de partículas. grow: las partículas crecen (humo/polvo). additive: brillo aditivo.
func _burst(parent: Node3D, count: int, life: float, mesh: Mesh, c0: Color, c1: Color, vmin: float, vmax: float, spread: float, gravity: float, smin: float, smax: float, dir: Vector3, scale: float, grow: bool, additive: bool = false, radius: float = 0.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = count
	p.lifetime = life
	p.explosiveness = 0.95
	p.mesh = mesh
	p.material_override = _material(additive)
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin * scale
	p.initial_velocity_max = vmax * scale
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = 0.5
	p.damping_max = 2.0 if grow else 1.0
	p.scale_amount_min = smin * scale
	p.scale_amount_max = smax * scale
	if radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius * scale
	if grow:
		var cv := Curve.new()
		cv.add_point(Vector2(0.0, 0.4))
		cv.add_point(Vector2(1.0, 1.6))
		p.scale_amount_curve = cv
	else:
		var cv2 := Curve.new()
		cv2.add_point(Vector2(0.0, 1.0))
		cv2.add_point(Vector2(1.0, 0.2))
		p.scale_amount_curve = cv2
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.emitting = true
	return p


## Destello: bola brillante + luz puntual que se apagan rápido.
func _flash(parent: Node3D, color: Color, size: float, time: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = maxf(3.0, size * 3.0)
	l.shadow_enabled = false
	parent.add_child(l)
	var mi := MeshInstance3D.new()
	mi.mesh = _ball
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * size * 4.0
	parent.add_child(mi)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(l, "light_energy", 0.0, time)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	tw.tween_property(mi, "scale", Vector3.ONE * size * 7.0, time).set_ease(Tween.EASE_OUT)


## Onda de choque: anillo plano que se expande y se desvanece.
func _ring_wave(parent: Node3D, color: Color, max_scale: float, time: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * 0.2
	parent.add_child(mi)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * max_scale, time).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	return mi
