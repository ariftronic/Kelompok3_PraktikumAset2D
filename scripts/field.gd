extends "res://scripts/canvas.gd"

signal quiz_requested(index: int)
signal dome_reached
signal rescue_requested

const BG = ["DataranKarat","LembahMeteor","Bintang","Gerhana","PusatGalaksi"]
const TITLES = ["Dataran Karat","Lembah Meteor","Bintang","Gerhana","Pusat Galaksi"]
const BRIEF = ["Lompati batu. Tekan E atau Segitiga di tiga terminal, lalu di kubah.","Meteor jatuh di tanda kuning. Hindari titik benturan!","Ambil 3 kristal tinggi dari pijakan bergerak untuk menyambung rasi.","Aktifkan 4 bintang rasi. Zona biru menghemat oksigen saat gerhana.","Aktifkan 5 bintang, pecahkan studi kasus, lalu pulihkan inti galaksi."]
const FLOOR_Y = 223.0
var stage := 0
var width := 0.
var terminals := []
var platforms: Array[Rect2] = []
var origins := []
var crystals: Array[Vector2] = []
var collected := []
var supplies := []
var consumed := []
var rocks := []
var solved := []
var failures := []
var score := 0
var first_try := 0
var stars := 0
var x := 36.
var feet := FLOOR_Y
var vy := 0.
var grounded := true
var facing_left := false
var flying := false
var walking := false
var bot_feet := Vector2.ZERO
var bot_walking := false
var bot_faces_left := false
var oxygen := 100.
var fuel := 100.
var checkpoint := 36.
var clock := 0.
var camera_x := 0.
var meteor_time := 0.
var meteor_direction := 0
var target := 0.
var shield := 0.
var jet_delay := 0.
var hint := ""
var hint_until := 0.

func reset_field(n):
	stage=n
	width=1470+145*n
	terminals=[width*.24,width*.55,width*.83]
	supplies=[width*.17,width*.43,width*.72,width*.91]
	rocks.clear()
	for i in range(n+1):
		rocks.append(width*[.31,.66,.38,.875,.115][i])
	platforms.clear()
	origins.clear()
	crystals.clear()
	for i in 7:
		var p := Rect2(128+i*(width-390)/7,FLOOR_Y-27-(i+n%3)%3*13,74-n*6,10)
		platforms.append(p)
		origins.append(p.position.x)
		crystals.append(Vector2(p.get_center().x,p.position.y-12))
		crystals.append(Vector2(p.position.x+83,FLOOR_Y-14))
	collected.resize(14)
	collected.fill(false)
	consumed=[false,false,false,false]
	solved=[false,false,false]
	failures=[0,0,0]
	score=0
	first_try=0
	stars=0
	checkpoint=36
	clock=0
	recover()
	shield=0
	jet_delay=0
	facing_left=false
	walking=false
	meteor_time=period()
	meteor_direction=-1
	target=width*.25
	notify_player(BRIEF[n],5)

func recover():
	x=checkpoint
	feet=FLOOR_Y
	bot_feet=Vector2(x+34,feet)
	bot_walking=false
	bot_faces_left=false
	vy=0
	grounded=true
	flying=false
	oxygen=100
	fuel=100
	shield=2
	camera_x=clampf(x-206,0,width-512)
	notify_player("Persediaan penuh. Terminal yang sudah aktif tetap tersimpan.")

func period(): return 4.2-stage*.45

# Time remaining in the final second before impact.
func meteor_position(time_left: float) -> Vector2:
	var start_x := clampf(target-meteor_direction*178,12,width-12)
	return Vector2(lerpf(target,start_x,time_left),FLOOR_Y-220*time_left)

