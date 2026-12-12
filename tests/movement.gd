extends SceneTree

var drawn := []

func _initialize():
	run.call_deferred()

func run():
	var field := preload("res://scripts/field.gd").new()
	field.muted = true
	root.add_child(field)
	var passed = test_movement(field)
	if passed: passed = await test_field_drawing(field)
	field.free()
	if passed: print("Jump timing, recovery, shake, eclipse shelter and field drawing passed")
	quit(0 if passed else 1)

func walk_off_ledge(field):
	field.reset_field(0)
	var ledge: Rect2 = field.platforms[0]
	field.x = ledge.end.x+4
	field.feet = ledge.position.y
	field.advance(1.0/60)
	assert(not field.grounded)

func test_movement(field):
	field.reset_field(0)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = field.TOUCH_AREAS[1].get_center()
	field.touch_field(touch)
	touch.index = 1
	touch.position = field.TOUCH_AREAS[5].get_center()
	field.touch_field(touch)
	field.advance(.05)
	assert(field.x > 36 and field.flying)
	touch.pressed = false
	field.touch_field(touch)
	assert(not field.key(KEY_SPACE) and field.key(KEY_D))
	touch.index = 0
	field.touch_field(touch)
	assert(field.held_touches.is_empty())
	field.reset_field(0)
	field.x = 108
	assert(field.tutorial_prompt().contains("melompat"))
	field.request_jump()
	assert(field.vy < 0 and not field.grounded)
	assert(field.tutorial_prompt().contains("terbang"))
	field.advance(.05)
	var rising: float = field.vy
	field.request_jump()
	field.advance(.01)
	assert(field.vy > rising) # no double jump

	walk_off_ledge(field)
	field.advance(.09)
	field.request_jump()
	assert(field.vy < 0 and field.jump_grace == 0)
	walk_off_ledge(field)
	field.advance(.11)
	field.request_jump()
	assert(field.vy > 0)

	# A press shortly before contact triggers one jump on landing.
	field.reset_field(0)
	field.feet -= 6
	field.vy = 60
	field.grounded = false
	field.request_jump()
	field.advance(.08)
	assert(field.vy < 0 and not field.grounded and field.jump_buffer == 0)
	field.advance(.01)
	assert(field.feet < field.FLOOR_Y and field.jump_grace == 0)
	field.reset_field(0)
	field.feet -= 16
	field.grounded = false
	field.request_jump()
	field.advance(.13)
	field.advance(.21)
	assert(field.grounded and field.vy == 0)

	walk_off_ledge(field)
	field.recover()
	assert(field.grounded and field.jump_grace == 0 and field.jump_buffer == 0)
	field.shield = 0
	field.hit(9)
	assert(field.shake_left > 0 and field.hurt_at == field.clock and field.lost_oxygen == 9)
	field.advance(.15)
	field.hit(12)
	assert(field.lost_oxygen == 9 and field.hurt_at < field.clock)
	field.recover()
	assert(field.hurt_at < 0 and field.oxygen == 100)
	assert(field.shake_left == 0)
	for stage in [3,4]:
		field.reset_field(stage)
		field.clock = 6 if stage==3 else 4
		assert(field.eclipse_in() == 2 and not field.eclipse())
		field.clock += 2
		assert(field.eclipse())
		field.consumed[0] = true
		field.x = field.supplies[0]
		field.advance(.1)
		assert(is_equal_approx(field.oxygen,99.985))
		field.x += 27
		field.advance(.1)
		assert(is_equal_approx(field.oxygen,99.82))
	return true

func test_field_drawing(field):
	field.draw.connect(func():
		field.draw_backdrop(field.BG[field.stage])
		field.draw_field()
		drawn.append(field.stage)
	)
	for stage in 5:
		field.reset_field(stage)
		field.clock = 8 if stage==4 else 6
		field.x = field.terminals[0]
		field.solved[0] = true
		field.stars = 2
		field.oxygen = 19
		field.meteor_time = .01
		field.target = field.x
		field.advance(.02)
		field.flying = true
		if stage==1: field.bot_feet.y=124
		if stage==2: field.react_bot("talk")
		if stage==3: field.react_bot("happy")
		if stage==4:
			field.scan_until = field.clock + field.SCAN_TIME
			field.power_until.fill(field.clock + 3)
			field.request_dash()
		field.meteor_time = .65
		field.reduce_shake = stage%2 == 0
		var stable_camera: float = field.camera_x
		var ledges: Array = field.platforms.duplicate()
		field.queue_redraw()
		await process_frame
		await process_frame
		assert(stage in drawn and field.camera_x == stable_camera)
		assert(field.platforms == ledges and field.light_falloff != null)
	return true
