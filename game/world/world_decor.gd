class_name WorldDecor
extends Node3D
## Decoración viva del mundo: interiores, faroles, molino, tren siniestrado, tótems, cuervos, niebla,
## remolinos, matojos rodantes y relámpagos. World lo crea y llama a build(). Todo es visual (casi sin colisión).

const SAND_DUST := Color("d8b27a")

class Crow:
	var node: Node3D
	var wl: Node3D
	var wr: Node3D
	var perched: bool = false
	var state: int = 0 # 0 posado, 1 huyendo, 2 oculto
	var home: Vector3 = Vector3.ZERO
	var center: Vector3 = Vector3.ZERO
	var radius: float = 12.0
	var height: float = 8.0
	var phase: float = 0.0
	var speed: float = 0.5
	var timer: float = 0.0

class Spring:
	var node: Node3D
	var ang: float = 0.0
	var vel: float = 0.0
	var sign: float = 1.0
	var axis_pos: Vector3 = Vector3.ZERO # posición global de referencia para detectar al jugador

var rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _zone: String = ""
var _player: Node3D = null
var _soft: GradientTexture2D
var _crows: Array[Crow] = []
var _springs: Array[Spring] = []
var _weeds: Array[Node3D] = []
var _weed_phase: Array[float] = []
var _lanterns: Array[Node3D] = []
var _fog: Array[MeshInstance3D] = []
var _fog_base: Array[Vector3] = []
var _devils: Array[Node3D] = []
var _devil_cfg: Array[Vector3] = []
var _flick: Array[OmniLight3D] = []
var _flick_base: Array[float] = []
var _arena_lights: Array[OmniLight3D] = []
var _arena_base: Array[float] = []
var _rotor: Node3D
var _bell: Node3D
var _bell_church: Vector3 = Vector3.ZERO
var _bell_timer: float = 20.0
var _bell_swings: float = 0.0
var _flash: DirectionalLight3D
var _flash_timer: float = 6.0
var _in_arena: bool = false


# ================================================================ utilidades
func _anchor(pos: Vector3, rot_y: float) -> Node3D:
	var a := Node3D.new()
	a.position = pos
	a.rotation_degrees.y = rot_y
	add_child(a)
	return a


func _glow(c: Color, energy: float = 2.0) -> StandardMaterial3D:
	return MeshKit.material(c, 0.6, c, energy)