func needed(): return 0 if stage<2 else stage+1
func eclipse(): return stage>=3 and fmod(clock,12)>=(8 if stage==3 else 6)
func notify_player(msg,t=3): hint=msg; hint_until=clock+t
func key(k): return Input.is_physical_key_pressed(k)
func pad(b) -> bool: return Input.get_connected_joypads().any(func(d): return Input.is_joy_button_pressed(d,b))
func stick(a) -> float: return Input.get_connected_joypads().reduce(func(s,d): return s+Input.get_joy_axis(d,a),0.0)
func pad_on() -> bool: return not Input.get_connected_joypads().is_empty()

func hit(cost):
	if shield<=0:
		shield=1.3
		oxygen=maxf(0,oxygen-cost)
		sound("Bahaya")
		notify_player("Benturan! Oksigen berkurang.")

func interact():
	for i in 3:
		if absf(x-terminals[i])<35 and feet>FLOOR_Y-24:
			if solved[i]: notify_player("Terminal ini sudah pulih.")
			else: quiz_requested.emit(i)
			return
	if absf(x-(width-56))<45 and feet>FLOOR_Y-26:
		if stars<needed(): notify_player("Cari kristal tinggi. Rasi %d/%d."%[stars,needed()])
		elif solved.has(false): notify_player("Kubah menunggu %d terminal lagi."%solved.count(false))
		else: dome_reached.emit()
	elif Vector2(x,feet).distance_to(bot_feet)<65: notify_player("Bot-O: "+BRIEF[stage],5)

func move_bot(dt: float) -> int:
	var astra := Vector2(x,feet)
	var follow_x := x+34 if facing_left or x<50 else x-34
	var goal := Vector2(clampf(follow_x,15,width-20),feet)
	var pickup := -1
	# Even indices are high crystals used for constellation objectives.
	for i in range(1,crystals.size(),2):
		if not collected[i] and astra.distance_to(crystals[i])<66:
			goal=crystals[i]+Vector2.DOWN*14
			pickup=i
			break
	var step := bot_feet.move_toward(goal,172*dt)
	bot_walking=absf(step.x-bot_feet.x)>.1
	if bot_walking: bot_faces_left=step.x<bot_feet.x
	bot_feet=step
	return pickup if pickup>=0 and bot_feet.distance_to(goal)<8 else -1

