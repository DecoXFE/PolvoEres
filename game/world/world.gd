class_name World
extends Node3D
## Mundo de POLVO ERES: se construye entero por código al cargar.
## Mapa: ver DESIGN.md sección 5 (el norte es -Z).

const CAMPFIRES: Dictionary = {
	"gallows": Vector3(0, 0, 0),
	"town": Vector3(7, 0, -60),
	"canyon": Vector3(75, 0, -88),
	"mesa": Vector3(0, 0, -212),
}
const WAKE_POINT := Vector3(0, 0.1, 8)

var rng := RandomNumberGenerator.new()
var _campfires: Dictionary = {}
var _sun: DirectionalLight3D
var _sky: ProceduralSkyMaterial
var _env: Environment
var _zone: String = ""
var _player: Node3D = null
var _gate_blocker: StaticBody3D
var _gate_doors: Array[Node3D] = []
var _gate_open: bool = false
var _decor: WorldDecor
var _mood_tw: Tween
var _in_arena: bool = false
var _t: float = 0.0


func _ready() -> void:
	add_to_group(&"dev_hooks")
	rng.seed = 1889
	_build_environment()
	_build_ground()
	_build_borders()
	_build_cemetery()
	_build_town()
	_build_desert()
	_build_mesa()
	_build_props()
	_build_campfires()
	_build_spawners()
	_build_pickups()
	_build_signs()
	_build_bosses()
	_build_gates()
	_decor = WorldDecor.new()
	_decor.name = "Decor"
	add_child(_decor)
	_decor.setup()
	_decor.build()
	_spawn_grave()
	_spawn_player()
	Events.boss_defeated.connect(_on_boss_defeated)


# ================================================================ utilidades
func get_campfire(id: String) -> Node3D:
	return _campfires.get(id, null) as Node3D


func _inst(path: String, pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if n == null:
		return null
	n.position = pos
	n.rotation_degrees.y = rot_y_deg
	add_child(n)
	return n


func _emissive(mi: MeshInstance3D, c: Color, energy: float = 1.5) -> MeshInstance3D:
	mi.material_override = MeshKit.material(c, 0.5, c, energy)
	return mi


func _rock_color() -> Color:
	return Palette.ROCK.lerp(Palette.ROCK_RED, rng.randf() * 0.7).darkened(rng.randf() * 0.25)


## Pared de acantilado entre dos puntos (colisión + silueta irregular).
func _cliff_line(a: Vector3, b: Vector3, height: float, thick: float = 6.0) -> void:
	var dir := b - a
	var length := dir.length()
	var n: int = maxi(1, ceili(length / 8.0))
	var ry := rad_to_deg(atan2(dir.x, dir.z))
	for i in n:
		var c := a + dir * ((float(i) + 0.5) / float(n))
		var h := height * rng.randf_range(0.8, 1.35)
		var size := Vector3(thick + rng.randf_range(0, 2.5), h, length / float(n) + 1.5)
		MeshKit.static_box(self, size, Vector3(c.x, h * 0.5 - 0.5, c.z), _rock_color(), Vector3(0, ry, 0))
		if rng.randf() < 0.5:
			var s := Vector3(thick * 0.7, rng.randf_range(1.5, 3.0), size.z * 0.6)
			MeshKit.box(s, _rock_color(), Vector3(c.x, h - 0.5 + s.y * 0.4, c.z), Vector3(rng.randf_range(-8, 8), ry + rng.randf_range(-15, 15), rng.randf_range(-8, 8)), self)


func _fence_line(a: Vector3, b: Vector3, color: Color = Palette.WOOD) -> void:
	var dir := b - a
	var length := dir.length()
	var n: int = maxi(1, ceili(length / 2.0))
	var ry := rad_to_deg(atan2(dir.x, dir.z))
	for i in n + 1:
		var p := a + dir * (float(i) / float(n))
		MeshKit.box(Vector3(0.14, 1.1, 0.14), color, Vector3(p.x, 0.55, p.z), Vector3.ZERO, self)
	var mid := (a + b) * 0.5
	for hy in [0.45, 0.85]:
		MeshKit.box(Vector3(0.06, 0.1, length), color, Vector3(mid.x, hy, mid.z), Vector3(0, ry, 0), self)
	var body := StaticBody3D.new()
	body.collision_layer = Registry.MASK_WORLD
	body.position = Vector3(mid.x, 0.6, mid.z)
	body.rotation_degrees.y = ry
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.2, 1.2, length)
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


func _path(center: Vector3, size: Vector2, color: Color = Palette.DIRT) -> void:
	MeshKit.box(Vector3(size.x, 0.05, size.y), color, Vector3(center.x, 0.02, center.z), Vector3.ZERO, self)


# ================================================================ entorno
func _build_environment() -> void:
	var env := WorldEnvironment.new()
	_env = Environment.new()
	var sky := Sky.new()
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = Palette.SKY_TOP
	_sky.sky_horizon_color = Palette.SUNSET
	_sky.ground_horizon_color = Palette.SAND_DARK
	_sky.ground_bottom_color = Palette.DIRT
	_sky.sun_angle_max = 25.0
	sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.38
	_env.tonemap_exposure = 0.82
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.15
	_env.adjustment_saturation = 1.1
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.45
	_env.glow_hdr_threshold = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color("d9925a")
	_env.fog_density = 0.0014
	_env.fog_sun_scatter = 0.3
	env.environment = _env
	add_child(env)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("ffb77a")
	_sun.light_energy = 1.05
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 80.0
	_sun.rotation_degrees = Vector3(-28, -55, 0)
	add_child(_sun)


## Ambiente por zona (cielo, sol, ambiente, exposición y niebla). "arena" = cima de la Mesa, muy iluminada.
const MOODS: Dictionary = {
	"gallows": {"top": "2b3358", "hor": "ff8a4a", "sun": "ffb77a", "sun_e": 0.8, "amb": 0.42, "exp": 0.72, "fog": 0.0024, "fog_c": "b98c70", "x": -28.0},
	"town": {"top": "2a2f5a", "hor": "ff7a3d", "sun": "ffb77a", "sun_e": 0.8, "amb": 0.36, "exp": 0.72, "fog": 0.0013, "fog_c": "d9925a", "x": -28.0},
	"canyon": {"top": "33345c", "hor": "ff8040", "sun": "ffc58a", "sun_e": 0.8, "amb": 0.4, "exp": 0.72, "fog": 0.001, "fog_c": "e0965a", "x": -30.0},
	"mesa": {"top": "1a1232", "hor": "6a2440", "sun": "b894d0", "sun_e": 1.5, "amb": 0.85, "exp": 0.98, "fog": 0.0014, "fog_c": "6a4258", "x": -58.0},
	"arena": {"top": "1c1238", "hor": "7a2a46", "sun": "c8a8ff", "sun_e": 1.7, "amb": 1.15, "exp": 1.05, "fog": 0.0008, "fog_c": "7a4a68", "x": -62.0},
}


