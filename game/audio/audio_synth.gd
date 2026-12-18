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
	"campfire_loop", "wind_town", "wind_canyon", "wind_mesa", "wind_gallows",
	"wind_gust", "rockfall", "impact_sand", "impact_wood", "impact_rock",
]
const MUSIC_NAMES: Array[String] = ["title", "gallows", "town", "canyon", "mesa", "boss_sheriff", "boss_widow", "boss_final", "rest", "ending",
	"boss_sheriff_p2", "boss_widow_p2", "boss_final_p2"]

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


## Whoosh con envolvente de campana y barrido de filtro (machete, esquiva).
func swoosh(t0: float, dur: float, amp: float, lp0: float, lp1: float, hp: float = 0.05, peak: float = 0.4) -> void:
	var i0 := int(t0 * rate)
	var cnt := int(dur * rate)
	var y := 0.0
	var y2 := 0.0
	var lo := 0.0
	var ex := log(0.5) / log(peak)
	for k in cnt:
		var i := i0 + k
		if i >= n:
			break
		var u := float(k) / cnt
		var e := pow(sin(PI * pow(u, ex)), 1.6)
		var c := lerpf(lp0, lp1, u)
		y += c * (_rng.randf_range(-1.0, 1.0) - y)
		y2 += c * (y - y2)
		lo += hp * (y2 - lo)
		d[i] += (y2 - lo) * amp * e * 2.2


## Eco con filtro paso-bajo (cola de un disparo, trueno, explosión).
func echo(delays: Array, gains: Array, lp: float = 0.3) -> void:
	var src := d.duplicate()
	var y := 0.0
	for i in n:
		y += lp * (src[i] - y)
		src[i] = y
	for j in delays.size():
		var off := int(float(delays[j]) * rate)
		var g := float(gains[j])
		for i in range(0, n - off):
			d[i + off] += src[i] * g


## Bucle sin costuras por fundido cruzado de potencia constante (ambientes de ruido).
func loop_xfade(main_n: int) -> void:
	var l := n - main_n
	for i in l:
		var a := float(i) / l * PI * 0.5
		d[i] = d[i] * sin(a) + d[main_n + i] * cos(a)
	d.resize(main_n)
	n = main_n


## Viento periódico: ruido de dos polos con ráfagas y un silbido resonante.
func wind(amp: float, lp: float, gusts: int, whistle_hz: float, whistle_amp: float, main_n: int) -> void:
	var y := 0.0
	var y2 := 0.0
	var dur := float(main_n) / rate
	var f0 := roundf(whistle_hz * dur) / dur
	for i in n:
		var t := float(i) / rate
		var u := float(i) / main_n
		y += lp * (_rng.randf_range(-1.0, 1.0) - y)
		y2 += lp * (y - y2)
		var g := 0.55 + 0.45 * sin(TAU * gusts * u + 1.3)
		g *= 0.75 + 0.25 * sin(TAU * (gusts * 2 + 1) * u)
		var v := y2 * amp * g * 4.0
		if whistle_amp > 0.0:
			var ph := TAU * f0 * t + 3.0 * sin(TAU * (gusts + 1) * u)
			v += sin(ph) * whistle_amp * g * g
		d[i] += v


## Lengüeta tipo armónica: cuadrada suavizada, vibrato tardío, aliento.
func harmonica(t0: float, dur: float, f: float, amp: float) -> void:
	var i0 := int(t0 * rate)
	var cnt := int(dur * rate)
	var ph := 0.0
	var lo := 0.0
	for k in cnt:
		var i := i0 + k
		if i >= n:
			break
		var t := float(k) / rate
		var vib := 0.012 * minf(1.0, maxf(0.0, t - 0.12) * 4.0) * sin(TAU * 5.4 * t)
		ph += f * (1.0 + vib) / rate
		var w := tanh(3.0 * sin(TAU * ph)) * 0.6 + 0.25 * sin(TAU * ph * 2.0) + 0.08 * sin(TAU * ph * 3.0)
		w += _rng.randf_range(-1.0, 1.0) * 0.05
		lo += 0.55 * (w - lo)
		var e := minf(1.0, t / 0.03) * (0.75 + 0.25 * exp(-t * 3.0)) * minf(1.0, (dur - t) * 14.0)
		d[i] += lo * amp * e


