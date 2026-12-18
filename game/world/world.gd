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
var _vista: WorldVista
var _cliffs: RockKit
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
	_vista = WorldVista.new()
	_vista.name = "Vista"
	add_child(_vista)
	_vista.build()
	_cull_small_meshes(self)
	_spawn_grave()
	_spawn_player()
	Events.boss_defeated.connect(_on_boss_defeated)


# ================================================================ utilidades
## Rendimiento: las mallas pequeñas estáticas dejan de dibujarse lejos (reduce draw calls).
func _cull_small_meshes(root: Node) -> void:
	for c in root.get_children():
		if c is CharacterBody3D or c is RigidBody3D or c is CPUParticles3D or c is GPUParticles3D:
			continue
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null and mi.visibility_range_end <= 0.0 and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				var sz := mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale()
				var big := maxf(sz.x, maxf(sz.y, sz.z))
				if big < 3.0:
					mi.visibility_range_end = 90.0
					mi.visibility_range_end_margin = 10.0
					mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				elif big < 8.0:
					mi.visibility_range_end = 160.0
					mi.visibility_range_end_margin = 15.0
		_cull_small_meshes(c)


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


## Pared de acantilado entre dos puntos: peñascos estratificados (malla fusionada) cuya base ES la colisión
## (forma convexa extruida), así no hay paredes invisibles ni rocas atravesables a ras de suelo.
func _cliff_line(a: Vector3, b: Vector3, height: float, thick: float = 6.0) -> void:
	var dir := b - a
	var length := dir.length()
	var n: int = maxi(1, ceili(length / 8.0))
	var ry := rad_to_deg(atan2(dir.x, dir.z))
	for i in n:
		var c := a + dir * ((float(i) + 0.5) / float(n))
		var h := height * rng.randf_range(0.85, 1.5)
		var half := Vector2(thick * 0.5 + rng.randf_range(0.0, 1.2), length / float(n) * 0.5 + 1.8)
		var tiers := rng.randi_range(2, 4)
		var ring := _cliffs.crag(Vector3(c.x, -0.6, c.z), half, h + 0.6, _strata(), rng.randi_range(7, 9), tiers, 0.07, ry, 0.16)
		RockKit.ring_body(self, ring, -0.6, h)
		# Agujas y bloques sueltos en lo alto (solo visuales, no se alcanzan)
		if rng.randf() < 0.45:
			var off := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-2.0, 2.0)).rotated(Vector3.UP, deg_to_rad(ry))
			_cliffs.crag(Vector3(c.x, h - 0.4, c.z) + off, Vector2(1.2, 1.6) * rng.randf_range(0.8, 1.6), rng.randf_range(2.0, 5.5), _strata(), 6, 2, 0.2, rng.randf_range(0, 180), 0.3, 0.4)


## Colores de estratos de arenisca (rojo, ocre, crema) para acantilados y mesas.
func _strata() -> Array[Color]:
	var base := _rock_color()
	var cols: Array[Color] = [base.darkened(0.12), base.lerp(Color("c98a5a"), 0.45), base, base.lerp(Color("e0b07a"), 0.35)]
	return cols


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
	MeshKit.box(Vector3(size.x, 0.05, size.y), color, Vector3(center.x, 0.02 + center.y, center.z), Vector3.ZERO, self)


# ================================================================ entorno
func _build_environment() -> void:
	var env := WorldEnvironment.new()
	_env = Environment.new()
	var sky := Sky.new()
	_sky = ProceduralSkyMaterial.new()
	_sky.sky_top_color = Palette.SKY_TOP
	_sky.sky_horizon_color = Palette.SUNSET
	_sky.sky_curve = 0.09
	_sky.ground_horizon_color = Color("b77a4e")
	_sky.ground_bottom_color = Palette.DIRT
	_sky.ground_curve = 0.04
	_sky.sun_angle_max = 32.0
	_sky.sun_curve = 0.06
	sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.38
	_env.tonemap_exposure = 0.82
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.12
	_env.adjustment_saturation = 1.08
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 6.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_strength = 1.05
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.0
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Niebla de distancia: perspectiva aérea (lo lejano toma el color del cielo) + bruma baja de polvo
	_env.fog_enabled = true
	_env.fog_light_color = Color("d9925a")
	_env.fog_density = 0.0014
	_env.fog_sun_scatter = 0.45
	_env.fog_aerial_perspective = 0.55
	_env.fog_sky_affect = 0.25
	_env.fog_height = 4.0
	_env.fog_height_density = 0.012
	# Niebla volumétrica moderada: rayos de sol entre edificios y rocas
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.006
	_env.volumetric_fog_albedo = Color("ffd2a8")
	_env.volumetric_fog_anisotropy = 0.72
	_env.volumetric_fog_length = 90.0
	_env.volumetric_fog_sky_affect = 0.0
	_env.volumetric_fog_ambient_inject = 0.15
	env.environment = _env
	add_child(env)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("ffb77a")
	_sun.light_energy = 1.15
	_sun.light_volumetric_fog_energy = 1.6
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.2
	_sun.directional_shadow_max_distance = 110.0
	_sun.directional_shadow_blend_splits = true
	_sun.rotation_degrees = Vector3(-16, -135, 0)
	add_child(_sun)