func _set_mood(key: String, time: float = 2.5) -> void:
	var m: Dictionary = MOODS[key]
	if _mood_tw != null and _mood_tw.is_valid():
		_mood_tw.kill()
	_mood_tw = create_tween().set_parallel(true)
	_mood_tw.tween_property(_sky, "sky_top_color", Color(String(m["top"])), time)
	_mood_tw.tween_property(_sky, "sky_horizon_color", Color(String(m["hor"])), time)
	_mood_tw.tween_property(_sun, "light_color", Color(String(m["sun"])), time)
	_mood_tw.tween_property(_sun, "light_energy", float(m["sun_e"]), time)
	_mood_tw.tween_property(_env, "ambient_light_energy", float(m["amb"]), time)
	_mood_tw.tween_property(_env, "tonemap_exposure", float(m["exp"]), time)
	_mood_tw.tween_property(_env, "fog_density", float(m["fog"]), time)
	_mood_tw.tween_property(_env, "fog_light_color", Color(String(m["fog_c"])), time)
	_mood_tw.tween_property(_sun, "rotation_degrees:x", float(m["x"]), time)


# ================================================================ terreno
func _build_ground() -> void:
	MeshKit.static_box(self, Vector3(300, 1, 400), Vector3(78, -0.5, -135), Palette.SAND)
	for i in 40:
		var p := Vector3(rng.randf_range(-40, 190), 0, rng.randf_range(-300, 30))
		var s := Vector2(rng.randf_range(4, 14), rng.randf_range(4, 14))
		_path(p, s, Palette.SAND.lerp(Palette.SAND_DARK, rng.randf_range(0.3, 0.8)))
	_path(Vector3(0, 0, -30), Vector2(5, 70), Palette.SAND_DARK)
	_path(Vector3(0, 0, -190), Vector2(7, 110), Palette.SAND_DARK)
	_path(Vector3(0, 0, -85), Vector2(14, 56), Palette.DIRT)
	_path(Vector3(22, 0, -85), Vector2(40, 8), Palette.DIRT)
	_path(Vector3(0, 0, -128), Vector2(40, 30), Palette.SAND_DARK)


func _build_borders() -> void:
	# Límites exteriores
	_cliff_line(Vector3(-45, 0, 38), Vector3(196, 0, 38), 9.0)
	_cliff_line(Vector3(-46, 0, 38), Vector3(-46, 0, -114), 9.0)
	_cliff_line(Vector3(196, 0, 38), Vector3(196, 0, -114), 9.0)
	# Barrera norte con hueco para la plaza del Sheriff
	_cliff_line(Vector3(-46, 0, -114), Vector3(-9, 0, -114), 8.0)
	_cliff_line(Vector3(9, 0, -114), Vector3(196, 0, -114), 8.0)
	# Plaza del Sheriff y camino de la cresta
	_cliff_line(Vector3(-22, 0, -114), Vector3(-22, 0, -146), 8.0)
	_cliff_line(Vector3(22, 0, -114), Vector3(22, 0, -146), 8.0)
	_cliff_line(Vector3(-22, 0, -146), Vector3(-12, 0, -146), 8.0)
	_cliff_line(Vector3(22, 0, -146), Vector3(12, 0, -146), 8.0)
	_cliff_line(Vector3(-12, 0, -146), Vector3(-12, 0, -245), 11.0)
	_cliff_line(Vector3(12, 0, -146), Vector3(12, 0, -245), 11.0)
	# Arena final
	_cliff_line(Vector3(-12, 0, -245), Vector3(-34, 0, -245), 11.0)
	_cliff_line(Vector3(12, 0, -245), Vector3(34, 0, -245), 11.0)
	_cliff_line(Vector3(-34, 0, -245), Vector3(-34, 0, -305), 14.0)
	_cliff_line(Vector3(34, 0, -245), Vector3(34, 0, -305), 14.0)
	_cliff_line(Vector3(-34, 0, -305), Vector3(34, 0, -305), 16.0)
	# Cañón y patio ferroviario
	_cliff_line(Vector3(90, 0, -68), Vector3(138, 0, -68), 10.0)
	_cliff_line(Vector3(90, 0, -112), Vector3(138, 0, -112), 10.0)
	_cliff_line(Vector3(138, 0, -112), Vector3(138, 0, -96), 10.0)
	_cliff_line(Vector3(138, 0, -80), Vector3(138, 0, -68), 10.0)
	_cliff_line(Vector3(138, 0, -68), Vector3(190, 0, -68), 10.0)
	_cliff_line(Vector3(138, 0, -112), Vector3(190, 0, -112), 10.0)
	_cliff_line(Vector3(190, 0, -112), Vector3(190, 0, -68), 12.0)


