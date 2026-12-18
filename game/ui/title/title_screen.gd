extends Control
## Pantalla de título: atardecer western animado dibujado en 2D, título enorme y menú.

## Fondo: cielo en degradado, sol, mesas, cactus, horca y buitres. Todo dibujado por código.
class Backdrop extends Control:
	var t: float = 0.0
	var motes: Array[Vector3] = []   # x, y (0..1), velocidad

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 60:
			motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.01, 0.05)))

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var horizon := h * 0.68
		var top := Color("1f1a3d")
		var mid := Color("8c3a4a")
		var low := Color("ff8a3d")
		var steps := 48
		for i in steps:
			var u := float(i) / (steps - 1)
			var c := top.lerp(mid, clampf(u * 1.6, 0.0, 1.0)) if u < 0.62 else mid.lerp(low, (u - 0.62) / 0.38)
			draw_rect(Rect2(0, horizon * u, w, horizon / steps + 1.0), c)
		# Sol bajo con halo que respira
		var sun := Vector2(w * 0.68, horizon - h * 0.02)
		var pulse := 1.0 + 0.03 * sin(t * 0.8)
		for k in 8:
			var r := (h * 0.34) * (1.0 - k * 0.1) * pulse
			draw_circle(sun, r, Color(1.0, 0.55 + k * 0.04, 0.2, 0.05 + k * 0.012))
		draw_circle(sun, h * 0.095 * pulse, Color("ffd27a"))
		# Nubes alargadas
		for i in 5:
			var cx := fposmod(w * (0.1 + i * 0.23) + t * (6.0 + i * 2.0), w + 400.0) - 200.0
			var cy := h * (0.12 + 0.07 * i)
			draw_rect(Rect2(cx, cy, 240 + i * 30, 10 + i * 2), Color(1.0, 0.55, 0.4, 0.22))
		# Mesas lejanas
		_mesa(w * 0.12, horizon, 340, 120, Color("4a2540"))
		_mesa(w * 0.40, horizon, 260, 80, Color("42223a"))
		_mesa(w * 0.88, horizon, 400, 150, Color("3f1f38"))
		# Suelo
		draw_rect(Rect2(0, horizon, w, h - horizon), Color("2a1620"))
		draw_rect(Rect2(0, horizon, w, 6), Color(1.0, 0.5, 0.25, 0.35))
		var pts := PackedVector2Array([Vector2(0, h), Vector2(0, h * 0.84), Vector2(w * 0.25, h * 0.8), Vector2(w * 0.6, h * 0.86), Vector2(w, h * 0.82), Vector2(w, h)])
		draw_colored_polygon(pts, Color("150b12"))
		# Horca y cactus (siluetas)
		var gx := w * 0.82
		var gy := h * 0.83
		var dark := Color("0c0609")
		draw_rect(Rect2(gx, gy - 260, 12, 260), dark)
		draw_rect(Rect2(gx - 150, gy - 260, 162, 12), dark)
		draw_line(Vector2(gx, gy - 200), Vector2(gx - 50, gy - 260), dark, 8.0)
		var sway := sin(t * 0.9) * 5.0
		draw_line(Vector2(gx - 120, gy - 248), Vector2(gx - 120 + sway, gy - 150), Color("1a0e12"), 3.0)
		draw_circle(Vector2(gx - 120 + sway, gy - 140), 10.0, dark)
		_cactus(w * 0.1, h * 0.9, 1.5, dark)
		_cactus(w * 0.2, h * 0.86, 0.9, dark)
		_cactus(w * 0.56, h * 0.88, 1.1, dark)
		# Buitres en círculos
		for i in 3:
			var a := t * (0.25 + i * 0.05) + i * 2.1
			var p := Vector2(w * (0.3 + 0.2 * i) + cos(a) * 120.0, h * (0.2 + 0.05 * i) + sin(a) * 30.0)
			var flap := sin(t * 3.0 + i) * 4.0
			draw_polyline(PackedVector2Array([p + Vector2(-16, flap), p, p + Vector2(16, flap)]), dark, 3.0)
		# Polvo flotando
		for m in motes:
			var x := fposmod(m.x * w + t * 30.0 * (m.z * 20.0), w)
			var y := fposmod(m.y * h - t * m.z * 60.0, h)
			draw_circle(Vector2(x, y), 1.5 + m.z * 30.0, Color(0.95, 0.7, 0.45, 0.25))
		# Viñeta
		for i in 6:
			draw_rect(Rect2(0, 0, w, 8 * (6 - i)), Color(0, 0, 0, 0.06))
			draw_rect(Rect2(0, h - 8 * (6 - i), w, 8 * (6 - i)), Color(0, 0, 0, 0.08))

	func _mesa(cx: float, base: float, width: float, height: float, col: Color) -> void:
		var pts := PackedVector2Array([
			Vector2(cx - width * 0.5, base), Vector2(cx - width * 0.38, base - height * 0.7),
			Vector2(cx - width * 0.3, base - height), Vector2(cx + width * 0.3, base - height),
			Vector2(cx + width * 0.4, base - height * 0.65), Vector2(cx + width * 0.5, base)])
		draw_colored_polygon(pts, col)

	func _cactus(x: float, y: float, s: float, col: Color) -> void:
		draw_rect(Rect2(x - 7 * s, y - 120 * s, 14 * s, 120 * s), col)
		draw_rect(Rect2(x - 40 * s, y - 85 * s, 34 * s, 9 * s), col)
		draw_rect(Rect2(x - 40 * s, y - 85 * s, 9 * s, -35 * s), col)
		draw_rect(Rect2(x + 6 * s, y - 65 * s, 30 * s, 9 * s), col)
		draw_rect(Rect2(x + 27 * s, y - 65 * s, 9 * s, -30 * s), col)


