extends "res://scripts/education.gd"

const BANK = preload("res://assets/questions.tres")
const Guardian = preload("res://scripts/guardian.gd")
const PAUSABLE = ["field","quiz","guardian","core","arrival"]
var arena := Guardian.new()
const PROLOGUE_TIME = 6.2
const INTRO_TIME = 1.5
const ARRIVAL_TIME = 4.0
const ENDING_TIME = 8.0
const ARRIVAL_LINES = [
	"Astra, tiga terminal masih gelap. Ayo kita hidupkan lagi!",
	"Lihat jejak kuning itu! Kita harus menghindari hujan meteor.",
	"Untuk menyambung rasi, ambil tiga kristal bertanda bintang emas.",
	"Gerhana mendekat. Cari zona biru untuk menghemat oksigen.",
	"Nyalakan lima bintang rasi. Penjaga Inti menunggu kita di kubah!"
]
var save_path := "user://astrastarquest.cfg"
var save_error := ""
var save_locked := false
var fullscreen := false
var paused_page := "field"
var opened_at := 0.0
var rating := 0
const BADGES = [
	["Penjelajah Pertama", "Selesaikan misi pertama."],
	["Astronom Cerdas", "Jawab ketiga terminal dengan benar pada percobaan pertama."],
	["Kolektor Kristal", "Kumpulkan 14 kristal lapangan dalam satu misi."],
	["Penyelamat Galaksi", "Selesaikan kelima misi."]
]
const STORIES = [
	"Saat pusat galaksi meredup, navigasi pesawat Astra mati. Ia mendarat darurat di Dataran Karat dan kehilangan jalur pulang ke Bumi.",
	"Bot-O menemukan jejak Pustaka Pengetahuan Semesta di lima wilayah. Ia menemani Astra dan mengambil kristal rendah di sepanjang jalan.",
	"Pulihkan terminal, bawa kristal ke kubah, dan buka kembali jalur pulang Astra."
]
var page := "intro"
var story := 0
var progress := ConfigFile.new()
var cleared := 0
var questions := []
var terminal := 0
var order := [0,1,2,3]
var remaining := 0.
var elapsed := 0.
var menu_selection: Button
const MAP_POINTS = [Vector2(92,115),Vector2(179,99),Vector2(264,114),Vector2(340,91),Vector2(420,104)]
var map_selection := 0
var timed_out := false
var moon_y := 103.
var dragging := false
var correct := false
var feedback := ""
var core_step := 0
var atlas_return := "menu"

func _ready():
	using_touch=DisplayServer.is_touchscreen_available()
	get_tree().auto_accept_quit=false
	get_window().close_requested.connect(close_game)
	get_window().focus_exited.connect(pause_game)
	var result := progress.load(save_path)
	if result not in [OK,ERR_FILE_NOT_FOUND] or not valid_progress():
		progress.clear()
		save_locked=true
		save_error="Data tidak terbaca. File lama dilindungi, sesi ini tidak disimpan."
	cleared=clampi(int(progress.get_value("misi","selesai",0)),0,5)
	transmission_read=bool(progress.get_value("cerita","sinyal_bumi",false))
	muted=bool(progress.get_value("audio","hening",false))
	music_volume=clampi(int(progress.get_value("audio","musik",100)),0,100)
	effects_volume=clampi(int(progress.get_value("audio","efek",100)),0,100)
	reduce_shake=bool(progress.get_value("layar","kurangi_guncangan",false))
	fullscreen=not OS.has_feature("web") and bool(progress.get_value("layar","penuh",false))
	if fullscreen: get_window().mode=Window.MODE_FULLSCREEN
	var cross := InputEventJoypadButton.new()
	cross.device = -1
	cross.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept",cross): InputMap.action_add_event("ui_accept", cross)
	quiz_requested.connect(open_quiz)
	rescue_requested.connect(rescue)
	dome_reached.connect(at_dome)
	transmission_requested.connect(read_transmission)
	show_page("prologue")

func valid_progress() -> bool:
	for section in ["misi","rekor","bintang","audio","layar","cerita","pencapaian","latihan","rapor"]:
		if not progress.has_section(section): continue
		for key_name in progress.get_section_keys(section):
			var value = progress.get_value(section,key_name)
			if section=="rapor":
				if not value is Array or value.size() not in [2,3] or not value[0] is int or not value[1] is int: return false
				if value.size()==3 and not value[2] is String: return false
				if value[0]<0 or value[0]>3 or value[1]<3-value[0]: return false
			elif section in ["misi","rekor","bintang"] or (section=="audio" and key_name in ["musik","efek"]):
				if not value is int: return false
			elif not value is bool: return false
	return true

func save_progress() -> bool:
	if save_locked: return false
	var pending := save_path+".tmp"
	var result := progress.save(pending)
	if result==OK:
		result=DirAccess.rename_absolute(pending,save_path)
	save_error="" if result==OK else "Gagal menyimpan. Perubahan hanya berlaku dalam sesi ini."
	return result==OK

func reset_progress():
	if save_locked: return
	var previous := progress.encode_to_text()
	for section in ["misi","rekor","cerita","bintang","pencapaian","latihan","rapor"]:
		if progress.has_section(section): progress.erase_section(section)
	if save_progress():
		cleared=0
		transmission_read=false
	else:
		progress.parse(previous)
	show_page("settings")

func best_stars(n: int) -> int:
	if n>=cleared: return 0
	# A maximum score also proves all field crystals were collected in a legacy save.
	var legacy := 2 if int(progress.get_value("rekor",str(n),0))==14+3*(3+n) else 1
	return clampi(int(progress.get_value("bintang",str(n),legacy)),1,3)

func achieved(i: int) -> bool:
	match i:
		0: return cleared>=1
		1: return progress.get_value("pencapaian","astronom",false)
		2:
			for n in cleared:
				if int(progress.get_value("rekor",str(n),0))==14+3*(3+n): return true
			return false
		_: return cleared==5

func close_game():
	set_physics_process(false)
	set_process_input(false)
	$Music.stop()
	$Effects.stop()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()

