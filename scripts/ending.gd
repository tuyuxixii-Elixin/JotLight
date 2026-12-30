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
const ActorStates = preload("res://scripts/actor_states.gd")
const Audio = preload("res://scripts/game_audio.gd")
const GOLD := "efd095"
const PAPER := "ede3c9"
const INK := "342e28"
const RUST := "923f2c"
const REVIEW_HUM := preload("res://assets/prologue/hum.ogg")
const WATCH_TICK := preload("res://assets/prologue/watch.ogg")
const STORY_NEXT_BOUNDS := Rect2(1007, 20, 183, 44)
const BELL := Vector2(222, 439)
const SENSOR := Vector2(970, 334)
const ARCHIVE_BROADCAST := "卓越培养名录，归档完成。请勿触碰展品。"
const UV_MESSAGE := "编号059：已锁定复检队列。\n公示定级固定为59.00；\n阶段生产记录不参与\n最终定级。"
const UV_BOUNDS := Rect2(826, 308, 247, 112)
const LAMP_BOUNDS := Rect2(1105, 254, 148, 92)
const LAMP_BUTTON := Rect2(1098, 360, 162, 46)
const LAMP_GRIP := Vector2(18, -43)
const REVIEW_SLIP := Rect2(505, 188, 107, 314) # 对齐复检室墙上的挂钩。
const SAVE_LABELS := {
	"final": "最终定级", "papers": "核对评分单", "revealed": "评分单密信",
	"bell": "阿泽的铃铛", "recall": "复检广播", "gate": "终审门禁",
	"pass": "终审通道", "echo": "通道回声", "black": "通道回声",
	"end": "第一章 完", "failure": "考核失败", "archive": "标本档案",
	"gallery": "优畜展厅", "gallery_clue": "展厅调查",
	"review_bucket": "复检室 · 木桶",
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
var dial_title: Label
var gate_title: Label
var handheld: TextureRect
var lamp_beam: Control
var lamp_rail: Panel
var lamp_hint: Label
var lamp_start := Vector2.ZERO
var lamp_moved := false
var lamp_was_on := false
var lamp_on: bool:
	get:
		return stage == "papers" and is_instance_valid(strip) and strip.visible
var paper_step := 0
var caption: Label
var dialogue: DialogueView
var story_dialogue: EndingDialogue
var restoring_audio := false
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


class LampBeam extends Control:
	func _draw() -> void:
		# 光斑跟随鼠标，灯筒位于光斑右侧，不用断在半空的手部贴图。
		for ring in range(16, 0, -1):
			draw_circle(-LAMP_GRIP, Strip.RADIUS * ring / 16.0, Color("ac82ff0b"), true, -1, true)
		Props.paint(self, "uvlamp", Rect2(0, 0, 155, 97))
		draw_set_transform(Vector2(33, 49), 0.04, Vector2(0.66, 1))
		draw_circle(Vector2.ZERO, 31, Color("a487f287"), true, -1, true)
		draw_circle(Vector2.ZERO, 26, Color("eddef9ae"), false, 2, true)
		draw_set_transform(Vector2.ZERO)


func _ready():
	if get_tree().current_scene == self:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cue)
	add_child(voice)
	voice.finished.connect(refresh_gallery_dialogue)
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
		show_title(state.menu.jump != null and scene_file_path == "res://scenes/ending.tscn")
		return
	if state.cortisol >= state.CORTISOL_LIMIT:
		show_archive_notice(false)
	elif state.is_exam_failed():
		show_failure()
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
	restoring_audio = not data.get("review_jump", false)
	delivered = int(data.get("delivered", 0))
	failed = int(data.get("failed", 0))
	rhythm_mode = bool(data.get("rhythm", true))
	restore_story_progress(data)
	var saved_stage := str(data.get("stage", "title"))
	match saved_stage:
		"failure": show_failure()
		"archive": show_archive(true, archive_from_review)
		"final": show_final_rating()
		"papers", "revealed":
			show_papers()
			var marks := {}
			for cell in data.get("marks", []):
				marks[int(cell)] = true
			strip.prepare(UV_MESSAGE, marks, saved_stage == "revealed")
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
		"review_bucket": show_review_bucket()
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
		"archive_notice": show_archive_notice(archive_from_review)
		"refusal": show_refusal(refusal_step)
		"rescued": show_rescued()
		_: show_title()
	elapsed = maxf(0.0, float(data.get("elapsed", 0.0)))
	art.time = maxf(0.0, float(data.get("art_time", 0.0)))
	if data.get("voice") is Dictionary:
		voice.restore_playback(data.voice)
		refresh_gallery_dialogue()
	if stage in ["gallery", "gallery_clue", "review_bucket", "review_intro", "review", "review_answer", "review_prompt"] and (
			"cabinet" in gallery_read or (stage == "gallery_clue" and gallery_clue == "cabinet")):
		state.soundtrack.start("review", true, 0.4)
	# 立即定位动画、字幕和门缝，不额外推进时钟或重播转场音效。
	_process(0.0)
	restoring_audio = false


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
	if stage == "papers":
		put_lamp_down()


