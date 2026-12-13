extends "res://scripts/companion.gd"

signal quiz_requested(index: int)
signal dome_reached
signal rescue_requested
signal transmission_requested
signal checkpoint_changed
signal relic_found
signal dash_perfected

const BG = ["DataranKarat","LembahMeteor","Bintang","Gerhana","PusatGalaksi"]
const TITLES = ["Dataran Karat","Lembah Meteor","Bintang","Gerhana","Pusat Galaksi"]
const BRIEF = ["Lompati batu. Tekan E atau Segitiga di tiga terminal, lalu di kubah.","Meteor jatuh di tanda kuning. Hindari titik benturan!","Ambil 3 kristal bertanda bintang dari pijakan bergerak untuk menyambung rasi.","Aktifkan 4 bintang rasi. Zona biru menghemat oksigen saat gerhana.","Aktifkan 5 bintang, pecahkan studi kasus, lalu pulihkan inti galaksi."]
const FLIGHT_CEILING = 96.0
const TERMINAL_REACH = 35.0
const DOME_REACH = 45.0
const CRYSTAL_REACH = 16.0
const COYOTE_TIME = .10
const JUMP_BUFFER = .12
const DASH_TIME = .16
const DASH_COOLDOWN = 1.5
const SCAN_TIME = 4.0
enum { MAGNET, BARRIER, ECO }
const POWER_TIME = [8,5,10]
const POWER_COLOR = [Color("#ff9fca"),CYAN,Color("#94f4af")]
const POWER_NAME = ["Magnet kristal","Perisai","Hemat oksigen"]
var power_until := [0.,0.,0.]
var dash_left := 0.
var dash_ready := 0.
var scan_until := 0.
var using_pad := false
var using_touch := false
var held_touches := {}
var touch_size := 100
var touch_alpha := 75

func touch_box(index: int) -> Rect2:
	var area: Rect2=TOUCH_AREAS[index]
	var scale_factor := touch_size*.01
	var anchor := Vector2(4 if index<2 else 508,108)
	return Rect2(anchor+(area.position-anchor)*scale_factor,area.size*scale_factor)

const TOUCH_KEYS = [KEY_A,KEY_D,KEY_SHIFT,KEY_E,KEY_W,KEY_SPACE]
const TOUCH_LABELS = ["←","→","Dash","E","Lompat","Jet"]
const TOUCH_AREAS = [Rect2(5,105,45,45),Rect2(54,105,45,45),Rect2(413,61,45,45),Rect2(462,61,45,45),Rect2(413,110,45,45),Rect2(462,110,45,45)]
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
var jump_grace := 0.
var jump_buffer := 0.
var tried_jump := false
var tried_jetpack := false
var facing_left := false
var flying := false
var walking := false
var oxygen := 100.
var fuel := 100.
var checkpoint := 36.
var camera_x := 0.
var camera_zoom := 1.
var jump_at := -1.
var brake_at := -1.
var low_detail := false
var shake_left := 0.
var bursts := []
var meteor_time := 0.
var meteor_direction := 0
var target := 0.
var radio_incoming := false
var capsule_x := -1.0
var transmission_read := false
var shield := 0.
var hurt_at := -1.0
var landed_at := -1.0
var lost_oxygen := 0
var jet_delay := 0.
var hint := ""
var hint_until := 0.
var free_roam := false
var timed_run := false
var run_time := 0.
var low_gravity := false
var combo := 0
var pickup_at := -10.
var perfect_left := 0.
var wave_at := -10.
var wave_from := 0.
var secret_open := false
var relic_taken := false
const RELICS = ["Astrolab kuningan","Jam Matahari","Peta bintang","Kaca gerhana","Batu Bulan"]
const REMARKS = ["Aneh, antena itu berkedip seperti sedang memanggil kita.","Aku mendengar suara di antara meteor. Kapsul radio?","Satelit itu mengulang sinyal kita! Lihat sayap birunya.","Bayangan ini dingin. Ayo berlindung di zona biru.","Penjaga itu gemetar. Mungkin ia juga butuh bantuan."]

func secret_x() -> float: return width*[.395,.365,.425,.335,.405][stage]
func near_wall() -> bool: return absf(x-secret_x())<45 and feet<FLOOR_Y-49
func near_relic() -> bool: return secret_open and absf(x-secret_x()-72)<22 and absf(feet-105)<28


func reset_field(n):
	stage=n
	run_time=0.
	low_gravity=false
	combo=0
	pickup_at=-10
	perfect_left=0
	wave_at=-10
	secret_open=false
	relic_taken=false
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
	reset_companion()
	tried_jump=false
	tried_jetpack=false
	recover()
	shield=0
	jet_delay=0
	facing_left=false
	walking=false
	meteor_time=period()
	meteor_direction=-1
	target=width*.25
	radio_incoming=false
	capsule_x=-1.0
	notify_player(BRIEF[n],0 if n==0 else 5)

func recover():
	x=checkpoint
	feet=FLOOR_Y
	bot_feet=Vector2(x+34,feet)
	bot_walking=false
	bot_faces_left=false
	bot_reaction=""
	idle_time=0
	camera_zoom=1.
	jump_at=-1
	brake_at=-1
	power_until.fill(0.)
	dash_left=0
	dash_ready=0
	scan_until=0
	vy=0
	grounded=true
	jump_grace=0
	jump_buffer=0
	shake_left=0
	hurt_at=-1
	landed_at=-1
	bursts.clear()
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
func eclipse_in() -> float: return (8 if stage==3 else 6)-fmod(clock,12) if stage>=3 else INF
func eclipse() -> bool: return eclipse_in()<=0
func sheltered_at(cx: float) -> bool: return absf(cx-x)<26 and feet>FLOOR_Y-45
func notify_player(msg,t=3): hint=msg; hint_until=clock+t
func key(k): return Input.is_physical_key_pressed(k) or held_touches.has(k)

func touch_field(event: InputEventScreenTouch):
	if not event.pressed or event.canceled:
		var released = held_touches.find_key(event.index)
		if released!=null: held_touches.erase(released)
		return
	for i in TOUCH_AREAS.size():
		if not touch_box(i).has_point(event.position): continue
		match TOUCH_KEYS[i]:
			KEY_E: interact()
			KEY_W: request_jump()
			KEY_SHIFT: request_dash()
			_: held_touches[TOUCH_KEYS[i]]=event.index
		return

func draw_touch_controls():
	for i in TOUCH_AREAS.size():
		var box := touch_box(i)
		var active := held_touches.has(TOUCH_KEYS[i])
		var alpha := touch_alpha*.01
		draw_rect(box,Color(INK,alpha*(1. if active else .76)))
		draw_rect(box,Color(GOLD if active else CYAN,alpha),false,1)
		caption(box.position.x,box.position.y,box.size.x,box.size.y,TOUCH_LABELS[i],roundi((17 if i in [0,1,3] else 10)*touch_size*.01),Color(GOLD if active else Color.WHITE,alpha))
func pad(b) -> bool: return Input.get_connected_joypads().any(func(d): return Input.is_joy_button_pressed(d,b))
func stick(a) -> float: return Input.get_connected_joypads().reduce(func(s,d): return s+Input.get_joy_axis(d,a),0.0)

func move_direction() -> int:
	var lx := stick(JOY_AXIS_LEFT_X)
	return int(key(KEY_D) or key(KEY_RIGHT) or pad(JOY_BUTTON_DPAD_RIGHT) or lx>.5)-int(key(KEY_A) or key(KEY_LEFT) or pad(JOY_BUTTON_DPAD_LEFT) or lx<-.5)

