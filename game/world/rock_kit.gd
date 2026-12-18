class_name RockKit
extends RefCounted
## Geometría low-poly facetada (normales planas) con color por vértice, fusionada en UNA sola malla.
## Sirve para acantilados, mesas, buttes, montañas lejanas y rocas: miles de caras en una única llamada de dibujo.
## Uso: var k := RockKit.new(); k.crag(...); var mi := k.build(parent, sombra)

var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var tris: int = 0


func _init(seed_value: int = 7) -> void:
	rng.seed = seed_value
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Triángulo con la cara hacia fuera respecto a `ref` (un punto "dentro" del volumen).
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, ref: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		return
	var centroid := (a + b + c) / 3.0
	if n.dot(centroid - ref) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	# Godot: caras frontales en sentido horario vistas desde fuera
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(c)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(b)
	tris += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, ref: Vector3) -> void:
	tri(a, b, c, col, ref)
	tri(a, c, d, col, ref)


func _vary(c: Color, amount: float) -> Color:
	var k := rng.randf_range(-amount, amount)
	return c.lightened(k) if k > 0.0 else c.darkened(-k)


## Peñasco estratificado: varios troncos de pirámide apilados con repisas (estilo mesa/butte del desierto).
## `radii` = radio en X/Z local (permite formas alargadas), `rot_y` en grados.
## `taper` = cuánto se estrecha cada estrato (0 = paredes verticales), `top_bump` = cima abombada (rocas).
func crag(base: Vector3, radii: Vector2, height: float, colors: Array[Color], sides: int = 7, tiers: int = 3,
		taper: float = 0.12, rot_y: float = 0.0, jag: float = 0.22, top_bump: float = 0.0) -> PackedVector3Array:
	sides = maxi(sides, 3)
	tiers = maxi(tiers, 1)
	var basis := Basis(Vector3.UP, deg_to_rad(rot_y))
	# Ángulos y radios de cada columna (compartidos por todos los estratos: silueta coherente)
	var angs: Array[float] = []
	var jit: Array[float] = []
	var a0 := rng.randf() * TAU
	for i in sides:
		angs.append(a0 + TAU * (float(i) + rng.randf_range(-0.28, 0.28)) / float(sides))
		jit.append(rng.randf_range(1.0 - jag, 1.0 + jag * 0.5))
	# Alturas de los cortes entre estratos (irregulares)
	var cuts: Array[float] = [0.0]
	for t in range(1, tiers):
		cuts.append(height * (float(t) / float(tiers) + rng.randf_range(-0.08, 0.08)))
	cuts.append(height)
	var scale_r := 1.0
	var prev_top: Array[Vector3] = []
	var ring := PackedVector3Array()
	for t in tiers:
		var y0: float = cuts[t]
		var y1: float = cuts[t + 1]
		var s0 := scale_r
		var s1 := scale_r * (1.0 - taper * rng.randf_range(0.6, 1.4))
		var col := _vary(colors[t % colors.size()], 0.06)
		var bot: Array[Vector3] = []
		var top: Array[Vector3] = []
		for i in sides:
			var dir := Vector3(cos(angs[i]) * radii.x, 0.0, sin(angs[i]) * radii.y) * jit[i]
			var wob := rng.randf_range(-0.04, 0.04) * height / float(tiers)
			bot.append(base + basis * (dir * s0) + Vector3(0, y0, 0))
			top.append(base + basis * (dir * s1) + Vector3(0, y1 + (wob if t < tiers - 1 else 0.0), 0))
		if t == 0:
			ring = PackedVector3Array(bot)
		var mid_ref := base + Vector3(0, (y0 + y1) * 0.5, 0)
		for i in sides:
			var j := (i + 1) % sides
			var fc := col.darkened(0.08) if (i % 2 == 0) else col
			quad(bot[i], bot[j], top[j], top[i], fc, mid_ref)
		# Repisa entre el estrato anterior y este
		if not prev_top.is_empty():
			var ledge_ref := base + Vector3(0, y0 - 1.0, 0)
			for i in sides:
				var j := (i + 1) % sides
				quad(prev_top[i], prev_top[j], bot[j], bot[i], col.lightened(0.08), ledge_ref)
		prev_top = top
		# Siguiente estrato algo más estrecho (repisa visible)
		scale_r = s1 * rng.randf_range(0.86, 0.96)
	# Cima: abanico (plana para mesas, abombada para rocas)
	var cap := base + Vector3(0, height + top_bump, 0)
	var cap_col := _vary(colors[(tiers - 1) % colors.size()], 0.05).lightened(0.1)
	for i in sides:
		var j := (i + 1) % sides
		tri(prev_top[i], prev_top[j], cap, cap_col, base + Vector3(0, height - 2.0 - absf(top_bump), 0))
	return ring


## Roca suelta (canto rodado facetado).
func boulder(base: Vector3, size: Vector3, col: Color, rot_y: float = 0.0) -> PackedVector3Array:
	var cols: Array[Color] = [col, col.darkened(0.1)]
	return crag(base - Vector3(0, size.y * 0.15, 0), Vector2(size.x, size.z) * 0.5, size.y * 0.8, cols,
		rng.randi_range(5, 7), 2, 0.22, rot_y, 0.25, size.y * 0.3)


## Cuerpo estático con forma convexa: el anillo de la base extruido hasta `top_y` (colisión = silueta visible a ras de suelo).
static func ring_body(parent: Node, ring: PackedVector3Array, bottom_y: float, top_y: float) -> StaticBody3D:
	var pts := PackedVector3Array()
	for p in ring:
		pts.append(Vector3(p.x, bottom_y, p.z))
		pts.append(Vector3(p.x, top_y, p.z))
	var body := StaticBody3D.new()
	body.collision_layer = Registry.MASK_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


## Crea el MeshInstance3D con todo lo acumulado.
func build(parent: Node, shadows: bool, roughness: float = 0.95, no_fog: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if tris > 0:
		mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	m.disable_fog = no_fog
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