func center_stage():
	page.position = ((size - page.size) * 0.5).round()


func set_stage(key: String):
	if key not in ["title", "gallery", "gallery_clue", "review_bucket", "review_intro", "review", "review_answer", "review_prompt", "review_choice"]:
		state.soundtrack.stop()
	voice.stop()
	if key in ["gallery", "gallery_clue", "review_bucket", "review_intro", "review", "review_answer", "review_prompt", "review_choice", "review_confirm", "archive_notice"]:
		play_late_ambience(REVIEW_HUM)
	elif key not in ["refusal", "archive"]:
		late_ambience.stop()
	stage = key
	elapsed = 0.0
	dragging = false
	mouse_default_cursor_shape = CURSOR_ARROW
	dial = null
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
	art.reduce_flashes = state.reduce_flashes
	art.sensor = SENSOR
	art.bell_home = BELL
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
	UI.skin(b)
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
	var matte := ShaderMaterial.new()
	matte.shader = EndingDialogue.CUTOUT
	matte.set_shader_parameter("trim_haze",true)
	lead.material = matte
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
	label("丰 饶 牧 场      /      本 日 定 级      ·      0 5 9", Rect2(92, 66, 680, 48), 21, GOLD)
	dial_title = label("累计预估定级", Rect2(92, 125, 680, 46), 29, "c4e3ce")
	dial = label("%.2f" % float(state.estimated_score), Rect2(232, 230, 400, 145), 76, "ace3b5")
	dial.add_theme_font_override("font", UI.DOT_MATRIX_FONT)
	summary(92, 445, 680)


func publish_rating() -> void:
	dial_title.text = "最终定级"
	dial.text = "%.2f" % float(state.FINAL_SCORE)
	dial.add_theme_color_override("font_color", Color("ff947a"))
	if not restoring_audio:
		Audio.effect(self, "05_dial", -16.0)
	show_story_line("山羊广播", "编号059，最终定级：%s。" % dial.text, "new_059_5")


# 保留热敏单原始字形、撕口和条码，只压缩空白段，给显影区留出纸面。
func add_receipt() -> void:
	var slip: AtlasTexture = Props.get_art("score_slip")
	for section in [[0.0, 0.36, 20.0, 286.0], [0.36, 0.54, 306.0, 115.0], [0.90, 0.10, 421.0, 79.0]]:
		var frame := AtlasTexture.new()
		frame.atlas = slip.atlas
		var source := slip.region
		source.position.y += source.size.y * section[0]
		source.size.y *= section[1]
		frame.region = source
		frame.filter_clip = true
		var part := TextureRect.new()
		part.texture = frame
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		part.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		part.position = Vector2(814, section[2])
		part.size = Vector2(271, section[3])
		part.mouse_filter = MOUSE_FILTER_IGNORE
		page.add_child(part)


