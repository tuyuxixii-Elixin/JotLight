extends Control

# WorkRoom 传入本局统计。独立运行本场景时才显示试玩入口。
const UI = preload("res://scripts/game_ui.gd")
const DialogueView = preload("res://scripts/dialogue_view.gd")
const Props = preload("res://scripts/props.gd")
const Art = preload("res://scripts/ending_art.gd")
const Strip = preload("res://scripts/uv_strip.gd")
const Cue = preload("res://scripts/cue.gd")
const GoatVoice = preload("res://scripts/goat_voice.gd")
const Story = preload("res://scripts/ending_story.gd")
const EndingDialogue = preload("res://scripts/ending_dialogue.gd")
const Audio = preload("res://scripts/game_audio.gd")
const GOLD := "efd095"
const PAPER := "ede3c9"
const INK := "342e28"
const RUST := "923f2c"
const REVIEW_HUM := preload("res://assets/prologue/hum.ogg")
const WATCH_TICK := preload("res://assets/prologue/watch.ogg")
const STORY_NEXT_BOUNDS := Rect2(1007, 20, 183, 44)
const BELL := Vector2(245, 541)
const SENSOR := Vector2(970, 334)
const GOAT := "山羊评委    /    广播"
const ARCHIVE_BROADCAST := "卓越培养名录，归档完成。请勿触碰展品。"
const SAVE_LABELS := {
	"final": "最终定级", "papers": "核对评分单", "revealed": "评分单密信",
	"bell": "阿泽的铃铛", "recall": "复检广播", "gate": "终审门禁",
	"pass": "终审通道", "echo": "通道回声", "black": "通道回声",
	"end": "第一章 完", "failure": "考核失败", "archive": "标本档案",
	"gallery": "优畜展厅", "gallery_clue": "展厅调查",
	"review_intro": "复检室 · 桶底的声音", "review_prompt": "复检室 · 复检指令",
	"review": "复检室", "review_answer": "复检室 · 问答",
	"review_choice": "复检室 · 最后的选择", "review_confirm": "复检确认",
	"archive_notice": "标准化流程启动",
	"refusal": "拒绝复检", "rescued": "晨光归途",
}
var delivered := 0
var failed := 0
var rhythm_mode := true
var stage := ""
var elapsed := 0.0
var art
var page: Control
var dial: Label
var caption: Label
var dialogue: DialogueView
var story_dialogue: EndingDialogue
var restoring_audio := false
var archive_music: Tween
var archive_status: Label
var lamp: Button
var strip
var next_button: Button
var retry_button: Button
var title_button: Button
var dragging := false
var grab_offset := Vector2.ZERO
var switching := false
var gallery_read: Array[String] = []
var gallery_clue := ""
var review_read: Array[int] = []
var active_question := -1
var answer_step := 0
var review_intro_step := 0
var refusal_step := 0
var refusal_reply := false
var archive_from_review := false
var no031_button: Button
var guarantee_button: Button
var question_buttons: Array[Button] = []
var confirm_button: Button
var reject_button: Button
var cancel_button: Button
var voice := GoatVoice.new()
var late_ambience := AudioStreamPlayer.new()
var ambience_source: AudioStreamOggVorbis
@onready var state = get_node("/root/RunState")
@onready var cue = Cue.new()


func _ready():
	if get_tree().current_scene == self:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cue)
	add_child(voice)
	voice.finished.connect(refresh_gallery_dialogue)
	voice.finished.connect(continue_paper_dialogue)
	add_child(late_ambience)
	late_ambience.volume_db = -26
	var backdrop := ColorRect.new()
	backdrop.color = Color("080f14")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page = Control.new()
	page.size = Vector2(1280,720)
	add_child(page)
	resized.connect(center_stage)
	center_stage()
	if get_tree().current_scene == self:
		show_title(OS.is_debug_build() and scene_file_path == "res://scenes/ending.tscn")
		return
	if state.is_exam_failed():
		show_failure()
	elif state.specimen:
		show_archive()
	else:
		show_final_rating()
	state.unlock_chapter(4)


