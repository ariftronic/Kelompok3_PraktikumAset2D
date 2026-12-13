extends "res://scripts/cinematics.gd"

const BANK = preload("res://assets/questions.tres")
var save_path := "user://astrastarquest.cfg"
var save_error := ""
var save_locked := false
var progress := ConfigFile.new()
var questions := []

const SAVE_SECTIONS = ["misi","rekor","bintang","audio","layar","cerita","pencapaian","latihan","rapor","koleksi","kosmetik","rekor_waktu","kontrol","checkpoint"]

func valid_progress() -> bool:
	for section in SAVE_SECTIONS:
		if not progress.has_section(section): continue
		for key_name in progress.get_section_keys(section):
			var value = progress.get_value(section,key_name)
			if section=="checkpoint":
				if not key_name in ["0","1","2","3","4"] or not valid_checkpoint(value,int(key_name)): return false
			elif section=="rapor":
				if not value is Array or value.size() not in [2,3] or not value[0] is int or not value[1] is int: return false
				if value.size()==3 and not value[2] is String: return false
				if value[0]<0 or value[0]>3 or value[1]<3-value[0]: return false
			elif section in ["misi","rekor","bintang","kosmetik","rekor_waktu","kontrol"] or (section=="audio" and key_name in ["musik","efek"]):
				if not value is int: return false
				if section=="misi" and (value<0 or value>5): return false
				if section=="kosmetik" and (value<0 or value>2): return false
			elif not value is bool: return false
	return true

func save_progress() -> bool:
	if save_locked: return false
	var pending := save_path+".tmp"
	var result := progress.save(pending)
	if result==OK:
		result=DirAccess.rename_absolute(pending,save_path)
	save_error="" if result==OK else "Gagal menyimpan. Perubahan hanya berlaku dalam sesi ini."
	return result==OK


func best_stars(n: int) -> int:
	if n>=cleared: return 0
	# A maximum score also proves all field crystals were collected in a legacy save.
	var legacy := 2 if int(progress.get_value("rekor",str(n),0))==14+3*(3+n) else 1
	return clampi(int(progress.get_value("bintang",str(n),legacy)),1,3)


func last_result(i: int) -> Array:
	return progress.get_value("rapor",str(i),[]) if i<cleared else []

func review_topic() -> int:
	var weakest := -1
	var fewest_correct := 3
	var retries := 0
	for i in TOPICS.size():
		var row := last_result(i)
		if row.is_empty(): continue
		if row[0]<fewest_correct or (row[0]==fewest_correct and row[1]>retries):
			weakest=i
			fewest_correct=row[0]
			retries=row[1]
	if weakest>=0: return weakest
	for i in TOPICS.size():
		if not puzzle_done(i): return i
	return -1

func report_tip(i: int) -> String:
	if i<0: return "Semua latihan selesai. Kamu bisa membuka kembali materi di ensiklopedia."
	var row := last_result(i)
	if row.size()==3:
		for question in BANK.data:
			if question.misi==i+1 and question.soal==row[2]: return "Bot-O: "+question.penjelasan
	if not row.is_empty() and row[0]<3: return "Bot-O: Coba pelajari kembali topik "+TOPICS[i]+"."
	return "Bot-O: Coba teka-teki "+TOPICS[i]+" di ensiklopedia."


func valid_checkpoint(data, level: int) -> bool:
	if not data is Dictionary: return false
	for key_name in ["solved","collected","consumed","failures","questions"]:
		var items = data.get(key_name)
		var count := 14 if key_name=="collected" else 4 if key_name=="consumed" else 3
		if not items is Array or items.size()!=count: return false
		for value in items:
			if key_name=="questions":
				if not value is String: return false
			elif key_name=="failures":
				if not value is int or value<0 or value>100000: return false
			elif not value is bool: return false
	for i in 3:
		var q := question_for(level,data.questions[i])
		if q.is_empty() or (q.get("mode","")=="visual")!=(i==1): return false
	return data.get("reserve") is bool and data.get("beacon") is bool and data.questions[0]!=data.questions[2]

func question_for(level: int, title: String) -> Dictionary:
	for q in BANK.data:
		if q.misi==level+1 and q.soal==title: return q
	return {}

func checkpoint_save():
	if free_roam or timed_run or questions.size()!=3: return
	progress.set_value("checkpoint",str(stage),{
		"solved":solved.duplicate(),"collected":collected.duplicate(),"consumed":consumed.duplicate(),
		"failures":failures.duplicate(),"questions":questions.map(func(q): return q.soal),
		"beacon":checkpoint>36,"reserve":reserve_used})
	save_progress()

