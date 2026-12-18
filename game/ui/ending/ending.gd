extends Control
## Final: créditos con epílogo que suben, estadísticas y botones NG+ / título.

const EPILOGUE := """POLVO ERES

El Predicador cayó, y con él el sol negro.
Sobre la Mesa del Juicio el cielo volvió a ser un cielo,
naranja y cansado, como el de cualquier tarde de 1889.

En San Ceniza los muertos se sentaron donde estaban.
Los mineros soltaron los picos. El sheriff, sin cara y sin estrella,
se deshizo en el viento con un suspiro de polvo.
Las campanas de la iglesia dieron una última vez.

El Ahorcado miró la soga que aún colgaba de su cuello.
No sintió rabia, ni alivio. Solo sed.
Nadie te perdona en el desierto. Solo te olvida.

Y el polvo, que siempre vuelve, cubrió sus huellas.

—  FIN  —"""

const CREDITS := """CRÉDITOS

Diseño, código, arte y sonido procedurales
Todo dibujado, modelado y sintetizado por código

Hecho con Godot 4.8
por un enjambre de agentes de Claude

Gracias por jugar, forastero.
Polvo eres, y en polvo te convertirás."""

var _credits: Label
var _buttons: HBoxContainer
var _crawl: Tween
var _ng: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiKit.set_crosshair_cursor(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var clip := Control.new()
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.offset_bottom = -130
	add_child(clip)
	var st: Array[String] = []
	for id in GameState.STAT_IDS:
		st.append("%s %d" % [String(GameState.STAT_NAMES.get(id, id)).capitalize(), int(GameState.stats.get(id, 10))])
	var stats := "\n\n\nESTADÍSTICAS\n\nTiempo de juego: %s\nMuertes: %d\nNivel alcanzado: %d\nJefes abatidos: %d / %d\n%s" % [UiSettings.fmt_time(GameState.playtime), GameState.deaths, GameState.level, GameState.defeated_bosses.size(), Registry.BOSS_NAMES.size(), "  ·  ".join(st)]
	_credits = UiKit.label(EPILOGUE + stats + "\n\n\n\n" + CREDITS, 34, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	_credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credits.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_credits.offset_left = 200
	_credits.offset_right = -200
	_credits.add_theme_constant_override("line_spacing", 10)
	clip.add_child(_credits)
	_credits.position.y = 1080
	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 30)
	_buttons.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_buttons.offset_top = -110
	_buttons.offset_bottom = -30
	_buttons.modulate.a = 0.0
	add_child(_buttons)
	var ng := UiKit.button("Nueva partida +")
	ng.pressed.connect(func() -> void:
		GameState.start_new_game_plus()
		Game.change_scene(Registry.SCENE_WORLD))
	_buttons.add_child(ng)
	var title := UiKit.button("Volver al título")
	title.pressed.connect(func() -> void: Game.go_to_title())
	_buttons.add_child(title)
	Audio.play_music(&"ending", 2.0)
	Audio.play_ui(&"victory", -6.0)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_buttons, "modulate:a", 1.0, 1.5).set_delay(5.0)
	tw.tween_callback(ng.grab_focus)
	_crawl = create_tween().set_ignore_time_scale(true)
	_crawl.tween_method(func(u: float) -> void: _credits.position.y = lerpf(1000.0, _end_y(), u), 0.0, 1.0, 80.0)
	_crawl.tween_callback(func() -> void: _show_buttons(ng))
	var hint := UiKit.label("Esc — saltar créditos", 18, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hint.offset_left = -400
	hint.offset_right = -30
	hint.offset_top = 20
	add_child(hint)
	_ng = ng


func _end_y() -> float:
	return minf(700.0 - _credits.size.y, 1000.0)


func _show_buttons(ng: Button) -> void:
	_buttons.modulate.a = 1.0
	ng.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _crawl != null and _crawl.is_valid():
			_crawl.kill()
		_credits.position.y = _end_y()
		_show_buttons(_ng)
