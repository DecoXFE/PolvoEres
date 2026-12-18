class_name Widow
extends BossBase
## La Viuda de Hierro: locomotora negra de ~6 m con ocho patas de raíl. Punto débil: la caldera (trasera, x1.5).
## F1: embestida con faro, carbón ardiente, pisotones. F2 (50%): silbato que aturde, giro con las patas, lluvia de brasas.

const ORANGE := Color(1.0, 0.4, 0.1)
const LIFT := 0.75          # el cuerpo va alzado sobre las patas (silueta de araña a la altura de los ojos)

var _body: Node3D
var _legs: Array[Node3D] = []
var _leg_side: Array[float] = []
var _leg_front: Array[bool] = []
var _veil: Array[Node3D] = []
var _rods: Array[Node3D] = []
var _lamp: SpotLight3D
var _lamp_mesh: MeshInstance3D
var _cone_mat: StandardMaterial3D
var _cone_a: float = 0.05
var _cone_a_t: float = 0.05
var _walk: float = 0.0
var _t: float = 0.0
var _stomp: float = 0.0
var _stomp_t: float = 0.0
var _spinning: bool = false
var _smoke_t: float = 0.0
var _spark_t: float = 0.0
var _intro_done: bool = false


func _init() -> void:
	is_boss = true
	boss_id = "widow"
	display_name = "La Viuda de Hierro"
	max_health = 1300.0
	teeth_reward = 1600
	max_poise = 260.0
	stagger_time = 1.6
	move_speed = 3.5
	turn_speed = 2.2
	hurtbox_radius = 1.8
	hurtbox_height = 3.6
	knockback_resistance = 0.97
	music_track = "boss_widow"
	death_fx_scale = 3.0
	arena_radius = 17.0


## Viga entre dos puntos locales (perfil de raíl: alma + dos patines).
static func _rail(parent: Node3D, a: Vector3, b: Vector3, w: float, col: Color, flange: Color) -> void:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = (a + b) * 0.5
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	n.basis = Basis.looking_at(d.normalized(), up)
	var l := d.length()
	MeshKit.box(Vector3(w * 0.35, w, l), col, Vector3.ZERO, Vector3.ZERO, n)
	MeshKit.box(Vector3(w * 1.1, w * 0.22, l), flange, Vector3(0, w * 0.5, 0), Vector3.ZERO, n)
	MeshKit.box(Vector3(w * 1.1, w * 0.22, l), flange, Vector3(0, -w * 0.5, 0), Vector3.ZERO, n)