func show_papers():
	set_stage("papers")
	if not restoring_audio:
		Audio.effect(self, "01_paper_flip")
	Props.put(page, "note_book_front", Rect2(478, 39, 326, 452))
	add_receipt()
	label("阿泽的手抄记录", Rect2(478, 505, 326, 30), 20, GOLD)
	label("今天的评分单", Rect2(814, 505, 271, 30), 20, GOLD)
	paper_step = 0
	if state.estimated_score > state.FINAL_SCORE:
		show_story_line("林默", "怎么会……刚才明明不是这个分数。", "linmo_15")
	elif state.estimated_score == state.FINAL_SCORE:
		show_story_line("林默", "又是59.00……", "linmo_16")
	else:
		show_story_line("林默", "为什么连这次也一样？")
	strip = Strip.new()
	strip.position = UV_BOUNDS.position
	strip.size = UV_BOUNDS.size
	strip.clip_contents = true
	strip.prepare(UV_MESSAGE, {}, false)
	strip.revealed.connect(reveal)
	strip.progress.connect(update_lamp_progress)
	strip.hide()
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(strip)
	lamp_rail = late_panel(Rect2(1090, 203, 178, 217))
	lamp = button("紫光灯 · 关", LAMP_BUTTON, toggle_lamp)
	lamp.tooltip_text = "开关紫光灯（L）"
	lamp_hint = label("拖到评分单", Rect2(1095, 211, 168, 39), 18, "dfc8fb")
	handheld = Props.put(page, "uvlamp", LAMP_BOUNDS)
	lamp_beam = LampBeam.new()
	lamp_beam.mouse_filter = MOUSE_FILTER_IGNORE
	lamp_beam.hide()
	page.add_child(lamp_beam)


func first_paper_hold() -> float:
	if state.estimated_score < state.FINAL_SCORE:
		return 2.7
	var clip := "linmo_15" if state.estimated_score > state.FINAL_SCORE else "linmo_16"
	return maxf(2.0, voice.duration_for(clip) + 0.3)


func toggle_lamp() -> void:
	if stage != "papers":
		return
	strip.visible = not strip.visible
	if not restoring_audio:
		Audio.effect(self, "04_uv_on" if strip.visible else "04_uv_off")
	put_lamp_down()
	lamp.text = "紫光灯 · 开" if lamp_on else "紫光灯 · 关"
	update_lamp_progress(0)
	handheld.self_modulate = Color("e7ccff") if lamp_on else Color.WHITE


func update_lamp_progress(_coverage: int) -> void:
	if not lamp_on:
		lamp_hint.text = "拖到评分单"
	elif strip.marks.is_empty():
		lamp_hint.text = "按住扫过隐墨"
	else:
		var progress := floori(100.0 * strip.marks.size() / Strip.REVEAL_CELLS)
		lamp_hint.text = "显影  %d%%" % mini(progress, 100)


func enable_lamp() -> void:
	# 保留原试玩接口，旧调用同样是切换开关。
	toggle_lamp()


func put_lamp_down() -> void:
	strip.held = false
	strip.queue_redraw()
	lamp.show()
	handheld.show()
	lamp_beam.hide()
	mouse_default_cursor_shape = CURSOR_ARROW


# 灯可以从架上直接拖过纸面，也可以先点亮、再按住纸面扫。手柄在光斑右侧。
func move_lamp(event: InputEventMouse, point: Vector2) -> void:
	var over_lamp := LAMP_BOUNDS.has_point(point)
	var over_paper: bool = strip.visible and UV_BOUNDS.grow(20).has_point(point)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and (over_lamp or over_paper):
			lamp_was_on = lamp_on
			if not strip.visible:
				enable_lamp()
			lamp_start = point
			lamp_moved = false
			strip.held = true
			strip.cursor = point - strip.position
			if over_paper:
				handheld.hide()
				lamp_beam.position = point + LAMP_GRIP
				lamp_beam.show()
				strip.sweep(strip.cursor, strip.cursor)
		elif not event.pressed and strip.held:
			if over_lamp and lamp_was_on and not lamp_moved and LAMP_BOUNDS.has_point(lamp_start):
				toggle_lamp()
			else:
				put_lamp_down()
		else:
			return
	elif event is InputEventMouseMotion:
		if not strip.held:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if over_lamp else (CURSOR_CROSS if over_paper else CURSOR_ARROW)
			return
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			put_lamp_down()
			return
		lamp_moved = lamp_moved or lamp_start.distance_to(point) > 4
		if lamp_moved:
			handheld.hide()
			lamp_beam.position = point + LAMP_GRIP
			lamp_beam.show()
			var start: Vector2 = strip.cursor
			strip.cursor = point - strip.position
			strip.sweep(start, strip.cursor)
	else:
		return
	get_viewport().set_input_as_handled()


