extends SceneTree

# godot --headless --path . --script res://tests/journey.gd
const MAIN = preload("res://Main.tscn")
var game
var save_path: String

func _initialize():
	run.call_deferred()

func run():
	var temp := FileAccess.create_temp(FileAccess.WRITE, "astra-journey-", "cfg", true)
	if temp == null:
		push_error("Cannot create a temporary save")
		quit(1)
		return
	save_path = temp.get_path_absolute()
	temp.close()
	var passed = journey()
	if is_instance_valid(game): game.free()
	for path in [save_path, save_path + ".tmp"]:
		if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
			push_error("Cannot clean up the temporary save")
			passed = false
	if passed: print("Five missions, guardian, ending, report, practice, recovery and reset passed")
	quit(0 if passed else 1) # An interrupted journey returns null.

func reopen():
	if is_instance_valid(game): game.free()
	game = MAIN.instantiate()
	game.save_path = save_path # _ready loads progress as soon as the scene enters the tree.
	# The entire journey runs in one frame. Avoid starting overlapping music streams.
	var silent := AudioStreamWAV.new()
	game.get_node("Music").stream = silent
	for track in ["Menu", "Wilayah1", "Wilayah2", "Wilayah3", "Wilayah4", "Wilayah5", "Pulang"]:
		game.cache["res://assets/Audio/Musik_" + track + ".wav"] = silent
	root.add_child(game)

func solve_terminals(retries: bool):
	for i in 3:
		game.x = game.terminals[i]
		if retries and i == 1: game.advance(0.0) # Cross the checkpoint.
		game.interact()
		assert(game.page == "quiz" and game.terminal == i)
		var q: Dictionary = game.questions[i]
		assert(q.misi == game.stage + 1)
		assert(game.visual() == (i == 1))
		if retries and i == 0:
			var left: float = game.remaining
			root.focus_exited.emit()
			game._physics_process(1.0)
			assert(game.page == "pause" and game.remaining == left)
			game.resume_game()
			game.answer((game.order.find(q.benar) + 1) % 4)
			assert(game.page == "feedback" and not game.correct and not game.timed_out)
			assert(game.oxygen == 95 and game.feedback == q.petunjuk and not game.solved[i])
			game.continue_feedback()
		if retries and i == 1:
			game.oxygen = 0
			game.rescue()
			assert(game.reserve_used and game.oxygen == 40 and game.page == "field")
			game.interact()
			game.oxygen = 5
			game._physics_process(game.remaining + 0.1)
			assert(game.page == "feedback" and game.timed_out and game.oxygen == 0)
			assert(game.get_node("Interface").get_child(0).text == "Penyelamatan")
			game.continue_feedback()
			assert(game.page == "rescue")
			game.resume_game()
			assert(game.page == "field" and game.oxygen == 100 and game.solved[0])
			assert(game.x == game.checkpoint and game.checkpoint > 36)
			game.x = game.terminals[i]
			game.interact()
		assert(game.page == "quiz")
		if game.visual() and game.stage != 3:
			match game.stage:
				0:
					for slot in 4:
						if game.planet_slots[slot] == slot: continue
						press_choice(slot)
						press_choice(game.planet_slots.find(slot))
					assert(game.puzzle_step == 1)
					press_choice(2)
				1:
					for step in 2: press_choice(1)
					press_choice(2)
					for step in 4: press_choice(1)
					press_choice(2)
				2:
					for step in 2: press_choice(0)
					press_choice(2)
				4:
					for step in 6: press_choice(1)
					press_choice(2)
		elif game.visual():
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = Vector2(240,103)
			mouse.pressed = true
			game._input(mouse)
			var drag := InputEventMouseMotion.new()
			drag.position = Vector2(240,143)
			game._input(drag)
			game.answer(0)
		else:
			var index: int = game.order.find(q.benar)
			assert(game.get_node("Interface").get_child(index).text == "%d.   %s" % [index+1,q.pilihan[q.benar]])
			var key := InputEventKey.new()
			key.keycode = KEY_1 + index
			key.pressed = true
			game._input(key)
		assert(game.page == "feedback" and game.correct and game.feedback == q.penjelasan)
		game.continue_feedback()
		assert(game.page == "field" and game.solved[i])
	assert(game.first_try == (1 if retries else 3))
	return true

func press_choice(index: int):
	var control: Button = game.get_node("Interface").get_child(index)
	assert(not control.disabled)
	control.pressed.emit()