func request_dash():
	if clock<dash_ready: return
	var dir := move_direction()
	if meteor_danger() and meteor_time<=(FLOOR_Y-feet+20)/220.+.15 and absf(meteor_position((FLOOR_Y-feet+20)/220.).x-x)<18:
		perfect_left=.36
		dash_perfected.emit()
		notify_player("Perfect Dash! Hampir saja…",1.8)
		react_bot("alert")
		sound("Kristal",-3,1.65)
	if dir!=0: facing_left=dir<0
	dash_left=DASH_TIME
	dash_ready=clock+DASH_COOLDOWN
	burst(Vector2(x,feet-18),CYAN,20,true)
	sound("Jetpack",-3,1.65)

func request_jump():
	if grounded or jump_grace>0:
		jump_at=clock
		low_gravity=stage==2 and feet<FLOOR_Y-2
		vy=-138
		grounded=false
		jump_buffer=0
		jump_grace=0
		tried_jump=true
		sound("Lompat")
	else:
		jump_buffer=JUMP_BUFFER

func tutorial_prompt() -> String:
	if stage!=0 or solved.has(true) or x>=terminals[0]-TERMINAL_REACH: return ""
	if using_touch:
		if x<75: return "Bot-O: Tahan → untuk berjalan. Gunakan layar mendatar."
		if not tried_jump and x<175: return "Bot-O: Sentuh Lompat untuk naik ke pijakan."
		if not tried_jetpack and x<255: return "Bot-O: Tahan Jet untuk terbang. Mendarat untuk mengisi ulang."
		return "Bot-O: Sentuh E saat dekat terminal."
	if x<75:
		return "Bot-O: Arahkan stik kiri ke kanan untuk berjalan." if using_pad else "Bot-O: Tekan D atau → untuk berjalan ke kanan."
	if not tried_jump and x<175:
		return "Bot-O: Tekan %s untuk melompat ke pijakan."%("Silang" if using_pad else "W")
	if not tried_jetpack and x<255:
		return "Bot-O: Tahan %s untuk terbang. Mendarat untuk mengisi jetpack."%("Kotak" if using_pad else "Spasi")
	return "Bot-O: Dekati terminal di kanan, lalu tekan %s."%("Segitiga" if using_pad else "E")

func hit(cost):
	if not free_roam and shield<=0 and dash_left<=0 and clock>=power_until[BARRIER]:
		shield=1.3
		shake_left=.14
		hurt_at=clock
		lost_oxygen=mini(ceili(oxygen),cost)
		burst(Vector2(x,feet-24),Color("#ff936b"),23)
		oxygen=maxf(0,oxygen-cost)
		sound("Bahaya")
		notify_player("Benturan! Oksigen berkurang.")

# Reach checks shared by interact() and the on-screen prompt, so the prompt never promises what E won't do.
func terminal_in_reach() -> int:
	for i in 3:
		if absf(x-terminals[i])<TERMINAL_REACH and feet>FLOOR_Y-24: return i
	return -1
func dome_x() -> float: return width-56
func dome_in_reach() -> bool: return absf(x-dome_x())<DOME_REACH and feet>FLOOR_Y-26
func capsule_in_reach() -> bool:
	return capsule_x>=0 and not transmission_read and absf(x-capsule_x)<24 and feet>FLOOR_Y-24

func crystal_reach(i: int) -> float:
	# A magnet extends horizontal reach. Constellation stars still require altitude.
	if clock<power_until[MAGNET] and (i%2==1 or feet<FLOOR_Y): return 96.
	return CRYSTAL_REACH

func crystal_in_reach(i: int) -> bool:
	var height := 16 if needed()>0 and i%2==0 else 24
	return absf(x-crystals[i].x)<crystal_reach(i) and absf(feet-19-crystals[i].y)<height

# Everything still blocking the dome, or "" when it can be entered.
func dome_missing() -> String:
	if free_roam: return ""
	var parts := []
	if solved.has(false): parts.append("pulihkan %d terminal"%solved.count(false))
	if stars<needed(): parts.append("kumpulkan %d bintang rasi"%(needed()-stars))
	if parts.is_empty(): return ""
	var text: String = " dan ".join(parts)+" lagi"
	return text.left(1).to_upper()+text.substr(1)

func action_prompt() -> String:
	var e := "Segitiga" if using_pad else "E"
	if near_wall() and not secret_open: return e+"  ·  Pindai dinding berpendar"
	if near_relic() and not relic_taken: return e+"  ·  Ambil "+RELICS[stage]
	if capsule_in_reach(): return e+"  ·  Baca transmisi"
	var t := terminal_in_reach()
	if t>=0: return "" if solved[t] else e+"  ·  Buka terminal"
	if dome_in_reach():
		if free_roam: return e+"  ·  Kembali ke peta"
		var missing := dome_missing()
		return e+"  ·  Masuk ke kubah" if missing.is_empty() else "Kubah terkunci  ·  "+missing
	return ""

# Unsolved terminals first, then a constellation crystal, then the dome. Each goal includes its horizontal reach.
func next_goal() -> Array:
	var goal := []
	var best := INF
	for i in 3:
		if not solved[i] and absf(terminals[i]-x)<best:
			best=absf(terminals[i]-x)
			goal=[terminals[i],FLOOR_Y,"Pulihkan terminal %d"%(i+1),TERMINAL_REACH]
	if goal.is_empty() and stars<needed():
		for i in range(0,crystals.size(),2):
			if not collected[i] and absf(crystals[i].x-x)<best:
				best=absf(crystals[i].x-x)
				goal=[crystals[i].x,crystals[i].y+19,"Ambil kristal bertanda bintang",crystal_reach(i)]
	if goal.is_empty(): goal=[dome_x(),FLOOR_Y,"Masuk ke kubah",DOME_REACH]
	return goal

func goal_prompt() -> String:
	var goal := next_goal()
	var dx: float = goal[0]-x
	var arrow := ("↓" if goal[1]>feet else "↑") if absf(dx)<goal[3] else ("→" if dx>0 else "←")
	return "%s  %s"%[arrow,goal[2]]

func interact():
	if near_wall() and not secret_open:
		secret_open=true
		sound("Checkpoint")
		react_bot("talk")
		notify_player("Bot-O: Ruangan tersembunyi! Terbang ke kanan.",3.)
		burst(Vector2(secret_x(),93),CYAN,24,true)
		return
	if near_relic() and not relic_taken:
		relic_taken=true
		sound("MisiSelesai")
		notify_player("Buku perjalanan  ·  "+RELICS[stage])
		react_bot("happy")
		relic_found.emit()
		return
	if capsule_in_reach():
		transmission_requested.emit()
		return
	var t := terminal_in_reach()
	if t>=0:
		if solved[t]: notify_player("Terminal ini sudah pulih.")
		else: quiz_requested.emit(t)
	elif dome_in_reach():
		var missing := dome_missing()
		if missing.is_empty(): dome_reached.emit()
		else: notify_player("Kubah terkunci  ·  "+missing)
	elif bot_nearby():
		react_bot("talk")
		scan_until=clock+SCAN_TIME
		sound("Terminal",-5,1.35)

func bot_nearby() -> bool: return Vector2(x,feet).distance_to(bot_feet)<65