func reveal() -> void:
	stage = "revealed"
	put_lamp_down()
	lamp.hide()
	handheld.hide()
	lamp_hint.hide()
	lamp_rail.hide()
	if not restoring_audio:
		Audio.effect(self, "04_uv_off", -14.0)
	show_story_line("林默", "原来不管我做多少，它都只会给我59。它根本没想让我过60。", "linmo_18")
	story_continue(show_bell, "收起评分单")
	next_button.position = LAMP_BUTTON.position
	next_button.size = LAMP_BUTTON.size


func show_bell(play_sound := true):
	set_stage("bell")
	if play_sound:
		Audio.effect(self, "12_bell")
	show_story_line("林默", "阿泽的铃铛清响了一声，像在催我。")


func show_recall():
	stage = "recall"
	elapsed = 0
	show_story_line("山羊广播", "编号059，已列入复检队列。请于规定时间内前往复检室。", "new_059_6")


func rating_hold() -> float:
	return 1.0 + maxf(2.0, voice.duration_for("new_059_5")) + 2.0


func recall_hold() -> float:
	return recall_broadcast_hold() + maxf(2.1, voice.duration_for("linmo_19") + 0.3)


func recall_broadcast_hold() -> float:
	return maxf(3.1, voice.duration_for("new_059_6") + 0.2)


func show_gate():
	set_stage("gate")
	art.bell = BELL
	art.armed = true
	gate_title = label("点击铃铛，或拖至感应口", Rect2(325, 18, 630, 56), 25, GOLD)
	show_story_line("林默", "我没有往复检室去。")
	# 门禁提示与袖口均在画面左侧，人物稍向门中央靠，避免遮挡铃铛和感应口。
	story_dialogue.get_node("Portrait").position.x += 230.0


func _input(event: InputEvent):
	if stage not in ["papers", "gate"] or not event is InputEventMouse:
		return
	if state.menu_blocks_input(event):
		return
	var point: Vector2 = page.get_global_transform_with_canvas().affine_inverse() * event.position
	if stage == "papers":
		move_lamp(event, point)
		return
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
			var clicked_bell: bool = (point + grab_offset).distance_to(BELL) < 10
			if clicked_bell or near or art.bell.distance_to(SENSOR) <= 79:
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
	art.queue_redraw()
	gate_title.text = "S-001  ·  特邀终审  ·  准入"
	gate_title.add_theme_color_override("font_color", Color("bcf4b7"))
	if play_sound:
		Audio.effect(self, "12_bell", -12.0)
		Audio.effect(self, "12_access")
		Audio.effect(self, "12_gate", -13.0)
	caption.text = ""
	story_dialogue.hide()


func show_echo(play_sound := true):
	stage = "echo"
	elapsed = 0
	cue.volume_db = -8.0
	if play_sound:
		Audio.effect(self, "12_bell", -14.0)
	show_story_line("林默", "通道深处，传来一声一模一样的铃声。")


