class_name UiKit
extends RefCounted
## Estilo común de la interfaz: pergamino oscuro, texto oro/hueso, tipografía con serifas.

const GOLD := Color("e7b43c")
const BONE := Color("e6dcc3")
const DIM := Color("9a8d72")
const BLOOD := Color("b3201f")
const PARCH := Color(0.11, 0.075, 0.05, 0.95)
const PARCH_LIGHT := Color(0.2, 0.14, 0.09, 0.95)
const EDGE := Color("8a6a43")

static var _font: SystemFont


static func font() -> SystemFont:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Rockwell", "Georgia", "Cambria", "Palatino Linotype", "Times New Roman", "serif"])
		_font.font_weight = 700
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _font


static func style(bg: Color, border: Color = EDGE, width: int = 3, margin: float = 14.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 10
	return s


static func panel(min_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(PARCH, EDGE, 3, 22.0))
	p.custom_minimum_size = min_size
	return p


static func label(text: String, size: int = 24, color: Color = BONE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01))
	l.add_theme_constant_override("outline_size", maxi(2, size / 10))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", BONE)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.4, 0.36, 0.3))
	b.add_theme_stylebox_override("normal", style(Color(0.16, 0.11, 0.07, 0.92), EDGE, 2, 10.0))
	b.add_theme_stylebox_override("hover", style(Color(0.28, 0.19, 0.1, 0.95), GOLD, 2, 10.0))
	b.add_theme_stylebox_override("focus", style(Color(0.28, 0.19, 0.1, 0.95), GOLD, 3, 10.0))
	b.add_theme_stylebox_override("pressed", style(Color(0.4, 0.26, 0.1, 1.0), GOLD, 3, 10.0))
	b.add_theme_stylebox_override("disabled", style(Color(0.1, 0.08, 0.06, 0.8), Color(0.3, 0.25, 0.2), 2, 10.0))
	b.custom_minimum_size = Vector2(260, 52)
	b.focus_entered.connect(func() -> void: Audio.play_ui(&"ui_move"))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and not b.has_focus():
			b.grab_focus())
	b.pressed.connect(func() -> void: Audio.play_ui(&"ui_select"))
	return b


static func hslider(value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(260, 28)
	s.add_theme_stylebox_override("slider", style(Color(0.08, 0.06, 0.04), EDGE, 2, 4.0))
	s.add_theme_stylebox_override("grabber_area", style(Color(0.6, 0.45, 0.15), GOLD, 1, 4.0))
	s.add_theme_stylebox_override("grabber_area_highlight", style(Color(0.8, 0.6, 0.2), GOLD, 1, 4.0))
	return s


## Imagen de mirilla (anillo + cruz con hueco central) para el cursor del ratón.
static func crosshair_image() -> Image:
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(sz / 2.0 - 0.5, sz / 2.0 - 0.5)
	for y in sz:
		for x in sz:
			var d := Vector2(x, y).distance_to(c)
			var dx := absf(x - c.x)
			var dy := absf(y - c.y)
			var col := Color(0, 0, 0, 0)
			var ring := absf(d - 14.0) < 1.6
			var tick := (dx < 1.2 and d > 6.0 and d < 22.0) or (dy < 1.2 and d > 6.0 and d < 22.0)
			var dot := d < 1.8
			if ring or tick or dot:
				col = Color(0.93, 0.85, 0.62, 0.95)
			elif (absf(d - 14.0) < 3.0) or ((dx < 2.8 or dy < 2.8) and d > 5.0 and d < 23.0):
				col = Color(0.05, 0.02, 0.0, 0.55)
			img.set_pixel(x, y, col)
	return img


## En tercera persona la mirilla va fija al centro (HUD): "on" captura el ratón para mirar con él,
## "off" lo libera y deja el cursor normal del sistema (menús, pausa, tienda...).
static func set_crosshair_cursor(on: bool) -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## Botón de dos estados (sustituye al CheckBox con el mismo estilo de pergamino).
static func toggle(text: String, on: bool) -> Button:
	var b := button(text, 22)
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size = Vector2(260, 44)
	return b


## Tecla dibujada como un pequeño botón: "E", "Clic", etc.
static func keycap(key: String, size: int = 26) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := style(Color(0.9, 0.84, 0.68), Color(0.35, 0.22, 0.1), 3, 6.0)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.shadow_offset = Vector2(0, 4)
	sb.shadow_size = 0
	sb.shadow_color = Color(0.25, 0.14, 0.05)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(key, size, Color(0.15, 0.09, 0.04), HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("outline_size", 0)
	p.add_child(l)
	p.custom_minimum_size.x = 44
	return p


## Separador decorativo: línea dorada que se desvanece a los lados con un rombo en el centro.
static func ornament(width: float = 420.0) -> Control:
	var c := Ornament.new()
	c.custom_minimum_size = Vector2(width, 18)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


class Ornament extends Control:
	func _draw() -> void:
		var w := size.x
		var cy := size.y * 0.5
		var steps := 24
		for i in steps:
			var u := float(i) / steps
			var a := (1.0 - absf(u - 0.5) * 2.0)
			draw_rect(Rect2(w * u, cy - 1.0, w / steps + 1.0, 2.0), Color(UiKit.GOLD, 0.7 * a))
		var c := Vector2(w * 0.5, cy)
		var d := 7.0
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), UiKit.GOLD)
		draw_circle(c + Vector2(-22, 0), 2.5, UiKit.GOLD)
		draw_circle(c + Vector2(22, 0), 2.5, UiKit.GOLD)


const CREDITS_TEXT := """CRÉDITOS

Diseño, código, arte y sonido procedurales
Todo dibujado, modelado y sintetizado por código

Música: guitarra, armónica, silbido, campanas y tambores
nacidos de un sintetizador escrito a mano

Hecho con Godot 4.8
por un enjambre de agentes de Claude

Gracias por jugar, forastero.
Polvo eres, y en polvo te convertirás."""
