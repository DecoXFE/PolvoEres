extends CanvasLayer
## HUD: barras, tambor del revólver, consumibles, dientes, barra de jefe, mensajes, subtítulos,
## prompt de interacción, nombre de zona, viñeta de daño y efecto sepia durante la Hora Muerta.

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.6, 0.02, 0.02, 1.0);
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float d = clamp((length(uv) - 0.45) / 0.9, 0.0, 1.0);
	COLOR = vec4(tint.rgb, d * d * intensity);
}
"""
const SEPIA_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 sepia = vec3(g * 1.15, g * 0.9, g * 0.62);
	vec3 o = mix(c, sepia, amount * 0.85);
	vec2 uv = UV * 2.0 - 1.0;
	float v = smoothstep(0.55, 1.5, length(uv));
	o *= 1.0 - v * 0.7 * amount;
	COLOR = vec4(o, 1.0);
}
"""


## Barra con rastro de daño (parte blanca que se vacía tras el golpe).
class Bar extends Control:
	var value: float = 1.0
	var maximum: float = 1.0
	var ghost: float = 1.0
	var color: Color = Color.RED
	var back: Color = Color(0.08, 0.04, 0.03, 0.85)

	func set_values(cur: float, mx: float) -> void:
		maximum = maxf(mx, 1.0)
		value = clampf(cur, 0.0, maximum)
		queue_redraw()

	func _process(delta: float) -> void:
		var target := value / maximum
		var cur_r := ghost
		if ghost > target:
			ghost = maxf(target, ghost - delta * 0.35)
		else:
			ghost = target
		if not is_equal_approx(cur_r, ghost):
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), back)
		var r := value / maximum
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * maxf(ghost, r), size.y)), Color(0.95, 0.85, 0.7, 0.55))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * r, size.y)), color)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * r, size.y * 0.35)), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.EDGE, false, 2.0)


## Tambor del revólver: 6 cámaras, llenas en oro.
class Cylinder extends Control:
	var loaded: int = 6
	var capacity: int = 6

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, size.x * 0.5, Color(0.08, 0.06, 0.05, 0.9))
		draw_arc(c, size.x * 0.5 - 1.0, 0.0, TAU, 32, UiKit.EDGE, 3.0)
		for i in capacity:
			var a := -PI / 2.0 + TAU * i / capacity
			var p := c + Vector2(cos(a), sin(a)) * size.x * 0.3
			if i < loaded:
				draw_circle(p, size.x * 0.11, UiKit.GOLD)
				draw_circle(p + Vector2(-2, -2), size.x * 0.04, Color(1, 0.95, 0.7))
			else:
				draw_circle(p, size.x * 0.11, Color(0.02, 0.02, 0.02))
				draw_arc(p, size.x * 0.11, 0.0, TAU, 12, Color(0.35, 0.28, 0.2), 1.5)
		draw_circle(c, size.x * 0.06, UiKit.EDGE)


## Iconos pequeños dibujados a mano: botella de whisky, dinamita, diente de oro.
class Icon extends Control:
	var kind: String = "whisky"

	func _draw() -> void:
		var w := size.x
		var h := size.y
		match kind:
			"whisky":
				draw_rect(Rect2(w * 0.32, h * 0.38, w * 0.36, h * 0.58), Color("8a4a1c"))
				draw_rect(Rect2(w * 0.32, h * 0.38, w * 0.36, h * 0.2), Color("c98a35"))
				draw_rect(Rect2(w * 0.42, h * 0.1, w * 0.16, h * 0.3), Color("6b4a2f"))
				draw_rect(Rect2(w * 0.4, h * 0.04, w * 0.2, h * 0.1), Color("d9c9a0"))
			"dynamite":
				draw_rect(Rect2(w * 0.3, h * 0.3, w * 0.4, h * 0.66), Color("a82a1e"))
				draw_rect(Rect2(w * 0.3, h * 0.55, w * 0.4, h * 0.1), Color("e6dcc3"))
				draw_line(Vector2(w * 0.5, h * 0.3), Vector2(w * 0.62, h * 0.08), Color("e6dcc3"), 2.0)
				draw_circle(Vector2(w * 0.64, h * 0.06), 3.0, Color("ffb347"))
			_:
				var pts := PackedVector2Array([Vector2(w * 0.22, h * 0.2), Vector2(w * 0.78, h * 0.2), Vector2(w * 0.7, h * 0.65), Vector2(w * 0.58, h * 0.95), Vector2(w * 0.5, h * 0.7), Vector2(w * 0.42, h * 0.95), Vector2(w * 0.3, h * 0.65)])
				draw_colored_polygon(pts, UiKit.GOLD)
				draw_polyline(pts + PackedVector2Array([pts[0]]), Color("8a6a1c"), 2.0)
				draw_line(Vector2(w * 0.34, h * 0.3), Vector2(w * 0.44, h * 0.3), Color(1, 1, 0.8), 2.0)


