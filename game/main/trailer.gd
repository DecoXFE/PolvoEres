extends Node
## Tráiler guionizado (~61 s). Se graba con --write-movie a 30 fps fijos.
## Fuera de la exportación (exclude_filter "main/trailer*").

const SHOT_TIME := 4.0
const GOLD := Color(0.95, 0.74, 0.28)
const RED := Color(0.85, 0.08, 0.06)

var _cam: Camera3D
var _world: Node
var _layer: CanvasLayer
var _black: ColorRect
var _caption: Label
var _sub: Label
var _serif: FontVariation
var _st: float = 0.0
var _shot: Dictionary = {}
var _active: bool = false
var _player: Node3D
var _hud_on: bool = false
var _shot_dur: float = SHOT_TIME
var _aim_node: Node3D = null
var _aim_h: float = 1.2
var _spawned: Array[Node3D] = []


func _ready() -> void:
	GameState.SAVE_PATH = "user://trailer_save.json"
	GameState.set_flag("tutorial_seen")
	var mus := AudioServer.get_bus_index("Music")
	while AudioServer.get_bus_effect_count(mus) > 0:
		AudioServer.remove_bus_effect(mus, 0)
	AudioServer.set_bus_volume_db(mus, 4.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), -5.0)
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_black)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Times New Roman", "Palatino Linotype", "serif"])
	f.font_weight = 700
	_serif = FontVariation.new()
	_serif.base_font = f
	_serif.spacing_glyph = 8
	_caption = _make_label(88, GOLD, 1000.0)
	_sub = _make_label(54, Color(0.88, 0.83, 0.7), 1000.0)
	_run()


func _make_label(size: int, color: Color, y: float) -> Label:
	var l := Label.new()
	l.label_settings = LabelSettings.new()
	l.label_settings.font = _serif
	l.label_settings.font_size = size
	l.label_settings.font_color = color
	l.label_settings.outline_size = 10
	l.label_settings.outline_color = Color(0, 0, 0, 0.9)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	_layer.add_child(l)
	_layer.move_child(_black, 0)
	return l


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _run() -> void:
	await get_tree().process_frame
	# --- Intro de logos (17.5 s)
	var sl := CanvasLayer.new()
	sl.layer = 50
	add_child(sl)
	var splash: Control = (load(Registry.SCENE_SPLASH) as PackedScene).instantiate()
	splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	sl.add_child(splash)
	_black.visible = false
	await splash.finished
	splash.queue_free()
	sl.queue_free()
	_black.visible = true
	# --- Mundo
	_world = (load(Registry.SCENE_WORLD) as PackedScene).instantiate()
	add_child(_world)
	_cam = Camera3D.new()
	_cam.far = 600.0
	add_child(_cam)
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(Registry.GROUP_PLAYER) as Node3D
	_player.set("_invuln", 99999.0)
	Audio.play_music(&"title", 1.0)
	_cam.current = true
	_world.set_process(false)
	_clean_hud()
	await _go(Vector3(0, 0, -75), false, "1889. SAN CENIZA.", "", {"a": Vector3(5, 1.7, -62), "b": Vector3(-3, 1.9, -84), "la": Vector3(0, 2.5, -100), "lb": Vector3(0, 3, -105)}, "", "town")
	_player.global_position = Vector3(0, 0, 8)
	await _go(Vector3(0, 0, 8), true, "TE COLGARON. NO BASTÓ.", "bell_toll", {"a": Vector3(5, 1.5, 15), "b": Vector3(1.6, 1.7, 12.5), "la": Vector3(0, 2.2, 8), "lb": Vector3(0, 1.9, 8)}, "", "gallows")
	await _card("LOS MUERTOS NO DESCANSAN.", 1.9, "ghoul_growl")
	await _gameplay()
	_hud_on = false
	await _card("MUERE. APRENDE. DESENFUNDA.", 2.2, "gunshot")
	Audio.stop_music()
	await _wait(0.5)
	Audio.play(&"thunder")
	Audio.play(&"bell_toll")
	Audio.play(&"boss_roar")
	Audio.play_music(&"title")
	_caption.text = "POLVO ERES"
	_caption.label_settings.font_size = 260
	_caption.label_settings.font_color = RED
	_caption.label_settings.outline_size = 16
	_caption.offset_top = -160
	_sub.text = "Un juego de DECO STUDIO\n\nMuy pronto en tu PC"
	_sub.offset_top = 330
	var tw := create_tween()
	tw.tween_property(_caption, "modulate:a", 1.0, 0.25)
	tw.tween_interval(0.8)
	tw.tween_property(_sub, "modulate:a", 1.0, 0.9)
	await _wait(4.6)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(_caption, "modulate:a", 0.0, 1.0)
	tw2.tween_property(_sub, "modulate:a", 0.0, 1.0)
	await _wait(1.2)
	get_tree().quit()


