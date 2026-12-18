extends MenuBase
## Tienda de El Enterrador: todo se paga con dientes de oro.

const MAX_FLASK_LEVEL := 3
const MAX_BELTS := 3
const BELT_BASE_RESERVE := 24

var _body: VBoxContainer


func setup() -> void:
	if _body != null:
		_build()


func _ready() -> void:
	super()
	var panel := UiKit.panel(Vector2(820, 0))
	_centered().add_child(panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	panel.add_child(_body)
	_build()


## Devuelve {price, desc, name, blocked} de cada artículo. blocked vacío = se puede comprar.
func _items() -> Array[Dictionary]:
	var belts := int((GameState.ammo_reserve_max - BELT_BASE_RESERVE) / 12)
	return [
		{"id": "ammo", "name": "Balas (x6)", "desc": "Munición para el revólver.", "price": 40,
			"blocked": "Reserva llena" if GameState.ammo_reserve >= GameState.ammo_reserve_max else ""},
		{"id": "dynamite", "name": "Dinamita (x1)", "desc": "Mecha corta, mucho ruido.", "price": 70,
			"blocked": "Ya llevas el máximo" if GameState.dynamite >= GameState.dynamite_max else ""},
		{"id": "flask", "name": "Mejora de whisky (nivel %d)" % (GameState.flask_level + 1), "desc": "Cada trago cura +15.", "price": 300 * (GameState.flask_level + 1),
			"blocked": "Máximo" if GameState.flask_level >= MAX_FLASK_LEVEL else ""},
		{"id": "silver", "name": "Balas de plata", "desc": "El revólver hace +35% de daño.", "price": 700,
			"blocked": "Ya las tienes" if GameState.silver_bullets else ""},
		{"id": "belt", "name": "Cinturón de munición", "desc": "+12 de reserva de balas.", "price": 250 + 150 * belts,
			"blocked": "Máximo" if belts >= MAX_BELTS else ""},
	]


func _build() -> void:
	var focus_id := ""
	var cur := get_viewport().gui_get_focus_owner()
	if cur != null and cur.has_meta("item_id"):
		focus_id = String(cur.get_meta("item_id"))
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_body.add_child(UiKit.label("EL ENTERRADOR", 46, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_body.add_child(UiKit.ornament())
	_body.add_child(UiKit.label("«Todo se paga, forastero. Hasta el descanso.»", 22, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_body.add_child(UiKit.label("Tus dientes de oro: %d" % GameState.teeth, 26, UiKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var first: Button = null
	var focus_btn: Button = null
	for it in _items():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UiKit.label(String(it["name"]), 24))
		col.add_child(UiKit.label(String(it["desc"]), 17, UiKit.DIM))
		row.add_child(col)
		var price: int = int(it["price"])
		var blocked: String = String(it["blocked"])
		var affordable := GameState.teeth >= price
		var txt: String = blocked if blocked != "" else "%d dientes" % price
		var b := UiKit.button(txt, 22)
		b.custom_minimum_size = Vector2(220, 48)
		b.disabled = blocked != "" or not affordable
		if blocked == "" and not affordable:
			b.tooltip_text = "Te faltan dientes"
		b.set_meta("item_id", it["id"])
		var id: String = String(it["id"])
		b.pressed.connect(func() -> void: _buy(id))
		row.add_child(b)
		_body.add_child(row)
		if first == null and not b.disabled:
			first = b
		if id == focus_id and not b.disabled:
			focus_btn = b
	var out := UiKit.button("Salir")
	out.pressed.connect(_close)
	_body.add_child(out)
	var target: Button = focus_btn if focus_btn != null else (first if first != null else out)
	target.grab_focus()


func _buy(id: String) -> void:
	for it in _items():
		if String(it["id"]) != id:
			continue
		if String(it["blocked"]) != "" or not GameState.spend_teeth(int(it["price"])):
			return
		match id:
			"ammo": GameState.add_ammo(6)
			"dynamite": GameState.add_dynamite(1)
			"flask": GameState.flask_level += 1
			"silver": GameState.silver_bullets = true
			"belt":
				GameState.ammo_reserve_max += 12
				GameState.add_ammo(12)
		Audio.play_ui(&"teeth_pickup")
		GameState.save_game()
		break
	_build()
