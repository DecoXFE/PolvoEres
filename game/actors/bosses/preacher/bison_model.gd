class_name BisonModel
extends RefCounted
## Modelo procedural del bisonte esquelético (en unidades de ~1.6 m de largo; el jefe lo escala x6).
## ghost=true lo hace translúcido y verdoso (estampida de bisontes fantasma).


static func build(parent: Node3D, ghost: bool) -> Dictionary:
	var bone := Palette.BONE
	var dark := Palette.ASH
	var ghost_mat := MeshKit.material(Color(0.6, 1.0, 0.75, 0.5), 0.5, Palette.CURSE, 0.7)
	var legs: Array[Node3D] = []
	var root := Node3D.new()
	root.name = "Bison"
	parent.add_child(root)
	# cuerpo
	_p(MeshKit.box(Vector3(0.7, 0.7, 0.8), dark, Vector3(0, 1.15, 0.35), Vector3.ZERO, root), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.6, 0.45, 0.5), dark, Vector3(0, 1.62, 0.4), Vector3.ZERO, root), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.55, 0.55, 0.6), dark, Vector3(0, 1.0, -0.3), Vector3.ZERO, root), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.08, 0.08, 1.4), bone, Vector3(0, 1.88, 0.15), Vector3.ZERO, root), ghost, ghost_mat)
	# costillas
	for side in [-1.0, 1.0]:
		for i in 5:
			_p(MeshKit.box(Vector3(0.04, 0.5, 0.06), bone, Vector3(side * 0.36, 1.1, 0.05 + i * 0.15), Vector3(0, 0, side * 8.0), root), ghost, ghost_mat)
	# patas
	for side in [-1.0, 1.0]:
		for z in [0.6, -0.35]:
			var j := MeshKit.joint("Leg", Vector3(side * 0.25, 0.8, z), root)
			_p(MeshKit.box(Vector3(0.13, 0.8, 0.13), bone, Vector3(0, -0.4, 0), Vector3.ZERO, j), ghost, ghost_mat)
			_p(MeshKit.box(Vector3(0.17, 0.08, 0.2), dark, Vector3(0, -0.82, 0.03), Vector3.ZERO, j), ghost, ghost_mat)
			legs.append(j)
	# cola
	_p(MeshKit.box(Vector3(0.06, 0.5, 0.06), bone, Vector3(0, 1.0, -0.62), Vector3(20, 0, 0), root), ghost, ghost_mat)
	# cabeza
	var head := MeshKit.joint("Head", Vector3(0, 1.45, 0.78), root)
	_p(MeshKit.box(Vector3(0.38, 0.4, 0.5), bone, Vector3(0, -0.05, 0.3), Vector3.ZERO, head), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.24, 0.22, 0.3), bone, Vector3(0, -0.12, 0.62), Vector3.ZERO, head), ghost, ghost_mat)
	for side in [-1.0, 1.0]:
		BossUtil.glow(MeshKit.sphere(0.05, Palette.CURSE, Vector3(side * 0.13, 0.05, 0.5), head, 6), Palette.CURSE, 3.0)
		_p(MeshKit.cylinder(0.06, 0.08, 0.34, bone, Vector3(side * 0.34, 0.1, 0.2), Vector3(0, 0, 90), head, 6), ghost, ghost_mat)
		_p(MeshKit.cylinder(0.03, 0.07, 0.4, bone, Vector3(side * 0.52, 0.3, 0.2), Vector3(0, 0, -side * 20.0), head, 6), ghost, ghost_mat)
	var sun: Node3D = null
	if not ghost:
		# cuerno derecho ardiente
		BossUtil.glow(MeshKit.sphere(0.1, Palette.FIRE, Vector3(0.56, 0.52, 0.2), head, 6), Palette.FIRE, 3.0)
		BossUtil.glow(MeshKit.prism(Vector3(0.16, 0.34, 0.16), Palette.FIRE, Vector3(0.56, 0.68, 0.2), Vector3.ZERO, head), Palette.FIRE, 3.0)
		# sol negro entre los cuernos
		sun = MeshKit.joint("Sun", Vector3(0, 0.55, 0.15), head)
		MeshKit.sphere(0.22, Color("050405"), Vector3.ZERO, sun, 12)
		var corona := MeshKit.cylinder(0.36, 0.36, 0.02, Palette.CURSE, Vector3(0, 0, -0.05), Vector3(90, 0, 0), sun, 20)
		BossUtil.glow(corona, Palette.CURSE, 3.0)
		var l := OmniLight3D.new()
		l.light_color = Palette.CURSE
		l.light_energy = 1.2
		l.omni_range = 9.0
		sun.add_child(l)
	return {"root": root, "head": head, "legs": legs, "sun": sun}


static func _p(mi: MeshInstance3D, ghost: bool, ghost_mat: Material) -> void:
	if ghost:
		mi.material_override = ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
