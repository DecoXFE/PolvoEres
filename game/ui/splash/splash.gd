extends Control
## Intro de logos (DECO STUDIO, CALLEJ PRODUCER, CORINGA STRATEGIES).
## Todo se construye por código: emblemas con polígonos, polvo con partículas,
## destello dorado con un shader y sonido sintetizado (gong + guitarra + viento).
## Cualquier tecla, clic o Esc la salta.

signal finished

const LEAD_TIME := 1.0    # negro inicial
const FADE_IN := 1.2
const HOLD_TIME := 2.5
const FADE_OUT := 1.2
const LOGO_TIME := FADE_IN + HOLD_TIME + FADE_OUT
const GAP_TIME := 0.6     # negro total entre logos
const SLOT := LOGO_TIME + GAP_TIME
const GOLD := Color(0.95, 0.74, 0.28)
const BONE := Color(0.88, 0.83, 0.7)
const CURSE := Color(0.35, 0.95, 0.45)
const RATE := 16000

const SHINE_SHADER := """
shader_type canvas_item;
uniform float sweep = -2000.0;
uniform float flash = 0.0;
varying vec2 cpos;
void vertex() {
	cpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float x = cpos.x + cpos.y * 0.45;
	float g = smoothstep(110.0, 0.0, abs(x - sweep));
	COLOR.rgb += vec3(1.0, 0.82, 0.38) * (g * 0.95 + flash * 0.5) * COLOR.a;
}
"""

# [palabra grande, palabra pequeña, tamaño de la grande, emblema]
const LOGOS := [
	["DECO", "S T U D I O", 170, 0],
	["CALLEJ", "P R O D U C E R", 120, 1],
	["CORINGA", "S T R A T E G I E S", 112, 2],
]

var _stage: Node2D
var _logos: Array[Node2D] = []
var _mats: Array[ShaderMaterial] = []
var _t: float = 0.0
var _gong_done: Array[bool] = [false, false, false]
var _players: Array[AudioStreamPlayer] = []
var _stream: AudioStreamWAV
var _done: bool = false
var _serif: Font


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_stage = Node2D.new()
	add_child(_stage)
	_serif = _make_font()
	_make_dust()
	var shader := Shader.new()
	shader.code = SHINE_SHADER
	for i in LOGOS.size():
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_mats.append(mat)
		_logos.append(_build_logo(LOGOS[i], mat))
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.volume_db = 0.0
		add_child(p)
		_players.append(p)
	_stream = _make_sound()
	get_viewport().size_changed.connect(_center)
	_center()


func _center() -> void:
	_stage.position = get_viewport_rect().size * 0.5


func _make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Times New Roman", "Palatino Linotype", "serif"])
	f.font_weight = 700
	return f


func _label(text: String, size: int, color: Color, spacing: int, mat: ShaderMaterial, y: float) -> Label:
	var fv := FontVariation.new()
	fv.base_font = _serif
	fv.spacing_glyph = spacing
	var l := Label.new()
	l.text = text
	l.label_settings = LabelSettings.new()
	l.label_settings.font = fv
	l.label_settings.font_size = size
	l.label_settings.font_color = color
	l.size = Vector2(1600, size * 1.4)
	l.position = Vector2(-800, y)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.material = mat
	return l


func _build_logo(def: Array, mat: ShaderMaterial) -> Node2D:
	var root := Node2D.new()
	root.modulate.a = 0.0
	_stage.add_child(root)
	var big: int = def[2]
	var emblem := Node2D.new()
	emblem.position = Vector2(0, -big * 0.95 - 40)
	root.add_child(emblem)
	_emblem(emblem, def[3], mat)
	root.add_child(_label(def[0], big, GOLD if def[3] != 2 else BONE, 10, mat, -big * 0.7))
	root.add_child(_label(def[1], 40, Color(0.78, 0.72, 0.6), 4, mat, big * 0.62))
	# Filete decorativo bajo el texto
	var line := Line2D.new()
	line.points = PackedVector2Array([Vector2(-260, big * 0.62 + 70), Vector2(260, big * 0.62 + 70)])
	line.width = 2.0
	line.default_color = Color(GOLD, 0.6)
	line.material = mat
	root.add_child(line)
	return root


