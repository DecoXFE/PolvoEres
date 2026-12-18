class_name AudioSynth
extends RefCounted
## Sintetizador procedural: genera PCM mono en memoria y lo convierte en AudioStreamWAV.
## Todo el audio del juego sale de aquí (ruido filtrado, tonos, guitarra Karplus-Strong, silbidos).

const SFX_NAMES: Array[String] = [
	"gunshot", "gunshot_enemy", "reload", "empty_click", "ricochet", "slash", "slash_heavy", "hit_flesh",
	"hit_metal", "player_hurt", "player_death", "dodge", "footstep", "parry", "critical", "drink", "explosion",
	"fuse", "dynamite_throw", "teeth_pickup", "pickup", "campfire_light", "campfire_rest", "ui_move", "ui_select",
	"ui_back", "level_up", "deadeye_on", "deadeye_mark", "deadeye_off", "horse_whistle", "horse_gallop",
	"horse_neigh", "ghoul_growl", "coyote_howl", "vulture_screech", "cactus_rustle", "boss_roar", "sheriff_count",
	"train_whistle", "train_steam", "bell", "thunder", "dust_wall", "door_open", "grave_whisper", "preacher_chant",
	"bison_roar", "stampede", "sun_beam", "victory", "bell_toll",
]
const MUSIC_NAMES: Array[String] = ["title", "gallows", "town", "canyon", "mesa", "boss_sheriff", "boss_widow", "boss_final", "rest", "ending"]

var rate: int
var n: int
var d: PackedFloat32Array
var _rng := RandomNumberGenerator.new()


func _init(seconds: float, sample_rate: int = 22050, seed_value: int = 1234) -> void:
	rate = sample_rate
	n = int(seconds * rate)
	d = PackedFloat32Array()
	d.resize(n)
	_rng.seed = seed_value


# ---------------------------------------------------------------- primitivas
## Tono con barrido de frecuencia f0->f1. wave: 0 seno, 1 cuadrada, 2 sierra, 3 triángulo.
func tone(t0: float, dur: float, f0: float, f1: float, amp: float, wave: int = 0, atk: float = 0.004, decay: float = 3.0, vib: float = 0.0, vib_hz: float = 5.5) -> void:
	var i0 := int(t0 * rate)
	var cnt := int(dur * rate)
	var ph := 0.0
	var atk_n := maxf(1.0, atk * rate)
	for k in cnt:
		var i := i0 + k
		if i >= n:
			break
		if i < 0:
			continue
		var u := float(k) / cnt
		var f := lerpf(f0, f1, u)
		if vib > 0.0:
			f *= 1.0 + vib * sin(TAU * vib_hz * float(k) / rate)
		ph += f / rate
		var p := ph - floorf(ph)
		var w := 0.0
		match wave:
			0: w = sin(TAU * p)
			1: w = 1.0 if p < 0.5 else -1.0
			2: w = 2.0 * p - 1.0
			_: w = 4.0 * absf(p - 0.5) - 1.0
		d[i] += w * amp * minf(1.0, k / atk_n) * exp(-decay * u) * minf(1.0, (1.0 - u) * 25.0)


## Ruido filtrado. lp0->lp1: coeficiente paso-bajo (1 = ruido blanco, 0.02 = grave). hp: paso-alto (0 = sin filtro).
func noise(t0: float, dur: float, amp: float, lp0: float = 1.0, decay: float = 4.0, atk: float = 0.002, hp: float = 0.0, lp1: float = -1.0) -> void:
	var i0 := int(t0 * rate)
	var cnt := int(dur * rate)
	var y := 0.0
	var lo := 0.0
	var atk_n := maxf(1.0, atk * rate)
	if lp1 < 0.0:
		lp1 = lp0
	for k in cnt:
		var i := i0 + k
		if i >= n:
			break
		if i < 0:
			continue
		var u := float(k) / cnt
		y += lerpf(lp0, lp1, u) * (_rng.randf_range(-1.0, 1.0) - y)
		var o := y
		if hp > 0.0:
			lo += hp * (y - lo)
			o = y - lo
		d[i] += o * amp * minf(1.0, k / atk_n) * exp(-decay * u) * minf(1.0, (1.0 - u) * 25.0)