func practice():
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	game.show_page("menu")
	press_choice(1)
	assert(game.page == "atlas" and game.topic == 0)
	game._input(cancel)
	assert(game.page == "menu")
	game.show_page("map")
	press_choice(6)
	assert(game.page == "atlas" and game.topic == 4)
	press_choice(7)
	assert(game.page == "puzzle")
	game._input(cancel)
	assert(game.page == "atlas" and not game.puzzle_done(4))
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	game._input(back)
	assert(game.page == "map")
	game.stage = 2
	game.show_page("recap")
	press_choice(1)
	assert(game.topic == 2)
	var before := [game.stage, game.oxygen, game.score, game.cleared, game.clock]
	for i in 5:
		press_choice(i)
		assert(game.topic == i and not game.observation and not game.puzzle_done(i))
		press_choice(6)
		assert(game.observation)
		press_choice(7)
		assert(game.page == "puzzle" and not game.puzzle_won and game.puzzle_step == 0)
		match i:
			0:
				assert(game.planet_slots != [0,1,2,3])
				press_choice(0)
				press_choice(0)
				assert(game.swap_slot == -1)
				for slot in 4:
					if game.planet_slots[slot] == slot: continue
					press_choice(slot)
					press_choice(game.planet_slots.find(slot))
			1:
				press_choice(2)
				assert(not game.puzzle_msg.is_empty() and game.puzzle_step == 0)
				for j in 2: press_choice(1)
				press_choice(2)
				assert(game.puzzle_step == 1 and not game.puzzle_won)
				for j in 4: press_choice(0)
				press_choice(2)
			2:
				press_choice(0)
				press_choice(6)
				assert(game.puzzle_step == 1 and not game.puzzle_msg.is_empty())
				press_choice(8)
				assert(game.puzzle_step == 0)
				for star in 5: press_choice(star)
			3:
				press_choice(1)
				press_choice(2)
				assert(game.model_position == 3 and game.puzzle_step == 0)
				for j in 3: press_choice(0)
				press_choice(2)
				press_choice(2)
				assert(game.puzzle_step == 1 and not game.puzzle_won)
				press_choice(0)
				press_choice(2)
			4:
				for j in 2: press_choice(1)
				press_choice(2)
				assert(not game.puzzle_won and not game.puzzle_done(4))
				for j in 4: press_choice(1)
				press_choice(2)
		assert(game.puzzle_won and game.puzzle_done(i))
		press_choice(0)
		assert(game.page == "atlas" and game.observation)
	press_choice(5)
	assert(game.page == "recap")
	assert(before == [game.stage, game.oxygen, game.score, game.cleared, game.clock])
	return true

func guardian():
	assert(game.page == "guardian" and game.arena.state == "ready")
	var before := [game.score, game.oxygen, game.stars, game.cleared, game.first_try]
	game._physics_process(12.)
	press_choice(0)
	assert(game.arena.safe == 2)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(110,160)
	click.pressed = true
	game._input(click)
	assert(game.arena.lane == 0)
	game._physics_process(.5)
	root.focus_exited.emit()
	game._physics_process(5.)
	assert(game.page == "pause" and game.arena.age == .5)
	game.resume_game()
	assert(game.page == "guardian" and game.arena.age == .5)
	for miss in 3:
		assert(game.arena.safe != game.arena.lane)
		game._physics_process(game.arena.duration())
		assert(game.arena.state == "miss" and game.arena.energy == 2-miss)
		game._physics_process(.8)
	assert(game.arena.state == "retry" and game.cleared == 4)
	press_choice(0)
	assert(game.arena.energy == 3 and game.arena.stars == 0)
	for wave in 3:
		var lane: int = game.arena.safe
		if wave == 0:
			var key := InputEventKey.new()
			key.keycode = KEY_1 + lane
			key.pressed = true
			game._input(key)
		elif wave == 1:
			var pad := InputEventJoypadButton.new()
			pad.pressed = true
			pad.button_index = JOY_BUTTON_DPAD_LEFT if lane < game.arena.lane else JOY_BUTTON_DPAD_RIGHT
			for step in absi(lane - game.arena.lane): game._input(pad)
		else: press_choice(lane)
		assert(game.arena.lane == lane and game.arena.state == "fall")
		game._physics_process(game.arena.duration())
		assert(game.arena.stars == wave + 1 and game.arena.state == "caught")
		game._physics_process(.8)
	assert(game.page == "pattern")
	game._physics_process(3.1)
	press_choice((game.arena.pattern[0]+1)%3)
	assert(game.arena.age == 0 and game.arena.matched == 0)
	game._physics_process(3.1)
	for i in game.arena.pattern: press_choice(i)
	assert(game.page == "core" and game.arena.energy == 3)
	assert(before == [game.score, game.oxygen, game.stars, game.cleared, game.first_try])
	return true

