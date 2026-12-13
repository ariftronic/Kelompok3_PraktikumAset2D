extends SceneTree

var game
var drawn := {}
var file: String

func _initialize():
	run.call_deferred()

func render_page(name: String):
	game.show_page(name)
	game.elapsed+=.6
	game.queue_redraw()
	await process_frame
	await process_frame
	assert(drawn.has(name),name)

func check():
	game.set_physics_process(false)
	game.muted=true
	assert([game.pulse_id(.1),game.pulse_id(.3),game.pulse_id(.5),game.pulse_id(1.4),game.pulse_id(1.9)]==[0,-1,1,2,-1])
	game.show_page("menu")
	game.start_level(0)
	game.show_page("field")
	game.meteor_time=.18
	game.meteor_direction=0
	game.target=game.x
	game.request_dash()
	assert(game.perfect_left>0 and game.achieved(6))
	game.advance(.05)
	assert(game.clock<.03)
	game.reset_field(2)
	game.feet=game.platforms[0].position.y
	game.x=game.platforms[0].get_center().x
	game.request_jump()
	assert(game.gravity()<260. and game.landing_point().y<=game.FLOOR_Y)
	game.held_touches[KEY_SPACE]=1
	for i in 90: game.advance(1./60.)
	assert(game.feet==game.FLIGHT_CEILING and game.feet-58>=34)
	game.held_touches.clear()
	game.using_touch=true
	for size in [80,100,125]:
		game.touch_size=size
		for i in 6:
			var box: Rect2=game.touch_box(i)
			assert(Rect2(0,0,512,288).encloses(box))
			for j in range(i): assert(not box.intersects(game.touch_box(j)))
	for i in 5:
		game.start_level(i)
		game.using_touch=i%2==0
		game.x=game.secret_x()
		game.camera_x=game.x-220
		game.feet=104
		game.secret_open=true
		game.clock=8.
		game.wave_from=game.x
		game.wave_at=7.85
		await render_page("field")
		game.open_quiz(1)
		assert(game.visual() and not game.experiment_correct())
		await render_page("quiz")
		if i==3:
			var press := InputEventScreenTouch.new()
			press.position=Vector2(240,103)
			press.pressed=true
			game._input(press)
			var drag := InputEventScreenDrag.new()
			drag.position=Vector2(240,143)
			game._input(drag)
			assert(game.experiment_correct())
		game.memory=i
		await render_page("memory")
		game.topic=i
		await render_page("journal")
	game.cleared=5
	game.suit=1
	game.bot_skin=2
	game.arena.show_pattern()
	for name in ["prologue","menu","device","gallery","wardrobe","badges","map","core","pattern","porch","ending","bonus","certificate"]:
		await render_page(name)
	return true

func run():
	var temp := FileAccess.create_temp(FileAccess.WRITE,"astra-signal-","cfg",true)
	if not temp:
		quit(1)
		return
	file=temp.get_path_absolute()
	temp.close()
	game=preload("res://Main.tscn").instantiate()
	game.save_path=file
	var silent := AudioStreamWAV.new()
	game.get_node("Music").stream=silent
	for track in ["Menu","Wilayah1","Wilayah2","Wilayah3","Wilayah4","Wilayah5","Pulang"]:
		game.cache["res://assets/Audio/Musik_"+track+".wav"]=silent
	root.add_child(game)
	game.draw.connect(func(): drawn[game.page]=true)
	var passed = await check()
	game.queue_free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if passed: print("Signal, projection, perfect dash, touch, labs and %d screens passed"%drawn.size())
	quit(0 if passed else 1)
