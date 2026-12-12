extends SceneTree

func _init():
	var field = preload("res://scripts/field.gd").new()
	field.muted = true
	field.reset_field(2)
	var passed: bool = field.bot_motion() == "idle"
	field.interact()
	passed = passed and field.bot_motion() == "talk"
	# Astra stays outside pickup range while Bot-O reaches the low crystal.
	field.x = field.crystals[1].x - 40
	for tick in 120:
		field.advance(1.0 / 60)
		if field.collected[1]: break
	passed = passed and field.collected[1] and field.score == 1 and field.stars == 0
	passed = passed and field.bot_motion() == "happy"
	for tick in 60: field.advance(1.0 / 60)
	passed = passed and field.bot_motion() == "idle"
	field.x = field.width * .6
	field.move_bot(.01)
	passed = passed and field.bot_motion() == "walk"
	field.feet = 80
	field.facing_left = true
	for tick in 600: field.move_bot(1.0 / 60)
	passed = passed and field.bot_feet.is_equal_approx(Vector2(field.x + 34,80))
	passed = passed and field.bot_motion() == "fly"
	field.react_bot("happy")
	field.checkpoint = field.width * .48
	field.recover()
	passed = passed and field.bot_motion() == "idle"
	passed = passed and field.bot_feet.distance_to(Vector2(field.x,field.feet)) < 40
	passed = passed and field.collected[1] and field.score == 1
	field.free()
	if not passed: push_error("Bot-O animation, pickup, follow, or checkpoint recovery failed")
	quit(0 if passed else 1)
