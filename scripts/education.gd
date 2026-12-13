extends "res://scripts/field.gd"

const CORE_BODIES = ["Matahari", "Bumi", "Bulan"]
const CORE_ROLES = ["Sumber cahaya", "Penghalang", "Dalam bayangan"]
const PLANETS = ["Merkurius","Venus","Bumi","Mars"]
const TOPICS = ["Tata Surya","Gerak Bumi","Rasi bintang","Gerhana Matahari","Gerhana Bulan"]
const LESSONS = [
	["Empat planet terdekat dengan Matahari", "Merkurius paling dekat dengan Matahari. Namun, Venus paling panas karena atmosfer tebalnya memerangkap panas."],
	["Rotasi dan revolusi", "Rotasi Bumi pada porosnya menyebabkan pergantian siang dan malam. Satu kali revolusi Bumi mengelilingi Matahari memerlukan waktu satu tahun."],
	["Pola rasi bintang", "Dari Bumi, bintang yang tampak berdekatan membentuk pola rasi. Jarak tiap bintang dari kita bisa sangat berbeda."],
	["Gerhana Matahari", "Bulan melintas di antara Matahari dan Bumi. Pengamat di daerah yang terkena bayangan Bulan melihat Matahari tertutup sebagian atau seluruhnya."],
	["Gerhana Bulan", "Saat purnama, Bumi bisa menghalangi sinar Matahari yang menuju Bulan. Bulan meredup ketika memasuki bayangan Bumi. Inilah gerhana Bulan."]
]
const OBSERVATIONS = [
	["Mengapa Mars berwarna merah?", "Warna merah Mars berasal dari besi oksida pada tanahnya. Planet yang tampak merah ini berada lebih jauh dari Matahari daripada Bumi."],
	["Kapan rover mengalami malam?", "Bayangkan rover berhenti di satu tempat. Rotasi Bumi membawa lokasi itu ke sisi yang membelakangi Matahari. Di sana, rover mengalami malam."],
	["Mengapa rasi tampak bergeser?", "Saat Bumi berputar, arah pandang kita ke langit ikut berubah. Dalam beberapa jam, pola yang sama tampak bergeser bersama."],
	["Satu gerhana, dua pemandangan", "Di dalam umbra Bulan, seluruh piringan Matahari tertutup. Di penumbra, hanya sebagian yang tertutup. Dua pengamat bisa melihat gerhana yang berbeda."],
	["Mengapa tidak setiap purnama?", "Orbit Bulan miring terhadap bidang orbit Bumi. Saat purnama, Bulan sering melintas di atas atau di bawah bayangan Bumi sehingga tetap terang."]
]

func draw_core(step: int, message: String):
	panel(36,16,440,256)
	heading(56,44,400,"FASE 3   PULIHKAN INTI")
	caption(56,49,400,37,"Bulan meredup saat purnama. Susun tiga benda langit sesuai perannya untuk membentuk gerhana Bulan.",12)
	draw_rect(Rect2(56,93,400,88),Color("#090f21"))
	for i in 3:
		var center := Vector2(119+i*137,128)
		var tint := GOLD if i==step else CYAN if i<step else Color("#9798b6")
		if i<2:
			var ray := GOLD if i<step else Color("#464565")
			var tip := center+Vector2(104,0)
			draw_line(center+Vector2(32,0),tip,ray,2)
			draw_polyline(PackedVector2Array([tip-Vector2(5,5),tip,tip-Vector2(5,-5)]),ray,2)
		if i<step:
			var size: int = [40,34,24][i]
			draw_circle(center,23,Color(tint,.12))
			pic("Edukasi/Sim_"+CORE_BODIES[i],center.x-size*.5,128-size*.5,size,size)
		else:
			draw_circle(center,21,Color(tint,.09))
			draw_arc(center,21,0,TAU,16,tint,2 if i==step else 1)
			caption(center.x-16,112,32,32,str(i+1),16,tint)
		caption(center.x-63,154,126,20,CORE_BODIES[i] if i<step else CORE_ROLES[i],11,tint)
	var retry := step==0 and not message.is_empty()
	if step>0: message="%d/3   ·   %s"%[step,message]
	elif not retry: message="Pilih sumber cahaya terlebih dahulu."
	caption(56,229,400,33,message,11,Color("#ffad99") if retry else CYAN)

