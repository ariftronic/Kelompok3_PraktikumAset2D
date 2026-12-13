extends "res://scripts/records.gd"

const Guardian = preload("res://scripts/guardian.gd")
const PAUSABLE = ["field","quiz","guardian","pattern","core","arrival"]
var arena := Guardian.new()
var badge_page := 0
var map_mode := 0
const MODES = ["Cerita","Bebas","Waktu"]
const SKINS = ["Klasik","Aurora","Senja"]

var fullscreen := false
var paused_page := "field"
var rating := 0
const BADGES = [
	["Penjelajah Pertama", "Selesaikan misi pertama."],
	["Astronom Cerdas", "Jawab ketiga terminal dengan benar pada percobaan pertama."],
	["Kolektor Kristal", "Kumpulkan 14 kristal lapangan dalam satu misi."],
	["Penyelamat Galaksi", "Selesaikan kelima misi."],
	["Sahabat Bot-O","Selesaikan misi tanpa memakai cadangan Bot-O."],
	["Pesan Ibu","Baca transmisi di Lembah Meteor."],
	["Nyaris!","Lakukan Perfect Dash di depan meteor."],
	["Arkeolog","Temukan satu peninggalan."],
	["Penjaga Sejarah","Temukan kelima peninggalan."],
	["Ahli Praktik","Tuntaskan lima teka-teki ensiklopedia."],
	["Bintang Penuh","Raih 15 bintang terbaik."],
	["Pelari Orbit","Selesaikan satu tantangan waktu."]
]
const STORIES = [
	"Saat pusat galaksi meredup, navigasi pesawat Astra mati. Ia mendarat darurat di Dataran Karat dan kehilangan jalur pulang ke Bumi.",
	"Di tengah desis radio, Bot-O menangkap dua kedipan pendek dan satu panjang. Ada yang memanggil mereka dari balik lima wilayah yang gelap.",
	"Pulihkan terminal, bawa kristal ke kubah, dan buka kembali jalur pulang Astra."
]
var page := "intro"
var story := 0
var terminal := 0
var order := [0,1,2,3]
var remaining := 0.
const MAP_POINTS = [Vector2(92,115),Vector2(179,99),Vector2(264,114),Vector2(340,91),Vector2(420,104)]
var map_selection := 0
var timed_out := false
var dragging := false
var correct := false
var feedback := ""
var core_step := 0
var atlas_return := "menu"
var certificate_name := ""
var certificate_status := ""
const Certificate = preload("res://scripts/certificate.gd")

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
	suit=clampi(progress.get_value("kosmetik","astra",0),0,2)
	bot_skin=clampi(progress.get_value("kosmetik","bot",0),0,2)
	transmission_read=bool(progress.get_value("cerita","sinyal_bumi",false))
	touch_size=clampi(progress.get_value("kontrol","ukuran",100),80,125)
	touch_alpha=clampi(progress.get_value("kontrol","opasitas",75),30,100)
	low_detail=progress.get_value("layar","ringan",false)
	apply_detail()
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
	checkpoint_changed.connect(checkpoint_save)
	relic_found.connect(collect_relic)
	dash_perfected.connect(func():
		if not achieved(6):
			progress.set_value("pencapaian","dash",true)
			save_progress())
	quiz_requested.connect(open_quiz)
	orbit_selected.connect(pick_planet)
	model_shifted.connect(move_model)
	model_submitted.connect(answer.bind(0))
	rescue_requested.connect(rescue)
	dome_reached.connect(at_dome)
	transmission_requested.connect(read_transmission)
	show_page("prologue")

func reset_progress():
	if save_locked: return
	var previous := progress.encode_to_text()
	for section in ["misi","rekor","cerita","bintang","pencapaian","latihan","rapor","checkpoint","koleksi","kosmetik","rekor_waktu"]:
		if progress.has_section(section): progress.erase_section(section)
	if save_progress():
		cleared=0
		map_mode=0
		suit=0
		bot_skin=0
		certificate_name=""
		transmission_read=false
	else:
		progress.parse(previous)
	show_page("settings")

