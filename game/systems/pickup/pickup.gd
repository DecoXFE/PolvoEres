class_name Pickup
extends Area3D
## Objeto flotante que se recoge al tocarlo.

@export_enum("ammo", "dynamite", "flask", "teeth", "whisky_upgrade") var kind: String = "ammo"
@export var amount: int = 6
@export var pickup_id: String = ""

var _item: Node3D
var _t: float = randf() * 6.0


func _ready() -> void:
	if pickup_id != "" and GameState.get_flag("pickup_" + pickup_id, false):
		queue_free()
		return
	collision_layer = Registry.MASK_PICKUP
	collision_mask = Registry.MASK_PLAYER
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.1
	cs.shape = sh
	cs.position.y = 0.8
	add_child(cs)
	_item = Node3D.new()
	_item.position.y = 0.8
	add_child(_item)
	_build_item()
	var l := OmniLight3D.new()
	l.light_color = _color()
	l.light_energy = 0.8
	l.omni_range = 3.5
	l.position.y = 0.9
	add_child(l)
	body_entered.connect(_on_body)


func _color() -> Color:
	match kind:
		"ammo": return Palette.GOLD
		"dynamite": return Color("d94a3a")
		"teeth": return Palette.BONE
		_: return Color("e0b060")


func _build_item() -> void:
	var c := _color()
	var em := MeshKit.material(c, 0.4, c, 1.2)
	match kind:
		"ammo":
			for i in 3:
				MeshKit.cylinder(0.07, 0.07, 0.35, Palette.GOLD, Vector3((i - 1) * 0.17, 0, 0), Vector3.ZERO, _item, 6).material_override = em
		"dynamite":
			for i in 2:
				MeshKit.cylinder(0.08, 0.08, 0.5, Color("c23a2e"), Vector3((i - 0.5) * 0.2, 0, 0), Vector3.ZERO, _item, 6).material_override = em
		"teeth":
			MeshKit.prism(Vector3(0.3, 0.35, 0.2), Palette.GOLD, Vector3.ZERO, Vector3.ZERO, _item).material_override = MeshKit.material(Palette.GOLD, 0.3, Palette.GOLD, 1.5)
		_:
			# Petaca de whisky
			MeshKit.box(Vector3(0.38, 0.5, 0.16), Palette.METAL, Vector3.ZERO, Vector3.ZERO, _item)
			MeshKit.cylinder(0.07, 0.07, 0.14, Palette.LEATHER, Vector3(0, 0.3, 0), Vector3.ZERO, _item, 6)
			if kind == "whisky_upgrade":
				MeshKit.sphere(0.45, Color(1, 0.8, 0.3, 0.25), Vector3.ZERO, _item, 8)


func _process(delta: float) -> void:
	_t += delta
	_item.rotation.y += delta * 2.0
	_item.position.y = 0.8 + sin(_t * 2.5) * 0.12


func _on_body(body: Node3D) -> void:
	if not body.is_in_group(Registry.GROUP_PLAYER):
		return
	match kind:
		"ammo":
			GameState.add_ammo(amount)
			Events.message.emit("BALAS +%d" % amount, 1.5)
		"dynamite":
			GameState.add_dynamite(amount)
			Events.message.emit("DINAMITA +%d" % amount, 1.5)
		"flask":
			GameState.flasks = min(GameState.flasks_max, GameState.flasks + amount)
			Events.player_flasks_changed.emit(GameState.flasks, GameState.flasks_max)
			Events.message.emit("WHISKY +%d" % amount, 1.5)
		"teeth":
			GameState.add_teeth(amount)
		"whisky_upgrade":
			GameState.flasks_max += 1
			GameState.flasks = GameState.flasks_max
			Events.player_flasks_changed.emit(GameState.flasks, GameState.flasks_max)
			Events.message.emit("FRASCO DE WHISKY AMPLIADO", 3.0)
	Audio.play(&"teeth_pickup" if kind == "teeth" else &"pickup", global_position)
	if pickup_id != "":
		GameState.set_flag("pickup_" + pickup_id, true)
	queue_free()
