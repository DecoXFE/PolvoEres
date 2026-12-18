class_name PreviewStage
extends Node3D
## Escenario de pruebas para que cada módulo vea su trabajo aislado (capturas con dev.cmd shot).
## Crea suelo, sol, entorno de atardecer y una cámara fija isométrica (si spawn_player=false).
## Uso: escena con raíz Node3D y un script que extienda PreviewStage; sobrescribe _build_preview().

@export var ground_size: float = 60.0
@export var spawn_player: bool = false
@export var camera_target: Vector3 = Vector3.ZERO
@export var camera_distance: float = 16.0

var camera: Camera3D


func _ready() -> void:
	add_to_group(&"dev_hooks")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Palette.SKY_TOP
	mat.sky_horizon_color = Palette.SUNSET
	mat.ground_horizon_color = Palette.SAND_DARK
	mat.ground_bottom_color = Palette.DIRT
	sky.sky_material = mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color("d9925a")
	e.fog_density = 0.004
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffc58a")
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-35, -60, 0)
	add_child(sun)
	MeshKit.static_box(self, Vector3(ground_size, 1.0, ground_size), Vector3(0, -0.5, 0), Palette.SAND)
	if spawn_player and ResourceLoader.exists(Registry.SCENE_PLAYER):
		var p := (load(Registry.SCENE_PLAYER) as PackedScene).instantiate() as Node3D
		add_child(p)
		p.global_position = Vector3(0, 0.1, 6)
	else:
		camera = Camera3D.new()
		camera.fov = 50.0
		add_child(camera)
		camera.position = camera_target + Vector3(0, camera_distance * 0.8, camera_distance * 0.6)
		camera.look_at(camera_target + Vector3.UP, Vector3.UP)
		camera.current = true
	_build_preview()


## Sobrescribe para añadir lo que quieras ver.
func _build_preview() -> void:
	pass