func achieved(i: int) -> bool:
	match i:
		0: return cleared>=1
		1: return progress.get_value("pencapaian","astronom",false)
		2:
			for n in cleared:
				if int(progress.get_value("rekor",str(n),0))==14+3*(3+n): return true
			return false
		3: return cleared==5
		4: return progress.get_value("pencapaian","mandiri",false)
		5: return transmission_read
		6: return progress.get_value("pencapaian","dash",false)
		7: return relic_count()>0
		8: return relic_count()==5
		9: return range(5).all(puzzle_done)
		10: return results()[0]==15
		_: return progress.has_section("rekor_waktu") and progress.get_section_keys("rekor_waktu").size()>0

func choose_mode():
	map_mode=(map_mode+1)%3
	$Interface/Mode.text="Mode · "+MODES[map_mode]

func change_skin(who: int):
	var limit := 3 if relic_count()>=3 else 2 if cleared>=1 else 1
	if who==0: suit=(suit+1)%limit
	else: bot_skin=(bot_skin+1)%limit
	progress.set_value("kosmetik","astra",suit)
	progress.set_value("kosmetik","bot",bot_skin)
	save_progress()
	show_page("wardrobe")
	$Interface.get_child(who).grab_focus()

func observe_pattern(i: int):
	if arena.age<3: return
	if arena.pick_pattern(i): sound("Kristal",-4,1.+arena.matched*.16)
	else: sound("CobaLagi")
	if arena.matched==3: show_page("core")

func flip_badges():
	badge_page=(badge_page+1)%3
	show_page("badges")