func menu_snapshot() -> Dictionary:
	var data := {
		"stage": stage, "label": SAVE_LABELS.get(stage, "标题画面"),
		"elapsed": elapsed, "art_time": art.time,
		"delivered": delivered, "failed": failed, "rhythm": rhythm_mode,
		"voice": voice.playback_snapshot(),
		"gallery_read": gallery_read.duplicate(), "gallery_clue": gallery_clue,
		"review_read": review_read.duplicate(), "active_question": active_question,
		"answer_step": answer_step, "refusal_step": refusal_step,
		"review_intro_step": review_intro_step, "refusal_reply": refusal_reply,
		"archive_from_review": archive_from_review,
	}
	if stage in ["papers", "revealed"]:
		# 用数字数组保留已照过的格子，避免 JSON 把字典整型键转为字符串。
		data["marks"] = strip.marks.keys()
		data["lamp"] = strip.visible
	return data


func restore_menu_snapshot(data: Dictionary) -> void:
	restoring_audio = true
	delivered = int(data.get("delivered", 0))
	failed = int(data.get("failed", 0))
	rhythm_mode = bool(data.get("rhythm", true))
	restore_story_progress(data)
	var saved_stage := str(data.get("stage", "title"))
	match saved_stage:
		"failure": show_failure()
		"archive": show_archive(false, archive_from_review)
		"final": show_final_rating()
		"papers", "revealed":
			show_papers()
			var marks := {}
			for cell in data.get("marks", []):
				marks[int(cell)] = true
			strip.prepare("", marks, saved_stage == "revealed")
			if saved_stage == "revealed" or data.get("lamp", false):
				enable_lamp()
			if saved_stage == "revealed":
				reveal()
		"bell", "recall":
			show_bell(false)
			if saved_stage == "recall":
				show_recall()
		"gate", "pass", "echo":
			show_gate()
			if saved_stage != "gate":
				unlock(false)
			if saved_stage == "echo":
				art.opening = 1.0
				show_echo(false)
		"black": set_stage("black")
		"end": show_end()
		"gallery": show_gallery(false)
		"gallery_clue":
			if Story.GALLERY_CLUES.has(gallery_clue):
				show_gallery_clue(gallery_clue)
			else:
				show_gallery(false)
		"review_intro": show_review_intro()
		"review": show_review()
		"review_answer":
			if active_question in range(Story.QUESTIONS.size()):
				show_review_answer()
			else:
				show_review()
		"review_prompt": show_review_prompt()
		"review_choice": show_review_choice()
		"review_confirm": show_review_confirmation()
		"archive_notice": show_archive_notice()
		"refusal": show_refusal(refusal_step)
		"rescued": show_rescued()
		_: show_title()
	elapsed = maxf(0.0, float(data.get("elapsed", 0.0)))
	art.time = maxf(0.0, float(data.get("art_time", 0.0)))
	if data.get("voice") is Dictionary:
		voice.restore_playback(data.voice)
		refresh_gallery_dialogue()
	if stage in ["gallery", "gallery_clue", "review_intro", "review", "review_answer", "review_prompt"] and (
			"cabinet" in gallery_read or (stage == "gallery_clue" and gallery_clue == "cabinet")):
		state.soundtrack.start("review", true, 0.4)
	restoring_audio = false
	# 立即定位动画、字幕和门缝，不额外推进时钟或重播转场音效。
	_process(0.0)


func restore_story_progress(data: Dictionary) -> void:
	gallery_read.clear()
	for saved_clue in data.get("gallery_read", []):
		var key := str(saved_clue)
		if Story.GALLERY_CLUES.has(key) and key not in gallery_read:
			gallery_read.append(key)
	gallery_clue = str(data.get("gallery_clue", ""))
	review_read.clear()
	for saved_question in data.get("review_read", []):
		var question := int(saved_question)
		if question in range(Story.QUESTIONS.size()) and question not in review_read:
			review_read.append(question)
	active_question = int(data.get("active_question", -1))
	answer_step = clampi(int(data.get("answer_step", 0)), 0, 1)
	review_intro_step = clampi(int(data.get("review_intro_step", 0)), 0, Story.REVIEW_OPENING.size() - 1)
	refusal_step = clampi(int(data.get("refusal_step", 0)), 0, 2)
	refusal_reply = bool(data.get("refusal_reply", false))
	archive_from_review = bool(data.get("archive_from_review", false))


func _notification(what: int) -> void:
	if what != NOTIFICATION_PAUSED:
		return
	# Esc 可能在拖铃铛或扫纸角的途中按下，菜单会接到后续的鼠标抬起事件。
	if dragging:
		dragging = false
		art.bell = BELL
		mouse_default_cursor_shape = CURSOR_ARROW
	if stage == "papers" and strip.held:
		strip.held = false
		strip.queue_redraw()


func center_stage():
	page.position = ((size - page.size) * 0.5).round()


