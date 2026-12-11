extends "res://scripts/field.gd"

const BANK = preload("res://assets/questions.tres")
const SAVE = "user://astrastarquest.cfg"
const STORIES = [
	"Astra terdampar di basecamp saat pusat galaksi meredup. Peta menuju Bumi kehilangan cahayanya.",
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
var menu_opened_at := 0.
var menu_selection: Button
var moon_y := 103.
var dragging := false
var correct := false
var feedback := ""
var core_step := 0

func _ready():
	get_tree().auto_accept_quit=false
	get_window().close_requested.connect(close_game)
	progress.load(SAVE)
	cleared=clampi(int(progress.get_value("misi","selesai",0)),0,5)
	muted=bool(progress.get_value("audio","hening",false))
	var cross := InputEventJoypadButton.new()
	cross.device = -1
	cross.button_index = JOY_BUTTON_A
	InputMap.action_add_event("ui_accept", cross) # Silang PS4 = pilih tombol
	quiz_requested.connect(open_quiz)
	rescue_requested.connect(rescue)
	dome_reached.connect(at_dome)
	show_page("intro")

func close_game():
	set_physics_process(false)
	set_process_input(false)
	$Music.stop()
	$Effects.stop()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()

func show_page(next: String):
	var entering_menu := next=="menu" and page!="menu"
	page=next
	dragging=false
	for child in $Interface.get_children():
		$Interface.remove_child(child)
		child.queue_free()
	match page:
		"intro","menu","map": music("Menu")
		"orbit": music("Pulang")
	match page:
		"menu":
			button(279,109,204,35,"MULAI MISI",show_page.bind("map"),true,16)
			button(279,151,204,25,"CERITA",start_story,true,12)
			button(279,179,204,25,"CARA BERMAIN",show_page.bind("guide"),true,12)
			button(279,207,204,25,"KREDIT",show_page.bind("credits"),true,12)
			button(279,235,204,25,"SUARA - MATI" if muted else "SUARA - AKTIF",toggle_audio,true,12)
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
				menu_opened_at = elapsed
				for b in $Interface.get_children():
					b.modulate = Color(0.65,0.65,0.72)
					b.create_tween().tween_property(b,"modulate",Color.WHITE,0.28).set_delay(b.get_index()*0.07)
		"map":
			for i in 5:
				button(22+96*i,188,82,25,"Main" if i<=cleared else "Terkunci",start_level.bind(i),i<=cleared)
			button(186,231,140,23,"Menu utama",show_page.bind("menu"))
		"story": button(170,215,172,27,"Lanjut" if story<2 else "Kembali",next_story)
		"guide","credits": button(170,215,172,27,"Kembali",show_page.bind("menu"))
		"field": button(459,6,44,18,"Jeda",show_page.bind("pause"),true,9)
		"pause","rescue":
			button(154,103,204,29,"Lanjutkan" if page=="pause" else "Kembali ke checkpoint",resume_game)
			button(154,143,204,29,"Ulangi misi",start_level.bind(stage))
			button(154,182,204,29,"Menu utama",show_page.bind("menu"))
		"quiz":
			if visual(): button(175,228,162,27,"Uji posisi",answer.bind(0))
			else:
				for j in 4:
					button(38+(j%2)*220,146+floori(j/2.)*51,216,46,"%d. %s"%[j+1,questions[terminal].pilihan[order[j]]],answer.bind(j),true,10)
		"feedback": button(175,221,162,27,"Lanjut" if correct else "Coba lagi",continue_feedback)
		"core":
			for j in 3: button(54+j*137,157,126,31,["Bumi","Matahari","Bulan"][j],choose_core.bind(j))
		"summary":
			button(145,205,222,27,"Lanjut ke "+TITLES[stage+1] if stage<4 else "Temukan jalan pulang",next_mission)
			button(180,239,152,22,"Pilih misi",show_page.bind("map"))
		"orbit","home": button(167,230,178,25,"Pulang ke Bumi" if page=="orbit" else "Pilih misi lagi",show_page.bind("home" if page=="orbit" else "map"))
	if page=="menu" or pad_on(): focus_first()
	queue_redraw()

# stik PS4: D-pad pindah tombol, Silang menekan (ui_accept bawaan Godot)
func focus_first():
	if page=="field": return
	for b in $Interface.get_children():
		if b is Button and not b.disabled and not b.is_queued_for_deletion():
			b.grab_focus()
			return

func toggle_audio():
	muted=not muted
	if muted: $Effects.stop()
	progress.set_value("audio","hening",muted)
	progress.save(SAVE)
	$Music.volume_db = -80 if muted else -10
	$Interface.get_child(-1).text = "SUARA - MATI" if muted else "SUARA - AKTIF"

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
	show_page("field")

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
		feedback=("Waktu habis. " if idx<0 else "")+q.petunjuk
		sound("CobaLagi")
	show_page("feedback")

func continue_feedback():
	if oxygen<=0: rescue()
	elif correct: show_page("field")
	else: open_quiz(terminal)

func rescue():
	sound("OksigenHabis")
	show_page("rescue")

func resume_game():
	if page=="rescue": recover()
	show_page("field")

func at_dome():
	if stage==4:
		core_step=0
		hint=""
		show_page("core")
	else: complete_level()

func choose_core(j):
	if j==[1,0,2][core_step]:
		core_step+=1
		hint="Simpul tersambung."
		sound("Kristal")
		if core_step==3:
			sound("Restorasi")
			complete_level()
	else:
		core_step=0
		hint="Mulai dari sumber cahaya, lalu planet yang menghalanginya."
		sound("CobaLagi")
	queue_redraw()

func complete_level():
	cleared=maxi(cleared,stage+1)
	progress.set_value("misi","selesai",cleared)
	progress.set_value("rekor",str(stage),maxi(score,int(progress.get_value("rekor",str(stage),0))))
	progress.save(SAVE)
	sound("MisiSelesai")
	show_page("summary")

func next_mission():
	if stage<4: start_level(stage+1)
	else: show_page("orbit")

func _physics_process(dt):
	elapsed+=dt
	match page:
		"intro":
			if elapsed>=1.5: show_page("menu")
		"field": advance(dt)
		"quiz":
			remaining-=dt
			if remaining<=0: answer(-1)
			elif visual():
				var ly := stick(JOY_AXIS_LEFT_Y)
				moon_y=clampf(moon_y+(int(key(KEY_DOWN) or pad(JOY_BUTTON_DPAD_DOWN) or ly>.5)-int(key(KEY_UP) or pad(JOY_BUTTON_DPAD_UP) or ly<-.5))*72*dt,102,172)
	queue_redraw()

func _input(event):
	if page=="quiz" and visual():
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed and event.position.distance_to(Vector2(240,moon_y))<=18
		elif event is InputEventMouseMotion and dragging:
			moon_y=clampf(event.position.y,102,172)
	if event is InputEventJoypadButton and event.pressed:
		var j=event.button_index
		if page!="field" and get_viewport().gui_get_focus_owner()==null and j!=JOY_BUTTON_START:
			focus_first()
			get_viewport().set_input_as_handled()
			return
		match page:
			"field":
				match j:
					JOY_BUTTON_START: show_page("pause")
					JOY_BUTTON_Y: interact()
					JOY_BUTTON_A:
						if grounded: vy=-138
					_: return
			"pause":
				if j==JOY_BUTTON_START: resume_game()
				else: return
			_: return
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo): return
	var k=event.keycode
	match page:
		"field":
			match k:
				KEY_ESCAPE,KEY_P: show_page("pause")
				KEY_E: interact()
				KEY_W,KEY_UP:
					if grounded: vy=-138
				KEY_SPACE: pass
				_: return
		"quiz":
			if visual() and k in [KEY_ENTER,KEY_KP_ENTER]: answer(0)
			elif not visual() and k>=KEY_1 and k<=KEY_4: answer(k-KEY_1)
			else: return
		"pause":
			if k in [KEY_ESCAPE,KEY_P]: resume_game()
			else: return
		_: return
	get_viewport().set_input_as_handled()

