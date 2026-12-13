extends RefCounted

const LANES = [110.,256.,402.]
const CORRUPT = Color("#ff887a")
const CLEAR = Color("#74e9f9")
const DARK = Color("#14142e")
const GOLD = Color("#ffda79")
const REACTION = .78
var state := "ready"
var pattern := [0,1,2]
var matched := 0
var repeat := false
var energy := 3
var stars := 0
var lane := 1
var safe := 2
var age := 0.
var time := 0.
var from_x := 256.
var moved_at := -1.

func duration() -> float: return 2.6-stars*.4

func next_wave():
	# Start with the lane shown in the tutorial. Subsequent stars change lanes.
	if state!="ready": safe=(lane+randi_range(1,2))%3
	state="fall"
	age=0

func player_x() -> float:
	return lerpf(from_x,LANES[lane],smoothstep(0,.18,time-moved_at))

func move_to(i: int):
	if state!="fall" or lane==i or i<0 or i>=3: return
	from_x=player_x()
	moved_at=time
	lane=i

# Only the chosen lane matters at contact. A last-moment move still counts.
func advance(dt: float):
	time+=dt
	age+=dt
	if state=="fall" and age>=duration():
		age=0
		if lane==safe:
			stars+=1
			state="caught"
		else:
			energy-=1
			state="miss"
	elif state in ["caught","miss"] and age>=REACTION:
		if stars==3: state="clear"
		elif energy==0:
			state="retry"
			safe=2
		else: next_wave()

func show_pattern():
	pattern.shuffle()
	matched=0
	age=0.
	state="observe"

func pick_pattern(index: int) -> bool:
	if age<3.: return false
	if index!=pattern[matched]:
		matched=0
		repeat=true
		age=0.
		return false
	matched+=1
	return true

func draw_pattern(v):
	v.pic("Latar/PusatGalaksi",0,0,512,288)
	v.draw_rect(Rect2(0,0,512,288),Color(DARK,.78))
	v.heading(20,35,472,"FASE 2   POLA CAHAYA",14)
	draw_keeper(v,Vector2(256,81),0.)
	for i in 3:
		var on: bool = age<3. and i==pattern[int(age)] and fmod(age,1.)<.78
		var at := Vector2(LANES[i],149)
		v.draw_arc(at,22,0,TAU,24,GOLD if on else CLEAR,2)
		if on:
			v.glow(at,Vector2.ONE*42,GOLD)
			v.draw_star(at,17)
		else: v.caption(at.x-18,131,36,36,str(i+1),14)
	var title := "Ulangi urutan lampu.  %d/3"%matched
	if age<3.: title="Coba lagi. Ingat urutannya." if repeat else "Perhatikan tiga kilatan Penjaga."
	v.caption(24,180,464,28,title,13,CLEAR)

