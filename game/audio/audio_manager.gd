extends Node
## Audio global (autoload "Audio"). API ESTABLE.
##   Audio.play(&"gunshot", posicion_o_null)   efecto (3D si se pasa Vector3)
##   Audio.play_ui(&"ui_select")                efecto de interfaz (2D)
##   Audio.play_music(&"town", 1.5)             música con fundido; &"" = silencio
##   Audio.stop_music(1.0)
## Todos los sonidos se sintetizan por código (AudioSynth), en un hilo, y se cachean.
## Buses (creados por código si no existen): Master (limitador) <- Music (se agacha con SFX), SFX (compresor), Ambient.
## Efectos 3D: atenuación inversa con filtro paso-bajo por distancia; el oyente es la cámara activa.
## Música de jefe: al pasar a fase 2 (Events.boss_phase_changed) se cruza, sincronizada, a la pista "<jefe>_p2".
## Ambiente: bucle de viento por zona + sonidos lejanos aleatorios (coyotes, campana, buitres, truenos).

const POOL_2D := 10
const POOL_3D := 24
const POOL_AMB := 3

var current_music: StringName = &""

var _cache: Dictionary = {}          # nombre -> AudioStreamWAV (o null si no existe)
var _music_cache: Dictionary = {}
var _mutex := Mutex.new()
var _done_sfx: Dictionary = {}
var _done_music: Dictionary = {}
var _music_requested: Dictionary = {}
var _warm_task := -1
var _quitting := false
var _music_tasks: Array[int] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _next_2d := 0
var _next_3d := 0
var _music_players: Array[AudioStreamPlayer] = []
var _music_active := 0
var _want_music: StringName = &""
var _fade_time := 1.5
var _amb_players: Array[AudioStreamPlayer] = []
var _amb_active := 0
var _amb_current: String = ""
var _vol_sig := Vector3(-1, -1, -1)
var _pool_amb: Array[AudioStreamPlayer3D] = []
var _next_amb := 0
var _amb_timer := 6.0
var _music_phase := 1
var _zone_track: StringName = &""
## Sonidos lejanos por zona de música: [nombre, dB, probabilidad relativa].
const DISTANT: Dictionary = {
	"gallows": [["coyote_howl", -9.0, 3], ["bell_toll", -14.0, 1], ["vulture_screech", -16.0, 2], ["wind_gust", -8.0, 3]],
	"town": [["bell", -10.0, 2], ["coyote_howl", -13.0, 1], ["horse_neigh", -16.0, 1], ["wind_gust", -9.0, 3], ["door_open", -20.0, 1]],
	"canyon": [["coyote_howl", -8.0, 3], ["vulture_screech", -12.0, 2], ["train_whistle", -18.0, 1], ["wind_gust", -7.0, 3], ["rockfall", -12.0, 1]],
	"mesa": [["thunder", -10.0, 2], ["bell_toll", -15.0, 1], ["wind_gust", -6.0, 3], ["grave_whisper", -14.0, 1]],
	"rest": [["coyote_howl", -16.0, 1]],
}
const AMBIENCE: Dictionary = {
	"title": "wind_town", "town": "wind_town", "canyon": "wind_canyon", "mesa": "wind_mesa", "gallows": "wind_gallows",
	"rest": "campfire_loop", "ending": "wind_town", "boss_widow": "wind_gallows",
}
const AMBIENCE_DB: Dictionary = {"campfire_loop": -6.0, "wind_town": -13.0, "wind_canyon": -10.0, "wind_mesa": -9.0, "wind_gallows": -9.0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in POOL_2D:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool_2d.append(p)
	for i in POOL_3D:
		var p3 := _make_3d(&"SFX", 9.0, 75.0)
		_pool_3d.append(p3)
	for i in POOL_AMB:
		# Sonidos lejanos: se oyen hasta muy lejos, apagados y filtrados
		var pa := _make_3d(&"Ambient", 40.0, 220.0)
		pa.attenuation_filter_cutoff_hz = 2500.0
		_pool_amb.append(pa)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		m.volume_db = -60.0
		add_child(m)
		_music_players.append(m)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.bus = &"Ambient"
		a.volume_db = -60.0
		add_child(a)
		_amb_players.append(a)
	apply_volumes()
	# Calienta los efectos en segundo plano para que el arranque sea rápido
	_warm_task = WorkerThreadPool.add_task(_warm_sfx)
	_music_requested["title"] = true
	_music_tasks.append(WorkerThreadPool.add_task(_gen_music.bind("title")))
	Events.boss_phase_changed.connect(_on_boss_phase)
	Events.zone_entered.connect(func(z: String) -> void: _zone_track = StringName(z))
	Events.boss_defeated.connect(_on_boss_defeated)


## Reproductor 3D con atenuación "realista": volumen completo a unit_size m, cae con la distancia,
## y se apaga el agudo a lo lejos (la cámara va detrás del jugador, así que los disparos propios suenan plenos).
func _make_3d(bus: StringName, unit: float, max_dist: float) -> AudioStreamPlayer3D:
	var p3 := AudioStreamPlayer3D.new()
	p3.bus = bus
	p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p3.unit_size = unit
	p3.max_db = 3.0
	p3.max_distance = max_dist
	p3.panning_strength = 0.85
	p3.attenuation_filter_cutoff_hz = 6500.0
	p3.attenuation_filter_db = -18.0
	p3.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p3)
	return p3


