extends Node2D

const GOLD = Color("#ffda79")
const CYAN = Color("#91e7ff")
const INK = Color("#111a31")
var cache := {}
var muted := false

func asset(path: String, ext: String):
	var name_path := "res://assets/" + path + ext
	if not cache.has(name_path):
		cache[name_path] = load(name_path)
	return cache[name_path]

func pic(id: String, x: float, y: float, w: float, h: float, flip := false):
	var tex: Texture2D = asset(id, ".png")
	if flip:
		draw_set_transform(Vector2(x+w, y), 0, Vector2(-1,1))
		draw_texture_rect(tex, Rect2(0,0,w,h), false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, Rect2(x,y,w,h), false)

func panel(x,y,w,h):
	draw_rect(Rect2(x,y,w,h), INK)
	draw_rect(Rect2(x,y,w,h), Color("#6199b9"), false, 1)

func caption(x,y,w,h,value,px=11,color=Color.WHITE):
	var font := ThemeDB.fallback_font
	var lines := font.get_multiline_string_size(str(value), HORIZONTAL_ALIGNMENT_CENTER,w,px)
	var baseline: float = float(y)+(h-lines.y)*0.5+font.get_ascent(px)
	draw_multiline_string(font,Vector2(x,baseline),str(value),HORIZONTAL_ALIGNMENT_CENTER,w,px,-1,color)

func sound(id):
	if not muted:
		$Effects.stream = asset("Audio/"+id, ".wav")
		$Effects.play()

func music(id):
	var track: AudioStreamWAV = asset("Audio/Musik_"+id,".wav")
	if $Music.stream != track:
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_end = roundi(track.get_length()*track.mix_rate)
		$Music.stream = track
		$Music.play()
	$Music.volume_db = -80 if muted else -10

func button(x,y,w,h,title,action: Callable,enabled:=true,px:=11):
	var b := Button.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.text = title
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size",px)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#223956") if state in ["hover","pressed"] else INK
		box.border_color = GOLD if state in ["hover","focus"] else (Color("#43516b") if state=="disabled" else CYAN)
		box.set_border_width_all(1)
		box.draw_center = state != "focus"
		box.content_margin_left = 3
		box.content_margin_right = 3
		b.add_theme_stylebox_override(state,box)
	b.disabled = not enabled
	b.pressed.connect(func(): sound("Klik"); action.call())
	$Interface.add_child(b)
