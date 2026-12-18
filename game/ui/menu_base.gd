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
	var vig := Vignette.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	_dim.modulate.a = 0.0
	vig.modulate.a = 0.0
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.2)
	tw.tween_property(vig, "modulate:a", 1.0, 0.3)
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


## Viñeta cálida en los bordes: enmarca el panel y oscurece el juego de fondo.
class Vignette extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bands := 14
		for i in bands:
			var u := float(i) / bands
			var a := 0.05 * (1.0 - u)
			var bw := w * 0.16 * (1.0 - u)
			var bh := h * 0.18 * (1.0 - u)
			draw_rect(Rect2(0, 0, bw, h), Color(0.03, 0.01, 0.0, a))
			draw_rect(Rect2(w - bw, 0, bw, h), Color(0.03, 0.01, 0.0, a))
			draw_rect(Rect2(0, 0, w, bh), Color(0.03, 0.01, 0.0, a))
			draw_rect(Rect2(0, h - bh, w, bh), Color(0.03, 0.01, 0.0, a))