## Cuerda pulsada (Karplus-Strong): guitarra / banjo / campana grave.
func pluck(t0: float, freq: float, dur: float, amp: float, damp: float = 0.995) -> void:
	var size := maxi(2, int(rate / freq))
	var buf := PackedFloat32Array()
	buf.resize(size)
	var prev := 0.0
	for j in size:
		prev += 0.6 * (_rng.randf_range(-1.0, 1.0) - prev)
		buf[j] = prev * 1.6
	var i0 := int(t0 * rate)
	var cnt := int(dur * rate)
	var idx := 0
	for k in cnt:
		var i := i0 + k
		if i >= n:
			break
		var nxt := (idx + 1) % size
		var o := buf[idx]
		buf[idx] = damp * 0.5 * (o + buf[nxt])
		idx = nxt
		d[i] += o * amp * minf(1.0, (1.0 - float(k) / cnt) * 12.0)


## Pliega la cola (lo que sobrepasa main_n) sobre el principio para que el bucle suene continuo.
func fold_tail(main_n: int) -> void:
	for i in range(main_n, n):
		d[i - main_n] += d[i]
	d.resize(main_n)
	n = main_n


func to_wav(loop: bool = false, peak_limit: float = 0.95) -> AudioStreamWAV:
	var peak := 0.0001
	for i in n:
		peak = maxf(peak, absf(d[i]))
	var g := 1.0 if peak <= peak_limit else peak_limit / peak
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(d[i] * g, -1.0, 1.0) * 32760.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


static func midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


