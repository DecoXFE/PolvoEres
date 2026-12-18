extends Node3D
## Vista previa: el mundo completo con una cámara alta sobre la calle del pueblo.

var _cam: Camera3D
var _frames: int = 0


func _ready() -> void:
	var w := (load(Registry.SCENE_WORLD) as PackedScene).instantiate()
	add_child(w)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	add_child(_cam)
	_cam.position = Vector3(2, 38, -50)
	_cam.look_at(Vector3(0, 0, -88), Vector3.UP)


func _process(_d: float) -> void:
	_frames += 1
	if _frames == 8:
		_cam.make_current()