func show_page(next: String):
	held_touches.clear()
	var entering_menu := next=="menu" and page!="menu"
	opened_at=elapsed
	page=next
	dragging=false
	for child in $Interface.get_children():
		$Interface.remove_child(child)
		child.queue_free()
	match page:
		"prologue","intro","menu","map": music("Menu")
		"orbit": music("Pulang")
	match page:
		"prologue": button(418,7,82,24,"Lewati",show_page.bind("menu"))
		"menu":
			button(279,102,204,33,"MULAI MISI",show_page.bind("map"),true,16)
			button(279,140,204,23,"ENSIKLOPEDIA",open_atlas,true,12)
			button(279,166,204,23,"CERITA",start_story,true,12)
			button(279,192,204,23,"CARA BERMAIN",show_page.bind("guide"),true,12)
			button(279,218,204,23,"KREDIT",show_page.bind("credits"),true,12)
			button(279,244,204,23,"PENGATURAN",show_page.bind("settings"),true,12)
			var menu_font: Font = asset("UI/Judul/AstraPixel",".fnt")
			menu_selection = $Interface.get_child(0)
			for child in $Interface.get_children():
				var b: Button = child
				var primary := b.get_index()==0
				b.add_theme_font_override("font",menu_font)
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.mouse_entered.connect(func(): menu_selection = b)
				b.mouse_exited.connect(func():
					if menu_selection==b and not b.has_focus():
						menu_selection = get_viewport().gui_get_focus_owner() as Button
				)
				b.focus_entered.connect(func(): menu_selection = b)
				for state in ["normal","hover","pressed","focus"]:
					var box: StyleBoxFlat = b.get_theme_stylebox(state)
					box.bg_color = GOLD if primary else Color("#16162c")
					box.content_margin_left = 16
					box.set_border_width_all(0)
					if state=="hover" or state=="pressed":
						box.bg_color = Color("#fff0b3") if primary else Color("#292547")
					box.border_color = Color("#c18037") if primary else Color("#47436e")
					box.border_width_bottom = 3 if primary else 1
					if state=="focus":
						box.border_color = INK if primary else CYAN
						box.set_border_width_all(1)
				for color_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
					b.add_theme_color_override(color_name,INK if primary else Color("#e4f7ff"))
			if entering_menu:
				for b in $Interface.get_children():
					b.modulate = Color(Color.WHITE,0)
					b.create_tween().tween_property(b,"modulate",Color.WHITE,.2).set_delay(b.get_index()*.045)
		"settings":
			for i in 2:
				button(247,57+i*32,32,24,"−",change_volume.bind(i,-10),true,15)
				button(403,57+i*32,32,24,"+",change_volume.bind(i,10),true,15)
			button(77,124,358,23,"",toggle_audio).name="Sound"
			button(77,152,358,23,"",toggle_fullscreen).name="Fullscreen"
			button(77,180,358,23,"",toggle_shake).name="Shake"
			update_settings()
			button(77,222,165,27,"Hapus progres",show_page.bind("confirm_reset"),not save_locked)
			accent_button(button(270,222,165,27,"Kembali",show_page.bind("menu")))
		"confirm_reset":
			accent_button(button(91,176,154,28,"Batal",show_page.bind("settings")))
			button(267,176,154,28,"Hapus progres",reset_progress)
		"badges":
			accent_button(button(161,232,190,25,"Kembali ke peta",show_page.bind("map")))
		"report":
			var review := review_topic()
			var label: String = "Ulas "+TOPICS[review] if review>=0 else "Ensiklopedia"
			accent_button(button(154,235,204,26,label,open_atlas))
			button(28,235,116,26,"Peta misi",show_page.bind("map"))
			if cleared==5: button(368,235,116,26,"Putar akhir",show_page.bind("orbit"))
		"atlas":
			for i in TOPICS.size():
				var label: String = ("✓  " if puzzle_done(i) else "%02d  "%(i+1))+TOPICS[i]
				var tab: Button = button(25,57+33*i,139,28,label,select_topic.bind(i))
				tab.alignment=HORIZONTAL_ALIGNMENT_LEFT
				if i==topic: accent_button(tab)
			button(25,233,139,26,"Kembali",show_page.bind(atlas_return))
			button(180,233,140,26,"Baca konsep" if observation else "Pengamatan",toggle_observation)
			accent_button(button(327,233,159,26,"Ulangi teka-teki" if puzzle_done(topic) else "Main teka-teki",start_puzzle))
			$Interface.get_child(topic).grab_focus()
		"puzzle": puzzle_buttons()
		"map":
			map_selection = mini(cleared,4)
			for i in 5:
				var point: Vector2 = MAP_POINTS[i]
				var node: Button = button(point.x-15,point.y-15,30,30,"✓" if i<cleared else "●" if i==cleared else "",start_level.bind(i),i<=cleared,14)
				node.tooltip_text = TITLES[i] if i<=cleared else TITLES[i]+" · Terkunci"
				if i>cleared: node.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
				else:
					for state in ["normal","hover","pressed","focus"]:
						var box: StyleBoxFlat = node.get_theme_stylebox(state)
						box.set_corner_radius_all(12)
				node.mouse_entered.connect(func(): map_selection=i)
				node.focus_entered.connect(func(): map_selection=i)
			var badges: Button = button(35,240,104,25,"Pencapaian",show_page.bind("badges"))
			var atlas: Button = button(147,240,105,25,"Ensiklopedia",open_atlas)
			var report: Button = button(260,240,105,25,"Rapor belajar",show_page.bind("report"))
			var back: Button = button(373,240,101,25,"Menu utama",show_page.bind("menu"))
			for i in range(mini(cleared,4)+1):
				var node: Button = $Interface.get_child(i)
				node.focus_neighbor_left = node.get_path_to($Interface.get_child(maxi(i-1,0)))
				node.focus_neighbor_right = node.get_path_to($Interface.get_child(mini(i+1,mini(cleared,4))))
				node.focus_neighbor_bottom = node.get_path_to([badges,atlas,report,report,back][i])
			for control in [badges,atlas,report,back]:
				control.focus_neighbor_top=control.get_path_to($Interface.get_child(map_selection))
			$Interface.get_child(map_selection).grab_focus()
		"story": button(170,215,172,27,"Lanjut" if story<2 else "Kembali",next_story)
		"guide":
			button(74,215,172,27,"Peralatan dan peta",show_page.bind("gear"))
			button(266,215,172,27,"Kembali",show_page.bind("menu"))
		"gear": button(170,215,172,27,"Kembali",show_page.bind("guide"))
		"credits": button(170,215,172,27,"Kembali",show_page.bind("menu"))
		"arrival": button(418,7,82,24,"Lewati",show_page.bind("field"))
		"field": button(459,8,44,21,"Jeda",pause_game,true,10)
		"transmission": button(154,194,204,29,"Kembali menjelajah",resume_game)
		"pause","rescue":
			button(154,103,204,29,"Lanjutkan" if page=="pause" else "Kembali ke checkpoint",resume_game)
			button(154,143,204,29,"Ulangi misi",start_level.bind(stage))
			button(154,182,204,29,"Menu utama",show_page.bind("menu"))
		"quiz":
			if visual(): button(175,235,162,27,"Uji posisi",answer.bind(0))
			else:
				for j in 4:
					var label := "%d.   %s"%[j+1,questions[terminal].pilihan[order[j]]]
					var choice: Button = button(46,125+j*35,420,33,label,answer.bind(j),true,12)
					choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
					for state in ["normal","hover","pressed","focus"]:
						choice.get_theme_stylebox(state).content_margin_left = 13
		"feedback": button(175,221,162,27,"Penyelamatan" if oxygen<=0 else "Lanjut" if correct else "Coba lagi",continue_feedback)
		"guardian":
			if arena.state in ["ready","retry"]:
				accent_button(button(163,252,186,25,"Mulai" if arena.state=="ready" else "Ulangi tantangan",begin_guardian))
			else:
				for i in 3: button(55+146*i,242,110,30,"Jalur %d"%(i+1),choose_lane.bind(i))
				$Interface.get_child(arena.lane).grab_focus()
			button(452,7,50,22,"Jeda",pause_game,true,10)
		"core":
			for j in 3: button(56+j*137,193,126,31,["Bumi","Matahari","Bulan"][j],choose_core.bind(j))
		"summary":
			button(145,205,222,27,"Lihat catatan misi",next_mission)
			button(180,239,152,22,"Pilih misi",show_page.bind("map"))
		"recap":
			button(221,224,224,28,"Lanjut ke "+TITLES[stage+1] if stage<4 else "Temukan jalan pulang",finish_recap)
			button(67,224,145,28,"Ensiklopedia",open_atlas)
		"orbit": button(167,230,178,25,"Pulang ke Bumi",show_page.bind("ending"))
		"ending": button(418,7,82,24,"Lewati",show_page.bind("home"))
		"home":
			button(86,232,164,25,"Buka rapor",show_page.bind("report"))
			button(262,232,164,25,"Pilih misi lagi",show_page.bind("map"))
	if page not in ["map","field","atlas"] and not (page=="guardian" and arena.state not in ["ready","retry"]): focus_first()
	if page in ["story","pause","rescue","feedback","summary","recap","orbit","home","transmission"] or (page=="quiz" and visual()):
		accent_button($Interface.get_child(0))
	if page not in ["intro","menu","pause","quiz","feedback","guardian","core","atlas","puzzle"]:
		modulate=Color(.62,.62,.78)
		create_tween().tween_property(self,"modulate",Color.WHITE,.16)
	queue_redraw()

# stik PS4: D-pad pindah tombol, Silang menekan (ui_accept bawaan Godot)
func focus_first():
	if page=="field": return
	for b in $Interface.get_children():
		if b is Button and not b.disabled and not b.is_queued_for_deletion():
			b.grab_focus()
			return

func update_settings():
	if page!="settings": return
	$Interface/Sound.text="Suara   ·   "+("Mati" if muted else "Aktif")
	$Interface/Fullscreen.text="Layar penuh   ·   "+("Ya" if fullscreen else "Tidak")
	$Interface/Shake.text="Kurangi guncangan   ·   "+("Ya" if reduce_shake else "Tidak")

func save_settings():
	progress.set_value("audio","hening",muted)
	progress.set_value("audio","musik",music_volume)
	progress.set_value("audio","efek",effects_volume)
	progress.set_value("layar","penuh",fullscreen)
	progress.set_value("layar","kurangi_guncangan",reduce_shake)
	apply_volume()
	update_settings()
	save_progress()

func change_volume(channel: int,delta: int):
	if channel==0: music_volume=clampi(music_volume+delta,0,100)
	else: effects_volume=clampi(effects_volume+delta,0,100)
	save_settings()

func toggle_audio():
	muted=not muted
	if muted: $Effects.stop()
	save_settings()

func toggle_fullscreen():
	fullscreen=not fullscreen
	get_window().mode=Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	save_settings()

func toggle_shake():
	reduce_shake=not reduce_shake
	save_settings()

func start_story(): story=0; show_page("story")
func next_story():
	story+=1
	show_page("story" if story<3 else "menu")

func start_level(n):
	reset_field(n)
	var pool := []
	var lab := {}
	for q in BANK.data:
		if q.misi==n+1:
			if q.get("mode","")=="visual": lab=q
			else: pool.append(q)
	pool.shuffle()
	questions=pool.slice(0,3)
	if n==3: questions[1]=lab
	core_step=0
	music("Eksplorasi")
	show_page("field" if page in ["pause","rescue"] else "arrival")