func draw_feedback(question: Dictionary, success: bool, timeout: bool, explanation: String):
	panel(32,16,448,256)
	heading(50,44,412,"BENAR" if success else "WAKTU HABIS" if timeout else "OKSIGEN HABIS" if oxygen<=0 else "COBA LAGI")
	var result := "+%d poin"%(3+stage) if success else "−5 oksigen   ·   Sisa %d%%"%ceili(oxygen)
	if free_roam and not success: result="Coba lagi tanpa kehilangan oksigen"
	caption(50,48,412,20,result,12,CYAN if success else Color("#ffad99"))
	if success and question.has("diagram"):
		caption(50,68,412,58,explanation,12)
		pic("Edukasi/"+question.diagram,121,128,270,84)
	else:
		pic("Karakter/Pose/"+("astra_happy_b" if success else "astra_conf_b"),63,99,61,87)
		caption(144,87,305,20,"Penjelasan" if success else "Petunjuk",12,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
		caption(144,110,305,78,explanation,13,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)

func draw_recap():
	panel(36,16,440,256)
	heading(56,44,400,"INTI GALAKSI PULIH" if stage==4 else "CATATAN MISI")
	caption(56,49,400,20,LESSONS[stage][0],13,CYAN)
	draw_lesson_image(stage)
	caption(56,158,400,60,LESSONS[stage][1],12)

func draw_lesson_image(index: int):
	match index:
		0:
			for i in 4:
				var cx := 112+i*96
				draw_planet(i,Vector2(cx,102))
				caption(cx-45,125,90,20,PLANETS[i],11)
		1:
			var orbit := PackedVector2Array()
			for i in 65:
				orbit.append((Vector2(242,113)+Vector2.from_angle(i*TAU/64)*Vector2(110,34)).round())
			draw_polyline(orbit,Color("#637599"),1)
			draw_polyline(PackedVector2Array([Vector2(236,74),Vector2(244,79),Vector2(236,84)]),CYAN,2)
			pic("Edukasi/Sim_Matahari",220,91,44,44)
			pic("Edukasi/Sim_Bumi",336,97,32,32)
			draw_arc(Vector2(352,113),22,-2.6,PI*.5,24,GOLD,2)
			draw_polyline(PackedVector2Array([Vector2(358,130),Vector2(351,135),Vector2(358,140)]),GOLD,2)
			caption(56,103,72,20,"Revolusi",11,CYAN)
			caption(380,103,72,20,"Rotasi",11,GOLD)
		2: pic("UI/Peta/Pemulihan_100",128,79,256,70)
		3: pic("Edukasi/GerhanaMatahari",121,72,270,84)
		4: pic("Edukasi/GerhanaBulan",121,72,270,84)

func draw_planet(i: int, center: Vector2):
	if i==2:
		pic("Edukasi/Sim_Bumi",center.x-16,center.y-16,32,32)
		return
	var radius: int = [8,14,15,10][i]
	var color: Color = [Color("#b6a9a5"),GOLD,CYAN,Color("#e58259")][i]
	draw_circle(center,radius,color)
	draw_line(center+Vector2(-radius+2,-2),center+Vector2(radius-3,-2),color.lightened(.35),3)
	draw_line(center+Vector2(-3,4),center+Vector2(radius-2,4),color.darkened(.19),2)

const PUZZLE_STARS = [Vector2(222,149),Vector2(272,94),Vector2(323,130),Vector2(377,89),Vector2(433,129),Vector2(276,159),Vector2(385,158)]
const TASKS = [
	["Urutkan planet dari yang paling dekat dengan Matahari."],
	["Putar Bumi sampai rover tepat menghadap Matahari.","Putar Bumi sampai rover berada di tengah sisi malam."],
	["Sambungkan lima bintang mengikuti contoh dari kiri ke kanan."],
	["Pindahkan pengamat ke daerah gerhana total.","Sekarang cari tempat untuk melihat gerhana sebagian."],
	["Gerakkan Bulan hingga masuk ke dalam bayangan Bumi."]
]
const TIPS = ["Pilih dua nama planet untuk menukar posisinya.","Titik emas menandai posisi rover.","Pilih bintang pada peta sebelah kanan.","Titik emas di garis tegak menandai pengamat.","Perhatikan arah cahaya dari Matahari."]
const FINDINGS = [
	"Urutannya Merkurius, Venus, Bumi, lalu Mars.",
	"Rotasi Bumi membawa rover bergantian ke sisi siang dan sisi malam.",
	"Kelima bintang membentuk pola jika dilihat dari arah yang sama.",
	"Di penumbra, Bulan hanya menutupi sebagian piringan Matahari.",
	"Bumi menghalangi cahaya Matahari yang menuju Bulan."
]
var topic := 0
var observation := false
var puzzle_won := false
var puzzle_step := 0
var puzzle_msg := ""
var planet_slots := [0,1,2,3]
var swap_slot := -1
var swapped := Vector2i(-1,-1)
var model_position := 0
var model_from := 0.
var motion_start := -1.

func model_pose(time: float) -> float:
	var weight := smoothstep(0.,.22,time-motion_start)
	if topic==3: return lerpf(model_from,model_position,weight)
	return lerp_angle(model_from,model_position*PI/4,weight)

func draw_atlas(total: int, time: float):
	panel(10,12,492,261)
	heading(23,41,310,"ENSIKLOPEDIA ASTRONOMI",14)
	caption(340,24,147,20,"Teka-teki selesai  %d/5"%total,11,CYAN)
	draw_line(Vector2(25,49),Vector2(486,49),Color("#484060"))
	var entry: Array = OBSERVATIONS[topic] if observation else LESSONS[topic]
	caption(178,53,310,23,entry[0],12,CYAN)
	draw_rect(Rect2(178,78,310,82),Color("#090f21"))
	if observation:
		draw_set_transform(Vector2(183,80),0,Vector2.ONE*.75)
		var phase := time*.65
		if topic==2:
			var drift := Vector2(38*sin(phase),-12*cos(phase))
			draw_pattern(Vector2(80,87)+drift,1.05,false)
		elif topic==0:
			glow(Vector2(200,52),Vector2(66,50),Color("#ab4f38"))
			draw_set_transform(Vector2(333,119),0,Vector2.ONE*2.55)
			draw_planet(3,Vector2.ZERO)
		else:
			if topic==4: draw_model(0.,32*sin(phase))
			else: draw_model(phase if topic==1 else 2.*sin(phase))
	else:
		draw_set_transform(Vector2(141,33),0,Vector2.ONE*.75)
		draw_lesson_image(topic)
	draw_set_transform(Vector2.ZERO)
	caption(180,164,306,65,entry[1],11,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)

func draw_puzzle(time: float):
	panel(20,11,472,262)
	heading(41,38,430,"TEKA-TEKI SELESAI" if puzzle_won else TOPICS[topic].to_upper())
	var instruction: String = FINDINGS[topic] if puzzle_won else TASKS[topic][mini(puzzle_step,TASKS[topic].size()-1)]
	caption(37,42,438,26,instruction,11,CYAN)
	draw_rect(Rect2(39,72,434,103),Color("#090f21"))
	for i in 38:
		var star := Vector2(42+hash01(i,81)*425,76+hash01(i,19)*94)
		draw_circle(star,.8,Color(CYAN,.28+.15*sin(i+time*2)))
	match topic:
		0:
			pic("Edukasi/Sim_Matahari",43,100,42,42)
			var travel := smoothstep(0.,.32,time-motion_start)
			for i in 4:
				var center := Vector2(131+i*94,121)
				var tint := GOLD if swap_slot==i else CYAN if puzzle_won else Color("#494568")
				draw_arc(center,26,0,TAU,32,tint,2 if swap_slot==i else 1)
				caption(center.x-43,149,86,21,PLANETS[planet_slots[i]] if puzzle_won else str(i+1),11)
				if travel<1 and (i==swapped.x or i==swapped.y):
					var other := swapped.y if i==swapped.x else swapped.x
					center.x+=(other-i)*94*(1.-travel)
					center.y+=(-23 if i==swapped.x else 23)*sin(PI*travel)
				draw_planet(planet_slots[i],center)
		2:
			draw_line(Vector2(191,82),Vector2(191,165),Color("#494568"))
			caption(42,78,144,18,"Contoh",11,CYAN)
			draw_pattern(Vector2(57,145),.54,true)
			for i in puzzle_step:
				if i>0: draw_line(PUZZLE_STARS[i-1],PUZZLE_STARS[i],CYAN,2)
				if puzzle_won: draw_star(PUZZLE_STARS[i],7)
			if not puzzle_won and not puzzle_msg.is_empty():
				draw_arc(PUZZLE_STARS[puzzle_step],17+sin(time*6),0,TAU,28,GOLD,2)
		_:
			draw_set_transform(Vector2(56,71))
			draw_model(model_pose(time))
			draw_set_transform(Vector2.ZERO)
	if puzzle_won:
		var pop := sin(PI*clampf(time/.5,0,1))
		draw_star(Vector2(256,204),12+pop*5)
		for side in [-1,1]:
			draw_star(Vector2(256+side*34,207),7+pop*3)
	else:
		caption(39,205,434,30,TIPS[topic] if puzzle_msg.is_empty() else puzzle_msg,11,GOLD if puzzle_msg!="" else Color.WHITE)
		if topic in [1,3]: caption(160,237,192,26,"Langkah  %d/2"%(puzzle_step+1),11,CYAN)
		elif topic==2: caption(160,237,192,26,"Bintang  %d/5"%puzzle_step,11,CYAN)

func draw_pattern(origin: Vector2, zoom: float, numbered: bool):
	var last := origin
	for i in 5:
		var point: Vector2 = origin+(PUZZLE_STARS[i]-PUZZLE_STARS[0])*zoom
		if i>0: draw_line(last,point,CYAN,1.5)
		draw_star(point,5 if numbered else 8)
		if numbered: caption(point.x-8,point.y+4,16,15,str(i+1),10)
		last=point

# Each diagram uses a 400 × 104 local canvas shared by the atlas and the puzzles.
func draw_model(phase: float, tilt := 0.):
	var sun := Vector2(42,52)
	glow(sun,Vector2(54,51),Color(GOLD,.4))
	pic("Edukasi/Sim_Matahari",12,22,60,60)
	match topic:
		1:
			for y in [31,52,73]:
				draw_line(Vector2(81,y),Vector2(213,y),Color(GOLD,.7),1)
				draw_polyline(PackedVector2Array([Vector2(206,y-4),Vector2(213,y),Vector2(206,y+4)]),GOLD,2)
			var earth := Vector2(268,52)
			# Rotate the terrain and rover together, keeping the night side opposite the Sun.
			var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
			var corners := PackedVector2Array()
			for corner in uv: corners.append(earth+(corner*80-Vector2(40,40)).rotated(phase))
			draw_colored_polygon(corners,Color.WHITE,uv,asset("Edukasi/Sim_Bumi",".png"))
			var night := PackedVector2Array()
			for i in 25: night.append(earth+Vector2.from_angle(-PI/2+i*PI/24)*40)
			draw_colored_polygon(night,Color("#080c22c9"))
			draw_arc(earth,40,0,TAU,40,CYAN,1)
			draw_line(Vector2(268,12),Vector2(268,92),Color(CYAN,.55),1)
			draw_marker(earth+Vector2.from_angle(phase)*34)
		3:
			draw_colored_polygon(PackedVector2Array([Vector2(200,38),Vector2(283,15),Vector2(283,89),Vector2(200,66)]),Color("#917cd2"))
			draw_colored_polygon(PackedVector2Array([Vector2(200,38),Vector2(283,46),Vector2(283,58),Vector2(200,66)]),Color("#382751"))
			for side in [-1,1]:
				draw_line(sun+Vector2(0,side*30),Vector2(200,52+side*14),GOLD,1)
				draw_line(sun+Vector2(0,side*30),Vector2(200,52-side*14),Color(GOLD,.5),1)
			pic("Edukasi/Sim_Bulan",186,38,28,28)
			draw_line(Vector2(283,5),Vector2(283,99),CYAN,2)
			draw_marker(Vector2(283,52+phase*14))
			draw_circle(Vector2(351,52),32,Color("#1b2240"))
			draw_circle(Vector2(351,52),16,GOLD)
			if absf(phase)<2.65:
				draw_circle(Vector2(351,52+phase*12),17,Color("#1b2240"))
			draw_arc(Vector2(351,52),39,0,TAU,48,Color("#090f21"),15)
			draw_arc(Vector2(351,52),16,0,TAU,32,Color(GOLD,.55),1)
		4:
			var earth := Vector2(264,52)
			var shadow := PackedVector2Array([Vector2(264,28),Vector2(388,33),Vector2(388,71),Vector2(264,76)])
			draw_colored_polygon(shadow,Color("#483965"))
			for side in [-1,1]:
				draw_line(sun+Vector2(0,side*30),earth+Vector2(0,side*24),Color(GOLD,.75),1)
			var orbit := PackedVector2Array()
			var height := sqrt(39.*39.-tilt*tilt)
			var path := Transform2D(Vector2(94,tilt),Vector2(0,height),earth)
			for i in 65:
				orbit.append(path*Vector2.from_angle(i*TAU/64))
			draw_polyline(orbit,Color("#646495"),1)
			pic("Edukasi/Sim_Bumi",240,28,48,48)
			var moon := path*Vector2.from_angle(phase)
			draw_circle(moon,10,Color("#f3e4c6"))
			draw_circle(moon+Vector2(-3,3),3,Color("#c8b8ad"))
			draw_circle(moon+Vector2(4,-3),2,Color("#c8b8ad"))
			if moon.x>earth.x:
				var disk := PackedVector2Array()
				for i in 24: disk.append(moon+Vector2.from_angle(i*TAU/24)*10)
				for part in Geometry2D.intersect_polygons(disk,shadow):
					draw_colored_polygon(part,Color("#843835d9"))

func draw_marker(at: Vector2):
	draw_circle(at,7,INK)
	draw_circle(at,5,GOLD)
	draw_circle(at,2,Color.WHITE)

# Five restored stars trace the mission map towards Earth.
const RETURN_PATH = [Vector2(28,124),Vector2(76,79),Vector2(119,102),Vector2(170,51),Vector2(220,80)]

func draw_restoration(time: float):
	for i in RETURN_PATH.size():
		var point: Vector2 = RETURN_PATH[i]
		var age := time-i*.42
		if age<=-.42: break
		if i>0:
			var prev: Vector2 = RETURN_PATH[i-1]
			var tip := prev.lerp(point,smoothstep(-.42,0,age)).round()
			draw_line(prev,tip,Color(INK,.85),4)
			draw_line(prev,tip,CYAN,2)
			if age<0 and age>-.42: draw_circle(tip,3,Color.WHITE)
		if age<0: continue
		var pulse := .5+.5*sin(age*3)
		var flash := 1.0-smoothstep(0,.55,age)
		if flash>0: draw_arc(point,5+18*(1.0-flash),0,TAU,20,Color(GOLD,flash),2)
		draw_circle(point,10+pulse*3,Color(GOLD,.15+.12*pulse))
		draw_star(point,6+pulse+flash*4)
		draw_rect(Rect2(point-Vector2.ONE,Vector2(3,3)),Color.WHITE)
	# Small stars on the far side of the sky wake as the path completes.
	for i in 18:
		var light := smoothstep(1.6,2.7,time)*(.5+.5*sin(time*2+i*3.7))
		var p := Vector2(414+i*47%92,12+i*73%146)
		var tint := Color(CYAN if i%2==0 else GOLD,light)
		draw_rect(Rect2(p-Vector2(2,0),Vector2(5,1)),tint)
		draw_rect(Rect2(p-Vector2(0,2),Vector2(1,5)),tint)
