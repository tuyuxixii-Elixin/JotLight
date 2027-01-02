extends CanvasLayer

# 总控负责暂停、切关和移除本层。确认前不运行倒计时，也不触碰订单与成绩。
signal continued

const WorkshopPrint = preload("res://scripts/workshop_print.gd")
const UI = preload("res://scripts/game_ui.gd")
const GoatVoice = preload("res://scripts/goat_voice.gd")
const Cue = preload("res://scripts/cue.gd")
const ProductionStory = preload("res://scripts/production_story.gd")
const EndingDialogue = preload("res://scripts/ending_dialogue.gd")
const Audio = preload("res://scripts/game_audio.gd")
const Props = preload("res://scripts/props.gd")
const COUNTDOWN_SECONDS := 3
const GREEN := Color("204a3b")
const RED := Color("933323")
const INK := Color("3b291c")

var level := 1
var duration: int
var order_seconds: int
var order_total: int
var practice_completed := false
var is_result := false
var play_stage_notice := false
var completed_orders: int
var failed_orders: int
var score: int

var begin_button: Button
var next_button: Button
var confirmation_card: Control
var countdown_card: WorkshopPrint
var countdown_number: Label
var countdown_cue: Cue
var accepted := false
var result_media: Control
var result_paused := false
var result_voice: GoatVoice
var result_index := 0
var voice_time := 0.0
var required_orders: int
var violations: Dictionary = {}
var pressure: int
var lines: Array = []
var dialogue: EndingDialogue
var rule_paper: Control
var note: TextureRect
var passed := false


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	var shade := ColorRect.new()
	shade.color = Color("081615d4")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	confirmation_card = UI.image(shade, "result_clipboard", Rect2(0, 0, 488, 692))
	confirmation_card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	confirmation_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	if is_result:
		show_result()
	else:
		show_confirmation()


func line_of_text(words: String, top: int, height: int, size_px: int, tint := INK) -> Label:
	var label := Label.new()
	label.text = words
	confirmation_card.add_child(label)
	UI.ink(label, Rect2(62, top, 364, height), size_px)
	label.add_theme_color_override("font_color", tint)
	return label


func story_line(node_name: String, words: String, top: int, height: int, size_px: int, tint := INK) -> Label:
	var label := line_of_text(words, top, height, size_px, tint)
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = false
	return label