func visual(): return questions[terminal].get("mode","")=="visual"

func open_quiz(i):
	terminal=i
	order.shuffle()
	moon_y=103
	remaining=65 if visual() else 50-stage*2
	sound("Terminal")
	show_page("quiz")

func answer(idx):
	if page!="quiz": return
	var q: Dictionary=questions[terminal]
	timed_out=idx<0
	correct=idx>=0 and (absf(moon_y-143)<=2.8 if visual() else order[idx]==q.benar)
	if correct:
		solved[terminal]=true
		score+=3+stage
		if failures[terminal]==0: first_try+=1
		feedback=q.penjelasan
		sound("Benar")
	else:
		failures[terminal]+=1
		oxygen=maxf(0,oxygen-5)
		feedback=q.petunjuk
		sound("CobaLagi")
	show_page("feedback")

func continue_feedback():
	if oxygen<=0: rescue()
	elif correct:
		react_bot("happy")
		show_page("field")
	else: open_quiz(terminal)

func read_transmission():
	transmission_read=true
	progress.set_value("cerita","sinyal_bumi",true)
	save_progress()
	sound("Terminal")
	show_page("transmission")

func rescue():
	sound("OksigenHabis")
	show_page("rescue")

func pause_game():
	if page in PAUSABLE:
		paused_page="field" if page=="arrival" else page
		show_page("pause")

func resume_game():
	if page=="pause":
		show_page(paused_page)
	else:
		if page=="rescue": recover()
		show_page("field")

func at_dome():
	if stage==4:
		core_step=0
		hint=""
		arena=Guardian.new()
		show_page("guardian")
	else: complete_level()

func begin_guardian():
	arena=Guardian.new()
	arena.next_wave()
	sound("Terminal")
	show_page("guardian")

func choose_lane(i: int):
	var previous := arena.lane
	arena.move_to(i)
	$Interface.get_child(arena.lane).grab_focus()
	if previous!=arena.lane: sound("Jetpack",-7,1.55)

func advance_guardian(dt: float):
	var previous := arena.state
	arena.advance(dt)
	if previous==arena.state: return
	match arena.state:
		"caught": sound("Kristal",0,1.+arena.stars*.12)
		"miss": sound("Bahaya")
		"fall": sound("Terminal",-6,1.25)
		"retry": show_page("guardian")
		"clear":
			sound("Benar")
			show_page("core")

func choose_core(j):
	if page!="core": return
	if j==[1,0,2][core_step]:
		core_step+=1
		hint="Simpul tersambung."
		sound("Kristal")
		if core_step==3:
			complete_level()
	else:
		core_step=0
		hint="Mulai dari sumber cahaya, lalu planet yang menghalanginya."
		sound("CobaLagi")
	queue_redraw()

func complete_level():
	rating=1+int(first_try==3)+int(collected.count(true)==14)
	# Keep the last completed run separate from all-time scores and stars.
	var result := [first_try,failures[0]+failures[1]+failures[2]]
	# Match the missed question by text so shuffling the bank cannot change the feedback.
	if failures.max()>0: result.append(questions[failures.find(failures.max())].soal)
	progress.set_value("rapor",str(stage),result)
	progress.set_value("bintang",str(stage),maxi(rating,best_stars(stage)))
	if first_try==3: progress.set_value("pencapaian","astronom",true)
	cleared=maxi(cleared,stage+1)
	progress.set_value("misi","selesai",cleared)
	progress.set_value("rekor",str(stage),maxi(score,int(progress.get_value("rekor",str(stage),0))))
	save_progress()
	sound("Restorasi" if stage==4 else "MisiSelesai")
	show_page("summary")

func next_mission():
	show_page("recap")

func finish_recap():
	if stage<4: start_level(stage+1)
	else: show_page("orbit")

func open_atlas():
	atlas_return=page
	match page:
		"report": select_topic(maxi(0,review_topic()))
		"recap": select_topic(stage)
		"map": select_topic(map_selection)
		_: select_topic(0)

func last_result(i: int) -> Array:
	return progress.get_value("rapor",str(i),[]) if i<cleared else []

func review_topic() -> int:
	var weakest := -1
	var fewest_correct := 3
	var retries := 0
	for i in TOPICS.size():
		var row := last_result(i)
		if row.is_empty(): continue
		if row[0]<fewest_correct or (row[0]==fewest_correct and row[1]>retries):
			weakest=i
			fewest_correct=row[0]
			retries=row[1]
	if weakest>=0: return weakest
	for i in TOPICS.size():
		if not puzzle_done(i): return i
	return -1

func report_tip(i: int) -> String:
	if i<0: return "Semua latihan selesai. Kamu bisa membuka kembali materi di ensiklopedia."
	var row := last_result(i)
	if row.size()==3:
		for question in BANK.data:
			if question.misi==i+1 and question.soal==row[2]: return "Bot-O: "+question.penjelasan
	if not row.is_empty() and row[0]<3: return "Bot-O: Coba pelajari kembali topik "+TOPICS[i]+"."
	return "Bot-O: Coba teka-teki "+TOPICS[i]+" di ensiklopedia."

func select_topic(i: int):
	topic=i
	observation=false
	show_page("atlas")

func toggle_observation():
	observation=not observation
	$Interface.get_child(TOPICS.size()+1).text="Baca konsep" if observation else "Pengamatan"
	sound("Terminal",-10,1.25)

func puzzle_done(i: int) -> bool:
	return progress.get_value("latihan",str(i),false)

func start_puzzle():
	puzzle_won=false
	puzzle_step=0
	puzzle_msg=""
	model_position=3 if topic==3 else 2
	motion_start=-1.
	swap_slot=-1
	if topic==0:
		planet_slots.shuffle()
		if planet_slots==[0,1,2,3]: planet_slots.reverse()
	show_page("puzzle")

func puzzle_buttons():
	if puzzle_won:
		accent_button(button(169,237,174,26,"Kembali ke materi",show_page.bind("atlas")))
		button(354,237,110,26,"Main lagi",start_puzzle)
		return
	match topic:
		0:
			for i in 4:
				button(87+i*94,177,88,25,PLANETS[planet_slots[i]],pick_planet.bind(i))
		2:
			for i in PUZZLE_STARS.size():
				var at: Vector2 = PUZZLE_STARS[i]
				var star: Button = button(at.x-12,at.y-12,24,24,"★",pick_star.bind(i),true,14)
				star.add_theme_color_override("font_color",GOLD)
		_:
			var labels: Array = [[],["↶  Putar kiri","Putar kanan  ↷"],[],["↑  Naik","Turun  ↓"],["←  Mundur","Maju  →"]][topic]
			for i in 2: button(71+i*127,178,116,25,labels[i],move_model.bind(i*2-1))
			accent_button(button(325,178,116,25,"Uji posisi",check_model))
	button(46,237,112,26,"Kembali",show_page.bind("atlas"))
	button(354,237,112,26,"Ulangi",start_puzzle)

func pick_planet(i: int):
	if swap_slot<0:
		swap_slot=i
		puzzle_msg="Pilih planet lain untuk bertukar tempat."
		return
	if i!=swap_slot:
		swapped=Vector2i(i,swap_slot)
		motion_start=elapsed-opened_at
		var first: int = planet_slots[swap_slot]
		planet_slots[swap_slot]=planet_slots[i]
		planet_slots[i]=first
		for j in [i,swap_slot]: $Interface.get_child(j).text=PLANETS[planet_slots[j]]
	swap_slot=-1
	if planet_slots==[0,1,2,3]:
		win_puzzle()
		return
	var count := 0
	for slot in 4:
		if planet_slots[slot]==slot: count+=1
	puzzle_msg="%d dari 4 planet sudah di posisi yang tepat."%count

func pick_star(i: int):
	if i!=puzzle_step:
		puzzle_msg="Ikuti contoh dari kiri ke kanan. Cari bintang yang berpendar."
		return
	puzzle_step+=1
	puzzle_msg=""
	$Interface.get_child(i).text=str(puzzle_step)
	if puzzle_step==5: win_puzzle()
	else: sound("Kristal",-5,1.+puzzle_step*.1)

func move_model(direction: int):
	puzzle_msg=""
	model_from=model_pose(elapsed-opened_at)
	motion_start=elapsed-opened_at
	if topic==3: model_position=clampi(model_position+direction,-3,3)
	else: model_position=posmod(model_position+direction,8)

func check_model():
	match topic:
		1:
			if model_position!=(4 if puzzle_step==0 else 0):
				puzzle_msg="Arahkan rover tepat ke Matahari." if puzzle_step==0 else "Cari titik paling jauh dari Matahari."
				return
		3:
			var offset := absi(model_position)
			if (puzzle_step==0 and offset!=0) or (puzzle_step==1 and offset not in [1,2]):
				puzzle_msg="Cari bagian bayangan yang paling gelap." if puzzle_step==0 else "Cari daerah ungu muda di tepi bayangan."
				return
		4:
			if model_position!=0:
				puzzle_msg="Tempatkan Bumi di antara Matahari dan Bulan."
				return
	if puzzle_step==0 and topic!=4:
		puzzle_step=1
		puzzle_msg="Tepat! Sekarang coba posisi kedua."
		sound("Kristal")
	else: win_puzzle()

