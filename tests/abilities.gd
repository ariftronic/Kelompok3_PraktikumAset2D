extends SceneTree

func _initialize():
	quit(1)
	var field := preload("res://scripts/field.gd").new()
	field.muted = true
	for fps in [30, 60, 120]:
		field.reset_field(0)
		var rock: float = field.rocks[0]
		field.x = rock - 40
		field.request_dash()
		for tick in fps / 2:
			field.advance(1.0 / fps)
		assert(is_equal_approx(field.x, rock + 40) and field.oxygen > 99)
		field.request_dash()
		assert(field.dash_left == 0)
		for tick in fps + 1:
			field.advance(1.0 / fps)
		field.facing_left = true
		field.request_jump()
		field.request_dash()
		for tick in fps / 4:
			field.advance(1.0 / fps)
		assert(is_equal_approx(field.x, rock - 40) and field.feet < field.FLOOR_Y)

	field.reset_field(2)
	field.x = field.supplies[0]
	field.advance(0.)
	assert(field.consumed[0] and field.power_until[field.MAGNET] == 8)
	field.advance(.01)
	assert(field.collected[1] and field.stars == 0)
	var star := field.crystals[0]
	field.x = star.x + 80
	assert(not field.crystal_in_reach(0))
	field.feet = star.y + 19
	field.advance(.01)
	assert(field.collected[0] and field.stars == 1 and field.score == 2)
	field.x = field.supplies[1]
	field.feet = field.FLOOR_Y
	field.advance(0.)
	field.hit(12)
	assert(field.oxygen == 100 and field.shield == 0)
	field.clock += 5.1
	field.hit(9)
	assert(field.oxygen == 91)

	field.reset_field(3)
	field.clock = 8
	field.x = field.supplies[2]
	field.advance(0.)
	field.x += 40
	field.advance(.1)
	assert(is_equal_approx(field.oxygen, 100 - .165 / 2))
	field.hit(9)
	assert(field.lost_oxygen == 9)
	field.recover()
	assert(field.power_until.max() == 0 and field.consumed[2])
	assert(field.dash_left == 0 and field.scan_until == 0)

	field.reset_field(4)
	field.interact()
	assert(field.scan_until == field.SCAN_TIME and field.scan_target()[0] == field.crystals[0])
	field.oxygen = 20
	field.consumed[0] = true
	assert(field.scan_target()[0].x == field.supplies[1])
	field.consumed.fill(true)
	field.collected.fill(true)
	field.stars = 7
	assert(is_equal_approx(field.scan_target()[0].x, field.terminals[0]))
	field.meteor_time = .8
	field.target = field.x
	assert(field.bot_motion() == "alert")
	field.radio_incoming = true
	assert(field.bot_motion() != "alert")
	field.radio_incoming = false
	field.request_dash()
	assert(field.bot_motion() != "alert")
	field.recover()
	assert(field.dash_left == 0 and field.scan_until == 0)
	field.free()
	print("Dash, power-ups, scanner and meteor response passed")
	quit(0)