func resume_checkpoint(data: Dictionary):
	solved=data.solved.duplicate()
	collected=data.collected.duplicate()
	consumed=data.consumed.duplicate()
	failures=data.failures.duplicate()
	reserve_used=data.reserve
	for i in 3:
		questions[i]=question_for(stage,data.questions[i])
		if solved[i] and failures[i]==0: first_try+=1
	if needed()>0:
		for i in range(0,14,2): stars+=int(collected[i])
	score=collected.count(true)+solved.count(true)*(stage+3)
	if data.beacon: checkpoint=width*.48
	recover()
	notify_player("Misi dilanjutkan. Progres terminal dan kristal sudah dimuat.")

func has_relic(i: int) -> bool:
	return progress.get_value("koleksi",str(i),false)

func collect_relic():
	progress.set_value("koleksi",str(stage),true)
	save_progress()

func relic_count() -> int:
	var count := 0
	for i in 5: count+=int(has_relic(i))
	return count

func results() -> Array:
	var stars_total := 0
	var direct := 0
	var recorded := 0
	for i in 5:
		stars_total+=best_stars(i)
		var row := last_result(i)
		if not row.is_empty():
			direct+=row[0]
			recorded+=3
	return [stars_total,direct,recorded]

func draw_journal():
	panel(13,11,486,263)
	heading(24,39,330,"BUKU PERJALANAN",15)
	caption(337,20,145,24,"Peninggalan  %d/5"%relic_count(),11,GOLD)
	var found := topic<cleared or has_relic(topic) or progress.has_section_key("checkpoint",str(topic))
	if found:
		draw_set_transform(Vector2(140,13),0,Vector2.ONE*.72)
		draw_lesson_image(topic)
		draw_set_transform(Vector2.ZERO)
		caption(178,127,300,66,LESSONS[topic][1],11)
		if has_relic(topic): draw_relic(Vector2(199,207),topic)
		caption(216,193,255,27,RELICS[topic] if has_relic(topic) else "Pindai dinding di atas jalur.",11,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	else:
		pic("Latar/"+BG[topic],211,63,232,130)
		caption(177,195,301,26,"Jelajahi wilayah ini untuk mengisi halaman.",11,CYAN)
	var row := last_result(topic)
	var status: String = "Belum dinilai" if row.is_empty() else "Dikuasai" if row[0]==3 else "Ulas "+TOPICS[topic]
	caption(165,232,211,28,status,11,CYAN)

func puzzle_done(i: int) -> bool:
	return progress.get_value("latihan",str(i),false)

var import_buffer: ConfigFile
var transfer_status := ""
var browser_callback: JavaScriptObject

func export_data() -> String:
	var content := {}
	for section in SAVE_SECTIONS:
		if not progress.has_section(section): continue
		var values := {}
		for key_name in progress.get_section_keys(section):
			values[key_name]=progress.get_value(section,key_name)
		content[section]=values
	return JSON.stringify({"astra":1,"progress":content})

func export_progress():
	var file := "Astra-progres-"+str(int(Time.get_unix_time_from_system()))+".json"
	var data := export_data()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(data.to_utf8_buffer(),file,"application/json")
		transfer_status="Unduhan dimulai."
	else:
		var dest := FileAccess.open(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(file),FileAccess.WRITE)
		if dest and dest.store_string(data): transfer_status="Tersimpan di Unduhan."
		else: transfer_status="Tidak dapat menyimpan berkas."

# JSON numbers are floats. Only whole numbers occur in a save.
func restore_numbers(value,depth: int):
	if depth>4: return null
	if value is float: return int(value) if absf(value)<2147483648. and value==floorf(value) else null
	if value is Array:
		for i in value.size(): value[i]=restore_numbers(value[i],depth+1)
	if value is Dictionary:
		for key_name in value: value[key_name]=restore_numbers(value[key_name],depth+1)
	return value

func parse_backup(content: String) -> bool:
	import_buffer=null
	if content.is_empty() or content.length()>131072 or save_locked: return false
	var json := JSON.new()
	if json.parse(content)!=OK: return false
	var data = json.data
	if not data is Dictionary or data.get("astra")!=1 or not data.get("progress") is Dictionary: return false
	var candidate := ConfigFile.new()
	for section in data.progress:
		var values = data.progress[section]
		if section not in SAVE_SECTIONS or not values is Dictionary: return false
		for k in values:
			if k.is_empty() or k.length()>35 or not (k.is_valid_identifier() or k in ["0","1","2","3","4"]): return false
			var value = restore_numbers(values[k],0)
			if value==null: return false
			candidate.set_value(section,k,value)
	var old := progress
	progress=candidate
	var valid := valid_progress() and not candidate.get_sections().is_empty()
	progress=old
	if valid: import_buffer=candidate
	return valid