func scan_target() -> Array:
	if not relic_taken and absf(x-secret_x())<155 and oxygen>25:
		if secret_open: return [Vector2(secret_x()+72,91),"Ada peninggalan di balik dinding!"]
		return [Vector2(secret_x(),98),"Terbang ke dinding ini dan pindai lagi."]
	var best := INF
	var result := []
	if oxygen<=25:
		for i in supplies.size():
			if not consumed[i] and absf(supplies[i]-x)<best:
				best=absf(supplies[i]-x)
				result=[Vector2(supplies[i],FLOOR_Y-11),"Oksigen menipis! Ambil tabung ini."]
		if not result.is_empty(): return result
	for i in crystals.size():
		if collected[i] or (stars<needed() and i%2==1): continue
		var distance := Vector2(x,feet-19).distance_squared_to(crystals[i])
		if distance<best:
			best=distance
			result=[crystals[i],"Naik ke bintang rasi ini!" if stars<needed() else "Ada kristal yang belum kita ambil."]
	if not result.is_empty(): return result
	var goal := next_goal()
	return [Vector2(goal[0],goal[1]-18),goal[2]+"."]

func meteor_danger() -> bool:
	if meteor_time>1 or radio_incoming or shield>0 or clock<power_until[BARRIER] or dash_left>0: return false
	var crossing := (FLOOR_Y-feet+20)/220.
	return meteor_time>=crossing-.1 and absf(meteor_position(crossing).x-x)<38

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

const BURST_TIME = .36

func burst(at: Vector2, color: Color, size: float, ring := false):
	bursts.append({"at":at, "color":color, "size":size, "start":clock, "ring":ring})

func step_sound() -> String:
	if feet<FLOOR_Y: return "Logam"
	return "Pasir" if stage<2 else "Pijakan"

func gravity() -> float: return 136. if low_gravity else 260.

func ledge_x(i: int, time: float) -> float:
	return origins[i]+(40+stage*5)*sin(time*(.6+stage*.13)+i) if stage>=2 else origins[i]

func advance(dt):
	if perfect_left>0:
		perfect_left=maxf(0,perfect_left-dt)
		dt*=.32
	clock+=dt
	shake_left=maxf(0,shake_left-dt)
	while not bursts.is_empty() and clock-bursts[0].start>=BURST_TIME:
		bursts.pop_front()
	if stage>=2:
		for i in platforms.size():
			var p := platforms[i]
			var next_x: float = ledge_x(i,clock)
			if grounded and absf(feet-p.position.y)<1 and x>p.position.x-3 and x<p.end.x+3:
				x+=next_x-p.position.x
			p.position.x=next_x
			platforms[i]=p
			crystals[i*2].x=p.get_center().x
	var rate := .60+stage*.08
	if eclipse():
		rate=1.65
		if supplies.any(sheltered_at): rate=.15
	if clock<power_until[ECO]: rate*=.5
	if not free_roam: oxygen-=dt*rate
	shield=maxf(0,shield-dt)
	jet_delay-=dt
	var dir := move_direction()
	var dash_step := minf(dt,dash_left)
	var walk_step: float = dir*102*(dt-dash_step)
	if dash_step>0: dir=-1 if facing_left else 1
	if walking and dir==0 and grounded: brake_at=clock
	walking=dir!=0
	if walking: facing_left=dir<0
	x=clampf(x+dir*500*dash_step+walk_step,15,width-20)
	flying=(key(KEY_SPACE) or pad(JOY_BUTTON_X) or pad(JOY_BUTTON_RIGHT_SHOULDER)) and fuel>0
	var before := feet
	var was_grounded := grounded
	jump_buffer=maxf(0,jump_buffer-dt)
	jump_grace=maxf(0,jump_grace-dt)
	grounded=false
	if flying:
		tried_jetpack=true
		jump_grace=0
		if jet_delay<=0:
			sound("Jetpack")
			jet_delay=.55
		vy=maxf(-100,vy-470*dt)
		fuel=maxf(0,fuel-18*dt)
	else: vy=minf(205,vy+gravity()*dt)
	feet+=vy*dt
	if feet<FLIGHT_CEILING:
		feet=FLIGHT_CEILING
		vy=maxf(0,vy)
	if vy>=0:
		var surface := FLOOR_Y
		for p in platforms:
			if x>p.position.x-3 and x<p.end.x+3 and before<=p.position.y+1 and feet>=p.position.y: surface=minf(surface,p.position.y)
		if feet>=surface:
			feet=surface
			low_gravity=false
			grounded=true
			if not was_grounded and vy>65:
				landed_at=clock
				burst(Vector2(x,feet),Color("#dbac88"),10)
				sound(step_sound(),-3,1.+stage*.06)
			vy=0
			if not flying: fuel=minf(100,fuel+24*dt)
	if grounded:
		if jump_buffer>0: request_jump()
		elif walking and dash_left<=0 and clock-landed_at>.16 and floori(clock*10/3)!=floori((clock-dt)*10/3):
			sound(step_sound(),-10,1.15+stage*.06)
	elif was_grounded and not flying:
		jump_grace=COYOTE_TIME
	idle_time=idle_time+dt if grounded and not walking and not flying else 0.
	if grounded and not walking and idle_time>3.5 and idle_time<7: bot_faces_left=x>bot_feet.x
	var bot_pickup := move_bot(dt)
	for i in crystals.size():
		if not collected[i] and (i==bot_pickup or crystal_in_reach(i)):
			collected[i]=true
			score+=1
			burst(crystals[i],GOLD if needed()>0 and i%2==0 else CYAN,15)
			if i!=bot_pickup and absf(x-crystals[i].x)>=CRYSTAL_REACH:
				bursts.back()["magnet"]=true
			combo=mini(7,combo+1) if clock-pickup_at<2.2 else 1
			pickup_at=clock
			sound("Kristal",0.,1.+(combo-1)*.11)
			if i==bot_pickup:
				react_bot("happy")
				if clock>=hint_until: notify_player("Bot-O mengambil kristal untukmu.",1.6)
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
			if i<POWER_TIME.size():
				power_until[i]=clock+POWER_TIME[i]
				notify_player("%s aktif selama %d detik."%[POWER_NAME[i],POWER_TIME[i]],2)
				burst(Vector2(x,feet-24),POWER_COLOR[i],32,true)
			sound("IsiUlang")
	if checkpoint==36 and x>=width*.48:
		checkpoint=width*.48
		sound("Checkpoint")
		notify_player("Checkpoint aktif.")
		checkpoint_changed.emit()
	if x>width*.30 and not solved[1]: comment_on("landmark",REMARKS[stage])
	if absf(x-secret_x())<100 and not secret_open and not relic_taken and not said.has("wall") and clock>=hint_until:
		said["wall"]=true
		notify_player("Bot-O: Dinding di atas kita berpendar. Terbang dan pindai!",2.8)
	if x>width*.69: comment_on("path","Astra, dengar? Sinyalnya makin jelas.")
	if oxygen<25: comment_on("oxygen","Pelan-pelan, Astra. Aku bisa mencari tabung oksigen.")
	for rx in rocks:
		if absf(x-rx)<13 and feet>=FLOOR_Y-14: hit(9)
	var previous_time := meteor_time
	meteor_time-=dt
	if meteor_time<2.25 and previous_time>=2.25:
		target=clampf(x+dir*86,30,width-30)
		radio_incoming=stage==1 and solved.has(true) and not transmission_read and capsule_x<0
	if meteor_time<=0:
		burst(Vector2(target,FLOOR_Y),Color("#ff9d59"),24,true)
		if absf(target-x)<100: shake_left=maxf(shake_left,.10)
		if not radio_incoming and absf(target-x)<46 and clock-hurt_at>.5:
			comment_on("near","Wah, nyaris! Antenaku masih lengkap, kan?")
			react_bot("alert")
		if radio_incoming:
			capsule_x=target
			radio_incoming=false
			react_bot("talk")
			notify_player("Bot-O: Sinyalnya dari kapsul itu!",4)
		meteor_time=period()
		meteor_direction=(meteor_direction+2)%3-1
	if meteor_time<=1:
		var head := meteor_position(meteor_time)
		if not radio_incoming and absf(feet-20-head.y)<26 and absf(x-head.x)<18: hit(12)
	dash_left=maxf(0,dash_left-dt)
	var lead := -48. if facing_left else 48.
	var aim := clampf(x-256+lead,0,width-512)
	camera_x=lerpf(camera_x,aim,1-exp(-7*dt))
	var zoom := .93 if flying else 1.065 if clock-bot_reacted_at<.8 and bot_reaction=="happy" else 1.
	camera_zoom=lerpf(camera_zoom,zoom,1-exp(-5*dt))
	if oxygen<=0:
		oxygen=0
		rescue_requested.emit()