## Rótulo solo sobre negro, con fundido de entrada y salida.
func _card(text: String, secs: float, sfx: String = "") -> void:
	_active = false
	_black.color.a = 1.0
	_caption.text = text
	_caption.label_settings.font_size = 80
	_caption.label_settings.font_color = GOLD
	_caption.label_settings.outline_size = 10
	_caption.offset_top = 0
	_caption.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_caption, "modulate:a", 1.0, 0.35)
	tw.tween_interval(secs - 0.8)
	tw.tween_property(_caption, "modulate:a", 0.0, 0.35)
	if sfx != "":
		Audio.play(StringName(sfx))
	await _wait(secs)


## Quita del HUD todo lo que escribe texto encima (mensajes, zonas, jefes, avisos).
func _clean_hud() -> void:
	var hud: Variant = Game.get("_hud")
	for sig: Signal in [Events.message, Events.zone_entered, Events.subtitle, Events.boss_started, Events.boss_phase_changed, Events.boss_defeated, Events.interact_prompt]:
		for c: Dictionary in sig.get_connections():
			if (c["callable"] as Callable).get_object() == hud:
				sig.disconnect(c["callable"])


# ================================================================ GAMEPLAY
func _tap(action: String, dur: float = 0.12) -> void:
	Input.action_press(action)
	get_tree().create_timer(dur, true, false, true).timeout.connect(func() -> void: Input.action_release(action))


func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _spawn(id: String, pos: Vector3) -> Node3D:
	var n := (load(String(Registry.ENEMY_SCENES[id])) as PackedScene).instantiate() as Node3D
	_world.add_child(n)
	n.global_position = pos + Vector3(0, 0.3, 0)
	_spawned.append(n)
	return n


func _aim_at(n: Node3D, h: float = 1.2) -> void:
	_aim_node = n
	_aim_h = h


## Apunta la cámara del jugador (yaw/pitch) desde su posición real hacia el pecho del objetivo.
func _update_aim() -> void:
	if _aim_node == null or not is_instance_valid(_aim_node) or _player == null:
		return
	var rig: PlayerCameraRig = _player.camera_rig
	var from := rig.camera.global_position
	var d := _aim_node.global_position + Vector3(0, _aim_h, 0) - from
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.9, 0.5)


## Cámara del tráiler siguiendo a un jefe (en contrapicado), el jugador queda en primer plano.
func _boss_cam(n: Node3D, oa: Vector3, ob: Vector3, ya: float, yb: float, dur: float) -> void:
	_shot = {"node": n, "oa": oa, "ob": ob, "ya": ya, "yb": yb, "nofade": true}
	_shot_dur = dur
	_st = 0.0
	_active = true


func _begin(tp: Vector3, yaw_deg: float, mood: String) -> void:
	_black.color.a = 1.0
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	for k in ["aim", "deadeye", "attack", "dodge", "parry", "dynamite"]:
		Input.action_release(k)
	Engine.time_scale = 1.0
	var rig: PlayerCameraRig = _player.camera_rig
	rig.release_lock()
	_player.set("_invuln", 99999.0)
	_player.set("stamina", 100.0)
	GameState.ammo_loaded = 6
	GameState.ammo_reserve = 24
	GameState.dynamite = 3
	var yaw := deg_to_rad(yaw_deg)
	_player.call("teleport_to", Transform3D(Basis(Vector3.UP, yaw), tp))
	_player.visible = true
	rig.yaw = yaw
	rig.pitch = 0.12
	rig.snap()
	_world.call("_set_mood", mood, 0.05)
	rig.camera.current = true
	_hud_on = true
	_active = false
	_aim_node = null
	_caption.modulate.a = 0.0
	await _wait(0.15)
	_black.color.a = 0.0


func _lock() -> void:
	var rig: PlayerCameraRig = _player.camera_rig
	if rig.lock_target == null:
		rig.toggle_lock()