func _exit_tree() -> void:
	_quitting = true
	if _warm_task != -1:
		WorkerThreadPool.wait_for_task_completion(_warm_task)
	for t in _music_tasks:
		WorkerThreadPool.wait_for_task_completion(t)


func _setup_buses() -> void:
	for bus_name: String in ["Music", "SFX", "Ambient"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	# Master: limitador para que nada sature (explosiones + música + disparos a la vez)
	if not _bus_has(0, "AudioEffectHardLimiter"):
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.8
		lim.pre_gain_db = 0.0
		lim.release = 0.12
		AudioServer.add_bus_effect(0, lim)
	# SFX: compresor suave que junta los golpes y evita picos
	var sfx := AudioServer.get_bus_index("SFX")
	if not _bus_has(sfx, "AudioEffectCompressor"):
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 3.0
		comp.attack_us = 3000.0
		comp.release_ms = 180.0
		comp.gain = 1.5
		AudioServer.add_bus_effect(sfx, comp)
	# Music: se agacha un poco cuando suenan efectos fuertes (sidechain = SFX)
	var mus := AudioServer.get_bus_index("Music")
	if not _bus_has(mus, "AudioEffectCompressor"):
		var duck := AudioEffectCompressor.new()
		duck.threshold = -22.0
		duck.ratio = 2.5
		duck.attack_us = 8000.0
		duck.release_ms = 450.0
		duck.sidechain = &"SFX"
		AudioServer.add_bus_effect(mus, duck)
	# Ambient: sin graves retumbantes que tapen los pasos
	var amb := AudioServer.get_bus_index("Ambient")
	if not _bus_has(amb, "AudioEffectHighPassFilter"):
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 90.0
		AudioServer.add_bus_effect(amb, hp)


func _bus_has(idx: int, cls: String) -> bool:
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i).get_class() == cls:
			return true
	return false


func apply_volumes() -> void:
	_vol_sig = Vector3(GameState.master_volume, GameState.music_volume, GameState.sfx_volume)
	_set_bus("Master", GameState.master_volume)
	_set_bus("Music", GameState.music_volume * 0.8)
	_set_bus("SFX", GameState.sfx_volume)
	_set_bus("Ambient", GameState.sfx_volume * 0.9)


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


# ---------------------------------------------------------------- generación en hilo
func _warm_sfx() -> void:
	for sfx_name in AudioSynth.SFX_NAMES:
		if _quitting:
			return
		var st := AudioSynth.build_sfx(sfx_name)
		_mutex.lock()
		_done_sfx[sfx_name] = st
		_mutex.unlock()


