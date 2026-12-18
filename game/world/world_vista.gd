class_name WorldVista
extends Node3D
## El horizonte de POLVO ERES visto a ras de suelo: murallas de cañón detrás de los límites del mapa,
## mesas y buttes lejanas en capas (la niebla las recorta en siluetas), montañas al fondo, la Mesa del Juicio
## con el SOL NEGRO y su corona verde (hito visible desde todo el mapa), el sol del atardecer grande y bajo,
## nubes low-poly y un suelo lejano infinito. Todo es visual y sin colisión (lo jugable está en World).

const CENTER := Vector3(75, 0, -130)
const BLACK_SUN_POS := Vector3(0, 150, -470)
const BLACK_SUN_R := 24.0

var rng := RandomNumberGenerator.new()
var _sun_disc: MeshInstance3D
var _sun_halo: MeshInstance3D
var _sun_alpha: float = 1.0
var _sun_tw: Tween
var _clouds: Node3D
var _corona: MeshInstance3D
var _bs_halo: MeshInstance3D
var _t: float = 0.0


func build() -> void:
	rng.seed = 1889
	_build_far_ground()
	_build_backdrop()
	_build_horizon()
	_build_judgement_mesa()
	_build_black_sun()
	_build_sun_disc()
	_build_clouds()


## Muestra u oculta el sol del atardecer (en la Mesa manda el sol negro).
func set_sun_disc(on: bool, time: float = 2.0) -> void:
	if _sun_tw != null and _sun_tw.is_valid():
		_sun_tw.kill()
	_sun_tw = create_tween()
	_sun_tw.tween_method(_apply_sun_alpha, _sun_alpha, 1.0 if on else 0.0, time)


func _apply_sun_alpha(a: float) -> void:
	_sun_alpha = a
	if _sun_disc == null:
		return
	_sun_disc.visible = a > 0.01
	_sun_halo.visible = a > 0.01
	_sun_disc.transparency = 1.0 - a
	_sun_halo.transparency = 1.0 - a