func _emit_box(size: Vector3, c: Color, pos: Vector3, parent: Node3D, energy: float = 2.0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshKit.box(size, c, pos, rot, parent)
	mi.material_override = _glow(c, energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _light(parent: Node3D, pos: Vector3, c: Color, energy: float, rng_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = energy
	l.omni_range = rng_m
	l.position = pos
	l.shadow_enabled = false
	parent.add_child(l)
	return l


func _multimesh(mesh: Mesh, mat: Material, xf: Array[Transform3D], parent: Node3D) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _soft_texture() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 64
		_soft.height = 64
	return _soft


func _soft_mat(c: Color, billboard: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _soft_texture()
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return m


func _smoke(parent: Node3D, pos: Vector3, c: Color, amount: int, vel: float, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = _soft_mat(Color(1, 1, 1, 1), true)
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.6, 0.2, 0)
	p.initial_velocity_min = vel * 0.7
	p.initial_velocity_max = vel
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 2.2))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(c.r, c.g, c.b, 0.0))
	ramp.add_point(0.2, Color(c.r, c.g, c.b, c.a))
	ramp.set_color(ramp.get_point_count() - 1, Color(c.r, c.g, c.b, 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


# ================================================================ API
func setup() -> void:
	rng.seed = 4242


func build() -> void:
	_build_town()
	_build_windmill()
	_build_cemetery()
	_build_canyon()
	_build_mesa()
	_build_crows()
	_build_weeds()
	_build_devils()
	_build_lightning()


func set_zone(z: String) -> void:
	_zone = z


func set_arena(on: bool) -> void:
	_in_arena = on
	for i in _arena_lights.size():
		var tw := create_tween()
		tw.tween_property(_arena_lights[i], "light_energy", _arena_base[i] * (1.6 if on else 1.0), 1.5)


# ================================================================ pueblo
func _building_glimpse(a: Node3D, z: float, kind: String) -> void:
	var zf := z + 0.12
	match kind:
		"saloon":
			_emit_box(Vector3(1.3, 2.3, 0.04), Color("ffb347"), Vector3(0, 1.2, zf), a, 1.6)
			MeshKit.box(Vector3(1.3, 0.12, 0.05), Palette.WOOD_DARK, Vector3(0, 1.45, zf + 0.04), Vector3.ZERO, a)
			for i in 6:
				var bc := Color("3a8a4a") if i % 2 == 0 else Color("a8401f")
				MeshKit.box(Vector3(0.09, 0.28, 0.04), bc, Vector3(-0.45 + i * 0.18, 1.62, zf + 0.05), Vector3.ZERO, a)
			MeshKit.box(Vector3(1.3, 0.62, 0.06), Palette.WOOD_DARK, Vector3(0, 0.45, zf + 0.06), Vector3.ZERO, a)
			MeshKit.sphere(0.16, Palette.BONE, Vector3(-0.35, 1.0, zf + 0.08), a, 6)
			MeshKit.box(Vector3(0.3, 0.5, 0.06), Palette.BLACK, Vector3(-0.35, 0.72, zf + 0.07), Vector3.ZERO, a)
			MeshKit.sphere(0.14, Palette.BONE, Vector3(0.3, 1.0, zf + 0.08), a, 6)
			MeshKit.box(Vector3(0.28, 0.5, 0.06), Palette.CLOTH_RED, Vector3(0.3, 0.72, zf + 0.07), Vector3.ZERO, a)
			MeshKit.cylinder(0.3, 0.3, 0.04, Palette.BLACK, Vector3(0, 2.15, zf + 0.05), Vector3(90, 0, 0), a, 8)
			_swing_doors(a, z)
		"sheriff":
			_emit_box(Vector3(1.3, 2.3, 0.04), Color("d9a24a"), Vector3(0, 1.2, zf), a, 1.0)
			for i in 7:
				MeshKit.box(Vector3(0.05, 2.3, 0.05), Palette.BLACK, Vector3(-0.54 + i * 0.18, 1.2, zf + 0.05), Vector3.ZERO, a)
			MeshKit.box(Vector3(1.3, 0.06, 0.05), Palette.BLACK, Vector3(0, 1.2, zf + 0.05), Vector3.ZERO, a)
			MeshKit.box(Vector3(0.22, 0.22, 0.05), Palette.GOLD, Vector3(0, 2.6, zf + 0.04), Vector3(0, 0, 45), a)
			_light(a, Vector3(0, 2.2, z + 1.8), Color("ffc070"), 0.7, 6.0)
		"funeral":
			_emit_box(Vector3(1.3, 2.3, 0.04), Color("6fe08a"), Vector3(0, 1.2, zf), a, 0.9)
			MeshKit.box(Vector3(0.55, 1.7, 0.06), Palette.WOOD_DARK, Vector3(-0.1, 1.05, zf + 0.06), Vector3(0, 0, 4), a)
			MeshKit.box(Vector3(0.12, 0.9, 0.05), Palette.BONE, Vector3(-0.1, 1.05, zf + 0.1), Vector3(0, 0, 4), a)
			MeshKit.box(Vector3(0.5, 0.1, 0.05), Palette.BONE, Vector3(-0.1, 1.4, zf + 0.1), Vector3(0, 0, 4), a)
			_light(a, Vector3(0, 2.0, z + 1.8), Color("7affa0"), 0.8, 6.0)
		"church":
			_emit_box(Vector3(1.4, 2.3, 0.04), Color("ff9a4a"), Vector3(0, 1.2, zf), a, 1.4)
			for i in 3:
				MeshKit.box(Vector3(1.3 - i * 0.28, 0.1, 0.05), Palette.WOOD_DARK, Vector3(0, 0.3 + i * 0.28, zf + 0.04 + i * 0.01), Vector3.ZERO, a)
			MeshKit.box(Vector3(0.08, 0.9, 0.05), Palette.GOLD, Vector3(0, 1.7, zf + 0.05), Vector3.ZERO, a)
			MeshKit.box(Vector3(0.4, 0.08, 0.05), Palette.GOLD, Vector3(0, 1.9, zf + 0.05), Vector3.ZERO, a)
			for sx in [-0.5, -0.25, 0.25, 0.5]:
				_emit_box(Vector3(0.05, 0.14, 0.05), Color("fff0a0"), Vector3(sx, 1.1, zf + 0.06), a, 3.0)
			MeshKit.prism(Vector3(1.6, 0.7, 0.2), Palette.BLACK, Vector3(0, 2.55, zf), Vector3.ZERO, a)
			_light(a, Vector3(0, 2.0, z + 1.6), Color("ffa860"), 0.9, 7.0)
		"armory":
			_emit_box(Vector3(1.3, 2.3, 0.04), Color("e0a050"), Vector3(0, 1.2, zf), a, 1.0)
			for i in 4:
				MeshKit.box(Vector3(0.06, 1.2, 0.05), Palette.WOOD_DARK, Vector3(-0.45 + i * 0.3, 1.3, zf + 0.05), Vector3(0, 0, 8 - i * 4), a)
		"stable":
			_emit_box(Vector3(1.3, 2.3, 0.04), Color("b08040"), Vector3(0, 1.2, zf), a, 0.7)
			MeshKit.box(Vector3(1.0, 0.5, 0.2), Color("d9b860"), Vector3(0, 0.3, zf + 0.12), Vector3.ZERO, a)


func _swing_doors(a: Node3D, z: float) -> void:
	# Puertas batientes del saloon: se mecen cuando el jugador pasa cerca y con el viento
	for sx in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(sx * 0.68, 1.2, z + 0.32)
		a.add_child(hinge)
		MeshKit.box(Vector3(0.66, 1.0, 0.06), Palette.WOOD, Vector3(-sx * 0.33, 0, 0), Vector3.ZERO, hinge)
		MeshKit.box(Vector3(0.5, 0.08, 0.07), Palette.WOOD_DARK, Vector3(-sx * 0.33, 0.2, 0), Vector3.ZERO, hinge)
		var s := Spring.new()
		s.node = hinge
		s.sign = sx
		_springs.append(s)


func _lantern(parent: Node3D, pos: Vector3, with_light: bool) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	MeshKit.box(Vector3(0.02, 0.5, 0.02), Palette.BLACK, Vector3(0, -0.25, 0), Vector3.ZERO, pivot)
	MeshKit.box(Vector3(0.3, 0.06, 0.3), Palette.BLACK, Vector3(0, -0.52, 0), Vector3.ZERO, pivot)
	_emit_box(Vector3(0.24, 0.32, 0.24), Color("ffc070"), Vector3(0, -0.72, 0), pivot, 3.0)
	MeshKit.box(Vector3(0.3, 0.06, 0.3), Palette.BLACK, Vector3(0, -0.92, 0), Vector3.ZERO, pivot)
	if with_light:
		var l := _light(pivot, Vector3(0, -1.0, 0), Color("ffa24a"), 1.3, 11.0)
		_flick.append(l)
		_flick_base.append(1.3)
	_lanterns.append(pivot)
	return pivot


func _build_town() -> void:
	# Interiores visibles por las puertas
	var saloon := _anchor(Vector3(-16, 0, -72), 90.0)
	_building_glimpse(saloon, 6.0, "saloon")
	var church := _anchor(Vector3(-18, 0, -98), 90.0)
	_building_glimpse(church, 11.5, "church")
	_building_glimpse(_anchor(Vector3(18, 0, -104), -90.0), 5.0, "sheriff")
	_building_glimpse(_anchor(Vector3(20, 0, -66), -90.0), 4.5, "funeral")
	_building_glimpse(_anchor(Vector3(-16, 0, -50), 90.0), 4.0, "armory")
	_building_glimpse(_anchor(Vector3(18, 0, -46), -90.0), 4.0, "stable")
	# Campana de la iglesia (cuelga delante del campanario)
	_bell_church = Vector3(-18 + 11.6, 10.9, -98)
	var frame := _anchor(Vector3(-18, 0, -98), 90.0)
	MeshKit.box(Vector3(0.2, 2.6, 0.2), Palette.WOOD_DARK, Vector3(-0.9, 10.2, 11.7), Vector3.ZERO, frame)
	MeshKit.box(Vector3(0.2, 2.6, 0.2), Palette.WOOD_DARK, Vector3(0.9, 10.2, 11.7), Vector3.ZERO, frame)
	MeshKit.box(Vector3(2.0, 0.22, 0.22), Palette.WOOD_DARK, Vector3(0, 11.5, 11.7), Vector3.ZERO, frame)
	_bell = Node3D.new()
	_bell.position = Vector3(0, 11.4, 11.7)
	frame.add_child(_bell)
	var bm := MeshKit.cylinder(0.12, 0.55, 0.8, Palette.GOLD, Vector3(0, -0.5, 0), Vector3.ZERO, _bell, 10)
	bm.material_override = MeshKit.material(Palette.GOLD, 0.35, Palette.GOLD, 0.4)
	MeshKit.sphere(0.1, Palette.BLACK, Vector3(0, -0.95, 0), _bell, 6)
	# Faroles colgantes sobre la calle mayor
	var street := Node3D.new()
	add_child(street)
	var i: int = 0
	for z in [-58.0, -70.0, -82.0, -94.0, -106.0]:
		MeshKit.box(Vector3(0.14, 4.4, 0.14), Palette.WOOD_DARK, Vector3(-7.4, 2.2, z), Vector3.ZERO, street)
		MeshKit.box(Vector3(0.14, 4.4, 0.14), Palette.WOOD_DARK, Vector3(7.4, 2.2, z), Vector3.ZERO, street)
		MeshKit.box(Vector3(14.8, 0.04, 0.04), Palette.BLACK, Vector3(0, 4.35, z), Vector3.ZERO, street)
		_lantern(street, Vector3(0, 4.35, z), true)
		_lantern(street, Vector3(-7.4, 4.0, z), i % 2 == 0)
		_lantern(street, Vector3(7.4, 4.0, z), i % 2 == 1)
		i += 1
	# Carteles colgantes
	_hang_sign(Vector3(-9.2, 3.3, -66), "PIANO\nY TRAGO", 90.0)
	_hang_sign(Vector3(-9.2, 3.0, -46), "BALAS", 90.0)
	_hang_sign(Vector3(11.2, 3.0, -41), "HENO", -90.0)
	_hang_sign(Vector3(9.5, 3.2, -62), "ÚLTIMA\nVOLUNTAD", -90.0)
	# Heno, abrevadero y cajas en el pueblo
	for p in [Vector3(12.5, 0, -43), Vector3(13.2, 0, -44.2), Vector3(-9.6, 0, -78), Vector3(9.5, 0, -52)]:
		MeshKit.static_cylinder(self, 0.55, 0.7, Vector3(p.x, 0.35, p.z), Color("c8a850"))
	MeshKit.static_box(self, Vector3(2.6, 0.7, 0.8), Vector3(10.2, 0.35, -56), Palette.WOOD_DARK)
	MeshKit.box(Vector3(2.4, 0.1, 0.6), Color("3a5a6a"), Vector3(10.2, 0.68, -56), Vector3.ZERO, self)
	for p in [Vector3(-9.5, 0, -62), Vector3(9.4, 0, -100.5), Vector3(-9.8, 0, -90)]:
		MeshKit.static_box(self, Vector3(0.9, 0.9, 0.9), Vector3(p.x, 0.45, p.z), Palette.WOOD, Vector3(0, rng.randf_range(0, 40), 0))
	# Esqueleto sentado en la plaza del sheriff
	MeshKit.sphere(0.2, Palette.BONE, Vector3(5.5, 0.95, -112), self, 6)
	MeshKit.box(Vector3(0.4, 0.7, 0.25), Palette.CLOTH_BLUE, Vector3(5.5, 0.5, -112), Vector3(0, 0, 8), self)


func _hang_sign(pos: Vector3, text: String, rot: float) -> void:
	var a := _anchor(pos, rot)
	MeshKit.box(Vector3(0.05, 0.05, 1.3), Palette.BLACK, Vector3(0, 0.3, 0), Vector3.ZERO, a)
	MeshKit.box(Vector3(0.04, 0.3, 0.04), Palette.BLACK, Vector3(0, 0.15, -0.5), Vector3.ZERO, a)
	MeshKit.box(Vector3(0.04, 0.3, 0.04), Palette.BLACK, Vector3(0, 0.15, 0.5), Vector3.ZERO, a)
	MeshKit.box(Vector3(0.06, 0.7, 1.2), Palette.WOOD, Vector3(0, -0.2, 0), Vector3.ZERO, a)
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.0075
	l.modulate = Palette.BONE
	l.outline_size = 8
	l.position = Vector3(0.05, -0.2, 0)
	l.rotation_degrees.y = 90.0
	a.add_child(l)
	var l2 := l.duplicate() as Label3D
	l2.position.x = -0.05
	l2.rotation_degrees.y = -90.0
	a.add_child(l2)


# ================================================================ molino roto
func _build_windmill() -> void:
	var w := _anchor(Vector3(32, 0, -50), 0.0)
	MeshKit.static_cylinder(w, 1.5, 8.0, Vector3(0, 4.0, 0), Palette.WOOD)
	MeshKit.cylinder(0.9, 1.8, 8.0, Palette.WOOD, Vector3(0, 4.0, 0), Vector3.ZERO, w, 8)
	for k in 4:
		MeshKit.box(Vector3(0.12, 7.6, 0.12), Palette.WOOD_DARK, Vector3(cos(k * PI * 0.5) * 1.35, 3.9, sin(k * PI * 0.5) * 1.35), Vector3(sin(k * PI * 0.5) * 6, 0, -cos(k * PI * 0.5) * 6), w)
	MeshKit.box(Vector3(2.4, 1.1, 1.5), Palette.WOOD_DARK, Vector3(0, 8.4, 0), Vector3.ZERO, w)
	MeshKit.box(Vector3(2.6, 0.2, 1.7), Palette.RUST, Vector3(0, 9.05, 0), Vector3(0, 0, 4), w)
	MeshKit.box(Vector3(2.8, 0.06, 0.9), Palette.WOOD, Vector3(1.9, 8.5, 0), Vector3(0, 0, 8), w)
	MeshKit.box(Vector3(0.06, 1.1, 0.6), Palette.RUST, Vector3(3.1, 8.9, 0), Vector3(0, 0, 14), w)
	# Rotor roto: faltan aspas, una cuelga
	_rotor = Node3D.new()
	_rotor.position = Vector3(-1.3, 8.4, 0)
	w.add_child(_rotor)
	MeshKit.cylinder(0.3, 0.3, 0.4, Palette.METAL, Vector3(0, 0, 0), Vector3(0, 0, 90), _rotor, 8)
	for k in 8:
		if k == 2 or k == 5:
			continue
		var ang := k * 45.0
		var blade := Node3D.new()
		blade.rotation_degrees.x = ang
		_rotor.add_child(blade)
		var len := 3.4 if k != 6 else 2.0
		MeshKit.box(Vector3(0.06, len, 0.08), Palette.WOOD_DARK, Vector3(0, len * 0.5 + 0.3, 0), Vector3.ZERO, blade)
		if k != 7:
			MeshKit.box(Vector3(0.05, len * 0.8, 0.7), Palette.WOOD, Vector3(0, len * 0.5 + 0.3, 0.4), Vector3(0, 0, 0), blade)
	# Aspa caída en el suelo
	MeshKit.box(Vector3(0.05, 3.4, 0.7), Palette.WOOD, Vector3(-3.5, 0.2, 2.5), Vector3(80, 25, 0), w)
	MeshKit.box(Vector3(2.2, 0.3, 2.2), Palette.WOOD_DARK, Vector3(2.5, 0.15, 3.0), Vector3(0, 20, 0), w)
	_smoke(w, Vector3(0, 0.4, 0), Color(0.8, 0.65, 0.45, 0.25), 8, 0.6, 3.5, 1.6)


# ================================================================ cementerio
func _build_cemetery() -> void:
	# Árboles muertos
	for p in [Vector3(-20, 0, 6), Vector3(18, 0, 18), Vector3(-14, 0, 26), Vector3(24, 0, -8), Vector3(-26, 0, -20), Vector3(12, 0, -24), Vector3(26, 0, 24)]:
		var t := _anchor(p, rng.randf_range(0, 360))
		MeshKit.cylinder(0.12, 0.35, 4.2, Palette.WOOD_DARK, Vector3(0, 2.1, 0), Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)), t, 6)
		for b in 5:
			var by := 2.2 + b * 0.5
			var ba := b * 137.0
			var dir := Vector3(cos(deg_to_rad(ba)), 0, sin(deg_to_rad(ba)))
			MeshKit.cylinder(0.04, 0.09, 1.6, Palette.WOOD_DARK, Vector3(dir.x * 0.6, by + 0.4, dir.z * 0.6), Vector3(dir.z * 55, 0, -dir.x * 55), t, 5)
	# Faroles verdosos junto a la horca y a la cripta
	for p in [Vector3(-6, 0, 9), Vector3(6, 0, 9)]:
		MeshKit.box(Vector3(0.12, 2.6, 0.12), Palette.BLACK, Vector3(p.x, 1.3, p.z), Vector3.ZERO, self)
		MeshKit.box(Vector3(0.9, 0.08, 0.08), Palette.BLACK, Vector3(p.x - signf(p.x) * 0.4, 2.6, p.z), Vector3.ZERO, self)
		_lantern(self, Vector3(p.x - signf(p.x) * 0.8, 2.75, p.z), false)
		_light(self, Vector3(p.x - signf(p.x) * 0.8, 1.9, p.z), Color("9affc0"), 1.1, 10.0)
	_emit_box(Vector3(1.4, 2.2, 0.06), Color("7affc0"), Vector3(-26, 1.1, 22.6), self, 1.0)
	_light(self, Vector3(-26, 2.0, 24.5), Color("7affc0"), 1.4, 8.0)
	# Jaula colgante en la horca
	MeshKit.box(Vector3(0.5, 0.05, 0.5), Palette.BLACK, Vector3(2.6, 2.0, 13), Vector3.ZERO, self)
	for k in 4:
		MeshKit.box(Vector3(0.04, 0.8, 0.04), Palette.BLACK, Vector3(2.6 + cos(k * PI * 0.5) * 0.22, 2.4, 13 + sin(k * PI * 0.5) * 0.22), Vector3.ZERO, self)
	MeshKit.sphere(0.16, Palette.BONE, Vector3(2.6, 2.2, 13), self, 6)
	# Niebla baja
	for k in 16:
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		var s := rng.randf_range(12.0, 22.0)
		pm.size = Vector2(s, s)
		m.mesh = pm
		m.material_override = _soft_mat(Color(0.78, 0.9, 0.85, 0.22), false)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base := Vector3(rng.randf_range(-28, 26), 0.3 + k * 0.045, rng.randf_range(-28, 26))
		m.position = base
		add_child(m)
		_fog.append(m)
		_fog_base.append(base)
	# Niebla del camino de la Mesa
	for k in 8:
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(14, 14)
		m.mesh = pm
		m.material_override = _soft_mat(Color(0.75, 0.55, 0.85, 0.2), false)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base := Vector3(rng.randf_range(-5, 5), 0.35 + k * 0.05, -172.0 - k * 9.0)
		m.position = base
		add_child(m)
		_fog.append(m)
		_fog_base.append(base)


func _build_crows() -> void:
	# Bandada que da vueltas sobre la horca
	for k in 7:
		_crows.append(_make_crow(Vector3(0, 0, 12), rng.randf_range(10.0, 20.0), rng.randf_range(7.0, 11.0), false, Vector3.ZERO))
	# Cuervos posados en la horca (huyen si te acercas)
	for p in [Vector3(-1.8, 5.75, 13), Vector3(1.0, 5.75, 13.1), Vector3(1.8, 5.55, 12.9), Vector3(-6, 1.35, 8), Vector3(14, 1.3, 14)]:
		_crows.append(_make_crow(Vector3(0, 0, 12), 14.0, 9.0, true, p))
	# Cuervos en la ruta de la Mesa
	for p in [Vector3(-8, 2.4, -190), Vector3(8, 2.4, -214), Vector3(-8, 2.4, -230)]:
		_crows.append(_make_crow(Vector3(0, 0, -200), 16.0, 10.0, true, p))


func _make_crow(center: Vector3, r: float, h: float, perched: bool, home: Vector3) -> Crow:
	var c := Crow.new()
	var n := Node3D.new()
	add_child(n)
	MeshKit.box(Vector3(0.22, 0.14, 0.42), Palette.BLACK, Vector3.ZERO, Vector3.ZERO, n)
	MeshKit.box(Vector3(0.13, 0.13, 0.14), Palette.BLACK, Vector3(0, 0.05, 0.26), Vector3.ZERO, n)
	MeshKit.box(Vector3(0.05, 0.04, 0.1), Palette.RUST, Vector3(0, 0.04, 0.37), Vector3.ZERO, n)
	MeshKit.box(Vector3(0.14, 0.03, 0.22), Palette.BLACK, Vector3(0, 0, -0.3), Vector3.ZERO, n)
	c.wl = Node3D.new()
	c.wl.position = Vector3(-0.1, 0.05, 0)
	n.add_child(c.wl)
	MeshKit.box(Vector3(0.5, 0.03, 0.26), Palette.BLACK, Vector3(-0.25, 0, 0), Vector3.ZERO, c.wl)
	c.wr = Node3D.new()
	c.wr.position = Vector3(0.1, 0.05, 0)
	n.add_child(c.wr)
	MeshKit.box(Vector3(0.5, 0.03, 0.26), Palette.BLACK, Vector3(0.25, 0, 0), Vector3.ZERO, c.wr)
	c.node = n
	c.center = center
	c.radius = r
	c.height = h
	c.phase = rng.randf() * TAU
	c.speed = rng.randf_range(0.35, 0.6) * (1.0 if rng.randf() < 0.5 else -1.0)
	c.perched = perched
	c.home = home
	if perched:
		n.position = home
		n.rotation_degrees.y = rng.randf_range(0, 360)
		c.state = 0
		c.wl.rotation.z = 0.9
		c.wr.rotation.z = -0.9
	return c


func _update_crows(delta: float) -> void:
	var pp := _player.global_position if _player != null and is_instance_valid(_player) else Vector3(9999, 0, 9999)
	for c in _crows:
		if c.perched:
			match c.state:
				0:
					if pp.distance_to(c.home) < 5.0:
						c.state = 1
						c.timer = 0.0
				1:
					c.timer += delta
					var away := (c.home - pp)
					away.y = 0.0
					var d := away.normalized() if away.length() > 0.01 else Vector3.RIGHT
					c.node.position += (d * 7.0 + Vector3.UP * 5.0) * delta
					c.node.rotation.y = atan2(d.x, d.z)
					c.wl.rotation.z = sin(_t * 22.0 + c.phase) * 0.8
					c.wr.rotation.z = -c.wl.rotation.z
					if c.timer > 3.0:
						c.node.visible = false
						c.state = 2
						c.timer = 0.0
				2:
					c.timer += delta
					if c.timer > 25.0 and pp.distance_to(c.home) > 18.0:
						c.node.position = c.home
						c.node.visible = true
						c.wl.rotation.z = 0.9
						c.wr.rotation.z = -0.9
						c.state = 0
			continue
		var a := _t * c.speed + c.phase
		var next := c.center + Vector3(cos(a) * c.radius, c.height + sin(a * 2.3) * 1.2, sin(a) * c.radius)
		var dir := (next - c.node.position)
		c.node.position = next
		if dir.length() > 0.0001:
			c.node.rotation.y = atan2(dir.x, dir.z)
		c.node.rotation.z = 0.25 * signf(c.speed)
		c.wl.rotation.z = sin(_t * 12.0 + c.phase * 3.0) * 0.7
		c.wr.rotation.z = -c.wl.rotation.z


# ================================================================ cañón
func _build_canyon() -> void:
	# Locomotora siniestrada
	var wr := _anchor(Vector3(84, 0, -76), -25.0)
	MeshKit.static_box(wr, Vector3(8.0, 2.4, 2.6), Vector3(0, 1.3, 0), Palette.BLACK)
	var tilt := Node3D.new()
	tilt.rotation_degrees = Vector3(0, 0, 9)
	wr.add_child(tilt)
	var boiler := MeshKit.cylinder(1.25, 1.25, 6.0, Color("2a2628"), Vector3(1, 1.9, 0), Vector3(0, 0, 90), tilt, 12)
	boiler.material_override = MeshKit.material(Color("2a2628"), 0.5)
	MeshKit.box(Vector3(2.4, 2.8, 2.7), Color("3a2a26"), Vector3(-3.4, 2.2, 0), Vector3.ZERO, tilt)
	MeshKit.box(Vector3(2.8, 0.2, 3.1), Palette.RUST, Vector3(-3.4, 3.7, 0), Vector3.ZERO, tilt)
	MeshKit.cylinder(0.3, 0.55, 1.4, Palette.BLACK, Vector3(3.2, 3.6, 0), Vector3(0, 0, -14), tilt, 8)
	for sx in [-2.8, -0.8, 1.2, 3.2]:
		for sz in [-1.4, 1.4]:
			MeshKit.cylinder(0.75, 0.75, 0.2, Palette.RUST, Vector3(sx, 0.75, sz), Vector3(90, 0, 0), tilt, 12)
	_emit_box(Vector3(0.6, 0.5, 0.2), Color("ffe0a0"), Vector3(4.6, 2.0, 0), tilt, 2.0)
	_smoke(wr, Vector3(3.3, 4.5, 0), Color(0.25, 0.22, 0.22, 0.55), 18, 1.2, 4.0, 1.8)
	# Carbón, tablones y ruedas sueltas
	for k in 9:
		MeshKit.sphere(rng.randf_range(0.25, 0.5), Palette.BLACK, Vector3(78 + rng.randf_range(-6, 3), 0.2, -72 + rng.randf_range(-3, 4)), self, 5)
	for k in 6:
		MeshKit.box(Vector3(0.2, 0.08, 2.4), Palette.WOOD, Vector3(86 + rng.randf_range(-6, 6), 0.1, -83 + rng.randf_range(-3, 2)), Vector3(0, rng.randf_range(0, 180), 0), self)
	# Carros de mina con raíles junto a la entrada
	for cx in [107.0, 118.0, 125.0]:
		MeshKit.box(Vector3(0.1, 0.1, 12.0), Palette.RUST, Vector3(cx - 0.45, 0.08, -101), Vector3.ZERO, self)
		MeshKit.box(Vector3(0.1, 0.1, 12.0), Palette.RUST, Vector3(cx + 0.45, 0.08, -101), Vector3.ZERO, self)
		for k in 10:
			MeshKit.box(Vector3(1.3, 0.08, 0.2), Palette.WOOD_DARK, Vector3(cx, 0.05, -106.0 + k * 1.2), Vector3.ZERO, self)
	_mine_cart(Vector3(107, 0, -99), 0.0, true)
	_mine_cart(Vector3(118, 0, -103), 12.0, false)
	_mine_cart(Vector3(125, 0, -97), -25.0, true)
	# Linternas de la mina
	for p in [Vector3(109, 3.6, -105.2), Vector3(115, 3.6, -105.2)]:
		_lantern(self, p, true)
	# Puente de caballetes (decorativo, sobre el cañón)
	_build_trestle(Vector3(124, 0, -90))


func _mine_cart(p: Vector3, ry: float, full: bool) -> void:
	var c := _anchor(p, ry)
	MeshKit.static_box(c, Vector3(1.2, 0.7, 1.7), Vector3(0, 0.65, 0), Palette.RUST)
	for sx in [-0.5, 0.5]:
		for sz in [-0.6, 0.6]:
			MeshKit.cylinder(0.22, 0.22, 0.08, Palette.BLACK, Vector3(sx, 0.22, sz), Vector3(0, 0, 90), c, 8)
	if full:
		for k in 6:
			MeshKit.sphere(rng.randf_range(0.14, 0.26), Palette.GOLD if k % 2 == 0 else Palette.ROCK, Vector3(rng.randf_range(-0.4, 0.4), 1.05 + rng.randf_range(0, 0.1), rng.randf_range(-0.6, 0.6)), c, 5)


func _build_trestle(c: Vector3) -> void:
	var t := _anchor(c, 0.0)
	var deck_y := 9.0
	var wood := Node3D.new()
	t.add_child(wood)
	MeshKit.box(Vector3(4.2, 0.3, 40.0), Palette.WOOD_DARK, Vector3(0, deck_y, 0), Vector3.ZERO, t)
	MeshKit.box(Vector3(0.12, 0.16, 40.0), Palette.RUST, Vector3(-0.8, deck_y + 0.24, 0), Vector3.ZERO, t)
	MeshKit.box(Vector3(0.12, 0.16, 40.0), Palette.RUST, Vector3(0.8, deck_y + 0.24, 0), Vector3.ZERO, t)
	var ties: Array[Transform3D] = []
	for k in 40:
		ties.append(Transform3D(Basis.IDENTITY, Vector3(0, deck_y + 0.2, -19.5 + k)))
	var tm := BoxMesh.new()
	tm.size = Vector3(2.0, 0.1, 0.22)
	_multimesh(tm, MeshKit.material(Palette.WOOD), ties, t)
	# Caballetes con arriostramientos en X
	for bz in [-14.0, -4.0, 6.0, 16.0]:
		for sx in [-1.8, 1.8]:
			MeshKit.box(Vector3(0.4, deck_y, 0.4), Palette.WOOD_DARK, Vector3(sx, deck_y * 0.5, bz), Vector3.ZERO, t)
		MeshKit.box(Vector3(4.0, 0.25, 0.3), Palette.WOOD_DARK, Vector3(0, 6.0, bz), Vector3.ZERO, t)
		MeshKit.box(Vector3(0.22, 6.2, 0.22), Palette.WOOD, Vector3(0, 4.0, bz), Vector3(0, 0, 36), t)
		MeshKit.box(Vector3(0.22, 6.2, 0.22), Palette.WOOD, Vector3(0, 4.0, bz), Vector3(0, 0, -36), t)
	# Tramo roto y vagoneta atascada
	MeshKit.box(Vector3(4.0, 0.2, 2.0), Palette.WOOD_DARK, Vector3(0.3, deck_y - 2.2, 0.5), Vector3(14, 0, 20), t)
	MeshKit.box(Vector3(1.2, 0.7, 1.7), Palette.RUST, Vector3(0.1, deck_y + 0.6, 10), Vector3(0, 0, 0), t)


# ================================================================ la Mesa
func _build_mesa() -> void:
	var skull_mesh := SphereMesh.new()
	skull_mesh.radius = 0.3
	skull_mesh.height = 0.55
	skull_mesh.radial_segments = 8
	skull_mesh.rings = 4
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.06
	eye_mesh.height = 0.12
	eye_mesh.radial_segments = 6
	eye_mesh.rings = 3
	var skulls: Array[Transform3D] = []
	var eyes: Array[Transform3D] = []
	var idx: int = 0
	for z in range(-176, -240, -8):
		for side: float in [-1.0, 1.0]:
			var x := side * (9.2 + rng.randf_range(0.0, 0.8))
			var zz := float(z) + (3.0 if side > 0.0 else 0.0)
			var h := rng.randf_range(3.8, 5.0)
			MeshKit.static_cylinder(self, 0.16, h, Vector3(x, h * 0.5, zz), Palette.WOOD_DARK)
			MeshKit.box(Vector3(1.4, 0.12, 0.12), Palette.WOOD_DARK, Vector3(x, h - 0.9, zz), Vector3(0, rng.randf_range(-20, 20), rng.randf_range(-6, 6)), self)
			for k in 3:
				var sy := 1.0 + k * 0.7
				var face := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5) + (-side * PI * 0.5))
				skulls.append(Transform3D(face, Vector3(x, sy, zz)))
				var fwd := face * Vector3(0, 0, 1)
				var rgt := face * Vector3(1, 0, 0)
				eyes.append(Transform3D(Basis.IDENTITY, Vector3(x, sy + 0.06, zz) + fwd * 0.25 + rgt * 0.1))
				eyes.append(Transform3D(Basis.IDENTITY, Vector3(x, sy + 0.06, zz) + fwd * 0.25 - rgt * 0.1))
			# Cuernos de bisonte en lo alto
			MeshKit.box(Vector3(0.7, 0.1, 0.1), Palette.BONE, Vector3(x - 0.35, h + 0.05, zz), Vector3(0, 0, 28), self)
			MeshKit.box(Vector3(0.7, 0.1, 0.1), Palette.BONE, Vector3(x + 0.35, h + 0.05, zz), Vector3(0, 0, -28), self)
			if idx % 3 == 0:
				var l := _light(self, Vector3(x, 2.6, zz), Color("8aff6a"), 1.0, 9.0)
				_flick.append(l)
				_flick_base.append(1.0)
			idx += 1
	_multimesh(skull_mesh, MeshKit.material(Palette.BONE, 0.9), skulls, self)
	_multimesh(eye_mesh, _glow(Palette.CURSE, 3.0), eyes, self)
	# Braseros del campamento de la Mesa
	for p in [Vector3(-4, 0, -208), Vector3(4, 0, -216)]:
		_brazier(p, Color("8aff6a"), 1.3, false)
	# Arena final: braseros, runa y luces dramáticas
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var col := Color("b8ff5a") if k % 2 == 0 else Color("ff8a3d")
		_brazier(Vector3(cos(a) * 21.0, 0, -268 + sin(a) * 21.0), col, 2.2, true)
	var rune := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 11.0
	tm.outer_radius = 11.4
	rune.mesh = tm
	rune.material_override = _glow(Palette.CURSE, 1.4)
	rune.position = Vector3(0, 0.06, -268)
	rune.scale = Vector3(1, 0.05, 1)
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rune)
	var rune2 := rune.duplicate() as MeshInstance3D
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 5.8
	tm2.outer_radius = 6.1
	rune2.mesh = tm2
	add_child(rune2)
	for k in 12:
		var a := TAU * k / 12.0
		_emit_box(Vector3(0.3, 0.05, 2.4), Palette.CURSE, Vector3(cos(a) * 8.6, 0.06, -268 + sin(a) * 8.6), self, 1.2, Vector3(0, -rad_to_deg(a) + 90.0, 0))
	for p in [Vector3(-16, 14, -250), Vector3(16, 14, -250), Vector3(-16, 14, -286), Vector3(16, 14, -286), Vector3(0, 18, -268)]:
		var l := _light(self, p, Color("c9a0ff") if p.x != 0.0 else Color("ffd9a0"), 2.6, 34.0)
		_arena_lights.append(l)
		_arena_base.append(2.6)
	# Pilares de la entrada a la arena
	for sx in [-1.0, 1.0]:
		MeshKit.box(Vector3(1.4, 7.0, 1.4), Palette.ASH, Vector3(sx * 13.5, 3.5, -246.5), Vector3.ZERO, self)
		MeshKit.sphere(0.5, Palette.BLACK, Vector3(sx * 13.5, 7.4, -246.5), self, 6).material_override = _glow(Palette.CURSE, 2.0)


