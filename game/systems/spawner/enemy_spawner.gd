class_name EnemySpawner
extends Node3D
## Instancia enemigos alrededor de su posición al entrar en el árbol.

@export var enemy_id: String = "ghoul"
@export var count: int = 1
@export var radius: float = 4.0


func _ready() -> void:
	if not Registry.ENEMY_SCENES.has(enemy_id):
		return
	var path: String = Registry.ENEMY_SCENES[enemy_id]
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(global_position) + enemy_id)
	# Se añaden en el siguiente fotograma: el padre aún está montando el árbol
	_spawn.call_deferred(scene, rng)


func _spawn(scene: PackedScene, rng: RandomNumberGenerator) -> void:
	for i in count:
		var e := scene.instantiate() as Node3D
		if e == null:
			continue
		var a := rng.randf() * TAU
		var r := radius * sqrt(rng.randf()) if count > 1 else 0.0
		get_parent().add_child(e)
		e.global_position = global_position + Vector3(cos(a) * r, 0.2, sin(a) * r)
		e.add_to_group(Registry.GROUP_RESPAWNABLE)
