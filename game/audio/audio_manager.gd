extends Node
## Audio global (autoload "Audio"). API ESTABLE — el módulo de audio la implementa por dentro.
##   Audio.play(&"gunshot", posicion_o_null)   efecto (3D si se pasa Vector3)
##   Audio.play_ui(&"ui_select")                efecto de interfaz (2D)
##   Audio.play_music(&"town", 1.5)             música con fundido; &"" = silencio
##   Audio.stop_music(1.0)
## Nombres de efectos y pistas: ver DESIGN.md (sección Audio).

var current_music: StringName = &""


func play(_sfx: StringName, _position: Variant = null, _volume_db: float = 0.0, _pitch_variation: float = 0.08) -> void:
	pass


func play_ui(_sfx: StringName, _volume_db: float = 0.0) -> void:
	pass


func play_music(track: StringName, _fade: float = 1.5) -> void:
	current_music = track


func stop_music(_fade: float = 1.0) -> void:
	current_music = &""


func apply_volumes() -> void:
	pass