func draw(v):
	v.pic("Latar/PusatGalaksi",0,0,512,288)
	v.draw_rect(Rect2(0,0,512,288),Color(DARK,.65))
	var waiting := state in ["ready","retry"]
	var reacting := state in ["caught","miss"]
	var flash := 1.-clampf(age/REACTION,0,1) if reacting else 0.
	var tint := CLEAR if state=="caught" else CORRUPT
	var center := Vector2(256,76+4*sin(time*3)-9*flash)
	draw_keeper(v,center,flash)
	v.panel(5,4,502,28)
	v.caption(11,4,109,27,"Energi  %d/3"%energy,11,CORRUPT if energy==1 else Color.WHITE)
	v.heading(132,24,248,"FASE 1   PENJAGA INTI",12)
	for i in 3:
		var point := Vector2(389+i*20,18)
		if i<stars: v.draw_star(point,7)
		else: v.draw_arc(point,5,0,TAU,12,Color("#8e8ead"),1)
	var fall := smoothstep(0,duration(),age) if state=="fall" else 0. if waiting else 1.
	for i in 3:
		var pos := Vector2(LANES[i],210)
		var color := CLEAR if i==safe else CORRUPT
		var area := Rect2(pos.x-55,120,110,90)
		v.draw_rect(area,Color(color,.08+.12*fall))
		v.draw_rect(area,color,false,1)
		v.draw_rect(Rect2(pos.x-56,207,112,4),color)
		if i==safe:
			if state=="fall" or waiting:
				var target := Vector2(pos.x+31*fall,134+45*fall)
				v.glow(target,Vector2.ONE*31,Color(GOLD,.65))
				v.draw_star(target,10+sin(time*7))
			elif state=="caught":
				v.draw_star((pos+Vector2(31,-31)).lerp(center,1-flash),5+6*flash)
		else:
			for j in 3:
				var mark := Vector2(pos.x-34+j*34,130)
				v.draw_line(mark-Vector2(4,4),mark+Vector2(4,4),color,2)
				v.draw_line(mark-Vector2(4,-4),mark+Vector2(4,-4),color,2)
			var y := 141+62*fall
			v.draw_rect(Rect2(pos.x-54,y-8,108,9),Color(color,.32))
			v.draw_rect(Rect2(pos.x-54,y,108,3),color)
			if reacting: v.draw_rect(area,Color(color,.55*flash))
	var hop := sin(PI*clampf((time-moved_at)/.18,0,1))
	var at := Vector2(player_x(),207-16*hop)
	if reacting:
		v.draw_astra(at,62,"Rentang",3,"happy" if state=="caught" else "hurt")
		v.draw_arc(at-Vector2(0,25),29+21*(1-flash),0,TAU,32,Color(tint,flash),2)
	elif hop>0: v.draw_astra(at,62,"Jetpack",int(time*12)%4,"",from_x>LANES[lane])
	else: v.draw_astra(at,62,"Idle",int(time*5)%4,"")
	v.draw_bot(Vector2(at.x-37,at.y-6),time,"happy" if state=="caught" else "alert" if state=="miss" else "fly",false,43,age)
	v.draw_rect(Rect2(0,217,512,71),DARK)
	if waiting:
		var text := "Bot-O: Tangkap 3 bintang untuk menenangkan Penjaga.\nSetelah mulai, pilih jalur 3 sebelum garis merah menyentuh lantai."
		if state=="retry": text="Bot-O: Ayo coba lagi! Kristal dan terminalmu tetap aman."
		v.caption(22,218,468,32,text,11)
	else:
		var text := "Pilih jalur bintang dengan ← / →, tombol 1–3, atau klik."
		if v.using_pad: text="Pindah ke jalur bintang dengan D-pad kiri atau kanan."
		if state=="fall" and lane==safe: text="Jalur aman! Tunggu sampai bintangnya turun."
		if state=="caught": text="Penjaga tenang. Perhatikan polanya!" if stars==3 else "Bintang tertangkap!  %d/3"%stars
		elif state=="miss": text="Terkena gangguan! Energi berkurang satu."
		v.caption(21,217,470,23,text,11,tint if reacting else Color.WHITE)
		if state=="fall": v.draw_rect(Rect2(0,216,512*(1.-age/duration()),2),GOLD)

func draw_keeper(v, center: Vector2, flash: float):
	var light := CORRUPT.lerp(CLEAR,stars/3.)
	v.glow(center,Vector2(107,51),Color(light,.48))
	v.draw_set_transform(center.round(),0)
	for side in [-1,1]:
		for i in 3:
			var pivot := Vector2(side*(36+18*i+flash*7),sin(time*3-i*.7)*5-4*i)
			var wing := PackedVector2Array([pivot+Vector2(-side*9,-11),pivot+Vector2(side*11,-17),pivot+Vector2(side*4,11),pivot+Vector2(-side*7,16)])
			v.draw_colored_polygon(wing,DARK)
			wing.append(wing[0])
			v.draw_polyline(wing,light,2)
			v.draw_line(pivot+Vector2(side*3,-9),pivot+Vector2(0,6),light,3)
	v.draw_circle(Vector2.ZERO,30,DARK)
	for i in 3:
		var a := time*.72+i*TAU/3
		var color := GOLD if i<stars else light
		v.draw_arc(Vector2.ZERO,31,a,a+1.88,20,color,3)
		v.draw_star(Vector2.from_angle(a+.94)*31,5)
	v.draw_circle(Vector2.ZERO,22,Color("#312a52"))
	for side in [-1,1]:
		var eye := Vector2(9*side,1)
		if stars==3: v.draw_arc(eye,5,PI,TAU,10,CLEAR,3)
		else: v.draw_line(eye+Vector2(side*5,-5),eye+Vector2(-side*4,2),light,4)
	v.draw_set_transform(Vector2.ZERO)
