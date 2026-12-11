extends SceneTree

func _init():
	var field = preload("res://scripts/field.gd").new()
	field.muted = true
	field.reset_field(2)
	# Astra stays outside pickup range while Bot-O reaches the low crystal.
	field.x = field.crystals[1].x - 40
	for tick in 120: field.advance(1.0 / 60)
	var passed: bool = field.collected[1] and field.score == 1 and field.stars == 0
	field.x = field.width * .6
	field.feet = 80
	field.facing_left = true
	for tick in 600: field.move_bot(1.0 / 60)
	passed = passed and field.bot_feet.is_equal_approx(Vector2(field.x + 34,80))
	field.checkpoint = field.width * .48
	field.recover()
	passed = passed and field.bot_feet.distance_to(Vector2(field.x,field.feet)) < 40
	passed = passed and field.collected[1] and field.score == 1
	field.free()
	if not passed: push_error("Bot-O pickup, follow, or checkpoint recovery failed")
	quit(0 if passed else 1)
