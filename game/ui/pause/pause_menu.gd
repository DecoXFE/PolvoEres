extends MenuBase
## Menú de pausa: continuar, estadísticas, ajustes, controles y volver al título. Esc retrocede.

var _views: Dictionary = {}
var _current := "main"
var _first_buttons: Dictionary = {}
var _root: VBoxContainer


func _ready() -> void:
	super()
	var panel := UiKit.panel(Vector2(620, 0))
	_centered().add_child(panel)
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", 14)
	panel.add_child(_root)
	_build_main()
	_build_controls()
	var stats := StatsView.new()
	stats.closed.connect(func() -> void: _show("main"))
	_add_view("stats", stats, stats.focus_first)
	var settings := SettingsPanel.new()
	settings.closed.connect(func() -> void: _show("main"))
	_add_view("settings", settings, settings.focus_first)
	_show("main")
	# Entrada suave
	panel.modulate.a = 0.0
	panel.scale = Vector2.ONE * 0.96
	panel.pivot_offset = Vector2(310, 250)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18)


func _add_view(id: String, node: Control, focus: Callable) -> void:
	_root.add_child(node)
	node.visible = false
	_views[id] = node
	_first_buttons[id] = focus


func _build_main() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_child(UiKit.label("PAUSA", 54, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.ornament())
	var cont := UiKit.button("Continuar")
	cont.pressed.connect(_close)
	box.add_child(cont)
	for entry: Array in [["Estadísticas", "stats"], ["Ajustes", "settings"], ["Controles", "controls"]]:
		var target := String(entry[1])
		var b := UiKit.button(String(entry[0]))
		b.pressed.connect(func() -> void: _show(target))
		box.add_child(b)
	var title := UiKit.button("Volver al título")
	title.pressed.connect(func() -> void:
		GameState.save_settings()
		Game.go_to_title())
	box.add_child(title)
	box.add_child(UiKit.label("Esc — volver", 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_add_view("main", box, cont.grab_focus)


func _build_controls() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.add_child(UiKit.label("CONTROLES", 44, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.ornament())
	box.add_child(UiKit.label(Game.CONTROLS_TEXT, 20, UiKit.BONE))
	var back := UiKit.button("Volver")
	back.pressed.connect(func() -> void: _show("main"))
	box.add_child(back)
	_add_view("controls", box, back.grab_focus)


func _show(id: String) -> void:
	_current = id
	for k: String in _views:
		(_views[k] as Control).visible = k == id
	(_first_buttons[id] as Callable).call_deferred()


func _on_back() -> void:
	if _current != "main":
		Audio.play_ui(&"ui_back")
		_show("main")
		return
	GameState.save_settings()
	super()
