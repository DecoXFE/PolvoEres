class_name StatsView
extends VBoxContainer
## Hoja de personaje: nivel, atributos, muertes, tiempo de juego y jefes derrotados.

signal closed

var _back: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UiKit.label("EL AHORCADO", 44, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var sub := "Nivel %d" % GameState.level
	if GameState.ng_plus > 0:
		sub += "   ·   Nueva partida +%d" % GameState.ng_plus
	add_child(UiKit.label(sub, 30, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER))
	add_child(_rule())
	for id in GameState.STAT_IDS:
		_stat_row(String(GameState.STAT_NAMES.get(id, id)), int(GameState.stats.get(id, 10)), _stat_note(id))
	add_child(_rule())
	_line("Dientes de oro", str(GameState.teeth))
	_line("Próximo nivel cuesta", "%d dientes" % GameState.level_up_cost())
	_line("Muertes", str(GameState.deaths))
	_line("Tiempo de juego", UiSettings.fmt_time(GameState.playtime))
	_line("Hogueras encendidas", str(GameState.lit_campfires.size()))
	add_child(_rule())
	add_child(UiKit.label("JEFES", 24, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	for id: String in Registry.BOSS_NAMES:
		var done := GameState.is_boss_defeated(id)
		var l := UiKit.label(("%s  %s" % ["[X]" if done else "[  ]", String(Registry.BOSS_NAMES[id])]), 22, UiKit.GOLD if done else UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		add_child(l)
	_back = UiKit.button("Volver")
	_back.pressed.connect(func() -> void: closed.emit())
	add_child(_back)


func focus_first() -> void:
	_back.grab_focus()


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UiKit.EDGE, 0.6)
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _line(key: String, value: String) -> void:
	var row := HBoxContainer.new()
	var k := UiKit.label(key, 22, UiKit.DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(k)
	row.add_child(UiKit.label(value, 22, UiKit.BONE, HORIZONTAL_ALIGNMENT_RIGHT))
	add_child(row)


func _stat_row(name_text: String, value: int, note: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var k := UiKit.label(name_text, 24, UiKit.BONE)
	k.custom_minimum_size.x = 160
	row.add_child(k)
	row.add_child(UiKit.label(str(value), 28, UiKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	var n := UiKit.label(note, 20, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	add_child(row)


func _stat_note(id: String) -> String:
	match id:
		"vigor":
			return "Vida %d" % int(GameState.max_health())
		"aguante":
			return "Estamina %d" % int(GameState.max_stamina())
		"punteria":
			return "Daño revólver %d" % int(GameState.gun_damage())
		"brazo":
			return "Daño machete %d" % int(GameState.melee_damage())
	return ""
