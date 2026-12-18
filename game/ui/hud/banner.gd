class_name HudBanner
extends Control
## Cartel animado de pantalla (HOGUERA ENCENDIDA, ENEMIGO ABATIDO, tarjeta de jefe...).
## Franja oscura con degradado lateral, filetes dorados que se abren y texto que aterriza.
## Se libera solo al terminar.

var _label: Label
var _sub: Label
var _band: TextureRect
var _line_top: ColorRect
var _line_bot: ColorRect


## text: texto principal. sub: línea pequeña encima. typewriter: letras una a una (tarjeta de jefe).
func play(text: String, sub: String, col: Color, font_size: int, duration: float, typewriter: bool = false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var height := font_size * 1.7 + (30.0 if sub != "" else 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
	grad.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.03, 0.01, 0.0, 0.8), Color(0.03, 0.01, 0.0, 0.8), Color(0, 0, 0, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	gt.width = 256
	gt.height = 8
	_band = TextureRect.new()
	_band.texture = gt
	_band.stretch_mode = TextureRect.STRETCH_SCALE
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.anchor_right = 1.0
	_band.anchor_top = 0.5
	_band.anchor_bottom = 0.5
	_band.offset_top = -height * 0.5
	_band.offset_bottom = height * 0.5
	_band.pivot_offset = Vector2(960, height * 0.5)
	add_child(_band)
	_line_top = _make_line(col, -height * 0.5)
	_line_bot = _make_line(col, height * 0.5)
	_label = UiKit.label(text, font_size, col, HORIZONTAL_ALIGNMENT_CENTER)
	_label.add_theme_constant_override("outline_size", maxi(6, font_size / 7))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("shadow_offset_y", 5)
	_label.anchor_right = 1.0
	_label.anchor_top = 0.5
	_label.anchor_bottom = 0.5
	_label.offset_top = -height * 0.5 + (26.0 if sub != "" else 0.0)
	_label.offset_bottom = height * 0.5
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	if sub != "":
		_sub = UiKit.label(sub, 22, Color(UiKit.BONE, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
		_sub.anchor_right = 1.0
		_sub.anchor_top = 0.5
		_sub.anchor_bottom = 0.5
		_sub.offset_top = -height * 0.5 + 10.0
		_sub.offset_bottom = -height * 0.5 + 40.0
		_sub.modulate.a = 0.0
		add_child(_sub)
	# Animación
	_band.scale = Vector2(1.0, 0.1)
	_band.modulate.a = 0.0
	_label.modulate.a = 0.0
	_label.pivot_offset = Vector2(960, height * 0.5)
	_label.scale = Vector2.ONE * 1.3
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(_band, "scale:y", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_band, "modulate:a", 1.0, 0.25)
	for ln in [_line_top, _line_bot]:
		tw.tween_property(ln, "scale:x", 1.0, 0.55).set_delay(0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_label, "modulate:a", 1.0, 0.45).set_delay(0.15)
	tw.tween_property(_label, "scale", Vector2.ONE, 0.5).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _sub != null:
		tw.tween_property(_sub, "modulate:a", 1.0, 0.5).set_delay(0.3)
	if typewriter:
		_label.visible_ratio = 0.0
		tw.tween_property(_label, "visible_ratio", 1.0, minf(1.4, 0.06 * text.length())).set_delay(0.3)
	# Salida
	var out := create_tween().set_ignore_time_scale(true)
	out.tween_interval(maxf(duration - 0.7, 0.6))
	out.tween_property(self, "modulate:a", 0.0, 0.7)
	out.tween_callback(queue_free)
	# Lento empuje de la letra durante la espera
	create_tween().set_ignore_time_scale(true).tween_property(_label, "scale", Vector2.ONE * 1.04, duration).set_delay(0.7).set_trans(Tween.TRANS_SINE)


func _make_line(col: Color, y: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(col, 0.85)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.5
	r.anchor_right = 0.5
	r.anchor_top = 0.5
	r.anchor_bottom = 0.5
	r.offset_left = -520
	r.offset_right = 520
	r.offset_top = y - 1.5
	r.offset_bottom = y + 1.5
	r.pivot_offset = Vector2(520, 1.5)
	r.scale.x = 0.0
	add_child(r)
	return r