func _gameplay() -> void:
	Audio.play_music(&"boss_sheriff", 0.3)
	_active = false
	var P: Vector3
	# A: combo de machete
	P = Vector3(0, 0, -70)
	await _begin(P, 0, "town")
	var g1 := _spawn("ghoul", P + Vector3(0, 0, -3.4))
	_aim_at(g1, 1.1)
	await _wait(0.4)
	for t in [0.0, 0.55, 0.55, 0.6]:
		await _wait(t)
		_tap("attack")
	Engine.time_scale = 0.3
	await _wait(0.5)
	Engine.time_scale = 1.0
	await _wait(0.4)
	# B: rodar
	P = Vector3(4, 0, -92)
	await _begin(P, 0, "town")
	var g2 := _spawn("ghoul", P + Vector3(-1.5, 0, -5))
	_spawn("ghoul", P + Vector3(2.0, 0, -6))
	_aim_at(g2, 1.1)
	await _wait(0.7)
	_hold("move_left", true)
	_tap("dodge")
	await _wait(0.25)
	_hold("move_left", false)
	await _wait(0.8)
	_hold("move_right", true)
	_tap("dodge")
	await _wait(0.25)
	_hold("move_right", false)
	await _wait(0.2)
	_tap("attack")
	await _wait(0.4)
	# C: disparo al pistolero
	P = Vector3(75, 0, -80)
	await _begin(P, 0, "canyon")
	var gs := _spawn("gunslinger", P + Vector3(0, 0, -10))
	_aim_at(gs, 1.2)
	_hold("aim", true)
	await _wait(0.9)
	for i in 3:
		_tap("attack")
		await _wait(0.45)
	_hold("aim", false)
	await _wait(0.2)
	# D: desvío y crítico
	P = Vector3(4, 0, -100)
	await _begin(P, 0, "town")
	var g := _spawn("ghoul", P + Vector3(0, 0, -2.6))
	_aim_at(g, 1.1)
	await _wait(0.7)
	if g.has_method("open_parry_window"):
		g.call("open_parry_window", 0.5)
	_tap("parry")
	await _wait(0.12)
	if is_instance_valid(g):
		g.call("get_parried")
	Audio.play(&"parry")
	await _wait(0.7)
	_tap("attack")
	await _wait(0.55)
	_tap("attack")
	await _wait(0.8)
	# E: Hora Muerta
	P = Vector3(75, 0, -84)
	await _begin(P, 0, "canyon")
	var es: Array[Node3D] = [_spawn("ghoul", P + Vector3(-5, 0, -9)), _spawn("gunslinger", P + Vector3(0, 0, -12)), _spawn("coyote", P + Vector3(5, 0, -9))]
	_player.set("deadeye", 100.0)
	Events.player_deadeye_changed.emit(100.0, 100.0)
	_aim_at(es[1], 1.2)
	await _wait(0.6)
	_hold("deadeye", true)
	await _wait(0.3)
	for e in es:
		_aim_at(e, 0.9 if e != es[1] else 1.2)
		await _wait(0.25)
		_tap("attack")
		await _wait(0.25)
	await _wait(0.2)
	_hold("deadeye", false)
	await _wait(1.3)
	# F: dinamita
	P = Vector3(0, 0, -80)
	await _begin(P, 0, "town")
	_spawn("ghoul", P + Vector3(-1.5, 0, -9))
	var gm := _spawn("ghoul", P + Vector3(0, 0, -10))
	_spawn("ghoul", P + Vector3(1.5, 0, -11))
	_aim_at(gm, 0.3)
	await _wait(0.4)
	_tap("dynamite")
	await _wait(2.2)
	# Carta antes de los jefes
	await _card("TRES SELLOS. UN SOL NEGRO.", 2.0, "bell_toll")
	Audio.play_music(&"boss_final", 0.3)
	# H: Sheriff (cámara del tráiler, jefe a unos 6 m)
	var boss := _find_boss("sheriff")
	var B := boss.global_position
	await _begin(B + Vector3(-1.5, 0, 3.8), 0, "town")
	boss.call("start_fight")
	_aim_at(boss, 1.5)
	_boss_cam(boss, Vector3(3.5, 1.2, 6.5), Vector3(1.5, 1.5, 5.2), 1.6, 1.9, 3.2)
	_hold("aim", true)
	await _wait(0.8)
	_tap("attack")
	await _wait(0.5)
	_tap("attack")
	await _wait(0.5)
	_hold("aim", false)
	_tap("dodge")
	await _wait(1.2)
	# I: Viuda (jefe a ~15 m)
	boss = _find_boss("widow")
	B = boss.global_position
	await _begin(B + Vector3(-9, 0, 6), -90, "canyon")
	boss.call("start_fight")
	_aim_at(boss, 3.0)
	_boss_cam(boss, Vector3(-14, 2.0, 10), Vector3(-11, 2.6, 12), 3.0, 3.4, 3.0)
	_hold("aim", true)
	await _wait(0.7)
	_tap("attack")
	await _wait(0.5)
	_tap("attack")
	await _wait(0.5)
	_hold("aim", false)
	_tap("dodge")
	await _wait(1.3)
	# J: Bisonte del Fin (jefe a ~30 m)
	boss = _find_boss("preacher")
	B = boss.global_position
	_world.get("_decor").call("set_arena", true)
	await _begin(B + Vector3(-5, 0, 12), 0, "arena")
	boss.call("start_fight")
	_aim_at(boss, 3.0)
	_boss_cam(boss, Vector3(-9, 2.0, 11), Vector3(-24, 5.0, 21), 3.0, 8.0, 5.0)
	await _wait(0.4)
	boss.call("_begin_transformation")
	await _wait(2.8)
	_hold("move_left", true)
	_tap("dodge")
	await _wait(0.3)
	_hold("move_left", false)
	await _wait(1.0)
	# Muerte del jugador
	Game.set("_busy", true)
	_player.set("_invuln", 0.0)
	var info := DamageInfo.new()
	info.amount = 99999.0
	info.kind = &"explosion"
	info.source = boss
	info.hit_position = _player.global_position
	_player.call("take_damage", info)
	Engine.time_scale = 0.4
	await _wait(1.0)
	Engine.time_scale = 1.0
	_active = false
	var dm := Game.open_menu(Registry.SCENE_DEATH, false)
	await _wait(2.4)
	Game.close_menu(dm)
	Engine.time_scale = 1.0


