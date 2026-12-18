extends PreviewStage
## Escenario vacío de prueba (también verifica el renderizado y las capturas).


func _build_preview() -> void:
	MeshKit.box(Vector3(1, 2, 1), Palette.CLOTH_RED, Vector3(0, 1, 0), Vector3(0, 30, 0), self)
	MeshKit.sphere(0.4, Palette.CURSE, Vector3(2, 0.4, 1), self)
	MeshKit.cylinder(0.5, 0.5, 3.0, Palette.CACTUS, Vector3(-3, 1.5, -1), Vector3.ZERO, self)