# ================================================================ cementerio
func _build_cemetery() -> void:
	var g := Node3D.new()
	g.position = Vector3(0, 0, 13)
	add_child(g)
	MeshKit.static_box(g, Vector3(5, 0.6, 4), Vector3(0, 0.3, 0), Palette.WOOD)
	MeshKit.box(Vector3(2.5, 0.3, 1.2), Palette.WOOD, Vector3(0, 0.15, 2.5), Vector3.ZERO, g)
	MeshKit.cylinder(0.18, 0.18, 5.0, Palette.WOOD_DARK, Vector3(-1.8, 3.0, 0), Vector3.ZERO, g, 6)
	MeshKit.cylinder(0.18, 0.18, 5.0, Palette.WOOD_DARK, Vector3(1.8, 3.0, 0), Vector3.ZERO, g, 6)
	MeshKit.box(Vector3(4.6, 0.3, 0.3), Palette.WOOD_DARK, Vector3(0, 5.4, 0), Vector3.ZERO, g)
	MeshKit.box(Vector3(1.0, 0.18, 0.18), Palette.WOOD_DARK, Vector3(-1.3, 4.9, 0), Vector3(0, 0, 45), g)
	MeshKit.cylinder(0.03, 0.03, 1.8, Palette.LEATHER, Vector3(0, 4.4, 0), Vector3.ZERO, g, 5)
	MeshKit.cylinder(0.22, 0.22, 0.06, Palette.LEATHER, Vector3(0, 3.5, 0), Vector3(90, 0, 0), g, 8)
	for i in 28:
		var p := Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 28))
		if p.distance_to(Vector3(0, 0, 6)) < 8.0 or absf(p.x) < 3.0 or p.distance_to(Vector3(0, 0, 13)) < 6.0:
			continue
		var ry := rng.randf_range(-20, 20)
		if rng.randf() < 0.55:
			MeshKit.box(Vector3(0.14, 1.3, 0.14), Palette.WOOD, Vector3(p.x, 0.6, p.z), Vector3(rng.randf_range(-8, 8), ry, rng.randf_range(-10, 10)), self)
			MeshKit.box(Vector3(0.8, 0.14, 0.14), Palette.WOOD, Vector3(p.x, 0.95, p.z), Vector3(0, ry, rng.randf_range(-10, 10)), self)
		else:
			MeshKit.box(Vector3(0.7, 0.9, 0.16), Palette.ASH, Vector3(p.x, 0.4, p.z), Vector3(rng.randf_range(-6, 6), ry, rng.randf_range(-8, 8)), self)
		MeshKit.box(Vector3(0.8, 0.12, 1.6), Palette.DIRT, Vector3(p.x, 0.05, p.z + 0.9), Vector3(0, ry, 0), self)
	# Verja (abierta al norte y al este)
	_fence_line(Vector3(-32, 0, 30), Vector3(32, 0, 30), Palette.BLACK)
	_fence_line(Vector3(-32, 0, 30), Vector3(-32, 0, -9), Palette.BLACK)
	_fence_line(Vector3(-32, 0, -15), Vector3(-32, 0, -34), Palette.BLACK)
	_fence_line(Vector3(-32, 0, -34), Vector3(-5, 0, -34), Palette.BLACK)
	_fence_line(Vector3(32, 0, -34), Vector3(5, 0, -34), Palette.BLACK)
	# Cripta al fondo oeste (esconde un frasco)
	MeshKit.static_box(self, Vector3(6, 3.5, 5), Vector3(-26, 1.75, 20), Palette.ASH)
	MeshKit.box(Vector3(6.6, 0.5, 5.6), Palette.ROCK, Vector3(-26, 3.7, 20), Vector3.ZERO, self)
	MeshKit.box(Vector3(1.4, 2.2, 0.1), Palette.BLACK, Vector3(-26, 1.1, 22.55), Vector3.ZERO, self)


# ================================================================ pueblo
## Edificio western: cuerpo con colisión, fachada alta, tejado, puerta y ventanas. Fachada hacia +Z local.
func _building(pos: Vector3, size: Vector3, rot_y: float, color: Color, label: String, tall_front: bool = true) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = rot_y
	add_child(b)
	MeshKit.static_box(b, size, Vector3(0, size.y * 0.5, 0), color)
	if tall_front:
		MeshKit.box(Vector3(size.x + 0.4, 1.6, 0.3), color.darkened(0.1), Vector3(0, size.y + 0.8, size.z * 0.5), Vector3.ZERO, b)
	MeshKit.box(Vector3(size.x + 0.8, 0.25, size.z + 0.8), Palette.WOOD_DARK, Vector3(0, size.y + 0.1, 0), Vector3.ZERO, b)
	MeshKit.box(Vector3(size.x, 0.2, 2.0), Palette.WOOD, Vector3(0, 0.1, size.z * 0.5 + 1.0), Vector3.ZERO, b)
	MeshKit.box(Vector3(size.x, 0.15, 2.2), Palette.WOOD_DARK, Vector3(0, 3.0, size.z * 0.5 + 1.1), Vector3(-6, 0, 0), b)
	MeshKit.box(Vector3(0.18, 3.0, 0.18), Palette.WOOD_DARK, Vector3(-size.x * 0.5 + 0.2, 1.5, size.z * 0.5 + 2.0), Vector3.ZERO, b)
	MeshKit.box(Vector3(0.18, 3.0, 0.18), Palette.WOOD_DARK, Vector3(size.x * 0.5 - 0.2, 1.5, size.z * 0.5 + 2.0), Vector3.ZERO, b)
	MeshKit.box(Vector3(1.3, 2.3, 0.1), Palette.BLACK, Vector3(0, 1.2, size.z * 0.5 + 0.03), Vector3.ZERO, b)
	for sx in [-1.0, 1.0]:
		_emissive(MeshKit.box(Vector3(1.2, 1.1, 0.1), Color("ffcf7a"), Vector3(sx * size.x * 0.32, 1.9, size.z * 0.5 + 0.03), Vector3.ZERO, b), Color("ffb347"), 1.6)
	var l := Label3D.new()
	l.text = label
	l.font_size = 64
	l.pixel_size = 0.012
	l.modulate = Palette.BONE
	l.outline_size = 12
	l.position = Vector3(0, size.y + 0.8 if tall_front else size.y - 0.5, size.z * 0.5 + 0.2)
	b.add_child(l)
	return b


func _barrel(p: Vector3) -> void:
	MeshKit.static_cylinder(self, 0.45, 0.9, Vector3(p.x, 0.45, p.z), Palette.WOOD)
	MeshKit.cylinder(0.47, 0.47, 0.08, Palette.METAL, Vector3(p.x, 0.3, p.z), Vector3.ZERO, self, 10)
	MeshKit.cylinder(0.47, 0.47, 0.08, Palette.METAL, Vector3(p.x, 0.65, p.z), Vector3.ZERO, self, 10)


func _wagon(p: Vector3, ry: float) -> void:
	var w := Node3D.new()
	w.position = p
	w.rotation_degrees.y = ry
	add_child(w)
	MeshKit.static_box(w, Vector3(1.8, 0.7, 3.2), Vector3(0, 1.0, 0), Palette.WOOD)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.cylinder(0.55, 0.55, 0.12, Palette.WOOD_DARK, Vector3(sx * 1.0, 0.55, sz * 1.0), Vector3(0, 0, 90), w, 10)
	MeshKit.box(Vector3(0.12, 0.12, 2.6), Palette.WOOD_DARK, Vector3(0, 0.35, 3.0), Vector3(-10, 0, 0), w)