func draw_main_menu(time: float):
	pic("Latar/Menu",-6+roundi(sin(time*0.45)*5),-4,524,296)
	for i in 3:
		var flight := fmod(time+i*1.4+0.3,5.0)
		if flight<1.25:
			var star := Vector2(251-i*46-70*flight,16+i*12+42*flight).round()
			var glow := sin(PI*flight/1.25)
			draw_line(star,star+Vector2(24,-14),Color(CYAN,0.65*glow),2)
			draw_rect(Rect2(star,Vector2(3,3)),Color(GOLD,glow))

	var cycle := fmod(time,6.0)
	var approach := smoothstep(0.15,2.15,cycle)
	var landing := smoothstep(3.45,5.65,cycle)
	var lift := approach*(1.0-landing)
	var astra := (Vector2(27,106)+Vector2(101,-64)*lift).round()
	var bot_follow := smoothstep(2.6,4.0,cycle)*(1.0-smoothstep(4.15,5.8,cycle))
	var bot := (Vector2(92,149)+Vector2(65,-38)*bot_follow+Vector2(0,3*sin(time*3))).round()
	var crystal := Vector2(211,101+roundi(4*sin(time*3)))
	var pulse := clampf((cycle-2.15)/0.85,0,1)
	if pulse>0 and pulse<1:
		draw_arc(crystal,8+29*pulse,0,TAU,24,Color(CYAN,1.0-pulse),2)
	draw_circle(crystal,22,Color(CYAN,0.08))
	draw_circle(crystal,14,Color(CYAN,0.12))
	pic("Dunia/Efek/Kristal/Kristal_%02d"%(int(time*8)%5),crystal.x-14,crystal.y-14,28,28)
	pic("Dunia/Objek/crystal",crystal.x-10,crystal.y-10,20,20)
	frame("BotO_Idle",int(time*5)%4,bot.x,bot.y,74,bot_follow>0 and cycle>4.15)
	if lift>0:
		for i in 7:
			var spark := fmod(time*2.6+i/7.0,1.0)
			var ember := (astra+Vector2(35+i*2-20*spark,76+38*spark)).round()
			draw_rect(Rect2(ember,Vector2(3,4)),Color(GOLD,minf(lift*5,1.0)*(1.0-spark)))
		frame("Astra_Jetpack",int(time*9)%4,astra.x,astra.y,104,cycle>3.45)
	else:
		frame("Astra_Idle",int(time*5)%4,astra.x,astra.y,104)

	var shade := Color(0.038,0.04,0.105,0.96)
	draw_polygon(PackedVector2Array([Vector2(206,0),Vector2(265,0),Vector2(265,288),Vector2(206,288)]),
		PackedColorArray([Color(shade,0),shade,shade,Color(shade,0)]))
	draw_rect(Rect2(265,0,247,288),shade)
	var title_alpha := lerpf(0.55,1.0,smoothstep(0.0,0.48,time))
	var font: Font = asset("UI/Judul/AstraPixel",".fnt")
	draw_string(font,Vector2(281,46),"ASTRA",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#492963"))
	draw_string(font,Vector2(279,44),"ASTRA",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(GOLD,title_alpha))
	draw_string(font,Vector2(281,77),"STAR QUEST",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#492963"))
	draw_string(font,Vector2(279,75),"STAR QUEST",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color(Color("#fff3df"),title_alpha))
	draw_line(Vector2(279,91),Vector2(483,91),Color("#484060"))
	draw_line(Vector2(279,91),Vector2(279+roundi(49*smoothstep(0.08,0.6,time)),91),CYAN,2)
	if is_instance_valid(menu_selection):
		var center := Vector2(267,roundf(menu_selection.position.y+menu_selection.size.y*0.5))
		var size := 5+roundi(sin(time*5))
		draw_rect(Rect2(center-Vector2(size,1),Vector2(size*2+1,3)),GOLD)
		draw_rect(Rect2(center-Vector2(1,size),Vector2(3,size*2+1)),GOLD)
		draw_rect(Rect2(center-Vector2.ONE,Vector2(3,3)),Color("#fff5d6"))

func _draw():
	if page=="menu":
		draw_main_menu(elapsed-menu_opened_at)
		return
	var bg := "Menu"
	if page in ["field","quiz","feedback","pause","rescue","core","summary"]: bg=BG[stage]
	elif page=="orbit": bg="OrbitBumi"
	elif page=="home": bg="PulangKeBumi"
	if bg in BG: draw_backdrop(bg)
	elif page=="intro":
		pic("Latar/Menu",-6+roundi(sin(elapsed*0.32)*5),-4+roundi(sin(elapsed*0.21)*3),524,296)
	else: pic("Latar/"+bg,0,0,512,288)
	match page:
		"intro":
			var title_y := 13-roundi(18*(1.0-smoothstep(0.0,0.65,elapsed)))
			draw_rect(Rect2(114,title_y+5,284,67),Color("#0a1022"))
			draw_rect(Rect2(114,title_y,284,67),Color("#243354"))
			draw_rect(Rect2(114,title_y,284,67),Color("#718ab3"),false,1)
			pic("UI/Judul/Logo",125,title_y+6,262,54)
			frame("Astra_Idle",int(elapsed*5)%4,17,122,120)
			frame("BotO_Idle",int(elapsed*4)%4,380,121,118)
			panel(161,131,190,42)
			caption(164,136,184,32,"Menyiapkan misi…")
		"map":
			panel(9,13,494,259)
			caption(20,18,472,32,"PILIH MISI",19,GOLD)
			for i in 5:
				var xx := 18+96*i
				pic("Latar/"+BG[i],xx,63,90,53)
				caption(xx,120,90,28,TITLES[i],11)
				caption(xx,146,90,16,"+%d per terminal"%(3+i),9,GOLD)
				caption(xx,162,90,22,"Rekor  %d"%int(progress.get_value("rekor",str(i),0)) if i<=cleared else "Terkunci",10,CYAN)
		"story","guide","credits":
			panel(34,22,444,243)
			caption(50,37,412,36,{"story":"RESTORASI MEMORI SEMESTA","guide":"CARA BERMAIN","credits":"KREDIT"}[page],17,GOLD)
			pic("Karakter/Pose/boto_enc_b",55,100,58,70)
			var message: String
			if page=="story": message=STORIES[story]
			elif page=="guide": message="Keyboard: A/D jalan, W lompat, tahan Spasi untuk jetpack, E aksi, 1–4 menjawab, P jeda.\nStik PS4: stik kiri atau D-pad jalan, Silang lompat, tahan Kotak untuk jetpack, Segitiga aksi, Options jeda. Di menu, pilih dengan D-pad lalu Silang.\nMulai misi 3, ambil kristal tinggi untuk rasi. Di lab, geser Bulan dengan ↑/↓."
			else: message="Kelompok 3 • Kelas B\nFajriyah Yulia Az Zahra\nFaradilla Sari\nMuhammad Nur Arif\nAstra Star Quest • IPA Astronomi"
			caption(127,77,315,124,message,11 if page=="guide" else 12)
		"field": draw_field()
		"quiz":
			if visual(): draw_lab()
			else:
				panel(26,19,460,250)
				caption(42,24,428,25,"TERMINAL PENGETAHUAN",17,CYAN)
				caption(39,53,434,20,"Terminal %d / 3     •     %d detik"%[terminal+1,ceili(remaining)],11,GOLD)
				caption(48,75,416,68,questions[terminal].soal,13)
		"feedback":
			panel(32,16,448,256)
			caption(50,22,412,27,"BENAR!  +%d KRISTAL"%(3+stage) if correct else "COBA LAGI  •  −5 OKSIGEN",16,GOLD)
			pic("Karakter/Pose/"+("astra_happy_b" if correct else "astra_conf_b"),46,106,57,82)
			caption(112,55,340,88,feedback,13)
			if visual() and correct: pic("Edukasi/GerhanaMatahari",168,145,192,60)
		"pause","rescue":
			panel(115,47,282,193)
			caption(130,55,252,32,"JEDA" if page=="pause" else "OKSIGEN HABIS",18,GOLD)
		"core":
			panel(38,52,436,200)
			caption(54,62,404,32,"AKTIFKAN INTI GALAKSI",18,GOLD)
			caption(54,100,404,49,"Sensor Bulan meredup saat purnama. Susun sumber cahaya, penghalang, lalu penerima bayangan.",12)
			caption(55,193,402,21,"Simpul aktif   %d / 3"%core_step,11,CYAN)
			caption(55,214,402,29,hint,10)
		"summary":
			panel(61,13,390,261)
			caption(80,23,352,31,"MISI %d SELESAI"%(stage+1),19,GOLD)
			pic("UI/Peta/Pemulihan_%d"%((stage+1)*20),128,62,256,70)
			caption(83,137,346,66,"Galaksi pulih %d%%   •   Kristal %d/%d\nBenar pertama kali %d/3   •   Oksigen %d%%"%[(stage+1)*20,score,14+3*(3+stage),first_try,ceili(oxygen)],13)
		"orbit","home":
			if page=="home": frame("Astra_Rentang",int(elapsed*6)%8,65,49,92)
			panel(42,136,428,136)
			caption(53,142,406,38,"JALUR PULANG TERBUKA" if page=="orbit" else "ASTRA TIBA DI BUMI",17,GOLD)
			caption(57,183,398,36,"Bot-O: Lihat titik biru itu, Astra. Kita menemukan Bumi!" if page=="orbit" else "Kelima wilayah kembali bercahaya. Restorasi Memori Semesta selesai.",12)

func draw_lab():
	panel(18,12,476,264)
	caption(35,17,442,23,"LAB GERHANA  •  TERMINAL 2",16,GOLD)
	caption(33,43,446,30,"Geser Bulan hingga bayangannya mengenai rover di Bumi.",12)
	caption(41,76,430,18,"Seret Bulan atau tekan ↑ / ↓. Klik Uji posisi atau tekan Enter.",10,CYAN)
	var shadow_y := 143+(moon_y-143)*325/155.
	draw_line(Vector2(85,143),Vector2(410,143),GOLD,1)
	draw_line(Vector2(240,99),Vector2(240,179),Color.GRAY,1)
	draw_line(Vector2(240,moon_y),Vector2(410,shadow_y),Color("#a688d8"),3)
	pic("Edukasi/Sim_Matahari",67,125,36,36)
	pic("Edukasi/Sim_Bumi",391,124,38,38)
	draw_rect(Rect2(406,clampf(shadow_y,92,195)-3,8,6),Color.GRAY)
	draw_rect(Rect2(407,141,6,4),GOLD)
	pic("Edukasi/Sim_Bulan",230,moon_y-10,20,20)
	caption(45,197,80,20,"Matahari")
	caption(200,197,80,20,"Bulan")
	caption(360,197,100,20,"Bumi • rover")
	caption(40,225,112,28,"%d detik"%ceili(remaining),12,GOLD)
