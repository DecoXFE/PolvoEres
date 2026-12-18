class_name SettingsPanel
extends VBoxContainer
## Ajustes: volúmenes, vibración de cámara, pantalla completa, vsync y sensibilidad del ratón.
## Se usa desde el menú de pausa y desde el título. Emite `closed` al pulsar Volver.

signal closed

var _first: Control
var _back: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	UiSettings.ensure_loaded()
	add_child(UiKit.label("AJUSTES", 44, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	add_child(UiKit.ornament())
	_section("SONIDO")
	_slider("Volumen general", GameState.master_volume, func(v: float) -> void: GameState.master_volume = v)
	_slider("Música", GameState.music_volume, func(v: float) -> void: GameState.music_volume = v)
	_slider("Efectos y ambiente", GameState.sfx_volume, func(v: float) -> void: GameState.sfx_volume = v)
	_section("CONTROL")
	# Sensibilidad del ratón: 0.1x .. 3.0x (se guarda en [controls] mouse_sensitivity)
	var sens_u := (UiSettings.mouse_sensitivity - UiSettings.SENS_MIN) / (UiSettings.SENS_MAX - UiSettings.SENS_MIN)
	var sens := _row("Sensibilidad del ratón", UiKit.hslider(sens_u)) as HSlider
	sens.step = 0.01
	var sens_val := _value_label(sens, "%.1fx" % UiSettings.mouse_sensitivity)
	sens.value_changed.connect(func(v: float) -> void:
		UiSettings.set_mouse_sensitivity(snappedf(lerpf(UiSettings.SENS_MIN, UiSettings.SENS_MAX, v), 0.05))
		sens_val.text = "%.1fx" % UiSettings.mouse_sensitivity
		UiSettings.save())
	_toggle("Invertir eje Y", UiSettings.invert_y, func(on: bool) -> void:
		UiSettings.invert_y = on
		UiSettings.save())
	_toggle("Vibración de cámara", GameState.mouse_shake, func(on: bool) -> void:
		GameState.mouse_shake = on)
	_section("VÍDEO")
	var cur := _row("Tamaño de la mirilla", UiKit.hslider((UiSettings.cursor_scale - UiSettings.CURSOR_MIN) / (UiSettings.CURSOR_MAX - UiSettings.CURSOR_MIN))) as HSlider
	var cur_val := _value_label(cur, "%d%%" % int(round(UiSettings.cursor_scale * 100.0)))
	cur.value_changed.connect(func(v: float) -> void:
		UiSettings.cursor_scale = snappedf(lerpf(UiSettings.CURSOR_MIN, UiSettings.CURSOR_MAX, v), 0.05)
		cur_val.text = "%d%%" % int(round(UiSettings.cursor_scale * 100.0))
		UiSettings.save()
		_refresh_cursor())
	_toggle("Pantalla completa (F11)", GameState.fullscreen, func(on: bool) -> void:
		UiSettings.set_fullscreen(on))
	_toggle("Sincronía vertical", UiSettings.vsync, func(on: bool) -> void:
		UiSettings.vsync = on
		UiSettings.save()
		UiSettings.apply())
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	add_child(gap)
	_back = UiKit.button("Volver")
	_back.pressed.connect(close)
	add_child(_back)
	if _first == null:
		_first = _back


func _section(text: String) -> void:
	var l := UiKit.label(text, 18, UiKit.DIM)
	l.add_theme_constant_override("outline_size", 2)
	add_child(l)


## Cifra a la derecha de un deslizador (porcentaje o multiplicador).
func _value_label(slider: HSlider, text: String) -> Label:
	var l := UiKit.label(text, 20, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	l.custom_minimum_size.x = 70
	slider.get_parent().add_child(l)
	return l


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
	l.custom_minimum_size.x = 260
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
	var val := _value_label(s, "%d%%" % int(round(value * 100.0)))
	var last_tick := 0
	s.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		val.text = "%d%%" % int(round(v * 100.0))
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