func set_stage(key: String):
	if archive_music:
		archive_music.kill()
	if key not in ["title", "gallery", "gallery_clue", "review_intro", "review", "review_answer", "review_prompt", "review_choice"]:
		state.soundtrack.stop()
	voice.stop()
	if key in ["gallery", "gallery_clue", "review_intro", "review", "review_answer", "review_prompt", "review_choice", "review_confirm", "archive_notice"]:
		play_late_ambience(REVIEW_HUM)
	elif key not in ["refusal", "archive"]:
		late_ambience.stop()
	stage = key
	elapsed = 0.0
	dragging = false
	dialogue = null
	story_dialogue = null
	next_button = null
	no031_button = null
	guarantee_button = null
	confirm_button = null
	reject_button = null
	cancel_button = null
	question_buttons.clear()
	for node in page.get_children():
		page.remove_child(node)
		node.queue_free()
	art = Art.new()
	art.size = page.size
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.mode = key
	art.sensor = SENSOR
	page.add_child(art)


func play_late_ambience(sound: AudioStreamOggVorbis) -> void:
	if late_ambience.playing and ambience_source == sound:
		return
	var loop: AudioStreamOggVorbis = sound.duplicate()
	loop.loop = true
	ambience_source = sound
	late_ambience.stream = loop
	late_ambience.play()


func block(rect: Rect2, color: String, parent = page) -> ColorRect:
	var item := ColorRect.new()
	item.color = Color(color)
	item.position = rect.position
	item.size = rect.size
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


func label(content: String, rect: Rect2, px: int, color := PAPER, align := HORIZONTAL_ALIGNMENT_CENTER, parent = page) -> Label:
	var item := Label.new()
	item.text = content
	item.position = rect.position
	item.size = rect.size
	item.horizontal_alignment = align
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",Color(color))
	parent.add_child(item)
	return item


