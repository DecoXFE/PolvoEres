extends GutTest
## Prueba la regeneración de estamina del jugador (lógica pura).


func test_no_regen_during_delay() -> void:
	assert_eq(Player.regen_stamina(50.0, 100.0, 0.5, 0.3), 50.0)


func test_regen_after_delay() -> void:
	assert_almost_eq(Player.regen_stamina(50.0, 100.0, 0.5, 0.0), 67.5, 0.001)


func test_regen_clamped_to_max() -> void:
	assert_eq(Player.regen_stamina(99.0, 100.0, 1.0, 0.0), 100.0)
