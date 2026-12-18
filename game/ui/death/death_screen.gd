extends Control
## Pantalla de muerte: fundido a negro y "POLVO ERES" enorme y rojo que crece despacio.

const EPITAPHS: Array[String] = [
	"El desierto no guarda rencor. Solo guarda huesos.",
	"Rueda justo antes del golpe, no durante.",
	"Desvía con C en el último instante y devuelve el golpe.",
	"Un trago de whisky a tiempo vale más que un diente de oro.",
	"Los jefes tienen patrones. Obsérvalos.",
	"La Hora Muerta (F) detiene el mundo, no tu miedo.",
	"Recarga a cubierto, forastero.",
	"Tu tumba guarda lo que perdiste. Ve a por ello.",
]

var _title: Label


## Pincelada de sangre seca detrás del título que se extiende de izquierda a derecha, y polvo que cae.
class Smear extends Control:
	var reveal: float = 0.0
	var t: float = 0.0
	var _edge: PackedFloat32Array = PackedFloat32Array()
	var _motes: Array[Vector3] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 1889
		for i in 96:
			_edge.append(rng.randf())
		for i in 70:
			_motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.2, 1.0)))

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cy := h * 0.5
		var band := 230.0
		var cols := _edge.size()
		var cw := w / cols
		var lim := int(cols * reveal)
		for i in lim:
			var e := _edge[i]
			var e2 := _edge[(i + 37) % cols]
			var top := cy - band * 0.5 - e * 26.0
			var bot := cy + band * 0.5 + e2 * 30.0
			var fade := clampf(1.0 - absf(float(i) / cols - 0.5) * 1.6, 0.15, 1.0)
			draw_rect(Rect2(i * cw, top, cw + 1.0, bot - top), Color(0.22, 0.02, 0.02, 0.55 * fade))
			draw_rect(Rect2(i * cw, cy - band * 0.32, cw + 1.0, band * 0.64), Color(0.3, 0.03, 0.03, 0.35 * fade))
			# goterones bajo la pincelada
			if e > 0.86:
				draw_rect(Rect2(i * cw + cw * 0.3, bot, 5.0, 20.0 + e2 * 90.0 * reveal), Color(0.22, 0.02, 0.02, 0.5 * fade))
		for m in _motes:
			var x := fposmod(m.x * w + sin(t * 0.3 + m.y * 9.0) * 30.0, w)
			var y := fposmod(m.y * h + t * 18.0 * m.z, h)
			draw_circle(Vector2(x, y), 1.0 + m.z * 2.2, Color(0.85, 0.6, 0.4, 0.18 * m.z))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var smear := Smear.new()
	smear.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(smear)
	_title = UiKit.label("POLVO ERES", 190, Color("a31616"), HORIZONTAL_ALIGNMENT_CENTER)
	_title.add_theme_constant_override("outline_size", 14)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 10)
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
	var amount := int(GameState.grave.get("amount", 0))
	var info := UiKit.label("Muerte nº %d%s" % [GameState.deaths, ("   ·   %d dientes perdidos" % amount) if amount > 0 else ""], 28, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	info.set_anchors_preset(Control.PRESET_FULL_RECT)
	info.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	info.offset_bottom = -250
	info.modulate.a = 0.0
	add_child(info)
	var tip := UiKit.label(EPITAPHS[randi() % EPITAPHS.size()], 24, Color(UiKit.BONE, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	tip.set_anchors_preset(Control.PRESET_FULL_RECT)
	tip.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	tip.offset_bottom = -110
	tip.modulate.a = 0.0
	add_child(tip)
	Audio.play_ui(&"bell_toll", -4.0)
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(bg, "color:a", 0.93, 1.0)
	tw.tween_property(smear, "reveal", 1.0, 0.9).set_delay(0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title, "modulate:a", 1.0, 1.4).set_delay(0.5)
	tw.tween_property(sub, "modulate:a", 1.0, 1.2).set_delay(1.8)
	tw.tween_property(info, "modulate:a", 1.0, 1.0).set_delay(2.2)
	tw.tween_property(tip, "modulate:a", 1.0, 1.2).set_delay(2.8)
	tw.tween_property(_title, "scale", Vector2.ONE * 1.14, 5.0).from(Vector2.ONE * 0.92).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	_title.pivot_offset = _title.size * 0.5
	# Temblor de letras muy leve al principio
	var t := Time.get_ticks_msec() / 1000.0
	_title.rotation = sin(t * 1.3) * 0.006