func button(content: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = content
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",20)
	UI.skin(b,{"重新开始本日定级":"retry","返回标题":"title"}.get(content,"button"))
	b.pressed.connect(action)
	page.add_child(b)
	return b


func show_title(preview := false):
	set_stage("title")
	if not state.records.loading or scene_file_path == "res://scenes/title.tscn":
		state.soundtrack.start("memory", true, 1.0)
	restore_story_progress({})
	var lead := TextureRect.new()
	lead.name = "Linmo"
	lead.texture = preload("res://assets/cast/linmo.png")
	lead.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lead.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lead.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lead.position = Vector2(743,46)
	lead.size = Vector2(428,642)
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(lead)
	UI.image(page,"title",Rect2(88,226,710,157))
	button("开始游戏", Rect2(100,435,235,58),start_over,true).grab_focus()
	label("F11 / Alt + Enter 切换全屏", Rect2(101,506,405,34),16,"dbc8a2",HORIZONTAL_ALIGNMENT_LEFT)
	if preview:
		label("编辑器试玩",Rect2(100,565,280,38),16,"94b2ae",HORIZONTAL_ALIGNMENT_LEFT)
		button("终审门禁",Rect2(100,610,165,48),show_final_rating)
		button("标本结局",Rect2(282,610,165,48),show_archive)
		button("后半场试玩",Rect2(464,610,165,48),preview_story)


func summary(x: int,y: int,width: int):
	var line := "成功交付 %d 单    /    超时 %d 单    /    皮质醇 %d" % [delivered, failed, state.cortisol]
	label(line, Rect2(x,y,width,32),18,"b2c6bd")
	if state.tile_clue:
		label("已找到砖下纸条",Rect2(x,y+33,width,26),16,GOLD)


func show_final_rating():
	set_stage("final")
	if not restoring_audio:
		voice.speak("new_059_5")
	label("丰 饶 牧 场      /      本 日 定 级      ·      0 5 9", Rect2(240,121,800,55),21,GOLD)
	label("最终定级", Rect2(480,190,320,39),22,"b4d2ca")
	dial = label("%.2f" % float(state.FINAL_SCORE),Rect2(420,243,440,158),80,"ff947a")
	summary(190,443,900)
	caption = label("编号 059，最终定级：%.2f。" % float(state.FINAL_SCORE),Rect2(180,582,920,56),29)
	UI.emblem(page,Rect2(508,541,40,40))
	label(GOAT,Rect2(330,545,620,32),18,GOLD)


const PAPER_COMPARISON := "阿泽记的每次都是 59.00。今天这张，连小数点后两位都没变。"


func show_papers():
	set_stage("papers")
	if not restoring_audio:
		Audio.effect(self, "01_paper_flip")
	Props.put(page,"note_book_front",Rect2(329,50,295,402))
	Props.put(page,"score_slip",Rect2(640,35,306,418))
	label("阿泽的手抄记录",Rect2(329,457,295,30),20,GOLD)
	label("今天的评分单",Rect2(640,457,306,30),20,GOLD)
	caption = label(PAPER_COMPARISON,Rect2(104,500,1072,53),25,PAPER)
	if not restoring_audio:
		if state.estimated_score != state.FINAL_SCORE:
			caption.text = "怎么会……刚才明明不是这个分数。"
			voice.speak("linmo_15")
		else:
			caption.text = "又是 59.00……"
			voice.speak("linmo_16")
	lamp = button("紫光灯",Rect2(541,661,198,47),enable_lamp)
	Props.put(page,"uvlamp",Rect2(461,660,64,48))
	strip = Strip.new()
	strip.position = Vector2(426,561)
	strip.size = Vector2(428,91)
	strip.clip_contents = true
	strip.prepare("",{},false)
	strip.revealed.connect(reveal)
	strip.hide()
	page.add_child(strip)


func continue_paper_dialogue() -> void:
	if stage != "papers":
		return
	match voice.active_id:
		"linmo_15":
			caption.text = "又是 59.00……"
			voice.speak("linmo_16")
		"linmo_16":
			caption.text = "连小数点后面两位都没动过？"
			voice.speak("linmo_17")
		"linmo_17":
			caption.text = "按住鼠标左键，扫过下方的评分单纸角。" if strip.visible else PAPER_COMPARISON


func enable_lamp():
	strip.visible = not strip.visible
	if not restoring_audio:
		Audio.effect(self, "04_uv_on" if strip.visible else "04_uv_off")
	strip.held = false
	lamp.text = "收起紫光灯" if strip.visible else "紫光灯"
	caption.text = "按住鼠标左键，扫过下方的评分单纸角。" if strip.visible else PAPER_COMPARISON


func reveal():
	stage = "revealed"
	lamp.hide()
	label("自动校准已启用。\n未满 60.00 分者，优先纳入复检队列。",Rect2(0,0,428,86),21,"241933",HORIZONTAL_ALIGNMENT_CENTER,strip)
	caption.text = "原来不管我做多少，它都只会给我 59。它根本没想让我过 60。"
	if not restoring_audio:
		voice.speak("linmo_18")
	next_button = button("收起评分单",Rect2(541,661,198,47),show_bell,true)


func show_bell(play_sound := true):
	set_stage("bell")
	if play_sound:
		cue.chime()
	show_dialogue("阿泽的铃铛清响了一声，像在催我。")


func show_recall():
	stage = "recall"
	elapsed = 0
	dialogue.set_speaker("山羊广播")
	caption.text = "编号 059，已列入复检队列。请于规定时间内前往复检室。"
	if not restoring_audio:
		voice.speak("new_059_6")


func rating_hold() -> float:
	return maxf(2.1, voice.duration_for("new_059_5") + 0.35)


func recall_hold() -> float:
	return maxf(3.1, voice.duration_for("new_059_6") + 0.2)


func show_gate():
	set_stage("gate")
	art.bell = BELL
	label("终 审 区",Rect2(412,22,466,60),33,GOLD)
	show_dialogue("我没有往复检室去。",Rect2(388,578,806,132))


func show_dialogue(text: String, bounds := DialogueView.BOUNDS) -> void:
	dialogue = DialogueView.new()
	dialogue.position = bounds.position
	dialogue.size = bounds.size
	page.add_child(dialogue)
	dialogue.set_speaker("林默")
	caption = dialogue.words
	caption.text = text


func _input(event: InputEvent):
	if stage != "gate" or not event is InputEventMouse:
		return
	if state.menu_blocks_input(event):
		return
	var point: Vector2 = page.get_global_transform_with_canvas().affine_inverse() * event.position
	var near: bool = point.distance_to(SENSOR) <= 79
	if event is InputEventMouseMotion:
		if dragging:
			art.bell = point + grab_offset
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if near or dragging or point.distance_to(art.bell) <= 73 else CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if near:
				unlock()
			elif point.distance_to(art.bell) <= 73:
				dragging = true
				grab_offset = art.bell - point
		elif dragging:
			dragging = false
			if near or art.bell.distance_to(SENSOR) <= 79:
				unlock()
			else:
				art.bell = BELL
	get_viewport().set_input_as_handled()


func unlock(play_sound := true):
	stage = "pass"
	dragging = false
	mouse_default_cursor_shape = CURSOR_ARROW
	elapsed = 0
	art.bell = BELL
	art.unlocked = true
	if play_sound:
		Audio.effect(self, "12_access")
		Audio.effect(self, "12_gate", -13.0)
	caption.text = ""
	dialogue.hide()


func show_echo(play_sound := true):
	stage = "echo"
	elapsed = 0
	cue.volume_db = -8.0
	if play_sound:
		Audio.effect(self, "12_bell", -14.0)
	dialogue.show()
	caption.text = "通道深处，传来一声一模一样的铃声。"


func _process(delta: float):
	elapsed += delta
	match stage:
		"final":
			if elapsed >= rating_hold():
				show_papers()
		"bell":
			if elapsed >= 1.9:
				show_recall()
		"recall":
			if elapsed >= recall_hold():
				show_gate()
		"gate":
			art.armed = elapsed > 0.45 or dragging
			if elapsed >= 3.0:
				caption.text = ""
				dialogue.hide()
			if elapsed >= 8.0 and not dragging:
				var pulse := fmod(elapsed - 8,3.0)
				art.bell = BELL + Vector2(5*sin(pulse*33)*maxf(0,1-pulse),0)
		"pass":
			art.opening = smoothstep(1.0,3.2,elapsed)
			if elapsed >= 4.0:
				show_echo()
		"echo":
			if elapsed >= 2.6 and story_dialogue == null:
				caption.text = "阿泽？"
				dialogue.hide()
				show_story_line("林默", caption.text, "linmo_20" if delta > 0.0 else "")
			if elapsed >= 4.5:
				set_stage("black")
				cue.volume_db = 0
				cue.chime(1660.0,0.085)
		"black":
			if elapsed >= 1.0:
				show_gallery()


func show_failure() -> void:
	set_stage("failure")
	var panel := Panel.new()
	panel.position = Vector2(344,233)
	panel.size = Vector2(592,254)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.bg_color = Color("142320")
	border.border_color = Color("b8935b")
	border.set_border_width_all(2)
	border.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel",border)
	page.add_child(panel)
	label("考核失败",Rect2(364,250,552,64),38,GOLD)
	var reason := "本日评优分未达到考核标准，请重新闯关。"
	if state.cortisol >= state.CORTISOL_LIMIT:
		reason = "皮质醇已达 %d，考核终止。请重新闯关。" % state.CORTISOL_LIMIT
	caption = label(reason,Rect2(364,321,552,43),23,PAPER)
	retry_button = button("重新闯关",Rect2(426,398,218,55),retry_exam,true)
	title_button = button("返回标题",Rect2(661,398,192,55),show_title)
	retry_button.grab_focus()


func show_archive(play_broadcast := true, from_review := false):
	set_stage("archive")
	archive_from_review = from_review
	art.review_archive = from_review
	if from_review:
		play_late_ambience(WATCH_TICK)
	else:
		late_ambience.stop()
	label("丰 饶 牧 场    /    标 本 档 案",Rect2(85,95,590,50),20,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	label("标本结局",Rect2(81,163,590,91),63,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	var archive_id := "No.032" if from_review else "No.32"
	archive_status = label("059（林默）— 归档号 %s — 状态：已标准化" % archive_id,Rect2(85,275,620,55),22,"edb17c",HORIZONTAL_ALIGNMENT_LEFT)
	var archive_reason := "确认复检    ·    已归档至卓越培养名录" if from_review else "本日评优分  %.2f    ·    已选入卓越培养名录" % float(state.estimated_score)
	label(archive_reason,Rect2(85,322,590,23),17,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	block(Rect2(85,350,550,1),"8f7353")
	
	var epilogue := "你站在恒温玻璃柜里，胸牌崭新，毛色光亮。\n仪器再也测不出任何杂味了——\n你终于成了一头完美的优等畜。"
	if from_review:
		epilogue += "\n你的奶里再也没有泪了，因为你已经不会哭了。"
	label(epilogue,Rect2(85,369,624,146),24,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	if not from_review:
		label("山羊广播　" + ARCHIVE_BROADCAST,Rect2(85,519,624,42),19,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	end_buttons(85,579)
	if play_broadcast:
		var delay := 0.5
		if not from_review:
			delay += voice.speak("archive_complete")
		archive_music = create_tween()
		archive_music.tween_interval(delay)
		archive_music.tween_callback(func(): state.soundtrack.start("archive", false, 0.4))


func show_end():
	set_stage("end")
	UI.image(page,"hoof_stamp",Rect2(575,61,130,130))
	label("优畜评优手册 · 第一章 完",Rect2(100,193,1080,110),53,GOLD)
	label("已进入终审区",Rect2(180,303,920,34),20,GOLD)
	label("最终定级  %.2f" % float(state.FINAL_SCORE),Rect2(180,346,920,48),22)
	summary(180,408,920)
	next_button = button("继续进入终审展厅",Rect2(512,466,256,56),show_gallery,true)
	end_buttons(408,545)


func end_buttons(x: int,y: int):
	retry_button = button("重新开始本日定级",Rect2(x,y,258,56),retry_exam,true)
	title_button = button("返回标题",Rect2(x+275,y,190,56),show_title)
	label("重新考核，探索林默的另一种结局。",Rect2(x,y+63,465,33),18,"dac69f")


func retry_exam():
	if switching:
		return
	switching = true
	voice.stop()
	state.soundtrack.stop()
	state.prepare_exam_retry()
	state.retry_mode = int(rhythm_mode)
	get_tree().change_scene_to_file("res://scenes/workroom.tscn")


func start_over():
	if switching:
		return
	switching = true
	state.reset_run()
	get_tree().change_scene_to_file("res://scenes/prologue.tscn")

func preview_story() -> void:
	state.soundtrack.stop()
	state.begin_exam(false, true, true)
	state.record_result(73, 15)
	show_gallery()


func late_panel(bounds: Rect2) -> void:
	var panel := Panel.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("101b1dec")
	skin.border_color = Color("ac8955")
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(9)
	panel.add_theme_stylebox_override("panel", skin)
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(panel)


func story_label(text: String, rect: Rect2, font_size: int, color := PAPER) -> Label:
	var body := label(text, rect, font_size, color, HORIZONTAL_ALIGNMENT_LEFT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return body


func show_story_line(speaker: String, words: String, clip := "") -> void:
	if story_dialogue:
		page.remove_child(story_dialogue)
		story_dialogue.queue_free()
	story_dialogue = EndingDialogue.new(speaker, words)
	page.add_child(story_dialogue)
	page.move_child(story_dialogue, 1)
	if not restoring_audio and not clip.is_empty():
		voice.speak(clip)


func story_continue(action: Callable, text := "继续") -> void:
	next_button = button(text, STORY_NEXT_BOUNDS, action, true)
	next_button.grab_focus()


func story_hotspot(bounds: Rect2, action: Callable, tip: String) -> void:
	var area := Button.new()
	area.position = bounds.position
	area.size = bounds.size
	area.focus_mode = Control.FOCUS_NONE
	area.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	area.tooltip_text = tip
	for style in ["normal", "hover", "pressed", "focus"]:
		area.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	area.pressed.connect(action)
	page.add_child(area)


func show_gallery(play_broadcast := true) -> void:
	set_stage("gallery")
	late_panel(Rect2(60, 45, 265, 66))
	story_label("优畜展厅", Rect2(86, 51, 218, 51), 30, GOLD)
	no031_button = button("No.031 玻璃柜", Rect2(481, 20, 230, 44), inspect_gallery.bind("cabinet"))
	guarantee_button = button("同棚担保档案", Rect2(731, 20, 230, 44), inspect_gallery.bind("guarantee"))
	no031_button.disabled = "cabinet" in gallery_read
	guarantee_button.disabled = "guarantee" in gallery_read
	next_button = button("进入复检室", STORY_NEXT_BOUNDS, enter_review, true)
	next_button.disabled = gallery_read.size() < 2
	if not no031_button.disabled:
		story_hotspot(Rect2(927, 111, 311, 383), inspect_gallery.bind("cabinet"), "查看 No.031 玻璃柜")
	if not next_button.disabled:
		story_hotspot(Rect2(671, 297, 90, 143), enter_review, "进入复检室")
	if play_broadcast and gallery_read.is_empty():
		voice.speak("archive_complete")
	refresh_gallery_dialogue()
	if not next_button.disabled:
		next_button.grab_focus()


func refresh_gallery_dialogue() -> void:
	if stage != "gallery":
		return
	if gallery_read.size() == Story.GALLERY_CLUES.size():
		show_story_line("山羊广播", Story.GALLERY_ALERT)
	elif voice.playing:
		show_story_line("山羊广播", ARCHIVE_BROADCAST)
	else:
		show_story_line("林默", "……这就是暖棚？")


func inspect_gallery(key: String) -> void:
	if stage == "gallery" and key not in gallery_read and Story.GALLERY_CLUES.has(key):
		show_gallery_clue(key)


func show_gallery_clue(key: String) -> void:
	set_stage("gallery_clue")
	gallery_clue = key
	var clue: Array = Story.GALLERY_CLUES[key]
	if key == "cabinet" and not restoring_audio:
		state.soundtrack.start("review", true, 1.5)
	late_panel(Rect2(65, 30, 805, 102))
	story_label(clue[0], Rect2(92, 37, 739, 43), 27, GOLD)
	story_label(clue[1], Rect2(92, 82, 739, 38), 20)
	show_story_line("林默", clue[2])
	story_continue(close_gallery_clue, "收起线索")


func close_gallery_clue() -> void:
	if stage != "gallery_clue":
		return
	if gallery_clue not in gallery_read:
		gallery_read.append(gallery_clue)
	gallery_clue = ""
	show_gallery(false)
	if not restoring_audio and gallery_read.size() == Story.GALLERY_CLUES.size():
		voice.speak("recall_warning")


func enter_review() -> void:
	if stage == "gallery" and gallery_read.size() == 2:
		review_intro_step = 0
		show_review_intro()


func show_review_intro() -> void:
	set_stage("review_intro")
	late_panel(Rect2(65, 30, 537, 102))
	story_label("复检室", Rect2(92, 37, 470, 43), 27, GOLD)
	story_label("桶底　No.001—No.031 已标准化", Rect2(92, 82, 470, 38), 20)
	var line: Array = Story.REVIEW_OPENING[review_intro_step]
	show_story_line(line[0], line[1], ["aze_30", "", "review_intro"][review_intro_step])
	story_continue(advance_review_intro)


func advance_review_intro() -> void:
	review_intro_step += 1
	if review_intro_step == Story.REVIEW_OPENING.size():
		show_review()
	else:
		show_review_intro()


func show_review() -> void:
	set_stage("review")
	late_panel(Rect2(65, 438, 1000, 250))
	story_label("复检室", Rect2(98, 456, 925, 43), 31, GOLD)
	for index in Story.QUESTIONS.size():
		var text: String = Story.QUESTIONS[index][0]
		var read := index in review_read
		var item := button(("已读　" if read else "") + text, Rect2(98, 510 + index * 52, 925, 44), ask_question.bind(index))
		item.disabled = read
		question_buttons.append(item)
	for item in question_buttons:
		if not item.disabled:
			item.grab_focus()
			break


func ask_question(index: int) -> void:
	if stage != "review" or index in review_read or index not in range(Story.QUESTIONS.size()):
		return
	active_question = index
	answer_step = 0
	show_review_answer()


func show_review_answer() -> void:
	set_stage("review_answer")
	var question: Array = Story.QUESTIONS[active_question]
	late_panel(Rect2(65, 47, 780, 67))
	story_label(question[0], Rect2(92, 53, 726, 55), 26, GOLD)
	var speaker: String = question[1] if answer_step == 0 else "林默"
	var clip: String = ["review_score_answer", "review_archive_answer", "aze_31"][active_question] if answer_step == 0 else ""
	show_story_line(speaker, question[2 + answer_step], clip)
	story_continue(advance_answer)


func advance_answer() -> void:
	if stage != "review_answer":
		return
	if answer_step == 0:
		answer_step = 1
		show_review_answer()
		return
	review_read.append(active_question)
	active_question = -1
	answer_step = 0
	if review_read.size() == Story.QUESTIONS.size():
		show_review_prompt()
	else:
		show_review()


func show_review_prompt() -> void:
	set_stage("review_prompt")
	show_story_line("山羊广播", Story.REVIEW_PROMPT, "review_choice")
	story_continue(show_review_choice)


func show_review_choice() -> void:
	set_stage("review_choice")
	state.soundtrack.stop(1.0)
	show_story_line("林默", "可是……那样的我，还是我吗？")
	confirm_button = button("确认复检", Rect2(655, 496, 251, 46), request_review_confirmation)
	reject_button = button("拒绝复检", Rect2(930, 496, 251, 46), reject_review)


func request_review_confirmation() -> void:
	if stage == "review_choice":
		show_review_confirmation()


func show_review_confirmation() -> void:
	set_stage("review_confirm")
	block(Rect2(0, 0, 1280, 720), "081013b6")
	late_panel(Rect2(299, 203, 682, 313))
	label("确定要确认复检吗？", Rect2(330, 236, 620, 64), 35, GOLD)
	label("确认后将启动标准化流程。", Rect2(330, 321, 620, 40), 22)
	cancel_button = button("返回选择", Rect2(371, 412, 220, 55), cancel_review_confirmation)
	confirm_button = button("确认复检", Rect2(689, 412, 220, 55), confirm_review)
	cancel_button.grab_focus()


func cancel_review_confirmation() -> void:
	if stage == "review_confirm":
		show_review_choice()


func confirm_review() -> void:
	if stage != "review_confirm":
		return
	show_archive_notice()


func show_archive_notice() -> void:
	set_stage("archive_notice")
	show_story_line("山羊广播", "复检确认，标准化流程启动。", "review_confirm")
	story_continue(finish_review_archive)


func finish_review_archive() -> void:
	show_archive(true, true)
	var flash := block(Rect2(0, 0, 1280, 720), "fff8ed")
	var fade := flash.create_tween()
	fade.tween_property(flash, "modulate:a", 0.0, 0.65)
	fade.tween_callback(flash.queue_free)


func reject_review() -> void:
	if stage == "review_choice":
		refusal_reply = false
		show_refusal(0)


func show_refusal(step: int) -> void:
	set_stage("refusal")
	refusal_step = step
	art.refusal_step = step
	if step == 0:
		play_late_ambience(REVIEW_HUM)
	else:
		late_ambience.stop()
	match step:
		0:
			Props.put(page, "score_slip", Rect2(535, 190, 105, 150))
			Props.put(page, "bell", Rect2(651, 245, 94, 94))
			late_panel(Rect2(65, 42, 815, 72))
			var note := "林默撕掉评分单。" if refusal_reply else "主机　等待校准 / 复检未确认 / 归档不可完成"
			story_label(note, Rect2(92, 50, 751, 53), 22, GOLD)
			if refusal_reply:
				show_story_line("林默", "我的奶只有59分。但就算是59分，我也配得上吃草。")
			else:
				show_story_line("山羊广播", Story.REFUSAL_ALERT, "review_refusal")
		1:
			var sheet := preload("res://assets/ending/art_watch_no001_sheet.png")
			for index in [1, 2]:
				var frame := AtlasTexture.new()
				frame.atlas = sheet
				frame.region = Rect2(index * 724, 0, 724, 724)
				var image := TextureRect.new()
				image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				image.texture = frame
				image.position = Vector2(512 + 321 * (index - 1), 143)
				image.size = Vector2(298, 298)
				image.mouse_filter = MOUSE_FILTER_IGNORE
				page.add_child(image)
			late_panel(Rect2(65, 30, 805, 102))
			story_label("主机停了。摔碎的怀表露出一张旧档案。", Rect2(92, 37, 739, 43), 22)
			story_label("No.001  /  59.00  /  已标准化  /  岗位：评委", Rect2(92, 82, 739, 38), 20, GOLD)
			show_story_line("林默", "原来，连你也曾经是59分。")
		2:
			late_panel(Rect2(65, 42, 815, 72))
			story_label("展柜红灯熄灭，阿泽重新呼吸。", Rect2(92, 50, 751, 53), 22, GOLD)
			if refusal_reply:
				show_story_line("林默", "我们回去吧。")
			else:
				show_story_line("阿泽", "……林默？", "aze_32")
	story_continue(advance_refusal)


func advance_refusal() -> void:
	if stage != "refusal":
		return
	if refusal_step in [0, 2] and not refusal_reply:
		refusal_reply = true
		show_refusal(refusal_step)
	elif refusal_step < 2:
		refusal_reply = false
		show_refusal(refusal_step + 1)
	else:
		show_rescued()


func show_rescued() -> void:
	set_stage("rescued")
	if not restoring_audio:
		state.soundtrack.start("dawn", false, 0.4)
	late_panel(Rect2(332, 461, 616, 242))
	label("晨光归途", Rect2(385, 479, 510, 49), 34, GOLD)
	label("阿泽递来一把没盖章的草。林默咬了一口。", Rect2(366, 533, 548, 40), 20)
	label(Story.ESCAPE_CAPTION, Rect2(351, 575, 578, 37), 20, GOLD)
	retry_button = button("重新开始本日定级", Rect2(394, 627, 283, 49), retry_exam)
	title_button = button("返回标题", Rect2(698, 627, 190, 49), show_title)

