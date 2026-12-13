extends "res://scripts/experiments.gd"

const PROLOGUE_TIME = 8.4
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
const MEMORIES = [
	["Frekuensi pertama","Kamu juga dengar itu? Dua pendek, satu panjang.","Kurekam di antenaku. Kalau kamu rindu rumah, kita putar lagi.","Terima kasih, Bot-O. Sekarang kita punya petunjuk."],
	["Suara di antara meteor","Aku hampir lupa bagaimana suara hujan di atap rumah.","Tadi aku merekam meteor. Mungkin kita bisa mendengarnya berdua?","Kedengarannya mirip. Duduk di sini sebentar, ya."],
	["Satelit tua","Satelit itu hanya meneruskan pesan. Siapa yang mengirimnya?","Entahlah. Tapi ada yang terus memanggil, bahkan saat kita jauh.","Seperti kamu waktu aku tersesat di antara bintang."],
	["Dalam gelap","Bot-O, kenapa antenamu ikut berkedip?","Aku takut gelap. Boleh aku tetap di sampingmu?","Tentu. Kali ini aku yang menjagamu."],
	["Titik biru","Bot-O, menurutmu Ibu masih menunggu?","Sinyalnya masih ada, Astra. Lihat titik biru itu!","Kalau begitu, ayo pulang. Bersama."]
]
var memory := 0
var line_number := 1
var replay_scene := false
var porch_hint := ""
const SIGNALS = [[1,3,1],[1,1,3],[3,1,1]]
var home_order := [0,1,2]