func _brazier(p: Vector3, c: Color, energy: float, with_light: bool) -> void:
	MeshKit.static_cylinder(self, 0.4, 1.2, Vector3(p.x, 0.6, p.z), Palette.BLACK)
	MeshKit.cylinder(0.7, 0.35, 0.4, Palette.METAL, Vector3(p.x, 1.4, p.z), Vector3.ZERO, self, 8)
	var f := MeshKit.prism(Vector3(0.7, 1.1, 0.7), c, Vector3(p.x, 2.0, p.z), Vector3.ZERO, self)
	f.material_override = _glow(c, 3.0)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_light:
		var l := _light(self, Vector3(p.x, 3.0, p.z), c, energy, 16.0)
		_flick.append(l)
		_flick_base.append(energy)
	else:
		var l2 := _light(self, Vector3(p.x, 3.0, p.z), c, 1.0, 9.0)
		_flick.append(l2)
		_flick_base.append(1.0)


# ================================================================ vida ambiental
func _build_weeds() -> void:
	var mat := MeshKit.material(Palette.SAND_DARK.darkened(0.25), 1.0)
	for k in 16:
		var w := Node3D.new()
		for r in [Vector3.ZERO, Vector3(90, 0, 0), Vector3(0, 0, 90), Vector3(45, 45, 0)]:
			var m := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.36
			tm.outer_radius = 0.5
			tm.rings = 8
			tm.ring_segments = 5
			m.mesh = tm
			m.material_override = mat
			m.rotation_degrees = r
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(m)
		w.position = Vector3(rng.randf_range(-40, 188), 0.5, rng.randf_range(-105, 30))
		w.scale = Vector3.ONE * rng.randf_range(0.8, 1.5)
		add_child(w)
		_weeds.append(w)
		_weed_phase.append(rng.randf() * TAU)