func action_button(node_name: String, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = words
	button.size = Vector2(268, 60)
	button.position = Vector2(110, 484)
	button.add_theme_font_size_override("font_size", 23)
	UI.skin(button)
	button.pressed.connect(action)
	confirmation_card.add_child(button)
	button.grab_focus()
	return button


func show_confirmation() -> void:
	var shade := confirmation_card.get_parent()
	confirmation_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	confirmation_card.position = Vector2(649, 1)
	var rule_script := "res://scripts/rule_paper.gd"
	if ResourceLoader.exists(rule_script):
		rule_paper = load(rule_script).place(shade, Rect2(143, 56, 435, 604), level)
	line_of_text("丰饶牧场   /   编号 059", 147, 34, 20, GREEN)
	line_of_text("第 %d 轮考核" % level, 188, 50, 34)
	line_of_text("有效交付至少 %d 单" % required_orders, 253, 41, 26, RED)
	line_of_text("限时 %d 秒   ·   最多同时 %d 单" % [duration, level], 298, 37, 20, GREEN)
	line_of_text("共 %d 单   ·   每单限时 %d 秒" % [order_total, order_seconds], 333, 33, 18)
	var equipment := [
		"原味、鸡蛋机开放，绿灯后 7 秒内取走。",
		"新增香蕉、巧克力机，绿灯后 3 秒内取走。",
		"红枣机开放，绿灯后 3 秒内取走。",
	]
	line_of_text(equipment[level - 1], 378, 34, 17)
	var hints := [
		"正式考核按 Q 丢弃，每瓶扣 3 分。",
		"绿色休息区空手休息满 5 秒扣 3 分。",
		"皮质醇 ≥60 暂停验收，空手休息可恢复。",
	]
	line_of_text(hints[level - 1], 418, 32, 17, RED)
	begin_button = action_button("BeginLevel", "确认并开始第 %d 轮" % level, start_countdown)
	line_of_text("倒数 3 秒后正式计时", 554, 34, 18, GREEN)
	if rule_paper == null:
		confirmation_card.position.x = 396


func show_result() -> void:
	# 结算时场景树本来就在暂停。音效和动画单独成组，停住时仍能操作下方的对话框。
	result_media = Control.new()
	var shade := confirmation_card.get_parent()
	shade.add_child(result_media)
	result_media.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirmation_card.reparent(result_media, false)
	passed = completed_orders >= required_orders
	var opening_score: int = get_node("/root/RunState").START_SCORE
	lines = ProductionStory.result_lines(level, score, opening_score, passed)
	result_index = clampi(result_index, 0, lines.size() - 1)
	result_voice = GoatVoice.new()
	result_media.add_child(result_voice)
	if play_stage_notice:
		Audio.effect(result_media, "01_paper_flip")
		if result_index == 0 and voice_time <= 0.0:
			Audio.effect(result_media, "12_access" if passed else "05_locked", -18.0)
	confirmation_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	confirmation_card.scale = Vector2(0.79, 0.79)
	confirmation_card.position = Vector2(640 - confirmation_card.size.x * confirmation_card.scale.x * 0.5, 1)
	var verdict := "第 %d 轮生产记录" % level if passed else ("考核失败" if level == 3 else "第 %d 轮未通过" % level)
	line_of_text(verdict, 145, 43, 28, GREEN if passed else RED)
	line_of_text("累计预估定级", 196, 32, 21, GREEN)
	var reading := Label.new()
	reading.name = "EstimatedScore"
	reading.text = "%.2f" % float(score)
	confirmation_card.add_child(reading)
	UI.number(reading, Rect2(62, 228, 364, 62), 52)
	if level == 2 and play_stage_notice and not get_node("/root/RunState").get("reduce_flashes"):
		var blink := reading.create_tween()
		blink.tween_property(reading, "modulate:a", 0.52, 0.12)
		blink.tween_property(reading, "modulate:a", 1.0, 0.20)
	line_of_text("有效交付  %d / %d   ·   皮质醇  %d" % [completed_orders, required_orders, pressure], 297, 35, 21, GREEN)
	line_of_text("超时 %d    错单 %d    过载 %d" % [failed_orders, violations.get("wrong", 0), violations.get("overload", 0)], 333, 32, 19)
	line_of_text("丢弃 %d    非生产行为 %d" % [violations.get("discard", 0), violations.get("rest", 0)], 364, 30, 18)
	var assessment := ["生产表现良好，请继续保持。", "检测到产出波动，请加强自我管理。", "三轮生产记录已归档。"][level-1] as String
	if not passed:
		assessment = "还差 %d 单，重新考核只重置本轮。" % (required_orders - completed_orders)
	story_line("ResultNotice", assessment, 401, 33, 19, GREEN if passed else RED)
	if level == 2 and passed:
		story_line("PhaseRecord", "阶段数据不得用于正式定级", 440, 29, 17, RED)
		story_line("Calibration", "最终校准    待执行", 470, 29, 17, RED)
	make_stamp()
	if not passed:
		var title := action_button("ReturnTitle", "返回标题", return_title)
		title.position.y = 465
		# 键盘默认推进结算，不能误触返回标题。
		title.release_focus()
	show_dialogue(play_stage_notice, voice_time)


func make_stamp() -> void:
	var stamp := Label.new()
	stamp.name = "Verdict"
	confirmation_card.add_child(stamp)
	stamp.text = "通 过" if passed else "未通过"
	UI.ink(stamp, Rect2(152, 548, 184, 52), 26)
	var ink := GREEN if passed else RED
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(4)
	frame.border_color = ink
	stamp.add_theme_stylebox_override("normal", frame)
	stamp.add_theme_color_override("font_color", ink)
	stamp.pivot_offset = stamp.size / 2
	stamp.rotation = -0.07
	if play_stage_notice:
		stamp.scale = Vector2.ONE * 1.27
		stamp.create_tween().tween_property(stamp, "scale", Vector2.ONE, 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_dialogue(with_audio := true, offset := 0.0) -> void:
	var shade := result_media.get_parent()
	if is_instance_valid(dialogue):
		shade.remove_child(dialogue)
		dialogue.queue_free()
	result_voice.stop()
	var line: Array = lines[result_index]
	dialogue = EndingDialogue.new(line[0], line[1], false)
	dialogue.name = "LinmoDialogue" if line[0] == "林默" else "JudgeDialogue"
	shade.add_child(dialogue)
	var caption := "下一句"
	if result_index == lines.size() - 1:
		caption = "进入第 %d 轮" % (level + 1) if level < 3 else "查看本日定级"
		if not passed:
			caption = "重玩本关"
	var skip := skip_result if result_index < lines.size() - 1 else Callable()
	dialogue.bind_controls(accept_result, skip, toggle_result_pause, result_paused, caption)
	next_button = dialogue.box.next_button
	next_button.tooltip_text = caption
	var reading_note := level == 2 and result_index == 2
	confirmation_card.visible = not reading_note
	if reading_note:
		note = TextureRect.new()
		note.name = "AzeNote"
		note.texture = Props.get_art("note_book_front")
		note.texture_filter = Control.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		note.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		note.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.size = Vector2(388, 470)
		note.position = Vector2(640, 275) - note.size * 0.5
		note.pivot_offset = note.size * 0.5
		note.rotation = 0.025
		result_media.add_child(note)
		if with_audio and offset < 0.1:
			Audio.effect(result_media, "01_paper_flip", -16)
			var lift := note.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			lift.tween_property(note,"position:y",note.position.y,0.38).from(note.position.y + 24)
			lift.tween_property(note,"rotation",note.rotation,0.38).from(-0.05)
	elif is_instance_valid(note):
		note.hide()
		note.queue_free()
		note = null
	if with_audio and not str(line[2]).is_empty():
		result_voice.speak(line[2], offset)
	elif with_audio and offset <= 0.0 and level == 2 and result_index == 3:
		Audio.effect(result_media, "01_writing", -16.0)


func _input(event: InputEvent) -> void:
	if not is_result or accepted or not visible or get_node("/root/RunState").menu_blocks_input(event):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		skip_result()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		toggle_result_pause()
	elif event.is_action_pressed("ui_accept") and not (event is InputEventKey and event.alt_pressed):
		accept_result()
	else:
		return
	get_viewport().set_input_as_handled()


func toggle_result_pause() -> void:
	set_result_paused(not result_paused)


func set_result_paused(value: bool) -> void:
	if result_paused == value:
		return
	result_paused = value
	result_media.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	dialogue.box.set_paused(value)


func skip_result() -> void:
	# 跳过只结束本轮对白，重玩、进入下一轮和查看定级都由玩家另行确认。
	if accepted or result_index >= lines.size() - 1:
		return
	set_result_paused(false)
	stop_result_voice()
	result_index = lines.size() - 1
	show_dialogue(false)
	next_button.add_theme_color_override("font_color", RED)


func return_title() -> void:
	if accepted:
		return
	accepted = true
	stop_result_voice()
	get_node("/root/RunState").records.travel({"kind": "title", "data": {}})


func accept_result() -> void:
	if accepted:
		return
	set_result_paused(false)
	if result_index + 1 < lines.size():
		result_index += 1
		show_dialogue()
		return
	accepted = true
	next_button.disabled = true
	continued.emit()


func stop_result_voice() -> void:
	if result_voice:
		result_voice.stop()


func start_countdown() -> void:
	if accepted:
		return
	accepted = true
	begin_button.disabled = true
	confirmation_card.hide()
	if is_instance_valid(rule_paper):
		rule_paper.hide()
	countdown_card = WorkshopPrint.new()
	confirmation_card.get_parent().add_child(countdown_card)
	countdown_card.size = Vector2(426, 212)
	countdown_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	countdown_number = Label.new()
	countdown_card.add_child(countdown_number)
	UI.number(countdown_number, Rect2(152, 41, 120, 120), 94)
	countdown_number.add_theme_color_override("font_color", RED)
	countdown_cue = Cue.new()
	add_child(countdown_cue)
	show_countdown_number(COUNTDOWN_SECONDS)
	var timeline := create_tween()
	for second in range(COUNTDOWN_SECONDS - 1, 0, -1):
		timeline.tween_interval(1.0)
		timeline.tween_callback(show_countdown_number.bind(second))
	timeline.tween_interval(1.0)
	timeline.tween_callback(func(): continued.emit())


func show_countdown_number(second: int) -> void:
	countdown_number.text = str(second)
	countdown_card.tick = second
	countdown_card.queue_redraw()
	countdown_cue.chime(500.0 + (COUNTDOWN_SECONDS - second) * 75.0, 0.18)
