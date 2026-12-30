extends CanvasLayer

# 总控负责暂停、切关和移除本层。确认前不运行倒计时，也不触碰订单与成绩。
signal continued

const UI = preload("res://scripts/game_ui.gd")
const GoatVoice = preload("res://scripts/goat_voice.gd")
const Cue = preload("res://scripts/cue.gd")
const ProductionStory = preload("res://scripts/production_story.gd")
const EndingDialogue = preload("res://scripts/ending_dialogue.gd")
const Audio = preload("res://scripts/game_audio.gd")
const RESULT_CLIPS := ["", "stage_two_notice", "stage_two_result", "production_end"]
const COUNTDOWN_SECONDS := 3
const GREEN := Color("204a3b")
const RED := Color("933323")
const INK := Color("3b291c")

var level := 1
var duration: int
var order_seconds: int
var order_total: int
var max_orders: int
var practice_completed := false
var is_result := false
var play_stage_notice := false
var completed_orders: int
var failed_orders: int
var score: int

var begin_button: Button
var next_button: Button
var confirmation_card: Control
var countdown_card: Control
var countdown_number: Label
var countdown_cue: Cue
var accepted := false
var result_voice: GoatVoice
var spoken_note := false
var notice_started := false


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
	# 按钮下缘是铆钉底座，文字在绿色按钮面内居中。
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.get_theme_stylebox(state).content_margin_bottom = 6.0
	button.pressed.connect(action)
	confirmation_card.add_child(button)
	button.grab_focus()
	return button


func show_confirmation() -> void:
	line_of_text("编号 059   ·   生产考核", 148, 34, 20, GREEN)
	line_of_text("第 %d 关" % level, 184, 68, 43)
	line_of_text("本关 %d 秒   ·   最多同时 %d 单" % [duration, max_orders if max_orders > 0 else level], 255, 37, 21, GREEN)
	line_of_text("共 %d 单 · 每单限时 %d 秒" % [order_total, order_seconds], 295, 37, 21, RED)
	match level:
		1:
			line_of_text("三台机器与 Q 打翻练习已完成" if practice_completed else "按订单口味选择对应的机器。", 335, 31, 19)
			line_of_text("绿灯亮后，6 秒内按 E 取走成品。", 366, 31, 19)
			show_linmo(ProductionStory.OPENING_THOUGHT)
		2:
			line_of_text("新机器、冲刺与休息练习已完成" if practice_completed else "巧克力机和红枣机已开放。", 349, 31, 19)
			line_of_text("移动时按 Shift 冲刺，避开绿垫。", 382, 31, 19)
		3:
			line_of_text("订单陆续送达，超时会提高皮质醇。", 349, 31, 19)
			line_of_text("棕垫上长按空格，每 5 秒皮质醇降低 15。", 382, 31, 18)
	line_of_text("确认后倒数 %d 秒，随后开始计时。" % COUNTDOWN_SECONDS, 436, 34, 17, GREEN)
	begin_button = action_button("BeginLevel", "开始第 %d 关" % level, start_countdown)


func show_result() -> void:
	var opening_score: int = get_node("/root/RunState").START_SCORE
	show_linmo(ProductionStory.result_thought(level, score, opening_score))
	if level < 3:
		line_of_text("第 %d 关结束" % level, 147, 43, 29, GREEN)
		UI.image(confirmation_card, "icon_merit", Rect2(214, 191, 60, 60))
		line_of_text("累计评优分", 252, 35, 24, GREEN)
		line_of_text(str(score), 286, 59, 53)
		if level == 2:
			story_line("PhaseRecord", ProductionStory.SECOND_ROUND_RECORD, 345, 29, 16, GREEN)
			story_line("AzeNote", ProductionStory.AZE_NOTE, 403, 32, 17, GREEN)
		next_button = action_button("NextLevel", "进入第 %d 关" % (level + 1), accept_result)
	else:
		line_of_text("第 %d 关   ·   交付记录" % level, 151, 42, 24, GREEN)
		UI.image(confirmation_card, "icon_hourglass", Rect2(216, 197, 56, 56))
		line_of_text("本日考核结束", 265, 62, 35)
		line_of_text("本关完成 %d 单" % completed_orders, 332, 54, 36, GREEN)
		line_of_text("本关超时 %d 单" % failed_orders, 385, 33, 20)
		next_button = action_button("NextLevel", "查看本日定级", accept_result)
	var notice_title := line_of_text("山羊广播", 545, 18, 15, GREEN)
	var notice := story_line("ResultNotice", ProductionStory.RESULT_NOTICES[level], 563, 62, 17, GREEN)
	# 右下纸面有原画蹄印，广播只占印章左边。
	notice_title.size.x = 286
	notice.size.x = 286
	if play_stage_notice:
		Audio.effect(self, "01_paper_flip")
		result_voice = GoatVoice.new()
		add_child(result_voice)
		result_voice.finished.connect(advance_result_dialogue)
		var linmo := ProductionStory.thought_voice(level, score, opening_score)
		if result_voice.speak(linmo) <= 0.0:
			advance_result_dialogue()


func show_linmo(words: String) -> void:
	confirmation_card.scale = Vector2(0.77, 0.77)
	var dialogue := EndingDialogue.new("林默", words)
	dialogue.name = "LinmoDialogue"
	var shade := confirmation_card.get_parent()
	var previous := shade.get_node_or_null("LinmoDialogue")
	if previous:
		shade.remove_child(previous)
		previous.queue_free()
	else:
		confirmation_card.position += Vector2(229, 0)
	shade.add_child(dialogue)


func advance_result_dialogue() -> void:
	if notice_started:
		return
	if level == 2 and not spoken_note:
		spoken_note = true
		show_linmo("阿泽说，别信他们说的达标……")
		if result_voice.speak("linmo_14") > 0.0:
			return
	notice_started = true
	result_voice.speak(RESULT_CLIPS[level])


func accept_result() -> void:
	if accepted:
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
	var dialogue := confirmation_card.get_parent().get_node_or_null("LinmoDialogue")
	if dialogue:
		dialogue.hide()
	countdown_card = UI.image(confirmation_card.get_parent(), "label", Rect2(0, 0, 510, 118))
	countdown_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	countdown_number = Label.new()
	countdown_card.add_child(countdown_number)
	UI.ink(countdown_number, Rect2(88, 9, 334, 98), 74, UI.DOT_MATRIX_FONT)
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
	countdown_cue.chime(500.0 + (COUNTDOWN_SECONDS - second) * 75.0, 0.18)