func prop(id,wx,y,w,h): pic("Dunia/Objek/"+id,wx-camera_x-w/2.,y,w,h)

func draw_astra(at: Vector2, size: float, pose: String, idx: int, mood: String, flip:=false, tilt:=0.0):
	var zoom := size/128.0
	local_view((at-Vector2(0,52*zoom)).round(),tilt,Vector2(-zoom if flip else zoom,zoom))
	frame("Astra_"+pose,idx,-64,-64,128)
	# Front-facing frames share a visor. Its eyes move up two pixels during idle breathing.
	if mood!="" and pose in ["Idle","Rentang"]:
		var y := -28 if pose=="Idle" and idx in [1,2] else -26
		var screen := Color(PALETTES[suit][1])
		draw_rect(Rect2(-13,y,24,6),screen)
		for eye in [-9,7]:
			if mood in ["look","surprise"]:
				var offset := 2 if mood=="look" else 0
				draw_rect(Rect2(eye+offset-2,y,4,6),DEEP)
				draw_rect(Rect2(eye+offset-1,y,2,2),Color.WHITE)
			elif mood=="happy":
				draw_rect(Rect2(eye-3,y+2,6,2),DEEP)
				draw_rect(Rect2(eye-1,y,2,2),DEEP)
			elif mood=="hurt":
				var dir := 1 if eye<0 else -1
				draw_rect(Rect2(eye-2*dir-1,y,2,6),DEEP)
				draw_rect(Rect2(eye-1,y+2,2,2),DEEP)
			else: draw_rect(Rect2(eye-3,y+3,6,2),DEEP)
		if mood in ["hurt","tired","surprise"]:
			draw_rect(Rect2(-8,y+8,16,4),screen)
			draw_rect(Rect2(-4,y+8,6,4),DEEP)
			draw_rect(Rect2(-2,y+9,2,2),screen)
	local_view(Vector2.ZERO)

func draw_player():
	var at := Vector2(x-camera_x,feet)
	var pain := clock-hurt_at
	if clock<power_until[BARRIER]:
		var center := at-Vector2(0,25)
		draw_circle(center,28,Color(CYAN,.1))
		draw_arc(center,28,0,TAU,32,Color(CYAN,.7+.2*sin(clock*6)),1.5)
		for i in 3:
			var a := i*TAU/3+clock*2
			draw_arc(center,30,a,a+.55,6,CYAN,2)
	elif shield>0:
		draw_arc(at-Vector2(0,25),28,0,TAU,28,Color(CYAN,.25+.16*sin(clock*12)),1)
	if pain<.7:
		var top := feet+6 if feet<130 else maxf(58,feet-69-24*pain)
		var left := clampf(at.x-32,2,446)
		draw_rect(Rect2(left,top,64,16),INK)
		caption(left,top,64,16,"−%d O₂"%lost_oxygen,11,Color("#ffad99"))
	if dash_left>0:
		var dir := -1 if facing_left else 1
		var progress := 1.-dash_left/DASH_TIME
		var lean := sin(PI*progress)
		for i in 5:
			var end := at-Vector2(dir*(9+i%2*7),9+7*i)
			var length := minf(progress*80,56-i%3*11)
			draw_line(end-Vector2(dir*length,0),end,Color(CYAN,.35+.5*lean),2 if i%2==0 else 1)
		draw_astra(at+Vector2(0,3*lean),64,"Jetpack",int(progress*4),"",facing_left,dir*.38*lean)
	elif pain<.34:
		var recoil := sin(PI*pain/.34)
		draw_astra(at-Vector2(0,4*recoil),64,"Rentang",3,"hurt",facing_left,recoil*(.22 if facing_left else -.22))
	elif flying:
		draw_jetpack()
		frame("Astra_Jetpack",int(clock*9)%4,at.x-32,at.y-58,64,facing_left)
	elif not grounded:
		var idx := clampi(floori(remap(vy,-138,155,2,8)),2,7)
		if clock-jump_at<.075: idx=int((clock-jump_at)*25)
		frame("Astra_Jump",idx,at.x-32,at.y-58,64,facing_left)
	elif clock-landed_at<.16:
		frame("Astra_Jump",8 if clock-landed_at<.08 else 9,at.x-32,at.y-58,64,facing_left)
	elif clock-brake_at<.13 and not walking:
		var lean := sin(PI*(clock-brake_at)/.13)*(.15 if facing_left else -.15)
		draw_astra(at,64,"Walk",5,"",facing_left,lean)
	elif walking:
		frame("Astra_Walk",int(clock*10)%6,at.x-32,at.y-58,64,facing_left)
	else:
		var mood := "blink" if fmod(clock,3.6)>3.44 else ""
		if meteor_danger(): mood="surprise"
		elif idle_time>2 and fmod(idle_time,4.)<.9: mood="look"
		elif oxygen<=25 and fmod(clock,1.2)<.48: mood="tired"
		elif bot_motion()=="happy": mood="happy"
		draw_astra(at,64,"Idle",int(clock*5)%4,mood,facing_left)

# Palette shared by all Latar art, so the generated layers match it exactly.
const SKY = Color("#1d1e2c")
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
	var t := camera_x
	draw_rect(Rect2(0,0,512,288),SKY)
	for b in 8: draw_rect(Rect2(0,104+b*12,512,12),Color(a1,.012*(b+1)))
	# Twinkling stars, 5% speed.
	var sx := floorf(t*.05)
	for s in sky_stars:
		if low_detail and s[2]<.93: continue
		var p: Vector2 = s[0]-Vector2(sx,0)
		if p.x<-2 or p.x>514: continue
		var c: Color = s[1]
		c.a=.5+.35*sin(clock*2.2+s[2]*60)
		draw_rect(Rect2(p,Vector2.ONE),c)
		if s[2]>.985:
			draw_rect(Rect2(p+Vector2(-1,0),Vector2(3,1)),Color(c,c.a*.6))
			draw_rect(Rect2(p+Vector2(0,-1),Vector2(1,3)),Color(c,c.a*.6))
	# The stage's art as a distant landmark (sky made transparent, edges faded), 15% speed, centred mid-level.
	var landmark_x := floorf((width*.5-camera_x-256)*.15)
	draw_distant_sky(landmark_x,a0,a1)
	pic("Latar/Landmark/"+bg,landmark_x,0,512,288)
	draw_stage_sky(landmark_x)
	draw_texture_rect_region(far_tex,Rect2(0,FAR_Y,512,FLOOR_Y-FAR_Y),Rect2(floorf(t*.3),0,512,FLOOR_Y-FAR_Y))
	for i in (1 if low_detail else 5):
		var fog_x := fposmod(i*155-clock*(6+i)-t*.33,775)-130
		var tint := Color("#e49b67") if stage==0 else a0 if i%2 else a1
		glow(Vector2(fog_x,165+13*sin(clock*.4+i)),Vector2(126,21),Color(tint,.15))
	draw_texture_rect_region(near_tex,Rect2(0,NEAR_Y,512,FLOOR_Y-NEAR_Y),Rect2(floorf(t*.55),0,512,FLOOR_Y-NEAR_Y))
	# Drifting dust in front of the hills.
	for i in (6 if low_detail else 26):
		var dx := fposmod(hash01(i,61)*700-t*.8-clock*(4+hash01(i,62)*6),560)-24
		var dy := 60+hash01(i,63)*150+sin(clock*.8+i)*4
		draw_rect(Rect2(floorf(dx),floorf(dy),1,1),Color(a0 if i%3==0 else Color.WHITE,.18+.12*sin(clock*1.5+i)))

