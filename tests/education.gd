extends SceneTree

# Measure the actual game strings with the same font and wrapping used by canvas.gd.
class Probe extends "res://scripts/education.gd":
	var checked := 0
	var overflow := []

	func caption(_left,_top,w,h,value,px=11,_color=Color.WHITE,alignment:=HORIZONTAL_ALIGNMENT_CENTER):
		var size := ui_font().get_multiline_string_size(str(value),alignment,w,px)
		if size.y>h or size.x>w:
			overflow.append([value,size,Vector2(w,h)])

	func _draw():
		for i in 5:
			stage=i
			draw_recap()
			topic=i
			for alt in [false,true]:
				observation=alt
				draw_atlas(3,1.0)
			puzzle_won=false
			puzzle_step=0
			draw_puzzle(0.)
			puzzle_step=4 if i==2 else 1
			puzzle_msg="Ikuti contoh dari kiri ke kanan. Cari bintang yang berpendar."
			draw_puzzle(.2)
			puzzle_won=true
			draw_puzzle(.5)
		for i in 4: draw_core(i,"" if i==0 else "Simpul tersambung.")
		draw_core(0,"Mulai dari sumber cahaya, lalu planet yang menghalanginya.")
		var longest := ""
		for q in preload("res://assets/questions.tres").data:
			stage=q.misi-1
			draw_feedback(q,false,false,q.petunjuk)
			draw_feedback(q,true,false,q.penjelasan)
			caption(26,198,460,32,"Bot-O: "+q.penjelasan,10)
			if q.penjelasan.length()>longest.length(): longest=q.penjelasan
			checked+=1
		draw_feedback({"diagram":"GerhanaMatahari"},true,false,longest)
		draw_feedback({"diagram":"GerhanaBulan"},false,true,"Coba lagi")
		for t in [0.0,.25,1.0,2.0,20.0]: draw_restoration(t)

func _initialize():
	var probe := Probe.new()
	root.add_child(probe)
	await process_frame
	await process_frame
	quit(1)
	assert(probe.checked>=30)
	assert(probe.overflow.is_empty(),str(probe.overflow))
	print("10 atlas pages, 5 puzzles, mission recaps and %d questions fit."%probe.checked)
	quit(0)