## Ambiente por zona (cielo, sol, ambiente, exposición y niebla). "arena" = cima de la Mesa, muy iluminada.
const MOODS: Dictionary = {
	"gallows": {"top": "232a52", "hor": "ff7a45", "sun": "ffae70", "sun_e": 1.0, "amb": 0.42, "exp": 0.8, "fog": 0.0022, "fog_c": "b98c78", "x": -14.0, "vol": 0.012, "sky_a": 0.3},
	"town": {"top": "262b58", "hor": "ffa468", "sun": "ffb77a", "sun_e": 1.3, "amb": 0.7, "exp": 0.9, "fog": 0.0013, "fog_c": "d9925a", "x": -16.0, "vol": 0.006, "sky_a": 0.22},
	"canyon": {"top": "2e3160", "hor": "ff7c3a", "sun": "ffc08a", "sun_e": 1.15, "amb": 0.4, "exp": 0.8, "fog": 0.0011, "fog_c": "e0965a", "x": -17.0, "vol": 0.005, "sky_a": 0.22},
	"mesa": {"top": "1a1232", "hor": "6a2440", "sun": "b894d0", "sun_e": 1.5, "amb": 0.85, "exp": 0.98, "fog": 0.0014, "fog_c": "6a4258", "x": -58.0, "vol": 0.008, "sky_a": 0.3},
	"arena": {"top": "1c1238", "hor": "7a2a46", "sun": "c8a8ff", "sun_e": 1.7, "amb": 1.15, "exp": 1.05, "fog": 0.0008, "fog_c": "7a4a68", "x": -62.0, "vol": 0.004, "sky_a": 0.3},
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
	_mood_tw.tween_property(_env, "volumetric_fog_density", float(m["vol"]), time)
	_mood_tw.tween_property(_env, "fog_sky_affect", float(m["sky_a"]), time)
	if _vista != null:
		_vista.set_sun_disc(key != "mesa" and key != "arena", time)


# ================================================================ terreno
func _build_ground() -> void:
	MeshKit.static_box(self, Vector3(300, 1, 400), Vector3(78, -0.5, -135), Palette.SAND)
	for i in 40:
		var p := Vector3(rng.randf_range(-40, 190), 0, rng.randf_range(-300, 30))
		var s := Vector2(rng.randf_range(4, 14), rng.randf_range(4, 14))
		_path(p, s, Palette.SAND.lerp(Palette.SAND_DARK, rng.randf_range(0.3, 0.8)))
	_path(Vector3(0, 0, -30), Vector2(5, 70), Palette.SAND_DARK)
	_path(Vector3(0, 0, -190), Vector2(7, 110), Palette.SAND_DARK)
	var street_col := Palette.SAND.lightened(0.12)
	_path(Vector3(0, 0, -85), Vector2(14, 56), street_col)
	_path(Vector3(22, 0, -85), Vector2(40, 8), street_col)
	# Parches de variación sobre la calle (ligeramente más altos para evitar z-fighting)
	for j in 14:
		var pp := Vector3(rng.randf_range(-5.5, 5.5), 0.01 * (j + 1), rng.randf_range(-111, -59))
		var pc := street_col.lerp(Palette.SAND if j % 2 == 0 else Palette.SAND_DARK, rng.randf_range(0.3, 0.7))
		_path(pp, Vector2(rng.randf_range(1.5, 4.5), rng.randf_range(2.0, 6.0)), pc)
	_path(Vector3(0, 0, -128), Vector2(40, 30), Palette.SAND_DARK)


func _build_borders() -> void:
	_cliffs = RockKit.new(31)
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
	_cliffs.build(self, true)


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
## Edificio western visto a la altura de los ojos: cuerpo con colisión, fachada falsa escalonada con cornisa,
## letrero de madera con nombre, porche con postes, barandilla y tejadillo, ventanas con marco y luz cálida,
## planta alta con ventanas si es alto. Fachada hacia +Z local. Devuelve el nodo raíz (para añadir detalles).
func _building(pos: Vector3, size: Vector3, rot_y: float, color: Color, title: String, subtitle: String = "", tall_front: bool = true) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = rot_y
	add_child(b)
	var fz := size.z * 0.5
	var trim := color.darkened(0.45)
	MeshKit.static_box(b, size, Vector3(0, size.y * 0.5, 0), color)
	# Tablas horizontales de la fachada (sombras finas: lectura de madera de cerca)
	var plank_y := 0.55
	while plank_y < size.y - 0.2:
		_trim(Vector3(size.x, 0.05, 0.04), color.darkened(0.22), Vector3(0, plank_y, fz + 0.02), b)
		plank_y += 0.55
	# Esquineras y zócalo
	for sx in [-1.0, 1.0]:
		_trim(Vector3(0.2, size.y, 0.2), trim, Vector3(sx * (size.x * 0.5 - 0.05), size.y * 0.5, fz), b)
	_trim(Vector3(size.x + 0.1, 0.35, 0.12), trim, Vector3(0, 0.18, fz + 0.02), b)
	var top := size.y
	if tall_front:
		# Fachada falsa escalonada (el clásico frontón western) con cornisa
		var fh := 2.0
		MeshKit.box(Vector3(size.x + 0.4, fh, 0.3), color.darkened(0.08), Vector3(0, size.y + fh * 0.5, fz), Vector3.ZERO, b)
		MeshKit.box(Vector3(size.x * 0.45, 0.7, 0.3), color.darkened(0.08), Vector3(0, size.y + fh + 0.35, fz), Vector3.ZERO, b)
		_trim(Vector3(size.x + 0.7, 0.2, 0.5), trim, Vector3(0, size.y + fh, fz + 0.05), b)
		_trim(Vector3(size.x * 0.45 + 0.3, 0.18, 0.45), trim, Vector3(0, size.y + fh + 0.75, fz + 0.05), b)
		for sx in [-1.0, 1.0]:
			_trim(Vector3(0.35, 0.35, 0.4), trim, Vector3(sx * (size.x * 0.5 + 0.1), size.y + fh + 0.15, fz + 0.05), b)
		top = size.y + fh
	MeshKit.box(Vector3(size.x + 0.8, 0.25, size.z + 0.8), Palette.WOOD_DARK, Vector3(0, size.y + 0.1, 0), Vector3(2.5, 0, 0), b)
	# Porche: entarimado, postes, barandilla, vigas y tejadillo inclinado
	var porch_d := 2.2
	MeshKit.box(Vector3(size.x, 0.25, porch_d), Palette.WOOD, Vector3(0, 0.12, fz + porch_d * 0.5), Vector3.ZERO, b)
	_trim(Vector3(size.x, 0.12, 0.12), Palette.WOOD_DARK, Vector3(0, 0.2, fz + porch_d), b)
	MeshKit.box(Vector3(size.x + 0.3, 0.14, porch_d + 0.3), Palette.WOOD_DARK, Vector3(0, 3.05, fz + porch_d * 0.5 + 0.1), Vector3(-7, 0, 0), b)
	_trim(Vector3(size.x, 0.2, 0.2), Palette.WOOD_DARK, Vector3(0, 2.85, fz + porch_d - 0.1), b)
	var posts: int = maxi(2, int(size.x / 3.0) + 1)
	for i in posts:
		var px := -size.x * 0.5 + 0.2 + (size.x - 0.4) * float(i) / float(posts - 1)
		MeshKit.box(Vector3(0.2, 2.9, 0.2), Palette.WOOD_DARK, Vector3(px, 1.45, fz + porch_d - 0.1), Vector3.ZERO, b)
		_trim(Vector3(0.5, 0.12, 0.12), Palette.WOOD_DARK, Vector3(px, 2.65, fz + porch_d - 0.1), b, Vector3(0, 0, 0))
	# Barandilla a ambos lados de la puerta
	for sx in [-1.0, 1.0]:
		var rx: float = sx * (size.x * 0.25 + 0.6)
		var rl := size.x * 0.5 - 1.6
		if rl > 0.6:
			_trim(Vector3(rl, 0.1, 0.1), Palette.WOOD, Vector3(rx, 1.0, fz + porch_d - 0.1), b)
			_trim(Vector3(rl, 0.08, 0.08), Palette.WOOD, Vector3(rx, 0.6, fz + porch_d - 0.1), b)
	# Puerta con marco y escalón
	MeshKit.box(Vector3(1.3, 2.3, 0.1), Palette.BLACK, Vector3(0, 1.2, fz + 0.03), Vector3.ZERO, b)
	_trim(Vector3(1.7, 0.18, 0.16), trim, Vector3(0, 2.42, fz + 0.06), b)
	for sx in [-1.0, 1.0]:
		_trim(Vector3(0.16, 2.4, 0.16), trim, Vector3(sx * 0.75, 1.2, fz + 0.06), b)
	# Ventanas de planta baja (luz cálida, marco, cruz y contraventanas)
	for sx in [-1.0, 1.0]:
		_window(b, Vector3(sx * size.x * 0.32, 1.75, fz), Vector2(1.2, 1.15), trim, true)
	# Planta alta si el edificio es alto
	if size.y >= 4.8:
		var wins: int = maxi(2, int(size.x / 3.2))
		for i in wins:
			var wx := -size.x * 0.5 + size.x * (float(i) + 0.5) / float(wins)
			_window(b, Vector3(wx, size.y - 1.2, fz), Vector2(0.85, 1.1), trim, (i + int(pos.z)) % 3 != 0)
	# Letrero de madera con el nombre (legible a ras de suelo)
	if title != "":
		var sign_y := (size.y + 1.0) if tall_front else (size.y - 0.55)
		var sw := minf(size.x - 0.6, 0.42 * float(title.length()) + 1.2)
		MeshKit.box(Vector3(sw, 1.05, 0.12), Palette.WOOD.darkened(0.2), Vector3(0, sign_y, fz + 0.2), Vector3.ZERO, b)
		_trim(Vector3(sw + 0.2, 0.1, 0.16), trim, Vector3(0, sign_y + 0.55, fz + 0.22), b)
		_trim(Vector3(sw + 0.2, 0.1, 0.16), trim, Vector3(0, sign_y - 0.55, fz + 0.22), b)
		var l := Label3D.new()
		l.text = title
		l.font_size = 72
		l.pixel_size = minf(0.0105, (sw - 0.4) / maxf(1.0, float(title.length()) * 44.0))
		l.modulate = Color("f1e3c2")
		l.outline_size = 10
		l.outline_modulate = Color("2a1a10")
		l.position = Vector3(0, sign_y + (0.1 if subtitle != "" else 0.0), fz + 0.28)
		l.double_sided = false
		b.add_child(l)
		if subtitle != "":
			var l2 := Label3D.new()
			l2.text = subtitle
			l2.font_size = 40
			l2.pixel_size = 0.008
			l2.modulate = Color("e7b43c")
			l2.outline_size = 8
			l2.outline_modulate = Color("2a1a10")
			l2.position = Vector3(0, sign_y - 0.33, fz + 0.28)
			l2.double_sided = false
			b.add_child(l2)
	return b


## Tabla de madera con nombre y subtítulo (letreros sueltos).
func _label_board(parent: Node3D, title: String, subtitle: String, pos: Vector3, width: float) -> void:
	MeshKit.box(Vector3(width, 1.1, 0.12), Palette.WOOD.darkened(0.2), pos, Vector3.ZERO, parent)
	var l := Label3D.new()
	l.text = title
	l.font_size = 72
	l.pixel_size = minf(0.0105, (width - 0.4) / maxf(1.0, float(title.length()) * 44.0))
	l.modulate = Color("f1e3c2")
	l.outline_size = 10
	l.outline_modulate = Color("2a1a10")
	l.double_sided = false
	l.position = pos + Vector3(0, 0.12, 0.08)
	parent.add_child(l)
	if subtitle != "":
		var l2 := Label3D.new()
		l2.text = subtitle
		l2.font_size = 40
		l2.pixel_size = minf(0.008, (width - 0.3) / maxf(1.0, float(subtitle.length()) * 24.0))
		l2.modulate = Color("e7b43c")
		l2.outline_size = 8
		l2.outline_modulate = Color("2a1a10")
		l2.double_sided = false
		l2.position = pos + Vector3(0, -0.32, 0.08)
		parent.add_child(l2)


## Pieza de remate pequeña: sin sombra y con distancia de visibilidad (rendimiento).
func _trim(size: Vector3, c: Color, pos: Vector3, parent: Node3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshKit.box(size, c, pos, rot, parent)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	return mi


## Ventana con marco, cruceta, alféizar y (a veces) contraventanas abiertas.
func _window(b: Node3D, center: Vector3, wsize: Vector2, trim: Color, lit: bool) -> void:
	var glass := MeshKit.box(Vector3(wsize.x, wsize.y, 0.08), Color("ffcf7a") if lit else Color("2a2224"), center + Vector3(0, 0, 0.03), Vector3.ZERO, b)
	if lit:
		_emissive(glass, Color("ffb347"), 1.5)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var z := center.z + 0.08
	_trim(Vector3(wsize.x + 0.24, 0.12, 0.1), trim, Vector3(center.x, center.y + wsize.y * 0.5 + 0.06, z), b)
	_trim(Vector3(wsize.x + 0.4, 0.1, 0.22), trim, Vector3(center.x, center.y - wsize.y * 0.5 - 0.05, z + 0.04), b)
	_trim(Vector3(0.06, wsize.y, 0.06), trim, Vector3(center.x, center.y, z), b)
	_trim(Vector3(wsize.x, 0.06, 0.06), trim, Vector3(center.x, center.y + 0.05, z), b)
	for sx in [-1.0, 1.0]:
		_trim(Vector3(0.1, wsize.y + 0.1, 0.1), trim, Vector3(center.x + sx * (wsize.x * 0.5 + 0.05), center.y, z), b)
	if rng.randf() < 0.5:
		for sx in [-1.0, 1.0]:
			_trim(Vector3(wsize.x * 0.5, wsize.y + 0.05, 0.06), Palette.WOOD.lerp(Palette.CLOTH_BLUE, 0.3), Vector3(center.x + sx * (wsize.x * 0.75 + 0.12), center.y, z - 0.02), b)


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
	var saloon := _building(Vector3(-16, 0, -72), Vector3(10, 5, 12), 90.0, Color("8a5a3a"), "LA ÚLTIMA GOTA", "SALOON")
	var sl := OmniLight3D.new()
	sl.light_color = Color("ffa24a")
	sl.omni_range = 10.0
	sl.position = Vector3(0, 3, 8)
	saloon.add_child(sl)
	# Balcón del saloon (planta alta)
	MeshKit.box(Vector3(9.6, 0.18, 1.4), Palette.WOOD_DARK, Vector3(0, 3.2, 6.7), Vector3.ZERO, saloon)
	for i in 13:
		_trim(Vector3(0.06, 0.8, 0.06), Palette.WOOD, Vector3(-4.7 + i * 0.78, 3.7, 7.35), saloon)
	_trim(Vector3(9.6, 0.1, 0.1), Palette.WOOD, Vector3(0, 4.1, 7.35), saloon)
	var church := _building(Vector3(-18, 0, -98), Vector3(10, 6, 14), 90.0, Color("b9a283"), "", "", false)
	_label_board(church, "IGLESIA", "DE LA SANTA CENIZA", Vector3(0, 4.0, 11.56), 3.6)
	MeshKit.prism(Vector3(11, 3.5, 14.5), Palette.WOOD_DARK, Vector3(0, 7.7, 0), Vector3.ZERO, church)
	MeshKit.static_box(church, Vector3(4, 9, 4), Vector3(0, 4.5, 9.5), Color("b9a283"))
	MeshKit.box(Vector3(3.4, 2.4, 3.4), Color("b9a283"), Vector3(0, 10.2, 9.5), Vector3.ZERO, church)
	MeshKit.prism(Vector3(4.4, 2.6, 4.4), Palette.WOOD_DARK, Vector3(0, 12.7, 9.5), Vector3.ZERO, church)
	MeshKit.sphere(0.45, Palette.GOLD, Vector3(0, 10.2, 9.5), church, 8)
	MeshKit.box(Vector3(0.18, 1.6, 0.18), Palette.BONE, Vector3(0, 14.7, 9.5), Vector3.ZERO, church)
	MeshKit.box(Vector3(0.9, 0.18, 0.18), Palette.BONE, Vector3(0, 14.9, 9.5), Vector3.ZERO, church)
	# Rosetón encendido en el campanario
	var rose := MeshKit.cylinder(0.75, 0.75, 0.1, Color("ffcf7a"), Vector3(0, 6.6, 11.55), Vector3(90, 0, 0), church, 12)
	_emissive(rose, Color("ff9a4a"), 2.2)
	MeshKit.box(Vector3(1.8, 0.12, 0.14), Palette.WOOD_DARK, Vector3(0, 6.6, 11.62), Vector3.ZERO, church)
	MeshKit.box(Vector3(0.12, 1.8, 0.14), Palette.WOOD_DARK, Vector3(0, 6.6, 11.62), Vector3.ZERO, church)
	var sheriff := _building(Vector3(18, 0, -104), Vector3(9, 4.6, 10), -90.0, Color("7c6a58"), "OFICINA DEL SHERIFF")
	MeshKit.box(Vector3(0.3, 0.3, 0.05), Palette.GOLD, Vector3(2.5, 3.2, 5.1), Vector3(0, 0, 45), sheriff)
	var funeral := _building(Vector3(20, 0, -66), Vector3(8, 4.4, 9), -90.0, Color("3f3a45"), "FUNERARIA", "ATAÚDES A MEDIDA")
	MeshKit.box(Vector3(0.9, 0.5, 2.2), Palette.WOOD_DARK, Vector3(2.0, 0.5, 6.6), Vector3(0, 90, 0), funeral)
	# Ataúdes de pie apoyados en la fachada
	for k in 2:
		MeshKit.box(Vector3(0.75, 2.0, 0.3), Palette.WOOD_DARK.lightened(0.05 * k), Vector3(-2.9 + k * 0.85, 1.25, 4.75), Vector3(-6, 0, 0), funeral)
	_building(Vector3(-16, 0, -50), Vector3(8, 4, 8), 90.0, Color("86684a"), "ARMERÍA", "PÓLVORA Y PLOMO")
	_building(Vector3(18, 0, -46), Vector3(8, 4, 8), -90.0, Color("86684a"), "ESTABLO")
	# Calle completa: más negocios para que no quede ningún hueco vacío
	_building(Vector3(-16, 0, -60.5), Vector3(7.5, 4.2, 8), 90.0, Color("6f5a48"), "ALMACÉN", "ULTRAMARINOS")
	var hotel := _building(Vector3(-16, 0, -85), Vector3(9, 6.4, 10), 90.0, Color("7a4a3a"), "HOTEL", "CAMAS SIN DIFUNTO")
	MeshKit.box(Vector3(8.6, 0.18, 1.4), Palette.WOOD_DARK, Vector3(0, 4.25, 5.7), Vector3.ZERO, hotel)
	for i in 12:
		_trim(Vector3(0.06, 0.8, 0.06), Palette.WOOD, Vector3(-4.2 + i * 0.76, 4.75, 6.35), hotel)
	_trim(Vector3(8.6, 0.1, 0.1), Palette.WOOD, Vector3(0, 5.15, 6.35), hotel)
	var bank := _building(Vector3(19, 0, -76), Vector3(8, 5.2, 9), -90.0, Color("8c7a62"), "BANCO", "FUNDADO EN 1871")
	MeshKit.box(Vector3(1.0, 1.4, 1.0), Palette.BLACK, Vector3(3.0, 0.95, 5.0), Vector3.ZERO, bank)
	MeshKit.cylinder(0.22, 0.22, 0.06, Palette.GOLD, Vector3(3.0, 1.05, 5.52), Vector3(90, 0, 0), bank, 10)
	var smith := _building(Vector3(18, 0, -93), Vector3(8, 4.2, 8), -90.0, Color("5e4a3c"), "HERRERÍA", "HIERRO Y HERRADURAS")
	# Fragua encendida y yunque junto a la puerta
	MeshKit.static_box(smith, Vector3(1.4, 1.0, 1.2), Vector3(2.4, 0.5, 5.4), Palette.ASH)
	var coal := MeshKit.box(Vector3(1.0, 0.12, 0.8), Color("ff7a2a"), Vector3(2.4, 1.05, 5.4), Vector3.ZERO, smith)
	_emissive(coal, Color("ff5a1a"), 3.5)
	MeshKit.box(Vector3(0.7, 0.3, 0.3), Palette.METAL.darkened(0.4), Vector3(-2.4, 0.8, 5.6), Vector3.ZERO, smith)
	MeshKit.box(Vector3(0.3, 0.55, 0.3), Palette.BLACK, Vector3(-2.4, 0.4, 5.6), Vector3.ZERO, smith)
	var fl := OmniLight3D.new()
	fl.light_color = Color("ff7a3a")
	fl.light_energy = 1.4
	fl.omni_range = 7.0
	fl.position = Vector3(2.4, 1.8, 5.6)
	smith.add_child(fl)
	_building(Vector3(18, 0, -56), Vector3(7, 4.0, 7), -90.0, Color("6a5850"), "BARBERÍA", "MUELAS Y AFEITADO")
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
	var rocks := RockKit.new(77)
	for i in 40:
		var p := Vector3(rng.randf_range(-40, 190), 0, rng.randf_range(-110, 34))
		if _free_spot(p):
			_boulder(rocks, p, Vector3(rng.randf_range(0.9, 2.6), rng.randf_range(0.6, 1.6), rng.randf_range(0.9, 2.6)))
	for i in 30:
		var p := Vector3(rng.randf_range(-40, 190), 0.05, rng.randf_range(-110, 34))
		MeshKit.box(Vector3(0.7, 0.08, 0.1), Palette.BONE, p, Vector3(0, rng.randf_range(0, 180), 0), self)
		if rng.randf() < 0.3:
			MeshKit.sphere(0.2, Palette.BONE, p + Vector3(0.4, 0.1, 0), self, 6)
	for i in 24:
		var p := Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-244, -170))
		if absf(p.x) < 4.0:
			continue
		_boulder(rocks, p, Vector3(rng.randf_range(0.9, 2.2), rng.randf_range(0.7, 1.7), rng.randf_range(0.9, 2.2)))
	rocks.build(self, true)