func _build_town() -> void:
	var saloon := _building(Vector3(-16, 0, -72), Vector3(10, 5, 12), 90.0, Color("8a5a3a"), "SALOON")
	var sl := OmniLight3D.new()
	sl.light_color = Color("ffa24a")
	sl.omni_range = 10.0
	sl.position = Vector3(0, 3, 8)
	saloon.add_child(sl)
	var church := _building(Vector3(-18, 0, -98), Vector3(10, 6, 14), 90.0, Color("b9a283"), "IGLESIA", false)
	MeshKit.prism(Vector3(11, 3.5, 14.5), Palette.WOOD_DARK, Vector3(0, 7.7, 0), Vector3.ZERO, church)
	MeshKit.static_box(church, Vector3(4, 9, 4), Vector3(0, 4.5, 9.5), Color("b9a283"))
	MeshKit.box(Vector3(3.4, 2.4, 3.4), Color("b9a283"), Vector3(0, 10.2, 9.5), Vector3.ZERO, church)
	MeshKit.prism(Vector3(4.4, 2.6, 4.4), Palette.WOOD_DARK, Vector3(0, 12.7, 9.5), Vector3.ZERO, church)
	MeshKit.sphere(0.45, Palette.GOLD, Vector3(0, 10.2, 9.5), church, 8)
	MeshKit.box(Vector3(0.18, 1.6, 0.18), Palette.BONE, Vector3(0, 14.7, 9.5), Vector3.ZERO, church)
	MeshKit.box(Vector3(0.9, 0.18, 0.18), Palette.BONE, Vector3(0, 14.9, 9.5), Vector3.ZERO, church)
	var sheriff := _building(Vector3(18, 0, -104), Vector3(9, 4.6, 10), -90.0, Color("7c6a58"), "SHERIFF")
	MeshKit.box(Vector3(0.3, 0.3, 0.05), Palette.GOLD, Vector3(2.5, 3.2, 5.1), Vector3(0, 0, 45), sheriff)
	var funeral := _building(Vector3(20, 0, -66), Vector3(8, 4.4, 9), -90.0, Color("3f3a45"), "FUNERARIA")
	MeshKit.box(Vector3(0.9, 0.5, 2.2), Palette.WOOD_DARK, Vector3(2.0, 0.5, 6.6), Vector3(0, 90, 0), funeral)
	_building(Vector3(-16, 0, -50), Vector3(8, 4, 8), 90.0, Color("86684a"), "ARMERÍA")
	_building(Vector3(18, 0, -46), Vector3(8, 4, 8), -90.0, Color("86684a"), "ESTABLO")
	# Torre de agua
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshKit.box(Vector3(0.25, 7.0, 0.25), Palette.WOOD_DARK, Vector3(-32 + sx * 1.6, 3.5, -86 + sz * 1.6), Vector3(sz * 3, 0, -sx * 3), self)
	MeshKit.static_box(self, Vector3(4, 1, 4), Vector3(-32, 0.5, -86), Palette.WOOD_DARK)
	MeshKit.cylinder(2.2, 2.2, 3.2, Palette.WOOD, Vector3(-32, 8.6, -86), Vector3.ZERO, self, 12)
	MeshKit.cylinder(0.1, 2.5, 1.5, Palette.WOOD_DARK, Vector3(-32, 10.9, -86), Vector3.ZERO, self, 12)
	# Farolas de la plaza
	for sx in [-1.0, 1.0]:
		MeshKit.cylinder(0.08, 0.08, 3.2, Palette.BLACK, Vector3(sx * 6, 1.6, -108), Vector3.ZERO, self, 6)
		_emissive(MeshKit.sphere(0.22, Color("ffc070"), Vector3(sx * 6, 3.3, -108), self, 6), Color("ffb347"), 3.0)
	for p in [Vector3(-8, 0, -62), Vector3(-8.8, 0, -62.8), Vector3(8, 0, -78), Vector3(-9, 0, -88), Vector3(9, 0, -96), Vector3(10, 0, -108)]:
		_barrel(p)
	_wagon(Vector3(-10, 0, -104), 80.0)
	_wagon(Vector3(26, 0, -85), 20.0)
	for z in [-70.0, -76.0, -100.0]:
		MeshKit.box(Vector3(0.15, 1.1, 0.15), Palette.WOOD_DARK, Vector3(-8.5, 0.55, z), Vector3.ZERO, self)
		MeshKit.box(Vector3(0.1, 0.1, 2.0), Palette.WOOD_DARK, Vector3(-8.5, 1.0, z + 1.0), Vector3.ZERO, self)


# ================================================================ desierto y cañón
func _build_desert() -> void:
	var x0 := 36.0
	var x1 := 188.0
	var z := -88.0
	var count: int = int((x1 - x0) / 1.4)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.14, 2.6)
	mm.mesh = bm
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x0 + i * 1.4, 0.07, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = MeshKit.material(Palette.WOOD_DARK)
	add_child(mmi)
	for dz in [-0.8, 0.8]:
		MeshKit.box(Vector3(x1 - x0, 0.14, 0.12), Palette.RUST, Vector3((x0 + x1) * 0.5, 0.2, z + dz), Vector3.ZERO, self)
	MeshKit.static_box(self, Vector3(0.6, 1.2, 3.0), Vector3(187, 0.6, z), Palette.METAL)
	_wagon(Vector3(58, 0, -80), 90.0)
	_wagon(Vector3(64, 0, -96), 100.0)
	_boxcar(Vector3(100, 0, -94))
	_boxcar(Vector3(176, 0, -100))
	# Estación del campamento del cañón
	MeshKit.static_box(self, Vector3(6, 3, 5), Vector3(80, 1.5, -99), Palette.WOOD_DARK)
	MeshKit.box(Vector3(7, 0.3, 6), Palette.WOOD, Vector3(80, 3.1, -99), Vector3.ZERO, self)
	# Entrada de la mina
	MeshKit.static_box(self, Vector3(14, 7, 6), Vector3(112, 3.5, -109), Palette.ROCK)
	MeshKit.box(Vector3(3.2, 3.6, 0.5), Palette.BLACK, Vector3(112, 1.8, -105.9), Vector3.ZERO, self)
	MeshKit.box(Vector3(0.4, 4.0, 0.4), Palette.WOOD_DARK, Vector3(110.2, 2.0, -105.6), Vector3.ZERO, self)
	MeshKit.box(Vector3(0.4, 4.0, 0.4), Palette.WOOD_DARK, Vector3(113.8, 2.0, -105.6), Vector3.ZERO, self)
	MeshKit.box(Vector3(4.4, 0.4, 0.4), Palette.WOOD_DARK, Vector3(112, 4.0, -105.6), Vector3.ZERO, self)
	var ml := OmniLight3D.new()
	ml.light_color = Color("ffa050")
	ml.omni_range = 7.0
	ml.position = Vector3(112, 3, -103)
	add_child(ml)
	for p in [Vector3(106, 0, -102), Vector3(107, 0, -102.9), Vector3(118, 0, -102)]:
		_barrel(p)
	_path(Vector3(163, 0, -90), Vector2(48, 40), Palette.SAND_DARK)
	for i in 6:
		MeshKit.static_box(self, Vector3(1.6, 1.6, 1.6), Vector3(rng.randf_range(145, 185), 0.8, rng.randf_range(-108, -72)), Palette.RUST, Vector3(0, rng.randf_range(0, 90), 0))


