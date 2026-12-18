extends Node
## Herramientas de desarrollo activadas SOLO por argumentos de línea de comandos (tras "--").
## Las usa tools/dev.ps1 (comandos "shot" y "smoke"). En una partida normal no hacen nada.
##
##   --shot-dir=<carpeta>        Activa capturas PNG en esa carpeta (ruta absoluta).
##   --shot-frames=60,120        Fotogramas en los que capturar (por defecto 60).
##   --shot-prefix=<nombre>      Prefijo del archivo.
##   --hold=accion@A-B           Mantiene pulsada una acción del InputMap entre los fotogramas A y B.
##   --click=X:Y@F               Clic izquierdo en (X,Y) del viewport en el fotograma F.
##   --rclick=X:Y@F              Clic derecho en (X,Y) en el fotograma F.
##   --aim=X:Y@F                 Mueve el ratón a (X,Y) en el fotograma F.
##   --look=dx:dy@F              Giro de cámara: movimiento relativo de ratón (píxeles) en el fotograma F.
##   --look=dx:dy@A-B            Igual, repartido a partes iguales entre los fotogramas A y B (dx,dy por fotograma).
##   --call=metodo@F             Llama a metodo() en los nodos del grupo "dev_hooks" que lo tengan.

var _shot_dir := ""
var _shot_prefix := "shot"
var _shot_frames: Array[int] = []
var _events: Array[Dictionary] = []
var _frame := 0
var _active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.is_debug_build():
		set_process(false)
		return
	_parse(OS.get_cmdline_user_args())
	if _shot_dir != "" and DisplayServer.get_name() == "headless":
		push_error("[DevTools] Las capturas necesitan ventana: no uses --headless con --shot-dir.")
		get_tree().quit(2)
		return
	_active = _shot_dir != "" or not _events.is_empty()
	set_process(_active)
	if _active:
		print("[DevTools] activo: capturas=%s eventos=%d" % [_shot_frames, _events.size()])


func _parse(args: PackedStringArray) -> void:
	for raw in args:
		var arg := String(raw)
		if not arg.begins_with("--") or not arg.contains("="):
			continue
		var key := arg.substr(2, arg.find("=") - 2)
		var value := arg.substr(arg.find("=") + 1)
		match key:
			"shot-dir":
				_shot_dir = value
			"shot-prefix":
				_shot_prefix = value
			"shot-frames":
				for part in value.split(",", false):
					if part.strip_edges().is_valid_int():
						_shot_frames.append(int(part.strip_edges()))
			"hold":
				var at := value.split("@")
				if at.size() == 2:
					var span := at[1].split("-")
					var start := int(span[0])
					var end := int(span[1]) if span.size() > 1 else start + 1
					_events.append({"frame": start, "kind": "action", "name": at[0], "pressed": true})
					_events.append({"frame": end, "kind": "action", "name": at[0], "pressed": false})
			"click", "rclick", "aim":
				var parts := value.split("@")
				if parts.size() == 2:
					var xy := parts[0].split(":")
					if xy.size() == 2:
						var pos := Vector2(float(xy[0]), float(xy[1]))
						var f := int(parts[1])
						if key == "aim":
							_events.append({"frame": f, "kind": "motion", "pos": pos})
						else:
							var btn := MOUSE_BUTTON_LEFT if key == "click" else MOUSE_BUTTON_RIGHT
							_events.append({"frame": f, "kind": "motion", "pos": pos})
							_events.append({"frame": f, "kind": "button", "pos": pos, "button": btn, "pressed": true})
							_events.append({"frame": f + 2, "kind": "button", "pos": pos, "button": btn, "pressed": false})
			"look":
				var lp := value.split("@")
				if lp.size() == 2:
					var dxy := lp[0].split(":")
					var span2 := lp[1].split("-")
					if dxy.size() == 2:
						var rel := Vector2(float(dxy[0]), float(dxy[1]))
						var f0 := int(span2[0])
						var f1 := int(span2[1]) if span2.size() > 1 else f0
						for f in range(f0, f1 + 1):
							_events.append({"frame": f, "kind": "look", "rel": rel})
			"call":
				var c := value.split("@")
				if c.size() == 2:
					_events.append({"frame": int(c[1]), "kind": "call", "name": c[0]})
	if _shot_dir != "" and _shot_frames.is_empty():
		_shot_frames.append(60)
	_shot_frames.sort()


func _process(_delta: float) -> void:
	_frame += 1
	for ev in _events:
		if int(ev["frame"]) == _frame:
			_fire(ev)
	if not _shot_frames.is_empty() and _frame >= _shot_frames[0]:
		_shot_frames.pop_front()
		_capture(_frame)


func _fire(ev: Dictionary) -> void:
	match String(ev["kind"]):
		"action":
			var a := InputEventAction.new()
			a.action = StringName(ev["name"])
			a.pressed = bool(ev["pressed"])
			a.strength = 1.0 if a.pressed else 0.0
			Input.parse_input_event(a)
		"motion":
			var pos: Vector2 = ev["pos"]
			get_viewport().warp_mouse(pos)
			var m := InputEventMouseMotion.new()
			m.position = pos
			m.global_position = pos
			Input.parse_input_event(m)
		"look":
			var lm := InputEventMouseMotion.new()
			lm.relative = ev["rel"]
			lm.screen_relative = ev["rel"]
			Input.parse_input_event(lm)
		"button":
			var b := InputEventMouseButton.new()
			b.button_index = int(ev["button"]) as MouseButton
			b.pressed = bool(ev["pressed"])
			b.position = ev["pos"]
			b.global_position = ev["pos"]
			Input.parse_input_event(b)
		"call":
			var method := StringName(ev["name"])
			var called := false
			for n in get_tree().get_nodes_in_group("dev_hooks"):
				if n.has_method(method):
					n.call(method)
					called = true
			print("[DevTools] call %s -> %s" % [method, "ok" if called else "no encontrado"])


func _capture(frame: int) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var path := _shot_dir.path_join("%s_f%04d.png" % [_shot_prefix, frame])
	var err := image.save_png(path)
	if err == OK:
		print("[DevTools] SHOT ", path)
	else:
		push_error("[DevTools] no se pudo guardar %s (error %d)" % [path, err])
	if _shot_frames.is_empty():
		get_tree().quit()
