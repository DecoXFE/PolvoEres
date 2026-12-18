extends Node
## Audio global (autoload "Audio"). API ESTABLE.
##   Audio.play(&"gunshot", posicion_o_null)   efecto (3D si se pasa Vector3)
##   Audio.play_ui(&"ui_select")                efecto de interfaz (2D)
##   Audio.play_music(&"town", 1.5)             música con fundido; &"" = silencio
##   Audio.stop_music(1.0)
## Todos los sonidos se sintetizan por código (AudioSynth), en un hilo, y se cachean.

const POOL_2D := 10
const POOL_3D := 14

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
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = &"SFX"
		p3.unit_size = 14.0
		p3.max_distance = 90.0
		add_child(p3)
		_pool_3d.append(p3)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		m.volume_db = -60.0
		add_child(m)
		_music_players.append(m)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.bus = &"SFX"
		a.volume_db = -60.0
		add_child(a)
		_amb_players.append(a)
	apply_volumes()
	# Calienta los efectos en segundo plano para que el arranque sea rápido
	_warm_task = WorkerThreadPool.add_task(_warm_sfx)
	_music_requested["title"] = true
	_music_tasks.append(WorkerThreadPool.add_task(_gen_music.bind("title")))


func _exit_tree() -> void:
	_quitting = true
	if _warm_task != -1:
		WorkerThreadPool.wait_for_task_completion(_warm_task)
	for t in _music_tasks:
		WorkerThreadPool.wait_for_task_completion(t)


func _setup_buses() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


func apply_volumes() -> void:
	_vol_sig = Vector3(GameState.master_volume, GameState.music_volume, GameState.sfx_volume)
	_set_bus("Master", GameState.master_volume)
	_set_bus("Music", GameState.music_volume * 0.8)
	_set_bus("SFX", GameState.sfx_volume)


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
		var p := _pool_3d[_next_3d]
		_next_3d = (_next_3d + 1) % POOL_3D
		p.stream = st
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.position = position
		p.play()
	else:
		_play_2d(st, volume_db, pitch)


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
	elif not _music_requested.has(key):
		_music_requested[key] = true
		_music_tasks.append(WorkerThreadPool.add_task(_gen_music.bind(key)))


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
	_fade_out_active(_fade_time)
	_music_active = 1 - _music_active
	var p := _music_players[_music_active]
	p.stream = st
	p.volume_db = -60.0
	p.play()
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
