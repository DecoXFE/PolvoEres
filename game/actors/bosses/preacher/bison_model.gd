class_name BisonModel
extends RefCounted
## Modelo procedural del bisonte esquelético (unidades de ~1.9 m de largo; el jefe lo escala x6 → ~12 m de alto).
## Silueta de bisonte: joroba altísima de vértebras, crin negra hecha jirones, cabeza baja con cuernos,
## caja torácica abierta con fuego verde dentro, pezuñas ardiendo y el sol negro entre los cuernos.
## ghost=true lo hace translúcido y verdoso (estampida de bisontes fantasma) y mucho más barato.

const SHAG := Color("2a1d17")


static func build(parent: Node3D, ghost: bool) -> Dictionary:
	var bone := Palette.BONE
	var dark := Palette.ASH
	var ghost_mat := MeshKit.material(Color(0.6, 1.0, 0.75, 0.45), 0.5, Palette.CURSE, 0.9)
	var legs: Array[Node3D] = []
	var root := Node3D.new()
	root.name = "Bison"
	parent.add_child(root)
	# pelvis y cuarto trasero
	_p(MeshKit.box(Vector3(0.56, 0.36, 0.4), bone, Vector3(0, 1.0, -0.52), Vector3(-8, 0, 0), root), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.5, 0.4, 0.42), dark, Vector3(0, 0.98, -0.42), Vector3.ZERO, root), ghost, ghost_mat)
	# columna: sube de la cola a la joroba (z 0.3) y baja al cuello; apófisis altas = la joroba
	var n := 11
	for i in n:
		var t := float(i) / float(n - 1)
		var z := lerpf(-0.7, 0.72, t)
		var y := 1.1 + 0.62 * sin(clampf((t - 0.05) / 0.85, 0.0, 1.0) * PI * 0.85)
		if t > 0.8:
			y -= (t - 0.8) * 1.6
		_p(MeshKit.box(Vector3(0.12, 0.1, 0.12), bone, Vector3(0, y, z), Vector3.ZERO, root), ghost, ghost_mat)
		var spike_h := 0.1 + 0.32 * sin(clampf(t * 1.25, 0.0, 1.0) * PI)
		if not ghost or i % 2 == 0:
			_p(MeshKit.prism(Vector3(0.07, spike_h, 0.09), bone, Vector3(0, y + spike_h * 0.5 + 0.04, z - 0.03), Vector3(-18, 0, 0), root), ghost, ghost_mat)
	# costillas curvas (dos tramos por costilla) alrededor de un núcleo de fuego verde
	for side in [-1.0, 1.0]:
		for i in 6:
			var z := -0.28 + i * 0.13
			var top := 1.55 + 0.12 * sin(float(i) / 5.0 * PI)
			_p(MeshKit.box(Vector3(0.04, 0.42, 0.06), bone, Vector3(side * 0.3, top - 0.2, z), Vector3(0, 0, side * -22.0), root), ghost, ghost_mat)
			_p(MeshKit.box(Vector3(0.04, 0.36, 0.06), bone, Vector3(side * 0.33, top - 0.55, z), Vector3(0, 0, side * 14.0), root), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.1, 0.06, 0.8), bone, Vector3(0, 0.82, 0.05), Vector3.ZERO, root), ghost, ghost_mat)   # esternón
	var core: Node3D = null
	if not ghost:
		core = Node3D.new()
		core.name = "Core"
		core.position = Vector3(0, 1.22, 0.05)
		root.add_child(core)
		BossUtil.glow(MeshKit.sphere(0.2, Color(0.72, 1.0, 0.35, 0.85), Vector3.ZERO, core, 10), Palette.CURSE, 4.0)
		var halo := MeshKit.sphere(0.32, Color(0.5, 1.0, 0.3, 0.25), Vector3.ZERO, core, 10)
		halo.material_override = BossUtil.add_mat(Color(0.5, 1.0, 0.3, 0.3))
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cl := OmniLight3D.new()
		cl.light_color = Palette.CURSE
		cl.light_energy = 1.6
		cl.omni_range = 8.0
		core.add_child(cl)
	# crin y pelaje hechos jirones sobre la joroba y los hombros (la masa de la silueta)
	var shag_pts: Array = [Vector3(0, 1.62, 0.42), Vector3(-0.22, 1.42, 0.5), Vector3(0.22, 1.42, 0.5), Vector3(0, 1.75, 0.2), Vector3(-0.25, 1.2, 0.62), Vector3(0.25, 1.2, 0.62)]
	for k in shag_pts.size():
		if ghost and k > 2:
			break
		var sp: Vector3 = shag_pts[k]
		_p(MeshKit.box(Vector3(0.42, 0.42, 0.34), SHAG, sp, Vector3(12, 0, sp.x * 20.0), root), ghost, ghost_mat)
	if not ghost:
		for k in 10:
			var a := float(k) / 9.0
			var x := lerpf(-0.32, 0.32, a)
			var len := 0.35 + 0.2 * sin(a * PI)
			MeshKit.prism(Vector3(0.12, len, 0.1), SHAG, Vector3(x, 1.08 - len * 0.3, 0.68 + 0.05 * sin(a * 9.0)), Vector3(180, 0, 0), root)
			MeshKit.prism(Vector3(0.1, len * 0.8, 0.1), SHAG, Vector3(x * 0.9, 1.25, 0.15 + a * 0.3), Vector3(180, 0, x * 40.0), root)
	# patas: hueso superior grueso, caña fina, pezuña oscura (ardiendo en la forma real)
	for side in [-1.0, 1.0]:
		for z in [0.45, -0.5]:
			var j := MeshKit.joint("Leg", Vector3(side * 0.26, 0.88, z), root)
			_p(MeshKit.box(Vector3(0.15, 0.44, 0.17), bone, Vector3(0, -0.2, 0), Vector3(8 if z > 0.0 else -10, 0, 0), j), ghost, ghost_mat)
			_p(MeshKit.sphere(0.08, bone, Vector3(0, -0.44, 0), j, 6), ghost, ghost_mat)
			_p(MeshKit.box(Vector3(0.09, 0.4, 0.09), bone, Vector3(0, -0.64, 0), Vector3.ZERO, j), ghost, ghost_mat)
			_p(MeshKit.box(Vector3(0.18, 0.08, 0.2), dark, Vector3(0, -0.85, 0.03), Vector3.ZERO, j), ghost, ghost_mat)
			if not ghost:
				BossUtil.glow(MeshKit.box(Vector3(0.19, 0.03, 0.21), Palette.FIRE, Vector3(0, -0.875, 0.03), Vector3.ZERO, j), Palette.FIRE, 3.0)
			legs.append(j)
	# cola de vértebras con borla
	_p(MeshKit.box(Vector3(0.05, 0.42, 0.05), bone, Vector3(0, 0.95, -0.78), Vector3(25, 0, 0), root), ghost, ghost_mat)
	_p(MeshKit.prism(Vector3(0.12, 0.2, 0.1), SHAG, Vector3(0, 0.68, -0.88), Vector3(180, 0, 0), root), ghost, ghost_mat)
	# cabeza baja: cráneo, hocico, mandíbula entreabierta, cuencas verdes y cuernos curvos
	var head := MeshKit.joint("Head", Vector3(0, 1.32, 0.78), root)
	_p(MeshKit.box(Vector3(0.4, 0.4, 0.42), bone, Vector3(0, -0.05, 0.22), Vector3(20, 0, 0), head), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.26, 0.22, 0.32), bone, Vector3(0, -0.2, 0.5), Vector3(30, 0, 0), head), ghost, ghost_mat)
	_p(MeshKit.box(Vector3(0.22, 0.06, 0.3), bone, Vector3(0, -0.36, 0.42), Vector3(42, 0, 0), head), ghost, ghost_mat)   # mandíbula
	if not ghost:
		MeshKit.box(Vector3(0.42, 0.3, 0.3), SHAG, Vector3(0, 0.12, 0.08), Vector3(10, 0, 0), head)   # mata de pelo en la frente
		MeshKit.prism(Vector3(0.24, 0.3, 0.12), SHAG, Vector3(0, -0.42, 0.28), Vector3(180, 0, 0), head)   # barba
		for side in [-1.0, 1.0]:
			MeshKit.box(Vector3(0.1, 0.09, 0.06), Palette.BLACK, Vector3(side * 0.12, 0.0, 0.43), Vector3(20, 0, 0), head)
			MeshKit.box(Vector3(0.05, 0.05, 0.04), Palette.BLACK, Vector3(side * 0.05, -0.27, 0.68), Vector3(30, 0, 0), head)
	for side in [-1.0, 1.0]:
		BossUtil.glow(MeshKit.sphere(0.055, Palette.CURSE, Vector3(side * 0.12, 0.0, 0.45), head, 6), Palette.CURSE, 5.0)
		# cuerno: base horizontal + punta que sube
		_p(MeshKit.cylinder(0.06, 0.09, 0.3, bone, Vector3(side * 0.32, 0.08, 0.16), Vector3(0, 0, 90), head, 6), ghost, ghost_mat)
		_p(MeshKit.cylinder(0.02, 0.065, 0.36, bone, Vector3(side * 0.5, 0.26, 0.16), Vector3(-10, 0, -side * 28.0), head, 6), ghost, ghost_mat)
	var sun: Node3D = null
	var horn_tip: Node3D = null
	if not ghost:
		# cuerno derecho ardiente
		BossUtil.glow(MeshKit.sphere(0.09, Palette.FIRE, Vector3(0.56, 0.44, 0.14), head, 6), Palette.FIRE, 3.0)
		BossUtil.glow(MeshKit.prism(Vector3(0.15, 0.36, 0.15), Palette.FIRE, Vector3(0.57, 0.62, 0.14), Vector3.ZERO, head), Palette.FIRE, 3.5)
		horn_tip = MeshKit.joint("HornTip", Vector3(0.57, 0.62, 0.14), head)
		# sol negro entre los cuernos, con corona verde y rayos
		sun = MeshKit.joint("Sun", Vector3(0, 0.5, 0.08), head)
		MeshKit.sphere(0.22, Color("050405"), Vector3.ZERO, sun, 14)
		var corona := MeshKit.cylinder(0.36, 0.36, 0.02, Palette.CURSE, Vector3(0, 0, -0.05), Vector3(90, 0, 0), sun, 24)
		BossUtil.glow(corona, Palette.CURSE, 3.0)
		for k in 8:
			var a := TAU * float(k) / 8.0
			BossUtil.glow(MeshKit.prism(Vector3(0.06, 0.2, 0.02), Palette.CURSE, Vector3(sin(a) * 0.45, cos(a) * 0.45, -0.06), Vector3(0, 0, -rad_to_deg(a)), sun), Palette.CURSE, 2.5)
		var l := OmniLight3D.new()
		l.light_color = Palette.CURSE
		l.light_energy = 1.4
		l.omni_range = 10.0
		sun.add_child(l)
	return {"root": root, "head": head, "legs": legs, "sun": sun, "core": core, "horn": horn_tip}


static func _p(mi: MeshInstance3D, ghost: bool, ghost_mat: Material) -> void:
	if ghost:
		mi.material_override = ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