## Órgano de iglesia: armónicos sumados, ataque lento y trémolo.
func organ(t0: float, dur: float, f: float, amp: float, atk: float = 0.18) -> void:
	var i0 := int(t0 * rate)
	var cnt := int(dur * rate)
	var p := 0.0
	for k in cnt:
		var i := i0 + k
		if i >= n:
			break
		var t := float(k) / rate
		p += f / rate
		var w := sin(TAU * p) + 0.6 * sin(TAU * p * 2.0) + 0.4 * sin(TAU * p * 3.0) + 0.25 * sin(TAU * p * 4.0) + 0.12 * sin(TAU * p * 6.0)
		var e := minf(1.0, t / atk) * minf(1.0, (dur - t) * 5.0) * (0.9 + 0.1 * sin(TAU * 5.0 * t))
		d[i] += w * amp * e * 0.45


func timpani(t0: float, f: float, amp: float) -> void:
	tone(t0, 0.7, f * 1.35, f, amp, 0, 0.001, 4.2)
	tone(t0, 0.35, f * 2.1, f * 1.6, amp * 0.3, 0, 0.001, 7.0)
	noise(t0, 0.06, amp * 0.5, 0.15, 6.0, 0.001)


func snare(t0: float, amp: float) -> void:
	noise(t0, 0.14, amp, 0.8, 5.0, 0.001, 0.12)
	tone(t0, 0.08, 220, 160, amp * 0.5, 0, 0.001, 6.0)