var _menu_box: VBoxContainer
var _controls_panel: PanelContainer
var _title_lbl: Label
var _first_button: Button
var _settings_panel: PanelContainer
var _settings: SettingsPanel
var _credits_panel: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.set_crosshair_cursor(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bd := Backdrop.new()
	bd.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bd)
	_title_lbl = UiKit.label("POLVO ERES", 150, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_title_lbl.add_theme_constant_override("outline_size", 16)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_title_lbl.add_theme_constant_override("shadow_offset_x", 6)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 8)
	_title_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title_lbl.offset_top = 70
	_title_lbl.offset_bottom = 260
	add_child(_title_lbl)
	var sub := UiKit.label("Un western maldito", 40, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 250
	sub.offset_bottom = 310
	add_child(sub)
	var orn_box := CenterContainer.new()
	orn_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	orn_box.offset_top = 312
	orn_box.offset_bottom = 336
	orn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orn_box.add_child(UiKit.ornament(520.0))
	add_child(orn_box)
	var hint := UiKit.label("Ratón o teclado   ·   Esc vuelve", 18, Color(UiKit.BONE, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -44
	hint.offset_bottom = -14
	add_child(hint)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 12)
	_menu_box.anchor_left = 0.5
	_menu_box.anchor_right = 0.5
	_menu_box.anchor_top = 0.5
	_menu_box.anchor_bottom = 0.5
	_menu_box.offset_left = -170
	_menu_box.offset_right = 170
	_menu_box.offset_top = -150
	_menu_box.offset_bottom = 400
	add_child(_menu_box)
	_build_menu()
	_build_controls()
	_build_settings()
	_build_credits()
	UiSettings.apply()
	Audio.play_music(&"title", 2.0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 1.2)


func _add_button(text: String, cb: Callable) -> Button:
	var b := UiKit.button(text, 28)
	b.custom_minimum_size = Vector2(340, 54)
	b.pressed.connect(cb)
	_menu_box.add_child(b)
	if _first_button == null:
		_first_button = b
	return b


func _build_menu() -> void:
	if GameState.has_save():
		_add_button("Continuar", Game.continue_game)
	_add_button("Nueva partida", Game.new_game)
	if _save_has_won():
		_add_button("Nueva partida +", _start_ng_plus)
	_add_button("Ajustes", func() -> void: _toggle_settings(true))
	_add_button("Controles", func() -> void: _toggle_controls(true))
	_add_button("Créditos", func() -> void: _toggle_credits(true))
	_add_button("Salir", func() -> void: get_tree().quit())
	_first_button.grab_focus()


## Lee la partida guardada (sin cargarla) para saber si ya se terminó el juego.
func _save_has_won() -> bool:
	if not GameState.has_save():
		return GameState.get_flag("won")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.SAVE_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		var fl: Variant = (parsed as Dictionary).get("flags", {})
		return typeof(fl) == TYPE_DICTIONARY and bool((fl as Dictionary).get("won", false))
	return false


func _start_ng_plus() -> void:
	GameState.load_game()
	GameState.start_new_game_plus()
	Game.change_scene(Registry.SCENE_WORLD)


func _build_controls() -> void:
	_controls_panel = UiKit.panel()
	_controls_panel.set_anchors_preset(Control.PRESET_CENTER)
	_controls_panel.visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	cc.add_child(_controls_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	_controls_panel.add_child(v)
	v.add_child(UiKit.label("CONTROLES", 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label(Game.CONTROLS_TEXT, 22, UiKit.BONE))
	var back := UiKit.button("Volver")
	back.pressed.connect(func() -> void: _toggle_controls(false))
	v.add_child(back)
	_controls_panel.set_meta("back", back)


func _build_settings() -> void:
	_settings_panel = UiKit.panel(Vector2(620, 0))
	_settings_panel.visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	cc.add_child(_settings_panel)
	_settings = SettingsPanel.new()
	_settings.closed.connect(func() -> void: _toggle_settings(false))
	_settings_panel.add_child(_settings)


func _toggle_settings(on: bool) -> void:
	_settings_panel.visible = on
	_menu_box.visible = not on
	if on:
		_settings.focus_first.call_deferred()
	else:
		_first_button.grab_focus()


func _build_credits() -> void:
	_credits_panel = UiKit.panel(Vector2(760, 0))
	_credits_panel.visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	cc.add_child(_credits_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_credits_panel.add_child(v)
	var lines := UiKit.CREDITS_TEXT.split("\n", true, 1)
	v.add_child(UiKit.label(lines[0], 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.ornament())
	v.add_child(UiKit.label(lines[1].strip_edges() if lines.size() > 1 else "", 24, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER))
	var back := UiKit.button("Volver")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void: _toggle_credits(false))
	v.add_child(back)
	_credits_panel.set_meta("back", back)


func _toggle_credits(on: bool) -> void:
	_credits_panel.visible = on
	_menu_box.visible = not on
	if on:
		(_credits_panel.get_meta("back") as Button).grab_focus()
	else:
		_first_button.grab_focus()


func _toggle_controls(on: bool) -> void:
	_controls_panel.visible = on
	_menu_box.visible = not on
	if on:
		(_controls_panel.get_meta("back") as Button).grab_focus()
	else:
		_first_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _settings_panel.visible:
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		_settings.close()
	elif event.is_action_pressed("pause") and _credits_panel.visible:
		get_viewport().set_input_as_handled()
		Audio.play_ui(&"ui_back")
		_toggle_credits(false)
	elif event.is_action_pressed("pause") and _controls_panel.visible:
		get_viewport().set_input_as_handled()
		_toggle_controls(false)