func close_game():
	if page=="field": checkpoint_save()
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
	if page!="field":
		muffled=false
		danger_music(page in ["guardian","pattern","core"])
	dragging=false
	for child in $Interface.get_children():
		$Interface.remove_child(child)
		child.queue_free()
	if page in ["menu","map","orbit","arrival"]: $Music.pitch_scale=1.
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
			button(77,215,108,28,"Hapus progres",show_page.bind("confirm_reset"),not save_locked)
			button(189,215,126,28,"Kontrol dan data",show_page.bind("device"))
			accent_button(button(319,215,116,28,"Kembali",show_page.bind("menu")))
		"device":
			for i in 2:
				button(260,57+i*32,37,26,"−",tune_touch.bind(i,-1))
				button(369,57+i*32,37,26,"+",tune_touch.bind(i,1))
			button(93,124,326,26,"Kualitas  ·  "+("Ringan" if low_detail else "Penuh"),tune_touch.bind(2,0))
			button(93,156,158,26,"Ekspor progres",export_progress,not save_locked)
			button(261,156,158,26,"Impor progres",pick_backup,not save_locked)
			button(166,224,180,26,"Kembali",show_page.bind("settings"))
		"confirm_import":
			button(91,176,154,28,"Batal",show_page.bind("device"))
			button(267,176,154,28,"Ganti progres",accept_backup)
		"confirm_reset":
			accent_button(button(91,176,154,28,"Batal",show_page.bind("settings")))
			button(267,176,154,28,"Hapus progres",reset_progress)
		"badges":
			button(36,232,120,25,"Peta misi",show_page.bind("map"))
			button(165,232,144,25,"Kostum",show_page.bind("wardrobe"))
			button(317,232,156,25,"Berikutnya  %d/3"%(badge_page+1),flip_badges)
		"wardrobe":
			button(66,165,180,26,"Astra · "+SKINS[suit],change_skin.bind(0))
			button(266,165,180,26,"Bot-O · "+SKINS[bot_skin],change_skin.bind(1))
			button(168,234,176,26,"Kembali",show_page.bind("badges"))
		"gallery":
			for i in 5:
				button(70,51+i*32,372,27,MEMORIES[i][0] if i<cleared else "Selesaikan misi "+str(i+1),play_memory.bind(i,true),i<cleared)
			button(70,221,177,28,"Peta",show_page.bind("map"))
			button(257,221,185,28,"Kredit",show_page.bind("credits"))
		"bonus": button(160,236,192,28,"Kembali ke menu",show_page.bind("menu"))
		"report":
			var review := review_topic()
			var label: String = "Ulas "+TOPICS[review] if review>=0 else "Ensiklopedia"
			accent_button(button(154,235,204,26,label,open_atlas))
			button(28,235,116,26,"Peta misi",show_page.bind("map"))
			if cleared==5:
				button(368,235,116,26,"Putar akhir",show_page.bind("orbit"))
				button(368,14,116,24,"Sertifikat",show_page.bind("certificate"))
		"journal":
			for i in 5:
				var tab: Button=button(28,52+i*35,135,28,TITLES[i],open_journal.bind(i))
				if i==topic: accent_button(tab)
			button(28,232,135,28,"Peta misi",show_page.bind("map"))
			button(370,232,111,28,"Pelajari",open_atlas)
			$Interface.get_child(topic).grab_focus()
		"certificate":
			var entry := LineEdit.new()
			entry.position=Vector2(104,156)
			entry.size=Vector2(304,30)
			entry.max_length=34
			entry.placeholder_text="Nama untuk sertifikat"
			entry.text=certificate_name
			entry.add_theme_font_size_override("font_size",14)
			$Interface.add_child(entry)
			entry.text_changed.connect(func(value): certificate_name=value; certificate_status="")
			button(85,230,132,27,"Rapor",show_page.bind("report"))
			accent_button(button(227,230,198,27,"Unduh PNG",export_certificate))
			entry.grab_focus()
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
				var node: Button = button(point.x-15,point.y-15,30,30,"",start_level.bind(i),i<=cleared,14)
				node.tooltip_text = TITLES[i] if i<=cleared else TITLES[i]+" · Terkunci"
				if i>cleared: node.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
				else:
					for state in ["normal","hover","pressed","focus"]:
						var box: StyleBoxFlat = node.get_theme_stylebox(state)
						box.set_corner_radius_all(15)
						box.draw_center=false
						box.border_color=CYAN if state=="focus" else Color(0,0,0,0)
				node.mouse_entered.connect(func(): map_selection=i)
				node.focus_entered.connect(func(): map_selection=i)
			var badges: Button = button(35,240,104,25,"Pencapaian",show_page.bind("badges"))
			var atlas: Button = button(147,240,105,25,"Ensiklopedia",open_atlas)
			var report: Button = button(260,240,105,25,"Rapor belajar",show_page.bind("report"))
			var back: Button = button(373,240,101,25,"Menu utama",show_page.bind("menu"))
			button(28,21,94,25,"Buku Astra",open_journal.bind(mini(cleared,4)))
			button(392,21,91,25,"Galeri",show_page.bind("gallery"))
			if cleared==5:
				var mode_button: Button=button(165,16,182,25,"Mode · "+MODES[map_mode],choose_mode)
				mode_button.name="Mode"
				mode_button.focus_neighbor_bottom=mode_button.get_path_to($Interface.get_child(map_selection))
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
		"credits": button(170,215,172,27,"Adegan tambahan" if achieved(8) else "Kembali",show_page.bind("bonus" if achieved(8) else "menu"))
		"arrival": button(418,7,82,24,"Lewati",show_page.bind("field"))
		"field": button(459,8,44,21,"Jeda",pause_game,true,10)
		"transmission": button(154,194,204,29,"Kembali menjelajah",resume_game)
		"pause","rescue":
			button(154,103,204,29,"Lanjutkan" if page=="pause" else "Kembali ke checkpoint",resume_game)
			button(154,143,204,29,"Ulangi misi",start_level.bind(stage))
			button(154,182,204,29,"Menu utama",show_page.bind("menu"))
		"quiz":
			if visual(): experiment_buttons()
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
		"pattern":
			for i in 3: button(55+i*146,213,110,30,"Lampu "+str(i+1),observe_pattern.bind(i))
			button(204,248,104,25,"Jeda",pause_game)
		"core":
			for j in 3: button(56+j*137,193,126,31,["Bumi","Matahari","Bulan"][j],choose_core.bind(j))
		"summary":
			button(145,205,222,27,"Kembali ke peta" if timed_run else "Bersama Bot-O",next_mission)
			button(180,239,152,22,"Pilih misi",show_page.bind("map"))
		"memory":
			button(340,246,137,25,"Lanjut" if line_number<3 else "Kembali" if replay_scene else "Catatan misi",advance_memory)
			button(399,15,90,25,"Lewati",finish_memory)
		"porch":
			for i in 3: button(46+152*i,203,116,30,"Rumah "+str(i+1),pick_house.bind(i))
			button(380,240,100,27,"Lewati",show_page.bind("ending"))
		"recap":
			button(221,224,224,28,"Lanjut ke "+TITLES[stage+1] if stage<4 else "Temukan jalan pulang",finish_recap)
			button(67,224,145,28,"Ensiklopedia",open_atlas)
		"orbit": button(167,230,178,25,"Cari rumah Astra",find_home)
		"ending": button(418,7,82,24,"Lewati",show_page.bind("home"))
		"home":
			button(48,232,126,25,"Buka rapor",show_page.bind("report"))
			button(184,232,137,25,"Peta misi",show_page.bind("map"))
			button(331,232,132,25,"Sertifikat",show_page.bind("certificate"))
	if page not in ["map","field","atlas","journal","certificate"] and not (page=="guardian" and arena.state not in ["ready","retry"]): focus_first()
	if page in ["story","pause","rescue","feedback","summary","recap","orbit","home","transmission"]:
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
	progress.set_value("kontrol","ukuran",touch_size)
	progress.set_value("kontrol","opasitas",touch_alpha)
	progress.set_value("layar","ringan",low_detail)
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