func _find_boss(id: String) -> Node3D:
	for b in get_tree().get_nodes_in_group(Registry.GROUP_BOSS):
		if str(b.get("boss_id")) == id:
			return b as Node3D
	return null


func _go(tp: Vector3, show_player: bool, text: String, sfx: String, shot: Dictionary, music: String, mood: String) -> void:
	_active = false
	_world.call("_set_mood", mood, 0.05)
	_hud_on = false
	_black.color.a = 1.0
	if tp != Vector3.ZERO and not show_player:
		_player.call("teleport_to", Transform3D(Basis.IDENTITY, tp))
	elif show_player:
		_player.call("teleport_to", Transform3D(Basis.IDENTITY, tp))
	_player.visible = show_player
	_shot = shot.duplicate()
	await _wait(0.5)
	_st = 0.0
	_shot_dur = SHOT_TIME
	_caption.text = text
	_caption.label_settings.font_size = 88
	_caption.label_settings.font_size = 88
	_caption.offset_top = 330
	_active = true
	if sfx != "":
		Audio.play(StringName(sfx))
	if music != "":
		Audio.play_music(StringName(music))
	await _wait(SHOT_TIME)
	_active = false


func _process(delta: float) -> void:
	if _world == null or not is_instance_valid(_cam):
		return
	var hud: Variant = Game.get("_hud")
	if is_instance_valid(hud) and hud is CanvasLayer:
		(hud as CanvasLayer).visible = _hud_on
	_update_aim()
	if not _active:
		return
	_st += delta / maxf(Engine.time_scale, 0.05)
	var k := clampf(_st / _shot_dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k) * 0.5 + k * 0.5
	var pos: Vector3
	var look: Vector3
	var node := _shot.get("node") as Node3D
	if node != null and is_instance_valid(node):
		var anchor := node.global_position
		pos = anchor + (_shot["oa"] as Vector3).lerp(_shot["ob"] as Vector3, e)
		look = anchor + Vector3(0, lerpf(float(_shot["ya"]), float(_shot["yb"]), e), 0)
	elif _shot.has("a"):
		pos = (_shot["a"] as Vector3).lerp(_shot["b"] as Vector3, e)
		look = (_shot["la"] as Vector3).lerp(_shot["lb"] as Vector3, e)
	else:
		return
	_cam.global_position = pos
	_cam.look_at(look, Vector3.UP)
	_cam.fov = lerpf(62.0, 52.0, e) if not _shot.has("nofade") else 55.0
	_cam.current = true
	if _shot.has("nofade"):
		_black.color.a = 0.0
		return
	_black.color.a = (1.0 - smoothstep(0.0, 0.5, _st)) if _st < _shot_dur * 0.5 else smoothstep(_shot_dur - 0.5, _shot_dur, _st)
	var ca := smoothstep(0.5, 1.3, _st) * (1.0 - smoothstep(_shot_dur - 1.3, _shot_dur - 0.7, _st))
	_caption.modulate.a = ca
