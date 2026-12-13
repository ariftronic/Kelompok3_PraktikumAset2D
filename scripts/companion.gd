extends "res://scripts/canvas.gd"

func frame(id,idx,xx,yy,s,flip=false): pic("Karakter/Frames/%s/%s_%02d"%[id,id,idx+1],xx,yy,s,s,flip)

const DEEP = Color("#151624")

const FLOOR_Y = 223.0

var bot_feet := Vector2.ZERO
var bot_walking := false
var bot_faces_left := false
var bot_reaction := ""
var bot_reacted_at := 0.0
const BOT_REACTION_TIME = .9
var clock := 0.

var idle_time := 0.
var chatter_at := 0.
var said := {}
var reserve_used := false
var talk_line := ""
var talk_until := 0.

func reset_companion():
	idle_time=0
	chatter_at=0
	said.clear()
	reserve_used=false
	talk_until=0

func comment_on(event: String, line: String):
	if clock<chatter_at or said.has(event): return
	said[event]=true
	talk_line=line
	talk_until=clock+3.6
	chatter_at=clock+8
	react_bot("talk")

func meteor_danger() -> bool: return false

func react_bot(reaction: String):
	bot_reaction=reaction
	bot_reacted_at=clock

func bot_motion() -> String:
	if meteor_danger(): return "alert"
	if bot_reaction!="" and clock-bot_reacted_at<BOT_REACTION_TIME: return bot_reaction
	if idle_time>7: return "sleep"
	if idle_time>3.5: return "scan"
	if bot_feet.y<FLOOR_Y-2: return "fly"
	return "walk" if bot_walking else "idle"

func draw_bot(at: Vector2, time: float, motion: String, left: bool, size:=48.0, age:=0.0):
	var zoom := size/48.0
	var lean := 0.0
	var lift := 0.0
	var phase := clampf(age/BOT_REACTION_TIME,0,1)
	if motion=="fly":
		lean=.12+.05*sin(time*7)
		lift=2*sin(time*6)
	elif motion=="happy":
		lift=absf(sin(phase*TAU))*(10-7*phase)
		lean=.14*sin(phase*TAU)
	elif motion=="talk":
		lift=absf(sin(phase*TAU*2))*2
		lean=.1*sin(phase*TAU*2)
	elif motion=="alert":
		lift=5+absf(sin(time*11))*4
		lean=-.17+.08*sin(time*19)
	var center := (at-Vector2(0,(16+lift)*zoom)).round()
	local_view(center,-lean if left else lean,Vector2(-zoom if left else zoom,zoom))
	if motion!="sleep":
		var tip := Vector2(roundf(4*sin(time*5)), -20)
		draw_line(Vector2(0,-10),tip,CYAN,1.5)
		draw_rect(Rect2(tip-Vector2.ONE,Vector2(3,3)),GOLD)
	match motion:
		"sleep":
			frame("BotO_Idle",0,-24,-25,48)
			draw_rect(Rect2(-9,-10,18,6),DEEP)
			for dx in [-6,2]: draw_rect(Rect2(dx,-7,4,1),CYAN)
			for i in 2:
				caption(5+i*6,-28-i*6+sin(time*3),10,12,"z",9,CYAN)
		"scan":
			frame("BotO_Idle",int(time*5)%4,-24,-28,48)
			var beam := Vector2(16+8*sin(time*4),15)
			draw_colored_polygon(PackedVector2Array([Vector2(4,-6),beam-Vector2(5,0),beam+Vector2(5,0)]),Color(CYAN,.25))
			draw_line(beam-Vector2(5,0),beam+Vector2(5,0),CYAN,1)
		"alert":
			pic("Karakter/Pose/boto_puz_b",-14,-16,28,32)
			draw_circle(Vector2(0,-24),7,INK)
			draw_rect(Rect2(-1,-29,3,6),GOLD)
			draw_rect(Rect2(-1,-22,3,2),GOLD)
		"happy":
			pic("Karakter/Pose/boto_happy_b" if phase<.55 else "Karakter/Pose/boto_enc_b",-14,-16,28,32)
			for side in [-1,1]:
				draw_star(Vector2(side*(13+5*phase),-8-12*phase),1+3*sin(phase*PI))
		"talk":
			pic("Karakter/Pose/boto_enc_b" if phase<.25 or phase>.75 else "Karakter/Pose/boto_puz_b",-14,-16,28,32)
			draw_rect(Rect2(-10,-28,20,9),INK)
			draw_rect(Rect2(-3,-19,4,2),INK)
			for i in 3:
				draw_rect(Rect2(-6+5*i,-25,3,3),CYAN if int(age*9)%3==i else Color("#677397"))
		"walk": frame("BotO_Walk",int(time*10)%6,-24,-28,48)
		_:
			if motion=="fly":
				for side in [-1,1]:
					var jet := Vector2(side*4,15)
					var length := 5+int(time*22+side)%3
					draw_circle(jet,6,Color(CYAN,.2))
					draw_rect(Rect2(jet-Vector2(2,0),Vector2(4,length)),Color("#44c7ef"))
					draw_rect(Rect2(jet-Vector2(1,0),Vector2(2,length-2)),Color.WHITE)
					var trail := fmod(time*3+side*.25+1,1)
					draw_rect(Rect2(jet+Vector2(-1,8+7*trail).round(),Vector2(2,2)),Color(CYAN,1-trail))
			frame("BotO_Idle",int(time*5)%4,-24,-28,48)
	local_view(Vector2.ZERO)

func draw_star(center: Vector2, r := 4.0):
	var points := PackedVector2Array()
	for k in 10: points.append(center.round()+Vector2.from_angle(-PI/2+k*PI/5)*(r if k%2==0 else r*.45))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline,INK,2)
	draw_colored_polygon(points,GOLD)