func draw_memory(t: float):
	pic("Latar/"+("OrbitBumi" if memory==4 else BG[memory]),0,0,512,288)
	draw_rect(Rect2(0,0,512,288),Color(INK,.29))
	var speaking := line_number==2
	var blink := fmod(t,3.)<.13
	var mood := "blink" if blink else "happy" if line_number==3 else "surprise" if memory in [0,2] else "look"
	draw_astra(Vector2(161,173),142,"Idle",int(t*4)%4,mood)
	draw_bot(Vector2(346,163+4*sin(t*4)),t,"talk" if speaking else "happy" if line_number==3 else "idle",true,116,fmod(t,.9))
	panel(18,13,364,30)
	caption(30,13,334,30,"Kenangan %02d   ·   "%(memory+1)+MEMORIES[memory][0],13,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	draw_signal(Vector2(230,101),t)
	panel(18,174,476,105)
	pic("Karakter/Pose/"+("boto_enc_b" if speaking else "astra_happy_b" if line_number==3 else "astra_conf_b"),31,188,52,69)
	caption(96,180,380,18,"BOT-O" if speaking else "ASTRA",12,CYAN,HORIZONTAL_ALIGNMENT_LEFT)
	caption(96,198,378,48,MEMORIES[memory][line_number],12,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)

func draw_neighborhood(t: float):
	pic("Latar/PulangKeBumi",0,0,512,288)
	draw_rect(Rect2(0,0,512,288),Color(DEEP,.72))
	panel(24,12,464,73)
	heading(40,39,432,"SINYAL PULANG",15)
	caption(32,45,448,19,"Cari lampu teras yang berkedip dua kali pendek, lalu panjang.",11)
	draw_signal(Vector2(232,73),t)
	for i in 3:
		var px := 104+i*152
		var pattern: Array = SIGNALS[home_order[i]]
		var phase := fmod(t,2.4)
		var lit := false
		var start := 0.
		for j in 3:
			var length := .22 if pattern[j]==1 else .76
			var active := phase>=start and phase<start+length
			if active: lit=true
			var w := 7 if pattern[j]==1 else 18
			draw_rect(Rect2(px-31+j*25-w*.5+6,189,w,5),GOLD if active else Color("#9396ac"))
			start+=length+.18
		draw_rect(Rect2(px-46,130,92,50),Color(["#634976","#334e70","#664c52"][i]))
		draw_colored_polygon(PackedVector2Array([Vector2(px-59,133),Vector2(px,94-i*3),Vector2(px+59,133)]),INK)
		draw_rect(Rect2(px-12,146,24,34),DEEP)
		for side in [-1,1]:
			draw_rect(Rect2(px+side*29-8,143,16,17),Color("#b68155"))
			draw_rect(Rect2(px+side*29-1,143,2,17),INK)
		draw_rect(Rect2(px-6,134,12,7),GOLD if lit else DEEP)
		if lit: glow(Vector2(px,140),Vector2(43,40),Color(GOLD,.84))
	caption(16,238,354,32,porch_hint if porch_hint else "Bot-O   ·   Aku akan memutar rekamannya lagi.",11,CYAN)

var menu_selection: Button
var cleared := 0
var elapsed := 0.
var opened_at := 0.0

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

func pulse_id(t: float) -> int:
	var beat := fposmod(t,2.4)
	if beat<.22: return 0
	if beat>=.4 and beat<.62: return 1
	if beat>=.8 and beat<1.56: return 2
	return -1

func draw_signal(at: Vector2, t: float):
	for i in 3:
		var p := at+Vector2(17*i,0)
		var color := GOLD if pulse_id(t)==i else Color("#8497b6")
		if i==2: draw_rect(Rect2(p-Vector2(4,3),Vector2(22,6)),color)
		else: draw_circle(p,4,color)
		if pulse_id(t)==i: glow(p,Vector2(20,14),Color(GOLD,.55))

func cockpit(t: float, alarm: bool):
	pic("Latar/OrbitBumi",0,0,512,288)
	for i in (15 if low_detail else 56):
		var px := fposmod(i*193-t*(28+17*(i%6)),550)-18
		draw_rect(Rect2(floorf(px),i*47%213,2+i%4,1),Color(CYAN,.68))
	for side in [-1,1]:
		var start := Vector2(256+side*207,0)
		draw_line(start,start+Vector2(side*66,207),INK,32)
		draw_line(start,start+Vector2(side*66,207),Color("#506080"),4)
	draw_rect(Rect2(0,203,512,85),DEEP)
	draw_rect(Rect2(0,205,512,4),Color("#6b7195"))
	for i in 16:
		var dx := 10+31*i
		draw_rect(Rect2(dx,220,24,17),INK)
		for j in 3:
			draw_rect(Rect2(dx+2+7*j,222,5,11),GOLD if (i+j+int(t*3))%5==0 else CYAN.darkened(.48))
	if alarm:
		var red := Color("#ff665a")
		draw_rect(Rect2(0,0,512,288),Color(red,.09+.08*sin(t*14)))
		glow(Vector2(256,32),Vector2(167,138),Color(red,.62))
		panel(177,62,158,31)
		caption(178,62,156,31,"MESIN MATI",15,red)
		var jolt := 0. if reduce_shake else sin(t*24)*3
		draw_astra(Vector2(159+jolt,239),176,"Rentang",mini(int(t*7)%8,7),"surprise",false,-.14)
		draw_bot(Vector2(350,213+jolt),t,"alert",true,117,t)
		draw_signal(Vector2(235,166),t)

func draw_prologue(t: float):
	if cleared>0:
		cockpit(t,false)
		panel(32,53,448,163)
		heading(40,84,432,"SINYAL PULANG")
		pic("UI/Peta/Pemulihan_%d"%(cleared*20),42,96,428,81)
		caption(46,181,420,26,"Bot-O   ·   %d dari 5 wilayah sudah bercahaya."%cleared,12,CYAN)
		draw_signal(Vector2(235,252),t)
		return
	var message := "Astra dan Bot-O sedang dalam perjalanan pulang ke Bumi."
	if t<1.55:
		draw_texture_rect_region(asset("Latar/Menu",".png"),Rect2(0,0,512,288),Rect2(8+t*16,0,288,162),Color(.64,.64,.8))
		for i in 55:
			var px := fposmod(i*137-t*(42+38*(i%5)),544)-16
			draw_rect(Rect2(floorf(px),i*59%288,2+i%5,1),Color(CYAN,.5))
		var flight := smoothstep(0,1.55,t)
		var zoom := .72+1.05*flight+5*smoothstep(1.04,1.55,t)
		draw_ship(t,Vector2(-63+314*flight,133+5*sin(t*4)+zoom*6),-.08,zoom)
	elif t<3:
		cockpit(t,true)
		message="Bot-O: Mesin mati! Astra, kita kehilangan ketinggian!"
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
		if t>5.38:
			var signal_time := t-5.38
			panel(62,58,165,70)
			caption(64,62,161,27,"SINYAL TAK DIKENAL",11,CYAN)
			draw_signal(Vector2(122,104),signal_time)
			draw_bot(Vector2(226,226),signal_time,"talk",true,68,signal_time)
			message="Bot-O: Dua pendek, satu panjang. Siapa yang memanggil kita?"
	draw_rect(Rect2(0,0,512,38),INK)
	caption(16,0,380,38,"JALUR PULANG" if t<1.55 else "SINYAL HILANG" if t<3 else "PENDARATAN DARURAT" if t<5.38 else "SINYAL PULANG",12,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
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
	pic("Karakter/Pose/boto_enc_b" if int(t*3)%3 else "Karakter/Pose/boto_puz_b",14,231,39,49)
	caption(64,230,424,18,"BOT-O",11,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	caption(64,246,424,34,ARRIVAL_LINES[stage],12,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT)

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
		draw_porch(t>=6.1 and pulse_id(t-6.1)>=0)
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
		if t>=6.1: message="Astra: Itu lampu teras Ibu! Dua pendek, satu panjang…"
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
	cockpit(time,false)
	draw_rect(Rect2(0,239,268,49),DEEP)
	draw_rect(Rect2(0,237,268,3),Color("#556a89"))
	draw_rect(Rect2(21,177,89,8),INK)
	draw_rect(Rect2(26,178,78,2),CYAN)
	for k in 3:
		draw_rect(Rect2(26+k*8,185,4,18),Color("#485472"))
	panel(13,246,224,31)
	caption(24,247,128,29,"SINYAL PULANG",12,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	draw_signal(Vector2(174,262),time)
	for k in 5:
		var lamp := Vector2(29+18*k,25)
		draw_circle(lamp,4,GOLD if k<cleared else Color("#526387"))
		if k<cleared: glow(lamp,Vector2.ONE*12,Color(GOLD,.52))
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
