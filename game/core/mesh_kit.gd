class_name MeshKit
extends RefCounted
## Constructor de modelos low-poly con primitivas (estilo indie). Materiales cacheados por color.

static var _materials: Dictionary = {}


static func material(color: Color, roughness: float = 0.85, emission: Color = Color.BLACK, emission_energy: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [color.to_html(), roughness, emission.to_html(), emission_energy]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	_materials[key] = m
	return m


static func _place(mi: MeshInstance3D, color: Color, pos: Vector3, rot_deg: Vector3, parent: Node3D) -> MeshInstance3D:
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if parent != null:
		parent.add_child(mi)
	return mi


static func box(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	return _place(mi, color, pos, rot_deg, parent)


static func cylinder(top_radius: float, bottom_radius: float, height: float, color: Color, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null, segments: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	mi.mesh = m
	return _place(mi, color, pos, rot_deg, parent)


static func sphere(radius: float, color: Color, pos: Vector3 = Vector3.ZERO, parent: Node3D = null, segments: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = max(4, segments / 2)
	mi.mesh = m
	return _place(mi, color, pos, Vector3.ZERO, parent)


static func capsule(radius: float, height: float, color: Color, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = max(height, radius * 2.0)
	m.radial_segments = 10
	m.rings = 4
	mi.mesh = m
	return _place(mi, color, pos, rot_deg, parent)


static func prism(size: Vector3, color: Color, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := PrismMesh.new()
	m.size = size
	mi.mesh = m
	return _place(mi, color, pos, rot_deg, parent)


## Pivote vacío (articulación) para animar extremidades por código.
static func joint(name: String, pos: Vector3, parent: Node3D) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	return n


## Caja estática con colisión en la capa "world" (suelo, paredes, edificios).
static func static_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Registry.MASK_WORLD
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	box(size, color, Vector3.ZERO, Vector3.ZERO, body)
	parent.add_child(body)
	return body


## Cilindro estático con colisión (postes, barriles, rocas redondas).
static func static_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Registry.MASK_WORLD
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	body.add_child(cs)
	cylinder(radius, radius, height, color, Vector3.ZERO, Vector3.ZERO, body)
	parent.add_child(body)
	return body