func advance(dt):
	clock+=dt
	if stage>=2:
		for i in platforms.size():
			var p := platforms[i]
			var next_x: float = origins[i]+(40+stage*5)*sin(clock*(.6+stage*.13)+i)
			if grounded and absf(feet-p.position.y)<1 and x>p.position.x-3 and x<p.end.x+3:
				x+=next_x-p.position.x
			p.position.x=next_x
			platforms[i]=p
			crystals[i*2].x=p.get_center().x
	var rate := .60+stage*.08
	if eclipse():
		rate=1.65
		for cx in supplies:
			if absf(cx-x)<26 and feet>FLOOR_Y-45: rate=.15
	oxygen-=dt*rate
	shield-=dt
	jet_delay-=dt
	var lx := stick(JOY_AXIS_LEFT_X)
	var dir := int(key(KEY_D) or key(KEY_RIGHT) or pad(JOY_BUTTON_DPAD_RIGHT) or lx>.5)-int(key(KEY_A) or key(KEY_LEFT) or pad(JOY_BUTTON_DPAD_LEFT) or lx<-.5)
	walking=dir!=0
	if walking: facing_left=dir<0
	x=clampf(x+dir*102*dt,15,width-20)
	flying=(key(KEY_SPACE) or pad(JOY_BUTTON_X) or pad(JOY_BUTTON_RIGHT_SHOULDER)) and fuel>0
	var before := feet
	grounded=false
	if flying:
		if jet_delay<=0:
			sound("Jetpack")
			jet_delay=.55
		vy=maxf(-100,vy-470*dt)
		fuel=maxf(0,fuel-18*dt)
	else: vy=minf(205,vy+260*dt)
	feet+=vy*dt
	if feet<63:
		feet=63
		vy=maxf(0,vy)
	if vy>=0:
		var surface := FLOOR_Y
		for p in platforms:
			if x>p.position.x-3 and x<p.end.x+3 and before<=p.position.y+1 and feet>=p.position.y: surface=minf(surface,p.position.y)
		if feet>=surface:
			feet=surface
			grounded=true
			vy=0
			if not flying: fuel=minf(100,fuel+24*dt)
	var bot_pickup := move_bot(dt)
	for i in crystals.size():
		if not collected[i] and (i==bot_pickup or (absf(x-crystals[i].x)<16 and absf(feet-19-crystals[i].y)<24)):
			collected[i]=true
			score+=1
			sound("Kristal")
			if i==bot_pickup and clock>=hint_until: notify_player("Bot-O mengambil kristal untukmu.",1.6)
			if needed()>0 and i%2==0:
				stars+=1
				notify_player("Bintang rasi menyala  %d/%d"%[stars,needed()] if stars<=needed() else "Bintang bonus  %d/7"%stars)
				if stars==7:
					fuel=100
					oxygen=minf(100,oxygen+20)
					sound("Restorasi")
					notify_player("Rasi lengkap! +20 oksigen dan jetpack penuh.")
	for i in supplies.size():
		if not consumed[i] and absf(x-supplies[i])<18 and feet>FLOOR_Y-25:
			consumed[i]=true
			oxygen=minf(100,oxygen+35)
			fuel=100
			sound("IsiUlang")
	if checkpoint==36 and x>=width*.48:
		checkpoint=width*.48
		sound("Checkpoint")
		notify_player("Checkpoint tersimpan")
	for rx in rocks:
		if absf(x-rx)<13 and feet>=FLOOR_Y-14: hit(9)
	var previous_time := meteor_time
	meteor_time-=dt
	if meteor_time<2.25 and previous_time>=2.25:
		target=clampf(x+dir*86,30,width-30)
	if meteor_time<=0:
		meteor_time=period()
		meteor_direction=(meteor_direction+2)%3-1
	if meteor_time<=1:
		var head := meteor_position(meteor_time)
		if absf(feet-20-head.y)<26 and absf(x-head.x)<18: hit(12)
	camera_x=clampf(x-206,0,width-512)
	if oxygen<=0:
		oxygen=0
		rescue_requested.emit()

func prop(id,wx,y,w,h): pic("Dunia/Objek/"+id,wx-camera_x-w/2.,y,w,h)
func frame(id,idx,xx,yy,s,flip=false): pic("Karakter/Frames/%s/%s_%02d"%[id,id,idx+1],xx,yy,s,s,flip)

# Palette shared by all Latar art, so the generated layers match it exactly.
const SKY = Color("#1d1e2c")
const DEEP = Color("#151624")
const SOIL = Color("#5c3d2e")
const ACCENTS = [["#4cc9f0","#f4d35e"],["#f4d35e","#4cc9f0"],["#f4d35e","#7209b7"],["#7209b7","#f4d35e"],["#4cc9f0","#7209b7"]]

func hash01(i: int, s: int) -> float: return fposmod(sin(i*12.9898+s*78.233)*43758.5453,1.)

# 1D value noise in 0..1; jagged (linear) for far peaks, smooth for rolling hills.
func noise1(wx: float, step: float, s: int, smooth: bool) -> float:
	var i := floori(wx/step)
	var t := wx/step-i
	if smooth: t=t*t*(3-2*t)
	return lerpf(hash01(i,s),hash01(i+1,s),t)

const FAR_Y = 140
const NEAR_Y = 176
var backdrop_for := -1
var far_tex: ImageTexture
var near_tex: ImageTexture
var sky_stars := []