func _build_model(m: Node3D) -> void:
	var iron := Color("1f1b1c")
	var iron2 := Color("2b2526")
	_body = Node3D.new()
	_body.name = "Body"
	_body.position.y = LIFT
	m.add_child(_body)
	var b := _body
	# chasis y caldera
	MeshKit.box(Vector3(2.3, 0.7, 6.3), iron2, Vector3(0, 1.25, 0), Vector3.ZERO, b)
	MeshKit.cylinder(1.15, 1.15, 4.6, iron, Vector3(0, 2.55, 0.5), Vector3(90, 0, 0), b, 16)
	for z in [-1.0, 0.0, 1.0, 2.0]:
		MeshKit.cylinder(1.22, 1.22, 0.14, Palette.RUST, Vector3(0, 2.55, z), Vector3(90, 0, 0), b, 16)
	MeshKit.cylinder(1.2, 1.2, 0.5, Palette.BLACK, Vector3(0, 2.55, 2.95), Vector3(90, 0, 0), b, 16)
	MeshKit.cylinder(0.9, 0.9, 0.08, Palette.RUST.darkened(0.3), Vector3(0, 2.55, 3.22), Vector3(90, 0, 0), b, 16)   # puerta del hogar
	# número de la bestia en la placa frontal
	MeshKit.box(Vector3(0.9, 0.3, 0.05), Palette.GOLD, Vector3(0, 1.85, 3.26), Vector3.ZERO, b)
	# faro + cono de luz (se enciende al embestir: se lee desde detrás del jugador)
	_lamp_mesh = MeshKit.sphere(0.38, Color("fff2b0"), Vector3(0, 3.05, 3.3), b, 12)
	BossUtil.glow(_lamp_mesh, Color("ffe08a"), 2.5)
	MeshKit.cylinder(0.48, 0.42, 0.5, Palette.BLACK, Vector3(0, 3.05, 3.05), Vector3(90, 0, 0), b, 12)
	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0, 3.05, 3.5)
	_lamp.rotation_degrees = Vector3(-12, 180, 0)
	_lamp.spot_range = 26.0
	_lamp.spot_angle = 24.0
	_lamp.light_color = Color("ffd89a")
	_lamp.light_energy = 1.4
	b.add_child(_lamp)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.35
	cone.bottom_radius = 3.6
	cone.height = 16.0
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	_cone_mat = BossUtil.add_mat(Color(1.0, 0.85, 0.55, _cone_a))
	var cmi := MeshInstance3D.new()
	cmi.mesh = cone
	cmi.material_override = _cone_mat
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cmi.position = Vector3(0, 3.05 - 1.6, 3.5 + 7.9)
	cmi.rotation_degrees = Vector3(-78, 0, 0)
	b.add_child(cmi)
	# ojos malditos a los lados del faro y velo negro de viuda colgando del frontal
	for sx in [-1.0, 1.0]:
		BossUtil.glow(MeshKit.sphere(0.16, Palette.CURSE, Vector3(sx * 0.62, 2.62, 3.28), b, 8), Palette.CURSE, 4.0)
	var veil_col := Color(0.04, 0.035, 0.045, 0.82)
	for i in 9:
		var x := -1.2 + 2.4 * float(i) / 8.0
		if absf(x) < 0.5:
			continue
		var j := MeshKit.joint("Veil", Vector3(x, 3.95, 3.25 - absf(x) * 0.25), b)
		MeshKit.box(Vector3(0.26, 1.9, 0.03), veil_col, Vector3(0, -0.95, 0), Vector3.ZERO, j)
		MeshKit.prism(Vector3(0.26, 0.3, 0.03), veil_col, Vector3(0, -2.05, 0), Vector3(0, 0, 180), j)
		_veil.append(j)
	MeshKit.cylinder(1.25, 1.3, 0.25, veil_col, Vector3(0, 3.98, 2.6), Vector3.ZERO, b, 16)   # tocado
	# chimenea, cúpulas, campana y silbato
	MeshKit.cylinder(0.35, 0.3, 1.3, iron, Vector3(0, 3.95, 2.0), Vector3.ZERO, b, 12)
	MeshKit.cylinder(0.65, 0.35, 0.5, iron, Vector3(0, 4.75, 2.0), Vector3.ZERO, b, 12)
	BossUtil.glow(MeshKit.cylinder(0.45, 0.45, 0.05, ORANGE, Vector3(0, 5.0, 2.0), Vector3.ZERO, b, 12), ORANGE, 3.0)
	MeshKit.sphere(0.5, iron2, Vector3(0, 3.65, 0.6), b, 10)
	MeshKit.sphere(0.4, Palette.GOLD.darkened(0.3), Vector3(0, 3.6, -0.5), b, 10)
	MeshKit.cylinder(0.08, 0.12, 0.5, Palette.GOLD, Vector3(0.3, 3.9, -0.5), Vector3.ZERO, b, 6)
	MeshKit.cylinder(0.18, 0.3, 0.35, Palette.GOLD, Vector3(0, 4.15, 0.6), Vector3.ZERO, b, 8)   # campana
	# cabina con ventanas encendidas
	MeshKit.box(Vector3(2.4, 2.6, 1.9), iron, Vector3(0, 3.1, -2.2), Vector3.ZERO, b)
	MeshKit.box(Vector3(2.7, 0.2, 2.2), Palette.WOOD_DARK, Vector3(0, 4.5, -2.2), Vector3.ZERO, b)
	for sx in [-1.0, 1.0]:
		BossUtil.glow(MeshKit.box(Vector3(0.06, 0.8, 0.8), ORANGE, Vector3(sx * 1.22, 3.5, -2.2), Vector3.ZERO, b), ORANGE, 1.6)
	# caldera: resplandor trasero (punto débil, x1.5)
	var fire := MeshKit.box(Vector3(1.5, 1.3, 0.12), ORANGE, Vector3(0, 2.2, -3.2), Vector3.ZERO, b)
	BossUtil.glow(fire, ORANGE, 3.5)
	for i in 4:
		MeshKit.box(Vector3(0.08, 1.3, 0.1), Palette.BLACK, Vector3(-0.54 + i * 0.36, 2.2, -3.28), Vector3.ZERO, b)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.3, -3.7)
	l.omni_range = 8.0
	l.light_color = Color("ff8a3a")
	l.light_energy = 1.8
	b.add_child(l)
	for sx in [-1.0, 1.0]:
		for z in [-0.4, 1.2]:
			BossUtil.glow(MeshKit.box(Vector3(0.06, 0.5, 1.0), ORANGE, Vector3(sx * 1.17, 2.2, z), Vector3.ZERO, b), ORANGE, 2.0)
	# cilindros de vapor y bielas que bombean
	for sx in [-1.0, 1.0]:
		MeshKit.cylinder(0.3, 0.3, 1.4, iron2, Vector3(sx * 1.3, 1.3, 2.3), Vector3(90, 0, 0), b, 10)
		var rod := Node3D.new()
		rod.position = Vector3(sx * 1.4, 1.3, 1.0)
		b.add_child(rod)
		MeshKit.box(Vector3(0.12, 0.16, 3.0), Palette.METAL, Vector3.ZERO, Vector3.ZERO, rod)
		_rods.append(rod)
	# quitanieves con púas
	MeshKit.box(Vector3(2.3, 0.8, 0.9), iron2, Vector3(0, 1.0, 3.45), Vector3(25, 0, 0), b)
	for i in 5:
		MeshKit.prism(Vector3(0.3, 0.7, 0.3), Palette.METAL, Vector3(-0.9 + i * 0.45, 0.85, 4.0), Vector3(90, 0, 0), b)
	# velo de vapor
	for p in [Vector3(0, 5.6, 2.0), Vector3(-1.0, 3.6, 0.6), Vector3(1.0, 3.8, -0.4)]:
		MeshKit.sphere(1.3, Color(0.9, 0.92, 0.95, 0.18), p, b, 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ocho patas de raíl de araña: cadera -> rodilla alta (rueda de tren) -> punta clavada en el suelo
	var zs := [-2.3, -0.8, 0.8, 2.3]
	for side in [-1.0, 1.0]:
		for z in zs:
			var j := MeshKit.joint("Leg", Vector3(side * 1.2, 1.25 + LIFT, z), m)
			var fz: float = 0.5 * signf(z) + z * 0.2
			var knee := Vector3(side * 1.5, 2.1, fz * 0.4)
			var foot := Vector3(side * 2.8, -1.95, fz)
			_rail(j, Vector3.ZERO, knee, 0.3, Palette.METAL.darkened(0.25), Palette.RUST)
			_rail(j, knee, foot, 0.28, Palette.METAL.darkened(0.15), Palette.RUST)
			MeshKit.cylinder(0.42, 0.42, 0.16, Palette.BLACK, knee, Vector3(0, 0, 90), j, 12)   # rueda-rodilla
			MeshKit.cylinder(0.46, 0.46, 0.06, Palette.CLOTH_RED.darkened(0.2), knee + Vector3(side * 0.1, 0, 0), Vector3(0, 0, 90), j, 12)
			MeshKit.prism(Vector3(0.3, 0.55, 0.3), Palette.METAL, foot + Vector3(0, 0.02, 0), Vector3(180, 0, 0), j)
			_legs.append(j)
			_leg_side.append(side)
			_leg_front.append(z > 0.0)


func _make_body_shape() -> Shape3D:
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.6, 4.2, 6.4)
	return bs


