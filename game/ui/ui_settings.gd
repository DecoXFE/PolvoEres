class_name UiSettings
extends RefCounted
## Ajustes propios de la interfaz y del control de cámara. Se guardan en user://ui_ajustes.cfg.
## El resto de ajustes (volúmenes, vibración, pantalla completa) viven en GameState.
##
## Claves del archivo (ConfigFile):
##   [video]    vsync: bool
##   [ui]       cursor_scale: float (0.75..2.0)  — tamaño de la mirilla
##   [controls] mouse_sensitivity: float (0.1..3.0, por defecto 1.0)
##   [controls] invert_y: bool (por defecto false)
## La cámara lee `UiSettings.look_sens` (= mouse_sensitivity) y `UiSettings.invert_y` cada fotograma.

const PATH := "user://ui_ajustes.cfg"
const CURSOR_MIN := 0.75
const CURSOR_MAX := 2.0
const SENS_MIN := 0.1
const SENS_MAX := 3.0
const SENS_DEFAULT := 1.0

static var vsync: bool = true
static var cursor_scale: float = 1.0
static var mouse_sensitivity: float = SENS_DEFAULT
## Alias de mouse_sensitivity que usa la cámara (se mantiene sincronizado).
static var look_sens: float = SENS_DEFAULT
static var invert_y: bool = false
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
	set_mouse_sensitivity(float(cfg.get_value("controls", "mouse_sensitivity", SENS_DEFAULT)))
	invert_y = bool(cfg.get_value("controls", "invert_y", false))


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)   # conserva claves de otros módulos si las hubiera
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("ui", "cursor_scale", cursor_scale)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.save(PATH)


static func set_mouse_sensitivity(v: float) -> void:
	mouse_sensitivity = clampf(v, SENS_MIN, SENS_MAX)
	look_sens = mouse_sensitivity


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
