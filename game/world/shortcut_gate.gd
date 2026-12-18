class_name ShortcutGate
extends Area3D
## Atajo estilo souls: portón atrancado que solo se abre desde un lado (+Z local = lado "de dentro").
## Una vez abierto queda abierto para siempre (flag guardado).

@export var gate_id: String = "gate"
@export var width: float = 6.0
@export var locked_text: String = "ESTÁ ATRANCADA POR EL OTRO LADO"
@export var open_text: String = "EL PORTÓN SE ABRE. HAS ABIERTO UN ATAJO"

var _open: bool = false
var _blocker: StaticBody3D
var _leaves: Array[Node3D] = []


func _ready() -> void:
	add_to_group(Registry.GROUP_INTERACTABLE)
	collision_layer = Registry.MASK_INTERACT
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, 2.4, 3.6)
	cs.shape = sh
	cs.position.y = 1.2
	add_child(cs)
	var half := width * 0.5
	# Postes y dintel
	for sx in [-1.0, 1.0]:
		MeshKit.static_box(self, Vector3(0.4, 3.0, 0.4), Vector3(sx * (half + 0.2), 1.5, 0), Palette.WOOD_DARK)
	MeshKit.box(Vector3(width + 1.0, 0.3, 0.35), Palette.WOOD_DARK, Vector3(0, 3.1, 0), Vector3.ZERO, self)
	MeshKit.sphere(0.2, Palette.BONE, Vector3(0, 3.5, 0), self, 6)
	# Hojas
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var pivot := Node3D.new()
		pivot.position = Vector3(s * half, 0, 0)
		add_child(pivot)
		var lw := half * 0.98
		MeshKit.box(Vector3(lw, 0.14, 0.1), Palette.WOOD, Vector3(-s * lw * 0.5, 0.5, 0), Vector3.ZERO, pivot)
		MeshKit.box(Vector3(lw, 0.14, 0.1), Palette.WOOD, Vector3(-s * lw * 0.5, 1.2, 0), Vector3.ZERO, pivot)
		MeshKit.box(Vector3(lw, 0.14, 0.1), Palette.WOOD, Vector3(-s * lw * 0.5, 1.9, 0), Vector3.ZERO, pivot)
		MeshKit.box(Vector3(lw, 0.1, 0.1), Palette.RUST, Vector3(-s * lw * 0.5, 1.2, 0.02), Vector3(0, 0, s * 38.0), pivot)
		_leaves.append(pivot)
	# Cadena y candado (se ve del lado de dentro)
	MeshKit.box(Vector3(0.5, 0.12, 0.08), Palette.METAL, Vector3(0, 1.2, 0.1), Vector3.ZERO, self)
	MeshKit.box(Vector3(0.18, 0.22, 0.1), Palette.GOLD, Vector3(0, 1.05, 0.12), Vector3.ZERO, self)
	_blocker = StaticBody3D.new()
	_blocker.collision_layer = Registry.MASK_WORLD
	_blocker.position.y = 1.2
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(width, 2.4, 0.3)
	bcs.shape = bsh
	_blocker.add_child(bcs)
	add_child(_blocker)
	if GameState.get_flag("gate_" + gate_id):
		_set_open(false)


func get_interact_text() -> String:
	return "" if _open else "[E] Cerrojo"


func interact(player: Node3D) -> void:
	if _open:
		return
	var inside := to_local(player.global_position).z > 0.0
	if not inside:
		Events.subtitle.emit("PORTÓN", locked_text, 3.0)
		Audio.play(&"ui_back", global_position)
		return
	GameState.set_flag("gate_" + gate_id)
	Events.message.emit(open_text, 2.5)
	Audio.play(&"door_open", global_position)
	_set_open(true)


func _set_open(animate: bool) -> void:
	_open = true
	_blocker.set_deferred("collision_layer", 0)
	set_deferred("collision_layer", 0)
	for i in _leaves.size():
		var s := -1.0 if i == 0 else 1.0
		var target := s * 100.0
		if animate:
			create_tween().tween_property(_leaves[i], "rotation_degrees:y", target, 1.2).set_trans(Tween.TRANS_QUAD)
		else:
			_leaves[i].rotation_degrees.y = target