## Roca suelta con colisión que coincide con su base.
func _boulder(kit: RockKit, p: Vector3, size: Vector3) -> void:
	var ring := kit.boulder(Vector3(p.x, 0, p.z), size, _rock_color(), rng.randf_range(0, 180))
	RockKit.ring_body(self, ring, -0.3, size.y * 0.8)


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
	# Reparto estilo souls: pocos enemigos, cada uno colocado con intención.
	_spawn_enemy("ghoul", Vector3(-14, 0, -8), 2, 4.0)
	_spawn_enemy("vulture", Vector3(0, 0, -14))
	_spawn_enemy("coyote", Vector3(-4, 0, -46), 2, 4.0)
	_spawn_enemy("ghoul", Vector3(-4, 0, -70))
	_spawn_enemy("gunslinger", Vector3(10, 0, -73))
	_spawn_enemy("ghoul", Vector3(4, 0, -94))
	_spawn_enemy("gunslinger", Vector3(-6, 0, -100))
	_spawn_enemy("cactus", Vector3(0, 0, -108))
	_spawn_enemy("cactus", Vector3(44, 0, -46))
	_spawn_enemy("cactus", Vector3(102, 0, -50))
	_spawn_enemy("gunslinger", Vector3(60, 0, -70))
	_spawn_enemy("dynamiter", Vector3(95, 0, -84))
	_spawn_enemy("dynamiter", Vector3(120, 0, -78))
	_spawn_enemy("gunslinger", Vector3(105, 0, -96))
	_spawn_enemy("vulture", Vector3(100, 0, -90))
	_spawn_enemy("ghoul", Vector3(0, 0, -185))
	_spawn_enemy("gunslinger", Vector3(-4, 0, -178))
	_spawn_enemy("dynamiter", Vector3(0, 0, -198))
	_spawn_enemy("cactus", Vector3(-7, 0, -222))
	_spawn_enemy("vulture", Vector3(0, 0, -232))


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


## Informe de rendimiento para smoke/shot (--call=perf_report@F)
func perf_report() -> void:
	var line := "PERF fps=%d proc=%.2fms phys=%.2fms draws=%d prims=%d objs=%d pos=%s" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		str(_player.global_position) if _player != null else "-"]
	print(line)
	var f := FileAccess.open("user://perf.txt", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open("user://perf.txt", FileAccess.WRITE)
	f.seek_end()
	f.store_line(line)
