extends Control
## Pantalla de muerte: fundido a negro y "POLVO ERES" enorme y rojo que crece despacio.

var _title: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_title = UiKit.label("POLVO ERES", 190, Color("a31616"), HORIZONTAL_ALIGNMENT_CENTER)
	_title.add_theme_constant_override("outline_size", 14)
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	add_child(_title)
	var sub := UiKit.label("Los dientes quedan en tu tumba", 30, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	sub.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sub.offset_bottom = -170
	sub.modulate.a = 0.0
	add_child(sub)
	Audio.play_ui(&"bell_toll", -4.0)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(bg, "color:a", 0.93, 1.0)
	tw.tween_property(_title, "modulate:a", 1.0, 1.4).set_delay(0.5)
	tw.tween_property(sub, "modulate:a", 1.0, 1.2).set_delay(1.8)
	tw.tween_property(_title, "scale", Vector2.ONE * 1.14, 5.0).from(Vector2.ONE * 0.92).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	_title.pivot_offset = _title.size * 0.5