# ---------------------------------------------------------------- efectos
static func build_sfx(sfx_name: String) -> AudioStreamWAV:
	var s: AudioSynth
	match sfx_name:
		"gunshot":
			s = AudioSynth.new(0.7)
			s.noise(0, 0.03, 1.0, 1.0, 3.0)
			s.noise(0, 0.35, 0.9, 0.5, 6.0, 0.001, 0.0, 0.08)
			s.tone(0, 0.18, 190, 45, 0.9, 0, 0.001, 5.0)
			s.noise(0.06, 0.6, 0.22, 0.07, 4.0, 0.05)
		"gunshot_enemy":
			s = AudioSynth.new(0.6)
			s.noise(0, 0.03, 0.8, 1.0, 3.0)
			s.noise(0, 0.3, 0.7, 0.3, 6.0, 0.001, 0.0, 0.06)
			s.tone(0, 0.15, 140, 40, 0.7, 0, 0.001, 5.0)
		"reload":
			s = AudioSynth.new(1.0)
			for t: float in [0.0, 0.2, 0.3, 0.4, 0.5, 0.78]:
				s._click(t, 0.5)
			s.tone(0.78, 0.15, 1400, 1100, 0.2, 0, 0.001, 6.0)
		"empty_click":
			s = AudioSynth.new(0.15)
			s._click(0.0, 0.7)
		"ricochet":
			s = AudioSynth.new(0.5)
			s.tone(0, 0.4, 2800, 900, 0.5, 3, 0.001, 5.0)
			s.noise(0, 0.08, 0.3, 1.0, 5.0, 0.001, 0.3)
		"slash":
			s = AudioSynth.new(0.3)
			s.noise(0, 0.25, 0.7, 0.1, 3.0, 0.07, 0.05, 0.8)
		"slash_heavy":
			s = AudioSynth.new(0.5)
			s.noise(0, 0.4, 0.9, 0.06, 2.5, 0.12, 0.03, 0.6)
			s.tone(0.1, 0.3, 120, 60, 0.4, 0, 0.02, 4.0)
		"hit_flesh":
			s = AudioSynth.new(0.3)
			s.noise(0, 0.2, 1.0, 0.18, 7.0)
			s.tone(0, 0.15, 130, 55, 0.8, 0, 0.001, 6.0)
		"hit_metal":
			s = AudioSynth.new(0.6)
			s._click(0.0, 0.8)
			for f: float in [1250.0, 1870.0, 2790.0]:
				s.tone(0, 0.5, f, f * 0.99, 0.3, 0, 0.001, 6.0)
		"player_hurt":
			s = AudioSynth.new(0.4)
			s.tone(0, 0.3, 240, 110, 0.5, 2, 0.005, 3.5, 0.02, 30)
			s.noise(0, 0.2, 0.4, 0.3, 6.0)
		"player_death":
			s = AudioSynth.new(1.8)
			s.tone(0, 1.4, 210, 35, 0.5, 2, 0.01, 2.0, 0.03, 6)
			s.noise(0, 1.0, 0.3, 0.1, 3.0)
			s.tone(0.1, 1.6, 55, 30, 0.7, 0, 0.01, 2.5)
		"dodge":
			s = AudioSynth.new(0.35)
			s.noise(0, 0.28, 0.45, 0.2, 3.0, 0.06, 0.08, 0.6)
		"footstep":
			s = AudioSynth.new(0.15)
			s.noise(0, 0.1, 0.5, 0.14, 7.0)
			s.noise(0, 0.03, 0.2, 0.6, 5.0, 0.001, 0.2)
		"parry":
			s = AudioSynth.new(0.8)
			s._click(0.0, 1.0)
			for f: float in [1500.0, 2250.0, 3400.0, 880.0]:
				s.tone(0, 0.7, f, f, 0.28, 0, 0.001, 5.0)
		"critical":
			s = AudioSynth.new(0.5)
			s.tone(0, 0.15, 1200, 2600, 0.4, 0, 0.001, 3.0)
			s.tone(0, 0.2, 140, 50, 0.7, 0, 0.001, 5.0)
			s.tone(0.05, 0.4, 3200, 3200, 0.25, 0, 0.001, 5.0)
			s.noise(0, 0.15, 0.5, 0.2, 6.0)
		"drink":
			s = AudioSynth.new(0.9)
			for t: float in [0.0, 0.22, 0.44]:
				s.tone(t, 0.14, 320, 180, 0.5, 0, 0.02, 3.0)
				s.noise(t, 0.12, 0.25, 0.1, 3.0, 0.02)
			s.tone(0.7, 0.15, 500, 400, 0.15, 0, 0.01, 4.0)
		"explosion":
			s = AudioSynth.new(2.2)
			s.noise(0, 0.05, 1.0, 1.0, 3.0)
			s.noise(0, 2.0, 0.95, 0.25, 2.8, 0.002, 0.0, 0.015)
			s.tone(0, 1.4, 70, 25, 0.9, 0, 0.002, 2.5)
		"fuse":
			s = AudioSynth.new(1.4)
			s.noise(0, 1.3, 0.28, 1.0, 0.5, 0.05, 0.5)
			for j in 22:
				s.noise(s._rng.randf() * 1.3, 0.012, 0.35, 1.0, 2.0)
		"dynamite_throw":
			s = AudioSynth.new(0.35)
			s.noise(0, 0.3, 0.4, 0.15, 3.0, 0.08, 0.05, 0.5)
		"teeth_pickup":
			s = AudioSynth.new(0.5)
			for j in 4:
				s.tone(0.05 * j, 0.25, 1600 + j * 380, 1600 + j * 380, 0.28, 0, 0.001, 5.0)
				s._click(0.05 * j, 0.3)
		"pickup":
			s = AudioSynth.new(0.3)
			s.tone(0, 0.1, 880, 880, 0.35, 3, 0.002, 3.0)
			s.tone(0.08, 0.2, 1320, 1320, 0.35, 3, 0.002, 4.0)
		"campfire_light":
			s = AudioSynth.new(1.2)
			s.noise(0, 1.0, 0.6, 0.05, 1.5, 0.25, 0.0, 0.5)
			for j in 14:
				s.noise(s._rng.randf() * 1.0, 0.015, 0.3, 1.0, 2.0)
		"campfire_rest":
			s = AudioSynth.new(2.2)
			for j in 4:
				s.pluck(0.12 * j, [220.0, 277.2, 329.6, 440.0][j], 1.8, 0.4, 0.997)
			s.tone(0.5, 1.6, 880, 880, 0.12, 0, 0.05, 3.0)
		"ui_move":
			s = AudioSynth.new(0.08)
			s.tone(0, 0.06, 760, 700, 0.3, 3, 0.001, 4.0)
		"ui_select":
			s = AudioSynth.new(0.25)
			s.tone(0, 0.08, 500, 500, 0.35, 3, 0.001, 3.0)
			s.tone(0.07, 0.16, 760, 760, 0.35, 3, 0.001, 4.0)
			s._click(0, 0.3)
		"ui_back":
			s = AudioSynth.new(0.2)
			s.tone(0, 0.08, 560, 560, 0.3, 3, 0.001, 3.0)
			s.tone(0.07, 0.12, 340, 340, 0.3, 3, 0.001, 4.0)
		"level_up":
			s = AudioSynth.new(1.6)
			for j in 4:
				var f := midi_hz([67, 71, 74, 79][j])
				s.tone(0.12 * j, 0.9, f, f, 0.3, 3, 0.003, 3.0)
				s.pluck(0.12 * j, f, 1.0, 0.25)
			s.tone(0.5, 1.0, 3000, 3000, 0.08, 0, 0.1, 3.0, 0.01, 8)
		"deadeye_on":
			s = AudioSynth.new(1.0)
			s.tone(0, 0.7, 900, 90, 0.5, 0, 0.001, 3.0)
			for t: float in [0.1, 0.4, 0.7]:
				s.tone(t, 0.2, 60, 45, 0.8, 0, 0.001, 5.0)
			s.noise(0, 0.5, 0.3, 0.1, 3.0, 0.1)
		"deadeye_mark":
			s = AudioSynth.new(0.3)
			s._click(0, 0.7)
			s.tone(0, 0.25, 1500, 1800, 0.3, 0, 0.001, 5.0)
		"deadeye_off":
			s = AudioSynth.new(0.7)
			s.tone(0, 0.5, 90, 900, 0.4, 0, 0.001, 3.0)
			s.noise(0, 0.4, 0.3, 0.2, 3.0, 0.05, 0.05, 0.8)
		"horse_whistle":
			s = AudioSynth.new(0.9)
			s.tone(0, 0.7, 1300, 2400, 0.4, 0, 0.05, 1.5, 0.01, 7)
			s.tone(0.35, 0.5, 2400, 1700, 0.3, 0, 0.02, 2.0, 0.01, 7)
		"horse_gallop":
			s = AudioSynth.new(1.2)
			for j in 4:
				var base := 0.3 * j
				for t: float in [0.0, 0.08, 0.16]:
					s.noise(base + t, 0.07, 0.6, 0.1, 6.0)
					s.tone(base + t, 0.06, 90, 60, 0.4, 0, 0.001, 6.0)
		"horse_neigh":
			s = AudioSynth.new(1.2)
			s.tone(0, 1.0, 550, 1000, 0.35, 2, 0.05, 1.5, 0.04, 14)
			s.tone(0.5, 0.7, 1000, 420, 0.3, 2, 0.01, 2.0, 0.04, 14)
			s.noise(0, 1.0, 0.15, 0.3, 1.5, 0.05)
		"ghoul_growl":
			s = AudioSynth.new(1.0)
			s.tone(0, 0.9, 75, 48, 0.6, 2, 0.05, 1.5, 0.06, 18)
			s.noise(0, 0.8, 0.3, 0.12, 1.5, 0.1)
		"coyote_howl":
			s = AudioSynth.new(1.8)
			s.tone(0, 1.6, 500, 900, 0.4, 0, 0.2, 1.2, 0.015, 6)
			s.tone(0.8, 0.9, 900, 650, 0.35, 0, 0.01, 2.0, 0.02, 6)
			s.tone(0, 1.6, 1000, 1800, 0.1, 0, 0.2, 1.2, 0.015, 6)
		"vulture_screech":
			s = AudioSynth.new(0.8)
			s.tone(0, 0.6, 1800, 2700, 0.4, 2, 0.02, 2.0, 0.05, 25)
			s.tone(0.3, 0.4, 2700, 1500, 0.3, 2, 0.01, 3.0, 0.05, 25)
			s.noise(0, 0.5, 0.2, 0.8, 2.0, 0.02, 0.3)
		"cactus_rustle":
			s = AudioSynth.new(0.7)
			for j in 5:
				s.noise(0.1 * j, 0.1, 0.3, 0.7, 3.0, 0.02, 0.3)
		"boss_roar":
			s = AudioSynth.new(2.2)
			s.tone(0, 2.0, 62, 33, 0.7, 2, 0.1, 1.2, 0.05, 12)
			s.noise(0, 1.8, 0.5, 0.1, 1.5, 0.15)
			s.tone(0, 2.0, 124, 66, 0.25, 2, 0.1, 1.5, 0.06, 15)
		"sheriff_count":
			s = AudioSynth.new(0.7)
			s.tone(0, 0.5, 280, 270, 0.5, 0, 0.002, 4.0)
			s.tone(0, 0.5, 700, 690, 0.25, 0, 0.002, 5.0)
			s._click(0, 0.6)
		"train_whistle":
			s = AudioSynth.new(2.0)
			for f: float in [440.0, 554.0]:
				s.tone(0, 1.8, f, f * 0.97, 0.3, 3, 0.05, 1.2, 0.008, 6)
				s.tone(0, 1.8, f * 2, f * 1.94, 0.08, 0, 0.05, 1.2)
			s.noise(0, 1.8, 0.15, 0.7, 1.2, 0.05, 0.3)
		"train_steam":
			s = AudioSynth.new(1.4)
			s.noise(0, 1.3, 0.5, 0.9, 2.0, 0.05, 0.4)
		"bell":
			s = AudioSynth.new(2.5)
			s._bell(0, 440.0, 2.3, 0.5)
		"thunder":
			s = AudioSynth.new(3.0)
			s.noise(0, 2.8, 0.9, 0.06, 1.5, 0.1, 0.0, 0.015)
			for j in 6:
				s.noise(0.3 + s._rng.randf() * 1.6, 0.5, 0.5, 0.05, 3.0)
		"dust_wall":
			s = AudioSynth.new(1.8)
			s.noise(0, 1.6, 0.7, 0.12, 2.0, 0.5, 0.0, 0.5)
			s.tone(0, 1.5, 50, 80, 0.3, 0, 0.4, 2.0)
		"door_open":
			s = AudioSynth.new(1.0)
			s.tone(0, 0.8, 180, 420, 0.3, 2, 0.1, 2.0, 0.08, 9)
			s.noise(0, 0.8, 0.25, 0.2, 2.0, 0.1)
		"grave_whisper":
			s = AudioSynth.new(1.8)
			for j in 6:
				var t := 0.25 * j
				s.noise(t, 0.3, 0.3, 0.5, 2.0, 0.1, 0.25)
		"preacher_chant":
			s = AudioSynth.new(2.5)
			for f: float in [110.0, 165.0, 220.0, 330.0]:
				s.tone(0, 2.3, f, f * 0.98, 0.22, 3, 0.4, 0.8, 0.012, 5)
		"bison_roar":
			s = AudioSynth.new(2.0)
			s.tone(0, 1.8, 45, 75, 0.8, 2, 0.1, 1.0, 0.07, 10)
			s.tone(0.8, 1.0, 75, 38, 0.6, 2, 0.01, 2.0, 0.07, 10)
			s.noise(0, 1.8, 0.4, 0.08, 1.5, 0.1)
		"stampede":
			s = AudioSynth.new(3.5)
			for j in 90:
				var t := s._rng.randf() * 3.2
				var a := 0.25 + 0.5 * sin(PI * t / 3.2)
				s.noise(t, 0.09, a, 0.08, 6.0)
				s.tone(t, 0.08, 70, 40, a * 0.6, 0, 0.001, 6.0)
		"sun_beam":
			s = AudioSynth.new(2.0)
			s.tone(0, 1.8, 300, 1300, 0.3, 0, 0.5, 1.0, 0.01, 9)
			s.tone(0, 1.8, 90, 120, 0.3, 2, 0.5, 1.0)
			s.noise(0, 1.8, 0.3, 0.9, 1.0, 0.5, 0.4)
		"victory":
			s = AudioSynth.new(3.0)
			for j in 5:
				var f := midi_hz([60, 64, 67, 72, 76][j])
				s.tone(0.22 * j, 1.8 - 0.1 * j, f, f, 0.22, 3, 0.01, 2.2)
				s.pluck(0.22 * j, f, 1.4, 0.3)
		"bell_toll":
			s = AudioSynth.new(4.0)
			s._bell(0, 196.0, 3.8, 0.7)
		_:
			return null
	return s.to_wav()