func _update_weeds(delta: float) -> void:
	var gust := 1.0 + 0.8 * sin(_t * 0.23) + maxf(0.0, sin(_t * 0.9)) * 1.4
	for i in _weeds.size():
		var w := _weeds[i]
		var sp := (2.2 + 0.4 * float(i % 4)) * gust
		w.position.x += delta * sp
		w.position.z += delta * sin(_t * 0.3 + _weed_phase[i]) * 0.6
		w.rotation.z -= delta * sp / 0.6
		w.position.y = 0.45 * w.scale.x + absf(sin(_t * 2.6 + _weed_phase[i])) * 0.35 * minf(gust, 2.0)
		if w.position.x > 190.0:
			w.position = Vector3(-42.0, 0.5, rng.randf_range(-105, 30))


func _build_devils() -> void:
	for cfg in [Vector3(45, 0, -22), Vector3(115, 0, -48), Vector3(-5, 0, 5)]:
		var d := Node3D.new()
		var p := CPUParticles3D.new()
		p.amount = 70
		p.lifetime = 2.6
		p.local_coords = false
		var q := QuadMesh.new()
		q.size = Vector2(1.1, 1.1)
		p.mesh = q
		p.material_override = _soft_mat(Color(SAND_DUST.r, SAND_DUST.g, SAND_DUST.b, 0.5), true)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.5
		p.direction = Vector3.UP
		p.spread = 4.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 4.0
		p.orbit_velocity_min = 0.9
		p.orbit_velocity_max = 1.3
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.5))
		curve.add_point(Vector2(1, 3.0))
		p.scale_amount_curve = curve
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0.0))
		ramp.add_point(0.25, Color(1, 1, 1, 0.8))
		ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
		p.color_ramp = ramp
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.add_child(p)
		d.position = cfg
		add_child(d)
		_devils.append(d)
		_devil_cfg.append(cfg)