func draw_distant_sky(landmark_x: float,primary: Color,secondary: Color):
	# Slow orbital drift behind the landscape, separate from the incoming hazards.
	for i in (1 if low_detail else 4):
		var origin := Vector2(fposmod(i*173+landmark_x-clock*(4+i),720)-130,95+i*18)
		for j in 4:
			draw_rect(Rect2(origin+Vector2(8*j,4*j),Vector2(48+14*(j%2),4)),Color(primary,.044))
	if stage<4:
		var center := Vector2(88+landmark_x*.35+35*cos(clock*.09+stage),82+16*sin(clock*.15+stage)).round()
		glow(center,Vector2(38,38),Color(primary,.19))
		draw_circle(center,17,primary.darkened(.18))
		draw_circle(center+Vector2(4,2),15,SKY.lerp(primary,.14))
		for i in 3:
			var angle := clock*.38+i*2.1
			var moon := center+Vector2(cos(angle)*27,sin(angle)*8-cos(angle)*6)
			if sin(angle)<0 and moon.distance_to(center)<18: continue
			draw_rect(Rect2(moon.round(),Vector2(3,3)),secondary)
	for i in (2 if low_detail else 6):
		var px := fposmod(103*i+landmark_x*.6-clock*(2+i*.7),608)-48
		var py := 62+hash01(i,stage)*67+sin(clock*.64+i*2)*5
		var side := 4+i%3*2
		local_view(Vector2(px,py).round(),clock*(.08+i*.04))
		draw_rect(Rect2(-side,-side*.5,side*2,side),SKY.lerp(SOIL,.38))
		draw_rect(Rect2(-side*.6,-side*.75,side,side*.5),SKY.lerp(primary,.32))
		draw_rect(Rect2(-side*.5,side*.5,side,2),DEEP)
	local_view(Vector2.ZERO)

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
				draw_line((head-velocity*.10).round(),head.round(),Color(CYAN,.32*sin(PI*age/.9)),1)
		2:
			var satellite := Vector2(width*.48-camera_x,83+sin(clock)*4)
			for side in [-1,1]:
				draw_rect(Rect2(satellite+Vector2(side*19-13,-6),Vector2(26,12)),Color("#416caa"))
				for k in 4: draw_rect(Rect2(satellite+Vector2(side*19-11+k*6,-5),Vector2(4,10)),INK)
			draw_rect(Rect2(satellite-Vector2(7,8),Vector2(14,16)),CYAN)
			draw_radio_icon(satellite-Vector2(0,17))
			var offset := Vector2(landmark_x,0)
			var lit := roundi((CONSTELLATION.size()-1)*minf(1,float(stars)/needed()))
			for i in CONSTELLATION.size():
				var point: Vector2 = CONSTELLATION[i]+offset
				if i>0: draw_line(CONSTELLATION[i-1]+offset,point,GOLD if i<=lit else Color(CYAN,.22),1)
				if i<=lit:
					draw_circle(point,6,Color(GOLD,.16+.07*sin(clock*3+i)))
					draw_star(point,3.5)
			if lit>0:
				var progress := fmod(clock*.9,lit)
				var k := floori(progress)
				var spark: Vector2 = CONSTELLATION[k].lerp(CONSTELLATION[k+1],progress-k)+offset
				draw_rect(Rect2(spark.round()-Vector2.ONE,Vector2(3,3)),Color.WHITE)
		3:
			var sun := Vector2(landmark_x+278,92)
			glow(sun,Vector2(112,112),Color(GOLD,.13+.05*sin(clock*1.7)))
			draw_circle(sun,68,SKY)
			for i in 12:
				var angle := i*TAU/12+clock*.045
				var ray := Vector2.from_angle(angle)
				var flare := .5+.5*sin(clock*2+i*1.7)
				draw_line((sun+ray*72).round(),(sun+ray*(74+flare*8)).round(),Color(GOLD,.24+flare*.48),2)
		4:
			glow(Vector2(landmark_x+264,100),Vector2(83,92),Color(CYAN,.21+.13*sin(clock*2.4)))
			for i in 8:
				var upper := i%2==0
				var angle := i*PI/4+clock*(.85 if upper else -.7)
				var orbit := Vector2(cos(angle)*(51 if upper else 68),sin(angle)*(11 if upper else 15))
				var spark := (Vector2(landmark_x+264,54 if upper else 122)+orbit).round()
				draw_circle(spark,3,Color(CYAN,.25))
				draw_rect(Rect2(spark-Vector2.ONE,Vector2(2,2)),CYAN)

func draw_bursts():
	for b in bursts:
		var age: float = (clock-b.start)/BURST_TIME
		var center: Vector2 = b.at-Vector2(camera_x,0)
		var color := Color(b.color,1-age)
		if b.has("magnet"):
			var point := center.lerp(Vector2(x-camera_x,feet-24),age*age)
			point.y-=sin(PI*age)*15
			glow(point,Vector2.ONE*16,POWER_COLOR[MAGNET])
			pic("Dunia/Objek/crystal",point.x-6,point.y-6,12,12)
		for i in 8:
			var ray := Vector2.from_angle(-PI*(i+.5)/8)
			var speed := .65 if i%2==0 else 1.
			var point: Vector2 = center + (ray*speed+Vector2.DOWN*age*.4)*b.size*age
			draw_rect(Rect2(point.round(),Vector2(2,2)),color)
		if b.ring:
			draw_arc(center,b.size*age,PI,TAU,14,color,2)

# Animate around the body centre so the sprite can lean without moving its pickup point.
func draw_jetpack():
	var nozzle := Vector2(x-camera_x+(7 if facing_left else -7),feet-12).round()
	pic("Dunia/Efek/Jetpack/Jetpack_%02d"%(int(clock*14)%5),nozzle.x-16,nozzle.y,24,24)
	for i in 5:
		var age := fmod(clock*4+i*.2,1.)
		var spark := nozzle+Vector2((i-2)*age*2,14+age*14)
		draw_rect(Rect2(spark.round(),Vector2(2,2)),Color(CYAN,1-age))

