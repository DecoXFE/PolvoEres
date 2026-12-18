class_name Undertaker
extends Area3D
## El Enterrador: tendero altísimo y educado.

var _head: Node3D
var _t: float = 0.0


func _ready() -> void:
	add_to_group(Registry.GROUP_INTERACTABLE)
	collision_layer = Registry.MASK_INTERACT
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 2.4
	cs.shape = sh
	cs.position.y = 1.0
	add_child(cs)
	# Cuerpo de colisión para no atravesarlo
	var body := StaticBody3D.new()
	body.collision_layer = Registry.MASK_WORLD
	var bc := CollisionShape3D.new()
	var bs := CylinderShape3D.new()
	bs.radius = 0.4
	bs.height = 2.4
	bc.shape = bs
	bc.position.y = 1.2
	body.add_child(bc)
	add_child(body)
	# Modelo: levita larga negra, muy alto y delgado
	MeshKit.box(Vector3(0.5, 0.2, 0.3), Palette.BLACK, Vector3(-0.15, 0.1, 0), Vector3.ZERO, self)
	MeshKit.box(Vector3(0.5, 0.2, 0.3), Palette.BLACK, Vector3(0.15, 0.1, 0), Vector3.ZERO, self)
	MeshKit.prism(Vector3(0.8, 1.7, 0.45), Palette.BLACK, Vector3(0, 1.0, 0), Vector3(0, 0, 180), self)
	MeshKit.box(Vector3(0.55, 0.9, 0.35), Palette.BLACK, Vector3(0, 1.95, 0), Vector3.ZERO, self)
	MeshKit.box(Vector3(0.12, 0.8, 0.02), Palette.BONE, Vector3(0, 1.95, 0.18), Vector3.ZERO, self)
	MeshKit.capsule(0.08, 1.0, Palette.BLACK, Vector3(-0.38, 1.75, 0.05), Vector3(0, 0, 8), self)
	MeshKit.capsule(0.08, 1.0, Palette.BLACK, Vector3(0.38, 1.75, 0.05), Vector3(0, 0, -8), self)
	_head = Node3D.new()
	_head.position = Vector3(0, 2.6, 0)
	add_child(_head)
	MeshKit.box(Vector3(0.32, 0.45, 0.34), Palette.BONE, Vector3.ZERO, Vector3.ZERO, _head)
	MeshKit.box(Vector3(0.06, 0.06, 0.02), Palette.BLACK, Vector3(-0.08, 0.06, 0.18), Vector3.ZERO, _head)
	MeshKit.box(Vector3(0.06, 0.06, 0.02), Palette.BLACK, Vector3(0.08, 0.06, 0.18), Vector3.ZERO, _head)
	MeshKit.cylinder(0.3, 0.3, 0.04, Palette.BLACK, Vector3(0, 0.24, 0), Vector3.ZERO, _head, 10)
	MeshKit.cylinder(0.2, 0.2, 0.5, Palette.BLACK, Vector3(0, 0.5, 0), Vector3.ZERO, _head, 10)


func _process(delta: float) -> void:
	_t += delta
	_head.rotation.z = sin(_t * 0.8) * 0.06


func get_interact_text() -> String:
	return "[E] Hablar con El Enterrador"


func interact(_player: Node3D) -> void:
	Events.subtitle.emit("EL ENTERRADOR", "Pase, pase. Siempre hay trabajo para mí... y para usted.", 4.0)
	var menu := Game.open_menu(Registry.SCENE_SHOP)
	if menu != null and menu.has_method("setup"):
		menu.call("setup")
