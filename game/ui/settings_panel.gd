class_name SettingsPanel
extends VBoxContainer
## Ajustes: volúmenes, vibración de cámara, pantalla completa, vsync y tamaño del cursor.
## Se usa desde el menú de pausa y desde el título. Emite `closed` al pulsar Volver.

signal closed

var _first: Control
var _back: Button


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	UiSettings.ensure_loaded()
	add_child(UiKit.label("AJUSTES", 44, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_slider("Volumen general", GameState.master_volume, func(v: float) -> void: GameState.master_volume = v)
	_slider("Música", GameState.music_volume, func(v: float) -> void: GameState.music_volume = v)
	_slider("Efectos", GameState.sfx_volume, func(v: float) -> void: GameState.sfx_volume = v)
	var cur := _row("Tamaño del cursor", UiKit.hslider((UiSettings.cursor_scale - UiSettings.CURSOR_MIN) / (UiSettings.CURSOR_MAX - UiSettings.CURSOR_MIN)))
	(cur as HSlider).value_changed.connect(func(v: float) -> void:
		UiSettings.cursor_scale = snappedf(lerpf(UiSettings.CURSOR_MIN, UiSettings.CURSOR_MAX, v), 0.05)
		UiSettings.save()
		_refresh_cursor())
	_toggle("Vibración de cámara", GameState.mouse_shake, func(on: bool) -> void:
		GameState.mouse_shake = on)
	_toggle("Pantalla completa (F11)", GameState.fullscreen, func(on: bool) -> void:
		UiSettings.set_fullscreen(on))
	_toggle("Sincronía vertical", UiSettings.vsync, func(on: bool) -> void:
		UiSettings.vsync = on
		UiSettings.save()
		UiSettings.apply())
	_back = UiKit.button("Volver")
	_back.pressed.connect(close)
	add_child(_back)
	if _first == null:
		_first = _back


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()


func close() -> void:
	GameState.save_settings()
	UiSettings.save()
	closed.emit()


func _refresh_cursor() -> void:
	# Solo se muestra la mirilla cuando se juega; en menús el cursor es el del sistema.
	if not Game.is_menu_open() and Game.is_in_world():
		UiKit.set_crosshair_cursor(true)


func _row(text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UiKit.label(text, 22)
	l.custom_minimum_size.x = 230
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	add_child(row)
	if _first == null and control is Range:
		_first = control
	return control


func _slider(text: String, value: float, setter: Callable) -> void:
	var s := _row(text, UiKit.hslider(value)) as HSlider
	var last_tick := 0
	s.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		Audio.apply_volumes()
		var now := Time.get_ticks_msec()
		if now - last_tick > 120:
			last_tick = now
			Audio.play_ui(&"ui_move"))


func _toggle(text: String, on: bool, cb: Callable) -> void:
	var b := UiKit.toggle(_label_for(text, on), on)
	b.toggled.connect(func(p: bool) -> void:
		b.text = _label_for(text, p)
		cb.call(p))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(b)


func _label_for(text: String, on: bool) -> String:
	return "%s:  %s" % [text, "SÍ" if on else "NO"]