func draw_meteor_path():
	# Trace the actual trajectory including the steeper angle near a map edge.
	var t := minf(1,meteor_time)
	for i in 10:
		var step := .16+i*.07
		if step+.03>t: break
		var head := meteor_position(step)-Vector2(camera_x,0)
		draw_line(head,meteor_position(step+.03)-Vector2(camera_x,0),Color(GOLD,.65),2)
	if t>.35:
		var tip := meteor_position(.3)-Vector2(camera_x,0)
		var axis := (meteor_position(1)-meteor_position(0)).normalized()
		for side in [-1,1]:
			draw_line(tip,tip+axis.rotated(side*.6)*8,GOLD,2)

func draw_shelters():
	var darkness := smoothstep(2.,-.6,eclipse_in())*smoothstep(0.,1.,12-fmod(clock,12))
	draw_rect(Rect2(0,0,512,223),Color(.055,.025,.15,.46*darkness))
	for cx in supplies:
		var box := Rect2(roundf(cx-camera_x)-26,FLOOR_Y-45,52,45)
		if box.end.x<0 or box.position.x>512: continue
		var inside := sheltered_at(cx) and eclipse()
		draw_rect(box,Color(.2,.8,.95,.24 if eclipse() else .12))
		draw_rect(box,Color.WHITE if inside else CYAN,false,2 if inside else 1)
		draw_line(Vector2(box.position.x,FLOOR_Y-1),box.end-Vector2.DOWN,CYAN,2)

func draw_field():
	var scan := scan_target() if clock<scan_until else []
	var stable_camera := camera_x
	var zoom := camera_zoom
	var pivot := Vector2(256,179)
	world_view=Transform2D(0,Vector2.ONE*zoom,0,pivot*(1-zoom))
	local_view(Vector2.ZERO)
	if not reduce_shake and shake_left>0:
		camera_x+=roundf(sin(shake_left*125)*shake_left*18)
	draw_world(scan)
	world_view=Transform2D.IDENTITY
	local_view(Vector2.ZERO)
	camera_x=stable_camera
	draw_hud(scan)
	if using_touch: draw_touch_controls()

# Clip the stronger band of light to each nearby surface, including moving ledges.
func illuminate(source: Vector2, radius: float, tint: Color, energy: float):
	if low_detail: return
	if source.x < -radius or source.x > 512+radius: return
	glow(source,Vector2.ONE*radius,Color(tint,.27*energy))
	for i in range(-1,platforms.size()):
		var surface := Rect2(0,FLOOR_Y,512,10) if i<0 else platforms[i]
		if i>=0: surface.position.x-=camera_x
		var dy := absf(surface.position.y-source.y)
		if dy>=radius or absf(surface.get_center().x-source.x)>surface.size.x*.5+radius: continue
		var width_lit := radius*sqrt(1.0-dy*dy/(radius*radius))
		var band := Rect2(source.x-width_lit,surface.position.y-6,width_lit*2,12)
		var lit := surface.intersection(band)
		if not lit.has_area(): continue
		var uv := Rect2((lit.position-band.position)/band.size*64,lit.size/band.size*64)
		draw_texture_rect_region(light_falloff,lit,uv,Color(tint,(1-dy/radius)*energy))

func landing_point() -> Vector2:
	var horizontal := move_direction()*102.
	var previous := feet
	var speed := vy
	var px := x
	for tick in range(1,61):
		var step := tick/30.
		px=clampf(px+horizontal/30.,15,width-20)
		speed=minf(205,speed+gravity()/30.)
		var next := previous+speed/30.
		if next<FLIGHT_CEILING:
			next=FLIGHT_CEILING
			speed=0.
		if speed>=0:
			for i in platforms.size():
				var p := platforms[i]
				var left := ledge_x(i,clock+step)
				if px>=left-3 and px<=left+p.size.x+3 and previous<=p.position.y+1 and next>=p.position.y:
					return Vector2(px,p.position.y)
			if next>=FLOOR_Y: return Vector2(px,FLOOR_Y)
		previous=next
	return Vector2(px,FLOOR_Y)

func draw_secret():
	var wx := secret_x()-camera_x
	if wx< -135 or wx>550: return
	var stone := Color("#514560")
	if not secret_open:
		draw_rect(Rect2(wx-13,60,115,66),INK)
		for row in 5:
			for col in 5:
				draw_rect(Rect2(wx-10+col*21+(row%2)*5,63+row*12,20,11),stone.lightened(.04*((row+col)%3)))
		for i in 3:
			var vent := Vector2(wx+36+i*17,127)
			draw_rect(Rect2(vent,Vector2(12,4)),Color("#7d95b5"))
			draw_rect(Rect2(vent+Vector2(3,4),Vector2(5,3+floori(3*sin(clock*5+i))+3)),CYAN)
		for i in 4:
			draw_rect(Rect2(wx+5*(i%2),74+10*i,4,8),Color(CYAN,.6+.3*sin(clock*2+i)))
	else:
		draw_rect(Rect2(wx,64,98,58),Color(INK,.86))
		for y in [62,119]: draw_rect(Rect2(wx,y,100,4),stone)
		draw_rect(Rect2(wx+98,62,4,60),stone)
		if not relic_taken:
			var at := Vector2(wx+72,92+sin(clock*3)*3)
			glow(at,Vector2.ONE*25,Color(GOLD,.55))
			draw_relic(at,stage)

func draw_relic(at: Vector2,i: int):
	draw_arc(at,10,0,TAU,16,GOLD,2)
	match i:
		0:
			draw_arc(at,6,0,TAU,10,CYAN)
			draw_line(at-Vector2(8,-8),at+Vector2(8,-8),Color.WHITE,2)
		1:
			draw_line(at-Vector2(0,7),at,GOLD,2)
			draw_line(at,at+Vector2(6,3),CYAN,2)
		2: draw_star(at,7)
		3:
			draw_circle(at,7,GOLD)
			draw_circle(at-Vector2(2,1),6,INK)
		4:
			draw_circle(at,7,Color("#b698b8"))
			draw_circle(at+Vector2(2,1),3,Color("#72557e"))

