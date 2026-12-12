extends Node2D

const GOLD = Color("#ffda79")
const CYAN = Color("#91e7ff")
const INK = Color("#111a31")
var cache := {}
var muted := false
var music_volume := 100
var effects_volume := 100
var reduce_shake := false
var light_falloff: GradientTexture2D
var interface_font: Font

func ui_font() -> Font:
	if not interface_font:
		var font := FontVariation.new()
		font.base_font=ThemeDB.fallback_font
		# Browsers do not expose system fonts for missing arrows and star glyphs.
		font.fallbacks=[preload("res://assets/UI/AstraMarks.ttf")]
		interface_font=font
	return interface_font

func glow(center: Vector2, radii: Vector2, color: Color):
	if not light_falloff:
		light_falloff=GradientTexture2D.new()
		light_falloff.width=64
		light_falloff.height=64
		light_falloff.fill=GradientTexture2D.FILL_RADIAL
		light_falloff.fill_from=Vector2(.5,.5)
		light_falloff.fill_to=Vector2(1,.5)
		light_falloff.gradient=Gradient.new()
		light_falloff.gradient.colors=PackedColorArray([Color.WHITE,Color(Color.WHITE,0)])
	draw_texture_rect(light_falloff,Rect2(center-radii,radii*2),false,color)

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
	draw_rect(Rect2(x,y,w,h), Color("#101229"))
	draw_rect(Rect2(x,y,w,h), Color("#494568"), false, 1)
	draw_line(Vector2(x+1,y+1),Vector2(x+minf(w-1,24),y+1),CYAN)

func caption(x,y,w,h,value,px=11,color=Color.WHITE,alignment:=HORIZONTAL_ALIGNMENT_CENTER):
	var font := ui_font()
	var lines := font.get_multiline_string_size(str(value),alignment,w,px)
	var baseline: float = float(y)+(h-lines.y)*0.5+font.get_ascent(px)
	draw_multiline_string(font,Vector2(x,baseline),str(value),alignment,w,px,-1,color)

func heading(x: float,y: float,w: float,value: String,px:=16,color:=GOLD):
	var font: Font = asset("UI/Judul/AstraPixel",".fnt")
	draw_string(font,Vector2(x+1,y+2),value,HORIZONTAL_ALIGNMENT_CENTER,w,px,Color("#4b3068"))
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER,w,px,color)

func sound(id, gain_db:=0.0, pitch:=1.0):
	if muted or effects_volume==0: return
	if not $Effects.playing:
		$Effects.stream = AudioStreamPolyphonic.new()
		$Effects.play()
	$Effects.get_stream_playback().play_stream(asset("Audio/"+id, ".wav"),0.0,gain_db,pitch)

func apply_volume():
	$Music.volume_db = -80.0 if muted or not music_volume else -10.0 + linear_to_db(music_volume/100.0)
	$Effects.volume_db = -80.0 if muted or not effects_volume else -4.0 + linear_to_db(effects_volume/100.0)

func music(id):
	var track: AudioStreamWAV = asset("Audio/Musik_"+id,".wav")
	if $Music.stream != track:
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_end = roundi(track.get_length()*track.mix_rate)
		$Music.stream = track
		$Music.play()
	apply_volume()

func button(x,y,w,h,title,action: Callable,enabled:=true,px:=11):
	var b := Button.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.text = title
	b.add_theme_font_override("font",ui_font())
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size",px)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#34294f") if state in ["hover","pressed"] else Color("#1c1b36")
		box.border_color = CYAN if state=="focus" else (GOLD if state in ["hover","pressed"] else Color("#525076"))
		box.set_border_width_all(1)
		if state!="focus": box.border_width_bottom = 2
		box.draw_center = state != "focus"
		box.content_margin_left = 3
		box.content_margin_right = 3
		b.add_theme_stylebox_override(state,box)
	b.disabled = not enabled
	b.pressed.connect(func(): sound("Klik"); action.call())
	$Interface.add_child(b)
	return b

func accent_button(control: Button):
	for state in ["normal","hover","pressed","focus"]:
		var box: StyleBoxFlat = control.get_theme_stylebox(state)
		box.bg_color = GOLD if state=="normal" else Color("#fff0b3")
		box.border_color = INK if state=="focus" else Color("#ba7a3a")
	for color_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		control.add_theme_color_override(color_name,INK)