func _body_shape_y() -> float:
	return 2.4


func _ready() -> void:
	super._ready()
	# no se frena contra el jugador al embestir (el jugador sí choca con ella)
	collision_mask = Registry.MASK_WORLD | Registry.MASK_BARRIER | Registry.MASK_ENEMY
	# el golpe de machete (a ~1 m del suelo) tiene que entrar aunque el cuerpo esté alzado
	var hb := BoxShape3D.new()
	hb.size = Vector3(4.0, 5.0, 6.8)
	_hurtbox_set(hb, 2.5)


func _reset_pose() -> void:
	_stomp_t = 0.0
	_spinning = false
	_cone_a_t = 0.05
	if _lamp != null:
		_lamp.light_energy = 1.4


func _on_phase2() -> void:
	_cone_a_t = 0.05


func _animate(delta: float) -> void:
	_t += delta
	var sp := Vector2(velocity.x, velocity.z).length()
	_walk += delta * (sp * 0.9 + (7.0 if _spinning else 0.8))
	_stomp = lerpf(_stomp, _stomp_t, clampf(10.0 * delta, 0.0, 1.0))
	var amp := 0.1 + 0.4 * clampf(sp / 5.0, 0.0, 1.0) + (0.35 if _spinning else 0.0)
	for i in _legs.size():
		var ph := _walk + float(i % 4) * PI * 0.5 + (PI if _leg_side[i] > 0.0 else 0.0)
		var rx := sin(ph) * amp
		var lift := maxf(0.0, cos(ph)) * amp * 0.6
		if _leg_front[i]:
			rx -= _stomp * 0.5
			lift += _stomp * 0.55
		_legs[i].rotation.x = rx
		_legs[i].rotation.z = _leg_side[i] * lift
	# cuerpo: cabeceo pesado, se alza antes del pisotón
	_body.position.y = LIFT + sin(_walk * 2.0) * 0.06 * amp + _stomp * 0.5
	_body.rotation.x = -_stomp * 0.12 + sin(_t * 0.9) * 0.015
	_body.rotation.z = sin(_walk) * 0.03 * amp
	for i in _rods.size():
		_rods[i].position.z = 1.0 + sin(_walk * 2.0 + float(i) * PI) * 0.35
	for i in _veil.size():
		_veil[i].rotation.x = 0.15 * clampf(sp / 8.0, 0.0, 1.0) + sin(_t * 2.1 + float(i)) * 0.06
	_cone_a = lerpf(_cone_a, _cone_a_t, clampf(8.0 * delta, 0.0, 1.0))
	_cone_mat.albedo_color.a = _cone_a * (0.85 + 0.15 * sin(_t * 23.0))
	_smoke_t -= delta
	if _smoke_t <= 0.0:
		_smoke_t = 0.45 if phase == 1 else 0.25
		Fx.spawn(&"smoke", _body.to_global(Vector3(0, 5.1, 2.0)), Vector3.UP, 1.4 if phase == 1 else 2.0)
	if phase >= 2:
		_spark_t -= delta
		if _spark_t <= 0.0:
			_spark_t = 0.7
			Fx.spawn(&"fire", _body.to_global(Vector3(0, 5.1, 2.0)), Vector3.UP, 0.8)


