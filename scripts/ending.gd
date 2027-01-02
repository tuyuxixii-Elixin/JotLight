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
const Echo = preload("res://scripts/ending_echo.gd")
const Bucket = preload("res://scripts/ending_bucket.gd")
const Bulletin = preload("res://scripts/farm_bulletin.gd")
const Report = preload("res://scripts/ending_report.gd")
const ActorStates = preload("res://scripts/actor_states.gd")
const Audio = preload("res://scripts/game_audio.gd")
const GOLD := "efd095"
const PAPER := "ede3c9"
const INK := "342e28"
const RUST := "923f2c"
const REVIEW_HUM := preload("res://assets/prologue/hum.ogg")
const WATCH_TICK := preload("res://assets/prologue/watch.ogg")
const BELL := Vector2(222, 439)
const SENSOR := Vector2(970, 334)
const ARCHIVE_BROADCAST := "卓越培养名录，归档完成。请勿触碰展品。"
const UV_MESSAGE := "编号059：已锁定复检队列。\n公示定级固定为59.00；\n阶段生产记录不参与\n最终定级。"
const UV_BOUNDS := Rect2(594, 308, 247, 112)
const LAMP_BOUNDS := Rect2(873, 254, 148, 92)
const LAMP_BUTTON := Rect2(866, 360, 162, 46)
const REVIEW_SLIP := Rect2(505, 188, 107, 314) # 对齐复检室墙上的挂钩。
const SCORE_HEADER := preload("res://assets/ui/relic/green.png")
const SCORE_TICKET := preload("res://assets/ui/relic/tag.png")
const SAVE_LABELS := {
	"final": "最终定级", "papers": "核对评分单", "revealed": "评分单密信",
	"bell": "阿泽的铃铛", "recall": "复检广播", "gate": "终审门禁",
	"pass": "终审门禁", "echo": "进入展厅", "black": "进入展厅",
	"end": "第一章 完", "failure": "考核失败", "archive": "标本档案",
	"gallery": "优畜展厅", "gallery_clue": "展厅调查",
	"review_bucket": "复检室 · 木桶", "review_etching": "复检室 · 桶底刻痕",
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
var bell_button: Button
var door_button: Button
var handheld: TextureRect
var lamp_beam: LampBeam
var lamp_rail: NinePatchRect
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
var paused_story := false
var line_dismissed := false
var line_action: Callable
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
	const LENS := LAMP_BOUNDS.position + Vector2(31, 47)
	var spot := LENS

	func aim_at(point: Vector2) -> void:
		spot = point
		show()
		queue_redraw()

	func _draw() -> void:
		# 灯筒留在灯座，只有光束扫过纸面，避免挡住显出的字和开关。
		var side := LENS.direction_to(spot).orthogonal()
		if spot.distance_to(LENS) > 20:
			var cone := PackedVector2Array([LENS + 14 * side, spot + Strip.RADIUS * side,
					spot - Strip.RADIUS * side, LENS - 14 * side])
			var start := Color("dcc2ff68")
			var end := Color("b68aff18")
			draw_polygon(cone, PackedColorArray([start, end, end, start]))
		for ring in range(16, 0, -1):
			draw_circle(spot, Strip.RADIUS * ring / 16.0, Color("ac82ff09"), true, -1, true)
		draw_circle(spot, Strip.RADIUS, Color("ecdfff9b"), false, 1.5, true)
		draw_set_transform(LENS, 0.04, Vector2(0.66, 1))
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
		"paused_story": paused_story, "line_dismissed": line_dismissed,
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
		"review_etching": show_review_etching()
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
	if data.get("voice") is Dictionary and stage not in ["pass", "echo"]:
		voice.restore_playback(data.voice)
		refresh_gallery_dialogue()
	if stage in ["gallery", "gallery_clue", "review_bucket", "review_etching", "review_intro", "review", "review_answer", "review_prompt"] and (
			"cabinet" in gallery_read or (stage == "gallery_clue" and gallery_clue == "cabinet")):
		state.soundtrack.start("review", true, 0.4)
	# 立即定位动画、字幕和门缝，不额外推进时钟或重播转场音效。
	_process(0.0)
	if data.get("line_dismissed", false) and stage in ["papers", "gate", "gallery", "review_choice"]:
		dismiss_line()
	elif data.get("paused_story", false) and story_dialogue and story_dialogue.visible:
		set_story_paused(true)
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
	if stage == "papers":
		put_lamp_down()


func center_stage():
	page.position = ((size - page.size) * 0.5).round()


func set_stage(key: String):
	if paused_story:
		set_story_paused(false)
	if key not in ["title", "gallery", "gallery_clue", "review_bucket", "review_etching", "review_intro", "review", "review_answer", "review_prompt", "review_choice"]:
		state.soundtrack.stop()
	voice.stop()
	if key in ["gallery", "gallery_clue", "review_bucket", "review_etching", "review_intro", "review", "review_answer", "review_prompt", "review_choice", "review_confirm", "archive_notice"]:
		play_late_ambience(REVIEW_HUM)
	elif key not in ["refusal", "archive"]:
		late_ambience.stop()
	stage = key
	elapsed = 0.0
	line_dismissed = false
	line_action = Callable()
	bell_button = null
	door_button = null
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
	art.bell_home = BELL
	page.add_child(art)
	if key in ["gallery", "gallery_clue"] or (key == "refusal" and refusal_step == 2):
		location_plate("优畜展厅")
	elif key.begins_with("review"):
		location_plate("复检室")


func location_plate(title: String) -> void:
	var plate := Bulletin.location_plate(title)
	plate.position = Vector2(18, 14)
	page.add_child(plate)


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
	var menu := preload("res://scripts/main_menu.gd").new()
	menu.name = "MainMenu"
	menu.preview = preview
	page.add_child(menu)
	if preview:
		label("编辑器试玩",Rect2(283,566,280,38),16,"94b2ae")
		button("终审门禁",Rect2(158,610,166,48),show_final_rating)
		button("标本结局",Rect2(340,610,166,48),show_archive)
		button("后半场试玩",Rect2(522,610,166,48),preview_story)


func summary(x: int,y: int,width: int):
	var line := "成功交付 %d 单    /    超时 %d 单    /    皮质醇 %d" % [delivered, failed, state.cortisol]
	label(line, Rect2(x,y,width,32),18, INK if stage == "final" else "b2c6bd")
	if state.tile_clue:
		label("已找到砖下纸条",Rect2(x,y+43,width,26),16,GOLD)


func score_stamp(sheet: Texture2D, center_y: float, width: float) -> void:
	var stamp := TextureRect.new()
	stamp.texture = sheet
	stamp.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.mouse_filter = MOUSE_FILTER_IGNORE
	stamp.size = Vector2(width, width / sheet.get_size().aspect())
	stamp.position = Vector2(640, center_y) - stamp.size * 0.5
	page.add_child(stamp)


func show_final_rating():
	set_stage("final")
	score_stamp(SCORE_HEADER, 81, 435)
	score_stamp(SCORE_TICKET, 461, 500)
	label("丰饶牧场　·　本日定级　059", Rect2(300, 57, 680, 48), 21, GOLD)
	dial_title = label("累计预估定级", Rect2(300, 125, 680, 46), 29, "c4e3ce")
	# 表盘内窗中心为 (640, 300)，数字笔画中心比行框中心低约 4 像素。
	dial = label("%.2f" % float(state.estimated_score), Rect2(440, 224, 400, 145), 76, "ace3b5")
	dial.add_theme_font_override("font", UI.DOT_MATRIX_FONT)
	summary(300, 445, 680)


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
		part.position = Vector2(582, section[2])
		part.size = Vector2(271, section[3])
		part.mouse_filter = MOUSE_FILTER_IGNORE
		page.add_child(part)


func show_papers():
	set_stage("papers")
	if not restoring_audio:
		Audio.effect(self, "01_paper_flip")
	Props.put(page, "note_book_front", Rect2(246, 39, 326, 452))
	add_receipt()
	label("阿泽的手抄记录", Rect2(246, 505, 326, 30), 20, GOLD)
	label("今天的评分单", Rect2(582, 505, 271, 30), 20, GOLD)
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
	lamp_rail = late_panel(Rect2(858, 203, 178, 217))
	lamp = button("紫光灯 · 关", LAMP_BUTTON, toggle_lamp)
	lamp.tooltip_text = "开关紫光灯（L）"
	lamp_hint = label("照出评分单隐墨", Rect2(863, 211, 168, 39), 18, "dfc8fb")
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
		lamp_hint.text = "照出评分单隐墨"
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


# 灯可从架上直接拖向纸面，也可先点亮，再按住纸面扫。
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
				lamp_beam.aim_at(point)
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
			lamp_beam.aim_at(point)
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
	story_continue(show_bell)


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
	bell_button = story_hotspot(Rect2(BELL - Vector2(74, 74), Vector2(148, 148)), unlock, "轻触铃铛")
	show_story_line("林默", "我没往复检室走。阿泽的铃铛，能打开这扇门吗？")


func _input(event: InputEvent):
	if stage in ["", "title"] or state.menu_blocks_input(event):
		return
	if story_dialogue and story_dialogue.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_P: toggle_pause()
				KEY_SPACE: advance_story()
				_: return
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			skip_story()
			get_viewport().set_input_as_handled()
			return
	if stage == "papers" and not paused_story and event is InputEventMouse:
		var point: Vector2 = page.get_global_transform_with_canvas().affine_inverse() * event.position
		move_lamp(event, point)


func unlock(play_sound := true):
	if stage != "gate":
		return
	dismiss_line()
	stage = "pass"
	bell_button.disabled = true
	# 把展柜、铭牌和阿泽一起投到门洞里，镜头穿过门时保持同一构图。
	var view := SubViewport.new()
	view.name = "BeyondGate"
	view.size = Vector2i(page.size)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	art.add_child(view)
	var beyond := Art.new()
	beyond.size = page.size
	beyond.mode = "gallery"
	view.add_child(beyond)
	display_aze(beyond)
	place_dossier(beyond)
	art.beyond_gate = view.get_texture()
	mouse_default_cursor_shape = CURSOR_ARROW
	elapsed = 0
	art.bell = BELL
	art.unlocked = true
	art.queue_redraw()
	if play_sound:
		Audio.effect(self, "12_bell", -12.0)
		Audio.effect(self, "12_access")
		Audio.effect(self, "12_gate", -13.0)


# 旧存档仍识别 echo。门扇转动和推镜连续进行，不插入额外对白。
func show_echo(_play_sound := true):
	stage = "echo"
	elapsed = 0.0


func _process(delta: float):
	if paused_story:
		return
	elapsed += delta
	match stage:
		"final":
			if elapsed >= 1.0 and not story_dialogue:
				publish_rating()
			if elapsed >= rating_hold():
				show_papers()
		"papers":
			if paper_step == 0 and elapsed >= first_paper_hold():
				second_paper_line()
		"bell":
			if elapsed >= 1.9:
				show_recall()
		"recall":
			if elapsed >= recall_broadcast_hold() and story_dialogue.speaker_name == "山羊广播":
				show_story_line("林默", "……阿泽。", "linmo_19")
			if elapsed >= recall_hold():
				show_gate()
		"pass":
			art.opening = smoothstep(0.11, 1.15, elapsed)
			if elapsed >= 1.15:
				show_echo()
		"echo":
			art.entry_progress = smoothstep(0.0, 1.15, elapsed)
			if elapsed >= 1.15:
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
	UI.image(page, "title", Rect2(371, 55, 538, 186))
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


func preview_story() -> void:
	state.soundtrack.stop()
	state.begin_exam(false, true, true)
	state.record_result(73, 15)
	show_gallery()


func late_panel(bounds: Rect2) -> NinePatchRect:
	# 同一块漆板按四角切片保留铜铆钉，扩展中央木纹。
	var panel := NinePatchRect.new()
	panel.texture = Bulletin.LOCATION
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.patch_margin_left = 110
	panel.patch_margin_right = 110
	panel.patch_margin_top = 104
	panel.patch_margin_bottom = 104
	panel.position = bounds.position
	panel.scale = Vector2.ONE * (0.23 if bounds.size.x < 200.0 else 0.35)
	panel.size = bounds.size / panel.scale
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(panel)
	return panel


func show_story_line(speaker: String, words: String, clip := "", show_actor := false) -> void:
	if story_dialogue:
		page.remove_child(story_dialogue)
		story_dialogue.queue_free()
	line_dismissed = false
	story_dialogue = EndingDialogue.new(speaker, words, show_actor)
	story_dialogue.process_mode = Node.PROCESS_MODE_PAUSABLE
	page.add_child(story_dialogue)
	dialogue = story_dialogue.box
	caption = dialogue.words
	if show_actor and speaker == "阿泽的旧声":
		Echo.new().attach(story_dialogue.portrait, art, state.reduce_flashes)
	if not restoring_audio and not clip.is_empty():
		voice.speak(clip)
	match stage:
		"final": story_continue(show_papers)
		"papers": story_continue(second_paper_line if paper_step == 0 else dismiss_line)
		"bell": story_continue(show_recall)
		"recall": story_continue(recall_response if speaker == "山羊广播" else show_gate)
		"gate", "review_choice": story_continue(dismiss_line)
		"gallery": story_continue(gallery_response if words == ARCHIVE_BROADCAST else dismiss_line)


func second_paper_line() -> void:
	paper_step = 1
	elapsed = maxf(elapsed, first_paper_hold())
	show_story_line("林默", "连小数点后面两位都没动过？", "linmo_17")


func recall_response() -> void:
	elapsed = recall_broadcast_hold()
	show_story_line("林默", "……阿泽。", "linmo_19")


func gallery_response() -> void:
	voice.stop()
	refresh_gallery_dialogue()


func story_continue(action: Callable) -> void:
	line_action = action
	var skip := skip_story if has_more_lines() else Callable()
	story_dialogue.bind_controls(advance_story, skip, toggle_pause, paused_story)
	next_button = dialogue.next_button


# 只在本段还有后文时启用跳过。单句线索、答复末句、确认页保留原位灰键。
func has_more_lines() -> bool:
	match stage:
		"papers": return paper_step == 0
		"revealed", "bell", "review_etching": return true
		"recall": return story_dialogue.speaker_name == "山羊广播"
		"gallery": return story_dialogue.words == ARCHIVE_BROADCAST
		"review_intro": return review_intro_step + 1 < Story.REVIEW_OPENING.size()
		"review_answer": return answer_step == 0
		"refusal": return refusal_step < 2 or not refusal_reply
	return false


func toggle_pause() -> void:
	set_story_paused(not paused_story)


func set_story_paused(value: bool) -> void:
	paused_story = value
	if value and stage == "papers":
		put_lamp_down()
	page.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	story_dialogue.portrait.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	dialogue.set_paused(value)
	state.soundtrack.dialogue_paused = value
	for player: AudioStreamPlayer in find_children("*", "AudioStreamPlayer", true, false):
		player.stream_paused = value or get_tree().paused


func dismiss_line() -> void:
	voice.stop()
	line_dismissed = true
	if story_dialogue:
		story_dialogue.hide()
	if stage == "papers":
		paper_step = 1


func advance_story() -> void:
	if paused_story:
		set_story_paused(false)
	if line_action.is_valid():
		line_action.call()


func skip_story() -> void:
	if not has_more_lines():
		return
	if paused_story:
		set_story_paused(false)
	# 只跳剧情，保留所有调查、提问和选择。仅已点开的线索或问题记为已读。
	match stage:
		"papers", "gallery": dismiss_line()
		"revealed", "bell", "recall": show_gate()
		"review_etching", "review_intro": show_review()
		"review_answer":
			answer_step = 1
			advance_answer()
		"refusal": show_rescued()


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


func cabinet_number(room: Control) -> void:
	var plate := label("No.031", Rect2(1001, 522, 98, 38), 19, INK, HORIZONTAL_ALIGNMENT_CENTER, room)
	plate.pivot_offset = plate.size * 0.5
	plate.rotation_degrees = 3.8


func display_aze(room: Control = art) -> void:
	# 封存的阿泽是场景物件，与对话立绘分开。获救后柜中只留下铭牌。
	cabinet_number(room)
	var portrait := TextureRect.new()
	portrait.name = "AzeCabinet"
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.texture = ActorStates.specimen("阿泽")
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var height := 278.0
	portrait.size = Vector2(height * portrait.texture.get_size().aspect(), height)
	portrait.position = Art.CABINET_FOOT - Vector2(portrait.size.x * 0.5, height)
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	room.add_child(portrait)
	portrait.modulate = Color("cbdfe1")
	# 柜体画稿里已经有反光，只让人物隔着玻璃，避免再盖一层方形雾片。
	var pane := block(Art.PANE, "b2e5f600", room)
	if stage == "gallery_clue" and not restoring_audio and not state.reduce_flashes:
		var glint := pane.create_tween()
		glint.tween_property(pane, "color:a", 0.08, 0.23)
		glint.tween_property(pane, "color:a", 0.0, 0.7)


func place_dossier(room: Control) -> Rect2:
	var dossier := UI.image(room, "result_clipboard", Rect2(843, 353, 107, 149))
	label("同棚担保\n档案卡", Rect2(854, 396, 85, 67), 16, INK, HORIZONTAL_ALIGNMENT_CENTER, room)
	return dossier.get_rect()


func show_gallery(play_broadcast := true) -> void:
	set_stage("gallery")
	display_aze()
	no031_button = story_hotspot(Art.PANE, inspect_gallery.bind("cabinet"), "查看 No.031 玻璃柜")
	guarantee_button = story_hotspot(place_dossier(art), inspect_gallery.bind("guarantee"), "翻阅同棚担保档案")
	door_button = story_hotspot(Rect2(696, 289, 65, 130), enter_review, "进入复检室")
	no031_button.disabled = "cabinet" in gallery_read
	guarantee_button.disabled = "guarantee" in gallery_read
	door_button.disabled = gallery_read.size() < Story.GALLERY_CLUES.size()
	for item: Button in [no031_button, guarantee_button, door_button]:
		if item.disabled:
			item.hide()
		else:
			art.markers.append(item.get_rect())
			# 实物上方发亮的菱钉与实物共用同一处点击区域。
			item.position.y -= 40.0
			item.size.y += 40.0
			if item == no031_button:
				item.size.y += 80.0
	if play_broadcast and gallery_read.is_empty():
		voice.speak("archive_complete")
	refresh_gallery_dialogue()


func refresh_gallery_dialogue() -> void:
	if stage != "gallery" or line_dismissed:
		return
	if gallery_read.size() == Story.GALLERY_CLUES.size():
		show_story_line("山羊广播", Story.GALLERY_ALERT)
	elif voice.playing:
		show_story_line("山羊广播", ARCHIVE_BROADCAST)
	elif gallery_read.is_empty():
		show_story_line("林默", "……这就是暖棚？")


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
	page.add_child(Report.new(clue[0], clue[1]))
	show_story_line("林默", clue[2])
	story_continue(close_gallery_clue)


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
	var barrel := Bucket.new(state.reduce_flashes)
	barrel.pressed.connect(show_review_etching)
	page.add_child(barrel)
	if not restoring_audio:
		Audio.effect(art, "12_bell", -22.0)


func show_review_etching() -> void:
	set_stage("review_etching")
	page.add_child(Report.new("No.001—No.031", "已标准化", true))
	show_story_line("林默", "桶底刻着一排编号……最后一个，是阿泽。")
	story_continue(show_review_intro)


func show_review_intro() -> void:
	set_stage("review_intro")
	if review_intro_step == 0 and not restoring_audio:
		var echo := Audio.effect(art, "11_breath", -18.0)
		echo.pitch_scale = 0.8
	var line: Array = Story.REVIEW_OPENING[review_intro_step]
	show_story_line(line[0], line[1], ["aze_30", "", "review_intro"][review_intro_step], review_intro_step < 2)
	story_continue(advance_review_intro)


func advance_review_intro() -> void:
	review_intro_step += 1
	if review_intro_step == Story.REVIEW_OPENING.size():
		show_review()
	else:
		show_review_intro()


func show_review() -> void:
	set_stage("review")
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
	var speaker: String = question[1] if answer_step == 0 else "林默"
	var clip: String = ["review_score_answer", "review_archive_answer", "aze_31"][active_question] if answer_step == 0 else ""
	show_story_line(speaker, question[2 + answer_step], clip, active_question == 2)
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
	confirm_button = button("确认复检", Rect2(377, 500, 251, 46), request_review_confirmation)
	confirm_button.self_modulate = Color("ffaaa2")
	story_hotspot(Rect2(1134, 282, 89, 107), request_review_confirmation, "确认复检")
	reject_button = button("拒绝复检", Rect2(652, 500, 251, 46), reject_review)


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
	refusal_step = step
	set_stage("refusal")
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
				image.position = Vector2(330.5 + 321 * (index - 1), 143)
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
			cabinet_number(art)
			if refusal_reply:
				show_story_line("林默", "我们回去吧。", "", true)
			else:
				show_story_line("阿泽", "……林默？", "aze_32", true)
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