func _click(t: float, amp: float) -> void:
	noise(t, 0.02, amp, 0.9, 5.0, 0.0005, 0.25)
	tone(t, 0.03, 2400, 1700, amp * 0.3, 0, 0.0005, 6.0)


func _bell(t: float, f: float, dur: float, amp: float) -> void:
	for pair: Array in [[1.0, 1.0], [2.0, 0.6], [2.76, 0.5], [5.4, 0.25]]:
		tone(t, dur, f * float(pair[0]), f * float(pair[0]), amp * float(pair[1]) * 0.5, 0, 0.002, 3.0 + float(pair[0]) * 0.5)
	noise(t, 0.02, 0.4, 1.0, 4.0)


# ---------------------------------------------------------------- música
## Configuración por pista: raíz MIDI, bpm, compases, progresión (semitonos), estilo de guitarra, etc.
const MUSIC_CFG: Dictionary = {
	"title": {"root": 45, "bpm": 66, "bars": 8, "prog": [0, 8, 5, 7, 0, 8, 10, 7], "guitar": 1, "bass": true, "whistle": true, "drone": 0.1, "wind": 0.05, "drums": 0},
	"gallows": {"root": 40, "bpm": 50, "bars": 4, "prog": [0, 0, 8, 7], "guitar": 0, "bass": false, "whistle": false, "drone": 0.25, "wind": 0.12, "drums": 0, "bell": true},
	"town": {"root": 45, "bpm": 92, "bars": 8, "prog": [0, 5, 0, 7, 0, 5, 7, 0], "guitar": 2, "bass": true, "whistle": false, "drone": 0.0, "wind": 0.02, "drums": 1},
	"canyon": {"root": 43, "bpm": 84, "bars": 8, "prog": [0, 0, 1, 0, 0, 8, 7, 1], "guitar": 1, "bass": true, "whistle": true, "drone": 0.1, "wind": 0.06, "drums": 2},
	"mesa": {"root": 38, "bpm": 56, "bars": 4, "prog": [0, 1, 0, 6], "guitar": 0, "bass": true, "whistle": false, "drone": 0.3, "wind": 0.1, "drums": 0, "bell": true},
	"boss_sheriff": {"root": 45, "bpm": 118, "bars": 8, "prog": [0, 0, 1, 0, 5, 5, 7, 1], "guitar": 2, "bass": true, "whistle": false, "drone": 0.05, "wind": 0.0, "drums": 3},
	"boss_widow": {"root": 41, "bpm": 132, "bars": 8, "prog": [0, 1, 0, 1, 6, 5, 1, 0], "guitar": 1, "bass": true, "whistle": false, "drone": 0.15, "wind": 0.0, "drums": 3},
	"boss_final": {"root": 38, "bpm": 144, "bars": 8, "prog": [0, 1, 0, 6, 0, 1, 7, 6], "guitar": 2, "bass": true, "whistle": false, "drone": 0.25, "wind": 0.0, "drums": 3, "bell": true},
	"rest": {"root": 45, "bpm": 60, "bars": 4, "prog": [0, 8, 5, 7], "guitar": 1, "bass": false, "whistle": false, "drone": 0.05, "wind": 0.03, "drums": 0},
	"ending": {"root": 45, "bpm": 58, "bars": 8, "prog": [0, 8, 5, 7, 0, 8, 10, 0], "guitar": 1, "bass": true, "whistle": true, "drone": 0.08, "wind": 0.03, "drums": 0},
}
const MAJOR_CHORDS: Array[int] = [3, 8, 10, 1, 6]


