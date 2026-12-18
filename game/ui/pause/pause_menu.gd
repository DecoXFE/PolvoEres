extends MenuBase
## Menú de pausa: continuar, controles, volúmenes y volver al título.

var _main_box: VBoxContainer
var _controls_box: VBoxContainer
var _sliders: Dictionary = {}


func _ready() -> void:
	super()
	var panel := UiKit.panel(Vector2(560, 0))
	_centered().add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	panel.add_child(root)
	root.add_child(UiKit.label("PAUSA", 54, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 12)
	root.add_child(_main_box)
	var cont := UiKit.button("Continuar")
	cont.pressed.connect(_close)
	_main_box.add_child(cont)
	var ctl := UiKit.button("Controles")
	ctl.pressed.connect(func() -> void: _show_controls(true))
	_main_box.add_child(ctl)
	_add_slider("Volumen general", "master_volume")
	_add_slider("Música", "music_volume")
	_add_slider("Efectos", "sfx_volume")
	var title := UiKit.button("Volver al título")
	title.pressed.connect(func() -> void:
		GameState.save_settings()
		Game.go_to_title())
	_main_box.add_child(title)
	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 16)
	_controls_box.visible = false
	root.add_child(_controls_box)
	_controls_box.add_child(UiKit.label(Game.CONTROLS_TEXT, 20, UiKit.BONE))
	var back := UiKit.button("Volver")
	back.pressed.connect(func() -> void: _show_controls(false))
	_controls_box.add_child(back)
	cont.grab_focus()


func _add_slider(text: String, prop: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UiKit.label(text, 22)
	l.custom_minimum_size.x = 200
	row.add_child(l)
	var s := UiKit.hslider(float(GameState.get(prop)))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v: float) -> void:
		GameState.set(prop, v)
		Audio.apply_volumes()
		Audio.play_ui(&"ui_move"))
	row.add_child(s)
	_main_box.add_child(row)
	_sliders[prop] = s


func _show_controls(on: bool) -> void:
	_main_box.visible = not on
	_controls_box.visible = on
	if on:
		(_controls_box.get_child(1) as Button).grab_focus()
	else:
		(_main_box.get_child(0) as Button).grab_focus()


func _on_back() -> void:
	if _controls_box.visible:
		_show_controls(false)
		Audio.play_ui(&"ui_back")
		return
	GameState.save_settings()
	super()
