extends SceneTree

var opened := -1
var entered := false

func _initialize():
	quit(1) # An interrupted assertion leaves a failing exit code.
	var field := preload("res://scripts/field.gd").new()
	field.muted = true
	field.quiz_requested.connect(func(i): opened = i)
	field.dome_reached.connect(func(): entered = true)

	# Mission 1: nearest unsolved terminal, and the arrow turns when Astra walks past it.
	field.reset_field(0)
	assert(field.goal_prompt() == "→  Pulihkan terminal 1")
	assert(field.tutorial_prompt().contains("Tekan D"))
	field.using_pad = true
	assert(field.tutorial_prompt().contains("stik kiri"))
	field.x = field.terminals[0]
	assert(field.action_prompt() == "Segitiga  ·  Buka terminal")
	field.using_pad = false
	assert(field.action_prompt() == "E  ·  Buka terminal")
	field.x = field.terminals[0] + 60
	assert(field.goal_prompt() == "←  Pulihkan terminal 1")
	field.solved[0] = true
	assert(field.tutorial_prompt().is_empty())
	assert(field.goal_prompt() == "→  Pulihkan terminal 2")
	field.solved = [true, true, true]
	assert(field.next_goal()[2] == "Masuk ke kubah")

	# Prompt and the action key agree on the ground, at the edge of reach and in flight.
	field.solved = [false, false, false]
	for case in [[0.0, field.FLOOR_Y, true], [34.9, field.FLOOR_Y, true], [35.0, field.FLOOR_Y, false], [0.0, field.FLOOR_Y - 30, false]]:
		field.x = field.terminals[1] + case[0]
		field.feet = case[1]
		opened = -1
		field.interact()
		assert((opened == 1) == case[2])
		assert(field.action_prompt().begins_with("E") == case[2])
	assert(field.goal_prompt() == "↓  Pulihkan terminal 2") # flying right above it

	# Missions 3-5: terminals, then the constellation crystals, then the dome.
	field.reset_field(2)
	field.solved = [true, true, false]
	field.stars = 1
	field.x = field.dome_x()
	field.feet = field.FLOOR_Y
	assert(field.action_prompt() == "Kubah terkunci  ·  Pulihkan 1 terminal dan kumpulkan 2 bintang rasi lagi")
	field.interact()
	assert(not entered)
	field.solved = [true, true, true]
	assert(field.next_goal()[2] == "Ambil kristal bertanda bintang")
	assert(field.action_prompt() == "Kubah terkunci  ·  Kumpulkan 2 bintang rasi lagi")
	field.stars = 3
	assert(field.next_goal()[2] == "Masuk ke kubah") # bonus stars are optional
	assert(field.action_prompt() == "E  ·  Masuk ke kubah")
	field.interact()
	assert(entered)
	field.x += 35
	field.feet -= 30
	assert(field.goal_prompt() == "↓  Masuk ke kubah")

	# Even the lowest moving star is out of reach from the ground.
	for stage in [2,3,4]:
		field.reset_field(stage)
		field.solved.fill(true)
		field.advance(1.0/60)
		var index := 0
		while field.platforms[index].position.y < field.FLOOR_Y-27: index+=1
		var star := field.crystals[2*index]
		for dx in [16,24,34]:
			field.x = star.x-dx
			assert(field.goal_prompt().begins_with("→"))
			field.x = star.x+dx
			assert(field.goal_prompt().begins_with("←"))
		field.x = star.x
		assert(field.goal_prompt().begins_with("↑"))
		field.advance(1.0/60)
		assert(field.stars == 0 and not field.collected[2*index])
		field.request_jump()
		for tick in 5: field.advance(1.0/60)
		assert(field.stars == 1 and field.collected[2*index])

	# The goal survives a checkpoint recovery.
	field.solved = [true, false, true]
	field.checkpoint = field.width * .48
	field.recover()
	assert(field.next_goal()[2] == "Pulihkan terminal 2")
	field.free()
	print("Objective and interaction prompts passed")
	quit(0)
