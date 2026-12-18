extends Node
## Flujo de juego global (autoload "Game"): acciones de entrada, cambio de escenas con fundido,
## menús (pausan el juego), muerte/reaparición, descanso en hogueras, hitstop y cámara lenta.

const FADE_TIME := 0.45

## Acciones del InputMap (teclado y ratón). Se registran por código al arrancar.
const ACTIONS: Dictionary = {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"dodge": [KEY_SPACE],
	"attack": ["mouse:1"],            # machete (clic izquierdo); disparar si se está apuntando
	"aim": ["mouse:2"],               # apuntar sobre el hombro (clic derecho mantenido)
	"shoot": [],                      # sin tecla propia: el disparo es "attack" mientras se mantiene "aim"
	"lock_on": [KEY_TAB, "mouse:3"],  # fijar / soltar objetivo
	"reload": [KEY_R],
	"heal": [KEY_Q],                  # trago de whisky
	"parry": [KEY_C, "mouse:8"],      # desvío / contraataque
	"deadeye": [KEY_F],               # Hora Muerta (tiempo bala)
	"dynamite": [KEY_G],
	"interact": [KEY_E],
	"horse": [KEY_H],                 # silbar al caballo / montar / desmontar
	"pause": [KEY_ESCAPE, KEY_P],
	"toggle_fullscreen": [KEY_F11],
}
const ACTION_LABELS: Dictionary = {
	"move_forward": "Mover", "sprint": "Correr", "dodge": "Rodar",
	"attack": "Machete / Disparar", "aim": "Apuntar", "lock_on": "Fijar objetivo", "reload": "Recargar", "heal": "Whisky",
	"parry": "Desviar", "deadeye": "Hora Muerta", "dynamite": "Dinamita",
	"interact": "Interactuar", "horse": "Caballo", "pause": "Pausa",
}
const CONTROLS_TEXT := """WASD — Mover          Shift — Correr          Espacio — Rodar (invulnerable)
Ratón — Mirar         Clic izq. — Machete     Clic der. (mantener) — Apuntar + Clic izq. — Disparar
Tab / Rueda (clic) — Fijar objetivo           R — Recargar          Q — Trago de whisky
C — Desviar (justo antes del golpe)           F — Hora Muerta (clic izq. marca)
G — Dinamita           E — Interactuar         H — Caballo          Esc — Pausa"""

var player: Node3D = null
var _ui_layer: CanvasLayer
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _menus: Array[Node] = []
var _busy := false
var _base_time_scale := 1.0
var _hitstop_until := 0.0
var _hud: Node = null


func _enter_tree() -> void:
	_register_actions()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 50
	_ui_layer.name = "MenuLayer"
	add_child(_ui_layer)
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	_fade_layer.name = "FadeLayer"
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)
	Events.player_spawned.connect(_on_player_spawned)
	Events.player_died.connect(_on_player_died)
	if GameState.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _register_actions() -> void:
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: Variant in ACTIONS[action]:
			var ev: InputEvent
			if key is String and String(key).begins_with("mouse:"):
				var mb := InputEventMouseButton.new()
				mb.button_index = int(String(key).substr(6)) as MouseButton
				ev = mb
			else:
				var k := InputEventKey.new()
				k.physical_keycode = int(key) as Key
				ev = k
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		GameState.fullscreen = not GameState.fullscreen
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if GameState.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		GameState.save_settings()
	elif event.is_action_pressed("pause") and is_in_world() and _menus.is_empty() and not _busy:
		open_menu(Registry.SCENE_PAUSE)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _hitstop_until > 0.0 and Time.get_ticks_msec() / 1000.0 >= _hitstop_until:
		_hitstop_until = 0.0
		Engine.time_scale = _base_time_scale


# ---------------------------------------------------------------- escenas
func is_in_world() -> bool:
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path == Registry.SCENE_WORLD

func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	close_all_menus()
	await fade_out()
	reset_time_scale()
	get_tree().paused = false
	player = null
	_hud = null
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("No se pudo cambiar a la escena %s (error %d)" % [path, err])
	await get_tree().process_frame
	await get_tree().process_frame
	_busy = false
	await fade_in()

func go_to_title() -> void:
	change_scene(Registry.SCENE_TITLE)

func new_game() -> void:
	GameState.reset_new_game()
	GameState.save_game()
	change_scene(Registry.SCENE_WORLD)