func draw_world(scan: Array):
	draw_secret()
	var restored := solved.count(true)
	for k in 12:
		var light_x := (k+.5)*width/12.-camera_x
		if light_x< -30 or light_x>542: continue
		draw_rect(Rect2(light_x-2,FLOOR_Y-11,4,11),INK)
		draw_rect(Rect2(light_x-4,FLOOR_Y-14,8,5),CYAN if k%3<restored else Color("#585479"))
		if k%3<restored: glow(Vector2(light_x,FLOOR_Y-11),Vector2(28,26),Color(CYAN,.48))
	if stage==0:
		var antenna := Vector2(terminals[1]-camera_x,154)
		draw_rect(Rect2(antenna.x-2,antenna.y,4,67),Color("#b8b5ca"))
		var angle := -.74 if solved[1] else .63
		draw_arc(antenna,20,angle,angle+PI,12,Color("#b8b5ca"),4)
		draw_line(antenna,antenna+Vector2.UP.rotated(angle)*12,CYAN,2)
		if solved[1]: draw_radio_icon(antenna-Vector2(10,16))
	if clock-wave_at<2.4:
		for k in 12:
			var t := clampf((clock-wave_at-k*.012)/2.,0,1)
			var point := Vector2(lerpf(wave_from,dome_x(),t)-camera_x,182-53*sin(PI*t))
			glow(point,Vector2(17,12),Color(CYAN,.44))
			draw_rect(Rect2(point,Vector2(6,3)),Color.WHITE)

	for j in 3:
		pic("Dunia/Variasi/Rover"+"ABC"[(j+stage)%3],width*(.12+j*.33)-camera_x,FLOOR_Y-25,42,25)
	for i in range(floori(camera_x/32)-1,ceili((camera_x+512)/32)+1):
		pic("Dunia/Tiles/"+BG[stage]+"_Tanah",i*32-camera_x,FLOOR_Y,32,80)
	# The ledge art fills only the top 32×14 of its 32×32 texture; draw that part on the physics rect.
	var ledge: Texture2D = asset("Dunia/Tiles/"+BG[stage]+"_Pijakan",".png")
	for p in platforms:
		if stage==2:
			var anchor := p.get_center()-Vector2(camera_x,0)
			for k in 3:
				var y := anchor.y+15-fmod(clock*9+k*5,14)
				draw_rect(Rect2(anchor.x-13+k*12,y,3,2),CYAN)
		draw_texture_rect_region(ledge,Rect2(p.position-Vector2(camera_x,0),p.size),Rect2(0,0,32,14))
	if flying:
		illuminate(Vector2(x-camera_x+(7 if facing_left else -7),feet+2),49,CYAN,.85+.14*sin(clock*25))
	for i in rocks.size(): pic("Dunia/Variasi/Meteor"+"ABC"[(i+stage)%3],rocks[i]-camera_x-13,FLOOR_Y-21,27,21)
	for i in 3:
		var tx: float = terminals[i]-camera_x
		if tx < -53 or tx > 565: continue
		if i==1 and not solved[i]:
			draw_arc(Vector2(tx,FLOOR_Y-44),9,0,TAU,20,CYAN,2)
			draw_circle(Vector2(tx,FLOOR_Y-44)+Vector2.from_angle(clock*2)*9,3,GOLD)
		if solved[i]: illuminate(Vector2(tx,FLOOR_Y-19),53,CYAN,.78+.18*sin(clock*3))
		prop("terminal_on" if solved[i] else "terminal",terminals[i],FLOOR_Y-32,38,32)
		if solved[i]:
			pic("Dunia/Efek/Terminal/Terminal_%02d"%(int(clock*8)%5),tx-15,FLOOR_Y-47,30,30)
			draw_rect(Rect2(tx-9,FLOOR_Y-25,10,2),CYAN)
	for i in crystals.size():
		if not collected[i]:
			var bob := sin(clock*3+i)*2
			var cx := crystals[i].x-camera_x
			if cx < -32 or cx > 544: continue
			var starred := needed()>0 and i%2==0
			illuminate(Vector2(cx,crystals[i].y+bob),32,GOLD if starred else CYAN,.78+.16*sin(clock*4+i))
			pic("Dunia/Efek/Kristal/Kristal_%02d"%(int(clock*8+i)%5),cx-12,crystals[i].y-12+bob,24,24)
			prop("crystal",crystals[i].x,crystals[i].y-8+bob,16,16)
			if starred: draw_star(Vector2(cx,crystals[i].y-13+bob))
	for i in supplies.size():
		if consumed[i]: continue
		prop("canister",supplies[i],FLOOR_Y-21,14,21)
		if i<POWER_TIME.size():
			var icon := Vector2(supplies[i]-camera_x,FLOOR_Y-33+2*sin(clock*3+i)).round()
			if icon.x>=-12 and icon.x<=524:
				glow(icon,Vector2.ONE*22,Color(POWER_COLOR[i],.42))
				draw_power(icon,i)
	prop("beacon" if checkpoint==36 else "beacon_on",width*.48,FLOOR_Y-36,20,36)
	prop("dome",width-56,FLOOR_Y-61,72,61)
	for k in restored:
		var lamp := Vector2(dome_x()-camera_x+(k-1)*13,FLOOR_Y-40)
		draw_circle(lamp,3,CYAN)
		glow(lamp,Vector2.ONE*21,Color(CYAN,.74))
	if capsule_x>=0 and not transmission_read:
		prop("beacon_on",capsule_x,FLOOR_Y-22,22,22)
	if not grounded and not flying and dash_left<=0:
		var spot := landing_point()-Vector2(camera_x,0)
		draw_line(spot-Vector2(12,1),spot+Vector2(12,-1),CYAN,2)
		for i in 3:
			var y := 5+i*4+fmod(clock*9,4)
			draw_rect(Rect2(spot.x-9,spot.y-y,18,1),Color(CYAN,.62-i*.15))
		if not low_detail:
			draw_line(bot_feet-Vector2(camera_x,22),spot-Vector2(0,5),Color(CYAN,.29))
	draw_bot(bot_feet-Vector2(camera_x,0),clock,bot_motion(),bot_faces_left,48,clock-bot_reacted_at)
	draw_player()
	draw_bursts()
	if capsule_x>=0 and not transmission_read:
		draw_radio_icon(Vector2(capsule_x-camera_x,FLOOR_Y-26))
	if meteor_time<2.25:
		draw_meteor_path()
		if meteor_time<=1:
			var head := meteor_position(meteor_time)
			var heading := (meteor_position(meteor_time-.001)-head).angle()
			# The rock is at (9,22) in the sprite, with the flame pointing up-right.
			local_view(head-Vector2(camera_x,0),heading-Vector2(-18,20).angle())
			pic("Dunia/Efek/Meteor/Meteor_%02d"%(int(clock*12)%5),-9,-22,32,32)
			local_view(Vector2.ZERO)
	if eclipse_in()<=2: draw_shelters()
	if not scan.is_empty(): draw_scan(scan[0])
	if meteor_time<2.25 and target>=camera_x and target<=camera_x+512:
		var marker := Vector2(clampf(target-camera_x,17,495),FLOOR_Y-3)
		for side in [-1,1]:
			var bracket := PackedVector2Array([marker+Vector2(side*13,-7),marker+Vector2(side*13,0),marker+Vector2(side*6,0)])
			draw_polyline(bracket,Color("#201020"),6)
			draw_polyline(bracket,GOLD,2)
		draw_rect(Rect2(marker.x-4,marker.y-16,8,12),Color("#201020"))
		caption(marker.x-4,marker.y-17,8,13,"!",10,GOLD)
		if radio_incoming: draw_radio_icon(marker+Vector2(0,-22))

func draw_power(at: Vector2, kind: int):
	var tint: Color = POWER_COLOR[kind]
	draw_circle(at,9,INK)
	draw_arc(at,9,0,TAU,24,Color(tint,.65),1)
	match kind:
		MAGNET:
			draw_arc(at,4,0,PI,10,tint,3)
			for dx in [-4,4]:
				draw_rect(Rect2(at+Vector2(dx-1,-5),Vector2(3,5)),tint)
				draw_rect(Rect2(at+Vector2(dx-1,-5),Vector2(3,2)),Color.WHITE)
		BARRIER:
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-6),at+Vector2(5,-4),at+Vector2(4,2),at+Vector2(0,6),at+Vector2(-4,2),at+Vector2(-5,-4)]),tint)
			draw_line(at+Vector2(1,-3),at+Vector2(1,3),INK,2)
		ECO:
			caption(at.x-8,at.y-8,16,16,"O₂",10,tint)

