extends CanvasLayer

# 总控负责暂停、切关和移除本层。确认前不运行倒计时，也不触碰订单与成绩。
signal continued

const UI = preload("res://scripts/game_ui.gd")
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
var completed_orders: int
var failed_orders: int
var score: int

var begin_button: Button
var next_button: Button
var confirmation_card: Control
var countdown_card: Control
var countdown_number: Label
var accepted := false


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
			line_of_text("三台机器与 Q 打翻练习已完成" if practice_completed else "按订单口味选择对应的机器。", 349, 31, 19)
			line_of_text("绿灯亮后，6 秒内按 E 取走成品。", 382, 31, 19)
		2:
			line_of_text("新机器、冲刺与休息练习已完成" if practice_completed else "巧克力机和红枣机已开放。", 349, 31, 19)
			line_of_text("移动时按 Shift 冲刺，避开绿垫。", 382, 31, 19)
		3:
			line_of_text("订单陆续送达，超时会提高皮质醇。", 349, 31, 19)
			line_of_text("棕垫上长按空格，每 5 秒皮质醇降低 15。", 382, 31, 18)
	line_of_text("确认后倒数 %d 秒，随后开始计时。" % COUNTDOWN_SECONDS, 436, 34, 17, GREEN)
	begin_button = action_button("BeginLevel", "开始第 %d 关" % level, start_countdown)


func show_result() -> void:
	if level < 3:
		line_of_text("第 %d 关结束" % level, 155, 52, 29, GREEN)
		UI.image(confirmation_card, "icon_merit", Rect2(202, 225, 84, 84))
		line_of_text("累计评优分", 321, 42, 25, GREEN)
		line_of_text(str(score), 365, 86, 60)
		next_button = action_button("NextLevel", "进入第 %d 关" % (level + 1), accept_result)
		return

	line_of_text("第 %d 关   ·   交付记录" % level, 151, 42, 24, GREEN)
	UI.image(confirmation_card, "icon_hourglass", Rect2(216, 197, 56, 56))
	line_of_text("本日考核结束", 265, 62, 35)
	line_of_text("本关完成 %d 单" % completed_orders, 337, 54, 36, GREEN)
	line_of_text("本关超时 %d 单" % failed_orders, 392, 33, 20)
	line_of_text("本日累计评优分将决定你的去向。", 437, 31, 18, RED)
	next_button = action_button("NextLevel", "查看本日定级", accept_result)


func accept_result() -> void:
	if accepted:
		return
	accepted = true
	next_button.disabled = true
	continued.emit()


func start_countdown() -> void:
	if accepted:
		return
	accepted = true
	begin_button.disabled = true
	confirmation_card.hide()
	countdown_card = UI.image(confirmation_card.get_parent(), "label", Rect2(0, 0, 510, 118))
	countdown_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	countdown_number = Label.new()
	countdown_card.add_child(countdown_number)
	UI.ink(countdown_number, Rect2(88, 9, 334, 98), 74, UI.DOT_MATRIX_FONT)
	countdown_number.text = str(COUNTDOWN_SECONDS)
	var timeline := create_tween()
	for second in range(COUNTDOWN_SECONDS - 1, 0, -1):
		timeline.tween_interval(1.0)
		timeline.tween_callback(countdown_number.set_text.bind(str(second)))
	timeline.tween_interval(1.0)
	timeline.tween_callback(func(): continued.emit())
