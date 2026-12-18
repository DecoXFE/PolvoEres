class_name UiSettings
extends RefCounted
## Ajustes propios de la interfaz (vsync, tamaño del cursor). Se guardan en user://ui_ajustes.cfg.
## El resto de ajustes (volúmenes, vibración, pantalla completa) viven en GameState.

const PATH := "user://ui_ajustes.cfg"
const CURSOR_MIN := 0.75
const CURSOR_MAX := 2.0

static var vsync: bool = true
static var cursor_scale: float = 1.0
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	vsync = bool(cfg.get_value("video", "vsync", vsync))
	cursor_scale = clampf(float(cfg.get_value("ui", "cursor_scale", cursor_scale)), CURSOR_MIN, CURSOR_MAX)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("ui", "cursor_scale", cursor_scale)
	cfg.save(PATH)


static func apply() -> void:
	ensure_loaded()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


static func set_fullscreen(on: bool) -> void:
	GameState.fullscreen = on
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	GameState.save_settings()


static func fmt_time(seconds: float) -> String:
	var s := int(seconds)
	return "%02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