func take_damage(info: DamageInfo) -> bool:
	var src := info.source as Node3D
	if src != null and is_instance_valid(src):
		var to := src.global_position - global_position
		to.y = 0.0
		if to.length() > 0.1 and to.normalized().dot(forward()) < -0.3:
			info.amount *= 1.5
			Fx.spawn(&"spark", _body.to_global(Vector3(0, 2.2, -3.3)), Vector3.BACK, 1.0)
	return super.take_damage(info)


func _idle_move(delta: float) -> void:
	face_direction(direction_to_target(), delta)
	if distance_to_target() > 9.0:
		var dir := direction_to_target()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed


func _next_cooldown() -> float:
	return randf_range(1.0, 1.7) if phase == 1 else randf_range(0.6, 1.1)


func _pick_attack() -> StringName:
	if phase >= 2 and not _intro_done:
		return &"whistle"
	var pool: Array = [&"charge", &"charge", &"coal", &"coal", &"stomp"]
	if distance_to_target() < 8.0:
		pool.append(&"stomp")
	if phase >= 2:
		pool.append_array([&"whistle", &"spin", &"spin", &"embers", &"embers"])
	return _choose(pool)


func _run_attack(a: StringName) -> void:
	match a:
		&"charge": await _atk_charge()
		&"coal": await _atk_coal()
		&"stomp": await _atk_stomp()
		&"whistle": await _atk_whistle()
		&"spin": await _atk_spin()
		&"embers": await _atk_embers()