var _health: Bar
var _stamina: Bar
var _deadeye: Bar
var _cyl: Cylinder
var _reserve_lbl: Label
var _flask_lbl: Label
var _dyn_lbl: Label
var _teeth_lbl: Label
var _boss_box: VBoxContainer
var _boss_name: Label
var _boss_bar: Bar
var _msg: Label
var _sub_panel: PanelContainer
var _sub_lbl: Label
var _prompt: Label
var _zone: Label
var _vignette: ColorRect
var _sepia: ColorRect
var _vignette_mat: ShaderMaterial
var _sepia_mat: ShaderMaterial
var _damage_alpha := 0.0
var _sepia_amount := 0.0
var _slow_since := -1
var _last_teeth := 0
var _msg_tween: Tween
var _zone_tween: Tween
var _sub_tween: Tween
var _root: Control
var _boss_fight_id := ""


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_overlays()
	_build_bars()
	_build_items()
	_build_boss()
	_build_texts()
	_connect_events()
	_init_values()
	UiKit.set_crosshair_cursor(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	UiKit.set_crosshair_cursor(false)


# ---------------------------------------------------------------- construcción
func _anchor(c: Control, preset: Control.LayoutPreset, off: Vector2, sz: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.position = off
	c.size = sz


func _build_overlays() -> void:
	_sepia = ColorRect.new()
	_sepia.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sepia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SEPIA_SHADER
	_sepia_mat = ShaderMaterial.new()
	_sepia_mat.shader = sh
	_sepia.material = _sepia_mat
	_sepia.visible = false
	_root.add_child(_sepia)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh2 := Shader.new()
	sh2.code = VIGNETTE_SHADER
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = sh2
	_vignette.material = _vignette_mat
	_vignette.visible = false
	_root.add_child(_vignette)


func _build_bars() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(36, 32)
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	_health = Bar.new()
	_health.color = Color("b3201f")
	_health.custom_minimum_size = Vector2(320, 24)
	box.add_child(_health)
	_stamina = Bar.new()
	_stamina.color = Color("5f8a43")
	_stamina.custom_minimum_size = Vector2(250, 14)
	box.add_child(_stamina)
	_deadeye = Bar.new()
	_deadeye.color = Color("e7b43c")
	_deadeye.custom_minimum_size = Vector2(200, 10)
	box.add_child(_deadeye)


func _build_items() -> void:
	var bl := HBoxContainer.new()
	bl.position = Vector2(36, 880)
	bl.size = Vector2(500, 160)
	bl.alignment = BoxContainer.ALIGNMENT_BEGIN
	bl.add_theme_constant_override("separation", 14)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.anchor_top = 1.0
	bl.anchor_bottom = 1.0
	bl.offset_top = -170
	bl.offset_bottom = -20
	_root.add_child(bl)
	_cyl = Cylinder.new()
	_cyl.custom_minimum_size = Vector2(92, 92)
	bl.add_child(_cyl)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.add_child(col)
	_reserve_lbl = UiKit.label("x 24", 28, UiKit.BONE)
	col.add_child(_reserve_lbl)
	var items := HBoxContainer.new()
	items.add_theme_constant_override("separation", 6)
	items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(items)
	var wi := Icon.new()
	wi.kind = "whisky"
	wi.custom_minimum_size = Vector2(30, 38)
	items.add_child(wi)
	_flask_lbl = UiKit.label("3/3", 26)
	items.add_child(_flask_lbl)
	var di := Icon.new()
	di.kind = "dynamite"
	di.custom_minimum_size = Vector2(30, 38)
	items.add_child(di)
	_dyn_lbl = UiKit.label("2", 26)
	items.add_child(_dyn_lbl)
	# Dientes (abajo a la derecha)
	var br := HBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.anchor_left = 1.0
	br.anchor_right = 1.0
	br.anchor_top = 1.0
	br.anchor_bottom = 1.0
	br.offset_left = -300
	br.offset_right = -40
	br.offset_top = -80
	br.offset_bottom = -24
	br.alignment = BoxContainer.ALIGNMENT_END
	br.add_theme_constant_override("separation", 10)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(br)
	var ti := Icon.new()
	ti.kind = "tooth"
	ti.custom_minimum_size = Vector2(36, 44)
	br.add_child(ti)
	_teeth_lbl = UiKit.label("0", 40, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	br.add_child(_teeth_lbl)


func _build_boss() -> void:
	_boss_box = VBoxContainer.new()
	_boss_box.anchor_left = 0.5
	_boss_box.anchor_right = 0.5
	_boss_box.anchor_top = 1.0
	_boss_box.anchor_bottom = 1.0
	_boss_box.offset_left = -380
	_boss_box.offset_right = 380
	_boss_box.offset_top = -120
	_boss_box.offset_bottom = -40
	_boss_box.add_theme_constant_override("separation", 6)
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	_root.add_child(_boss_box)
	_boss_name = UiKit.label("", 30, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_boss_box.add_child(_boss_name)
	_boss_bar = Bar.new()
	_boss_bar.color = Color("8e1c1c")
	_boss_bar.custom_minimum_size = Vector2(760, 20)
	_boss_box.add_child(_boss_bar)


func _wide_label(l: Label, top: float, bottom: float) -> void:
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = 0.0
	l.anchor_bottom = 0.0
	l.offset_left = 0
	l.offset_right = 0
	l.offset_top = top
	l.offset_bottom = bottom


func _build_texts() -> void:
	_msg = UiKit.label("", 72, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_msg.anchor_top = 0.5
	_msg.anchor_bottom = 0.5
	_msg.anchor_right = 1.0
	_msg.offset_top = -120
	_msg.offset_bottom = 20
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg.modulate.a = 0.0
	_root.add_child(_msg)
	_zone = UiKit.label("", 44, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_wide_label(_zone, 90, 160)
	_zone.modulate.a = 0.0
	_root.add_child(_zone)
	_prompt = UiKit.label("", 30, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.anchor_top = 0.5
	_prompt.anchor_bottom = 0.5
	_prompt.anchor_right = 1.0
	_prompt.offset_top = 200
	_prompt.offset_bottom = 250
	_prompt.visible = false
	_root.add_child(_prompt)
	_sub_panel = PanelContainer.new()
	_sub_panel.add_theme_stylebox_override("panel", UiKit.style(Color(0.05, 0.03, 0.02, 0.75), Color(0, 0, 0, 0), 0, 12.0))
	_sub_panel.anchor_left = 0.5
	_sub_panel.anchor_right = 0.5
	_sub_panel.anchor_top = 1.0
	_sub_panel.anchor_bottom = 1.0
	_sub_panel.offset_left = -520
	_sub_panel.offset_right = 520
	_sub_panel.offset_top = -250
	_sub_panel.offset_bottom = -170
	_sub_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_panel.visible = false
	_root.add_child(_sub_panel)
	_sub_lbl = UiKit.label("", 26, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.custom_minimum_size.x = 980
	_sub_panel.add_child(_sub_lbl)


# ---------------------------------------------------------------- eventos
func _connect_events() -> void:
	Events.player_health_changed.connect(func(c: float, m: float) -> void: _health.set_values(c, m); _health.custom_minimum_size.x = clampf(m * 3.0, 240.0, 560.0))
	Events.player_stamina_changed.connect(func(c: float, m: float) -> void: _stamina.set_values(c, m); _stamina.custom_minimum_size.x = clampf(m * 2.4, 200.0, 480.0))
	Events.player_deadeye_changed.connect(func(c: float, m: float) -> void: _deadeye.set_values(c, m))
	Events.player_ammo_changed.connect(_on_ammo)
	Events.player_flasks_changed.connect(func(c: int, m: int) -> void: _flask_lbl.text = "%d/%d" % [c, m])
	Events.player_dynamite_changed.connect(func(c: int) -> void: _dyn_lbl.text = str(c))
	Events.teeth_changed.connect(_on_teeth)
	Events.player_damaged.connect(func(amount: float, _src: Node) -> void: _damage_alpha = clampf(0.45 + amount / 60.0, 0.45, 1.0))
	Events.boss_started.connect(_on_boss_started)
	Events.boss_health_changed.connect(_on_boss_health)
	Events.boss_phase_changed.connect(_on_boss_phase)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.message.connect(show_message)
	Events.subtitle.connect(_on_subtitle)
	Events.interact_prompt.connect(_on_prompt)
	Events.zone_entered.connect(_on_zone)
	Events.menu_opened.connect(func(_n: String) -> void: UiKit.set_crosshair_cursor(false))
	Events.menu_closed.connect(func(_n: String) -> void:
		if not Game.is_menu_open():
			UiKit.set_crosshair_cursor(true))
	Events.player_died.connect(func(_p: Vector3) -> void:
		_prompt.visible = false
		_boss_box.visible = false)


func _init_values() -> void:
	_health.set_values(GameState.max_health(), GameState.max_health())
	_stamina.set_values(GameState.max_stamina(), GameState.max_stamina())
	_deadeye.set_values(0.0, 100.0)
	var p: Variant = Game.get_player()
	if p != null and p.get("health") != null:
		var h: Health = p.get("health")
		_health.set_values(h.current, h.max_health)
		_health.ghost = _health.value / _health.maximum
	_on_ammo(GameState.ammo_loaded, GameState.ammo_capacity, GameState.ammo_reserve)
	_flask_lbl.text = "%d/%d" % [GameState.flasks, GameState.flasks_max]
	_dyn_lbl.text = str(GameState.dynamite)
	_last_teeth = GameState.teeth
	_teeth_lbl.text = str(GameState.teeth)


func _on_ammo(loaded: int, capacity: int, reserve: int) -> void:
	_cyl.loaded = loaded
	_cyl.capacity = capacity
	_cyl.queue_redraw()
	_reserve_lbl.text = "x %d" % reserve
	_reserve_lbl.add_theme_color_override("font_color", UiKit.BLOOD if reserve == 0 else UiKit.BONE)


func _on_teeth(total: int) -> void:
	var diff := total - _last_teeth
	_last_teeth = total
	_teeth_lbl.text = str(total)
	if diff == 0:
		return
	var pop := UiKit.label(("+%d" if diff > 0 else "%d") % diff, 30, UiKit.GOLD if diff > 0 else UiKit.BLOOD, HORIZONTAL_ALIGNMENT_RIGHT)
	pop.anchor_left = 1.0
	pop.anchor_right = 1.0
	pop.anchor_top = 1.0
	pop.anchor_bottom = 1.0
	pop.offset_left = -240
	pop.offset_right = -40
	pop.offset_top = -120
	pop.offset_bottom = -84
	_root.add_child(pop)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(pop, "offset_top", -170.0, 1.1)
	tw.tween_property(pop, "modulate:a", 0.0, 0.5).set_delay(0.7)
	tw.chain().tween_callback(pop.queue_free)


func _on_boss_started(_boss: Node, boss_id: String, display_name: String) -> void:
	_boss_fight_id = boss_id
	_boss_name.text = display_name
	_boss_bar.set_values(1.0, 1.0)
	_boss_bar.ghost = 1.0
	_boss_box.visible = true
	_boss_box.modulate.a = 0.0
	create_tween().set_ignore_time_scale(true).tween_property(_boss_box, "modulate:a", 1.0, 0.8)


func _on_boss_health(_id: String, current: float, maximum: float) -> void:
	_boss_bar.set_values(current, maximum)


func _on_boss_phase(_id: String, _phase: int) -> void:
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_boss_bar, "modulate", Color(2.0, 1.5, 1.2), 0.12)
	tw.tween_property(_boss_bar, "modulate", Color.WHITE, 0.5)


func _on_boss_defeated(_id: String) -> void:
	_boss_box.visible = false
	_boss_fight_id = ""
	show_message("ENEMIGO ABATIDO", 4.0, true)


func _on_prompt(text: String) -> void:
	if text == "":
		_prompt.visible = false
		return
	_prompt.text = text if text.begins_with("[") else "[E] " + text
	_prompt.visible = true


func _on_subtitle(speaker: String, text: String, duration: float) -> void:
	_sub_lbl.text = ("%s: %s" % [speaker, text]) if speaker != "" else text
	_sub_panel.visible = true
	_sub_panel.modulate.a = 1.0
	if _sub_tween != null and _sub_tween.is_valid():
		_sub_tween.kill()
	_sub_tween = create_tween().set_ignore_time_scale(true)
	_sub_tween.tween_interval(maxf(duration - 0.4, 0.2))
	_sub_tween.tween_property(_sub_panel, "modulate:a", 0.0, 0.4)
	_sub_tween.tween_callback(func() -> void: _sub_panel.visible = false)


func _on_zone(zone_id: String) -> void:
	_zone.text = String(Registry.ZONE_NAMES.get(zone_id, zone_id.to_upper()))
	if _zone_tween != null and _zone_tween.is_valid():
		_zone_tween.kill()
	_zone.modulate.a = 0.0
	_zone_tween = create_tween().set_ignore_time_scale(true)
	_zone_tween.tween_property(_zone, "modulate:a", 1.0, 0.8)
	_zone_tween.tween_interval(2.6)
	_zone_tween.tween_property(_zone, "modulate:a", 0.0, 1.2)


## Mensaje grande centrado. big=true: estilo "ENEMIGO ABATIDO" (más grande y dorado brillante).
func show_message(text: String, duration: float = 2.5, big: bool = false) -> void:
	_msg.text = text
	_msg.add_theme_font_size_override("font_size", 110 if big else 72)
	_msg.add_theme_color_override("font_color", Color("ffd35a") if big else UiKit.GOLD)
	if _msg_tween != null and _msg_tween.is_valid():
		_msg_tween.kill()
	_msg.modulate.a = 0.0
	_msg.pivot_offset = Vector2(_root.size.x * 0.5, 70)
	_msg.scale = Vector2.ONE * 0.9
	_msg_tween = create_tween().set_ignore_time_scale(true)
	_msg_tween.tween_property(_msg, "modulate:a", 1.0, 0.6)
	_msg_tween.tween_interval(maxf(duration - 1.4, 0.2))
	_msg_tween.tween_property(_msg, "modulate:a", 0.0, 0.8)
	create_tween().set_ignore_time_scale(true).tween_property(_msg, "scale", Vector2.ONE * 1.05, maxf(duration, 1.0)).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- bucle
func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.02)
	# Viñeta roja de daño
	if _damage_alpha > 0.0:
		_damage_alpha = maxf(0.0, _damage_alpha - real_dt * 1.1)
	var low_health := _health.value / _health.maximum < 0.25 and _health.value > 0.0
	var pulse := (0.25 + 0.12 * sin(Time.get_ticks_msec() / 220.0)) if low_health else 0.0
	var vi := maxf(_damage_alpha, pulse)
	_vignette.visible = vi > 0.01
	_vignette_mat.set_shader_parameter("intensity", vi)
	# Sepia/viñeta de Hora Muerta (ignora el hitstop: exige >120 ms reales en cámara lenta)
	var now := Time.get_ticks_msec()
	if Engine.time_scale < 0.5:
		if _slow_since < 0:
			_slow_since = now
	else:
		_slow_since = -1
	var want := 1.0 if (_slow_since >= 0 and now - _slow_since > 120) else 0.0
	_sepia_amount = move_toward(_sepia_amount, want, real_dt * 4.0)
	_sepia.visible = _sepia_amount > 0.01
	_sepia_mat.set_shader_parameter("amount", _sepia_amount)
