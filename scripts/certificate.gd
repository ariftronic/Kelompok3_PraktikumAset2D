extends "res://scripts/canvas.gd"

var student := ""
var totals := []

func _draw():
	pic("Latar/OrbitBumi",0,0,512,288)
	draw_rect(Rect2(0,0,512,288),Color(INK,.6))
	draw_rect(Rect2(12,12,488,264),GOLD,false,2)
	draw_rect(Rect2(17,17,478,254),Color(CYAN,.55),false,1)
	glow(Vector2(256,112),Vector2(223,137),Color(INK,.95))
	heading(30,49,452,"ASTRA STAR QUEST",15,CYAN)
	heading(30,81,452,"SERTIFIKAT PENJELAJAH",18)
	caption(36,90,440,20,"Diberikan kepada",11)
	var size := 25
	while ui_font().get_string_size(student,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>389 and size>10: size-=1
	caption(53,112,406,36,student,size,GOLD)
	draw_line(Vector2(104,151),Vector2(408,151),CYAN)
	caption(76,156,360,39,"Telah memulihkan lima wilayah dan menyelesaikan perjalanan Sinyal Pulang.",12)
	pic("Karakter/Pose/astra_happy_b",34,174,58,78)
	pic("Karakter/Pose/boto_happy_b",420,178,58,72)
	var result := "%d dari 15 bintang   /   "%totals[0]
	result+="%d dari %d benar tanpa ulang"%[totals[1],totals[2]] if totals[2] else "Nilai belum tercatat"
	caption(96,199,320,21,result,11,GOLD)
	draw_rect(Rect2(136,229,240,22),Color(INK,.82))
	caption(98,228,316,24,"IPA ASTRONOMI    /    KELOMPOK 3",10,CYAN)