func _gen_music(track: String) -> void:
	var st := AudioSynth.build_music(track)
	_mutex.lock()
	_done_music[track] = st
	_mutex.unlock()


func _process(_delta: float) -> void:
	if _vol_sig != Vector3(GameState.master_volume, GameState.music_volume, GameState.sfx_volume):
		apply_volumes()
	_tick_distant(_delta)
	if _done_sfx.is_empty() and _done_music.is_empty():
		return
	_mutex.lock()
	for k: String in _done_sfx:
		_cache[k] = _done_sfx[k]
	_done_sfx.clear()
	var ready_tracks: Array = _done_music.keys()
	for k: String in ready_tracks:
		_music_cache[k] = _done_music[k]
	_done_music.clear()
	_mutex.unlock()
	for k: String in ready_tracks:
		if StringName(k) == _want_music:
			_start_music(k)


func _get_sfx(sfx_name: String) -> AudioStreamWAV:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	if not AudioSynth.SFX_NAMES.has(sfx_name):
		return null
	_mutex.lock()
	var st: AudioStreamWAV = _done_sfx.get(sfx_name, null)
	_mutex.unlock()
	if st == null:
		st = AudioSynth.build_sfx(sfx_name)   # el hilo aún no llegó: se genera aquí (rápido)
	_cache[sfx_name] = st
	return st


# ---------------------------------------------------------------- efectos
func play(sfx: StringName, position: Variant = null, volume_db: float = 0.0, pitch_variation: float = 0.08) -> void:
	var st := _get_sfx(String(sfx))
	if st == null:
		return
	var pitch := 1.0 + randf_range(-pitch_variation, pitch_variation)
	if position is Vector3:
		var p := _free_3d()
		p.stream = st
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.position = position
		p.play()
	else:
		_play_2d(st, volume_db, pitch)


## Busca un reproductor 3D libre; si todos suenan, roba el más antiguo (rotación).
func _free_3d() -> AudioStreamPlayer3D:
	for k in POOL_3D:
		var i := (_next_3d + k) % POOL_3D
		if not _pool_3d[i].playing:
			_next_3d = (i + 1) % POOL_3D
			return _pool_3d[i]
	var p := _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % POOL_3D
	return p


func play_ui(sfx: StringName, volume_db: float = 0.0) -> void:
	var st := _get_sfx(String(sfx))
	if st != null:
		_play_2d(st, volume_db, 1.0)


func _play_2d(st: AudioStreamWAV, volume_db: float, pitch: float) -> void:
	var p := _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % POOL_2D
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


# ---------------------------------------------------------------- música
func play_music(track: StringName, fade: float = 1.5) -> void:
	if track == current_music:
		return
	current_music = track
	_want_music = track
	_fade_time = fade
	_music_phase = 1
	_set_ambience(String(AMBIENCE.get(String(track), "")), fade)
	if track == &"":
		_fade_out_active(fade)
		return
	var key := String(track)
	if not AudioSynth.MUSIC_NAMES.has(key):
		_fade_out_active(fade)
		return
	if _music_cache.has(key):
		_start_music(key)
	else:
		_request_music(key)
	# Pista de fase 2 del jefe: se prepara ya en segundo plano para que el cambio sea instantáneo
	if AudioSynth.MUSIC_NAMES.has(key + "_p2"):
		_request_music(key + "_p2")


func _request_music(key: String) -> void:
	if _music_cache.has(key) or _music_requested.has(key):
		return
	_music_requested[key] = true
	_music_tasks.append(WorkerThreadPool.add_task(_gen_music.bind(key)))


## Fase 2 de un jefe: se cruza a la versión con más capas (coro, cuerdas, yunque, más percusión)
## en la MISMA posición del compás, así suena como si la banda subiera de golpe.
func _on_boss_phase(_boss_id: String, phase: int) -> void:
	if phase < 2 or _music_phase >= 2 or current_music == &"":
		return
	var key := String(current_music) + "_p2"
	if not AudioSynth.MUSIC_NAMES.has(key):
		return
	_music_phase = 2
	_want_music = StringName(key)
	_fade_time = 0.8
	if _music_cache.has(key):
		_start_music(key)
	else:
		_request_music(key)