# Bake the generated layers once per level; drawing them is then one texture call each.
func build_backdrop():
	backdrop_for=stage
	var a0 := Color(ACCENTS[stage][0])
	var a1 := Color(ACCENTS[stage][1])
	var span := width-35.  # distance Astra can travel in this level
	# Far jagged ridge, tinted toward the sky for depth.
	var far := SOIL.lerp(SKY,.55)
	var img := Image.create_empty(ceili(span*.3)+520,int(FLOOR_Y)-FAR_Y,false,Image.FORMAT_RGBA8)
	for c in range(0,img.get_width(),2):
		var top := floori(148+28*noise1(c,56,11,false)+8*noise1(c,14,12,false))-FAR_Y
		img.fill_rect(Rect2i(c,top,2,img.get_height()-top),far)
		img.fill_rect(Rect2i(c,top,2,1),far.lerp(a0,.35))
	far_tex=ImageTexture.create_from_image(img)
	# Near rolling hills with a lit rim and the odd crystal.
	img=Image.create_empty(ceili(span*.55)+520,int(FLOOR_Y)-NEAR_Y,false,Image.FORMAT_RGBA8)
	for c in range(0,img.get_width(),2):
		var top := floori(190+20*noise1(c,96,21,true)+5*noise1(c,26,22,true))-NEAR_Y
		img.fill_rect(Rect2i(c,top,2,img.get_height()-top),SOIL)
		img.fill_rect(Rect2i(c,top+9,2,maxi(0,img.get_height()-top-9)),SOIL.lerp(DEEP,.35))
		img.fill_rect(Rect2i(c,top,2,2),SOIL.lerp(a1,.75))
		if c%4==0 and hash01(c>>2,33)>.965:
			img.fill_rect(Rect2i(c+1,top-5,2,5),a0)
			img.fill_rect(Rect2i(c,top-3,4,2),a0.lerp(SOIL,.3))
	near_tex=ImageTexture.create_from_image(img)
	# Stars over the whole distance the sky layer travels; kept above the ridges.
	sky_stars.clear()
	for cx in ceili((span*.05+520)/12):
		for cy in range(2,11):
			var h := hash01(cx*37+cy,7+stage)
			if h>=.84: sky_stars.append([Vector2(cx*12+floorf(hash01(cx,cy)*11),cy*12+floorf(hash01(cy,cx)*11)),[Color.WHITE,a0,a1][int(h*1000)%3],h])

# Long background in layers, each scrolling slower the farther it is. Built from world position, so it never repeats.
func draw_backdrop(bg: String):
	if backdrop_for!=stage: build_backdrop()
	var a0 := Color(ACCENTS[stage][0])
	var a1 := Color(ACCENTS[stage][1])
	var t := maxf(x-15,0)
	draw_rect(Rect2(0,0,512,288),SKY)
	for b in 8: draw_rect(Rect2(0,104+b*12,512,12),Color(a1,.012*(b+1)))
	# Twinkling stars, 5% speed.
	var sx := floorf(t*.05)
	for s in sky_stars:
		var p: Vector2 = s[0]-Vector2(sx,0)
		if p.x<-2 or p.x>514: continue
		var c: Color = s[1]
		c.a=.5+.35*sin(clock*2.2+s[2]*60)
		draw_rect(Rect2(p,Vector2.ONE),c)
		if s[2]>.985:
			draw_rect(Rect2(p+Vector2(-1,0),Vector2(3,1)),Color(c,c.a*.6))
			draw_rect(Rect2(p+Vector2(0,-1),Vector2(1,3)),Color(c,c.a*.6))
	# The stage's art as a distant landmark (sky made transparent, edges faded), 15% speed, centred mid-level.
	var landmark_x := floorf((width*.5-x)*.15)
	pic("Latar/Landmark/"+bg,landmark_x,0,512,288)
	draw_stage_sky(landmark_x)
	draw_texture_rect_region(far_tex,Rect2(0,FAR_Y,512,FLOOR_Y-FAR_Y),Rect2(floorf(t*.3),0,512,FLOOR_Y-FAR_Y))
	draw_texture_rect_region(near_tex,Rect2(0,NEAR_Y,512,FLOOR_Y-NEAR_Y),Rect2(floorf(t*.55),0,512,FLOOR_Y-NEAR_Y))
	# Drifting dust in front of the hills.
	for i in 26:
		var dx := fposmod(hash01(i,61)*700-t*.8-clock*(4+hash01(i,62)*6),560)-24
		var dy := 60+hash01(i,63)*150+sin(clock*.8+i)*4
		draw_rect(Rect2(floorf(dx),floorf(dy),1,1),Color(a0 if i%3==0 else Color.WHITE,.18+.12*sin(clock*1.5+i)))