static func build_music(track: String) -> AudioStreamWAV:
	if not MUSIC_CFG.has(track):
		return null
	var c: Dictionary = MUSIC_CFG[track]
	var bpm: float = float(c["bpm"])
	var beat := 60.0 / bpm
	var bars: int = int(c["bars"])
	var main_len := bars * 4.0 * beat
	var s := AudioSynth.new(main_len + 3.0, 16000, track.hash())
	var main_n := int(main_len * s.rate)
	var prog: Array = c["prog"]
	var root: int = int(c["root"])
	var guitar: int = int(c["guitar"])
	var drums: int = int(c["drums"])
	# Pistas de fondo: bordón y viento
	var drone: float = float(c["drone"])
	if drone > 0.0:
		var rf := midi_hz(root)
		s.tone(0, main_len, rf, rf, drone, 3, 0.5, 0.0)
		s.tone(0, main_len, rf * 1.503, rf * 1.503, drone * 0.5, 0, 0.5, 0.0, 0.004, 0.3)
		s.tone(0, main_len, rf * 2.003, rf * 2.003, drone * 0.4, 2, 0.5, 0.0, 0.003, 0.2)
	var wind: float = float(c["wind"])
	if wind > 0.0:
		s.noise(0, main_len, wind, 0.03, 0.0, 0.5, 0.0, 0.08)
	for bar in bars:
		var cr: int = int(prog[bar % prog.size()])
		var major := MAJOR_CHORDS.has(cr)
		var chord: Array[float] = [
			midi_hz(root + 12 + cr), midi_hz(root + 12 + cr + (4 if major else 3)),
			midi_hz(root + 12 + cr + 7), midi_hz(root + 24 + cr),
		]
		var t0 := bar * 4.0 * beat
		if guitar == 1:
			var pat: Array[int] = [0, 2, 1, 3, 2, 1, 3, 1]
			for st in 8:
				s.pluck(t0 + st * beat * 0.5, chord[pat[st]], 0.9, 0.22, 0.994)
		elif guitar == 2:
			for hit: float in [0.0, 1.5, 2.0, 3.0]:
				for j in 3:
					s.pluck(t0 + hit * beat + j * 0.018, chord[j], 0.8, 0.2, 0.993)
		if bool(c["bass"]):
			var bf := midi_hz(root - 12 + cr)
			s.pluck(t0, bf, beat * 1.8, 0.5, 0.997)
			s.pluck(t0 + 2.0 * beat, bf * (1.5 if drums >= 3 else 1.0), beat * 1.8, 0.4, 0.997)
		if c.has("bell") and bar % 2 == 0:
			s._bell(t0, midi_hz(root + 12 + cr), 2.4, 0.18)
		for b in 4:
			var tb := t0 + b * beat
			if drums >= 1 and (b == 0 or b == 2 or drums >= 3):
				s.tone(tb, 0.18, 110, 42, 0.6, 0, 0.001, 5.0)
			if drums >= 1 and (b == 1 or b == 3):
				s.noise(tb, 0.14, 0.28, 0.7, 5.0, 0.001, 0.1)
			if drums >= 2:
				s.noise(tb + beat * 0.5, 0.04, 0.12, 1.0, 4.0, 0.001, 0.4)
	if bool(c["whistle"]):
		# Melodía silbada: pentatónica menor, notas largas con vibrato
		var pent: Array[int] = [0, 3, 5, 7, 10, 12, 15]
		var t := 0.0
		var cur := 3
		while t < main_len - beat * 2.0:
			if s._rng.randf() < 0.25:
				t += beat * 2.0
				continue
			cur = clampi(cur + s._rng.randi_range(-2, 2), 0, pent.size() - 1)
			var len_beats: float = [1.0, 2.0, 3.0][s._rng.randi_range(0, 2)]
			var f := midi_hz(root + 24 + pent[cur])
			s.tone(t, len_beats * beat * 0.95, f * 0.995, f, 0.2, 0, 0.08, 1.2, 0.012, 5.5)
			s.tone(t, len_beats * beat * 0.95, f * 2, f * 2, 0.03, 0, 0.08, 1.2, 0.012, 5.5)
			t += len_beats * beat
	s.fold_tail(main_n)
	return s.to_wav(true, 0.8)