func journey():
	reopen()
	assert(game.page == "prologue")
	game.get_node("Interface").get_child(0).pressed.emit()
	assert(game.page == "menu")
	reopen()
	game._physics_process(game.PROLOGUE_TIME)
	assert(game.page == "intro")
	game._physics_process(game.INTRO_TIME + .01)
	assert(game.page == "menu" and game.cleared == 0)
	game.show_page("settings")
	game.toggle_audio()
	game.change_volume(0, -20)
	game.change_volume(1, -10)
	game.toggle_shake()
	game.show_page("map")
	game.start_level(0)
	game.x = game.width * .48
	game.advance(0.)
	game.x = game.terminals[0]
	game.interact()
	game.answer(game.order.find(game.questions[0].benar))
	var selected: Array = game.questions.duplicate()
	assert(game.parse_backup(game.export_data()))
	assert(game.valid_checkpoint(game.import_buffer.get_value("checkpoint","0"),0))
	assert(not game.parse_backup('{"astra":1,"progress":{"checkpoint":{"0":{"solved":[]}}}}'))
	assert(not game.parse_backup('{"astra":1,"progress":{"misi":{"selesai":9}}}'))
	assert(not game.parse_backup('{"astra":1,"progress":{"rapor":{"2":[1,"x"]}}}'))
	reopen()
	game.start_level(0)
	assert(game.questions == selected and game.solved[0] and game.first_try == 1)
	assert(game.checkpoint > 36 and game.x == game.checkpoint and game.score == 3)
	assert(game.page == "arrival")
	game.get_node("Interface").get_child(0).pressed.emit()
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_START
	pad.pressed = true
	game._input(pad)
	assert(game.using_pad and game.page == "pause")
	game.start_level(0) # Retry from pause goes straight back to the field.
	assert(game.page == "field")
	game._input(pad)
	game._input(pad)
	assert(game.page == "field")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.pressed = true
	game._input(shift)
	assert(not game.using_pad and game.dash_left == game.DASH_TIME)
	game._physics_process(.05)
	var left: float = game.dash_left
	game.pause_game()
	game._physics_process(2.)
	assert(game.dash_left == left)
	game.start_level(0)
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	game._input(pad)
	assert(game.using_pad and game.dash_left == game.DASH_TIME)
	game.pause_game()
	game.start_level(0)
	assert(game.dash_left == 0)
	for n in 5:
		if n>0:
			assert(game.page == "arrival")
			game._physics_process(game.ARRIVAL_TIME-.1)
			assert(game.page == "arrival" and game.clock == 0 and game.oxygen == 100)
			game._physics_process(.2)
		assert(game.page == "field" and game.stage == n and game.score == 0)
		game.x = game.dome_x()
		game.interact()
		assert(game.page == "field")
		if not solve_terminals(n == 0): return false
		if n == 1:
			game.read_transmission()
			assert(game.page == "transmission" and game.transmission_read)
			game.resume_game()
		if n >= 2:
			game.x = game.dome_x()
			game.interact()
			assert(game.page == "field" and game.stars == 0)
		game.advance(0.0) # Position moving platforms before visiting each crystal.
		for crystal in game.crystals:
			game.x = crystal.x
			game.feet = crystal.y + 12
			game.advance(0.0)
		assert(game.collected.count(true) == 14 and game.score == 14 + 3 * (3 + n))
		game.x = game.dome_x()
		game.feet = game.FLOOR_Y
		game.interact()
		if n == 4:
			if not guardian(): return false
			game.choose_core(1)
			game.choose_core(2)
			assert(game.core_step == 0 and game.cleared == 4)
			for body in [1, 0, 2]: game.choose_core(body)
		assert(game.page == "summary" and game.cleared == n + 1)
		assert(game.best_stars(n) == (2 if n == 0 else 3))
		assert(game.achieved(0) and game.achieved(2))
		assert(game.achieved(1) == (n > 0) and game.achieved(3) == (n == 4))
		game.next_mission()
		assert(game.page == "memory" and game.memory == n)
		for line in 3: press_choice(0)
		assert(game.page == "recap")
		game.finish_recap()
	assert(game.page == "orbit")
	game.get_node("Interface").get_child(0).pressed.emit()
	assert(game.page == "porch")
	press_choice(game.home_order.find(2))
	assert(game.page == "porch" and game.porch_hint != "")
	press_choice(game.home_order.find(1))
	assert(game.page == "ending")
	game._physics_process(game.ENDING_TIME - .05)
	assert(game.page == "ending")
	game._physics_process(.06)
	assert(game.page == "home")
	press_choice(0)
	assert(game.page == "report" and game.review_topic() == 0)
	assert(game.last_result(0).slice(0,2) == [1,2]) # One wrong answer and one timeout.
	var missed := false
	for q in game.BANK.data:
		if q.misi == 1 and q.soal == game.last_result(0)[2]:
			missed = game.report_tip(0).contains(q.penjelasan)
	assert(missed)
	for i in range(1,5): assert(game.last_result(i) == [3,0])
	press_choice(0)
	assert(game.page == "atlas" and game.topic == 0)
	press_choice(5)
	assert(game.page == "report")
	press_choice(1)
	assert(game.page == "map")
	press_choice(7)
	assert(game.page == "report")
	var saved: String = game.progress.encode_to_text()
	press_choice(2)
	assert(game.page == "orbit")
	press_choice(0)
	press_choice(3)
	assert(game.page == "ending")
	pad.button_index = JOY_BUTTON_A
	game._input(pad)
	assert(game.page == "home" and game.progress.encode_to_text() == saved)

	# A flawless replay without field crystals must not combine stars from two runs.
	game.start_level(0)
	pad.button_index = JOY_BUTTON_A
	game._input(pad)
	assert(game.page == "field")
	if not solve_terminals(false): return false
	game.x = game.dome_x()
	game.interact()
	assert(game.page == "summary" and game.score == 9)
	reopen()
	assert(game.cleared == 5 and game.transmission_read and game.muted)
	assert(game.last_result(0) == [3,0] and game.best_stars(0) == 2)
	if not practice(): return false
	reopen()
	for n in 5: assert(game.puzzle_done(n))
	assert(game.review_topic() == -1)
	assert(game.results() == [14,15,15])
	game.open_journal(3)
	assert(game.page == "journal" and game.topic == 3)
	game.show_page("certificate")
	assert(game.get_node("Interface").get_child(0) is LineEdit)
	assert(not game.progress.has_section("checkpoint"))
	var report: Array = game.last_result(0)
	game.map_mode = 1
	for i in 5:
		game.start_level(i)
		game.show_page("field")
		game.x = game.secret_x()
		game.feet = 103
		game.interact()
		assert(game.secret_open)
		game.x += 72
		game.interact()
		assert(game.has_relic(i))
		game.advance(.1)
		game.hit(12)
		assert(game.oxygen == 100)
		game.at_dome()
		assert(game.page == "map")
	assert(game.achieved(8) and game.BADGES.size() == 12)
	game.change_skin(0)
	game.change_skin(1)
	game.map_mode = 2
	game.start_level(0)
	game.show_page("field")
	game._physics_process(.5)
	game.complete_level()
	assert(game.achieved(11) and game.last_result(0) == report)
	reopen()
	assert(game.suit == 1 and game.bot_skin == 1 and game.relic_count() == 5)
	for n in 5:
		assert(game.best_stars(n) == (2 if n == 0 else 3))
		assert(game.progress.get_value("rekor", str(n)) == 14 + 3 * (3 + n))
	for i in 4: assert(game.achieved(i))
	game.show_page("settings")
	game.show_page("confirm_reset")
	game.get_node("Interface").get_child(0).pressed.emit()
	assert(game.page == "settings" and game.cleared == 5)
	game.save_path = save_path + "/missing/progress.cfg"
	game.reset_progress()
	assert(not game.save_error.is_empty() and game.cleared == 5 and game.best_stars(4) == 3)
	assert(game.puzzle_done(4))
	assert(game.last_result(4) == [3,0])
	game.save_path = save_path
	game.show_page("confirm_reset")
	game.get_node("Interface").get_child(1).pressed.emit()
	reopen()
	assert(game.cleared == 0 and not game.transmission_read and game.muted)
	assert(game.music_volume == 80 and game.effects_volume == 90 and game.reduce_shake)
	for n in 5:
		assert(not game.puzzle_done(n))
		assert(game.last_result(n).is_empty())
		assert(game.best_stars(n) == 0 and game.progress.get_value("rekor", str(n), 0) == 0)
	for i in 4: assert(not game.achieved(i))
	var legacy := ConfigFile.new()
	legacy.set_value("misi","selesai",1)
	legacy.set_value("rekor","0",23)
	legacy.set_value("audio","hening",true)
	assert(legacy.save(save_path) == OK)
	reopen()
	assert(game.muted and game.best_stars(0) == 2 and game.achieved(2) and not game.puzzle_done(0))
	assert(game.last_result(0).is_empty())
	legacy.set_value("rapor","0",[2,"bad"])
	assert(legacy.save(save_path) == OK)
	reopen()
	assert(game.save_locked and not game.save_progress())
	legacy.erase_section("rapor")
	legacy.set_value("misi","selesai",[])
	assert(legacy.save(save_path) == OK)
	reopen()
	assert(game.save_locked and not game.save_progress())
	assert(FileAccess.get_file_as_string(save_path) == legacy.encode_to_text())
	return true
