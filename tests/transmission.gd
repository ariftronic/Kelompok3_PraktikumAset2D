extends SceneTree

var field := preload("res://scripts/field.gd").new()
var messages := 0
var terminal := -1
var entered_dome := false

func start_warning():
	field.meteor_time = 2.26
	field.advance(.02)

func land():
	field.meteor_time = .01
	field.advance(.02)

func _initialize():
	quit(1) # An interrupted assertion leaves a failing exit code.
	field.muted = true
	field.transmission_requested.connect(func(): messages += 1)
	field.quiz_requested.connect(func(i): terminal = i)
	field.dome_reached.connect(func(): entered_dome = true)

	for stage in [0, 2, 3, 4]:
		field.reset_field(stage)
		field.solved[0] = true
		start_warning()
		assert(not field.radio_incoming)
		land()
		assert(field.capsule_x < 0)

	field.reset_field(1)
	start_warning()
	field.solved[2] = true # A terminal restored during a warning affects the next fall.
	land()
	assert(field.capsule_x < 0)
	field.x = field.terminals[0]
	start_warning()
	assert(field.radio_incoming and field.capsule_x < 0)
	var impact_x: float = field.target
	field.x += 120
	land()
	assert(not field.radio_incoming and field.capsule_x == impact_x)
	start_warning()
	assert(not field.radio_incoming and field.target != impact_x)
	land()
	field.recover()
	assert(field.capsule_x == impact_x)
	field.interact()
	assert(messages == 0)

	# A capsule overlapping a terminal is readable, then the same key opens the terminal.
	field.x = impact_x
	assert(field.action_prompt().ends_with("Baca transmisi"))
	field.interact()
	assert(messages == 1 and terminal == -1)
	field.transmission_read = true
	assert(field.action_prompt().ends_with("Buka terminal"))
	field.interact()
	assert(messages == 1 and terminal == 0)
	field.reset_field(1)
	field.solved[0] = true
	start_warning()
	assert(not field.radio_incoming)
	land()
	assert(field.capsule_x < 0)

	# Reading the message is optional for completing the mission.
	field.transmission_read = false
	field.solved.fill(true)
	field.x = field.dome_x()
	field.interact()
	assert(entered_dome)
	field.free()
	print("Transmission warning, landing, recovery, interaction and replay passed")
	quit(0)
