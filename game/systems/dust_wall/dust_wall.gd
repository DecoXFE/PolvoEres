class_name DustWall
extends Area3D
## Muro de polvo de jefe. Se cruza con E o tocándolo; luego se cierra hasta que el jefe muere.

@export var boss_id: String = ""
@export var boss_path: NodePath
@export var width: float = 14.0
@export var height: float = 5.0

var _body: StaticBody3D
var _veil: Node3D
var _started: bool = false
var _t: float = 0.0
var _touch_cd: float = 0.0


func _ready() -> void:
	add_to_group(Registry.GROUP_INTERACTABLE)
	collision_layer = Registry.MASK_INTERACT
	collision_mask = Registry.MASK_PLAYER
	# Zona de interacción/contacto (algo más profunda que el muro)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(width, height, 3.0)
	cs.shape = sh
	cs.position.y = height * 0.5
	add_child(cs)
	# Barrera sólida
	_body = StaticBody3D.new()
	_body.collision_layer = Registry.MASK_BARRIER
	_body.collision_mask = 0
	var bcs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = Vector3(width, height, 0.6)
	bcs.shape = bsh
	bcs.position.y = height * 0.5
	_body.add_child(bcs)
	add_child(_body)
	# Cortina de polvo: capas de planos translúcidos
	_veil = Node3D.new()
	add_child(_veil)
	for i in 5:
		var q := MeshInstance3D.new()
		var m := QuadMesh.new()
		m.size = Vector2(width, height)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.78, 0.55, 0.32, 0.22)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material = mat
		q.mesh = m
		q.position = Vector3(0, height * 0.5, (i - 2) * 0.25)
		_veil.add_child(q)
	body_entered.connect(_on_touch)
	Events.boss_defeated.connect(_on_boss_defeated)
	if boss_id != "" and GameState.is_boss_defeated(boss_id):
		queue_free()


func _process(delta: float) -> void:
	_t += delta
	_touch_cd = max(0.0, _touch_cd - delta)
	var i := 0
	for q in _veil.get_children():
		q.position.x = sin(_t * 0.6 + i * 1.7) * 0.6
		q.position.y = height * 0.5 + sin(_t * 0.9 + i) * 0.25
		i += 1


func get_interact_text() -> String:
	return "" if _started else "[E] Cruzar el muro de polvo"


func interact(player: Node3D) -> void:
	_try_enter(player)


func _on_touch(body: Node3D) -> void:
	if body.is_in_group(Registry.GROUP_PLAYER):
		_try_enter(body)


func _try_enter(player: Node3D) -> void:
	if _started:
		return
	# Solo desde fuera: el lado por el que se entra es el que mira hacia +Z local del muro
	var local := to_local(player.global_position)
	if local.z < 0.0:
		return
	_started = true
	Audio.play(&"dust_wall", global_position)
	# Atravesar: empuja al jugador al interior y cierra la barrera
	if player.has_method("teleport_to"):
		var t := player.global_transform
		t.origin = global_transform * Vector3(local.x, local.y, -2.2)
		player.call("teleport_to", t)
	var boss := get_node_or_null(boss_path)
	if boss != null and boss.has_method("start_fight"):
		boss.call("start_fight")
	# La barrera ya estaba activa: bloquea la salida (el jugador está dentro)


func _on_boss_defeated(id: String) -> void:
	if id != boss_id:
		return
	_body.collision_layer = 0
	var tw := create_tween()
	tw.tween_property(_veil, "scale", Vector3(1, 0.01, 1), 1.2)
	tw.tween_callback(queue_free)
