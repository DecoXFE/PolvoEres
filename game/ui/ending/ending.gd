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

—  FIN  —

Hecho con Godot y mucho polvo."""

var _credits: Label
var _buttons: HBoxContainer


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
	var stats := "\n\n\nTiempo de juego: %s\nMuertes: %d\nNivel alcanzado: %d" % [_fmt_time(GameState.playtime), GameState.deaths, GameState.level]
	_credits = UiKit.label(EPILOGUE + stats, 34, UiKit.BONE, HORIZONTAL_ALIGNMENT_CENTER)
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
	var crawl := create_tween().set_ignore_time_scale(true)
	crawl.tween_property(_credits, "position:y", -1250.0, 55.0).from(1000.0)


func _fmt_time(seconds: float) -> String:
	var s := int(seconds)
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
