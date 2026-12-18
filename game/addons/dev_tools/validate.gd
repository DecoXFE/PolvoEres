extends SceneTree
## Carga todos los scripts (.gd), escenas (.tscn) y recursos (.tres) del proyecto para detectar errores.
## Las escenas además se instancian (sin añadirlas al árbol) y se liberan.
## Uso: godot --headless --path game --script res://addons/dev_tools/validate.gd [-- --only=res://a/;res://b/]

const SKIP_DIRS: Array[String] = ["res://.godot", "res://addons/gut"]
const EXTENSIONS: Array[String] = ["gd", "tscn", "tres"]

var _only: Array[String] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			for p in arg.substr(7).split(";", false):
				_only.append(p)
	var files: Array[String] = []
	_collect("res://", files)
	var problems := 0
	var checked := 0
	for path in files:
		if not _wanted(path):
			continue
		checked += 1
		var res := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
		if res == null:
			problems += 1
			print("[validate] FAIL no se pudo cargar: ", path)
			continue
		if res is PackedScene:
			var inst := (res as PackedScene).instantiate()
			if inst == null:
				problems += 1
				print("[validate] FAIL no se pudo instanciar: ", path)
			else:
				inst.free()
		elif res is GDScript:
			var script := res as GDScript
			if not script.can_instantiate() and not script.is_abstract():
				problems += 1
				print("[validate] FAIL script inválido: ", path)
	var main_scene := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	if main_scene != "" and not ResourceLoader.exists(main_scene):
		problems += 1
		print("[validate] FAIL la escena principal no existe: ", main_scene)
	print("[validate] %d archivos revisados, %d problemas" % [checked, problems])
	quit(1 if problems > 0 else 0)


func _wanted(path: String) -> bool:
	if _only.is_empty():
		return true
	for p in _only:
		if path.begins_with(p):
			return true
	return false


func _collect(dir_path: String, out: Array[String]) -> void:
	for skip in SKIP_DIRS:
		if dir_path.begins_with(skip):
			return
	if FileAccess.file_exists(dir_path.path_join(".gdignore")):
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_collect(full, out)
			elif name.get_extension() in EXTENSIONS:
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