func _update_devils() -> void:
	for i in _devils.size():
		var c := _devil_cfg[i]
		var a := _t * (0.13 + 0.02 * i) + i * 2.1
		_devils[i].position = c + Vector3(cos(a) * 22.0, 0.0, sin(a * 1.3) * 14.0)


func _build_lightning() -> void:
	_flash = DirectionalLight3D.new()
	_flash.light_color = Color("d8d0ff")
	_flash.light_energy = 0.0
	_flash.shadow_enabled = false
	_flash.rotation_degrees = Vector3(-50, 30, 0)
	add_child(_flash)


func _update_lightning(delta: float) -> void:
	if _zone != Registry.ZONE_MESA:
		return
	_flash_timer -= delta
	if _flash_timer > 0.0:
		return
	_flash_timer = rng.randf_range(4.0, 11.0) if not _in_arena else rng.randf_range(7.0, 14.0)
	_flash.rotation_degrees = Vector3(rng.randf_range(-70, -35), rng.randf_range(0, 360), 0)
	var tw := create_tween()
	tw.tween_property(_flash, "light_energy", 2.6, 0.05)
	tw.tween_property(_flash, "light_energy", 0.4, 0.08)
	tw.tween_property(_flash, "light_energy", 3.2, 0.04)
	tw.tween_property(_flash, "light_energy", 0.0, 0.5)
	get_tree().create_timer(rng.randf_range(0.2, 1.2)).timeout.connect(func() -> void: Audio.play(&"thunder"))