func _atk_charge() -> void:
	# el faro se enciende de golpe y el cono de luz apunta al jugador: aviso clarísimo desde la cámara baja
	_lamp.light_energy = 7.0
	_cone_a_t = 0.32
	BossUtil.glint(fx_root(), _lamp_mesh.global_position + forward() * 0.4, Color(1.0, 0.9, 0.6), 1.6, 0.6)
	Audio.play(&"train_steam", global_position)
	if not await _wait(0.9, 2.5):
		return
	var yaw := rotation.y
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	BossUtil.decal_rect(fx_root(), global_position, yaw, 32.0, 4.8, 0.9, ORANGE)
	Audio.play(&"train_whistle", global_position)
	for sx in [-1.0, 1.0]:
		Fx.spawn(&"smoke", global_position + right * sx * 1.6 + Vector3.UP * 1.5, Vector3.UP, 1.5)
	if not await _wait(0.9):
		return
	var speed := 4.0
	var t := 0.0
	var hit := false
	while t < 2.0:
		var dt := get_physics_process_delta_time()
		speed = minf(speed + 40.0 * dt, 22.0)
		_move_vel = dir * speed
		if not hit and is_target_valid():
			var rel := target.global_position - global_position
			var z := rel.dot(dir)
			var x := rel.dot(right)
			if z > -3.3 and z < 4.2 and absf(x) < 2.4:
				hit = BossUtil.damage_player(self, 40.0, &"melee", 14.0, 60.0, false)
		var off := global_position - home_position
		off.y = 0.0
		if off.length() > 17.5 and off.dot(dir) > 0.0:
			break
		if int(t * 10.0) != int((t + dt) * 10.0):
			Fx.spawn(&"step_dust", global_position + right * 2.6, Vector3.UP, 1.6)
			Fx.spawn(&"step_dust", global_position - right * 2.6, Vector3.UP, 1.6)
		if not await _frame():
			return
		t += dt
	_move_vel = Vector3.ZERO
	_cone_a_t = 0.05
	Game.shake(0.8, 0.5)
	Audio.play(&"hit_metal", global_position)
	Fx.spawn(&"dust", global_position + dir * 3.0, Vector3.UP, 3.0)
	_lamp.light_energy = 1.4
	Fx.spawn(&"smoke", _body.to_global(Vector3(0, 2.4, -3.4)), Vector3.UP, 2.5)
	await _wait(1.8)


func _atk_coal() -> void:
	var n := 3 if phase == 1 else 5
	BossUtil.glint(fx_root(), _body.to_global(Vector3(0, 5.1, 2.0)), ORANGE, 1.4, 0.55)
	if not await _wait(0.6, 1.5):
		return
	Audio.play(&"train_steam", global_position)
	for i in n:
		if not is_target_valid():
			return
		var land := target.global_position
		if i > 0:
			land += Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
		land.y = 0.0
		BossUtil.decal_circle(fx_root(), land, 2.2, 1.2, ORANGE)
		var lump := MeshKit.sphere(0.45, Palette.BLACK, Vector3.ZERO, null, 8)
		BossUtil.glow(lump, ORANGE, 2.5)
		lob(_body.to_global(Vector3(0, 5.0, 2.0)), land, 1.2, lump, _coal_land.bind(land), 7.0)
		Fx.spawn(&"fire", _body.to_global(Vector3(0, 5.0, 2.0)), Vector3.UP, 1.2)
		if not await _wait(0.45, 1.0):
			return
	await _wait(1.4)


func _coal_land(pos: Vector3) -> void:
	if dead:
		return
	Combat.explode(self, pos + Vector3.UP * 0.5, 2.4, 20.0 * GameState.difficulty_multiplier(), self, false, "enemy")
	spawn_zone(pos, 2.0, 6.0, 7.0)


func _atk_stomp() -> void:
	var count := 1 if phase == 1 else 3
	for i in count:
		var r := 5.5 + float(i) * 1.5
		var center := global_position + forward() * 1.5
		BossUtil.decal_circle(fx_root(), center, r, 0.9, Color(1.0, 0.2, 0.1))
		_stomp_t = 1.0
		Audio.play(&"train_steam", global_position)
		if not await _wait(0.9, 1.0):
			return
		_stomp_t = 0.0
		Game.shake(0.7, 0.3)
		Fx.spawn(&"explosion", center, Vector3.UP, 1.2)
		Audio.play(&"hit_metal", global_position)
		Fx.spawn(&"dust", center, Vector3.UP, r / 3.0)
		if is_target_valid() and BossUtil.in_circle(target.global_position, center, r):
			BossUtil.damage_player(self, 26.0, &"melee", 10.0, 40.0, false, center)
		if not await _wait(0.35):
			return
	await _wait(0.8)


