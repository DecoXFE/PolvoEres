class_name MenuBase
extends Control
## Base de los menús: pantalla completa, fondo oscurecido, Esc cierra, ratón visible.

var dim_alpha: float = 0.6
var _dim: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.01, 0.0, dim_alpha)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	UiKit.set_crosshair_cursor(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Contenedor centrado para el panel principal.
func _centered() -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_on_back()


## Esc: por defecto cierra. Los menús con subvistas lo sobrescriben.
func _on_back() -> void:
	Audio.play_ui(&"ui_back")
	_close()


func _close() -> void:
	Game.close_menu(self)