# Coordinates for the constellation, corona and core rings follow the landmark artwork.
const CONSTELLATION = [Vector2(151,103),Vector2(174,93),Vector2(205,67),Vector2(233,43),Vector2(261,59)]

func draw_stage_sky(landmark_x: float):
	match stage:
		0:
			# Wind lifts rust-coloured dust in short gusts above the ridge.
			for i in 16:
				var drift := fposmod(i*71-clock*(26+i%4*8)+landmark_x,552.0)-20
				var y := 119+i%6*6+sin(clock*1.2+i)*4
				draw_rect(Rect2(floorf(drift),floorf(y),3+i%7,1),Color("#ce95695c"))
		1:
			# Distant showers stay high above the playable meteor paths.
			for i in 3:
				var time := clock+i*.32
				var age := fmod(time,4.8)
				if age>.9: continue
				var shower := floori(time/4.8)
				var velocity := Vector2(115 if shower%2==0 else -115,44+i*5)
				var head := Vector2(72+hash01(shower*3+i,12)*350,28+i*10)+velocity*age
				draw_line((head-velocity*.10).round(),head.round(),Color(CYAN,.75*sin(PI*age/.9)),1)
		2:
			var progress := fmod(clock*.9,CONSTELLATION.size()-1)
			var k := floori(progress)
			var spark: Vector2 = CONSTELLATION[k].lerp(CONSTELLATION[k+1],progress-k)
			spark=(spark+Vector2(landmark_x,0)).round()
			draw_circle(spark,4,Color(CYAN,.23))
			draw_rect(Rect2(spark-Vector2.ONE,Vector2(3,3)),CYAN)
		3:
			var sun := Vector2(landmark_x+278,92)
			for i in 12:
				var angle := i*TAU/12+clock*.045
				var ray := Vector2.from_angle(angle)
				var flare := .5+.5*sin(clock*2+i*1.7)
				draw_line((sun+ray*72).round(),(sun+ray*(74+flare*8)).round(),Color(GOLD,.24+flare*.48),2)
		4:
			for i in 8:
				var upper := i%2==0
				var angle := i*PI/4+clock*(.85 if upper else -.7)
				var orbit := Vector2(cos(angle)*(51 if upper else 68),sin(angle)*(11 if upper else 15))
				var spark := (Vector2(landmark_x+264,54 if upper else 122)+orbit).round()
				draw_circle(spark,3,Color(CYAN,.25))
				draw_rect(Rect2(spark-Vector2.ONE,Vector2(2,2)),CYAN)

