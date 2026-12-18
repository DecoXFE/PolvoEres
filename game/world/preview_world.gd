extends Node3D
## Vista previa del mundo completo con una cámara propia a ras de suelo (altura de ojos en tercera persona).
## Cambia de punto de vista con --call=view_<nombre>@F (grupo dev_hooks).

const VIEWS: Dictionary = {
	"street": [Vector3(1.5, 2.6, -48), Vector3(0, 3.5, -110)],
	"street_back": [Vector3(-2, 2.6, -108), Vector3(2, 3.0, -50)],
	"gallows": [Vector3(4, 2.4, -14), Vector3(0, 3.0, 12)],
	"gallows_north": [Vector3(-3, 2.4, 20), Vector3(0, 6.0, -120)],
	"desert": [Vector3(45, 2.4, -60), Vector3(110, 4.0, -95)],
	"canyon": [Vector3(70, 2.4, -84), Vector3(140, 3.5, -92)],
	"mine": [Vector3(104, 2.4, -88), Vector3(114, 3.5, -108)],
	"mesa": [Vector3(0, 2.4, -150), Vector3(0, 12.0, -260)],
	"arena": [Vector3(0, 2.6, -246), Vector3(0, 16.0, -300)],
	"edge": [Vector3(150, 2.4, 10), Vector3(196, 6.0, 30)],
}

var _cam: Camera3D


func _ready() -> void:
	add_to_group(&"dev_hooks")
	var w := (load(Registry.SCENE_WORLD) as PackedScene).instantiate()
	add_child(w)
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.far = 3000.0
	add_child(_cam)
	_set_view("street")


func _process(_d: float) -> void:
	# La cámara del jugador está en obras: forzamos la nuestra siempre.
	if not _cam.current:
		_cam.make_current()


func _set_view(key: String) -> void:
	var v: Array = VIEWS[key]
	_cam.position = v[0]
	_cam.look_at(v[1], Vector3.UP)


func view_street() -> void:
	_set_view("street")


func view_street_back() -> void:
	_set_view("street_back")


func view_gallows() -> void:
	_set_view("gallows")


func view_gallows_north() -> void:
	_set_view("gallows_north")


func view_desert() -> void:
	_set_view("desert")


func view_canyon() -> void:
	_set_view("canyon")


func view_mine() -> void:
	_set_view("mine")


func view_mesa() -> void:
	_set_view("mesa")


func view_arena() -> void:
	_set_view("arena")


func view_edge() -> void:
	_set_view("edge")