func whistle(t0: float, dur: float, f: float, amp: float) -> void:
	tone(t0, dur, f * 0.995, f, amp, 0, 0.08, 1.2, 0.012, 5.5)
	tone(t0, dur, f * 2.0, f * 2.0, amp * 0.15, 0, 0.08, 1.2, 0.012, 5.5)
	noise(t0, dur, amp * 0.08, 0.9, 1.5, 0.08, 0.5)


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
			s = AudioSynth.new(1.6)
			s.noise(0, 0.012, 1.0, 1.0, 3.0, 0.0003, 0.25)
			s.noise(0, 0.22, 0.9, 0.7, 6.0, 0.0005, 0.0, 0.06)
			s.tone(0, 0.25, 210, 42, 0.9, 0, 0.0008, 4.5)
			s.tone(0, 0.3, 75, 34, 0.6, 0, 0.001, 4.0)
			s.noise(0.01, 0.9, 0.3, 0.05, 3.5, 0.03)
			s.echo([0.11, 0.24, 0.41, 0.62], [0.42, 0.26, 0.15, 0.08], 0.14)
		"gunshot_enemy":
			s = AudioSynth.new(1.3)
			s.noise(0, 0.01, 0.8, 1.0, 3.0, 0.0003, 0.3)
			s.noise(0, 0.2, 0.7, 0.5, 6.0, 0.0005, 0.0, 0.07)
			s.tone(0, 0.2, 150, 48, 0.65, 0, 0.001, 5.0)
			s.noise(0.01, 0.7, 0.2, 0.06, 4.0, 0.03)
			s.echo([0.13, 0.29, 0.5], [0.35, 0.2, 0.1], 0.18)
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
			s = AudioSynth.new(0.4)
			s.swoosh(0, 0.26, 0.8, 0.07, 0.75, 0.06, 0.45)
			s.tone(0.05, 0.2, 3400, 5200, 0.05, 0, 0.02, 4.0)
		"slash_heavy":
			s = AudioSynth.new(0.6)
			s.swoosh(0, 0.42, 1.0, 0.05, 0.55, 0.04, 0.5)
			s.tone(0.12, 0.35, 130, 55, 0.4, 0, 0.03, 4.0)
			s.tone(0.1, 0.3, 2600, 4200, 0.05, 0, 0.03, 4.0)
		"hit_flesh":
			s = AudioSynth.new(0.45)
			s.noise(0, 0.025, 0.9, 1.0, 4.0, 0.0005, 0.2)
			s.noise(0, 0.22, 1.0, 0.16, 7.0, 0.001)
			s.tone(0, 0.18, 150, 50, 0.9, 0, 0.001, 6.0)
			s.noise(0.03, 0.2, 0.35, 0.35, 5.0, 0.01, 0.04)
			s.echo([0.05], [0.18], 0.2)
		"hit_metal":
			s = AudioSynth.new(0.6)
			s._click(0.0, 0.8)
			for f: float in [1250.0, 1870.0, 2790.0, 3720.0]:
				s.tone(0, 0.55, f, f * 0.99, 0.28, 0, 0.001, 6.0)
			s.noise(0, 0.05, 0.4, 1.0, 5.0, 0.0005, 0.3)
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
			s.swoosh(0, 0.3, 0.5, 0.1, 0.5, 0.05, 0.4)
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
			s.echo([0.18, 0.4, 0.75], [0.3, 0.18, 0.1], 0.08)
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
			s.echo([0.35, 0.8], [0.3, 0.18], 0.05)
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
		"wind_gust":
			s = AudioSynth.new(3.2, 22050, 31)
			s.swoosh(0, 3.0, 0.5, 0.01, 0.06, 0.02, 0.45)
			s.tone(0.4, 2.4, 420, 610, 0.04, 0, 0.8, 1.0, 0.03, 0.7)
		"rockfall":
			s = AudioSynth.new(2.4, 22050, 55)
			for j in 26:
				var tr: float = 0.1 + pow(s._rng.randf(), 1.5) * 1.7
				s.noise(tr, 0.05, 0.2 + s._rng.randf() * 0.4, 0.3, 6.0, 0.001, 0.05)
				s.tone(tr, 0.07, 300 + s._rng.randf() * 500.0, 120, 0.15, 0, 0.001, 6.0)
			s.noise(0.05, 2.0, 0.35, 0.04, 2.0, 0.2)
		"impact_sand":
			s = AudioSynth.new(0.35, 22050, 91)
			s.noise(0, 0.012, 0.6, 1.0, 3.0, 0.0003, 0.3)
			s.noise(0, 0.25, 0.7, 0.18, 6.0, 0.001, 0.02, 0.06)
			s.noise(0.01, 0.3, 0.2, 0.7, 4.0, 0.01, 0.4)
		"impact_wood":
			s = AudioSynth.new(0.4, 22050, 92)
			s._click(0.0, 0.8)
			s.tone(0, 0.16, 420, 360, 0.5, 3, 0.0005, 7.0)
			s.tone(0, 0.12, 760, 690, 0.3, 3, 0.0005, 8.0)
			s.noise(0, 0.1, 0.4, 0.35, 7.0, 0.0005, 0.08)
			for j in 4:
				s.noise(0.04 + j * 0.03 * s._rng.randf(), 0.01, 0.2, 0.9, 4.0, 0.0005, 0.3)
		"impact_rock":
			s = AudioSynth.new(0.6, 22050, 93)
			s._click(0.0, 1.0)
			s.noise(0, 0.08, 0.5, 0.8, 6.0, 0.0003, 0.3)
			s.tone(0.01, 0.45, 3100, 1300, 0.18, 3, 0.001, 4.5)
			s.noise(0.02, 0.3, 0.2, 0.15, 5.0, 0.01)
		"campfire_loop":
			s = AudioSynth.new(4.5, 22050, 77)
			var mn := int(4.0 * 22050)
			s.noise(0, 4.5, 0.3, 0.035, 0.0, 0.001)
			s.noise(0, 4.5, 0.05, 0.9, 0.0, 0.001, 0.5)
			for j in 70:
				var tp: float = s._rng.randf() * 4.5
				var a: float = 0.12 + pow(s._rng.randf(), 2.0) * 0.6
				s.noise(tp, 0.004 + s._rng.randf() * 0.02, a, 0.25 + s._rng.randf() * 0.7, 3.0, 0.0003, 0.2)
			for j in 5:
				var tc: float = s._rng.randf() * 4.0
				for q in 6:
					s.noise(tc + q * 0.025 * s._rng.randf(), 0.008, 0.25, 1.0, 3.0, 0.0003, 0.3)
			s.loop_xfade(mn)
			return s.to_wav(true, 0.6)
		"wind_town":
			return _wind_loop(0.05, 3, 380.0, 0.012, 0.6)
		"wind_canyon":
			return _wind_loop(0.07, 4, 520.0, 0.02, 0.7)
		"wind_mesa":
			return _wind_loop(0.04, 2, 300.0, 0.03, 0.85)
		"wind_gallows":
			return _wind_loop(0.05, 3, 230.0, 0.025, 0.8)
		_:
			return null
	return s.to_wav()