func _process(delta: float):
	elapsed += delta
	match stage:
		"final":
			if elapsed >= 1.0 and not story_dialogue:
				publish_rating()
			if elapsed >= rating_hold():
				show_papers()
		"papers":
			if paper_step == 0 and elapsed >= first_paper_hold():
				paper_step = 1
				show_story_line("林默", "连小数点后面两位都没动过？", "linmo_17")
		"bell":
			if elapsed >= 1.9:
				show_recall()
		"recall":
			if elapsed >= recall_broadcast_hold() and story_dialogue.speaker_name == "山羊广播":
				show_story_line("林默", "……阿泽。", "linmo_19")
			if elapsed >= recall_hold():
				show_gate()
		"gate":
			if elapsed >= 3.0:
				caption.text = ""
				story_dialogue.hide()
			if elapsed >= 8.0 and not dragging:
				var pulse := fmod(elapsed - 8,3.0)
				art.bell = BELL + Vector2(5*sin(pulse*33)*maxf(0,1-pulse),0)
		"pass":
			art.opening = smoothstep(1.0,3.2,elapsed)
			if elapsed >= 4.0:
				show_echo()
		"echo":
			if elapsed >= 2.6 and caption.text != "阿泽？":
				show_story_line("林默", "阿泽？", "linmo_20")
			# 镜头进门时脚步逐渐靠近；读档沿用 elapsed，不重播走过的步子。
			var footfall := floori((elapsed - 2.8) / 0.61)
			if footfall >= 0 and footfall < 4 and elapsed - delta < 2.8 + footfall * 0.61:
				Audio.effect(art, "06_step_%d" % (1 + footfall % 3), -20.0 + footfall)
			art.entry_progress = smoothstep(2.6, 5.1, elapsed)
			gate_title.modulate.a = 1.0 - art.entry_progress
			story_dialogue.modulate.a = 1.0 - smoothstep(4.3, 5.1, elapsed)
			if elapsed >= 5.1:
				cue.volume_db = 0
				show_gallery()
		"black":
			if elapsed >= 1.0:
				show_gallery()
		"archive_notice":
			if elapsed >= maxf(4.5, voice.duration_for("review_confirm") + 0.5):
				finish_review_archive()


func show_failure() -> void:
	# 新版未达最低交付量时在车间原关重试。旧存档中的失败页仍能正常显示。
	set_stage("failure")
	UI.image(page, "result_clipboard", Rect2(415, 35, 450, 638))
	label("丰 饶 牧 场   /   0 5 9", Rect2(469, 167, 342, 31), 17, "795438")
	UI.image(page, "icon_error", Rect2(602, 217, 76, 76))
	label("考核失败", Rect2(470, 305, 340, 55), 38, RUST)
	caption = label("有效交付量未达本轮最低要求。", Rect2(470, 373, 340, 40), 21, INK)
	retry_button = button("重新闯关", Rect2(523, 441, 234, 51), retry_exam, true)
	title_button = button("返回标题", Rect2(540, 504, 200, 51), show_title)
	retry_button.grab_focus()


