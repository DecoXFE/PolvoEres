extends GutTest
## Contrato de audio de DESIGN.md §7, buses y fugas de efectos.

const DESIGN_SFX: Array[String] = [
	"gunshot", "gunshot_enemy", "reload", "empty_click", "ricochet", "slash", "slash_heavy", "hit_flesh", "hit_metal",
	"player_hurt", "player_death", "dodge", "footstep", "parry", "critical", "drink", "explosion", "fuse", "dynamite_throw",
	"teeth_pickup", "pickup", "campfire_light", "campfire_rest", "ui_move", "ui_select", "ui_back", "level_up", "deadeye_on",
	"deadeye_mark", "deadeye_off", "horse_whistle", "horse_gallop", "horse_neigh", "ghoul_growl", "coyote_howl",
	"vulture_screech", "cactus_rustle", "boss_roar", "sheriff_count", "train_whistle", "train_steam", "bell", "thunder",
	"dust_wall", "door_open", "grave_whisper", "preacher_chant", "bison_roar", "stampede", "sun_beam", "victory", "bell_toll"]
const DESIGN_MUSIC: Array[String] = ["title", "gallows", "town", "canyon", "mesa", "boss_sheriff", "boss_widow", "boss_final", "rest", "ending"]


func test_all_design_sfx_exist_and_play() -> void:
	for n in DESIGN_SFX:
		assert_true(AudioSynth.SFX_NAMES.has(n), "falta en SFX_NAMES: " + n)
		var st: AudioStreamWAV = Audio._get_sfx(n)
		assert_not_null(st, "sin stream: " + n)
		Audio.play(StringName(n))
		Audio.play(StringName(n), Vector3(3, 1, -4))
		Audio.play_ui(StringName(n))
	assert_true(true)


func test_all_design_music_defined() -> void:
	for t in DESIGN_MUSIC:
		assert_true(AudioSynth.MUSIC_NAMES.has(t), "falta pista: " + t)


func test_buses_have_limiter() -> void:
	assert_ne(AudioServer.get_bus_index("SFX"), -1)
	assert_ne(AudioServer.get_bus_index("Music"), -1)
	assert_true(Audio._bus_has(0, "AudioEffectHardLimiter"))


func test_sfx_not_clipping() -> void:
	for n in ["explosion", "gunshot", "boss_roar", "thunder"]:
		var st: AudioStreamWAV = Audio._get_sfx(n)
		var peak := 0
		var d := st.data
		for i in range(0, d.size() - 1, 2):
			peak = maxi(peak, absi(d.decode_s16(i)))
		assert_lt(peak, 32768, n)


func test_fx_spawn_200_released() -> void:
	var kinds: Array[StringName] = [&"blood", &"dust", &"muzzle", &"spark", &"explosion", &"teeth", &"heal", &"parry",
		&"critical", &"impact", &"fire", &"smoke", &"curse", &"deadeye_mark", &"step_dust", &"campfire_rest", &"boss_death"]
	var before := Fx.get_child_count()
	for i in 200:
		Fx.spawn(kinds[i % kinds.size()], Vector3(i % 7, 0, i % 5))
	Fx.damage_number(Vector3.ZERO, 5.0, true)
	Fx.bullet_trail(Vector3.ZERO, Vector3(5, 1, 0))
	assert_gt(Fx.get_child_count(), before)
	await wait_seconds(4.5)
	assert_lte(Fx.get_child_count(), before + 1, "fugas de nodos en Fx")
