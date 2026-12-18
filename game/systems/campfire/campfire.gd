class_name Campfire
extends Area3D
## Hoguera: punto de descanso, guardado y viaje rápido.

@export var campfire_id: String = "gallows"
@export var display_name: String = "Hoguera"

var _light: OmniLight3D
var _flame: Node3D
var _t: float = randf() * 10.0
var _lit_fx: GPUParticles3D


func _ready() -> void:
	add_to_group(Registry.GROUP_CAMPFIRE)
	add_to_group(Registry.GROUP_INTERACTABLE)
	collision_layer = Registry.MASK_INTERACT
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 2.2
	cs.shape = sh
	cs.position.y = 0.5
	add_child(cs)
	_build()


func _build() -> void:
	# Piedras en círculo y leños cruzados
	for i in 8:
		var a := TAU * i / 8.0
		MeshKit.box(Vector3(0.35, 0.25, 0.3), Palette.ASH, Vector3(cos(a) * 0.8, 0.12, sin(a) * 0.8), Vector3(0, -rad_to_deg(a), 0), self)
	for i in 3:
		MeshKit.cylinder(0.09, 0.09, 1.2, Palette.WOOD_DARK, Vector3(0, 0.22, 0), Vector3(80, i * 60.0, 0), self, 6)
	_flame = Node3D.new()
	add_child(_flame)
	MeshKit.prism(Vector3(0.6, 1.0, 0.6), Palette.FIRE, Vector3(0, 0.75, 0), Vector3.ZERO, _flame).material_override = MeshKit.material(Palette.FIRE, 0.5, Palette.SUNSET, 3.0)
	MeshKit.prism(Vector3(0.35, 0.7, 0.35), Color("ffe08a"), Vector3(0, 0.7, 0), Vector3.ZERO, _flame).material_override = MeshKit.material(Color("ffe08a"), 0.5, Color("ffd060"), 3.0)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff9a4a")
	_light.light_energy = 2.2
	_light.omni_range = 9.0
	_light.position.y = 1.2
	_light.shadow_enabled = false
	add_child(_light)
	# Brasas
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.8
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0, 0.3, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	qm.material = MeshKit.material(Palette.FIRE, 0.5, Palette.FIRE, 4.0)
	var bm := qm.material as StandardMaterial3D
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	p.draw_pass_1 = qm
	p.position.y = 0.8
	add_child(p)
	_lit_fx = p
	_apply_lit()


func _apply_lit() -> void:
	var lit := GameState.lit_campfires.has(campfire_id)
	# Apagada: brasas tenues, llama pequeña
	_flame.scale = Vector3.ONE if lit else Vector3(0.45, 0.3, 0.45)
	_light.light_energy = 2.2 if lit else 0.4
	_lit_fx.emitting = lit


func _process(delta: float) -> void:
	_t += delta
	if GameState.lit_campfires.has(campfire_id):
		_light.light_energy = 2.2 + sin(_t * 17.0) * 0.35 + sin(_t * 7.3) * 0.25
		_flame.scale = Vector3(1.0 + sin(_t * 13.0) * 0.08, 1.0 + sin(_t * 19.0) * 0.12, 1.0 + cos(_t * 11.0) * 0.08)


func get_interact_text() -> String:
	return "[E] Descansar" if GameState.lit_campfires.has(campfire_id) else "[E] Encender hoguera"


func interact(_player: Node3D) -> void:
	if not GameState.lit_campfires.has(campfire_id):
		GameState.light_campfire(campfire_id)
		Events.message.emit("HOGUERA ENCENDIDA", 2.5)
		Audio.play(&"campfire_light", global_position)
		_apply_lit()
	GameState.last_campfire = campfire_id
	var menu := Game.open_menu(Registry.SCENE_REST_MENU)
	if menu != null and menu.has_method("setup"):
		menu.call("setup", campfire_id)


## Punto delante del fuego (hacia el sur), mirando al fuego.
func get_spawn_transform() -> Transform3D:
	var pos := global_position + Vector3(0, 0.1, 2.2)
	var t := Transform3D(Basis.IDENTITY, pos)
	return t.looking_at(global_position + Vector3(0, 0.1, 0), Vector3.UP)
