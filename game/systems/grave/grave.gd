class_name Grave
extends Area3D
## Tumba con los dientes perdidos. Tocarla los recupera.

var _glow: OmniLight3D
var _t: float = 0.0
var _done: bool = false


func _ready() -> void:
	collision_layer = Registry.MASK_INTERACT
	collision_mask = Registry.MASK_PLAYER
	monitoring = true
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.3
	cs.shape = sh
	cs.position.y = 0.6
	add_child(cs)
	MeshKit.box(Vector3(0.9, 0.2, 1.8), Palette.DIRT, Vector3(0, 0.1, 0.2), Vector3.ZERO, self)
	MeshKit.box(Vector3(0.7, 1.0, 0.18), Palette.ASH, Vector3(0, 0.6, -0.6), Vector3(0, 0, 4), self)
	MeshKit.cylinder(0.45, 0.45, 0.04, Palette.BLACK, Vector3(0.1, 1.15, -0.6), Vector3(0, 0, 8), self, 10)
	MeshKit.cylinder(0.25, 0.25, 0.22, Palette.BLACK, Vector3(0.1, 1.28, -0.6), Vector3(0, 0, 8), self, 10)
	MeshKit.sphere(0.12, Palette.GOLD, Vector3(-0.2, 0.3, 0.5), self, 6).material_override = MeshKit.material(Palette.GOLD, 0.4, Palette.GOLD, 2.0)
	_glow = OmniLight3D.new()
	_glow.light_color = Palette.GOLD
	_glow.light_energy = 1.6
	_glow.omni_range = 6.0
	_glow.position.y = 1.0
	add_child(_glow)
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_t += delta
	_glow.light_energy = 1.6 + sin(_t * 3.0) * 0.5


func _on_body(body: Node3D) -> void:
	if _done or not body.is_in_group(Registry.GROUP_PLAYER):
		return
	_done = true
	var amount := GameState.recover_grave()
	Events.message.emit("DIENTES RECUPERADOS", 2.5)
	Audio.play(&"teeth_pickup", global_position)
	Audio.play(&"grave_whisper", global_position)
	var tw := create_tween()
	tw.tween_property(_glow, "light_energy", 0.0, 0.6)
	tw.tween_callback(queue_free)
	if amount <= 0:
		queue_free()