func win_puzzle():
	puzzle_won=true
	motion_start=0. if topic==0 else -1.
	if not puzzle_done(topic):
		progress.set_value("latihan",str(topic),true)
		save_progress()
	sound("Benar")
	show_page("puzzle")

func _physics_process(dt):
	elapsed+=dt
	var t := elapsed-opened_at
	match page:
		"prologue":
			if t-dt<.35 and t>=.35: sound("Jetpack",-5,.72)
			if t-dt<1.55 and t>=1.55: sound("Bahaya",-3,1.3)
			if t-dt<1.9 and t>=1.9: sound("Bahaya",-5)
			if t-dt<3.5 and t>=3.5: sound("Jetpack",-3,.6)
			if t-dt<4.5 and t>=4.5: sound("Pijakan",0,.52)
			if t>=PROLOGUE_TIME: show_page("intro")
		"intro":
			if t-dt<.84 and t>=.84: sound("Pijakan",-5)
			if t>=INTRO_TIME: show_page("menu")
		"menu":
			var cycle := fmod(t,7.2)
			if cycle-dt<.68 and cycle>=.68: sound("Jetpack",-13)
			if cycle-dt<2.35 and cycle>=2.35: sound("Kristal",-13)
			if cycle-dt<5.36 and cycle>=5.36: sound("Pijakan",-7)
		"arrival":
			if t-dt<.36 and t>=.36: sound("Jetpack",-8)
			if t-dt<1.45 and t>=1.45: sound("Terminal",-8)
			if t>=ARRIVAL_TIME: show_page("field")
		"ending":
			if t-dt<.62 and t>=.62: sound("Jetpack",-4,.68)
			if t-dt<2.5 and t>=2.5: sound("Checkpoint",-6,1.18)
			if t-dt<3.85 and t>=3.85: sound("Jetpack",-6,.75)
			if t-dt<6.1 and t>=6.1: sound("Pijakan",-1,.62)
			if t-dt<6.65 and t>=6.65: sound("Terminal",-5,1.2)
			if t>=ENDING_TIME: show_page("home")
		"home":
			if t-dt<.3 and t>=.3: sound("Pijakan",-12,1.35)
			if t-dt<.6 and t>=.6: sound("Pijakan",-12,1.25)
			if t-dt<.9 and t>=.9: sound("MisiSelesai",-4)
		"field": advance(dt)
		"guardian": advance_guardian(dt)
		"quiz":
			remaining-=dt
			if remaining<=0: answer(-1)
			elif visual():
				var ly := stick(JOY_AXIS_LEFT_Y)
				moon_y=clampf(moon_y+(int(key(KEY_DOWN) or pad(JOY_BUTTON_DPAD_DOWN) or ly>.5)-int(key(KEY_UP) or pad(JOY_BUTTON_DPAD_UP) or ly<-.5))*72*dt,102,172)
	queue_redraw()

func _input(event):
	if event is InputEventScreenTouch:
		using_touch=true
		using_pad=false
		if page=="field":
			touch_field(event)
			if event.position.y>40: get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>.5):
		using_pad=true
		using_touch=false
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad=false
		if event is InputEventKey: using_touch=false
	if page=="guardian" and arena.state=="fall" and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for i in 3:
			if Rect2(Guardian.LANES[i]-55,120,110,90).has_point(event.position):
				choose_lane(i)
				get_viewport().set_input_as_handled()
				return
	if page in ["atlas","puzzle"] and (event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_B and event.pressed)):
		show_page("atlas" if page=="puzzle" else atlas_return)
		get_viewport().set_input_as_handled()
		return
	if page in ["prologue","intro","arrival","ending"] and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		show_page({"arrival":"field","ending":"home"}.get(page,"menu"))
		get_viewport().set_input_as_handled()
		return
	if page=="quiz" and visual():
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed and event.position.distance_to(Vector2(240,moon_y))<=18
		elif event is InputEventMouseMotion and dragging:
			moon_y=clampf(event.position.y,102,172)
	if event is InputEventJoypadButton and event.pressed:
		var j=event.button_index
		if j==JOY_BUTTON_START and (page in PAUSABLE or page=="pause"):
			if page=="pause": resume_game()
			else: pause_game()
			get_viewport().set_input_as_handled()
			return
		if page!="field" and get_viewport().gui_get_focus_owner()==null and j!=JOY_BUTTON_START:
			focus_first()
			get_viewport().set_input_as_handled()
			return
		match page:
			"guardian":
				if arena.state in ["ready","retry"] or j not in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]: return
				choose_lane(arena.lane+(-1 if j==JOY_BUTTON_DPAD_LEFT else 1))
			"field":
				match j:
					JOY_BUTTON_Y: interact()
					JOY_BUTTON_A: request_jump()
					JOY_BUTTON_LEFT_SHOULDER: request_dash()
					_: return
			_: return
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	var k=event.keycode
	if k in [KEY_ESCAPE,KEY_P] and (page in PAUSABLE or page=="pause"):
		if page=="pause": resume_game()
		else: pause_game()
		get_viewport().set_input_as_handled()
		return
	if k==KEY_ESCAPE and page in ["map","guide","gear","story","credits","settings","confirm_reset","badges","report"]:
		show_page({"confirm_reset":"settings","badges":"map","report":"map","gear":"guide"}.get(page,"menu"))
		get_viewport().set_input_as_handled()
		return
	match page:
		"guardian":
			if arena.state in ["ready","retry"]: return
			match k:
				KEY_LEFT,KEY_A: choose_lane(arena.lane-1)
				KEY_RIGHT,KEY_D: choose_lane(arena.lane+1)
				KEY_1,KEY_2,KEY_3: choose_lane(k-KEY_1)
				_: return
		"field":
			match k:
				KEY_E: interact()
				KEY_W,KEY_UP: request_jump()
				KEY_SHIFT: request_dash()
				KEY_SPACE: pass
				_: return
		"quiz":
			if visual() and k in [KEY_ENTER,KEY_KP_ENTER]: answer(0)
			elif not visual() and k>=KEY_1 and k<=KEY_4: answer(k-KEY_1)
			else: return
		_: return
	get_viewport().set_input_as_handled()

func draw_ship(t: float, center: Vector2, pitch: float, zoom: float, returning:=false):
	draw_set_transform(center.round(),pitch,Vector2.ONE*zoom)
	var fault := not returning and t>=1.55
	var exhaust := Vector2(-44,2)
	if (not returning or t<6.1) and (not fault or (t<4.5 and sin(31*t)>.12)):
		var flame := 20+roundi(sin(t*39)*5)
		var color := Color("#ff8a44") if fault else CYAN
		glow(exhaust,Vector2(46,18),Color(color,.58))
		for i in 5:
			var length := flame-absi(i-2)*5
			draw_rect(Rect2(-44-length,-3+i*2,length,2),Color.WHITE if i==2 else color)
	if fault:
		for i in 14:
			var phase := fmod(t*(1.2+i%3*.4)+i/14.,1.)
			var trail := Vector2(-62*phase,(i%5-2)*5*phase) if t<4.5 else Vector2(-25*phase,-56*phase)
			var radius := 2+7*phase
			var pos := (exhaust+trail).round()
			draw_rect(Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2),Color(INK,.72*(1-phase)))
			if t<4.9: draw_rect(Rect2(pos,Vector2(3,2)),Color(GOLD,1-phase))
	# Twin landing skids, swept tail and the cockpit share the same pivot.
	for side in [-1,1]:
		draw_rect(Rect2(side*23-2,10,5,10),INK)
		draw_rect(Rect2(side*23-7,18,15,3),Color("#8996ae"))
	draw_colored_polygon(PackedVector2Array([Vector2(-38,-26),Vector2(-26,-26),Vector2(-8,-8),Vector2(-33,-5)]),GOLD)
	draw_rect(Rect2(-45,-6,14,16),INK)
	draw_rect(Rect2(-45,-4,4,12),Color("#ff7648") if fault else CYAN)
	draw_colored_polygon(PackedVector2Array([Vector2(-36,-12),Vector2(-9,-12),Vector2(0,-23),Vector2(15,-23),Vector2(30,-8),Vector2(44,-4),Vector2(50,4),Vector2(43,11),Vector2(24,16),Vector2(-30,16),Vector2(-39,8)]),INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-34,-9),Vector2(24,-9),Vector2(42,-2),Vector2(46,4),Vector2(25,12),Vector2(-29,12),Vector2(-36,6)]),Color("#bac8de"))
	draw_rect(Rect2(-33,5,64,6),Color("#596785"))
	draw_rect(Rect2(-35,-2,71,5),GOLD)
	draw_rect(Rect2(-28,-6,12,2),Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(-9,-3),Vector2(1,-20),Vector2(14,-20),Vector2(28,-5),Vector2(27,-2)]),Color("#155476"))
	draw_texture_rect_region(asset("Karakter/Frames/Astra_Jetpack/Astra_Jetpack_01",".png"),Rect2(-1,-19,19,16),Rect2(36,8,56,48))
	draw_line(Vector2(15,-20),Vector2(27,-7),CYAN,2)
	draw_colored_polygon(PackedVector2Array([Vector2(-6,2),Vector2(11,2),Vector2(-16,15),Vector2(-38,15)]),Color("#df8c3a"))
	draw_line(Vector2(-35,14),Vector2(-5,3),GOLD,2)
	draw_star(Vector2(-20,-1),5)
	var lamp := Color("#ff513c") if fault else CYAN
	draw_rect(Rect2(36,2,6,3),lamp)
	if not fault or sin(t*16)>0: glow(Vector2(39,3),Vector2(10,8),lamp)
	draw_set_transform(Vector2.ZERO)