func continue_game() -> void:
	if not GameState.load_game():
		GameState.reset_new_game()
	change_scene(Registry.SCENE_WORLD)

func win() -> void:
	GameState.set_flag("won", true)
	GameState.save_game()
	Events.game_won.emit()
	change_scene(Registry.SCENE_ENDING)

func fade_out(time: float = FADE_TIME) -> void:
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	tw.tween_property(_fade_rect, "color:a", 1.0, time)
	await tw.finished

func fade_in(time: float = FADE_TIME) -> void:
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	tw.tween_property(_fade_rect, "color:a", 0.0, time)
	await tw.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


# ---------------------------------------------------------------- jugador / HUD
func _on_player_spawned(p: Node3D) -> void:
	player = p
	_ensure_hud()
	if _menus.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _ensure_hud() -> void:
	if is_instance_valid(_hud):
		return
	if not ResourceLoader.exists(Registry.SCENE_HUD):
		return
	var cs := get_tree().current_scene
	if cs == null:
		return
	_hud = (load(Registry.SCENE_HUD) as PackedScene).instantiate()
	cs.add_child(_hud)

func get_player() -> Node3D:
	if is_instance_valid(player):
		return player
	var p := get_tree().get_first_node_in_group(Registry.GROUP_PLAYER)
	player = p as Node3D
	return player


# ---------------------------------------------------------------- muerte y descanso
func _on_player_died(position: Vector3) -> void:
	GameState.on_player_death(position)
	GameState.save_game()
	if _busy:
		return
	await get_tree().create_timer(1.2, true, false, true).timeout
	if ResourceLoader.exists(Registry.SCENE_DEATH):
		open_menu(Registry.SCENE_DEATH, false)
	await get_tree().create_timer(3.2, true, false, true).timeout
	change_scene(Registry.SCENE_WORLD)

## Descansar en una hoguera: cura, rellena, guarda y recarga el mundo (los enemigos reaparecen).
func rest_at_campfire(campfire_id: String, reload_world: bool = true) -> void:
	GameState.light_campfire(campfire_id)
	GameState.refill_at_rest()
	GameState.save_game()
	Events.campfire_rested.emit(campfire_id)
	if reload_world:
		change_scene(Registry.SCENE_WORLD)

## Viajar a otra hoguera encendida.
func travel_to_campfire(campfire_id: String) -> void:
	if not GameState.lit_campfires.has(campfire_id):
		return
	GameState.last_campfire = campfire_id
	rest_at_campfire(campfire_id)


# ---------------------------------------------------------------- menús
## Abre un menú (escena con raíz Control) en la capa de menús. pause=true detiene el juego.
func open_menu(path: String, pause: bool = true) -> Node:
	if not ResourceLoader.exists(path):
		push_warning("Menú no encontrado: %s" % path)
		return null
	var menu := (load(path) as PackedScene).instantiate()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_layer.add_child(menu)
	_menus.append(menu)
	if pause:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Events.menu_opened.emit(path.get_file().get_basename())
	return menu

func close_menu(menu: Node) -> void:
	if menu == null:
		return
	_menus.erase(menu)
	var name_id := String(menu.scene_file_path).get_file().get_basename()
	menu.queue_free()
	if _menus.is_empty():
		get_tree().paused = false
		# Al volver al juego el ratón se captura de nuevo (cámara en tercera persona).
		if is_in_world() and player != null and is_instance_valid(player):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Events.menu_closed.emit(name_id)

func close_all_menus() -> void:
	for m in _menus.duplicate():
		close_menu(m)

func is_menu_open() -> bool:
	return not _menus.is_empty()


# ---------------------------------------------------------------- tiempo
## Congela el juego un instante para dar peso a los golpes.
func hitstop(duration: float = 0.06) -> void:
	if _base_time_scale < 1.0:
		return
	Engine.time_scale = 0.02
	_hitstop_until = Time.get_ticks_msec() / 1000.0 + duration

## Cámara lenta persistente (Hora Muerta). Usa reset_time_scale() para volver.
func set_slow_motion(scale: float) -> void:
	_base_time_scale = scale
	Engine.time_scale = scale

func reset_time_scale() -> void:
	_base_time_scale = 1.0
	_hitstop_until = 0.0
	Engine.time_scale = 1.0

func shake(strength: float = 0.4, duration: float = 0.25) -> void:
	if GameState.mouse_shake:
		Events.camera_shake.emit(strength, duration)