func draw_field():
	for j in 3:
		pic("Dunia/Variasi/Rover"+"ABC"[(j+stage)%3],width*(.12+j*.33)-camera_x,FLOOR_Y-25,42,25)
	for i in range(floori(camera_x/32),ceili((camera_x+512)/32)):
		pic("Dunia/Tiles/"+BG[stage]+"_Tanah",i*32-camera_x,FLOOR_Y,32,66)
	for p in platforms: pic("Dunia/Objek/pijakan",p.position.x-camera_x,p.position.y,p.size.x,12)
	for i in rocks.size(): pic("Dunia/Variasi/Meteor"+"ABC"[(i+stage)%3],rocks[i]-camera_x-13,FLOOR_Y-21,27,21)
	for i in 3: prop("terminal_on" if solved[i] else "terminal",terminals[i],FLOOR_Y-32,38,32)
	for i in crystals.size():
		if not collected[i]: prop("crystal",crystals[i].x,crystals[i].y-8+sin(clock*3+i)*2,16,16)
	for i in supplies.size():
		if not consumed[i]: prop("canister",supplies[i],FLOOR_Y-21,14,21)
	prop("beacon" if checkpoint==36 else "beacon_on",width*.48,FLOOR_Y-36,20,36)
	prop("dome",width-56,FLOOR_Y-61,72,61)
	var bot_x := roundf(bot_feet.x-camera_x)
	if bot_feet.y<FLOOR_Y-2:
		draw_rect(Rect2(bot_x-3,bot_feet.y-4,6,3+int(clock*12)%3),CYAN)
	frame("BotO_Walk" if bot_walking else "BotO_Idle",int(clock*9)%(6 if bot_walking else 4),bot_x-24,bot_feet.y-44,48,bot_faces_left)
	var act := "Idle"
	var idx := int(clock*8)%4
	if flying: act="Jetpack"; idx=int(clock*9)%4
	elif not grounded: act="Jump"; idx=3 if vy<0 else 6
	elif walking: act="Walk"; idx=int(clock*10)%6
	if shield<=0 or int(clock*12)%2==0: frame("Astra_"+act,idx,x-camera_x-32,feet-58,64,facing_left)
	if meteor_time<2.25:
		draw_line(Vector2(target-camera_x-8,FLOOR_Y-1),Vector2(target-camera_x+8,FLOOR_Y-1),GOLD,2)
		if meteor_time<=1:
			var head := meteor_position(meteor_time)
			var heading := (meteor_position(meteor_time-.001)-head).angle()
			# The rock is at (9,22) in the sprite, with the flame pointing up-right.
			draw_set_transform(head-Vector2(camera_x,0),heading-Vector2(-18,20).angle())
			pic("Dunia/Efek/Meteor/Meteor_%02d"%(int(clock*12)%5),-9,-22,32,32)
			draw_set_transform(Vector2.ZERO)
		else: caption(target-camera_x-10,FLOOR_Y-60,20,25,"!",18,GOLD)
	if eclipse():
		draw_rect(Rect2(0,0,512,223),Color(.13,.055,.2,.22))
		for cx in supplies: draw_rect(Rect2(cx-camera_x-26,FLOOR_Y-45,52,45),Color(.2,.8,.95,.28))
	panel(4,4,504,23)
	caption(7,4,70,20,"O₂   %d%%"%ceili(oxygen),10,CYAN)
	caption(77,4,83,20,"Energi   %d%%"%ceili(fuel),10,GOLD)
	caption(161,4,161,20,"Kristal %d   •   Terminal %d/3"%[score,solved.count(true)],10)
	caption(322,4,130,20,TITLES[stage],11,GOLD)
	if needed()>0:
		panel(8,31,110,20)
		caption(8,31,110,20,"Bintang rasi  %d/%d"%[mini(stars,needed()),needed()],10,GOLD)
	var e := "Segitiga" if pad_on() else "E"
	var msg := "Stik  Jalan   •   Silang  Lompat   •   Kotak  Jetpack   •   Segitiga  Aksi   •   Options  Jeda" if pad_on() else "A/D  Jalan    •    W  Lompat    •    Spasi  Jetpack    •    E  Aksi    •    P  Jeda"
	if eclipse(): msg="Fase gerhana • Berlindung di zona biru dekat tabung oksigen."
	for i in 3:
		if absf(x-terminals[i])<35: msg="Terminal telah pulih" if solved[i] else e+"  •  Buka Terminal Pengetahuan"
	if absf(x-(width-56))<45: msg=e+"  •  Masuk ke kubah"
	if clock<hint_until: msg=hint
	panel(8,249,496,29)
	caption(14,249,484,29,msg,10)