func draw_prologue(t: float):
	var message := "Astra dan Bot-O sedang dalam perjalanan pulang ke Bumi."
	if t<3:
		draw_texture_rect_region(asset("Latar/Menu",".png"),Rect2(0,0,512,288),Rect2(8+t*16,0,288,162),Color(.64,.64,.8))
		for i in 55:
			var px := fposmod(i*137-t*(42+38*(i%5)),544)-16
			draw_rect(Rect2(floorf(px),i*59%288,2+i%5,1),Color(CYAN,.5))
		var fall := maxf(0,t-1.55)
		var pos := Vector2(-112+339*smoothstep(-.18,1.55,t)+135*fall*fall,122+6*sin(t*4)+96*fall*fall)
		var pitch := -.08+.51*smoothstep(1.55,2.65,t)
		if t>=1.55:
			message="Bot-O: Navigasi mati! Astra, kita kehilangan ketinggian!"
			if not reduce_shake: pitch+=.06*sin(t*23)
		draw_ship(t,pos,pitch,1.85)
	else:
		pic("Latar/DataranKarat",0,0,512,288)
		var down := minf(1,(t-3)/1.5)
		var skid := clampf((t-4.5)/.88,0,1)
		var px := -83+330*down+92*(1-pow(1-skid,2))
		var py := 64+151*down-6*sin(skid*PI*2)*(1-skid)
		draw_rect(Rect2(px-58,240,116,4),Color(INK,.7*down))
		if t>4.5:
			for i in 22:
				var age := clampf((t-4.5-i*.024)/.85,0,1)
				var dust := Vector2(px-25-i*2-age*(49+i*5),238-sin(PI*age)*(8+i%5*7))
				draw_rect(Rect2(dust.round(),Vector2(7+i%7,4+i%4)),Color("#e6aa64",.8*sin(PI*age)))
		draw_ship(t,Vector2(px,py),.36*(1-smoothstep(.44,1,down)),1.3)
		message="Astra: Bertahan, Bot-O! Kita mendarat di Dataran Karat."
	draw_rect(Rect2(0,0,512,38),INK)
	caption(16,0,380,38,"JALUR PULANG" if t<1.55 else "SINYAL HILANG" if t<3 else "PENDARATAN DARURAT",12,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	draw_rect(Rect2(0,249,512,39),INK)
	caption(12,249,488,39,message,12)
	draw_rect(Rect2(0,0,512,288),Color(INK,smoothstep(PROLOGUE_TIME-.4,PROLOGUE_TIME,t)))

# The intro and menu share a stage. The landing happens once, then the flight loops.
func draw_opening_crew(time: float):
	var cycle := fmod(maxf(0,time-INTRO_TIME),7.2)
	var rise := smoothstep(.68,2.04,cycle)
	var fall := smoothstep(3.74,5.36,cycle)
	var lift := rise-fall
	var reach := smoothstep(.98,2.46,cycle)-smoothstep(3.45,5.06,cycle)
	var astra := Vector2(65+108*reach,178-55*lift+4*lift*sin(time*4))
	var bot_follow := smoothstep(1.15,2.58,cycle)-smoothstep(3.91,5.65,cycle)
	var bot := Vector2(137+49*bot_follow,238-41*bot_follow)
	var arrival := smoothstep(0,.84,time)
	astra+=Vector2(-105*(1-arrival),-88*(1-arrival*arrival))
	var entry := smoothstep(0,1.32,time)
	bot+=Vector2(227*(1-entry),-54*sin(entry*PI)-34*(1-entry))

	var crystal := Vector2(215,98+roundi(4*sin(time*3)))
	var pulse := clampf((cycle-2.35)/.85,0,1)
	if pulse>0 and pulse<1:
		draw_arc(crystal,9+33*pulse,0,TAU,24,Color(CYAN,1-pulse),2)
		draw_line(crystal-Vector2(7,0),astra+Vector2(16,-27),Color(GOLD,sin(PI*pulse)),2)
	draw_circle(crystal,22+3*sin(time*3),Color(CYAN,.09))
	draw_circle(crystal,14,Color(CYAN,.12))
	pic("Dunia/Efek/Kristal/Kristal_%02d"%(int(time*8)%5),crystal.x-14,crystal.y-14,28,28)
	pic("Dunia/Objek/crystal",crystal.x-10,crystal.y-10,20,20)
	draw_rect(Rect2(46,177,38,3),Color(INK,.55*arrival*(1-lift)))
	draw_rect(Rect2(123,237,28,3),Color(INK,.55*entry*(1-bot_follow)))
	var reaction := cycle-2.77
	var bot_action := "fly" if entry<1 or bot_follow>0 else "idle"
	if reaction>=0 and reaction<BOT_REACTION_TIME: bot_action="happy"
	draw_bot(bot,time,bot_action,entry<1 or (cycle>3.91 and bot_follow>0),74,reaction)

	var landed := time-.84 if cycle<.68 else cycle-5.36
	if landed>=0 and landed<.35:
		var dust := landed/.35
		for i in 8:
			var offset := Vector2((-1 if i%2==0 else 1)*(9+dust*(12+3*i)),-sin(PI*dust)*(3+i%3*2))
			draw_rect(Rect2(astra+offset.round(),Vector2(3,2)),Color(GOLD,.8*(1-dust)))
		frame("Astra_Jump",8 if landed<.13 else 9,astra.x-52,astra.y-94,104)
	elif time<.84:
		frame("Astra_Jump",mini(7,4+int(arrival*4)),astra.x-52,astra.y-90,104)
	elif cycle>=.38 and cycle<.68:
		frame("Astra_Jump",int((cycle-.38)*10),13,84,104)
	elif cycle>=3.26 and cycle<3.65:
		frame("Astra_Jump",4+int((cycle-3.26)*7),astra.x-52,astra.y-85,104)
	elif lift>0:
		draw_flight(astra,time,(1-reach)*lift,cycle>3.45)
	elif cycle>=5.85 and cycle<7.05:
		draw_astra(astra,104,"Rentang",mini(7,int((cycle-5.85)*7)),"happy")
	else:
		draw_astra(astra,104,"Idle",int(time*5)%4,"blink" if cycle>.12 and cycle<.26 else "")

func draw_flight(at: Vector2,time: float,slope: float,returning:=false):
	var lean := (.06+.35*slope)*(-1 if returning else 1)
	draw_set_transform(at-Vector2(0,40),lean,Vector2(-1 if returning else 1,1))
	for i in 7:
		var spark := fmod(time*2.6+i/7.0,1.0)
		var ember := Vector2(-18+i*1.5,28+spark*(17+24*slope)).round()
		draw_rect(Rect2(ember,Vector2(2,4)),Color(CYAN if i%2 else GOLD,1-spark))
	frame("Astra_Jetpack",int(time*9)%4,-52,-49,104)
	draw_set_transform(Vector2.ZERO)

func draw_arrival(t: float):
	pic("Latar/"+BG[stage],0,0,512,288)
	var enter := smoothstep(.05,1.45,t)
	var depart := smoothstep(3.25,ARRIVAL_TIME,t)
	var pilot := Vector2(-42+161*enter+460*depart,189-14*enter+4*sin(t*4)-51*depart)
	var follow := smoothstep(.33,1.75,t)
	var bot := Vector2(-40+88*follow+515*smoothstep(3.42,ARRIVAL_TIME,t),199-15*follow+4*sin(t*5)-32*depart)
	match stage:
		0:
			pic("Dunia/Tiles/DataranKarat_Pijakan",272,207,92,36)
			prop("terminal",318,155,64,54)
			pilot.x+=70*smoothstep(1.35,3.2,t)
			bot.x+=65*smoothstep(1.7,3.4,t)
			for i in 3:
				var pulse := fmod(t*.8+i/3.0,1.0)
				draw_arc(Vector2(318,160),6+39*pulse,-2.5,-.64,18,Color(CYAN,1-pulse),2)
		1:
			pilot.y-=47*sin(PI*clampf((t-1.24)/1.25,0,1))
			bot.y-=44*sin(PI*clampf((t-1.62)/1.25,0,1))
			for i in 4:
				var age := fmod(t*.55+i*.25,1.0)
				var head := Vector2(265+i*65-160*age,10+214*age)
				draw_line(head,head+Vector2(26,-35),Color(GOLD,.5),2)
				pic("Dunia/Efek/Meteor/Meteor_%02d"%(int(t*12)%5),head.x-9,head.y-22,32,32)
		2:
			pilot.x+=103*smoothstep(1.3,3.1,t)
			pilot.y+=12*smoothstep(1.3,2.0,t)-30*smoothstep(2.2,3.3,t)
			bot.x+=80*smoothstep(1.65,3.25,t)
			for i in CONSTELLATION.size():
				var glow := smoothstep(.45+i*.4,.9+i*.4,t)
				var point: Vector2 = CONSTELLATION[i]
				if i>0: draw_line(CONSTELLATION[i-1],point,Color(CYAN,glow),2)
				if glow>0: draw_star(point,6*glow)
		3:
			var shade := smoothstep(.5,2.4,t)
			draw_rect(Rect2(0,0,512,288),Color(.04,.02,.12,.58*shade))
			draw_arc(Vector2(278,92),72+2*sin(t*5),0,TAU,72,Color(GOLD,shade),2)
			draw_circle(Vector2(278,92),69,Color(DEEP,shade))
			var shelter := Rect2(28,85,132,113)
			draw_rect(shelter,Color(CYAN,.17*shade))
			draw_rect(shelter,Color(CYAN,shade),false,2)
			pic("Dunia/Objek/canister",73,173,16,24)
		4:
			pilot.x+=60*smoothstep(1.25,2.9,t)
			bot.y-=50*smoothstep(1.25,2.9,t)
			bot.x+=43*smoothstep(1.25,2.9,t)
			for i in 5:
				var offset := Vector2.from_angle(t*1.2+i*TAU/5)*Vector2(85,49)
				draw_star(Vector2(264,101)+offset,5)
			draw_circle(Vector2(264,101),36+5*sin(t*5),Color(CYAN,.2))
	draw_flight(pilot,t,1-enter+depart)
	draw_bot(bot,t,"fly",false,72)
	draw_rect(Rect2(0,0,512,38),INK)
	caption(10,0,75,38,"MISI  0%d"%(stage+1),12,CYAN)
	heading(86,26,308,TITLES[stage].to_upper())
	draw_rect(Rect2(0,224,512,64),INK)
	draw_rect(Rect2(0,224,512*t/ARRIVAL_TIME,2),CYAN)
	caption(24,230,464,18,"BOT-O",11,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	caption(24,246,464,34,ARRIVAL_LINES[stage],12,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)

func draw_porch(lit: bool):
	draw_rect(Rect2(418,142,60,32),Color("#413259"))
	draw_colored_polygon(PackedVector2Array([Vector2(407,145),Vector2(447,119),Vector2(489,145)]),INK)
	draw_rect(Rect2(440,153,15,21),INK)
	for left in [423,461]:
		draw_rect(Rect2(left,151,11,10),GOLD if lit else INK)
		draw_rect(Rect2(left+5,151,1,10),INK)
	if lit:
		glow(Vector2(447,149),Vector2(37,26),Color(GOLD,.65+.1*sin(elapsed*3)))
		draw_rect(Rect2(444,147,6,4),Color.WHITE)

func draw_ending(t: float):
	var message := "Bot-O: Kelima wilayah sudah menyala. Jalur ke Bumi aman!"
	if t<3.5:
		var u := clampf(t/3.5,0,1)
		var zoom := smoothstep(0,1,u)
		var view := Rect2(85*zoom,31*zoom,512-160*zoom,288-90*zoom)
		draw_texture_rect_region(asset("Latar/OrbitBumi",".png"),Rect2(0,0,512,288),view)
		for i in 36:
			var star := Vector2(fposmod(i*173-t*(47+i%5*11),532)-10,38+hash01(i,29)*166)
			draw_line(star,star+Vector2(9,0),Color(CYAN,.28),1)
		var arc := Vector2(-76+558*u,178-87*sin(PI*u))
		draw_ship(t,arc,atan2(-87*PI*cos(PI*u),558),.4+1.18*sin(PI*u),true)
		if t>1.9: message="Astra: Sekarang aku tahu jalan pulang."
	else:
		pic("Latar/PulangKeBumi",0,0,512,288)
		for i in 6:
			var p := Vector2(fposmod(i*139-(t-3.5)*(18+5*i),612)-80,60+i*13)
			draw_rect(Rect2(p,Vector2(72,5)),Color(Color.WHITE,.4))
			draw_rect(Rect2(p+Vector2(16,-4),Vector2(32,5)),Color(Color.WHITE,.32))
		draw_porch(t>=6.1)
		var descent := clampf((t-3.5)/2.6,0,1)
		var settle := clampf((t-6.1)/.58,0,1)
		var px := -75+295*descent*(2-descent)+15*settle*(2-settle)
		var py := 61+142*smoothstep(0,1,descent)-5*sin(PI*settle)
		draw_rect(Rect2(110,229,260,8),INK)
		for i in 9: draw_rect(Rect2(115+30*i,230,10,2),GOLD)
		draw_rect(Rect2(px-68,227,136,4),Color(INK,.65*descent))
		if t>=6.1:
			for i in 22:
				var age := clampf((t-6.1-i*.012)/.85,0,1)
				var dust := Vector2(220+(1 if i%2==0 else -1)*(25+age*(58+3*i)),225-sin(PI*age)*(7+i%5*4))
				draw_rect(Rect2(dust.round(),Vector2(7,3)),Color(GOLD,.7*sin(PI*age)))
		draw_ship(t,Vector2(px,py),.32*sin(PI*descent)-.08*sin(PI*settle),1.24,true)
		if t>=6.5:
			var exit_ship := smoothstep(6.5,7.8,t)
			var bot := Vector2(px+11+104*exit_ship,py-8-62*sin(PI*exit_ship*.82))
			draw_bot(bot,t,"fly",false,29+22*exit_ship)
		message="Bot-O: Kita sudah melewati awan. Bersiap mendarat!"
		if t>=6.1: message="Astra: Itu lampu teras Ibu!" if transmission_read else "Astra: Kita sudah di rumah!"
	draw_rect(Rect2(0,0,512,38),INK)
	caption(16,0,380,38,"ORBIT BUMI" if t<3.5 else "KEMBALI KE BUMI",12,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	draw_rect(Rect2(0,249,512,39),INK)
	caption(10,249,492,39,message,12)
	var fade := maxf(1-smoothstep(0,.32,absf(t-3.5)),smoothstep(ENDING_TIME-.35,ENDING_TIME,t))
	draw_rect(Rect2(0,0,512,288),Color(INK,fade))

func draw_reunion(t: float):
	draw_porch(true)
	var arrive := smoothstep(0,.9,t)
	var cheer := clampf((t-.9)/1.2,0,1)
	var hop := sin(cheer*PI)
	var astra := Vector2(120+103*arrive,171-17*hop)
	var bot := Vector2(388-89*arrive,171-16*(1-arrive))
	draw_rect(Rect2(178,169,156,5),INK)
	if arrive<1:
		frame("Astra_Walk",int(t*10)%6,astra.x-52,77,104)
		draw_bot(bot,t,"fly",true,84)
	else:
		draw_astra(astra,104,"Rentang",mini(7,int(cheer*8)),"happy" if cheer<1 else "blink" if fmod(t,3)<.14 else "")
		draw_bot(bot,t,"happy" if t<1.8 else "idle",true,84,t-.9)
		for i in 5:
			var star_age := t-.9-.14*i
			if star_age<=0: break
			var point := Vector2(172+42*i,32+5*abs(i-2)+2*sin(t*3+i))
			draw_circle(point,14,Color(GOLD,.18))
			draw_star(point,9*smoothstep(0,.22,star_age))
		if cheer<1:
			for i in 24:
				var spark := Vector2(260,103)+Vector2.from_angle(i*TAU/24)*cheer*(70+14*(i%4))
				draw_rect(Rect2(spark.round(),Vector2(3,4)),Color(GOLD if i%2 else CYAN,1-cheer))

func draw_main_menu(time: float):
	pic("Latar/Menu",0,0,512,288)
	for i in 3:
		var flight := fmod(time+i*1.4+0.3,5.0)
		if flight<1.25:
			var star := Vector2(251-i*46-70*flight,16+i*12+42*flight).round()
			var glow := sin(PI*flight/1.25)
			draw_line(star,star+Vector2(24,-14),Color(CYAN,0.65*glow),2)
			draw_rect(Rect2(star,Vector2(3,3)),Color(GOLD,glow))

	draw_opening_crew(time)

	var reveal := smoothstep(.12,1.15,time)
	draw_set_transform(Vector2(ceilf(309*(1-reveal)),0))
	var shade := Color(0.038,0.04,0.105,0.96)
	draw_polygon(PackedVector2Array([Vector2(206,0),Vector2(265,0),Vector2(265,288),Vector2(206,288)]),
		PackedColorArray([Color(shade,0),shade,shade,Color(shade,0)]))
	draw_rect(Rect2(265,0,247,288),shade)
	var title_alpha := smoothstep(.28,1.15,time)
	var font: Font = asset("UI/Judul/AstraPixel",".fnt")
	draw_string(font,Vector2(281,46),"ASTRA",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#492963"))
	draw_string(font,Vector2(279,44),"ASTRA",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(GOLD,title_alpha))
	draw_string(font,Vector2(281,77),"STAR QUEST",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#492963"))
	draw_string(font,Vector2(279,75),"STAR QUEST",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color(Color("#fff3df"),title_alpha))
	draw_line(Vector2(279,91),Vector2(483,91),Color("#484060"))
	draw_line(Vector2(279,91),Vector2(279+roundi(49*smoothstep(.93,1.52,time)),91),CYAN,2)
	draw_set_transform(Vector2.ZERO)
	if is_instance_valid(menu_selection):
		var center := Vector2(267,roundf(menu_selection.position.y+menu_selection.size.y*0.5))
		var size := 5+roundi(sin(time*5))
		draw_rect(Rect2(center-Vector2(size,1),Vector2(size*2+1,3)),GOLD)
		draw_rect(Rect2(center-Vector2(1,size),Vector2(3,size*2+1)),GOLD)
		draw_rect(Rect2(center-Vector2.ONE,Vector2(3,3)),Color("#fff5d6"))

func _draw():
	draw_page()
	if save_error!="" and page!="field":
		draw_rect(Rect2(0,273,512,15),Color("#4d1b31"))
		caption(4,273,504,15,save_error,10)

func draw_page():
	if page=="prologue":
		draw_prologue(elapsed-opened_at)
		return
	if page in ["intro","menu"]:
		var t := elapsed-opened_at
		draw_main_menu(t if page=="intro" else INTRO_TIME+t)
		if page=="intro" and t<.3: draw_rect(Rect2(0,0,512,288),Color(INK,1-smoothstep(0,.3,t)))
		return
	if page=="arrival":
		draw_arrival(elapsed-opened_at)
		return
	if page=="ending":
		draw_ending(elapsed-opened_at)
		return
	var bg := "Menu"
	if page in ["field","quiz","feedback","pause","rescue","core","summary","recap","transmission"]: bg=BG[stage]
	elif page=="orbit": bg="OrbitBumi"
	elif page=="home": bg="PulangKeBumi"
	if bg in BG: draw_backdrop(bg)
	else: pic("Latar/"+bg,0,0,512,288)
	match page:
		"map":
			draw_mission_map()
		"report": draw_report()
		"atlas":
			var total := 0
			for i in TOPICS.size():
				if puzzle_done(i): total+=1
			draw_atlas(total,elapsed)
		"puzzle": draw_puzzle(elapsed-opened_at)
		"settings":
			panel(54,16,404,250)
			heading(74,44,364,"PENGATURAN")
			for i in 2:
				var level := music_volume if i==0 else effects_volume
				var y := 57+i*32
				caption(78,y,157,24,"Musik" if i==0 else "Efek suara",13,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
				caption(283,y-2,116,20,"%d%%"%level,11,CYAN)
				draw_rect(Rect2(291,y+18,100,3),Color("#494568"))
				draw_rect(Rect2(291,y+18,level,3),CYAN if not muted else Color("#777189"))
		"confirm_reset":
			panel(65,56,382,176)
			heading(80,89,352,"HAPUS PROGRES")
			caption(90,101,332,62,"Semua progres, termasuk rapor, teka-teki, dan pesan akan dihapus. Pengaturan tetap tersimpan.\nTindakan ini tidak bisa dibatalkan.",12)
		"badges":
			panel(26,12,460,260)
			heading(46,41,420,"PENCAPAIAN")
			for i in BADGES.size():
				var y := 53+i*43
				var earned := achieved(i)
				var tint := GOLD if earned else Color("#aaa8bc")
				draw_rect(Rect2(45,y,422,39),Color("#242144") if earned else Color("#191a35"))
				if earned: draw_star(Vector2(68,y+19),10)
				else: draw_arc(Vector2(68,y+19),8,0,TAU,12,tint,1)
				caption(91,y+1,265,19,BADGES[i][0],12,tint,HORIZONTAL_ALIGNMENT_LEFT)
				caption(91,y+18,370,18,BADGES[i][1],10,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
				caption(357,y+1,98,19,"Diraih" if earned else "Terkunci",10,tint,HORIZONTAL_ALIGNMENT_RIGHT)
		"story","guide","gear","credits":
			panel(34,22,444,243)
			heading(50,60,412,{"story":"RESTORASI MEMORI SEMESTA","guide":"CARA BERMAIN","gear":"PERALATAN DAN PETA","credits":"KREDIT"}[page])
			if page=="guide":
				draw_guide()
			elif page=="gear":
				draw_gear()
			else:
				pic("Karakter/Pose/boto_enc_b",55,100,58,70)
				var message: String = STORIES[story] if page=="story" else "Kelompok 3 • Kelas B\nFajriyah Yulia Az Zahra\nFaradilla Sari\nMuhammad Nur Arif\nAstra Star Quest • IPA Astronomi"
				caption(127,77,315,124,message,12)
		"field": draw_field()
		"transmission":
			panel(38,45,436,194)
			heading(55,76,402,"SINYAL DARI BUMI")
			pic("Karakter/Pose/astra_happy_b",60,99,60,82)
			caption(138,88,304,24,"Pesan dari Ibu",12,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
			caption(138,114,304,66,"“Astra, ini Ibu. Lampu teras masih Ibu nyalakan. Kalau kamu sudah dekat, cari yang paling terang.”",13,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		"quiz":
			if visual(): draw_lab()
			else:
				panel(26,19,460,250)
				heading(46,46,420,"TERMINAL PENGETAHUAN",16,CYAN)
				caption(46,54,220,18,"Terminal %d / 3"%[terminal+1],11,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
				draw_timer(390,51)
				caption(46,73,420,50,questions[terminal].soal,12,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		"feedback": draw_feedback(questions[terminal],correct,timed_out,feedback)
		"pause","rescue":
			if page=="rescue":
				var age := elapsed-opened_at
				draw_astra(Vector2(62,216),122,"Idle",int(age*3)%4,"tired",false,.16*smoothstep(0,.6,age))
				draw_bot(Vector2(451,179+sin(age*4)*5),age,"fly",true,88)
				pic("Dunia/Objek/canister",425,169,23,35)
			panel(115,47,282,193)
			heading(130,79,252,"JEDA" if page=="pause" else "OKSIGEN HABIS")
			caption(120,214,272,20,"Checkpoint hanya berlaku selama misi ini.",10,CYAN)
		"guardian": arena.draw(self)
		"core": draw_core(core_step,hint)
		"recap": draw_recap()
		"summary":
			panel(61,13,390,261)
			heading(80,44,352,"MISI SELESAI")
			caption(83,48,346,20,"%s  ·  Pemulihan galaksi %d%%"%[TITLES[stage],cleared*20],11,CYAN)
			draw_high_five(elapsed-opened_at)
			caption(73,107,366,22,"Skor %d/%d   ·   Rekor %d   ·   Oksigen %d%%"%[score,14+3*(3+stage),int(progress.get_value("rekor",str(stage),0)),ceili(oxygen)],12)
			for i in 3:
				var earned: bool = [true,first_try==3,collected.count(true)==14][i]
				var line: String = ["Misi selesai","Benar pada percobaan pertama   %d/3"%first_try,"Kristal lapangan   %d/14"%collected.count(true)][i]
				caption(92,132+i*21,328,20,("✓   " if earned else "–   ")+line,11,GOLD if earned else Color("#b0adca"))
		"orbit","home":
			var message := "Bot-O: Lihat titik biru itu, Astra. Kita menemukan Bumi!"
			if page=="orbit": draw_restoration(elapsed-opened_at)
			if page=="home":
				draw_reunion(elapsed-opened_at)
				message="Kelima wilayah kembali bercahaya. Restorasi Memori Semesta selesai."
				if transmission_read:
					message="Bot-O: Astra… itu lampu terasmu."
			panel(32,174,448,99)
			heading(48,196,416,"JALUR PULANG TERBUKA" if page=="orbit" else "ASTRA TIBA DI BUMI")
			caption(50,200,412,26,message,11)

func draw_high_five(t: float):
	var meet := smoothstep(0,.48,t)-smoothstep(.56,1.15,t)
	var hop := sin(PI*clampf((t-.26)/.54,0,1))
	var gap := roundf(90*(1-meet))
	pic("Karakter/Pose/astra_exc_b",230-gap,72-6*hop,26,37)
	pic("Karakter/Pose/boto_happy_b",256+gap,73-6*hop,25,34)
	if t>.48 and t<.87:
		draw_star(Vector2(256,79),8*sin(PI*(t-.48)/.39))
	if t>=.9: draw_rating(210,87,rating,46,14)

func draw_rating(left: int,top: int,count: int,spacing: int,radius: int):
	for i in 3:
		var center := Vector2(left+i*spacing,top)
		if i<count: draw_star(center,radius)
		else: draw_arc(center,radius*.7,0,TAU,12,Color("#787292"),1)

func draw_report():
	panel(12,12,488,261)
	heading(24,34,193,"RAPOR BELAJAR",15)
	var direct := 0
	var recorded := 0
	var practiced := 0
	var review := review_topic()
	for i in 5:
		var row := last_result(i)
		var y := 82+i*23
		var tint := GOLD if i==review else Color.WHITE
		draw_rect(Rect2(28,y,456,21),Color("#332a45") if i==review else Color("#1b1c38"))
		caption(35,y,126,21,TITLES[i],11,tint,HORIZONTAL_ALIGNMENT_LEFT)
		if not row.is_empty():
			direct+=row[0]
			recorded+=3
		if puzzle_done(i): practiced+=1
		caption(163,y,76,21,"—" if row.is_empty() else "%d/3"%row[0],11,tint)
		caption(239,y,60,21,"—" if row.is_empty() else str(row[1]),11,tint)
		caption(300,y,87,21,"Selesai" if puzzle_done(i) else "Belum",10,CYAN if puzzle_done(i) else Color("#aaa8bc"))
		draw_rating(416,y+10,best_stars(i),21,6)
	var result := "%d/%d tanpa ulang"%[direct,recorded] if recorded else "Belum ada nilai"
	caption(214,16,270,24,"%s   ·   Teka-teki %d/5"%[result,practiced],11,CYAN)
	caption(26,39,460,16,"Hasil terakhir tiap misi   ·   Ulang termasuk waktu habis   ·   — Belum tercatat",10,Color("#c1bbd7"))
	caption(35,57,126,21,"Misi",10,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
	caption(163,57,76,21,"Tanpa ulang",10,CYAN)
	caption(239,57,60,21,"Ulang",10,CYAN)
	caption(300,57,87,21,"Teka-teki",10,CYAN)
	caption(389,57,94,21,"Bintang terbaik",10,CYAN)
	caption(26,198,460,32,report_tip(review),10,GOLD)

func draw_mission_map():
	panel(15,12,482,263)
	heading(26,40,460,"PETA MISI")
	caption(26,44,460,18,"Pemulihan galaksi  %d%%"%(cleared*20),11,CYAN)
	pic("UI/Peta/Pemulihan_%d"%(cleared*20),42,62,428,81)
	for i in 5:
		var point: Vector2 = MAP_POINTS[i]
		var label_y := point.y-33 if point.y>110 else point.y+16
		caption(point.x-25,label_y,50,16,"Misi %d"%(i+1),10,GOLD if i==map_selection else Color.WHITE)
		if i>cleared:
			draw_circle(point,13,Color("#191728"))
			draw_arc(point-Vector2(0,2),4,PI,TAU,12,Color("#a5a1bb"),2)
			draw_rect(Rect2(point+Vector2(-6,-1),Vector2(12,8)),Color("#a5a1bb"))
	var selected := map_selection
	panel(35,151,442,80)
	pic("Latar/"+BG[selected],43,158,115,65)
	caption(173,157,288,25,TITLES[selected],17,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	var status := "Terkunci" if selected>cleared else "Selesai" if selected<cleared else "Siap dimainkan"
	caption(173,182,288,17,status,11,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
	if selected<cleared: draw_rating(390,170,best_stars(selected),22,8)
	if selected<=cleared:
		caption(173,200,288,21,"Rekor %d  ·  +%d poin per terminal"%[int(progress.get_value("rekor",str(selected),0)),3+selected],11,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)

func draw_guide():
	draw_line(Vector2(256,80),Vector2(256,176),Color("#494568"))
	for i in 2:
		var column := 57+i*218
		caption(column,65,186,20,"Keyboard" if i==0 else "Stik PS4",13,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
		var controls := "A / D  ·  Jalan\nW  ·  Lompat\nTahan Spasi  ·  Jetpack\nShift  ·  Dash\nE  ·  Aksi / Pindai\nP  ·  Jeda\n1–4  ·  Jawaban" if i==0 else "Stik kiri / D-pad  ·  Jalan\nSilang  ·  Lompat / Pilih\nTahan Kotak  ·  Jetpack\nL1  ·  Dash\nSegitiga  ·  Aksi / Pindai\nOptions  ·  Jeda"
		caption(column,87,186,94 if i==0 else 80,controls,10,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	caption(57,184,398,25,"Mulai misi 3, ambil kristal bertanda bintang emas untuk rasi. Di lab, geser Bulan dengan ↑ / ↓.",10)

func draw_gear():
	caption(54,67,404,17,"Ambil tabung berikon untuk mendapatkan efek sementara.",11,CYAN)
	var effects := ["Tarik kristal di ketinggian yang sama.","Tahan benturan batu dan meteor.","Kurangi pemakaian oksigen 50%."]
	for i in POWER_TIME.size():
		var y := 97+23*i
		draw_power(Vector2(65,y),i)
		caption(83,y-10,149,20,"%s  ·  %d dtk"%[POWER_NAME[i],POWER_TIME[i]],10,POWER_COLOR[i],HORIZONTAL_ALIGNMENT_LEFT)
		caption(235,y-10,223,20,effects[i],10,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
	draw_line(Vector2(55,157),Vector2(457,157),Color("#494568"))
	caption(50,161,412,48,"Dash untuk menghindar. Tekan E atau Segitiga di dekat Bot-O untuk mencari kristal atau tabung saat oksigen rendah.\nPeta   ▼ Astra     □ Terminal     ★ Rasi     ∩ Kubah     ○ Tujuan",10)

func draw_timer(left: float,top: float):
	var color := Color("#ffad99") if remaining<=10 else GOLD
	var maximum := 65.0 if visual() else 50.0-stage*2
	draw_rect(Rect2(left,top,76,22),Color("#211b3a"))
	caption(left,top,76,19,"%d detik"%ceili(remaining),11,color)
	draw_rect(Rect2(left,top+20,roundf(76*clampf(remaining/maximum,0,1)),2),color)

func draw_lab():
	panel(18,12,476,264)
	heading(35,38,442,"LAB GERHANA")
	caption(33,43,446,30,"Geser Bulan hingga bayangannya mengenai rover di Bumi.",12)
	caption(41,76,430,18,"Seret Bulan atau gunakan ↑ / ↓, lalu pilih Uji posisi.",10,CYAN)
	draw_rect(Rect2(41,97,430,123),Color("#090f21"))
	var shadow_y := 143+(moon_y-143)*325/155.
	draw_line(Vector2(85,143),Vector2(410,143),GOLD,1)
	draw_line(Vector2(240,99),Vector2(240,179),Color.GRAY,1)
	var visible_shadow_y := clampf(shadow_y,101,194)
	var ray_end_x := 410.0
	if visible_shadow_y!=shadow_y:
		ray_end_x = lerpf(240,410,(visible_shadow_y-moon_y)/(shadow_y-moon_y))
	draw_line(Vector2(240,moon_y),Vector2(ray_end_x,visible_shadow_y),Color("#a688d8"),2)
	pic("Edukasi/Sim_Matahari",67,125,36,36)
	pic("Edukasi/Sim_Bumi",391,124,38,38)
	if visible_shadow_y==shadow_y:
		draw_rect(Rect2(407,shadow_y-2,6,4),Color("#b297ec"))
	draw_rect(Rect2(405,139,10,8),GOLD,false,1)
	pic("Edukasi/Sim_Bulan",230,moon_y-10,20,20)
	caption(45,197,80,20,"Matahari")
	caption(200,197,80,20,"Bulan")
	caption(360,197,100,20,"Bumi • rover")
	draw_timer(386,235)