# ================================================================ bucle
func _process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(Registry.GROUP_PLAYER) as Node3D
	_update_crows(delta)
	_update_weeds(delta)
	_update_devils()
	_update_lightning(delta)
	for i in _lanterns.size():
		var l := _lanterns[i]
		l.rotation.z = sin(_t * 1.3 + float(i) * 1.7) * 0.07
		l.rotation.x = cos(_t * 1.1 + float(i)) * 0.04
	for i in _flick.size():
		_flick[i].light_energy = _flick_base[i] * (0.88 + 0.12 * sin(_t * 9.0 + float(i) * 3.1) + 0.05 * sin(_t * 23.0 + float(i)))
	for i in _fog.size():
		var b := _fog_base[i]
		_fog[i].position = b + Vector3(sin(_t * 0.09 + float(i)) * 3.0, 0.0, cos(_t * 0.07 + float(i) * 2.0) * 2.5)
	if _rotor != null:
		_rotor.rotation.x += delta * (0.5 + 0.5 * sin(_t * 0.4) + maxf(0.0, sin(_t * 0.9)))
	_update_springs(delta)
	_update_bell(delta)


func _update_springs(delta: float) -> void:
	var pp := _player.global_position if _player != null and is_instance_valid(_player) else Vector3(9999, 0, 9999)
	for s in _springs:
		var near := pp.distance_to(s.node.global_position) < 2.6
		var force := 0.0
		if near:
			force = 90.0 * s.sign
		s.vel += (-26.0 * s.ang + force + sin(_t * 1.1) * 1.5 * s.sign) * delta
		s.vel -= s.vel * 2.2 * delta
		s.ang += s.vel * delta
		s.ang = clampf(s.ang, -1.2, 1.2)
		s.node.rotation.y = s.ang


func _update_bell(delta: float) -> void:
	if _bell == null:
		return
	var pp := _player.global_position if _player != null and is_instance_valid(_player) else Vector3(9999, 0, 9999)
	_bell_timer -= delta
	if _bell_timer <= 0.0:
		_bell_timer = 55.0
		if pp.distance_to(_bell_church) < 80.0:
			_bell_swings = 9.0
	var amp := 0.05 + 0.02 * sin(_t * 0.7)
	if _bell_swings > 0.0:
		var before := _bell_swings
		_bell_swings -= delta
		amp = 0.6 * clampf(_bell_swings / 9.0, 0.15, 1.0)
		if floorf(before * 0.45) != floorf(_bell_swings * 0.45):
			Audio.play(&"bell_toll", _bell_church)
	_bell.rotation.x = sin(_t * 3.2) * amp