func _circle(c: Vector2, rx: float, ry: float, n: int = 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _poly(parent: Node2D, pts: PackedVector2Array, color: Color, mat: ShaderMaterial) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	p.material = mat
	parent.add_child(p)
	return p


func _ring(parent: Node2D, pts: PackedVector2Array, color: Color, w: float, mat: ShaderMaterial) -> void:
	var l := Line2D.new()
	l.points = pts
	l.closed = true
	l.width = w
	l.default_color = color
	l.material = mat
	parent.add_child(l)


func _star(n: int, r_out: float, r_in: float, rot: float = -PI * 0.5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var r := r_out if i % 2 == 0 else r_in
		var a := rot + PI * float(i) / float(n)
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _emblem(e: Node2D, kind: int, mat: ShaderMaterial) -> void:
	match kind:
		0: # estrella de sheriff
			var s := _star(6, 62, 30)
			_poly(e, s, GOLD, mat)
			_ring(e, s, Color(1, 0.9, 0.55), 2.5, mat)
			for i in 6:
				var a := -PI * 0.5 + TAU * float(i) / 6.0
				_poly(e, _circle(Vector2(cos(a), sin(a)) * 64, 9, 9, 14), Color(1, 0.9, 0.55), mat)
			_poly(e, _circle(Vector2.ZERO, 22, 22, 28), Color(0.08, 0.05, 0.03), mat)
			_poly(e, _star(5, 17, 7), GOLD, mat)
		1: # calavera con sombrero
			_poly(e, _circle(Vector2(0, 8), 38, 40, 36), BONE, mat)
			_poly(e, PackedVector2Array([Vector2(-24, 30), Vector2(24, 30), Vector2(20, 58), Vector2(-20, 58)]), BONE, mat)
			for sx in [-1, 1]:
				_poly(e, _circle(Vector2(sx * 15, 10), 10, 12, 16), Color(0.05, 0.03, 0.03), mat)
				_poly(e, _circle(Vector2(sx * 15, 11), 3.2, 3.2, 10), CURSE, mat)
			_poly(e, PackedVector2Array([Vector2(0, 22), Vector2(-6, 34), Vector2(6, 34)]), Color(0.05, 0.03, 0.03), mat)
			for k in 5:
				var tx := -16.0 + k * 8.0
				var l := Line2D.new()
				l.points = PackedVector2Array([Vector2(tx, 42), Vector2(tx, 56)])
				l.width = 2.0
				l.default_color = Color(0.1, 0.07, 0.05)
				l.material = mat
				e.add_child(l)
			# sombrero ancho
			_poly(e, _circle(Vector2(0, -24), 78, 15, 36), Color(0.12, 0.09, 0.08), mat)
			_ring(e, _circle(Vector2(0, -24), 78, 15, 36), GOLD, 2.0, mat)
			_poly(e, PackedVector2Array([Vector2(-36, -26), Vector2(-30, -66), Vector2(30, -66), Vector2(36, -26)]), Color(0.12, 0.09, 0.08), mat)
			_poly(e, PackedVector2Array([Vector2(-35, -34), Vector2(35, -34), Vector2(36, -26), Vector2(-36, -26)]), Color(0.6, 0.1, 0.08), mat)
		2: # sol negro con corona verde
			for i in 16:
				var a := TAU * float(i) / 16.0
				var d := Vector2(cos(a), sin(a))
				var p := Vector2(-d.y, d.x)
				var len := 92.0 if i % 2 == 0 else 74.0
				_poly(e, PackedVector2Array([d * 52 + p * 7, d * len, d * 52 - p * 7]), Color(CURSE, 0.85), mat)
			_ring(e, _circle(Vector2.ZERO, 56, 56, 48), CURSE, 4.0, mat)
			_poly(e, _circle(Vector2.ZERO, 48, 48, 48), Color(0.02, 0.02, 0.03), mat)
			_ring(e, _circle(Vector2.ZERO, 36, 36, 40), Color(CURSE, 0.35), 1.5, mat)


func _make_dust() -> void:
	var p := CPUParticles2D.new()
	p.amount = 90
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1100, 620)
	p.direction = Vector2(1, -0.25)
	p.spread = 35.0
	p.gravity = Vector2(12, -3)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 34.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 4.0
	p.color = Color(0.85, 0.68, 0.42, 0.35)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 1))
	g.add_point(0.75, Color(1, 1, 1, 1))
	p.color_ramp = g
	_stage.add_child(p)
	_stage.move_child(p, 0)


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if _t >= LEAD_TIME + float(LOGOS.size()) * SLOT:
		_finish()
		return
	for i in _logos.size():
		var lt := _t - LEAD_TIME - float(i) * SLOT
		var node := _logos[i]
		if lt < 0.0 or lt > LOGO_TIME:
			node.modulate.a = 0.0
			continue
		var fade_in := smoothstep(0.0, FADE_IN, lt)
		var fade_out := 1.0 - smoothstep(LOGO_TIME - FADE_OUT, LOGO_TIME, lt)
		node.modulate.a = fade_in * fade_out
		var z := lerpf(0.92, 1.03, lt / LOGO_TIME)
		node.scale = Vector2(z, z)
		_mats[i].set_shader_parameter("sweep", lerpf(-650.0, 750.0, smoothstep(1.0, 3.2, lt)))
		_mats[i].set_shader_parameter("flash", maxf(0.0, 1.0 - absf(lt - 0.5) / 0.4))
		if not _gong_done[i] and lt >= 0.0:
			_gong_done[i] = true
			var pl := _players[i]
			pl.stream = _stream
			pl.pitch_scale = [1.0, 0.94, 0.88][i]
			pl.play()