func _atk_whistle() -> void:
	_intro_done = true
	Audio.play(&"train_whistle", global_position)
	Fx.spawn(&"smoke", to_global(Vector3(0, 4.8, 2.0)), Vector3.UP, 3.0)
	BossUtil.decal_circle(fx_root(), global_position, 16.0, 1.3, Color(0.7, 0.3, 1.0))
	BossUtil.glint(fx_root(), _body.to_global(Vector3(0.3, 4.3, -0.5)), Color(0.8, 0.5, 1.0), 2.0, 1.2)
	if not await _wait(1.3):
		return
	Game.shake(0.8, 0.8)
	_shock_ring(16.0, Color(0.75, 0.45, 1.0, 0.6))
	if is_target_valid() and distance_to_target() < 16.0:
		BossUtil.damage_player(self, 12.0, &"melee", 3.0, 120.0, false)
		var p := Game.get_player()
		if p != null and p.has_method("apply_stun"):
			p.call("apply_stun", 1.3)
	await _wait(0.8)


## Onda expansiva visible (anillo vertical que se abre hasta "r" metros).
func _shock_ring(r: float, col: Color) -> void:
	var root := Node3D.new()
	fx_root().add_child(root)
	root.global_position = global_position
	var wall := CylinderMesh.new()
	wall.top_radius = 1.0
	wall.bottom_radius = 1.0
	wall.height = 2.2
	wall.radial_segments = 40
	wall.rings = 1
	wall.cap_top = false
	wall.cap_bottom = false
	var mat := BossUtil.add_mat(col)
	var mi := MeshInstance3D.new()
	mi.mesh = wall
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 1.1
	root.add_child(mi)
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3(r, 1.0, r), 0.45).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(root.queue_free)


func _atk_spin() -> void:
	BossUtil.decal_circle(fx_root(), global_position, 7.0, 0.9, Color(1.0, 0.2, 0.1))
	Audio.play(&"train_steam", global_position)
	if not await _wait(0.9):
		return
	_spinning = true
	var t := 0.0
	var tick := 0.0
	while t < 2.6:
		var dt := get_physics_process_delta_time()
		rotation.y += 6.0 * dt
		_move_vel = direction_to_target() * 2.5
		tick -= dt
		if tick <= 0.0 and is_target_valid() and BossUtil.in_circle(target.global_position, global_position, 7.0):
			tick = 0.45
			BossUtil.damage_player(self, 16.0, &"melee", 8.0, 30.0, false)
		var a := rotation.y * 2.0
		Fx.spawn(&"dust", global_position + Vector3(sin(a) * 6.0, 0.2, cos(a) * 6.0), Vector3.UP, 0.8)
		if not await _frame():
			_spinning = false
			return
		t += dt
	_spinning = false
	_move_vel = Vector3.ZERO
	await _wait(1.0)


func _atk_embers() -> void:
	for i in 10:
		var pos := Vector3.ZERO
		if i % 3 == 0 and is_target_valid():
			pos = target.global_position
		else:
			var a := randf() * TAU
			var r := sqrt(randf()) * 16.0
			pos = home_position + Vector3(sin(a) * r, 0.0, cos(a) * r)
		pos.y = 0.0
		BossUtil.decal_circle(fx_root(), pos, 2.0, 1.0, ORANGE)
		var ember := MeshKit.sphere(0.4, ORANGE, Vector3.ZERO, null, 8)
		BossUtil.glow(ember, ORANGE, 3.0)
		lob(pos + Vector3.UP * 14.0, pos, 1.0, ember, _ember_land.bind(pos), 0.0)
		if not await _wait(0.28):
			return
	await _wait(1.2)


func _ember_land(pos: Vector3) -> void:
	if dead:
		return
	Combat.explode(self, pos + Vector3.UP * 0.4, 2.0, 18.0 * GameState.difficulty_multiplier(), self, false, "enemy")
