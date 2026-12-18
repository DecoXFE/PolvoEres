extends MenuBase
## Menú de hoguera: descansar, subir de nivel, viajar a otra hoguera encendida.

var campfire_id: String = ""
var _body: VBoxContainer
var _view: String = "main"


func setup(id: String) -> void:
	campfire_id = id
	if _body != null:
		_show("main")


func _ready() -> void:
	super()
	Audio.play_ui(&"campfire_light", -6.0)
	var panel := UiKit.panel(Vector2(680, 0))
	_centered().add_child(panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	panel.add_child(_body)
	_show("main")


func _clear() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func _header(text: String) -> void:
	_body.add_child(UiKit.label(text, 46, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_body.add_child(UiKit.ornament())
	_body.add_child(UiKit.label("Dientes de oro: %d" % GameState.teeth, 24, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER))


func _campfire_name(id: String) -> String:
	return String(Registry.ZONE_NAMES.get(id, id.to_upper()))


func _show(view: String) -> void:
	_view = view
	_clear()
	var first: Button = null
	match view:
		"level":
			first = _build_level()
		"travel":
			first = _build_travel()
		_:
			_header("HOGUERA")
			_body.add_child(UiKit.label(_campfire_name(campfire_id), 22, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
			var rest := UiKit.button("Descansar")
			rest.pressed.connect(func() -> void:
				Audio.play_ui(&"campfire_rest")
				Game.rest_at_campfire(campfire_id))
			_body.add_child(rest)
			first = rest
			var lvl := UiKit.button("Subir nivel (%d dientes)" % GameState.level_up_cost())
			lvl.pressed.connect(func() -> void: _show("level"))
			_body.add_child(lvl)
			var trv := UiKit.button("Viajar")
			trv.disabled = GameState.lit_campfires.size() < 2
			trv.pressed.connect(func() -> void: _show("travel"))
			_body.add_child(trv)
			var out := UiKit.button("Salir")
			out.pressed.connect(_close)
			_body.add_child(out)
	if first != null:
		first.grab_focus()


func _derived(stat_id: String) -> String:
	match stat_id:
		"vigor": return "Vida máx. %d" % int(GameState.max_health())
		"aguante": return "Estamina máx. %d" % int(GameState.max_stamina())
		"punteria": return "Daño revólver %d" % int(GameState.gun_damage())
		_: return "Daño machete %d" % int(GameState.melee_damage())


func _build_level() -> Button:
	_header("SUBIR DE NIVEL")
	var cost := GameState.level_up_cost()
	var ok := GameState.can_level_up()
	_body.add_child(UiKit.label("Nivel %d  —  Coste: %d dientes" % [GameState.level, cost], 24, UiKit.GOLD if ok else UiKit.BLOOD, HORIZONTAL_ALIGNMENT_CENTER))
	var first: Button = null
	for id in GameState.STAT_IDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var nm := UiKit.label("%s  %d" % [GameState.STAT_NAMES[id], int(GameState.stats[id])], 26)
		nm.custom_minimum_size.x = 210
		row.add_child(nm)
		var dv := UiKit.label(_derived(id), 20, UiKit.DIM)
		dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(dv)
		var b := UiKit.button("+1", 24)
		b.custom_minimum_size = Vector2(80, 44)
		b.disabled = not ok
		b.pressed.connect(func() -> void:
			if GameState.level_up(id):
				Audio.play_ui(&"level_up")
				_show("level"))
		row.add_child(b)
		_body.add_child(row)
		if first == null and not b.disabled:
			first = b
	var back := UiKit.button("Volver")
	back.pressed.connect(func() -> void: _show("main"))
	_body.add_child(back)
	return first if first != null else back


func _build_travel() -> Button:
	_header("VIAJAR")
	var back := UiKit.button("Volver")
	back.pressed.connect(func() -> void: _show("main"))
	var first: Button = null
	for id in GameState.lit_campfires:
		if id == campfire_id:
			continue
		var b := UiKit.button(_campfire_name(id))
		b.pressed.connect(func() -> void: Game.travel_to_campfire(id))
		_body.add_child(b)
		if first == null:
			first = b
	if first == null:
		_body.add_child(UiKit.label("No hay otras hogueras encendidas.", 22, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_body.add_child(back)
	return first if first != null else back


func _on_back() -> void:
	if _view != "main":
		Audio.play_ui(&"ui_back")
		_show("main")
		return
	super()