func apply_detail():
	get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT if low_detail else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS

func tune_touch(i: int,dir: int):
	if i==0: touch_size=clampi(touch_size+5*dir,80,125)
	elif i==1: touch_alpha=clampi(touch_alpha+5*dir,30,100)
	else:
		low_detail=not low_detail
		apply_detail()
	save_settings()
	if i==2:
		show_page("device")
		$Interface.get_child(4).grab_focus()

func pick_backup():
	if OS.has_feature("web"):
		browser_callback=JavaScriptBridge.create_callback(func(args): receive_backup(args[0]))
		JavaScriptBridge.get_interface("window").astraImport(browser_callback)
	else:
		var picker := FileDialog.new()
		picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
		picker.access=FileDialog.ACCESS_FILESYSTEM
		picker.filters=PackedStringArray(["*.json ; Progres Astra"])
		picker.use_native_dialog=true
		add_child(picker)
		picker.file_selected.connect(func(path):
			var file := FileAccess.open(path,FileAccess.READ)
			receive_backup(file.get_as_text() if file and file.get_length()<=131072 else "")
			picker.queue_free())
		picker.canceled.connect(picker.queue_free)
		picker.popup_centered_ratio(.85)

func receive_backup(data: String):
	if page!="device": return
	if parse_backup(data):
		transfer_status=""
		show_page("confirm_import")
	else: transfer_status="Berkas tidak valid. Progres saat ini tetap aman."

func accept_backup():
	if not import_buffer or save_locked: return
	var old := progress
	progress=import_buffer
	if save_progress():
		get_tree().reload_current_scene()
	else:
		progress=old
		show_page("device")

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
	var retry := page in ["pause","rescue"]
	free_roam=cleared==5 and map_mode==1
	timed_run=cleared==5 and map_mode==2
	reset_field(n)
	relic_taken=has_relic(stage)
	var pool := []
	var lab := {}
	for q in BANK.data:
		if q.misi==n+1:
			if q.get("mode","")=="visual": lab=q
			else: pool.append(q)
	pool.shuffle()
	questions=[pool[0],lab,pool[1]]
	if not free_roam and not timed_run and progress.has_section_key("checkpoint",str(stage)):
		if retry:
			progress.erase_section_key("checkpoint",str(stage))
			save_progress()
		else: resume_checkpoint(progress.get_value("checkpoint",str(stage)))
	core_step=0
	music("Wilayah"+str(stage+1))
	show_page("field" if page in ["pause","rescue"] else "arrival")

func visual(): return questions[terminal].get("mode","")=="visual"

func open_quiz(i):
	terminal=i
	order.shuffle()
	if visual(): setup_experiment(stage)
	remaining=65 if visual() else 50-stage*2
	sound("Terminal")
	show_page("quiz")

func answer(idx):
	if page!="quiz": return
	var q: Dictionary=questions[terminal]
	timed_out=idx<0
	correct=idx>=0 and (experiment_correct() if visual() else order[idx]==q.benar)
	if correct:
		solved[terminal]=true
		wave_from=terminals[terminal]
		wave_at=clock
		score+=3+stage
		if failures[terminal]==0: first_try+=1
		feedback=q.penjelasan
		sound("Benar")
	else:
		failures[terminal]+=1
		if not free_roam: oxygen=maxf(0,oxygen-5)
		feedback=q.petunjuk
		sound("CobaLagi")
	checkpoint_save()
	show_page("feedback")

func continue_feedback():
	if oxygen<=0: rescue()
	elif correct:
		react_bot("happy")
		if stage==0 and terminal==1:
			sound("Sinyal")
			notify_player("Bot-O: Antena tersambung. Dua pendek, satu panjang!",3.5)
		show_page("field")
	else: open_quiz(terminal)