func draw_scan(destination: Vector2):
	var from := bot_feet-Vector2(camera_x,20)
	var spot := destination-Vector2(camera_x,0)
	var edge := clampf(spot.x,14,498)
	var phase := fmod(SCAN_TIME+clock-scan_until,1.)
	draw_arc(from,12+phase*42,0,TAU,32,Color(CYAN,.7*(1-phase)),1)
	var to := Vector2(edge,spot.y)
	var delta := to-from
	var axis := delta.normalized()
	for i in range(0,int(delta.length())-15,10):
		var dot := from+axis*(i+fmod(phase*40,10))
		draw_circle(dot.round(),1,Color(CYAN,.85))
	if edge!=spot.x:
		draw_circle(to,10,INK)
		caption(edge-10,to.y-10,20,20,"←" if spot.x<edge else "→",14,CYAN)
	else:
		for i in 4:
			var angle := PI*.5*i+clock
			draw_arc(to,12,angle,angle+1,6,INK,4)
			draw_arc(to,12,angle,angle+1,6,CYAN,2)

func draw_minimap(scan: Array):
	var scale_x := 265./width
	var left := 109.
	var window := Rect2(left+camera_x*scale_x,231,512*scale_x,16)
	draw_rect(window,Color(CYAN,.12))
	draw_rect(window,Color(CYAN,.4),false,1)
	draw_line(Vector2(left,241),Vector2(left+265,241),Color("#777093"),1)
	if needed()>0:
		for i in range(0,crystals.size(),2):
			if not collected[i]: draw_star(Vector2(left+crystals[i].x*scale_x,235),3)
	for i in 3:
		var box := Rect2(roundf(left+terminals[i]*scale_x)-3,238,7,7)
		draw_rect(box,INK)
		draw_rect(box,CYAN if solved[i] else GOLD,solved[i])
	var dome := Vector2(roundf(left+dome_x()*scale_x),244)
	draw_arc(dome,5,PI,TAU,10,Color.WHITE,2)
	draw_line(dome-Vector2(5,0),dome+Vector2(5,0),Color.WHITE,2)
	var mark: Vector2
	if scan.is_empty():
		var goal := next_goal()
		mark=Vector2(left+goal[0]*scale_x,235 if goal[1]!=FLOOR_Y else 241)
	else:
		mark=Vector2(left+scan[0].x*scale_x,235 if scan[0].y<FLOOR_Y-25 else 241)
	draw_arc(mark.round(),6,0,TAU,16,Color(CYAN,.65+.3*sin(clock*5)),1)
	var here := Vector2(roundf(left+x*scale_x),238)
	draw_colored_polygon(PackedVector2Array([here+Vector2(-4,-7),here+Vector2(4,-7),here]),Color.WHITE)

func draw_tools(scan: Array):
	panel(5,227,502,23)
	var ready := clampf(1.-(dash_ready-clock)/DASH_COOLDOWN,0,1)
	caption(7,227,89,17,"Dash" if using_touch else ("L1" if using_pad else "Shift")+"  ·  Dash",10,CYAN if ready>=1 else Color("#b0adca"))
	draw_rect(Rect2(15,244,74,2),Color("#494568"))
	draw_rect(Rect2(15,244,roundf(74*ready),2),CYAN)
	draw_minimap(scan)
	var slot := 0
	for i in POWER_TIME.size():
		var seconds := ceili(power_until[i]-clock)
		if seconds<=0: continue
		draw_power(Vector2(397+slot*38,238),i)
		caption(407+slot*38,229,19,19,str(seconds),11,POWER_COLOR[i])
		slot+=1
	if slot==0:
		var label := ("Segitiga" if using_pad else "E")+"  ·  Pindai"
		if not bot_nearby(): label="Tunggu Bot-O"
		elif terminal_in_reach()>=0 or dome_in_reach() or capsule_in_reach(): label="Bot-O siap"
		elif not scan.is_empty(): label="Memindai…"
		caption(383,228,122,21,label,10,CYAN)

func draw_hud(scan: Array):
	panel(4,4,504,29)
	if oxygen<=25:
		var warning := Color("#ff9e87")
		draw_rect(Rect2(8,7,88,23),Color(warning,.15+.1*sin(clock*5)))
		draw_rect(Rect2(8,7,88,23),warning,false,1)
	draw_resource_meter(12,"Oksigen",oxygen,Color("#ff9e87") if oxygen<=25 else CYAN)
	draw_resource_meter(102,"Jetpack",fuel,GOLD)
	caption(194,4,146,14,"Skor %d   ·   Terminal %d/3"%[score,solved.count(true)],10)
	var chain := "   ×%d"%combo if combo>1 and clock-pickup_at<2.2 else ""
	caption(194,18,146,14,"Kristal %d/14"%collected.count(true)+chain,10,CYAN)
	caption(342,4,111,28,TITLES[stage],11,GOLD)
	if timed_run or free_roam:
		panel(129,37,147,20)
		caption(129,37,147,20,"Bebas  ·  O₂ penuh" if free_roam else "Waktu  %.1f dtk"%run_time,11,GOLD)
	if needed()>0:
		panel(8,37,110,20)
		caption(8,37,110,20,"Bintang rasi  %d/%d"%[mini(stars,needed()),needed()],10,GOLD)
	if eclipse_in()<=2:
		var status := "Gerhana dalam %d dtk  ·  Cari zona biru"%ceili(eclipse_in())
		if eclipse():
			status="Gerhana  ·  Terlindung" if supplies.any(sheltered_at) else "Gerhana  ·  Cari zona biru"
		panel(294,37,210,20)
		caption(295,37,208,20,status,10,CYAN)
	if radio_incoming:
		panel(55,37,402,20)
		caption(59,37,394,20,"Bot-O: Tunggu. Yang itu memancarkan sinyal radio.",11,CYAN)
	draw_tools(scan)
	var msg := action_prompt()
	if msg.is_empty() and meteor_danger():
		msg="Bot-O: Awas meteor! "+("Tekan %s untuk dash!"%("L1" if using_pad else "Shift") if clock>=dash_ready else "Menjauh dari jalurnya!")
		if using_touch and clock>=dash_ready: msg="Bot-O: Awas meteor! Sentuh Dash!"
	if msg.is_empty() and not scan.is_empty():
		var arrow := ("↑" if scan[0].y<feet-19 else "↓") if absf(scan[0].x-x)<16 else ("→" if scan[0].x>x else "←")
		msg="Bot-O: %s  %s"%[scan[1],arrow]
	if msg.is_empty() and clock<hint_until: msg=hint
	if msg.is_empty() and clock<talk_until:
		pic("Karakter/Pose/boto_enc_b" if int(clock*3)%2 else "Karakter/Pose/boto_puz_b",27,249,24,32)
		msg="Bot-O: "+talk_line
	if msg.is_empty(): msg=tutorial_prompt()
	if msg.is_empty(): msg=goal_prompt()
	panel(55,253,402,27)
	caption(64,253,384,27,msg,10)

func draw_radio_icon(center: Vector2):
	center=center.round()
	draw_circle(center,11,INK)
	draw_circle(center,2,Color.WHITE)
	for side in [0.0,PI]:
		draw_arc(center,5,side-.8,side+.8,6,CYAN,2)
		if fmod(clock,1.0)<.7: draw_arc(center,8,side-.8,side+.8,8,CYAN,2)

func draw_resource_meter(left: float,label: String,value: float,color: Color):
	caption(left,5,82,17,"%s  %d%%"%[label,ceili(value)],10,color,HORIZONTAL_ALIGNMENT_LEFT)
	var level := clampf(value*.12,0,12)
	for i in 12:
		var xx := left+7*i
		draw_rect(Rect2(xx,23,5,5),Color("#35314e"))
		if level>i: draw_rect(Rect2(xx,23,ceilf(5*minf(1,level-i)),5),color)
	draw_line(Vector2(left-2,7),Vector2(left-2,28),Color(color,.5),1)