func show_archive(play_music := true, from_review := false):
	set_stage("archive")
	archive_from_review = from_review
	state.specimen = true
	play_late_ambience(WATCH_TICK)
	label("丰 饶 牧 场    /    卓 越 培 养 名 录", Rect2(85, 95, 590, 50), 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	label("标本结局", Rect2(81, 163, 590, 91), 63, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
	archive_status = label("059（林默）— 归档 No.032 — 状态：已标准化", Rect2(85, 275, 620, 55), 22, "edb17c", HORIZONTAL_ALIGNMENT_LEFT)
	block(Rect2(85, 350, 550, 1), "8f7353")
	label("仪器再也测不出任何杂味了——\n你终于成了一头完美的优等畜。\n你的奶里再也没有泪了，因为你已经不会哭了。", Rect2(85, 369, 624, 146), 24, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
	end_buttons(85, 579)
	if play_music or not state.records.loading:
		state.soundtrack.start("archive", false, 0.65)


func show_end():
	set_stage("end")
	UI.image(page,"hoof_stamp",Rect2(575,61,130,130))
	UI.image(page, "title", Rect2(425, 177, 430, 89))
	label("第一章  完",Rect2(100,263,1080,36),25,GOLD)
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
	state.records.reviewing = false
	state.reset_run()
	get_tree().change_scene_to_file("res://scenes/prologue.tscn")

func preview_story() -> void:
	state.soundtrack.stop()
	state.begin_exam(false, true, true)
	state.record_result(73, 15)
	show_gallery()


func late_panel(bounds: Rect2) -> Panel:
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
	return panel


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
	dialogue = story_dialogue.get_node("Line")
	caption = dialogue.words
	if not restoring_audio and not clip.is_empty():
		voice.speak(clip)


func story_continue(action: Callable, text := "继续") -> void:
	next_button = button(text, STORY_NEXT_BOUNDS, action, true)
	next_button.grab_focus()


func story_hotspot(bounds: Rect2, action: Callable, tip: String) -> Button:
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
	return area


func display_aze(released := false) -> void:
	# 柜中与苏醒后的造型独立。脚始终落在柜底，封存时没有呼吸动作。
	var portrait := TextureRect.new()
	portrait.name = "AzeCabinet"
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.texture = ActorStates.living("阿泽") if released else ActorStates.specimen("阿泽")
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var height := 295.0
	portrait.size = Vector2(height * portrait.texture.get_size().aspect(), height)
	portrait.position = Vector2(1064 - portrait.size.x * 0.5, 475 - height)
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	art.add_child(portrait)
	if released:
		portrait.pivot_offset = Vector2(portrait.size.x * 0.5, height)
		var breathing := portrait.create_tween().set_loops()
		breathing.tween_property(portrait, "scale:y", 1.018, 1.3).set_trans(Tween.TRANS_SINE)
		breathing.tween_property(portrait, "scale:y", 1.0, 1.6).set_trans(Tween.TRANS_SINE)
		return
	portrait.modulate = Color("cbdfe1")
	var pane := block(Rect2(959, 171, 224, 299), "b2e5f61a", art)
	if stage == "gallery_clue" and not restoring_audio and not state.reduce_flashes:
		var glint := pane.create_tween()
		glint.tween_property(pane, "color:a", 0.24, 0.23)
		glint.tween_property(pane, "color:a", 0.1, 0.7)


func show_gallery(play_broadcast := true) -> void:
	set_stage("gallery")
	display_aze()
	label("No.031", Rect2(992, 518, 107, 39), 19, INK, HORIZONTAL_ALIGNMENT_CENTER, art)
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
	if not guarantee_button.disabled:
		var dossier := UI.image(art, "result_clipboard", Rect2(853, 399, 107, 149))
		label("同棚担保\n档案卡", Rect2(864, 442, 85, 67), 16, INK, HORIZONTAL_ALIGNMENT_CENTER, art)
		story_hotspot(dossier.get_rect(), inspect_gallery.bind("guarantee"), "翻阅同棚担保档案")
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
	elif gallery_read.is_empty():
		show_story_line("林默", "……这就是暖棚？")
	if story_dialogue and story_dialogue.speaker_name == "山羊广播":
		# 广播时给右侧主柜留出视线。
		story_dialogue.get_node("Portrait").position.x = 644.0


func inspect_gallery(key: String) -> void:
	if stage == "gallery" and key not in gallery_read and Story.GALLERY_CLUES.has(key):
		show_gallery_clue(key)


func show_gallery_clue(key: String) -> void:
	set_stage("gallery_clue")
	display_aze()
	gallery_clue = key
	var clue: Array = Story.GALLERY_CLUES[key]
	if key == "cabinet":
		if not restoring_audio:
			state.soundtrack.start("review", true, 1.5)
			Audio.effect(self, "12_bell", -20.0)
	elif not restoring_audio:
		Audio.effect(self, "01_paper_flip")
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
		show_review_bucket()


func show_review_bucket() -> void:
	set_stage("review_bucket")
	late_panel(Rect2(65, 37, 222, 66))
	story_label("复检室", Rect2(91, 44, 175, 50), 30, GOLD)
	label("确认复检", Rect2(1114, 387, 131, 36), 19, GOLD)
	var barrel := story_hotspot(Rect2(0, 382, 237, 301), show_review_intro, "查看桶底的刻字")
	barrel.name = "Bucket"
	story_continue(show_review_intro, "查看木桶")


func show_review_intro() -> void:
	set_stage("review_intro")
	if review_intro_step == 0 and not restoring_audio:
		var echo := Audio.effect(art, "11_breath", -18.0)
		echo.pitch_scale = 0.8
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
	late_panel(Rect2(65, 37, 222, 66))
	story_label("复检室", Rect2(91, 44, 175, 50), 30, GOLD)
	for index in Story.QUESTIONS.size():
		var text: String = Story.QUESTIONS[index][0]
		var read := index in review_read
		var item := button(("已读　" if read else "") + text, Rect2(305, 440 + index * 83, 670, 76), ask_question.bind(index))
		var styles := {"normal":"normal", "pressed":"selected", "hover":"hover", "disabled":"normal"}
		for key in styles:
			var skin := StyleBoxTexture.new()
			skin.texture = UI.tex("choice_" + styles[key])
			item.add_theme_stylebox_override(key, skin)
			item.add_theme_color_override("font_" + key + "_color", Color(PAPER if styles[key] == "selected" else INK))
		item.add_theme_color_override("font_color", Color(INK))
		item.add_theme_color_override("font_focus_color", Color(INK))
		if read:
			item.modulate = Color("9daacb")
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
	Props.put(page, "score_slip", REVIEW_SLIP)
	if not restoring_audio:
		Audio.effect(self, "01_paper_flip", -17.0)
	confirm_button = button("确认复检", Rect2(655, 496, 251, 46), request_review_confirmation)
	confirm_button.self_modulate = Color("ffaaa2")
	story_hotspot(Rect2(1134, 282, 89, 107), request_review_confirmation, "确认复检")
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


func show_archive_notice(from_review := true) -> void:
	set_stage("archive_notice")
	archive_from_review = from_review
	if from_review:
		show_story_line("山羊广播", "复检确认，标准化流程启动。", "review_confirm")
	else:
		if not restoring_audio:
			Audio.effect(self, "10_reset")
		show_story_line("山羊广播", "检测到校准度满值，编号059，进入标准化处理。")
	story_continue(finish_review_archive)


func finish_review_archive() -> void:
	show_archive(true, archive_from_review)
	var flash := block(Rect2(0, 0, 1280, 720), "fff8ed35" if state.reduce_flashes else "fff8ed")
	var fade := flash.create_tween()
	fade.tween_property(flash, "modulate:a", 0.0, 0.65)
	fade.tween_callback(flash.queue_free)


func reject_review() -> void:
	if stage == "review_choice":
		refusal_reply = false
		show_refusal(0)


func tear_receipt() -> void:
	var receipt: AtlasTexture = Props.get_art("score_slip")
	for half in 2:
		var part := AtlasTexture.new()
		part.atlas = receipt.atlas
		var area := receipt.region
		area.size.y *= 0.5
		area.position.y += half * area.size.y
		part.region = area
		part.filter_clip = true
		var scrap := TextureRect.new()
		scrap.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		scrap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scrap.texture = part
		scrap.size = Vector2(REVIEW_SLIP.size.y * receipt.get_size().aspect(), REVIEW_SLIP.size.y * 0.5)
		scrap.position = Vector2(REVIEW_SLIP.get_center().x - scrap.size.x * 0.5, REVIEW_SLIP.position.y + scrap.size.y * half)
		scrap.pivot_offset = Vector2(scrap.size.x * 0.5, 6.0) if half == 0 else scrap.size / 2
		scrap.mouse_filter = MOUSE_FILTER_IGNORE
		page.add_child(scrap)
		# 上半张仍扣在钩上，下半张翻落到机器前的地面。
		var landing := scrap.position if half == 0 else Vector2(692, 534) - scrap.pivot_offset
		var tilt := -5.0 if half == 0 else 83.0
		var resting_scale := Vector2.ONE if half == 0 else Vector2(0.48, 1.0)
		if restoring_audio:
			scrap.position = landing
			scrap.rotation_degrees = tilt
			scrap.scale = resting_scale
		else:
			var rip := scrap.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
			if half == 0:
				rip.tween_property(scrap, "rotation_degrees", -13.0, 0.18)
				rip.chain().tween_property(scrap, "rotation_degrees", tilt, 0.48)
			else:
				rip.tween_property(scrap, "position:x", landing.x, 0.69).set_ease(Tween.EASE_OUT)
				rip.tween_property(scrap, "position:y", landing.y, 0.69).set_ease(Tween.EASE_IN)
				rip.tween_property(scrap, "rotation_degrees", tilt, 0.69)
				rip.tween_property(scrap, "scale", resting_scale, 0.29).set_delay(0.4)
	if not restoring_audio:
		Audio.effect(self, "01_paper_take")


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
			var alert := label("等待校准  /  复检未确认\n归档不可完成", Rect2(696, 258, 230, 60), 18, "ff947a")
			if not state.reduce_flashes:
				var pulse := alert.create_tween().set_loops()
				pulse.tween_property(alert, "modulate:a", 0.37, 0.4)
				pulse.tween_property(alert, "modulate:a", 1.0, 0.4)
			if refusal_reply:
				tear_receipt()
				show_story_line("林默", "我的奶只有59分。但就算是59分，我也配得上吃草。")
				if not restoring_audio:
					Audio.effect(alert, "08_motor_loop", -16.0)
			else:
				Props.put(page, "score_slip", REVIEW_SLIP)
				show_story_line("山羊广播", Story.REFUSAL_ALERT, "review_refusal")
				story_dialogue.get_node("Portrait").position.x += 109
		1:
			var sheet := preload("res://assets/ending/art_watch_no001_sheet.png")
			if not restoring_audio:
				Audio.effect(self, "08_stop", -11.0)
				var impact: Tween = art.create_tween()
				impact.tween_interval(0.42)
				impact.tween_callback(func(): Audio.effect(self, "09_hit", -10.0))
			for index in [1, 2]:
				var frame := AtlasTexture.new()
				frame.atlas = sheet
				var intact: bool = index == 1 and not restoring_audio
				frame.region = Rect2(0 if intact else index * 724, 0, 724, 724)
				frame.filter_clip = true
				var image := TextureRect.new()
				image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				image.texture = frame
				image.position = Vector2(512 + 321 * (index - 1), 143)
				image.size = Vector2(298, 298)
				image.mouse_filter = MOUSE_FILTER_IGNORE
				page.add_child(image)
				if not restoring_audio:
					if index == 1:
						image.position.y -= 220.0
						var fall := image.create_tween()
						fall.tween_property(image, "position:y", 143.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
						fall.tween_callback(func(): frame.region = Rect2(724, 0, 724, 724))
					else:
						image.modulate.a = 0.0
						image.create_tween().tween_property(image, "modulate:a", 1.0, 0.6).set_delay(0.49)
			show_story_line("林默", "原来，连你也曾经是59分。")
		2:
			if not restoring_audio and not refusal_reply:
				Audio.effect(self, "05_unlock", -18.0)
				Audio.effect(self, "11_breath", -11.0)
			if refusal_reply:
				display_aze(true)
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
	state.soundtrack.start("dawn", false, 0.4)
	if not restoring_audio:
		Audio.effect(self, "02_straw", -17.0)
	late_panel(Rect2(376, 461, 528, 242))
	label("晨光归途", Rect2(385, 479, 510, 49), 34, GOLD)
	label("阿泽递来一把没盖章的草。林默咬了一口。", Rect2(366, 533, 548, 40), 20)
	label(Story.ESCAPE_CAPTION, Rect2(351, 575, 578, 37), 20, GOLD)
	retry_button = button("重新开始本日定级", Rect2(396, 627, 277, 49), retry_exam)
	title_button = button("返回标题", Rect2(694, 627, 190, 49), show_title)