static func _wind_loop(lp: float, gusts: int, wh_hz: float, wh_amp: float, amp: float) -> AudioStreamWAV:
	var rt := 11025
	var main_n := rt * 8
	var s := AudioSynth.new(9.5, rt, int(wh_hz))
	s.wind(amp, lp * 2.0, gusts, wh_hz, wh_amp, main_n)
	s.loop_xfade(main_n)
	return s.to_wav(true, 0.5)


func _click(t: float, amp: float) -> void:
	noise(t, 0.02, amp, 0.9, 5.0, 0.0005, 0.25)
	tone(t, 0.03, 2400, 1700, amp * 0.3, 0, 0.0005, 6.0)


func _bell(t: float, f: float, dur: float, amp: float) -> void:
	for pair: Array in [[1.0, 1.0], [2.0, 0.6], [2.76, 0.5], [5.4, 0.25]]:
		tone(t, dur, f * float(pair[0]), f * float(pair[0]), amp * float(pair[1]) * 0.5, 0, 0.002, 3.0 + float(pair[0]) * 0.5)
	noise(t, 0.02, 0.4, 1.0, 4.0)


# ---------------------------------------------------------------- música
## Por pista: raíz MIDI, bpm, compases, progresión (semitonos sobre la raíz), guitarra (0 nada, 1 arpegio,
## 2 rasgueo, 3 "chug" de combate), batería (1 bombo+caja, 2 +charles, 3 timbales de jefe),
## perc (1 bloque de madera "cascos de caballo", 2 maraca + tambor de marco), lead (whistle / harm / organ),
## counter (contramelodía en la 2ª mitad: whistle / harm), walk (bajo caminante), pad de órgano,
## campana, bordón, viento. Las pistas "<jefe>_p2" son la misma pista + capas de furia (ver _phase2_layers).
const MUSIC_CFG: Dictionary = {
	"title": {"root": 45, "bpm": 66, "bars": 8, "prog": [0, 8, 5, 7, 0, 8, 10, 7], "guitar": 1, "bass": true, "lead": "whistle", "counter": "harm", "drone": 0.1, "wind": 0.05, "drums": 0, "organ": 0.04, "bell": true},
	"gallows": {"root": 40, "bpm": 50, "bars": 4, "prog": [0, 0, 8, 7], "guitar": 0, "bass": false, "lead": "whistle", "lead_oct": 12, "drone": 0.25, "wind": 0.12, "drums": 0, "bell": true, "organ": 0.08},
	"town": {"root": 45, "bpm": 96, "bars": 8, "prog": [0, 5, 0, 7, 0, 5, 7, 0], "guitar": 2, "bass": true, "walk": true, "lead": "harm", "counter": "whistle", "drone": 0.0, "wind": 0.02, "drums": 1, "perc": 1},
	"canyon": {"root": 43, "bpm": 84, "bars": 8, "prog": [0, 0, 1, 0, 0, 8, 7, 1], "guitar": 1, "bass": true, "lead": "harm", "counter": "whistle", "drone": 0.1, "wind": 0.06, "drums": 2, "perc": 2},
	"mesa": {"root": 38, "bpm": 56, "bars": 4, "prog": [0, 1, 0, 6], "guitar": 0, "bass": true, "lead": "whistle", "lead_oct": 12, "counter": "harm", "drone": 0.3, "wind": 0.1, "drums": 0, "bell": true, "organ": 0.05},
	"boss_sheriff": {"root": 45, "bpm": 118, "bars": 8, "prog": [0, 0, 1, 0, 5, 5, 7, 1], "guitar": 3, "bass": true, "lead": "harm", "counter": "whistle", "drone": 0.05, "wind": 0.0, "drums": 3, "perc": 2},
	"boss_widow": {"root": 41, "bpm": 132, "bars": 8, "prog": [0, 1, 0, 1, 6, 5, 1, 0], "guitar": 1, "bass": true, "lead": "whistle", "lead_oct": 36, "counter": "harm", "drone": 0.15, "wind": 0.0, "drums": 3, "perc": 1},
	"boss_final": {"root": 38, "bpm": 144, "bars": 8, "prog": [0, 1, 0, 6, 0, 1, 7, 6], "guitar": 3, "bass": true, "lead": "organ", "counter": "whistle", "drone": 0.15, "wind": 0.0, "drums": 3, "bell": true, "organ": 0.16},
	"rest": {"root": 45, "bpm": 60, "bars": 4, "prog": [0, 8, 5, 7], "guitar": 1, "bass": false, "lead": "whistle", "counter": "harm", "drone": 0.05, "wind": 0.03, "drums": 0},
	"ending": {"root": 45, "bpm": 58, "bars": 8, "prog": [0, 8, 5, 7, 0, 8, 10, 0], "guitar": 1, "bass": true, "lead": "whistle", "counter": "harm", "drone": 0.08, "wind": 0.03, "drums": 0, "organ": 0.05, "bell": true},
}
## Melodías: [semitonos sobre raíz+oct, duración en pulsos]; -99 = silencio. Se repiten cíclicamente.
const MELODIES: Dictionary = {
	"title": [[0, 2], [3, 1], [7, 1], [5, 2], [3, 1], [0, 1], [7, 2], [5, 1], [3, 1], [7, 3], [-99, 1], [12, 2], [10, 1], [7, 1], [5, 2], [7, 1], [5, 1], [10, 2], [7, 1], [5, 1], [3, 2], [0, 2]],
	"gallows": [[7, 3], [-99, 1], [5, 2], [3, 2], [-99, 2], [0, 4], [-99, 2]],
	"town": [[7, 0.5], [10, 0.5], [12, 1], [10, 0.5], [7, 0.5], [5, 1], [7, 1], [3, 1], [0, 2], [-99, 2], [0, 0.5], [3, 0.5], [5, 1], [7, 1], [10, 1], [12, 2], [10, 1], [7, 1], [5, 1], [3, 1], [0, 2], [-99, 2]],
	"canyon": [[0, 1], [3, 1], [5, 2], [7, 1], [5, 1], [3, 1], [0, 1], [-99, 2], [0, 1], [3, 1], [5, 1], [7, 1], [10, 2], [7, 2], [12, 1], [10, 1], [7, 1], [5, 1], [3, 2], [0, 2], [-99, 2]],
	"mesa": [[3, 4], [-99, 2], [5, 2], [7, 3], [-99, 1], [6, 2], [3, 4], [-99, 2]],
	"boss_sheriff": [[0, 0.5], [0, 0.5], [3, 1], [0, 0.5], [5, 0.5], [3, 1], [-99, 1], [7, 1], [5, 0.5], [3, 0.5], [0, 2], [10, 0.5], [10, 0.5], [12, 1], [10, 0.5], [7, 0.5], [5, 1], [3, 1], [5, 1], [0, 2]],
	"boss_widow": [[12, 2], [11, 1], [7, 1], [6, 2], [3, 2], [-99, 1], [7, 1], [6, 1], [3, 1], [1, 2], [0, 2], [3, 1], [6, 1]],
	"boss_final": [[0, 2], [1, 1], [0, 1], [7, 3], [6, 1], [3, 2], [5, 2], [3, 1], [1, 1], [0, 4], [12, 2], [11, 1], [7, 1], [6, 2], [3, 2], [0, 4]],
	"rest": [[7, 2], [-99, 1], [5, 1], [3, 2], [0, 2], [-99, 2], [3, 2], [5, 2], [0, 4]],
	"ending": [[12, 3], [10, 1], [7, 2], [5, 2], [7, 2], [3, 2], [0, 4], [-99, 2], [5, 2], [7, 2], [10, 2], [12, 4], [10, 2], [7, 2], [0, 6]],
}
const MAJOR_CHORDS: Array[int] = [3, 8, 10, 1, 6]