func _input(event: InputEvent) -> void:
	if _done:
		return
	var skip := false
	if event is InputEventKey and event.pressed and not event.echo:
		skip = true
	elif event is InputEventMouseButton and event.pressed:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	for p in _players:
		p.stop()
	finished.emit()


# --- Sonido sintetizado -------------------------------------------------------

func _make_sound() -> AudioStreamWAV:
	var secs := 5.6
	var n := int(RATE * secs)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1889
	var t0 := 0.2 # instante del impacto
	# Sub-bajo: seno que cae de 90 a ~48 Hz, cola larga
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE - t0
		if t < 0.0:
			continue
		var f := 48.0 + 42.0 * exp(-t * 9.0)
		ph += TAU * f / RATE
		buf[i] += sin(ph) * exp(-t * 0.85) * 1.5
	# Transitorio: golpe de ruido grave
	var lp := 0.0
	for i in int(RATE * 0.5):
		var t2 := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.12
		var k := int(RATE * t0) + i
		buf[k] += lp * exp(-t2 * 14.0) * 2.2
	# Cuerpo metálico del impacto (gong grave, apagado)
	var partials := [[1.0, 1.0, 0.9], [1.52, 0.6, 1.2], [2.03, 0.45, 1.6], [2.76, 0.3, 2.0], [4.1, 0.15, 3.0]]
	for pr in partials:
		var f2: float = 70.0 * pr[0]
		for i in n:
			var t3 := float(i) / RATE - t0
			if t3 < 0.0:
				continue
			buf[i] += sin(TAU * f2 * t3 + sin(TAU * (0.7 + pr[0] * 0.3) * t3) * 0.7) * pr[1] * exp(-t3 * pr[2]) * 0.3
	# Drone tenso: dos sierras graves desafinadas, filtradas, que se hinchan y caen
	var d1 := 0.0
	var d2 := 0.0
	var dl := 0.0
	for i in n:
		var t4 := float(i) / RATE
		d1 = fmod(d1 + 55.0 / RATE, 1.0)
		d2 = fmod(d2 + 55.9 / RATE, 1.0)
		var saw := (d1 + d2) - 1.0
		dl += (saw - dl) * (0.03 + 0.02 * sin(TAU * 0.2 * t4))
		var env := smoothstep(0.0, 1.8, t4) * (1.0 - smoothstep(3.8, secs, t4))
		buf[i] += dl * env * 0.9 + sin(TAU * 41.0 * t4) * env * 0.18
	# Guitarra lejana suave (Karplus-Strong), Mi menor arpegiado
	var notes := [82.4, 123.5, 164.8, 196.0, 246.9]
	for k in notes.size():
		var start := int(RATE * (1.3 + k * 0.14))
		var plen := int(RATE / float(notes[k]))
		var ring := PackedFloat32Array()
		ring.resize(plen)
		for j in plen:
			ring[j] = rng.randf_range(-1.0, 1.0)
		var len_n := int(RATE * 2.8)
		for i in len_n:
			if start + i >= n:
				break
			var j2 := i % plen
			var nj := (j2 + 1) % plen
			var v := ring[j2]
			ring[j2] = (ring[j2] + ring[nj]) * 0.5 * 0.997
			buf[start + i] += v * 0.07 * (1.0 - float(i) / len_n)
	# Viento lejano
	var w := 0.0
	for i in n:
		var t5 := float(i) / RATE
		var c := 0.012 + 0.01 * (0.5 + 0.5 * sin(TAU * 0.3 * t5))
		w += (rng.randf_range(-1.0, 1.0) - w) * c
		buf[i] += w * 2.0 * sin(PI * t5 / secs)
	# Reverberación larga (peines en paralelo)
	var out := buf.duplicate()
	for cfg in [[1103, 0.78], [1523, 0.76], [2087, 0.74], [2711, 0.72], [3407, 0.7]]:
		var d: int = cfg[0]
		var fb: float = cfg[1]
		var c2 := buf.duplicate()
		for i in range(d, n):
			c2[i] += c2[i - d] * fb
		for i in n:
			out[i] += c2[i] * 0.12
	# Limitar el pico a -3 dB (0.708)
	var peak := 0.001
	for i in n:
		peak = maxf(peak, absf(out[i]))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var fade := minf(1.0, float(n - i) / (RATE * 0.5))
		bytes.encode_s16(i * 2, int(clampf(out[i] / peak * 0.708 * fade, -0.708, 0.708) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav
