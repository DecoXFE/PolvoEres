extends Node
## Estado persistente de la partida (autoload "GameState"): progresión, consumibles, mundo y guardado.
## Es la ÚNICA fuente de verdad para dientes, nivel, estadísticas, whisky, balas y dinamita.

var SAVE_PATH := "user://partida.json"
const SETTINGS_PATH := "user://ajustes.cfg"
const STAT_IDS: Array[String] = ["vigor", "aguante", "punteria", "brazo"]
const STAT_NAMES: Dictionary = {
	"vigor": "VIGOR",
	"aguante": "AGUANTE",
	"punteria": "PUNTERÍA",
	"brazo": "BRAZO",
}

# --- Progresión ---
var teeth: int = 0
var level: int = 1
var stats: Dictionary = {}
var ng_plus: int = 0

# --- Consumibles ---
var flasks: int = 3
var flasks_max: int = 3
var flask_level: int = 0          # mejora la curación de cada trago
var ammo_loaded: int = 6
var ammo_capacity: int = 6
var ammo_reserve: int = 24
var ammo_reserve_max: int = 24
var dynamite: int = 2
var dynamite_max: int = 3
var silver_bullets: bool = false  # mejora de El Enterrador: +daño con revólver

# --- Mundo ---
var lit_campfires: Array[String] = []
var last_campfire: String = ""
var defeated_bosses: Array[String] = []
var grave: Dictionary = {}        # {"x":..,"y":..,"z":..,"amount":..} o vacío
var flags: Dictionary = {}
var playtime: float = 0.0
var deaths: int = 0

# --- Ajustes ---
var master_volume: float = 0.8
var music_volume: float = 0.7
var sfx_volume: float = 0.9
var mouse_shake: bool = true      # vibración de cámara
var fullscreen: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset_new_game()
	load_settings()


func _process(delta: float) -> void:
	if not get_tree().paused:
		playtime += delta


# ---------------------------------------------------------------- partida nueva / NG+
func reset_new_game(keep_ng: bool = false) -> void:
	var ng := ng_plus if keep_ng else 0
	teeth = 0
	level = 1
	stats = {"vigor": 10, "aguante": 10, "punteria": 10, "brazo": 10}
	flasks_max = 3
	flasks = 3
	flask_level = 0
	ammo_capacity = 6
	ammo_loaded = 6
	ammo_reserve_max = 24
	ammo_reserve = 24
	dynamite_max = 3
	dynamite = 2
	silver_bullets = false
	lit_campfires = []
	last_campfire = ""
	defeated_bosses = []
	grave = {}
	flags = {}
	playtime = 0.0
	deaths = 0
	ng_plus = ng


func start_new_game_plus() -> void:
	# Conserva nivel, estadísticas y mejoras; reinicia el mundo y sube la dificultad.
	ng_plus += 1
	lit_campfires = []
	last_campfire = ""
	defeated_bosses = []
	grave = {}
	var seen: Variant = flags.get("tutorial_seen", false)
	flags = {"tutorial_seen": seen} if bool(seen) else {}
	refill_at_rest()
	save_game()


## Multiplicador de vida/daño enemigo según NG+.
func difficulty_multiplier() -> float:
	return 1.0 + 0.5 * ng_plus


# ---------------------------------------------------------------- valores derivados
func max_health() -> float:
	return 100.0 + (int(stats["vigor"]) - 10) * 12.0

func max_stamina() -> float:
	return 100.0 + (int(stats["aguante"]) - 10) * 8.0

func gun_damage() -> float:
	var dmg := 26.0 + (int(stats["punteria"]) - 10) * 3.0
	return dmg * (1.35 if silver_bullets else 1.0)

func melee_damage() -> float:
	return 22.0 + (int(stats["brazo"]) - 10) * 3.0

func heal_amount() -> float:
	return 45.0 + flask_level * 15.0

func level_up_cost() -> int:
	return int(round(60.0 + 25.0 * pow(float(level), 1.35)))


# ---------------------------------------------------------------- dientes de oro
func add_teeth(amount: int) -> void:
	teeth = max(0, teeth + amount)
	Events.teeth_changed.emit(teeth)

func spend_teeth(amount: int) -> bool:
	if amount > teeth:
		return false
	teeth -= amount
	Events.teeth_changed.emit(teeth)
	return true

func can_level_up() -> bool:
	return teeth >= level_up_cost()

func level_up(stat_id: String) -> bool:
	if not stats.has(stat_id) or not can_level_up():
		return false
	spend_teeth(level_up_cost())
	stats[stat_id] = int(stats[stat_id]) + 1
	level += 1
	Events.level_changed.emit(level)
	return true


## Al morir: los dientes quedan en una tumba en el lugar de la muerte (se pierde la anterior).
func on_player_death(position: Vector3) -> void:
	deaths += 1
	if teeth > 0:
		grave = {"x": position.x, "y": position.y, "z": position.z, "amount": teeth}
		Events.teeth_dropped.emit(position, teeth)
	teeth = 0
	Events.teeth_changed.emit(teeth)
	# Al volver a la hoguera se rellena whisky, balas y dinamita (como al descansar).
	refill_at_rest()