static func build_music(track: String) -> AudioStreamWAV:
	var phase2 := track.ends_with("_p2")
	if phase2:
		track = track.trim_suffix("_p2")
	if not MUSIC_CFG.has(track):
		return null
	var c: Dictionary = MUSIC_CFG[track]
	var bpm: float = float(c["bpm"])
	var beat := 60.0 / bpm
	var bars: int = int(c["bars"])
	var main_len := bars * 4.0 * beat
	# Misma semilla para la versión de fase 2: las capas base son idénticas y el cruce es invisible.
	var s := AudioSynth.new(main_len + 3.0, 16000, track.hash())
	var main_n := int(main_len * s.rate)
	var prog: Array = c["prog"]
	var root: int = int(c["root"])
	var guitar: int = int(c["guitar"])
	var drums: int = int(c["drums"])
	var perc: int = int(c.get("perc", 0))
	var organ_amp: float = float(c.get("organ", 0.0))
	var drone: float = float(c["drone"])
	if drone > 0.0:
		var rf := midi_hz(root)
		s.tone(0, main_len, rf, rf, drone, 3, 0.5, 0.0)
		s.tone(0, main_len, rf * 1.503, rf * 1.503, drone * 0.5, 0, 0.5, 0.0, 0.004, 0.3)
		s.tone(0, main_len, rf * 2.003, rf * 2.003, drone * 0.4, 2, 0.5, 0.0, 0.003, 0.2)
	var wind_amp: float = float(c["wind"])
	if wind_amp > 0.0:
		s.noise(0, main_len, wind_amp, 0.03, 0.0, 0.5, 0.0, 0.08)
	var counter: String = String(c.get("counter", ""))
	for bar in bars:
		var chord := _chord(root, int(prog[bar % prog.size()]))
		var cr: int = int(prog[bar % prog.size()])
		var t0 := bar * 4.0 * beat
		var bf := midi_hz(root - 12 + cr)
		match guitar:
			1:
				var pat: Array[int] = [0, 2, 1, 3, 2, 1, 3, 1]
				if bar % 4 == 3:
					pat = [0, 1, 2, 3, 2, 3, 3, 3]
				for st in 8:
					s.pluck(t0 + st * beat * 0.5, chord[pat[st]], 0.9, 0.22 if st % 2 == 0 else 0.17, 0.994)
			2:
				for hit: float in [0.0, 1.5, 2.0, 3.0]:
					for j in 3:
						s.pluck(t0 + hit * beat + j * 0.016, chord[j], 0.8, 0.2, 0.993)
			3:
				for st in 8:
					var acc := 0.34 if st % 3 == 0 else 0.2
					s.pluck(t0 + st * beat * 0.5, bf * 2.0, beat * 0.55, acc, 0.985)
				for hit: float in [0.0, 2.0]:
					for j in 3:
						s.pluck(t0 + hit * beat + j * 0.012, chord[j], 1.0, 0.18, 0.994)
		if bool(c["bass"]):
			if bool(c.get("walk", false)):
				# Bajo caminante: raíz, tercera, quinta, sexta/aproximación
				var third := 4 if MAJOR_CHORDS.has(cr) else 3
				var steps: Array[int] = [0, third, 7, 9 if bar % 2 == 0 else 5]
				for q in 4:
					s.pluck(t0 + q * beat, bf * pow(2.0, steps[q] / 12.0), beat * 0.95, 0.42, 0.996)
			else:
				s.pluck(t0, bf, beat * 1.8, 0.5, 0.997)
				s.pluck(t0 + 2.0 * beat, bf * (1.5 if drums >= 3 else 1.0), beat * 1.8, 0.4, 0.997)
		if c.has("bell") and bar % 2 == 0:
			s._bell(t0, midi_hz(root + 12 + cr), 2.4, 0.18)
		if organ_amp > 0.0:
			for j in 3:
				s.organ(t0, 4.0 * beat, chord[j] * 0.5, organ_amp * (1.0 if j == 0 else 0.7), 0.4)
		for b in 4:
			var tb := t0 + b * beat
			if drums >= 3:
				var tf := midi_hz(root - 12)
				if b == 0 or b == 2:
					s.timpani(tb, tf, 0.7)
				else:
					s.timpani(tb, tf * 1.5, 0.4)
				s.timpani(tb + beat * 0.75, tf, 0.3)
				if b == 1 or b == 3:
					s.snare(tb, 0.14)
			elif drums >= 1:
				if b == 0 or b == 2:
					s.tone(tb, 0.18, 110, 42, 0.6, 0, 0.001, 5.0)
				else:
					s.noise(tb, 0.14, 0.28, 0.7, 5.0, 0.001, 0.1)
				if drums >= 2:
					s.noise(tb + beat * 0.5, 0.04, 0.12, 1.0, 4.0, 0.001, 0.4)
		if drums >= 3 and bar % 4 == 3:
			for q in 8:
				s.snare(t0 + (2.0 + q * 0.25) * beat, 0.1 + 0.04 * q)
		# Percusión de mano
		match perc:
			1:
				# Cascos de caballo / bloque de madera: ta-ka-TA ... ta-ka-TA
				for hit: Array in [[0.0, 1.0], [0.5, 0.6], [0.75, 0.8], [2.0, 1.0], [2.5, 0.6], [2.75, 0.8]]:
					s.woodblock(t0 + float(hit[0]) * beat, 900.0 if float(hit[1]) > 0.9 else 1250.0, 0.16 * float(hit[1]))
			2:
				for q in 16:
					s.noise(t0 + q * beat * 0.25, 0.05, 0.05 if q % 2 == 1 else 0.085, 0.9, 6.0, 0.012, 0.45)
				for hit: float in [0.0, 1.5, 2.5]:
					s.tone(t0 + hit * beat, 0.25, 150, 85, 0.3, 0, 0.002, 5.0)
					s.noise(t0 + hit * beat, 0.05, 0.12, 0.3, 6.0, 0.001)
		# Contramelodía en la segunda mitad del bucle: notas largas que responden al tema
		if counter != "" and bar >= bars / 2:
			var hi1: float = chord[1] * 2.0
			var hi2: float = chord[2] * 2.0
			if counter == "harm":
				s.harmonica(t0 + beat, beat * 1.9, hi1, 0.07)
				s.harmonica(t0 + beat * 3.0, beat * 0.95, hi2, 0.06)
			else:
				s.whistle(t0 + beat * 0.5, beat * 3.2, hi2 if bar % 2 == 0 else hi1, 0.08)
	# Melodía principal
	var lead: String = String(c["lead"])
	var mel: Array = MELODIES[track]
	var oct: int = int(c.get("lead_oct", 24))
	var lt := 0.0
	var mi := 0
	while lt < main_len - beat * 0.5:
		var note: Array = mel[mi % mel.size()]
		mi += 1
		var nb: float = float(note[1]) * beat
		var semi: int = int(note[0])
		var nd := minf(nb, main_len - lt)
		if semi != -99:
			var f := midi_hz(root + oct + semi)
			match lead:
				"harm":
					s.harmonica(lt, nd * 0.95, f, 0.16)
				"organ":
					s.organ(lt, nd * 0.95, f, 0.07, 0.05)
					s.organ(lt, nd * 0.95, f * 0.5, 0.05, 0.05)
				_:
					s.whistle(lt, nd * 0.95, f, 0.2)
		lt += nb
	if phase2:
		s._phase2_layers(c, beat)
	s.echo([beat * 0.75, beat * 1.5], [0.2, 0.1], 0.35)
	s.fold_tail(main_n)
	return s.to_wav(true, 0.8)