func read_transmission():
	transmission_read=true
	progress.set_value("cerita","sinyal_bumi",true)
	save_progress()
	sound("Terminal")
	show_page("transmission")

func rescue():
	if not reserve_used:
		reserve_used=true
		checkpoint_save()
		oxygen=40
		shield=2
		react_bot("happy")
		sound("IsiUlang")
		notify_player("Bot-O: Ambil cadanganku, Astra! +40 oksigen.",4.)
		show_page("field")
		return
	sound("OksigenHabis")
	show_page("rescue")

func pause_game():
	if page in PAUSABLE:
		if page=="field" and (clock>0 or solved.has(true)): checkpoint_save()
		paused_page="field" if page=="arrival" else page
		show_page("pause")

func resume_game():
	if page=="pause":
		show_page(paused_page)
	else:
		if page=="rescue": recover()
		show_page("field")

func at_dome():
	if free_roam:
		show_page("map")
		return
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
			arena.show_pattern()
			show_page("pattern")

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
	if timed_run:
		var millis := maxi(1,roundi(run_time*1000))
		progress.set_value("rekor_waktu",str(stage),mini(millis,progress.get_value("rekor_waktu",str(stage),millis)))
		save_progress()
		show_page("summary")
		return
	if not reserve_used: progress.set_value("pencapaian","mandiri",true)
	if progress.has_section_key("checkpoint",str(stage)): progress.erase_section_key("checkpoint",str(stage))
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
	if timed_run:
		show_page("map")
		return
	play_memory(stage,false)

func play_memory(i: int, replay: bool):
	replay_scene=replay
	memory=i
	line_number=1
	show_page("memory")

func advance_memory():
	if line_number==3: finish_memory()
	else:
		line_number+=1
		show_page("memory")

func finish_memory():
	show_page("gallery" if replay_scene else "recap")

func find_home():
	home_order.shuffle()
	porch_hint=""
	show_page("porch")

func pick_house(i: int):
	if home_order[i]==1:
		sound("Benar")
		show_page("ending")
	else:
		porch_hint="Coba lagi. Garis panjangnya ada di akhir."
		sound("CobaLagi")

func finish_recap():
	if stage<4: start_level(stage+1)
	else: show_page("orbit")

func open_journal(i: int):
	topic=i
	show_page("journal")

func export_certificate():
	if cleared<5 or certificate_name.strip_edges().is_empty():
		certificate_status="Tulis nama terlebih dahulu."
		return
	var view := SubViewport.new()
	view.size=Vector2i(1536,864)
	view.disable_3d=true
	view.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	var card := Certificate.new()
	card.student=certificate_name.strip_edges()
	card.totals=results()
	card.scale=Vector2(3,3)
	view.add_child(card)
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	if image==null or image.is_empty() or image.get_pixel(36,36).v<.1:
		certificate_status="Gambar belum siap. Silakan ulangi unduhan."
		return
	var file := "Astra-"+str(int(Time.get_unix_time_from_system()*1000))+".png"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(image.save_png_to_buffer(),file,"image/png")
		certificate_status="Unduhan dimulai."
	else:
		var path := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(file)
		certificate_status="Tersimpan di Unduhan sebagai "+file if image.save_png(path)==OK else "PNG gagal disimpan."

func open_atlas():
	atlas_return=page
	match page:
		"report": select_topic(maxi(0,review_topic()))
		"recap": select_topic(stage)
		"journal": select_topic(topic)
		"map": select_topic(map_selection)
		_: select_topic(0)

func select_topic(i: int):
	topic=i
	observation=false
	show_page("atlas")

func toggle_observation():
	observation=not observation
	$Interface.get_child(TOPICS.size()+1).text="Baca konsep" if observation else "Pengamatan"
	sound("Terminal",-10,1.25)

func start_puzzle():
	setup_experiment(topic)
	show_page("puzzle")

func puzzle_buttons():
	if puzzle_won:
		accent_button(button(169,237,174,26,"Kembali ke materi",show_page.bind("atlas")))
		button(354,237,110,26,"Main lagi",start_puzzle)
		return
	match topic:
		0:
			orbit_buttons()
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
		if page=="quiz":
			puzzle_step=1
			swap_slot=-1
			sound("Checkpoint")
			show_page("quiz")
			return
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