# ================================================================ utilidades
func _unshaded(c: Color, additive: bool = false, tex: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.disable_fog = true
	if tex != null:
		m.albedo_texture = tex
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	elif c.a < 1.0 or tex != null:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _radial_tex(inner: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(inner, Color(1, 1, 1, 0.85))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


func _quad(size: float, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _sandstone(fade: float) -> Array[Color]:
	# fade 0 = cerca (rojos vivos), 1 = muy lejos (violetas apagados)
	var far := Color("5a4466")
	var base := Palette.ROCK.lerp(Palette.ROCK_RED, rng.randf_range(0.2, 0.9))
	var cols: Array[Color] = [
		base.darkened(0.15).lerp(far, fade),
		base.lerp(Color("c98a5a"), 0.4).lerp(far, fade),
		base.lerp(far, fade),
		base.lerp(Color("e0b07a"), 0.35).lerp(far, fade),
	]
	return cols


## Azimut (grados) hacia el sol del atardecer visto desde el centro del mapa (para no taparlo).
func _sun_azimuth_dist(p: Vector3) -> float:
	var sun_dir := Vector3(-0.7071, 0, -0.7071) # el sol está al noroeste (luz rotada -135º)
	var d := Vector3(p.x - CENTER.x, 0, p.z - CENTER.z).normalized()
	return rad_to_deg(acos(clampf(d.dot(sun_dir), -1.0, 1.0)))


# ================================================================ suelo lejano
func _build_far_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6000, 6000)
	mi.mesh = pm
	mi.material_override = MeshKit.material(Palette.SAND.darkened(0.12), 1.0)
	mi.position = Vector3(CENTER.x, -0.35, CENTER.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ================================================================ murallas de cañón tras los límites
func _in_play(p: Vector3, margin: float) -> bool:
	# Rectángulos jugables (con margen). Fuera de ellos se puede poner roca sin estorbar.
	var rects: Array[Rect2] = [
		Rect2(-46, -114, 242, 152),     # horca, pueblo, desierto y cañón (x -46..196, z -114..38)
		Rect2(-25, -146, 50, 32),       # plaza del sheriff
		Rect2(-15, -245, 30, 99),       # camino de la cresta
		Rect2(-37, -305, 74, 60),       # arena final
	]
	for r in rects:
		var rr := r.grow(margin)
		if rr.has_point(Vector2(p.x, p.z)):
			return true
	return false


func _build_backdrop() -> void:
	var kit := RockKit.new(555)
	var x := -150.0
	while x <= 300.0:
		var z := 120.0
		while z >= -360.0:
			var p := Vector3(x + rng.randf_range(-7, 7), 0, z + rng.randf_range(-7, 7))
			z -= rng.randf_range(16.0, 24.0)
			var r := rng.randf_range(9.0, 20.0)
			if _in_play(p, r + 6.0):
				continue
			# Distancia al borde jugable: cuanto más lejos, más alto (murallas que crecen hacia fuera)
			var edge := _edge_distance(p)
			var h := rng.randf_range(16.0, 30.0) + minf(edge, 60.0) * rng.randf_range(0.3, 0.8)
			# Corredor norte libre: desde el pueblo se ve la Mesa del Juicio y el sol negro
			var dz := -80.0 - p.z
			if dz > 0.0 and absf(p.x) < 0.6 * dz + 20.0:
				h = minf(h, 0.2 * dz + 6.0)
			# Hacia el sol del atardecer, más bajas
			if _sun_azimuth_dist(p) < 30.0:
				h *= 0.75
			if p.z < -330.0 and absf(p.x) < 110.0:
				continue # aquí se alza la Mesa del Juicio
			var tiers := rng.randi_range(3, 5)
			kit.crag(Vector3(p.x, -1.0, p.z), Vector2(r, r * rng.randf_range(0.7, 1.3)), h, _sandstone(0.0), rng.randi_range(7, 10), tiers, rng.randf_range(0.04, 0.12), rng.randf_range(0, 180), 0.24)
			# Hoodoos/agujas sueltas delante de las murallas
			if rng.randf() < 0.18:
				var q := p + Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12))
				if not _in_play(q, 6.0):
					kit.crag(Vector3(q.x, -0.5, q.z), Vector2(2.2, 2.2) * rng.randf_range(0.8, 1.5), rng.randf_range(10.0, 24.0), _sandstone(0.0), 6, 4, 0.1, rng.randf_range(0, 180), 0.25, 1.0)
		x += rng.randf_range(17.0, 23.0)
	var mi := kit.build(self, false)
	mi.name = "CanyonWalls"
	# Sombras: solo las del sol sobre lo jugable; estas rocas son demasiado grandes y lejanas.


func _edge_distance(p: Vector3) -> float:
	var d := 9999.0
	var rects: Array[Rect2] = [Rect2(-46, -114, 242, 152), Rect2(-25, -146, 50, 32), Rect2(-15, -245, 30, 99), Rect2(-37, -305, 74, 60)]
	for r in rects:
		var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
		var dz := maxf(maxf(r.position.y - p.z, 0.0), p.z - r.end.y)
		d = minf(d, sqrt(dx * dx + dz * dz))
	return d


# ================================================================ horizonte en capas
func _build_horizon() -> void:
	# Capa 1: mesas y buttes a media distancia (rojizas). Capa 2: mesas anchas violáceas. Capa 3: sierras.
	var layers: Array[Dictionary] = [
		{"n": 34, "r0": 420.0, "r1": 560.0, "rad0": 25.0, "rad1": 70.0, "h0": 35.0, "h1": 95.0, "taper": 0.06, "fade": 0.35, "tiers": 4, "sides": 8},
		{"n": 30, "r0": 700.0, "r1": 950.0, "rad0": 60.0, "rad1": 150.0, "h0": 60.0, "h1": 150.0, "taper": 0.05, "fade": 0.65, "tiers": 3, "sides": 9},
		{"n": 26, "r0": 1250.0, "r1": 1600.0, "rad0": 120.0, "rad1": 260.0, "h0": 140.0, "h1": 320.0, "taper": 0.28, "fade": 0.9, "tiers": 4, "sides": 6},
	]
	var li: int = 0
	for L in layers:
		var kit := RockKit.new(900 + li)
		var n: int = L["n"]
		for i in n:
			var a := TAU * (float(i) + rng.randf_range(-0.35, 0.35)) / float(n)
			var dist := rng.randf_range(float(L["r0"]), float(L["r1"]))
			var p := CENTER + Vector3(cos(a), 0, sin(a)) * dist
			var h := rng.randf_range(float(L["h0"]), float(L["h1"]))
			# El hueco del sol (noroeste) queda más bajo para verlo ponerse
			var sd := _sun_azimuth_dist(p)
			if sd < 25.0:
				h *= lerpf(0.3, 1.0, sd / 25.0)
			# Detrás de la Mesa del Juicio (norte) no hace falta tanta altura: que ella destaque
			if absf(p.x) < 260.0 and p.z < -300.0:
				h *= 0.6
			var rad := rng.randf_range(float(L["rad0"]), float(L["rad1"]))
			var butte := li == 0 and rng.randf() < 0.3
			if butte:
				rad *= 0.35
				h *= 1.3
			kit.crag(p + Vector3(0, -2.0, 0), Vector2(rad, rad * rng.randf_range(0.5, 1.0)), h, _sandstone(float(L["fade"])),
				int(L["sides"]), int(L["tiers"]), float(L["taper"]) * (0.5 if butte else 1.0), rng.randf_range(0, 180), 0.22)
		var mi := kit.build(self, false, 1.0)
		mi.name = "Horizon%d" % li
		li += 1


# ================================================================ la Mesa del Juicio
func _build_judgement_mesa() -> void:
	var kit := RockKit.new(1313)
	var dark: Array[Color] = [Color("3a2430"), Color("4a2a34"), Color("5a3038"), Color("3a2232"), Color("4e2c3a")]
	# Dos hombros enormes y una silla central más baja donde se asienta el sol negro
	kit.crag(Vector3(-130, -2, -460), Vector2(120, 70), 95.0, dark, 10, 5, 0.04, 8.0, 0.18)
	kit.crag(Vector3(130, -2, -470), Vector2(125, 75), 100.0, dark, 10, 5, 0.04, -6.0, 0.18)
	kit.crag(Vector3(0, -2, -470), Vector2(90, 60), 52.0, dark, 9, 4, 0.05, 0.0, 0.15)
	# Agujas en el borde (dientes de la Mesa)
	for i in 14:
		var x := rng.randf_range(-220, 220)
		if absf(x) < 40.0:
			continue
		var base_h := 95.0 if absf(x) > 50.0 else 52.0
		kit.crag(Vector3(x, base_h - 4.0, -420 - rng.randf_range(0, 30)), Vector2(5, 5) * rng.randf_range(0.8, 2.0), rng.randf_range(8, 22), dark, 6, 3, 0.18, rng.randf_range(0, 180), 0.3)
	# Escalones / estribaciones al pie
	for i in 10:
		var p := Vector3(rng.randf_range(-230, 230), -2, rng.randf_range(-380, -350))
		kit.crag(p, Vector2(rng.randf_range(15, 35), rng.randf_range(10, 20)), rng.randf_range(18, 40), dark, 8, 3, 0.08, rng.randf_range(0, 180), 0.2)
	var mi := kit.build(self, false, 1.0)
	mi.name = "JudgementMesa"


func _build_black_sun() -> void:
	var holder := Node3D.new()
	holder.name = "BlackSun"
	holder.position = BLACK_SUN_POS
	add_child(holder)
	# Halo verde enorme (suma de luz) detrás de todo
	_bs_halo = _quad(BLACK_SUN_R * 7.0, _unshaded(Color(0.55, 1.0, 0.3, 0.55), true, _radial_tex(0.12)), holder)
	_bs_halo.position = Vector3(0, 0, -6)
	# Corona: dos anillos verdes brillantes que giran
	var cm := _unshaded(Palette.CURSE)
	cm.emission_enabled = true
	cm.emission = Palette.CURSE
	cm.emission_energy_multiplier = 2.5
	_corona = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = BLACK_SUN_R * 1.02
	tm.outer_radius = BLACK_SUN_R * 1.16
	tm.rings = 48
	tm.ring_segments = 6
	_corona.mesh = tm
	_corona.material_override = cm
	_corona.rotation_degrees.x = 90.0
	_corona.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(_corona)
	# Rayos de la corona (puntas irregulares)
	var spikes := Node3D.new()
	holder.add_child(spikes)
	var spm := PrismMesh.new()
	spm.size = Vector3(3.2, 9.0, 0.6)
	for k in 18:
		var s := MeshInstance3D.new()
		s.mesh = spm
		s.material_override = cm
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * float(k) / 18.0
		var len := rng.randf_range(0.7, 1.6)
		s.scale = Vector3(1.0, len, 1.0)
		s.position = Vector3(cos(a), sin(a), 0) * (BLACK_SUN_R * 1.12 + 4.5 * len)
		s.rotation.z = a - PI * 0.5
		spikes.add_child(s)
	# Disco negro absoluto (por delante del halo)
	var disc := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BLACK_SUN_R
	sm.height = BLACK_SUN_R * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	disc.mesh = sm
	disc.material_override = _unshaded(Color("040205"))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(disc)
	# Rayo verde vertical tenue que cae sobre la Mesa (se ve desde lejos)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.0
	cyl.bottom_radius = 9.0
	cyl.height = BLACK_SUN_POS.y - 50.0
	cyl.radial_segments = 10
	beam.mesh = cyl
	beam.material_override = _unshaded(Color(0.5, 1.0, 0.3, 0.12), true)
	beam.position = Vector3(0, -(BLACK_SUN_POS.y - 50.0) * 0.5 - BLACK_SUN_R * 0.5, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(beam)
	_spikes_node = spikes


var _spikes_node: Node3D


# ================================================================ sol del atardecer
func _build_sun_disc() -> void:
	_sun_halo = _quad(1.0, _unshaded(Color(1.0, 0.55, 0.25, 0.7), true, _radial_tex(0.05)), self)
	_sun_halo.name = "SunHalo"
	_sun_disc = _quad(1.0, _unshaded(Color(1.0, 0.86, 0.6, 1.0), false, _radial_tex(0.55)), self)
	_sun_disc.name = "SunDisc"
	for q: MeshInstance3D in [_sun_halo, _sun_disc]:
		var m := q.material_override as StandardMaterial3D
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = false


func _update_sun(cam: Camera3D) -> void:
	if _sun_disc == null or not _sun_disc.visible:
		return
	var sun := _find_sun()
	if sun == null:
		return
	var to_sun := sun.global_transform.basis.z.normalized()
	var d := minf(cam.far * 0.85, 2400.0)
	var center := cam.global_position + to_sun * d
	_sun_disc.global_position = center
	_sun_halo.global_position = center + to_sun * 5.0
	# Tamaño angular: disco ~6º (sol grande de western), halo ~40º
	var s := d * tan(deg_to_rad(3.0)) * 2.0
	_sun_disc.scale = Vector3.ONE * s
	_sun_halo.scale = Vector3.ONE * s * 6.5


var _sun_light: DirectionalLight3D


func _find_sun() -> DirectionalLight3D:
	if _sun_light != null and is_instance_valid(_sun_light):
		return _sun_light
	for c in get_parent().get_children():
		if c is DirectionalLight3D and (c as DirectionalLight3D).shadow_enabled:
			_sun_light = c
			return _sun_light
	return null


# ================================================================ nubes
func _build_clouds() -> void:
	_clouds = Node3D.new()
	_clouds.name = "Clouds"
	_clouds.position = CENTER
	add_child(_clouds)
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 7
	puff.rings = 4
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for i in 30:
		var a := TAU * (float(i) + rng.randf_range(-0.4, 0.4)) / 30.0
		var dist := rng.randf_range(380.0, 1100.0)
		var h := rng.randf_range(110.0, 260.0) * (dist / 700.0)
		var c := Vector3(cos(a) * dist, h, sin(a) * dist)
		var size := rng.randf_range(35.0, 80.0) * (dist / 700.0)
		# Las nubes cercanas al sol, más encendidas
		var sd := _sun_azimuth_dist(CENTER + c)
		var hot := clampf(1.0 - sd / 70.0, 0.0, 1.0)
		var puffs := rng.randi_range(4, 7)
		var yaw := rng.randf() * TAU
		for k in puffs:
			var off := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.15, 0.25), rng.randf_range(-0.7, 0.7)) * size
			off = off.rotated(Vector3.UP, yaw)
			var sc := Vector3(rng.randf_range(0.8, 1.5), rng.randf_range(0.22, 0.38), rng.randf_range(0.6, 1.0)) * size
			var basis := Basis(Vector3.UP, yaw + rng.randf_range(-0.4, 0.4)).scaled(sc)
			xf.append(Transform3D(basis, c + off))
			var under := Color("b85a6a").lerp(Color("ff8a4a"), hot)
			var top := Color("e8a8a0").lerp(Color("ffd6a0"), hot)
			cols.append(under.lerp(top, clampf(0.5 + off.y / size, 0.0, 1.0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = puff
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.disable_fog = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.add_child(mmi)


# ================================================================ bucle
func _process(delta: float) -> void:
	_t += delta
	if _clouds != null:
		_clouds.rotation.y += delta * 0.0025
	if _spikes_node != null:
		_spikes_node.rotation.z += delta * 0.05
	if _bs_halo != null:
		var pulse := 1.0 + 0.06 * sin(_t * 1.3)
		_bs_halo.scale = Vector3.ONE * pulse
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_update_sun(cam)
		# El halo del sol negro mira siempre a la cámara
		if _bs_halo != null:
			var to_cam := cam.global_position - _bs_halo.global_position
			if to_cam.length() > 1.0:
				_bs_halo.look_at(_bs_halo.global_position - to_cam, Vector3.UP)