static func _chord(root: int, cr: int) -> Array[float]:
	var major := MAJOR_CHORDS.has(cr)
	return [
		midi_hz(root + 12 + cr), midi_hz(root + 12 + cr + (4 if major else 3)),
		midi_hz(root + 12 + cr + 7), midi_hz(root + 24 + cr),
	]


## Capas de furia (fase 2 del jefe): coro grave, trémolo de cuerdas, metales, yunque y tambores dobles.
## Se añaden DESPUÉS de las capas base para no alterar su aleatoriedad (cruce sincronizado limpio).
func _phase2_layers(c: Dictionary, beat: float) -> void:
	var bars: int = int(c["bars"])
	var prog: Array = c["prog"]
	var root: int = int(c["root"])
	for bar in bars:
		var cr: int = int(prog[bar % prog.size()])
		var chord := _chord(root, cr)
		var t0 := bar * 4.0 * beat
		var dur := 4.0 * beat
		# Coro: tres voces de triángulo con vibrato lento, ataque suave
		for j in 3:
			tone(t0, dur, chord[j] * 0.5, chord[j] * 0.5, 0.06, 3, 0.25, 0.4, 0.008, 4.5 + j * 0.4)
			tone(t0, dur, chord[j], chord[j] * 1.003, 0.03, 0, 0.3, 0.4, 0.01, 5.0)
		# Cuerdas en trémolo (sierra suave, vibrato rápido) en la octava alta
		tone(t0, dur, chord[3] * 2.0, chord[3] * 2.0, 0.035, 2, 0.2, 0.3, 0.05, 13.0)
		tone(t0, dur, chord[2] * 2.0, chord[2] * 2.0, 0.025, 2, 0.2, 0.3, 0.05, 12.0)
		# Metal: golpe de "brass" en el 1 y en el "y" del 3
		var bf := midi_hz(root - 12 + cr) * 2.0
		for hit: float in [0.0, 2.5]:
			tone(t0 + hit * beat, beat * 0.9, bf, bf, 0.16, 2, 0.02, 3.0, 0.004, 5.0)
			tone(t0 + hit * beat, beat * 0.9, bf * 1.5, bf * 1.5, 0.1, 2, 0.02, 3.0, 0.004, 5.0)
		# Yunque en los tiempos 2 y 4
		for b: int in [1, 3]:
			var ta := t0 + b * beat
			for f: float in [1980.0, 2960.0, 4170.0]:
				tone(ta, 0.3, f, f * 0.998, 0.045, 0, 0.0005, 9.0)
			noise(ta, 0.02, 0.15, 1.0, 5.0, 0.0003, 0.3)
		# Bombo doble y charles en semicorcheas
		for q in 8:
			tone(t0 + q * beat * 0.5, 0.14, 95, 40, 0.32 if q % 2 == 0 else 0.2, 0, 0.001, 6.0)
		for q in 16:
			noise(t0 + q * beat * 0.25, 0.03, 0.05 if q % 2 == 1 else 0.08, 1.0, 5.0, 0.001, 0.55)
		# Redoble de toms al final de cada 2 compases
		if bar % 2 == 1:
			for q in 6:
				var tt := t0 + (3.0 + q / 6.0) * beat
				var ff := 180.0 - q * 18.0
				tone(tt, 0.18, ff, ff * 0.6, 0.25 + q * 0.03, 0, 0.001, 6.0)


## Bloque de madera / casco de caballo.
func woodblock(t0: float, f: float, amp: float) -> void:
	tone(t0, 0.07, f, f * 0.92, amp, 3, 0.0005, 9.0)
	tone(t0, 0.05, f * 2.7, f * 2.6, amp * 0.3, 0, 0.0005, 10.0)
	noise(t0, 0.015, amp * 0.6, 0.7, 5.0, 0.0003, 0.2)