func _boxcar(p: Vector3) -> void:
	var w := Node3D.new()
	w.position = p
	add_child(w)
	MeshKit.static_box(w, Vector3(7, 3, 2.6), Vector3(0, 1.9, 0), Palette.RUST)
	MeshKit.box(Vector3(7.4, 0.25, 3.0), Palette.WOOD_DARK, Vector3(0, 3.5, 0), Vector3.ZERO, w)
	MeshKit.box(Vector3(2.0, 2.4, 0.1), Palette.BLACK, Vector3(0, 1.8, 1.32), Vector3.ZERO, w)
	for sx in [-2.5, 2.5]:
		MeshKit.box(Vector3(1.2, 0.5, 2.2), Palette.BLACK, Vector3(sx, 0.35, 0), Vector3.ZERO, w)


# ================================================================ la Mesa
func _build_mesa() -> void:
	for i in 10:
		var z := -170.0 - i * 7.0
		MeshKit.box(Vector3(0.2, 2.2, 0.2), Palette.WOOD_DARK, Vector3(-8, 1.1, z), Vector3(0, 0, rng.randf_range(-6, 6)), self)
		MeshKit.box(Vector3(0.2, 2.2, 0.2), Palette.WOOD_DARK, Vector3(8, 1.1, z + 3), Vector3(0, 0, rng.randf_range(-6, 6)), self)
		MeshKit.box(Vector3(0.5, 0.35, 0.4), Palette.BONE, Vector3(-8, 2.3, z), Vector3.ZERO, self)
	# Puerta del Juicio
	MeshKit.static_box(self, Vector3(4, 9, 3), Vector3(-10, 4.5, -165), Palette.ASH)
	MeshKit.static_box(self, Vector3(4, 9, 3), Vector3(10, 4.5, -165), Palette.ASH)
	MeshKit.static_box(self, Vector3(4, 12, 3.4), Vector3(-6, 6, -165), Palette.ASH.lightened(0.1))
	MeshKit.static_box(self, Vector3(4, 12, 3.4), Vector3(6, 6, -165), Palette.ASH.lightened(0.1))
	MeshKit.box(Vector3(16, 2.5, 3.6), Palette.ASH.lightened(0.15), Vector3(0, 10.0, -165), Vector3.ZERO, self)
	_emissive(MeshKit.sphere(0.9, Palette.BLACK, Vector3(0, 12.2, -165), self, 10), Palette.CURSE, 1.2)
	_gate_blocker = StaticBody3D.new()
	_gate_blocker.collision_layer = Registry.MASK_WORLD
	_gate_blocker.position = Vector3(0, 3.5, -165)
	var gcs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(8, 7, 1.4)
	gcs.shape = gsh
	_gate_blocker.add_child(gcs)
	add_child(_gate_blocker)
	for sx in [-1.0, 1.0]:
		var d := Node3D.new()
		d.position = Vector3(sx * 4.0, 0, -165)
		add_child(d)
		MeshKit.box(Vector3(4, 7, 0.5), Palette.BLACK, Vector3(-sx * 2.0, 3.5, 0), Vector3.ZERO, d)
		MeshKit.box(Vector3(3.4, 0.2, 0.6), Palette.RUST, Vector3(-sx * 2.0, 3.5, 0), Vector3.ZERO, d)
		_gate_doors.append(d)
	_gate_open = GameState.is_boss_defeated("sheriff") and GameState.is_boss_defeated("widow")
	_apply_gate(false)
	# Arena final: círculo de piedras y el sol negro
	for i in 24:
		var a := TAU * i / 24.0
		MeshKit.box(Vector3(1.4, rng.randf_range(0.6, 1.6), 1.0), Palette.ASH, Vector3(cos(a) * 24.0, 0.4, -268 + sin(a) * 24.0), Vector3(0, -rad_to_deg(a), 0), self)
	_path(Vector3(0, 0, -270), Vector2(58, 56), Color("5a4650"))
	var sun_mat := StandardMaterial3D.new()
	sun_mat.albedo_color = Color("050308")
	sun_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_mat.disable_fog = true
	var sun := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 13.0
	sm.height = 26.0
	sun.mesh = sm
	sun.material_override = sun_mat
	sun.position = Vector3(0, 46, -325)
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun)
	var cor_mat := StandardMaterial3D.new()
	cor_mat.albedo_color = Palette.CURSE
	cor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cor_mat.disable_fog = true
	var cor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 14.0
	tm.outer_radius = 17.0
	cor.mesh = tm
	cor.material_override = cor_mat
	cor.rotation_degrees.x = 90.0
	cor.position = sun.position
	cor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cor)


func _apply_gate(animate: bool) -> void:
	_gate_blocker.collision_layer = 0 if _gate_open else Registry.MASK_WORLD
	for i in _gate_doors.size():
		var s := -1.0 if i == 0 else 1.0
		var target := s * -80.0 if _gate_open else 0.0
		if animate:
			create_tween().tween_property(_gate_doors[i], "rotation_degrees:y", target, 1.5)
		else:
			_gate_doors[i].rotation_degrees.y = target


func _on_boss_defeated(_id: String) -> void:
	var open := GameState.is_boss_defeated("sheriff") and GameState.is_boss_defeated("widow")
	if open and not _gate_open:
		_gate_open = true
		_apply_gate(true)
		Events.message.emit("LA PUERTA DEL JUICIO SE ABRE", 3.0)
		Audio.play(&"door_open", Vector3(0, 2, -165))


# ================================================================ props
func _cactus(p: Vector3) -> void:
	var h := rng.randf_range(1.6, 2.8)
	MeshKit.static_cylinder(self, 0.28, h, Vector3(p.x, h * 0.5, p.z), Palette.CACTUS)
	for sx in [-1.0, 1.0]:
		if rng.randf() < 0.65:
			var ah := rng.randf_range(0.6, 1.1)
			MeshKit.box(Vector3(0.45, 0.18, 0.18), Palette.CACTUS, Vector3(p.x + sx * 0.4, h * 0.5, p.z), Vector3.ZERO, self)
			MeshKit.cylinder(0.14, 0.14, ah, Palette.CACTUS, Vector3(p.x + sx * 0.62, h * 0.5 + ah * 0.5, p.z), Vector3.ZERO, self, 6)


func _free_spot(p: Vector3) -> bool:
	# Evita calles, caminos, raíles y el cementerio central
	if absf(p.x) < 7.0 and p.z > -114.0:
		return false
	if p.x > 30.0 and absf(p.z + 88.0) < 5.0:
		return false
	if p.x > -22.0 and p.x < 24.0 and p.z < -40.0 and p.z > -112.0:
		return false
	if p.x < 33.0 and p.x > -33.0 and p.z > -35.0:
		return false
	if p.x < -22.0 and p.z < -40.0:
		return false
	return true


func _build_props() -> void:
	for i in 90:
		var p := Vector3(rng.randf_range(-40, 190), 0, rng.randf_range(-110, 34))
		if _free_spot(p):
			_cactus(p)
	for i in 40:
		var p := Vector3(rng.randf_range(-40, 190), 0, rng.randf_range(-110, 34))
		if _free_spot(p):
			MeshKit.static_box(self, Vector3(rng.randf_range(0.8, 2.2), rng.randf_range(0.5, 1.4), rng.randf_range(0.8, 2.2)), Vector3(p.x, 0.3, p.z), _rock_color(), Vector3(rng.randf_range(-5, 5), rng.randf_range(0, 90), rng.randf_range(-5, 5)))
	for i in 30:
		var p := Vector3(rng.randf_range(-40, 190), 0.05, rng.randf_range(-110, 34))
		MeshKit.box(Vector3(0.7, 0.08, 0.1), Palette.BONE, p, Vector3(0, rng.randf_range(0, 180), 0), self)
		if rng.randf() < 0.3:
			MeshKit.sphere(0.2, Palette.BONE, p + Vector3(0.4, 0.1, 0), self, 6)
	for i in 24:
		var p := Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-244, -170))
		if absf(p.x) < 4.0:
			continue
		MeshKit.static_box(self, Vector3(rng.randf_range(0.8, 2.0), rng.randf_range(0.6, 1.6), rng.randf_range(0.8, 2.0)), Vector3(p.x, 0.3, p.z), _rock_color(), Vector3(0, rng.randf_range(0, 90), 0))


func _process(delta: float) -> void:
	_t += delta
	_update_zone()


# ================================================================ hogueras, enemigos, objetos
func _build_campfires() -> void:
	var names: Dictionary = {"gallows": "Cementerio de la Horca", "town": "San Ceniza", "canyon": "Cañón", "mesa": "Pie de la Mesa"}
	for id in CAMPFIRES:
		var c := _inst(Registry.SCENE_CAMPFIRE, CAMPFIRES[id])
		if c == null:
			continue
		c.set("campfire_id", id)
		c.set("display_name", names[id])
		_campfires[id] = c


func _spawn_enemy(id: String, pos: Vector3, count: int = 1, radius: float = 4.0) -> void:
	if not ResourceLoader.exists(Registry.SCENE_ENEMY_SPAWNER):
		return
	var s := (load(Registry.SCENE_ENEMY_SPAWNER) as PackedScene).instantiate() as Node3D
	s.set("enemy_id", id)
	s.set("count", count)
	s.set("radius", radius)
	s.position = pos
	add_child(s)


func _build_spawners() -> void:
	_spawn_enemy("ghoul", Vector3(-14, 0, -8), 2, 4.0)
	_spawn_enemy("ghoul", Vector3(14, 0, -18), 2, 4.0)
	_spawn_enemy("ghoul", Vector3(-12, 0, 18), 1)
	_spawn_enemy("vulture", Vector3(0, 0, -14))
	_spawn_enemy("coyote", Vector3(-4, 0, -46), 3, 4.0)
	_spawn_enemy("coyote", Vector3(60, 0, -30), 3, 4.0)
	_spawn_enemy("vulture", Vector3(55, 0, -60))
	_spawn_enemy("ghoul", Vector3(-4, 0, -70), 2, 3.0)
	_spawn_enemy("gunslinger", Vector3(2, 0, -80))
	_spawn_enemy("ghoul", Vector3(4, 0, -94), 2, 3.0)
	_spawn_enemy("gunslinger", Vector3(-6, 0, -100))
	_spawn_enemy("gunslinger", Vector3(10, 0, -73))
	_spawn_enemy("cactus", Vector3(0, 0, -108))
	# Cactus emboscada: plaza del pueblo y desierto
	_spawn_enemy("cactus", Vector3(6, 0, -99))
	_spawn_enemy("cactus", Vector3(-6.5, 0, -67))
	_spawn_enemy("cactus", Vector3(-6, 0, -86))
	_spawn_enemy("cactus", Vector3(22, 0, -26))
	_spawn_enemy("cactus", Vector3(44, 0, -46))
	_spawn_enemy("cactus", Vector3(72, 0, -52))
	_spawn_enemy("cactus", Vector3(102, 0, -50))
	_spawn_enemy("cactus", Vector3(150, 0, -60))
	_spawn_enemy("ghoul", Vector3(-40, 0, -60), 1)
	_spawn_enemy("gunslinger", Vector3(60, 0, -70))
	_spawn_enemy("dynamiter", Vector3(95, 0, -84))
	_spawn_enemy("dynamiter", Vector3(120, 0, -78))
	_spawn_enemy("gunslinger", Vector3(105, 0, -96))
	_spawn_enemy("coyote", Vector3(50, 0, -100), 3, 4.0)
	_spawn_enemy("vulture", Vector3(100, 0, -90))
	_spawn_enemy("vulture", Vector3(125, 0, -95))
	_spawn_enemy("ghoul", Vector3(88, 0, -100), 2, 3.0)
	_spawn_enemy("ghoul", Vector3(0, 0, -185), 3, 4.0)
	_spawn_enemy("gunslinger", Vector3(-4, 0, -178))
	_spawn_enemy("cactus", Vector3(7, 0, -175))
	_spawn_enemy("dynamiter", Vector3(0, 0, -198))
	_spawn_enemy("cactus", Vector3(-7, 0, -222))
	_spawn_enemy("gunslinger", Vector3(4, 0, -228))
	_spawn_enemy("vulture", Vector3(0, 0, -232))
	_spawn_enemy("ghoul", Vector3(0, 0, -225), 2, 3.0)


func _pickup(kind: String, amount: int, pos: Vector3, id: String) -> void:
	if not ResourceLoader.exists(Registry.SCENE_PICKUP):
		return
	var p := (load(Registry.SCENE_PICKUP) as PackedScene).instantiate() as Node3D
	p.set("kind", kind)
	p.set("amount", amount)
	p.set("pickup_id", id)
	p.position = pos
	add_child(p)


func _build_pickups() -> void:
	_pickup("whisky_upgrade", 1, Vector3(-29, 0, 24), "flask_crypt")
	_pickup("whisky_upgrade", 1, Vector3(112, 0, -101), "flask_mine")
	_pickup("ammo", 6, Vector3(-3, 0, 4), "ammo_gallows")
	_pickup("ammo", 6, Vector3(-9, 0, -66), "ammo_town1")
	_pickup("ammo", 8, Vector3(10, 0, -95), "ammo_town2")
	_pickup("dynamite", 1, Vector3(-11, 0, -96), "dyn_town")
	_pickup("ammo", 6, Vector3(70, 0, -92), "ammo_canyon")
	_pickup("dynamite", 2, Vector3(118, 0, -99), "dyn_mine")
	_pickup("ammo", 8, Vector3(5, 0, -195), "ammo_mesa")
	_pickup("dynamite", 1, Vector3(-6, 0, -208), "dyn_mesa")
	_pickup("teeth", 60, Vector3(30, 0, -20), "teeth_desert")
	# Escondidos
	_pickup("teeth", 120, Vector3(-40, 0, -4), "teeth_strip")
	_pickup("ammo", 8, Vector3(-40, 0, -24), "ammo_strip")
	_pickup("teeth", 90, Vector3(35.5, 0, -46), "teeth_windmill")
	_pickup("ammo", 6, Vector3(81, 0, -73), "ammo_wreck")
	_pickup("teeth", 150, Vector3(107.5, 1.0, -99), "teeth_cart")
	_pickup("dynamite", 2, Vector3(126, 0, -100), "dyn_cart")
	_pickup("teeth", 110, Vector3(-10.5, 0, -118), "teeth_plaza")
	_pickup("teeth", 200, Vector3(-9, 0, -232), "teeth_totem")
	_pickup("ammo", 8, Vector3(9, 0, -190), "ammo_totem")
	_pickup("dynamite", 1, Vector3(172, 0, -78), "dyn_yard")
	_pickup("teeth", 70, Vector3(-24, 0, 6), "teeth_graves")


func _sign(pos: Vector3, speaker: String, text: String, rot: float = 0.0, tomb: bool = false) -> void:
	var s := _inst(Registry.SCENE_MESSAGE_SIGN, pos, rot)
	if s == null:
		return
	s.set("speaker", speaker)
	s.set("text", text)
	s.set("tombstone", tomb)


func _build_signs() -> void:
	_sign(Vector3(-39, 0, -8), "DIARIO DEL ALCALDE", "DESENTERRAMOS EL SOL UN MARTES. EL MIÉRCOLES NADIE MURIÓ. EL JUEVES, TAMPOCO. EL VIERNES EMPEZÓ EL HAMBRE.", 0.0, true)
	_sign(Vector3(-24, 0, 25.5), "CRIPTA", "AQUÍ SE GUARDÓ EL ÚLTIMO FRASCO DEL PADRE. BEBE POR LOS DIFUNTOS, QUE NO PUEDEN.", 0.0, true)
	_sign(Vector3(-31, 0, -3), "CARTEL", "PORTÓN DEL CEMENTERIO. SE ABRE DESDE DENTRO. LOS DE FUERA NO SALEN, Y LOS DE DENTRO TAMPOCO ENTRAN. ESTO ES UN ATAJO.", 90.0)
	_sign(Vector3(-5, 0, 13), "LÁPIDA", "LA SOGA SE ROMPIÓ DOS VECES. A LA TERCERA, TE DEJARON POR ABURRIMIENTO.", 0.0, true)
	_sign(Vector3(-8.6, 0, -73), "SALOON", "WHISKY, TRAGO Y TUMBA. EL PIANISTA LLEVA TRES AÑOS MUERTO. TOCA MEJOR.", 90.0)
	_sign(Vector3(-11, 0, -94.5), "IGLESIA", "LA CAMPANA SUENA SOLA DESDE QUE SE LLEVARON AL PADRE A LA MESA. NADIE LA TOCA. NADIE LA PARA.", 90.0)
	_sign(Vector3(28.5, 0, -52), "MOLINO DEL VIEJO TOBÍAS", "EL AGUA SABE A CENIZA. EL VIENTO SUSURRA TU NOMBRE. TOBÍAS SE FUE A LA MESA CON EL RESTO.")
	_sign(Vector3(20.5, 0, -68.5), "FUNERARIA", "SE ENTIERRAN DIFUNTOS A DOMICILIO. SE RECOGEN DIFUNTOS QUE SE LEVANTAN. TARIFAS A CONVENIR.", -90.0)
	_sign(Vector3(-8.5, 0, -118), "NOTA DE UN AYUDANTE", "EL SHERIFF SE ARRANCÓ LA CARA PARA NO RECONOCER A LOS QUE COLGABA. SE CLAVÓ LA ESTRELLA PARA NO OLVIDARSE DE QUIÉN ERA.")
	_sign(Vector3(79, 0, -78.5), "LOCOMOTORA N.º 7", "SE DESCARRILÓ HACIA EL SOL. LA VIUDA SIGUIÓ SIN ELLA, CON OCHO PATAS Y SIN DESTINO.", -25.0)
	_sign(Vector3(110, 0, -97), "MINA DEL SOL NEGRO", "CAVAMOS HASTA DAR CON ALGO QUE NO ERA ORO. PROHIBIDO ENTRAR. ENTRARON TODOS.", 0.0)
	_sign(Vector3(124, 0, -84), "PUENTE DE CABALLETES", "CARGA MÁXIMA: 40 TONELADAS O TRES MUERTOS.")
	_sign(Vector3(60, 0, -84), "HORARIO DEL FERROCARRIL", "SALIDA: 6 EN PUNTO. LLEGADA: NUNCA. EL TREN NO PARA, Y TÚ TAMPOCO DEBERÍAS.")
	_sign(Vector3(-9, 0, -178), "TÓTEM DE PEREGRINO", "CADA CALAVERA SUBIÓ A VER EL SOL. NINGUNA BAJÓ A CONTARLO.", 90.0, true)
	_sign(Vector3(-3, 0, -215), "LÁPIDA", "SI LLEGASTE HASTA AQUÍ, EL PREDICADOR YA SABE TU NOMBRE. TAMBIÉN A ÉL LO COLGARON, Y TAMBIÉN VOLVIÓ.", 0.0, true)
	_sign(Vector3(3, 0, 5), "CARTEL", "AQUÍ CUELGAN A LOS LADRONES. ÚLTIMO AHORCADO: TÚ. (Alguien ha tachado la fecha.)")
	_sign(Vector3(-5, 0, -2), "LÁPIDA", "AQUÍ YACE NADIE. EL SUELO SE LEVANTA CADA NOCHE.", 0.0, true)
	_sign(Vector3(4, 0, -30), "CARTEL", "SAN CENIZA, 1 MILLA. NO SE ADMITEN MUERTOS EN EL SALOON. SE ADMITEN, PERO NO SE SIRVE.")
	_sign(Vector3(-9, 0, -56), "CARTEL", "POR ORDEN DEL SHERIFF: QUEDA PROHIBIDO MORIR EN LA VÍA PÚBLICA.")
	_sign(Vector3(9, 0, -111), "CARTEL", "EL SHERIFF SIN CARA ESPERA EN LA PLAZA. ÉL FUE QUIEN TE COLGÓ.")
	_sign(Vector3(42, 0, -92), "CARTEL", "CAÑÓN DEL FERROCARRIL MUERTO. EL TREN NO PARA. NUNCA PARÓ.")
	_sign(Vector3(133, 0, -83), "CARTEL", "LA VIUDA DE HIERRO LLEVA AÑOS ESPERANDO UN TREN QUE NO LLEGA.", -90.0)
	_sign(Vector3(0, 0, -160), "PUERTA DEL JUICIO", "DOS SELLOS GUARDAN LA MESA. ROMPE AL SHERIFF Y A LA VIUDA." if not _gate_open else "LOS SELLOS ESTÁN ROTOS. EL SOL NEGRO TE ESPERA.")
	_sign(Vector3(4, 0, -208), "LÁPIDA", "EL PREDICADOR DESENTERRÓ EL SOL. EL SOL LO DESENTERRÓ A ÉL.", 0.0, true)