## Al vencer a un jefe (salvo el final, que lleva al epílogo) vuelve la música de la zona tras un respiro.
func _on_boss_defeated(boss_id: String) -> void:
	if boss_id == "preacher" or _zone_track == &"":
		return
	await get_tree().create_timer(4.0, true, false, true).timeout
	if String(current_music).begins_with("boss_"):
		play_music(_zone_track, 3.0)


func stop_music(fade: float = 1.0) -> void:
	current_music = &""
	_want_music = &""
	_set_ambience("", fade)
	_fade_out_active(fade)


func _fade_out_active(fade: float) -> void:
	var old := _music_players[_music_active]
	if old.playing:
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_property(old, "volume_db", -60.0, maxf(fade, 0.01))
		tw.tween_callback(old.stop)


func _start_music(key: String) -> void:
	var st: AudioStreamWAV = _music_cache.get(key, null)
	if st == null:
		return
	var old := _music_players[_music_active]
	# Misma duración de bucle (versión de fase 2): continúa desde el mismo punto
	var sync_from := 0.0
	if old.playing and old.stream is AudioStreamWAV and (old.stream as AudioStreamWAV).data.size() == st.data.size():
		sync_from = old.get_playback_position()
	_fade_out_active(_fade_time)
	_music_active = 1 - _music_active
	var p := _music_players[_music_active]
	p.stream = st
	p.volume_db = -60.0
	p.play(sync_from)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(p, "volume_db", 0.0, maxf(_fade_time, 0.01))


## Capa de ambiente en bucle (viento por zona, crepitar de hoguera) con fundido cruzado.
func _set_ambience(amb: String, fade: float) -> void:
	if amb == _amb_current:
		return
	_amb_current = amb
	var old := _amb_players[_amb_active]
	if old.playing:
		var tw := create_tween().set_ignore_time_scale(true)
		tw.tween_property(old, "volume_db", -60.0, maxf(fade, 0.3))
		tw.tween_callback(old.stop)
	if amb == "":
		return
	var st := _get_sfx(amb)
	if st == null:
		return
	_amb_active = 1 - _amb_active
	var p := _amb_players[_amb_active]
	p.stream = st
	p.volume_db = -60.0
	p.play()
	var tw2 := create_tween().set_ignore_time_scale(true)
	tw2.tween_property(p, "volume_db", float(AMBIENCE_DB.get(amb, -10.0)), maxf(fade, 0.3))



# ---------------------------------------------------------------- sonidos lejanos
## Cada 9–22 s suena algo lejano alrededor de la cámara (coyotes, la campana de la iglesia, truenos...).
func _tick_distant(delta: float) -> void:
	if get_tree().paused:
		return
	_amb_timer -= delta
	if _amb_timer > 0.0:
		return
	_amb_timer = randf_range(9.0, 22.0)
	var zone := String(current_music).trim_suffix("_p2")
	if not DISTANT.has(zone):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return
	var list: Array = DISTANT[zone]
	var total := 0
	for e: Array in list:
		total += int(e[2])
	var r := randi() % maxi(total, 1)
	var pick: Array = list[0]
	for e: Array in list:
		r -= int(e[2])
		if r < 0:
			pick = e
			break
	var st := _get_sfx(String(pick[0]))
	if st == null:
		return
	var a := randf() * TAU
	var dist := randf_range(45.0, 110.0)
	var p := _pool_amb[_next_amb]
	_next_amb = (_next_amb + 1) % POOL_AMB
	p.stream = st
	p.volume_db = float(pick[1])
	p.pitch_scale = randf_range(0.9, 1.05)
	p.global_position = cam.global_position + Vector3(cos(a) * dist, randf_range(2.0, 12.0), sin(a) * dist)
	p.play()