func recover_grave() -> int:
	if grave.is_empty():
		return 0
	var amount := int(grave["amount"])
	grave = {}
	add_teeth(amount)
	Events.teeth_recovered.emit(amount)
	return amount

func grave_position() -> Vector3:
	if grave.is_empty():
		return Vector3.ZERO
	return Vector3(float(grave["x"]), float(grave["y"]), float(grave["z"]))


# ---------------------------------------------------------------- consumibles
func use_flask() -> bool:
	if flasks <= 0:
		return false
	flasks -= 1
	Events.player_flasks_changed.emit(flasks, flasks_max)
	return true

func shoot_bullet() -> bool:
	if ammo_loaded <= 0:
		return false
	ammo_loaded -= 1
	_emit_ammo()
	return true

## Recarga lo que se pueda desde la reserva. Devuelve cuántas balas se cargaron.
func reload() -> int:
	var need := ammo_capacity - ammo_loaded
	var take: int = min(need, ammo_reserve)
	ammo_loaded += take
	ammo_reserve -= take
	_emit_ammo()
	return take

func add_ammo(amount: int) -> void:
	ammo_reserve = min(ammo_reserve_max, ammo_reserve + amount)
	_emit_ammo()

func use_dynamite() -> bool:
	if dynamite <= 0:
		return false
	dynamite -= 1
	Events.player_dynamite_changed.emit(dynamite)
	return true

func add_dynamite(amount: int) -> void:
	dynamite = min(dynamite_max, dynamite + amount)
	Events.player_dynamite_changed.emit(dynamite)

func refill_at_rest() -> void:
	flasks = flasks_max
	ammo_loaded = ammo_capacity
	ammo_reserve = ammo_reserve_max
	dynamite = max(dynamite, min(2, dynamite_max))
	Events.player_flasks_changed.emit(flasks, flasks_max)
	Events.player_dynamite_changed.emit(dynamite)
	_emit_ammo()

func _emit_ammo() -> void:
	Events.player_ammo_changed.emit(ammo_loaded, ammo_capacity, ammo_reserve)


# ---------------------------------------------------------------- mundo
func light_campfire(id: String) -> void:
	if not lit_campfires.has(id):
		lit_campfires.append(id)
		Events.campfire_lit.emit(id)
	last_campfire = id

func is_boss_defeated(id: String) -> bool:
	return defeated_bosses.has(id)

func mark_boss_defeated(id: String) -> void:
	if not defeated_bosses.has(id):
		defeated_bosses.append(id)

func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value

func get_flag(key: String, default: Variant = false) -> Variant:
	return flags.get(key, default)


# ---------------------------------------------------------------- guardado
func to_dict() -> Dictionary:
	return {
		"version": 1,
		"teeth": teeth, "level": level, "stats": stats, "ng_plus": ng_plus,
		"flasks": flasks, "flasks_max": flasks_max, "flask_level": flask_level,
		"ammo_loaded": ammo_loaded, "ammo_capacity": ammo_capacity,
		"ammo_reserve": ammo_reserve, "ammo_reserve_max": ammo_reserve_max,
		"dynamite": dynamite, "dynamite_max": dynamite_max, "silver_bullets": silver_bullets,
		"lit_campfires": lit_campfires, "last_campfire": last_campfire,
		"defeated_bosses": defeated_bosses, "grave": grave, "flags": flags,
		"playtime": playtime, "deaths": deaths,
	}

func from_dict(d: Dictionary) -> void:
	reset_new_game()
	teeth = int(d.get("teeth", 0))
	level = int(d.get("level", 1))
	var s: Dictionary = d.get("stats", {})
	for id in STAT_IDS:
		stats[id] = int(s.get(id, 10))
	ng_plus = int(d.get("ng_plus", 0))
	flasks_max = int(d.get("flasks_max", 3))
	flasks = int(d.get("flasks", flasks_max))
	flask_level = int(d.get("flask_level", 0))
	ammo_capacity = int(d.get("ammo_capacity", 6))
	ammo_loaded = int(d.get("ammo_loaded", ammo_capacity))
	ammo_reserve_max = int(d.get("ammo_reserve_max", 24))
	ammo_reserve = int(d.get("ammo_reserve", ammo_reserve_max))
	dynamite_max = int(d.get("dynamite_max", 3))
	dynamite = int(d.get("dynamite", 2))
	silver_bullets = bool(d.get("silver_bullets", false))
	lit_campfires.assign(d.get("lit_campfires", []))
	last_campfire = String(d.get("last_campfire", ""))
	defeated_bosses.assign(d.get("defeated_bosses", []))
	grave = d.get("grave", {})
	flags = d.get("flags", {})
	playtime = float(d.get("playtime", 0.0))
	deaths = int(d.get("deaths", 0))

func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar la partida: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save():
		return false
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Partida guardada corrupta; se ignora.")
		return false
	from_dict(parsed)
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# ---------------------------------------------------------------- ajustes
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "shake", mouse_shake)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.save(SETTINGS_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_volume = float(cfg.get_value("audio", "master", master_volume))
	music_volume = float(cfg.get_value("audio", "music", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx", sfx_volume))
	mouse_shake = bool(cfg.get_value("video", "shake", mouse_shake))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
