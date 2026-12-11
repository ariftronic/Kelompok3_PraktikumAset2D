extends SceneTree

func _initialize():
	quit(1) # An interrupted assertion leaves a failing exit code.
	var field := preload("res://scripts/field.gd").new()
	field.muted = true
	field.reset_field(0)
	for tick in 210:
		field.advance(1.0/60)
	assert(field.meteor_time>0 and field.meteor_time<1)
	assert(field.target==field.x)
	for direction in [-1, 0, 1]:
		assert(field.meteor_direction == direction)
		field.x = 400
		field.meteor_time = 2.26
		field.advance(.02)
		var warned_x: float = field.target
		field.x += 20
		field.advance(.02)
		assert(field.target == warned_x)
		var start := field.meteor_position(1)
		var middle := field.meteor_position(.5)
		var impact := field.meteor_position(0)
		assert(impact == Vector2(warned_x, field.FLOOR_Y))
		assert(signf(impact.x - start.x) == direction)
		assert(start.y < middle.y and middle.y < impact.y)
		if direction != 0:
			# Meet the rock in midair, away from the marked impact point.
			field.x = middle.x
			field.feet = middle.y + 20
			field.oxygen = 100
			field.shield = 0
			field.meteor_time = .51
			field.advance(.01)
			assert(field.oxygen < 89)
		field.meteor_time = .01
		field.advance(.02)
	field.target = 30
	field.meteor_direction = 1
	assert(field.meteor_position(1).x>=0)
	field.target = field.width-30
	field.meteor_direction = -1
	assert(field.meteor_position(1).x<=field.width)
	field.free()
	print("Meteor trajectories, warning and collisions passed")
	quit(0)
