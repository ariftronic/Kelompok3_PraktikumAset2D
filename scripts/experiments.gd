extends "res://scripts/education.gd"

signal orbit_selected(i: int)
signal model_shifted(direction: int)
signal model_submitted
var moon_y := 103.

func setup_experiment(index: int):
	topic=index
	puzzle_won=false
	puzzle_step=0
	puzzle_msg=""
	model_position=3 if topic==3 else 2
	moon_y=103
	motion_start=-1.
	swap_slot=-1
	if topic==0:
		planet_slots.shuffle()
		if planet_slots==[0,1,2,3]: planet_slots.reverse()

func orbit_buttons():
	for i in 4:
		button(87+i*94,177,88,25,PLANETS[planet_slots[i]],orbit_selected.emit.bind(i))

func experiment_buttons():
	if topic==0 and puzzle_step==0:
		orbit_buttons()
	elif topic==0:
		for i in 4: button(87+i*94,177,88,25,"Orbit "+str(i+1),aim_antenna.bind(i))
	elif topic==3:
		accent_button(button(175,234,162,27,"Uji posisi",model_submitted.emit))
	else:
		var labels: Array = [[],["Putar kiri","Putar kanan"],["← Geser","Geser →"],[],["Mundur","Majukan waktu"]][topic]
		for i in 2: button(71+i*127,178,116,27,labels[i],adjust_model.bind(i*2-1))
		accent_button(button(325,178,116,27,"Uji posisi",submit_model))

func aim_antenna(index: int):
	model_position=index
	model_submitted.emit()

func adjust_model(direction: int):
	if topic==2: model_position=clampi(model_position+direction,-3,3)
	else: model_shifted.emit(direction)

func submit_model():
	if topic==1 and puzzle_step==0 and model_position==4:
		puzzle_step=1
		sound("Kristal")
		return
	model_submitted.emit()

func experiment_correct() -> bool:
	match topic:
		0: return puzzle_step==1 and model_position==2 and planet_slots==[0,1,2,3]
		1: return puzzle_step==1 and model_position==0
		3: return absf(moon_y-143)<=2.8
		_: return model_position==0

func draw_hologram(i: int,t: float):
	var origin := Vector2(398,44)
	draw_colored_polygon(PackedVector2Array([origin,origin+Vector2(61,-20),origin+Vector2(61,6)]),Color(CYAN,.14))
	pic("Karakter/Pose/boto_enc_b",377,31,23,29)
	if i==2: draw_pattern(origin+Vector2(5,3),.24,false)
	else:
		var body: String = ["Matahari","Bumi","","Bulan","Bumi"][i]
		pic("Edukasi/Sim_"+body,418,26,24,24)
		draw_circle(Vector2(430,38)+Vector2.from_angle(t*2)*Vector2(24,7),3,CYAN)

func draw_experiment(t: float):
	if topic==3:
		draw_lab()
		return
	if topic in [0,1,4]:
		draw_puzzle(t)
		if topic==0 and puzzle_step==1:
			draw_rect(Rect2(37,42,438,28),Color("#101229"))
			caption(37,42,438,27,"Antena hidup! Pilih orbit yang mengarah ke Bumi.",12,CYAN)
			draw_rect(Rect2(31,205,440,28),Color("#101229"))
			caption(35,205,432,28,"Bot-O   ·   Aku akan mengirim pesan ke planet pilihanmu.",11,GOLD)
			for i in 4:
				var center := Vector2(131+94*i,121)
				draw_arc(center,26,0,TAU,32,CYAN,1)
				draw_line(center,center+Vector2.from_angle(t*3)*26,Color(CYAN,.65))
	else:
		panel(20,11,472,262)
		heading(40,38,432,"DUA PENGAMATAN")
		caption(32,44,448,21,"Geser citra biru hingga bertumpuk dengan pola emas.",12,CYAN)
		draw_rect(Rect2(39,72,434,103),Color("#090f21"))
		var origin := Vector2(148,146)
		draw_pattern(origin,1.,false)
		var offset := Vector2(model_position*21,model_position*4)
		for i in 5:
			var at: Vector2 = origin+PUZZLE_STARS[i]-PUZZLE_STARS[0]+offset
			if i>0: draw_line(at,at+PUZZLE_STARS[i-1]-PUZZLE_STARS[i],CYAN,1)
			draw_arc(at,9,0,TAU,20,CYAN,2)
		caption(43,208,426,22,"Bot-O   ·   Cocokkan kelima bintang sekaligus.",11)
	caption(39,235,116,21,"Terminal 2 / 3",11,CYAN)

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