func _notification(what: int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready(): pause_game()

func _physics_process(dt):
	elapsed+=dt
	if timed_run and page in ["field","quiz","guardian","pattern","core"]: run_time+=dt
	var t := elapsed-opened_at
	if page in ["memory","porch"] and (t<=dt+.00001 or floorf(t/2.4)>floorf((t-dt)/2.4)): sound("Sinyal",-6)
	match page:
		"prologue":
			if cleared>0:
				if t-dt<=0: sound("Sinyal",-6)
				if t>3.2: show_page("menu")
				queue_redraw()
				return
			if t-dt<.35 and t>=.35: sound("Jetpack",-5,.72)
			if t-dt<1.55 and t>=1.55: sound("Bahaya",-3,1.3)
			if t-dt<1.9 and t>=1.9: sound("Bahaya",-5)
			if t-dt<3.5 and t>=3.5: sound("Jetpack",-3,.6)
			if t-dt<4.5 and t>=4.5: sound("Pijakan",0,.52)
			if t-dt<5.38 and t>=5.38: sound("Sinyal",-3)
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
			if t-dt<1.45 and t>=1.45: sound("Sinyal" if stage==0 else "Terminal",-8)
			if t>=ARRIVAL_TIME: show_page("field")
		"ending":
			if t-dt<.62 and t>=.62: sound("Jetpack",-4,.68)
			if t-dt<2.5 and t>=2.5: sound("Checkpoint",-6,1.18)
			if t-dt<3.85 and t>=3.85: sound("Jetpack",-6,.75)
			if t-dt<6.1 and t>=6.1: sound("Sinyal")
			if t-dt<6.65 and t>=6.65: sound("Terminal",-5,1.2)
			if t>=ENDING_TIME: show_page("home")
		"home":
			if t-dt<.3 and t>=.3: sound("Pijakan",-12,1.35)
			if t-dt<.6 and t>=.6: sound("Pijakan",-12,1.25)
			if t-dt<.9 and t>=.9: sound("MisiSelesai",-4)
		"field":
			advance(dt)
			if page=="field":
				muffled=oxygen<=20
				danger_music(muffled or meteor_danger() or (eclipse() and not supplies.any(sheltered_at)))
				$Music.pitch_scale=1.+solved.count(true)*.025
		"guardian": advance_guardian(dt)
		"pattern": arena.age+=dt
		"quiz":
			remaining-=dt
			if remaining<=0: answer(-1)
			elif visual() and stage==3:
				var ly := stick(JOY_AXIS_LEFT_Y)
				moon_y=clampf(moon_y+(int(key(KEY_DOWN) or pad(JOY_BUTTON_DPAD_DOWN) or ly>.5)-int(key(KEY_UP) or pad(JOY_BUTTON_DPAD_UP) or ly<-.5))*72*dt,102,172)
	queue_redraw()

func _input(event):
	if page=="quiz" and visual() and stage==3:
		if event is InputEventScreenTouch: dragging=event.pressed and event.position.distance_to(Vector2(240,moon_y))<26
		if dragging and event is InputEventScreenDrag: moon_y=clampf(event.position.y,102,172)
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
	if page in ["memory","porch"] and event.is_action_pressed("ui_cancel"):
		if page=="memory": finish_memory()
		else: show_page("ending")
		get_viewport().set_input_as_handled()
		return
	if page in ["prologue","intro","arrival","ending"] and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		show_page({"arrival":"field","ending":"home"}.get(page,"menu"))
		get_viewport().set_input_as_handled()
		return
	if page=="quiz" and visual() and stage==3:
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
	if k==KEY_ESCAPE and page in ["gallery","bonus","wardrobe","device","confirm_import"]:
		show_page({"gallery":"map","wardrobe":"badges","bonus":"menu","device":"settings","confirm_import":"device"}[page])
		get_viewport().set_input_as_handled()
		return
	if k==KEY_ESCAPE and page in ["map","guide","gear","story","credits","settings","confirm_reset","badges","report","certificate","journal"]:
		show_page({"confirm_reset":"settings","badges":"map","report":"map","certificate":"report","journal":"map","gear":"guide"}.get(page,"menu"))
		get_viewport().set_input_as_handled()
		return
	match page:
		"pattern":
			if k in [KEY_1,KEY_2,KEY_3]: observe_pattern(k-KEY_1)
			else: return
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
			if visual() and stage==3 and k in [KEY_ENTER,KEY_KP_ENTER]: answer(0)
			elif not visual() and k>=KEY_1 and k<=KEY_4: answer(k-KEY_1)
			else: return
		_: return
	get_viewport().set_input_as_handled()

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
	if page=="memory":
		draw_memory(elapsed-opened_at)
		return
	if page=="porch":
		draw_neighborhood(elapsed-opened_at)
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
		"journal": draw_journal()
		"certificate":
			var total := results()
			panel(44,22,424,245)
			heading(58,54,396,"SERTIFIKAT PENJELAJAH",16)
			draw_rating(218,79,3,38,10)
			caption(65,95,382,26,"%d/15 bintang   ·   %d/%d benar tanpa ulang"%total if total[2] else "%d/15 bintang   ·   Nilai belum tercatat"%total[0],13,GOLD)
			caption(65,120,382,32,"Nama hanya digunakan untuk PNG di perangkat ini.",11,CYAN)
			caption(55,189,402,32,certificate_status,11)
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
		"device":
			panel(54,16,404,250)
			heading(70,44,372,"KONTROL DAN DATA")
			for i in 2:
				caption(89,57+i*32,165,26,"Ukuran tombol" if i==0 else "Opasitas tombol",12)
				caption(298,57+i*32,70,26,str(touch_size if i==0 else touch_alpha)+"%",12,CYAN)
			caption(73,187,366,31,transfer_status if transfer_status else "Progres tersimpan lokal. Gunakan JSON untuk pindah perangkat.",10,CYAN)
		"confirm_import":
			panel(65,56,382,176)
			heading(80,89,352,"IMPOR PROGRES")
			caption(90,103,332,65,"Berkas berisi %d misi selesai. Impor akan mengganti progres dan pengaturan pada perangkat ini."%import_buffer.get_value("misi","selesai",0),12)
		"confirm_reset":
			panel(65,56,382,176)
			heading(80,89,352,"HAPUS PROGRES")
			caption(90,101,332,62,"Semua progres, termasuk rapor, teka-teki, dan pesan akan dihapus. Pengaturan tetap tersimpan.\nTindakan ini tidak bisa dibatalkan.",12)
		"badges":
			panel(26,12,460,260)
			heading(46,41,420,"PENCAPAIAN")
			for slot in 4:
				var i := badge_page*4+slot
				var y := 53+slot*43
				var earned := achieved(i)
				var tint := GOLD if earned else Color("#aaa8bc")
				draw_rect(Rect2(45,y,422,39),Color("#242144") if earned else Color("#191a35"))
				draw_medal(Vector2(68,y+19),i,earned)
				caption(91,y+1,265,19,BADGES[i][0],12,tint,HORIZONTAL_ALIGNMENT_LEFT)
				caption(91,y+18,370,18,BADGES[i][1],10,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
				caption(357,y+1,98,19,"Diraih" if earned else "Terkunci",10,tint,HORIZONTAL_ALIGNMENT_RIGHT)
		"gallery":
			panel(42,12,428,258)
			heading(62,40,388,"GALERI KENANGAN")
		"wardrobe":
			panel(40,16,432,255)
			heading(50,43,412,"PAKAIAN DAN BOT-O")
			draw_astra(Vector2(156,155),118,"Idle",int(elapsed*5)%4,"happy")
			draw_bot(Vector2(354,152),elapsed,"idle",true,104)
			caption(55,194,402,34,"Aurora terbuka setelah misi 1. Temukan tiga peninggalan untuk membuka Senja.",11,CYAN)
		"bonus":
			pic("Latar/PulangKeBumi",0,0,512,288)
			draw_reunion(elapsed-opened_at)
			for i in 5: draw_relic(Vector2(170+43*i,75+sin(elapsed*2+i)*7),i)
			panel(24,180,464,50)
			caption(34,182,444,46,"Bot-O: Dari lima peninggalan ini… ada peta baru!\nAstra: Besok kita tunjukkan pada Ibu. Malam ini kita di rumah.",11,GOLD)
		"story","guide","gear","credits":
			panel(34,22,444,243)
			heading(50,60,412,{"story":"SINYAL PULANG","guide":"CARA BERMAIN","gear":"PERALATAN DAN PETA","credits":"KREDIT"}[page])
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
			caption(138,114,304,66,"“Astra, ini Ibu. Malam ini langit cerah. Setiap kali kamu melihat Bumi, ingat bahwa Ibu juga sedang menatap langit.”",13,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)
		"quiz":
			if visual():
				draw_experiment(elapsed-opened_at)
				draw_timer(388,234)
			else:
				panel(26,19,460,250)
				heading(46,46,330,"TERMINAL PENGETAHUAN",14,CYAN)
				draw_hologram(stage,elapsed)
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
			var status := "Progres disimpan di perangkat ini." if not save_error else "Simpanan tidak tersedia."
			if timed_run or free_roam: status="Mode ini tidak memakai checkpoint cerita."
			caption(120,214,272,20,status,10,CYAN)
		"guardian": arena.draw(self)
		"pattern": arena.draw_pattern(self)
		"core": draw_core(core_step,hint)
		"recap": draw_recap()
		"summary":
			panel(61,13,390,261)
			if timed_run:
				heading(80,62,352,"TANTANGAN SELESAI")
				caption(78,90,356,70,"%s   ·   %.2f detik\nRekor terbaik   %.2f detik"%[TITLES[stage],run_time,progress.get_value("rekor_waktu",str(stage))/1000.],14,CYAN)
				return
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
				message="Astra: Ibu menyalakan lampu teras untuk kita. Selamat datang di rumah, Bot-O."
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
	caption(210,16,155,24,result if cleared==5 else "%s  ·  %d/5"%[result,practiced],10,CYAN)
	caption(26,39,460,16,"Hasil terakhir tiap misi   ·   Ulang termasuk waktu habis   ·   — Belum tercatat",10,Color("#c1bbd7"))
	caption(35,57,126,21,"Misi",10,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
	caption(163,57,76,21,"Tanpa ulang",10,CYAN)
	caption(239,57,60,21,"Ulang",10,CYAN)
	caption(300,57,87,21,"Teka-teki",10,CYAN)
	caption(389,57,94,21,"Bintang terbaik",10,CYAN)
	caption(26,198,460,32,report_tip(review),10,GOLD)

func draw_mission_map():
	panel(15,12,482,263)
	if cleared<5: heading(128,40,256,"PETA MISI")
	caption(26,44,460,18,"Pemulihan galaksi  %d%%"%(cleared*20),11,CYAN)
	pic("UI/Peta/Pemulihan_%d"%(cleared*20),42,62,428,81)
	for i in 5:
		var point: Vector2 = MAP_POINTS[i]
		if i<=cleared:
			var tone := Color(["#da875e","#e1be72","#9d92f6","#be7ac9","#67c9df"][i])
			glow(point,Vector2.ONE*25,Color(tone,.56))
			draw_circle(point,12,tone.darkened(.28))
			for band in range(-9,10,3):
				var r := sqrt(144.-band*band)
				var start := sin(elapsed*1.35+i+band*.18)*r*.58
				draw_line(point+Vector2(start-r*.32,band),point+Vector2(start+r*.32,band),tone.lightened(.17),2)
			draw_arc(point,13,0,TAU,28,GOLD if i<cleared else CYAN)
			if i<cleared: draw_star(point+Vector2(12,-10),5)
			var moon := point+Vector2.from_angle(elapsed*1.5+i)*Vector2(21,9)
			draw_circle(moon,2,Color.WHITE)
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
	if map_mode==2:
		var ms: int = progress.get_value("rekor_waktu",str(selected),0)
		status="Rekor %.2f detik"%(ms/1000.) if ms else "Catat waktu pertama"
	elif map_mode==1: status="Jelajah bebas tanpa batas oksigen"
	elif progress.has_section_key("checkpoint",str(selected)):
		status="Lanjut dari checkpoint"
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

func draw_medal(at: Vector2,index: int,earned: bool):
	var rows: Array = [
		[4,14,31,14,10],[31,21,31,17,14],[4,14,31,14,4],[17,21,31,31,14],
		[10,31,31,14,4],[31,17,10,17,31],[3,6,31,12,24],[4,14,21,4,14],
		[14,17,21,17,14],[31,14,4,14,31],[21,31,31,14,4],[14,4,31,21,14]
	][index]
	for row in 5:
		for col in 5:
			if rows[row] & (1<<col):
				var tint := GOLD if row>1 else CYAN
				draw_rect(Rect2(at.x-10+4*col,at.y-10+4*row,4,4),tint if earned else Color("#696882"))