# ================================================================ jefes
func _boss(id: String, pos: Vector3, wall_pos: Vector3, wall_rot: float, wall_width: float) -> void:
	if GameState.is_boss_defeated(id):
		return
	var boss := _inst(Registry.BOSS_SCENES[id], pos, wall_rot)
	if boss == null:
		return
	var w := _inst(Registry.SCENE_DUST_WALL, wall_pos, wall_rot)
	if w == null:
		return
	w.set("boss_id", id)
	w.set("width", wall_width)
	w.set("boss_path", boss.get_path())


func _build_bosses() -> void:
	_boss("sheriff", Vector3(0, 0, -128), Vector3(0, 0, -112), 0.0, 14.0)
	_boss("widow", Vector3(163, 0, -90), Vector3(138, 0, -88), -90.0, 14.0)
	_boss("preacher", Vector3(0, 0, -268), Vector3(0, 0, -245), 0.0, 24.0)


func _spawn_grave() -> void:
	if GameState.grave.is_empty():
		return
	var p := GameState.grave_position()
	_inst(Registry.SCENE_GRAVE, Vector3(p.x, 0, p.z))


# ================================================================ jugador y zonas
func _spawn_player() -> void:
	if not ResourceLoader.exists(Registry.SCENE_PLAYER):
		return
	var p := (load(Registry.SCENE_PLAYER) as PackedScene).instantiate() as Node3D
	var t := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, PI), WAKE_POINT)
	var cf := get_campfire(GameState.last_campfire) if GameState.last_campfire != "" else null
	if cf != null and cf.has_method("get_spawn_transform"):
		t = cf.call("get_spawn_transform")
	add_child(p)
	if p.has_method("teleport_to"):
		p.call("teleport_to", t)
	else:
		p.global_transform = t
	_player = p


func _zone_for(pos: Vector3) -> String:
	if pos.z < -135.0:
		return Registry.ZONE_MESA
	if pos.x > 35.0:
		return Registry.ZONE_CANYON
	if pos.z > -40.0:
		return Registry.ZONE_GALLOWS
	return Registry.ZONE_TOWN


func _update_zone() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(Registry.GROUP_PLAYER) as Node3D
		return
	var pz := _player.global_position
	var arena := pz.z < -243.0
	if arena != _in_arena:
		_in_arena = arena
		_decor.set_arena(arena)
		if _zone == Registry.ZONE_MESA:
			_set_mood("arena" if arena else "mesa", 1.5)
	var z := _zone_for(pz)
	if z == _zone:
		return
	_zone = z
	Events.zone_entered.emit(z)
	Events.message.emit(String(Registry.ZONE_NAMES[z]), 3.0)
	Audio.play_music(StringName(z))
	_decor.set_zone(z)
	_set_mood("arena" if (_in_arena and z == Registry.ZONE_MESA) else z)


func _build_gates() -> void:
	# Atajo: portón del cementerio (se abre desde dentro) que conecta la horca con el oeste del pueblo
	var g := ShortcutGate.new()
	g.gate_id = "gallows_west"
	g.width = 6.0
	g.position = Vector3(-32, 0, -12)
	g.rotation_degrees.y = 90.0
	add_child(g)


# ================================================================ ganchos de desarrollo (capturas)
func _tp(pos: Vector3) -> void:
	var p := get_tree().get_first_node_in_group(Registry.GROUP_PLAYER) as Node3D
	if p == null:
		return
	var t := Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.1, 0))
	if p.has_method("teleport_to"):
		p.call("teleport_to", t)
	else:
		p.global_transform = t


func teleport_town() -> void:
	_tp(Vector3(0, 0, -75))


func teleport_canyon() -> void:
	_tp(Vector3(75, 0, -84))


func teleport_mesa() -> void:
	_tp(Vector3(0, 0, -205))


func teleport_sheriff() -> void:
	_tp(Vector3(0, 0, -104))


func teleport_widow() -> void:
	_tp(Vector3(130, 0, -88))


func teleport_preacher() -> void:
	_tp(Vector3(0, 0, -238))
