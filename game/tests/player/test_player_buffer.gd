extends GutTest
## Buffer de entrada del jugador y aceleración del caballo (lógica pura).


func test_buffer_rearms_on_press() -> void:
	assert_eq(Player.tick_buffer(0.0, true, 0.016), Player.BUFFER_TIME)


func test_buffer_expires() -> void:
	var t := Player.tick_buffer(Player.BUFFER_TIME, false, 0.1)
	assert_almost_eq(t, 0.05, 0.001)
	assert_eq(Player.tick_buffer(t, false, 0.1), 0.0)


func test_horse_accelerates_slower_than_it_brakes() -> void:
	var up := Horse.next_speed(0.0, 14.0, 15.0, 26.0, 0.1)
	var down := 14.0 - Horse.next_speed(14.0, 0.0, 15.0, 26.0, 0.1)
	assert_almost_eq(up, 1.5, 0.001)
	assert_gt(down, up)
