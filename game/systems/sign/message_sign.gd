class_name MessageSign
extends Area3D
## Cartel o lápida con texto. Al interactuar muestra un subtítulo.

@export var speaker: String = "CARTEL"
@export_multiline var text: String = ""
@export var duration: float = 6.0
@export var tombstone: bool = false


func _ready() -> void:
	add_to_group(Registry.GROUP_INTERACTABLE)
	collision_layer = Registry.MASK_INTERACT
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.8
	cs.shape = sh
	cs.position.y = 0.8
	add_child(cs)
	if tombstone:
		MeshKit.box(Vector3(0.8, 1.1, 0.2), Palette.ASH, Vector3(0, 0.55, 0), Vector3.ZERO, self)
		MeshKit.cylinder(0.4, 0.4, 0.2, Palette.ASH, Vector3(0, 1.1, 0), Vector3(90, 0, 0), self, 10)
	else:
		MeshKit.cylinder(0.07, 0.07, 1.4, Palette.WOOD_DARK, Vector3(0, 0.7, 0), Vector3.ZERO, self, 6)
		MeshKit.box(Vector3(1.1, 0.6, 0.08), Palette.WOOD, Vector3(0, 1.35, 0.05), Vector3(0, 0, -3), self)
		MeshKit.box(Vector3(0.8, 0.05, 0.02), Palette.WOOD_DARK, Vector3(0, 1.42, 0.11), Vector3(0, 0, -3), self)
		MeshKit.box(Vector3(0.6, 0.05, 0.02), Palette.WOOD_DARK, Vector3(0, 1.28, 0.11), Vector3(0, 0, -3), self)


func get_interact_text() -> String:
	return "[E] Leer"


func interact(_player: Node3D) -> void:
	Events.subtitle.emit(speaker, text, duration)
