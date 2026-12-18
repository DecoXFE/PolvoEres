extends GutTest
## Pruebas de audio procedural y estilo de interfaz.


func test_sfx_names_build_streams() -> void:
	for n in ["gunshot", "explosion", "ui_move", "footstep"]:
		var s := AudioSynth.build_sfx(n)
		assert_not_null(s, n)
		assert_gt(s.data.size(), 100)


func test_unknown_sfx_is_ignored() -> void:
	assert_null(AudioSynth.build_sfx("no_existe"))
	Audio.play(&"no_existe")
	Audio.play_ui(&"tampoco")
	assert_true(true)


func test_music_track_loops() -> void:
	var m := AudioSynth.build_music("rest")
	assert_not_null(m)
	assert_eq(m.loop_mode, AudioStreamWAV.LOOP_FORWARD)


func test_fx_unknown_kind_does_not_error() -> void:
	Fx.spawn(&"nada", Vector3.ZERO)
	Fx.damage_number(Vector3.ZERO, 12.0, true)
	assert_true(true)
